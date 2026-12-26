using System;
using System.Collections.Generic;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Effects;

namespace RedShield.Desktop;

/// <summary>Application-styled replacement for native MessageBox dialogs.</summary>
public static class DuyMessageBox
{
    public static MessageBoxResult Show(string text) => ShowCore(null, text, "KHÁNG SINH VIRUS", MessageBoxButton.OK, MessageBoxImage.Information, MessageBoxResult.OK);
    public static MessageBoxResult Show(string text, string caption) => ShowCore(null, text, caption, MessageBoxButton.OK, MessageBoxImage.Information, MessageBoxResult.OK);
    public static MessageBoxResult Show(string text, string caption, MessageBoxButton buttons) => ShowCore(null, text, caption, buttons, MessageBoxImage.None, DefaultFor(buttons));
    public static MessageBoxResult Show(string text, string caption, MessageBoxButton buttons, MessageBoxImage image) => ShowCore(null, text, caption, buttons, image, DefaultFor(buttons));
    public static MessageBoxResult Show(string text, string caption, MessageBoxButton buttons, MessageBoxImage image, MessageBoxResult defaultResult) => ShowCore(null, text, caption, buttons, image, defaultResult);

    public static MessageBoxResult Show(Window owner, string text) => ShowCore(owner, text, "KHÁNG SINH VIRUS", MessageBoxButton.OK, MessageBoxImage.Information, MessageBoxResult.OK);
    public static MessageBoxResult Show(Window owner, string text, string caption) => ShowCore(owner, text, caption, MessageBoxButton.OK, MessageBoxImage.Information, MessageBoxResult.OK);
    public static MessageBoxResult Show(Window owner, string text, string caption, MessageBoxButton buttons) => ShowCore(owner, text, caption, buttons, MessageBoxImage.None, DefaultFor(buttons));
    public static MessageBoxResult Show(Window owner, string text, string caption, MessageBoxButton buttons, MessageBoxImage image) => ShowCore(owner, text, caption, buttons, image, DefaultFor(buttons));
    public static MessageBoxResult Show(Window owner, string text, string caption, MessageBoxButton buttons, MessageBoxImage image, MessageBoxResult defaultResult) => ShowCore(owner, text, caption, buttons, image, defaultResult);
    public static MessageBoxResult Show(string text, string caption, MessageBoxButton buttons, MessageBoxImage image, MessageBoxResult defaultResult, MessageBoxOptions options) => ShowCore(null, text, caption, buttons, image, defaultResult);
    public static MessageBoxResult Show(Window owner, string text, string caption, MessageBoxButton buttons, MessageBoxImage image, MessageBoxResult defaultResult, MessageBoxOptions options) => ShowCore(owner, text, caption, buttons, image, defaultResult);
    public static MessageBoxResult Show(Window owner, string text, string caption, MessageBoxButton buttons, MessageBoxImage image, MessageBoxOptions options) => ShowCore(owner, text, caption, buttons, image, DefaultFor(buttons));

    private static MessageBoxResult DefaultFor(MessageBoxButton buttons) => buttons switch
    {
        MessageBoxButton.YesNo or MessageBoxButton.YesNoCancel => MessageBoxResult.No,
        MessageBoxButton.OKCancel => MessageBoxResult.OK,
        _ => MessageBoxResult.OK
    };

    private static MessageBoxResult ShowCore(Window? owner, string text, string caption,
        MessageBoxButton buttons, MessageBoxImage image, MessageBoxResult defaultResult)
    {
        var appOwner = owner ?? Application.Current?.MainWindow;
        var selectedResult = CancelResult(buttons);
        var window = new Window
        {
            Title = caption,
            Width = 500,
            MinWidth = 420,
            MaxWidth = 560,
            SizeToContent = SizeToContent.Height,
            ResizeMode = ResizeMode.NoResize,
            WindowStyle = WindowStyle.None,
            AllowsTransparency = true,
            Background = Brushes.Transparent,
            ShowInTaskbar = false,
            FontFamily = new FontFamily("Segoe UI"),
            WindowStartupLocation = appOwner is { IsVisible: true } ? WindowStartupLocation.CenterOwner : WindowStartupLocation.CenterScreen,
            Owner = appOwner is { IsVisible: true } ? appOwner : null,
            ShowActivated = true
        };

        var shell = new Border
        {
            Background = new SolidColorBrush(Color.FromRgb(19, 13, 29)),
            BorderBrush = new SolidColorBrush(Color.FromRgb(132, 83, 202)),
            BorderThickness = new Thickness(1.2),
            CornerRadius = new CornerRadius(16),
            Padding = new Thickness(0),
            Effect = new DropShadowEffect { BlurRadius = 26, ShadowDepth = 0, Opacity = 0.42, Color = Color.FromRgb(5, 2, 12) }
        };
        var root = new Grid();
        root.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        root.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        root.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });

        var header = new Border
        {
            Background = new LinearGradientBrush(Color.FromRgb(48, 28, 75), Color.FromRgb(27, 18, 42), 0),
            CornerRadius = new CornerRadius(15, 15, 0, 0),
            Padding = new Thickness(20, 16, 16, 15)
        };
        var headerGrid = new Grid();
        headerGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        headerGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        var titleText = new TextBlock
        {
            Text = string.IsNullOrWhiteSpace(caption) ? "KHÁNG SINH VIRUS" : caption,
            Foreground = new SolidColorBrush(Color.FromRgb(244, 237, 255)),
            FontSize = 16,
            FontWeight = FontWeights.SemiBold,
            VerticalAlignment = VerticalAlignment.Center
        };
        headerGrid.Children.Add(titleText);
        var close = new Button
        {
            Content = "✕",
            Width = 30,
            Height = 28,
            Background = Brushes.Transparent,
            Foreground = new SolidColorBrush(Color.FromRgb(207, 188, 235)),
            BorderThickness = new Thickness(0),
            FontSize = 14,
            Cursor = System.Windows.Input.Cursors.Hand
        };
        close.Click += (_, _) => { selectedResult = CancelResult(buttons); window.DialogResult = true; };
        Grid.SetColumn(close, 1);
        headerGrid.Children.Add(close);
        header.Child = headerGrid;
        root.Children.Add(header);

        var body = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(22, 22, 22, 24) };
        var glyph = image switch
        {
            MessageBoxImage.Error or MessageBoxImage.Hand or MessageBoxImage.Stop => "!",
            MessageBoxImage.Warning or MessageBoxImage.Exclamation => "!",
            MessageBoxImage.Question => "?",
            _ => "D"
        };
        var emblem = new Border
        {
            Width = 40,
            Height = 40,
            CornerRadius = new CornerRadius(12),
            Background = new SolidColorBrush(Color.FromRgb(48, 30, 71)),
            BorderBrush = new SolidColorBrush(Color.FromRgb(129, 79, 196)),
            BorderThickness = new Thickness(1),
            Margin = new Thickness(0, 0, 14, 0),
            Child = new TextBlock
            {
                Text = glyph,
                Foreground = new SolidColorBrush(Color.FromRgb(220, 196, 255)),
                FontSize = 19,
                FontWeight = FontWeights.Bold,
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center,
                TextAlignment = TextAlignment.Center
            }
        };
        body.Children.Add(emblem);
        var messageText = new TextBlock
        {
            Text = text ?? string.Empty,
            Foreground = new SolidColorBrush(Color.FromRgb(233, 225, 246)),
            FontSize = 13,
            TextWrapping = TextWrapping.Wrap,
            VerticalAlignment = VerticalAlignment.Center,
            MaxWidth = 420,
            LineHeight = 20
        };
        body.Children.Add(new ScrollViewer
        {
            Content = messageText,
            MaxHeight = 340,
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
            HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled
        });
        Grid.SetRow(body, 1);
        root.Children.Add(body);

        var footer = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            HorizontalAlignment = HorizontalAlignment.Right,
            Margin = new Thickness(18, 0, 18, 18)
        };
        var results = ButtonResults(buttons);
        foreach (var item in results)
        {
            var button = new Button
            {
                Content = item.Label,
                MinWidth = 92,
                Height = 36,
                Margin = new Thickness(7, 0, 0, 0),
                Padding = new Thickness(14, 0, 14, 0),
                FontFamily = new FontFamily("Segoe UI"),
                FontSize = 12,
                FontWeight = FontWeights.SemiBold,
                Cursor = System.Windows.Input.Cursors.Hand,
                Background = item.Result == MessageBoxResult.Yes || item.Result == MessageBoxResult.OK
                    ? new LinearGradientBrush(Color.FromRgb(145, 91, 222), Color.FromRgb(93, 52, 151), 90)
                    : new SolidColorBrush(Color.FromRgb(43, 31, 59)),
                Foreground = Brushes.White,
                BorderBrush = new SolidColorBrush(Color.FromRgb(128, 84, 181)),
                BorderThickness = new Thickness(1)
            };
            button.Click += (_, _) => { selectedResult = item.Result; window.DialogResult = true; };
            button.IsDefault = item.Result == defaultResult;
            button.IsCancel = item.Result == MessageBoxResult.Cancel;
            footer.Children.Add(button);
        }
        Grid.SetRow(footer, 2);
        root.Children.Add(footer);
        shell.Child = root;
        window.Content = shell;

        window.ShowDialog();
        return selectedResult;
    }

    private static MessageBoxResult CancelResult(MessageBoxButton buttons) =>
        buttons switch
        {
            MessageBoxButton.YesNo => MessageBoxResult.No,
            MessageBoxButton.YesNoCancel => MessageBoxResult.Cancel,
            _ => MessageBoxResult.Cancel
        };

    private static IReadOnlyList<(string Label, MessageBoxResult Result)> ButtonResults(MessageBoxButton buttons) => buttons switch
    {
        MessageBoxButton.OKCancel => new[] { ("HỦY", MessageBoxResult.Cancel), ("ĐỒNG Ý", MessageBoxResult.OK) },
        MessageBoxButton.YesNo => new[] { ("KHÔNG", MessageBoxResult.No), ("CÓ, TIẾP TỤC", MessageBoxResult.Yes) },
        MessageBoxButton.YesNoCancel => new[] { ("HỦY", MessageBoxResult.Cancel), ("KHÔNG", MessageBoxResult.No), ("CÓ", MessageBoxResult.Yes) },
        _ => new[] { ("ĐÃ HIỂU", MessageBoxResult.OK) }
    };
}
