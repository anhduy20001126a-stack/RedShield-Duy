using System.Diagnostics;
using System.Globalization;
using System.Text.Json;

namespace RedShield.Desktop.Services;

public sealed record DefenderThreatDetection(
    string DetectionId,
    string ThreatId,
    string ThreatName,
    int? SeverityId,
    string SeverityLabel,
    int? CategoryId,
    bool? IsActive,
    bool? DidThreatExecute,
    bool? ActionSuccess,
    int? ThreatStatusId,
    string? ProcessName,
    DateTimeOffset? DetectedAtUtc,
    DateTimeOffset? LastStatusChangeUtc,
    IReadOnlyList<string> Resources)
{
    public string StatusLabel => IsActive switch
    {
        true => "Còn hoạt động theo Microsoft Defender",
        false when ActionSuccess == true => "Defender báo đã xử lý thành công",
        false => "Không còn hoạt động; cần kiểm tra lịch sử xử lý",
        _ => "Không xác định; cần kiểm tra Windows Security"
    };

    public string DisplayTitle => $"{ThreatName} · {SeverityLabel}";
    public string DisplayDetails
    {
        get
        {
            var detected = DetectedAtUtc?.ToLocalTime().ToString("dd/MM/yyyy HH:mm") ?? "Không rõ thời điểm";
            var resources = Resources.Count == 0 ? "Không có đường dẫn trong bản ghi." : string.Join(" | ", Resources.Take(3));
            return $"{StatusLabel} · {detected}{Environment.NewLine}Threat ID: {ThreatId}{Environment.NewLine}{resources}";
        }
    }
}

public sealed record ThreatDetectionSnapshot(
    DateTimeOffset CollectedAtUtc,
    bool DefenderAvailable,
    string? Error,
    IReadOnlyList<DefenderThreatDetection> Detections);

/// <summary>
/// Reads Microsoft Defender's detection history. It does not alter Defender policy,
/// remove threats, or upload detection data.
/// </summary>
public sealed class ThreatDetectionService
{
    private const string PowerShellScript = """
        $ErrorActionPreference = 'SilentlyContinue'
        $WarningPreference = 'SilentlyContinue'
        $ProgressPreference = 'SilentlyContinue'
        $detections = @()
        $threats = @()
        $available = $false
        $errorText = $null

        try {
            Import-Module Defender -ErrorAction SilentlyContinue
            $detections = @(Get-MpThreatDetection -ErrorAction Stop)
            $threats = @(Get-MpThreat -ErrorAction SilentlyContinue)
            $available = $true
        } catch {
            $errorText = $_.Exception.Message
        }

        $records = @(
            foreach ($d in $detections) {
                $id = [string]$d.ThreatID
                $meta = $threats | Where-Object { [string]$_.ThreatID -eq $id } | Select-Object -First 1
                $resources = @($d.Resources | ForEach-Object { [string]$_ } | Where-Object { $_ } | Select-Object -First 12)
                $detected = if ($d.InitialDetectionTime) {
                    ([datetime]$d.InitialDetectionTime).ToUniversalTime().ToString('o')
                } else { $null }
                $changed = if ($d.LastThreatStatusChangeTime) {
                    ([datetime]$d.LastThreatStatusChangeTime).ToUniversalTime().ToString('o')
                } else { $null }
                [ordered]@{
                    DetectionId = [string]$d.DetectionID
                    ThreatId = $id
                    ThreatName = if ($meta -and $meta.ThreatName) { [string]$meta.ThreatName } else { "Threat ID $id" }
                    SeverityId = if ($meta) { [int]$meta.SeverityID } else { $null }
                    CategoryId = if ($meta) { [int]$meta.CategoryID } else { $null }
                    IsActive = if ($meta) { [bool]$meta.IsActive } else { $null }
                    DidThreatExecute = if ($meta) { [bool]$meta.DidThreatExecute } else { $null }
                    ActionSuccess = if ($null -ne $d.ActionSuccess) { [bool]$d.ActionSuccess } else { $null }
                    ThreatStatusId = if ($null -ne $d.ThreatStatusID) { [int]$d.ThreatStatusID } else { $null }
                    ProcessName = if ($d.ProcessName) { [string]$d.ProcessName } else { $null }
                    DetectedAtUtc = $detected
                    LastStatusChangeUtc = $changed
                    Resources = $resources
                }
            }
        )

        $payload = [ordered]@{
            CollectedAtUtc = [datetime]::UtcNow.ToString('o')
            DefenderAvailable = $available
            Error = $errorText
            Detections = $records
        }
        [Console]::Out.WriteLine(($payload | ConvertTo-Json -Depth 7 -Compress))
        """;

    public async Task<ThreatDetectionSnapshot> GetRecentDetectionsAsync(CancellationToken cancellationToken = default)
    {
        if (!OperatingSystem.IsWindows())
            throw new PlatformNotSupportedException("Lịch sử phát hiện Microsoft Defender chỉ hỗ trợ Windows.");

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
        if (!process.Start()) throw new InvalidOperationException("Không thể truy vấn lịch sử phát hiện Microsoft Defender.");

        var stdoutTask = process.StandardOutput.ReadToEndAsync();
        var stderrTask = process.StandardError.ReadToEndAsync();
        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
        timeout.CancelAfter(TimeSpan.FromSeconds(30));
        try
        {
            await process.WaitForExitAsync(timeout.Token);
        }
        catch (OperationCanceledException) when (!cancellationToken.IsCancellationRequested)
        {
            try { process.Kill(entireProcessTree: true); } catch { }
            throw new TimeoutException("Truy vấn lịch sử phát hiện Defender quá 30 giây.");
        }

        var stdout = await stdoutTask;
        var stderr = await stderrTask;
        if (string.IsNullOrWhiteSpace(stdout))
        {
            var detail = string.IsNullOrWhiteSpace(stderr) ? "" : " " + stderr.Trim();
            throw new InvalidOperationException("Không nhận được lịch sử phát hiện từ Defender." + detail);
        }

        using var document = JsonDocument.Parse(stdout.Trim());
        var root = document.RootElement;
        var collected = ReadDate(root, "CollectedAtUtc") ?? DateTimeOffset.UtcNow;
        var records = new List<DefenderThreatDetection>();
        if (root.TryGetProperty("Detections", out var items) && items.ValueKind == JsonValueKind.Array)
        {
            foreach (var item in items.EnumerateArray())
            {
                var severity = ReadInt(item, "SeverityId");
                records.Add(new DefenderThreatDetection(
                    ReadString(item, "DetectionId") ?? "",
                    ReadString(item, "ThreatId") ?? "",
                    ReadString(item, "ThreatName") ?? "Phát hiện không xác định",
                    severity,
                    SeverityLabel(severity),
                    ReadInt(item, "CategoryId"),
                    ReadBool(item, "IsActive"),
                    ReadBool(item, "DidThreatExecute"),
                    ReadBool(item, "ActionSuccess"),
                    ReadInt(item, "ThreatStatusId"),
                    ReadString(item, "ProcessName"),
                    ReadDate(item, "DetectedAtUtc"),
                    ReadDate(item, "LastStatusChangeUtc"),
                    ReadStringArray(item, "Resources")));
            }
        }

        var available = ReadBool(root, "DefenderAvailable") == true;
        var error = ReadString(root, "Error");
        if (process.ExitCode != 0 && string.IsNullOrWhiteSpace(error))
            error = $"PowerShell kết thúc với mã {process.ExitCode}.";
        return new ThreatDetectionSnapshot(collected, available, error, records);
    }

    private static string SeverityLabel(int? severityId) => severityId switch
    {
        1 => "Thấp",
        2 => "Trung bình",
        4 => "Cao",
        5 => "Nghiêm trọng",
        0 => "Chưa phân loại",
        null => "Chưa rõ mức độ",
        _ => $"Mức Windows {severityId}"
    };

    private static string? ReadString(JsonElement root, string name) =>
        root.TryGetProperty(name, out var value) && value.ValueKind == JsonValueKind.String
            ? value.GetString() : null;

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
            ? value : null;
    }

    private static IReadOnlyList<string> ReadStringArray(JsonElement root, string name)
    {
        if (!root.TryGetProperty(name, out var value) || value.ValueKind != JsonValueKind.Array)
            return Array.Empty<string>();
        return value.EnumerateArray()
            .Where(x => x.ValueKind == JsonValueKind.String)
            .Select(x => x.GetString() ?? "")
            .Where(x => x.Length > 0)
            .Take(12)
            .ToArray();
    }
}
