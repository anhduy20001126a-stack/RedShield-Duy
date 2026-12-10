using Microsoft.Win32;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace RedShield.Desktop.Services;

public enum LicenseValidity
{
    NotActivated,
    Active,
    Expired,
    Invalid,
    WrongDevice,
    ClockRollback,
    StateCorrupt,
    StorageError
}

public sealed record LicenseStatusSnapshot(
    LicenseValidity Status,
    string StatusText,
    string DeviceId,
    DateTimeOffset? ActivatedUtc,
    DateTimeOffset? ExpiresUtc,
    int RemainingDays,
    string? Detail)
{
    public bool IsActive => Status == LicenseValidity.Active;
}

public sealed record LicenseCodeClaims
{
    [JsonPropertyName("product")] public string Product { get; init; } = "";
    [JsonPropertyName("licenseId")] public string LicenseId { get; init; } = "";
    [JsonPropertyName("deviceId")] public string DeviceId { get; init; } = "";
    [JsonPropertyName("durationDays")] public int DurationDays { get; init; }
    [JsonPropertyName("issuedUtc")] public DateTimeOffset IssuedUtc { get; init; }
    [JsonPropertyName("activationDeadlineUtc")] public DateTimeOffset ActivationDeadlineUtc { get; init; }
}

public sealed record LicenseCodeValidation(bool IsValid, LicenseCodeClaims? Claims, string Message);

/// <summary>
/// Offline 90-day licence validation. The signed token is device-bound and contains no client-side secret.
/// Activation state is DPAPI-protected and mirrored in a file and HKCU to make accidental deletion/rollback harder.
/// A fully offline client cannot provide server-grade revocation or defeat a user who can roll back the entire OS.
/// </summary>
public sealed class LicenseService
{
    private const string ProductCode = "RED-SHIELD";
    private const int RequiredDurationDays = 90;
    private const string RegistryPath = @"Software\RED SHIELD\License";
    private const string RegistryValueName = "ProtectedState";
    private static readonly TimeSpan ClockTolerance = TimeSpan.FromMinutes(5);

    // ECDSA P-256 public key. The corresponding private key is held only by the publisher/issuer.
    private const string PublisherPublicKeyPem = """
        -----BEGIN PUBLIC KEY-----
        MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEwrJK4HVaChjj36OxyRKxGjsTXPxU
        +9p0G7z2IbiUDS1XFXztupoOM2nJtVunge4Atuxj3YhldvZF9jgkMVTJrA==
        -----END PUBLIC KEY-----
        """;

    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        PropertyNameCaseInsensitive = true
    };

    private static readonly string StateDirectory = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "RED SHIELD", "License");

    private static readonly string StatePath = Path.Combine(StateDirectory, "license-state.bin");

    public string GetDeviceId()
    {
        if (!OperatingSystem.IsWindows())
            throw new PlatformNotSupportedException("Giấy phép RED SHIELD chỉ hỗ trợ Windows.");

        string? machineGuid = null;
        try
        {
            using var baseKey = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, RegistryView.Registry64);
            using var key = baseKey.OpenSubKey(@"SOFTWARE\Microsoft\Cryptography", writable: false);
            machineGuid = key?.GetValue("MachineGuid") as string;
        }
        catch (Exception ex) when (ex is UnauthorizedAccessException or System.Security.SecurityException)
        {
            // Try the default registry view below.
        }

        if (string.IsNullOrWhiteSpace(machineGuid))
        {
            try
            {
                using var key = Registry.LocalMachine.OpenSubKey(@"SOFTWARE\Microsoft\Cryptography", writable: false);
                machineGuid = key?.GetValue("MachineGuid") as string;
            }
            catch (Exception ex) when (ex is UnauthorizedAccessException or System.Security.SecurityException)
            {
                machineGuid = null;
            }
        }

        if (string.IsNullOrWhiteSpace(machineGuid))
            throw new InvalidOperationException("Không đọc được Windows MachineGuid để tạo Device ID.");

        var input = Encoding.UTF8.GetBytes(ProductCode + "|" + machineGuid.Trim().ToUpperInvariant());
        return Convert.ToHexString(SHA256.HashData(input))[..32];
    }

    public LicenseStatusSnapshot GetStatus()
    {
        var deviceId = GetDeviceId();
        var (state, corrupt) = LoadState();
        if (state is null)
        {
            return corrupt
                ? new(LicenseValidity.StateCorrupt, "Dữ liệu giấy phép không hợp lệ", deviceId, null, null, 0,
                    "Dữ liệu lưu cục bộ bị hỏng hoặc không thể giải mã. Hãy kích hoạt bằng mã hợp lệ mới.")
                : new(LicenseValidity.NotActivated, "Chưa kích hoạt", deviceId, null, null, 0,
                    "Nhập mã kích hoạt RED SHIELD 90 ngày được cấp cho Device ID này.");
        }

        var validation = ValidateSignedCode(state.LicenseCode, deviceId);
        if (!validation.IsValid || validation.Claims is null)
            return new(LicenseValidity.Invalid, "Mã giấy phép không hợp lệ", deviceId,
                state.ActivatedUtc, null, 0, validation.Message);

        var now = DateTimeOffset.UtcNow;
        if (now < state.LastSeenUtc.Subtract(ClockTolerance))
            return new(LicenseValidity.ClockRollback, "Phát hiện thay đổi lùi đồng hồ", deviceId,
                state.ActivatedUtc, state.ActivatedUtc.AddDays(validation.Claims.DurationDays), 0,
                "Thời gian hệ thống đang sớm hơn mốc đã ghi nhận. Hãy khôi phục ngày giờ Windows chính xác.");

        // Persist the newest trusted observation before testing expiry, so moving the clock back after
        // the expiry check cannot reactivate the same local state.
        state = state with { LastSeenUtc = now };
        try
        {
            SaveState(state);
        }
        catch (Exception ex)
        {
            return new(LicenseValidity.StorageError, "Không thể lưu trạng thái giấy phép", deviceId,
                state.ActivatedUtc, state.ActivatedUtc.AddDays(validation.Claims.DurationDays), 0, ex.Message);
        }

        var expires = state.ActivatedUtc.AddDays(validation.Claims.DurationDays);
        if (now >= expires)
            return new(LicenseValidity.Expired, "Giấy phép đã hết hạn", deviceId,
                state.ActivatedUtc, expires, 0, "Thời hạn 90 ngày đã kết thúc. Cần mã gia hạn mới.");

        var remaining = Math.Max(0, (int)Math.Ceiling((expires - now).TotalDays));
        return new(LicenseValidity.Active, "Đang hoạt động", deviceId,
            state.ActivatedUtc, expires, remaining, $"Còn {remaining} ngày sử dụng.");
    }

    public LicenseStatusSnapshot Activate(string? activationCode)
    {
        var deviceId = GetDeviceId();
        var validation = ValidateSignedCode(activationCode, deviceId);
        if (!validation.IsValid || validation.Claims is null)
            return new(LicenseValidity.Invalid, "Không thể kích hoạt", deviceId, null, null, 0, validation.Message);

        var claims = validation.Claims;
        var now = DateTimeOffset.UtcNow;
        if (now < claims.IssuedUtc.Subtract(ClockTolerance))
            return new(LicenseValidity.ClockRollback, "Không thể kích hoạt", deviceId, null, null, 0,
                "Ngày giờ hệ thống không hợp lệ so với ngày phát hành mã.");
        if (now > claims.ActivationDeadlineUtc)
            return new(LicenseValidity.Expired, "Mã kích hoạt đã hết hạn", deviceId, null, null, 0,
                "Mã đã quá thời hạn kích hoạt. Hãy yêu cầu mã mới.");

        var (existingState, _) = LoadState();
        if (existingState is not null)
        {
            var existingCheck = ValidateSignedCode(existingState.LicenseCode, deviceId);
            if (existingCheck.IsValid && existingCheck.Claims?.LicenseId == claims.LicenseId)
                return GetStatus();

            var current = GetStatus();
            if (current.IsActive)
                return new(LicenseValidity.Invalid, "Thiết bị đã có giấy phép đang hoạt động", deviceId,
                    current.ActivatedUtc, current.ExpiresUtc, current.RemainingDays,
                    "Không thể ghi đè giấy phép còn hiệu lực. Hãy đợi hết hạn hoặc liên hệ nhà phát hành để đổi giấy phép.");
        }

        var state = new LicenseState(
            activationCode!.Trim(),
            now,
            now);

        try
        {
            SaveState(state);
            return GetStatus();
        }
        catch (Exception ex)
        {
            return new(LicenseValidity.StorageError, "Không lưu được giấy phép", deviceId, null, null, 0, ex.Message);
        }
    }

    public static LicenseCodeValidation ValidateSignedCode(
        string? activationCode,
        string expectedDeviceId,
        string? publicKeyPem = null)
    {
        if (string.IsNullOrWhiteSpace(activationCode))
            return new(false, null, "Chưa nhập mã kích hoạt.");

        var parts = activationCode.Trim().Split('.');
        if (parts.Length != 3 || !string.Equals(parts[0], "RS90", StringComparison.Ordinal))
            return new(false, null, "Sai định dạng mã. Mã RED SHIELD 90 ngày phải bắt đầu bằng RS90.");

        try
        {
            var payloadBytes = Base64UrlDecode(parts[1]);
            var signatureBytes = Base64UrlDecode(parts[2]);

            using var verifier = ECDsa.Create();
            verifier.ImportFromPem(publicKeyPem ?? PublisherPublicKeyPem);
            if (!verifier.VerifyData(
                    payloadBytes,
                    signatureBytes,
                    HashAlgorithmName.SHA256,
                    DSASignatureFormat.IeeeP1363FixedFieldConcatenation))
                return new(false, null, "Chữ ký số không khớp. Mã có thể đã bị sửa hoặc không do RED SHIELD phát hành.");

            var claims = JsonSerializer.Deserialize<LicenseCodeClaims>(payloadBytes, JsonOptions);
            if (claims is null ||
                !string.Equals(claims.Product, ProductCode, StringComparison.Ordinal) ||
                string.IsNullOrWhiteSpace(claims.LicenseId) ||
                claims.DurationDays != RequiredDurationDays ||
                claims.ActivationDeadlineUtc <= claims.IssuedUtc ||
                claims.ActivationDeadlineUtc > claims.IssuedUtc.AddDays(90))
                return new(false, null, "Thông tin giấy phép không đúng định dạng hoặc không phải gói 90 ngày.");

            if (!string.Equals(claims.DeviceId, expectedDeviceId, StringComparison.OrdinalIgnoreCase))
                return new(false, claims, "Mã này được cấp cho Device ID khác.");

            return new(true, claims, "Mã hợp lệ.");
        }
        catch (Exception ex) when (ex is FormatException or JsonException or CryptographicException or ArgumentException)
        {
            return new(false, null, "Không đọc hoặc xác minh được mã kích hoạt: " + ex.Message);
        }
    }

    private static (LicenseState? State, bool Corrupt) LoadState()
    {
        var candidates = new List<LicenseState>();
        var foundStoredValue = false;

        try
        {
            if (File.Exists(StatePath))
            {
                foundStoredValue = true;
                var state = DeserializeProtected(File.ReadAllBytes(StatePath));
                if (state is not null) candidates.Add(state);
            }
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or CryptographicException or JsonException or Win32Exception)
        {
            foundStoredValue = true;
        }

        try
        {
            using var key = Registry.CurrentUser.OpenSubKey(RegistryPath, writable: false);
            var encoded = key?.GetValue(RegistryValueName) as string;
            if (!string.IsNullOrWhiteSpace(encoded))
            {
                foundStoredValue = true;
                var state = DeserializeProtected(Convert.FromBase64String(encoded));
                if (state is not null) candidates.Add(state);
            }
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or System.Security.SecurityException or FormatException or CryptographicException or JsonException or Win32Exception)
        {
            foundStoredValue = true;
        }

        if (candidates.Count == 0) return (null, foundStoredValue);
        var selected = candidates
            .OrderByDescending(x => x.ActivatedUtc)
            .ThenByDescending(x => x.LastSeenUtc)
            .First();
        return (selected, false);
    }

    private static LicenseState? DeserializeProtected(byte[] protectedBytes)
    {
        var clear = Unprotect(protectedBytes);
        try
        {
            return JsonSerializer.Deserialize<LicenseState>(clear, JsonOptions);
        }
        finally
        {
            CryptographicOperations.ZeroMemory(clear);
        }
    }

    private static void SaveState(LicenseState state)
    {
        var clear = JsonSerializer.SerializeToUtf8Bytes(state);
        byte[] protectedBytes;
        try
        {
            protectedBytes = Protect(clear);
        }
        finally
        {
            CryptographicOperations.ZeroMemory(clear);
        }

        var stored = false;
        Exception? lastError = null;
        try
        {
            Directory.CreateDirectory(StateDirectory);
            var temporaryPath = StatePath + "." + Guid.NewGuid().ToString("N") + ".tmp";
            File.WriteAllBytes(temporaryPath, protectedBytes);
            File.Move(temporaryPath, StatePath, overwrite: true);
            stored = true;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            lastError = ex;
        }

        try
        {
            using var key = Registry.CurrentUser.CreateSubKey(RegistryPath, writable: true);
            if (key is null) throw new InvalidOperationException("Không tạo được khóa lưu giấy phép trong HKCU.");
            key.SetValue(RegistryValueName, Convert.ToBase64String(protectedBytes), RegistryValueKind.String);
            stored = true;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or System.Security.SecurityException)
        {
            lastError = ex;
        }
        finally
        {
            CryptographicOperations.ZeroMemory(protectedBytes);
        }

        if (!stored)
            throw new IOException("Không thể ghi trạng thái giấy phép vào bộ nhớ người dùng.", lastError);
    }

    private static byte[] Protect(byte[] clearBytes)
    {
        var input = ToBlob(clearBytes);
        try
        {
            if (!CryptProtectData(
                    ref input,
                    null,
                    IntPtr.Zero,
                    IntPtr.Zero,
                    IntPtr.Zero,
                    0x1,
                    out var output))
                throw new Win32Exception(Marshal.GetLastWin32Error(), "DPAPI không thể bảo vệ trạng thái giấy phép.");

            try { return FromBlob(output); }
            finally { if (output.pbData != IntPtr.Zero) LocalFree(output.pbData); }
        }
        finally
        {
            if (input.pbData != IntPtr.Zero) Marshal.FreeHGlobal(input.pbData);
        }
    }

    private static byte[] Unprotect(byte[] protectedBytes)
    {
        var input = ToBlob(protectedBytes);
        try
        {
            if (!CryptUnprotectData(
                    ref input,
                    IntPtr.Zero,
                    IntPtr.Zero,
                    IntPtr.Zero,
                    IntPtr.Zero,
                    0x1,
                    out var output))
                throw new Win32Exception(Marshal.GetLastWin32Error(), "DPAPI không thể giải mã trạng thái giấy phép.");

            try { return FromBlob(output); }
            finally { if (output.pbData != IntPtr.Zero) LocalFree(output.pbData); }
        }
        finally
        {
            if (input.pbData != IntPtr.Zero) Marshal.FreeHGlobal(input.pbData);
        }
    }

    private static DataBlob ToBlob(byte[] bytes)
    {
        var pointer = Marshal.AllocHGlobal(bytes.Length);
        Marshal.Copy(bytes, 0, pointer, bytes.Length);
        return new DataBlob { cbData = bytes.Length, pbData = pointer };
    }

    private static byte[] FromBlob(DataBlob blob)
    {
        if (blob.cbData <= 0 || blob.pbData == IntPtr.Zero)
            throw new CryptographicException("DPAPI trả về dữ liệu rỗng.");
        var bytes = new byte[blob.cbData];
        Marshal.Copy(blob.pbData, bytes, 0, blob.cbData);
        return bytes;
    }

    private static byte[] Base64UrlDecode(string value)
    {
        var normalized = value.Replace('-', '+').Replace('_', '/');
        normalized += (normalized.Length % 4) switch
        {
            0 => "",
            2 => "==",
            3 => "=",
            _ => throw new FormatException("Base64URL không hợp lệ.")
        };
        return Convert.FromBase64String(normalized);
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct DataBlob
    {
        public int cbData;
        public IntPtr pbData;
    }

    [DllImport("crypt32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool CryptProtectData(
        ref DataBlob pDataIn, string? szDataDescr, IntPtr pOptionalEntropy,
        IntPtr pvReserved, IntPtr pPromptStruct, int dwFlags, out DataBlob pDataOut);

    [DllImport("crypt32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool CryptUnprotectData(
        ref DataBlob pDataIn, IntPtr ppszDataDescr, IntPtr pOptionalEntropy,
        IntPtr pvReserved, IntPtr pPromptStruct, int dwFlags, out DataBlob pDataOut);

    [DllImport("kernel32.dll")]
    private static extern IntPtr LocalFree(IntPtr hMem);

    private sealed record LicenseState(
        string LicenseCode,
        DateTimeOffset ActivatedUtc,
        DateTimeOffset LastSeenUtc);
}
