using System;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Media;
using System.Windows.Interop;
using System.Runtime.InteropServices;
using System.Windows.Shapes;
using RedShield.Desktop.Services;

namespace RedShield.Desktop;

public partial class MainWindow
{
    private bool _syncingDashboardScanModes;
    private bool _premiumDashboardReady;

    private void DashboardScanMode_Changed(object sender, RoutedEventArgs e)
    {
        if (!_premiumDashboardReady || _syncingDashboardScanModes ||
            DashboardScanQuickOption is null || DashboardScanFullOption is null ||
            DashboardScanCustomOption is null)
            return;

        CopyDashboardScanModeToDetailPage();
        UpdateDashboardScanModeHint();
    }

    private void CopyDashboardScanModeToDetailPage()
    {
        if (DashboardScanQuickOption is null || DashboardScanFullOption is null ||
            DashboardScanCustomOption is null || ScanQuickOption is null ||
            ScanFullOption is null || ScanCustomOption is null)
            return;

        _syncingDashboardScanModes = true;
        try
        {
            ScanQuickOption.IsChecked = DashboardScanQuickOption.IsChecked == true;
            ScanFullOption.IsChecked = DashboardScanFullOption.IsChecked == true;
            ScanCustomOption.IsChecked = DashboardScanCustomOption.IsChecked == true;
        }
        finally
        {
            _syncingDashboardScanModes = false;
        }

        UpdateScanModeLayout();
    }

    private void SyncDashboardScanModeFromDetailPage()
    {
        if (DashboardScanQuickOption is null || ScanQuickOption is null)
            return;

        _syncingDashboardScanModes = true;
        try
        {
            DashboardScanQuickOption.IsChecked = ScanQuickOption.IsChecked == true;
            DashboardScanFullOption.IsChecked = ScanFullOption.IsChecked == true;
            DashboardScanCustomOption.IsChecked = ScanCustomOption.IsChecked == true;
        }
        finally
        {
            _syncingDashboardScanModes = false;
        }

        UpdateDashboardScanModeHint();
    }

    private void UpdateDashboardScanModeHint()
    {
        if (DashboardScanModeHint is null)
            return;

        DashboardScanModeHint.Text = DashboardScanCustomOption.IsChecked == true
            ? "Chọn tệp hoặc thư mục trong mục Quét bảo vệ. Microsoft Defender sẽ áp dụng chính sách xử lý hiện tại của Windows."
            : DashboardScanFullOption.IsChecked == true
                ? "Microsoft Defender thực hiện Full Scan; Office Engine rà soát cấu trúc tài liệu Open XML được hỗ trợ."
                : "Microsoft Defender kiểm tra nhanh các khu vực hệ thống thường gặp.";
    }

    private void DashboardScanStart_Click(object sender, RoutedEventArgs e)
    {
        CopyDashboardScanModeToDetailPage();

        if (DashboardScanCustomOption.IsChecked == true && _scanTargets.Count == 0)
        {
            ShowPage("Scan");
            MessageBox.Show(this,
                "Hãy chọn ít nhất một tệp hoặc thư mục trong mục Quét bảo vệ trước khi bắt đầu.",
                "Chưa chọn phạm vi quét",
                MessageBoxButton.OK,
                MessageBoxImage.Information);
            return;
        }

        StartSelectedScanMode_Click(sender, e);
    }

    private void GoSettings_Click(object sender, RoutedEventArgs e) => ShowPage("Settings");

    private void UpdatePageHeader(string page)
    {
        if (HeaderSectionLabel is null || HeaderPageTitle is null)
            return;

        var title = page switch
        {
            "Dashboard" => ("TRUNG TÂM BẢO VỆ", "Tổng quan"),
            "Scan" => ("MICROSOFT DEFENDER", "Quét bảo vệ"),
            "Security" => ("WINDOWS SECURITY CENTER", "Bảo mật Windows"),
            "Advanced" => ("BỘ CÔNG CỤ", "Công cụ bảo vệ"),
            "Office" => ("OFFICE DOCUMENT SECURITY", "Sửa lỗi Office"),
            "Quarantine" => ("QUẢN LÝ TỆP", "Khu cách ly"),
            "Activity" => ("NHẬT KÝ HỆ THỐNG", "Nhật ký hoạt động"),
            "Settings" => ("THIẾT LẬP ỨNG DỤNG", "Cài đặt"),
            "Help" => ("HỖ TRỢ", "Trợ giúp"),
            _ => ("KHÁNG SINH VIRUS", "Trung tâm bảo vệ")
        };

        HeaderSectionLabel.Text = title.Item1;
        HeaderPageTitle.Text = title.Item2;
    }

    private void SyncDashboardSecurityDisplay(SecurityHealthSnapshot? snapshot)
    {
        if (DashboardProtectionMessage is null)
            return;

        if (snapshot is null)
        {
            DashboardProtectionMessage.Text =
                "Không thể xác minh trạng thái bảo vệ từ Windows. Hãy mở Bảo mật Windows để kiểm tra trực tiếp.";
            DashboardSecuritySummaryText.Text = "Trạng thái bảo mật hiện chưa được xác minh.";
            DashboardSecurityCheckedAt.Text = "Dữ liệu bảo vệ: Không xác định";
            DashboardStatusDot.Fill = new SolidColorBrush(Color.FromRgb(245, 158, 11));
            return;
        }

        DashboardProtectionMessage.Text =
            snapshot.ProtectionSummary + " " + snapshot.FirewallSummary;
        DashboardSecuritySummaryText.Text = string.IsNullOrWhiteSpace(SecurityHealthSummary.Text)
            ? snapshot.ProtectionSummary
            : SecurityHealthSummary.Text;
        DashboardSecurityCheckedAt.Text = SecurityActionStatus.Text;
        DashboardStatusDot.Fill = snapshot.DefenderActive && snapshot.RealTimeProtectionEnabled == true
            ? new SolidColorBrush(Color.FromRgb(52, 211, 153))
            : new SolidColorBrush(Color.FromRgb(245, 158, 11));
    }

    private void SyncDashboardUpdateDisplay()
    {
        if (DashboardCurrentVersionText is null)
            return;

        DashboardCurrentVersionText.Text = "Phiên bản đang dùng · " + GetCurrentVersion();
        DashboardUpdateSummaryText.Text = string.IsNullOrWhiteSpace(UpdateStatusText.Text)
            ? "Mở Cài đặt để kiểm tra bản phát hành mới."
            : UpdateStatusText.Text;
    }

    private void ApplyResponsiveLayout()
    {
        if (AppShell is null || PageHost is null || AppShell.ColumnDefinitions.Count < 2)
            return;

        var width = ActualWidth > 0 ? ActualWidth : Width;
        var sidebarWidth = width < 760 ? 176 : width < 900 ? 194 : 216;
        AppShell.ColumnDefinitions[0].Width = new GridLength(sidebarWidth);
        PageHost.Margin = width < 760
            ? new Thickness(12, 10, 12, 10)
            : width < 900
                ? new Thickness(16, 14, 16, 14)
                : new Thickness(22, 18, 22, 18);

        var securityCards = FindVisualChildren<UniformGrid>(SecurityPage).FirstOrDefault();
        if (securityCards is not null)
            securityCards.Columns = width < 780 ? 2 : 3;

        var dashboardModes = FindVisualChildren<UniformGrid>(DashboardPage).FirstOrDefault(
            grid => grid.Name == "DashboardScanModePanel");
        if (dashboardModes is not null)
            dashboardModes.Columns = width < 740 ? 1 : 3;
    }

    private const int GwlStyle = -16;
    private const int WsMaximizeBox = 0x00010000;

    [DllImport("user32.dll", EntryPoint = "GetWindowLongW", SetLastError = true)]
    private static extern int GetWindowLong(IntPtr hWnd, int nIndex);

    [DllImport("user32.dll", EntryPoint = "SetWindowLongW", SetLastError = true)]
    private static extern int SetWindowLong(IntPtr hWnd, int nIndex, int dwNewLong);

    private void RemoveNativeMaximizeButton()
    {
        var handle = new WindowInteropHelper(this).Handle;
        if (handle == IntPtr.Zero)
            return;

        var style = GetWindowLong(handle, GwlStyle);
        if ((style & WsMaximizeBox) != 0)
            SetWindowLong(handle, GwlStyle, style & ~WsMaximizeBox);
    }

    private void Window_SizeChanged(object sender, SizeChangedEventArgs e) => ApplyResponsiveLayout();
}
