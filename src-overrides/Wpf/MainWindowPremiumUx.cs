using System;
using System.Linq;
using System.Collections.Generic;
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
    private bool _applyingResponsiveLayout;
    private bool _responsiveLoadedHandlerAttached;
    private double _currentDensityScale = double.NaN;
    private readonly Dictionary<FrameworkElement, ResponsiveElementMetrics> _responsiveMetrics = new();

    private sealed record ResponsiveElementMetrics(
        double? FontSize,
        Thickness Margin,
        double? Width,
        double? Height,
        double? MinWidth,
        double? MinHeight,
        double? MaxWidth,
        double? MaxHeight,
        Thickness? Padding,
        CornerRadius? CornerRadius);

    private static double? FiniteDimension(double value) =>
        double.IsFinite(value) && value >= 0 ? value : null;

    private static Thickness ScaleThickness(Thickness value, double scale) =>
        new(value.Left * scale, value.Top * scale, value.Right * scale, value.Bottom * scale);

    private static CornerRadius ScaleCornerRadius(CornerRadius value, double scale) =>
        new(value.TopLeft * scale, value.TopRight * scale,
            value.BottomRight * scale, value.BottomLeft * scale);

    private static double ScaleReadableFont(double baseSize, double density)
    {
        // Preserve a readable typographic floor on compact laptop windows.
        // Density still scales headings and body copy, but small labels never collapse to 7px.
        var minimum = baseSize >= 20 ? 15.0
            : baseSize >= 16 ? 12.5
            : baseSize >= 12 ? 10.2
            : baseSize >= 10 ? 8.8
            : baseSize >= 8 ? 8.0
            : 7.6;
        return Math.Max(minimum, baseSize * density);
    }

    private ResponsiveElementMetrics CaptureResponsiveMetrics(FrameworkElement element)
    {
        double? fontSize = element switch
        {
            TextBlock text => FiniteDimension(text.FontSize),
            Control control => FiniteDimension(control.FontSize),
            _ => null
        };

        // A template element created after the first resize may inherit an already-scaled
        // parent font. Normalize inherited values back to the 820-DIP baseline before caching.
        if (fontSize is double inheritedFont && double.IsFinite(_currentDensityScale) && _currentDensityScale > 0)
        {
            var fontProperty = element is TextBlock
                ? TextBlock.FontSizeProperty
                : element is Control ? Control.FontSizeProperty : null;
            if (fontProperty is not null &&
                DependencyPropertyHelper.GetValueSource(element, fontProperty).BaseValueSource == BaseValueSource.Inherited)
                fontSize = inheritedFont / _currentDensityScale;
        }

        Thickness? padding = element switch
        {
            Control control => control.Padding,
            Border border => border.Padding,
            _ => null
        };
        CornerRadius? radius = element is Border borderElement ? borderElement.CornerRadius : null;

        return new ResponsiveElementMetrics(
            fontSize,
            element.Margin,
            FiniteDimension(element.Width),
            FiniteDimension(element.Height),
            FiniteDimension(element.MinWidth),
            FiniteDimension(element.MinHeight),
            FiniteDimension(element.MaxWidth),
            FiniteDimension(element.MaxHeight),
            padding,
            radius);
    }

    private void ApplyResponsiveMetrics(FrameworkElement element, ResponsiveElementMetrics metrics, double density)
    {
        if (metrics.FontSize is double fontSize)
        {
            var scaledFont = ScaleReadableFont(fontSize, density);
            if (element is TextBlock text) text.FontSize = scaledFont;
            else if (element is Control control) control.FontSize = scaledFont;
        }

        element.Margin = ScaleThickness(metrics.Margin, density);
        if (metrics.Width is double elementWidth) element.Width = Math.Max(0, elementWidth * density);
        if (metrics.Height is double elementHeight) element.Height = Math.Max(0, elementHeight * density);
        if (metrics.MinWidth is double minWidth) element.MinWidth = minWidth * density;
        if (metrics.MinHeight is double minHeight) element.MinHeight = minHeight * density;
        if (metrics.MaxWidth is double maxWidth) element.MaxWidth = maxWidth * density;
        if (metrics.MaxHeight is double maxHeight) element.MaxHeight = maxHeight * density;

        if (metrics.Padding is Thickness padding)
        {
            var scaledPadding = ScaleThickness(padding, density);
            if (element is Control control) control.Padding = scaledPadding;
            else if (element is Border border) border.Padding = scaledPadding;
        }

        if (metrics.CornerRadius is CornerRadius cornerRadius && element is Border card)
            card.CornerRadius = ScaleCornerRadius(cornerRadius, density);
    }

    private void ResponsiveElement_Loaded(object sender, RoutedEventArgs e)
    {
        if (e.OriginalSource is not FrameworkElement element ||
            ReferenceEquals(element, this) || ReferenceEquals(element, AppShell) ||
            ReferenceEquals(element, PageHost) || !_responsiveLoadedHandlerAttached ||
            !double.IsFinite(_currentDensityScale))
            return;

        if (_responsiveMetrics.ContainsKey(element))
            return;

        var metrics = CaptureResponsiveMetrics(element);
        _responsiveMetrics.Add(element, metrics);
        ApplyResponsiveMetrics(element, metrics, _currentDensityScale);
    }

    private void ApplyResponsiveDensity(double width, double height)
    {
        // Use the short side, so a non-square resize never leaves the narrow dimension crowded.
        var shortSide = Math.Min(width, height);
        var density = Math.Clamp(shortSide / 820.0, 0.72, 1.08);
        if (double.IsFinite(_currentDensityScale) && Math.Abs(density - _currentDensityScale) < 0.012)
            return;

        _applyingResponsiveLayout = true;
        try
        {
            foreach (var element in EnumerateResponsiveElements(this))
            {
                if (ReferenceEquals(element, this) ||
                    ReferenceEquals(element, AppShell) ||
                    ReferenceEquals(element, PageHost))
                    continue;

                if (!_responsiveMetrics.TryGetValue(element, out var metrics))
                {
                    metrics = CaptureResponsiveMetrics(element);
                    _responsiveMetrics.Add(element, metrics);
                }

                ApplyResponsiveMetrics(element, metrics, density);
            }
        }
        finally
        {
            _applyingResponsiveLayout = false;
        }

        _currentDensityScale = density;
        System.Windows.Automation.AutomationProperties.SetHelpText(this,
            "UI density: " + density.ToString("0.00", System.Globalization.CultureInfo.InvariantCulture) +
            "; typography, spacing and controls adapt to the short window side.");
    }

    private static IEnumerable<FrameworkElement> EnumerateResponsiveElements(DependencyObject root)
    {
        var seen = new HashSet<DependencyObject>();
        var pending = new Stack<DependencyObject>();
        pending.Push(root);

        while (pending.Count > 0)
        {
            var current = pending.Pop();
            if (!seen.Add(current))
                continue;

            if (current is FrameworkElement element)
                yield return element;

            var visualChildren = 0;
            try { visualChildren = VisualTreeHelper.GetChildrenCount(current); }
            catch (InvalidOperationException) { }

            if (visualChildren > 0)
            {
                for (var index = visualChildren - 1; index >= 0; index--)
                    pending.Push(VisualTreeHelper.GetChild(current, index));
                continue;
            }

            foreach (var child in LogicalTreeHelper.GetChildren(current).OfType<DependencyObject>())
                pending.Push(child);
        }
    }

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
            "PdfConverter" => ("PDF DOCUMENT SECURITY", "Chuyển đổi PDF"),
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
        if (!_responsiveLoadedHandlerAttached)
        {
            AddHandler(FrameworkElement.LoadedEvent,
                new RoutedEventHandler(ResponsiveElement_Loaded), true);
            _responsiveLoadedHandlerAttached = true;
        }

        if (_applyingResponsiveLayout || AppShell is null || PageHost is null ||
            AppShell.ColumnDefinitions.Count < 2)
            return;

        var width = ActualWidth > 0 ? ActualWidth : Width;
        var height = ActualHeight > 0 ? ActualHeight : Height;
        if (width <= 0 || height <= 0)
            return;

        ApplyResponsiveDensity(width, height);

        var sidebarWidth = width < 700 ? 156 : width < 760 ? 172 : width < 900 ? 194 : 216;
        AppShell.ColumnDefinitions[0].Width = new GridLength(sidebarWidth);
        PageHost.Margin = width < 700
            ? new Thickness(8, 7, 8, 7)
            : width < 760
                ? new Thickness(10, 8, 10, 8)
                : width < 900
                    ? new Thickness(14, 12, 14, 12)
                    : new Thickness(20, 16, 20, 16);

        var securityCards = FindVisualChildren<UniformGrid>(SecurityPage).FirstOrDefault();
        if (securityCards is not null)
            securityCards.Columns = width < 700 ? 1 : width < 900 ? 2 : 3;
        if (BottomNavigation is not null)
        {
            BottomNavigation.Margin = width < 700
                ? new Thickness(7, 5, 7, 5)
                : width < 760
                    ? new Thickness(8, 6, 8, 6)
                    : new Thickness(10, 7, 10, 7);
        }

        var dashboardModes = FindVisualChildren<UniformGrid>(DashboardPage).FirstOrDefault(
            grid => grid.Name == "DashboardScanModePanel");
        if (dashboardModes is not null)
            dashboardModes.Columns = width < 740 ? 1 : 3;

        // The scan-detail workspace uses the full content width for its three modes.
        // Stack the secondary panels on compact and square laptop windows instead of
        // squeezing progress text into a narrow side column.
        if (ScanModePanel is not null)
            ScanModePanel.Columns = width < 760 ? 1 : 3;

        var scanSecondary = FindVisualChildren<Grid>(ScanPage)
            .FirstOrDefault(grid => grid.Name == "ScanSecondaryGrid");
        var scanProgressCard = FindVisualChildren<Border>(ScanPage)
            .FirstOrDefault(border => border.Name == "ScanProgressCard");
        var scanResultCard = FindVisualChildren<Border>(ScanPage)
            .FirstOrDefault(border => border.Name == "ScanResultCard");
        if (scanSecondary is not null && scanSecondary.ColumnDefinitions.Count >= 2 &&
            scanSecondary.RowDefinitions.Count >= 2 &&
            scanProgressCard is not null && scanResultCard is not null)
        {
            var stackPanels = width < 900;
            scanSecondary.ColumnDefinitions[0].Width = new GridLength(1, GridUnitType.Star);
            scanSecondary.ColumnDefinitions[1].Width = stackPanels
                ? new GridLength(0)
                : new GridLength(0.8, GridUnitType.Star);
            scanSecondary.RowDefinitions[0].Height = GridLength.Auto;
            scanSecondary.RowDefinitions[1].Height = stackPanels
                ? GridLength.Auto
                : new GridLength(0);

            Grid.SetColumn(scanProgressCard, 0);
            Grid.SetRow(scanProgressCard, 0);
            Grid.SetColumn(scanResultCard, stackPanels ? 0 : 1);
            Grid.SetRow(scanResultCard, stackPanels ? 1 : 0);
            scanProgressCard.Margin = stackPanels
                ? new Thickness(0, 0, 0, 10)
                : new Thickness(0, 0, 6, 0);
            scanResultCard.Margin = stackPanels
                ? new Thickness(0)
                : new Thickness(6, 0, 0, 0);
        }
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

    private void Window_SizeChanged(object sender, SizeChangedEventArgs e)
    {
        if (e.WidthChanged || e.HeightChanged)
            ApplyResponsiveLayout();
    }
}
