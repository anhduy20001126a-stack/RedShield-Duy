$ErrorActionPreference = 'Stop'

function Replace-Once([string]$Text, [string]$Old, [string]$New, [string]$Label) {
    if (-not $Text.Contains($Old)) { throw "Không tìm thấy điểm cập nhật: $Label" }
    return $Text.Replace($Old, $New)
}

function New-XamlNode([System.Xml.XmlDocument]$Document, [string]$Markup) {
    $fragment = [System.Xml.XmlDocument]::new()
    $fragment.PreserveWhitespace = $false
    $fragment.LoadXml($Markup)
    return $Document.ImportNode($fragment.DocumentElement, $true)
}

function Replace-NamedNode([System.Xml.XmlDocument]$Document, [System.Xml.XmlNamespaceManager]$Namespaces, [string]$Name, [string]$Markup) {
    $oldNode = $Document.SelectSingleNode("//*[@x:Name='$Name']", $Namespaces)
    if ($null -eq $oldNode) { throw "Không tìm thấy giao diện cần thay: $Name" }
    $newNode = New-XamlNode $Document $Markup
    [void]$oldNode.ParentNode.ReplaceChild($newNode, $oldNode)
}

function Set-StyleValue([System.Xml.XmlNode]$Resources, [string]$Key, [string]$Property, [string]$Value, [System.Xml.XmlNamespaceManager]$Namespaces) {
    $style = $Resources.SelectSingleNode("./*[local-name()='Style' and @x:Key='$Key']", $Namespaces)
    if ($null -eq $style) { throw "Không tìm thấy Style: $Key" }
    $setter = $style.SelectSingleNode("./*[local-name()='Setter' and @Property='$Property']")
    if ($null -eq $setter) { throw "Style $Key thiếu Setter $Property" }
    $setter.SetAttribute('Value', $Value)
}

$mainPath = '.\Wpf\MainWindow.xaml'
$appPath = '.\Wpf\App.xaml'
$codePath = '.\Wpf\MainWindow.xaml.cs'
$aiPath = '.\Wpf\AiDefenseWindow.cs'
$pcPath = '.\Wpf\PcCenterWindow.cs'

# --- Main scan workspace: simple two-pane composition, scan scope at left and primary action at right. ---
$mainXml = [System.Xml.XmlDocument]::new()
$mainXml.PreserveWhitespace = $false
$mainXml.Load((Resolve-Path $mainPath))
$ns = [System.Xml.XmlNamespaceManager]::new($mainXml.NameTable)
$ns.AddNamespace('x', 'http://schemas.microsoft.com/winfx/2006/xaml')

$scanPage = @'
<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
      xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
      x:Name="ScanPage" Visibility="Visible">
 <Grid Margin="18,14,18,12">
  <Grid.ColumnDefinitions><ColumnDefinition Width="1.18*"/><ColumnDefinition Width="0.82*"/></Grid.ColumnDefinitions>
  <Grid Grid.Column="0" Margin="0,0,18,0">
   <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
   <TextBlock x:Name="ScanStatus" Visibility="Collapsed" Text="Sẵn sàng"/>
   <StackPanel Grid.Row="0" Margin="1,0,0,10">
    <TextBlock Text="KHU VỰC QUÉT" FontSize="12" FontWeight="Bold" Foreground="#30363A"/>
    <TextBlock Text="Chọn phạm vi kiểm tra phù hợp với nhu cầu của bạn." FontSize="10" Foreground="#747C82" Margin="0,3,0,0"/>
   </StackPanel>
   <StackPanel x:Name="ScanModePanel" Grid.Row="1">
    <RadioButton x:Name="ScanQuickOption" GroupName="ScanMode" IsChecked="True" Style="{StaticResource ScanModeRadio}" Margin="0,0,0,6">
     <Grid>
      <Grid.ColumnDefinitions><ColumnDefinition Width="30"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
      <TextBlock Text="◉" FontSize="20" Foreground="#C91E3A" VerticalAlignment="Center" HorizontalAlignment="Center"/>
      <StackPanel Grid.Column="1" VerticalAlignment="Center">
       <TextBlock Text="Quét nhanh" FontSize="12" FontWeight="Bold" Foreground="#30363A"/>
       <TextBlock Text="Kiểm tra các khu vực Windows thường bị mã độc tác động." FontSize="10" Foreground="#727A80" Margin="0,2,0,0" TextWrapping="Wrap"/>
      </StackPanel>
     </Grid>
    </RadioButton>
    <RadioButton x:Name="ScanFullOption" GroupName="ScanMode" Style="{StaticResource ScanModeRadio}" Margin="0,0,0,6">
     <Grid>
      <Grid.ColumnDefinitions><ColumnDefinition Width="30"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
      <TextBlock Text="▣" FontSize="19" Foreground="#C91E3A" VerticalAlignment="Center" HorizontalAlignment="Center"/>
      <StackPanel Grid.Column="1" VerticalAlignment="Center">
       <TextBlock Text="Toàn bộ máy" FontSize="12" FontWeight="Bold" Foreground="#30363A"/>
       <TextBlock Text="Kiểm tra toàn bộ hệ thống; có thể mất nhiều thời gian." FontSize="10" Foreground="#727A80" Margin="0,2,0,0" TextWrapping="Wrap"/>
      </StackPanel>
     </Grid>
    </RadioButton>
    <RadioButton x:Name="ScanCustomOption" GroupName="ScanMode" Style="{StaticResource ScanModeRadio}" Margin="0,0,0,0">
     <Grid>
      <Grid.ColumnDefinitions><ColumnDefinition Width="30"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
      <TextBlock Text="⌕" FontSize="23" Foreground="#C91E3A" VerticalAlignment="Center" HorizontalAlignment="Center"/>
      <StackPanel Grid.Column="1" VerticalAlignment="Center">
       <TextBlock Text="Chọn tệp hoặc thư mục" FontSize="12" FontWeight="Bold" Foreground="#30363A"/>
       <TextBlock Text="Chỉ quét những vị trí bạn chỉ định." FontSize="10" Foreground="#727A80" Margin="0,2,0,0"/>
      </StackPanel>
     </Grid>
    </RadioButton>
   </StackPanel>
   <Border x:Name="ScanTargetPickerPanel" Grid.Row="2" BorderBrush="#D9DDE0" BorderThickness="1" Background="#FBFBFB" CornerRadius="4" Padding="10" Margin="0,10,0,0">
    <StackPanel>
     <Grid Margin="0,0,0,7">
      <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
      <TextBlock Text="DANH SÁCH VỊ TRÍ" FontSize="9" FontWeight="Bold" Foreground="#727A80" VerticalAlignment="Center"/>
      <TextBlock Grid.Column="1" Text="Tệp / thư mục" FontSize="9" Foreground="#90979B" VerticalAlignment="Center"/>
     </Grid>
     <ListBox x:Name="SelectedTargets" Height="58" BorderBrush="#E3E6E8" BorderThickness="1" Background="#FFFFFF" FontSize="10" ScrollViewer.VerticalScrollBarVisibility="Auto" ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
     <WrapPanel Margin="0,7,0,0">
      <Button Style="{StaticResource SecondaryButton}" Click="SelectFolder_Click" Margin="0,0,6,0" Padding="9,4" MinHeight="27">Chọn thư mục</Button>
      <Button Style="{StaticResource SecondaryButton}" Click="SelectFiles_Click" Margin="0,0,6,0" Padding="9,4" MinHeight="27">Chọn tệp</Button>
      <Button Style="{StaticResource SecondaryButton}" Click="ClearTargets_Click" Padding="9,4" MinHeight="27">Xóa danh sách</Button>
     </WrapPanel>
    </StackPanel>
   </Border>
   <Grid Grid.Row="3" VerticalAlignment="Bottom" Margin="0,10,0,0">
    <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
    <StackPanel VerticalAlignment="Center">
     <TextBlock Text="CẤU HÌNH QUÉT" FontSize="9" FontWeight="Bold" Foreground="#858C91"/>
     <TextBlock Text="Thiết lập và công cụ bảo vệ bổ sung." FontSize="10" Foreground="#737B81" Margin="0,3,0,0"/>
    </StackPanel>
    <Button Grid.Column="1" Style="{StaticResource SecondaryButton}" Tag="Advanced" Click="BottomNav_Click" Padding="11,6" MinHeight="30">Cấu hình nâng cao  ›</Button>
   </Grid>
  </Grid>
  <StackPanel Grid.Column="1" Margin="8,0,2,0" VerticalAlignment="Center">
   <TextBlock Text="RED SHIELD SECURITY" FontSize="10" FontWeight="Bold" Foreground="#737B81" HorizontalAlignment="Center" Margin="0,0,0,9"/>
   <Grid Width="154" Height="154" HorizontalAlignment="Center">
    <Ellipse Fill="#F7F0F2" Stroke="#E7D7DB" StrokeThickness="1"/>
    <Ellipse Margin="7" Fill="#FFFFFF" Stroke="#E7E9EA" StrokeThickness="1"/>
    <Button x:Name="ScanStartButton" Width="138" Height="138" Style="{StaticResource ScanCircleButton}" Click="StartSelectedScanMode_Click" Content="QUÉT"/>
    <Button x:Name="CancelScanButton" Width="138" Height="138" Style="{StaticResource ScanCircleButton}" Background="#A91531" Click="CancelScan_Click" Content="DỪNG" IsEnabled="False" Visibility="Collapsed"/>
   </Grid>
   <TextBlock Text="Bảo vệ máy tính theo cách an toàn" FontSize="12" FontWeight="SemiBold" Foreground="#C91E3A" HorizontalAlignment="Center" Margin="0,10,0,3"/>
   <TextBlock Text="Microsoft Defender thực hiện quét nội dung và xử lý theo chính sách bảo vệ Windows." FontSize="10" Foreground="#737B81" TextAlignment="Center" TextWrapping="Wrap" HorizontalAlignment="Center" Margin="8,0,8,13"/>
   <Border BorderBrush="#D9DDE0" BorderThickness="1" Background="#FFFFFF" CornerRadius="4" Padding="11">
    <StackPanel>
     <Grid Margin="0,0,0,7">
      <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
      <TextBlock Text="TÌNH TRẠNG QUÉT" FontSize="9" FontWeight="Bold" Foreground="#747C82" VerticalAlignment="Center"/>
      <TextBlock x:Name="ScanElapsedText" Grid.Column="1" Text="00:00:00" FontSize="11" FontWeight="Bold" Foreground="#30363A" VerticalAlignment="Center"/>
     </Grid>
     <TextBlock Text="ĐANG KIỂM TRA" FontSize="9" FontWeight="Bold" Foreground="#92999D"/>
     <TextBlock x:Name="ScanTargetText" Text="Chưa có tác vụ. Chọn phạm vi quét rồi nhấn QUÉT." FontSize="10" Foreground="#4E565B" TextWrapping="Wrap" Margin="0,3,0,7" MinHeight="30"/>
     <ProgressBar x:Name="ScanProgress" Height="7" Minimum="0" Maximum="100" Value="0" IsIndeterminate="False" Foreground="#C91E3A" Background="#E4E6E7" BorderThickness="0" Margin="0,0,0,7"/>
     <TextBlock x:Name="ScanProgressText" Text="Sẵn sàng. Chưa có kết quả quét." FontSize="9" Foreground="#747C82" TextWrapping="Wrap" Margin="0,0,0,7"/>
     <Grid>
      <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
      <StackPanel Grid.Column="0" Margin="0,0,5,0">
       <TextBlock Text="PHẠM VI" FontSize="8" FontWeight="Bold" Foreground="#92999D"/>
       <TextBlock x:Name="ScanScopeText" Text="Chưa chạy" FontSize="10" FontWeight="SemiBold" Foreground="#30363A" Margin="0,2,0,0" TextWrapping="Wrap"/>
      </StackPanel>
      <StackPanel Grid.Column="1" Margin="4,0">
       <TextBlock Text="MÃ KẾT QUẢ" FontSize="8" FontWeight="Bold" Foreground="#92999D"/>
       <TextBlock x:Name="ScanExitCodeText" Text="—" FontSize="10" FontWeight="SemiBold" Foreground="#30363A" Margin="0,2,0,0"/>
      </StackPanel>
      <StackPanel Grid.Column="2" Margin="5,0,0,0">
       <TextBlock Text="XỬ LÝ" FontSize="8" FontWeight="Bold" Foreground="#92999D"/>
       <TextBlock x:Name="ScanProtectionText" Text="Theo Defender" FontSize="10" FontWeight="SemiBold" Foreground="#30363A" Margin="0,2,0,0" TextWrapping="Wrap"/>
      </StackPanel>
     </Grid>
     <TextBlock x:Name="ScanResultSummaryText" Text="Kết quả lần quét sẽ hiển thị tại đây." FontSize="9" Foreground="#697176" TextWrapping="Wrap" Margin="0,7,0,0"/>
    </StackPanel>
   </Border>
  </StackPanel>
 </Grid>
</Grid>
'@

$activityPage = @'
<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
      xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
      x:Name="ActivityPage" Visibility="Collapsed">
 <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
 <StackPanel Grid.Row="0" Margin="1,0,0,10">
  <TextBlock Text="NHẬT KÝ" FontSize="12" FontWeight="Bold" Foreground="#30363A"/>
  <TextBlock Text="Theo dõi hoạt động, kết quả quét và lịch sử các lần kiểm tra." FontSize="10" Foreground="#747C82" Margin="0,3,0,0"/>
 </StackPanel>
 <Grid Grid.Row="1">
  <Grid.ColumnDefinitions><ColumnDefinition Width="1.12*"/><ColumnDefinition Width="0.88*"/></Grid.ColumnDefinitions>
  <Border Grid.Column="0" BorderBrush="#D9DDE0" BorderThickness="1" Background="#FFFFFF" CornerRadius="4" Padding="9" Margin="0,0,7,0">
   <DockPanel LastChildFill="True">
    <TextBlock DockPanel.Dock="Top" Text="HOẠT ĐỘNG GẦN ĐÂY" FontSize="9" FontWeight="Bold" Foreground="#747C82" Margin="1,0,0,7"/>
    <ListBox x:Name="ActivityLog" BorderThickness="0" Background="Transparent" ScrollViewer.HorizontalScrollBarVisibility="Disabled" ScrollViewer.VerticalScrollBarVisibility="Auto"/>
   </DockPanel>
  </Border>
  <Grid Grid.Column="1" Margin="7,0,0,0">
   <Grid.RowDefinitions><RowDefinition Height="*"/><RowDefinition Height="*"/></Grid.RowDefinitions>
   <Border Grid.Row="0" BorderBrush="#D9DDE0" BorderThickness="1" Background="#FFFFFF" CornerRadius="4" Padding="9" Margin="0,0,0,5">
    <DockPanel LastChildFill="True">
     <TextBlock DockPanel.Dock="Top" Text="KẾT QUẢ QUÉT" FontSize="9" FontWeight="Bold" Foreground="#747C82" Margin="1,0,0,6"/>
     <ListBox x:Name="ScanResultsList" BorderThickness="0" Background="Transparent" FontSize="9" ScrollViewer.VerticalScrollBarVisibility="Auto" ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
    </DockPanel>
   </Border>
   <Border Grid.Row="1" BorderBrush="#D9DDE0" BorderThickness="1" Background="#FFFFFF" CornerRadius="4" Padding="9" Margin="0,5,0,0">
    <DockPanel LastChildFill="True">
     <TextBlock DockPanel.Dock="Top" Text="CÁC LẦN QUÉT GẦN ĐÂY" FontSize="9" FontWeight="Bold" Foreground="#747C82" Margin="1,0,0,6"/>
     <ListBox x:Name="ScanHistoryList" BorderThickness="0" Background="Transparent" FontSize="9" ScrollViewer.VerticalScrollBarVisibility="Auto" ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
    </DockPanel>
   </Border>
  </Grid>
 </Grid>
</Grid>
'@

$advancedPage = @'
<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
      xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
      x:Name="AdvancedPage" Visibility="Collapsed">
 <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
 <StackPanel Grid.Row="0" Margin="1,0,0,10">
  <TextBlock Text="NÂNG CAO" FontSize="12" FontWeight="Bold" Foreground="#30363A"/>
  <TextBlock Text="Các công cụ bảo vệ và quản lý hệ thống của RED SHIELD." FontSize="10" Foreground="#747C82" Margin="0,3,0,0"/>
 </StackPanel>
 <UniformGrid Grid.Row="1" Columns="2" Rows="3">
  <Border Style="{StaticResource Card}" Margin="0,0,6,6" Padding="10">
   <Grid><Grid.ColumnDefinitions><ColumnDefinition Width="34"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
    <TextBlock Text="▤" FontSize="23" Foreground="#C91E3A" VerticalAlignment="Top"/>
    <StackPanel Grid.Column="1"><TextBlock Text="Office &amp; Macro" FontSize="12" FontWeight="Bold"/><TextBlock Text="Phân tích cấu trúc tài liệu, quét bằng Defender và tạo bản sao không macro." FontSize="9" Foreground="#747C82" TextWrapping="Wrap" Margin="0,3,0,6"/><Button Style="{StaticResource PrimaryButton}" HorizontalAlignment="Left" Padding="10,4" MinHeight="27" Click="GoOffice_Click">Mở công cụ</Button></StackPanel>
   </Grid>
  </Border>
  <Border Style="{StaticResource Card}" Margin="6,0,0,6" Padding="10">
   <Grid><Grid.ColumnDefinitions><ColumnDefinition Width="34"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
    <TextBlock Text="⛨" FontSize="23" Foreground="#C91E3A" VerticalAlignment="Top"/>
    <StackPanel Grid.Column="1"><TextBlock Text="Bảo vệ Windows" FontSize="12" FontWeight="Bold"/><TextBlock Text="Kiểm tra trạng thái Microsoft Defender, Firewall và các khuyến nghị." FontSize="9" Foreground="#747C82" TextWrapping="Wrap" Margin="0,3,0,6"/><Button Style="{StaticResource PrimaryButton}" HorizontalAlignment="Left" Padding="10,4" MinHeight="27" Click="GoSecurity_Click">Kiểm tra</Button></StackPanel>
   </Grid>
  </Border>
  <Border Style="{StaticResource Card}" Margin="0,0,6,6" Padding="10">
   <Grid><Grid.ColumnDefinitions><ColumnDefinition Width="34"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
    <TextBlock Text="▣" FontSize="23" Foreground="#C91E3A" VerticalAlignment="Top"/>
    <StackPanel Grid.Column="1"><TextBlock Text="Khu cách ly" FontSize="12" FontWeight="Bold"/><TextBlock Text="Quản lý tệp bạn chủ động đưa vào kho cách ly của RED SHIELD." FontSize="9" Foreground="#747C82" TextWrapping="Wrap" Margin="0,3,0,6"/><Button Style="{StaticResource PrimaryButton}" HorizontalAlignment="Left" Padding="10,4" MinHeight="27" Click="GoQuarantine_Click">Mở khu cách ly</Button></StackPanel>
   </Grid>
  </Border>
  <Border Style="{StaticResource Card}" Margin="6,0,0,6" Padding="10">
   <Grid><Grid.ColumnDefinitions><ColumnDefinition Width="34"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
    <TextBlock Text="✦" FontSize="23" Foreground="#C91E3A" VerticalAlignment="Top"/>
    <StackPanel Grid.Column="1"><TextBlock Text="AI Defense" FontSize="12" FontWeight="Bold"/><TextBlock Text="Phân tích tệp bằng heuristic, xem bằng chứng và trợ lý AI tùy chọn." FontSize="9" Foreground="#747C82" TextWrapping="Wrap" Margin="0,3,0,6"/><Button Style="{StaticResource SecondaryButton}" HorizontalAlignment="Left" Padding="10,4" MinHeight="27" Click="OpenAiDefense_Click">Mở AI Defense</Button></StackPanel>
   </Grid>
  </Border>
  <Border Style="{StaticResource Card}" Margin="0,0,6,0" Padding="10">
   <Grid><Grid.ColumnDefinitions><ColumnDefinition Width="34"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
    <TextBlock Text="▥" FontSize="23" Foreground="#C91E3A" VerticalAlignment="Top"/>
    <StackPanel Grid.Column="1"><TextBlock Text="Trung tâm PC" FontSize="12" FontWeight="Bold"/><TextBlock Text="Thông tin phần cứng, PC Health, thời gian sử dụng và dọn cache." FontSize="9" Foreground="#747C82" TextWrapping="Wrap" Margin="0,3,0,6"/><Button Style="{StaticResource SecondaryButton}" HorizontalAlignment="Left" Padding="10,4" MinHeight="27" Click="OpenPcCenter_Click">Mở PC Center</Button></StackPanel>
   </Grid>
  </Border>
  <Border Style="{StaticResource Card}" Margin="6,0,0,0" Padding="10">
   <Grid><Grid.ColumnDefinitions><ColumnDefinition Width="34"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
    <TextBlock Text="⌂" FontSize="23" Foreground="#C91E3A" VerticalAlignment="Top"/>
    <StackPanel Grid.Column="1"><TextBlock Text="Tổng quan" FontSize="12" FontWeight="Bold"/><TextBlock Text="Xem trạng thái chung và các thao tác bảo vệ chính." FontSize="9" Foreground="#747C82" TextWrapping="Wrap" Margin="0,3,0,6"/><Button Style="{StaticResource SecondaryButton}" HorizontalAlignment="Left" Padding="10,4" MinHeight="27" Click="GoDashboard_Click">Mở tổng quan</Button></StackPanel>
   </Grid>
  </Border>
 </UniformGrid>
</Grid>
'@

Replace-NamedNode $mainXml $ns 'ScanPage' $scanPage
Replace-NamedNode $mainXml $ns 'ActivityPage' $activityPage
Replace-NamedNode $mainXml $ns 'AdvancedPage' $advancedPage

# Compact title/header and navigation proportions; keep the native Windows title bar.
$window = $mainXml.DocumentElement
$window.SetAttribute('Title', 'RED SHIELD 3.7.0 · Internet Security')
$window.SetAttribute('Width', '1000')
$window.SetAttribute('Height', '660')
$window.SetAttribute('MinWidth', '860')
$window.SetAttribute('MinHeight', '560')
$window.SetAttribute('Background', '#ECEEEF')

$appShell = $mainXml.SelectSingleNode("//*[@x:Name='AppShell']", $ns)
$rows = $appShell.SelectSingleNode("./*[local-name()='Grid.RowDefinitions']")
$rowValues = @('60', '*', '64', '22')
for ($index = 0; $index -lt [Math]::Min($rows.ChildNodes.Count, $rowValues.Count); $index++) {
    $rows.ChildNodes[$index].SetAttribute('Height', $rowValues[$index])
}

$licenseBanner = $mainXml.SelectSingleNode("//*[@x:Name='HeaderLicenseBanner']", $ns)
$oldHeader = $licenseBanner.ParentNode.ParentNode
$headerMarkup = @'
<Border xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Grid.Row="0" Background="#646B70" BorderBrush="#53595D" BorderThickness="0,0,0,1">
 <Grid Margin="14,0">
  <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
  <StackPanel Orientation="Horizontal" VerticalAlignment="Center" Margin="0,0,12,0">
   <Border Width="37" Height="39" Background="#C91E3A" CornerRadius="4" Padding="1">
    <Grid><Path Data="M18,1 L34,7 L34,20 C34,28 27,35 18,39 C9,35 2,28 2,20 L2,7 Z" Fill="#FFFFFF"/><Path Data="M16,9 L20,9 L20,15 L27,15 L27,19 L20,19 L20,28 L16,28 L16,19 L9,19 L9,15 L16,15 Z" Fill="#C91E3A"/></Grid>
   </Border>
   <StackPanel VerticalAlignment="Center" Margin="9,0,0,0">
    <TextBlock Text="RED SHIELD" FontSize="20" FontWeight="ExtraBold" Foreground="#FFFFFF"/>
    <TextBlock Text="INTERNET SECURITY" FontSize="8" FontWeight="Bold" Foreground="#E4E7E8" Margin="1,1,0,0"/>
   </StackPanel>
  </StackPanel>
  <Border x:Name="HeaderLicenseBanner" Grid.Column="1" Height="32" VerticalAlignment="Center" Background="#B51F35" BorderBrush="#D98290" BorderThickness="1" CornerRadius="4" Margin="10,0,10,0" Padding="10,0">
   <Grid><Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
    <TextBlock Text="!" FontSize="15" FontWeight="Bold" Foreground="#FFFFFF" VerticalAlignment="Center" Margin="0,0,7,0"/>
    <TextBlock x:Name="HeaderLicenseStatusText" Grid.Column="1" Text="Đang kiểm tra bản quyền..." FontSize="10" FontWeight="Bold" Foreground="#FFFFFF" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
   </Grid>
  </Border>
  <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center" HorizontalAlignment="Right">
   <Button Style="{StaticResource HeaderLinkButton}" Tag="Advanced" Click="BottomNav_Click" Margin="0,0,5,0">CÔNG CỤ</Button>
   <Button Style="{StaticResource HeaderLinkButton}" Tag="Help" Click="BottomNav_Click">TRỢ GIÚP</Button>
  </StackPanel>
 </Grid>
</Border>
'@
$newHeader = New-XamlNode $mainXml $headerMarkup
[void]$oldHeader.ParentNode.ReplaceChild($newHeader, $oldHeader)

$navNode = $mainXml.SelectSingleNode("//*[@x:Name='BottomNavigation']", $ns)
$oldNav = $navNode.ParentNode
$navMarkup = @'
<Border xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Grid.Row="2" Background="#4D5357" BorderBrush="#3F4549" BorderThickness="0,1,0,0">
 <UniformGrid x:Name="BottomNavigation" Columns="5" Margin="9,3">
  <Button Style="{StaticResource BottomNavButton}" Tag="Scan" Click="BottomNav_Click"><StackPanel><TextBlock Text="&#xE721;" FontFamily="Segoe MDL2 Assets" FontSize="21" HorizontalAlignment="Center"/><TextBlock Text="Quét" FontSize="10" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,2,0,0"/></StackPanel></Button>
  <Button Style="{StaticResource BottomNavButton}" Tag="Advanced" Click="BottomNav_Click"><StackPanel><TextBlock Text="&#xE713;" FontFamily="Segoe MDL2 Assets" FontSize="21" HorizontalAlignment="Center"/><TextBlock Text="Nâng cao" FontSize="10" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,2,0,0"/></StackPanel></Button>
  <Button Style="{StaticResource BottomNavButton}" Tag="Activity" Click="BottomNav_Click"><StackPanel><TextBlock Text="&#xE81C;" FontFamily="Segoe MDL2 Assets" FontSize="21" HorizontalAlignment="Center"/><TextBlock Text="Nhật ký" FontSize="10" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,2,0,0"/></StackPanel></Button>
  <Button Style="{StaticResource BottomNavButton}" Tag="License" Click="BottomNav_Click"><StackPanel><TextBlock Text="&#xE8D7;" FontFamily="Segoe MDL2 Assets" FontSize="21" HorizontalAlignment="Center"/><TextBlock Text="Bản quyền" FontSize="10" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,2,0,0"/></StackPanel></Button>
  <Button Style="{StaticResource BottomNavButton}" Tag="Help" Click="BottomNav_Click"><StackPanel><TextBlock Text="&#xE897;" FontFamily="Segoe MDL2 Assets" FontSize="21" HorizontalAlignment="Center"/><TextBlock Text="Trợ giúp" FontSize="10" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,2,0,0"/></StackPanel></Button>
 </UniformGrid>
</Border>
'@
$newNav = New-XamlNode $mainXml $navMarkup
[void]$oldNav.ParentNode.ReplaceChild($newNav, $oldNav)

$footerOld = $null
foreach ($child in $appShell.ChildNodes) {
    if ($child.NodeType -eq [System.Xml.XmlNodeType]::Element -and $child.GetAttribute('Grid.Row') -eq '3') {
        $footerOld = $child
        break
    }
}
if ($null -eq $footerOld) { throw 'Không tìm thấy thanh trạng thái cuối cửa sổ.' }
$footerMarkup = @'
<Border xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        Grid.Row="3" Background="#E6E8E9" BorderBrush="#D4D8DA" BorderThickness="0,1,0,0" Padding="12,0">
 <Grid><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
  <TextBlock Text="RED SHIELD 3.7.0  ·  Engine quét mã độc: Microsoft Defender" FontSize="9" Foreground="#667076" VerticalAlignment="Center"/>
  <TextBlock Grid.Column="1" Text="WINDOWS x64" FontSize="9" FontWeight="Bold" Foreground="#667076" VerticalAlignment="Center"/>
 </Grid>
</Border>
'@
$newFooter = New-XamlNode $mainXml $footerMarkup
[void]$footerOld.ParentNode.ReplaceChild($newFooter, $footerOld)

$pageHost = $mainXml.SelectSingleNode("//*[@x:Name='PageHost']", $ns)
$pageHost.ParentNode.SetAttribute('Padding', '16,12')

# Keep secondary workspaces aligned to a tighter type hierarchy.
$mainText = $mainXml.OuterXml
$mainText = $mainText.Replace('FontSize="23"', 'FontSize="18"')
$mainText = $mainText.Replace('FontSize="21"', 'FontSize="17"')
$mainText = $mainText.Replace('FontSize="28"', 'FontSize="20"')
$mainText = $mainText.Replace('Margin="0,0,0,20"', 'Margin="0,0,0,12"')
Set-Content -Path $mainPath -Value $mainText -Encoding utf8
[xml]$null = Get-Content -Raw $mainPath

# --- Shared visual system: compact Segoe UI, precise borders and red active states. ---
$appXml = [System.Xml.XmlDocument]::new()
$appXml.PreserveWhitespace = $false
$appXml.Load((Resolve-Path $appPath))
$appNs = [System.Xml.XmlNamespaceManager]::new($appXml.NameTable)
$appNs.AddNamespace('x', 'http://schemas.microsoft.com/winfx/2006/xaml')
$resources = $appXml.SelectSingleNode("/*[local-name()='Application']/*[local-name()='Application.Resources']")

Set-StyleValue $resources 'BottomNavButton' 'MinHeight' '58' $appNs
Set-StyleValue $resources 'BottomNavButton' 'Padding' '6,3' $appNs
Set-StyleValue $resources 'BottomNavButton' 'Background' '#4D5357' $appNs
Set-StyleValue $resources 'BottomNavButton' 'BorderBrush' '#4D5357' $appNs
Set-StyleValue $resources 'PrimaryButton' 'MinHeight' '29' $appNs
Set-StyleValue $resources 'PrimaryButton' 'Padding' '10,5' $appNs
Set-StyleValue $resources 'SecondaryButton' 'MinHeight' '29' $appNs
Set-StyleValue $resources 'SecondaryButton' 'Padding' '10,5' $appNs
Set-StyleValue $resources 'ScanCircleButton' 'Width' '136' $appNs
Set-StyleValue $resources 'ScanCircleButton' 'Height' '136' $appNs
Set-StyleValue $resources 'ScanCircleButton' 'FontSize' '18' $appNs
$circleStyle = $resources.SelectSingleNode("./*[local-name()='Style' and @x:Key='ScanCircleButton']", $appNs)
$circleBorder = $circleStyle.SelectSingleNode(".//*[@x:Name='ScanCircleBd']", $appNs)
if ($null -eq $circleBorder) { throw 'Không tìm thấy vòng tròn nút quét trong Style.' }
$circleBorder.SetAttribute('Width', '130')
$circleBorder.SetAttribute('Height', '130')
$circleBorder.SetAttribute('CornerRadius', '65')

$scanRadioStyle = @'
<Style xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
       xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
       x:Key="ScanModeRadio" TargetType="{x:Type RadioButton}">
 <Setter Property="Foreground" Value="#30363A"/>
 <Setter Property="FontFamily" Value="Segoe UI"/>
 <Setter Property="FontSize" Value="11"/>
 <Setter Property="Padding" Value="10,8"/>
 <Setter Property="Cursor" Value="Hand"/>
 <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
 <Setter Property="VerticalContentAlignment" Value="Center"/>
 <Setter Property="Template">
  <Setter.Value>
   <ControlTemplate TargetType="{x:Type RadioButton}">
    <Border x:Name="ModeBorder" Background="#FFFFFF" BorderBrush="#D9DDE0" BorderThickness="1" CornerRadius="4" Padding="{TemplateBinding Padding}">
     <Grid>
      <Grid.ColumnDefinitions><ColumnDefinition Width="18"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
      <Grid Width="13" Height="13" VerticalAlignment="Center">
       <Ellipse x:Name="ModeOuter" Fill="#FFFFFF" Stroke="#8A9297" StrokeThickness="1.2"/>
       <Ellipse x:Name="ModeInner" Width="6" Height="6" Fill="#C91E3A" Visibility="Collapsed"/>
      </Grid>
      <ContentPresenter Grid.Column="1" VerticalAlignment="Center" HorizontalAlignment="Stretch"/>
     </Grid>
    </Border>
    <ControlTemplate.Triggers>
     <Trigger Property="IsChecked" Value="True">
      <Setter TargetName="ModeBorder" Property="Background" Value="#FFF8F9"/>
      <Setter TargetName="ModeBorder" Property="BorderBrush" Value="#C91E3A"/>
      <Setter TargetName="ModeOuter" Property="Stroke" Value="#C91E3A"/>
      <Setter TargetName="ModeInner" Property="Visibility" Value="Visible"/>
     </Trigger>
     <Trigger Property="IsMouseOver" Value="True">
      <Setter TargetName="ModeBorder" Property="BorderBrush" Value="#B9A1A6"/>
     </Trigger>
     <Trigger Property="IsEnabled" Value="False">
      <Setter TargetName="ModeBorder" Property="Opacity" Value=".5"/>
     </Trigger>
    </ControlTemplate.Triggers>
   </ControlTemplate>
  </Setter.Value>
 </Setter>
</Style>
'@
$headerButtonStyle = @'
<Style xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
       xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
       x:Key="HeaderLinkButton" TargetType="{x:Type Button}">
 <Setter Property="Background" Value="Transparent"/>
 <Setter Property="Foreground" Value="#FFFFFF"/>
 <Setter Property="BorderBrush" Value="#858B8F"/>
 <Setter Property="BorderThickness" Value="1"/>
 <Setter Property="Padding" Value="9,5"/>
 <Setter Property="MinHeight" Value="29"/>
 <Setter Property="FontSize" Value="9"/>
 <Setter Property="FontWeight" Value="Bold"/>
 <Setter Property="Cursor" Value="Hand"/>
 <Setter Property="Template">
  <Setter.Value>
   <ControlTemplate TargetType="{x:Type Button}">
    <Border x:Name="HeaderLinkBorder" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="3" Padding="{TemplateBinding Padding}">
     <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
    </Border>
    <ControlTemplate.Triggers>
     <Trigger Property="IsMouseOver" Value="True">
      <Setter TargetName="HeaderLinkBorder" Property="Background" Value="#555B5F"/>
      <Setter TargetName="HeaderLinkBorder" Property="BorderBrush" Value="#D8DCDE"/>
     </Trigger>
     <Trigger Property="IsPressed" Value="True"><Setter TargetName="HeaderLinkBorder" Property="Opacity" Value=".8"/></Trigger>
    </ControlTemplate.Triggers>
   </ControlTemplate>
  </Setter.Value>
 </Setter>
</Style>
'@
foreach ($styleMarkup in @($scanRadioStyle, $headerButtonStyle)) {
    $styleNode = New-XamlNode $appXml $styleMarkup
    $key = $styleNode.GetAttribute('Key', 'http://schemas.microsoft.com/winfx/2006/xaml')
    $existing = $resources.SelectSingleNode("./*[local-name()='Style' and @x:Key='$key']", $appNs)
    if ($null -ne $existing) { [void]$resources.ReplaceChild($styleNode, $existing) }
    else { [void]$resources.AppendChild($styleNode) }
}
$appXml.Save((Resolve-Path $appPath))
[xml]$null = Get-Content -Raw $appPath

# --- Scan controls: launch the selected mode, and make custom picks switch to custom mode. ---
$code = Get-Content -Raw $codePath
$code = $code.Replace('3.6.0', '3.7.0')
$showPageOld = '        if (_licenseGateReady && page != "License")'
$showPageNew = '        if (_licenseGateReady && page != "License" && page != "Scan" && page != "Help")'
if ($code.Contains($showPageOld)) {
    $code = Replace-Once $code $showPageOld $showPageNew 'cho phép xem trang Quét và Trợ giúp trước khi kích hoạt'
}
$licenseStartupOld = '        if (_licenseSnapshot?.IsActive != true) ShowPage("License");'
$licenseStartupNew = @'
        if (_licenseSnapshot?.IsActive != true)
        {
            AddLog("Chưa kích hoạt bản quyền. Có thể xem giao diện Quét; thao tác quét sẽ yêu cầu mã kích hoạt hợp lệ.");
            ShowPage("Scan");
        }
'@
if ($code.Contains($licenseStartupOld)) {
    $code = Replace-Once $code $licenseStartupOld $licenseStartupNew 'không chuyển trang chủ sang Bản quyền khi khởi động'
}
if (-not $code.Contains('private void StartSelectedScanMode_Click(')) {
    $modeHandler = @'
    private void StartSelectedScanMode_Click(object sender, RoutedEventArgs e)
    {
        if (ScanFullOption.IsChecked == true)
        {
            FullScan_Click(sender, e);
            return;
        }
        if (ScanCustomOption.IsChecked == true)
        {
            SelectedScan_Click(sender, e);
            return;
        }
        QuickScan_Click(sender, e);
    }

'@
    $marker = '    private async void QuickScan_Click(object sender, RoutedEventArgs e)'
    $code = Replace-Once $code $marker ($modeHandler + $marker) 'điều khiển nút quét theo phạm vi đã chọn'
}
$fullScanPattern = '(?s)(private async void FullScan_Click\(object sender, RoutedEventArgs e\)\s*\{\s*)ShowPage\("Scan"\);'
if ($code -notmatch $fullScanPattern) { throw 'Không tìm thấy sự kiện quét toàn bộ để kiểm tra giấy phép.' }
$code = [regex]::Replace($code, $fullScanPattern, '${1}if (!EnsureLicensed()) return;' + [Environment]::NewLine + '        ShowPage("Scan");', 1)
if (-not $code.Contains('ScanModePanel.IsEnabled = !busy;')) {
    $busyMarker = '        foreach (var button in FindVisualChildren<Button>(ScanPage)) button.IsEnabled = !busy;'
    $busyExtras = @'
        foreach (var button in FindVisualChildren<Button>(ScanPage)) button.IsEnabled = !busy;
        ScanModePanel.IsEnabled = !busy;
        ScanTargetPickerPanel.IsEnabled = !busy;
'@
    $code = Replace-Once $code $busyMarker ($busyExtras.TrimEnd()) 'khóa tùy chọn trong khi đang quét'
}
if (-not $code.Contains('ScanCustomOption.IsChecked = true;')) {
    $filesMarker = '        foreach (var path in dialog.FileNames) if (!_scanTargets.Contains(path)) _scanTargets.Add(path);'
    $code = Replace-Once $code $filesMarker ($filesMarker + [Environment]::NewLine + '        ScanCustomOption.IsChecked = true;') 'tự chọn chế độ tùy chỉnh khi thêm tệp'
    $folderMarker = '        if (!_scanTargets.Contains(dialog.FolderName)) _scanTargets.Add(dialog.FolderName);'
    $code = Replace-Once $code $folderMarker ($folderMarker + [Environment]::NewLine + '        ScanCustomOption.IsChecked = true;') 'tự chọn chế độ tùy chỉnh khi thêm thư mục'
    $clearMarker = '        _scanTargets.Clear();'
    $code = Replace-Once $code $clearMarker ($clearMarker + [Environment]::NewLine + '        ScanQuickOption.IsChecked = true;') 'đặt lại chế độ nhanh khi xóa danh sách'
}
Set-Content -Path $codePath -Value $code -Encoding utf8

# Version alignment across the two secondary workspaces and the Windows build project.
foreach ($path in @($aiPath, $pcPath)) {
    if (Test-Path $path) {
        $value = Get-Content -Raw $path
        $value = $value.Replace('3.6.0', '3.7.0')
        Set-Content -Path $path -Value $value -Encoding utf8
    }
}
$projectPath = '.\Wpf\RedShield.Desktop.csproj'
if (Test-Path $projectPath) {
    $project = Get-Content -Raw $projectPath
    $project = $project.Replace('3.6.0', '3.7.0')
    Set-Content -Path $projectPath -Value $project -Encoding utf8
}
$buildPath = '.\build.ps1'
$build = Get-Content -Raw $buildPath
$build = $build.Replace('3.6.0', '3.7.0')
Set-Content -Path $buildPath -Value $build -Encoding utf8
$installerPath = '.\Installer\RedShield.iss'
$installer = Get-Content -Raw $installerPath
$installer = $installer.Replace('3.6.0', '3.7.0')
Set-Content -Path $installerPath -Value $installer -Encoding utf8

# Final structural checks before the formal validation script runs.
[xml]$null = Get-Content -Raw $mainPath
[xml]$null = Get-Content -Raw $appPath
$finalMain = Get-Content -Raw $mainPath
$finalCode = Get-Content -Raw $codePath
foreach ($expected in @(
    'RED SHIELD 3.7.0',
    'KHU VỰC QUÉT',
    'Toàn bộ máy',
    'Chọn tệp hoặc thư mục',
    'HeaderLicenseStatusText',
    'BottomNavigation',
    'ScanQuickOption',
    'ScanFullOption',
    'ScanCustomOption',
    'ScanStartButton',
    'CancelScanButton',
    'ScanResultsList',
    'ScanHistoryList'
)) {
    if (-not $finalMain.Contains($expected)) { throw "Giao diện 3.7 thiếu thành phần: $expected" }
}
foreach ($expected in @(
    'private void StartSelectedScanMode_Click(',
    'ScanCustomOption.IsChecked = true;',
    'ScanModePanel.IsEnabled = !busy;'
)) {
    if (-not $finalCode.Contains($expected)) { throw "Hành vi giao diện 3.7 thiếu thành phần: $expected" }
}
Write-Host 'RED SHIELD 3.7.0 precision scan layout applied: compact red main workspace, selectable scan modes, unified bottom navigation and dedicated scan history.'
