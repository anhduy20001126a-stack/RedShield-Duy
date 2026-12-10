using Microsoft.Win32;
using RedShield.Desktop.Services;
using System.Runtime.InteropServices;
using System.Security;

namespace RedShield.Desktop.Services;

public sealed record DriveHealthInfo(
    string Name,
    string VolumeLabel,
    long TotalBytes,
    long FreeBytes,
    double FreePercent)
{
    public string DisplayText =>
        $"{Name}  ·  {VolumeLabel}  ·  còn trống {FormatBytes(FreeBytes)} / {FormatBytes(TotalBytes)} ({FreePercent:F0}%)";

    private static string FormatBytes(long bytes) =>
        bytes < 1024L * 1024 * 1024
            ? $"{bytes / 1024d / 1024:F1} MB"
            : $"{bytes / 1024d / 1024 / 1024:F1} GB";
}

public sealed record PcHardwareSnapshot(
    string ComputerName,
    string WindowsEdition,
    string WindowsVersion,
    string Architecture,
    string CpuName,
    string GpuName,
    int LogicalProcessors,
    ulong TotalRamBytes,
    ulong AvailableRamBytes,
    IReadOnlyList<DriveHealthInfo> Drives,
    int StartupEntryCount,
    TimeSpan Uptime);

public sealed record PcHealthIssue(
    string Severity,
    string Title,
    string Detail,
    string Recommendation);

public sealed record PcHealthAssessment(
    DateTimeOffset AssessedAtUtc,
    int Score,
    string Grade,
    PcHardwareSnapshot Hardware,
    ulong MemoryLoadPercent,
    bool DefenderReadable,
    bool DefenderRealTimeEnabled,
    bool FirewallEnabled,
    int ActiveDefenderThreats,
    IReadOnlyList<PcHealthIssue> Issues,
    string Disclaimer);

/// <summary>
/// Reads Windows hardware/OS/storage metadata and scores observable maintenance/security posture.
/// The score is an explainable health checklist, not a synthetic performance benchmark.
/// </summary>
public sealed class PcDiagnosticsService
{
    private readonly SecurityHealthService _security = new();
    private const string CurrentVersionKey = @"SOFTWARE\Microsoft\Windows NT\CurrentVersion";
    private const string CpuKey = @"HARDWARE\DESCRIPTION\System\CentralProcessor\0";

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Auto)]
    private struct MemoryStatusEx
    {
        public uint Length;
        public uint MemoryLoad;
        public ulong TotalPhysical;
        public ulong AvailablePhysical;
        public ulong TotalPageFile;
        public ulong AvailablePageFile;
        public ulong TotalVirtual;
        public ulong AvailableVirtual;
        public ulong AvailableExtendedVirtual;
    }

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool GlobalMemoryStatusEx(ref MemoryStatusEx buffer);

    public PcHardwareSnapshot ReadHardwareSnapshot()
    {
        if (!OperatingSystem.IsWindows())
            throw new PlatformNotSupportedException("PC Center chỉ hỗ trợ Windows.");

        var memory = new MemoryStatusEx { Length = (uint)Marshal.SizeOf<MemoryStatusEx>() };
        if (!GlobalMemoryStatusEx(ref memory))
            throw new InvalidOperationException("Windows không trả về được thông tin bộ nhớ vật lý.");

        var (edition, version) = ReadWindowsVersion();
        var cpu = ReadCpuName();
        var drives = new List<DriveHealthInfo>();

        foreach (var drive in DriveInfo.GetDrives())
        {
            try
            {
                if (!drive.IsReady || drive.DriveType != DriveType.Fixed) continue;
                var total = drive.TotalSize;
                var free = drive.AvailableFreeSpace;
                if (total <= 0) continue;
                drives.Add(new DriveHealthInfo(
                    drive.Name,
                    string.IsNullOrWhiteSpace(drive.VolumeLabel) ? "Ổ đĩa cục bộ" : drive.VolumeLabel,
                    total,
                    free,
                    Math.Clamp(free * 100d / total, 0, 100)));
            }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
            catch (SecurityException) { }
        }

        var uptimeMilliseconds = Environment.TickCount64;
        return new PcHardwareSnapshot(
            Environment.MachineName,
            edition,
            version,
            $"{RuntimeInformation.OSArchitecture} · {RuntimeInformation.ProcessArchitecture}",
            cpu,
            ReadGpuNames(),
            Environment.ProcessorCount,
            memory.TotalPhysical,
            memory.AvailablePhysical,
            drives.OrderBy(x => x.Name, StringComparer.OrdinalIgnoreCase).ToArray(),
            CountStartupEntries(),
            TimeSpan.FromMilliseconds(Math.Max(0, uptimeMilliseconds)));
    }

    public async Task<PcHealthAssessment> RunFullAssessmentAsync(CancellationToken cancellationToken = default)
    {
        var hardware = await Task.Run(ReadHardwareSnapshot, cancellationToken);
        SecurityHealthSnapshot? security = null;
        ThreatDetectionSnapshot? threats = null;
        var issues = new List<PcHealthIssue>();
        var score = 100;

        try { security = await _security.GetSnapshotAsync(cancellationToken); }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            issues.Add(new PcHealthIssue(
                "warning", "Không đọc được Windows Security",
                "Không thể xác minh đầy đủ trạng thái Defender/Firewall: " + ex.Message,
                "Mở Windows Security để kiểm tra thủ công. Không xem việc không đọc được dữ liệu là máy tính đã sạch."));
            score -= 15;
        }

        try
        {
            var threatService = new ThreatDetectionService();
            threats = await threatService.GetRecentDetectionsAsync(cancellationToken);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            issues.Add(new PcHealthIssue(
                "info", "Không đọc được lịch sử phát hiện",
                ex.Message,
                "Mở Windows Security → Virus & threat protection → Protection history để xác minh."));
        }

        var memoryLoad = hardware.TotalRamBytes == 0
            ? 0UL
            : (ulong)Math.Clamp((hardware.TotalRamBytes - hardware.AvailableRamBytes) * 100d / hardware.TotalRamBytes, 0, 100);

        if (memoryLoad >= 92)
        {
            score -= 15;
            issues.Add(new PcHealthIssue(
                "warning", "Bộ nhớ RAM đang gần đầy",
                $"Mức sử dụng RAM hiện tại khoảng {memoryLoad}%. Tình trạng này có thể làm máy phản hồi chậm.",
                "Mở Trình quản lý tác vụ, sắp xếp theo Memory và đóng ứng dụng không cần thiết. Không kết thúc tiến trình hệ thống."));
        }
        else if (memoryLoad >= 82)
        {
            score -= 8;
            issues.Add(new PcHealthIssue(
                "info", "RAM đang được sử dụng nhiều",
                $"Mức sử dụng RAM hiện tại khoảng {memoryLoad}%.",
                "Kiểm tra ứng dụng nền và tab trình duyệt đang mở; cân nhắc nâng RAM nếu tình trạng thường xuyên xảy ra."));
        }

        foreach (var drive in hardware.Drives)
        {
            if (drive.FreePercent < 5)
            {
                score -= 18;
                issues.Add(new PcHealthIssue(
                    "critical", $"Ổ {drive.Name} gần hết dung lượng",
                    $"Chỉ còn {drive.FreePercent:F1}% dung lượng trống ({FormatBytes(drive.FreeBytes)}).",
                    "Dùng Storage Settings/Storage Sense để xem dung lượng theo danh mục. Sao lưu dữ liệu trước khi xóa tệp cá nhân."));
            }
            else if (drive.FreePercent < 12)
            {
                score -= 10;
                issues.Add(new PcHealthIssue(
                    "warning", $"Dung lượng ổ {drive.Name} thấp",
                    $"Chỉ còn {drive.FreePercent:F1}% dung lượng trống.",
                    "Kiểm tra thư mục Downloads, Recycle Bin và ứng dụng chiếm nhiều dung lượng. Không xóa tài liệu chỉ dựa trên gợi ý tự động."));
            }
            else if (drive.FreePercent < 20)
            {
                score -= 4;
                issues.Add(new PcHealthIssue(
                    "info", $"Nên giải phóng thêm dung lượng ổ {drive.Name}",
                    $"Dung lượng trống còn {drive.FreePercent:F1}%.",
                    "Xem lại các tệp lớn và cache có thể tái tạo."));
            }
        }

        var defenderReadable = security is not null;
        var realTime = security?.RealTimeProtectionEnabled == true;
        var firewall = security?.FirewallEnabled == true;
        if (security is not null)
        {
            if (!security.DefenderActive)
            {
                score -= 20;
                issues.Add(new PcHealthIssue(
                    "warning", "Microsoft Defender không ở chế độ bảo vệ chủ động",
                    "Có thể một antivirus khác đang là nhà cung cấp bảo vệ chính, hoặc Defender không hoạt động.",
                    "Kiểm tra Windows Security → Virus & threat protection → Manage providers. Tránh bật hai antivirus thời gian thực xung đột."));
            }
            else if (security.RealTimeProtectionEnabled != true)
            {
                score -= 25;
                issues.Add(new PcHealthIssue(
                    "critical", "Bảo vệ thời gian thực chưa bật",
                    "RED SHIELD không xác minh được Real-time Protection đang hoạt động.",
                    "Mở Windows Security → Virus & threat protection → Manage settings và kiểm tra Real-time protection."));
            }

            if (security.FirewallEnabled == false)
            {
                score -= 15;
                issues.Add(new PcHealthIssue(
                    "warning", "Windows Firewall có hồ sơ đang tắt",
                    security.FirewallSummary,
                    "Mở Windows Security → Firewall & network protection và bật Firewall cho mạng đang sử dụng."));
            }

            if (security.SignatureLastUpdatedUtc is { } signature &&
                DateTimeOffset.UtcNow - signature > TimeSpan.FromDays(7))
            {
                score -= 5;
                issues.Add(new PcHealthIssue(
                    "info", "Dữ liệu nhận diện Defender đã cũ",
                    $"Lần cập nhật gần nhất: {signature.ToLocalTime():dd/MM/yyyy HH:mm}.",
                    "Chạy cập nhật security intelligence trong Windows Security hoặc RED SHIELD Security Center."));
            }
        }

        var activeThreats = threats?.Detections.Count(x => x.IsActive == true) ?? 0;
        if (activeThreats > 0)
        {
            score -= Math.Min(35, activeThreats * 18);
            issues.Add(new PcHealthIssue(
                "critical", "Microsoft Defender ghi nhận mối đe dọa còn hoạt động",
                $"Có {activeThreats} bản ghi đang hoạt động theo lịch sử Defender.",
                "Mở Protection history, xác minh tên phát hiện và hoàn tất hành động được Defender đề xuất. Không chỉ xóa tệp thủ công."));
        }

        if (hardware.StartupEntryCount > 18)
        {
            score -= 3;
            issues.Add(new PcHealthIssue(
                "info", "Có nhiều mục tự khởi động",
                $"Đếm được {hardware.StartupEntryCount} mục Registry Run/Startup.",
                "Mở Task Manager → Startup apps, tắt ứng dụng không cần thiết mà bạn nhận diện được. Không tắt driver hoặc thành phần bảo mật."));
        }

        score = Math.Clamp(score, 0, 100);
        var grade = score switch
        {
            >= 90 => "Rất tốt",
            >= 80 => "Tốt",
            >= 65 => "Cần tối ưu",
            >= 45 => "Cần khắc phục",
            _ => "Cần kiểm tra ngay"
        };

        if (issues.Count == 0)
        {
            issues.Add(new PcHealthIssue(
                "success", "Không thấy vấn đề nổi bật trong các hạng mục đã kiểm tra",
                "Các thông số đọc được đang nằm trong ngưỡng theo quy tắc kiểm tra của RED SHIELD.",
                "Giữ Windows và security intelligence được cập nhật; tiếp tục theo dõi định kỳ."));
        }

        return new PcHealthAssessment(
            DateTimeOffset.UtcNow,
            score,
            grade,
            hardware,
            memoryLoad,
            defenderReadable,
            realTime,
            firewall,
            activeThreats,
            issues,
            "Điểm PC Health là điểm checklist minh bạch từ thông số phần cứng, dung lượng, bộ nhớ và trạng thái Windows Security; không phải benchmark tốc độ, chứng nhận máy sạch hay kết quả kiểm tra mọi driver/firmware.");
    }

    private static (string Edition, string Version) ReadWindowsVersion()
    {
        try
        {
            using var key = Registry.LocalMachine.OpenSubKey(CurrentVersionKey);
            var product = key?.GetValue("ProductName") as string ?? "Windows";
            var display = key?.GetValue("DisplayVersion") as string;
            var build = key?.GetValue("CurrentBuildNumber") as string;
            var version = string.Join(" · ", new[] { display, string.IsNullOrWhiteSpace(build) ? null : "Build " + build }
                .Where(x => !string.IsNullOrWhiteSpace(x)));
            return (product, string.IsNullOrWhiteSpace(version) ? "Không xác định" : version);
        }
        catch (Exception ex) when (ex is SecurityException or UnauthorizedAccessException)
        {
            return ("Windows", "Không đọc được phiên bản");
        }
    }

    private static string ReadGpuNames()
    {
        var found = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        try
        {
            using var videoRoot = Registry.LocalMachine.OpenSubKey(
                @"SYSTEM\CurrentControlSet\Control\Video");
            if (videoRoot is not null)
            {
                foreach (var adapter in videoRoot.GetSubKeyNames())
                {
                    using var adapterKey = videoRoot.OpenSubKey(adapter);
                    if (adapterKey is null) continue;
                    foreach (var instance in adapterKey.GetSubKeyNames())
                    {
                        using var instanceKey = adapterKey.OpenSubKey(instance);
                        if (instanceKey is null) continue;
                        var name = instanceKey.GetValue("DriverDesc") as string
                            ?? instanceKey.GetValue("HardwareInformation.AdapterString") as string;
                        if (!string.IsNullOrWhiteSpace(name) &&
                            !name.Contains("Microsoft Basic Display", StringComparison.OrdinalIgnoreCase))
                            found.Add(name.Trim());
                    }
                }
            }
        }
        catch (Exception ex) when (ex is SecurityException or UnauthorizedAccessException or IOException) { }

        return found.Count == 0
            ? "Không đọc được tên GPU từ Registry"
            : string.Join(" · ", found.Take(3));
    }

    private static string ReadCpuName()
    {
        try
        {
            using var key = Registry.LocalMachine.OpenSubKey(CpuKey);
            return key?.GetValue("ProcessorNameString") as string ?? "Không đọc được tên CPU";
        }
        catch (Exception ex) when (ex is SecurityException or UnauthorizedAccessException)
        {
            return "Không đọc được tên CPU";
        }
    }

    private static int CountStartupEntries()
    {
        var count = 0;
        var locations = new[]
        {
            (Registry.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\Run"),
            (Registry.LocalMachine, @"Software\Microsoft\Windows\CurrentVersion\Run"),
            (Registry.LocalMachine, @"Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run")
        };

        foreach (var (hive, path) in locations)
        {
            try
            {
                using var key = hive.OpenSubKey(path);
                count += key?.ValueCount ?? 0;
            }
            catch (Exception ex) when (ex is SecurityException or UnauthorizedAccessException) { }
        }

        try
        {
            var startup = Environment.GetFolderPath(Environment.SpecialFolder.Startup);
            if (Directory.Exists(startup))
                count += Directory.EnumerateFileSystemEntries(startup).Take(100).Count();
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException) { }

        return count;
    }

    private static string FormatBytes(long bytes) =>
        FormatBytes((ulong)Math.Max(0, bytes));

    private static string FormatBytes(ulong bytes) =>
        bytes < 1024UL * 1024 * 1024
            ? $"{bytes / 1024d / 1024:F1} MB"
            : $"{bytes / 1024d / 1024 / 1024:F1} GB";
}
