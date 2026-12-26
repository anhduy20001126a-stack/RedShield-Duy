using System.Diagnostics;
using System.Security.Principal;

namespace RedShield.Desktop.Services;

public sealed record DefenderItemResult(string Target, int ExitCode, string Output)
{
    public bool RemediationDisabled { get; init; }

    public string Verdict => ExitCode switch
    {
        0 when RemediationDisabled => "Kiểm tra không áp dụng hành động xử lý. Defender không trả mã phát hiện chưa xử lý; vẫn cần xem nội dung kết quả.",
        0 => "Lệnh Defender hoàn tất với mã 0; cần đối chiếu Protection History để xác nhận phát hiện và hành động xử lý.",
        2 when RemediationDisabled => "Defender báo phát hiện chưa xử lý hoặc lỗi quét. Do chế độ kiểm tra an toàn, Defender không áp dụng hành động xử lý; tệp vẫn ở trong kho cách ly.",
        2 => "Defender trả mã 2: có thể có phát hiện chưa xử lý, cần thao tác bổ sung hoặc lỗi quét.",
        _ => $"Lệnh Defender kết thúc với mã {ExitCode}."
    };
}

public sealed record DefenderScanReport(bool IsQuickScan, IReadOnlyList<DefenderItemResult> Items, TimeSpan Duration)
{
    public bool IsFullScan { get; init; }
    public int SuccessLike => Items.Count(x => x.ExitCode == 0);
    public int NeedsReview => Items.Count(x => x.ExitCode != 0);
}

public sealed record ScanUpdate(string Message, int Completed, int Total, bool IsIndeterminate = false);

/// <summary>
/// Thin integration layer for Microsoft Defender's MpCmdRun utility.
/// It never deletes files or replaces the Windows antivirus engine.
/// Cancellation terminates the active MpCmdRun process tree.
/// </summary>
public sealed class DefenderService
{
    public string? FindMpCmdRun()
    {
        var programData = Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData);
        var platformRoot = Path.Combine(programData, "Microsoft", "Windows Defender", "Platform");
        if (Directory.Exists(platformRoot))
        {
            var candidates = Directory.GetDirectories(platformRoot)
                .Select(d => Path.Combine(d, "MpCmdRun.exe"))
                .Where(File.Exists)
                .OrderByDescending(File.GetLastWriteTimeUtc)
                .ToList();
            if (candidates.Count > 0) return candidates[0];
        }

        var programFiles = Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles);
        var fallback = Path.Combine(programFiles, "Windows Defender", "MpCmdRun.exe");
        return File.Exists(fallback) ? fallback : null;
    }

    public async Task<DefenderScanReport> RunQuickScanAsync(
        IProgress<ScanUpdate>? progress = null,
        CancellationToken cancellationToken = default)
    {
        var started = DateTime.UtcNow;
        var exe = FindMpCmdRun() ?? throw new FileNotFoundException("Không tìm thấy MpCmdRun.exe của Microsoft Defender.");
        progress?.Report(new ScanUpdate("Microsoft Defender đang thực hiện quét nhanh…", 0, 0, true));
        var result = await RunOneAsync(exe, null, "1", cancellationToken);
        progress?.Report(new ScanUpdate("Đã kết thúc lệnh quét nhanh.", 1, 1));
        return new DefenderScanReport(true, new[] { result }, DateTime.UtcNow - started);
    }

    public async Task<DefenderScanReport> RunFullScanAsync(
        IProgress<ScanUpdate>? progress = null,
        CancellationToken cancellationToken = default)
    {
        var started = DateTime.UtcNow;
        var exe = FindMpCmdRun() ?? throw new FileNotFoundException("Không tìm thấy MpCmdRun.exe của Microsoft Defender.");
        progress?.Report(new ScanUpdate("Microsoft Defender đang thực hiện quét toàn bộ. Tác vụ có thể mất nhiều thời gian…", 0, 0, true));
        var result = await RunOneAsync(exe, null, "2", cancellationToken);
        progress?.Report(new ScanUpdate("Đã kết thúc lệnh quét toàn bộ.", 1, 1));
        return new DefenderScanReport(false, new[] { result }, DateTime.UtcNow - started) { IsFullScan = true };
    }

    public async Task<DefenderScanReport> RunCustomScanAsync(
        IReadOnlyList<string> targets,
        IProgress<ScanUpdate>? progress = null,
        CancellationToken cancellationToken = default,
        bool disableRemediation = false)
    {
        if (targets.Count == 0) throw new ArgumentException("Chưa chọn tệp hoặc thư mục để quét.", nameof(targets));
        var exe = FindMpCmdRun() ?? throw new FileNotFoundException("Không tìm thấy MpCmdRun.exe của Microsoft Defender.");
        var started = DateTime.UtcNow;
        var results = new List<DefenderItemResult>();
        for (var i = 0; i < targets.Count; i++)
        {
            cancellationToken.ThrowIfCancellationRequested();
            var target = Path.GetFullPath(targets[i]);
            progress?.Report(new ScanUpdate($"Defender đang quét: {target}", i, targets.Count));
            results.Add(await RunOneAsync(exe, target, "3", cancellationToken, disableRemediation));
            progress?.Report(new ScanUpdate($"Đã xử lý {i + 1}/{targets.Count} mục.", i + 1, targets.Count));
        }
        return new DefenderScanReport(false, results, DateTime.UtcNow - started);
    }

    private static async Task RequestOfficialScanCancellationAsync(string exe)
    {
        bool isElevated;
        using (var identity = WindowsIdentity.GetCurrent())
        {
            var principal = new WindowsPrincipal(identity);
            isElevated = principal.IsInRole(WindowsBuiltInRole.Administrator);
        }

        var start = new ProcessStartInfo
        {
            FileName = exe,
            Arguments = "-Scan -Cancel",
            WorkingDirectory = Path.GetDirectoryName(exe) ?? AppContext.BaseDirectory,
            UseShellExecute = !isElevated,
            Verb = isElevated ? string.Empty : "runas",
            CreateNoWindow = true,
            WindowStyle = ProcessWindowStyle.Hidden,
            RedirectStandardOutput = isElevated,
            RedirectStandardError = isElevated
        };

        Process cancelProcess;
        try
        {
            cancelProcess = Process.Start(start)
                ?? throw new InvalidOperationException("Windows không khởi chạy được lệnh dừng Microsoft Defender.");
        }
        catch (System.ComponentModel.Win32Exception ex) when (ex.NativeErrorCode == 1223)
        {
            throw new InvalidOperationException(
                "Bạn đã từ chối quyền quản trị. Microsoft Defender chưa xác nhận dừng; hãy kiểm tra Windows Security.",
                ex);
        }
        using var cancel = cancelProcess;

        Task<string>? stdout = isElevated ? cancel.StandardOutput.ReadToEndAsync() : null;
        Task<string>? stderr = isElevated ? cancel.StandardError.ReadToEndAsync() : null;
        using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(30));
        try
        {
            await cancel.WaitForExitAsync(timeout.Token);
        }
        catch (OperationCanceledException)
        {
            try { if (!cancel.HasExited) cancel.Kill(entireProcessTree: true); }
            catch (InvalidOperationException) { }
            throw new TimeoutException("Microsoft Defender không phản hồi lệnh dừng trong 30 giây.");
        }

        var output = string.Empty;
        if (stdout is not null && stderr is not null)
            output = string.Join(Environment.NewLine,
                new[] { await stdout, await stderr }.Where(x => !string.IsNullOrWhiteSpace(x)));

        if (cancel.ExitCode != 0)
        {
            var detail = string.IsNullOrWhiteSpace(output)
                ? "MpCmdRun trả mã " + cancel.ExitCode + "."
                : output.Trim();
            throw new InvalidOperationException(
                "Microsoft Defender không chấp nhận yêu cầu dừng. " + detail);
        }
    }

    private static async Task<DefenderItemResult> RunOneAsync(
        string exe, string? target, string scanType, CancellationToken cancellationToken, bool disableRemediation = false)
    {
        var start = new ProcessStartInfo
        {
            FileName = exe,
            UseShellExecute = false,
            CreateNoWindow = true,
            RedirectStandardOutput = true,
            RedirectStandardError = true
        };
        start.ArgumentList.Add("-Scan");
        start.ArgumentList.Add("-ScanType");
        start.ArgumentList.Add(scanType);
        if (scanType == "3" && target is not null)
        {
            start.ArgumentList.Add("-File");
            start.ArgumentList.Add(target);
        }
        if (disableRemediation)
            start.ArgumentList.Add("-DisableRemediation");

        using var process = new Process { StartInfo = start };
        if (!process.Start()) throw new InvalidOperationException("Windows không khởi chạy được Microsoft Defender.");

        // Drain both streams independently; do not bind stream reads to the cancellation
        // token, otherwise cancellation can abandon redirected output pipes.
        var stdoutTask = process.StandardOutput.ReadToEndAsync();
        var stderrTask = process.StandardError.ReadToEndAsync();

        try
        {
            await process.WaitForExitAsync(cancellationToken);
        }
        catch (OperationCanceledException)
        {
            if (scanType is "1" or "2")
            {
                // MpCmdRun documents -Scan -Cancel for active quick/full scans.
                // Run elevated when the desktop process is not already elevated.
                await RequestOfficialScanCancellationAsync(exe);

                using var stopWait = new CancellationTokenSource(TimeSpan.FromSeconds(25));
                try
                {
                    await process.WaitForExitAsync(stopWait.Token);
                }
                catch (OperationCanceledException)
                {
                    try { if (!process.HasExited) process.Kill(entireProcessTree: true); }
                    catch (InvalidOperationException) { }
                    catch (System.ComponentModel.Win32Exception) { }
                    await process.WaitForExitAsync(CancellationToken.None);
                }

                try { await Task.WhenAll(stdoutTask, stderrTask); }
                catch (IOException) { }
                throw;
            }

            // Microsoft documents -Cancel for quick/full scans, not custom path scans.
            // Stop the current client process, but never claim the Defender service confirmed a stop.
            try
            {
                if (!process.HasExited) process.Kill(entireProcessTree: true);
            }
            catch (InvalidOperationException) { }
            catch (System.ComponentModel.Win32Exception) { }
            try { await process.WaitForExitAsync(CancellationToken.None); }
            catch (InvalidOperationException) { }
            try { await Task.WhenAll(stdoutTask, stderrTask); }
            catch (IOException) { }

            throw new InvalidOperationException(
                "Đã kết thúc tiến trình quét tệp do ứng dụng khởi chạy, nhưng Microsoft Defender không cung cấp xác nhận hủy cho custom scan qua MpCmdRun. Hãy mở Windows Security để xác nhận trạng thái quét.",
                new OperationCanceledException(cancellationToken));
        }

        var stdout = await stdoutTask;
        var stderr = await stderrTask;
        var output = string.Join(Environment.NewLine,
            new[] { stdout.Trim(), stderr.Trim() }.Where(s => !string.IsNullOrWhiteSpace(s)));

        return new DefenderItemResult(target ?? (scanType == "2" ? "Quét toàn bộ hệ thống" : "Quét nhanh hệ thống"),
            process.ExitCode, output)
        {
            RemediationDisabled = disableRemediation
        };
    }
}
