using System.Security.Cryptography;
using System.Text.Json;

namespace RedShield.Desktop.Services;

/// <summary>
/// User-managed quarantine, separate from Microsoft Defender's own quarantine.
/// Copies are SHA-256 verified; the original is removed only after an atomic same-volume
/// rename and a second verification of the renamed source.
/// </summary>
public sealed class QuarantineService
{
    private static readonly JsonSerializerOptions JsonOptions = new() { WriteIndented = true };
    private static readonly SemaphoreSlim Gate = new(1, 1);
    private readonly string _root = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "RedShield", "Quarantine");

    public string StoragePath => _root;

    public async Task<IReadOnlyList<QuarantineEntry>> ListAsync(CancellationToken cancellationToken = default)
    {
        await Gate.WaitAsync(cancellationToken);
        try
        {
            EnsureSafeRoot();
            var items = new List<QuarantineEntry>();
            foreach (var manifestPath in Directory.EnumerateFiles(_root, "*.json", SearchOption.TopDirectoryOnly))
            {
                cancellationToken.ThrowIfCancellationRequested();
                try
                {
                    await using var stream = File.OpenRead(manifestPath);
                    var entry = await JsonSerializer.DeserializeAsync<QuarantineEntry>(stream, JsonOptions, cancellationToken);
                    var id = Path.GetFileNameWithoutExtension(manifestPath);
                    if (entry is not null && IsValidEntry(entry, id))
                    {
                        var storedPath = Path.Combine(_root, entry.StoredName);
                        if (File.Exists(storedPath) &&
                            (File.GetAttributes(storedPath) & FileAttributes.ReparsePoint) == 0)
                            items.Add(entry);
                    }
                }
                catch (IOException) { }
                catch (JsonException) { }
                catch (UnauthorizedAccessException) { }
            }
            return items.OrderByDescending(x => x.QuarantinedAtUtc).ToArray();
        }
        finally { Gate.Release(); }
    }

    public async Task<string> GetVerifiedStoredPathAsync(string id, CancellationToken cancellationToken = default)
    {
        await Gate.WaitAsync(cancellationToken);
        try
        {
            var entry = await ReadEntryAsync(id, cancellationToken);
            var storedPath = Path.Combine(_root, entry.StoredName);
            EnsureRegularFile(storedPath);
            var actualHash = await HashFileAsync(storedPath, cancellationToken);
            if (!FixedHashEquals(actualHash, entry.Sha256))
                throw new InvalidDataException("SHA-256 trong kho cách ly không khớp. Không sử dụng tệp này.");
            return storedPath;
        }
        finally { Gate.Release(); }
    }

    public async Task<QuarantineEntry> QuarantineFileAsync(string sourcePath, CancellationToken cancellationToken = default)
    {
        await Gate.WaitAsync(cancellationToken);
        string? storedStage = null;
        string? manifestStage = null;
        string? pendingSource = null;
        string? manifestPath = null;
        string? storedPath = null;
        try
        {
            var source = Path.GetFullPath(sourcePath);
            EnsureSafeRoot();
            EnsureRegularFile(source);

            var id = Guid.NewGuid().ToString("N");
            var storedName = id + ".qtn";
            storedPath = Path.Combine(_root, storedName);
            manifestPath = Path.Combine(_root, id + ".json");
            storedStage = Path.Combine(_root, id + ".partial");
            manifestStage = Path.Combine(_root, id + ".manifest.partial");
            pendingSource = source + ".redshield-pending-" + id;

            string sourceHash;
            long sourceLength;
            DateTime sourceWriteUtc;
            await using (var input = new FileStream(source, FileMode.Open, FileAccess.Read, FileShare.Read,
                1024 * 128, FileOptions.Asynchronous | FileOptions.SequentialScan))
            {
                sourceLength = input.Length;
                sourceWriteUtc = File.GetLastWriteTimeUtc(source);
                sourceHash = Convert.ToHexString(await SHA256.HashDataAsync(input, cancellationToken));

                input.Position = 0;
                await using var output = new FileStream(storedStage, FileMode.CreateNew, FileAccess.Write, FileShare.None,
                    1024 * 128, FileOptions.Asynchronous | FileOptions.WriteThrough);
                await input.CopyToAsync(output, cancellationToken);
                await output.FlushAsync(cancellationToken);
            }

            var stagedHash = await HashFileAsync(storedStage, cancellationToken);
            if (!FixedHashEquals(sourceHash, stagedHash))
                throw new IOException("Bản sao cách ly không khớp SHA-256; tệp gốc được giữ nguyên.");
            File.Move(storedStage, storedPath);
            storedStage = null;

            var entry = new QuarantineEntry
            {
                Id = id,
                OriginalPath = source,
                OriginalName = Path.GetFileName(source),
                StoredName = storedName,
                Sha256 = sourceHash,
                Length = sourceLength,
                QuarantinedAtUtc = DateTime.UtcNow,
                OriginalLastWriteUtc = sourceWriteUtc
            };
            await using (var manifest = new FileStream(manifestStage, FileMode.CreateNew, FileAccess.Write, FileShare.None,
                4096, FileOptions.Asynchronous | FileOptions.WriteThrough))
            {
                await JsonSerializer.SerializeAsync(manifest, entry, JsonOptions, cancellationToken);
                await manifest.FlushAsync(cancellationToken);
            }
            File.Move(manifestStage, manifestPath);
            manifestStage = null;

            // Rename atomically on the source volume, then verify exactly what was renamed.
            // This avoids deleting a replacement file that appeared at the original path.
            File.Move(source, pendingSource);
            EnsureRegularFile(pendingSource);
            var renamedHash = await HashFileAsync(pendingSource, CancellationToken.None);
            if (!FixedHashEquals(sourceHash, renamedHash))
            {
                if (!File.Exists(source))
                {
                    File.Move(pendingSource, source);
                    pendingSource = null;
                }
                throw new IOException(pendingSource is null
                    ? "Tệp nguồn đã thay đổi trước khi cách ly; bản gốc đã được hoàn trả và kho cách ly không được xác nhận."
                    : "Tệp nguồn thay đổi trong lúc cách ly. Bản tạm được giữ tại: " + pendingSource);
            }

            try
            {
                File.Delete(pendingSource);
                pendingSource = null;
            }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
            {
                if (!File.Exists(source))
                {
                    try { File.Move(pendingSource, source); pendingSource = null; }
                    catch { }
                }
                throw new IOException("Đã xác minh bản sao cách ly nhưng không xóa được tên tệp nguồn. Kiểm tra thủ công: " +
                    (pendingSource ?? source), ex);
            }

            return entry;
        }
        catch
        {
            TryDelete(storedStage);
            TryDelete(manifestStage);
            // Keep verified quarantine data and any pending source if the atomic move could
            // not safely be rolled back. Do not silently delete the only recoverable copy.
            if ((pendingSource is null || !File.Exists(pendingSource)) && manifestPath is not null && storedPath is not null)
            {
                TryDelete(manifestPath);
                TryDelete(storedPath);
            }
            throw;
        }
        finally { Gate.Release(); }
    }

    public async Task<string> RestoreAsync(string id, CancellationToken cancellationToken = default)
    {
        await Gate.WaitAsync(cancellationToken);
        string? restoreStage = null;
        try
        {
            var entry = await ReadEntryAsync(id, cancellationToken);
            var storedPath = Path.Combine(_root, entry.StoredName);
            EnsureRegularFile(storedPath);
            var storedHash = await HashFileAsync(storedPath, cancellationToken);
            if (!FixedHashEquals(storedHash, entry.Sha256))
                throw new InvalidDataException("SHA-256 không khớp. Không khôi phục tệp đã thay đổi.");

            var destination = Path.GetFullPath(entry.OriginalPath);
            var directory = Path.GetDirectoryName(destination)
                ?? throw new InvalidDataException("Đường dẫn gốc không hợp lệ.");
            Directory.CreateDirectory(directory);
            if (File.Exists(destination) || Directory.Exists(destination))
                throw new IOException("Đường dẫn gốc hiện đã có tệp hoặc thư mục. Hãy đổi tên hoặc di chuyển mục hiện tại trước khi khôi phục.");

            restoreStage = Path.Combine(directory, "." + Path.GetFileName(destination) + ".redshield-restore-" + Guid.NewGuid().ToString("N") + ".tmp");
            await using (var input = new FileStream(storedPath, FileMode.Open, FileAccess.Read, FileShare.Read,
                1024 * 128, FileOptions.Asynchronous | FileOptions.SequentialScan))
            await using (var output = new FileStream(restoreStage, FileMode.CreateNew, FileAccess.Write, FileShare.None,
                1024 * 128, FileOptions.Asynchronous | FileOptions.WriteThrough))
            {
                await input.CopyToAsync(output, cancellationToken);
                await output.FlushAsync(cancellationToken);
            }

            var stagedHash = await HashFileAsync(restoreStage, cancellationToken);
            if (!FixedHashEquals(stagedHash, entry.Sha256))
                throw new InvalidDataException("Kiểm tra SHA-256 bản khôi phục tạm thất bại.");
            File.Move(restoreStage, destination);
            restoreStage = null;

            var restoredHash = await HashFileAsync(destination, cancellationToken);
            if (!FixedHashEquals(restoredHash, entry.Sha256))
            {
                TryDelete(destination);
                throw new InvalidDataException("Kiểm tra SHA-256 sau khôi phục thất bại.");
            }

            // Only purge quarantine data after the restored destination has been verified.
            TryDelete(storedPath);
            TryDelete(Path.Combine(_root, id + ".json"));
            return destination;
        }
        finally
        {
            TryDelete(restoreStage);
            Gate.Release();
        }
    }

    private async Task<QuarantineEntry> ReadEntryAsync(string id, CancellationToken cancellationToken)
    {
        if (id.Length != 32 || id.Any(c => !Uri.IsHexDigit(c)))
            throw new ArgumentException("Mã mục cách ly không hợp lệ.", nameof(id));
        EnsureSafeRoot();
        var manifestPath = Path.Combine(_root, id + ".json");
        if (!File.Exists(manifestPath)) throw new FileNotFoundException("Không tìm thấy thông tin mục cách ly.");
        await using var stream = new FileStream(manifestPath, FileMode.Open, FileAccess.Read, FileShare.Read,
            4096, FileOptions.Asynchronous | FileOptions.SequentialScan);
        var entry = await JsonSerializer.DeserializeAsync<QuarantineEntry>(stream, JsonOptions, cancellationToken)
            ?? throw new InvalidDataException("Manifest cách ly không hợp lệ.");
        if (!IsValidEntry(entry, id)) throw new InvalidDataException("Thông tin manifest cách ly không hợp lệ.");
        return entry;
    }

    private void EnsureSafeRoot()
    {
        Directory.CreateDirectory(_root);
        if ((File.GetAttributes(_root) & FileAttributes.ReparsePoint) != 0)
            throw new IOException("Thư mục kho cách ly là liên kết/junction; từ chối ghi dữ liệu.");
    }

    private static void EnsureRegularFile(string path)
    {
        if (!File.Exists(path)) throw new FileNotFoundException("Không tìm thấy tệp.", path);
        if ((File.GetAttributes(path) & FileAttributes.ReparsePoint) != 0)
            throw new IOException("Từ chối xử lý symbolic link hoặc reparse point: " + path);
        if ((File.GetAttributes(path) & FileAttributes.Directory) != 0)
            throw new IOException("Đường dẫn phải là tệp thông thường.");
    }

    private static async Task<string> HashFileAsync(string path, CancellationToken cancellationToken)
    {
        await using var stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read,
            1024 * 128, FileOptions.Asynchronous | FileOptions.SequentialScan);
        return Convert.ToHexString(await SHA256.HashDataAsync(stream, cancellationToken));
    }

    private static bool FixedHashEquals(string left, string right)
    {
        try
        {
            return left.Length == 64 && right.Length == 64 &&
                CryptographicOperations.FixedTimeEquals(Convert.FromHexString(left), Convert.FromHexString(right));
        }
        catch (FormatException) { return false; }
    }

    private static bool IsValidEntry(QuarantineEntry entry, string expectedId)
    {
        if (!string.Equals(entry.Id, expectedId, StringComparison.OrdinalIgnoreCase)) return false;
        if (!string.Equals(entry.StoredName, expectedId + ".qtn", StringComparison.OrdinalIgnoreCase)) return false;
        if (string.IsNullOrWhiteSpace(entry.OriginalPath) || !Path.IsPathFullyQualified(entry.OriginalPath)) return false;
        if (string.IsNullOrWhiteSpace(entry.OriginalName) ||
            !string.Equals(entry.OriginalName, Path.GetFileName(entry.OriginalPath), StringComparison.OrdinalIgnoreCase)) return false;
        if (entry.Length < 0 || string.IsNullOrWhiteSpace(entry.Sha256) ||
            entry.Sha256.Length != 64 || entry.Sha256.Any(c => !Uri.IsHexDigit(c))) return false;
        return true;
    }

    private static void TryDelete(string? path)
    {
        if (string.IsNullOrWhiteSpace(path)) return;
        try { if (File.Exists(path)) File.Delete(path); } catch { }
    }
}

public sealed class QuarantineEntry
{
    public string Id { get; set; } = "";
    public string OriginalPath { get; set; } = "";
    public string OriginalName { get; set; } = "";
    public string StoredName { get; set; } = "";
    public string Sha256 { get; set; } = "";
    public long Length { get; set; }
    public DateTime QuarantinedAtUtc { get; set; }
    public DateTime OriginalLastWriteUtc { get; set; }
    public string DisplayName => OriginalName;
    public string VerificationStatus => "SHA-256 đã xác minh";
    public string DisplayDetails =>
        $"{OriginalPath} · {Length:N0} byte · {QuarantinedAtUtc.ToLocalTime():dd/MM/yyyy HH:mm}";
}
