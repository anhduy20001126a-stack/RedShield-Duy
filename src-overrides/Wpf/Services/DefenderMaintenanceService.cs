using System.Diagnostics;

namespace RedShield.Desktop.Services;

/// <summary>
/// Requests a Microsoft Defender security-intelligence update through MpCmdRun.
/// It does not download or distribute signature files independently.
/// </summary>
public sealed class DefenderMaintenanceService
{
    private readonly DefenderService _defender = new();

    public async Task<DefenderItemResult> UpdateSignaturesAsync(CancellationToken cancellationToken = default)
    {
        var executable = _defender.FindMpCmdRun()
            ?? throw new FileNotFoundException("Không tìm thấy MpCmdRun.exe của Microsoft Defender.");

        var startInfo = new ProcessStartInfo
        {
            FileName = executable,
            UseShellExecute = false,
            CreateNoWindow = true,
            RedirectStandardOutput = true,
            RedirectStandardError = true
        };
        startInfo.ArgumentList.Add("-SignatureUpdate");

        using var process = new Process { StartInfo = startInfo };
        if (!process.Start())
            throw new InvalidOperationException("Windows không khởi chạy được tác vụ cập nhật Microsoft Defender.");

        var stdoutTask = process.StandardOutput.ReadToEndAsync(cancellationToken);
        var stderrTask = process.StandardError.ReadToEndAsync(cancellationToken);

        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
        timeout.CancelAfter(TimeSpan.FromMinutes(3));
        try
        {
            await process.WaitForExitAsync(timeout.Token);
        }
        catch (OperationCanceledException) when (!cancellationToken.IsCancellationRequested)
        {
            try { process.Kill(entireProcessTree: true); } catch { }
            throw new TimeoutException("Microsoft Defender chưa hoàn tất cập nhật sau 3 phút.");
        }

        var stdout = await stdoutTask;
        var stderr = await stderrTask;
        var output = string.Join(Environment.NewLine,
            new[] { stdout.Trim(), stderr.Trim() }.Where(x => !string.IsNullOrWhiteSpace(x)));

        return new DefenderItemResult("Cập nhật dữ liệu nhận diện Microsoft Defender", process.ExitCode, output);
    }
}
