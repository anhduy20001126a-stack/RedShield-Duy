$ErrorActionPreference = 'Stop'

function Replace-Once([string]$Text, [string]$Old, [string]$New, [string]$Label) {
    if (-not $Text.Contains($Old)) { throw "Không tìm thấy điểm chèn giao diện: $Label" }
    return $Text.Replace($Old, $New)
}

$mainPath = '.\Wpf\MainWindow.xaml'
$appPath = '.\Wpf\App.xaml'
$codePath = '.\Wpf\MainWindow.xaml.cs'
$main = Get-Content -Raw $mainPath
$app = Get-Content -Raw $appPath
$code = Get-Content -Raw $codePath

# ----- BKAV-inspired layout: gray title bar, white work area, dark bottom navigation -----
$main = $main.Replace('Title="RED SHIELD 3.4.0 · Trung tâm bảo vệ"', 'Title="RED SHIELD 3.5.0 · Trung tâm bảo vệ"')
$main = $main.Replace('Text="RED SHIELD 3.4.0"', 'Text="RED SHIELD 3.5.0"')
$main = $main.Replace('Background="#F5F6FA"', 'Background="#F1F3F4"')

$rootRowsPattern = '(?s)(<Grid\s+UseLayoutRounding="True"\s+SnapsToDevicePixels="True">\s*<Grid.RowDefinitions>)\s*<RowDefinition Height="60"/>\s*<RowDefinition Height="\*"/>'
if (-not [regex]::IsMatch($main, $rootRowsPattern)) {
    throw 'Không tìm thấy Grid gốc 2 hàng sau bước compact UI; dừng để tránh chèn sai.'
}
$main = [regex]::Replace($main, $rootRowsPattern, '$1<RowDefinition Height="64"/><RowDefinition Height="*"/><RowDefinition Height="56"/>', 1)

# Main navigation moves to the bottom like the reference interaction model.
$main = Replace-Once $main '<ColumnDefinition Width="204"/>' '<ColumnDefinition Width="0"/>' 'thu gọn sidebar trái'
$main = Replace-Once $main '<Border Grid.Column="0" Background="White"' '<Border Grid.Column="0" Visibility="Collapsed" Background="White"' 'ẩn sidebar trái'

$main = Replace-Once $main '<Border Grid.Row="0" Background="White"' '<Border Grid.Row="0" Background="#778187"' 'thanh tiêu đề xám'
$main = $main.Replace('Background="#FFF0F2"', 'Background="#FFF3E9"')
$main = $main.Replace('Foreground="#C91E3A"', 'Foreground="#F0781E"')
$main = $main.Replace('Foreground="#9097A5"', 'Foreground="#E6EAEC"')
$main = $main.Replace('Background="#FFF4E5"', 'Background="#F0781E"')
$main = $main.Replace('Foreground="#93621A"', 'Foreground="#FFFFFF"')
$main = [regex]::Replace($main, '(<TextBlock Text="RED SHIELD 3\.5\.0"[^>]*?)(\s*/>)', '$1 Foreground="#FFFFFF"$2', 1)
$main = [regex]::Replace($main, '(<TextBlock Text="Tác giả: Nguyễn Anh Duy"[^>]*Foreground=")[^"]+(")', '$1#FFFFFF$2', 1)
$main = $main.Replace('Text="BẢO MẬT WINDOWS"', 'Text="BẢO VỆ WINDOWS"')

# Replace the small quick-scan control with a prominent orange scan button.
$quickScan = '<Button Style="{StaticResource PrimaryButton}" Click="QuickScan_Click">Quét nhanh</Button>'
$scanCircle = '<Button Style="{StaticResource ScanCircleButton}" Click="QuickScan_Click">QUÉT</Button>'
if (-not $main.Contains('Style="{StaticResource ScanCircleButton}"')) {
    $main = Replace-Once $main $quickScan $scanCircle 'nút quét tròn lớn'
}

# Give the Office/Macro area a real Defender malware scan in addition to structural inspection.
$officeAnalyze = '<Button Style="{StaticResource PrimaryButton}" Click="OfficeAnalyze_Click"'
$officeDefender = '<Button Style="{StaticResource PrimaryButton}" Click="OfficeDefenderScan_Click" Margin="0,0,0,8">Quét virus Macro bằng Defender</Button>' + [Environment]::NewLine + '         <TextBlock Text="Defender quét toàn bộ tài liệu hoặc thư mục đã chọn; không chỉ riêng mã VBA. Việc xử lý theo chính sách Microsoft Defender của Windows." FontSize="10" Foreground="#687589" TextWrapping="Wrap" Margin="0,0,0,8"/>' + [Environment]::NewLine + '         ' + $officeAnalyze
if (-not $main.Contains('Click="OfficeDefenderScan_Click"')) {
    $main = Replace-Once $main $officeAnalyze $officeDefender 'nút quét virus tài liệu Office'
}

$bottomNavigation = @'
  <Border Grid.Row="2" Background="#555F64" BorderBrush="#465055" BorderThickness="0,1,0,0">
   <UniformGrid x:Name="BottomNavigation" Columns="7" Margin="8,4">
    <Button Style="{StaticResource BottomNavButton}" Tag="Dashboard" Click="BottomNav_Click"><StackPanel><TextBlock Text="⌂" FontSize="19" HorizontalAlignment="Center"/><TextBlock Text="Tổng quan" FontSize="10" HorizontalAlignment="Center"/></StackPanel></Button>
    <Button Style="{StaticResource BottomNavButton}" Tag="Scan" Click="BottomNav_Click"><StackPanel><TextBlock Text="◉" FontSize="19" HorizontalAlignment="Center"/><TextBlock Text="Quét virus" FontSize="10" HorizontalAlignment="Center"/></StackPanel></Button>
    <Button Style="{StaticResource BottomNavButton}" Tag="Office" Click="BottomNav_Click"><StackPanel><TextBlock Text="▤" FontSize="19" HorizontalAlignment="Center"/><TextBlock Text="Office &amp; Macro" FontSize="10" HorizontalAlignment="Center"/></StackPanel></Button>
    <Button Style="{StaticResource BottomNavButton}" Tag="Security" Click="BottomNav_Click"><StackPanel><TextBlock Text="⛨" FontSize="19" HorizontalAlignment="Center"/><TextBlock Text="Bảo vệ" FontSize="10" HorizontalAlignment="Center"/></StackPanel></Button>
    <Button Style="{StaticResource BottomNavButton}" Tag="Quarantine" Click="BottomNav_Click"><StackPanel><TextBlock Text="▣" FontSize="19" HorizontalAlignment="Center"/><TextBlock Text="Cách ly" FontSize="10" HorizontalAlignment="Center"/></StackPanel></Button>
    <Button Style="{StaticResource BottomNavButton}" Tag="Activity" Click="BottomNav_Click"><StackPanel><TextBlock Text="≋" FontSize="19" HorizontalAlignment="Center"/><TextBlock Text="Nhật ký" FontSize="10" HorizontalAlignment="Center"/></StackPanel></Button>
    <Button Style="{StaticResource BottomNavButton}" Tag="License" Click="BottomNav_Click"><StackPanel><TextBlock Text="©" FontSize="19" HorizontalAlignment="Center"/><TextBlock Text="Bản quyền" FontSize="10" HorizontalAlignment="Center"/></StackPanel></Button>
   </UniformGrid>
  </Border>
'@
if (-not $main.Contains('x:Name="BottomNavigation"')) {
    $rootClose = $main.LastIndexOf('</Grid>')
    if ($rootClose -lt 0) { throw 'Không tìm thấy thẻ đóng Grid gốc.' }
    $main = $main.Insert($rootClose, $bottomNavigation + [Environment]::NewLine + ' ')
}

# ----- Shared visual tokens and controls -----
$app = $app.Replace('<Color x:Key="BrandRed">#C91E3A</Color>', '<Color x:Key="BrandRed">#F0781E</Color>')
$app = $app.Replace('<Color x:Key="BrandRedDark">#A91531</Color>', '<Color x:Key="BrandRedDark">#D96514</Color>')
$app = $app.Replace('<Color x:Key="BrandGold">#B9852A</Color>', '<Color x:Key="BrandGold">#F0781E</Color>')
$app = $app.Replace('<Color x:Key="Ink">#1E293B</Color>', '<Color x:Key="Ink">#263238</Color>')
$app = $app.Replace('<Color x:Key="Muted">#687589</Color>', '<Color x:Key="Muted">#687579</Color>')
$app = $app.Replace('<Color x:Key="Line">#E4E8EF</Color>', '<Color x:Key="Line">#DDE1E3</Color>')
$app = $app.Replace('CornerRadius="10" Padding="{TemplateBinding Padding}"', 'CornerRadius="5" Padding="{TemplateBinding Padding}"')
$app = $app.Replace('<Setter Property="CornerRadius" Value="10"/>', '<Setter Property="CornerRadius" Value="5"/>')
$app = $app.Replace('<Setter Property="CornerRadius" Value="11"/>', '<Setter Property="CornerRadius" Value="5"/>')

$additionalStyles = @'
  <Style TargetType="Button" x:Key="BottomNavButton">
   <Setter Property="Background" Value="#555F64"/>
   <Setter Property="Foreground" Value="White"/>
   <Setter Property="BorderBrush" Value="#555F64"/>
   <Setter Property="BorderThickness" Value="1"/>
   <Setter Property="Padding" Value="10,2"/>
   <Setter Property="Margin" Value="3,0"/>
   <Setter Property="Cursor" Value="Hand"/>
   <Setter Property="FontWeight" Value="SemiBold"/>
   <Setter Property="Template">
    <Setter.Value>
     <ControlTemplate TargetType="Button">
      <Border x:Name="BottomNavBd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="3" Padding="{TemplateBinding Padding}">
       <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
      </Border>
      <ControlTemplate.Triggers>
       <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="BottomNavBd" Property="Background" Value="#68747A"/></Trigger>
       <Trigger Property="IsPressed" Value="True"><Setter TargetName="BottomNavBd" Property="Opacity" Value=".82"/></Trigger>
      </ControlTemplate.Triggers>
     </ControlTemplate>
    </Setter.Value>
   </Setter>
  </Style>
  <Style TargetType="Button" x:Key="ScanCircleButton">
   <Setter Property="Width" Value="96"/>
   <Setter Property="Height" Value="96"/>
   <Setter Property="Foreground" Value="White"/>
   <Setter Property="Background" Value="#F0781E"/>
   <Setter Property="FontSize" Value="18"/>
   <Setter Property="FontWeight" Value="Bold"/>
   <Setter Property="Cursor" Value="Hand"/>
   <Setter Property="Template">
    <Setter.Value>
     <ControlTemplate TargetType="Button">
      <Border x:Name="ScanCircleBd" Width="90" Height="90" CornerRadius="45" Background="{TemplateBinding Background}" BorderBrush="#F9B17B" BorderThickness="4">
       <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
      </Border>
      <ControlTemplate.Triggers>
       <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="ScanCircleBd" Property="Background" Value="#DB6817"/></Trigger>
       <Trigger Property="IsPressed" Value="True"><Setter TargetName="ScanCircleBd" Property="Opacity" Value=".82"/></Trigger>
       <Trigger Property="IsEnabled" Value="False"><Setter TargetName="ScanCircleBd" Property="Opacity" Value=".45"/></Trigger>
      </ControlTemplate.Triggers>
     </ControlTemplate>
    </Setter.Value>
   </Setter>
  </Style>
'@
if (-not $app.Contains('x:Key="BottomNavButton"')) {
    $app = Replace-Once $app '</Application.Resources>' ($additionalStyles + ' </Application.Resources>') 'thêm style thanh điều hướng dưới và nút quét tròn'
}

# ----- Navigation state and Office/Macro Defender workflow -----
if (-not $code.Contains('private void BottomNav_Click(')) {
    $navMarker = '    private void Nav_Click(object sender, RoutedEventArgs e)'
    $navMethods = @'
    private void BottomNav_Click(object sender, RoutedEventArgs e)
    {
        if (sender is Button button && button.Tag is string page)
            ShowPage(page);
    }

    private void RefreshBottomNavigation(string page)
    {
        if (BottomNavigation is null) return;
        foreach (var button in BottomNavigation.Children.OfType<Button>())
        {
            var selected = string.Equals(button.Tag as string, page, StringComparison.Ordinal);
            button.Background = new SolidColorBrush(Color.FromRgb(
                selected ? (byte)240 : (byte)85,
                selected ? (byte)120 : (byte)95,
                selected ? (byte)30 : (byte)100));
            button.BorderBrush = button.Background;
            button.Foreground = Brushes.White;
        }
    }

'@
    $code = Replace-Once $code $navMarker ($navMethods + $navMarker) 'thêm xử lý điều hướng đáy'
}
$quarantineRefresh = '        if (page == "Quarantine") _ = RefreshQuarantineAsync();'
if (-not $code.Contains('RefreshBottomNavigation(page);')) {
    $code = Replace-Once $code $quarantineRefresh ($quarantineRefresh + [Environment]::NewLine + '        RefreshBottomNavigation(page);') 'đồng bộ trang đang chọn ở thanh đáy'
}

if (-not $code.Contains('private async void OfficeDefenderScan_Click(')) {
    $officeMarker = '    private void UpdateOfficeSummary(OfficeEngineResponse response)'
    $officeMethod = @'
    private async void OfficeDefenderScan_Click(object sender, RoutedEventArgs e)
    {
        if (!EnsureLicensed()) return;
        var selected = _officeRoots.Concat(_officeFiles)
            .Where(path => !string.IsNullOrWhiteSpace(path))
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .ToArray();
        if (selected.Length == 0)
        {
            MessageBox.Show(this, "Hãy thêm ít nhất một tài liệu Office hoặc thư mục cần kiểm tra.",
                "Chưa có phạm vi quét", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }

        var existing = selected.Where(path => File.Exists(path) || Directory.Exists(path)).ToArray();
        var missing = selected.Length - existing.Length;
        if (existing.Length == 0)
        {
            MessageBox.Show(this, "Các đường dẫn đã chọn không còn tồn tại. Hãy thêm lại tài liệu hoặc thư mục.",
                "Không tìm thấy tài liệu", MessageBoxButton.OK, MessageBoxImage.Warning);
            return;
        }

        var answer = MessageBox.Show(this,
            $"Microsoft Defender sẽ quét {existing.Length} tệp/thư mục Office đã chọn. Đây là quét toàn bộ nội dung đường dẫn, không chỉ riêng macro VBA. Nếu phát hiện mối đe dọa, Defender xử lý theo chính sách bảo vệ Windows hiện tại. Tiếp tục?",
            "Quét virus Macro bằng Microsoft Defender", MessageBoxButton.YesNo, MessageBoxImage.Warning);
        if (answer != MessageBoxResult.Yes) return;

        OfficeAnalyzeButtonState(false);
        OfficeProgress.IsIndeterminate = true;
        OfficeProgress.Value = 0;
        OfficeStatus.Text = "Đang quét tài liệu Office bằng Defender…";
        OfficeProgressText.Text = "Đang khởi chạy Microsoft Defender";
        AddLog($"Bắt đầu quét Defender cho {existing.Length} mục Office/Macro.");

        try
        {
            var progress = new Progress<ScanUpdate>(update =>
            {
                OfficeStatus.Text = update.Message;
                OfficeProgress.IsIndeterminate = update.IsIndeterminate;
                if (!update.IsIndeterminate && update.Total > 0)
                    OfficeProgress.Value = Math.Clamp(update.Completed * 100.0 / update.Total, 0, 100);
                OfficeProgressText.Text = update.Total > 0
                    ? $"{update.Completed}/{update.Total} mục · {update.Message}"
                    : update.Message;
            });

            var report = await _defender.RunCustomScanAsync(existing, progress, CancellationToken.None);
            OfficeProgress.IsIndeterminate = false;
            OfficeProgress.Value = 100;
            OfficeStatus.Text = "Đã kết thúc lệnh quét Defender";
            OfficeProgressText.Text = $"Thời gian: {report.Duration:mm\\:ss} · {report.Items.Count} mục";
            var details = string.Join(Environment.NewLine + Environment.NewLine,
                report.Items.Select(item => $"{item.Target}{Environment.NewLine}{item.Verdict}{Environment.NewLine}Mã thoát: {item.ExitCode}{Environment.NewLine}{TrimOutput(item.Output)}"));
            OfficeSummaryText.Text = $"Defender đã chạy {report.Items.Count} mục; {report.SuccessLike} lệnh mã 0; {report.NeedsReview} mục cần xem lại. Mã thoát 0 không phải chứng nhận tài liệu sạch. Xem Lịch sử bảo vệ của Windows để xác nhận phát hiện và xử lý." +
                (missing > 0 ? $" Bỏ qua {missing} đường dẫn không còn tồn tại." : "");
            AddLog($"Kết thúc quét Office bằng Defender: {report.SuccessLike} lệnh mã 0, {report.NeedsReview} mục cần xem lại.");
            MessageBox.Show(this,
                $"Đã kết thúc lệnh quét Office/Macro bằng Microsoft Defender.{Environment.NewLine}{Environment.NewLine}Số mục: {report.Items.Count}{Environment.NewLine}Lệnh mã 0: {report.SuccessLike}{Environment.NewLine}Cần xem lại: {report.NeedsReview}{Environment.NewLine}Thời gian: {report.Duration:mm\\:ss}{Environment.NewLine}{Environment.NewLine}{TrimOutput(details)}{Environment.NewLine}{Environment.NewLine}Lưu ý: mã 0 không đồng nghĩa xác nhận sạch. Hãy kiểm tra Lịch sử bảo vệ trong Windows Security.",
                "RED SHIELD — Kết quả quét Office/Macro", MessageBoxButton.OK,
                report.NeedsReview == 0 ? MessageBoxImage.Information : MessageBoxImage.Warning);
        }
        catch (Exception ex)
        {
            OfficeStatus.Text = "Quét Defender thất bại";
            OfficeProgress.IsIndeterminate = false;
            OfficeProgress.Value = 0;
            OfficeProgressText.Text = ex.Message;
            OfficeSummaryText.Text = ex.Message;
            AddLog("Quét Office/Macro bằng Defender thất bại: " + ex.Message);
            MessageBox.Show(this, ex.Message, "Không thể quét Office/Macro", MessageBoxButton.OK, MessageBoxImage.Warning);
        }
        finally
        {
            OfficeAnalyzeButtonState(true);
        }
    }

'@
    $code = Replace-Once $code $officeMarker ($officeMethod + $officeMarker) 'thêm quét virus Office/Macro bằng Defender'
}

# Version title/logs and validation.
$code = $code.Replace('RED SHIELD 2.0 đã khởi động', 'RED SHIELD 3.5.0 đã khởi động')
$code = $code.Replace('Engine quét mã độc: Microsoft Defender; engine Office: RedShield.OfficeEngine.', 'Engine quét mã độc: Microsoft Defender; kiểm tra cấu trúc Office: RedShield.OfficeEngine.')
if (-not $code.Contains('Startup defaults to the scan workspace')) {
    $code = [regex]::Replace($code, '(?m)^        ShowPage\("Dashboard"\);', '        ShowPage("Scan");', 1)
}
Set-Content -Path $appPath -Value $app -Encoding utf8
Set-Content -Path $mainPath -Value $main -Encoding utf8
Set-Content -Path $codePath -Value $code -Encoding utf8

[xml]$null = Get-Content -Raw $appPath
[xml]$null = Get-Content -Raw $mainPath
if (-not $main.Contains('BottomNavigation') -or -not $main.Contains('ScanCircleButton') -or -not $main.Contains('OfficeDefenderScan_Click')) {
    throw 'Kiểm tra BKAV-inspired layout thất bại: thiếu thanh điều hướng, nút quét tròn hoặc quét Macro.'
}
if (-not $code.Contains('private async void OfficeDefenderScan_Click(') -or -not $code.Contains('_defender.RunCustomScanAsync(existing')) {
    throw 'Kiểm tra luồng quét Office/Macro bằng Defender thất bại.'
}
Write-Host 'RED SHIELD 3.5.0 BKAV-inspired UI and Office/Macro Defender workflow applied; XAML parsed.'
