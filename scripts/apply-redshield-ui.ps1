$ErrorActionPreference = 'Stop'

# RED SHIELD 3.4.0 compact desktop design system. This runs only after source-parts has
# been reconstructed and after the license/update integration has completed.
$appPath = '.\Wpf\App.xaml'
$app = Get-Content -Raw -Path $appPath
foreach ($marker in @('x:Key="BrandRed"', 'x:Key="NavButton"', 'x:Key="Card"')) {
    if (-not $app.Contains($marker)) { throw "Missing expected App.xaml design token: $marker" }
}
$app = $app.Replace('<Color x:Key="Ink">#202433</Color>', '<Color x:Key="Ink">#1E293B</Color>')
$app = $app.Replace('<Color x:Key="Muted">#7A8293</Color>', '<Color x:Key="Muted">#687589</Color>')
$app = $app.Replace('<Color x:Key="Line">#E8EAF0</Color>', '<Color x:Key="Line">#E4E8EF</Color>')
$app = $app.Replace('<Setter Property="Padding" Value="18,11"/>', '<Setter Property="Padding" Value="18,11"/><Setter Property="MinHeight" Value="40"/>')
$app = $app.Replace('<Setter Property="Padding" Value="13,11"/>', '<Setter Property="Padding" Value="13,10"/><Setter Property="MinHeight" Value="42"/>')
$app = $app.Replace('CornerRadius="10" Padding="{TemplateBinding Padding}"', 'CornerRadius="11" Padding="{TemplateBinding Padding}"')
$oldCard = '<Style TargetType="Border" x:Key="Card"><Setter Property="Background" Value="White"/><Setter Property="BorderBrush" Value="{StaticResource LineBrush}"/><Setter Property="BorderThickness" Value="1"/><Setter Property="CornerRadius" Value="15"/><Setter Property="Padding" Value="18"/></Style>'
$newCard = @'
  <Style TargetType="Border" x:Key="Card">
   <Setter Property="Background" Value="White"/>
   <Setter Property="BorderBrush" Value="{StaticResource LineBrush}"/>
   <Setter Property="BorderThickness" Value="1"/>
   <Setter Property="CornerRadius" Value="10"/>
   <Setter Property="Padding" Value="12"/>
   <Setter Property="SnapsToDevicePixels" Value="True"/>
  </Style>
  <Style TargetType="TextBlock">
   <Setter Property="FontFamily" Value="Segoe UI"/>
   <Setter Property="TextOptions.TextFormattingMode" Value="Display"/>
   <Setter Property="SnapsToDevicePixels" Value="True"/>
  </Style>
  <Style TargetType="Button">
   <Setter Property="FontFamily" Value="Segoe UI"/>
   <Setter Property="FontSize" Value="10"/>
   <Setter Property="MinHeight" Value="32"/>
   <Setter Property="Cursor" Value="Hand"/>
   <Setter Property="SnapsToDevicePixels" Value="True"/>
  </Style>
  <Style TargetType="TextBox">
   <Setter Property="Background" Value="#FFFFFF"/>
   <Setter Property="Foreground" Value="{StaticResource InkBrush}"/>
   <Setter Property="BorderBrush" Value="{StaticResource LineBrush}"/>
   <Setter Property="BorderThickness" Value="1"/>
   <Setter Property="Padding" Value="8,6"/>
   <Setter Property="MinHeight" Value="32"/>
   <Setter Property="FontFamily" Value="Segoe UI"/>
   <Setter Property="FontSize" Value="11"/>
   <Setter Property="VerticalContentAlignment" Value="Center"/>
   <Setter Property="SelectionBrush" Value="#C91E3A"/>
  </Style>
  <Style TargetType="ListBox">
   <Setter Property="Background" Value="#FBFCFE"/>
   <Setter Property="Foreground" Value="{StaticResource InkBrush}"/>
   <Setter Property="BorderBrush" Value="{StaticResource LineBrush}"/>
   <Setter Property="BorderThickness" Value="1"/>
   <Setter Property="Padding" Value="3"/>
   <Setter Property="FontSize" Value="10"/>
   <Setter Property="ScrollViewer.HorizontalScrollBarVisibility" Value="Disabled"/>
  </Style>
  <Style TargetType="ListBoxItem">
   <Setter Property="Padding" Value="6,4"/>
   <Setter Property="Margin" Value="1,1"/>
   <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
  </Style>
  <Style TargetType="ComboBox">
   <Setter Property="Background" Value="#FFFFFF"/>
   <Setter Property="Foreground" Value="{StaticResource InkBrush}"/>
   <Setter Property="BorderBrush" Value="{StaticResource LineBrush}"/>
   <Setter Property="Padding" Value="7,5"/>
   <Setter Property="MinHeight" Value="32"/>
   <Setter Property="FontFamily" Value="Segoe UI"/>
   <Setter Property="FontSize" Value="10"/>
  </Style>
  <Style TargetType="CheckBox">
   <Setter Property="Foreground" Value="{StaticResource InkBrush}"/>
   <Setter Property="FontFamily" Value="Segoe UI"/>
   <Setter Property="FontSize" Value="10"/>
   <Setter Property="Margin" Value="0,2,0,2"/>
  </Style>
  <Style TargetType="ProgressBar">
   <Setter Property="Height" Value="6"/>
   <Setter Property="Foreground" Value="#C91E3A"/>
   <Setter Property="Background" Value="#E9EDF3"/>
   <Setter Property="BorderThickness" Value="0"/>
  </Style>
  <Style TargetType="ToolTip">
   <Setter Property="Background" Value="#172033"/>
   <Setter Property="Foreground" Value="#FFFFFF"/>
   <Setter Property="Padding" Value="9,6"/>
   <Setter Property="FontFamily" Value="Segoe UI"/>
   <Setter Property="FontSize" Value="10"/>
  </Style>
'@
if ($app.Contains($oldCard)) { $app = $app.Replace($oldCard, $newCard) }
elseif (-not $app.Contains('<Style TargetType="TextBox">')) { throw 'Could not install the shared component styles.' }
Set-Content -Path $appPath -Value $app -Encoding utf8

$mainPath = '.\Wpf\MainWindow.xaml'
$main = Get-Content -Raw -Path $mainPath
if (-not $main.Contains('x:Name="DashboardPage"') -or -not $main.Contains('x:Name="ActivityPage"')) {
    throw 'Unexpected MainWindow.xaml layout; refusing to modify the wrong screen.'
}
$securityNavMarker = '      <Button x:Name="NavSecurity"'
$scanNavMarker = '      <Button x:Name="NavScan"'
$securityNavLabel = '      <TextBlock Text="BẢO VỆ" FontSize="9" FontWeight="Bold" Foreground="#8FA4BE" Margin="8,7,0,5"/>'
$scanNavLabel = '      <TextBlock Text="QUÉT &amp; KIỂM TRA" FontSize="9" FontWeight="Bold" Foreground="#8FA4BE" Margin="8,8,0,5"/>'
if (-not $main.Contains($securityNavMarker) -or -not $main.Contains($scanNavMarker)) {
    throw 'Expected grouped navigation insertion points are missing.'
}
if (-not $main.Contains('Text="BẢO VỆ"')) {
    $main = $main.Replace($securityNavMarker, $securityNavLabel + [Environment]::NewLine + $securityNavMarker)
}
if (-not $main.Contains('Text="QUÉT &amp; KIỂM TRA"')) {
    $main = $main.Replace($scanNavMarker, $scanNavLabel + [Environment]::NewLine + $scanNavMarker)
}
$main = $main.Replace('RED SHIELD 2.0', 'RED SHIELD 3.4.0')
$main = $main.Replace('BẢN THỬ 2.0', 'BẢO MẬT WINDOWS')
$main = $main.Replace('Width="236"', 'Width="204"')
$main = $main.Replace('Grid.Column="1" Margin="28,24,28,22"', 'Grid.Column="1" Margin="16,14,16,12"')
if (-not $main.Contains('<Grid>')) { throw 'Main window root grid not found.' }
$main = [regex]::Replace($main, '<Grid>\s*<Grid.RowDefinitions><RowDefinition Height="76"', '<Grid UseLayoutRounding="True" SnapsToDevicePixels="True">' + [Environment]::NewLine + '  <Grid.RowDefinitions><RowDefinition Height="60"', 1)
$main = $main.Replace('Grid Margin="28,0"', 'Grid Margin="16,0"')
$main = $main.Replace('Margin="0,0,0,20"><TextBlock Text="TRUNG TÂM BẢO VỆ"', 'Margin="0,0,0,12"><TextBlock Text="TRUNG TÂM BẢO VỆ"')
$main = $main.Replace('FontSize="28" FontWeight="Bold" Margin="0,3,0,4"', 'FontSize="23" FontWeight="Bold" Margin="0,2,0,3"')
if ($main.Contains('RED SHIELD 2.0') -or $main.Contains('BẢN THỬ 2.0')) { throw 'Legacy branding remains in MainWindow.xaml.' }
if (-not $main.Contains('RED SHIELD 3.4.0') -or -not $main.Contains('BẢO MẬT WINDOWS')) { throw 'Current product branding is missing.' }
Set-Content -Path $mainPath -Value $main -Encoding utf8

$mainCodePath = '.\Wpf\MainWindow.xaml.cs'
$mainCode = Get-Content -Raw -Path $mainCodePath
$mainCode = $mainCode.Replace('Color.FromRgb(255, 240, 242)', 'Color.FromRgb(255, 241, 244)')
$mainCode = $mainCode.Replace('Color.FromRgb(104, 114, 132)', 'Color.FromRgb(100, 116, 139)')
Set-Content -Path $mainCodePath -Value $mainCode -Encoding utf8

[xml]$null = Get-Content -Raw -Path $appPath
[xml]$null = Get-Content -Raw -Path $mainPath
if (-not $app.Contains('<Style TargetType="TextBox">') -or -not $app.Contains('<Style TargetType="ListBox">')) {
    throw 'Shared controls were not styled.'
}
Write-Host 'RED SHIELD 3.4.0 compact BKAV-inspired visual system applied; XAML parsing passed.'
