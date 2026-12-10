using System.Buffers.Binary;
using System.Diagnostics;
using System.Security.Cryptography;
using System.Security.Cryptography.X509Certificates;
using System.Text;

namespace RedShield.Desktop.Services;

public sealed record AiThreatEvidence(string Code, string Title, string Explanation, int Weight);

public sealed record AiFileAssessment(
    string FilePath,
    string FileName,
    string Sha256,
    long SizeBytes,
    bool IsPortableExecutable,
    bool HasAuthenticodeSignature,
    bool SignatureChainTrusted,
    double SampleEntropy,
    int RiskScore,
    string RiskLabel,
    DateTimeOffset AnalyzedAtUtc,
    IReadOnlyList<AiThreatEvidence> Evidence,
    string Recommendation)
{
    public string DisplaySummary =>
        $"{RiskLabel} · {RiskScore}/100 · {SizeBytes:N0} byte · SHA-256 {Sha256}";

    public int SampledBytes { get; init; }
    public long AnalysisDurationMs { get; init; }
    public string AnalysisMode { get; init; } = "Static triage · multi-point samples";
}

public sealed record AiProcessAlert(
    int ProcessId,
    string ProcessName,
    string ImagePath,
    int RiskScore,
    string Explanation,
    DateTimeOffset ObservedAtUtc);

public sealed record AiSecuritySnapshot(
    DateTimeOffset CollectedAtUtc,
    int SecurityScore,
    string Status,
    string Summary,
    bool DefenderAvailable,
    bool RealTimeProtectionEnabled,
    bool FirewallEnabled,
    int ActiveDefenderThreats,
    IReadOnlyList<string> Findings,
    IReadOnlyList<AiProcessAlert> ProcessAlerts);

public sealed record AiDefenderAuditResult(
    string Target,
    int ExitCode,
    bool RemediationDisabled,
    string Verdict,
    string Output,
    DateTimeOffset CompletedAtUtc);

/// <summary>
/// RED SHIELD's explainable, on-device risk analysis layer.
/// This is a deterministic evidence scorer, not a trained neural model and not a replacement
/// for Microsoft Defender. It never deletes a file and never changes Windows security policy.
/// </summary>
public sealed class AiDefenseService
{
    private const int MaximumSampleBytes = 1024 * 1024;
    private const long MaximumAnalyzedFileBytes = 2L * 1024 * 1024 * 1024;
    private readonly DefenderService _defender = new();
    private readonly SecurityHealthService _securityHealth = new();
    private readonly ThreatDetectionService _threatDetection = new();
    private readonly QuarantineService _quarantine = new();

    private static readonly string[] ExecutableExtensions =
    [
        ".exe", ".dll", ".scr", ".com", ".cpl", ".msi", ".ps1", ".psm1",
        ".bat", ".cmd", ".vbs", ".vbe", ".js", ".jse", ".hta", ".wsf"
    ];

    private static readonly (string Needle, string Code, string Title, string Explanation, int Weight)[] Indicators =
    [
        ("-encodedcommand", "PS_ENCODED", "Lệnh PowerShell mã hóa",
            "Nội dung có chuỗi giống tham số chạy PowerShell đã mã hóa. Kỹ thuật này cũng có thể xuất hiện trong công cụ quản trị hợp lệ.", 22),
        ("-enc ", "PS_ENCODED_SHORT", "Tham số PowerShell -enc",
            "Phát hiện tham số rút gọn thường dùng để truyền lệnh mã hóa cho PowerShell.", 15),
        ("frombase64string", "BASE64_DECODE", "Giải mã Base64 trong mã",
            "Có lời gọi giải mã Base64; cần xem cùng ngữ cảnh để phân biệt mã hợp lệ và mã bị làm rối.", 12),
        ("downloadstring", "REMOTE_SCRIPT", "Tải nội dung lệnh từ Internet",
            "Có dấu hiệu tải nội dung từ xa thành chuỗi để thực thi hoặc xử lý.", 22),
        ("downloadfile", "REMOTE_FILE", "Tải tệp từ xa",
            "Có dấu hiệu mã tải tệp từ một nguồn từ xa.", 12),
        ("invoke-expression", "POWERSHELL_IEX", "PowerShell Invoke-Expression",
            "Có lời gọi thực thi chuỗi lệnh động; thường cần kiểm tra nguồn dữ liệu đầu vào.", 18),
        ("wscript.shell", "SCRIPT_SHELL", "Script điều khiển Windows Shell",
            "Phát hiện đối tượng có thể khởi chạy lệnh hệ thống từ script.", 14),
        ("currentversion\\run", "PERSISTENCE_RUN", "Dấu hiệu tự khởi động qua Registry",
            "Có tham chiếu đến khóa Run của Windows, một vị trí tự khởi động thường bị mã độc lạm dụng.", 18),
        ("schtasks /create", "SCHEDULED_TASK", "Tạo tác vụ theo lịch",
            "Có dấu hiệu tạo scheduled task để duy trì thực thi.", 15),
        ("mshta ", "MSHTA_EXEC", "Khởi chạy MSHTA",
            "MSHTA có thể chạy nội dung HTML Application và thường bị lạm dụng để thực thi script.", 18),
        ("rundll32 ", "RUNDLL32_EXEC", "Khởi chạy DLL bằng Rundll32",
            "Có dấu hiệu gọi DLL qua rundll32; cần xác minh DLL và tham số.", 12),
        ("bitsadmin ", "BITS_TRANSFER", "Sử dụng BITSAdmin",
            "BITSAdmin có thể bị lạm dụng để tải nội dung nền.", 12),
        ("certutil -urlcache", "CERTUTIL_DOWNLOAD", "Tải dữ liệu bằng CertUtil",
            "CertUtil có thể bị lạm dụng để tải và giải mã tệp.", 16)
    ];

    public async Task<AiFileAssessment> AnalyzeFileAsync(
        string filePath,
        CancellationToken cancellationToken = default)
    {
        if (!OperatingSystem.IsWindows())
            throw new PlatformNotSupportedException("AI File Analyzer chỉ hỗ trợ Windows.");

        var startedAt = System.Diagnostics.Stopwatch.GetTimestamp();
        var fullPath = Path.GetFullPath(filePath);
        if (!File.Exists(fullPath))
            throw new FileNotFoundException("Không tìm thấy tệp cần phân tích.", fullPath);

        var attributes = File.GetAttributes(fullPath);
        if ((attributes & FileAttributes.Directory) != 0)
            throw new IOException("AI File Analyzer chỉ nhận một tệp, không nhận thư mục.");
        if ((attributes & FileAttributes.ReparsePoint) != 0)
            throw new IOException("Từ chối phân tích symbolic link hoặc reparse point để tránh đi theo đường dẫn không mong muốn.");

        var info = new FileInfo(fullPath);
        if (info.Length > MaximumAnalyzedFileBytes)
            throw new IOException("Tệp lớn hơn giới hạn phân tích 2 GiB.");

        var evidence = new List<AiThreatEvidence>();
        string sha256;
        byte[] sample;
        await using (var stream = new FileStream(
            fullPath, FileMode.Open, FileAccess.Read, FileShare.Read,
            1024 * 128, FileOptions.Asynchronous | FileOptions.SequentialScan))
        {
            sha256 = Convert.ToHexString(await SHA256.HashDataAsync(stream, cancellationToken));
            var sampleLength = (int)Math.Min(stream.Length, MaximumSampleBytes);
            var offsets = stream.Length <= MaximumSampleBytes
                ? new long[] { 0 }
                : new[]
                {
                    0L,
                    Math.Max(0, stream.Length / 2 - sampleLength / 2),
                    Math.Max(0, stream.Length - sampleLength)
                }.Distinct().ToArray();
            using var sampleBuffer = new MemoryStream(offsets.Length * sampleLength);
            foreach (var offset in offsets)
            {
                cancellationToken.ThrowIfCancellationRequested();
                stream.Position = offset;
                var region = new byte[sampleLength];
                var read = 0;
                while (read < region.Length)
                {
                    var count = await stream.ReadAsync(region.AsMemory(read), cancellationToken);
                    if (count == 0) break;
                    read += count;
                }
                if (read < region.Length) Array.Resize(ref region, read);
                sampleBuffer.Write(region);
            }
            sample = sampleBuffer.ToArray();
        }

        var isPe = IsPortableExecutable(sample);
        var hasSignature = false;
        var trustedSignature = false;
        try
        {
            using var signedCertificate = X509Certificate.CreateFromSignedFile(fullPath);
            using var certificate = new X509Certificate2(signedCertificate);
            hasSignature = true;
            using var chain = new X509Chain();
            chain.ChainPolicy.RevocationMode = X509RevocationMode.NoCheck;
            chain.ChainPolicy.VerificationFlags = X509VerificationFlags.NoFlag;
            trustedSignature = chain.Build(certificate);
        }
        catch (CryptographicException) { }
        catch (IOException) { }

        var normalizedPath = fullPath.Replace('/', '\\');
        var extension = info.Extension.ToLowerInvariant();
        var isExecutableType = ExecutableExtensions.Contains(extension, StringComparer.OrdinalIgnoreCase);

        if (isExecutableType && !hasSignature)
            evidence.Add(new AiThreatEvidence(
                "UNSIGNED_EXECUTABLE", "Tệp thực thi không có chữ ký số",
                "Không tìm thấy chữ ký Authenticode. Đây không phải bằng chứng mã độc; nhiều phần mềm hợp lệ cũng không ký số.", 12));

        if (hasSignature && trustedSignature)
            evidence.Add(new AiThreatEvidence(
                "TRUSTED_SIGNATURE", "Chuỗi chứng thư Authenticode được tin cậy",
                "Chữ ký tệp có chuỗi chứng thư được Windows xác minh tại thời điểm phân tích. Đây là tín hiệu tích cực, không bảo đảm tuyệt đối tệp an toàn.", -15));
        else if (hasSignature)
            evidence.Add(new AiThreatEvidence(
                "UNTRUSTED_SIGNATURE", "Chữ ký số chưa xác minh được",
                "Có chứng thư ký nhưng chuỗi chứng thư không được xác minh là đáng tin cậy trên máy này.", 12));

        if (!isPe && isExecutableType && (extension is ".exe" or ".dll" or ".scr" or ".com"))
            evidence.Add(new AiThreatEvidence(
                "INVALID_PE_HEADER", "Cấu trúc PE không hợp lệ hoặc không đầy đủ",
                "Phần đầu tệp không có cấu trúc PE chuẩn trong vùng mẫu đã đọc. Tệp có thể bị hỏng, bị đóng gói đặc biệt hoặc không phải PE.", 18));

        AddLocationEvidence(normalizedPath, evidence);

        var ascii = Encoding.ASCII.GetString(sample);
        var unicode = Encoding.Unicode.GetString(sample);
        var content = ascii + Environment.NewLine + unicode;
        foreach (var indicator in Indicators)
        {
            if (content.Contains(indicator.Needle, StringComparison.OrdinalIgnoreCase))
            {
                evidence.Add(new AiThreatEvidence(
                    indicator.Code, indicator.Title, indicator.Explanation, indicator.Weight));
            }
        }

        var entropy = CalculateEntropy(sample);
        if (isPe && entropy >= 7.2)
        {
            evidence.Add(new AiThreatEvidence(
                "HIGH_ENTROPY", "Entropy mẫu cao",
                $"Entropy mẫu là {entropy:F2}/8.0. Điều này có thể xuất hiện ở tệp nén/đóng gói hoặc tài nguyên mã hóa; riêng tín hiệu này không chứng minh mã độc.", 12));
        }

        var hasZoneIdentifier = OperatingSystem.IsWindows() && File.Exists(fullPath + ":Zone.Identifier");
        if (hasZoneIdentifier)
        {
            evidence.Add(new AiThreatEvidence(
                "MARK_OF_THE_WEB", "Tệp có dấu nguồn tải xuống",
                "Windows lưu Mark-of-the-Web cho tệp này. Hãy xác minh nguồn tải và chữ ký nhà phát hành.", 5));
        }

        var score = Math.Clamp(evidence.Sum(x => x.Weight), 0, 100);
        var riskLabel = score switch
        {
            >= 70 => "Nguy cơ cao – cần xác minh",
            >= 45 => "Đáng ngờ – cần kiểm tra",
            >= 25 => "Cần xem xét",
            _ => "Chưa thấy dấu hiệu nổi bật"
        };

        var recommendation = score switch
        {
            >= 70 => "Không mở tệp. Chạy quét Microsoft Defender ở chế độ kiểm tra trước; chỉ cách ly sau khi xem kết quả và xác nhận thủ công.",
            >= 45 => "Không chạy tệp khi chưa xác minh nguồn. Hãy quét bằng Microsoft Defender và kiểm tra nhà phát hành/chữ ký.",
            >= 25 => "Kiểm tra nguồn tải, chữ ký số và kết quả Microsoft Defender trước khi sử dụng.",
            _ => "Không thấy nhiều dấu hiệu tĩnh đáng ngờ trong mẫu. Vẫn nên giữ Microsoft Defender và bảo vệ thời gian thực bật."
        };

        return new AiFileAssessment(
            fullPath, info.Name, sha256, info.Length, isPe, hasSignature, trustedSignature,
            entropy, score, riskLabel, DateTimeOffset.UtcNow,
            evidence.OrderByDescending(x => x.Weight).ToArray(), recommendation)
        {
            SampledBytes = sample.Length,
            AnalysisDurationMs = (long)System.Diagnostics.Stopwatch.GetElapsedTime(startedAt).TotalMilliseconds,
            AnalysisMode = offsetsLabel(info.Length, sample.Length)
        };
    }

    public async Task<AiDefenderAuditResult> ScanWithDefenderWithoutRemediationAsync(
        string filePath,
        CancellationToken cancellationToken = default)
    {
        var report = await _defender.RunCustomScanAsync(
            new[] { Path.GetFullPath(filePath) },
            progress: null,
            cancellationToken: cancellationToken,
            disableRemediation: true);
        var item = report.Items.First();
        return new AiDefenderAuditResult(
            item.Target, item.ExitCode, item.RemediationDisabled, item.Verdict,
            item.Output, DateTimeOffset.UtcNow);
    }

    public Task<QuarantineEntry> QuarantineAfterUserConfirmationAsync(
        string filePath,
        CancellationToken cancellationToken = default) =>
        _quarantine.QuarantineFileAsync(Path.GetFullPath(filePath), cancellationToken);

    public async Task<AiDefenderAuditResult> ScanAndRemediateWithDefenderAsync(
        string filePath,
        CancellationToken cancellationToken = default)
    {
        // Normal Defender remediation is explicitly requested by the user in the UI.
        // RED SHIELD does not attempt to delete the file itself.
        var report = await _defender.RunCustomScanAsync(
            new[] { Path.GetFullPath(filePath) },
            progress: null,
            cancellationToken: cancellationToken,
            disableRemediation: false);
        var item = report.Items.First();
        return new AiDefenderAuditResult(
            item.Target, item.ExitCode, item.RemediationDisabled, item.Verdict,
            item.Output, DateTimeOffset.UtcNow);
    }

    public async Task<AiSecuritySnapshot> GetSystemSnapshotAsync(
        CancellationToken cancellationToken = default)
    {
        SecurityHealthSnapshot? health = null;
        ThreatDetectionSnapshot? threatHistory = null;
        string? healthError = null;
        string? threatError = null;

        try { health = await _securityHealth.GetSnapshotAsync(cancellationToken); }
        catch (Exception ex) when (ex is not OperationCanceledException) { healthError = ex.Message; }

        try { threatHistory = await _threatDetection.GetRecentDetectionsAsync(cancellationToken); }
        catch (Exception ex) when (ex is not OperationCanceledException) { threatError = ex.Message; }

        var processAlerts = await Task.Run(ReadRiskyProcessAlerts, cancellationToken);
        var activeThreats = threatHistory?.Detections.Count(x => x.IsActive == true) ?? 0;
        var score = 100;
        var findings = new List<string>();

        if (health is null)
        {
            score -= 25;
            findings.Add("Không đọc được đầy đủ trạng thái Microsoft Defender/Firewall." +
                (string.IsNullOrWhiteSpace(healthError) ? "" : " " + healthError));
        }
        else
        {
            if (!health.DefenderActive)
            {
                score -= 25;
                findings.Add("Microsoft Defender không ở chế độ bảo vệ chủ động; hãy xác minh phần mềm antivirus đang quản lý thiết bị.");
            }
            if (health.RealTimeProtectionEnabled != true)
            {
                score -= 30;
                findings.Add("Bảo vệ thời gian thực đang tắt hoặc chưa xác minh được.");
            }
            if (health.FirewallEnabled == false)
            {
                score -= 15;
                findings.Add("Có ít nhất một hồ sơ Windows Firewall đang tắt.");
            }
            if (health.TamperProtectionEnabled == false)
            {
                score -= 5;
                findings.Add("Tamper Protection đang tắt.");
            }
            if (health.ControlledFolderAccessMode == 0)
            {
                score -= 5;
                findings.Add("Controlled Folder Access đang tắt; đây là một lớp bảo vệ bổ sung, không phải antivirus độc lập.");
            }
            if (health.SignatureLastUpdatedUtc is { } updated &&
                DateTimeOffset.UtcNow - updated > TimeSpan.FromDays(7))
            {
                score -= 10;
                findings.Add("Dữ liệu nhận diện Defender đã cũ hơn 7 ngày.");
            }
        }

        if (threatHistory is null)
        {
            findings.Add("Không đọc được lịch sử mối đe dọa của Defender." +
                (string.IsNullOrWhiteSpace(threatError) ? "" : " " + threatError));
        }
        else if (activeThreats > 0)
        {
            score -= Math.Min(40, activeThreats * 20);
            findings.Add($"Microsoft Defender ghi nhận {activeThreats} mối đe dọa có trạng thái còn hoạt động; cần mở Windows Security để xác minh và xử lý.");
        }

        if (processAlerts.Count > 0)
        {
            score -= Math.Min(20, processAlerts.Count * 5);
            findings.Add($"Có {processAlerts.Count} tiến trình chạy từ vị trí thường bị lạm dụng. Đây là tín hiệu cần rà soát, không phải kết luận mã độc.");
        }

        score = Math.Clamp(score, 0, 100);
        var status = score switch
        {
            >= 85 => "Tư thế bảo mật tốt",
            >= 65 => "Cần chú ý một số điểm",
            >= 40 => "Có rủi ro cần khắc phục",
            _ => "Rủi ro cao – cần kiểm tra"
        };

        var summary = findings.Count == 0
            ? "Không phát hiện vấn đề cấu hình nổi bật trong các nguồn dữ liệu hiện đọc được. Kết quả không chứng nhận thiết bị hoàn toàn sạch."
            : string.Join(Environment.NewLine, findings);

        return new AiSecuritySnapshot(
            DateTimeOffset.UtcNow, score, status, summary,
            health?.DefenderActive == true,
            health?.RealTimeProtectionEnabled == true,
            health?.FirewallEnabled == true,
            activeThreats,
            findings,
            processAlerts);
    }

    public IReadOnlyList<AiProcessAlert> ReadRiskyProcessAlerts()
    {
        var alerts = new List<AiProcessAlert>();
        var roots = new[]
        {
            Path.GetTempPath(),
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
            Environment.GetFolderPath(Environment.SpecialFolder.Startup),
            Environment.GetFolderPath(Environment.SpecialFolder.UserProfile) is { Length: > 0 } profile
                ? Path.Combine(profile, "Downloads") : ""
        }.Where(x => !string.IsNullOrWhiteSpace(x)).Select(NormalizeRoot).Distinct(StringComparer.OrdinalIgnoreCase).ToArray();

        foreach (var process in Process.GetProcesses())
        {
            using (process)
            {
                try
                {
                    var path = process.MainModule?.FileName;
                    if (string.IsNullOrWhiteSpace(path)) continue;
                    var normalized = Path.GetFullPath(path);
                    var root = roots.FirstOrDefault(x => IsWithin(normalized, x));
                    if (root is null) continue;

                    var isTemp = IsWithin(normalized, NormalizeRoot(Path.GetTempPath()));
                    var score = isTemp ? 40 : 25;
                    var explanation = isTemp
                        ? "Tiến trình đang chạy trực tiếp từ thư mục tạm. Trình cài đặt hợp lệ cũng có thể chạy tại đây; cần xác minh chữ ký và nguồn."
                        : "Tiến trình đang chạy từ vùng dữ liệu người dùng thường bị lạm dụng. Vị trí này không tự chứng minh mã độc.";

                    if (ExecutableExtensions.Contains(Path.GetExtension(normalized), StringComparer.OrdinalIgnoreCase))
                    {
                        alerts.Add(new AiProcessAlert(
                            process.Id, process.ProcessName, normalized, score,
                            explanation, DateTimeOffset.UtcNow));
                    }
                }
                catch (Exception ex) when (ex is InvalidOperationException or System.ComponentModel.Win32Exception or
                    UnauthorizedAccessException or IOException or NotSupportedException) { }
            }
        }

        return alerts
            .OrderByDescending(x => x.RiskScore)
            .ThenBy(x => x.ProcessName, StringComparer.OrdinalIgnoreCase)
            .Take(40)
            .ToArray();
    }

    private static string offsetsLabel(long fileLength, int sampledBytes) =>
        fileLength <= sampledBytes
            ? "Static triage · read full file for local metadata/sample"
            : $"Static triage · {sampledBytes:N0} bytes sampled across head/middle/tail; full SHA-256";

    private static void AddLocationEvidence(string path, List<AiThreatEvidence> evidence)
    {
        var tempRoot = NormalizeRoot(Path.GetTempPath());
        var startupRoot = NormalizeRoot(Environment.GetFolderPath(Environment.SpecialFolder.Startup));
        var downloadsRoot = NormalizeRoot(Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "Downloads"));
        var localAppData = NormalizeRoot(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData));
        var roamingAppData = NormalizeRoot(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData));

        if (IsWithin(path, tempRoot))
            evidence.Add(new AiThreatEvidence("TEMP_LOCATION", "Tệp nằm trong thư mục tạm",
                "Mã độc thường lợi dụng thư mục tạm, nhưng trình cài đặt và bộ cập nhật hợp lệ cũng thường dùng vị trí này.", 15));
        else if (IsWithin(path, startupRoot))
            evidence.Add(new AiThreatEvidence("STARTUP_LOCATION", "Tệp nằm trong thư mục tự khởi động",
                "Tệp trong Startup có thể tự chạy khi đăng nhập Windows. Hãy xác minh đây là ứng dụng người dùng chủ động cài đặt.", 20));
        else if (IsWithin(path, downloadsRoot))
            evidence.Add(new AiThreatEvidence("DOWNLOADS_LOCATION", "Tệp nằm trong Downloads",
                "Đường dẫn tải xuống cần được đối chiếu với nguồn phát hành và chữ ký số.", 5));
        else if (IsWithin(path, localAppData) || IsWithin(path, roamingAppData))
            evidence.Add(new AiThreatEvidence("USER_APPDATA_LOCATION", "Tệp nằm trong AppData",
                "Ứng dụng hợp lệ thường dùng AppData, nhưng mã độc cũng có thể ẩn tại đây để chạy với quyền người dùng.", 8));
    }

    private static bool IsPortableExecutable(byte[] bytes)
    {
        if (bytes.Length < 64 || bytes[0] != (byte)'M' || bytes[1] != (byte)'Z') return false;
        var offset = BinaryPrimitives.ReadInt32LittleEndian(bytes.AsSpan(0x3C, 4));
        if (offset < 0 || offset > bytes.Length - 4) return false;
        return bytes[offset] == (byte)'P' &&
               bytes[offset + 1] == (byte)'E' &&
               bytes[offset + 2] == 0 &&
               bytes[offset + 3] == 0;
    }

    private static double CalculateEntropy(byte[] bytes)
    {
        if (bytes.Length == 0) return 0;
        Span<int> counts = stackalloc int[256];
        foreach (var value in bytes) counts[value]++;
        double entropy = 0;
        foreach (var count in counts)
        {
            if (count == 0) continue;
            var probability = (double)count / bytes.Length;
            entropy -= probability * Math.Log2(probability);
        }
        return entropy;
    }

    private static string NormalizeRoot(string path)
    {
        if (string.IsNullOrWhiteSpace(path)) return "";
        var full = Path.GetFullPath(path);
        return Path.EndsInDirectorySeparator(full) ? full : full + Path.DirectorySeparatorChar;
    }

    private static bool IsWithin(string path, string root)
    {
        if (string.IsNullOrWhiteSpace(path) || string.IsNullOrWhiteSpace(root)) return false;
        return Path.GetFullPath(path).StartsWith(root, StringComparison.OrdinalIgnoreCase);
    }
}
