using System.Text.Json;

namespace RedShield.Desktop.Services;

public sealed record ScanHistoryItem(string Target, int ExitCode, string Verdict, string Output);

public sealed record ScanHistoryEntry(
    string Id,
    DateTimeOffset StartedAtUtc,
    DateTimeOffset FinishedAtUtc,
    string ScanType,
    string Status,
    double DurationSeconds,
    int ItemCount,
    int SuccessCount,
    int NeedsReviewCount,
    IReadOnlyList<string> Targets,
    IReadOnlyList<ScanHistoryItem> Items,
    string Summary);

/// <summary>
/// Stores a bounded, local-only history of Defender requests.
/// No data is uploaded or synchronized.
/// </summary>
public sealed class ScanHistoryService
{
    private const int MaxEntries = 50;
    private readonly string _filePath = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "RED SHIELD", "scan-history.json");
    private readonly SemaphoreSlim _gate = new(1, 1);
    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        WriteIndented = true,
        PropertyNameCaseInsensitive = true
    };

    public async Task<IReadOnlyList<ScanHistoryEntry>> GetRecentAsync(int count = 10)
    {
        await _gate.WaitAsync();
        try
        {
            var entries = await ReadUnsafeAsync();
            return entries
                .OrderByDescending(x => x.StartedAtUtc)
                .Take(Math.Clamp(count, 1, MaxEntries))
                .ToArray();
        }
        finally
        {
            _gate.Release();
        }
    }

    public async Task AddAsync(ScanHistoryEntry entry)
    {
        ArgumentNullException.ThrowIfNull(entry);
        await _gate.WaitAsync();
        string? tempPath = null;
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(_filePath)!);
            var entries = await ReadUnsafeAsync();
            entries.Add(entry);
            var bounded = entries
                .OrderByDescending(x => x.StartedAtUtc)
                .Take(MaxEntries)
                .ToList();

            tempPath = _filePath + "." + Guid.NewGuid().ToString("N") + ".tmp";
            await using (var stream = new FileStream(
                tempPath, FileMode.CreateNew, FileAccess.Write, FileShare.None,
                16 * 1024, FileOptions.Asynchronous | FileOptions.WriteThrough))
            {
                await JsonSerializer.SerializeAsync(stream, bounded, JsonOptions);
                await stream.FlushAsync();
            }

            File.Move(tempPath, _filePath, overwrite: true);
            tempPath = null;
        }
        finally
        {
            if (tempPath is not null)
            {
                try { File.Delete(tempPath); } catch (IOException) { }
            }
            _gate.Release();
        }
    }

    private async Task<List<ScanHistoryEntry>> ReadUnsafeAsync()
    {
        if (!File.Exists(_filePath)) return new List<ScanHistoryEntry>();

        try
        {
            await using var stream = new FileStream(
                _filePath, FileMode.Open, FileAccess.Read, FileShare.Read,
                16 * 1024, FileOptions.Asynchronous | FileOptions.SequentialScan);
            return await JsonSerializer.DeserializeAsync<List<ScanHistoryEntry>>(stream, JsonOptions)
                ?? new List<ScanHistoryEntry>();
        }
        catch (JsonException)
        {
            // A damaged history file must never prevent the security application from starting.
            return new List<ScanHistoryEntry>();
        }
    }
}
