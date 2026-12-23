using System;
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
    private bool _ksvFullMachineScanRunning;

    private void InitializeKsvFullScanExperience()
    {
        if (FindName("ScanProgressText") is not TextBlock progressText)
            return;

        _ksvShieldVisual = new KsvShieldVisual
        {
            Width = 104,
            Height = 112,
            Margin = new Thickness(0, 2, 0, 9),
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Center,
            Opacity = 0.98
        };
        AutomationProperties.SetAutomationId(_ksvShieldVisual, "KsvAnimatedShield");
        AutomationProperties.SetAutomationId(CancelScanButton, "CancelScanButton");
        AutomationProperties.SetName(CancelScanButton, "Dừng quét toàn bộ máy");

        DependencyObject? parent = VisualTreeHelper.GetParent(progressText);
        while (parent is not null && parent is not StackPanel)
        {
            var visualParent = parent as Visual;
            parent = visualParent is null
                ? LogicalTreeHelper.GetParent(parent)
                : VisualTreeHelper.GetParent(visualParent);
        }

        if (parent is StackPanel stack)
        {
            stack.Children.Insert(0, _ksvShieldVisual);
            _ksvShieldVisual.SetActive(false);
        }
    }

    private async void FullMachineScan_Click(object sender, RoutedEventArgs e)
    {
        if (_ksvFullMachineScanRunning)
            return;

        var confirmation = DuyMessageBox.Show(this,
            "Lượt kiểm tra kết hợp sẽ chạy Microsoft Defender Full Scan và rà soát tài liệu Office Open XML được hỗ trợ trên các ổ cố định/di động. Phần Office bỏ qua thư mục hệ điều hành, reparse point và tệp lớn hơn 250 MB; giới hạn 250.000 tài liệu mỗi lượt để bảo vệ tài nguyên. Nếu chạm giới hạn, ứng dụng sẽ ghi rõ kết quả Office chỉ là một phần.\n\nSau khi hoàn tất, ứng dụng liệt kê tài liệu có VBA/XLM/ActiveX/OLE và hỏi riêng trước khi tạo bản sạch. Chỉ tệp VBA có bản sạch được xác minh mới đủ điều kiện xóa bản gốc; các tệp không hỗ trợ hoặc có rủi ro mất tính năng sẽ được giữ lại.",
            "XÁC NHẬN QUÉT TOÀN BỘ MÁY",
            MessageBoxButton.YesNo,
            MessageBoxImage.Warning);

        if (confirmation != MessageBoxResult.Yes)
            return;

        _ksvFullMachineScanRunning = true;
        StartScanClock("Toàn bộ máy + Office", Array.Empty<string>());
        var scanCancellation = new CancellationTokenSource();
        _scanCts = scanCancellation;
        var scanToken = scanCancellation.Token;
        SetBusy(true, "ĐANG QUÉT TOÀN BỘ MÁY", indeterminate: true);
        ScanProgress.IsIndeterminate = true;
        ScanProgress.Value = 0;
        ScanStatus.Text = DashboardStatus.Text = "ĐANG QUÉT TOÀN BỘ MÁY";
        ScanTargetText.Text = "Đang khởi chạy Microsoft Defender Full Scan…";
        ScanProgressText.Text = "Đang khởi chạy Microsoft Defender Full Scan…";
        ScanResultSummaryText.Text = "Đang kiểm tra thiết bị và rà soát tài liệu Office. Kết quả sẽ xuất hiện tại đây.";
        ScanScopeText.Text = "Toàn bộ máy + tài liệu Office";
        ScanExitCodeText.Text = "Đang chạy";
        ScanProtectionText.Text = "Microsoft Defender";
        _ksvShieldVisual?.SetActive(true);

        AddLog("Bắt đầu lượt quét kết hợp toàn bộ máy và rà soát Office.");

        IProgress<string> progress = new Progress<string>(message =>
        {
            ScanStatus.Text = DashboardStatus.Text = "ĐANG QUÉT TOÀN BỘ MÁY";
            ScanTargetText.Text = message;
            ScanProgressText.Text = message;
            ScanResultSummaryText.Text = "Tác vụ đang chạy. Không đóng ứng dụng hoặc tắt máy trong khi kiểm tra.";
            ScanProgress.IsIndeterminate = true;
            if (FindName("DashboardProgressText") is TextBlock dashboardProgress)
                dashboardProgress.Text = message;
        });
        Task<string>? defenderTask = null;
        Task<KsvOfficeScanEnvelope>? officeTask = null;

        try
        {
            progress.Report("Đang khởi chạy Microsoft Defender Full Scan…");

            defenderTask = _ksvFullMachineScanService.RunDefenderFullScanAsync(progress, scanToken);
            officeTask = _ksvFullMachineScanService.ScanOfficeFilesAsync(progress, scanToken);
            await Task.WhenAll(defenderTask, officeTask);
            CancelScanButton.IsEnabled = false;
            DashboardScanStopButton.IsEnabled = false;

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
                var answer = DuyMessageBox.Show(this, prompt, "KẾT QUẢ RÀ SOÁT OFFICE",
                    MessageBoxButton.YesNo, MessageBoxImage.Warning);

                if (answer == MessageBoxResult.Yes)
                {
                    userAcceptedCleanup = true;
                    // Do not kill the audited source-cleanup transaction halfway through file replacement.
                    CancelScanButton.IsEnabled = false;
                    DashboardScanStopButton.IsEnabled = false;
                    ScanTargetText.Text = "Đang tạo và xác minh bản sạch Office…";
                    ScanProgressText.Text = "Đang tạo và xác minh bản sạch Office…";
                    progress.Report("Người dùng đã xác nhận. Đang tạo và xác minh bản sạch Office…");
                    var cleanResult = await _ksvFullMachineScanService.CreateVerifiedCleanCopiesAsync(
                        officeResult.Findings.Select(x => x.Path), scanToken);
                    cleaned = cleanResult.Summary;
                }
            }

            var resultMessage =
                "Đã hoàn tất quét toàn bộ máy bằng Microsoft Defender.\n" +
                $"Sự kiện phát hiện mới ghi nhận trong nhật ký Defender: {threatCount:N0}.\n" +
                $"Tài liệu Office đã kiểm tra cấu trúc: {officeResult.Scanned:N0}.\n" +
                $"Tài liệu có thành phần macro/ActiveX/OLE: {officeResult.Findings.Count:N0}.\n";
            if (officeResult.EnumerationLimitReached)
                resultMessage += $"\\nLƯU Ý: Đã chạm giới hạn rà soát Office {officeResult.EnumerationLimit:N0} tài liệu. Kết quả Office chỉ bao gồm phần đã thu thập; các tài liệu ngoài giới hạn chưa được rà soát bởi Office Engine.";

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

            var officeCoverageNote = officeResult.EnumerationLimitReached
                ? $" Office Engine chỉ rà soát một phần do đạt giới hạn {officeResult.EnumerationLimit:N0} tài liệu."
                : string.Empty;
            var shortSummary = threatCount > 0
                ? $"Đã hoàn tất. Defender ghi nhận {threatCount:N0} sự kiện phát hiện mới; hãy xem Lịch sử bảo vệ.{officeCoverageNote}"
                : $"Đã hoàn tất. Đã kiểm tra {officeResult.Scanned:N0} tài liệu Office; số mục có thành phần cần xem xét: {officeResult.Findings.Count:N0}.{officeCoverageNote}";

            ScanStatus.Text = DashboardStatus.Text = threatCount > 0
                ? "HOÀN TẤT · CÓ SỰ KIỆN CẦN XEM"
                : "ĐÃ HOÀN TẤT QUÉT TOÀN BỘ MÁY";
            ScanTargetText.Text = "Đã hoàn tất lượt quét toàn bộ máy và rà soát Office.";
            ScanProgressText.Text = shortSummary;
            ScanResultSummaryText.Text = shortSummary;
            ScanProgress.IsIndeterminate = false;
            ScanProgress.Value = 100;
            ScanExitCodeText.Text = "Hoàn tất";
            ScanProtectionText.Text = "Microsoft Defender · Windows";
            _scanResultRows.Insert(0, resultMessage);
            AddLog(shortSummary);

            DuyMessageBox.Show(this, resultMessage, "KẾT QUẢ QUÉT TOÀN BỘ MÁY",
                MessageBoxButton.OK,
                threatCount > 0 || cleaned.Failed > 0 ? MessageBoxImage.Warning : MessageBoxImage.Information);
        }
        catch (OperationCanceledException) when (scanCancellation.IsCancellationRequested)
        {
            var defenderCompletedBeforeStop = defenderTask is { Status: TaskStatus.RanToCompletion } &&
                (await defenderTask).StartsWith("completed|", StringComparison.OrdinalIgnoreCase);
            var summary = defenderCompletedBeforeStop
                ? "Microsoft Defender đã hoàn tất Full Scan trước khi nhận yêu cầu dừng; tiến trình rà soát Office đã dừng theo yêu cầu."
                : "Microsoft Defender đã xác nhận dừng Full Scan qua nhật ký Windows Defender (sự kiện 1002). Tiến trình rà soát Office cũng đã dừng.";
            ScanStatus.Text = DashboardStatus.Text = defenderCompletedBeforeStop
                ? "DEFENDER ĐÃ HOÀN TẤT · OFFICE ĐÃ DỪNG"
                : "ĐÃ DỪNG QUÉT";
            ScanTargetText.Text = summary;
            ScanProgressText.Text = summary;
            ScanResultSummaryText.Text = summary;
            ScanProgress.IsIndeterminate = false;
            ScanProgress.Value = 0;
            ScanExitCodeText.Text = defenderCompletedBeforeStop
                ? "Defender hoàn tất trước khi dừng"
                : "Đã hủy theo yêu cầu";
            ScanProtectionText.Text = defenderCompletedBeforeStop
                ? "Microsoft Defender · Full Scan hoàn tất"
                : "Defender xác nhận dừng · sự kiện 1002";
            AddLog(summary);
        }
        catch (System.ComponentModel.Win32Exception ex) when (ex.NativeErrorCode == 1223)
        {
            const string summary = "Bạn đã hủy yêu cầu quyền quản trị. Lượt quét toàn bộ máy chưa được khởi chạy.";
            ScanStatus.Text = DashboardStatus.Text = "ĐÃ HỦY YÊU CẦU QUYỀN QUẢN TRỊ";
            ScanTargetText.Text = summary;
            ScanProgressText.Text = summary;
            ScanResultSummaryText.Text = summary;
            ScanProgress.IsIndeterminate = false;
            ScanProgress.Value = 0;
            ScanExitCodeText.Text = "Đã hủy UAC";
            AddLog(summary);
            DuyMessageBox.Show(this, summary, "ĐÃ HỦY YÊU CẦU UAC",
                MessageBoxButton.OK, MessageBoxImage.Information);
        }
        catch (Exception ex)
        {
            var summary = "Quét toàn bộ máy chưa hoàn tất: " + ex.Message;
            ScanStatus.Text = DashboardStatus.Text = "TÁC VỤ THẤT BẠI";
            ScanTargetText.Text = "Không thể hoàn tất lượt quét toàn bộ máy.";
            ScanProgressText.Text = ex.Message;
            ScanResultSummaryText.Text = summary;
            ScanProgress.IsIndeterminate = false;
            ScanProgress.Value = 0;
            ScanExitCodeText.Text = "Lỗi";
            AddLog(summary);
            DuyMessageBox.Show(this,
                "Không hoàn tất được lượt quét toàn bộ máy.\n\n" + ex.Message +
                "\n\nHãy kiểm tra Windows Security và thử chạy ứng dụng với quyền quản trị.",
                "LỖI QUÉT TOÀN BỘ MÁY", MessageBoxButton.OK, MessageBoxImage.Error);
        }
        finally
        {
            StopScanClock();
            _ksvFullMachineScanRunning = false;
            _ksvShieldVisual?.SetActive(false);
            CancelScanButton.IsEnabled = false;
            SetBusy(false, ScanStatus.Text, indeterminate: false);
            ScanProgressText.Text = ScanResultSummaryText.Text;
            if (ScanStatus.Text.StartsWith("ĐÃ HOÀN TẤT", StringComparison.OrdinalIgnoreCase))
                ScanProgress.Value = 100;
            if (ReferenceEquals(_scanCts, scanCancellation))
                _scanCts = null;
            scanCancellation.Dispose();
            ScanProgress.IsIndeterminate = false;
        }
    }
}
