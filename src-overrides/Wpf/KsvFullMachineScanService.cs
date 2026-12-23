using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;

namespace RedShield.Desktop;

public sealed class KsvOfficeFinding
{
    public string Path { get; set; } = string.Empty;
    public bool HasVBA { get; set; }
    public bool HasXLMMacro { get; set; }
    public bool HasActiveX { get; set; }
    public bool HasCustomUI { get; set; }
    public bool HasSignature { get; set; }
    public bool HasOLE { get; set; }
    public string Error { get; set; } = string.Empty;
    public string Description => string.Join(", ", new[]
    {
        HasVBA ? "VBA" : null,
        HasXLMMacro ? "XLM" : null,
        HasActiveX ? "ActiveX" : null,
        HasCustomUI ? "Custom UI" : null,
        HasSignature ? "chữ ký" : null,
        HasOLE ? "OLE" : null
    }.Where(x => !string.IsNullOrWhiteSpace(x)));
}

public sealed class KsvOfficeScanEnvelope
{
    public int Scanned { get; set; }
    public List<KsvOfficeFinding> Findings { get; set; } = new();
    public bool EnumerationLimitReached { get; set; }
    public int EnumerationLimit { get; set; }
}

public sealed class KsvOfficeCleanSummary
{
    public int Cleaned { get; set; }
    public int Failed { get; set; }
    public int SkippedXLM { get; set; }
    public int SkippedOLE { get; set; }
    public int OriginalsDeleted { get; set; }
    public int OriginalsRetained { get; set; }
    public int Warnings { get; set; }
}

public sealed class KsvOfficeCleanEnvelope
{
    public List<KsvOfficeFinding> Items { get; set; } = new();
    public KsvOfficeCleanSummary Summary { get; set; } = new();
}

/// <summary>
/// Enumerates supported Office Open XML files on fixed/removable drives and
/// delegates inspection/cleaning to the existing audited Office Engine.
/// </summary>
public sealed class KsvFullMachineScanService
{
    private const int MaxOfficeFilesPerRun = 250_000;
    private sealed record OfficeEnumerationResult(List<string> Files, bool LimitReached);

    private static readonly HashSet<string> OfficeExtensions = new(StringComparer.OrdinalIgnoreCase)
    {
        ".docm", ".dotm", ".docx", ".xlsx", ".xlsm", ".xltm",
        ".pptx", ".pptm", ".potm", ".ppsx", ".ppsm"
    };

    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        PropertyNameCaseInsensitive = true
    };


    public async Task<string> RunDefenderFullScanAsync(IProgress<string>? progress, CancellationToken cancellationToken)
    {
        if (cancellationToken.IsCancellationRequested)
            throw new InvalidOperationException("Yêu cầu dừng đến trước khi helper Defender được khởi chạy; chưa có lượt Defender nào bắt đầu.");

        var tempRoot = System.IO.Path.Combine(System.IO.Path.GetTempPath(), "KhangSinhVirus");
        Directory.CreateDirectory(tempRoot);
        var runId = Guid.NewGuid().ToString("N");
        var scriptPath = System.IO.Path.Combine(tempRoot, "defender-full-scan-" + runId + ".ps1");
        var resultPath = System.IO.Path.Combine(tempRoot, "defender-full-scan-" + runId + ".result");
        var cancelPath = System.IO.Path.Combine(tempRoot, "defender-full-scan-" + runId + ".cancel");

        var script = """
param([string]$ResultPath, [string]$CancelPath)
$ErrorActionPreference = "Stop"
$started = Get-Date
$scanJob = $null
try {
    Import-Module Defender -ErrorAction Stop
    # Run as a PowerShell job so this elevated helper can keep listening for the Stop button.
    $scanJob = Start-MpScan -ScanType FullScan -AsJob
    $deadline = (Get-Date).AddHours(12)

    while ((Get-Date) -lt $deadline) {
        if (Test-Path -LiteralPath $CancelPath) {
            $platformRoot = Join-Path $env:ProgramData "Microsoft\Windows Defender\Platform"
            $mpCmdRun = $null
            if (Test-Path -LiteralPath $platformRoot) {
                $mpCmdRun = Get-ChildItem -LiteralPath $platformRoot -Directory -ErrorAction SilentlyContinue |
                    Sort-Object LastWriteTime -Descending |
                    ForEach-Object { Join-Path $_.FullName "MpCmdRun.exe" } |
                    Where-Object { Test-Path -LiteralPath $_ } |
                    Select-Object -First 1
            }
            if (-not $mpCmdRun) {
                $fallback = Join-Path $env:ProgramFiles "Windows Defender\MpCmdRun.exe"
                if (Test-Path -LiteralPath $fallback) { $mpCmdRun = $fallback }
            }
            if (-not $mpCmdRun) { throw "Không tìm thấy MpCmdRun.exe để gửi lệnh dừng Microsoft Defender." }

            $cancelOutput = (& $mpCmdRun -Scan -Cancel 2>&1 | Out-String).Trim()
            $cancelExit = $LASTEXITCODE
            if ($cancelExit -ne 0 -and $cancelOutput -notmatch "No on-going quick or full scan found") {
                throw ("Microsoft Defender không xác nhận lệnh dừng. " + $cancelOutput)
            }

            $stopDeadline = (Get-Date).AddSeconds(45)
            $stopEvent = $null
            while ((Get-Date) -lt $stopDeadline -and $null -eq $stopEvent) {
                $stopEvent = Get-WinEvent -FilterHashtable @{
                    LogName = "Microsoft-Windows-Windows Defender/Operational"
                    Id = 1002
                    StartTime = $started
                } -MaxEvents 1 -ErrorAction SilentlyContinue
                if ($null -eq $stopEvent) { Start-Sleep -Seconds 1 }
            }

            if ($null -ne $stopEvent) {
                [System.IO.File]::WriteAllText($ResultPath, ("cancelled|{0}|{1}" -f $cancelExit, $cancelOutput))
                if ($null -ne $scanJob) { Remove-Job -Job $scanJob -Force -ErrorAction SilentlyContinue }
                exit 4
            }

            # If the scan finished just before the cancel command arrived, report completion
            # instead of claiming it was cancelled. Otherwise, failure to observe Event 1002
            # means the application cannot truthfully confirm that Defender stopped.
            $completedEvent = Get-WinEvent -FilterHashtable @{
                LogName = "Microsoft-Windows-Windows Defender/Operational"
                Id = 1001
                StartTime = $started
            } -MaxEvents 1 -ErrorAction SilentlyContinue
            $latestStatus = Get-MpComputerStatus -ErrorAction SilentlyContinue
            $latestFullScanEnd = $null
            if ($null -ne $latestStatus) { $latestFullScanEnd = $latestStatus.FullScanEndTime }
            $scanCompleted = ($null -ne $completedEvent) -or
                ($null -ne $latestFullScanEnd -and [datetime]$latestFullScanEnd -ge $started)
            if ($scanCompleted) {
                $threats = @(Get-WinEvent -FilterHashtable @{
                    LogName = "Microsoft-Windows-Windows Defender/Operational"
                    Id = 1116
                    StartTime = $started
                } -ErrorAction SilentlyContinue).Count
                [System.IO.File]::WriteAllText($ResultPath, ("completed|{0}" -f $threats))
                if ($null -ne $scanJob) { Remove-Job -Job $scanJob -Force -ErrorAction SilentlyContinue }
                exit 0
            }

            throw ("Đã gửi lệnh hủy Microsoft Defender nhưng không nhận được sự kiện xác nhận dừng (1002). Mã lệnh: {0}. {1}" -f $cancelExit, $cancelOutput)
        }

        $completed = Get-WinEvent -FilterHashtable @{
            LogName = "Microsoft-Windows-Windows Defender/Operational"
            Id = 1001
            StartTime = $started
        } -MaxEvents 1 -ErrorAction SilentlyContinue
        $status = Get-MpComputerStatus -ErrorAction SilentlyContinue
        $fullScanEnd = $null
        if ($null -ne $status) { $fullScanEnd = $status.FullScanEndTime }
        $statusCompleted = ($null -ne $fullScanEnd -and [datetime]$fullScanEnd -ge $started)
        if ($null -ne $completed -or $statusCompleted) {
            $threats = @(Get-WinEvent -FilterHashtable @{
                LogName = "Microsoft-Windows-Windows Defender/Operational"
                Id = 1116
                StartTime = $started
            } -ErrorAction SilentlyContinue).Count
            [System.IO.File]::WriteAllText($ResultPath, ("completed|{0}" -f $threats))
            if ($null -ne $scanJob) { Remove-Job -Job $scanJob -Force -ErrorAction SilentlyContinue }
            exit 0
        }
        if ($null -ne $scanJob -and $scanJob.State -eq "Failed") {
            $jobError = ($scanJob.ChildJobs | ForEach-Object { $_.JobStateInfo.Reason.Message } | Where-Object { $_ }) -join "; "
            throw ("Lệnh Microsoft Defender Full Scan thất bại. " + $jobError)
        }
        Start-Sleep -Seconds 2
    }

    [System.IO.File]::WriteAllText($ResultPath, "timeout|0")
    exit 2
}
catch {
    [System.IO.File]::WriteAllText($ResultPath, ("error|{0}" -f $_.Exception.Message))
    exit 3
}
finally {
    if ($null -ne $scanJob -and $scanJob.State -notin @("Completed","Failed","Stopped")) {
        Remove-Job -Job $scanJob -Force -ErrorAction SilentlyContinue
    }
}
""";

        try
        {
            // Finish writing the tiny helper atomically; check cancellation before launching it.
            await File.WriteAllTextAsync(scriptPath, script, CancellationToken.None);
            if (cancellationToken.IsCancellationRequested)
                throw new InvalidOperationException("Yêu cầu dừng đến trước khi helper Defender được khởi chạy; chưa có lượt Defender nào bắt đầu.");

            var start = new ProcessStartInfo
            {
                FileName = "powershell.exe",
                UseShellExecute = true,
                Verb = "runas",
                WindowStyle = ProcessWindowStyle.Hidden
            };
            start.ArgumentList.Add("-NoProfile");
            start.ArgumentList.Add("-ExecutionPolicy");
            start.ArgumentList.Add("Bypass");
            start.ArgumentList.Add("-File");
            start.ArgumentList.Add(scriptPath);
            start.ArgumentList.Add("-ResultPath");
            start.ArgumentList.Add(resultPath);
            start.ArgumentList.Add("-CancelPath");
            start.ArgumentList.Add(cancelPath);

            using var process = Process.Start(start)
                ?? throw new InvalidOperationException("Không thể khởi chạy Microsoft Defender Full Scan.");

            while (!process.HasExited && !cancellationToken.IsCancellationRequested)
            {
                progress?.Report("Microsoft Defender đang quét toàn bộ máy. Bấm DỪNG để hủy lượt quét.");
                await Task.Delay(TimeSpan.FromSeconds(2), CancellationToken.None);
                process.Refresh();
            }

            if (cancellationToken.IsCancellationRequested && !process.HasExited)
            {
                await File.WriteAllTextAsync(cancelPath, "cancel");
                using var stopTimeout = new CancellationTokenSource(TimeSpan.FromSeconds(45));
                try
                {
                    await process.WaitForExitAsync(stopTimeout.Token);
                }
                catch (OperationCanceledException)
                {
                    try { if (!process.HasExited) process.Kill(entireProcessTree: true); } catch (InvalidOperationException) { }
                    await process.WaitForExitAsync(CancellationToken.None);
                    throw new TimeoutException("Đã gửi lệnh dừng nhưng Microsoft Defender helper không phản hồi trong 45 giây. Hãy kiểm tra Windows Security.");
                }
            }

            var result = File.Exists(resultPath)
                ? (await File.ReadAllTextAsync(resultPath, CancellationToken.None)).Trim()
                : string.Empty;

            if (result.StartsWith("cancelled|", StringComparison.OrdinalIgnoreCase))
                throw new OperationCanceledException("Microsoft Defender đã xác nhận dừng Full Scan.", cancellationToken);
            if (process.ExitCode == 0 && result.StartsWith("completed|", StringComparison.OrdinalIgnoreCase))
                return result;
            if (result.StartsWith("error|", StringComparison.OrdinalIgnoreCase))
                throw new InvalidOperationException(result[6..]);
            if (result.StartsWith("timeout|", StringComparison.OrdinalIgnoreCase))
                throw new TimeoutException("Không nhận được sự kiện hoàn tất từ Microsoft Defender trong 12 giờ. Hãy kiểm tra Windows Security.");
            throw new InvalidOperationException("Microsoft Defender không xác nhận được trạng thái hoàn tất. Hãy kiểm tra Windows Security.");
        }
        finally
        {
            try { File.Delete(scriptPath); } catch (IOException) { }
            try { File.Delete(resultPath); } catch (IOException) { }
            try { File.Delete(cancelPath); } catch (IOException) { }
        }
    }

    public async Task<KsvOfficeScanEnvelope> ScanOfficeFilesAsync(
        IProgress<string>? progress, CancellationToken cancellationToken)
    {
        var enumeration = await Task.Run(
            () => EnumerateOfficeFiles(progress, cancellationToken), cancellationToken);
        var files = enumeration.Files;
        progress?.Report(enumeration.LimitReached
            ? $"Đã thu thập {files.Count:N0} tài liệu Office; chạm giới hạn an toàn {MaxOfficeFilesPerRun:N0}. Đang kiểm tra phạm vi đã thu thập…"
            : $"Đã tìm thấy {files.Count:N0} tài liệu Office được hỗ trợ. Đang kiểm tra thành phần macro…");

        var envelope = files.Count == 0
            ? new KsvOfficeScanEnvelope()
            : await RunOfficeEngineAsync<KsvOfficeScanEnvelope>("ksv-office-scan", files, cancellationToken);
        envelope.EnumerationLimitReached = enumeration.LimitReached;
        envelope.EnumerationLimit = MaxOfficeFilesPerRun;
        return envelope;
    }

    public async Task<KsvOfficeCleanEnvelope> CreateVerifiedCleanCopiesAsync(
        IEnumerable<string> paths, CancellationToken cancellationToken)
    {
        var unique = paths.Where(File.Exists).Distinct(StringComparer.OrdinalIgnoreCase).ToList();
        if (unique.Count == 0)
            return new KsvOfficeCleanEnvelope();

        return await RunOfficeEngineAsync<KsvOfficeCleanEnvelope>("ksv-office-clean", unique, cancellationToken);
    }

    private static OfficeEnumerationResult EnumerateOfficeFiles(IProgress<string>? progress, CancellationToken token)
    {
        var result = new List<string>(capacity: 4096);
        var limitReached = false;
        var drives = DriveInfo.GetDrives()
            .Where(d => d.IsReady && (d.DriveType == DriveType.Fixed || d.DriveType == DriveType.Removable))
            .ToList();

        foreach (var drive in drives)
        {
            token.ThrowIfCancellationRequested();
            progress?.Report($"Đang rà soát tài liệu Office trên ổ {drive.Name}…");
            var pending = new Stack<string>();
            pending.Push(drive.RootDirectory.FullName);

            while (pending.Count > 0 && !limitReached)
            {
                token.ThrowIfCancellationRequested();
                var current = pending.Pop();
                if (ShouldSkipDirectory(current, drive.RootDirectory.FullName))
                    continue;

                try
                {
                    foreach (var file in Directory.EnumerateFiles(current))
                    {
                        token.ThrowIfCancellationRequested();
                        try
                        {
                            var extension = System.IO.Path.GetExtension(file);
                            if (!OfficeExtensions.Contains(extension))
                                continue;

                            var info = new FileInfo(file);
                            if (!info.Exists || info.Length <= 0 || info.Length > 250L * 1024 * 1024)
                                continue;

                            if (result.Count >= MaxOfficeFilesPerRun)
                            {
                                limitReached = true;
                                break;
                            }

                            result.Add(file);
                        }
                        catch (IOException) { }
                        catch (UnauthorizedAccessException) { }
                    }

                    if (limitReached)
                        break;

                    foreach (var directory in Directory.EnumerateDirectories(current))
                    {
                        token.ThrowIfCancellationRequested();
                        try
                        {
                            var attributes = File.GetAttributes(directory);
                            if ((attributes & FileAttributes.ReparsePoint) != 0)
                                continue;
                            if (!ShouldSkipDirectory(directory, drive.RootDirectory.FullName))
                                pending.Push(directory);
                        }
                        catch (IOException) { }
                        catch (UnauthorizedAccessException) { }
                    }
                }
                catch (IOException) { }
                catch (UnauthorizedAccessException) { }
            }

            if (limitReached)
                break;
        }

        return new OfficeEnumerationResult(result, limitReached);
    }

    private static bool ShouldSkipDirectory(string path, string driveRoot)
    {
        var name = System.IO.Path.GetFileName(System.IO.Path.TrimEndingDirectorySeparator(path));
        if (string.IsNullOrEmpty(name))
            return false;

        if (name.Equals("$Recycle.Bin", StringComparison.OrdinalIgnoreCase) ||
            name.Equals("System Volume Information", StringComparison.OrdinalIgnoreCase) ||
            name.Equals("WindowsApps", StringComparison.OrdinalIgnoreCase))
            return true;

        // Skip the Windows component store and OS binaries; user data and other
        // fixed/removable drives remain in scope.
        var normalized = path.TrimEnd(System.IO.Path.DirectorySeparatorChar, System.IO.Path.AltDirectorySeparatorChar);
        var root = driveRoot.TrimEnd(System.IO.Path.DirectorySeparatorChar, System.IO.Path.AltDirectorySeparatorChar);
        if (normalized.Equals(System.IO.Path.Combine(root, "Windows"), StringComparison.OrdinalIgnoreCase))
            return true;

        return false;
    }

    private static async Task<T> RunOfficeEngineAsync<T>(string command, List<string> paths, CancellationToken token)
    {
        var helper = LocateOfficeEngine();
        if (!File.Exists(helper))
            throw new FileNotFoundException("Không tìm thấy Office Engine đi kèm ứng dụng.", helper);

        var input = System.IO.Path.Combine(System.IO.Path.GetTempPath(), "ksv-office-" + Guid.NewGuid().ToString("N") + ".json");
        try
        {
            await File.WriteAllTextAsync(input, JsonSerializer.Serialize(paths), token);
            var start = new ProcessStartInfo
            {
                FileName = helper,
                WorkingDirectory = AppContext.BaseDirectory,
                UseShellExecute = false,
                RedirectStandardOutput = true,
                RedirectStandardError = true,
                CreateNoWindow = true
            };
            start.ArgumentList.Add(command);
            start.ArgumentList.Add(input);
            using var process = new Process { StartInfo = start };
            if (!process.Start())
                throw new InvalidOperationException("Không khởi chạy được Office Engine.");

            var stdout = process.StandardOutput.ReadToEndAsync();
            var stderr = process.StandardError.ReadToEndAsync();
            try
            {
                await process.WaitForExitAsync(token);
            }
            catch (OperationCanceledException)
            {
                try { if (!process.HasExited) process.Kill(entireProcessTree: true); }
                catch (InvalidOperationException) { }
                await process.WaitForExitAsync(CancellationToken.None);
                throw;
            }
            var output = await stdout;
            var error = await stderr;
            if (process.ExitCode != 0)
                throw new InvalidOperationException(string.IsNullOrWhiteSpace(error) ? "Office Engine trả về lỗi." : error.Trim());
            if (string.IsNullOrWhiteSpace(output))
                throw new InvalidOperationException("Office Engine không trả về kết quả quét.");

            return JsonSerializer.Deserialize<T>(output, JsonOptions)
                ?? throw new InvalidOperationException("Không đọc được kết quả từ Office Engine.");
        }
        finally
        {
            try { File.Delete(input); } catch (IOException) { }
        }
    }

    private static string LocateOfficeEngine()
    {
        var candidates = new[]
        {
            System.IO.Path.Combine(AppContext.BaseDirectory, "Tools", "RedShield.OfficeEngine.exe"),
            System.IO.Path.Combine(AppContext.BaseDirectory, "RedShield.OfficeEngine.exe")
        };
        return candidates.FirstOrDefault(File.Exists) ?? candidates[0];
    }
}
