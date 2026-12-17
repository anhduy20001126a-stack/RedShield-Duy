$ErrorActionPreference = 'Stop'
$app = Get-Content -Raw '.\Wpf\App.xaml'
$main = Get-Content -Raw '.\Wpf\MainWindow.xaml'
$ai = Get-Content -Raw '.\Wpf\AiDefenseWindow.cs'
$pc = Get-Content -Raw '.\Wpf\PcCenterWindow.cs'
$usage = Get-Content -Raw '.\Wpf\Services\AppUsageService.cs'
$mainCode = Get-Content -Raw '.\Wpf\MainWindow.xaml.cs'
$inlineAi = Get-Content -Raw '.\Wpf\MainWindowInlineAi.cs'
$project = Get-Content -Raw '.\Wpf\RedShield.Desktop.csproj'
$installer = Get-Content -Raw '.\Installer\RedShield.iss'

[xml]$null = $app
[xml]$null = $main
[xml]$projectXml = Get-Content -Raw '.\Wpf\RedShield.Desktop.csproj'

$authorGroup = $projectXml.SelectSingleNode('/Project/PropertyGroup[@Label="RED SHIELD Author Metadata"]')
if ($null -eq $authorGroup) { throw 'Assembly author metadata group is missing.' }
foreach ($propertyName in @('AssemblyTitle', 'Product', 'Company', 'Authors', 'Copyright')) {
    $property = $authorGroup.SelectSingleNode('./' + $propertyName)
    if ($null -eq $property -or [string]::IsNullOrWhiteSpace($property.InnerText)) {
        throw "Assembly author metadata is missing: $propertyName"
    }
}
if ($authorGroup.SelectSingleNode('./Company').InnerText -ne 'Nguyễn Anh Duy') {
    throw 'Assembly company must identify Nguyễn Anh Duy.'
}
if ($authorGroup.SelectSingleNode('./Authors').InnerText -ne 'Nguyễn Anh Duy') {
    throw 'Assembly authors must identify Nguyễn Anh Duy.'
}
$installerMetadata = Get-Content -Raw '.\Installer\RedShield.iss'
if (-not $installerMetadata.Contains('AppPublisher=Nguyễn Anh Duy')) {
    throw 'Installer publisher display metadata must identify Nguyễn Anh Duy.'
}

foreach ($expected in @('KHÁNG SINH VIRUS 4.3.1', 'LÁ CHẮN MIỄN DỊCH SỐ', 'TÁC GIẢ: NGUYỄN ANH DUY')) {
    if (-not $main.Contains($expected)) { throw "Main window missing current brand text: $expected" }
}
if (-not $mainCode.Contains('RedShieldUiMotion.Reveal(activePage);') -or
    -not $mainCode.Contains('RedShieldUiMotion.AttachButtons(activePage);') -or
    -not $mainCode.Contains('RedShieldUiMotion.AttachButtons(this);')) {
    throw 'Main window page transitions and button feedback are not wired.'
}
if (-not $app.Contains('KsvFocusVisual') -or -not $app.Contains('FocusVisualStyle')) {
    throw 'Keyboard focus visual is missing.'
}
if ($mainCode.Contains('RED_SHIELD_UI_SMOKE_TEST') -or
    $mainCode.Contains('LicenseService') -or
    $mainCode.Contains('LicenseStatusSnapshot') -or
    $mainCode.Contains('LicenseValidity') -or
    $mainCode.Contains('EnsureLicensed') -or
    $mainCode.Contains('_licenseGateReady') -or
    $mainCode.Contains('_licenseSnapshot')) {
    throw 'Free edition must not include an activation or expiry gate.'
}
if (-not $mainCode.Contains('private void InitializeFreeEdition()') -or
    -not $mainCode.Contains('CheckUpdatesOnStartupAsync()') -or
    -not $mainCode.Contains('MIỄN PHÍ · TRỌN ĐỜI')) {
    throw 'Free edition initialization or automatic update check is not wired.'
}
if ($inlineAi.Contains('EnsureLicensed') -or
    $inlineAi.Contains('LicenseService') -or
    $inlineAi.Contains('LicenseStatusSnapshot')) {
    throw 'AI and PC Center overlays must not contain a paid activation gate.'
}
if (-not $main.Contains('Cập nhật phần mềm') -or
    $main.Contains('MÃ KÍCH HOẠT 90 NGÀY') -or
    $main.Contains('Kích hoạt RED SHIELD 90 ngày') -or
    $main.Contains('LicenseKeyInput')) {
    throw 'The activation panel must be removed and the update page must remain available.'
}
if (-not $project.Contains('Nguyễn Anh Duy') -or -not $project.Contains('4.3.1')) {
    throw 'Assembly product/author/version metadata is incomplete.'
}
if (-not $installer.Contains('AppPublisher=Nguyễn Anh Duy') -or -not $installer.Contains('AppVersion=4.3.1')) {
    throw 'Installer publisher/version metadata is incomplete.'
}
if ($main.Contains('RED SHIELD 2.0') -or $main.Contains('BẢN THỬ 2.0')) { throw 'Legacy 2.0 branding remains.' }

foreach ($expected in @(
    '<Style TargetType="TextBox">',
    '<Style TargetType="ListBox">',
    '<Style TargetType="ProgressBar">',
    '<Style TargetType="ToolTip">',
    'TextFormattingMode',
    'x:Key="ScanModeRadio"',
    'x:Key="HeaderLinkButton"'
)) {
    if (-not $app.Contains($expected)) { throw "Shared visual style missing: $expected" }
}

foreach ($expected in @(
    'KHÁNG SINH VIRUS 4.3.1 · Phòng thủ AI',
    'private ContentControl _sectionHost',
    'SectionButton("◉", "Tổng quan"',
    'SectionButton("⌕", "Phân tích tệp"',
    'SectionButton("✦", "Trợ lý AI"',
    'NavigateSection("Overview")',
    'BuildOverviewTab()',
    'BuildFileTab()',
    'BuildAssistantTab()',
    'public sealed class AiDefenseView : UserControl',
    'Width = 1160;',
    'new GridLength(204)',
    'Padding = new Thickness(14)',
    'CanContentScroll = false',
    'TimeSpan.FromSeconds(45)',
    '_monitorScanRunning',
    '_viewLoadGeneration', 'Volatile.Read(ref _viewLoadGeneration)'
)) {
    if (-not $ai.Contains($expected)) { throw "AI Defense workspace requirement missing: $expected" }
}
foreach ($expected in @('private void OpenAiDefenseInline_Click(', 'new AiDefenseView()', 'QUAY LẠI TỔNG QUAN', 'AutomationProperties.SetAutomationId(backButton, "InlineAiBack")', 'Grid.SetRow(overlay, 1)', 'AppShell.RowDefinitions.Count - 1', 'AppShell.Children.Add(overlay)', 'AppShell.Children.Remove(_inlineAiOverlay)')) {
    if (-not $inlineAi.Contains($expected)) { throw "Inline AI navigation requirement missing: $expected" }
}
if (-not $main.Contains('AutomationProperties.AutomationId="NavDashboard"')) { throw 'Dashboard navigation must expose its stable automation id.' }
if (-not $main.Contains('AutomationProperties.AutomationId="OpenAiDefenseInline"')) { throw 'AI shortcut must expose its stable automation id.' }
if (-not $main.Contains('Click="OpenAiDefenseInline_Click"')) { throw 'Dashboard AI shortcut must open the embedded AI view.' }
if (-not $main.Contains('AutomationProperties.AutomationId="OpenPcCenterInline"')) { throw 'PC shortcut must expose its stable automation id.' }
if (-not $main.Contains('AutomationProperties.AutomationId="NavPcCenter"')) { throw 'PC Center navigation must expose its stable automation id.' }
if (-not $main.Contains('Click="OpenPcCenterInline_Click"')) { throw 'PC Center must open inside the main application window.' }
foreach ($expected in @('private void OpenPcCenterInline_Click(', 'new PcCenterView()', 'AutomationProperties.SetAutomationId(backButton, "InlinePcBack")', 'AppShell.Children.Add(overlay)', 'AppShell.Children.Remove(_inlinePcOverlay)', 'internal void OpenAiDefenseFromEmbeddedWorkspace()')) {
    if (-not $inlineAi.Contains($expected)) { throw "Inline PC navigation requirement missing: $expected" }
}
if ($inlineAi.Contains('new PcCenterWindow { Owner = this }') -or $inlineAi.Contains('new AiDefenseWindow { Owner = this }')) {
    throw 'Main-window navigation must not instantiate secondary AI/PC windows.'
}
if (-not $main.Contains('ResizeMode="NoResize"') -or -not $main.Contains('WindowStyle="None"')) { throw 'Main window must use the compact custom title bar with no native maximize control.' }
if ($main.Contains('AutomationProperties.AutomationId="MaximizeMainWindow"')) { throw 'The custom title bar must not expose a maximize button.' }
foreach ($expected in @('AutomationProperties.AutomationId="MinimizeMainWindow"', 'AutomationProperties.AutomationId="CloseMainWindow"')) {
    if (-not $main.Contains($expected)) { throw "Custom title bar control missing: $expected" }
}
foreach ($expected in @('private void MinimizeMainWindow_Click(', 'private void CloseMainWindow_Click(', 'private void WindowDragSurface_MouseLeftButtonDown(')) {
    if (-not $inlineAi.Contains($expected)) { throw "Custom title bar behavior missing: $expected" }
}
if ($mainCode.Contains('WindowState = WindowState.Maximized;')) { throw 'Main window must not auto-maximize on laptop displays.' }

if (-not $usage.Contains('PollIntervalMilliseconds = 10_000')) { throw 'Foreground usage sampling must use the reduced 10-second interval.' }

foreach ($old in @('#0A1220', '#111C2D', '#121E30', '#14243A')) {
    if ($ai.Contains($old)) { throw "Legacy dark AI palette token remains: $old" }
}
foreach ($expected in @('KHÁNG SINH VIRUS 4.3.1', 'Background = Brush("#0A1D31")', 'Background = Brush("#42D8C0")', 'RedShieldUiMotion.Reveal(activeContent);', 'RedShieldUiMotion.AttachButtons(this);', 'VerticalScrollBarVisibility = ScrollBarVisibility.Auto')) {
    if (-not $ai.Contains($expected)) { throw "AI Defense visual/motion requirement missing: $expected" }
}
if ($ai.Contains('#F0781E') -or $ai.Contains('#778187')) { throw 'Legacy orange/gray AI palette remains.' }

foreach ($expected in @(
    'public sealed class PcCenterView : UserControl',
    'public PcCenterView()',
    'TRUNG TÂM PC  ·  4.3.1',
    'DockPanel.SetDock(bottom, Dock.Bottom);',
    'sidebar.Children.Add(navigationScroll);',
    'RefreshNavigationState(page)',
    '_navButtons[page]',
    'ActionButton("↻  Làm mới"',
    'hw?.CpuName',
    'THIẾT BỊ ĐANG ĐƯỢC THEO DÕI',
    'new PcCenterView()',
    'Loaded += async (_, _) =>',
    'RedShieldUiMotion.AttachButtons(this)',
    'MessageBox.Show(Window.GetWindow(this),',
    'Width = 1160;',
    'new GridLength(204)',
    'new Thickness(16, 14, 16, 12)',
    '_currentPage == "Health"',
    'CanContentScroll = false'
)) {
    if (-not $pc.Contains($expected)) { throw "PC Center workspace requirement missing: $expected" }
}
foreach ($old in @('Color.FromRgb(8, 15, 27)', 'Color.FromRgb(17, 28, 46)', 'Color.FromRgb(22, 36, 57)')) {
    if ($pc.Contains($old)) { throw "Legacy dark PC palette token remains: $old" }
}
foreach ($expected in @('KHÁNG SINH VIRUS 4.3.1', 'AccentColor = Color.FromRgb(15, 147, 136)', 'RedShieldUiMotion.Reveal(content);', 'RedShieldUiMotion.AttachButtons(content);', 'SystemParameters.ClientAreaAnimation', 'ConditionalWeakTable<Button, ScaleTransform>', 'VerticalScrollBarVisibility = ScrollBarVisibility.Auto')) {
    if (-not $pc.Contains($expected)) { throw "PC Center visual/motion requirement missing: $expected" }
}
if ($pc.Contains('Color.FromRgb(240, 120, 30)') -or $pc.Contains('Color.FromRgb(119, 129, 135)')) {
    throw 'Legacy orange/light-gray PC palette remains.'
}
$bottomDockIndex = $pc.IndexOf('DockPanel.SetDock(bottom, Dock.Bottom);')
$navigationFillIndex = $pc.IndexOf('sidebar.Children.Add(navigationScroll);')
if ($bottomDockIndex -lt 0 -or $navigationFillIndex -le $bottomDockIndex) {
    throw 'PC Center DockPanel must reserve its bottom panel before adding the fill navigation scroll viewer.'
}


foreach ($expected in @(
    'CornerRadius" Value="16"',
    'x:Key="BottomNavButton"',
    'x:Key="ScanCircleButton"',
    'Padding" Value="18"',
    'MinHeight" Value="32"'
)) {
    if (-not $app.Contains($expected)) { throw "Compact design token missing: $expected" }
}
foreach ($expected in @('AppShell', 'PageViewport', 'NavItems', 'HeaderLicenseBanner', 'BottomNavigation', 'ScanCircleButton', 'ScanQuickOption', 'ScanFullOption', 'ScanCustomOption', 'Checked="ScanMode_Changed"', 'ScanTargetPickerPanel', 'ScanModeHint', 'Visibility="Collapsed"', 'Click="StartSelectedScanMode_Click"', 'Click="OfficeDefenderScan_Click"', 'Click="GoSecurity_Click"', 'Columns="5"', 'Tag="Scan"', 'Tag="Advanced"', 'Tag="Help"', 'ScanElapsedText', 'ScanTargetText', 'ScanProgress', 'ScanResultSummaryText', 'LÁ CHẮN MIỄN DỊCH SỐ', 'PHẠM VI QUÉT', 'TIẾN TRÌNH QUÉT', 'BẢO VỆ CHỦ ĐỘNG', 'ScanResultsList', 'ScanHistoryList')) {
    if (-not $main.Contains($expected)) { throw "BKAV-inspired main workspace requirement missing: $expected" }
}
foreach ($expected in @('private async void OfficeDefenderScan_Click(', '_defender.RunCustomScanAsync(existing', 'private void ScanMode_Changed(', 'private void UpdateScanModeLayout()', 'UpdateScanModeLayout();', 'private void StartSelectedScanMode_Click(', 'ScanModePanel.IsEnabled = !busy;', 'ScanTargetPickerPanel.IsEnabled = !busy;', 'ScanCustomOption.IsChecked = true;', 'RefreshBottomNavigation(page);', 'ShowPage("Scan");', 'StartScanClock(scanType, targetSnapshot);', 'HeaderLicenseStatusText.Text =', 'HeaderLicenseStatusText.ToolTip =', 'MIỄN PHÍ · TRỌN ĐỜI', 'ScanModeHint.Text =', 'UpdateScanModeLayout();', 'HelpPage.Visibility = page == "Help"')) {
    if (-not (Get-Content -Raw '.\Wpf\MainWindow.xaml.cs').Contains($expected)) { throw "Office/Macro or bottom navigation behavior missing: $expected" }
}

foreach ($expected in @('Width="238"', 'x:Name="PageViewport"', 'Background="#0A1D31"', 'FontSize="27"', 'x:Name="DashboardPage"', 'x:Name="ProtectionStatusText"', 'CornerRadius="20"', 'Microsoft Defender')) {
    if (-not $main.Contains($expected)) { throw "Premium main workspace component missing: $expected" }
}
foreach ($expected in @('ScanStartButton', 'CancelScanButton', 'ScanElapsedText', 'ScanTargetText', 'ScanExitCodeText', 'ScanProtectionText')) {
    if (-not $main.Contains($expected)) { throw "Scan workspace detail missing: $expected" }
}
foreach ($oldColor in @('#F0781E', '#DB6817')) {
    if ($main.Contains($oldColor) -or $app.Contains($oldColor) -or $ai.Contains($oldColor)) {
        throw "Orange product accent token remains: $oldColor"
    }
}
if (-not $app.Contains('#0F9388')) { throw 'Primary teal brand accent missing.' }

Write-Host 'KHÁNG SINH VIRUS 4.3.1 validation passed: compact shell, inline AI and PC workspaces, softened card surfaces and retained protection workflows.'