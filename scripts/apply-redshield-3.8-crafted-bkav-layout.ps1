$ErrorActionPreference = 'Stop'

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

function Set-StyleValue([System.Xml.XmlNode]$Resources, [string]$Key, [string]$Property, [string]$Value) {
    $style = $Resources.SelectSingleNode("./*[local-name()='Style' and @*[local-name()='Key']='$Key']")
    if ($null -eq $style) { throw "Không tìm thấy Style: $Key" }
    $setter = $style.SelectSingleNode("./*[local-name()='Setter' and @Property='$Property']")
    if ($null -eq $setter) { throw "Style $Key thiếu Setter $Property" }
    $setter.SetAttribute('Value', $Value)
}

function Replace-Style([System.Xml.XmlNode]$Resources, [System.Xml.XmlDocument]$Document, [string]$Key, [string]$Markup) {
    $newStyle = New-XamlNode $Document $Markup
    $xamlNamespace = 'http://schemas.microsoft.com/winfx/2006/xaml'
    $existing = $Resources.SelectSingleNode("./*[local-name()='Style' and @*[local-name()='Key']='$Key']")
    if ($null -eq $existing) { throw "Không tìm thấy Style cần thay: $Key" }
    [void]$Resources.ReplaceChild($newStyle, $existing)
}

$mainPath = '.\Wpf\MainWindow.xaml'
$appPath = '.\Wpf\App.xaml'
$codePath = '.\Wpf\MainWindow.xaml.cs'
$aiPath = '.\Wpf\AiDefenseWindow.cs'
$pcPath = '.\Wpf\PcCenterWindow.cs'

# A restrained, scan-first composition based on the information hierarchy used in Bkav's public scan-screen references.
# RED SHIELD keeps its own brand, red accent, labels, assets and Microsoft Defender engine.
$scanPage = @'
<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
      xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
      x:Name="ScanPage" Visibility="Visible">
 <Grid Margin="18,12,18,10">
  <Grid.ColumnDefinitions>
   <ColumnDefinition Width="1.14*"/>
   <ColumnDefinition Width="0.86*"/>
  </Grid.ColumnDefinitions>

  <Grid Grid.Column="0" Margin="0,0,22,0">
   <Grid.RowDefinitions>
    <RowDefinition Height="Auto"/>
    <RowDefinition Height="Auto"/>
    <RowDefinition Height="Auto"/>
    <RowDefinition Height="*"/>
   </Grid.RowDefinitions>
   <TextBlock x:Name="ScanStatus" Visibility="Collapsed" Text="Sẵn sàng"/>

   <StackPanel Grid.Row="0" Margin="1,0,0,8">
    <TextBlock Text="KHU VỰC QUÉT" FontSize="12" FontWeight="Bold" Foreground="#30363A"/>
    <TextBlock Text="Chọn phạm vi bạn muốn kiểm tra." FontSize="10" Foreground="#747C82" Margin="0,3,0,0"/>
   </StackPanel>

   <StackPanel x:Name="ScanModePanel" Grid.Row="1">
    <RadioButton x:Name="ScanQuickOption" GroupName="ScanMode" IsChecked="True"
                 Style="{StaticResource ScanModeRadio}" Checked="ScanMode_Changed">
     <StackPanel VerticalAlignment="Center">
      <TextBlock Text="Quét nhanh" FontSize="12" FontWeight="Bold" Foreground="#30363A"/>
      <TextBlock Text="Kiểm tra nhanh các khu vực thường bị mã độc tác động." FontSize="10" Foreground="#737B81" Margin="0,2,0,0"/>
     </StackPanel>
    </RadioButton>
    <RadioButton x:Name="ScanFullOption" GroupName="ScanMode"
                 Style="{StaticResource ScanModeRadio}" Checked="ScanMode_Changed">
     <StackPanel VerticalAlignment="Center">
      <TextBlock Text="Toàn bộ máy" FontSize="12" FontWeight="Bold" Foreground="#30363A"/>
      <TextBlock Text="Quét toàn bộ hệ thống bằng Microsoft Defender." FontSize="10" Foreground="#737B81" Margin="0,2,0,0"/>
     </StackPanel>
    </RadioButton>
    <RadioButton x:Name="ScanCustomOption" GroupName="ScanMode"
                 Style="{StaticResource ScanModeRadio}" Checked="ScanMode_Changed">
     <StackPanel VerticalAlignment="Center">
      <TextBlock Text="Chọn tệp hoặc thư mục" FontSize="12" FontWeight="Bold" Foreground="#30363A"/>
      <TextBlock Text="Chỉ kiểm tra những vị trí do bạn chỉ định." FontSize="10" Foreground="#737B81" Margin="0,2,0,0"/>
     </StackPanel>
    </RadioButton>
    <Border Background="#F7F8F8" BorderBrush="#E2E5E7" BorderThickness="0,1,0,0"
            Padding="9,8" Margin="0,8,0,0">
     <Grid>
      <Grid.ColumnDefinitions><ColumnDefinition Width="18"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
      <TextBlock Text="i" FontSize="12" FontWeight="Bold" Foreground="#C91E3A"
                 VerticalAlignment="Top" HorizontalAlignment="Center"/>
      <TextBlock x:Name="ScanModeHint" Grid.Column="1"
                 Text="Quét nhanh giúp kiểm tra các khu vực Windows thường gặp. Có thể chuyển sang Toàn bộ máy khi cần kiểm tra sâu hơn."
                 FontSize="10" Foreground="#626B70" TextWrapping="Wrap"/>
     </Grid>
    </Border>
   </StackPanel>

   <Border x:Name="ScanTargetPickerPanel" Grid.Row="2" Visibility="Collapsed"
           BorderBrush="#D9DDE0" BorderThickness="0,1,0,1"
           Background="#FAFAFA" Padding="9,8" Margin="0,8,0,0">
    <StackPanel>
     <Grid Margin="0,0,0,6">
      <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
      <TextBlock Text="VỊ TRÍ ĐÃ CHỌN" FontSize="9" FontWeight="Bold" Foreground="#687078"/>
      <TextBlock Grid.Column="1" Text="Tệp và thư mục" FontSize="9" Foreground="#92999D"/>
     </Grid>
     <ListBox x:Name="SelectedTargets" Height="58" BorderBrush="#E1E4E6"
              BorderThickness="1" Background="#FFFFFF" FontSize="10"
              ScrollViewer.VerticalScrollBarVisibility="Auto"
              ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
     <WrapPanel Margin="0,7,0,0">
      <Button Style="{StaticResource SecondaryButton}" Click="SelectFolder_Click"
              Margin="0,0,6,0" Padding="9,4" MinHeight="27">Chọn thư mục</Button>
      <Button Style="{StaticResource SecondaryButton}" Click="SelectFiles_Click"
              Margin="0,0,6,0" Padding="9,4" MinHeight="27">Chọn tệp</Button>
      <Button Style="{StaticResource SecondaryButton}" Click="ClearTargets_Click"
              Padding="9,4" MinHeight="27">Xóa danh sách</Button>
     </WrapPanel>
    </StackPanel>
   </Border>

   <Grid Grid.Row="3" Margin="0,10,0,0">
    <Grid.RowDefinitions><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
    <Border Grid.Row="0" BorderBrush="#E0E3E5" BorderThickness="0,1,0,0"
            Padding="0,13,0,12">
     <Grid VerticalAlignment="Center">
      <Grid.ColumnDefinitions><ColumnDefinition Width="1.1*"/><ColumnDefinition Width="0.9*"/></Grid.ColumnDefinitions>
      <StackPanel VerticalAlignment="Center" Margin="0,0,12,0">
       <TextBlock Text="CẦN HỖ TRỢ?" FontSize="10" FontWeight="Bold" Foreground="#30363A"/>
       <TextBlock Text="Chọn chế độ quét ở phía trên. Khi cần xem thao tác chi tiết, mở hướng dẫn sử dụng hoặc trạng thái Bảo mật Windows."
                  FontSize="10" Foreground="#737B81" TextWrapping="Wrap" Margin="0,4,0,0"/>
      </StackPanel>
      <WrapPanel Grid.Column="1" VerticalAlignment="Center" HorizontalAlignment="Right">
       <Button Style="{StaticResource HeaderLinkButton}" Tag="Help" Click="BottomNav_Click"
               Foreground="#A91531" Padding="7,5">HƯỚNG DẪN  ›</Button>
       <Button Style="{StaticResource HeaderLinkButton}" Click="GoSecurity_Click"
               Foreground="#596168" Padding="7,5">BẢO MẬT WINDOWS</Button>
      </WrapPanel>
     </Grid>
    </Border>
    <Border Grid.Row="1" BorderBrush="#E0E3E5" BorderThickness="0,1,0,0"
            Padding="0,9,0,0">
     <Grid>
      <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
      <StackPanel VerticalAlignment="Center">
       <TextBlock Text="CẤU HÌNH QUÉT" FontSize="9" FontWeight="Bold" Foreground="#858C91"/>
       <TextBlock Text="Thiết lập và công cụ bảo vệ bổ sung." FontSize="10" Foreground="#737B81" Margin="0,3,0,0"/>
      </StackPanel>
      <Button Grid.Column="1" Style="{StaticResource HeaderLinkButton}" Tag="Advanced" Click="BottomNav_Click"
              Foreground="#A91531" Padding="8,5">CẤU HÌNH NÂNG CAO  ›</Button>
     </Grid>
    </Border>
   </Grid>
  </Grid>

  <StackPanel Grid.Column="1" Margin="8,0,2,0" VerticalAlignment="Center">
   <Grid Width="174" Height="174" HorizontalAlignment="Center">
    <Ellipse Fill="#F9EEF0" Stroke="#E9CDD2" StrokeThickness="1"/>
    <Ellipse Margin="7" Fill="#FFFFFF" Stroke="#E3E6E8" StrokeThickness="1"/>
    <Button x:Name="ScanStartButton" Width="158" Height="158"
            Style="{StaticResource ScanCircleButton}" Click="StartSelectedScanMode_Click">
     <TextBlock Text="QUÉT" Foreground="#FFFFFF" FontSize="18" FontWeight="Bold"/>
    </Button>
    <Button x:Name="CancelScanButton" Width="158" Height="158"
            Style="{StaticResource ScanCircleButton}" Background="#A91531"
            Click="CancelScan_Click" IsEnabled="False" Visibility="Collapsed">
     <TextBlock Text="DỪNG" Foreground="#FFFFFF" FontSize="18" FontWeight="Bold"/>
    </Button>
   </Grid>

   <TextBlock Text="Bảo vệ máy tính an toàn mỗi ngày"
              FontSize="12" FontWeight="SemiBold" Foreground="#C91E3A"
              HorizontalAlignment="Center" Margin="0,10,0,3"/>
   <TextBlock Text="Microsoft Defender thực hiện quét nội dung và áp dụng chính sách bảo vệ của Windows."
              FontSize="10" Foreground="#737B81" TextAlignment="Center"
              TextWrapping="Wrap" HorizontalAlignment="Center" Margin="10,0,10,12"/>

   <Border BorderBrush="#D9DDE0" BorderThickness="0,1,0,0" Padding="0,10,0,0">
    <StackPanel>
     <Grid Margin="0,0,0,6">
      <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
      <TextBlock Text="TRẠNG THÁI QUÉT" FontSize="9" FontWeight="Bold" Foreground="#747C82" VerticalAlignment="Center"/>
      <TextBlock x:Name="ScanElapsedText" Grid.Column="1" Text="00:00:00"
                 FontSize="11" FontWeight="Bold" Foreground="#30363A" VerticalAlignment="Center"/>
     </Grid>
     <TextBlock x:Name="ScanTargetText"
                Text="Sẵn sàng. Chọn phạm vi quét rồi nhấn QUÉT."
                FontSize="10" Foreground="#4E565B" TextWrapping="Wrap" MinHeight="28"/>
     <ProgressBar x:Name="ScanProgress" Height="6" Minimum="0" Maximum="100"
                  Value="0" IsIndeterminate="False" Foreground="#C91E3A"
                  Background="#E4E6E7" BorderThickness="0" Margin="0,7,0,6"/>
     <TextBlock x:Name="ScanProgressText" Text="Chưa có lần quét nào."
                FontSize="9" Foreground="#747C82" TextWrapping="Wrap"/>
     <TextBlock x:Name="ScanResultSummaryText"
                Text="Kết quả chi tiết được lưu trong mục Nhật ký."
                FontSize="9" Foreground="#687078" TextWrapping="Wrap" Margin="0,5,0,0"/>
     <StackPanel Visibility="Collapsed">
      <TextBlock x:Name="ScanScopeText" Text="Chưa chạy"/>
      <TextBlock x:Name="ScanExitCodeText" Text="—"/>
      <TextBlock x:Name="ScanProtectionText" Text="Theo Microsoft Defender"/>
     </StackPanel>
    </StackPanel>
   </Border>
  </StackPanel>
 </Grid>
</Grid>
'@

$mainXml = [System.Xml.XmlDocument]::new()
$mainXml.PreserveWhitespace = $false
$mainXml.Load((Resolve-Path $mainPath))
$ns = [System.Xml.XmlNamespaceManager]::new($mainXml.NameTable)
$ns.AddNamespace('x', 'http://schemas.microsoft.com/winfx/2006/xaml')
Replace-NamedNode $mainXml $ns 'ScanPage' $scanPage

# Header: compact brand, compact license state and three direct utility links.
$licenseBanner = $mainXml.SelectSingleNode("//*[@x:Name='HeaderLicenseBanner']", $ns)
if ($null -eq $licenseBanner) { throw 'Không tìm thấy banner bản quyền.' }
$oldHeader = $licenseBanner.ParentNode.ParentNode
$headerMarkup = @'
<Border xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Grid.Row="0" Background="#646B70" BorderBrush="#53595D" BorderThickness="0,0,0,1">
 <Grid Margin="14,0">
  <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
  <StackPanel Orientation="Horizontal" VerticalAlignment="Center" Margin="0,0,10,0">
   <Border Width="36" Height="38" Background="#C91E3A" CornerRadius="3" Padding="1">
    <Grid>
     <Path Data="M18,1 L34,7 L34,20 C34,28 27,35 18,39 C9,35 2,28 2,20 L2,7 Z" Fill="#FFFFFF"/>
     <Path Data="M16,9 L20,9 L20,15 L27,15 L27,19 L20,19 L20,28 L16,28 L16,19 L9,19 L9,15 L16,15 Z" Fill="#C91E3A"/>
    </Grid>
   </Border>
   <StackPanel VerticalAlignment="Center" Margin="9,0,0,0">
    <TextBlock Text="RED SHIELD" FontSize="19" FontWeight="ExtraBold" Foreground="#FFFFFF"/>
    <TextBlock Text="INTERNET SECURITY" FontSize="8" FontWeight="Bold" Foreground="#E4E7E8" Margin="1,1,0,0"/>
   </StackPanel>
  </StackPanel>
  <Border x:Name="HeaderLicenseBanner" Grid.Column="1" Height="26" Width="196"
          VerticalAlignment="Center" Background="#B51F35" BorderBrush="#D98290"
          BorderThickness="1" CornerRadius="3" Margin="7,0,8,0" Padding="8,0">
   <Grid>
    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
    <TextBlock Text="●" FontSize="9" Foreground="#FFFFFF" VerticalAlignment="Center" Margin="0,0,6,0"/>
    <TextBlock x:Name="HeaderLicenseStatusText" Grid.Column="1"
               Text="Đang kiểm tra bản quyền..." FontSize="9" FontWeight="Bold"
               Foreground="#FFFFFF" VerticalAlignment="Center"
               TextTrimming="CharacterEllipsis"
               ToolTip="{Binding Text, RelativeSource={RelativeSource Self}}"/>
   </Grid>
  </Border>
  <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center" HorizontalAlignment="Right">
   <Button Style="{StaticResource HeaderLinkButton}" Click="GoSecurity_Click" Margin="0,0,3,0"><TextBlock Text="BẢO MẬT" Foreground="#FFFFFF" FontSize="9" FontWeight="Bold"/></Button>
   <Button Style="{StaticResource HeaderLinkButton}" Tag="Advanced" Click="BottomNav_Click" Margin="0,0,3,0"><TextBlock Text="CÔNG CỤ" Foreground="#FFFFFF" FontSize="9" FontWeight="Bold"/></Button>
   <Button Style="{StaticResource HeaderLinkButton}" Tag="Help" Click="BottomNav_Click"><TextBlock Text="TRỢ GIÚP" Foreground="#FFFFFF" FontSize="9" FontWeight="Bold"/></Button>
  </StackPanel>
 </Grid>
</Border>
'@
$newHeader = New-XamlNode $mainXml $headerMarkup
[void]$oldHeader.ParentNode.ReplaceChild($newHeader, $oldHeader)

# Keep the five navigation destinations but tighten the footer and make the active RED marker obvious.
$appShell = $mainXml.SelectSingleNode("//*[@x:Name='AppShell']", $ns)
if ($null -eq $appShell) { throw 'Không tìm thấy AppShell.' }
$rows = $appShell.SelectSingleNode("./*[local-name()='Grid.RowDefinitions']")
$rowValues = @('56', '*', '60', '22')
for ($index = 0; $index -lt [Math]::Min($rows.ChildNodes.Count, $rowValues.Count); $index++) {
    $rows.ChildNodes[$index].SetAttribute('Height', $rowValues[$index])
}

$navNode = $mainXml.SelectSingleNode("//*[@x:Name='BottomNavigation']", $ns)
if ($null -eq $navNode) { throw 'Không tìm thấy thanh điều hướng dưới.' }
$oldNav = $navNode.ParentNode
$navMarkup = @'
<Border xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Grid.Row="2" Background="#4D5357" BorderBrush="#3F4549" BorderThickness="0,1,0,0">
 <UniformGrid x:Name="BottomNavigation" Columns="5" Margin="9,2">
  <Button Style="{StaticResource BottomNavButton}" Tag="Scan" Click="BottomNav_Click"><StackPanel><TextBlock Text="&#xE721;" FontFamily="Segoe MDL2 Assets" FontSize="20" HorizontalAlignment="Center"/><TextBlock Text="Quét" FontSize="10" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,2,0,0"/></StackPanel></Button>
  <Button Style="{StaticResource BottomNavButton}" Tag="Advanced" Click="BottomNav_Click"><StackPanel><TextBlock Text="&#xE713;" FontFamily="Segoe MDL2 Assets" FontSize="20" HorizontalAlignment="Center"/><TextBlock Text="Nâng cao" FontSize="10" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,2,0,0"/></StackPanel></Button>
  <Button Style="{StaticResource BottomNavButton}" Tag="Activity" Click="BottomNav_Click"><StackPanel><TextBlock Text="&#xE81C;" FontFamily="Segoe MDL2 Assets" FontSize="20" HorizontalAlignment="Center"/><TextBlock Text="Nhật ký" FontSize="10" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,2,0,0"/></StackPanel></Button>
  <Button Style="{StaticResource BottomNavButton}" Tag="License" Click="BottomNav_Click"><StackPanel><TextBlock Text="&#xE8D7;" FontFamily="Segoe MDL2 Assets" FontSize="20" HorizontalAlignment="Center"/><TextBlock Text="Bản quyền" FontSize="10" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,2,0,0"/></StackPanel></Button>
  <Button Style="{StaticResource BottomNavButton}" Tag="Help" Click="BottomNav_Click"><StackPanel><TextBlock Text="&#xE897;" FontFamily="Segoe MDL2 Assets" FontSize="20" HorizontalAlignment="Center"/><TextBlock Text="Trợ giúp" FontSize="10" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,2,0,0"/></StackPanel></Button>
 </UniformGrid>
</Border>
'@
$navMarkup = $navMarkup.Replace('FontFamily="Segoe MDL2 Assets" FontSize="20"', 'FontFamily="Segoe MDL2 Assets" Foreground="#F5F6F6" FontSize="20"')
$navMarkup = $navMarkup.Replace('FontSize="10" FontWeight="SemiBold"', 'Foreground="#F5F6F6" FontSize="10" FontWeight="SemiBold"')
$newNav = New-XamlNode $mainXml $navMarkup
[void]$oldNav.ParentNode.ReplaceChild($newNav, $oldNav)

# Reduce footer copy to one quiet line.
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
  <TextBlock Text="RED SHIELD 3.8.0  ·  Microsoft Defender engine  ·  WINDOWS x64" FontSize="9" Foreground="#667076" VerticalAlignment="Center"/>
  <TextBlock Grid.Column="1" Text="TÁC GIẢ: NGUYỄN ANH DUY" FontSize="9" FontWeight="Bold" Foreground="#667076" VerticalAlignment="Center"/>
 </Grid>
</Border>
'@
$newFooter = New-XamlNode $mainXml $footerMarkup
[void]$footerOld.ParentNode.ReplaceChild($newFooter, $footerOld)

$mainXml.DocumentElement.SetAttribute('Title', 'RED SHIELD 3.8.0 · Internet Security')
$mainXml.DocumentElement.SetAttribute('Width', '1000')
$mainXml.DocumentElement.SetAttribute('Height', '660')
$mainXml.DocumentElement.SetAttribute('MinWidth', '860')
$mainXml.DocumentElement.SetAttribute('MinHeight', '560')
$mainXml.Save((Resolve-Path $mainPath))
[xml]$null = Get-Content -Raw $mainPath

# Shared visual language: flat scan choices, quiet controls, restrained borders and a larger but balanced primary action.
$appXml = [System.Xml.XmlDocument]::new()
$appXml.PreserveWhitespace = $false
$appXml.Load((Resolve-Path $appPath))
$resources = $appXml.SelectSingleNode("/*[local-name()='Application']/*[local-name()='Application.Resources']")

$scanRadioStyle = @'
<Style xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
       xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
       x:Key="ScanModeRadio" TargetType="{x:Type RadioButton}">
 <Setter Property="Foreground" Value="#30363A"/>
 <Setter Property="FontFamily" Value="Segoe UI"/>
 <Setter Property="FontSize" Value="11"/>
 <Setter Property="Padding" Value="9,9"/>
 <Setter Property="Cursor" Value="Hand"/>
 <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
 <Setter Property="VerticalContentAlignment" Value="Center"/>
 <Setter Property="Template">
  <Setter.Value>
   <ControlTemplate TargetType="{x:Type RadioButton}">
    <Border x:Name="ModeBorder" Background="#FFFFFF" BorderBrush="#E2E5E7"
            BorderThickness="0,0,0,1" Padding="{TemplateBinding Padding}">
     <Grid>
      <Grid.ColumnDefinitions><ColumnDefinition Width="23"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
      <Grid Width="13" Height="13" VerticalAlignment="Center" HorizontalAlignment="Center">
       <Ellipse x:Name="ModeOuter" Fill="#FFFFFF" Stroke="#8B9398" StrokeThickness="1.2"/>
       <Ellipse x:Name="ModeInner" Width="6" Height="6" Fill="#C91E3A" Visibility="Collapsed"/>
      </Grid>
      <ContentPresenter Grid.Column="1" VerticalAlignment="Center" HorizontalAlignment="Stretch"/>
      <Border x:Name="ModeRail" Width="3" HorizontalAlignment="Left"
              Background="#C91E3A" Visibility="Collapsed"/>
     </Grid>
    </Border>
    <ControlTemplate.Triggers>
     <Trigger Property="IsChecked" Value="True">
      <Setter TargetName="ModeBorder" Property="Background" Value="#FFF9FA"/>
      <Setter TargetName="ModeBorder" Property="BorderBrush" Value="#D8BBC1"/>
      <Setter TargetName="ModeOuter" Property="Stroke" Value="#C91E3A"/>
      <Setter TargetName="ModeInner" Property="Visibility" Value="Visible"/>
      <Setter TargetName="ModeRail" Property="Visibility" Value="Visible"/>
     </Trigger>
     <Trigger Property="IsMouseOver" Value="True">
      <Setter TargetName="ModeBorder" Property="Background" Value="#FAFAFA"/>
     </Trigger>
     <Trigger Property="IsEnabled" Value="False">
      <Setter TargetName="ModeBorder" Property="Opacity" Value=".48"/>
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
 <Setter Property="BorderBrush" Value="Transparent"/>
 <Setter Property="BorderThickness" Value="0,0,0,2"/>
 <Setter Property="Padding" Value="8,5"/>
 <Setter Property="MinHeight" Value="27"/>
 <Setter Property="FontSize" Value="9"/>
 <Setter Property="FontWeight" Value="SemiBold"/>
 <Setter Property="Cursor" Value="Hand"/>
 <Setter Property="Template">
  <Setter.Value>
   <ControlTemplate TargetType="{x:Type Button}">
    <Border x:Name="HeaderLinkBorder" Background="{TemplateBinding Background}"
            BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}"
            CornerRadius="0" Padding="{TemplateBinding Padding}">
     <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" TextElement.Foreground="{TemplateBinding Foreground}"/>
    </Border>
    <ControlTemplate.Triggers>
     <Trigger Property="IsMouseOver" Value="True">
      <Setter TargetName="HeaderLinkBorder" Property="Background" Value="#596065"/>
      <Setter TargetName="HeaderLinkBorder" Property="BorderBrush" Value="#E8B8C1"/>
     </Trigger>
     <Trigger Property="IsPressed" Value="True">
      <Setter TargetName="HeaderLinkBorder" Property="Opacity" Value=".78"/>
     </Trigger>
     <Trigger Property="IsEnabled" Value="False">
      <Setter TargetName="HeaderLinkBorder" Property="Opacity" Value=".45"/>
     </Trigger>
    </ControlTemplate.Triggers>
   </ControlTemplate>
  </Setter.Value>
 </Setter>
</Style>
'@

Replace-Style $resources $appXml 'ScanModeRadio' $scanRadioStyle
Replace-Style $resources $appXml 'HeaderLinkButton' $headerButtonStyle
Set-StyleValue $resources 'BottomNavButton' 'MinHeight' '54'
Set-StyleValue $resources 'BottomNavButton' 'Padding' '5,2'
Set-StyleValue $resources 'BottomNavButton' 'Margin' '2,0'
Set-StyleValue $resources 'BottomNavButton' 'Background' '#4D5357'
Set-StyleValue $resources 'BottomNavButton' 'BorderBrush' '#4D5357'
Set-StyleValue $resources 'PrimaryButton' 'MinHeight' '29'
Set-StyleValue $resources 'PrimaryButton' 'Padding' '10,5'
Set-StyleValue $resources 'SecondaryButton' 'MinHeight' '29'
Set-StyleValue $resources 'SecondaryButton' 'Padding' '9,5'
Set-StyleValue $resources 'ScanCircleButton' 'Width' '158'
Set-StyleValue $resources 'ScanCircleButton' 'Height' '158'
Set-StyleValue $resources 'ScanCircleButton' 'FontSize' '18'
$circleStyle = $resources.SelectSingleNode("./*[local-name()='Style' and @*[local-name()='Key']='ScanCircleButton']")
$circleBorder = $circleStyle.SelectSingleNode(".//*[@*[local-name()='Name']='ScanCircleBd']")
if ($null -eq $circleBorder) { throw 'Không tìm thấy vòng tròn nút quét trong Style.' }
$circleBorder.SetAttribute('Width', '152')
$circleBorder.SetAttribute('Height', '152')
$circleBorder.SetAttribute('CornerRadius', '76')
$circleBorder.SetAttribute('BorderThickness', '6')
$circlePresenter = $circleBorder.SelectSingleNode("./*[local-name()='ContentPresenter']")
if ($null -eq $circlePresenter) { throw 'Không tìm thấy ContentPresenter của nút quét.' }
$circlePresenter.SetAttribute('TextElement.Foreground', '{TemplateBinding Foreground}')
$appXml.Save((Resolve-Path $appPath))
[xml]$null = Get-Content -Raw $appPath

# Wire the custom scan picker to the selected radio option without changing scan-engine behavior.
$code = Get-Content -Raw $codePath
$code = $code.Replace('3.7.0', '3.8.0')

$licensePattern = '(?s)        HeaderLicenseStatusText\.Text = _licenseSnapshot\.IsActive\s+\? \$"ĐÃ KÍCH HOẠT · CÒN \{_licenseSnapshot\.RemainingDays\} NGÀY"\s+: "CHƯA CÓ BẢN QUYỀN: Một số chức năng đang bị giới hạn";\s+HeaderLicenseBanner\.Background = new SolidColorBrush\(Color\.FromRgb\(181, 31, 53\)\);'
$licenseReplacement = @'
        HeaderLicenseStatusText.Text = _licenseSnapshot.IsActive
            ? $"ĐÃ KÍCH HOẠT · {_licenseSnapshot.RemainingDays} NGÀY"
            : "CHƯA KÍCH HOẠT";
        HeaderLicenseStatusText.ToolTip = _licenseSnapshot.IsActive
            ? $"Giấy phép RED SHIELD còn {_licenseSnapshot.RemainingDays} ngày."
            : "Chưa có bản quyền. Một số chức năng đang bị giới hạn.";
        HeaderLicenseBanner.Background = new SolidColorBrush(Color.FromRgb(181, 31, 53));
'@
$updatedCode = [regex]::Replace($code, $licensePattern, $licenseReplacement, 1)
if ($updatedCode -eq $code) { throw 'Không tìm thấy đoạn cập nhật nhãn bản quyền v3.7.' }
$code = $updatedCode

$constructorMarker = '        ConfigureWindowForDisplay();'
if (-not $code.Contains('UpdateScanModeLayout();')) {
    if (-not $code.Contains($constructorMarker)) { throw 'Không tìm thấy điểm khởi tạo MainWindow.' }
    $code = $code.Replace($constructorMarker, $constructorMarker + [Environment]::NewLine + '        UpdateScanModeLayout();')
}
if (-not $code.Contains('private void ScanMode_Changed(')) {
    $modeMethods = @'
    private void ScanMode_Changed(object sender, RoutedEventArgs e)
    {
        UpdateScanModeLayout();
    }

    private void UpdateScanModeLayout()
    {
        if (ScanTargetPickerPanel is null || ScanCustomOption is null) return;
        var customMode = ScanCustomOption.IsChecked == true;
        var fullMode = ScanFullOption?.IsChecked == true;
        ScanTargetPickerPanel.Visibility = customMode ? Visibility.Visible : Visibility.Collapsed;

        if (ScanModeHint is null) return;
        ScanModeHint.Text = customMode
            ? "Chỉ quét các tệp hoặc thư mục bạn đã chọn. Kết quả được lưu trong Nhật ký; việc xử lý theo chính sách Microsoft Defender."
            : fullMode
                ? "Quét toàn bộ hệ thống bằng Microsoft Defender. Quá trình có thể mất nhiều thời gian tùy dung lượng dữ liệu."
                : "Quét nhanh giúp kiểm tra các khu vực Windows thường gặp. Có thể chuyển sang Toàn bộ máy khi cần kiểm tra sâu hơn.";
    }

'@
    $marker = '    private void StartSelectedScanMode_Click(object sender, RoutedEventArgs e)'
    if (-not $code.Contains($marker)) { throw 'Không tìm thấy điểm thêm xử lý chế độ quét.' }
    $code = $code.Replace($marker, $modeMethods + $marker)
}
Set-Content -Path $codePath -Value $code -Encoding utf8

# Keep all secondary windows and installer metadata on the same product version.
foreach ($path in @($aiPath, $pcPath)) {
    if (-not (Test-Path $path)) { throw "Thiếu cửa sổ phụ: $path" }
    $value = Get-Content -Raw $path
    $value = $value.Replace('3.7.0', '3.8.0')
    Set-Content -Path $path -Value $value -Encoding utf8
}

$projectPath = '.\Wpf\RedShield.Desktop.csproj'
$project = Get-Content -Raw $projectPath
$project = $project.Replace('3.7.0', '3.8.0')
Set-Content -Path $projectPath -Value $project -Encoding utf8

# Embed the actual developer attribution into Windows assembly metadata as well as the visible UI.
# This is descriptive metadata only; it does not create or imply an Authenticode signature.
[xml]$projectXml = Get-Content -Raw $projectPath
$projectRoot = $projectXml.DocumentElement
foreach ($existingGroup in @($projectRoot.ChildNodes | Where-Object {
    $_.NodeType -eq [System.Xml.XmlNodeType]::Element -and
    $_.LocalName -eq 'PropertyGroup' -and
    $_.GetAttribute('Label') -eq 'RED SHIELD Author Metadata'
})) {
    [void]$projectRoot.RemoveChild($existingGroup)
}
$authorGroup = $projectXml.CreateElement('PropertyGroup')
$authorGroup.SetAttribute('Label', 'RED SHIELD Author Metadata')
$authorMetadata = [ordered]@{
    AssemblyTitle = 'RED SHIELD · Internet Security'
    Product = 'RED SHIELD'
    Company = 'Nguyễn Anh Duy'
    Authors = 'Nguyễn Anh Duy'
    Copyright = 'Copyright © 2026 Nguyễn Anh Duy'
}
foreach ($entry in $authorMetadata.GetEnumerator()) {
    $property = $projectXml.CreateElement($entry.Key)
    $property.InnerText = $entry.Value
    [void]$authorGroup.AppendChild($property)
}
[void]$projectRoot.AppendChild($authorGroup)
$projectXml.Save((Resolve-Path $projectPath))

$buildPath = '.\build.ps1'
$build = Get-Content -Raw $buildPath
$build = $build.Replace('3.7.0', '3.8.0')
Set-Content -Path $buildPath -Value $build -Encoding utf8

$installerPath = '.\Installer\RedShield.iss'
$installer = Get-Content -Raw $installerPath
$installer = $installer.Replace('3.7.0', '3.8.0')
# Inno Setup publisher text is informational metadata, not a digital signature.
if ($installer -match '(?m)^AppPublisher=.*

# Parse and assert the final UI, event wiring and retained technical fields.
[xml]$null = Get-Content -Raw $mainPath
[xml]$null = Get-Content -Raw $appPath
$finalMain = Get-Content -Raw $mainPath
$finalCode = Get-Content -Raw $codePath
foreach ($expected in @(
    'RED SHIELD 3.8.0',
    'KHU VỰC QUÉT',
    'ScanQuickOption',
    'ScanFullOption',
    'ScanCustomOption',
    'Visibility="Collapsed"',
    'ScanTargetPickerPanel',
    'ScanModeHint',
    'Click="StartSelectedScanMode_Click"',
    'Click="GoSecurity_Click"',
    'HeaderLicenseStatusText',
    'BottomNavigation',
    'Columns="5"',
    'ScanElapsedText',
    'ScanTargetText',
    'ScanProgress',
    'ScanProgressText',
    'ScanResultSummaryText',
    'ScanExitCodeText',
    'ScanProtectionText'
)) {
    if (-not $finalMain.Contains($expected)) { throw "Giao diện 3.8 thiếu thành phần: $expected" }
}
foreach ($expected in @(
    'private void ScanMode_Changed(',
    'private void UpdateScanModeLayout()',
    'UpdateScanModeLayout();',
    'ScanModeHint.Text =',
    'private void StartSelectedScanMode_Click(',
    'ScanModePanel.IsEnabled = !busy;',
    'ScanTargetPickerPanel.IsEnabled = !busy;',
    'ScanCustomOption.IsChecked = true;',
    'RefreshBottomNavigation(page);'
)) {
    if (-not $finalCode.Contains($expected)) { throw "Hành vi giao diện 3.8 thiếu thành phần: $expected" }
}
foreach ($oldColor in @('#F0781E', '#DB6817')) {
    if ($finalMain.Contains($oldColor) -or $appXml.OuterXml.Contains($oldColor)) {
        throw "Màu cam cũ còn xuất hiện: $oldColor"
    }
}
Write-Host 'RED SHIELD 3.8.0 crafted scan workspace applied: clean flat scan modes, conditional custom picker, compact license header, prominent RED action and five-item navigation.'
) {
    $installer = [regex]::Replace($installer, '(?m)^AppPublisher=.*

# Parse and assert the final UI, event wiring and retained technical fields.
[xml]$null = Get-Content -Raw $mainPath
[xml]$null = Get-Content -Raw $appPath
$finalMain = Get-Content -Raw $mainPath
$finalCode = Get-Content -Raw $codePath
foreach ($expected in @(
    'RED SHIELD 3.8.0',
    'KHU VỰC QUÉT',
    'ScanQuickOption',
    'ScanFullOption',
    'ScanCustomOption',
    'Visibility="Collapsed"',
    'ScanTargetPickerPanel',
    'ScanModeHint',
    'Click="StartSelectedScanMode_Click"',
    'Click="GoSecurity_Click"',
    'HeaderLicenseStatusText',
    'BottomNavigation',
    'Columns="5"',
    'ScanElapsedText',
    'ScanTargetText',
    'ScanProgress',
    'ScanProgressText',
    'ScanResultSummaryText',
    'ScanExitCodeText',
    'ScanProtectionText'
)) {
    if (-not $finalMain.Contains($expected)) { throw "Giao diện 3.8 thiếu thành phần: $expected" }
}
foreach ($expected in @(
    'private void ScanMode_Changed(',
    'private void UpdateScanModeLayout()',
    'UpdateScanModeLayout();',
    'ScanModeHint.Text =',
    'private void StartSelectedScanMode_Click(',
    'ScanModePanel.IsEnabled = !busy;',
    'ScanTargetPickerPanel.IsEnabled = !busy;',
    'ScanCustomOption.IsChecked = true;',
    'RefreshBottomNavigation(page);'
)) {
    if (-not $finalCode.Contains($expected)) { throw "Hành vi giao diện 3.8 thiếu thành phần: $expected" }
}
foreach ($oldColor in @('#F0781E', '#DB6817')) {
    if ($finalMain.Contains($oldColor) -or $appXml.OuterXml.Contains($oldColor)) {
        throw "Màu cam cũ còn xuất hiện: $oldColor"
    }
}
Write-Host 'RED SHIELD 3.8.0 crafted scan workspace applied: clean flat scan modes, conditional custom picker, compact license header, prominent RED action and five-item navigation.'
, 'AppPublisher=Nguyễn Anh Duy')
} else {
    $installer = [regex]::Replace($installer, '(?m)^(AppName=.*)

# Parse and assert the final UI, event wiring and retained technical fields.
[xml]$null = Get-Content -Raw $mainPath
[xml]$null = Get-Content -Raw $appPath
$finalMain = Get-Content -Raw $mainPath
$finalCode = Get-Content -Raw $codePath
foreach ($expected in @(
    'RED SHIELD 3.8.0',
    'KHU VỰC QUÉT',
    'ScanQuickOption',
    'ScanFullOption',
    'ScanCustomOption',
    'Visibility="Collapsed"',
    'ScanTargetPickerPanel',
    'ScanModeHint',
    'Click="StartSelectedScanMode_Click"',
    'Click="GoSecurity_Click"',
    'HeaderLicenseStatusText',
    'BottomNavigation',
    'Columns="5"',
    'ScanElapsedText',
    'ScanTargetText',
    'ScanProgress',
    'ScanProgressText',
    'ScanResultSummaryText',
    'ScanExitCodeText',
    'ScanProtectionText'
)) {
    if (-not $finalMain.Contains($expected)) { throw "Giao diện 3.8 thiếu thành phần: $expected" }
}
foreach ($expected in @(
    'private void ScanMode_Changed(',
    'private void UpdateScanModeLayout()',
    'UpdateScanModeLayout();',
    'ScanModeHint.Text =',
    'private void StartSelectedScanMode_Click(',
    'ScanModePanel.IsEnabled = !busy;',
    'ScanTargetPickerPanel.IsEnabled = !busy;',
    'ScanCustomOption.IsChecked = true;',
    'RefreshBottomNavigation(page);'
)) {
    if (-not $finalCode.Contains($expected)) { throw "Hành vi giao diện 3.8 thiếu thành phần: $expected" }
}
foreach ($oldColor in @('#F0781E', '#DB6817')) {
    if ($finalMain.Contains($oldColor) -or $appXml.OuterXml.Contains($oldColor)) {
        throw "Màu cam cũ còn xuất hiện: $oldColor"
    }
}
Write-Host 'RED SHIELD 3.8.0 crafted scan workspace applied: clean flat scan modes, conditional custom picker, compact license header, prominent RED action and five-item navigation.'
, '$1' + [Environment]::NewLine + 'AppPublisher=Nguyễn Anh Duy', 1)
}
if ($installer -notmatch '(?m)^AppPublisher=Nguyễn Anh Duy

# Parse and assert the final UI, event wiring and retained technical fields.
[xml]$null = Get-Content -Raw $mainPath
[xml]$null = Get-Content -Raw $appPath
$finalMain = Get-Content -Raw $mainPath
$finalCode = Get-Content -Raw $codePath
foreach ($expected in @(
    'RED SHIELD 3.8.0',
    'KHU VỰC QUÉT',
    'ScanQuickOption',
    'ScanFullOption',
    'ScanCustomOption',
    'Visibility="Collapsed"',
    'ScanTargetPickerPanel',
    'ScanModeHint',
    'Click="StartSelectedScanMode_Click"',
    'Click="GoSecurity_Click"',
    'HeaderLicenseStatusText',
    'BottomNavigation',
    'Columns="5"',
    'ScanElapsedText',
    'ScanTargetText',
    'ScanProgress',
    'ScanProgressText',
    'ScanResultSummaryText',
    'ScanExitCodeText',
    'ScanProtectionText'
)) {
    if (-not $finalMain.Contains($expected)) { throw "Giao diện 3.8 thiếu thành phần: $expected" }
}
foreach ($expected in @(
    'private void ScanMode_Changed(',
    'private void UpdateScanModeLayout()',
    'UpdateScanModeLayout();',
    'ScanModeHint.Text =',
    'private void StartSelectedScanMode_Click(',
    'ScanModePanel.IsEnabled = !busy;',
    'ScanTargetPickerPanel.IsEnabled = !busy;',
    'ScanCustomOption.IsChecked = true;',
    'RefreshBottomNavigation(page);'
)) {
    if (-not $finalCode.Contains($expected)) { throw "Hành vi giao diện 3.8 thiếu thành phần: $expected" }
}
foreach ($oldColor in @('#F0781E', '#DB6817')) {
    if ($finalMain.Contains($oldColor) -or $appXml.OuterXml.Contains($oldColor)) {
        throw "Màu cam cũ còn xuất hiện: $oldColor"
    }
}
Write-Host 'RED SHIELD 3.8.0 crafted scan workspace applied: clean flat scan modes, conditional custom picker, compact license header, prominent RED action and five-item navigation.'
) {
    throw 'Could not set the installer publisher display metadata.'
}
Set-Content -Path $installerPath -Value $installer -Encoding utf8

# Parse and assert the final UI, event wiring and retained technical fields.
[xml]$null = Get-Content -Raw $mainPath
[xml]$null = Get-Content -Raw $appPath
$finalMain = Get-Content -Raw $mainPath
$finalCode = Get-Content -Raw $codePath
foreach ($expected in @(
    'RED SHIELD 3.8.0',
    'KHU VỰC QUÉT',
    'ScanQuickOption',
    'ScanFullOption',
    'ScanCustomOption',
    'Visibility="Collapsed"',
    'ScanTargetPickerPanel',
    'ScanModeHint',
    'Click="StartSelectedScanMode_Click"',
    'Click="GoSecurity_Click"',
    'HeaderLicenseStatusText',
    'BottomNavigation',
    'Columns="5"',
    'ScanElapsedText',
    'ScanTargetText',
    'ScanProgress',
    'ScanProgressText',
    'ScanResultSummaryText',
    'ScanExitCodeText',
    'ScanProtectionText'
)) {
    if (-not $finalMain.Contains($expected)) { throw "Giao diện 3.8 thiếu thành phần: $expected" }
}
foreach ($expected in @(
    'private void ScanMode_Changed(',
    'private void UpdateScanModeLayout()',
    'UpdateScanModeLayout();',
    'ScanModeHint.Text =',
    'private void StartSelectedScanMode_Click(',
    'ScanModePanel.IsEnabled = !busy;',
    'ScanTargetPickerPanel.IsEnabled = !busy;',
    'ScanCustomOption.IsChecked = true;',
    'RefreshBottomNavigation(page);'
)) {
    if (-not $finalCode.Contains($expected)) { throw "Hành vi giao diện 3.8 thiếu thành phần: $expected" }
}
foreach ($oldColor in @('#F0781E', '#DB6817')) {
    if ($finalMain.Contains($oldColor) -or $appXml.OuterXml.Contains($oldColor)) {
        throw "Màu cam cũ còn xuất hiện: $oldColor"
    }
}
Write-Host 'RED SHIELD 3.8.0 crafted scan workspace applied: clean flat scan modes, conditional custom picker, compact license header, prominent RED action and five-item navigation.'
