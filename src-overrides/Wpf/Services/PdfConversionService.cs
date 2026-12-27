using System.Globalization;
using System.Text;
using System.Text.RegularExpressions;
using DocumentFormat.OpenXml;
using DocumentFormat.OpenXml.Packaging;
using PdfDocument = UglyToad.PdfPig.PdfDocument;
using PdfPage = UglyToad.PdfPig.Content.Page;
using UglyToad.PdfPig.Content;
using W = DocumentFormat.OpenXml.Wordprocessing;
using S = DocumentFormat.OpenXml.Spreadsheet;

namespace RedShield.Desktop.Services;

public enum PdfOfficeOutputFormat { Word, Excel }

public sealed record PdfConversionProgress(string Message, int Percent);

public sealed record PdfConversionResult(
    string OutputPath,
    int PageCount,
    IReadOnlyList<string> Warnings);

/// <summary>
/// Lightweight, text-layer PDF to Office conversion. It reconstructs text lines,
/// font styling and horizontal positions from PDF glyph geometry. It does not
/// execute PDF active content and never changes the source file.
/// </summary>
public sealed class PdfConversionService
{
    public const long MaximumInputBytes = 100L * 1024 * 1024;
    public const int MaximumPages = 250;

    private readonly DefenderService _defender;

    public PdfConversionService(DefenderService defender) =>
        _defender = defender ?? throw new ArgumentNullException(nameof(defender));

    public async Task<PdfConversionResult> ConvertAsync(
        string inputPath,
        string outputDirectory,
        PdfOfficeOutputFormat format,
        IProgress<PdfConversionProgress>? progress = null,
        CancellationToken cancellationToken = default)
    {
        var source = ValidateInput(inputPath);
        Directory.CreateDirectory(outputDirectory);
        var destinationFolder = Path.GetFullPath(outputDirectory);

        progress?.Report(new PdfConversionProgress("Đang quét tệp bằng Microsoft Defender…", 2));
        var scanned = await _defender.RunCustomScanAsync(
            new[] { source }, null, cancellationToken, disableRemediation: true);
        if (scanned.Items.Count == 0 || scanned.Items.Any(item => item.ExitCode != 0))
        {
            var detail = string.Join(Environment.NewLine,
                scanned.Items.Select(x => $"{x.Target}: mã {x.ExitCode} {x.Output}".Trim()));
            throw new InvalidOperationException(
                "Microsoft Defender không xác nhận PDF an toàn ở chế độ không remediation. " +
                "Không mở hoặc chuyển đổi tài liệu. Hãy kiểm tra Windows Security." +
                (string.IsNullOrWhiteSpace(detail) ? "" : Environment.NewLine + detail));
        }

        cancellationToken.ThrowIfCancellationRequested();
        var extension = format == PdfOfficeOutputFormat.Word ? ".docx" : ".xlsx";
        var outputPath = GetUniqueOutputPath(destinationFolder,
            Path.GetFileNameWithoutExtension(source), extension);
        var temporaryPath = Path.Combine(destinationFolder,
            "." + Path.GetFileName(outputPath) + "." + Guid.NewGuid().ToString("N") + ".tmp");

        try
        {
            progress?.Report(new PdfConversionProgress("Đang phân tích vị trí và định dạng ký tự…", 5));
            var pages = new List<ConvertedPage>();

            using (var document = PdfDocument.Open(source))
            {
                if (document.NumberOfPages < 1 || document.NumberOfPages > MaximumPages)
                    throw new InvalidDataException(
                        $"PDF có {document.NumberOfPages} trang; giới hạn hiện tại là {MaximumPages} trang.");

                for (var pageNumber = 1; pageNumber <= document.NumberOfPages; pageNumber++)
                {
                    cancellationToken.ThrowIfCancellationRequested();
                    var page = document.GetPage(pageNumber);
                    if (!double.IsFinite(page.Width) || !double.IsFinite(page.Height) ||
                        page.Width <= 0 || page.Height <= 0 || page.Width > 14400 || page.Height > 14400)
                        throw new InvalidDataException(
                            $"Kích thước trang {pageNumber} không hợp lệ hoặc vượt giới hạn xử lý an toàn.");

                    var extracted = ExtractTextPage(page, pageNumber);
                    if (extracted.Lines.Count == 0)
                    {
                        throw new InvalidDataException(
                            $"Trang {pageNumber} không có lớp văn bản có thể trích xuất. " +
                            "Bản chuyển đổi gọn chỉ xử lý PDF có văn bản; PDF scan/ảnh cần OCR riêng trước khi chuyển đổi.");
                    }

                    pages.Add(extracted);
                    progress?.Report(new PdfConversionProgress(
                        $"Đã phân tích trang {pageNumber}/{document.NumberOfPages}.",
                        Math.Min(78, 5 + pageNumber * 73 / document.NumberOfPages)));
                }
            }

            cancellationToken.ThrowIfCancellationRequested();
            progress?.Report(new PdfConversionProgress(
                format == PdfOfficeOutputFormat.Word
                    ? "Đang tái tạo đoạn văn và định dạng Word…"
                    : "Đang nhận diện vị trí cột và tạo Excel…", 84));

            if (format == PdfOfficeOutputFormat.Word)
                WriteWord(temporaryPath, pages);
            else
                WriteExcel(temporaryPath, pages);

            cancellationToken.ThrowIfCancellationRequested();
            ValidateOfficeFile(temporaryPath, format, pages.Count);
            File.Move(temporaryPath, outputPath, overwrite: false);
            progress?.Report(new PdfConversionProgress("Đã tạo và kiểm tra tệp đầu ra.", 100));

            var warnings = new[]
            {
                "Đã tái tạo văn bản, font gần tương đương, cỡ chữ tương đối, khoảng cách và vị trí cột từ dữ liệu PDF.",
                "Ảnh, logo, chữ ký, biểu đồ, ô gộp và đường viền bảng phức tạp chưa được tái tạo; hãy đối chiếu bố cục trước khi sử dụng chính thức.",
                "Excel suy ra cột từ các vị trí ngang lặp lại trên trang. PDF trình bày tự do không phải bảng dữ liệu có cấu trúc nên có thể cần căn chỉnh thủ công."
            };
            return new PdfConversionResult(outputPath, pages.Count, warnings);
        }
        catch
        {
            TryDelete(temporaryPath);
            throw;
        }
        finally
        {
            TryDelete(temporaryPath);
        }
    }

    private static string ValidateInput(string path)
    {
        if (string.IsNullOrWhiteSpace(path))
            throw new ArgumentException("Chưa chọn PDF.", nameof(path));
        var fullPath = Path.GetFullPath(path);
        var info = new FileInfo(fullPath);
        if (!info.Exists) throw new FileNotFoundException("Không tìm thấy PDF.", fullPath);
        if (info.Length < 8 || info.Length > MaximumInputBytes)
            throw new InvalidDataException("PDF phải có dung lượng từ 8 byte đến 100 MB.");
        using var stream = new FileStream(fullPath, FileMode.Open, FileAccess.Read, FileShare.Read);
        Span<byte> signature = stackalloc byte[5];
        if (stream.Read(signature) != signature.Length || !signature.SequenceEqual("%PDF-"u8))
            throw new InvalidDataException("Tệp đã chọn không có chữ ký PDF hợp lệ.");
        return fullPath;
    }

    private static ConvertedPage ExtractTextPage(PdfPage page, int pageNumber)
    {
        var glyphs = page.Letters
            .Where(letter => !string.IsNullOrEmpty(letter.Value) &&
                             letter.TextOrientation == TextOrientation.Horizontal &&
                             double.IsFinite(letter.Location.X) &&
                             double.IsFinite(letter.Location.Y) &&
                             double.IsFinite(letter.FontSize) &&
                             letter.FontSize > 0)
            .Select(letter => new GlyphPosition(
                letter.Value,
                letter.Location.X,
                letter.Location.Y,
                letter.Location.X + Math.Max(letter.Width, letter.BoundingBox.Width),
                letter.FontSize,
                NormalizeFontFamily(letter.FontName),
                IsBold(letter.FontName),
                IsItalic(letter.FontName)))
            .OrderByDescending(glyph => glyph.Baseline)
            .ThenBy(glyph => glyph.Left)
            .ToList();

        if (glyphs.Count == 0)
            return new ConvertedPage(pageNumber, page.Width, page.Height, 11, Array.Empty<ConvertedLine>());

        var medianFontSize = Median(glyphs.Select(glyph => glyph.FontSize).ToList());
        var lineGroups = new List<GlyphLine>();
        foreach (var glyph in glyphs)
        {
            // PDF glyphs on the same visual baseline can differ slightly because
            // of font metrics. Group by baseline, not by word top-edge.
            var tolerance = Math.Clamp(glyph.FontSize * 0.18, 1.1, 3.0);
            var line = lineGroups
                .Where(candidate => Math.Abs(candidate.Baseline - glyph.Baseline) <= tolerance)
                .OrderBy(candidate => Math.Abs(candidate.Baseline - glyph.Baseline))
                .FirstOrDefault();
            if (line is null)
            {
                line = new GlyphLine(glyph.Baseline);
                lineGroups.Add(line);
            }
            line.Glyphs.Add(glyph);
            line.RecalculateBaseline();
        }

        var lines = lineGroups
            .OrderByDescending(line => line.Baseline)
            .Select((line, index) => BuildLine(line, index, medianFontSize))
            .Where(line => !string.IsNullOrWhiteSpace(line.Text))
            .ToList();

        return new ConvertedPage(pageNumber, page.Width, page.Height, medianFontSize, lines);
    }

    private static ConvertedLine BuildLine(GlyphLine line, int index, double medianFontSize)
    {
        var glyphs = line.Glyphs.OrderBy(glyph => glyph.Left).ToList();
        var segments = new List<ConvertedSegment>();
        var runs = new List<ConvertedRun>();
        var text = new StringBuilder();
        var segmentLeft = glyphs[0].Left;
        var previousRight = glyphs[0].Left;
        var lastStyle = (FontFamily: string.Empty, Bold: false, Italic: false, FontSize: 0d);

        void FlushRun()
        {
            if (text.Length == 0) return;
            runs.Add(new ConvertedRun(
                text.ToString(),
                lastStyle.FontFamily,
                lastStyle.Bold,
                lastStyle.Italic,
                lastStyle.FontSize));
            text.Clear();
        }

        void FlushSegment()
        {
            FlushRun();
            if (runs.Count == 0) return;
            segments.Add(new ConvertedSegment(
                string.Concat(runs.Select(run => run.Text)),
                segmentLeft,
                previousRight,
                runs.ToList()));
            runs.Clear();
        }

        foreach (var glyph in glyphs)
        {
            var gap = glyph.Left - previousRight;
            var outputFontSize = Math.Clamp(11d * glyph.FontSize / Math.Max(1d, medianFontSize), 5d, 36d);
            var style = (glyph.FontFamily, glyph.Bold, glyph.Italic, outputFontSize);
            var columnGap = Math.Max(11d, medianFontSize * 1.05);
            var wordGap = Math.Max(1.1d, medianFontSize * 0.16);

            if (text.Length > 0 && gap > columnGap)
                FlushSegment();
            else if (text.Length > 0 && gap > wordGap &&
                     !char.IsWhiteSpace(text[^1]) && !string.IsNullOrWhiteSpace(glyph.Text))
            {
                FlushRun();
                lastStyle = style;
                text.Append(' ');
            }

            if (text.Length > 0 && style != lastStyle)
                FlushRun();
            if (text.Length == 0)
            {
                lastStyle = style;
                if (segments.Count > 0 && gap > columnGap)
                    segmentLeft = glyph.Left;
            }

            text.Append(glyph.Text);
            previousRight = glyph.Right;
        }

        FlushSegment();
        var lineText = string.Join("\t", segments.Select(segment => segment.Text));
        var left = segments.Count == 0 ? 36 : segments[0].Left;
        var fontSize = segments.SelectMany(segment => segment.Runs)
            .Select(run => run.FontSize).DefaultIfEmpty(11).Average();
        return new ConvertedLine(index, line.Baseline, left, fontSize, lineText, segments);
    }

    private static void WriteWord(string path, IReadOnlyList<ConvertedPage> pages)
    {
        using var document = WordprocessingDocument.Create(path, WordprocessingDocumentType.Document);
        var mainPart = document.AddMainDocumentPart();
        var body = new W.Body();

        foreach (var page in pages)
        {
            for (var index = 0; index < page.Lines.Count; index++)
            {
                var line = page.Lines[index];
                var next = index + 1 < page.Lines.Count ? page.Lines[index + 1] : null;
                var lineGap = next is null ? line.FontSize * 1.2 : line.Baseline - next.Baseline;
                var afterPoints = Math.Clamp(lineGap - line.FontSize * 1.05, 0, 120);
                var paragraphProperties = new W.ParagraphProperties();
                if (line.Segments.Count > 1)
                {
                    var tabs = new W.Tabs();
                    foreach (var segment in line.Segments.Skip(1))
                    {
                        var position = Math.Max(120, PointsToTwipsValue(segment.Left - line.Left));
                        tabs.Append(new W.TabStop { Val = W.TabStopValues.Left, Position = position });
                    }
                    paragraphProperties.Append(tabs);
                }
                paragraphProperties.Append(new W.SpacingBetweenLines
                {
                    After = PointsToTwips(afterPoints),
                    Line = PointsToTwips(line.FontSize * 1.05),
                    LineRule = W.LineSpacingRuleValues.Exact
                });
                paragraphProperties.Append(new W.Indentation
                {
                    Left = PointsToTwips(Math.Max(0, line.Left - 36))
                });

                var paragraph = new W.Paragraph(paragraphProperties);
                for (var segmentIndex = 0; segmentIndex < line.Segments.Count; segmentIndex++)
                {
                    if (segmentIndex > 0)
                        paragraph.Append(new W.Run(new W.TabChar()));

                    foreach (var run in line.Segments[segmentIndex].Runs)
                    {
                        var runProperties = new W.RunProperties(
                            new W.RunFonts
                            {
                                Ascii = run.FontFamily,
                                HighAnsi = run.FontFamily,
                                EastAsia = run.FontFamily
                            });
                        if (run.Bold) runProperties.Append(new W.Bold());
                        if (run.Italic) runProperties.Append(new W.Italic());
                        runProperties.Append(new W.FontSize { Val = PointsToHalfPoints(run.FontSize) });
                        paragraph.Append(new W.Run(runProperties,
                            new W.Text(run.Text) { Space = SpaceProcessingModeValues.Preserve }));
                    }
                }

                body.Append(paragraph);
            }

            if (page.Number != pages[^1].Number)
                body.Append(new W.Paragraph(new W.Run(new W.Break { Type = W.BreakValues.Page })));
        }

        var first = pages[0];
        var pageWidth = (uint)Math.Clamp(Math.Round(first.Width * 20), 7200, 31680);
        var pageHeight = (uint)Math.Clamp(Math.Round(first.Height * 20), 7200, 31680);
        var pageSize = new W.PageSize { Width = pageWidth, Height = pageHeight };
        if (pageWidth > pageHeight) pageSize.Orient = W.PageOrientationValues.Landscape;
        body.Append(new W.SectionProperties(
            pageSize,
            new W.PageMargin { Top = 720, Bottom = 720, Left = 720, Right = 720, Header = 360, Footer = 360 }));
        mainPart.Document = new W.Document(body);
        mainPart.Document.Save();
    }

    private static void WriteExcel(string path, IReadOnlyList<ConvertedPage> pages)
    {
        using var document = SpreadsheetDocument.Create(path, SpreadsheetDocumentType.Workbook);
        var workbookPart = document.AddWorkbookPart();
        workbookPart.Workbook = new S.Workbook();
        var sheets = workbookPart.Workbook.AppendChild(new S.Sheets());

        uint sheetId = 1;
        foreach (var page in pages)
        {
            var anchors = BuildColumnAnchors(page);
            var sheetData = new S.SheetData();
            var worksheetPart = workbookPart.AddNewPart<WorksheetPart>();
            var widths = Enumerable.Range(0, anchors.Count)
                .Select(column => Math.Clamp(
                    page.Lines.SelectMany(line => line.Segments)
                        .Where(segment => FindAnchor(anchors, segment.Left) == column)
                        .Select(segment => segment.Text.Length)
                        .DefaultIfEmpty(10).Max() * 1.15, 10, 48))
                .ToArray();

            var columns = new S.Columns();
            for (var column = 0; column < widths.Length; column++)
            {
                columns.Append(new S.Column
                {
                    Min = (uint)column + 1,
                    Max = (uint)column + 1,
                    Width = widths[column],
                    CustomWidth = true
                });
            }

            worksheetPart.Worksheet = new S.Worksheet(columns, sheetData);
            uint rowIndex = 1;
            foreach (var line in page.Lines)
            {
                var values = new string[anchors.Count];
                foreach (var segment in line.Segments)
                {
                    var column = FindAnchor(anchors, segment.Left);
                    if (column < 0 || column >= values.Length) continue;
                    values[column] = string.IsNullOrEmpty(values[column])
                        ? segment.Text
                        : values[column] + " " + segment.Text;
                }

                var row = new S.Row { RowIndex = rowIndex };
                for (var column = 0; column < values.Length; column++)
                {
                    if (string.IsNullOrWhiteSpace(values[column])) continue;
                    row.Append(new S.Cell
                    {
                        CellReference = ColumnName(column + 1) + rowIndex.ToString(CultureInfo.InvariantCulture),
                        DataType = S.CellValues.InlineString,
                        InlineString = new S.InlineString(
                            new S.Text(values[column]) { Space = SpaceProcessingModeValues.Preserve })
                    });
                }
                sheetData.Append(row);
                rowIndex++;
            }

            var sheetName = "Trang " + page.Number.ToString(CultureInfo.InvariantCulture);
            sheets.Append(new S.Sheet
            {
                Id = workbookPart.GetIdOfPart(worksheetPart),
                SheetId = sheetId++,
                Name = sheetName
            });
        }

        workbookPart.Workbook.Save();
    }

    private static List<double> BuildColumnAnchors(ConvertedPage page)
    {
        var positions = page.Lines.SelectMany(line => line.Segments)
            .Select(segment => segment.Left).OrderBy(x => x).ToList();
        var anchors = new List<double>();
        foreach (var position in positions)
        {
            if (anchors.Count == 0 || position - anchors[^1] > 12)
            {
                anchors.Add(position);
            }
            else
            {
                anchors[^1] = (anchors[^1] + position) / 2d;
            }
        }

        // Body text is not a table. Keep a single default column when no stable
        // repeated horizontal positions can be detected.
        if (anchors.Count > 24)
        {
            var repeated = positions.GroupBy(position => anchors.FindIndex(anchor => Math.Abs(anchor - position) <= 12))
                .Where(group => group.Count() >= 2)
                .Select(group => anchors[Math.Max(0, group.Key)])
                .Distinct().OrderBy(x => x).Take(24).ToList();
            return repeated.Count == 0 ? new List<double> { positions.FirstOrDefault(36) } : repeated;
        }

        return anchors.Count == 0 ? new List<double> { 36 } : anchors;
    }

    private static int FindAnchor(IReadOnlyList<double> anchors, double x)
    {
        var bestIndex = 0;
        var bestDistance = double.MaxValue;
        for (var index = 0; index < anchors.Count; index++)
        {
            var distance = Math.Abs(anchors[index] - x);
            if (distance < bestDistance)
            {
                bestDistance = distance;
                bestIndex = index;
            }
        }

        return bestDistance <= 14 ? bestIndex : -1;
    }

    private static void ValidateOfficeFile(string path, PdfOfficeOutputFormat format, int expectedPages)
    {
        var info = new FileInfo(path);
        if (!info.Exists || info.Length < 200)
            throw new InvalidDataException("Tệp Office được tạo không đầy đủ.");

        if (format == PdfOfficeOutputFormat.Word)
        {
            using var doc = WordprocessingDocument.Open(path, false);
            var body = doc.MainDocumentPart?.Document?.Body
                ?? throw new InvalidDataException("Tệp Word thiếu phần nội dung chính.");
            if (string.IsNullOrWhiteSpace(body.InnerText))
                throw new InvalidDataException("Tệp Word không chứa văn bản trích xuất.");
        }
        else
        {
            using var doc = SpreadsheetDocument.Open(path, false);
            var sheets = doc.WorkbookPart?.Workbook?.Sheets?.Elements<S.Sheet>().ToList()
                ?? throw new InvalidDataException("Tệp Excel thiếu danh sách trang tính.");
            if (sheets.Count != expectedPages || sheets.Count == 0)
                throw new InvalidDataException("Số trang tính trong tệp Excel không khớp số trang PDF.");
            if (!doc.WorkbookPart!.WorksheetParts.Any(part =>
                    part.Worksheet.GetFirstChild<S.SheetData>()?.Elements<S.Row>().Any() == true))
                throw new InvalidDataException("Tệp Excel không chứa hàng dữ liệu.");
        }
    }

    public static Task RunExportSmokeTestAsync()
    {
        var folder = Path.Combine(Path.GetTempPath(), "KsvPdfExportSelfTest-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(folder);
        try
        {
            var pdfPath = Path.Combine(folder, "source.pdf");
            File.WriteAllBytes(pdfPath, CreateTablePdfFixture());

            ConvertedPage page;
            using (var pdf = PdfDocument.Open(pdfPath))
            {
                if (pdf.NumberOfPages != 1)
                    throw new InvalidDataException("PDF smoke fixture must contain one page.");
                page = ExtractTextPage(pdf.GetPage(1), 1);
            }

            if (page.Lines.Count < 4)
                throw new InvalidDataException("PDF text line grouping did not retain all sample rows.");
            if (page.Lines.Count(line => line.Segments.Count >= 2) < 3)
                throw new InvalidDataException("PDF column segmentation did not detect the repeated sample table columns.");

            var pages = new List<ConvertedPage> { page };
            var word = Path.Combine(folder, "self-test.docx");
            var excel = Path.Combine(folder, "self-test.xlsx");
            WriteWord(word, pages);
            WriteExcel(excel, pages);
            ValidateOfficeFile(word, PdfOfficeOutputFormat.Word, pages.Count);
            ValidateOfficeFile(excel, PdfOfficeOutputFormat.Excel, pages.Count);

            using var wordDoc = WordprocessingDocument.Open(word, false);
            if (!wordDoc.MainDocumentPart!.Document.Body!.InnerText.Contains("Invoice Summary", StringComparison.Ordinal))
                throw new InvalidDataException("Word output is missing the PDF title.");

            using var excelDoc = SpreadsheetDocument.Open(excel, false);
            var rows = excelDoc.WorkbookPart!.WorksheetParts.First()
                .Worksheet.GetFirstChild<S.SheetData>()!.Elements<S.Row>().ToList();
            if (rows.Count < 4 || rows.Count(row => row.Elements<S.Cell>().Count() >= 3) < 3)
                throw new InvalidDataException("Excel output did not reconstruct the repeated sample table columns.");

            return Task.CompletedTask;
        }
        finally
        {
            try { Directory.Delete(folder, recursive: true); } catch { }
        }
    }

    private static byte[] CreateTablePdfFixture()
    {
        const string content =
            "BT /F2 16 Tf 50 790 Td (Invoice Summary) Tj ET\n" +
            "BT /F2 10 Tf 50 750 Td (Item) Tj ET\n" +
            "BT /F2 10 Tf 220 750 Td (Quantity) Tj ET\n" +
            "BT /F2 10 Tf 350 750 Td (Price) Tj ET\n" +
            "BT /F1 10 Tf 50 730 Td (Widget A) Tj ET\n" +
            "BT /F1 10 Tf 220 730 Td (2) Tj ET\n" +
            "BT /F1 10 Tf 350 730 Td ($10.00) Tj ET\n" +
            "BT /F1 10 Tf 50 710 Td (Widget B) Tj ET\n" +
            "BT /F1 10 Tf 220 710 Td (1) Tj ET\n" +
            "BT /F1 10 Tf 350 710 Td ($5.00) Tj ET";

        var objects = new[]
        {
            "<< /Type /Catalog /Pages 2 0 R >>",
            "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
            "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 4 0 R /F2 6 0 R >> >> /Contents 5 0 R >>",
            "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
            $"<< /Length {Encoding.ASCII.GetByteCount(content)} >>\nstream\n{content}\nendstream",
            "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>"
        };

        using var buffer = new MemoryStream();
        using var writer = new StreamWriter(buffer, Encoding.ASCII, 1024, leaveOpen: true);
        writer.NewLine = "\n";
        writer.Write("%PDF-1.4\n");
        writer.Flush();
        var offsets = new List<long> { 0 };
        for (var index = 0; index < objects.Length; index++)
        {
            offsets.Add(buffer.Position);
            writer.Write($"{index + 1} 0 obj\n{objects[index]}\nendobj\n");
            writer.Flush();
        }

        var xrefOffset = buffer.Position;
        writer.Write($"xref\n0 {objects.Length + 1}\n0000000000 65535 f \n");
        foreach (var offset in offsets.Skip(1))
            writer.Write(offset.ToString("D10", CultureInfo.InvariantCulture) + " 00000 n \n");
        writer.Write($"trailer\n<< /Size {objects.Length + 1} /Root 1 0 R >>\nstartxref\n{xrefOffset}\n%%EOF\n");
        writer.Flush();
        return buffer.ToArray();
    }

    private static string NormalizeFontFamily(string? name)
    {
        if (string.IsNullOrWhiteSpace(name)) return "Aptos";
        var clean = Regex.Replace(name, @"^[A-Z]{6}\+", string.Empty);
        clean = clean.Split(',')[0].Replace("-", string.Empty).Trim();
        var lower = clean.ToLowerInvariant();
        if (lower.Contains("times") || lower.Contains("serif")) return "Times New Roman";
        if (lower.Contains("courier") || lower.Contains("mono")) return "Courier New";
        if (lower.Contains("arial") || lower.Contains("helvetica") || lower.Contains("sans")) return "Arial";
        if (lower.Contains("calibri")) return "Calibri";
        if (lower.Contains("symbol")) return "Symbol";
        return "Aptos";
    }

    private static bool IsBold(string? name) =>
        name?.Contains("bold", StringComparison.OrdinalIgnoreCase) == true ||
        name?.Contains("black", StringComparison.OrdinalIgnoreCase) == true ||
        name?.Contains("demi", StringComparison.OrdinalIgnoreCase) == true;

    private static bool IsItalic(string? name) =>
        name?.Contains("italic", StringComparison.OrdinalIgnoreCase) == true ||
        name?.Contains("oblique", StringComparison.OrdinalIgnoreCase) == true;

    private static double Median(IReadOnlyList<double> values)
    {
        if (values.Count == 0) return 11;
        var sorted = values.OrderBy(value => value).ToArray();
        var middle = sorted.Length / 2;
        return sorted.Length % 2 == 0
            ? (sorted[middle - 1] + sorted[middle]) / 2d
            : sorted[middle];
    }

    private static int PointsToTwipsValue(double points) =>
        Math.Clamp((int)Math.Round(points * 20), 0, 31680);

    private static string PointsToTwips(double points) =>
        PointsToTwipsValue(points).ToString(CultureInfo.InvariantCulture);

    private static string PointsToHalfPoints(double points) =>
        Math.Clamp((int)Math.Round(points * 2), 10, 72).ToString(CultureInfo.InvariantCulture);

    private static string ColumnName(int column)
    {
        var result = string.Empty;
        while (column > 0)
        {
            column--;
            result = (char)('A' + column % 26) + result;
            column /= 26;
        }
        return result;
    }

    private static string GetUniqueOutputPath(string folder, string baseName, string extension)
    {
        var safeName = string.Join("_",
            baseName.Split(Path.GetInvalidFileNameChars(), StringSplitOptions.RemoveEmptyEntries));
        if (string.IsNullOrWhiteSpace(safeName)) safeName = "PDF";
        var candidate = Path.Combine(folder, safeName + extension);
        var suffix = 1;
        while (File.Exists(candidate))
        {
            var suffixText = suffix.ToString(CultureInfo.InvariantCulture);
            suffix++;
            candidate = Path.Combine(folder, safeName + "-converted-" + suffixText + extension);
        }
        return candidate;
    }

    private static void TryDelete(string path)
    {
        try { if (File.Exists(path)) File.Delete(path); }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }

    private sealed record GlyphPosition(
        string Text, double Left, double Baseline, double Right,
        double FontSize, string FontFamily, bool Bold, bool Italic);

    private sealed record ConvertedRun(
        string Text, string FontFamily, bool Bold, bool Italic, double FontSize);

    private sealed record ConvertedSegment(
        string Text, double Left, double Right, IReadOnlyList<ConvertedRun> Runs);

    private sealed record ConvertedLine(
        int Index, double Baseline, double Left, double FontSize,
        string Text, IReadOnlyList<ConvertedSegment> Segments);

    private sealed record ConvertedPage(
        int Number, double Width, double Height, double MedianFontSize,
        IReadOnlyList<ConvertedLine> Lines);

    private sealed class GlyphLine(double baseline)
    {
        public double Baseline { get; private set; } = baseline;
        public List<GlyphPosition> Glyphs { get; } = new();
        public void RecalculateBaseline() =>
            Baseline = Glyphs.Average(glyph => glyph.Baseline);
    }
}