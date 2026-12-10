using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;

if (args.Length == 0 || args[0] != "issue")
{
    Console.Error.WriteLine("""
    RED SHIELD License Issuer
    Usage:
      dotnet run --project tools/LicenseIssuer -- issue --private-key <pem-file> --device-id <32-hex-id> [--license-id <id>]

    The tool always issues a device-bound 90-day license.
    Keep the private PEM key offline and never add it to the application repository.
    """);
    return 2;
}

static string? GetOption(string[] values, string name)
{
    for (var i = 1; i < values.Length - 1; i++)
        if (string.Equals(values[i], name, StringComparison.OrdinalIgnoreCase))
            return values[i + 1];
    return null;
}

var privateKeyPath = GetOption(args, "--private-key");
var deviceId = GetOption(args, "--device-id")?.Trim().ToUpperInvariant();
var licenseId = GetOption(args, "--license-id") ?? Guid.NewGuid().ToString("N");

if (string.IsNullOrWhiteSpace(privateKeyPath) || !File.Exists(privateKeyPath))
{
    Console.Error.WriteLine("Không tìm thấy private key PEM. Hãy chỉ định --private-key.");
    return 2;
}
if (deviceId is null || deviceId.Length != 32 || !deviceId.All(Uri.IsHexDigit))
{
    Console.Error.WriteLine("Device ID phải gồm đúng 32 ký tự hex, lấy từ RED SHIELD > Cập nhật & Bản quyền.");
    return 2;
}
if (string.IsNullOrWhiteSpace(licenseId) || licenseId.Length > 80)
{
    Console.Error.WriteLine("License ID không hợp lệ.");
    return 2;
}

try
{
    var issuedUtc = DateTimeOffset.UtcNow;
    var claims = new LicenseClaims(
        Product: "RED-SHIELD",
        LicenseId: licenseId,
        DeviceId: deviceId,
        DurationDays: 90,
        IssuedUtc: issuedUtc,
        ActivationDeadlineUtc: issuedUtc.AddDays(30));

    var payload = JsonSerializer.SerializeToUtf8Bytes(claims);
    using var signer = ECDsa.Create();
    signer.ImportFromPem(File.ReadAllText(privateKeyPath, Encoding.UTF8));
    var signature = signer.SignData(
        payload,
        HashAlgorithmName.SHA256,
        DSASignatureFormat.IeeeP1363FixedFieldConcatenation);

    var token = "RS90." + Base64UrlEncode(payload) + "." + Base64UrlEncode(signature);

    Console.WriteLine();
    Console.WriteLine("RED SHIELD — MÃ KÍCH HOẠT 90 NGÀY");
    Console.WriteLine("License ID : " + licenseId);
    Console.WriteLine("Device ID  : " + deviceId);
    Console.WriteLine("Phát hành  : " + issuedUtc.ToString("u"));
    Console.WriteLine("Kích hoạt trước: " + claims.ActivationDeadlineUtc.ToString("u"));
    Console.WriteLine();
    Console.WriteLine(token);
    Console.WriteLine();
    Console.WriteLine("Mã chỉ dùng cho Device ID trên. Thời hạn 90 ngày bắt đầu khi kích hoạt thành công.");
    return 0;
}
catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or CryptographicException or ArgumentException)
{
    Console.Error.WriteLine("Không phát hành được license: " + ex.Message);
    return 1;
}

static string Base64UrlEncode(byte[] bytes) =>
    Convert.ToBase64String(bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_');

sealed record LicenseClaims(
    [property: JsonPropertyName("product")] string Product,
    [property: JsonPropertyName("licenseId")] string LicenseId,
    [property: JsonPropertyName("deviceId")] string DeviceId,
    [property: JsonPropertyName("durationDays")] int DurationDays,
    [property: JsonPropertyName("issuedUtc")] DateTimeOffset IssuedUtc,
    [property: JsonPropertyName("activationDeadlineUtc")] DateTimeOffset ActivationDeadlineUtc);
