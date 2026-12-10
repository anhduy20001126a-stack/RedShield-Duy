using System.Diagnostics;
using System.Globalization;
using System.Text.Json;

namespace RedShield.Desktop.Services;

public sealed record FirewallProfileHealth(string Name, bool? Enabled)
{
    public string DisplayText => $"{Name}: {(Enabled is true ? "Bật" : Enabled is false ? "Tắt" : "Không xác định")}";
}

public sealed record SecurityHealthSnapshot(
    bool DefenderAvailable,
    string? RunningMode,
    bool? AntivirusEnabled,
    bool? RealTimeProtectionEnabled,
    bool? BehaviorMonitorEnabled,
    bool? IoavProtectionEnabled,
    bool? TamperProtectionEnabled,
    string? SignatureVersion,
    DateTimeOffset? SignatureLastUpdatedUtc,
    int? QuickScanAge,
    int? FullScanAge,
    int? ControlledFolderAccessMode,
    IReadOnlyList<FirewallProfileHealth> FirewallProfiles)
{
    public bool DefenderActive =>
        DefenderAvailable &&
        AntivirusEnabled == true &&
        !(RunningMode?.Contains("Passive", StringComparison.OrdinalIgnoreCase) ?? false);

    public bool? FirewallEnabled =>
        FirewallProfiles.Count == 0 ? null : FirewallProfiles.All(x => x.Enabled == true);

    public string ProtectionSummary
    {
        get
        {
            if (!DefenderAvailable)
                return "Không đọc được trạng thái Microsoft Defender.";
            if (!DefenderActive)
                return "Microsoft Defender không phải bộ máy bảo vệ chủ động trên thiết bị này.";
            if (RealTimeProtectionEnabled != true)
                return "Bảo vệ thời gian thực đang tắt hoặc không xác định.";
            return "Microsoft Defender đang bật bảo vệ thời gian thực.";
        }
    }

    public string FirewallSummary => FirewallEnabled switch
    {
        true => "Tường lửa Windows đang bật trên tất cả hồ sơ được đọc.",
        false => "Có ít nhất một hồ sơ tường lửa Windows đang tắt.",
        _ => "Không đọc được trạng thái tường lửa Windows."
    };

    public string RansomwareProtectionSummary => ControlledFolderAccessMode switch
    {
        1 => "Controlled Folder Access đang bật.",
        2 => "Controlled Folder Access đang ở chế độ kiểm tra (Audit).",
        0 => "Controlled Folder Access đang tắt.",
        _ => "Không đọc được trạng thái Controlled Folder Access."
    };
}

/// <summary>
/// Reads Windows security posture from the built-in Microsoft Defender and Windows Firewall PowerShell modules.
/// This service is read-only; it does not change security policy or disable protection.
/// </summary>
public sealed class SecurityHealthService
{
    private const string PowerShellScript = """
        $ErrorActionPreference = 'SilentlyContinue'
        $WarningPreference = 'SilentlyContinue'
        $ProgressPreference = 'SilentlyContinue'

        $d = $null
        $p = $null
        $fw = @()

        try { $d = Get-MpComputerStatus -ErrorAction Stop } catch {}
        try { $p = Get-MpPreference -ErrorAction Stop } catch {}
        try {
            $fw = @(Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop |
                Select-Object Name, Enabled)
        } catch {}

        $signatureUpdated = if ($d -and $d.AntivirusSignatureLastUpdated) {
            ([datetime]$d.AntivirusSignatureLastUpdated).ToUniversalTime().ToString('o')
        } else { $null }

        $firewallProfiles = @($fw | ForEach-Object {
            [ordered]@{ Name = [string]$_.Name; Enabled = [bool]$_.Enabled }
        })

        $payload = [ordered]@{
            DefenderAvailable = ($null -ne $d)
            RunningMode = if ($d) { [string]$d.AMRunningMode } else { $null }
            AntivirusEnabled = if ($d) { [bool]$d.AntivirusEnabled } else { $null }
            RealTimeProtectionEnabled = if ($d) { [bool]$d.RealTimeProtectionEnabled } else { $null }
            BehaviorMonitorEnabled = if ($d) { [bool]$d.BehaviorMonitorEnabled } else { $null }
            IoavProtectionEnabled = if ($d) { [bool]$d.IoavProtectionEnabled } else { $null }
            TamperProtectionEnabled = if ($d) { [bool]$d.IsTamperProtected } else { $null }
            SignatureVersion = if ($d) { [string]$d.AntivirusSignatureVersion } else { $null }
            SignatureLastUpdatedUtc = $signatureUpdated
            QuickScanAge = if ($d) { [int]$d.QuickScanAge } else { $null }
            FullScanAge = if ($d) { [int]$d.FullScanAge } else { $null }
            ControlledFolderAccessMode = if ($p) { [int]$p.EnableControlledFolderAccess } else { $null }
            FirewallProfiles = $firewallProfiles
        }

        [Console]::Out.WriteLine(($payload | ConvertTo-Json -Depth 5 -Compress))
        """;

    public async Task<SecurityHealthSnapshot> GetSnapshotAsync(CancellationToken cancellationToken = default)
    {
        if (!OperatingSystem.IsWindows())
            throw new PlatformNotSupportedException("Tính năng này chỉ hỗ trợ Windows.");

        var systemDirectory = Environment.GetFolderPath(Environment.SpecialFolder.System);
        var powershell = Path.Combine(systemDirectory, "WindowsPowerShell", "v1.0", "powershell.exe");
        if (!File.Exists(powershell))
            throw new FileNotFoundException("Không tìm thấy Windows PowerShell 5.1.", powershell);

        var startInfo = new ProcessStartInfo
        {
            FileName = powershell,
            UseShellExecute = false,
            CreateNoWindow = true,
            RedirectStandardOutput = true,
            RedirectStandardError = true
        };
        startInfo.ArgumentList.Add("-NoLogo");
        startInfo.ArgumentList.Add("-NoProfile");
        startInfo.ArgumentList.Add("-NonInteractive");
        startInfo.ArgumentList.Add("-ExecutionPolicy");
        startInfo.ArgumentList.Add("Bypass");
        startInfo.ArgumentList.Add("-Command");
        startInfo.ArgumentList.Add(PowerShellScript);

        using var process = new Process { StartInfo = startInfo };
        if (!process.Start())
            throw new InvalidOperationException("Không thể khởi chạy Windows PowerShell để đọc trạng thái bảo mật.");

        var stdoutTask = process.StandardOutput.ReadToEndAsync(cancellationToken);
        var stderrTask = process.StandardError.ReadToEndAsync(cancellationToken);

        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
        timeout.CancelAfter(TimeSpan.FromSeconds(20));
        try
        {
            await process.WaitForExitAsync(timeout.Token);
        }
        catch (OperationCanceledException) when (!cancellationToken.IsCancellationRequested)
        {
            try { process.Kill(entireProcessTree: true); } catch { }
            throw new TimeoutException("Windows không phản hồi khi đọc trạng thái bảo mật trong 20 giây.");
        }

        var stdout = await stdoutTask;
        var stderr = await stderrTask;
        if (string.IsNullOrWhiteSpace(stdout))
        {
            var detail = string.IsNullOrWhiteSpace(stderr) ? string.Empty : " " + stderr.Trim();
            throw new InvalidOperationException("Không nhận được dữ liệu trạng thái bảo mật từ Windows." + detail);
        }

        using var document = JsonDocument.Parse(stdout.Trim());
        var root = document.RootElement;

        return new SecurityHealthSnapshot(
            DefenderAvailable: ReadBool(root, "DefenderAvailable") == true,
            RunningMode: ReadString(root, "RunningMode"),
            AntivirusEnabled: ReadBool(root, "AntivirusEnabled"),
            RealTimeProtectionEnabled: ReadBool(root, "RealTimeProtectionEnabled"),
            BehaviorMonitorEnabled: ReadBool(root, "BehaviorMonitorEnabled"),
            IoavProtectionEnabled: ReadBool(root, "IoavProtectionEnabled"),
            TamperProtectionEnabled: ReadBool(root, "TamperProtectionEnabled"),
            SignatureVersion: ReadString(root, "SignatureVersion"),
            SignatureLastUpdatedUtc: ReadDate(root, "SignatureLastUpdatedUtc"),
            QuickScanAge: ReadInt(root, "QuickScanAge"),
            FullScanAge: ReadInt(root, "FullScanAge"),
            ControlledFolderAccessMode: ReadInt(root, "ControlledFolderAccessMode"),
            FirewallProfiles: ReadFirewallProfiles(root));
    }

    private static string? ReadString(JsonElement root, string name) =>
        root.TryGetProperty(name, out var value) && value.ValueKind == JsonValueKind.String
            ? value.GetString()
            : null;

    private static bool? ReadBool(JsonElement root, string name)
    {
        if (!root.TryGetProperty(name, out var value)) return null;
        return value.ValueKind switch
        {
            JsonValueKind.True => true,
            JsonValueKind.False => false,
            _ => null
        };
    }

    private static int? ReadInt(JsonElement root, string name)
    {
        if (!root.TryGetProperty(name, out var value)) return null;
        if (value.ValueKind == JsonValueKind.Number && value.TryGetInt32(out var number)) return number;
        if (value.ValueKind == JsonValueKind.String &&
            int.TryParse(value.GetString(), NumberStyles.Integer, CultureInfo.InvariantCulture, out number))
            return number;
        return null;
    }

    private static DateTimeOffset? ReadDate(JsonElement root, string name)
    {
        var raw = ReadString(root, name);
        return DateTimeOffset.TryParse(raw, CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal, out var value)
            ? value
            : null;
    }

    private static IReadOnlyList<FirewallProfileHealth> ReadFirewallProfiles(JsonElement root)
    {
        if (!root.TryGetProperty("FirewallProfiles", out var value) || value.ValueKind != JsonValueKind.Array)
            return Array.Empty<FirewallProfileHealth>();

        var profiles = new List<FirewallProfileHealth>();
        foreach (var item in value.EnumerateArray())
        {
            var name = ReadString(item, "Name") ?? "Không rõ";
            var enabled = ReadBool(item, "Enabled");
            profiles.Add(new FirewallProfileHealth(name, enabled));
        }
        return profiles;
    }
}
