$ErrorActionPreference = 'Stop'

function Replace-Once([string]$Text, [string]$Old, [string]$New, [string]$Label) {
    if (-not $Text.Contains($Old)) { throw "Không tìm thấy điểm cập nhật: $Label" }
    return $Text.Replace($Old, $New)
}

$mainPath = '.\Wpf\MainWindow.xaml'
$appPath = '.\Wpf\App.xaml'
$codePath = '.\Wpf\MainWindow.xaml.cs'
$aiPath = '.\Wpf\AiDefenseWindow.cs'
$pcPath = '.\Wpf\PcCenterWindow.cs'

# Preserve existing functional pages that earlier build scripts already inserted.
$sourceXml = [System.Xml.XmlDocument]::new()
$sourceXml.PreserveWhitespace = $false
$sourceXml.LoadXml((Get-Content -Raw $mainPath))
$ns = [System.Xml.XmlNamespaceManager]::new($sourceXml.NameTable)
$ns.AddNamespace('x', 'http://schemas.microsoft.com/winfx/2006/xaml')

function Get-PageMarkup([string]$Name) {
    $node = $sourceXml.SelectSingleNode("//*[@x:Name='$Name']", $ns)
    if ($null -eq $node) { throw "Không tìm thấy trang cần bảo toàn: $Name" }
    return $node.OuterXml
}
function Set-PageVisibility([string]$Markup, [string]$Visibility) {
    if ($Markup -match '\sVisibility="(?:Visible|Collapsed)"') {
        $visibilityRegex = [System.Text.RegularExpressions.Regex]::new('\sVisibility="(?:Visible|Collapsed)"')
        return $visibilityRegex.Replace($Markup, (' Visibility="' + $Visibility + '"'), 1)
    }
    return [regex]::Replace($Markup, '(<Grid\b)', ('$1 Visibility="' + $Visibility + '"'), 1)
}

$dashboardPage = Set-PageVisibility (Get-PageMarkup 'DashboardPage') 'Collapsed'
$officePage = Set-PageVisibility (Get-PageMarkup 'OfficePage') 'Collapsed'
$quarantinePage = Set-PageVisibility (Get-PageMarkup 'QuarantinePage') 'Collapsed'
$activityPage = Set-PageVisibility (Get-PageMarkup 'ActivityPage') 'Collapsed'
$securityPage = Set-PageVisibility (Get-PageMarkup 'SecurityPage') 'Collapsed'
$licensePage = Set-PageVisibility (Get-PageMarkup 'LicensePage') 'Collapsed'

# Normalize retained 3.5 page markup to the product RED palette as well.
function Set-RedAccent([string]$Markup) {
    return $Markup.Replace('#F0781E', '#C91E3A').Replace('#DB6817', '#A91531').Replace('#FFF3E9', '#FBECEF')
}
$dashboardPage = Set-RedAccent $dashboardPage
$officePage = Set-RedAccent $officePage
$quarantinePage = Set-RedAccent $quarantinePage
$activityPage = Set-RedAccent $activityPage
$securityPage = Set-RedAccent $securityPage
$licensePage = Set-RedAccent $licensePage

# Tighten spacing and type hierarchy on retained pages without changing handlers.
$dashboardPage = $dashboardPage.Replace('FontSize="28"', 'FontSize="20"').Replace('FontSize="23"', 'FontSize="18"').Replace('Margin="0,0,0,20"', 'Margin="0,0,0,12"')
$officePage = $officePage.Replace('FontSize="28"', 'FontSize="20"').Replace('FontSize="23"', 'FontSize="18"').Replace('Margin="0,0,0,20"', 'Margin="0,0,0,12"')
$quarantinePage = $quarantinePage.Replace('FontSize="28"', 'FontSize="20"').Replace('Margin="0,0,0,20"', 'Margin="0,0,0,12"')
$activityPage = $activityPage.Replace('FontSize="28"', 'FontSize="20"').Replace('Margin="0,0,0,20"', 'Margin="0,0,0,12"')
$securityPage = $securityPage.Replace('FontSize="28"', 'FontSize="20"').Replace('Margin="0,0,0,14"', 'Margin="0,0,0,10"')
$licensePage = $licensePage.Replace('FontSize="28"', 'FontSize="20"').Replace('Margin="0,0,0,14"', 'Margin="0,0,0,10"')

$scanPage = @'
<Grid x:Name="ScanPage" Visibility="Visible">
 <TextBlock x:Name="ScanStatus" Visibility="Collapsed" Text="Sẵn sàng"/>
 <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
 <StackPanel Grid.Row="0" Margin="2,0,2,10">
  <TextBlock Text="QUÉT VIRUS" FontSize="10" FontWeight="Bold" Foreground="#C91E3A"/>
  <TextBlock Text="Trung tâm quét bảo vệ" FontSize="21" FontWeight="Bold" Foreground="#282B30" Margin="0,2,0,3"/>
  <TextBlock Text="Microsoft Defender thực hiện quét nội dung; RED SHIELD theo dõi tiến trình và lưu lịch sử trên máy." FontSize="11" Foreground="#687078" TextWrapping="Wrap"/>
 </StackPanel>
 <Grid Grid.Row="1" Margin="0,0,0,10">
  <Grid.ColumnDefinitions><ColumnDefinition Width="2.15*"/><ColumnDefinition Width="0.95*"/></Grid.ColumnDefinitions>
  <Border Grid.Column="0" Background="#FFFFFF" BorderBrush="#D9DDE0" BorderThickness="1" Padding="14" Margin="0,0,10,0">
   <StackPanel>
    <Grid Margin="0,0,0,8">
     <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
     <TextBlock Text="Thời gian quét:" FontSize="12" Foreground="#41464A" VerticalAlignment="Center"/>
     <TextBlock x:Name="ScanElapsedText" Grid.Column="1" Text="00:00:00" FontSize="13" FontWeight="Bold" Foreground="#282B30" Margin="10,0,0,0" VerticalAlignment="Center"/>
     <TextBlock Grid.Column="2" Text="THỜI GIAN THỰC" FontSize="9" FontWeight="Bold" Foreground="#92999E" VerticalAlignment="Center"/>
    </Grid>
    <Grid Margin="0,0,0,9">
     <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
     <TextBlock Text="Đang quét:" FontSize="12" Foreground="#41464A" VerticalAlignment="Top"/>
     <TextBlock x:Name="ScanTargetText" Grid.Column="1" Text="Chưa có tác vụ. Chọn chế độ quét để bắt đầu." FontSize="11" Foreground="#596168" TextWrapping="Wrap" Margin="10,0,0,0" VerticalAlignment="Top"/>
    </Grid>
    <ProgressBar x:Name="ScanProgress" Height="14" Minimum="0" Maximum="100" Value="0" IsIndeterminate="False" Foreground="#C91E3A" Background="#D7DADD" BorderThickness="0" Margin="0,1,0,10"/>
    <Grid Margin="0,0,0,3">
     <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
     <StackPanel Grid.Column="0" Margin="0,0,8,0">
      <TextBlock Text="PHẠM VI" FontSize="9" FontWeight="Bold" Foreground="#8A9095"/>
      <TextBlock x:Name="ScanScopeText" Text="Chưa chạy" FontSize="12" FontWeight="SemiBold" Foreground="#2D3236" Margin="0,3,0,0" TextWrapping="Wrap"/>
     </StackPanel>
     <StackPanel Grid.Column="1" Margin="4,0">
      <TextBlock Text="MÃ KẾT QUẢ" FontSize="9" FontWeight="Bold" Foreground="#8A9095"/>
      <TextBlock x:Name="ScanExitCodeText" Text="—" FontSize="12" FontWeight="SemiBold" Foreground="#2D3236" Margin="0,3,0,0"/>
     </StackPanel>
     <StackPanel Grid.Column="2" Margin="8,0,0,0">
      <TextBlock Text="XỬ LÝ MỐI ĐE DỌA" FontSize="9" FontWeight="Bold" Foreground="#8A9095"/>
      <TextBlock x:Name="ScanProtectionText" Text="Theo chính sách Defender" FontSize="11" FontWeight="SemiBold" Foreground="#2D3236" Margin="0,3,0,0" TextWrapping="Wrap"/>
     </StackPanel>
    </Grid>
    <TextBlock x:Name="ScanProgressText" Text="Sẵn sàng. Chưa có kết quả quét." FontSize="10" Foreground="#747C82" TextWrapping="Wrap" Margin="0,7,0,0"/>
   </StackPanel>
  </Border>
  <StackPanel Grid.Column="1" VerticalAlignment="Center" HorizontalAlignment="Center">
   <Grid Width="164" Height="164">
    <Ellipse Fill="#F0F1F2" Stroke="#D9DDE0" StrokeThickness="1"/>
    <Button x:Name="ScanStartButton" Width="146" Height="146" Style="{StaticResource ScanCircleButton}" Click="QuickScan_Click" Content="QUÉT"/>
    <Button x:Name="CancelScanButton" Width="146" Height="146" Style="{StaticResource ScanCircleButton}" Background="#A91531" Click="CancelScan_Click" Content="DỪNG" IsEnabled="False" Visibility="Collapsed"/>
   </Grid>
   <TextBlock Text="MICROSOFT DEFENDER" FontSize="10" FontWeight="Bold" Foreground="#535B60" HorizontalAlignment="Center" Margin="0,8,0,2"/>
   <TextBlock Text="Engine quét mã độc trên Windows" FontSize="9" Foreground="#7C8489" HorizontalAlignment="Center"/>
  </StackPanel>
 </Grid>
 <Grid Grid.Row="2">
  <Grid.ColumnDefinitions><ColumnDefinition Width="1.13*"/><ColumnDefinition Width="0.97*"/></Grid.ColumnDefinitions>
  <Border Grid.Column="0" BorderBrush="#D9DDE0" BorderThickness="1" Background="#FFFFFF" Padding="10" Margin="0,0,8,0">
   <DockPanel LastChildFill="True">
    <StackPanel DockPanel.Dock="Top">
     <TextBlock Text="CHỌN CHẾ ĐỘ QUÉT" FontSize="10" FontWeight="Bold" Foreground="#42484C" Margin="0,0,0,7"/>
     <WrapPanel Margin="0,0,0,5">
      <Button Style="{StaticResource PrimaryButton}" Click="QuickScan_Click" Margin="0,0,6,6">Quét nhanh</Button>
      <Button Style="{StaticResource SecondaryButton}" Click="FullScan_Click" Margin="0,0,6,6">Quét toàn bộ</Button>
      <Button Style="{StaticResource SecondaryButton}" Click="SelectFiles_Click" Margin="0,0,6,6">Chọn tệp</Button>
      <Button Style="{StaticResource SecondaryButton}" Click="SelectFolder_Click" Margin="0,0,6,6">Chọn thư mục</Button>
      <Button Style="{StaticResource SecondaryButton}" Click="ClearTargets_Click" Margin="0,0,0,6">Xóa danh sách</Button>
     </WrapPanel>
     <TextBlock Text="ĐƯỜNG DẪN ĐÃ CHỌN" FontSize="9" FontWeight="Bold" Foreground="#858C91" Margin="0,0,0,4"/>
    </StackPanel>
    <Button DockPanel.Dock="Bottom" Style="{StaticResource PrimaryButton}" Click="SelectedScan_Click" Margin="0,8,0,0">Quét các mục đã chọn</Button>
    <ListBox x:Name="SelectedTargets" Height="66" BorderBrush="#E1E4E6" BorderThickness="1" Background="#FAFAFA" FontSize="10" ScrollViewer.VerticalScrollBarVisibility="Auto" ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
   </DockPanel>
  </Border>
  <Border Grid.Column="1" BorderBrush="#D9DDE0" BorderThickness="1" Background="#FFFFFF" Padding="10" Margin="8,0,0,0">
   <Grid>
    <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
    <TextBlock Text="KẾT QUẢ LẦN QUÉT" FontSize="10" FontWeight="Bold" Foreground="#42484C" Margin="0,0,0,5"/>
    <Grid Grid.Row="1">
     <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
     <TextBlock x:Name="ScanResultSummaryText" Text="Chưa có kết quả quét." FontSize="9" Foreground="#596168" TextWrapping="Wrap" Margin="2,3"/>
     <ListBox x:Name="ScanResultsList" Grid.Row="1" BorderBrush="#E1E4E6" BorderThickness="1" Background="#FAFAFA" FontSize="9" ScrollViewer.VerticalScrollBarVisibility="Auto" ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
    </Grid>
    <TextBlock Grid.Row="2" Text="NHẬT KÝ GẦN ĐÂY" FontSize="9" FontWeight="Bold" Foreground="#858C91" Margin="0,7,0,5"/>
    <ListBox x:Name="ScanHistoryList" Grid.Row="3" Height="58" BorderBrush="#E1E4E6" BorderThickness="1" Background="#FAFAFA" FontSize="9" ScrollViewer.VerticalScrollBarVisibility="Auto" ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
   </Grid>
  </Border>
 </Grid>
</Grid>
'@

$advancedPage = @'
<Grid x:Name="AdvancedPage" Visibility="Collapsed">
 <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
  <StackPanel Margin="2">
   <TextBlock Text="NÂNG CAO" FontSize="10" FontWeight="Bold" Foreground="#C91E3A"/>
   <TextBlock Text="Công cụ bảo vệ" FontSize="21" FontWeight="Bold" Foreground="#282B30" Margin="0,2,0,4"/>
   <TextBlock Text="Các công cụ chuyên sâu được tách thành từng khu vực để dễ tìm và thao tác." FontSize="11" Foreground="#687078" TextWrapping="Wrap" Margin="0,0,0,12"/>
   <UniformGrid Columns="3">
    <Border BorderBrush="#D9DDE0" BorderThickness="1" Background="#FFFFFF" Padding="13" Margin="0,0,7,7">
     <StackPanel><TextBlock Text="▤" FontSize="24" Foreground="#C91E3A"/><TextBlock Text="Office và Macro" FontSize="14" FontWeight="Bold" Margin="0,6,0,3"/><TextBlock Text="Kiểm tra tài liệu, quét bằng Defender và tạo bản sao không macro." FontSize="10" Foreground="#687078" TextWrapping="Wrap" Margin="0,0,0,7"/><Button Style="{StaticResource PrimaryButton}" HorizontalAlignment="Left" Click="GoOffice_Click">Mở công cụ</Button></StackPanel>
    </Border>
    <Border BorderBrush="#D9DDE0" BorderThickness="1" Background="#FFFFFF" Padding="13" Margin="3,0">
     <StackPanel><TextBlock Text="⛨" FontSize="24" Foreground="#C91E3A"/><TextBlock Text="Bảo mật Windows" FontSize="14" FontWeight="Bold" Margin="0,6,0,3"/><TextBlock Text="Đọc trạng thái Defender, Firewall, phát hiện và khuyến nghị." FontSize="10" Foreground="#687078" TextWrapping="Wrap" Margin="0,0,0,7"/><Button Style="{StaticResource PrimaryButton}" HorizontalAlignment="Left" Click="GoSecurity_Click">Kiểm tra bảo mật</Button></StackPanel>
    </Border>
    <Border BorderBrush="#D9DDE0" BorderThickness="1" Background="#FFFFFF" Padding="13" Margin="7,0,0,7">
     <StackPanel><TextBlock Text="▣" FontSize="24" Foreground="#C91E3A"/><TextBlock Text="Khu cách ly" FontSize="14" FontWeight="Bold" Margin="0,6,0,3"/><TextBlock Text="Quản lý các tệp bạn chủ động đưa vào kho cách ly RED SHIELD." FontSize="10" Foreground="#687078" TextWrapping="Wrap" Margin="0,0,0,7"/><Button Style="{StaticResource PrimaryButton}" HorizontalAlignment="Left" Click="GoQuarantine_Click">Mở khu cách ly</Button></StackPanel>
    </Border>
    <Border BorderBrush="#D9DDE0" BorderThickness="1" Background="#FFFFFF" Padding="13" Margin="0,0,7,7">
     <StackPanel><TextBlock Text="▦" FontSize="24" Foreground="#C91E3A"/><TextBlock Text="Tổng quan" FontSize="14" FontWeight="Bold" Margin="0,6,0,3"/><TextBlock Text="Xem tình trạng bảo vệ, engine quét và các thao tác chính." FontSize="10" Foreground="#687078" TextWrapping="Wrap" Margin="0,0,0,7"/><Button Style="{StaticResource SecondaryButton}" HorizontalAlignment="Left" Click="GoDashboard_Click">Mở tổng quan</Button></StackPanel>
    </Border>
    <Border BorderBrush="#D9DDE0" BorderThickness="1" Background="#FFFFFF" Padding="13" Margin="3,0">
     <StackPanel><TextBlock Text="✦" FontSize="24" Foreground="#C91E3A"/><TextBlock Text="Phòng thủ AI" FontSize="14" FontWeight="Bold" Margin="0,6,0,3"/><TextBlock Text="Phân tích tệp, xem bằng chứng và dùng trợ lý AI tùy chọn." FontSize="10" Foreground="#687078" TextWrapping="Wrap" Margin="0,0,0,7"/><Button Style="{StaticResource SecondaryButton}" HorizontalAlignment="Left" Click="OpenAiDefense_Click">Mở AI Defense</Button></StackPanel>
    </Border>
    <Border BorderBrush="#D9DDE0" BorderThickness="1" Background="#FFFFFF" Padding="13" Margin="7,0,0,7">
     <StackPanel><TextBlock Text="▥" FontSize="24" Foreground="#C91E3A"/><TextBlock Text="Trung tâm PC" FontSize="14" FontWeight="Bold" Margin="0,6,0,3"/><TextBlock Text="Xem phần cứng, PC Health, thời gian sử dụng và dọn cache." FontSize="10" Foreground="#687078" TextWrapping="Wrap" Margin="0,0,0,7"/><Button Style="{StaticResource SecondaryButton}" HorizontalAlignment="Left" Click="OpenPcCenter_Click">Mở PC Center</Button></StackPanel>
    </Border>
   </UniformGrid>
  </StackPanel>
 </ScrollViewer>
</Grid>
'@

$helpPage = @'
<Grid x:Name="HelpPage" Visibility="Collapsed">
 <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
  <StackPanel Margin="2">
   <TextBlock Text="TRỢ GIÚP" FontSize="10" FontWeight="Bold" Foreground="#C91E3A"/>
   <TextBlock Text="Hướng dẫn sử dụng RED SHIELD" FontSize="21" FontWeight="Bold" Foreground="#282B30" Margin="0,2,0,10"/>
   <Border BorderBrush="#D9DDE0" BorderThickness="1" Background="#FFFFFF" Padding="14" Margin="0,0,0,8">
    <StackPanel><TextBlock Text="1. Quét virus" FontSize="13" FontWeight="Bold"/><TextBlock Text="Mở mục Quét, chọn Quét nhanh, Quét toàn bộ hoặc thêm tệp/thư mục. Microsoft Defender thực hiện quét và áp dụng chính sách xử lý của Windows. Mã thoát 0 không phải chứng nhận tệp sạch." FontSize="11" Foreground="#687078" TextWrapping="Wrap" Margin="0,5,0,0"/></StackPanel>
   </Border>
   <Border BorderBrush="#D9DDE0" BorderThickness="1" Background="#FFFFFF" Padding="14" Margin="0,0,0,8">
    <StackPanel><TextBlock Text="2. Bảo vệ tài liệu Office và Macro" FontSize="13" FontWeight="Bold"/><TextBlock Text="Thêm tài liệu hoặc thư mục trong Office và Macro. Dùng Defender để quét nội dung; phân tích cấu trúc Office nhận diện VBA, XLM, ActiveX và OLE. Tạo bản sao không macro giữ nguyên tệp gốc nhưng có thể làm mất tính năng hợp lệ." FontSize="11" Foreground="#687078" TextWrapping="Wrap" Margin="0,5,0,0"/></StackPanel>
   </Border>
   <Border BorderBrush="#D9DDE0" BorderThickness="1" Background="#FFFFFF" Padding="14" Margin="0,0,0,8">
    <StackPanel><TextBlock Text="3. Cảnh báo nhà phát hành" FontSize="13" FontWeight="Bold"/><TextBlock Text="Windows chỉ hiển thị nhà phát hành được xác thực khi tệp được ký bằng chứng thư Authenticode hợp lệ. Chữ ký không thay thế việc quét mã độc và không đảm bảo SmartScreen bỏ mọi cảnh báo danh tiếng." FontSize="11" Foreground="#687078" TextWrapping="Wrap" Margin="0,5,0,0"/></StackPanel>
   </Border>
   <WrapPanel><Button Style="{StaticResource PrimaryButton}" Click="GoScan_Click" Margin="0,0,8,8">Mở trang quét</Button><Button Style="{StaticResource SecondaryButton}" Click="OpenWindowsSecurity_Click" Margin="0,0,8,8">Mở Windows Security</Button></WrapPanel>
  </StackPanel>
 </ScrollViewer>
</Grid>
'@

$mainXaml = @"
<Window x:Class="RedShield.Desktop.MainWindow"
 xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
 xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
 Title="RED SHIELD 3.6.0 · Internet Security" Width="1024" Height="700" MinWidth="900" MinHeight="600"
 ResizeMode="CanResize" WindowStyle="SingleBorderWindow" ShowInTaskbar="True" WindowStartupLocation="Manual"
 Loaded="Window_Loaded" Background="#ECEEEF" FontFamily="Segoe UI" Foreground="#282B30">
 <Grid x:Name="AppShell" Background="#ECEEEF" UseLayoutRounding="True" SnapsToDevicePixels="True">
  <Grid.RowDefinitions><RowDefinition Height="82"/><RowDefinition Height="*"/><RowDefinition Height="80"/><RowDefinition Height="25"/></Grid.RowDefinitions>
  <Border Grid.Row="0" Background="#6D7377" BorderBrush="#555B5F" BorderThickness="0,0,0,1">
   <Grid Margin="16,0">
    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
    <StackPanel Orientation="Horizontal" VerticalAlignment="Center" Margin="0,0,14,0">
     <Border Width="48" Height="52" Background="#C91E3A" CornerRadius="5" Padding="2">
      <Grid><Path Data="M24,2 L43,9 L43,27 C43,38 34,47 24,52 C14,47 5,38 5,27 L5,9 Z" Fill="#FFFFFF"/><Path Data="M21,12 L27,12 L27,21 L36,21 L36,27 L27,27 L27,37 L21,37 L21,27 L12,27 L12,21 L21,21 Z" Fill="#C91E3A"/></Grid>
     </Border>
     <StackPanel VerticalAlignment="Center" Margin="10,0,0,0">
      <TextBlock Text="RED SHIELD" FontSize="23" FontWeight="ExtraBold" Foreground="#FFFFFF"/>
      <TextBlock Text="INTERNET SECURITY · WINDOWS" FontSize="9" FontWeight="Bold" Foreground="#E6E8E9" Margin="1,2,0,0"/>
     </StackPanel>
    </StackPanel>
    <Border x:Name="HeaderLicenseBanner" Grid.Column="1" Height="42" VerticalAlignment="Center" Background="#B51F35" BorderBrush="#D98290" BorderThickness="1" CornerRadius="20" Margin="8,0,12,0" Padding="14,0">
     <Grid><Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
      <TextBlock Text="!" FontSize="18" FontWeight="Bold" Foreground="#FFFFFF" VerticalAlignment="Center" Margin="0,0,9,0"/>
      <TextBlock x:Name="HeaderLicenseStatusText" Grid.Column="1" Text="Đang kiểm tra bản quyền..." FontSize="11" FontWeight="Bold" Foreground="#FFFFFF" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
     </Grid>
    </Border>
    <StackPanel Grid.Column="2" VerticalAlignment="Center" HorizontalAlignment="Right">
     <TextBlock Text="BẢO VỆ THIẾT BỊ" FontSize="10" FontWeight="Bold" Foreground="#FFFFFF" HorizontalAlignment="Right"/>
     <TextBlock Text="WINDOWS 10 / 11 · x64" FontSize="9" Foreground="#E0E3E5" HorizontalAlignment="Right" Margin="0,3,0,0"/>
    </StackPanel>
   </Grid>
  </Border>
  <Border Grid.Row="1" Background="#FFFFFF" BorderBrush="#D9DDE0" BorderThickness="0,0,0,1" Padding="16,12">
   <Grid x:Name="PageHost" ClipToBounds="True">
    $scanPage
    $dashboardPage
    $advancedPage
    $officePage
    $securityPage
    $quarantinePage
    $activityPage
    $licensePage
    $helpPage
    <StackPanel x:Name="NavItems" Visibility="Collapsed"><Button Tag="Dashboard"/><Button Tag="Scan"/><Button Tag="Office"/><Button Tag="Quarantine"/><Button Tag="Activity"/></StackPanel>
   </Grid>
  </Border>
  <Border Grid.Row="2" Background="#555B5F" BorderBrush="#454B4E" BorderThickness="0,1,0,0">
   <UniformGrid x:Name="BottomNavigation" Columns="5" Margin="10,4">
    <Button Style="{StaticResource BottomNavButton}" Tag="Scan" Click="BottomNav_Click"><StackPanel><TextBlock Text="&#xE721;" FontFamily="Segoe MDL2 Assets" FontSize="24" HorizontalAlignment="Center"/><TextBlock Text="Quét" FontSize="11" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,2,0,0"/></StackPanel></Button>
    <Button Style="{StaticResource BottomNavButton}" Tag="Advanced" Click="BottomNav_Click"><StackPanel><TextBlock Text="&#xE713;" FontFamily="Segoe MDL2 Assets" FontSize="24" HorizontalAlignment="Center"/><TextBlock Text="Nâng cao" FontSize="11" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,2,0,0"/></StackPanel></Button>
    <Button Style="{StaticResource BottomNavButton}" Tag="Activity" Click="BottomNav_Click"><StackPanel><TextBlock Text="&#xE81C;" FontFamily="Segoe MDL2 Assets" FontSize="24" HorizontalAlignment="Center"/><TextBlock Text="Nhật ký" FontSize="11" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,2,0,0"/></StackPanel></Button>
    <Button Style="{StaticResource BottomNavButton}" Tag="License" Click="BottomNav_Click"><StackPanel><TextBlock Text="&#xE8D7;" FontFamily="Segoe MDL2 Assets" FontSize="24" HorizontalAlignment="Center"/><TextBlock Text="Bản quyền" FontSize="11" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,2,0,0"/></StackPanel></Button>
    <Button Style="{StaticResource BottomNavButton}" Tag="Help" Click="BottomNav_Click"><StackPanel><TextBlock Text="&#xE897;" FontFamily="Segoe MDL2 Assets" FontSize="24" HorizontalAlignment="Center"/><TextBlock Text="Trợ giúp" FontSize="11" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,2,0,0"/></StackPanel></Button>
   </UniformGrid>
  </Border>
  <Border Grid.Row="3" Background="#E4E6E7" BorderBrush="#D4D8DA" BorderThickness="0,1,0,0" Padding="12,0">
   <Grid><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
    <TextBlock Text="RED SHIELD 3.6.0  ·  Engine diệt mã độc: Microsoft Defender" FontSize="9" Foreground="#667076" VerticalAlignment="Center"/>
    <TextBlock Grid.Column="1" Text="WINDOWS x64" FontSize="9" FontWeight="Bold" Foreground="#667076" VerticalAlignment="Center"/>
   </Grid>
  </Border>
 </Grid>
</Window>
"@

[xml]$null = $mainXaml
Set-Content -Path $mainPath -Value $mainXaml -Encoding utf8

# Rebuild shared controls: compact Segoe UI typography, narrow gray borders and RED accents.
$app = @'
<Application x:Class="RedShield.Desktop.App"
 xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
 xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
 StartupUri="MainWindow.xaml">
 <Application.Resources>
  <Color x:Key="BrandRed">#C91E3A</Color>
  <Color x:Key="BrandRedDark">#A91531</Color>
  <Color x:Key="BrandGold">#A91531</Color>
  <Color x:Key="Ink">#282B30</Color>
  <Color x:Key="Muted">#687078</Color>
  <Color x:Key="Line">#D9DDE0</Color>
  <SolidColorBrush x:Key="BrandRedBrush" Color="{StaticResource BrandRed}"/>
  <SolidColorBrush x:Key="GoldBrush" Color="{StaticResource BrandGold}"/>
  <SolidColorBrush x:Key="InkBrush" Color="{StaticResource Ink}"/>
  <SolidColorBrush x:Key="MutedBrush" Color="{StaticResource Muted}"/>
  <SolidColorBrush x:Key="LineBrush" Color="{StaticResource Line}"/>
  <Style TargetType="TextBlock"><Setter Property="FontFamily" Value="Segoe UI"/><Setter Property="Foreground" Value="{StaticResource InkBrush}"/><Setter Property="TextOptions.TextFormattingMode" Value="Display"/><Setter Property="SnapsToDevicePixels" Value="True"/></Style>
  <Style TargetType="Button"><Setter Property="FontFamily" Value="Segoe UI"/><Setter Property="FontSize" Value="11"/><Setter Property="FontWeight" Value="SemiBold"/><Setter Property="MinHeight" Value="32"/><Setter Property="Cursor" Value="Hand"/><Setter Property="SnapsToDevicePixels" Value="True"/></Style>
  <Style TargetType="TextBox"><Setter Property="Background" Value="#FFFFFF"/><Setter Property="Foreground" Value="{StaticResource InkBrush}"/><Setter Property="BorderBrush" Value="{StaticResource LineBrush}"/><Setter Property="BorderThickness" Value="1"/><Setter Property="Padding" Value="8,5"/><Setter Property="MinHeight" Value="30"/><Setter Property="FontFamily" Value="Segoe UI"/><Setter Property="FontSize" Value="11"/><Setter Property="VerticalContentAlignment" Value="Center"/></Style>
  <Style TargetType="ListBox"><Setter Property="Background" Value="#FAFAFA"/><Setter Property="Foreground" Value="{StaticResource InkBrush}"/><Setter Property="BorderBrush" Value="{StaticResource LineBrush}"/><Setter Property="BorderThickness" Value="1"/><Setter Property="Padding" Value="3"/><Setter Property="FontFamily" Value="Segoe UI"/><Setter Property="FontSize" Value="10"/><Setter Property="ScrollViewer.HorizontalScrollBarVisibility" Value="Disabled"/></Style>
  <Style TargetType="ListBoxItem"><Setter Property="Padding" Value="5,3"/><Setter Property="Margin" Value="1"/><Setter Property="HorizontalContentAlignment" Value="Stretch"/></Style>
  <Style TargetType="ProgressBar"><Setter Property="Height" Value="7"/><Setter Property="Foreground" Value="#C91E3A"/><Setter Property="Background" Value="#D9DDE0"/><Setter Property="BorderThickness" Value="0"/></Style>
  <Style TargetType="ToolTip"><Setter Property="Background" Value="#34393D"/><Setter Property="Foreground" Value="#FFFFFF"/><Setter Property="Padding" Value="8,5"/><Setter Property="FontFamily" Value="Segoe UI"/><Setter Property="FontSize" Value="10"/></Style>
  <Style TargetType="Button" x:Key="PrimaryButton">
   <Setter Property="Background" Value="{StaticResource BrandRedBrush}"/><Setter Property="Foreground" Value="#FFFFFF"/><Setter Property="BorderBrush" Value="#C91E3A"/><Setter Property="BorderThickness" Value="1"/><Setter Property="Padding" Value="12,7"/><Setter Property="MinHeight" Value="32"/><Setter Property="FontSize" Value="11"/><Setter Property="FontWeight" Value="SemiBold"/><Setter Property="Cursor" Value="Hand"/>
   <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="PrimaryBd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="4" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="PrimaryBd" Property="Background" Value="#A91531"/></Trigger><Trigger Property="IsPressed" Value="True"><Setter TargetName="PrimaryBd" Property="Opacity" Value=".84"/></Trigger><Trigger Property="IsEnabled" Value="False"><Setter TargetName="PrimaryBd" Property="Opacity" Value=".42"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
  </Style>
  <Style TargetType="Button" x:Key="SecondaryButton">
   <Setter Property="Background" Value="#FFFFFF"/><Setter Property="Foreground" Value="#3D4449"/><Setter Property="BorderBrush" Value="#C9CFD2"/><Setter Property="BorderThickness" Value="1"/><Setter Property="Padding" Value="11,6"/><Setter Property="MinHeight" Value="32"/><Setter Property="FontSize" Value="11"/><Setter Property="FontWeight" Value="SemiBold"/><Setter Property="Cursor" Value="Hand"/>
   <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="SecondaryBd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="4" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="SecondaryBd" Property="Background" Value="#FFF5F6"/><Setter TargetName="SecondaryBd" Property="BorderBrush" Value="#D88A98"/></Trigger><Trigger Property="IsPressed" Value="True"><Setter TargetName="SecondaryBd" Property="Opacity" Value=".82"/></Trigger><Trigger Property="IsEnabled" Value="False"><Setter TargetName="SecondaryBd" Property="Opacity" Value=".44"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
  </Style>
  <Style TargetType="Button" x:Key="BottomNavButton">
   <Setter Property="Background" Value="#555B5F"/><Setter Property="Foreground" Value="#F5F6F6"/><Setter Property="BorderBrush" Value="#555B5F"/><Setter Property="BorderThickness" Value="0,0,0,3"/><Setter Property="Padding" Value="8,4"/><Setter Property="Margin" Value="3,0"/><Setter Property="Cursor" Value="Hand"/><Setter Property="MinHeight" Value="68"/>
   <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="BottomNavBd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="BottomNavBd" Property="Background" Value="#484E52"/></Trigger><Trigger Property="IsPressed" Value="True"><Setter TargetName="BottomNavBd" Property="Opacity" Value=".82"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
  </Style>
  <Style TargetType="Button" x:Key="ScanCircleButton">
   <Setter Property="Width" Value="146"/><Setter Property="Height" Value="146"/><Setter Property="Background" Value="#C91E3A"/><Setter Property="Foreground" Value="#FFFFFF"/><Setter Property="BorderBrush" Value="#F0DDE0"/><Setter Property="BorderThickness" Value="7"/><Setter Property="FontSize" Value="19"/><Setter Property="FontWeight" Value="Bold"/><Setter Property="Cursor" Value="Hand"/>
   <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="ScanCircleBd" Width="140" Height="140" CornerRadius="70" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="ScanCircleBd" Property="Background" Value="#A91531"/></Trigger><Trigger Property="IsPressed" Value="True"><Setter TargetName="ScanCircleBd" Property="Opacity" Value=".84"/></Trigger><Trigger Property="IsEnabled" Value="False"><Setter TargetName="ScanCircleBd" Property="Opacity" Value=".44"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
  </Style>
  <Style TargetType="Button" x:Key="NavButton"><Setter Property="Background" Value="Transparent"/><Setter Property="Foreground" Value="#687078"/><Setter Property="BorderThickness" Value="0"/><Setter Property="HorizontalContentAlignment" Value="Left"/><Setter Property="Padding" Value="10,7"/><Setter Property="FontWeight" Value="SemiBold"/></Style>
  <Style TargetType="TextBlock" x:Key="Eyebrow"><Setter Property="Foreground" Value="{StaticResource BrandRedBrush}"/><Setter Property="FontSize" Value="9"/><Setter Property="FontWeight" Value="Bold"/></Style>
  <Style TargetType="Border" x:Key="Card"><Setter Property="Background" Value="#FFFFFF"/><Setter Property="BorderBrush" Value="{StaticResource LineBrush}"/><Setter Property="BorderThickness" Value="1"/><Setter Property="CornerRadius" Value="5"/><Setter Property="Padding" Value="12"/></Style>
 </Application.Resources>
</Application>
'@
Set-Content -Path $appPath -Value $app -Encoding utf8

# Bring all secondary windows back to the product RED accent.
$ai = Get-Content -Raw $aiPath
$ai = $ai.Replace('3.5.0', '3.6.0').Replace('#F0781E', '#C91E3A').Replace('#DB6817', '#A91531').Replace('#F3A36B', '#F3CAD1')
$ai = $ai.Replace('#FFF0F2', '#FBECEF').Replace('#FFF3E9', '#FBECEF')
Set-Content -Path $aiPath -Value $ai -Encoding utf8

$pc = Get-Content -Raw $pcPath
$pc = $pc.Replace('3.5.0', '3.6.0')
$pc = $pc.Replace('Color.FromRgb(240, 120, 30)', 'Color.FromRgb(201, 30, 58)')
$pc = $pc.Replace('Color.FromRgb(219, 104, 23)', 'Color.FromRgb(169, 21, 49)')
$pc = $pc.Replace('Color.FromRgb(243, 163, 107)', 'Color.FromRgb(243, 202, 209)')
$pc = $pc.Replace('Color.FromRgb(255, 243, 233)', 'Color.FromRgb(251, 236, 239)')
Set-Content -Path $pcPath -Value $pc -Encoding utf8

$code = Get-Content -Raw $codePath
$code = $code.Replace('3.5.0', '3.6.0').Replace('3.4.0', '3.6.0')

$fieldMarker = '    private CancellationTokenSource? _scanCts;'
if (-not $code.Contains('_scanClockTimer')) {
    $clockFields = @'
    private readonly System.Windows.Threading.DispatcherTimer _scanClockTimer = new() { Interval = TimeSpan.FromSeconds(1) };
    private DateTimeOffset? _scanUiStartedAt;
    private string _lastScanSummary = "Chưa có kết quả quét.";
'@
    $code = Replace-Once $code $fieldMarker ($fieldMarker + [Environment]::NewLine + $clockFields) 'các trường đồng hồ quét'
}
if (-not $code.Contains('_scanClockTimer.Tick +=')) {
    $configureMarker = '        ConfigureWindowForDisplay();'
    $clockHook = @'
        _scanClockTimer.Tick += (_, _) =>
        {
            if (_scanUiStartedAt is DateTimeOffset started)
                ScanElapsedText.Text = (DateTimeOffset.Now - started).ToString(@"hh\:mm\:ss");
        };
        ScanStartButton.Visibility = Visibility.Visible;
        CancelScanButton.Visibility = Visibility.Collapsed;
        ScanScopeText.Text = "Chưa chạy";
        ScanExitCodeText.Text = "—";
'@
    $code = Replace-Once $code $configureMarker ($configureMarker + [Environment]::NewLine + $clockHook) 'khởi tạo đồng hồ quét'
}
if (-not $code.Contains('private void StartScanClock(')) {
    $clockMethods = @'
    private void StartScanClock(string scanType, IReadOnlyList<string> targets)
    {
        _scanClockTimer.Stop();
        _scanUiStartedAt = DateTimeOffset.Now;
        ScanElapsedText.Text = "00:00:00";
        ScanScopeText.Text = targets.Count > 0 ? $"{targets.Count} đường dẫn đã chọn" : scanType;
        ScanExitCodeText.Text = "Đang chạy";
        ScanProtectionText.Text = "Theo chính sách Defender";
        ScanTargetText.Text = "Đang khởi tạo Microsoft Defender…";
        _lastScanSummary = "Microsoft Defender đang xử lý yêu cầu quét.";
        ScanResultSummaryText.Text = _lastScanSummary;
        _scanClockTimer.Start();
    }

    private void StopScanClock()
    {
        if (_scanUiStartedAt is DateTimeOffset started)
            ScanElapsedText.Text = (DateTimeOffset.Now - started).ToString(@"hh\:mm\:ss");
        _scanClockTimer.Stop();
        _scanUiStartedAt = null;
    }

    private void GoDashboard_Click(object sender, RoutedEventArgs e) => ShowPage("Dashboard");
    private void GoSecurity_Click(object sender, RoutedEventArgs e) => ShowPage("Security");

'@
    $scanHistoryMarker = '    private async Task RunScanWithHistoryAsync('
    $code = Replace-Once $code $scanHistoryMarker ($clockMethods + $scanHistoryMarker) 'thêm đồng hồ và điều hướng nâng cao'
}

$targetPattern = '(?m)^(?<indent>[ \t]*)var targetSnapshot = targets\?\.ToArray\(\) \?\? Array\.Empty<string>\(\);'
if (-not $code.Contains('StartScanClock(scanType, targetSnapshot);')) {
    $targetMatch = [regex]::Match($code, $targetPattern)
    if (-not $targetMatch.Success) { throw 'Không tìm thấy targetSnapshot trong RunScanWithHistoryAsync.' }
    $targetLine = $targetMatch.Value
    $targetIndent = $targetMatch.Groups['indent'].Value
    $targetReplacement = $targetLine + [Environment]::NewLine + $targetIndent + 'StartScanClock(scanType, targetSnapshot);'
    $code = $code.Replace($targetLine, $targetReplacement)
}
$reportMarker = 'var report = await scanOperation(progress, scanToken);'
if (-not $code.Contains('ScanResultSummaryText.Text = _lastScanSummary;')) {
    $reportExtras = @'
var report = await scanOperation(progress, scanToken);
_lastScanSummary = $"Đã kết thúc {scanType}: {report.Items.Count} mục/lệnh · {report.SuccessLike} mã 0 · {report.NeedsReview} cần xem lại · {report.Duration:mm\\:ss}.";
ScanResultSummaryText.Text = _lastScanSummary;
ScanExitCodeText.Text = report.Items.Count == 0 ? "Không có mã trả về" : string.Join(", ", report.Items.Select(x => x.ExitCode).Distinct());
ScanScopeText.Text = targetSnapshot.Length > 0 ? $"{targetSnapshot.Length} đường dẫn đã chọn" : scanType;
ScanProtectionText.Text = "Theo chính sách Microsoft Defender";
'@
    if (-not $code.Contains($reportMarker)) { throw 'Không tìm thấy điểm lấy report trong RunScanWithHistoryAsync.' }
    $code = $code.Replace($reportMarker, $reportExtras.TrimStart())
}
$cancelMarker = '                      const string summary = "Đã gửi yêu cầu hủy. RED SHIELD đã dừng tiến trình MpCmdRun đang chạy; trạng thái phát hiện cần được xác nhận trong Windows Security.";'
if ($code.Contains($cancelMarker) -and -not $code.Contains('ScanExitCodeText.Text = "Đã hủy";')) {
    $code = Replace-Once $code $cancelMarker ($cancelMarker + [Environment]::NewLine + '                      _lastScanSummary = summary;' + [Environment]::NewLine + '                      ScanResultSummaryText.Text = summary;' + [Environment]::NewLine + '                      ScanExitCodeText.Text = "Đã hủy";') 'lưu trạng thái hủy quét'
}
$errorMarker = '                      var summary = scanType + " thất bại: " + ex.Message;'
if ($code.Contains($errorMarker) -and -not $code.Contains('ScanExitCodeText.Text = "Lỗi";')) {
    $code = Replace-Once $code $errorMarker ($errorMarker + [Environment]::NewLine + '                      _lastScanSummary = summary;' + [Environment]::NewLine + '                      ScanResultSummaryText.Text = summary;' + [Environment]::NewLine + '                      ScanExitCodeText.Text = "Lỗi";') 'lưu trạng thái lỗi quét'
}
$busyMarker = '        CancelScanButton.IsEnabled = busy;'
if ($code.Contains($busyMarker) -and -not $code.Contains('ScanStartButton.Visibility = busy ?')) {
    $busyExtras = @'
        ScanStartButton.Visibility = busy ? Visibility.Collapsed : Visibility.Visible;
        CancelScanButton.Visibility = busy ? Visibility.Visible : Visibility.Collapsed;
        ScanStartButton.IsEnabled = !busy;
'@
    $code = Replace-Once $code $busyMarker ($busyMarker + [Environment]::NewLine + $busyExtras.TrimEnd()) 'đổi nút quét và dừng theo trạng thái'
}
$finishMarker = '        SetBusy(false, finalStatus, false);'
if ($code.Contains($finishMarker) -and -not $code.Contains('StopScanClock();')) {
    $finishExtras = @'
        if (finalStatus != "Hoàn tất · kiểm tra Protection History" && finalStatus != "Hoàn tất · có mục cần xem lại") {
            _lastScanSummary = finalStatus;
        }
        StopScanClock();
        ScanProgressText.Text = _lastScanSummary;
        ScanResultSummaryText.Text = _lastScanSummary;
'@
    $code = Replace-Once $code $finishMarker ($finishMarker + [Environment]::NewLine + $finishExtras.TrimEnd()) 'giữ kết quả sau khi dừng quét'
}
$progressMarker = '        ScanStatus.Text = DashboardStatus.Text = update.Message;'
if ($code.Contains($progressMarker) -and -not $code.Contains('ScanTargetText.Text = update.Message;')) {
    $code = Replace-Once $code $progressMarker ($progressMarker + [Environment]::NewLine + '        ScanTargetText.Text = update.Message;') 'hiển thị mục hiện tại'
}

$licenseMarker = '        LicenseStatusText.Text = _licenseSnapshot.StatusText;'
if ($code.Contains($licenseMarker) -and -not $code.Contains('HeaderLicenseStatusText.Text =')) {
    $licenseExtras = @'
        HeaderLicenseStatusText.Text = _licenseSnapshot.IsActive
            ? $"ĐÃ KÍCH HOẠT · CÒN {_licenseSnapshot.RemainingDays} NGÀY"
            : "CHƯA CÓ BẢN QUYỀN: Một số chức năng đang bị giới hạn";
        HeaderLicenseBanner.Background = new SolidColorBrush(Color.FromRgb(181, 31, 53));
'@
    $code = Replace-Once $code $licenseMarker ($licenseMarker + [Environment]::NewLine + $licenseExtras.TrimEnd()) 'đồng bộ banner bản quyền'
}
$licenseVisibilityMarker = '        LicensePage.Visibility = page == "License" ? Visibility.Visible : Visibility.Collapsed;'
if (-not $code.Contains('AdvancedPage.Visibility = page == "Advanced"')) {
    $pageExtras = @'
        AdvancedPage.Visibility = page == "Advanced" ? Visibility.Visible : Visibility.Collapsed;
        HelpPage.Visibility = page == "Help" ? Visibility.Visible : Visibility.Collapsed;
'@
    $code = Replace-Once $code $licenseVisibilityMarker ($licenseVisibilityMarker + [Environment]::NewLine + $pageExtras.TrimEnd()) 'thêm trang Nâng cao và Trợ giúp'
}
if (-not $code.Contains('private void BottomNav_Click(')) {
    $navMethods = @'
    private void BottomNav_Click(object sender, RoutedEventArgs e)
    {
        if (sender is Button button && button.Tag is string page) ShowPage(page);
    }

'@
    $navMarker = '    private void Nav_Click(object sender, RoutedEventArgs e)'
    $code = Replace-Once $code $navMarker ($navMethods + $navMarker) 'thêm sự kiện điều hướng đáy'
}
if (-not $code.Contains('RefreshBottomNavigation(page);')) {
    $code = Replace-Once $code '        if (page == "Quarantine") _ = RefreshQuarantineAsync();' ('        if (page == "Quarantine") _ = RefreshQuarantineAsync();' + [Environment]::NewLine + '        RefreshBottomNavigation(page);') 'đồng bộ trạng thái thanh dưới'
}
$bottomMethodPattern = '(?s)    private void RefreshBottomNavigation\(string page\)\s*\{.*?\n    \}'
$bottomMethod = @'
    private void RefreshBottomNavigation(string page)
    {
        if (BottomNavigation is null) return;
        var selectedPage = page switch
        {
            "Dashboard" or "Office" or "Security" or "Quarantine" => "Advanced",
            _ => page
        };
        foreach (var button in BottomNavigation.Children.OfType<Button>())
        {
            var selected = string.Equals(button.Tag as string, selectedPage, StringComparison.Ordinal);
            button.BorderBrush = new SolidColorBrush(selected ? Color.FromRgb(201, 30, 58) : Color.FromRgb(85, 91, 95));
            button.Background = new SolidColorBrush(selected ? Color.FromRgb(66, 70, 74) : Color.FromRgb(85, 91, 95));
            button.Foreground = Brushes.White;
        }
    }
'@
$code = [regex]::Replace($code, $bottomMethodPattern, $bottomMethod, 1)

# Keep the app compact while respecting smaller work areas.
$code = $code.Replace('MinWidth = Math.Min(780, availableWidth);', 'MinWidth = Math.Min(900, availableWidth);')
$code = $code.Replace('MinHeight = Math.Min(520, availableHeight);', 'MinHeight = Math.Min(600, availableHeight);')
$code = $code.Replace('Width = Math.Min(1280, availableWidth);', 'Width = Math.Min(1024, availableWidth);')
$code = $code.Replace('Height = Math.Min(820, availableHeight);', 'Height = Math.Min(700, availableHeight);')
$code = $code.Replace('if (workArea.Width < 1240 || workArea.Height < 860)', 'if (workArea.Width < 1120 || workArea.Height < 780)')
Set-Content -Path $codePath -Value $code -Encoding utf8

# Red accent also applies to AI Defense and PC Center.
$ai = Get-Content -Raw $aiPath
$ai = $ai.Replace('3.5.0', '3.6.0').Replace('#F0781E', '#C91E3A').Replace('#DB6817', '#A91531').Replace('#F3A36B', '#F3CAD1')
$ai = $ai.Replace('#FFF0F2', '#FBECEF').Replace('#FFF3E9', '#FBECEF')
Set-Content -Path $aiPath -Value $ai -Encoding utf8
$pc = Get-Content -Raw $pcPath
$pc = $pc.Replace('3.5.0', '3.6.0').Replace('Color.FromRgb(240, 120, 30)', 'Color.FromRgb(201, 30, 58)')
$pc = $pc.Replace('Color.FromRgb(219, 104, 23)', 'Color.FromRgb(169, 21, 49)').Replace('Color.FromRgb(243, 163, 107)', 'Color.FromRgb(243, 202, 209)')
$pc = $pc.Replace('Color.FromRgb(255, 243, 233)', 'Color.FromRgb(251, 236, 239)')
Set-Content -Path $pcPath -Value $pc -Encoding utf8

# Version metadata.
$projectPath = '.\Wpf\RedShield.Desktop.csproj'
$projectText = Get-Content -Raw $projectPath
$projectText = [regex]::Replace($projectText, '<Version>[^<]+</Version>', '<Version>3.6.0</Version>')
Set-Content -Path $projectPath -Value $projectText -Encoding utf8
$buildPath = '.\build.ps1'
$build = Get-Content -Raw $buildPath
$build = $build.Replace("'/DAppVersion=3.5.0'", "'/DAppVersion=3.6.0'").Replace("'/DAppVersion=2.0.0'", "'/DAppVersion=3.6.0'")
$build = $build.Replace('RedShield_3.5.0_Setup_x64.exe', 'RedShield_3.6.0_Setup_x64.exe')
Set-Content -Path $buildPath -Value $build -Encoding utf8
$issPath = '.\Installer\RedShield.iss'
$iss = Get-Content -Raw $issPath
$iss = $iss.Replace('#define AppVersion "2.0.0"', '#define AppVersion "3.6.0"')
Set-Content -Path $issPath -Value $iss -Encoding utf8

# Final parser and feature-presence checks.
[xml]$null = Get-Content -Raw $mainPath
[xml]$null = Get-Content -Raw $appPath
$finalMain = Get-Content -Raw $mainPath
$finalCode = Get-Content -Raw $codePath
foreach ($expected in @('RED SHIELD 3.6.0','HeaderLicenseStatusText','BottomNavigation" Columns="5"','Tag="Scan"','Tag="Advanced"','Tag="Activity"','Tag="License"','Tag="Help"','ScanStartButton','CancelScanButton','ScanElapsedText','ScanResultSummaryText','OfficeDefenderScan_Click')) {
    if (-not $finalMain.Contains($expected)) { throw "Thiếu thành phần giao diện 3.6: $expected" }
}
foreach ($expected in @('StartScanClock(scanType, targetSnapshot);','ScanStartButton.Visibility = busy ?','HeaderLicenseStatusText.Text =','AdvancedPage.Visibility = page == "Advanced"','HelpPage.Visibility = page == "Help"','private void GoSecurity_Click(')) {
    if (-not $finalCode.Contains($expected)) { throw "Thiếu hành vi giao diện 3.6: $expected" }
}
Write-Host 'RED SHIELD 3.6.0 red interface, compact five-section navigation and scan timer applied.'
