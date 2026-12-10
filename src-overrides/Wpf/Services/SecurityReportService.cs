using System.Runtime.InteropServices;
using PdfSharpCore;
using System.Text;
using PdfSharpCore.Drawing;
using PdfSharpCore.Fonts;
using PdfSharpCore.Pdf;
using PdfSharpCore.Utils;

namespace RedShield.Desktop.Services;

public sealed record SecurityReportData(
    SecurityHealthSnapshot Snapshot,
    ThreatDetectionSnapshot? ThreatHistory,
    IReadOnlyList<SecurityRecommendation> Recommendations,
    IReadOnlyList<ScanHistoryEntry> RecentScans,
    DateTimeOffset GeneratedAtUtc);

/// <summary>
/// Creates an offline PDF snapshot of observed Windows security posture.
/// The report is written only to the user-selected local path.
/// </summary>
public sealed class SecurityReportService
{
    private static readonly object FontResolverGate = new();
    private static bool _fontResolverInitialized;

    public Task<string> ExportPdfAsync(
        string destinationPath,
        SecurityReportData report,
        CancellationToken cancellationToken = default)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(destinationPath);
        ArgumentNullException.ThrowIfNull(report);
        ArgumentNullException.ThrowIfNull(report.Snapshot);

        return Task.Run(() => WritePdf(destinationPath, report), cancellationToken);
    }

    private static string WritePdf(string destinationPath, SecurityReportData report)
    {
        EnsureFontResolver();

        var fullPath = Path.GetFullPath(destinationPath);
        var directory = Path.GetDirectoryName(fullPath);
        if (string.IsNullOrWhiteSpace(directory))
            throw new InvalidOperationException("Không xác định được thư mục lưu báo cáo.");

        Directory.CreateDirectory(directory);
        var temporaryPath = fullPath + "." + Guid.NewGuid().ToString("N") + ".tmp";

        try
        {
            using (var document = new PdfDocument())
            {
                document.Info.Title = "RED SHIELD - Báo cáo tình trạng bảo mật";
                document.Info.Author = "RED SHIELD";
                document.Info.Subject = "Ảnh chụp trạng thái Windows Defender, Firewall và lịch sử quét";
                document.Info.Creator = "RED SHIELD 2.0";

                using (var canvas = new ReportCanvas(document))
                    canvas.Write(report);

                document.Save(temporaryPath);
            }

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

    private static void EnsureFontResolver()
    {
        lock (FontResolverGate)
        {
            if (_fontResolverInitialized) return;
            GlobalFontSettings.FontResolver = new FontResolver();
            _fontResolverInitialized = true;
        }
    }

    private sealed class ReportCanvas : IDisposable
    {
        private const double Margin = 42;
        private const double BottomMargin = 52;

        private readonly PdfDocument _document;
        private readonly XFont _titleFont = new("Arial", 19, XFontStyle.Bold);
        private readonly XFont _sectionFont = new("Arial", 11, XFontStyle.Bold);
        private readonly XFont _bodyFont = new("Arial", 9.2, XFontStyle.Regular);
        private readonly XFont _smallFont = new("Arial", 8, XFontStyle.Regular);
        private readonly XFont _headerFont = new("Arial", 8.5, XFontStyle.Bold);
        private readonly XBrush _ink = new XSolidBrush(XColor.FromArgb(255, 34, 43, 57));
        private readonly XBrush _muted = new XSolidBrush(XColor.FromArgb(255, 103, 113, 129));
        private readonly XBrush _accent = new XSolidBrush(XColor.FromArgb(255, 190, 30, 58));
        private readonly XBrush _warning = new XSolidBrush(XColor.FromArgb(255, 153, 88, 20));
        private PdfPage? _page;
        private XGraphics? _graphics;
        private double _y;
        private int _pageNumber;

        public ReportCanvas(PdfDocument document)
        {
            _document = document;
            AddPage();
        }

        public void Write(SecurityReportData report)
        {
            WriteParagraph("BÁO CÁO TÌNH TRẠNG BẢO MẬT", _titleFont, _accent, after: 5);
            WriteParagraph(
                "Tạo lúc " + report.GeneratedAtUtc.ToLocalTime().ToString("dd/MM/yyyy HH:mm:ss") +
                " (giờ địa phương của thiết bị)",
                _smallFont, _muted, after: 13);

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
                WriteParagraph("Không đọc được trạng thái các hồ sơ Firewall.", _bodyFont, _warning);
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
                WriteParagraph("Không truy vấn được lịch sử phát hiện trong lần tạo báo cáo này.", _bodyFont, _warning);
            }
            else if (!threatHistory.DefenderAvailable)
            {
                WriteParagraph(
                    "Lịch sử phát hiện không khả dụng: " + ValueOrUnknown(threatHistory.Error),
                    _bodyFont, _warning);
            }
            else if (threatHistory.Detections.Count == 0)
            {
                WriteParagraph(
                    "Không có bản ghi phát hiện được trả về. Điều này không phải chứng nhận thiết bị sạch.",
                    _bodyFont, _muted);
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
                        _bodyFont, _ink, indent: 8, after: 5);
                }
            }

            WriteSection("4. KHUYẾN NGHỊ BẢO MẬT");
            var recommendations = report.Recommendations ?? Array.Empty<SecurityRecommendation>();
            if (recommendations.Count == 0)
            {
                WriteParagraph("Không có khuyến nghị được cung cấp trong lần tạo báo cáo này.", _bodyFont, _muted);
            }
            else
            {
                foreach (var item in recommendations)
                {
                    WriteParagraph($"[{item.Severity}] {item.Title}", _bodyFont, _ink, after: 1);
                    WriteParagraph(item.Finding, _smallFont, _muted, indent: 8, after: 1);
                    WriteParagraph("Đề xuất: " + item.Recommendation, _smallFont, _ink, indent: 8, after: 6);
                }
            }

            WriteSection("5. LỊCH SỬ QUÉT GẦN ĐÂY");
            var scans = report.RecentScans ?? Array.Empty<ScanHistoryEntry>();
            if (scans.Count == 0)
            {
                WriteParagraph("Chưa có lịch sử quét cục bộ để đưa vào báo cáo.", _bodyFont, _muted);
            }
            else
            {
                foreach (var scan in scans.OrderByDescending(x => x.StartedAtUtc).Take(10))
                {
                    var when = scan.StartedAtUtc.ToLocalTime().ToString("dd/MM/yyyy HH:mm");
                    var duration = TimeSpan.FromSeconds(Math.Max(0, scan.DurationSeconds)).ToString(@"hh\:mm\:ss");
                    WriteParagraph(
                        $"{when} | {scan.ScanType} | {scan.Status} | {scan.ItemCount} mục | {duration}",
                        _bodyFont, _ink, after: 2);
                    WriteParagraph(scan.Summary, _smallFont, _muted, indent: 8, after: 5);
                }
            }

            WriteSection("6. PHẠM VI VÀ LƯU Ý");
            WriteParagraph(
                "Đây là ảnh chụp các trạng thái mà Windows và Microsoft Defender trả về tại thời điểm tạo báo cáo. " +
                "Giá trị không xác định không được coi là đang bật. Lịch sử phát hiện có thể chứa bản ghi cũ; " +
                "hãy xác minh trong Windows Security / Protection History. Báo cáo không chứng nhận thiết bị sạch tuyệt đối.");
            WriteParagraph(
                "RED SHIELD không tự thay đổi chính sách bảo vệ của Windows. Tệp PDF được tạo cục bộ theo vị trí lưu do người dùng chọn; " +
                "ứng dụng không tải báo cáo lên máy chủ.", _smallFont, _muted, after: 4);
        }

        private void WriteSection(string text)
        {
            EnsureSpace(30);
            var graphics = _graphics!;
            graphics.DrawRectangle(
                new XSolidBrush(XColor.FromArgb(255, 247, 239, 241)),
                Margin, _y - 13, 4, 17);
            graphics.DrawString(text, _sectionFont, _ink, new XPoint(Margin + 11, _y));
            _y += 23;
        }

        private void WriteParagraph(
            string text,
            XFont? font = null,
            XBrush? brush = null,
            double indent = 0,
            double after = 4)
        {
            font ??= _bodyFont;
            brush ??= _ink;
            var availableWidth = _page!.Width.Point - (Margin * 2) - indent;
            var lineHeight = font.Size * 1.5;

            foreach (var paragraph in (text ?? string.Empty).Replace("\r", string.Empty).Split('\n'))
            {
                if (paragraph.Length == 0)
                {
                    _y += lineHeight * 0.45;
                    continue;
                }

                foreach (var line in Wrap(paragraph, font, availableWidth))
                {
                    EnsureSpace(lineHeight);
                    _graphics!.DrawString(line, font, brush, new XPoint(Margin + indent, _y));
                    _y += lineHeight;
                }
            }

            _y += after;
        }

        private IEnumerable<string> Wrap(string text, XFont font, double maxWidth)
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
                if (line.Length > 0 && _graphics!.MeasureString(candidate, font).Width > maxWidth)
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

        private void EnsureSpace(double height)
        {
            if (_y + height <= _page!.Height.Point - BottomMargin)
                return;
            AddPage();
        }

        private void AddPage()
        {
            if (_graphics is not null && _page is not null)
            {
                var footerY = _page.Height.Point - 28;
                _graphics.DrawLine(
                    new XPen(XColor.FromArgb(255, 225, 229, 235), 0.6),
                    Margin, footerY - 9, _page.Width.Point - Margin, footerY - 9);
                _graphics.DrawString(
                    "RED SHIELD 2.0 | Báo cáo bảo mật | Trang " + _pageNumber,
                    _smallFont, _muted, new XPoint(Margin, footerY));
                _graphics.Dispose();
            }

            _page = _document.AddPage();
            _page.Size = PageSize.A4;
            _graphics = XGraphics.FromPdfPage(_page);
            _pageNumber++;
            _y = 58;

            _graphics.DrawString(
                "RED SHIELD 2.0  |  BÁO CÁO BẢO MẬT",
                _headerFont, _accent, new XPoint(Margin, 30));
            _graphics.DrawLine(
                new XPen(XColor.FromArgb(255, 225, 229, 235), 0.6),
                Margin, 39, _page.Width.Point - Margin, 39);
        }

        public void Dispose()
        {
            if (_graphics is null || _page is null) return;
            var footerY = _page.Height.Point - 28;
            _graphics.DrawLine(
                new XPen(XColor.FromArgb(255, 225, 229, 235), 0.6),
                Margin, footerY - 9, _page.Width.Point - Margin, footerY - 9);
            _graphics.DrawString(
                "RED SHIELD 2.0 | Báo cáo bảo mật | Trang " + _pageNumber,
                _smallFont, _muted, new XPoint(Margin, footerY));
            _graphics.Dispose();
            _graphics = null;
        }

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
