using RedShield.Desktop.Services;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Media;
using System.Windows.Interop;
using System.Runtime.InteropServices;
using System.Runtime.CompilerServices;
using System.Windows.Input;
using System.Windows.Media.Animation;

namespace RedShield.Desktop;

/// <summary>
/// A compact, modern PC workspace for hardware inventory, health checks,
/// cửa sổ đang hoạt động-app usage and preview-first cache cleanup.
/// </summary>
public sealed class PcCenterView : UserControl
{
    private static readonly Color BackgroundColor = Color.FromRgb(241, 243, 244);
    private static readonly Color PanelColor = Color.FromRgb(255, 255, 255);
    private static readonly Color PanelAltColor = Color.FromRgb(247, 249, 252);
    private static readonly Color AccentColor = Color.FromRgb(13, 105, 117);
    private static readonly Color GreenColor = Color.FromRgb(22, 134, 91);
    private static readonly Color MutedColor = Color.FromRgb(100, 116, 139);
    private static readonly Color TextColor = Color.FromRgb(30, 41, 59);

    private readonly PcDiagnosticsService _diagnostics = new();
    private readonly SafeCacheCleanupService _cleanup = new();
    private readonly AppUsageService _usage = AppUsageService.Shared;

    private ContentControl _pageHost = null!;
    private TextBlock _pageTitle = null!;
    private TextBlock _pageSubtitle = null!;
    private TextBlock _status = null!;
    private PcHealthAssessment? _assessment;
    private CacheCleanupPlan? _cleanupPlan;
    private readonly Dictionary<string, Button> _navButtons = new(StringComparer.Ordinal);
    private string _currentPage = "Home";

    public PcCenterView()
    {
        Background = Brush(BackgroundColor);
        Foreground = Brush(TextColor);
        FontFamily = new FontFamily("Segoe UI");
        Content = BuildShell();
        Loaded += async (_, _) =>
        {
            RedShieldUiMotion.AttachButtons(this);
            _usage.Start();
            await RefreshAssessmentAsync();
        };
    }

    private UIElement BuildShell()
    {
        var shell = new Grid { Background = Brush(BackgroundColor), UseLayoutRounding = true, SnapsToDevicePixels = true };
        shell.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(204) });
        shell.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

        var sidebar = new DockPanel { LastChildFill = true, Background = Brush(Color.FromRgb(11, 27, 46)), Margin = new Thickness(0) };
        var brand = new StackPanel { Margin = new Thickness(16, 16, 14, 18) };
        brand.Children.Add(new Border
        {
            Width = 36,
            Height = 36,
            CornerRadius = new CornerRadius(5),
            Background = Brush(AccentColor),
            Child = new TextBlock
            {
                Text = "K",
                FontSize = 20,
                FontWeight = FontWeights.Black,
                Foreground = Brushes.White,
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center,
                TextAlignment = TextAlignment.Center
            }
        });
        brand.Children.Add(new TextBlock
        {
            Text = "KHÁNG SINH VIRUS",
            FontSize = 12,
            FontWeight = FontWeights.ExtraBold,
            Foreground = Brushes.White,
            Margin = new Thickness(0, 8, 0, 1)
        });
        brand.Children.Add(new TextBlock
        {
            Text = "TRUNG TÂM PC  ·  4.3.0",
            FontSize = 9,
            FontWeight = FontWeights.Bold,
            Foreground = Brush(Color.FromRgb(148, 163, 184))
        });
        DockPanel.SetDock(brand, Dock.Top);
        sidebar.Children.Add(brand);

        var bottom = new StackPanel { Margin = new Thickness(12, 10, 12, 12) };
        bottom.Children.Add(new Border
        {
            Background = Brush(Color.FromRgb(16, 40, 64)),
            BorderBrush = Brush(Color.FromRgb(36, 68, 91)),
            BorderThickness = new Thickness(1),
            CornerRadius = new CornerRadius(5),
            Padding = new Thickness(9),
            Child = new StackPanel
            {
                Children =
                {
                    new TextBlock { Text = "DỮ LIỆU LƯU TẠI MÁY", FontSize = 9, FontWeight = FontWeights.Bold, Foreground = Brush(Color.FromRgb(110, 220, 180)) },
                    new TextBlock { Text = "Dữ liệu phần cứng và thời gian ứng dụng được giữ trên máy.", FontSize = 10, TextWrapping = TextWrapping.Wrap, Foreground = Brush(Color.FromRgb(185, 198, 216)), Margin = new Thickness(0,5,0,0) }
                }
            }
        });
        DockPanel.SetDock(bottom, Dock.Bottom);
        sidebar.Children.Add(bottom);

        var nav = new StackPanel { Margin = new Thickness(10, 0, 10, 0) };
        nav.Children.Add(NavButton("◫", "Tổng quan", "Home"));
        nav.Children.Add(NavButton("◉", "Sức khỏe máy tính", "Health"));
        nav.Children.Add(NavButton("◷", "Thời gian sử dụng", "Usage"));
        nav.Children.Add(NavButton("✧", "Dọn cache an toàn", "Cleanup"));
        nav.Children.Add(NavButton("?", "Hướng dẫn sử dụng", "Guide"));
        var navigationScroll = new ScrollViewer
        {
            Content = nav,
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
            HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled,
            CanContentScroll = false,
            PanningMode = PanningMode.VerticalOnly,
            Background = Brushes.Transparent
        };
        // LastChildFill is true: add the navigation scroll viewer last so it fills
        // the width between the brand header and the bottom information panel.
        sidebar.Children.Add(navigationScroll);

        Grid.SetColumn(sidebar, 0);
        shell.Children.Add(sidebar);

        var workspace = new Grid { Margin = new Thickness(16, 14, 16, 12) };
        workspace.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        workspace.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });

        var header = new Grid { Margin = new Thickness(0, 0, 0, 11) };
        header.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        header.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        var headerText = new StackPanel();
        headerText.Children.Add(new TextBlock
        {
            Text = "KHÁNG SINH VIRUS  /  WINDOWS DEVICE CENTER",
            FontSize = 8,
            FontWeight = FontWeights.Bold,
            Foreground = Brush(AccentColor),
            Margin = new Thickness(0, 0, 0, 3)
        });
        _pageTitle = new TextBlock { Text = "Tổng quan máy tính", FontSize = 23, FontWeight = FontWeights.Bold, Foreground = Brush(TextColor) };
        _pageSubtitle = new TextBlock { Text = "Một góc nhìn rõ ràng về thiết bị và tình trạng sử dụng.", FontSize = 10, Foreground = Brush(MutedColor), Margin = new Thickness(0, 3, 0, 0) };
        headerText.Children.Add(_pageTitle);
        headerText.Children.Add(_pageSubtitle);
        header.Children.Add(headerText);

        var statusBorder = new Border
        {
            Background = Brush(PanelColor),
            BorderBrush = Brush(Color.FromRgb(226, 232, 240)),
            BorderThickness = new Thickness(1),
            CornerRadius = new CornerRadius(5),
            Padding = new Thickness(10, 6, 10, 6),
            VerticalAlignment = VerticalAlignment.Center
        };
        _status = new TextBlock { Text = "●  THIẾT BỊ CỤC BỘ", FontSize = 9, FontWeight = FontWeights.Bold, Foreground = Brush(GreenColor) };
        statusBorder.Child = _status;
        statusBorder.Margin = new Thickness(9, 0, 0, 0);
        var headerActions = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
        headerActions.Children.Add(ActionButton("↻  Làm mới", async () => await RefreshAssessmentAsync()));
        headerActions.Children.Add(statusBorder);
        Grid.SetColumn(headerActions, 1);
        header.Children.Add(headerActions);

        workspace.Children.Add(header);
        _pageHost = new ContentControl();
        Grid.SetRow(_pageHost, 1);
        workspace.Children.Add(_pageHost);
        Grid.SetColumn(workspace, 1);
        shell.Children.Add(workspace);

        Navigate("Home");
        return shell;
    }

    private Button NavButton(string icon, string label, string page)
    {
        var content = new StackPanel { Orientation = Orientation.Horizontal };
        content.Children.Add(new TextBlock
        {
            Text = icon,
            Width = 24,
            FontSize = 14,
            FontWeight = FontWeights.Bold,
            Foreground = Brush(Color.FromRgb(148, 163, 184)),
            VerticalAlignment = VerticalAlignment.Center
        });
        content.Children.Add(new TextBlock
        {
            Text = label,
            FontSize = 10,
            FontWeight = FontWeights.SemiBold,
            Foreground = Brush(Color.FromRgb(226, 232, 240)),
            VerticalAlignment = VerticalAlignment.Center
        });

        var button = new Button
        {
            Content = content,
            HorizontalContentAlignment = HorizontalAlignment.Left,
            Padding = new Thickness(10, 7, 8, 7),
            Margin = new Thickness(0, 0, 0, 4),
            Background = Brushes.Transparent,
            BorderBrush = Brushes.Transparent,
            BorderThickness = new Thickness(1),
            MinHeight = 36,
            Cursor = System.Windows.Input.Cursors.Hand
        };
        button.Click += (_, _) => Navigate(page);
        button.MouseEnter += (_, _) =>
        {
            if (!string.Equals(_currentPage, page, StringComparison.Ordinal))
                button.Background = Brush(Color.FromRgb(28, 62, 86));
        };
        button.MouseLeave += (_, _) => RefreshNavigationState(_currentPage);
        _navButtons[page] = button;
        return button;
    }

    private void Navigate(string page)
    {
        _currentPage = page;
        switch (page)
        {
            case "Home":
                _pageTitle.Text = "Tổng quan máy tính";
                _pageSubtitle.Text = "Thông số thiết bị, sức khỏe hệ thống và tác vụ thường dùng.";
                SetPageContent(BuildHomePage());
                break;
            case "Health":
                _pageTitle.Text = "Sức khỏe máy tính";
                _pageSubtitle.Text = "Đánh giá dựa trên dữ liệu hệ thống có thể xác minh và đề xuất khắc phục.";
                SetPageContent(BuildHealthPage());
                break;
            case "Usage":
                _pageTitle.Text = "Thời gian sử dụng";
                _pageSubtitle.Text = "Thống kê ứng dụng đang ở cửa sổ đang hoạt động trong thời gian KHÁNG SINH VIRUS chạy.";
                SetPageContent(BuildUsagePage());
                break;
            case "Cleanup":
                _pageTitle.Text = "Dọn cache an toàn";
                _pageSubtitle.Text = "Xem trước chính xác tệp được chọn trước khi giải phóng dung lượng.";
                SetPageContent(BuildCleanupPage());
                break;
            case "Guide":
                _pageTitle.Text = "Hướng dẫn sử dụng";
                _pageSubtitle.Text = "Làm quen với các khu vực và quy trình sử dụng KHÁNG SINH VIRUS.";
                SetPageContent(BuildGuidePage());
                break;
        }

        RefreshNavigationState(page);
    }

    private void SetPageContent(UIElement content)
    {
        _pageHost.Content = content;
        RedShieldUiMotion.Reveal(content);
        RedShieldUiMotion.AttachButtons(content);
    }

    private void RefreshNavigationState(string page)
    {
        foreach (var pair in _navButtons)
        {
            var selected = string.Equals(pair.Key, page, StringComparison.Ordinal);
            var button = pair.Value;
            button.Background = selected ? Brush(Color.FromRgb(13, 105, 117)) : Brushes.Transparent;
            button.BorderBrush = selected ? Brush(Color.FromRgb(13, 105, 117)) : Brushes.Transparent;
            if (button.Content is StackPanel content && content.Children.Count > 0 &&
                content.Children[0] is TextBlock icon)
            {
                icon.Foreground = Brush(selected ? AccentColor : Color.FromRgb(148, 163, 184));
            }
            if (button.Content is StackPanel labelRow && labelRow.Children.Count > 1 && labelRow.Children[1] is TextBlock label)
                label.Foreground = Brush(selected ? Colors.White : Color.FromRgb(226, 232, 240));
        }
    }

    private UIElement BuildHomePage()
    {
        var stack = NewPageStack();
        var heroGrid = new Grid();
        heroGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        heroGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        var heroText = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
        heroText.Children.Add(new TextBlock { Text = "CHĂM SÓC VÀ BẢO VỆ PC", FontSize = 9, FontWeight = FontWeights.Bold, Foreground = Brush(AccentColor) });
        heroText.Children.Add(new TextBlock { Text = "Hiểu rõ máy tính. Khắc phục đúng vấn đề.", FontSize = 19, FontWeight = FontWeights.Bold, Foreground = Brush(TextColor), Margin = new Thickness(0,4,0,3) });
        heroText.Children.Add(new TextBlock { Text = "Thông số phần cứng thực tế, đánh giá sức khỏe hệ thống và các công cụ bảo trì có xác nhận trước khi thực hiện.", FontSize = 10, TextWrapping = TextWrapping.Wrap, Foreground = Brush(Color.FromRgb(71, 85, 105)), MaxWidth = 650 });
        heroGrid.Children.Add(heroText);
        var heroMark = new Border
        {
            Width = 52,
            Height = 52,
            CornerRadius = new CornerRadius(5),
            Background = Brushes.White,
            BorderBrush = Brush(Color.FromRgb(223, 247, 243)),
            BorderThickness = new Thickness(1),
            Margin = new Thickness(12, 0, 0, 0),
            Child = new TextBlock { Text = "K", FontSize = 31, FontWeight = FontWeights.Black, Foreground = Brush(AccentColor), HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center, TextAlignment = TextAlignment.Center }
        };
        Grid.SetColumn(heroMark, 1);
        heroGrid.Children.Add(heroMark);
        stack.Children.Add(new Border
        {
            Background = Brush(Color.FromRgb(236, 250, 248)),
            BorderBrush = Brush(Color.FromRgb(223, 247, 243)),
            BorderThickness = new Thickness(1),
            CornerRadius = new CornerRadius(5),
            Padding = new Thickness(14),
            Margin = new Thickness(0, 0, 0, 9),
            Child = heroGrid
        });

        var cards = new UniformGrid { Columns = 4, Margin = new Thickness(0, 0, 0, 9) };
        var hw = _assessment?.Hardware;
        cards.Children.Add(MetricCard("ĐIỂM SỨC KHỎE PC", _assessment is null ? "--" : _assessment.Score + "/100", _assessment?.Grade ?? "Chưa đánh giá", AccentColor));
        cards.Children.Add(MetricCard("CPU", hw?.CpuName ?? "--", hw is null ? "Chưa đọc" : hw.LogicalProcessors.ToString() + " luồng xử lý", Color.FromRgb(72, 133, 204)));
        cards.Children.Add(MetricCard("RAM", hw is null ? "--" : FormatBytes(hw.TotalRamBytes), hw is null ? "Chưa đọc" : $"Đang dùng {_assessment!.MemoryLoadPercent}%", GreenColor));
        cards.Children.Add(MetricCard("Ổ HỆ THỐNG", hw?.Drives.FirstOrDefault(x => x.Name.StartsWith("C", StringComparison.OrdinalIgnoreCase)) is { } drive
            ? $"{drive.FreePercent:F0}% trống" : "Chưa đọc", "Dung lượng còn lại", Color.FromRgb(24, 183, 164)));
        stack.Children.Add(cards);

        stack.Children.Add(Card(new StackPanel
        {
            Children =
            {
                SectionLabel("THIẾT BỊ ĐANG ĐƯỢC THEO DÕI"),
                BodyText(hw is null
                    ? "Chưa có thông tin thiết bị. Hãy làm mới để đọc cấu hình Windows, CPU, GPU, RAM và ổ đĩa."
                    : hw.ComputerName + "  ·  " + hw.WindowsEdition + "  ·  " + hw.WindowsVersion + "  ·  GPU: " + hw.GpuName,
                    10)
            }
        }));

        var actions = new Grid { Margin = new Thickness(0, 0, 0, 9) };
        actions.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        actions.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        actions.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        actions.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        actions.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        AddActionCard(actions, "◉  Đánh giá PC Health", "Đọc CPU, RAM, ổ đĩa, Defender và các điểm cần khắc phục.", async () => await RefreshAssessmentAsync(), 0, 0, true);
        AddActionCard(actions, "✧  AI Defense", "Phân tích tệp, xem bằng chứng và yêu cầu Microsoft Defender quét.", OpenAiDefense, 0, 1);
        AddActionCard(actions, "⛨  Quét malware toàn bộ máy", "Yêu cầu Microsoft Defender chạy Full Scan; có thể mất nhiều thời gian và xử lý theo chính sách Defender.", async () => await RunFullMalwareScanAsync(), 1, 0, true);
        AddActionCard(actions, "◷  Thời gian sử dụng", "Xem ứng dụng dùng nhiều nhất hôm nay và 7 ngày.", () => Navigate("Usage"), 1, 1);
        AddActionCard(actions, "♧  Dọn cache", "Xem trước dung lượng có thể giải phóng trong cache tái tạo được.", () => Navigate("Cleanup"), 2, 0);
        AddActionCard(actions, "ⓘ  Hướng dẫn", "Đọc cách dùng, phạm vi kiểm tra và các giới hạn của từng tính năng.", () => Navigate("Guide"), 2, 1);
        stack.Children.Add(actions);

        var footer = Card(new StackPanel
        {
            Children =
            {
                SectionLabel("LƯU Ý VỀ ĐIỂM PC HEALTH"),
                new TextBlock
                {
                    Text = _assessment?.Disclaimer ?? "Điểm sẽ được tính sau khi hoàn tất đánh giá. Đây là checklist sức khỏe có giải thích, không phải benchmark tốc độ hoặc chứng nhận máy tính sạch.",
                    FontSize = 10,
                    Foreground = Brush(MutedColor),
                    TextWrapping = TextWrapping.Wrap,
                    Margin = new Thickness(0, 7, 0, 0)
                }
            }
        });
        stack.Children.Add(footer);

        return NewScroll(stack);
    }

    private UIElement BuildHealthPage()
    {
        var stack = NewPageStack();
        var row = new Grid { Margin = new Thickness(0, 0, 0, 9) };
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(0.8, GridUnitType.Star) });
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1.4, GridUnitType.Star) });

        var scoreStack = new StackPanel();
        scoreStack.Children.Add(SectionLabel("ĐIỂM SỨC KHỎE PC"));
        var score = new TextBlock
        {
            Text = _assessment is null ? "--" : _assessment.Score + "/100",
            FontSize = 39,
            FontWeight = FontWeights.Bold,
            Foreground = Brush(_assessment is null ? TextColor : ScoreColor(_assessment.Score)),
            Margin = new Thickness(0, 5, 0, 3)
        };
        scoreStack.Children.Add(score);
        scoreStack.Children.Add(new TextBlock { Text = _assessment?.Grade ?? "Chưa đánh giá", FontSize = 11, FontWeight = FontWeights.SemiBold, Foreground = Brush(MutedColor) });
        var progress = new ProgressBar
        {
            Minimum = 0, Maximum = 100, Value = _assessment?.Score ?? 0,
            Height = 9, Margin = new Thickness(0, 12, 0, 0),
            Foreground = Brush(_assessment is null ? MutedColor : ScoreColor(_assessment.Score)),
            Background = Brush(Color.FromRgb(226, 232, 240))
        };
        scoreStack.Children.Add(progress);
        var scoreCard = Card(scoreStack);
        Grid.SetColumn(scoreCard, 0);
        row.Children.Add(scoreCard);

        var details = new StackPanel();
        details.Children.Add(SectionLabel("THÔNG SỐ THỰC TẾ"));
        if (_assessment is { } a)
        {
            AddDetail(details, "Tên máy", a.Hardware.ComputerName);
            AddDetail(details, "Windows", a.Hardware.WindowsEdition + " · " + a.Hardware.WindowsVersion);
            AddDetail(details, "CPU", a.Hardware.CpuName + $" · {a.Hardware.LogicalProcessors} threads");
            AddDetail(details, "GPU", a.Hardware.GpuName);
            AddDetail(details, "RAM", $"{FormatBytes(a.Hardware.TotalRamBytes)} · đang dùng {a.MemoryLoadPercent}%");
            AddDetail(details, "Uptime", FormatDuration(a.Hardware.Uptime));
            AddDetail(details, "Mục khởi động", a.Hardware.StartupEntryCount.ToString());
            foreach (var drive in a.Hardware.Drives)
                AddDetail(details, "Ổ " + drive.Name, drive.DisplayText);
        }
        else
            details.Children.Add(BodyText("Chưa có dữ liệu. Nhấn nút Quét sức khỏe toàn diện để đọc thông số.", 11));
        var detailCard = Card(details);
        Grid.SetColumn(detailCard, 1);
        row.Children.Add(detailCard);
        stack.Children.Add(row);

        var toolbar = new WrapPanel { Margin = new Thickness(0, 0, 0, 10) };
        toolbar.Children.Add(ActionButton("↻  Đánh giá lại PC Health", async () => await RefreshAssessmentAsync(), true));
        toolbar.Children.Add(ActionButton("⛨  Quét malware toàn bộ máy", async () => await RunFullMalwareScanAsync()));
        stack.Children.Add(toolbar);

        var issueStack = new StackPanel();
        issueStack.Children.Add(SectionLabel("VẤN ĐỀ VÀ CÁCH KHẮC PHỤC"));
        if (_assessment is null)
        {
            issueStack.Children.Add(BodyText("Chạy đánh giá để xem các lỗi và khuyến nghị cụ thể.", 11));
        }
        else
        {
            foreach (var issue in _assessment.Issues)
            {
                var accent = issue.Severity switch
                {
                    "critical" => Color.FromRgb(13, 105, 117),
                    "warning" => Color.FromRgb(24, 183, 164),
                    "success" => GreenColor,
                    _ => Color.FromRgb(72, 133, 204)
                };
                issueStack.Children.Add(IssueCard(issue.Severity.ToUpperInvariant(), issue.Title, issue.Detail, issue.Recommendation, accent));
            }
        }
        stack.Children.Add(Card(issueStack));
        return NewScroll(stack);
    }

    private UIElement BuildUsagePage()
    {
        var summary = _usage.GetSummary(7);
        var stack = NewPageStack();
        var cards = new UniformGrid { Columns = 2, Margin = new Thickness(0, 0, 0, 9) };
        cards.Children.Add(MetricCard("HÔM NAY", FormatDuration(TimeSpan.FromSeconds(summary.DeviceActiveSecondsToday)), "Tổng thời gian ứng dụng cửa sổ đang hoạt động", GreenColor));
        cards.Children.Add(MetricCard("7 NGÀY", FormatDuration(TimeSpan.FromSeconds(summary.DeviceActiveSecondsLast7Days)), "Tổng thời gian hoạt động đã ghi nhận", Color.FromRgb(72, 133, 204)));
        stack.Children.Add(cards);

        var info = Card(new TextBlock
        {
            Text = "Cách đo: KHÁNG SINH VIRUS lấy ứng dụng đang ở cửa sổ đang hoạt động và thời gian idle của Windows theo chu kỳ 5 giây. Chỉ ghi tên tiến trình và thời lượng; không ghi tiêu đề cửa sổ, phím bấm, URL hay nội dung tài liệu. Bộ theo dõi chỉ hoạt động khi KHÁNG SINH VIRUS đang chạy.",
            FontSize = 10,
            TextWrapping = TextWrapping.Wrap,
            Foreground = Brush(MutedColor)
        });
        stack.Children.Add(info);

        var limitPanel = new StackPanel();
        limitPanel.Children.Add(SectionLabel("GIỚI HẠN SỬ DỤNG MỖI NGÀY"));
        limitPanel.Children.Add(BodyText("Đặt ngưỡng nhắc nhở theo ứng dụng. KHÁNG SINH VIRUS hiển thị khi vượt ngưỡng trong PC Center; không tự đóng hoặc chặn ứng dụng.", 10));
        var limitControls = new WrapPanel { Margin = new Thickness(0, 9, 0, 0) };
        var appPicker = new ComboBox
        {
            Width = 220,
            MinHeight = 34,
            Background = Brush(PanelAltColor),
            Foreground = Brush(TextColor),
            BorderBrush = Brush(Color.FromRgb(203, 213, 225)),
            Padding = new Thickness(7),
            ItemsSource = summary.TodayApps.Concat(summary.Last7DaysApps)
                .Select(x => x.Executable)
                .Where(x => !string.IsNullOrWhiteSpace(x))
                .Distinct(StringComparer.OrdinalIgnoreCase)
                .OrderBy(x => x, StringComparer.OrdinalIgnoreCase)
                .ToArray()
        };
        if (appPicker.Items.Count > 0) appPicker.SelectedIndex = 0;
        var minutesInput = new TextBox
        {
            Text = "60",
            Width = 80,
            MinHeight = 34,
            Padding = new Thickness(8),
            Background = Brush(PanelAltColor),
            Foreground = Brush(TextColor),
            BorderBrush = Brush(Color.FromRgb(203, 213, 225)),
            VerticalContentAlignment = VerticalAlignment.Center,
            Margin = new Thickness(7, 0, 7, 0)
        };
        limitControls.Children.Add(appPicker);
        limitControls.Children.Add(minutesInput);
        limitControls.Children.Add(ActionButton("Lưu giới hạn (phút/ngày)", () =>
        {
            if (appPicker.SelectedItem is not string executable ||
                !int.TryParse(minutesInput.Text, out var minutes) || minutes is < 1 or > 1440)
            {
                MessageBox.Show(Window.GetWindow(this), "Chọn ứng dụng và nhập giới hạn từ 1 đến 1440 phút mỗi ngày.", "Giới hạn ứng dụng", MessageBoxButton.OK, MessageBoxImage.Information);
                return;
            }
            _usage.SetDailyLimit(executable, minutes);
            Navigate("Usage");
        }, true));
        limitPanel.Children.Add(limitControls);

        var configuredLimits = _usage.GetDailyLimits();
        if (configuredLimits.Count > 0)
        {
            limitPanel.Children.Add(BodyText("GIỚI HẠN ĐÃ LƯU", 9));
            foreach (var limit in configuredLimits.OrderBy(x => x.Key, StringComparer.OrdinalIgnoreCase))
            {
                var line = new Grid { Margin = new Thickness(0, 5, 0, 0) };
                line.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
                line.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
                line.Children.Add(new TextBlock
                {
                    Text = $"{limit.Key}  ·  {limit.Value} phút/ngày",
                    FontSize = 10,
                    Foreground = Brush(TextColor),
                    VerticalAlignment = VerticalAlignment.Center
                });
                var remove = ActionButton("Gỡ", () =>
                {
                    _usage.RemoveDailyLimit(limit.Key);
                    Navigate("Usage");
                });
                Grid.SetColumn(remove, 1);
                line.Children.Add(remove);
                limitPanel.Children.Add(line);
            }
        }
        stack.Children.Add(Card(limitPanel));

        var todayPanel = new StackPanel { Margin = new Thickness(0, 13, 0, 0) };
        todayPanel.Children.Add(SectionLabel("ỨNG DỤNG HÔM NAY"));
        AddUsageRows(todayPanel, summary.TodayApps, true);
        stack.Children.Add(Card(todayPanel));

        var weekPanel = new StackPanel { Margin = new Thickness(0, 12, 0, 0) };
        weekPanel.Children.Add(SectionLabel("ỨNG DỤNG TRONG 7 NGÀY"));
        AddUsageRows(weekPanel, summary.Last7DaysApps, false);
        stack.Children.Add(Card(weekPanel));

        var actions = new WrapPanel { Margin = new Thickness(0, 12, 0, 0) };
        actions.Children.Add(ActionButton("↻  Làm mới thống kê", () => Navigate("Usage")));
        stack.Children.Add(actions);
        return NewScroll(stack);
    }

    private UIElement BuildCleanupPage()
    {
        var stack = NewPageStack();
        stack.Children.Add(Card(new StackPanel
        {
            Children =
            {
                SectionLabel("DỌN DẸP CÓ KIỂM SOÁT"),
                new TextBlock
                {
                    Text = "KHÁNG SINH VIRUS chỉ đề xuất tệp tạm cũ và cache có thể tạo lại của Windows, Edge, Chrome và DirectX. Bạn xem trước số lượng, dung lượng và nhóm tệp trước khi xác nhận.",
                    FontSize = 10,
                    Foreground = Brush(TextColor),
                    TextWrapping = TextWrapping.Wrap,
                    Margin = new Thickness(0, 8, 0, 0)
                }
            }
        }));

        var actions = new WrapPanel { Margin = new Thickness(0, 10, 0, 10) };
        actions.Children.Add(ActionButton("⌕  Phân tích cache", async () => await BuildCleanupPlanAsync(), true));
        actions.Children.Add(ActionButton("Dọn các tệp đã xem trước", async () => await CleanPreviewedFilesAsync()));
        stack.Children.Add(actions);

        var panel = new StackPanel();
        panel.Children.Add(SectionLabel("KẾT QUẢ XEM TRƯỚC"));
        panel.Children.Add(BodyText(_cleanupPlan is null
            ? "Chưa có dữ liệu. Nhấn Phân tích cache để quét các thư mục được cho phép."
            : $"Có thể dọn khoảng {FormatBytes((ulong)_cleanupPlan.TotalBytes)} trong {_cleanupPlan.Files.Count:N0} tệp. Bỏ qua {_cleanupPlan.SkippedRecentFiles:N0} tệp còn mới và {_cleanupPlan.SkippedReparsePoints:N0} liên kết/reparse point.",
            12));
        if (_cleanupPlan is not null)
        {
            foreach (var target in _cleanupPlan.Targets)
            {
                var count = _cleanupPlan.Files.Count(x => x.TargetName == target.Name &&
                    IsWithinPath(x.Path, target.Path));
                var bytes = _cleanupPlan.Files.Where(x => x.TargetName == target.Name &&
                    IsWithinPath(x.Path, target.Path)).Sum(x => x.Length);
                panel.Children.Add(new Border
                {
                    Background = Brush(PanelAltColor),
                    CornerRadius = new CornerRadius(9),
                    Padding = new Thickness(9),
                    Margin = new Thickness(0, 7, 0, 0),
                    Child = new StackPanel
                    {
                        Children =
                        {
                            new TextBlock { Text = target.Name, FontSize = 10, FontWeight = FontWeights.Bold, Foreground = Brush(TextColor) },
                            new TextBlock { Text = $"{count:N0} tệp · {FormatBytes((ulong)bytes)}", FontSize = 10, Foreground = Brush(GreenColor), Margin = new Thickness(0,4,0,0) },
                            new TextBlock { Text = target.Description, FontSize = 9, Foreground = Brush(MutedColor), TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0,4,0,0) }
                        }
                    }
                });
            }
            panel.Children.Add(BodyText(_cleanupPlan.SafetyNotice, 10));
            var previewFiles = _cleanupPlan.Files.Take(20).ToArray();
            if (previewFiles.Length > 0)
            {
                panel.Children.Add(SectionLabel("MỘT SỐ TỆP SẼ ĐƯỢC XEM XÉT"));
                foreach (var file in previewFiles)
                    panel.Children.Add(new TextBlock
                    {
                        Text = $"{file.TargetName}  ·  {Path.GetFileName(file.Path)}  ·  {FormatBytes((ulong)file.Length)}",
                        FontSize = 9,
                        Foreground = Brush(MutedColor),
                        TextTrimming = TextTrimming.CharacterEllipsis,
                        Margin = new Thickness(0, 3, 0, 0)
                    });
                if (_cleanupPlan.Files.Count > previewFiles.Length)
                    panel.Children.Add(BodyText($"Còn {_cleanupPlan.Files.Count - previewFiles.Length:N0} mục khác trong danh sách xem trước.", 9));
            }
        }
        stack.Children.Add(Card(panel));
        return NewScroll(stack);
    }

    private UIElement BuildGuidePage()
    {
        var stack = NewPageStack();
        AddGuideItem(stack, "01", "Kiểm tra sức khỏe máy", "Mở mục Sức khỏe máy tính và nhấn Quét sức khỏe toàn diện. KHÁNG SINH VIRUS đọc CPU, RAM, Windows, ổ đĩa, Defender, Firewall và các vấn đề có thể xác minh. Mỗi vấn đề đi kèm lý do và cách khắc phục.");
        AddGuideItem(stack, "02", "Phân tích hoặc quét tệp", "Mở AI Defense → Phân tích tệp. Chế độ nhanh chỉ là triage tĩnh trên mẫu và hash. Khi cần kiểm tra toàn bộ nội dung, chọn Quét sâu bằng Microsoft Defender; kết quả Defender là nguồn xác minh malware chính.");
        AddGuideItem(stack, "03", "Xem thời gian ứng dụng", "Mở Thời gian sử dụng để xem thời gian ứng dụng ở cửa sổ đang hoạt động. Theo dõi bắt đầu khi KHÁNG SINH VIRUS đang chạy và dừng khi đóng phần mềm. Thống kê chỉ lưu tên tiến trình và thời lượng.");
        AddGuideItem(stack, "04", "Dọn cache mà không đụng dữ liệu cá nhân", "Nhấn Phân tích cache để xem trước. Chỉ sau khi đọc danh sách và dung lượng mới nhấn Dọn. Không xóa Documents, Desktop, Downloads, cookie, lịch sử hoặc mật khẩu trình duyệt.");
        AddGuideItem(stack, "05", "Đọc báo cáo và lịch sử", "Dùng lịch sử quét, lịch sử mối đe dọa và báo cáo PDF để kiểm tra việc đã làm. Điểm PC Health không phải chứng nhận máy sạch hay kết quả benchmark.");
        AddGuideItem(stack, "06", "Quyền riêng tư AI", "AI phân tích tĩnh tại máy. Trợ lý cloud chỉ gửi dữ liệu sau khi bạn bật tùy chọn; không gửi nội dung tệp. Hãy chỉ dùng API key của chính bạn và không nhập dữ liệu bí mật.");
        stack.Children.Add(Card(new TextBlock
        {
            Text = "Khuyến nghị: giữ Microsoft Defender Bảo vệ thời gian thực và Tường lửa Windows bật. Không làm theo hướng dẫn yêu cầu tắt các lớp bảo vệ này để “sửa lỗi”.",
            FontSize = 10,
            TextWrapping = TextWrapping.Wrap,
            Foreground = Brush(Color.FromRgb(13, 105, 117))
        }));
        return NewScroll(stack);
    }

    private async Task RefreshAssessmentAsync()
    {
        _status.Text = "●  ĐANG PHÂN TÍCH";
        try
        {
            _assessment = await _diagnostics.RunFullAssessmentAsync();
            _status.Text = "●  ĐÃ CẬP NHẬT";
            // Keep the current page when the initial device read finishes asynchronously.
            if (_currentPage == "Health") SetPageContent(BuildHealthPage());
            else if (_currentPage == "Home") SetPageContent(BuildHomePage());
        }
        catch (Exception ex)
        {
            _status.Text = "●  KHÔNG HOÀN TẤT";
            MessageBox.Show(Window.GetWindow(this), ex.Message, "Không thể đánh giá máy tính", MessageBoxButton.OK, MessageBoxImage.Warning);
        }
    }

    private async Task RunFullMalwareScanAsync()
    {
        var choice = MessageBox.Show(Window.GetWindow(this),
            "Yêu cầu Microsoft Defender chạy Full Scan trên toàn bộ phạm vi hệ thống. Tác vụ có thể kéo dài tùy dung lượng và số lượng tệp. Defender có thể cách ly hoặc xử lý phát hiện theo chính sách hiện tại. Tiếp tục?",
            "Xác nhận quét malware toàn bộ máy", MessageBoxButton.YesNo, MessageBoxImage.Warning);
        if (choice != MessageBoxResult.Yes) return;

        _status.Text = "●  DEFENDER ĐANG QUÉT TOÀN BỘ";
        try
        {
            var report = await new DefenderService().RunFullScanAsync();
            var first = report.Items.FirstOrDefault();
            var detail = first is null
                ? "Defender không trả về kết quả scan item."
                : $"Kết quả: {first.Verdict}{Environment.NewLine}Exit code: {first.ExitCode}{Environment.NewLine}{first.Output}";
            _status.Text = $"●  FULL SCAN KẾT THÚC · {report.Duration.TotalMinutes:F1} PHÚT";
            MessageBox.Show(Window.GetWindow(this),
                $"Thời gian lệnh: {FormatDuration(report.Duration)}{Environment.NewLine}{detail}{Environment.NewLine}{Environment.NewLine}Hãy mở Windows Security → Protection history để xem phát hiện và hành động thực tế.",
                "Microsoft Defender Full Scan", MessageBoxButton.OK,
                first?.ExitCode == 0 ? MessageBoxImage.Information : MessageBoxImage.Warning);
            await RefreshAssessmentAsync();
        }
        catch (OperationCanceledException)
        {
            _status.Text = "●  ĐÃ HỦY FULL SCAN";
            MessageBox.Show(Window.GetWindow(this), "Lệnh quét đã bị hủy. Kiểm tra Windows Security để xác minh trạng thái tác vụ.", "Đã hủy", MessageBoxButton.OK, MessageBoxImage.Information);
        }
        catch (Exception ex)
        {
            _status.Text = "●  FULL SCAN KHÔNG HOÀN TẤT";
            MessageBox.Show(Window.GetWindow(this), ex.Message, "Không thể chạy Microsoft Defender Full Scan", MessageBoxButton.OK, MessageBoxImage.Error);
        }
    }

    private async Task BuildCleanupPlanAsync()
    {
        _status.Text = "●  ĐANG PHÂN TÍCH CACHE";
        try
        {
            _cleanupPlan = await Task.Run(() => _cleanup.BuildPlan());
            _status.Text = "●  ĐÃ XEM TRƯỚC CACHE";
            SetPageContent(BuildCleanupPage());
        }
        catch (Exception ex)
        {
            _status.Text = "●  KHÔNG HOÀN TẤT";
            MessageBox.Show(Window.GetWindow(this), ex.Message, "Không thể phân tích cache", MessageBoxButton.OK, MessageBoxImage.Warning);
        }
    }

    private async Task CleanPreviewedFilesAsync()
    {
        if (_cleanupPlan is null || _cleanupPlan.Files.Count == 0)
        {
            MessageBox.Show(Window.GetWindow(this), "Chưa có danh sách cache được xem trước hoặc không có tệp phù hợp.", "Dọn cache an toàn", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }

        var choice = MessageBox.Show(Window.GetWindow(this),
            $"Xác nhận xóa {_cleanupPlan.Files.Count:N0} tệp cache/temp cũ, dung lượng dự kiến {FormatBytes((ulong)_cleanupPlan.TotalBytes)}?\n\nKhông xóa Documents, Downloads, cookies, history hoặc mật khẩu.",
            "Xác nhận dọn cache", MessageBoxButton.YesNo, MessageBoxImage.Warning);
        if (choice != MessageBoxResult.Yes) return;

        _status.Text = "●  ĐANG DỌN CACHE";
        try
        {
            var result = await _cleanup.CleanAsync(_cleanupPlan);
            _cleanupPlan = null;
            _status.Text = "●  ĐÃ HOÀN TẤT DỌN CACHE";
            MessageBox.Show(Window.GetWindow(this),
                $"Đã xóa: {result.DeletedFiles:N0} tệp\nĐã giải phóng: {FormatBytes((ulong)result.FreedBytes)}\nBỏ qua: {result.SkippedFiles:N0} tệp (đang sử dụng/không đủ quyền/thay đổi sau xem trước).",
                "Kết quả dọn cache", MessageBoxButton.OK, MessageBoxImage.Information);
            SetPageContent(BuildCleanupPage());
        }
        catch (Exception ex)
        {
            _status.Text = "●  DỌN CACHE BỊ GIÁN ĐOẠN";
            MessageBox.Show(Window.GetWindow(this), ex.Message, "Dọn cache chưa hoàn tất", MessageBoxButton.OK, MessageBoxImage.Warning);
        }
    }

    private void OpenAiDefense()
    {
        if (Window.GetWindow(this) is MainWindow mainWindow)
        {
            mainWindow.OpenAiDefenseFromEmbeddedWorkspace();
            return;
        }

        var owner = Window.GetWindow(this);
        var window = new AiDefenseWindow();
        if (owner is not null) window.Owner = owner;
        window.ShowDialog();
    }

    private void AddActionCard(Grid grid, string title, string detail, Action action, int row, int column, bool primary = false)
    {
        var stack = new StackPanel();
        stack.Children.Add(new TextBlock { Text = title, FontSize = 11, FontWeight = FontWeights.Bold, Foreground = Brush(TextColor) });
        stack.Children.Add(new TextBlock { Text = detail, FontSize = 10, TextWrapping = TextWrapping.Wrap, Foreground = Brush(MutedColor), Margin = new Thickness(0, 4, 0, 0) });
        var border = Card(stack);
        border.Margin = new Thickness(column == 0 ? 0 : 4, row == 0 ? 0 : 4, column == 0 ? 4 : 0, row == 0 ? 4 : 0);
        border.Cursor = System.Windows.Input.Cursors.Hand;
        border.Focusable = true;
        border.ToolTip = detail;
        var normalBackground = Brush(PanelColor);
        var normalBorder = Brush(Color.FromRgb(226, 232, 240));
        border.MouseEnter += (_, _) =>
        {
            border.Background = Brush(Color.FromRgb(255, 250, 251));
            border.BorderBrush = Brush(Color.FromRgb(223, 247, 243));
        };
        border.MouseLeave += (_, _) =>
        {
            border.Background = normalBackground;
            border.BorderBrush = normalBorder;
        };
        border.MouseLeftButtonUp += (_, _) => action();
        Grid.SetRow(border, row);
        Grid.SetColumn(border, column);
        grid.Children.Add(border);
    }

    private Border MetricCard(string label, string value, string caption, Color accent)
    {
        var stack = new StackPanel();
        stack.Children.Add(SectionLabel(label));
        stack.Children.Add(new TextBlock
        {
            Text = value,
            FontSize = value.Length > 17 ? 13 : 20,
            FontWeight = FontWeights.Bold,
            Foreground = Brush(TextColor),
            Margin = new Thickness(0, 5, 0, 2),
            TextWrapping = TextWrapping.Wrap,
            TextTrimming = TextTrimming.CharacterEllipsis,
            MaxHeight = 48,
            ToolTip = value
        });
        stack.Children.Add(new TextBlock { Text = caption, FontSize = 9, Foreground = Brush(MutedColor), TextWrapping = TextWrapping.Wrap });
        var metricContent = new StackPanel();
        metricContent.Children.Add(new Border
        {
            Width = 28,
            Height = 3,
            HorizontalAlignment = HorizontalAlignment.Left,
            Background = Brush(accent),
            CornerRadius = new CornerRadius(2),
            Margin = new Thickness(0, 0, 0, 10)
        });
        metricContent.Children.Add(stack);
        var border = Card(metricContent);
        border.BorderBrush = Brush(Color.FromRgb(226, 232, 240));
        border.Margin = new Thickness(0, 0, 7, 0);
        border.Padding = new Thickness(11);
        return border;
    }

    private Border IssueCard(string severity, string title, string detail, string recommendation, Color accent)
    {
        var stack = new StackPanel();
        stack.Children.Add(new TextBlock { Text = severity, FontSize = 8, FontWeight = FontWeights.Bold, Foreground = Brush(accent) });
        stack.Children.Add(new TextBlock { Text = title, FontSize = 11, FontWeight = FontWeights.Bold, Foreground = Brush(TextColor), Margin = new Thickness(0, 4, 0, 4) });
        stack.Children.Add(new TextBlock { Text = detail, FontSize = 10, Foreground = Brush(MutedColor), TextWrapping = TextWrapping.Wrap });
        stack.Children.Add(new TextBlock { Text = "CÁCH KHẮC PHỤC", FontSize = 8, FontWeight = FontWeights.Bold, Foreground = Brush(accent), Margin = new Thickness(0, 8, 0, 3) });
        stack.Children.Add(new TextBlock { Text = recommendation, FontSize = 10, Foreground = Brush(TextColor), TextWrapping = TextWrapping.Wrap });
        var card = Card(stack);
        card.Margin = new Thickness(0, 7, 0, 0);
        card.BorderBrush = Brush(Color.FromRgb(226, 232, 240));
        return card;
    }

    private void AddUsageRows(Panel panel, IReadOnlyList<AppUsageRow> rows, bool showDailyLimit)
    {
        var limits = _usage.GetDailyLimits();
        if (rows.Count == 0)
        {
            panel.Children.Add(BodyText("Chưa có dữ liệu. Hãy để KHÁNG SINH VIRUS chạy trong lúc sử dụng máy để bắt đầu ghi nhận.", 10));
            return;
        }

        foreach (var row in rows)
        {
            var grid = new Grid { Margin = new Thickness(0, 6, 0, 6) };
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            grid.Children.Add(new TextBlock { Text = row.DisplayName, FontSize = 10, Foreground = Brush(TextColor), VerticalAlignment = VerticalAlignment.Center });
            var dailyLimit = 0;
            var hasLimit = showDailyLimit && limits.TryGetValue(row.Executable, out dailyLimit);
            var exceeded = hasLimit && row.Seconds >= dailyLimit * 60L;
            var timeLabel = FormatDuration(TimeSpan.FromSeconds(row.Seconds));
            if (hasLimit)
                timeLabel += $" / {dailyLimit} phút";
            if (exceeded) timeLabel += " · VƯỢT GIỚI HẠN";
            var time = new TextBlock
            {
                Text = timeLabel,
                FontSize = 9,
                FontWeight = FontWeights.Bold,
                Foreground = Brush(exceeded ? AccentColor : GreenColor),
                VerticalAlignment = VerticalAlignment.Center
            };
            Grid.SetColumn(time, 1);
            grid.Children.Add(time);
            panel.Children.Add(grid);
            panel.Children.Add(new Border { Height = 1, Background = Brush(Color.FromRgb(226, 232, 240)) });
        }
    }

    private void AddDetail(Panel panel, string label, string value)
    {
        var grid = new Grid { Margin = new Thickness(0, 4, 0, 4) };
        grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(105) });
        grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        grid.Children.Add(new TextBlock { Text = label, FontSize = 9, Foreground = Brush(MutedColor), VerticalAlignment = VerticalAlignment.Top });
        var valueText = new TextBlock { Text = value, FontSize = 10, Foreground = Brush(TextColor), TextWrapping = TextWrapping.Wrap };
        Grid.SetColumn(valueText, 1);
        grid.Children.Add(valueText);
        panel.Children.Add(grid);
    }

    private void AddGuideItem(Panel panel, string number, string title, string body)
    {
        var grid = new Grid();
        grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(37) });
        grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        var numberBorder = new Border
        {
            Width = 29,
            Height = 29,
            CornerRadius = new CornerRadius(9),
            Background = Brush(Color.FromRgb(255, 243, 233)),
            Child = new TextBlock
            {
                Text = number,
                FontSize = 10,
                FontWeight = FontWeights.Bold,
                Foreground = Brush(AccentColor),
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center
            }
        };
        grid.Children.Add(numberBorder);
        var content = new StackPanel();
        content.Children.Add(new TextBlock { Text = title, FontSize = 11, FontWeight = FontWeights.Bold, Foreground = Brush(TextColor) });
        content.Children.Add(new TextBlock { Text = body, FontSize = 10, Foreground = Brush(MutedColor), TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 5, 0, 0) });
        Grid.SetColumn(content, 1);
        grid.Children.Add(content);
        var card = Card(grid);
        card.Margin = new Thickness(0, 0, 0, 9);
        panel.Children.Add(card);
    }

    private Button ActionButton(string text, Action action, bool primary = false)
    {
        var button = new Button
        {
            Content = text,
            Padding = new Thickness(12, 7, 12, 7),
            Margin = new Thickness(0, 0, 8, 8),
            Background = Brush(primary ? AccentColor : PanelColor),
            Foreground = primary ? Brushes.White : Brush(TextColor),
            BorderBrush = Brush(primary ? AccentColor : Color.FromRgb(226, 232, 240)),
            BorderThickness = primary ? new Thickness(0) : new Thickness(1),
            MinHeight = 32,
            FontSize = 10,
            FontWeight = FontWeights.SemiBold,
            Cursor = System.Windows.Input.Cursors.Hand
        };
        button.Click += (_, _) => action();
        return button;
    }

    private static TextBlock SectionLabel(string value) => new()
    {
        Text = value,
        FontSize = 9,
        FontWeight = FontWeights.Bold,
        Foreground = Brush(MutedColor)
    };

    private static TextBlock BodyText(string value, double size) => new()
    {
        Text = value,
        FontSize = size,
        Foreground = Brush(MutedColor),
        TextWrapping = TextWrapping.Wrap,
        Margin = new Thickness(0, 7, 0, 0)
    };

    private StackPanel NewPageStack() => new() { Margin = new Thickness(0, 1, 0, 7) };

    private ScrollViewer NewScroll(UIElement content) => new()
    {
        Content = content,
        VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
        HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled,
        CanContentScroll = false,
        PanningMode = PanningMode.VerticalOnly,
        Background = Brushes.Transparent
    };

    private Border Card(UIElement content) => new()
    {
        Background = Brush(PanelColor),
        BorderBrush = Brush(Color.FromRgb(226, 232, 240)),
        BorderThickness = new Thickness(1),
        CornerRadius = new CornerRadius(5),
        Padding = new Thickness(12),
        SnapsToDevicePixels = true,
        Child = content
    };

    private static SolidColorBrush Brush(Color color) => new(color);
    private static SolidColorBrush Brush(string color) =>
        new((Color)ColorConverter.ConvertFromString(color)!);

    private static Color ScoreColor(int score) =>
        score >= 85 ? GreenColor : score >= 65 ? Color.FromRgb(24, 183, 164) : AccentColor;

    private static string FormatBytes(ulong bytes) => bytes < 1024UL * 1024 * 1024
        ? $"{bytes / 1024d / 1024:F1} MB"
        : $"{bytes / 1024d / 1024 / 1024:F1} GB";

    private static string FormatDuration(TimeSpan value) =>
        value.TotalHours >= 1
            ? $"{(int)value.TotalHours} giờ {value.Minutes} phút"
            : $"{Math.Max(0, value.Minutes)} phút";
    
    private static bool IsWithinPath(string path, string root)
    {
        var normalized = Path.GetFullPath(root);
        if (!Path.EndsInDirectorySeparator(normalized))
            normalized += Path.DirectorySeparatorChar;
        return Path.GetFullPath(path).StartsWith(normalized, StringComparison.OrdinalIgnoreCase);
    }
}

/// <summary>
/// Small, low-cost motion primitives shared by all KHÁNG SINH VIRUS workspaces.
/// Honors the Windows client-area animation preference and never runs a perpetual animation.
/// </summary>
internal static class RedShieldUiMotion
{
    private static readonly ConditionalWeakTable<Button, ScaleTransform> ButtonScales = new();

    public static void AttachButtons(DependencyObject root)
    {
        if (root is Button button)
            AttachButton(button);

        if (root is not Visual && root is not System.Windows.Media.Media3D.Visual3D)
            return;

        int childCount;
        try { childCount = VisualTreeHelper.GetChildrenCount(root); }
        catch (InvalidOperationException) { return; }

        for (var index = 0; index < childCount; index++)
            AttachButtons(VisualTreeHelper.GetChild(root, index));
    }

    public static void Reveal(UIElement? element)
    {
        if (element is null)
            return;

        if (!SystemParameters.ClientAreaAnimation)
        {
            element.BeginAnimation(UIElement.OpacityProperty, null);
            element.Opacity = 1;
            element.RenderTransform = Transform.Identity;
            return;
        }

        var slide = new TranslateTransform(0, 7);
        element.RenderTransform = slide;
        element.Opacity = 0;

        var fade = new DoubleAnimation
        {
            To = 1,
            Duration = TimeSpan.FromMilliseconds(175),
            EasingFunction = new CubicEase { EasingMode = EasingMode.EaseOut },
            FillBehavior = FillBehavior.HoldEnd
        };
        var move = new DoubleAnimation
        {
            To = 0,
            Duration = TimeSpan.FromMilliseconds(190),
            EasingFunction = new CubicEase { EasingMode = EasingMode.EaseOut },
            FillBehavior = FillBehavior.HoldEnd
        };

        element.BeginAnimation(UIElement.OpacityProperty, fade, HandoffBehavior.SnapshotAndReplace);
        slide.BeginAnimation(TranslateTransform.YProperty, move, HandoffBehavior.SnapshotAndReplace);
    }

    private static void AttachButton(Button button)
    {
        if (ButtonScales.TryGetValue(button, out _))
            return;

        var scale = new ScaleTransform(1, 1);
        button.RenderTransformOrigin = new Point(0.5, 0.5);
        button.RenderTransform = scale;
        ButtonScales.Add(button, scale);

        button.PreviewMouseDown += (_, _) =>
        {
            if (button.IsEnabled)
                AnimateScale(scale, 0.985, 80);
        };
        button.PreviewMouseUp += (_, _) => AnimateScale(scale, 1, 135);
        button.LostMouseCapture += (_, _) => AnimateScale(scale, 1, 135);
        button.MouseLeave += (_, _) => AnimateScale(scale, 1, 135);
        button.PreviewKeyDown += (_, args) =>
        {
            if (button.IsEnabled && args.Key is Key.Enter or Key.Space)
                AnimateScale(scale, 0.985, 80);
        };
        button.PreviewKeyUp += (_, args) =>
        {
            if (args.Key is Key.Enter or Key.Space)
                AnimateScale(scale, 1, 135);
        };
    }

    private static void AnimateScale(ScaleTransform scale, double target, int milliseconds)
    {
        if (!SystemParameters.ClientAreaAnimation)
        {
            scale.ScaleX = 1;
            scale.ScaleY = 1;
            return;
        }

        scale.BeginAnimation(ScaleTransform.ScaleXProperty, new DoubleAnimation
        {
            To = target,
            Duration = TimeSpan.FromMilliseconds(milliseconds),
            EasingFunction = new CubicEase { EasingMode = EasingMode.EaseOut }
        }, HandoffBehavior.SnapshotAndReplace);
        scale.BeginAnimation(ScaleTransform.ScaleYProperty, new DoubleAnimation
        {
            To = target,
            Duration = TimeSpan.FromMilliseconds(milliseconds),
            EasingFunction = new CubicEase { EasingMode = EasingMode.EaseOut }
        }, HandoffBehavior.SnapshotAndReplace);
    }
}

/// <summary>
/// Compatibility wrapper for callers that still need PC Center as a standalone window.
/// The main application embeds PcCenterView directly in its existing workspace.
/// </summary>
public sealed class PcCenterWindow : Window
{
    public PcCenterWindow()
    {
        Title = "KHÁNG SINH VIRUS 4.3.0 · Trung tâm PC";
        Width = 1160;
        Height = 780;
        MinWidth = 900;
        MinHeight = 600;
        ResizeMode = ResizeMode.CanMinimize;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;
        Background = new SolidColorBrush(Color.FromRgb(243, 247, 251));
        Content = new PcCenterView();
    }
}

/// <summary>
/// Keeps secondary workspaces inside the usable area of the monitor that owns the
/// parent window. Native monitor coordinates are converted to WPF device-independent
/// units, preventing title bars and bottom actions from being clipped at high DPI.
/// </summary>
internal static class WindowLayoutHelper
{
    private const uint MonitorDefaultToNearest = 2;

    [StructLayout(LayoutKind.Sequential)]
    private struct NativeRect
    {
        public int Left;
        public int Top;
        public int Right;
        public int Bottom;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Auto)]
    private struct MonitorInfo
    {
        public int Size;
        public NativeRect Monitor;
        public NativeRect Work;
        public uint Flags;
    }

    [DllImport("user32.dll", ExactSpelling = true)]
    private static extern IntPtr MonitorFromWindow(IntPtr hwnd, uint flags);

    [DllImport("user32.dll", CharSet = CharSet.Auto)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool GetMonitorInfo(IntPtr monitor, ref MonitorInfo info);

    public static void FitToWorkArea(Window window, double desiredWidth, double desiredHeight,
        double minimumWidth, double minimumHeight)
    {
        if (!window.IsLoaded) return;

        var anchor = window.Owner ?? window;
        var handle = new WindowInteropHelper(anchor).Handle;
        var monitor = handle == IntPtr.Zero ? IntPtr.Zero : MonitorFromWindow(handle, MonitorDefaultToNearest);

        double workLeft;
        double workTop;
        double workWidth;
        double workHeight;
        var dpi = VisualTreeHelper.GetDpi(window);
        var scaleX = dpi.DpiScaleX > 0 ? dpi.DpiScaleX : 1d;
        var scaleY = dpi.DpiScaleY > 0 ? dpi.DpiScaleY : 1d;

        var info = new MonitorInfo { Size = Marshal.SizeOf<MonitorInfo>() };
        if (monitor != IntPtr.Zero && GetMonitorInfo(monitor, ref info))
        {
            workLeft = info.Work.Left / scaleX;
            workTop = info.Work.Top / scaleY;
            workWidth = (info.Work.Right - info.Work.Left) / scaleX;
            workHeight = (info.Work.Bottom - info.Work.Top) / scaleY;
        }
        else
        {
            var fallback = SystemParameters.WorkArea;
            workLeft = fallback.Left;
            workTop = fallback.Top;
            workWidth = fallback.Width;
            workHeight = fallback.Height;
        }

        // Leave room for the taskbar, resize border and non-client title bar.
        var availableWidth = Math.Max(360, workWidth - 32);
        var availableHeight = Math.Max(360, workHeight - 40);
        window.SizeToContent = SizeToContent.Manual;
        window.MaxWidth = availableWidth;
        window.MaxHeight = availableHeight;
        window.MinWidth = Math.Min(minimumWidth, availableWidth);
        window.MinHeight = Math.Min(minimumHeight, availableHeight);
        window.Width = Math.Min(desiredWidth, availableWidth);
        window.Height = Math.Min(desiredHeight, availableHeight);
        window.WindowStartupLocation = WindowStartupLocation.Manual;
        window.Left = workLeft + Math.Max(0, (workWidth - window.Width) / 2);
        window.Top = workTop + Math.Max(0, (workHeight - window.Height) / 2);
    }
}
