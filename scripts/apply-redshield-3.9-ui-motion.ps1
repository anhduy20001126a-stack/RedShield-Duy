$ErrorActionPreference = 'Stop'

function New-XamlNode([System.Xml.XmlDocument]$Document, [string]$Markup) {
    $fragment = [System.Xml.XmlDocument]::new()
    $fragment.PreserveWhitespace = $false
    $fragment.LoadXml($Markup)
    return $Document.ImportNode($fragment.DocumentElement, $true)
}

$mainPath = '.\Wpf\MainWindow.xaml'
$mainCodePath = '.\Wpf\MainWindow.xaml.cs'
$appPath = '.\Wpf\App.xaml'
$projectPath = '.\Wpf\RedShield.Desktop.csproj'
$buildPath = '.\build.ps1'
$installerPath = '.\Installer\RedShield.iss'

foreach ($path in @($mainPath, $mainCodePath, $appPath, $projectPath, $buildPath, $installerPath)) {
    if (-not (Test-Path $path)) { throw "Thiếu tệp để áp dụng RED SHIELD 3.9.0: $path" }
}

# Move all generated product surfaces to the same release version.
foreach ($path in @($mainPath, $mainCodePath, $projectPath, $buildPath, $installerPath)) {
    $value = Get-Content -Raw $path
    $value = $value.Replace('3.8.0', '3.9.0')
    Set-Content -Path $path -Value $value -Encoding utf8
}

# Keep the main window identity and author credit visible in the generated UI.
[xml]$mainXml = Get-Content -Raw $mainPath
$mainXml.DocumentElement.SetAttribute('Title', 'RED SHIELD 3.9.0 · Internet Security')
$footer = $mainXml.SelectSingleNode("//*[local-name()='TextBlock' and contains(@Text,'TÁC GIẢ: NGUYỄN ANH DUY')]")
if ($null -eq $footer) {
    $footerBorder = $mainXml.SelectSingleNode("//*[local-name()='Border' and @*[local-name()='Grid.Row']='3']")
    if ($null -eq $footerBorder) { throw 'Không tìm thấy footer để xác minh tên tác giả.' }
    $footerText = $footerBorder.InnerText
    if (-not $footerText.Contains('NGUYỄN ANH DUY')) {
        throw 'Footer chưa có tên tác giả Nguyễn Anh Duy.'
    }
}
$mainXml.Save((Resolve-Path $mainPath))

# Provide a subtle, keyboard-visible focus treatment and consistent list selection feedback.
[xml]$appXml = Get-Content -Raw $appPath
$resources = $appXml.SelectSingleNode("/*[local-name()='Application']/*[local-name()='Application.Resources']")
if ($null -eq $resources) { throw 'Không tìm thấy Application.Resources.' }

$focusStyle = $resources.SelectSingleNode("./*[local-name()='Style' and @*[local-name()='Key']='RedShieldFocusVisual']")
if ($null -eq $focusStyle) {
    $focusMarkup = @'
<Style xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
       xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
       x:Key="RedShieldFocusVisual" TargetType="{x:Type Control}">
 <Setter Property="Template">
  <Setter.Value>
   <ControlTemplate TargetType="{x:Type Control}">
    <Border Margin="1" BorderBrush="#C91E3A" BorderThickness="1"
            CornerRadius="3" IsHitTestVisible="False"/>
   </ControlTemplate>
  </Setter.Value>
 </Setter>
</Style>
'@
    $focusNode = New-XamlNode $appXml $focusMarkup
    $firstButtonStyle = $resources.SelectSingleNode("./*[local-name()='Style' and @*[local-name()='TargetType']='Button' and not(@*[local-name()='Key'])]")
    if ($null -eq $firstButtonStyle) { throw 'Không tìm thấy Style Button dùng chung.' }
    [void]$resources.InsertBefore($focusNode, $firstButtonStyle)
}
$globalButtonStyle = $resources.SelectSingleNode("./*[local-name()='Style' and @*[local-name()='TargetType']='Button' and not(@*[local-name()='Key'])]")
if ($null -eq $globalButtonStyle) { throw 'Không tìm thấy Style Button dùng chung.' }
$focusSetter = $globalButtonStyle.SelectSingleNode("./*[local-name()='Setter' and @Property='FocusVisualStyle']")
if ($null -eq $focusSetter) {
    $setter = $appXml.CreateElement('Setter', $appXml.DocumentElement.NamespaceURI)
    $setter.SetAttribute('Property', 'FocusVisualStyle')
    $setter.SetAttribute('Value', '{StaticResource RedShieldFocusVisual}')
    [void]$globalButtonStyle.AppendChild($setter)
}

$listItemStyle = $resources.SelectSingleNode("./*[local-name()='Style' and @*[local-name()='TargetType']='ListBoxItem']")
if ($null -eq $listItemStyle) { throw 'Không tìm thấy Style ListBoxItem.' }
$listTriggers = $listItemStyle.SelectSingleNode("./*[local-name()='Style.Triggers']")
if ($null -eq $listTriggers) {
    $listTriggers = $appXml.CreateElement('Style.Triggers', $appXml.DocumentElement.NamespaceURI)
    [void]$listItemStyle.AppendChild($listTriggers)
}
foreach ($triggerMarkup in @(
@'
<Trigger xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Property="IsMouseOver" Value="True">
 <Setter Property="Background" Value="#FFF5F6"/>
</Trigger>
'@,
@'
<Trigger xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Property="IsSelected" Value="True">
 <Setter Property="Background" Value="#FCECEF"/>
 <Setter Property="Foreground" Value="#A91531"/>
</Trigger>
'@
)) {
    $trigger = New-XamlNode $appXml $triggerMarkup
    $propertyName = $trigger.GetAttribute('Property')
    $exists = $listTriggers.SelectSingleNode("./*[local-name()='Trigger' and @Property='$propertyName']")
    if ($null -eq $exists) { [void]$listTriggers.AppendChild($trigger) }
}
$appXml.Save((Resolve-Path $appPath))

# Apply short page transitions to every main-window destination. Animations are
# implemented in the shared secondary-window source and respect Windows settings.
$code = Get-Content -Raw $mainCodePath
$loadMarker = '    private async void Window_Loaded(object sender, RoutedEventArgs e)'
if (-not $code.Contains('RedShieldUiMotion.AttachButtons(this);')) {
    $loadAt = $code.IndexOf($loadMarker, [System.StringComparison]::Ordinal)
    if ($loadAt -lt 0) { throw 'Không tìm thấy Window_Loaded trong MainWindow.xaml.cs.' }
    $braceAt = $code.IndexOf('{', $loadAt)
    if ($braceAt -lt 0) { throw 'Không tìm thấy thân Window_Loaded.' }
    $code = $code.Insert($braceAt + 1, [Environment]::NewLine + '        RedShieldUiMotion.AttachButtons(this);')
}

$pageVisibilityMarker = '        HelpPage.Visibility = page == "Help" ? Visibility.Visible : Visibility.Collapsed;'
if (-not $code.Contains('RedShieldUiMotion.Reveal(activePage);')) {
    if (-not $code.Contains($pageVisibilityMarker)) { throw 'Không tìm thấy điểm chuyển trang trong MainWindow.xaml.cs.' }
    $pageMotion = @'
        FrameworkElement? activePage = page switch
        {
            "Scan" => ScanPage,
            "Dashboard" => DashboardPage,
            "Office" => OfficePage,
            "Quarantine" => QuarantinePage,
            "Activity" => ActivityPage,
            "Security" => SecurityPage,
            "License" => LicensePage,
            "Advanced" => AdvancedPage,
            "Help" => HelpPage,
            _ => null
        };
        if (activePage is not null)
        {
            RedShieldUiMotion.Reveal(activePage);
            RedShieldUiMotion.AttachButtons(activePage);
        }
        RedShieldUiMotion.AttachButtons(this);

'@
    $code = $code.Replace($pageVisibilityMarker, $pageVisibilityMarker + [Environment]::NewLine + $pageMotion.TrimEnd())
}
Set-Content -Path $mainCodePath -Value $code -Encoding utf8

# Make the project and installer metadata agree with the release version.
[xml]$projectXml = Get-Content -Raw $projectPath
foreach ($propertyName in @('Version', 'AssemblyVersion', 'FileVersion', 'InformationalVersion')) {
    $property = $projectXml.SelectSingleNode("//*[local-name()='$propertyName']")
    if ($null -ne $property) { $property.InnerText = '3.9.0' }
}
$projectXml.Save((Resolve-Path $projectPath))

$installer = Get-Content -Raw $installerPath
if ($installer -notmatch '(?m)^AppPublisher=Nguyễn Anh Duy

# Validate all XAML and required transitions before compilation.
[xml]$null = Get-Content -Raw $mainPath
[xml]$null = Get-Content -Raw $appPath
$finalMain = Get-Content -Raw $mainPath
$finalCode = Get-Content -Raw $mainCodePath
$finalApp = Get-Content -Raw $appPath
foreach ($expected in @('RED SHIELD 3.9.0', 'TÁC GIẢ: NGUYỄN ANH DUY')) {
    if (-not $finalMain.Contains($expected)) { throw "Main UI thiếu thông tin: $expected" }
}
foreach ($expected in @('RedShieldFocusVisual', 'FocusVisualStyle', 'IsMouseOver', 'IsSelected')) {
    if (-not $finalApp.Contains($expected)) { throw "App.xaml thiếu visual state: $expected" }
}
foreach ($expected in @('RedShieldUiMotion.AttachButtons(this);', 'RedShieldUiMotion.Reveal(activePage);', 'RedShieldUiMotion.AttachButtons(activePage);', '"Security" => SecurityPage')) {
    if (-not $finalCode.Contains($expected)) { throw "MainWindow thiếu hiệu ứng/trang: $expected" }
}
Write-Host 'RED SHIELD 3.9.0 UI motion and interaction polish applied; XAML parsing and source assertions passed.'
) {
    throw 'Installer metadata chưa nhận diện tác giả Nguyễn Anh Duy.'
}
if ($installer -match '(?m)^AppVersion=.*

# Validate all XAML and required transitions before compilation.
[xml]$null = Get-Content -Raw $mainPath
[xml]$null = Get-Content -Raw $appPath
$finalMain = Get-Content -Raw $mainPath
$finalCode = Get-Content -Raw $mainCodePath
$finalApp = Get-Content -Raw $appPath
foreach ($expected in @('RED SHIELD 3.9.0', 'TÁC GIẢ: NGUYỄN ANH DUY')) {
    if (-not $finalMain.Contains($expected)) { throw "Main UI thiếu thông tin: $expected" }
}
foreach ($expected in @('RedShieldFocusVisual', 'FocusVisualStyle', 'IsMouseOver', 'IsSelected')) {
    if (-not $finalApp.Contains($expected)) { throw "App.xaml thiếu visual state: $expected" }
}
foreach ($expected in @('RedShieldUiMotion.AttachButtons(this);', 'RedShieldUiMotion.Reveal(activePage);', 'RedShieldUiMotion.AttachButtons(activePage);', '"Security" => SecurityPage')) {
    if (-not $finalCode.Contains($expected)) { throw "MainWindow thiếu hiệu ứng/trang: $expected" }
}
Write-Host 'RED SHIELD 3.9.0 UI motion and interaction polish applied; XAML parsing and source assertions passed.'
) {
    $installer = [regex]::Replace($installer, '(?m)^AppVersion=.*

# Validate all XAML and required transitions before compilation.
[xml]$null = Get-Content -Raw $mainPath
[xml]$null = Get-Content -Raw $appPath
$finalMain = Get-Content -Raw $mainPath
$finalCode = Get-Content -Raw $mainCodePath
$finalApp = Get-Content -Raw $appPath
foreach ($expected in @('RED SHIELD 3.9.0', 'TÁC GIẢ: NGUYỄN ANH DUY')) {
    if (-not $finalMain.Contains($expected)) { throw "Main UI thiếu thông tin: $expected" }
}
foreach ($expected in @('RedShieldFocusVisual', 'FocusVisualStyle', 'IsMouseOver', 'IsSelected')) {
    if (-not $finalApp.Contains($expected)) { throw "App.xaml thiếu visual state: $expected" }
}
foreach ($expected in @('RedShieldUiMotion.AttachButtons(this);', 'RedShieldUiMotion.Reveal(activePage);', 'RedShieldUiMotion.AttachButtons(activePage);', '"Security" => SecurityPage')) {
    if (-not $finalCode.Contains($expected)) { throw "MainWindow thiếu hiệu ứng/trang: $expected" }
}
Write-Host 'RED SHIELD 3.9.0 UI motion and interaction polish applied; XAML parsing and source assertions passed.'
, 'AppVersion=3.9.0', 1)
} else {
    $appNameMatch = [regex]::Match($installer, '(?m)^AppName=.*

# Validate all XAML and required transitions before compilation.
[xml]$null = Get-Content -Raw $mainPath
[xml]$null = Get-Content -Raw $appPath
$finalMain = Get-Content -Raw $mainPath
$finalCode = Get-Content -Raw $mainCodePath
$finalApp = Get-Content -Raw $appPath
foreach ($expected in @('RED SHIELD 3.9.0', 'TÁC GIẢ: NGUYỄN ANH DUY')) {
    if (-not $finalMain.Contains($expected)) { throw "Main UI thiếu thông tin: $expected" }
}
foreach ($expected in @('RedShieldFocusVisual', 'FocusVisualStyle', 'IsMouseOver', 'IsSelected')) {
    if (-not $finalApp.Contains($expected)) { throw "App.xaml thiếu visual state: $expected" }
}
foreach ($expected in @('RedShieldUiMotion.AttachButtons(this);', 'RedShieldUiMotion.Reveal(activePage);', 'RedShieldUiMotion.AttachButtons(activePage);', '"Security" => SecurityPage')) {
    if (-not $finalCode.Contains($expected)) { throw "MainWindow thiếu hiệu ứng/trang: $expected" }
}
Write-Host 'RED SHIELD 3.9.0 UI motion and interaction polish applied; XAML parsing and source assertions passed.'
)
    if (-not $appNameMatch.Success) { throw 'Could not find AppName in the installer script.' }
    $installer = $installer.Replace(
        $appNameMatch.Value,
        $appNameMatch.Value + [Environment]::NewLine + 'AppVersion=3.9.0'
    )
}
if ($installer -notmatch '(?m)^AppVersion=3\.9\.0

# Validate all XAML and required transitions before compilation.
[xml]$null = Get-Content -Raw $mainPath
[xml]$null = Get-Content -Raw $appPath
$finalMain = Get-Content -Raw $mainPath
$finalCode = Get-Content -Raw $mainCodePath
$finalApp = Get-Content -Raw $appPath
foreach ($expected in @('RED SHIELD 3.9.0', 'TÁC GIẢ: NGUYỄN ANH DUY')) {
    if (-not $finalMain.Contains($expected)) { throw "Main UI thiếu thông tin: $expected" }
}
foreach ($expected in @('RedShieldFocusVisual', 'FocusVisualStyle', 'IsMouseOver', 'IsSelected')) {
    if (-not $finalApp.Contains($expected)) { throw "App.xaml thiếu visual state: $expected" }
}
foreach ($expected in @('RedShieldUiMotion.AttachButtons(this);', 'RedShieldUiMotion.Reveal(activePage);', 'RedShieldUiMotion.AttachButtons(activePage);', '"Security" => SecurityPage')) {
    if (-not $finalCode.Contains($expected)) { throw "MainWindow thiếu hiệu ứng/trang: $expected" }
}
Write-Host 'RED SHIELD 3.9.0 UI motion and interaction polish applied; XAML parsing and source assertions passed.'
) {
    throw 'Installer AppVersion must be 3.9.0.'
}
Set-Content -Path $installerPath -Value $installer -Encoding utf8

$build = Get-Content -Raw $buildPath
if ($build -notmatch 'AppVersion=3\.9\.0' -or $build -notmatch 'RedShield_3\.9\.0_Setup_x64\.exe') {
    throw 'Build script output/version arguments must identify RED SHIELD 3.9.0.'
}

# Validate all XAML and required transitions before compilation.
[xml]$null = Get-Content -Raw $mainPath
[xml]$null = Get-Content -Raw $appPath
$finalMain = Get-Content -Raw $mainPath
$finalCode = Get-Content -Raw $mainCodePath
$finalApp = Get-Content -Raw $appPath
foreach ($expected in @('RED SHIELD 3.9.0', 'TÁC GIẢ: NGUYỄN ANH DUY')) {
    if (-not $finalMain.Contains($expected)) { throw "Main UI thiếu thông tin: $expected" }
}
foreach ($expected in @('RedShieldFocusVisual', 'FocusVisualStyle', 'IsMouseOver', 'IsSelected')) {
    if (-not $finalApp.Contains($expected)) { throw "App.xaml thiếu visual state: $expected" }
}
foreach ($expected in @('RedShieldUiMotion.AttachButtons(this);', 'RedShieldUiMotion.Reveal(activePage);', 'RedShieldUiMotion.AttachButtons(activePage);', '"Security" => SecurityPage')) {
    if (-not $finalCode.Contains($expected)) { throw "MainWindow thiếu hiệu ứng/trang: $expected" }
}
Write-Host 'RED SHIELD 3.9.0 UI motion and interaction polish applied; XAML parsing and source assertions passed.'
