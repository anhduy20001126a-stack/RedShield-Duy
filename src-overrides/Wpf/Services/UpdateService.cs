using System.Diagnostics;
using System.Net;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Security.Cryptography;
using System.Text.Json;

namespace RedShield.Desktop.Services;

public sealed record UpdateReleaseInfo(
    string Version,
    string TagName,
    string ReleaseUrl,
    string SetupDownloadUrl,
    string ChecksumDownloadUrl,
    DateTimeOffset? PublishedAtUtc,
    string ReleaseNotes,
    bool IsNewer);

public sealed record UpdateCheckResult(bool Success, bool UpdateAvailable, UpdateReleaseInfo? Release, string Message);

/// <summary>
/// Checks the official GitHub Releases feed and downloads an installer only when a matching SHA-256 sidecar exists.
/// The user must explicitly approve installation. Downloads are limited to HTTPS GitHub release hosts.
/// </summary>
public sealed class UpdateService
{
    private const string ReleasesApi = "https://api.github.com/repos/anhduy20001126a-stack/RedShield-Duy/releases/latest";
    private const long MaximumInstallerBytes = 300L * 1024 * 1024;

    private static readonly HttpClient Client = CreateClient();

    private static HttpClient CreateClient()
    {
        var client = new HttpClient { Timeout = TimeSpan.FromMinutes(5) };
        client.DefaultRequestHeaders.UserAgent.Add(new ProductInfoHeaderValue("RED-SHIELD-Updater", "2.1"));
        client.DefaultRequestHeaders.Accept.Add(new MediaTypeWithQualityHeaderValue("application/vnd.github+json"));
        return client;
    }

    public async Task<UpdateCheckResult> CheckForUpdatesAsync(string currentVersion, CancellationToken cancellationToken = default)
    {
        if (!Version.TryParse(NormalizeVersion(currentVersion), out var installedVersion))
            return new(false, false, null, "Không đọc được phiên bản RED SHIELD hiện tại.");

        try
        {
            using var response = await Client.GetAsync(ReleasesApi, HttpCompletionOption.ResponseHeadersRead, cancellationToken);
            if (response.StatusCode == HttpStatusCode.NotFound)
                return new(true, false, null, "Chưa có bản phát hành chính thức trên GitHub Releases.");
            response.EnsureSuccessStatusCode();

            await using var stream = await response.Content.ReadAsStreamAsync(cancellationToken);
            using var document = await JsonDocument.ParseAsync(stream, cancellationToken: cancellationToken);
            var root = document.RootElement;

            var tag = ReadString(root, "tag_name");
            if (string.IsNullOrWhiteSpace(tag))
                return new(false, false, null, "Bản phát hành GitHub không có tag phiên bản.");

            var releaseVersionText = NormalizeVersion(tag);
            if (!Version.TryParse(releaseVersionText, out var releaseVersion))
                return new(false, false, null, "Tag phát hành không theo định dạng phiên bản x.y.z.");

            var releaseUrl = ReadString(root, "html_url") ?? "https://github.com/anhduy20001126a-stack/RedShield-Duy/releases";
            var isPrerelease = root.TryGetProperty("prerelease", out var pre) && pre.ValueKind == JsonValueKind.True;
            var isDraft = root.TryGetProperty("draft", out var draft) && draft.ValueKind == JsonValueKind.True;
            if (isPrerelease || isDraft)
                return new(true, false, null, "Bản mới nhất đang ở trạng thái thử nghiệm hoặc nháp, không tự động đề xuất cài đặt.");

            var supportedSetupNames = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
            {
                $"RedShield_{releaseVersionText}_Setup_x64.exe",
                $"KhangSinhVirus_{releaseVersionText}_Setup_x64.exe"
            };
            var supportedChecksumNames = new HashSet<string>(
                supportedSetupNames.Select(name => name + ".sha256"),
                StringComparer.OrdinalIgnoreCase);
            string? setupUrl = null;
            string? checksumUrl = null;

            if (root.TryGetProperty("assets", out var assets) && assets.ValueKind == JsonValueKind.Array)
            {
                foreach (var asset in assets.EnumerateArray())
                {
                    var name = ReadString(asset, "name");
                    var url = ReadString(asset, "browser_download_url");
                    if (name is not null && supportedSetupNames.Contains(name)) setupUrl = url;
                    if (name is not null && supportedChecksumNames.Contains(name)) checksumUrl = url;
                }
            }

            if (string.IsNullOrWhiteSpace(setupUrl) || string.IsNullOrWhiteSpace(checksumUrl))
                return new(false, false, null,
                    $"Release {tag} thiếu installer hoặc tệp SHA-256 tương ứng.");

            var publishedAt = DateTimeOffset.TryParse(ReadString(root, "published_at"), out var parsedDate)
                ? parsedDate
                : (DateTimeOffset?)null;
            var notes = ReadString(root, "body") ?? "Không có ghi chú phát hành.";
            if (notes.Length > 5000) notes = notes[..5000] + "\n…";

            var release = new UpdateReleaseInfo(
                releaseVersionText,
                tag,
                releaseUrl,
                setupUrl,
                checksumUrl,
                publishedAt,
                notes,
                releaseVersion > installedVersion);

            return release.IsNewer
                ? new(true, true, release, $"Đã tìm thấy RED SHIELD {release.Version}.")
                : new(true, false, release, $"Bạn đang dùng phiên bản {currentVersion}, đã là bản mới nhất.");
        }
        catch (OperationCanceledException) when (cancellationToken.IsCancellationRequested)
        {
            throw;
        }
        catch (Exception ex) when (ex is HttpRequestException or IOException or JsonException or InvalidOperationException)
        {
            return new(false, false, null, "Không kiểm tra được cập nhật: " + ex.Message);
        }
    }

    public async Task<string> DownloadAndVerifyInstallerAsync(
        UpdateReleaseInfo release,
        IProgress<(long Received, long? Total)>? progress = null,
        CancellationToken cancellationToken = default)
    {
        EnsureTrustedReleaseUrl(release.SetupDownloadUrl);
        EnsureTrustedReleaseUrl(release.ChecksumDownloadUrl);

        var folder = Path.Combine(Path.GetTempPath(), "RED SHIELD", "Updates");
        Directory.CreateDirectory(folder);
        var assetFileName = Path.GetFileName(new Uri(release.SetupDownloadUrl).AbsolutePath);
        var fileName = string.IsNullOrWhiteSpace(assetFileName)
            ? $"RedShield_{release.Version}_Setup_x64.exe"
            : assetFileName;
        var installerPath = Path.Combine(folder, fileName);
        var checksumPath = installerPath + ".sha256";

        using (var response = await Client.GetAsync(
            release.SetupDownloadUrl,
            HttpCompletionOption.ResponseHeadersRead,
            cancellationToken))
        {
            response.EnsureSuccessStatusCode();
            var total = response.Content.Headers.ContentLength;
            if (total is > MaximumInstallerBytes)
                throw new InvalidDataException("Installer vượt quá giới hạn 300 MB.");

            await using var input = await response.Content.ReadAsStreamAsync(cancellationToken);
            await using var output = new FileStream(installerPath, FileMode.Create, FileAccess.Write, FileShare.None, 81920, useAsync: true);
            var buffer = new byte[81920];
            long received = 0;
            while (true)
            {
                var count = await input.ReadAsync(buffer, cancellationToken);
                if (count == 0) break;
                received += count;
                if (received > MaximumInstallerBytes)
                    throw new InvalidDataException("Installer vượt quá giới hạn 300 MB.");
                await output.WriteAsync(buffer.AsMemory(0, count), cancellationToken);
                progress?.Report((received, total));
            }
            await output.FlushAsync(cancellationToken);
        }

        try
        {
            var checksumText = await Client.GetStringAsync(release.ChecksumDownloadUrl, cancellationToken);
            var match = System.Text.RegularExpressions.Regex.Match(checksumText, @"\b([A-Fa-f0-9]{64})\b");
            if (!match.Success)
                throw new InvalidDataException("Tệp SHA-256 không chứa checksum hợp lệ.");

            var expected = Convert.FromHexString(match.Groups[1].Value);
            await using var installerStream = File.OpenRead(installerPath);
            var actual = await SHA256.HashDataAsync(installerStream, cancellationToken);
            if (!CryptographicOperations.FixedTimeEquals(expected, actual))
                throw new CryptographicException("SHA-256 của installer không khớp với tệp checksum phát hành.");

            await File.WriteAllTextAsync(checksumPath, match.Groups[1].Value.ToLowerInvariant(), cancellationToken);
            return installerPath;
        }
        catch
        {
            try { File.Delete(installerPath); } catch { }
            throw;
        }
    }

    public Process? LaunchInstallerForUserApproval(string installerPath)
    {
        if (!Path.IsPathFullyQualified(installerPath) ||
            !File.Exists(installerPath) ||
            !string.Equals(Path.GetExtension(installerPath), ".exe", StringComparison.OrdinalIgnoreCase))
            throw new FileNotFoundException("Không tìm thấy installer hợp lệ.", installerPath);

        var info = new ProcessStartInfo
        {
            FileName = installerPath,
            WorkingDirectory = Path.GetDirectoryName(installerPath)!,
            UseShellExecute = true,
            Verb = "runas"
        };
        return Process.Start(info);
    }

    private static void EnsureTrustedReleaseUrl(string rawUrl)
    {
        if (!Uri.TryCreate(rawUrl, UriKind.Absolute, out var uri) ||
            uri.Scheme != Uri.UriSchemeHttps ||
            !(uri.Host.Equals("github.com", StringComparison.OrdinalIgnoreCase) ||
              uri.Host.EndsWith(".githubusercontent.com", StringComparison.OrdinalIgnoreCase)))
            throw new InvalidDataException("Địa chỉ tải không thuộc máy chủ GitHub Releases qua HTTPS.");
    }

    private static string NormalizeVersion(string value) =>
        value.Trim().TrimStart('v', 'V').Split('+')[0];

    private static string? ReadString(JsonElement element, string name) =>
        element.TryGetProperty(name, out var value) && value.ValueKind == JsonValueKind.String
            ? value.GetString()
            : null;
}
