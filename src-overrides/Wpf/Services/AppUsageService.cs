using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text.Json;

namespace RedShield.Desktop.Services;

public sealed record AppUsageRow(string Executable, string DisplayName, long Seconds);

public sealed record AppUsageSummary(
    DateOnly Today,
    long DeviceActiveSecondsToday,
    IReadOnlyList<AppUsageRow> TodayApps,
    long DeviceActiveSecondsLast7Days,
    IReadOnlyList<AppUsageRow> Last7DaysApps,
    DateTimeOffset UpdatedAtUtc);

/// <summary>
/// Samples the foreground application executable names and Windows idle time while RED SHIELD is running.
/// It does not capture window titles, keystrokes, URLs or document content.
/// </summary>
public sealed class AppUsageService : IDisposable
{
    private static readonly string DataRoot = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "RedShield", "Usage");
    private static readonly string DataPath = Path.Combine(DataRoot, "app-usage.json");
    private static readonly string LimitsPath = Path.Combine(DataRoot, "app-limits.json");
    public static AppUsageService Shared { get; } = new();
    private const int PollIntervalMilliseconds = 10_000;
    private const uint IdleThresholdMilliseconds = 120_000;

    private readonly object _sync = new();
    private readonly Timer _timer;
    private Dictionary<string, Dictionary<string, long>> _daily = new(StringComparer.Ordinal);
    private Dictionary<string, int> _dailyLimits = new(StringComparer.OrdinalIgnoreCase);
    private DateTimeOffset _lastSampleUtc;
    private DateTimeOffset _lastSaveUtc;
    private bool _started;

    [StructLayout(LayoutKind.Sequential)]
    private struct LastInputInfo
    {
        public uint Size;
        public uint Time;
    }

    [DllImport("user32.dll")]
    private static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr window, out uint processId);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool GetLastInputInfo(ref LastInputInfo info);

    [DllImport("kernel32.dll")]
    private static extern ulong GetTickCount64();

    public AppUsageService()
    {
        _timer = new Timer(_ => SampleSafely(), null, Timeout.Infinite, Timeout.Infinite);
        Load();
    }

    public void Start()
    {
        lock (_sync)
        {
            if (_started || !OperatingSystem.IsWindows()) return;
            _started = true;
            _lastSampleUtc = DateTimeOffset.UtcNow;
            _timer.Change(PollIntervalMilliseconds, PollIntervalMilliseconds);
        }
    }

    public AppUsageSummary GetSummary(int days = 7)
    {
        days = Math.Clamp(days, 1, 30);
        lock (_sync)
        {
            var today = DateOnly.FromDateTime(DateTime.Now);
            var start = today.AddDays(-(days - 1));
            var todayKey = today.ToString("yyyy-MM-dd");
            var todayApps = ReadDay(todayKey);
            var range = _daily
                .Where(pair => DateOnly.TryParse(pair.Key, out var date) && date >= start && date <= today)
                .SelectMany(pair => pair.Value.Select(entry => new
                {
                    Exe = entry.Key,
                    Seconds = entry.Value
                }))
                .GroupBy(x => x.Exe, StringComparer.OrdinalIgnoreCase)
                .Select(group => new AppUsageRow(
                    group.Key,
                    Path.GetFileNameWithoutExtension(group.Key),
                    group.Sum(x => x.Seconds)))
                .OrderByDescending(x => x.Seconds)
                .Take(30)
                .ToArray();

            return new AppUsageSummary(
                today,
                todayApps.Sum(x => x.Seconds),
                todayApps.OrderByDescending(x => x.Seconds).Take(20).ToArray(),
                range.Sum(x => x.Seconds),
                range,
                DateTimeOffset.UtcNow);
        }
    }

    public IReadOnlyDictionary<string, int> GetDailyLimits()
    {
        lock (_sync)
            return new Dictionary<string, int>(_dailyLimits, StringComparer.OrdinalIgnoreCase);
    }

    public void SetDailyLimit(string executableName, int minutes)
    {
        executableName = Path.GetFileName((executableName ?? "").Trim());
        if (string.IsNullOrWhiteSpace(executableName) ||
            executableName.Contains(Path.DirectorySeparatorChar) ||
            executableName.Contains(Path.AltDirectorySeparatorChar))
            throw new ArgumentException("Hãy chọn một tên ứng dụng hợp lệ.");
        if (minutes is < 1 or > 1440)
            throw new ArgumentOutOfRangeException(nameof(minutes), "Giới hạn phải nằm trong khoảng 1–1440 phút mỗi ngày.");

        lock (_sync)
        {
            _dailyLimits[executableName] = minutes;
            SaveLimits();
        }
    }

    public void RemoveDailyLimit(string executableName)
    {
        executableName = Path.GetFileName((executableName ?? "").Trim());
        if (string.IsNullOrWhiteSpace(executableName)) return;
        lock (_sync)
        {
            _dailyLimits.Remove(executableName);
            SaveLimits();
        }
    }

    public void Dispose()
    {
        lock (_sync)
        {
            _timer.Change(Timeout.Infinite, Timeout.Infinite);
            Save();
            _timer.Dispose();
            _started = false;
        }
    }

    private void SampleSafely()
    {
        try { Sample(); }
        catch (Exception ex) when (ex is InvalidOperationException or
            System.ComponentModel.Win32Exception or UnauthorizedAccessException or IOException or
            System.Security.SecurityException or JsonException) { }
    }

    private void Sample()
    {
        var now = DateTimeOffset.UtcNow;
        lock (_sync)
        {
            if (!_started) return;
            var elapsed = Math.Clamp((now - _lastSampleUtc).TotalSeconds, 0, 15);
            _lastSampleUtc = now;

            if (elapsed <= 0 || GetIdleMilliseconds() >= IdleThresholdMilliseconds)
            {
                SaveIfDue(now);
                return;
            }

            var window = GetForegroundWindow();
            if (window == IntPtr.Zero)
            {
                SaveIfDue(now);
                return;
            }

            _ = GetWindowThreadProcessId(window, out var processId);
            if (processId == 0 || processId > int.MaxValue)
            {
                SaveIfDue(now);
                return;
            }

            string? executable = null;
            try
            {
                using var process = Process.GetProcessById((int)processId);
                executable = process.MainModule?.FileName;
            }
            catch (Exception ex) when (ex is ArgumentException or InvalidOperationException or
                System.ComponentModel.Win32Exception or UnauthorizedAccessException or
                System.Security.SecurityException) { }

            if (!string.IsNullOrWhiteSpace(executable))
            {
                var key = DateOnly.FromDateTime(DateTime.Now).ToString("yyyy-MM-dd");
                if (!_daily.TryGetValue(key, out var apps))
                    _daily[key] = apps = new Dictionary<string, long>(StringComparer.OrdinalIgnoreCase);

                var normalized = Path.GetFileName(executable);
                apps[normalized] = apps.TryGetValue(normalized, out var seconds)
                    ? seconds + (long)Math.Round(elapsed)
                    : (long)Math.Round(elapsed);
            }

            Prune();
            SaveIfDue(now);
        }
    }

    private static uint GetIdleMilliseconds()
    {
        var info = new LastInputInfo { Size = (uint)Marshal.SizeOf<LastInputInfo>() };
        if (!GetLastInputInfo(ref info)) return IdleThresholdMilliseconds;
        var now = (uint)GetTickCount64();
        return unchecked(now - info.Time);
    }

    private AppUsageRow[] ReadDay(string key)
    {
        if (!_daily.TryGetValue(key, out var apps)) return Array.Empty<AppUsageRow>();
        return apps.Select(x => new AppUsageRow(
                x.Key,
                Path.GetFileNameWithoutExtension(x.Key),
                x.Value))
            .OrderByDescending(x => x.Seconds)
            .ToArray();
    }

    private void Load()
    {
        try
        {
            if (File.Exists(DataPath))
            {
                var json = File.ReadAllText(DataPath);
                var loaded = JsonSerializer.Deserialize<Dictionary<string, Dictionary<string, long>>>(json);
                if (loaded is not null)
                    _daily = loaded.ToDictionary(
                        x => x.Key,
                        x => new Dictionary<string, long>(x.Value, StringComparer.OrdinalIgnoreCase),
                        StringComparer.Ordinal);
            }

            if (File.Exists(LimitsPath))
            {
                var limits = JsonSerializer.Deserialize<Dictionary<string, int>>(File.ReadAllText(LimitsPath));
                if (limits is not null)
                    _dailyLimits = new Dictionary<string, int>(
                        limits.Where(x => x.Value is >= 1 and <= 1440),
                        StringComparer.OrdinalIgnoreCase);
            }
            Prune();
        }
        catch (Exception ex) when (ex is IOException or JsonException or UnauthorizedAccessException)
        {
            _daily = new Dictionary<string, Dictionary<string, long>>(StringComparer.Ordinal);
            _dailyLimits = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase);
        }
    }

    private void Prune()
    {
        var cutoff = DateOnly.FromDateTime(DateTime.Now).AddDays(-29);
        foreach (var key in _daily.Keys.ToArray())
        {
            if (!DateOnly.TryParse(key, out var date) || date < cutoff)
                _daily.Remove(key);
        }
    }

    private void SaveIfDue(DateTimeOffset now)
    {
        if (now - _lastSaveUtc < TimeSpan.FromSeconds(30)) return;
        Save();
        _lastSaveUtc = now;
    }

    private void Save()
    {
        try
        {
            Directory.CreateDirectory(DataRoot);
            var temp = DataPath + ".tmp";
            File.WriteAllText(temp, JsonSerializer.Serialize(_daily));
            if (File.Exists(DataPath)) File.Replace(temp, DataPath, null);
            else File.Move(temp, DataPath);
        }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }

    private void SaveLimits()
    {
        try
        {
            Directory.CreateDirectory(DataRoot);
            var temp = LimitsPath + ".tmp";
            File.WriteAllText(temp, JsonSerializer.Serialize(_dailyLimits));
            if (File.Exists(LimitsPath)) File.Replace(temp, LimitsPath, null);
            else File.Move(temp, LimitsPath);
        }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }
}
