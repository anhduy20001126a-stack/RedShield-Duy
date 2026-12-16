using Microsoft.Win32;
using RedShield.Desktop.Services;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Data;
using System.Windows.Media;
using System.Windows.Threading;

namespace RedShield.Desktop;

/// <summary>
/// Embedded AI Defense workspace. Monitoring runs only while this view is active.
/// All file remediation remains user-confirmed.
/// </summary>
public sealed class AiDefenseView : UserControl
{
    private readonly AiDefenseService _defense = new();
    private readonly AiAssistantService _assistant = new();
    private readonly DispatcherTimer _monitorTimer = new() { Interval = TimeSpan.FromSeconds(45) };
    private readonly HashSet<int> _knownProcessIds = new();

    private TextBlock _scoreText = null!;
    private TextBlock _statusText = null!;
    private TextBlock _systemSummary = null!;
    private TextBlock _monitorStatus = null!;
    private TextBlock _fileSummary = null!;
    private TextBlock _fileDetails = null!;
    private ListBox _evidenceList = null!;
    private TextBox _filePath = null!;
    private TextBox _question = null!;
    private TextBlock _assistantAnswer = null!;
    private TextBox _apiEndpoint = null!;
    private TextBox _apiModel = null!;
    private PasswordBox _apiKey = null!;
    private CheckBox _useCloud = null!;
    private ProgressBar _scoreBar = null!;
    private ContentControl _sectionHost = null!;
    private TextBlock _sectionTitle = null!;
    private TextBlock _sectionSubtitle = null!;
    private readonly Dictionary<string, Button> _sectionButtons = new(StringComparer.Ordinal);

    private AiSecuritySnapshot? _lastSnapshot;
    private AiFileAssessment? _lastFileAssessment;
    private bool _monitoring;
    private bool _monitorScanRunning;
    private int _viewLoadGeneration;
    private string _currentSection = "Overview";

    public AiDefenseView()
    {
        Background = Brush("#F3F7FB");
        Foreground = Brush("#1E293B");
        FontFamily = new FontFamily("Segoe UI");
        Content = BuildLayout();

        Loaded += (_, _) => RedShieldUiMotion.AttachButtons(this);
        Loaded += WindowLoaded;
        Unloaded += (_, _) =>
        {
            Interlocked.Increment(ref _viewLoadGeneration);
            _monitorTimer.Stop();
            _monitoring = false;
            _monitorScanRunning = false;
        };
        _monitorTimer.Tick += MonitorTick;
    }

    private UIElement BuildLayout()
    {
        var root = new Grid
        {
            Background = Brush("#F3F7FB"),
            UseLayoutRounding = true,
            SnapsToDevicePixels = true
        };
        root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(204) });
        root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

        // Consistent KHÁNG SINH VIRUS navigation rail; content pages retain their existing workflows.
        var sidebar = new DockPanel { Background = Brush("#0B1B2E"), LastChildFill = true };
        var brand = new StackPanel { Margin = new Thickness(16, 16, 14, 16) };
        var brandRow = new StackPanel { Orientation = Orientation.Horizontal };
        brandRow.Children.Add(new Border
        {
            Width = 36,
            Height = 36,
            CornerRadius = new CornerRadius(5),
            Background = Brush("#18B7A4"),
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
        var brandText = new StackPanel { VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(9, 0, 0, 0) };
        brandText.Children.Add(new TextBlock
        {
            Text = "KHÁNG SINH VIRUS",
            FontSize = 12,
            FontWeight = FontWeights.ExtraBold,
            Foreground = Brushes.White
        });
        brandText.Children.Add(new TextBlock
        {
            Text = "AI DEFENSE",
            FontSize = 8,
            FontWeight = FontWeights.Bold,
            Foreground = Brush("#94A3B8"),
            Margin = new Thickness(0, 2, 0, 0)
        });
        brandRow.Children.Add(brandText);
        brand.Children.Add(brandRow);
        brand.Children.Add(new TextBlock
        {
            Text = "PHÒNG THỦ THÔNG MINH",
            FontSize = 9,
            FontWeight = FontWeights.Bold,
            Foreground = Brush("#DFF7F3"),
            Margin = new Thickness(1, 12, 0, 0)
        });
        DockPanel.SetDock(brand, Dock.Top);
        sidebar.Children.Add(brand);

        var localCard = new Border
        {
            Background = Brush("#102840"),
            BorderBrush = Brush("#24445B"),
            BorderThickness = new Thickness(1),
            CornerRadius = new CornerRadius(5),
            Padding = new Thickness(9),
            Margin = new Thickness(10, 10, 10, 12),
            Child = new StackPanel
            {
                Children =
                {
                    new TextBlock { Text = "●  PHÂN TÍCH TẠI MÁY", FontSize = 9, FontWeight = FontWeights.Bold, Foreground = Brush("#6EDCB4") },
                    new TextBlock { Text = "Tệp được phân tích cục bộ. Chỉ trợ lý AI đám mây mới gửi ngữ cảnh khi bạn chủ động bật.", FontSize = 9, Foreground = Brush("#B8C6D8"), TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 6, 0, 0) }
                }
            }
        };
        DockPanel.SetDock(localCard, Dock.Bottom);
        sidebar.Children.Add(localCard);

        var nav = new StackPanel { Margin = new Thickness(10, 0, 10, 0) };
        nav.Children.Add(new TextBlock
        {
            Text = "KHÔNG GIAN PHÒNG THỦ",
            FontSize = 8,
            FontWeight = FontWeights.Bold,
            Foreground = Brush("#8FA4BE"),
            Margin = new Thickness(8, 0, 0, 6)
        });
        nav.Children.Add(SectionButton("◉", "Tổng quan", "Trạng thái hệ thống", "Overview"));
        nav.Children.Add(SectionButton("⌕", "Phân tích tệp", "Kiểm tra tệp và thư mục", "Files"));
        nav.Children.Add(SectionButton("✦", "Trợ lý AI", "Giải thích và hỏi đáp", "Assistant"));
        sidebar.Children.Add(new ScrollViewer
        {
            Content = nav,
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
            HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled,
            CanContentScroll = false,
            PanningMode = PanningMode.VerticalOnly,
            Background = Brushes.Transparent
        });

        Grid.SetColumn(sidebar, 0);
        root.Children.Add(sidebar);

        var workspace = new Grid { Margin = new Thickness(18, 14, 18, 14) };
        workspace.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        workspace.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });

        var header = new Grid { Margin = new Thickness(0, 0, 0, 11) };
        header.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        header.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        var heading = new StackPanel();
        heading.Children.Add(new TextBlock
        {
            Text = "KHÁNG SINH VIRUS  /  TRUNG TÂM PHÒNG THỦ",
            FontSize = 9,
            FontWeight = FontWeights.Bold,
            Foreground = Brush("#0D6975")
        });
        _sectionTitle = new TextBlock
        {
            Text = "Tổng quan bảo mật",
            FontSize = 23,
            FontWeight = FontWeights.Bold,
            Foreground = Brush("#1E293B"),
            Margin = new Thickness(0, 3, 0, 2)
        };
        _sectionSubtitle = new TextBlock
        {
            Text = "Theo dõi tình trạng bảo vệ và hoạt động đáng chú ý trên thiết bị.",
            FontSize = 10,
            Foreground = Brush("#64748B"),
            TextWrapping = TextWrapping.Wrap
        };
        heading.Children.Add(_sectionTitle);
        heading.Children.Add(_sectionSubtitle);
        header.Children.Add(heading);

        var privacy = new Border
        {
            Background = Brush("#EEF8F3"),
            BorderBrush = Brush("#BFE6D8"),
            BorderThickness = new Thickness(1),
            CornerRadius = new CornerRadius(5),
            Padding = new Thickness(13, 10, 13, 10),
            VerticalAlignment = VerticalAlignment.Center,
            Child = new StackPanel
            {
                Children =
                {
                    new TextBlock { Text = "●  LOCAL-FIRST", Foreground = Brush("#16865B"), FontSize = 9, FontWeight = FontWeights.Bold },
                    new TextBlock { Text = "Ưu tiên xử lý trên máy", Foreground = Brush("#475569"), FontSize = 9, Margin = new Thickness(0, 3, 0, 0) }
                }
            }
        };
        Grid.SetColumn(privacy, 1);
        header.Children.Add(privacy);
        workspace.Children.Add(header);

        _sectionHost = new ContentControl { Background = Brushes.Transparent };
        Grid.SetRow(_sectionHost, 1);
        workspace.Children.Add(_sectionHost);
        Grid.SetColumn(workspace, 1);
        root.Children.Add(workspace);

        NavigateSection("Overview");
        return root;
    }

    private Button SectionButton(string glyph, string label, string description, string page)
    {
        var content = new StackPanel { Orientation = Orientation.Horizontal };
        content.Children.Add(new TextBlock
        {
            Text = glyph,
            Width = 29,
            FontSize = 16,
            FontWeight = FontWeights.Bold,
            Foreground = Brush("#94A3B8"),
            VerticalAlignment = VerticalAlignment.Center
        });
        var text = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
        text.Children.Add(new TextBlock { Text = label, FontSize = 10, FontWeight = FontWeights.SemiBold, Foreground = Brush("#E2E8F0") });
        text.Children.Add(new TextBlock { Text = description, FontSize = 8, Foreground = Brush("#94A3B8"), Margin = new Thickness(0, 2, 0, 0) });
        content.Children.Add(text);

        var button = new Button
        {
            Content = content,
            HorizontalContentAlignment = HorizontalAlignment.Left,
            Padding = new Thickness(10, 7, 8, 7),
            Margin = new Thickness(0, 0, 0, 6),
            MinHeight = 42,
            Background = Brushes.Transparent,
            BorderBrush = Brushes.Transparent,
            BorderThickness = new Thickness(1),
            Cursor = System.Windows.Input.Cursors.Hand,
            ToolTip = description,
            FontFamily = new FontFamily("Segoe UI")
        };
        button.Click += (_, _) => NavigateSection(page);
        button.MouseEnter += (_, _) =>
        {
            if (!string.Equals(_currentSection, page, StringComparison.Ordinal))
                button.Background = Brush("#0D6975");
        };
        button.MouseLeave += (_, _) =>
        {
            if (!string.Equals(_currentSection, page, StringComparison.Ordinal))
                button.Background = Brushes.Transparent;
        };
        _sectionButtons[page] = button;
        return button;
    }

    private void NavigateSection(string page)
    {
        _currentSection = page;
        switch (page)
        {
            case "Overview":
                _sectionTitle.Text = "Tổng quan bảo mật";
                _sectionSubtitle.Text = "Theo dõi trạng thái Defender, tường lửa, cảnh báo và hoạt động đáng chú ý.";
                _sectionHost.Content = BuildOverviewTab();
                break;
            case "Files":
                _sectionTitle.Text = "Phân tích tệp và thư mục";
                _sectionSubtitle.Text = "Kiểm tra tĩnh có giải thích hoặc chuyển tác vụ quét sâu cho Microsoft Defender.";
                _sectionHost.Content = BuildFileTab();
                break;
            case "Assistant":
                _sectionTitle.Text = "Trợ lý AI bảo mật";
                _sectionSubtitle.Text = "Đặt câu hỏi về kết quả phân tích; kết nối dịch vụ đám mây là tùy chọn.";
                _sectionHost.Content = BuildAssistantTab();
                break;
        }

        if (_sectionHost.Content is UIElement activeContent)
        {
            RedShieldUiMotion.Reveal(activeContent);
            RedShieldUiMotion.AttachButtons(activeContent);
        }

        RedShieldUiMotion.AttachButtons(this);

        foreach (var pair in _sectionButtons)
        {
            var selected = string.Equals(pair.Key, page, StringComparison.Ordinal);
            var button = pair.Value;
            button.Background = selected ? Brush("#0D6975") : Brushes.Transparent;
            button.BorderBrush = selected ? Brush("#0D6975") : Brushes.Transparent;
            if (button.Content is StackPanel row && row.Children.Count >= 2)
            {
                if (row.Children[0] is TextBlock glyph)
                    glyph.Foreground = Brush(selected ? "#18B7A4" : "#94A3B8");
                if (row.Children[1] is StackPanel label && label.Children.Count > 0 &&
                    label.Children[0] is TextBlock title)
                    title.Foreground = Brushes.White;
            }
        }
    }

    private UIElement BuildOverviewTab()
    {
        var scroll = NewScroll();
        var stack = new StackPanel { Margin = new Thickness(4, 8, 4, 8) };
        scroll.Content = stack;

        var actions = new WrapPanel { Margin = new Thickness(0, 0, 0, 12) };
        actions.Children.Add(MakeButton("↻  Phân tích hệ thống", async (_, _) => await RefreshOverviewAsync(), true));
        actions.Children.Add(MakeButton("Ⅱ / ▶  Bật hoặc tắt giám sát", (_, _) => ToggleMonitor()));
        stack.Children.Add(actions);

        var grid = new Grid { Margin = new Thickness(0, 0, 0, 12) };
        grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(0.85, GridUnitType.Star) });
        grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1.4, GridUnitType.Star) });

        var scorePanel = new StackPanel { Margin = new Thickness(0, 0, 8, 0) };
        scorePanel.Children.Add(Label("ĐIỂM AN TOÀN AI"));
        _scoreText = new TextBlock { Text = "--/100", FontSize = 38, FontWeight = FontWeights.Bold, Foreground = Brush("#1E293B"), Margin = new Thickness(0, 7, 0, 4) };
        scorePanel.Children.Add(_scoreText);
        _scoreBar = new ProgressBar { Minimum = 0, Maximum = 100, Height = 12, Foreground = Brush("#16865B"), Background = Brush("#E2E8F0"), Margin = new Thickness(0, 4, 0, 9) };
        scorePanel.Children.Add(_scoreBar);
        _statusText = new TextBlock { Text = "Chưa phân tích", FontSize = 14, FontWeight = FontWeights.SemiBold, Foreground = Brush("#64748B") };
        scorePanel.Children.Add(_statusText);
        scorePanel.Children.Add(new TextBlock
        {
            Text = "Điểm là chỉ báo tư thế bảo mật, không phải xác suất máy bị nhiễm mã độc.",
            TextWrapping = TextWrapping.Wrap,
            FontSize = 10,
            Foreground = Brush("#64748B"),
            Margin = new Thickness(0, 10, 0, 0)
        });
        var scoreCard = Card(scorePanel);
        Grid.SetColumn(scoreCard, 0);
        grid.Children.Add(scoreCard);

        var summaryPanel = new StackPanel();
        summaryPanel.Children.Add(Label("TÓM TẮT THỰC TẾ"));
        _systemSummary = new TextBlock
        {
            Text = "Nhấn Phân tích hệ thống để đọc trạng thái Defender, Firewall, lịch sử phát hiện và tiến trình ở vị trí đáng chú ý.",
            TextWrapping = TextWrapping.Wrap,
            FontSize = 11,
            Foreground = Brush("#475569"),
            Margin = new Thickness(0, 8, 0, 4)
        };
        summaryPanel.Children.Add(_systemSummary);
        _monitorStatus = new TextBlock
        {
            Text = "Giám sát sự kiện: chưa khởi động",
            Foreground = Brush("#16865B"),
            FontSize = 10,
            Margin = new Thickness(0, 10, 0, 0)
        };
        summaryPanel.Children.Add(_monitorStatus);
        var summaryCard = Card(summaryPanel);
        Grid.SetColumn(summaryCard, 1);
        grid.Children.Add(summaryCard);
        stack.Children.Add(grid);

        var findingsPanel = new StackPanel();
        findingsPanel.Children.Add(Label("CÁC PHÁT HIỆN CẦN CHÚ Ý"));
        _systemSummary.Tag = null;
        _alertList = new ListBox
        {
            Background = Brush("#FFFFFF"),
            Foreground = Brush("#334155"),
            BorderThickness = new Thickness(0),
            MinHeight = 170,
            MaxHeight = 340,
            Padding = new Thickness(8),
            FontSize = 11
        };
        findingsPanel.Children.Add(_alertList);
        stack.Children.Add(Card(findingsPanel));

        stack.Children.Add(new TextBlock
        {
            Text = "Phạm vi giám sát: các tiến trình chạy từ thư mục tạm/AppData/Downloads/Startup mới xuất hiện trong thời gian trang AI đang hiển thị. Đây là giám sát heuristic, không phải driver bảo vệ kernel hoặc antivirus thời gian thực.",
            FontSize = 10,
            Foreground = Brush("#64748B"),
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(2, 12, 2, 4)
        });

        return scroll;
    }

    private ListBox _alertList = null!;

    private UIElement BuildFileTab()
    {
        var scroll = NewScroll();
        var stack = new StackPanel { Margin = new Thickness(4, 8, 4, 8) };
        scroll.Content = stack;

        stack.Children.Add(Label("CHỌN TỆP HOẶC THƯ MỤC CẦN KIỂM TRA"));
        stack.Children.Add(new TextBlock
        {
            Text = "Phân tích tĩnh AI hỗ trợ nhiều loại tệp phổ thông. Muốn kiểm tra sâu toàn bộ nội dung hoặc quét cả thư mục, hãy chuyển mục đã chọn cho Microsoft Defender.",
            FontSize = 10,
            Foreground = Brush("#64748B"),
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(0, 6, 0, 8)
        });
        var pathRow = new Grid { Margin = new Thickness(0, 8, 0, 10) };
        pathRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        pathRow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        pathRow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        _filePath = new TextBox
        {
            Background = Brush("#FFFFFF"),
            Foreground = Brush("#1E293B"),
            BorderBrush = Brush("#CBD5E1"),
            Padding = new Thickness(8),
            FontSize = 11,
            VerticalContentAlignment = VerticalAlignment.Center
        };
        pathRow.Children.Add(_filePath);
        var browse = MakeButton("Chọn tệp…", (_, _) => BrowseFile());
        Grid.SetColumn(browse, 1);
        pathRow.Children.Add(browse);
        var browseFolder = MakeButton("Chọn thư mục…", (_, _) => BrowseFolder());
        Grid.SetColumn(browseFolder, 2);
        pathRow.Children.Add(browseFolder);
        stack.Children.Add(pathRow);

        var buttons = new WrapPanel { Margin = new Thickness(0, 0, 0, 12) };
        buttons.Children.Add(MakeButton("✦  Phân tích tĩnh AI", async (_, _) => await AnalyzeFileAsync(), true));
        buttons.Children.Add(MakeButton("Quét sâu toàn mục bằng Defender", async (_, _) => await RunDefenderAuditAsync()));
        buttons.Children.Add(MakeButton("Quét & xử lý bằng Defender", async (_, _) => await RunDefenderRemediationAsync(), true));
        buttons.Children.Add(MakeButton("Đưa tệp vào kho cách ly", async (_, _) => await QuarantineFileAsync()));
        stack.Children.Add(buttons);

        _fileSummary = new TextBlock
        {
            Text = "Chưa có tệp được phân tích.",
            FontSize = 17,
            FontWeight = FontWeights.Bold,
            Foreground = Brush("#1E293B"),
            TextWrapping = TextWrapping.Wrap
        };
        var resultPanel = new StackPanel();
        resultPanel.Children.Add(Label("KẾT QUẢ PHÂN TÍCH"));
        resultPanel.Children.Add(_fileSummary);
        _fileDetails = new TextBlock
        {
            Text = "Phân tích AI tĩnh lấy tối đa 3 mẫu 1 MiB ở đầu/giữa/cuối và tính SHA-256 trên toàn bộ tệp. Muốn quét toàn bộ nội dung tệp hoặc thư mục, hãy dùng Quét sâu toàn mục bằng Microsoft Defender. Nội dung tệp không được gửi lên Internet.",
            FontSize = 10,
            Foreground = Brush("#64748B"),
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(0, 9, 0, 4)
        };
        resultPanel.Children.Add(_fileDetails);
        stack.Children.Add(Card(resultPanel));

        var evidencePanel = new StackPanel { Margin = new Thickness(0, 12, 0, 0) };
        evidencePanel.Children.Add(Label("BẰNG CHỨNG / TÍN HIỆU"));
        _evidenceList = new ListBox
        {
            Background = Brush("#FFFFFF"),
            Foreground = Brush("#334155"),
            BorderThickness = new Thickness(0),
            MinHeight = 150,
            MaxHeight = 320,
            Padding = new Thickness(8),
            FontSize = 11
        };
        evidencePanel.Children.Add(_evidenceList);
        stack.Children.Add(Card(evidencePanel));

        stack.Children.Add(new TextBlock
        {
            Text = "Minh bạch phạm vi: SHA-256 được tính trên toàn bộ tệp; phân tích tĩnh lấy tối đa 3 mẫu 1 MiB ở đầu/giữa/cuối. Đây không phải giải mã mọi định dạng hoặc quét runtime. Nút Quét sâu chuyển toàn bộ tệp/thư mục cho Microsoft Defender. AI Risk Engine là heuristic có giải thích, chưa phải mô hình ML malware được huấn luyện độc lập.",
            FontSize = 10,
            Foreground = Brush("#0D6975"),
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(2, 12, 2, 4)
        });

        return scroll;
    }

    private UIElement BuildAssistantTab()
    {
        var scroll = NewScroll();
        var stack = new StackPanel { Margin = new Thickness(4, 8, 4, 8) };
        scroll.Content = stack;

        stack.Children.Add(Label("KẾT NỐI MÔ HÌNH NGÔN NGỮ TÙY CHỌN"));
        stack.Children.Add(new TextBlock
        {
            Text = "Có thể dùng trợ lý cục bộ không cần Internet, hoặc cấu hình API tương thích OpenAI để có hội thoại tự nhiên hơn. API key do người dùng tự cung cấp và được mã hóa bằng Windows DPAPI.",
            TextWrapping = TextWrapping.Wrap,
            FontSize = 10,
            Foreground = Brush("#64748B"),
            Margin = new Thickness(0, 7, 0, 10)
        });

        var endpointGrid = new Grid();
        endpointGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1.5, GridUnitType.Star) });
        endpointGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        var endpointPanel = new StackPanel { Margin = new Thickness(0, 0, 8, 0) };
        endpointPanel.Children.Add(Label("ĐỊA CHỈ API HTTPS"));
        _apiEndpoint = NewTextBox("https://api.openai.com/v1/chat/completions");
        endpointPanel.Children.Add(_apiEndpoint);
        endpointGrid.Children.Add(endpointPanel);
        var modelPanel = new StackPanel();
        modelPanel.Children.Add(Label("MÔ HÌNH"));
        _apiModel = NewTextBox("gpt-4o-mini");
        modelPanel.Children.Add(_apiModel);
        Grid.SetColumn(modelPanel, 1);
        endpointGrid.Children.Add(modelPanel);
        stack.Children.Add(endpointGrid);

        var keyPanel = new StackPanel { Margin = new Thickness(0, 10, 0, 0) };
        keyPanel.Children.Add(Label("KHÓA API"));
        _apiKey = new PasswordBox
        {
            Background = Brush("#FFFFFF"),
            Foreground = Brush("#1E293B"),
            BorderBrush = Brush("#CBD5E1"),
            Padding = new Thickness(8),
            FontSize = 11
        };
        keyPanel.Children.Add(_apiKey);
        stack.Children.Add(keyPanel);

        var saveRow = new WrapPanel { Margin = new Thickness(0, 10, 0, 10) };
        saveRow.Children.Add(MakeButton("Lưu cấu hình AI", (_, _) => SaveAiSettings(), true));
        saveRow.Children.Add(MakeButton("Xóa cấu hình/API key", (_, _) => ClearAiSettings()));
        _useCloud = new CheckBox
        {
            Content = "Cho phép gửi câu hỏi và metadata đã rút gọn tới nhà cung cấp AI",
            Foreground = Brush("#334155"),
            FontSize = 10,
            IsChecked = false,
            VerticalAlignment = VerticalAlignment.Center,
            Margin = new Thickness(10, 4, 0, 4)
        };
        saveRow.Children.Add(_useCloud);
        stack.Children.Add(saveRow);

        stack.Children.Add(new Border
        {
            Background = Brush("#FFF7E8"),
            BorderBrush = Brush("#DFF7F3"),
            BorderThickness = new Thickness(1),
            CornerRadius = new CornerRadius(8),
            Padding = new Thickness(9),
            Child = new TextBlock
            {
                Text = "Quyền riêng tư: KHÁNG SINH VIRUS chỉ gửi câu hỏi, điểm/risk và các chỉ báo đã rút gọn; không gửi nội dung tệp, file bytes hay toàn bộ đường dẫn. Nhà cung cấp AI có thể tính phí API theo tài khoản của bạn. Không nhập thông tin cá nhân hoặc bí mật vào câu hỏi.",
                FontSize = 10,
                Foreground = Brush("#0D6975"),
                TextWrapping = TextWrapping.Wrap
            }
        });

        stack.Children.Add(Label("HỎI KHÁNG SINH VIRUS AI"));
        _question = new TextBox
        {
            Background = Brush("#FFFFFF"),
            Foreground = Brush("#1E293B"),
            BorderBrush = Brush("#CBD5E1"),
            Padding = new Thickness(9),
            FontSize = 11,
            MinHeight = 70,
            AcceptsReturn = true,
            TextWrapping = TextWrapping.Wrap,
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
            Margin = new Thickness(0, 8, 0, 8)
        };
        stack.Children.Add(_question);
        stack.Children.Add(MakeButton("Gửi câu hỏi", async (_, _) => await AskAssistantAsync(), true));

        _assistantAnswer = new TextBlock
        {
            Text = "Trợ lý sẵn sàng. Hãy hỏi về điểm bảo mật, tiến trình đáng ngờ hoặc kết quả phân tích tệp.",
            TextWrapping = TextWrapping.Wrap,
            FontSize = 11,
            Foreground = Brush("#334155")
        };
        var answerPanel = new StackPanel();
        answerPanel.Children.Add(Label("TRẢ LỜI"));
        answerPanel.Children.Add(_assistantAnswer);
        stack.Children.Add(Card(answerPanel));

        LoadAiSettingsIntoUi();
        return scroll;
    }

    private async void WindowLoaded(object sender, RoutedEventArgs e)
    {
        var generation = Interlocked.Increment(ref _viewLoadGeneration);
        try
        {
            foreach (var alert in await Task.Run(_defense.ReadRiskyProcessAlerts))
                _knownProcessIds.Add(alert.ProcessId);
        }
        catch { }

        // Navigation can unload the embedded view while the first process scan is running.
        // Never restart its timer after the user has already returned to another page.
        if (!IsLoaded || generation != Volatile.Read(ref _viewLoadGeneration))
            return;

        _monitoring = true;
        _monitorTimer.Start();
        _monitorStatus.Text = "Giám sát heuristic đang hoạt động khi trang AI được hiển thị.";
        await RefreshOverviewAsync();
    }

    private async Task RefreshOverviewAsync()
    {
        _statusText.Text = "Đang thu thập tín hiệu…";
        try
        {
            _lastSnapshot = await _defense.GetSystemSnapshotAsync();
            _scoreText.Text = $"{_lastSnapshot.SecurityScore}/100";
            _scoreBar.Value = _lastSnapshot.SecurityScore;
            _scoreBar.Foreground = _lastSnapshot.SecurityScore >= 80
                ? Brush("#16865B")
                : _lastSnapshot.SecurityScore >= 60 ? Brush("#18B7A4") : Brush("#0D6975");
            _statusText.Text = _lastSnapshot.Status;
            _statusText.Foreground = _lastSnapshot.SecurityScore >= 80
                ? Brush("#16865B")
                : _lastSnapshot.SecurityScore >= 60 ? Brush("#0D6975") : Brush("#0D6975");
            _systemSummary.Text = _lastSnapshot.Summary;

            var rows = new List<string>
            {
                $"Defender chủ động: {(_lastSnapshot.DefenderAvailable ? "Có" : "Không / chưa xác minh")}",
                $"Bảo vệ thời gian thực: {(_lastSnapshot.RealTimeProtectionEnabled ? "Bật" : "Tắt / chưa xác minh")}",
                $"Windows Firewall: {(_lastSnapshot.FirewallEnabled ? "Bật" : "Tắt / chưa xác minh")}",
                $"Phát hiện Defender đang hoạt động: {_lastSnapshot.ActiveDefenderThreats}",
                $"Tiến trình ở vị trí đáng chú ý: {_lastSnapshot.ProcessAlerts.Count}"
            };
            rows.AddRange(_lastSnapshot.Findings.Select(x => "• " + x));
            rows.AddRange(_lastSnapshot.ProcessAlerts.Select(x =>
                $"• PID {x.ProcessId} · {x.ProcessName} · {x.Explanation}"));
            if (rows.Count == 5)
                rows.Add("Không thấy cảnh báo nổi bật trong các nguồn vừa kiểm tra; kết quả không chứng nhận hệ thống sạch.");
            _alertList.ItemsSource = rows;
        }
        catch (Exception ex)
        {
            _statusText.Text = "Không thể hoàn tất phân tích";
            _systemSummary.Text = ex.Message;
        }
    }

    private async void MonitorTick(object? sender, EventArgs e)
    {
        if (!_monitoring || _monitorScanRunning) return;
        _monitorScanRunning = true;
        try
        {
            var current = await Task.Run(_defense.ReadRiskyProcessAlerts);
            var fresh = current.Where(x => _knownProcessIds.Add(x.ProcessId)).ToArray();
            foreach (var alert in fresh)
            {
                var text = $"Tiến trình mới cần rà soát: {alert.ProcessName} (PID {alert.ProcessId}), điểm tín hiệu {alert.RiskScore}/100. {alert.Explanation}";
                _assistantAnswer.Text = text;
                if (_alertList.Items.Count < 200)
                {
                    var visibleItems = _alertList.Items.Cast<object>()
                        .Select(item => item?.ToString() ?? string.Empty)
                        .ToList();
                    visibleItems.Add(text);
                    _alertList.ItemsSource = visibleItems;
                }
            }
            foreach (var item in current) _knownProcessIds.Add(item.ProcessId);
            _monitorStatus.Text = fresh.Length == 0
                ? "Giám sát: đang chạy · chưa có tiến trình mới ở vị trí đáng chú ý."
                : $"Giám sát: có {fresh.Length} tiến trình mới cần rà soát.";
        }
        catch (Exception ex)
        {
            _monitorStatus.Text = "Giám sát tạm thời không đọc được tiến trình: " + ex.Message;
        }
        finally
        {
            _monitorScanRunning = false;
        }
    }

    private void ToggleMonitor()
    {
        _monitoring = !_monitoring;
        if (_monitoring)
        {
            _monitorTimer.Start();
            _monitorStatus.Text = "Giám sát hành vi heuristic đang hoạt động khi trang AI được hiển thị.";
        }
        else
        {
            _monitorTimer.Stop();
            _monitorStatus.Text = "Đã tạm dừng giám sát hành vi.";
        }
    }

    private void BrowseFile()
    {
        var dialog = new OpenFileDialog
        {
            Title = "Chọn tệp để phân tích",
            CheckFileExists = true,
            Multiselect = false,
            Filter = "Tệp thực thi và script|*.exe;*.dll;*.scr;*.com;*.cpl;*.msi;*.ps1;*.psm1;*.bat;*.cmd;*.vbs;*.vbe;*.js;*.jse;*.hta;*.wsf|Tài liệu Office và PDF|*.doc;*.docx;*.docm;*.xls;*.xlsx;*.xlsm;*.ppt;*.pptx;*.pptm;*.pdf;*.rtf;*.odt;*.ods;*.odp|Tệp nén|*.zip;*.7z;*.rar;*.tar;*.gz;*.cab;*.iso|Ảnh và media|*.jpg;*.jpeg;*.png;*.gif;*.bmp;*.webp;*.mp3;*.mp4;*.mkv;*.wav|Tất cả tệp|*.*"
        };
        if (dialog.ShowDialog(Window.GetWindow(this)) == true)
        {
            _filePath.Text = dialog.FileName;
            _lastFileAssessment = null;
            _fileSummary.Text = "Đã chọn tệp mới. Hãy chạy phân tích AI trước khi cách ly.";
            _fileDetails.Text = "Phân tích tĩnh lấy mẫu đa điểm và hash toàn bộ tệp. Dùng quét sâu Defender để kiểm tra toàn bộ nội dung.";
            _evidenceList.ItemsSource = null;
        }
    }

    private void BrowseFolder()
    {
        var dialog = new OpenFolderDialog
        {
            Title = "Chọn thư mục cần quét sâu bằng Microsoft Defender",
            Multiselect = false
        };
        if (dialog.ShowDialog(Window.GetWindow(this)) == true)
        {
            _filePath.Text = dialog.FolderName;
            _lastFileAssessment = null;
            _fileSummary.Text = "Đã chọn thư mục. Dùng Quét sâu toàn mục bằng Defender để kiểm tra nội dung bên trong.";
            _fileDetails.Text = "Phân tích AI tĩnh hiện áp dụng cho từng tệp. Quét thư mục được chuyển cho Microsoft Defender.";
            _evidenceList.ItemsSource = null;
        }
    }

    private async Task AnalyzeFileAsync()
    {
        var path = _filePath.Text.Trim();
        if (string.IsNullOrWhiteSpace(path) || !File.Exists(path))
        {
            MessageBox.Show(Window.GetWindow(this), Directory.Exists(path)
                ? "Bạn đã chọn thư mục. Hãy dùng Quét sâu toàn mục bằng Defender."
                : "Hãy chọn một tệp hợp lệ trước.", "AI File Analyzer", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }

        _fileSummary.Text = "Đang phân tích tại máy…";
        _evidenceList.ItemsSource = null;
        try
        {
            _lastFileAssessment = await _defense.AnalyzeFileAsync(path);
            _fileSummary.Text = _lastFileAssessment.DisplaySummary;
            _fileSummary.Foreground = _lastFileAssessment.RiskScore >= 70
                ? Brush("#0D6975")
                : _lastFileAssessment.RiskScore >= 45 ? Brush("#0D6975") : Brush("#16865B");
            _fileDetails.Text =
                $"Tệp: {_lastFileAssessment.FileName}{Environment.NewLine}" +
                $"PE: {(_lastFileAssessment.IsPortableExecutable ? "Có" : "Không / không xác định")} · " +
                $"Authenticode: {(_lastFileAssessment.HasAuthenticodeSignature ? "Có" : "Không")} · " +
                $"Chuỗi chứng thư tin cậy: {(_lastFileAssessment.SignatureChainTrusted ? "Có" : "Không / chưa xác minh")}{Environment.NewLine}" +
                $"Entropy mẫu: {_lastFileAssessment.SampleEntropy:F2}/8.0 · " +
                $"Đã lấy mẫu: {_lastFileAssessment.SampledBytes:N0} byte · thời gian phân tích: {_lastFileAssessment.AnalysisDurationMs:N0} ms{Environment.NewLine}" +
                $"{_lastFileAssessment.AnalysisMode}{Environment.NewLine}" +
                $"Thời điểm: {_lastFileAssessment.AnalyzedAtUtc.ToLocalTime():dd/MM/yyyy HH:mm:ss}{Environment.NewLine}" +
                $"SHA-256: {_lastFileAssessment.Sha256}{Environment.NewLine}" +
                $"Khuyến nghị: {_lastFileAssessment.Recommendation}";
            _evidenceList.ItemsSource = _lastFileAssessment.Evidence.Count == 0
                ? new[] { "Không có chỉ báo tĩnh nổi bật trong các mẫu đã kiểm tra." }
                : _lastFileAssessment.Evidence.Select(x =>
                    $"{(x.Weight >= 0 ? "+" : "")}{x.Weight}  ·  {x.Title}{Environment.NewLine}{x.Explanation}").ToArray();
        }
        catch (Exception ex)
        {
            _lastFileAssessment = null;
            _fileSummary.Text = "Phân tích thất bại";
            _fileDetails.Text = ex.Message;
        }
    }

    private async Task RunDefenderAuditAsync()
    {
        var target = _filePath.Text.Trim();
        if (string.IsNullOrWhiteSpace(target) || (!File.Exists(target) && !Directory.Exists(target)))
        {
            MessageBox.Show(Window.GetWindow(this), "Hãy chọn một tệp hoặc thư mục hợp lệ trước.", "Microsoft Defender", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }

        var choice = MessageBox.Show(Window.GetWindow(this),
            "Microsoft Defender sẽ quét toàn bộ mục đã chọn ở chế độ -DisableRemediation. Defender sẽ kiểm tra nội dung theo engine bảo vệ của Windows nhưng KHÁNG SINH VIRUS không yêu cầu tự xử lý trong bước audit này. Tiếp tục?",
            "Xác nhận quét sâu an toàn", MessageBoxButton.YesNo, MessageBoxImage.Question);
        if (choice != MessageBoxResult.Yes) return;

        _fileDetails.Text = "Đang yêu cầu Microsoft Defender quét sâu toàn bộ mục đã chọn. Thời gian phụ thuộc dung lượng và loại tệp...";
        try
        {
            var result = await _defense.ScanWithDefenderWithoutRemediationAsync(target);
            var detail = $"Exit code: {result.ExitCode}{Environment.NewLine}{result.Verdict}{Environment.NewLine}{result.Output}";
            _fileDetails.Text += Environment.NewLine + Environment.NewLine + "KẾT QUẢ MICROSOFT DEFENDER:" + Environment.NewLine + detail;
            MessageBox.Show(Window.GetWindow(this), detail, "Kết quả quét Defender", MessageBoxButton.OK,
                result.ExitCode == 0 ? MessageBoxImage.Information : MessageBoxImage.Warning);
        }
        catch (Exception ex)
        {
            MessageBox.Show(Window.GetWindow(this), ex.Message, "Không thể quét bằng Defender", MessageBoxButton.OK, MessageBoxImage.Error);
        }
    }

    private async Task RunDefenderRemediationAsync()
    {
        var target = _filePath.Text.Trim();
        if (string.IsNullOrWhiteSpace(target) || (!File.Exists(target) && !Directory.Exists(target)))
        {
            MessageBox.Show(Window.GetWindow(this), "Hãy chọn một tệp hoặc thư mục hợp lệ trước.", "Microsoft Defender", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }

        var choice = MessageBox.Show(Window.GetWindow(this),
            "Yêu cầu Microsoft Defender quét mục đã chọn ở chế độ xử lý bình thường. Nếu Defender xác nhận mối đe dọa, chính sách Defender có thể cách ly hoặc xử lý tệp. KHÁNG SINH VIRUS không tự xóa tệp. Tiếp tục?",
            "Xác nhận quét và xử lý", MessageBoxButton.YesNo, MessageBoxImage.Warning);
        if (choice != MessageBoxResult.Yes) return;

        try
        {
            var result = await _defense.ScanAndRemediateWithDefenderAsync(target);
            var detail = $"Exit code: {result.ExitCode}{Environment.NewLine}{result.Verdict}{Environment.NewLine}{result.Output}";
            _fileDetails.Text += Environment.NewLine + Environment.NewLine + "KẾT QUẢ XỬ LÝ MICROSOFT DEFENDER:" + Environment.NewLine + detail;
            MessageBox.Show(Window.GetWindow(this), detail, "Kết quả Microsoft Defender", MessageBoxButton.OK,
                result.ExitCode == 0 ? MessageBoxImage.Information : MessageBoxImage.Warning);
            await RefreshOverviewAsync();
        }
        catch (Exception ex)
        {
            MessageBox.Show(Window.GetWindow(this), ex.Message, "Không thể yêu cầu Defender xử lý", MessageBoxButton.OK, MessageBoxImage.Error);
        }
    }

    private async Task QuarantineFileAsync()
    {
        if (_lastFileAssessment is null)
        {
            MessageBox.Show(Window.GetWindow(this), "Hãy chạy phân tích AI trước.", "Kho cách ly", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }

        var choice = MessageBox.Show(Window.GetWindow(this),
            "AI Risk Engine không kết luận tệp này chắc chắn là mã độc. Nếu tiếp tục, KHÁNG SINH VIRUS sẽ chuyển tệp khỏi vị trí gốc vào kho cách ly có xác minh SHA-256. Có thể khôi phục từ trang Cách ly hiện có.\n\n" +
            _lastFileAssessment.FilePath,
            "Xác nhận cách ly thủ công", MessageBoxButton.YesNo, MessageBoxImage.Warning);
        if (choice != MessageBoxResult.Yes) return;

        try
        {
            var entry = await _defense.QuarantineAfterUserConfirmationAsync(_lastFileAssessment.FilePath);
            MessageBox.Show(Window.GetWindow(this),
                $"Đã cách ly và xác minh SHA-256.\nMã mục: {entry.Id}\nHash: {entry.Sha256}",
                "Đã cách ly", MessageBoxButton.OK, MessageBoxImage.Information);
            _fileSummary.Text = "Tệp đã được đưa vào kho cách ly theo xác nhận của người dùng.";
        }
        catch (Exception ex)
        {
            MessageBox.Show(Window.GetWindow(this), ex.Message, "Cách ly thất bại", MessageBoxButton.OK, MessageBoxImage.Error);
        }
    }

    private void LoadAiSettingsIntoUi()
    {
        var settings = _assistant.GetConnectionSummary();
        _apiEndpoint.Text = settings.Endpoint;
        _apiModel.Text = settings.Model;
        _assistantAnswer.Text = settings.HasApiKey
            ? "Đã lưu API key. Bật tùy chọn gửi trực tuyến khi bạn muốn dùng mô hình cloud."
            : "Chưa cấu hình API key. Trợ lý cục bộ vẫn có thể giải thích những câu hỏi bảo mật cơ bản.";
    }

    private void SaveAiSettings()
    {
        try
        {
            _assistant.SaveProviderSettings(_apiEndpoint.Text, _apiModel.Text, _apiKey.Password);
            _apiKey.Clear();
            _assistantAnswer.Text = "Đã lưu endpoint/model và mã hóa API key bằng Windows DPAPI cho tài khoản Windows hiện tại.";
        }
        catch (Exception ex)
        {
            MessageBox.Show(Window.GetWindow(this), ex.Message, "Không thể lưu cấu hình AI", MessageBoxButton.OK, MessageBoxImage.Warning);
        }
    }

    private void ClearAiSettings()
    {
        var choice = MessageBox.Show(Window.GetWindow(this),
            "Xóa endpoint, model và API key đã lưu trên tài khoản Windows này?",
            "Xóa cấu hình AI", MessageBoxButton.YesNo, MessageBoxImage.Question);
        if (choice != MessageBoxResult.Yes) return;
        _assistant.ClearProviderSettings();
        _apiKey.Clear();
        _useCloud.IsChecked = false;
        _assistantAnswer.Text = "Đã xóa cấu hình nhà cung cấp AI. Trợ lý cục bộ vẫn khả dụng.";
    }

    private async Task AskAssistantAsync()
    {
        var context = BuildAssistantContext();
        _assistantAnswer.Text = "Đang suy luận…";
        try
        {
            var reply = await _assistant.AskAsync(
                _question.Text, context, _useCloud.IsChecked == true);
            _assistantAnswer.Text = $"[{reply.ModeLabel}]\n\n{reply.Answer}";
        }
        catch (Exception ex)
        {
            _assistantAnswer.Text = "Không thể gọi mô hình AI trực tuyến: " + ex.Message +
                "\n\nBạn vẫn có thể bỏ chọn gửi trực tuyến để dùng trợ lý cục bộ.";
        }
    }

    private string BuildAssistantContext()
    {
        var parts = new List<string>();
        if (_lastSnapshot is not null)
        {
            parts.Add($"Điểm bảo mật: {_lastSnapshot.SecurityScore}/100 ({_lastSnapshot.Status}).");
            parts.Add($"Defender: {_lastSnapshot.DefenderAvailable}; Real-time: {_lastSnapshot.RealTimeProtectionEnabled}; Firewall: {_lastSnapshot.FirewallEnabled}.");
            parts.Add($"Số phát hiện Defender đang hoạt động: {_lastSnapshot.ActiveDefenderThreats}.");
            parts.AddRange(_lastSnapshot.Findings.Take(8));
            parts.AddRange(_lastSnapshot.ProcessAlerts.Take(5).Select(x =>
                $"Tiến trình {x.ProcessName}, PID {x.ProcessId}, điểm heuristic {x.RiskScore}: {x.Explanation}"));
        }
        if (_lastFileAssessment is not null)
        {
            parts.Add($"Tệp đang xem: {_lastFileAssessment.FileName}; hash SHA-256 bắt đầu {_lastFileAssessment.Sha256[..12]}; điểm heuristic {_lastFileAssessment.RiskScore}/100.");
            parts.AddRange(_lastFileAssessment.Evidence.Take(8).Select(x => x.Title + ": " + x.Explanation));
        }
        return string.Join(Environment.NewLine, parts);
    }

    private static ScrollViewer NewScroll() => new()
    {
        VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
        HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled,
        CanContentScroll = false,
        PanningMode = PanningMode.VerticalOnly,
        Background = Brush("#F3F7FB")
    };

    private static TextBlock Label(string text) => new()
    {
        Text = text,
        FontSize = 10,
        FontWeight = FontWeights.Bold,
        Foreground = Brush("#64748B")
    };

    private static TextBox NewTextBox(string text) => new()
    {
        Text = text,
        Background = Brush("#FFFFFF"),
        Foreground = Brush("#1E293B"),
        BorderBrush = Brush("#CBD5E1"),
        Padding = new Thickness(8),
        FontSize = 11
    };

    private static Border Card(UIElement child) => new()
    {
        Background = Brush("#FCFDFE"),
        BorderBrush = Brush("#E7EDF1"),
        BorderThickness = new Thickness(1),
        CornerRadius = new CornerRadius(12),
        Padding = new Thickness(14),
        Margin = new Thickness(0, 0, 0, 9),
        Child = child,
        Effect = new System.Windows.Media.Effects.DropShadowEffect
        {
            BlurRadius = 16,
            ShadowDepth = 2,
            Direction = 270,
            Color = (Color)ColorConverter.ConvertFromString("#7A8B98")!,
            Opacity = 0.06
        }
    };

    private static Button MakeButton(string text, RoutedEventHandler handler, bool primary = false)
    {
        var button = new Button
        {
            Content = text,
            Padding = new Thickness(12, 7, 12, 7),
            Margin = new Thickness(0, 0, 8, 8),
            MinHeight = 34,
            Background = Brush(primary ? "#0D6975" : "#FFFFFF"),
            Foreground = primary ? Brushes.White : Brush("#334155"),
            BorderBrush = Brush(primary ? "#0D6975" : "#DCE3EC"),
            BorderThickness = primary ? new Thickness(0) : new Thickness(1),
            FontWeight = FontWeights.SemiBold,
            FontSize = 10,
            Cursor = System.Windows.Input.Cursors.Hand
        };
        button.Click += handler;
        return button;
    }

    private static SolidColorBrush Brush(string color) =>
        new((Color)ColorConverter.ConvertFromString(color)!);
}


/// <summary>Compatibility host for callers that still require a standalone AI window.</summary>
public sealed class AiDefenseWindow : Window
{
    public AiDefenseWindow()
    {
        Title = "KHÁNG SINH VIRUS 4.3.0 · Phòng thủ AI";
        Width = 1160;
        Height = 760;
        MinWidth = 900;
        MinHeight = 600;
        ResizeMode = ResizeMode.CanMinimize;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;
        Background = new SolidColorBrush(Color.FromRgb(243, 247, 251));
        Content = new AiDefenseView();
    }
}
