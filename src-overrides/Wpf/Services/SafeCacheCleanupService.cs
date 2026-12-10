namespace RedShield.Desktop.Services;

public sealed record CacheCleanupTarget(string Name, string Path, TimeSpan MinimumAge, string Description);

public sealed record CacheCleanupFile(string Path, long Length, DateTime LastWriteTimeUtc, string TargetName);

public sealed record CacheCleanupPlan(
    DateTimeOffset CreatedAtUtc,
    IReadOnlyList<CacheCleanupTarget> Targets,
    IReadOnlyList<CacheCleanupFile> Files,
    long TotalBytes,
    int SkippedRecentFiles,
    int SkippedReparsePoints,
    string SafetyNotice);

public sealed record CacheCleanupResult(
    int DeletedFiles,
    long FreedBytes,
    int SkippedFiles,
    DateTimeOffset CompletedAtUtc);

/// <summary>
/// Only removes regenerable temporary/browser/GPU cache files from explicit allowlisted roots.
/// It never touches user documents, downloads, cookies, browser history, passwords or profiles.
/// A preview plan is built first and deletion must be explicitly confirmed by the UI.
/// </summary>
public sealed class SafeCacheCleanupService
{
    private const int MaximumFilesToInspect = 100_000;
    private static readonly string[] TemporaryExtensions = [".tmp", ".temp", ".cache"];
    private static readonly TimeSpan TempMinimumAge = TimeSpan.FromDays(7);
    private static readonly TimeSpan BrowserMinimumAge = TimeSpan.FromHours(24);

    public CacheCleanupPlan BuildPlan(CancellationToken cancellationToken = default)
    {
        if (!OperatingSystem.IsWindows())
            throw new PlatformNotSupportedException("Dọn cache an toàn chỉ hỗ trợ Windows.");

        var targets = BuildTargets();
        var files = new List<CacheCleanupFile>();
        var skippedRecent = 0;
        var skippedReparse = 0;

        foreach (var target in targets)
        {
            cancellationToken.ThrowIfCancellationRequested();
            if (!Directory.Exists(target.Path)) continue;
            if (IsReparsePoint(target.Path))
            {
                skippedReparse++;
                continue;
            }

            var stack = new Stack<string>();
            stack.Push(target.Path);
            while (stack.Count > 0 && files.Count + skippedRecent + skippedReparse < MaximumFilesToInspect)
            {
                cancellationToken.ThrowIfCancellationRequested();
                var current = stack.Pop();
                string[] directories;
                string[] entries;
                try
                {
                    entries = Directory.EnumerateFiles(current).ToArray();
                    directories = Directory.EnumerateDirectories(current).ToArray();
                }
                catch (Exception ex) when (ex is IOException or UnauthorizedAccessException) { continue; }

                foreach (var directory in directories)
                {
                    if (IsReparsePoint(directory))
                    {
                        skippedReparse++;
                        continue;
                    }
                    stack.Push(directory);
                }

                foreach (var file in entries)
                {
                    try
                    {
                        var attributes = File.GetAttributes(file);
                        if ((attributes & (FileAttributes.ReparsePoint | FileAttributes.Directory)) != 0)
                        {
                            skippedReparse++;
                            continue;
                        }

                        var info = new FileInfo(file);
                        if (DateTime.UtcNow - info.LastWriteTimeUtc < target.MinimumAge)
                        {
                            skippedRecent++;
                            continue;
                        }

                        if (IsTemporaryTarget(target.Name) &&
                            !TemporaryExtensions.Contains(info.Extension, StringComparer.OrdinalIgnoreCase))
                        {
                            skippedRecent++;
                            continue;
                        }

                        files.Add(new CacheCleanupFile(
                            Path.GetFullPath(file),
                            info.Length,
                            info.LastWriteTimeUtc,
                            target.Name));

                        if (files.Count >= MaximumFilesToInspect) break;
                    }
                    catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or
                        System.Security.SecurityException) { }
                }
            }
        }

        var notice = "Chỉ xem trước và xóa tệp cache/temp cũ trong các thư mục được cho phép. RED SHIELD không đụng tới Documents, Desktop, Downloads, Recycle Bin, cookie, lịch sử duyệt web, mật khẩu hoặc dữ liệu hồ sơ trình duyệt.";
        return new CacheCleanupPlan(
            DateTimeOffset.UtcNow,
            targets,
            files,
            files.Sum(x => x.Length),
            skippedRecent,
            skippedReparse,
            notice);
    }

    public Task<CacheCleanupResult> CleanAsync(
        CacheCleanupPlan plan,
        CancellationToken cancellationToken = default) =>
        Task.Run(() => CleanCore(plan, cancellationToken), cancellationToken);

    private static CacheCleanupResult CleanCore(
        CacheCleanupPlan plan,
        CancellationToken cancellationToken)
    {
        var deleted = 0;
        var skipped = 0;
        long freed = 0;
        var allowedTargets = BuildTargets();

        foreach (var item in plan.Files)
        {
            cancellationToken.ThrowIfCancellationRequested();
            if (!IsAllowedFile(item, allowedTargets))
            {
                skipped++;
                continue;
            }

            try
            {
                if (!File.Exists(item.Path) || IsReparsePoint(item.Path))
                {
                    skipped++;
                    continue;
                }

                var info = new FileInfo(item.Path);
                if (info.Length != item.Length || info.LastWriteTimeUtc != item.LastWriteTimeUtc)
                {
                    skipped++;
                    continue;
                }

                File.Delete(item.Path);
                deleted++;
                freed += item.Length;
            }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or
                System.Security.SecurityException)
            {
                skipped++;
            }
        }

        return new CacheCleanupResult(deleted, freed, skipped, DateTimeOffset.UtcNow);
    }

    private static bool IsAllowedFile(CacheCleanupFile item, IReadOnlyList<CacheCleanupTarget> targets)
    {
        var target = targets.FirstOrDefault(x =>
            string.Equals(x.Name, item.TargetName, StringComparison.Ordinal) &&
            IsWithin(item.Path, NormalizeDirectory(x.Path)));
        if (target is null) return false;
        if (DateTime.UtcNow - item.LastWriteTimeUtc < target.MinimumAge) return false;
        if (IsTemporaryTarget(target.Name) &&
            !TemporaryExtensions.Contains(Path.GetExtension(item.Path), StringComparer.OrdinalIgnoreCase))
            return false;

        var root = Path.GetFullPath(target.Path);
        var current = Path.GetDirectoryName(Path.GetFullPath(item.Path));
        while (!string.IsNullOrWhiteSpace(current) &&
               current.StartsWith(root, StringComparison.OrdinalIgnoreCase))
        {
            if (IsReparsePoint(current)) return false;
            if (string.Equals(current.TrimEnd(Path.DirectorySeparatorChar), root.TrimEnd(Path.DirectorySeparatorChar),
                StringComparison.OrdinalIgnoreCase))
                break;
            current = Path.GetDirectoryName(current);
        }
        return !IsReparsePoint(item.Path);
    }

    private static IReadOnlyList<CacheCleanupTarget> BuildTargets()
    {
        var local = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
        var temp = Path.GetFullPath(Path.GetTempPath());
        var targets = new List<CacheCleanupTarget>
        {
            new("Windows User Temp", temp, TempMinimumAge,
                "Chỉ tệp .tmp/.temp/.cache cũ hơn 7 ngày; bỏ qua tệp khác."),
            new("DirectX Shader Cache", Path.Combine(local, "D3DSCache"), BrowserMinimumAge,
                "Shader cache có thể được Windows tạo lại."),
            new("Edge Browser Cache", Path.Combine(local, "Microsoft", "Edge", "User Data", "Default", "Cache", "Cache_Data"),
                BrowserMinimumAge, "Cache nội dung web; không bao gồm cookies hoặc history."),
            new("Chrome Browser Cache", Path.Combine(local, "Google", "Chrome", "User Data", "Default", "Cache", "Cache_Data"),
                BrowserMinimumAge, "Cache nội dung web; không bao gồm cookies hoặc history.")
        };

        AddBrowserProfiles(targets, Path.Combine(local, "Microsoft", "Edge", "User Data"), "Edge Browser Cache");
        AddBrowserProfiles(targets, Path.Combine(local, "Google", "Chrome", "User Data"), "Chrome Browser Cache");

        return targets
            .Where(x => !string.IsNullOrWhiteSpace(x.Path))
            .Select(x => x with { Path = Path.GetFullPath(x.Path) })
            .GroupBy(x => x.Name + "|" + x.Path, StringComparer.OrdinalIgnoreCase)
            .Select(x => x.First())
            .ToArray();
    }

    private static void AddBrowserProfiles(List<CacheCleanupTarget> targets, string userDataRoot, string name)
    {
        try
        {
            if (!Directory.Exists(userDataRoot) || IsReparsePoint(userDataRoot)) return;
            foreach (var profile in Directory.EnumerateDirectories(userDataRoot).Take(40))
            {
                if (IsReparsePoint(profile)) continue;
                var profileName = Path.GetFileName(profile);
                if (!string.Equals(profileName, "Default", StringComparison.OrdinalIgnoreCase) &&
                    !profileName.StartsWith("Profile ", StringComparison.OrdinalIgnoreCase))
                    continue;

                var cache = Path.Combine(profile, "Cache", "Cache_Data");
                if (Directory.Exists(cache))
                    targets.Add(new CacheCleanupTarget(name, cache, BrowserMinimumAge,
                        "Cache của profile trình duyệt; không xóa cookie, history hoặc dữ liệu đăng nhập."));
            }
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException) { }
    }

    private static bool IsTemporaryTarget(string name) =>
        name.Equals("Windows User Temp", StringComparison.Ordinal);

    private static bool IsReparsePoint(string path)
    {
        try
        {
            return (File.GetAttributes(path) & FileAttributes.ReparsePoint) != 0;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            return true;
        }
    }

    private static string NormalizeDirectory(string path)
    {
        var full = Path.GetFullPath(path);
        return Path.EndsInDirectorySeparator(full) ? full : full + Path.DirectorySeparatorChar;
    }

    private static bool IsWithin(string path, string root) =>
        Path.GetFullPath(path).StartsWith(root, StringComparison.OrdinalIgnoreCase);
}
