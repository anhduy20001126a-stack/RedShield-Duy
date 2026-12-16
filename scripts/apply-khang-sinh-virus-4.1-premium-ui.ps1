$ErrorActionPreference = 'Stop'

function New-XamlNode([System.Xml.XmlDocument]$Document, [string]$Markup) {
    $fragment = [System.Xml.XmlDocument]::new()
    $fragment.PreserveWhitespace = $false
    $fragment.LoadXml($Markup)
    return $Document.ImportNode($fragment.DocumentElement, $true)
}

function Replace-NamedNode([System.Xml.XmlDocument]$Document, [System.Xml.XmlNamespaceManager]$Namespaces, [string]$Name, [string]$Markup) {
    $oldNode = $Document.SelectSingleNode("//*[@x:Name='$Name']", $Namespaces)
    if ($null -eq $oldNode) { throw "Không tìm thấy vùng giao diện cần làm mới: $Name" }
    $newNode = New-XamlNode $Document $Markup
    [void]$oldNode.ParentNode.ReplaceChild($newNode, $oldNode)
}

function Set-Style([System.Xml.XmlDocument]$Document, [System.Xml.XmlNode]$Resources, [string]$Key, [string]$Markup) {
    $oldNode = $Resources.SelectSingleNode("./*[local-name()='Style' and @*[local-name()='Key']='$Key']")
    if ($null -eq $oldNode) { throw "Không tìm thấy style dùng chung: $Key" }
    $newNode = New-XamlNode $Document $Markup
    [void]$oldNode.ParentNode.ReplaceChild($newNode, $oldNode)
}

function New-KsvApplicationIcon([string]$Path) {
    Add-Type -AssemblyName System.Drawing
    $bitmap = [System.Drawing.Bitmap]::new(256, 256, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $backgroundPath = [System.Drawing.Drawing2D.GraphicsPath]::new()
    $shieldPath = [System.Drawing.Drawing2D.GraphicsPath]::new()
    $pngStream = [System.IO.MemoryStream]::new()
    $icoStream = [System.IO.MemoryStream]::new()
    $writer = [System.IO.BinaryWriter]::new($icoStream)
    try {
        $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $graphics.Clear([System.Drawing.Color]::Transparent)

        $backgroundPath.AddArc(20, 20, 64, 64, 180, 90)
        $backgroundPath.AddArc(172, 20, 64, 64, 270, 90)
        $backgroundPath.AddArc(172, 172, 64, 64, 0, 90)
        $backgroundPath.AddArc(20, 172, 64, 64, 90, 90)
        $backgroundPath.CloseFigure()
        $backgroundBrush = [System.Drawing.Drawing2D.LinearGradientBrush]::new(
            [System.Drawing.Rectangle]::new(20, 20, 216, 216),
            [System.Drawing.Color]::FromArgb(255, 10, 29, 49),
            [System.Drawing.Color]::FromArgb(255, 15, 147, 136),
            35
        )
        $graphics.FillPath($backgroundBrush, $backgroundPath)

        $shieldPoints = [System.Drawing.PointF[]]@(
            [System.Drawing.PointF]::new(128, 48),
            [System.Drawing.PointF]::new(191, 70),
            [System.Drawing.PointF]::new(186, 130),
            [System.Drawing.PointF]::new(172, 166),
            [System.Drawing.PointF]::new(151, 190),
            [System.Drawing.PointF]::new(128, 207),
            [System.Drawing.PointF]::new(105, 190),
            [System.Drawing.PointF]::new(84, 166),
            [System.Drawing.PointF]::new(70, 130),
            [System.Drawing.PointF]::new(65, 70)
        )
        $shieldPath.AddPolygon($shieldPoints)
        $shieldBrush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(255, 245, 255, 252))
        $graphics.FillPath($shieldBrush, $shieldPath)
        $crossBrush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(255, 15, 147, 136))
        $graphics.FillRectangle($crossBrush, 119, 83, 18, 91)
        $graphics.FillRectangle($crossBrush, 82, 119, 92, 18)
        $graphics.FillEllipse($crossBrush, 119, 73, 18, 18)
        $graphics.FillEllipse($crossBrush, 119, 166, 18, 18)
        $graphics.FillEllipse($crossBrush, 73, 119, 18, 18)
        $graphics.FillEllipse($crossBrush, 165, 119, 18, 18)

        $bitmap.Save($pngStream, [System.Drawing.Imaging.ImageFormat]::Png)
        $pngBytes = $pngStream.ToArray()

        # ICO directory header followed by one 256x256 PNG-backed icon image.
        $writer.Write([UInt16]0)
        $writer.Write([UInt16]1)
        $writer.Write([UInt16]1)
        $writer.Write([byte]0)
        $writer.Write([byte]0)
        $writer.Write([byte]0)
        $writer.Write([byte]0)
        $writer.Write([UInt16]1)
        $writer.Write([UInt16]32)
        $writer.Write([UInt32]$pngBytes.Length)
        $writer.Write([UInt32]22)
        $writer.Write($pngBytes)
        $writer.Flush()
        [System.IO.File]::WriteAllBytes($Path, $icoStream.ToArray())
    }
    finally {
        if ($writer) { $writer.Dispose() }
        if ($icoStream) { $icoStream.Dispose() }
        if ($pngStream) { $pngStream.Dispose() }
        if ($shieldBrush) { $shieldBrush.Dispose() }
        if ($crossBrush) { $crossBrush.Dispose() }
        if ($backgroundBrush) { $backgroundBrush.Dispose() }
        if ($backgroundPath) { $backgroundPath.Dispose() }
        if ($shieldPath) { $shieldPath.Dispose() }
        if ($graphics) { $graphics.Dispose() }
        if ($bitmap) { $bitmap.Dispose() }
    }
}

$mainPath = '.\Wpf\MainWindow.xaml'
$mainCodePath = '.\Wpf\MainWindow.xaml.cs'
$appPath = '.\Wpf\App.xaml'
$aiPath = '.\Wpf\AiDefenseWindow.cs'
$pcPath = '.\Wpf\PcCenterWindow.cs'
$iconOutputPath = '.\Assets\RedShield_2.0.ico'
foreach ($path in @($mainPath, $mainCodePath, $appPath, $aiPath, $pcPath, '.\Assets')) {
    if (-not (Test-Path $path)) { throw "Thiếu tệp để áp dụng giao diện KHÁNG SINH VIRUS 4.3.0: $path" }
}
New-KsvApplicationIcon (Join-Path $PWD $iconOutputPath)
$iconBytes = [System.IO.File]::ReadAllBytes((Join-Path $PWD $iconOutputPath))
if ($iconBytes.Length -lt 1024 -or $iconBytes[0] -ne 0 -or $iconBytes[1] -ne 0 -or $iconBytes[2] -ne 1 -or $iconBytes[3] -ne 0) {
    throw 'Không thể tạo biểu tượng ứng dụng KHÁNG SINH VIRUS hợp lệ.'
}


# Apply the shared design tokens to WPF styles. Status colors remain semantic, while
# brand accents move to the new brighter teal/cyan palette.
$appXml = [System.Xml.XmlDocument]::new()
$appXml.PreserveWhitespace = $false
$appXml.Load((Resolve-Path $appPath))
$resources = $appXml.SelectSingleNode("/*[local-name()='Application']/*[local-name()='Application.Resources']")
if ($null -eq $resources) { throw 'Không tìm thấy Application.Resources.' }
$colorValues = @{
    BrandTeal = '#0F9388'
    BrandTealDark = '#0B766F'
    BrandGold = '#D8A64E'
    Ink = '#17283C'
    Muted = '#64768A'
    Line = '#E2EAF1'
}
foreach ($key in $colorValues.Keys) {
    $node = $resources.SelectSingleNode("./*[local-name()='Color' and @*[local-name()='Key']='$key']")
    if ($null -eq $node) { throw "Không tìm thấy màu thương hiệu: $key" }
    $node.InnerText = $colorValues[$key]
}

Set-Style $appXml $resources 'PrimaryButton' @'
<Style xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" x:Key="PrimaryButton" TargetType="{x:Type Button}">
 <Setter Property="Background" Value="#0F9388"/>
 <Setter Property="Foreground" Value="#FFFFFF"/>
 <Setter Property="BorderBrush" Value="#0F9388"/>
 <Setter Property="BorderThickness" Value="1"/>
 <Setter Property="Padding" Value="15,9"/>
 <Setter Property="MinHeight" Value="38"/>
 <Setter Property="FontSize" Value="12"/>
 <Setter Property="FontWeight" Value="SemiBold"/>
 <Setter Property="Cursor" Value="Hand"/>
 <Setter Property="Template"><Setter.Value>
  <ControlTemplate TargetType="Button">
   <Border x:Name="PrimaryBd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="10" Padding="{TemplateBinding Padding}">
    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" TextElement.Foreground="{TemplateBinding Foreground}"/>
   </Border>
   <ControlTemplate.Triggers>
    <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="PrimaryBd" Property="Background" Value="#0B766F"/><Setter TargetName="PrimaryBd" Property="BorderBrush" Value="#0B766F"/></Trigger>
    <Trigger Property="IsPressed" Value="True"><Setter TargetName="PrimaryBd" Property="Opacity" Value=".84"/></Trigger>
    <Trigger Property="IsEnabled" Value="False"><Setter TargetName="PrimaryBd" Property="Opacity" Value=".42"/></Trigger>
   </ControlTemplate.Triggers>
  </ControlTemplate>
 </Setter.Value></Setter>
</Style>
'@

Set-Style $appXml $resources 'SecondaryButton' @'
<Style xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" x:Key="SecondaryButton" TargetType="{x:Type Button}">
 <Setter Property="Background" Value="#FFFFFF"/>
 <Setter Property="Foreground" Value="#25384D"/>
 <Setter Property="BorderBrush" Value="#D8E3EC"/>
 <Setter Property="BorderThickness" Value="1"/>
 <Setter Property="Padding" Value="14,8"/>
 <Setter Property="MinHeight" Value="36"/>
 <Setter Property="FontSize" Value="11"/>
 <Setter Property="FontWeight" Value="SemiBold"/>
 <Setter Property="Cursor" Value="Hand"/>
 <Setter Property="Template"><Setter.Value>
  <ControlTemplate TargetType="Button">
   <Border x:Name="SecondaryBd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="10" Padding="{TemplateBinding Padding}">
    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" TextElement.Foreground="{TemplateBinding Foreground}"/>
   </Border>
   <ControlTemplate.Triggers>
    <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="SecondaryBd" Property="Background" Value="#EFFAF8"/><Setter TargetName="SecondaryBd" Property="BorderBrush" Value="#75D9CB"/></Trigger>
    <Trigger Property="IsPressed" Value="True"><Setter TargetName="SecondaryBd" Property="Opacity" Value=".82"/></Trigger>
    <Trigger Property="IsEnabled" Value="False"><Setter TargetName="SecondaryBd" Property="Opacity" Value=".44"/></Trigger>
   </ControlTemplate.Triggers>
  </ControlTemplate>
 </Setter.Value></Setter>
</Style>
'@

Set-Style $appXml $resources 'NavButton' @'
<Style xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" x:Key="NavButton" TargetType="{x:Type Button}">
 <Setter Property="Background" Value="Transparent"/>
 <Setter Property="Foreground" Value="#BDCAD8"/>
 <Setter Property="BorderBrush" Value="Transparent"/>
 <Setter Property="BorderThickness" Value="1"/>
 <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
 <Setter Property="VerticalContentAlignment" Value="Center"/>
 <Setter Property="Padding" Value="13,10"/>
 <Setter Property="Margin" Value="0,0,0,5"/>
 <Setter Property="MinHeight" Value="44"/>
 <Setter Property="FontSize" Value="12"/>
 <Setter Property="FontWeight" Value="SemiBold"/>
 <Setter Property="Cursor" Value="Hand"/>
 <Setter Property="Template"><Setter.Value>
  <ControlTemplate TargetType="Button">
   <Border x:Name="NavBd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="11" Padding="{TemplateBinding Padding}">
    <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="{TemplateBinding VerticalContentAlignment}" TextElement.Foreground="{TemplateBinding Foreground}"/>
   </Border>
   <ControlTemplate.Triggers>
    <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="NavBd" Property="Background" Value="#122F48"/><Setter TargetName="NavBd" Property="BorderBrush" Value="#1E435A"/></Trigger>
    <Trigger Property="IsPressed" Value="True"><Setter TargetName="NavBd" Property="Opacity" Value=".82"/></Trigger>
    <Trigger Property="IsEnabled" Value="False"><Setter TargetName="NavBd" Property="Opacity" Value=".45"/></Trigger>
   </ControlTemplate.Triggers>
  </ControlTemplate>
 </Setter.Value></Setter>
</Style>
'@

Set-Style $appXml $resources 'Card' @'
<Style xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" x:Key="Card" TargetType="{x:Type Border}">
 <Setter Property="Background" Value="#FCFDFE"/>
 <Setter Property="BorderBrush" Value="#E7EDF1"/>
 <Setter Property="BorderThickness" Value="1"/>
 <Setter Property="CornerRadius" Value="16"/>
 <Setter Property="Padding" Value="18"/>
 <Setter Property="Effect"><Setter.Value><DropShadowEffect BlurRadius="18" ShadowDepth="2" Direction="270" Color="#7A8B98" Opacity="0.07"/></Setter.Value></Setter>
</Style>
'@

Set-Style $appXml $resources 'ScanCircleButton' @'
<Style xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" x:Key="ScanCircleButton" TargetType="{x:Type Button}">
 <Setter Property="Width" Value="152"/>
 <Setter Property="Height" Value="152"/>
 <Setter Property="Background" Value="#0F9388"/>
 <Setter Property="Foreground" Value="#FFFFFF"/>
 <Setter Property="BorderBrush" Value="#A6F2E6"/>
 <Setter Property="BorderThickness" Value="6"/>
 <Setter Property="FontSize" Value="16"/>
 <Setter Property="FontWeight" Value="Bold"/>
 <Setter Property="Cursor" Value="Hand"/>
 <Setter Property="Template"><Setter.Value>
  <ControlTemplate TargetType="Button">
   <Border x:Name="ScanBd" Width="152" Height="152" CornerRadius="76" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="6">
    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" TextElement.Foreground="{TemplateBinding Foreground}"/>
   </Border>
   <ControlTemplate.Triggers>
    <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="ScanBd" Property="Background" Value="#0B766F"/><Setter TargetName="ScanBd" Property="BorderBrush" Value="#D5FFF6"/></Trigger>
    <Trigger Property="IsPressed" Value="True"><Setter TargetName="ScanBd" Property="Opacity" Value=".84"/></Trigger>
    <Trigger Property="IsEnabled" Value="False"><Setter TargetName="ScanBd" Property="Opacity" Value=".44"/></Trigger>
   </ControlTemplate.Triggers>
  </ControlTemplate>
 </Setter.Value></Setter>
</Style>
'@

Set-Style $appXml $resources 'ScanModeRadio' @'
<Style xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" x:Key="ScanModeRadio" TargetType="{x:Type RadioButton}">
 <Setter Property="Foreground" Value="#20354A"/>
 <Setter Property="FontFamily" Value="Segoe UI"/>
 <Setter Property="FontSize" Value="11"/>
 <Setter Property="Padding" Value="11,12"/>
 <Setter Property="Margin" Value="4,0"/>
 <Setter Property="Cursor" Value="Hand"/>
 <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
 <Setter Property="VerticalContentAlignment" Value="Center"/>
 <Setter Property="Template"><Setter.Value>
  <ControlTemplate TargetType="{x:Type RadioButton}">
   <Border x:Name="ModeBorder" Background="#FFFFFF" BorderBrush="#E1EAF1" BorderThickness="1" CornerRadius="13" Padding="{TemplateBinding Padding}">
    <Grid>
     <Grid.ColumnDefinitions><ColumnDefinition Width="21"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
     <Grid Width="14" Height="14" VerticalAlignment="Center" HorizontalAlignment="Center">
      <Ellipse x:Name="ModeOuter" Fill="#FFFFFF" Stroke="#A7B7C6" StrokeThickness="1.3"/>
      <Ellipse x:Name="ModeInner" Width="6" Height="6" Fill="#0F9388" Visibility="Collapsed"/>
     </Grid>
     <ContentPresenter Grid.Column="1" VerticalAlignment="Center" HorizontalAlignment="Stretch"/>
    </Grid>
   </Border>
   <ControlTemplate.Triggers>
    <Trigger Property="IsChecked" Value="True">
     <Setter TargetName="ModeBorder" Property="Background" Value="#EFFAF8"/>
     <Setter TargetName="ModeBorder" Property="BorderBrush" Value="#50CDBD"/>
     <Setter TargetName="ModeOuter" Property="Stroke" Value="#0F9388"/>
     <Setter TargetName="ModeInner" Property="Visibility" Value="Visible"/>
    </Trigger>
    <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="ModeBorder" Property="BorderBrush" Value="#8CDCCF"/></Trigger>
    <Trigger Property="IsEnabled" Value="False"><Setter TargetName="ModeBorder" Property="Opacity" Value=".48"/></Trigger>
   </ControlTemplate.Triggers>
  </ControlTemplate>
 </Setter.Value></Setter>
</Style>
'@

Set-Style $appXml $resources 'HeaderLinkButton' @'
<Style xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" x:Key="HeaderLinkButton" TargetType="{x:Type Button}">
 <Setter Property="Background" Value="Transparent"/>
 <Setter Property="Foreground" Value="#50647A"/>
 <Setter Property="BorderBrush" Value="Transparent"/>
 <Setter Property="BorderThickness" Value="0"/>
 <Setter Property="Padding" Value="10,7"/>
 <Setter Property="MinHeight" Value="32"/>
 <Setter Property="FontSize" Value="10"/>
 <Setter Property="FontWeight" Value="SemiBold"/>
 <Setter Property="Cursor" Value="Hand"/>
 <Setter Property="Template"><Setter.Value>
  <ControlTemplate TargetType="Button">
   <Border x:Name="HeaderLinkBorder" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="8" Padding="{TemplateBinding Padding}">
    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" TextElement.Foreground="{TemplateBinding Foreground}"/>
   </Border>
   <ControlTemplate.Triggers>
    <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="HeaderLinkBorder" Property="Background" Value="#EFFAF8"/><Setter TargetName="HeaderLinkBorder" Property="BorderBrush" Value="#B8EAE2"/></Trigger>
    <Trigger Property="IsPressed" Value="True"><Setter TargetName="HeaderLinkBorder" Property="Opacity" Value=".78"/></Trigger>
    <Trigger Property="IsEnabled" Value="False"><Setter TargetName="HeaderLinkBorder" Property="Opacity" Value=".45"/></Trigger>
   </ControlTemplate.Triggers>
  </ControlTemplate>
 </Setter.Value></Setter>
</Style>
'@

$appXml.Save((Resolve-Path $appPath))
$appOutput = Get-Content -Raw $appPath
foreach ($pair in @(
    @('#0D6975', '#0F9388'),
    @('#18B7A4', '#42D8C0'),
    @('#DFF7F3', '#E5FAF5'),
    @('#ECFAF8', '#EFFAF8'),
    @('#BDECE5', '#B7ECE3'),
    @('#0B6975', '#0B766F')
)) { $appOutput = $appOutput.Replace($pair[0], $pair[1]) }
Set-Content -Path $appPath -Value $appOutput -Encoding utf8

# Rebuild the main shell: dark navigation rail, restrained top bar, spacious canvas and a quiet footer.
$mainXml = [System.Xml.XmlDocument]::new()
$mainXml.PreserveWhitespace = $false
$mainXml.Load((Resolve-Path $mainPath))
$ns = [System.Xml.XmlNamespaceManager]::new($mainXml.NameTable)
$ns.AddNamespace('x', 'http://schemas.microsoft.com/winfx/2006/xaml')
$oldShell = $mainXml.SelectSingleNode("//*[@x:Name='AppShell']", $ns)
$pageHost = $mainXml.SelectSingleNode("//*[@x:Name='PageHost']", $ns)
$licenseBanner = $mainXml.SelectSingleNode("//*[@x:Name='HeaderLicenseBanner']", $ns)
$bottomNavigation = $mainXml.SelectSingleNode("//*[@x:Name='BottomNavigation']", $ns)
$oldNavItems = $mainXml.SelectSingleNode("//*[@x:Name='NavItems']", $ns)
if ($null -eq $oldShell -or $null -eq $pageHost -or $null -eq $licenseBanner -or $null -eq $bottomNavigation -or $null -eq $oldNavItems) {
    throw 'Cấu trúc AppShell hiện tại không khớp; từ chối thay thế để tránh mất chức năng điều hướng.'
}
$pageHost.ParentNode.RemoveChild($pageHost) | Out-Null
$licenseBanner.ParentNode.RemoveChild($licenseBanner) | Out-Null
$bottomNavigation.ParentNode.RemoveChild($bottomNavigation) | Out-Null
$oldNavItems.ParentNode.RemoveChild($oldNavItems) | Out-Null

$shellMarkup = @'
<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" x:Name="AppShell" Background="#F3F7FB" UseLayoutRounding="True" SnapsToDevicePixels="True">
 <Grid.RowDefinitions><RowDefinition Height="34"/><RowDefinition Height="*"/></Grid.RowDefinitions>
 <Grid.ColumnDefinitions><ColumnDefinition Width="238"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
 <Border Grid.Row="0" Grid.ColumnSpan="2" Background="#F0F3F4" BorderBrush="#DDE5E9" BorderThickness="0,0,0,1">
  <Grid>
   <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
   <Border Grid.Column="0" Background="Transparent" Padding="16,0,0,0" MouseLeftButtonDown="WindowDragSurface_MouseLeftButtonDown">
    <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
     <Border Width="19" Height="19" CornerRadius="6" Background="#0F9388" Margin="0,0,8,0">
      <TextBlock Text="✦" FontSize="10" FontWeight="Bold" Foreground="#FFFFFF" HorizontalAlignment="Center" VerticalAlignment="Center"/>
     </Border>
     <TextBlock Text="KHÁNG SINH VIRUS" FontSize="9" FontWeight="Bold" Foreground="#43596D" VerticalAlignment="Center"/>
     <TextBlock Text="  ·  4.3.0" FontSize="8" Foreground="#8293A3" VerticalAlignment="Center"/>
    </StackPanel>
   </Border>
   <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center" Margin="0,0,9,0">
    <Button x:Name="MinimizeWindowButton" Style="{StaticResource HeaderLinkButton}" AutomationProperties.AutomationId="MinimizeMainWindow" AutomationProperties.Name="Thu nhỏ" Click="MinimizeMainWindow_Click" Width="34" Height="28" MinHeight="28" Padding="0" FontSize="15" FontWeight="Bold" Margin="0,0,4,0">−</Button>
    <Button x:Name="CloseWindowButton" Style="{StaticResource HeaderLinkButton}" AutomationProperties.AutomationId="CloseMainWindow" AutomationProperties.Name="Đóng ứng dụng" Click="CloseMainWindow_Click" Width="34" Height="28" MinHeight="28" Padding="0" FontSize="17" FontWeight="Bold" Foreground="#B65F68">×</Button>
   </StackPanel>
  </Grid>
 </Border>
 <Border Grid.Row="1" Grid.Column="0" Background="#0A1D31">
  <Grid Margin="18,22,17,18">
   <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
   <StackPanel Grid.Row="0" Margin="2,0,0,29">
    <Grid>
     <Grid.ColumnDefinitions><ColumnDefinition Width="46"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
     <Border Width="44" Height="44" CornerRadius="13" Background="#0F9388" VerticalAlignment="Center">
      <Grid>
       <Path Data="M22,3 L38,9 L37,24 C36,32 30,39 22,42 C14,39 8,32 7,24 L6,9 Z" Fill="#F5FFFE"/>
       <Path Data="M20,11 L24,11 L24,19 L32,19 L32,23 L24,23 L24,32 L20,32 L20,23 L12,23 L12,19 L20,19 Z" Fill="#0F9388"/>
      </Grid>
     </Border>
     <StackPanel Grid.Column="1" VerticalAlignment="Center" Margin="10,0,0,0">
      <TextBlock Text="KHÁNG SINH" FontSize="15" FontWeight="ExtraBold" Foreground="#FFFFFF"/>
      <TextBlock Text="VIRUS" FontSize="15" FontWeight="ExtraBold" Foreground="#58DCC8" Margin="0,-3,0,0"/>
     </StackPanel>
    </Grid>
    <TextBlock Text="LÁ CHẮN MIỄN DỊCH SỐ" FontSize="8" FontWeight="Bold" Foreground="#8FA6B9" Margin="2,10,0,0"/>
   </StackPanel>
   <TextBlock Grid.Row="1" Text="KHÔNG GIAN LÀM VIỆC" FontSize="8" FontWeight="Bold" Foreground="#7991A7" Margin="7,0,0,9"/>
   <StackPanel x:Name="NavItems" Grid.Row="2" Margin="0,0,0,10">
    <Button Style="{StaticResource NavButton}" Tag="Dashboard" AutomationProperties.AutomationId="NavDashboard" Click="BottomNav_Click"><Grid><Grid.ColumnDefinitions><ColumnDefinition Width="30"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions><TextBlock Text="⌂" FontSize="19" VerticalAlignment="Center"/><TextBlock Grid.Column="1" Text="Tổng quan" VerticalAlignment="Center"/></Grid></Button>
    <Button Style="{StaticResource NavButton}" Tag="Scan" Click="BottomNav_Click"><Grid><Grid.ColumnDefinitions><ColumnDefinition Width="30"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions><TextBlock Text="◎" FontSize="18" VerticalAlignment="Center"/><TextBlock Grid.Column="1" Text="Quét bảo vệ" VerticalAlignment="Center"/></Grid></Button>
    <Button Style="{StaticResource NavButton}" Tag="Security" Click="BottomNav_Click"><Grid><Grid.ColumnDefinitions><ColumnDefinition Width="30"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions><TextBlock Text="◈" FontSize="17" VerticalAlignment="Center"/><TextBlock Grid.Column="1" Text="Bảo mật Windows" VerticalAlignment="Center"/></Grid></Button>
    <Button Style="{StaticResource NavButton}" Tag="Advanced" Click="BottomNav_Click"><Grid><Grid.ColumnDefinitions><ColumnDefinition Width="30"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions><TextBlock Text="▦" FontSize="16" VerticalAlignment="Center"/><TextBlock Grid.Column="1" Text="Công cụ bảo vệ" VerticalAlignment="Center"/></Grid></Button>
    <Button Style="{StaticResource NavButton}" Tag="Office" Click="BottomNav_Click"><Grid><Grid.ColumnDefinitions><ColumnDefinition Width="30"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions><TextBlock Text="▤" FontSize="16" VerticalAlignment="Center"/><TextBlock Grid.Column="1" Text="Office &amp; Macro" VerticalAlignment="Center"/></Grid></Button>
    <Button Style="{StaticResource NavButton}" Tag="PcCenter" AutomationProperties.AutomationId="NavPcCenter" Click="OpenPcCenterInline_Click"><Grid><Grid.ColumnDefinitions><ColumnDefinition Width="30"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions><TextBlock Text="◫" FontSize="17" VerticalAlignment="Center"/><TextBlock Grid.Column="1" Text="Trung tâm PC" VerticalAlignment="Center"/></Grid></Button>
    <Button Style="{StaticResource NavButton}" Tag="Quarantine" Click="BottomNav_Click"><Grid><Grid.ColumnDefinitions><ColumnDefinition Width="30"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions><TextBlock Text="▣" FontSize="16" VerticalAlignment="Center"/><TextBlock Grid.Column="1" Text="Khu cách ly" VerticalAlignment="Center"/></Grid></Button>
    <Button Style="{StaticResource NavButton}" Tag="Activity" Click="BottomNav_Click"><Grid><Grid.ColumnDefinitions><ColumnDefinition Width="30"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions><TextBlock Text="≋" FontSize="18" VerticalAlignment="Center"/><TextBlock Grid.Column="1" Text="Nhật ký hoạt động" VerticalAlignment="Center"/></Grid></Button>
    <Button Style="{StaticResource NavButton}" Tag="License" Click="BottomNav_Click"><Grid><Grid.ColumnDefinitions><ColumnDefinition Width="30"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions><TextBlock Text="✧" FontSize="17" VerticalAlignment="Center"/><TextBlock Grid.Column="1" Text="Bản quyền" VerticalAlignment="Center"/></Grid></Button>
    <Button Style="{StaticResource NavButton}" Tag="Help" Click="BottomNav_Click"><Grid><Grid.ColumnDefinitions><ColumnDefinition Width="30"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions><TextBlock Text="?" FontSize="16" FontWeight="Bold" VerticalAlignment="Center"/><TextBlock Grid.Column="1" Text="Trợ giúp" VerticalAlignment="Center"/></Grid></Button>
   </StackPanel>
   <Border Grid.Row="3" Background="#102C43" BorderBrush="#22465F" BorderThickness="1" CornerRadius="14" Padding="13" Margin="0,12,0,16">
    <StackPanel>
     <StackPanel Orientation="Horizontal">
      <Ellipse Width="7" Height="7" Fill="#49D6B9" Margin="0,0,7,0" VerticalAlignment="Center"/>
      <TextBlock Text="ENGINE QUÉT" FontSize="8" FontWeight="Bold" Foreground="#8EA8BD" VerticalAlignment="Center"/>
     </StackPanel>
     <TextBlock Text="Microsoft Defender" FontSize="12" FontWeight="Bold" Foreground="#F5FAFF" Margin="0,7,0,2"/>
     <TextBlock Text="Tận dụng engine bảo vệ có sẵn trong Windows." FontSize="9" Foreground="#A8BDCE" TextWrapping="Wrap"/>
    </StackPanel>
   </Border>
   <StackPanel Grid.Row="4" Margin="2,0,0,0">
    <TextBlock Text="KHÁNG SINH VIRUS 4.3.0" FontSize="8" FontWeight="Bold" Foreground="#8FA6B9"/>
    <TextBlock Text="Tác giả: Nguyễn Anh Duy" FontSize="8" Foreground="#718AA0" Margin="0,3,0,0"/>
   </StackPanel>
  </Grid>
 </Border>
 <Grid Grid.Row="1" Grid.Column="1">
  <Grid.RowDefinitions><RowDefinition Height="76"/><RowDefinition Height="*"/><RowDefinition Height="27"/></Grid.RowDefinitions>
  <Border Grid.Row="0" Background="#F2F5F6" BorderBrush="#DDE5E9" BorderThickness="0,0,0,1">
   <Grid Margin="27,0,27,0">
    <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
    <StackPanel VerticalAlignment="Center">
     <TextBlock Text="KHÔNG GIAN BẢO VỆ" FontSize="8" FontWeight="Bold" Foreground="#0F9388"/>
     <TextBlock Text="An ninh kỹ thuật số" FontSize="16" FontWeight="Bold" Foreground="#172A3F" Margin="0,3,0,0"/>
    </StackPanel>
    <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
     <Border x:Name="HeaderLicenseHost" VerticalAlignment="Center" Margin="0,0,10,0"/>
     <Button Style="{StaticResource SecondaryButton}" Click="GoSecurity_Click" Margin="0,0,8,0">Bảo mật Windows</Button>
     <Button Style="{StaticResource HeaderLinkButton}" Tag="Help" Click="BottomNav_Click">Trợ giúp  ↗</Button>
    </StackPanel>
   </Grid>
  </Border>
  <Border Grid.Row="1" Background="#F4F6F7">
   <Grid x:Name="PageViewport" ClipToBounds="True"/>
  </Border>
  <Border Grid.Row="2" Background="#FFFFFF" BorderBrush="#E5EBF1" BorderThickness="0,1,0,0" Padding="25,0">
   <Grid>
    <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
    <TextBlock Text="MICROSOFT DEFENDER ENGINE  ·  WINDOWS x64" FontSize="8" FontWeight="SemiBold" Foreground="#8494A5" VerticalAlignment="Center"/>
    <TextBlock Grid.Column="1" Text="TÁC GIẢ: NGUYỄN ANH DUY" FontSize="8" FontWeight="Bold" Foreground="#8494A5" VerticalAlignment="Center"/>
   </Grid>
  </Border>
  <StackPanel x:Name="CollapsedNavigationHost" Visibility="Collapsed"/>
 </Grid>
</Grid>
'@
foreach ($label in @('Tổng quan','Quét bảo vệ','Bảo mật Windows','Công cụ bảo vệ','Office &amp; Macro','Khu cách ly','Nhật ký hoạt động','Bản quyền','Trợ giúp')) {
    $shellMarkup = $shellMarkup.Replace(('Text="' + $label + '"'), ('Text="' + $label + '" Foreground="#BDCAD8"'))
}
foreach ($glyph in @('⌂','◎','◈','▦','▤','▣','≋','✧','?')) {
    $shellMarkup = $shellMarkup.Replace(('Text="' + $glyph + '"'), ('Text="' + $glyph + '" Foreground="#BDCAD8"'))
}

$newShell = New-XamlNode $mainXml $shellMarkup
[void]$oldShell.ParentNode.ReplaceChild($newShell, $oldShell)
$viewport = $mainXml.SelectSingleNode("//*[@x:Name='PageViewport']", $ns)
$licenseHost = $mainXml.SelectSingleNode("//*[@x:Name='HeaderLicenseHost']", $ns)
$collapsedHost = $mainXml.SelectSingleNode("//*[@x:Name='CollapsedNavigationHost']", $ns)
if ($null -eq $viewport -or $null -eq $licenseHost -or $null -eq $collapsedHost) { throw 'Không tìm thấy vùng lắp ghép giao diện mới.' }
$pageHost.SetAttribute('Margin', '23,20,23,20')
$pageHost.SetAttribute('Background', 'Transparent')
[void]$viewport.AppendChild($pageHost)
$licenseBanner.SetAttribute('Width', '205')
$licenseBanner.SetAttribute('Height', '34')
$licenseBanner.SetAttribute('CornerRadius', '10')
$licenseBanner.SetAttribute('Background', '#0E817A')
$licenseBanner.SetAttribute('BorderBrush', '#56D9C7')
[void]$licenseHost.AppendChild($licenseBanner)
[void]$collapsedHost.AppendChild($bottomNavigation)

# Replace the legacy sparse scan page with a balanced hero, scan modes and live progress card.
$scanMarkup = @'
<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" x:Name="ScanPage" Visibility="Visible">
 <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" PanningMode="VerticalOnly">
  <StackPanel>
   <Grid Margin="0,0,0,15">
    <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
    <StackPanel>
     <TextBlock Text="TRUNG TÂM QUÉT" Style="{StaticResource Eyebrow}"/>
     <TextBlock Text="Quét và bảo vệ thiết bị" FontSize="25" FontWeight="Bold" Foreground="#172A3F" Margin="0,3,0,2"/>
     <TextBlock Text="Chọn phạm vi kiểm tra bằng Microsoft Defender." FontSize="11" Foreground="#6F8194"/>
    </StackPanel>
    <Border Grid.Column="1" Background="#E7F8F4" BorderBrush="#C6EDE4" BorderThickness="1" CornerRadius="10" Padding="12,7" VerticalAlignment="Center">
     <StackPanel Orientation="Horizontal"><Ellipse Width="7" Height="7" Fill="#159C81" Margin="0,0,7,0" VerticalAlignment="Center"/><TextBlock Text="DEFENDER ENGINE" FontSize="8" FontWeight="Bold" Foreground="#167D72" VerticalAlignment="Center"/></StackPanel>
    </Border>
   </Grid>
   <Border CornerRadius="20" Padding="24,20" Margin="0,0,0,15" BorderThickness="1" BorderBrush="#1E4A60">
    <Border.Background><LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="#0A1E33" Offset="0"/><GradientStop Color="#123A50" Offset=".66"/><GradientStop Color="#0E555C" Offset="1"/></LinearGradientBrush></Border.Background>
    <Grid MinHeight="190">
     <Grid.ColumnDefinitions><ColumnDefinition Width="1.3*"/><ColumnDefinition Width=".9*"/></Grid.ColumnDefinitions>
     <StackPanel VerticalAlignment="Center" Margin="0,0,12,0">
      <Border Background="#183F51" BorderBrush="#2D6B77" BorderThickness="1" CornerRadius="8" Padding="10,5" HorizontalAlignment="Left" Margin="0,0,0,12">
       <TextBlock Text="BẢO VỆ CHỦ ĐỘNG  ·  DIGITAL IMMUNITY" FontSize="8" FontWeight="Bold" Foreground="#7BE3D1"/>
      </Border>
      <TextBlock Text="Kiểm tra an toàn.&#10;Yên tâm sử dụng." FontSize="27" FontWeight="Bold" Foreground="#FFFFFF" TextWrapping="Wrap" LineHeight="32"/>
      <TextBlock Text="Bắt đầu một lượt quét để Microsoft Defender kiểm tra thiết bị. Bạn có thể quét nhanh, toàn bộ máy hoặc tự chọn vị trí." FontSize="10" Foreground="#C2D5E1" TextWrapping="Wrap" MaxWidth="440" Margin="0,9,0,12"/>
      <WrapPanel>
       <TextBlock Text="●  Quét theo phạm vi" FontSize="9" FontWeight="SemiBold" Foreground="#9FEADB" Margin="0,0,16,0"/>
       <TextBlock Text="●  Theo dõi tiến trình" FontSize="9" FontWeight="SemiBold" Foreground="#9FEADB"/>
      </WrapPanel>
     </StackPanel>
     <Grid Grid.Column="1" HorizontalAlignment="Center" VerticalAlignment="Center" Width="190" Height="190">
      <Ellipse Width="186" Height="186" Stroke="#2F7882" StrokeThickness="1" Opacity=".45"/>
      <Ellipse Width="160" Height="160" Stroke="#5AB9B3" StrokeThickness="1" Opacity=".5"/>
      <Ellipse Width="138" Height="138" Fill="#174E5A" Stroke="#78DCCC" StrokeThickness="2" Opacity=".78"/>
      <Ellipse Width="116" Height="116" Fill="#0F9388" Stroke="#C8FFF4" StrokeThickness="4"/>
      <Path Data="M58,13 L98,27 L96,61 C94,83 78,101 58,111 C38,101 22,83 20,61 L18,27 Z" Fill="#F2FFFC" Width="54" Height="58" Stretch="Fill"/>
      <Button x:Name="ScanStartButton" Width="152" Height="152" Style="{StaticResource ScanCircleButton}" Click="StartSelectedScanMode_Click" Background="#159F94" BorderBrush="#B5F7EC" HorizontalAlignment="Center" VerticalAlignment="Center">
       <StackPanel HorizontalAlignment="Center"><TextBlock Text="⛨" FontSize="17" FontWeight="Bold" Foreground="#D5FFF8" HorizontalAlignment="Center"/><TextBlock Text="QUÉT" FontSize="18" FontWeight="ExtraBold" Foreground="#FFFFFF" HorizontalAlignment="Center"/><TextBlock Text="NGAY" FontSize="8" FontWeight="Bold" Foreground="#D5FFF8" HorizontalAlignment="Center"/></StackPanel>
      </Button>
      <Button x:Name="CancelScanButton" Width="152" Height="152" Style="{StaticResource ScanCircleButton}" Background="#0F766E" Click="CancelScan_Click" IsEnabled="False" Visibility="Collapsed" HorizontalAlignment="Center" VerticalAlignment="Center">
       <StackPanel HorizontalAlignment="Center"><TextBlock Text="DỪNG" FontSize="18" FontWeight="ExtraBold" Foreground="#FFFFFF" HorizontalAlignment="Center"/><TextBlock Text="TÁC VỤ" FontSize="9" FontWeight="Bold" Foreground="#D5FFF8" HorizontalAlignment="Center"/></StackPanel>
      </Button>
     </Grid>
    </Grid>
   </Border>
   <Grid>
    <Grid.ColumnDefinitions><ColumnDefinition Width="1.22*"/><ColumnDefinition Width=".88*"/></Grid.ColumnDefinitions>
    <Border Grid.Column="0" Style="{StaticResource Card}" Margin="0,0,7,0">
     <StackPanel>
      <Grid Margin="0,0,0,11">
       <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
       <StackPanel><TextBlock Text="PHẠM VI QUÉT" FontSize="12" FontWeight="Bold" Foreground="#1D3147"/><TextBlock Text="Chọn cách kiểm tra phù hợp" FontSize="9" Foreground="#8494A5" Margin="0,3,0,0"/></StackPanel>
       <TextBlock Grid.Column="1" Text="3 CHẾ ĐỘ" FontSize="8" FontWeight="Bold" Foreground="#8B9AAA" VerticalAlignment="Center"/>
      </Grid>
      <UniformGrid x:Name="ScanModePanel" Columns="3">
       <RadioButton x:Name="ScanQuickOption" GroupName="ScanMode" IsChecked="True" Style="{StaticResource ScanModeRadio}" Checked="ScanMode_Changed">
        <StackPanel><TextBlock Text="Quét nhanh" FontSize="11" FontWeight="Bold" Foreground="#1F354A"/><TextBlock Text="Kiểm tra các khu vực Windows thường gặp." FontSize="8" Foreground="#728499" TextWrapping="Wrap" Margin="0,4,0,0"/></StackPanel>
       </RadioButton>
       <RadioButton x:Name="ScanFullOption" GroupName="ScanMode" Style="{StaticResource ScanModeRadio}" Checked="ScanMode_Changed">
        <StackPanel><TextBlock Text="Toàn bộ máy" FontSize="11" FontWeight="Bold" Foreground="#1F354A"/><TextBlock Text="Quét toàn bộ hệ thống; có thể mất thời gian." FontSize="8" Foreground="#728499" TextWrapping="Wrap" Margin="0,4,0,0"/></StackPanel>
       </RadioButton>
       <RadioButton x:Name="ScanCustomOption" GroupName="ScanMode" Style="{StaticResource ScanModeRadio}" Checked="ScanMode_Changed">
        <StackPanel><TextBlock Text="Tùy chọn" FontSize="11" FontWeight="Bold" Foreground="#1F354A"/><TextBlock Text="Chọn tệp hoặc thư mục cần kiểm tra." FontSize="8" Foreground="#728499" TextWrapping="Wrap" Margin="0,4,0,0"/></StackPanel>
       </RadioButton>
      </UniformGrid>
      <Border x:Name="ScanTargetPickerPanel" Visibility="Collapsed" Background="#F7FAFC" BorderBrush="#E0EAF1" BorderThickness="1" CornerRadius="11" Padding="11" Margin="0,10,0,0">
       <StackPanel>
        <Grid Margin="0,0,0,6"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions><TextBlock Text="VỊ TRÍ ĐÃ CHỌN" FontSize="8" FontWeight="Bold" Foreground="#6D8094"/><TextBlock Grid.Column="1" Text="Tệp / thư mục" FontSize="8" Foreground="#97A6B4"/></Grid>
        <ListBox x:Name="SelectedTargets" Height="55" BorderBrush="#DDE7EF" Background="#FFFFFF" FontSize="9" ScrollViewer.VerticalScrollBarVisibility="Auto" ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
        <WrapPanel Margin="0,7,0,0">
         <Button Style="{StaticResource SecondaryButton}" Click="SelectFolder_Click" Margin="0,0,6,0" Padding="10,5" MinHeight="30">Chọn thư mục</Button>
         <Button Style="{StaticResource SecondaryButton}" Click="SelectFiles_Click" Margin="0,0,6,0" Padding="10,5" MinHeight="30">Chọn tệp</Button>
         <Button Style="{StaticResource SecondaryButton}" Click="ClearTargets_Click" Padding="10,5" MinHeight="30">Xóa danh sách</Button>
        </WrapPanel>
       </StackPanel>
      </Border>
      <Border Background="#F5F9FC" CornerRadius="9" Padding="10,8" Margin="0,11,0,0">
       <Grid><Grid.ColumnDefinitions><ColumnDefinition Width="18"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions><TextBlock Text="i" FontSize="12" FontWeight="Bold" Foreground="#0F9388"/><TextBlock x:Name="ScanModeHint" Grid.Column="1" Text="Quét nhanh kiểm tra các khu vực Windows thường bị mã độc tác động. Có thể chuyển sang quét toàn bộ khi cần kiểm tra sâu hơn." FontSize="9" Foreground="#60758A" TextWrapping="Wrap"/></Grid>
      </Border>
     </StackPanel>
    </Border>
    <Border Grid.Column="1" Style="{StaticResource Card}" Margin="7,0,0,0">
     <StackPanel>
      <Grid Margin="0,0,0,9"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions><StackPanel><TextBlock Text="TIẾN TRÌNH QUÉT" FontSize="12" FontWeight="Bold" Foreground="#1D3147"/><TextBlock Text="Theo dõi tác vụ hiện tại" FontSize="9" Foreground="#8494A5" Margin="0,3,0,0"/></StackPanel><TextBlock x:Name="ScanElapsedText" Grid.Column="1" Text="00:00:00" FontSize="11" FontWeight="Bold" Foreground="#1B4051" VerticalAlignment="Center"/></Grid>
      <Border Background="#F5F9FC" CornerRadius="10" Padding="11" Margin="0,0,0,9">
       <StackPanel><TextBlock Text="ĐANG KIỂM TRA" FontSize="8" FontWeight="Bold" Foreground="#8294A6"/><TextBlock x:Name="ScanTargetText" Text="Sẵn sàng. Chọn phạm vi quét rồi nhấn QUÉT NGAY." FontSize="10" FontWeight="SemiBold" Foreground="#2A4055" TextWrapping="Wrap" MinHeight="31" Margin="0,5,0,3"/><ProgressBar x:Name="ScanProgress" Height="8" Minimum="0" Maximum="100" Value="0" IsIndeterminate="False" Foreground="#0F9388" Background="#DDE8EF" BorderThickness="0" Margin="0,3,0,5"/><TextBlock x:Name="ScanProgressText" Text="Chưa có lần quét nào." FontSize="9" Foreground="#718499" TextWrapping="Wrap"/></StackPanel>
      </Border>
      <TextBlock Text="KẾT QUẢ GẦN NHẤT" FontSize="8" FontWeight="Bold" Foreground="#8394A5" Margin="1,0,0,5"/>
      <TextBlock x:Name="ScanResultSummaryText" Text="Kết quả chi tiết được lưu trong mục Nhật ký hoạt động." FontSize="9" Foreground="#536A7E" TextWrapping="Wrap" MinHeight="34"/>
      <Border Background="#EAF7F4" CornerRadius="9" Padding="10,8" Margin="0,9,0,0">
       <StackPanel><TextBlock Text="LƯU Ý BẢO VỆ" FontSize="8" FontWeight="Bold" Foreground="#147C72"/><TextBlock Text="Việc phát hiện và xử lý do Microsoft Defender thực hiện theo chính sách Windows." FontSize="9" Foreground="#52786F" TextWrapping="Wrap" Margin="0,3,0,0"/></StackPanel>
      </Border>
      <StackPanel Visibility="Collapsed"><TextBlock x:Name="ScanStatus" Text="Sẵn sàng"/><TextBlock x:Name="ScanScopeText" Text="Chưa chạy"/><TextBlock x:Name="ScanExitCodeText" Text="—"/><TextBlock x:Name="ScanProtectionText" Text="Theo Microsoft Defender"/></StackPanel>
     </StackPanel>
    </Border>
   </Grid>
   <Grid Margin="0,12,0,0">
    <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
    <TextBlock Text="Mẹo: chạy quét nhanh định kỳ và kiểm tra Bảo mật Windows nếu có cảnh báo." FontSize="9" Foreground="#8091A2" VerticalAlignment="Center"/>
    <WrapPanel Grid.Column="1"><Button Style="{StaticResource HeaderLinkButton}" Tag="Help" Click="BottomNav_Click">Hướng dẫn  ›</Button><Button Style="{StaticResource HeaderLinkButton}" Click="GoSecurity_Click">Bảo mật Windows  ›</Button></WrapPanel>
   </Grid>
  </StackPanel>
 </ScrollViewer>
</Grid>
'@
Replace-NamedNode $mainXml $ns 'ScanPage' $scanMarkup

# Replace the post-activation dashboard with a real overview instead of an almost empty form.
$dashboardMarkup = @'
<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" x:Name="DashboardPage" Visibility="Collapsed">
 <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
  <StackPanel>
   <Grid Margin="0,0,0,14"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions><StackPanel><TextBlock Text="TRUNG TÂM BẢO VỆ" Style="{StaticResource Eyebrow}"/><TextBlock Text="Tổng quan bảo mật" FontSize="25" FontWeight="Bold" Foreground="#172A3F" Margin="0,3,0,2"/><TextBlock Text="Theo dõi tình trạng bảo vệ và các công cụ quan trọng trên thiết bị." FontSize="10" Foreground="#718499"/></StackPanel><TextBlock Grid.Column="1" Text="4.3.0  ·  WINDOWS x64" FontSize="8" FontWeight="Bold" Foreground="#8798A8" VerticalAlignment="Center"/></Grid>
   <Border CornerRadius="20" Padding="24,21" Margin="0,0,0,14" BorderThickness="1" BorderBrush="#1E4A60">
    <Border.Background><LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="#0A1E33" Offset="0"/><GradientStop Color="#123A50" Offset=".68"/><GradientStop Color="#0E555C" Offset="1"/></LinearGradientBrush></Border.Background>
    <Grid MinHeight="185"><Grid.ColumnDefinitions><ColumnDefinition Width="1.35*"/><ColumnDefinition Width=".8*"/></Grid.ColumnDefinitions>
     <StackPanel VerticalAlignment="Center" Margin="0,0,18,0">
      <Border Background="#183F51" BorderBrush="#2D6B77" BorderThickness="1" CornerRadius="8" Padding="10,5" HorizontalAlignment="Left" Margin="0,0,0,11"><TextBlock Text="DIGITAL IMMUNITY  ·  KHÁNG SINH VIRUS" FontSize="8" FontWeight="Bold" Foreground="#7BE3D1"/></Border>
      <TextBlock Text="Lá chắn số cho&#10;thiết bị của bạn." FontSize="28" FontWeight="Bold" Foreground="#FFFFFF" LineHeight="32"/>
      <TextBlock Text="Kiểm tra tình trạng bảo vệ, khởi chạy quét hoặc mở các công cụ phân tích khi cần." FontSize="10" Foreground="#C2D5E1" TextWrapping="Wrap" MaxWidth="470" Margin="0,8,0,13"/>
      <WrapPanel><Button Style="{StaticResource PrimaryButton}" Click="QuickScan_Click" Margin="0,0,8,0">◎  Quét nhanh</Button><Button Style="{StaticResource SecondaryButton}" Click="GoScan_Click">Tùy chọn quét  →</Button></WrapPanel>
     </StackPanel>
     <Grid Grid.Column="1" Width="175" Height="175" HorizontalAlignment="Center" VerticalAlignment="Center">
      <Ellipse Width="172" Height="172" Stroke="#3C8390" StrokeThickness="1" Opacity=".5"/><Ellipse Width="145" Height="145" Stroke="#6AC9BE" StrokeThickness="1" Opacity=".45"/><Ellipse Width="117" Height="117" Fill="#174E5A" Stroke="#81DFD0" StrokeThickness="2"/>
      <Path Data="M58,5 L102,20 L100,57 C98,82 81,103 58,114 C35,103 18,82 16,57 L14,20 Z" Fill="#F2FFFC" Width="77" Height="84" Stretch="Fill"/>
      <Ellipse Width="9" Height="9" Fill="#65E4CE" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="22,27,0,0"/><Ellipse Width="7" Height="7" Fill="#9BEDE2" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,14,0"/><Ellipse Width="6" Height="6" Fill="#65E4CE" HorizontalAlignment="Left" VerticalAlignment="Bottom" Margin="0,0,0,32"/>
     </Grid>
    </Grid>
   </Border>
   <UniformGrid Columns="3" Margin="0,0,0,14">
    <Border Style="{StaticResource Card}" Margin="0,0,6,0"><StackPanel><TextBlock Text="TRẠNG THÁI BẢO VỆ" FontSize="8" FontWeight="Bold" Foreground="#8293A4"/><TextBlock x:Name="ProtectionStatusText" Text="Đang kiểm tra…" FontSize="19" FontWeight="Bold" Foreground="#16865B" Margin="0,8,0,3"/><TextBlock Text="Đọc từ Windows Security Center" FontSize="9" Foreground="#8293A4"/></StackPanel></Border>
    <Border Style="{StaticResource Card}" Margin="5,0"><StackPanel><TextBlock Text="ENGINE QUÉT" FontSize="8" FontWeight="Bold" Foreground="#8293A4"/><TextBlock Text="Microsoft Defender" FontSize="17" FontWeight="Bold" Foreground="#1E354A" Margin="0,8,0,3"/><TextBlock Text="Engine bảo vệ tích hợp Windows" FontSize="9" Foreground="#8293A4"/></StackPanel></Border>
    <Border Style="{StaticResource Card}" Margin="6,0,0,0"><StackPanel><TextBlock Text="OFFICE &amp; MACRO" FontSize="8" FontWeight="Bold" Foreground="#8293A4"/><TextBlock Text="Phân tích cấu trúc" FontSize="16" FontWeight="Bold" Foreground="#1E354A" Margin="0,8,0,3"/><TextBlock Text="Kiểm tra macro và thành phần tài liệu" FontSize="9" Foreground="#8293A4"/></StackPanel></Border>
   </UniformGrid>
   <Grid>
    <Grid.ColumnDefinitions><ColumnDefinition Width="1.25*"/><ColumnDefinition Width=".9*"/></Grid.ColumnDefinitions>
    <Border Grid.Column="0" Style="{StaticResource Card}" Margin="0,0,7,0">
     <StackPanel><TextBlock Text="CÔNG CỤ BẢO VỆ" FontSize="12" FontWeight="Bold" Foreground="#1F3449" Margin="0,0,0,5"/><TextBlock Text="Mở nhanh những khu vực bạn thường sử dụng." FontSize="9" Foreground="#8293A4" Margin="0,0,0,12"/>
      <UniformGrid Columns="2"><Button Style="{StaticResource SecondaryButton}" Margin="0,0,5,6" Click="GoSecurity_Click">◈  Bảo mật Windows</Button><Button Style="{StaticResource SecondaryButton}" Margin="5,0,0,6" Click="GoOffice_Click">▤  Office &amp; Macro</Button><Button Style="{StaticResource SecondaryButton}" Margin="0,6,5,0" Click="GoQuarantine_Click">▣  Khu cách ly</Button><Button Style="{StaticResource SecondaryButton}" Margin="5,6,0,0" Click="GoActivity_Click">≋  Nhật ký hoạt động</Button></UniformGrid>
      <WrapPanel Margin="0,14,0,0"><Button Style="{StaticResource HeaderLinkButton}" AutomationProperties.AutomationId="OpenAiDefenseInline" Click="OpenAiDefenseInline_Click">AI Defense  ↗</Button><Button Style="{StaticResource HeaderLinkButton}" AutomationProperties.AutomationId="OpenPcCenterInline" Click="OpenPcCenterInline_Click">Trung tâm PC  ↗</Button><Button Style="{StaticResource HeaderLinkButton}" Tag="Help" Click="BottomNav_Click">Hướng dẫn  ↗</Button></WrapPanel>
     </StackPanel>
    </Border>
    <Border Grid.Column="1" Style="{StaticResource Card}" Margin="7,0,0,0">
     <StackPanel><Grid Margin="0,0,0,9"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions><TextBlock Text="TIẾN TRÌNH TÁC VỤ" FontSize="8" FontWeight="Bold" Foreground="#8293A4"/><TextBlock Text="LIVE" Grid.Column="1" FontSize="8" FontWeight="Bold" Foreground="#0F9388"/></Grid>
      <TextBlock x:Name="DashboardStatus" Text="Chưa có tác vụ đang chạy" FontSize="14" FontWeight="Bold" Foreground="#1E354A" TextWrapping="Wrap" Margin="0,3,0,7"/>
      <ProgressBar x:Name="DashboardProgress" Height="8" Minimum="0" Maximum="100" Value="0" Foreground="#0F9388" Background="#E2EAF1" Margin="0,7,0,8"/>
      <TextBlock x:Name="DashboardProgressText" Text="Sẵn sàng" FontSize="9" Foreground="#718499" TextWrapping="Wrap"/>
      <Border Background="#F5F9FC" CornerRadius="9" Padding="10" Margin="0,13,0,0"><StackPanel><TextBlock Text="HOẠT ĐỘNG GẦN ĐÂY" FontSize="8" FontWeight="Bold" Foreground="#8193A5"/><ListBox x:Name="RecentLog" BorderThickness="0" Background="Transparent" MaxHeight="115" ScrollViewer.HorizontalScrollBarVisibility="Disabled" ScrollViewer.VerticalScrollBarVisibility="Auto" Margin="0,6,0,0"><ListBox.ItemTemplate><DataTemplate><TextBlock Text="{Binding}" TextWrapping="Wrap" Foreground="#536A7E" FontSize="9" Margin="2,4"/></DataTemplate></ListBox.ItemTemplate></ListBox></StackPanel></Border>
      <Button Style="{StaticResource HeaderLinkButton}" HorizontalAlignment="Left" Margin="0,7,0,0" Click="GoActivity_Click">Xem toàn bộ nhật ký  →</Button>
     </StackPanel>
    </Border>
   </Grid>
  </StackPanel>
 </ScrollViewer>
</Grid>
'@
Replace-NamedNode $mainXml $ns 'DashboardPage' $dashboardMarkup

# Keep the original workspaces but refresh the global canvas, page surfaces and shared typographic rhythm.
$mainXml.DocumentElement.SetAttribute('Title', 'KHÁNG SINH VIRUS 4.3.0 · Lá chắn miễn dịch số')
$mainXml.DocumentElement.SetAttribute('Width', '1360')
$mainXml.DocumentElement.SetAttribute('Height', '860')
$mainXml.DocumentElement.SetAttribute('MinWidth', '1120')
$mainXml.DocumentElement.SetAttribute('MinHeight', '720')
$mainXml.DocumentElement.SetAttribute('Background', '#F3F7FB')
$mainXml.DocumentElement.SetAttribute('ResizeMode', 'NoResize')
$mainXml.DocumentElement.SetAttribute('WindowStyle', 'None')
$mainXml.DocumentElement.SetAttribute('WindowState', 'Normal')
$mainXml.DocumentElement.SetAttribute('Foreground', '#17283C')
$mainXml.Save((Resolve-Path $mainPath))
$mainOutput = (Get-Content -Raw $mainPath).Replace('4.0.0', '4.3.0')
if (-not $mainOutput.Contains('Click="OpenAiDefense_Click"')) { throw 'Không tìm thấy lối vào AI Defense trên trang tổng quan.' }
$mainOutput = $mainOutput.Replace('Click="OpenAiDefense_Click"', 'AutomationProperties.AutomationId="OpenAiDefenseInline" AutomationProperties.Name="AI Defense" Click="OpenAiDefenseInline_Click"')
foreach ($pair in @(
    @('#0D6975', '#0F9388'),
    @('#18B7A4', '#42D8C0'),
    @('#DFF7F3', '#E5FAF5'),
    @('#ECFAF8', '#EFFAF8'),
    @('#BDECE5', '#B7ECE3'),
    @('#F3F7FA', '#F3F7FB')
)) { $mainOutput = $mainOutput.Replace($pair[0], $pair[1]) }
Set-Content -Path $mainPath -Value $mainOutput -Encoding utf8

# Replace the old pink navigation-state color and size the initial window for modern workspaces.
$code = Get-Content -Raw $mainCodePath
$newNav = @'
        foreach (var nav in NavItems.Children.OfType<Button>())
        {
            var selected = string.Equals(nav.Tag as string, page, StringComparison.Ordinal);
            nav.Background = selected ? new SolidColorBrush(Color.FromRgb(23, 59, 83)) : Brushes.Transparent;
            nav.BorderBrush = selected ? new SolidColorBrush(Color.FromRgb(45, 102, 119)) : Brushes.Transparent;
            nav.Foreground = selected ? new SolidColorBrush(Color.FromRgb(93, 229, 207)) : new SolidColorBrush(Color.FromRgb(189, 202, 216));
            if (nav.Content is Grid navContent)
            {
                foreach (var label in navContent.Children.OfType<TextBlock>())
                    label.Foreground = nav.Foreground;
            }
        }
'@
$navPattern = '(?s)        foreach \(var nav in NavItems\.Children\.OfType<Button>\(\)\)\s*\{.*?        \}'
$navMatches = [regex]::Matches($code, $navPattern)
if ($navMatches.Count -ne 1) { throw "Không tìm thấy duy nhất một vòng lặp điều hướng để đồng bộ màu mới (tìm thấy $($navMatches.Count))." }
$code = $code.Remove($navMatches[0].Index, $navMatches[0].Length).Insert($navMatches[0].Index, $newNav.TrimEnd())
$code = $code.Replace('MinWidth = Math.Min(900, availableWidth);', 'MinWidth = Math.Min(1120, availableWidth);')
$code = $code.Replace('MinHeight = Math.Min(600, availableHeight);', 'MinHeight = Math.Min(720, availableHeight);')
$code = $code.Replace('Width = Math.Min(1024, availableWidth);', 'Width = Math.Min(1360, availableWidth);')
$code = $code.Replace('Height = Math.Min(700, availableHeight);', 'Height = Math.Min(860, availableHeight);')
$code = $code.Replace('ResizeMode = ResizeMode.CanResize;', 'ResizeMode = ResizeMode.NoResize;')
$code = $code.Replace('WindowStyle = WindowStyle.SingleBorderWindow;', 'WindowStyle = WindowStyle.None;')
$code = [regex]::Replace($code, 'if \(workArea\.Width < [0-9]+ \|\| workArea\.Height < [0-9]+\)\s*WindowState = WindowState\.Maximized;', '')

$code = $code.Replace('if (workArea.Width < 1120 || workArea.Height < 780)', 'if (workArea.Width < 1200 || workArea.Height < 800)')
$code = $code.Replace('KHÁNG SINH VIRUS 4.0.0', 'KHÁNG SINH VIRUS 4.3.0')
$code = $code.Replace('HeaderLicenseBanner.Background = new SolidColorBrush(Color.FromRgb(13, 105, 117));', 'HeaderLicenseBanner.Background = new SolidColorBrush(Color.FromRgb(14, 129, 122));')

# The UI Automation smoke binary may open Dashboard on clean CI hosts without a paid
# license. This compile-time-only exception is not enabled in the shipped installer.
$licenseGateMarker = 'if (_licenseGateReady && page != "License" && page != "Scan" && page != "Help")'
if (-not $code.Contains($licenseGateMarker)) { throw 'Could not locate the license gate for the isolated UI smoke-test build.' }
$licenseGateTestVariant = @'
#if RED_SHIELD_UI_SMOKE_TEST
        if (_licenseGateReady && page != "License" && page != "Scan" && page != "Help" && page != "Dashboard")
#else
        if (_licenseGateReady && page != "License" && page != "Scan" && page != "Help")
#endif
'@
$code = $code.Replace($licenseGateMarker, $licenseGateTestVariant.TrimEnd())
Set-Content -Path $mainCodePath -Value $code -Encoding utf8

# Bring AI Defense and PC Center onto the same visual system while preserving their services and workflows.
foreach ($path in @($aiPath, $pcPath)) {
    $text = Get-Content -Raw $path
    $text = $text.Replace('KHÁNG SINH VIRUS 4.0.0', 'KHÁNG SINH VIRUS 4.3.0')
    $text = $text.Replace('#F3F7FA', '#F3F7FB')
    $text = $text.Replace('#0D6975', '#0F9388')
    $text = $text.Replace('#18B7A4', '#42D8C0')
    $text = $text.Replace('#DFF7F3', '#E5FAF5')
    $text = $text.Replace('#ECFAF8', '#EFFAF8')
    $text = $text.Replace('#0B1B2E', '#0A1D31')
    $text = $text.Replace('#102840', '#102C43')
    $text = $text.Replace('#24445B', '#294A64')
    $text = $text.Replace('Color.FromRgb(13, 105, 117)', 'Color.FromRgb(15, 147, 136)')
    $text = $text.Replace('Color.FromRgb(241, 243, 244)', 'Color.FromRgb(243, 247, 251)')
    $text = $text.Replace('Color.FromRgb(247, 249, 252)', 'Color.FromRgb(244, 248, 251)')
    $text = $text.Replace('Color.FromRgb(8, 15, 27)', 'Color.FromRgb(10, 29, 49)')
    $text = $text.Replace('Color.FromRgb(17, 28, 46)', 'Color.FromRgb(16, 44, 67)')
    $text = $text.Replace('Color.FromRgb(22, 36, 57)', 'Color.FromRgb(28, 62, 86)')
    $text = $text.Replace('new CornerRadius(5)', 'new CornerRadius(12)')
    $text = $text.Replace('new CornerRadius(4)', 'new CornerRadius(10)')
    $text = $text.Replace('new Thickness(18, 14, 18, 14)', 'new Thickness(24, 20, 24, 20)')
    Set-Content -Path $path -Value $text -Encoding utf8
}

# Update build, installer and assembly versions only; internal namespace and stable installer AppId remain unchanged.
$versionFiles = @('.\Wpf\RedShield.Desktop.csproj', '.\Installer\RedShield.iss', '.\build.ps1')
foreach ($path in $versionFiles) {
    $text = Get-Content -Raw $path
    $text = $text.Replace('4.0.0', '4.3.0')
    $text = [regex]::Replace($text, 'KhangSinhVirus_4\.0\.0', 'KhangSinhVirus_4.3.0')
    Set-Content -Path $path -Value $text -Encoding utf8
}

# Add an opt-in compile-time flag used only by the dedicated Windows UI smoke-test binary.
$projectPath = '.\\Wpf\\RedShield.Desktop.csproj'
$project = Get-Content -Raw $projectPath
if (-not $project.Contains('RedShieldUiSmokeTest')) {
    $smokeProperty = @'
  <PropertyGroup Condition="'$(RedShieldUiSmokeTest)' == 'true'">
    <DefineConstants>$(DefineConstants);RED_SHIELD_UI_SMOKE_TEST</DefineConstants>
  </PropertyGroup>
'@
    $project = $project.Replace('</Project>', $smokeProperty + [Environment]::NewLine + '</Project>')
    Set-Content -Path $projectPath -Value $project -Encoding utf8
}

# Parse the modified XAML and assert that the shell, primary actions and existing event hooks survive.
[xml]$null = Get-Content -Raw $mainPath
[xml]$null = Get-Content -Raw $appPath
$finalMain = Get-Content -Raw $mainPath
$finalApp = Get-Content -Raw $appPath
$finalCode = Get-Content -Raw $mainCodePath
foreach ($expected in @(
    'KHÁNG SINH VIRUS 4.3.0', 'LÁ CHẮN MIỄN DỊCH SỐ', 'TÁC GIẢ: NGUYỄN ANH DUY',
    'x:Name="AppShell"', 'x:Name="NavItems"', 'Tag="Dashboard"', 'Tag="Scan"', 'Tag="Security"',
    'x:Name="PageHost"', 'x:Name="HeaderLicenseBanner"', 'x:Name="BottomNavigation"',
    'x:Name="ScanStartButton"', 'x:Name="CancelScanButton"', 'x:Name="ScanQuickOption"',
    'x:Name="ScanFullOption"', 'x:Name="ScanCustomOption"', 'x:Name="ScanTargetPickerPanel"',
    'Click="StartSelectedScanMode_Click"', 'Click="CancelScan_Click"', 'Click="QuickScan_Click"',
    'AutomationProperties.AutomationId="NavPcCenter"', 'AutomationProperties.AutomationId="OpenPcCenterInline"',
    'AutomationProperties.AutomationId="OpenAiDefenseInline"', 'Click="OpenPcCenterInline_Click"',
    'x:Name="DashboardProgress"', 'x:Name="RecentLog"', 'Click="OpenAiDefenseInline_Click"', 'ResizeMode="NoResize"', 'WindowStyle="None"', 'AutomationProperties.AutomationId="MinimizeMainWindow"', 'AutomationProperties.AutomationId="CloseMainWindow"'
)) {
    if (-not $finalMain.Contains($expected)) { throw "Main UI premium layout requirement missing: $expected" }
}
foreach ($expected in @('x:Key="NavButton"', 'CornerRadius" Value="16"', 'x:Key="PrimaryButton"', 'x:Key="ScanModeRadio"', 'KsvFocusVisual', '#0F9388')) {
    if (-not $finalApp.Contains($expected)) { throw "Shared premium style missing: $expected" }
}
foreach ($expected in @('new SolidColorBrush(Color.FromRgb(23, 59, 83))', 'Color.FromRgb(93, 229, 207)', 'Width = Math.Min(1360, availableWidth);', 'Height = Math.Min(860, availableHeight);', 'ResizeMode = ResizeMode.NoResize;', 'WindowStyle = WindowStyle.None;')) {
    if (-not $finalCode.Contains($expected)) { throw "Main navigation/window behavior missing: $expected" }
}
if ($finalMain.Contains('#C91E3A') -or $finalApp.Contains('#C91E3A')) { throw 'Legacy red brand color remains in main WPF interface.' }
Write-Host 'KHÁNG SINH VIRUS 4.3.0 premium UI applied: compact shell, inline AI and PC workspaces, softer card surfaces and retained protection workflows.'
