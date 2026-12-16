using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Automation;
using System.Windows.Input;

namespace RedShield.Desktop;

/// <summary>
/// Hosts AI Defense inside the existing main window. The original shell is
/// temporarily covered, not replaced, so returning restores the exact page state.
/// </summary>
public partial class MainWindow
{
    private Grid? _inlineAiOverlay;
    private AiDefenseView? _inlineAiView;
    private Grid? _inlinePcOverlay;
    private PcCenterView? _inlinePcView;

    private void OpenAiDefenseInline_Click(object sender, RoutedEventArgs e)
    {
        if (_inlineAiOverlay is not null)
            return;
        if (_inlinePcOverlay is not null)
            ClosePcCenterInline();

        _inlineAiView = new AiDefenseView();
        var overlay = new Grid
        {
            Background = InlineBrush("#F3F6F7"),
            UseLayoutRounding = true,
            SnapsToDevicePixels = true
        };
        overlay.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        overlay.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });

        var header = new Border
        {
            Background = InlineBrush("#EEF2F4"),
            BorderBrush = InlineBrush("#DDE5E9"),
            BorderThickness = new Thickness(0, 0, 0, 1),
            Padding = new Thickness(18, 7, 22, 7)
        };
        var headerGrid = new Grid();
        headerGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        headerGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

        var backButton = new Button
        {
            Content = "←  QUAY LẠI TỔNG QUAN",
            Background = InlineBrush("#E5EBEE"),
            Foreground = InlineBrush("#385064"),
            BorderBrush = InlineBrush("#D5DFE4"),
            BorderThickness = new Thickness(1),
            Padding = new Thickness(12, 7, 12, 7),
            FontSize = 9,
            FontWeight = FontWeights.Bold,
            Cursor = System.Windows.Input.Cursors.Hand,
            VerticalAlignment = VerticalAlignment.Center
        };
        AutomationProperties.SetAutomationId(backButton, "InlineAiBack");
        AutomationProperties.SetName(backButton, "Quay lại tổng quan");
        backButton.Click += (_, _) => CloseAiDefenseInline();
        headerGrid.Children.Add(backButton);

        var title = new TextBlock
        {
            Text = "KHÁNG SINH VIRUS  /  PHÒNG THỦ AI",
            Foreground = InlineBrush("#718391"),
            FontSize = 9,
            FontWeight = FontWeights.SemiBold,
            VerticalAlignment = VerticalAlignment.Center,
            HorizontalAlignment = HorizontalAlignment.Right
        };
        Grid.SetColumn(title, 1);
        headerGrid.Children.Add(title);
        header.Child = headerGrid;
        overlay.Children.Add(header);

        Grid.SetRow(_inlineAiView, 1);
        overlay.Children.Add(_inlineAiView);

        // Keep the compact application titlebar (row 0) visible while AI occupies the workspace below it.
        Grid.SetRow(overlay, 1);
        Grid.SetColumnSpan(overlay, Math.Max(1, AppShell.ColumnDefinitions.Count));
        Grid.SetRowSpan(overlay, Math.Max(1, AppShell.RowDefinitions.Count - 1));
        Panel.SetZIndex(overlay, 1000);

        _inlineAiOverlay = overlay;
        AppShell.Children.Add(overlay);
    }

    private void CloseAiDefenseInline()
    {
        if (_inlineAiOverlay is not null)
            AppShell.Children.Remove(_inlineAiOverlay);

        _inlineAiView = null;
        _inlineAiOverlay = null;
    }

    private void OpenPcCenterInline_Click(object sender, RoutedEventArgs e)
    {
#if !RED_SHIELD_UI_SMOKE_TEST
        if (!EnsureLicensed())
            return;
#endif
        if (_inlinePcOverlay is not null)
            return;
        if (_inlineAiOverlay is not null)
            CloseAiDefenseInline();

        _inlinePcView = new PcCenterView();
        var overlay = new Grid
        {
            Background = InlineBrush("#F3F6F7"),
            UseLayoutRounding = true,
            SnapsToDevicePixels = true
        };
        overlay.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        overlay.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });

        var header = new Border
        {
            Background = InlineBrush("#EEF2F4"),
            BorderBrush = InlineBrush("#DDE5E9"),
            BorderThickness = new Thickness(0, 0, 0, 1),
            Padding = new Thickness(18, 7, 22, 7)
        };
        var headerGrid = new Grid();
        headerGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        headerGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

        var backButton = new Button
        {
            Content = "←  QUAY LẠI TỔNG QUAN",
            Background = InlineBrush("#E5EBEE"),
            Foreground = InlineBrush("#385064"),
            BorderBrush = InlineBrush("#D5DFE4"),
            BorderThickness = new Thickness(1),
            Padding = new Thickness(12, 7, 12, 7),
            FontSize = 9,
            FontWeight = FontWeights.Bold,
            Cursor = Cursors.Hand,
            VerticalAlignment = VerticalAlignment.Center
        };
        AutomationProperties.SetAutomationId(backButton, "InlinePcBack");
        AutomationProperties.SetName(backButton, "Quay lại tổng quan");
        backButton.Click += (_, _) => ClosePcCenterInline();
        headerGrid.Children.Add(backButton);

        var title = new TextBlock
        {
            Text = "KHÁNG SINH VIRUS  /  TRUNG TÂM PC",
            Foreground = InlineBrush("#718391"),
            FontSize = 9,
            FontWeight = FontWeights.SemiBold,
            VerticalAlignment = VerticalAlignment.Center,
            HorizontalAlignment = HorizontalAlignment.Right
        };
        Grid.SetColumn(title, 1);
        headerGrid.Children.Add(title);
        header.Child = headerGrid;
        overlay.Children.Add(header);

        Grid.SetRow(_inlinePcView, 1);
        overlay.Children.Add(_inlinePcView);

        // The embedded PC workspace shares the same application HWND and title bar.
        Grid.SetRow(overlay, 1);
        Grid.SetColumnSpan(overlay, Math.Max(1, AppShell.ColumnDefinitions.Count));
        Grid.SetRowSpan(overlay, Math.Max(1, AppShell.RowDefinitions.Count - 1));
        Panel.SetZIndex(overlay, 1000);

        _inlinePcOverlay = overlay;
        AppShell.Children.Add(overlay);
    }

    private void ClosePcCenterInline()
    {
        if (_inlinePcOverlay is not null)
            AppShell.Children.Remove(_inlinePcOverlay);

        _inlinePcView = null;
        _inlinePcOverlay = null;
    }

    internal void OpenAiDefenseFromEmbeddedWorkspace() =>
        OpenAiDefenseInline_Click(this, new RoutedEventArgs());

    private void MinimizeMainWindow_Click(object sender, RoutedEventArgs e) =>
        WindowState = WindowState.Minimized;

    private void CloseMainWindow_Click(object sender, RoutedEventArgs e) =>
        Close();

    private void WindowDragSurface_MouseLeftButtonDown(object sender, MouseButtonEventArgs e)
    {
        if (e.ButtonState == MouseButtonState.Pressed)
        {
            try { DragMove(); }
            catch (InvalidOperationException) { }
        }
    }

    private static SolidColorBrush InlineBrush(string color) =>
        new((Color)ColorConverter.ConvertFromString(color)!);
}
