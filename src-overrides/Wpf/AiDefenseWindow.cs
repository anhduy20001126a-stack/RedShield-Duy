using Microsoft.Win32;
using RedShield.Desktop.Services;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Data;
using System.Windows.Media;
using System.Windows.Threading;

namespace RedShield.Desktop;

/// <summary>
/// Independent AI Defense workspace. Monitoring is active while this workspace is open.
/// All file remediation remains user-confirmed.
/// </summary>
public sealed class AiDefenseWindow : Window
{
    private readonly AiDefenseService _defense = new();
    private readonly AiAssistantService _assistant = new();
    private readonly DispatcherTimer _monitorTimer = new() { Interval = TimeSpan.FromSeconds(20) };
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

    private AiSecuritySnapshot? _lastSnapshot;
    private AiFileAssessment? _lastFileAssessment;
    private bool _monitoring;

    public AiDefenseWindow()
    {
        Title = "RED SHIELD 3.2 · AI Defense Center";
        Width = 1120;
        Height = 760;
        MinWidth = 780;
        MinHeight = 540;
        ResizeMode = ResizeMode.CanResize;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;
        Background = Brush("#F4F6FA");
        Foreground = Brush("#1E293B");
        FontFamily = new FontFamily("Segoe UI");
        Content = BuildLayout();

        Loaded += WindowLoaded;
        Closed += (_, _) => _monitorTimer.Stop();
        _monitorTimer.Tick += MonitorTick;
    }

    private UIElement BuildLayout()
    {
        var root = new Grid { Margin = new Thickness(24), UseLayoutRounding = true, SnapsToDevicePixels = true };
        root.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        root.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });

        var header = new Grid { Margin = new Thickness(0, 0, 0, 18) };
        header.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        header.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        var brand = new StackPanel();
        brand.Children.Add(new TextBlock
        {
            Text = "RED SHIELD  /  AI DEFENSE CENTER",
            FontSize = 11,
            FontWeight = FontWeights.Bold,
            Foreground = Brush("#C91E3A")
        });
        brand.Children.Add(new TextBlock
        {
            Text = "Phòng thủ thông minh",
            FontSize = 29,
            FontWeight = FontWeights.Bold,
            Margin = new Thickness(0, 4, 0, 2)
        });
        brand.Children.Add(new TextBlock
        {
            Text = "Phân tích tại máy · Microsoft Defender · Trợ lý AI tùy chọn",
            FontSize = 12,
            Foreground = Brush("#64748B")
        });
        header.Children.Add(brand);

        var privacy = new Border
        {
            Background = Brush("#EEF8F3"),
            BorderBrush = Brush("#BFE6D8"),
            BorderThickness = new Thickness(1),
            CornerRadius = new CornerRadius(10),
            Padding = new Thickness(13, 9, 13, 9),
            VerticalAlignment = VerticalAlignment.Center,
            Child = new TextBlock
            {
                Text = "●  LOCAL-FIRST ANALYSIS",
                Foreground = Brush("#16865B"),
                FontSize = 10,
                FontWeight = FontWeights.Bold
            }
        };
        Grid.SetColumn(privacy, 1);
        header.Children.Add(privacy);
        root.Children.Add(header);

        var tabs = new TabControl
        {
            Background = Brush("#F4F6FA"),
            BorderBrush = Brush("#E2E8F0"),
            BorderThickness = new Thickness(0),
            Foreground = Brush("#1E293B"),
            Padding = new Thickness(0),
            Margin = new Thickness(0, 0, 0, 4),
            FontSize = 11,
            SelectedIndex = 0,
            ItemContainerStyle = BuildTabItemStyle()
        };
        tabs.Items.Add(new TabItem { Header = "01  ·  Tổng quan", Content = BuildOverviewTab() });
        tabs.Items.Add(new TabItem { Header = "02  ·  Phân tích tệp", Content = BuildFileTab() });
        tabs.Items.Add(new TabItem { Header = "03  ·  AI Assistant", Content = BuildAssistantTab() });
        Grid.SetRow(tabs, 1);
        root.Children.Add(tabs);
        return root;
    }

    private static Style BuildTabItemStyle()
    {
        var style = new Style(typeof(TabItem));
        style.Setters.Add(new Setter(Control.BackgroundProperty, Brush("#F8FAFC")));
        style.Setters.Add(new Setter(Control.ForegroundProperty, Brush("#475569")));
        style.Setters.Add(new Setter(Control.BorderBrushProperty, Brush("#E2E8F0")));
        style.Setters.Add(new Setter(Control.BorderThicknessProperty, new Thickness(1)));
        style.Setters.Add(new Setter(Control.PaddingProperty, new Thickness(16, 10, 16, 10)));
        style.Setters.Add(new Setter(Control.MarginProperty, new Thickness(0, 0, 7, 8)));
        style.Setters.Add(new Setter(Control.FontWeightProperty, FontWeights.SemiBold));
        style.Setters.Add(new Setter(Control.FontSizeProperty, 10d));

        // Use an explicit header template so Windows theme/high-contrast defaults
        // cannot turn the selected tab into an empty white rectangle.
        var template = new ControlTemplate(typeof(TabItem));
        var chrome = new FrameworkElementFactory(typeof(Border));
        chrome.SetValue(Border.CornerRadiusProperty, new CornerRadius(9));
        chrome.SetValue(Border.BorderThicknessProperty, new Thickness(1));
        chrome.SetBinding(Border.BackgroundProperty, new Binding(nameof(Control.Background))
        {
            RelativeSource = new RelativeSource(RelativeSourceMode.TemplatedParent)
        });
        chrome.SetBinding(Border.BorderBrushProperty, new Binding(nameof(Control.BorderBrush))
        {
            RelativeSource = new RelativeSource(RelativeSourceMode.TemplatedParent)
        });
        var presenter = new FrameworkElementFactory(typeof(ContentPresenter));
        presenter.SetValue(ContentPresenter.ContentSourceProperty, "Header");
        presenter.SetValue(ContentPresenter.HorizontalAlignmentProperty, HorizontalAlignment.Center);
        presenter.SetValue(ContentPresenter.VerticalAlignmentProperty, VerticalAlignment.Center);
        chrome.AppendChild(presenter);
        template.VisualTree = chrome;
        style.Setters.Add(new Setter(Control.TemplateProperty, template));

        var hover = new Trigger { Property = UIElement.IsMouseOverProperty, Value = true };
        hover.Setters.Add(new Setter(Control.BackgroundProperty, Brush("#FFF5F6")));
        hover.Setters.Add(new Setter(Control.BorderBrushProperty, Brush("#F0C6CE")));
        style.Triggers.Add(hover);

        var selected = new Trigger { Property = TabItem.IsSelectedProperty, Value = true };
        selected.Setters.Add(new Setter(Control.BackgroundProperty, Brush("#C91E3A")));
        selected.Setters.Add(new Setter(Control.ForegroundProperty, Brushes.White));
        selected.Setters.Add(new Setter(Control.BorderBrushProperty, Brush("#C91E3A")));
        style.Triggers.Add(selected);
        return style;
    }

    private UIElement BuildOverviewTab()    private UIElement BuildOverviewTab()
    {
        var scroll = NewScroll();
        var stack = new StackPanel { Margin = new Thickness(4, 12, 4, 12) };
        scroll.Content = stack;

        var actions = new WrapPanel { Margin = new Thickness(0, 0, 0, 12) };
        actions.Children.Add(MakeButton("↻  Phân tích hệ thống", async (_, _) => await RefreshOverviewAsync(), true));
        actions.Children.Add(MakeButton("Ⅱ / ▶  Bật hoặc tắt giám sát", (_, _) => ToggleMonitor()));
        stack.Children.Add(actions);

        var grid = new Grid { Margin = new Thickness(0, 0, 0, 12) };
        grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(0.85, GridUnitType.Star) });
        grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1.4, GridUnitType.Star) });

        var scorePanel = new StackPanel { Margin = new Thickness(0, 0, 8, 0) };
        scorePanel.Children.Add(Label("AI SECURITY SCORE"));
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
            FontSize = 11,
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
            FontSize = 12,
            Foreground = Brush("#475569"),
            Margin = new Thickness(0, 8, 0, 4)
        };
        summaryPanel.Children.Add(_systemSummary);
        _monitorStatus = new TextBlock
        {
            Text = "Giám sát sự kiện: chưa khởi động",
            Foreground = Brush("#16865B"),
            FontSize = 11,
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
            Text = "Phạm vi giám sát: các tiến trình chạy từ thư mục tạm/AppData/Downloads/Startup mới xuất hiện trong khi cửa sổ AI Defense đang mở. Đây là giám sát heuristic, không phải driver bảo vệ kernel hoặc antivirus thời gian thực.",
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
        var stack = new StackPanel { Margin = new Thickness(4, 12, 4, 12) };
        scroll.Content = stack;

        stack.Children.Add(Label("CHỌN TỆP HOẶC THƯ MỤC CẦN KIỂM TRA"));
        stack.Children.Add(new TextBlock
        {
            Text = "Phân tích tĩnh AI hỗ trợ nhiều loại tệp phổ thông. Muốn kiểm tra sâu toàn bộ nội dung hoặc quét cả thư mục, hãy chuyển mục đã chọn cho Microsoft Defender.",
            FontSize = 11,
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
            Padding = new Thickness(10),
            FontSize = 12,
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
            FontSize = 11,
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
            Foreground = Brush("#946200"),
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(2, 12, 2, 4)
        });

        return scroll;
    }

    private UIElement BuildAssistantTab()
    {
        var scroll = NewScroll();
        var stack = new StackPanel { Margin = new Thickness(4, 12, 4, 12) };
        scroll.Content = stack;

        stack.Children.Add(Label("KẾT NỐI MÔ HÌNH NGÔN NGỮ TÙY CHỌN"));
        stack.Children.Add(new TextBlock
        {
            Text = "Có thể dùng trợ lý cục bộ không cần Internet, hoặc cấu hình API tương thích OpenAI để có hội thoại tự nhiên hơn. API key do người dùng tự cung cấp và được mã hóa bằng Windows DPAPI.",
            TextWrapping = TextWrapping.Wrap,
            FontSize = 11,
            Foreground = Brush("#64748B"),
            Margin = new Thickness(0, 7, 0, 10)
        });

        var endpointGrid = new Grid();
        endpointGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1.5, GridUnitType.Star) });
        endpointGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        var endpointPanel = new StackPanel { Margin = new Thickness(0, 0, 8, 0) };
        endpointPanel.Children.Add(Label("ENDPOINT HTTPS"));
        _apiEndpoint = NewTextBox("https://api.openai.com/v1/chat/completions");
        endpointPanel.Children.Add(_apiEndpoint);
        endpointGrid.Children.Add(endpointPanel);
        var modelPanel = new StackPanel();
        modelPanel.Children.Add(Label("MODEL"));
        _apiModel = NewTextBox("gpt-4o-mini");
        modelPanel.Children.Add(_apiModel);
        Grid.SetColumn(modelPanel, 1);
        endpointGrid.Children.Add(modelPanel);
        stack.Children.Add(endpointGrid);

        var keyPanel = new StackPanel { Margin = new Thickness(0, 10, 0, 0) };
        keyPanel.Children.Add(Label("API KEY"));
        _apiKey = new PasswordBox
        {
            Background = Brush("#FFFFFF"),
            Foreground = Brush("#1E293B"),
            BorderBrush = Brush("#CBD5E1"),
            Padding = new Thickness(10),
            FontSize = 12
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
            FontSize = 11,
            IsChecked = false,
            VerticalAlignment = VerticalAlignment.Center,
            Margin = new Thickness(10, 4, 0, 4)
        };
        saveRow.Children.Add(_useCloud);
        stack.Children.Add(saveRow);

        stack.Children.Add(new Border
        {
            Background = Brush("#FFF7E8"),
            BorderBrush = Brush("#E8D3A7"),
            BorderThickness = new Thickness(1),
            CornerRadius = new CornerRadius(8),
            Padding = new Thickness(11),
            Child = new TextBlock
            {
                Text = "Quyền riêng tư: RED SHIELD chỉ gửi câu hỏi, điểm/risk và các chỉ báo đã rút gọn; không gửi nội dung tệp, file bytes hay toàn bộ đường dẫn. Nhà cung cấp AI có thể tính phí API theo tài khoản của bạn. Không nhập thông tin cá nhân hoặc bí mật vào câu hỏi.",
                FontSize = 10,
                Foreground = Brush("#946200"),
                TextWrapping = TextWrapping.Wrap
            }
        });

        stack.Children.Add(Label("HỎI RED SHIELD AI"));
        _question = new TextBox
        {
            Background = Brush("#FFFFFF"),
            Foreground = Brush("#1E293B"),
            BorderBrush = Brush("#CBD5E1"),
            Padding = new Thickness(11),
            FontSize = 12,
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
            FontSize = 12,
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
        try
        {
            foreach (var alert in await Task.Run(_defense.ReadRiskyProcessAlerts))
                _knownProcessIds.Add(alert.ProcessId);
        }
        catch { }

        _monitoring = true;
        _monitorTimer.Start();
        _monitorStatus.Text = "Giám sát hành vi heuristic đang hoạt động khi cửa sổ này mở.";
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
                : _lastSnapshot.SecurityScore >= 60 ? Brush("#B9852A") : Brush("#C91E3A");
            _statusText.Text = _lastSnapshot.Status;
            _statusText.Foreground = _lastSnapshot.SecurityScore >= 80
                ? Brush("#16865B")
                : _lastSnapshot.SecurityScore >= 60 ? Brush("#946200") : Brush("#C91E3A");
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
        if (!_monitoring) return;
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
    }

    private void ToggleMonitor()
    {
        _monitoring = !_monitoring;
        if (_monitoring)
        {
            _monitorTimer.Start();
            _monitorStatus.Text = "Giám sát hành vi heuristic đang hoạt động khi cửa sổ này mở.";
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
            Title = "Chọn tệp để phân tích bằng RED SHIELD AI",
            CheckFileExists = true,
            Multiselect = false,
            Filter = "Tệp thực thi và script|*.exe;*.dll;*.scr;*.com;*.cpl;*.msi;*.ps1;*.psm1;*.bat;*.cmd;*.vbs;*.vbe;*.js;*.jse;*.hta;*.wsf|Tài liệu Office và PDF|*.doc;*.docx;*.docm;*.xls;*.xlsx;*.xlsm;*.ppt;*.pptx;*.pptm;*.pdf;*.rtf;*.odt;*.ods;*.odp|Tệp nén|*.zip;*.7z;*.rar;*.tar;*.gz;*.cab;*.iso|Ảnh và media|*.jpg;*.jpeg;*.png;*.gif;*.bmp;*.webp;*.mp3;*.mp4;*.mkv;*.wav|Tất cả tệp|*.*"
        };
        if (dialog.ShowDialog(this) == true)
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
        if (dialog.ShowDialog(this) == true)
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
            MessageBox.Show(this, Directory.Exists(path)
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
                ? Brush("#C91E3A")
                : _lastFileAssessment.RiskScore >= 45 ? Brush("#946200") : Brush("#16865B");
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
            MessageBox.Show(this, "Hãy chọn một tệp hoặc thư mục hợp lệ trước.", "Microsoft Defender", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }

        var choice = MessageBox.Show(this,
            "Microsoft Defender sẽ quét toàn bộ mục đã chọn ở chế độ -DisableRemediation. Defender sẽ kiểm tra nội dung theo engine bảo vệ của Windows nhưng RED SHIELD không yêu cầu tự xử lý trong bước audit này. Tiếp tục?",
            "Xác nhận quét sâu an toàn", MessageBoxButton.YesNo, MessageBoxImage.Question);
        if (choice != MessageBoxResult.Yes) return;

        _fileDetails.Text = "Đang yêu cầu Microsoft Defender quét sâu toàn bộ mục đã chọn. Thời gian phụ thuộc dung lượng và loại tệp...";
        try
        {
            var result = await _defense.ScanWithDefenderWithoutRemediationAsync(target);
            var detail = $"Exit code: {result.ExitCode}{Environment.NewLine}{result.Verdict}{Environment.NewLine}{result.Output}";
            _fileDetails.Text += Environment.NewLine + Environment.NewLine + "KẾT QUẢ MICROSOFT DEFENDER:" + Environment.NewLine + detail;
            MessageBox.Show(this, detail, "Kết quả quét Defender", MessageBoxButton.OK,
                result.ExitCode == 0 ? MessageBoxImage.Information : MessageBoxImage.Warning);
        }
        catch (Exception ex)
        {
            MessageBox.Show(this, ex.Message, "Không thể quét bằng Defender", MessageBoxButton.OK, MessageBoxImage.Error);
        }
    }

    private async Task RunDefenderRemediationAsync()
    {
        var target = _filePath.Text.Trim();
        if (string.IsNullOrWhiteSpace(target) || (!File.Exists(target) && !Directory.Exists(target)))
        {
            MessageBox.Show(this, "Hãy chọn một tệp hoặc thư mục hợp lệ trước.", "Microsoft Defender", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }

        var choice = MessageBox.Show(this,
            "Yêu cầu Microsoft Defender quét mục đã chọn ở chế độ xử lý bình thường. Nếu Defender xác nhận mối đe dọa, chính sách Defender có thể cách ly hoặc xử lý tệp. RED SHIELD không tự xóa tệp. Tiếp tục?",
            "Xác nhận quét và xử lý", MessageBoxButton.YesNo, MessageBoxImage.Warning);
        if (choice != MessageBoxResult.Yes) return;

        try
        {
            var result = await _defense.ScanAndRemediateWithDefenderAsync(target);
            var detail = $"Exit code: {result.ExitCode}{Environment.NewLine}{result.Verdict}{Environment.NewLine}{result.Output}";
            _fileDetails.Text += Environment.NewLine + Environment.NewLine + "KẾT QUẢ XỬ LÝ MICROSOFT DEFENDER:" + Environment.NewLine + detail;
            MessageBox.Show(this, detail, "Kết quả Microsoft Defender", MessageBoxButton.OK,
                result.ExitCode == 0 ? MessageBoxImage.Information : MessageBoxImage.Warning);
            await RefreshOverviewAsync();
        }
        catch (Exception ex)
        {
            MessageBox.Show(this, ex.Message, "Không thể yêu cầu Defender xử lý", MessageBoxButton.OK, MessageBoxImage.Error);
        }
    }

    private async Task QuarantineFileAsync()
    {
        if (_lastFileAssessment is null)
        {
            MessageBox.Show(this, "Hãy chạy phân tích AI trước.", "Kho cách ly", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }

        var choice = MessageBox.Show(this,
            "AI Risk Engine không kết luận tệp này chắc chắn là mã độc. Nếu tiếp tục, RED SHIELD sẽ chuyển tệp khỏi vị trí gốc vào kho cách ly có xác minh SHA-256. Có thể khôi phục từ trang Cách ly hiện có.\n\n" +
            _lastFileAssessment.FilePath,
            "Xác nhận cách ly thủ công", MessageBoxButton.YesNo, MessageBoxImage.Warning);
        if (choice != MessageBoxResult.Yes) return;

        try
        {
            var entry = await _defense.QuarantineAfterUserConfirmationAsync(_lastFileAssessment.FilePath);
            MessageBox.Show(this,
                $"Đã cách ly và xác minh SHA-256.\nMã mục: {entry.Id}\nHash: {entry.Sha256}",
                "Đã cách ly", MessageBoxButton.OK, MessageBoxImage.Information);
            _fileSummary.Text = "Tệp đã được đưa vào kho cách ly theo xác nhận của người dùng.";
        }
        catch (Exception ex)
        {
            MessageBox.Show(this, ex.Message, "Cách ly thất bại", MessageBoxButton.OK, MessageBoxImage.Error);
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
            MessageBox.Show(this, ex.Message, "Không thể lưu cấu hình AI", MessageBoxButton.OK, MessageBoxImage.Warning);
        }
    }

    private void ClearAiSettings()
    {
        var choice = MessageBox.Show(this,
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
        Background = Brush("#F4F6FA")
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
        Padding = new Thickness(10),
        FontSize = 12
    };

    private static Border Card(UIElement child) => new()
    {
        Background = Brush("#FFFFFF"),
        BorderBrush = Brush("#E2E8F0"),
        BorderThickness = new Thickness(1),
        CornerRadius = new CornerRadius(12),
        Padding = new Thickness(16),
        Margin = new Thickness(0, 0, 0, 10),
        Child = child
    };

    private static Button MakeButton(string text, RoutedEventHandler handler, bool primary = false)
    {
        var button = new Button
        {
            Content = text,
            Padding = new Thickness(15, 10, 15, 10),
            Margin = new Thickness(0, 0, 8, 8),
            MinHeight = 38,
            Background = Brush(primary ? "#C91E3A" : "#FFFFFF"),
            Foreground = primary ? Brushes.White : Brush("#334155"),
            BorderBrush = Brush(primary ? "#C91E3A" : "#DCE3EC"),
            BorderThickness = primary ? new Thickness(0) : new Thickness(1),
            FontWeight = FontWeights.SemiBold,
            FontSize = 11,
            Cursor = System.Windows.Input.Cursors.Hand
        };
        button.Click += handler;
        return button;
    }

    private static SolidColorBrush Brush    private static SolidColorBrush Brush(string color) =>
        new((Color)ColorConverter.ConvertFromString(color)!);
}
