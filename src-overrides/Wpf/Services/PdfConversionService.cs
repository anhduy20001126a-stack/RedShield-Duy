using System.Diagnostics;
using System.Globalization;
using System.Text;
using DocumentFormat.OpenXml;
using DocumentFormat.OpenXml.Packaging;
using PdfDocument = UglyToad.PdfPig.PdfDocument;
using PdfPage = UglyToad.PdfPig.Content.Page;
using UglyToad.PdfPig.Graphics.Colors;
using UglyToad.PdfPig.Rendering.Skia;
using UglyToad.PdfPig.DocumentLayoutAnalysis.WordExtractor;
using TesseractOCR;
using TesseractOCR.Enums;
using TesseractOCR.Pix;
using W = DocumentFormat.OpenXml.Wordprocessing;
using S = DocumentFormat.OpenXml.Spreadsheet;

namespace RedShield.Desktop.Services;

public enum PdfOfficeOutputFormat { Word, Excel }

public sealed record PdfConversionProgress(string Message, int Percent);

public sealed record PdfConversionResult(
    string OutputPath,
    int PageCount,
    int OcrPageCount,
    IReadOnlyList<string> Warnings);

/// <summary>
/// Offline PDF-to-Office conversion. Microsoft Defender scans the source with
/// remediation disabled before PdfPig or OCR opens it. PDF scripts/macros are never executed.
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
        bool enableOcr,
        string ocrLanguage,
        IProgress<PdfConversionProgress>? progress = null,
        CancellationToken cancellationToken = default)
    {
        var source = ValidateInput(inputPath);
        Directory.CreateDirectory(outputDirectory);
        var destinationFolder = Path.GetFullPath(outputDirectory);
        var scanned = await _defender.RunCustomScanAsync(
            new[] { source }, null, cancellationToken, disableRemediation: true);
        if (scanned.Items.Count == 0 || scanned.Items.Any(item => item.ExitCode != 0))
        {
            var detail = string.Join(Environment.NewLine,
                scanned.Items.Select(x => $"{x.Target}: mã {x.ExitCode} {x.Output}".Trim()));
            throw new InvalidOperationException(
                "Microsoft Defender không xác nhận PDF an toàn ở chế độ quét không remediation. " +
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
            progress?.Report(new PdfConversionProgress("Đang phân tích cấu trúc PDF…", 3));
            var pages = new List<ConvertedPage>();
            var warnings = new List<string>();
            var ocrPages = 0;
            var tessData = Path.Combine(AppContext.BaseDirectory, "tessdata");
            if (enableOcr && ocrLanguage is not ("vie" or "eng"))
                throw new ArgumentException("Ngôn ngữ OCR không được hỗ trợ.", nameof(ocrLanguage));
            if (enableOcr)
            {
                var trainedData = Path.Combine(tessData, ocrLanguage + ".traineddata");
                if (!File.Exists(trainedData))
                    throw new FileNotFoundException(
                        $"Thiếu dữ liệu OCR {ocrLanguage}. Hãy cài lại ứng dụng để khôi phục gói ngôn ngữ.", trainedData);
            }
            var selectedLanguage = ocrLanguage == "vie" ? Language.Vietnamese : Language.English;
            using var engine = enableOcr
                ? new Engine(tessData, selectedLanguage, EngineMode.LstmOnly)
                : null;

            using (var document = PdfDocument.Open(source, SkiaRenderingParsingOptions.Instance))
            {
                if (document.NumberOfPages < 1 || document.NumberOfPages > MaximumPages)
                    throw new InvalidDataException($"PDF có {document.NumberOfPages} trang; giới hạn hiện tại là {MaximumPages} trang.");

                document.AddSkiaPageFactory();
                for (var pageNumber = 1; pageNumber <= document.NumberOfPages; pageNumber++)
                {
                    cancellationToken.ThrowIfCancellationRequested();
                    var page = document.GetPage(pageNumber);
                    if (!double.IsFinite(page.Width) || !double.IsFinite(page.Height) ||
                        page.Width <= 0 || page.Height <= 0 ||
                        page.Width > 14400 || page.Height > 14400)
                        throw new InvalidDataException($"Kích thước trang {pageNumber} không hợp lệ hoặc vượt giới hạn xử lý an toàn.");
                    if (enableOcr)
                    {
                        var renderWidth = page.Width * 1.8;
                        var renderHeight = page.Height * 1.8;
                        if (renderWidth * renderHeight > 24_000_000)
                            throw new InvalidDataException($"Trang {pageNumber} quá lớn để OCR an toàn. Hãy giảm kích thước hoặc độ phân giải PDF.");
                    }
                    var pageData = ExtractTextPage(page, pageNumber);
                    if (pageData.Lines.Count == 0 && !string.IsNullOrWhiteSpace(page.Text))
                    {
                        pageData = new ConvertedPage(pageNumber, page.Width, page.Height,
                            page.Text.Split('\n', StringSplitOptions.RemoveEmptyEntries)
                                .Select((line, index) => new ConvertedLine(index, 36, line.Trim(),
                                    new List<string> { line.Trim() }))
                                .Where(line => !string.IsNullOrWhiteSpace(line.Text)).ToList(), false);
                    }
                    if (pageData.Lines.Count == 0 && enableOcr && engine is not null)
                    {
                        progress?.Report(new PdfConversionProgress(
                            $"Trang {pageNumber}/{document.NumberOfPages}: đang nhận dạng OCR…",
                            Math.Min(85, 5 + pageNumber * 80 / document.NumberOfPages)));
                        var recognized = RecognizePage(document, pageNumber, engine, cancellationToken);
                        pageData = new ConvertedPage(pageNumber, page.Width, page.Height,
                            recognized.Split(new[] { "\r\n", "\n" }, StringSplitOptions.RemoveEmptyEntries)
                                .Select((line, index) => new ConvertedLine(index, 36, line.Trim(),
                                    new List<string> { line.Trim() }))
                                .Where(line => !string.IsNullOrWhiteSpace(line.Text)).ToList(),
                            true);
                        if (pageData.Lines.Count > 0) ocrPages++;
                    }
                    else
                    {
                        progress?.Report(new PdfConversionProgress(
                            $"Đã đọc trang {pageNumber}/{document.NumberOfPages}.",
                            Math.Min(85, 5 + pageNumber * 80 / document.NumberOfPages)));
                    }

                    if (pageData.Lines.Count == 0)
                        warnings.Add($"Trang {pageNumber} không có lớp văn bản hoặc OCR không nhận dạng được nội dung.");
                    pages.Add(pageData);
                }
            }
            cancellationToken.ThrowIfCancellationRequested();
            if (pages.All(p => p.Lines.Count == 0))
                throw new InvalidDataException(
                    enableOcr
                        ? "Không trích xuất được văn bản. PDF có thể bị lỗi, mã hóa hoặc bản scan có chất lượng quá thấp."
                        : "PDF không có lớp văn bản. Hãy bật OCR để xử lý PDF scan.");

            if (ocrPages > 0)
                warnings.Add($"{ocrPages} trang được nhận dạng bằng OCR; cần rà soát lại số liệu, dấu tiếng Việt và bảng biểu.");
            warnings.Add("Ảnh, chữ ký, biểu mẫu tương tác, liên kết và bố cục đồ họa phức tạp không được tái tạo đầy đủ.");
            warnings.Add("Bảng Excel được suy ra từ khoảng cách giữa các từ; hãy đối chiếu với PDF gốc trước khi sử dụng.");

            progress?.Report(new PdfConversionProgress(
                format == PdfOfficeOutputFormat.Word ? "Đang tạo tài liệu Word…" : "Đang tạo bảng tính Excel…", 90));
            if (format == PdfOfficeOutputFormat.Word)
                WriteWord(temporaryPath, pages);
            else
                WriteExcel(temporaryPath, pages);

            cancellationToken.ThrowIfCancellationRequested();
            ValidateOfficeFile(temporaryPath, format, pages.Count);
            File.Move(temporaryPath, outputPath, overwrite: false);
            progress?.Report(new PdfConversionProgress("Đã tạo và kiểm tra tệp đầu ra.", 100));

            return new PdfConversionResult(outputPath, pages.Count, ocrPages, warnings);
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
        if (stream.Read(signature) != signature.Length ||
            !signature.SequenceEqual("%PDF-"u8))
            throw new InvalidDataException("Tệp đã chọn không có chữ ký PDF hợp lệ.");
        return fullPath;
    }

    private static ConvertedPage ExtractTextPage(PdfPage page, int pageNumber)
    {
        var words = page.GetWords()
            .Where(w => !string.IsNullOrWhiteSpace(w.Text))
            .Select(w => new WordPosition(w.Text, w.BoundingBox.Left,
                w.BoundingBox.Right, w.BoundingBox.Top))
            .OrderByDescending(w => w.Top)
            .ThenBy(w => w.Left)
            .ToList();

        var groups = new List<LineGroup>();
        foreach (var word in words)
        {
            var top = word.Top;
            var group = groups.LastOrDefault(g => Math.Abs(g.Top - top) <= 3.2);
            if (group is null)
            {
                group = new LineGroup(top);
                groups.Add(group);
            }
            group.Words.Add(word);
        }

        var lines = groups
            .OrderByDescending(g => g.Top)
            .Select((g, index) =>
            {
                var ordered = g.Words.OrderBy(w => w.BoundingBox.Left).ToList();
                var cells = new List<string>();
                var current = new StringBuilder();
                var previousRight = double.NaN;
                foreach (var word in ordered)
                {
                    var left = word.Left;
                    if (current.Length > 0 && left - previousRight > 24)
                    {
                        cells.Add(current.ToString().Trim());
                        current.Clear();
                    }
                    if (current.Length > 0) current.Append(' ');
                    current.Append(word.Text);
                    previousRight = word.Right;
                }
                if (current.Length > 0) cells.Add(current.ToString().Trim());
                var text = string.Join("    ", cells);
                var leftEdge = ordered.Count == 0 ? 36 : ordered[0].Left;
                return new ConvertedLine(index, leftEdge, text, cells);
            })
            .Where(l => !string.IsNullOrWhiteSpace(l.Text))
            .ToList();

        return new ConvertedPage(pageNumber, page.Width, page.Height, lines, false);
    }

    private static string RecognizePage(
        PdfDocument document, int pageNumber, Engine engine, CancellationToken cancellationToken)
    {
        cancellationToken.ThrowIfCancellationRequested();
        var tempImage = Path.Combine(Path.GetTempPath(), "ksv-pdf-ocr-" + Guid.NewGuid().ToString("N") + ".png");
        try
        {
            using (var png = document.GetPageAsPng(pageNumber, 1.8, RGBColor.White))
            using (var stream = new FileStream(tempImage, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                png.WriteTo(stream);

            cancellationToken.ThrowIfCancellationRequested();
            using var image = Pix.Image.LoadFromFile(tempImage);
            using var result = engine.Process(image);
            return result.Text ?? string.Empty;
        }
        finally { TryDelete(tempImage); }
    }

    private static void WriteWord(string path, IReadOnlyList<ConvertedPage> pages)
    {
        using var document = WordprocessingDocument.Create(path, WordprocessingDocumentType.Document);
        var mainPart = document.AddMainDocumentPart();
        var body = new W.Body();

        foreach (var page in pages)
        {
            foreach (var line in page.Lines)
            {
                var runProperties = new W.RunProperties(
                    new W.RunFonts { Ascii = "Aptos", HighAnsi = "Aptos", EastAsia = "Aptos" },
                    new W.FontSize { Val = "22" });
                var run = new W.Run(runProperties, new W.Text(line.Text)
                    { Space = SpaceProcessingModeValues.Preserve });
                var indent = Math.Max(0, Math.Min(7200, (int)Math.Round((line.Left - 36) * 20)));
                var paragraph = new W.Paragraph(
                    new W.ParagraphProperties(
                        new W.SpacingBetweenLines { After = "60", Line = "250", LineRule = W.LineSpacingRuleValues.Auto },
                        new W.Indentation { Left = indent.ToString(CultureInfo.InvariantCulture) }),
                    run);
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
        var section = new W.SectionProperties(
            pageSize,
            new W.PageMargin { Top = 720, Bottom = 720, Left = 720, Right = 720, Header = 360, Footer = 360 });
        body.Append(section);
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
            var worksheetPart = workbookPart.AddNewPart<WorksheetPart>();
            var sheetData = new S.SheetData();
            var maxColumns = Math.Clamp(page.Lines.Select(l => l.Cells.Count).DefaultIfEmpty(1).Max(), 1, 64);
            var columns = new S.Columns(
                new S.Column { Min = 1, Max = (uint)maxColumns, Width = 24, CustomWidth = true });
            worksheetPart.Worksheet = new S.Worksheet(columns, sheetData);

            uint rowIndex = 1;
            foreach (var line in page.Lines)
            {
                var row = new S.Row { RowIndex = rowIndex };
                var cells = line.Cells.Count == 0 ? new[] { line.Text } : line.Cells.ToArray();
                for (var i = 0; i < cells.Length && i < 64; i++)
                {
                    var text = cells[i] ?? string.Empty;
                    row.Append(new S.Cell
                    {
                        CellReference = ColumnName(i + 1) + rowIndex.ToString(CultureInfo.InvariantCulture),
                        DataType = S.CellValues.InlineString,
                        InlineString = new S.InlineString(
                            new S.Text(text) { Space = SpaceProcessingModeValues.Preserve })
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
            if (!doc.WorkbookPart!.WorksheetParts.Any(p => p.Worksheet.GetFirstChild<S.SheetData>()?.Elements<S.Row>().Any() == true))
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
            File.WriteAllBytes(pdfPath, CreateMinimalPdfFixture());
            ConvertedPage pageData;
            using (var pdf = PdfDocument.Open(pdfPath, SkiaRenderingParsingOptions.Instance))
            {
                if (pdf.NumberOfPages != 1)
                    throw new InvalidDataException("PDF parser smoke fixture did not contain one page.");
                var page = pdf.GetPage(1);
                pageData = ExtractTextPage(page, 1);
                if (pageData.Lines.Count == 0 && !string.IsNullOrWhiteSpace(page.Text))
                {
                    pageData = new ConvertedPage(1, page.Width, page.Height,
                        page.Text.Split('\n', StringSplitOptions.RemoveEmptyEntries)
                            .Select((line, index) => new ConvertedLine(index, 36, line.Trim(),
                                new List<string> { line.Trim() }))
                            .Where(line => !string.IsNullOrWhiteSpace(line.Text)).ToList(), false);
                }
            }

            if (pageData.Lines.Count == 0 ||
                !string.Join(" ", pageData.Lines.Select(x => x.Text)).Contains("PDF converter self test", StringComparison.Ordinal))
                throw new InvalidDataException("PdfPig did not extract the expected text from the generated PDF fixture.");

            var tessData = Path.Combine(AppContext.BaseDirectory, "tessdata");
            foreach (var language in new[] { "eng", "vie" })
            {
                var model = Path.Combine(tessData, language + ".traineddata");
                if (!File.Exists(model) || new FileInfo(model).Length < 250_000)
                    throw new FileNotFoundException("PDF converter smoke test is missing OCR model: " + language, model);
            }

            // Exercise the bundled Skia renderer and both offline Tesseract language models.
            var imagePath = Path.Combine(folder, "ocr-fixture.png");
            using (var renderDocument = PdfDocument.Open(pdfPath, SkiaRenderingParsingOptions.Instance))
            {
                renderDocument.AddSkiaPageFactory();
                using var png = renderDocument.GetPageAsPng(1, 1.8, RGBColor.White);
                using var imageStream = new FileStream(imagePath, FileMode.CreateNew, FileAccess.Write, FileShare.None);
                png.WriteTo(imageStream);
            }
            using (var englishEngine = new Engine(tessData, Language.English, EngineMode.LstmOnly))
            using (var image = Image.LoadFromFile(imagePath))
            using (var recognized = englishEngine.Process(image))
            {
                if (string.IsNullOrWhiteSpace(recognized.Text))
                    throw new InvalidDataException("The English OCR smoke test returned no recognized text.");
            }
            using (var vietnameseEngine = new Engine(tessData, Language.Vietnamese, EngineMode.LstmOnly))
            {
                // Engine initialization verifies that the bundled Vietnamese model can be loaded.
            }

            var pages = new List<ConvertedPage> { pageData };
            var word = Path.Combine(folder, "self-test.docx");
            var excel = Path.Combine(folder, "self-test.xlsx");
            WriteWord(word, pages);
            WriteExcel(excel, pages);
            ValidateOfficeFile(word, PdfOfficeOutputFormat.Word, pages.Count);
            ValidateOfficeFile(excel, PdfOfficeOutputFormat.Excel, pages.Count);
            return Task.CompletedTask;
        }
        finally
        {
            try { Directory.Delete(folder, recursive: true); } catch { }
        }
    }

    private static byte[] CreateMinimalPdfFixture()
    {
        const string content = "BT /F1 12 Tf 50 790 Td (PDF converter self test) Tj ET";
        var objects = new[]
        {
            "<< /Type /Catalog /Pages 2 0 R >>",
            "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
            "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>",
            "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
            $"<< /Length {Encoding.ASCII.GetByteCount(content)} >>\nstream\n{content}\nendstream"
        };
        using var buffer = new MemoryStream();
        using var writer = new StreamWriter(buffer, Encoding.ASCII, 1024, leaveOpen: true);
        writer.NewLine = "\n";
        writer.Write("%PDF-1.4\n");
        writer.Flush();
        var offsets = new List<long> { 0 };
        for (var i = 0; i < objects.Length; i++)
        {
            offsets.Add(buffer.Position);
            writer.Write($"{i + 1} 0 obj\n{objects[i]}\nendobj\n");
            writer.Flush();
        }

        var xrefOffset = buffer.Position;
        writer.Write($"xref\n0 {objects.Length + 1}\n");
        writer.Write("0000000000 65535 f \n");
        foreach (var offset in offsets.Skip(1))
            writer.Write(offset.ToString("D10", CultureInfo.InvariantCulture) + " 00000 n \n");
        writer.Write($"trailer\n<< /Size {objects.Length + 1} /Root 1 0 R >>\nstartxref\n{xrefOffset}\n%%EOF\n");
        writer.Flush();
        return buffer.ToArray();
    }

    private static string GetUniqueOutputPath(string folder, string baseName, string extension)
    {
        var safeName = string.Join("_", baseName.Split(Path.GetInvalidFileNameChars(), StringSplitOptions.RemoveEmptyEntries));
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

    private sealed record WordPosition(string Text, double Left, double Right, double Top);

    private sealed record ConvertedPage(
        int Number, double Width, double Height, IReadOnlyList<ConvertedLine> Lines, bool UsedOcr);

    private sealed record ConvertedLine(int Index, double Left, string Text, IReadOnlyList<string> Cells);

    private sealed class LineGroup(double top)
    {
        public double Top { get; } = top;
        public List<WordPosition> Words { get; } = new();
    }
}