using Microsoft.Win32;
using RedShield.Desktop.Services;
using System.Diagnostics;
using System.IO;
using System.Windows;
using System.Windows.Controls;

namespace RedShield.Desktop;

public partial class MainWindow
{
    private readonly PdfConversionService _pdfConversionService = new(new DefenderService());
    private CancellationTokenSource? _pdfConversionCancellation;
    private string? _pdfInputPath;
    private string? _pdfOutputDirectory;
    private string? _pdfLastOutputPath;

    private void PdfChooseFile_Click(object sender, RoutedEventArgs e)
    {
        var dialog = new OpenFileDialog
        {
            Title = "Chọn tài liệu PDF",
            Filter = "Tài liệu PDF (*.pdf)|*.pdf",
            CheckFileExists = true,
            Multiselect = false
        };
        if (dialog.ShowDialog(this) == true)
            SetPdfInput(dialog.FileName);
    }

    private void PdfChooseOutputFolder_Click(object sender, RoutedEventArgs e)
    {
        var dialog = new OpenFolderDialog
        {
            Title = "Chọn thư mục lưu file Word / Excel",
            Multiselect = false,
            InitialDirectory = _pdfOutputDirectory ??
                (_pdfInputPath is null ? Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments)
                    : Path.GetDirectoryName(_pdfInputPath)!)
        };
        if (dialog.ShowDialog(this) == true)
        {
            _pdfOutputDirectory = dialog.FolderName;
            PdfOutputFolderText.Text = _pdfOutputDirectory;
        }
    }

    private void PdfDropZone_DragEnter(object sender, DragEventArgs e)
    {
        e.Effects = e.Data.GetDataPresent(DataFormats.FileDrop) &&
                    e.Data.GetData(DataFormats.FileDrop) is string[] files &&
                    files.Length > 0 && string.Equals(Path.GetExtension(files[0]), ".pdf",
                        StringComparison.OrdinalIgnoreCase)
            ? DragDropEffects.Copy : DragDropEffects.None;
        e.Handled = true;
    }

    private void PdfDropZone_Drop(object sender, DragEventArgs e)
    {
        if (e.Data.GetData(DataFormats.FileDrop) is string[] files && files.Length > 0)
        {
            if (string.Equals(Path.GetExtension(files[0]), ".pdf", StringComparison.OrdinalIgnoreCase))
                SetPdfInput(files[0]);
            else
                SetPdfStatus("Chỉ nhận tệp có phần mở rộng .pdf.", false);
        }
    }

    private void SetPdfInput(string path)
    {
        try
        {
            var fullPath = Path.GetFullPath(path);
            var info = new FileInfo(fullPath);
            if (!info.Exists || !string.Equals(info.Extension, ".pdf", StringComparison.OrdinalIgnoreCase))
                throw new InvalidDataException("Tệp đã chọn không phải PDF hợp lệ.");
            if (info.Length > Services.PdfConversionService.MaximumInputBytes)
                throw new InvalidDataException("PDF vượt giới hạn dung lượng 100 MB.");

            _pdfInputPath = fullPath;
            _pdfLastOutputPath = null;
            if (string.IsNullOrWhiteSpace(_pdfOutputDirectory))
                PdfOutputFolderText.Text = "Mặc định: " + Path.GetDirectoryName(fullPath);
            PdfSelectedFileText.Text = Path.GetFileName(fullPath) +
                Environment.NewLine + fullPath +
                Environment.NewLine + $"{info.Length / 1024d / 1024d:0.0} MB";
            PdfOpenOutputButton.IsEnabled = false;
            PdfConversionProgress.Value = 0;
            PdfConversionOutputText.Text = "Sẵn sàng tạo DOCX hoặc XLSX.";
            SetPdfStatus("Đã chọn PDF. Tài liệu sẽ được quét bằng Microsoft Defender trước khi đọc.", true);
            AddLog("Đã chọn PDF để chuyển đổi: " + Path.GetFileName(fullPath));
        }
        catch (Exception ex)
        {
            _pdfInputPath = null;
            PdfSelectedFileText.Text = "Không thể chọn PDF: " + ex.Message;
            SetPdfStatus(ex.Message, false);
        }
    }

    private async void PdfConvertToWord_Click(object sender, RoutedEventArgs e) =>
        await ConvertSelectedPdfAsync(Services.PdfOfficeOutputFormat.Word);

    private async void PdfConvertToExcel_Click(object sender, RoutedEventArgs e) =>
        await ConvertSelectedPdfAsync(Services.PdfOfficeOutputFormat.Excel);

    private async Task ConvertSelectedPdfAsync(Services.PdfOfficeOutputFormat format)
    {
        if (string.IsNullOrWhiteSpace(_pdfInputPath) || !File.Exists(_pdfInputPath))
        {
            MessageBox.Show(this, "Hãy chọn một tệp PDF trước khi chuyển đổi.",
                "Chưa chọn PDF", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }

        var extension = format == Services.PdfOfficeOutputFormat.Word ? "Word (.docx)" : "Excel (.xlsx)";
        var confirm = MessageBox.Show(this,
            $"Microsoft Defender sẽ quét PDF ở chế độ không remediation trước khi xử lý. " +
            $"Ứng dụng sẽ tạo tài liệu {extension} trong thư mục đầu ra. PDF gốc không bị thay đổi.\n\nTiếp tục?",
            "Xác nhận chuyển đổi an toàn", MessageBoxButton.OKCancel, MessageBoxImage.Information);
        if (confirm != MessageBoxResult.OK) return;

        var outputFolder = _pdfOutputDirectory ?? Path.GetDirectoryName(_pdfInputPath)!;
        _pdfConversionCancellation?.Dispose();
        _pdfConversionCancellation = new CancellationTokenSource();
        var token = _pdfConversionCancellation.Token;
        SetPdfBusy(true);
        PdfConversionProgress.Value = 0;
        PdfConversionOutputText.Text = "Đang chuẩn bị…";
        try
        {
            var selectedLanguage = PdfOcrLanguageCombo.SelectedItem is ComboBoxItem item
                ? item.Tag?.ToString() ?? "vie" : "vie";
            var progress = new Progress<Services.PdfConversionProgress>(update =>
            {
                PdfConversionStatusText.Text = update.Message;
                PdfConversionProgress.Value = update.Percent;
                PdfConversionOutputText.Text = $"Tiến trình: {update.Percent}%";
            });

            var result = await _pdfConversionService.ConvertAsync(
                _pdfInputPath, outputFolder, format,
                PdfEnableOcrCheck.IsChecked == true, selectedLanguage,
                progress, token);

            _pdfLastOutputPath = result.OutputPath;
            PdfOpenOutputButton.IsEnabled = true;
            PdfConversionOutputText.Text = result.OutputPath;
            var warnings = result.Warnings.Count == 0
                ? "Không có cảnh báo."
                : "Lưu ý:" + Environment.NewLine + "• " + string.Join(Environment.NewLine + "• ", result.Warnings);
            var summary = $"Đã tạo: {Path.GetFileName(result.OutputPath)}\n" +
                          $"Số trang: {result.PageCount}\n" +
                          $"Trang OCR: {result.OcrPageCount}\n\n{warnings}";
            SetPdfStatus("Chuyển đổi hoàn tất và tệp Office đã được mở kiểm tra cấu trúc.", true);
            AddLog($"PDF → {(format == Services.PdfOfficeOutputFormat.Word ? "Word" : "Excel")}: {result.OutputPath}");
            MessageBox.Show(this, summary, "Chuyển đổi hoàn tất",
                MessageBoxButton.OK, result.Warnings.Count == 0
                    ? MessageBoxImage.Information : MessageBoxImage.Warning);
        }
        catch (OperationCanceledException)
        {
            SetPdfStatus("Đã hủy chuyển đổi. Tệp tạm đã được dọn.", false);
            PdfConversionOutputText.Text = "Không tạo tệp đầu ra.";
            AddLog("Đã hủy tác vụ chuyển đổi PDF.");
        }
        catch (Exception ex)
        {
            SetPdfStatus("Chuyển đổi thất bại: " + ex.Message, false);
            PdfConversionOutputText.Text = "Không có tệp kết quả.";
            AddLog("Chuyển đổi PDF thất bại: " + ex.Message);
            MessageBox.Show(this, ex.Message, "Không thể chuyển đổi PDF",
                MessageBoxButton.OK, MessageBoxImage.Warning);
        }
        finally
        {
            SetPdfBusy(false);
        }
    }

    private void PdfCancel_Click(object sender, RoutedEventArgs e)
    {
        if (_pdfConversionCancellation is { IsCancellationRequested: false })
        {
            _pdfConversionCancellation.Cancel();
            SetPdfStatus("Đang yêu cầu hủy tác vụ…", false);
        }
    }

    private void PdfOpenOutput_Click(object sender, RoutedEventArgs e)
    {
        if (string.IsNullOrWhiteSpace(_pdfLastOutputPath) || !File.Exists(_pdfLastOutputPath))
        {
            PdfOpenOutputButton.IsEnabled = false;
            return;
        }

        try
        {
            Process.Start(new ProcessStartInfo("explorer.exe",
                "/select,\"" + _pdfLastOutputPath + "\"") { UseShellExecute = true });
        }
        catch (Exception ex)
        {
            MessageBox.Show(this, "Không thể mở thư mục kết quả: " + ex.Message,
                "Không thể mở thư mục", MessageBoxButton.OK, MessageBoxImage.Information);
        }
    }

    private void SetPdfBusy(bool busy)
    {
        PdfChooseFileButton.IsEnabled = !busy;
        PdfChooseOutputFolderButton.IsEnabled = !busy;
        PdfConvertWordButton.IsEnabled = !busy;
        PdfConvertExcelButton.IsEnabled = !busy;
        PdfEnableOcrCheck.IsEnabled = !busy;
        PdfOcrLanguageCombo.IsEnabled = !busy;
        PdfCancelButton.Visibility = busy ? Visibility.Visible : Visibility.Collapsed;
        PdfCancelButton.IsEnabled = busy;
    }

    private void SetPdfStatus(string message, bool success)
    {
        PdfConversionStatusText.Text = message;
        PdfConversionStatusText.Foreground = success
            ? new System.Windows.Media.SolidColorBrush(System.Windows.Media.Color.FromRgb(65, 214, 199))
            : new System.Windows.Media.SolidColorBrush(System.Windows.Media.Color.FromRgb(248, 191, 120));
    }
}