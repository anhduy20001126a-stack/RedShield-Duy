using System.Runtime.InteropServices;
using System.Text;
using SkiaSharp;

namespace RedShield.Desktop.Services;

public sealed record SecurityReportData(
    SecurityHealthSnapshot Snapshot,
    ThreatDetectionSnapshot? ThreatHistory,
    IReadOnlyList<SecurityRecommendation> Recommendations,
    IReadOnlyList<ScanHistoryEntry> RecentScans,
    DateTimeOffset GeneratedAtUtc);

/// <summary>
/// Creates a local PDF snapshot of the Windows security posture using SkiaSharp.
/// No report data is uploaded or sent to a remote service.
/// </summary>
public sealed class SecurityReportService
{
    public Task<string> ExportPdfAsync(
        string destinationPath,
        SecurityReportData report,
        CancellationToken cancellationToken = default)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(destinationPath);
        ArgumentNullException.ThrowIfNull(report);
        ArgumentNullException.ThrowIfNull(report.Snapshot);

        return Task.Run(() =>
        {
            cancellationToken.ThrowIfCancellationRequested();
            return WritePdf(destinationPath, report, cancellationToken);
        }, cancellationToken);
    }

    private static string WritePdf(
        string destinationPath,
        SecurityReportData report,
        CancellationToken cancellationToken)
    {
        var fullPath = Path.GetFullPath(destinationPath);
        var directory = Path.GetDirectoryName(fullPath);
        if (string.IsNullOrWhiteSpace(directory))
            throw new InvalidOperationException("Không xác định được thư mục lưu báo cáo.");

        Directory.CreateDirectory(directory);
        var temporaryPath = fullPath + "." + Guid.NewGuid().ToString("N") + ".tmp";

        try
        {
            using (var document = SKDocument.CreatePdf(temporaryPath))
            {
                if (document is null)
                    throw new InvalidOperationException("Không thể khởi tạo bộ dựng PDF.");

                using (var canvas = new ReportCanvas(document))
                    canvas.Write(report, cancellationToken);

                document.Close();
            }

            cancellationToken.ThrowIfCancellationRequested();

            using (var stream = new FileStream(temporaryPath, FileMode.Open, FileAccess.Read, FileShare.Read))
            {
                Span<byte> signature = stackalloc byte[5];
                if (stream.Read(signature) != signature.Length ||
                    !Encoding.ASCII.GetString(signature).Equals("%PDF-", StringComparison.Ordinal))
                    throw new InvalidDataException("Tệp báo cáo được tạo không có chữ ký PDF hợp lệ.");
            }

            if (new FileInfo(temporaryPath).Length < 500)
                throw new InvalidDataException("Tệp PDF được tạo nhỏ bất thường.");

            File.Move(temporaryPath, fullPath, overwrite: true);
            return fullPath;
        }
        finally
        {
            try
            {
                if (File.Exists(temporaryPath))
                    File.Delete(temporaryPath);
            }
            catch (IOException)
            {
                // Preserve the primary export error; a leftover temp file is recoverable.
            }
        }
    }

    private sealed class ReportCanvas : IDisposable
    {
        private const float PageWidth = 595f;
        private const float PageHeight = 842f;
        private const float Margin = 42f;
        private const float BottomMargin = 52f;

        private readonly SKDocument _document;
        private readonly SKTypeface _normalTypeface;
        private readonly SKTypeface _boldTypeface;
        private readonly SKPaint _titlePaint;
        private readonly SKPaint _sectionPaint;
        private readonly SKPaint _bodyPaint;
        private readonly SKPaint _smallPaint;
        private readonly SKPaint _headerPaint;
        private readonly SKPaint _mutedPaint;
        private readonly SKPaint _accentPaint;
        private readonly SKPaint _warningPaint;
        private readonly SKPaint _rulePaint;
        private SKCanvas? _canvas;
        private float _y;
        private int _pageNumber;

        public ReportCanvas(SKDocument document)
        {
            _document = document;
            _normalTypeface = SKTypeface.FromFamilyName("Arial", SKFontStyle.Normal);
            _boldTypeface = SKTypeface.FromFamilyName("Arial", SKFontStyle.Bold);

            _titlePaint = CreateTextPaint(new SKColor(190, 30, 58), 19f, _boldTypeface);
            _sectionPaint = CreateTextPaint(new SKColor(34, 43, 57), 11f, _boldTypeface);
            _bodyPaint = CreateTextPaint(new SKColor(34, 43, 57), 9.2f, _normalTypeface);
            _smallPaint = CreateTextPaint(new SKColor(103, 113, 129), 8f, _normalTypeface);
            _headerPaint = CreateTextPaint(new SKColor(190, 30, 58), 8.5f, _boldTypeface);
            _mutedPaint = CreateTextPaint(new SKColor(103, 113, 129), 8f, _normalTypeface);
            _accentPaint = new SKPaint
            {
                Color = new SKColor(247, 239, 241),
                IsAntialias = true,
                Style = SKPaintStyle.Fill
            };
            _warningPaint = CreateTextPaint(new SKColor(153, 88, 20), 9.2f, _normalTypeface);
            _rulePaint = new SKPaint
            {
                Color = new SKColor(225, 229, 235),
                IsAntialias = true,
                StrokeWidth = 0.6f,
                Style = SKPaintStyle.Stroke
            };

            AddPage();
        }

        public void Write(SecurityReportData report, CancellationToken cancellationToken)
        {
            cancellationToken.ThrowIfCancellationRequested();

            WriteParagraph("BÁO CÁO TÌNH TRẠNG BẢO MẬT", _titlePaint, 19f, _titlePaint.Color, after: 5f);
            WriteParagraph(
                "Tạo lúc " + report.GeneratedAtUtc.ToLocalTime().ToString("dd/MM/yyyy HH:mm:ss") +
                " (giờ địa phương của thiết bị)",
                _smallPaint, 8f, _smallPaint.Color, after: 13f);

            var snapshot = report.Snapshot;
            WriteSection("1. TỔNG QUAN THIẾT BỊ");
            WriteParagraph("Hệ điều hành: " + RuntimeInformation.OSDescription);
            WriteParagraph("Kiến trúc tiến trình: " + RuntimeInformation.ProcessArchitecture);
            WriteParagraph("Microsoft Defender: " + (!snapshot.DefenderAvailable
                ? "Không đọc được trạng thái"
                : snapshot.DefenderActive ? "Đang bảo vệ chủ động" : "Không phải antivirus bảo vệ chủ động"));
            WriteParagraph("Chế độ Defender: " + ValueOrUnknown(snapshot.RunningMode));
            WriteParagraph("Antivirus: " + BoolLabel(snapshot.AntivirusEnabled));
            WriteParagraph("Bảo vệ thời gian thực: " + BoolLabel(snapshot.RealTimeProtectionEnabled));
            WriteParagraph("Behavior Monitor: " + BoolLabel(snapshot.BehaviorMonitorEnabled));
            WriteParagraph("IOAV Protection: " + BoolLabel(snapshot.IoavProtectionEnabled));
            WriteParagraph("Tamper Protection: " + BoolLabel(snapshot.TamperProtectionEnabled));
            WriteParagraph("Phiên bản dữ liệu nhận diện: " + ValueOrUnknown(snapshot.SignatureVersion));
            WriteParagraph("Cập nhật dữ liệu nhận diện: " +
                (snapshot.SignatureLastUpdatedUtc?.ToLocalTime().ToString("dd/MM/yyyy HH:mm:ss") ?? "Không xác định"));
            WriteParagraph("Tuổi lần quét nhanh: " + AgeLabel(snapshot.QuickScanAge));
            WriteParagraph("Tuổi lần quét toàn bộ: " + AgeLabel(snapshot.FullScanAge));
            WriteParagraph("Controlled Folder Access: " + CfaLabel(snapshot.ControlledFolderAccessMode));

            WriteSection("2. WINDOWS FIREWALL");
            if (snapshot.FirewallProfiles.Count == 0)
            {
                WriteParagraph("Không đọc được trạng thái các hồ sơ Firewall.", _warningPaint, 9.2f);
            }
            else
            {
                foreach (var profile in snapshot.FirewallProfiles)
                    WriteParagraph("- " + profile.Name + ": " + BoolLabel(profile.Enabled));
            }

            WriteSection("3. LỊCH SỬ PHÁT HIỆN MICROSOFT DEFENDER");
            var threatHistory = report.ThreatHistory;
            if (threatHistory is null)
            {
                WriteParagraph("Không truy vấn được lịch sử phát hiện trong lần tạo báo cáo này.", _warningPaint, 9.2f);
            }
            else if (!threatHistory.DefenderAvailable)
            {
                WriteParagraph(
                    "Lịch sử phát hiện không khả dụng: " + ValueOrUnknown(threatHistory.Error),
                    _warningPaint, 9.2f);
            }
            else if (threatHistory.Detections.Count == 0)
            {
                WriteParagraph(
                    "Không có bản ghi phát hiện được trả về. Điều này không phải chứng nhận thiết bị sạch.",
                    _mutedPaint, 8f);
            }
            else
            {
                WriteParagraph(
                    $"{threatHistory.Detections.Count} bản ghi; thời điểm đọc " +
                    threatHistory.CollectedAtUtc.ToLocalTime().ToString("dd/MM/yyyy HH:mm:ss") + ".");
                foreach (var detection in threatHistory.Detections
                    .OrderByDescending(x => x.DetectedAtUtc ?? DateTimeOffset.MinValue)
                    .Take(50))
                {
                    cancellationToken.ThrowIfCancellationRequested();
                    var when = detection.DetectedAtUtc?.ToLocalTime().ToString("dd/MM/yyyy HH:mm") ?? "Không rõ thời điểm";
                    var active = detection.IsActive switch
                    {
                        true => "Còn hoạt động theo Defender",
                        false when detection.ActionSuccess == true => "Defender báo xử lý thành công",
                        false => "Không còn hoạt động; cần xem lại trạng thái xử lý",
                        _ => "Trạng thái không xác định"
                    };
                    WriteParagraph(
                        $"{detection.ThreatName} | {detection.SeverityLabel} | {when}\n" +
                        $"Threat ID: {detection.ThreatId} | {active}",
                        _bodyPaint, 9.2f, indent: 8f, after: 5f);
                }
            }

            WriteSection("4. KHUYẾN NGHỊ BẢO MẬT");
            var recommendations = report.Recommendations ?? Array.Empty<SecurityRecommendation>();
            if (recommendations.Count == 0)
            {
                WriteParagraph("Không có khuyến nghị được cung cấp trong lần tạo báo cáo này.", _mutedPaint, 8f);
            }
            else
            {
                foreach (var item in recommendations)
                {
                    cancellationToken.ThrowIfCancellationRequested();
                    WriteParagraph($"[{item.Severity}] {item.Title}", _bodyPaint, 9.2f, after: 1f);
                    WriteParagraph(item.Finding, _smallPaint, 8f, indent: 8f, after: 1f);
                    WriteParagraph("Đề xuất: " + item.Recommendation, _bodyPaint, 9.2f, indent: 8f, after: 6f);
                }
            }

            WriteSection("5. LỊCH SỬ QUÉT GẦN ĐÂY");
            var scans = report.RecentScans ?? Array.Empty<ScanHistoryEntry>();
            if (scans.Count == 0)
            {
                WriteParagraph("Chưa có lịch sử quét cục bộ để đưa vào báo cáo.", _mutedPaint, 8f);
            }
            else
            {
                foreach (var scan in scans.OrderByDescending(x => x.StartedAtUtc).Take(10))
                {
                    cancellationToken.ThrowIfCancellationRequested();
                    var when = scan.StartedAtUtc.ToLocalTime().ToString("dd/MM/yyyy HH:mm");
                    var duration = TimeSpan.FromSeconds(Math.Max(0, scan.DurationSeconds)).ToString(@"hh\:mm\:ss");
                    WriteParagraph(
                        $"{when} | {scan.ScanType} | {scan.Status} | {scan.ItemCount} mục | {duration}",
                        _bodyPaint, 9.2f, after: 2f);
                    WriteParagraph(scan.Summary, _smallPaint, 8f, indent: 8f, after: 5f);
                }
            }

            WriteSection("6. PHẠM VI VÀ LƯU Ý");
            WriteParagraph(
                "Đây là ảnh chụp các trạng thái mà Windows và Microsoft Defender trả về tại thời điểm tạo báo cáo. " +
                "Giá trị không xác định không được coi là đang bật. Lịch sử phát hiện có thể chứa bản ghi cũ; " +
                "hãy xác minh trong Windows Security / Protection History. Báo cáo không chứng nhận thiết bị sạch tuyệt đối.");
            WriteParagraph(
                "RED SHIELD không tự thay đổi chính sách bảo vệ của Windows. Tệp PDF được tạo cục bộ theo vị trí lưu do người dùng chọn; " +
                "ứng dụng không tải báo cáo lên máy chủ.", _smallPaint, 8f, after: 4f);
        }

        private void WriteSection(string text)
        {
            EnsureSpace(30f);
            var canvas = _canvas!;
            canvas.DrawRect(new SKRect(Margin, _y - 13f, Margin + 4f, _y + 4f), _accentPaint);
            canvas.DrawText(text, Margin + 11f, _y, SKTextAlign.Left, _sectionPaint);
            _y += 23f;
        }

        private void WriteParagraph(
            string text,
            SKPaint? paint = null,
            float fontSize = 9.2f,
            SKColor? color = null,
            float indent = 0f,
            float after = 4f)
        {
            paint ??= _bodyPaint;
            var originalColor = paint.Color;
            if (color.HasValue)
                paint.Color = color.Value;

            try
            {
                var availableWidth = PageWidth - (Margin * 2f) - indent;
                var lineHeight = fontSize * 1.5f;

                foreach (var paragraph in (text ?? string.Empty).Replace("\r", string.Empty).Split('\n'))
                {
                    if (paragraph.Length == 0)
                    {
                        _y += lineHeight * 0.45f;
                        continue;
                    }

                    foreach (var line in Wrap(paragraph, paint, availableWidth))
                    {
                        EnsureSpace(lineHeight);
                        _canvas!.DrawText(line, Margin + indent, _y, SKTextAlign.Left, paint);
                        _y += lineHeight;
                    }
                }

                _y += after;
            }
            finally
            {
                paint.Color = originalColor;
            }
        }

        private static IEnumerable<string> Wrap(string text, SKPaint paint, float maxWidth)
        {
            var words = text.Split(' ', StringSplitOptions.RemoveEmptyEntries);
            if (words.Length == 0)
            {
                yield return string.Empty;
                yield break;
            }

            var line = string.Empty;
            foreach (var word in words)
            {
                var candidate = line.Length == 0 ? word : line + " " + word;
                if (line.Length > 0 && paint.MeasureText(candidate) > maxWidth)
                {
                    yield return line;
                    line = word;
                }
                else
                {
                    line = candidate;
                }
            }

            if (line.Length > 0)
                yield return line;
        }

        private void EnsureSpace(float height)
        {
            if (_y + height <= PageHeight - BottomMargin)
                return;

            AddPage();
        }

        private void AddPage()
        {
            if (_canvas is not null)
            {
                DrawFooter();
                _document.EndPage();
                _canvas = null;
            }

            _canvas = _document.BeginPage(PageWidth, PageHeight);
            _pageNumber++;
            _y = 58f;

            _canvas.DrawText(
                "RED SHIELD 2.0  |  BÁO CÁO BẢO MẬT",
                Margin, 30f, SKTextAlign.Left, _headerPaint);
            _canvas.DrawLine(Margin, 39f, PageWidth - Margin, 39f, _rulePaint);
        }

        private void DrawFooter()
        {
            if (_canvas is null) return;
            var footerY = PageHeight - 28f;
            _canvas.DrawLine(Margin, footerY - 9f, PageWidth - Margin, footerY - 9f, _rulePaint);
            _canvas.DrawText(
                "RED SHIELD 2.0 | Báo cáo bảo mật | Trang " + _pageNumber,
                Margin, footerY, SKTextAlign.Left, _mutedPaint);
        }

        public void Dispose()
        {
            if (_canvas is not null)
            {
                DrawFooter();
                _document.EndPage();
                _canvas = null;
            }

            _titlePaint.Dispose();
            _sectionPaint.Dispose();
            _bodyPaint.Dispose();
            _smallPaint.Dispose();
            _headerPaint.Dispose();
            _mutedPaint.Dispose();
            _accentPaint.Dispose();
            _warningPaint.Dispose();
            _rulePaint.Dispose();
            _normalTypeface.Dispose();
            _boldTypeface.Dispose();
        }

        private static SKPaint CreateTextPaint(SKColor color, float size, SKTypeface typeface) => new()
        {
            Color = color,
            IsAntialias = true,
            TextSize = size,
            Typeface = typeface,
            Style = SKPaintStyle.Fill
        };

        private static string BoolLabel(bool? value) => value switch
        {
            true => "Bật",
            false => "Tắt",
            _ => "Không xác định"
        };

        private static string ValueOrUnknown(string? value) =>
            string.IsNullOrWhiteSpace(value) ? "Không xác định" : value;

        private static string AgeLabel(int? days) =>
            days is null or < 0 ? "Không xác định" : $"{days} ngày";

        private static string CfaLabel(int? mode) => mode switch
        {
            0 => "Đang tắt",
            1 => "Đang bật",
            2 => "Chế độ kiểm tra (Audit)",
            _ => "Không xác định"
        };
    }
}
