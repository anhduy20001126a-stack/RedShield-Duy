using System;
using System.ComponentModel;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Media;

namespace RedShield.Desktop;

public partial class MainWindow
{
    private readonly KsvFullMachineScanService _ksvFullMachineScanService = new();
    private KsvShieldVisual? _ksvShieldVisual;
    private Button? _ksvFullMachineScanButton;
    private Panel? _ksvScanPagePanel;
    private bool _ksvFullMachineScanRunning;

    private void InitializeKsvFullScanExperience()
    {
        Panel? scanPage = FindName("ScanPage") as Panel;
        if (scanPage is null && FindName("ScanProgressText") is TextBlock scanProgressAnchor)
        {
            DependencyObject? scanParent = VisualTreeHelper.GetParent(scanProgressAnchor);
            while (scanParent is not null && scanParent is not Panel)
            {
                var parentVisual = scanParent as Visual;
                scanParent = parentVisual is null ? LogicalTreeHelper.GetParent(scanParent) : VisualTreeHelper.GetParent(parentVisual);
            }
            scanPage = scanParent as Panel;
        }

        if (scanPage is not null)
        {
            _ksvScanPagePanel = scanPage;
            _ksvFullMachineScanButton = new Button
            {
                Content = "QUÉT TOÀN BỘ MÁY",
                MinWidth = 174,
                Height = 38,
                Padding = new Thickness(16, 0, 16, 0),
                Margin = new Thickness(0, 12, 18, 0),
                HorizontalAlignment = HorizontalAlignment.Right,
                VerticalAlignment = VerticalAlignment.Top,
                Background = new LinearGradientBrush(Color.FromRgb(148, 91, 224), Color.FromRgb(84, 47, 141), 90),
                Foreground = Brushes.White,
                BorderBrush = new SolidColorBrush(Color.FromRgb(190, 150, 255)),
                BorderThickness = new Thickness(1),
                FontFamily = new FontFamily("Segoe UI"),
                FontSize = 11,
                FontWeight = FontWeights.Bold,
                Cursor = System.Windows.Input.Cursors.Hand,
                ToolTip = "Quét toàn bộ ổ đĩa bằng Microsoft Defender và kiểm tra macro trong tài liệu Office"
            };
            AutomationProperties.SetAutomationId(_ksvFullMachineScanButton, "FullMachineScanButton");
            _ksvFullMachineScanButton.Click += FullMachineScan_Click;

            if (scanPage is Grid scanGrid)
            {
                Grid.SetRow(_ksvFullMachineScanButton, 0);
                Grid.SetColumn(_ksvFullMachineScanButton, 0);
                Grid.SetColumnSpan(_ksvFullMachineScanButton, Math.Max(1, scanGrid.ColumnDefinitions.Count));
                Panel.SetZIndex(_ksvFullMachineScanButton, 100);
                scanGrid.Children.Add(_ksvFullMachineScanButton);
            }
            else
            {
                scanPage.Children.Insert(0, _ksvFullMachineScanButton);
            }
        }

        if (FindName("ScanProgressText") is TextBlock progressText)
        {
            _ksvShieldVisual = new KsvShieldVisual
            {
                Width = 112,
                Height = 122,
                Margin = new Thickness(0, 5, 0, 10),
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center,
                Opacity = 0.96
            };
            AutomationProperties.SetAutomationId(_ksvShieldVisual, "KsvAnimatedShield");

            DependencyObject? parent = VisualTreeHelper.GetParent(progressText);
            while (parent is not null && parent is not StackPanel)
            {
                var visualParent = parent as Visual;
                parent = visualParent is null ? LogicalTreeHelper.GetParent(parent) : VisualTreeHelper.GetParent(visualParent);
            }

            var shieldAttached = false;
            if (parent is StackPanel stack)
            {
                stack.Children.Insert(0, _ksvShieldVisual);
                shieldAttached = true;
            }
            if (!shieldAttached && FindName("ScanPage") is Grid shieldGrid)
            {
                Grid.SetRow(_ksvShieldVisual, 0);
                Grid.SetColumn(_ksvShieldVisual, 0);
                Grid.SetColumnSpan(_ksvShieldVisual, Math.Max(1, shieldGrid.ColumnDefinitions.Count));
                _ksvShieldVisual.VerticalAlignment = VerticalAlignment.Top;
                _ksvShieldVisual.HorizontalAlignment = HorizontalAlignment.Center;
                _ksvShieldVisual.Margin = new Thickness(0, 54, 0, 0);
                Panel.SetZIndex(_ksvShieldVisual, 40);
                shieldGrid.Children.Add(_ksvShieldVisual);
            }

            var descriptor = DependencyPropertyDescriptor.FromProperty(TextBlock.TextProperty, typeof(TextBlock));
            descriptor?.AddValueChanged(progressText, (_, _) =>
            {
                var status = progressText.Text ?? string.Empty;
                var active = status.Contains("đang", StringComparison.OrdinalIgnoreCase) ||
                             status.Contains("scanning", StringComparison.OrdinalIgnoreCase);
                if (!_ksvFullMachineScanRunning)
                    _ksvShieldVisual?.SetActive(active);
            });
        }

        if (_ksvShieldVisual is null && _ksvScanPagePanel is not null)
        {
            _ksvShieldVisual = new KsvShieldVisual
            {
                Width = 112,
                Height = 122,
                Margin = new Thickness(0, 54, 0, 10),
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Top,
                Opacity = 0.96
            };
            AutomationProperties.SetAutomationId(_ksvShieldVisual, "KsvAnimatedShield");
            if (_ksvScanPagePanel is Grid shieldRoot)
            {
                Grid.SetRow(_ksvShieldVisual, 0);
                Grid.SetColumnSpan(_ksvShieldVisual, Math.Max(1, shieldRoot.ColumnDefinitions.Count));
                Panel.SetZIndex(_ksvShieldVisual, 40);
                shieldRoot.Children.Add(_ksvShieldVisual);
            }
            else
            {
                _ksvScanPagePanel.Children.Insert(0, _ksvShieldVisual);
            }
        }
    }

    private async void FullMachineScan_Click(object sender, RoutedEventArgs e)
    {
        if (_ksvFullMachineScanRunning)
            return;

        var confirmation = DuyMessageBox.Show(this,
            "Tác vụ sẽ yêu cầu quyền quản trị để chạy Microsoft Defender Full Scan và rà soát tài liệu Office trên các ổ đĩa cố định/di động. Quá trình có thể kéo dài tùy dung lượng dữ liệu.\n\nSau khi kiểm tra, ứng dụng sẽ liệt kê tài liệu có VBA/XLM/ActiveX/OLE và hỏi riêng trước khi tạo bản sạch. Chỉ tệp VBA có bản sạch được xác minh mới có thể bị xóa.",
            "XÁC NHẬN QUÉT TOÀN BỘ MÁY",
            MessageBoxButton.YesNo,
            MessageBoxImage.Warning);

        if (confirmation != MessageBoxResult.Yes)
            return;

        _ksvFullMachineScanRunning = true;
        if (_ksvFullMachineScanButton is not null)
        {
            _ksvFullMachineScanButton.IsEnabled = false;
            _ksvFullMachineScanButton.Content = "ĐANG QUÉT TOÀN MÁY…";
        }
        _ksvShieldVisual?.SetActive(true);

        IProgress<string> progress = new Progress<string>(message =>
        {
            if (FindName("ScanStatus") is TextBlock status)
                status.Text = "ĐANG QUÉT TOÀN BỘ MÁY";
            if (FindName("ScanProgressText") is TextBlock progressText)
                progressText.Text = message;
            if (FindName("DashboardStatus") is TextBlock dashboardStatus)
                dashboardStatus.Text = "Đang quét toàn bộ máy…";
        });

        try
        {
            using var cancellation = new CancellationTokenSource();
            progress.Report("Đang khởi chạy Microsoft Defender Full Scan…");
            var defenderTask = _ksvFullMachineScanService.RunDefenderFullScanAsync(progress, cancellation.Token);
            var officeTask = _ksvFullMachineScanService.ScanOfficeFilesAsync(progress, cancellation.Token);
            await Task.WhenAll(defenderTask, officeTask);

            var defenderResult = await defenderTask;
            var officeResult = await officeTask;
            var threatCount = 0;
            var pieces = defenderResult.Split('|');
            if (pieces.Length > 1)
                int.TryParse(pieces[^1], out threatCount);

            var cleaned = new KsvOfficeCleanSummary();
            var userAcceptedCleanup = false;

            if (officeResult.Findings.Count > 0)
            {
                var preview = string.Join("\n", officeResult.Findings.Take(8)
                    .Select(x => "• " + x.Path + " — " + x.Description));
                if (officeResult.Findings.Count > 8)
                    preview += $"\n… và {officeResult.Findings.Count - 8:N0} tài liệu khác.";

                var prompt = $"Đã rà soát {officeResult.Scanned:N0} tài liệu Office và phát hiện {officeResult.Findings.Count:N0} tệp chứa thành phần cần kiểm tra:\n\n{preview}\n\nBạn có muốn tạo bản sạch cho các tệp này không? Chỉ nguồn VBA được xóa sau khi bản sạch vượt qua xác minh; XLM/OLE, tệp lỗi hoặc tệp không hỗ trợ sẽ được giữ nguyên.";
                var answer = DuyMessageBox.Show(this, prompt, "KẾT QUẢ QUÉT MACRO", MessageBoxButton.YesNo, MessageBoxImage.Warning);
                if (answer == MessageBoxResult.Yes)
                {
                    userAcceptedCleanup = true;
                    progress.Report("Người dùng đã xác nhận. Đang tạo và xác minh bản sạch Office…");
                    var cleanResult = await _ksvFullMachineScanService.CreateVerifiedCleanCopiesAsync(
                        officeResult.Findings.Select(x => x.Path), cancellation.Token);
                    cleaned = cleanResult.Summary;
                }
            }

            var resultMessage =
                "Đã hoàn tất quét toàn bộ máy bằng Microsoft Defender.\n" +
                $"Sự kiện phát hiện mối đe dọa mới trong nhật ký Defender: {threatCount:N0}.\n" +
                $"Tài liệu Office đã kiểm tra cấu trúc: {officeResult.Scanned:N0}.\n" +
                $"Tài liệu có thành phần macro/ActiveX/OLE: {officeResult.Findings.Count:N0}.\n";

            if (userAcceptedCleanup)
            {
                resultMessage +=
                    $"\nBản sạch đã tạo: {cleaned.Cleaned:N0}." +
                    $"\nTệp VBA gốc đã xóa sau xác minh: {cleaned.OriginalsDeleted:N0}." +
                    $"\nTệp gốc được giữ lại: {cleaned.OriginalsRetained:N0}." +
                    $"\nLỗi xử lý: {cleaned.Failed:N0}.";
            }
            else if (officeResult.Findings.Count > 0)
            {
                resultMessage += "\nBạn đã chọn không tạo bản sạch. Không có tài liệu nào bị ứng dụng xóa.";
            }
            else
            {
                resultMessage += "\nKhông phát hiện thành phần macro đã biết trong tài liệu Office Open XML được hỗ trợ.";
            }

            DuyMessageBox.Show(this, resultMessage, "KẾT QUẢ QUÉT TOÀN BỘ MÁY", MessageBoxButton.OK,
                threatCount > 0 || cleaned.Failed > 0 ? MessageBoxImage.Warning : MessageBoxImage.Information);
            if (FindName("ScanStatus") is TextBlock finalStatus)
                finalStatus.Text = "ĐÃ HOÀN TẤT QUÉT TOÀN BỘ MÁY";
            if (FindName("ScanProgressText") is TextBlock finalProgress)
                finalProgress.Text = "Đã hoàn tất. Xem hộp thoại kết quả để biết các tệp được giữ lại hoặc làm sạch.";
        }
        catch (System.ComponentModel.Win32Exception ex) when (ex.NativeErrorCode == 1223)
        {
            DuyMessageBox.Show(this, "Bạn đã hủy yêu cầu quyền quản trị. Không có tác vụ quét toàn máy nào được khởi chạy.",
                "ĐÃ HỦY YÊU CẦU UAC", MessageBoxButton.OK, MessageBoxImage.Information);
        }
        catch (Exception ex)
        {
            DuyMessageBox.Show(this, "Không hoàn tất được lượt quét toàn bộ máy.\n\n" + ex.Message +
                "\n\nHãy kiểm tra Windows Security và thử chạy ứng dụng với quyền quản trị.",
                "LỖI QUÉT TOÀN BỘ MÁY", MessageBoxButton.OK, MessageBoxImage.Error);
            if (FindName("ScanProgressText") is TextBlock failedProgress)
                failedProgress.Text = "Quét toàn máy chưa hoàn tất. Hãy xem thông báo lỗi.";
        }
        finally
        {
            _ksvFullMachineScanRunning = false;
            _ksvShieldVisual?.SetActive(false);
            if (_ksvFullMachineScanButton is not null)
            {
                _ksvFullMachineScanButton.IsEnabled = true;
                _ksvFullMachineScanButton.Content = "QUÉT TOÀN BỘ MÁY";
            }
        }
    }
}
