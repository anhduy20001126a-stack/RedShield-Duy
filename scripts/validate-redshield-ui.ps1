$ErrorActionPreference = 'Stop'
$app = Get-Content -Raw '.\Wpf\App.xaml'
$main = Get-Content -Raw '.\Wpf\MainWindow.xaml'
$mainCode = Get-Content -Raw '.\Wpf\MainWindow.xaml.cs'
$service = Get-Content -Raw '.\Wpf\Services\OfficeEngineService.cs'
$projectText = Get-Content -Raw '.\Wpf\RedShield.Desktop.csproj'
$installer = Get-Content -Raw '.\Installer\RedShield.iss'
$cli = Get-Content -Raw '.\OfficeEngine\cmd\redshield-office\main.go'
$motion = Get-Content -Raw '.\Wpf\RedShieldUiMotion.cs'
$chrome = Get-Content -Raw '.\Wpf\MainWindowChrome.cs'
$safeCleanup = Get-Content -Raw '.\src-overrides\OfficeEngine\engine\office_batch_delete.go'
$safeTests = Get-Content -Raw '.\src-overrides\OfficeEngine\engine\office_batch_delete_test.go'

[xml]$null = $app
[xml]$null = $main
[xml]$project = $projectText
[xml]$mainDocument = $main
[xml]$appDocument = $app

$authorGroup = $project.SelectSingleNode('/Project/PropertyGroup[@Label="RED SHIELD Author Metadata"]')
if ($null -eq $authorGroup) { throw 'Assembly author metadata group is missing.' }
foreach ($name in @('AssemblyTitle','Product','Company','Authors','Copyright')) {
    $node = $authorGroup.SelectSingleNode('./' + $name)
    if ($null -eq $node -or [string]::IsNullOrWhiteSpace($node.InnerText)) { throw "Assembly metadata missing: $name" }
}
if ($authorGroup.SelectSingleNode('./Company').InnerText -ne 'Nguyễn Anh Duy' -or
    $authorGroup.SelectSingleNode('./Authors').InnerText -ne 'Nguyễn Anh Duy') {
    throw 'Assembly publisher/author metadata must identify Nguyễn Anh Duy.'
}
if (-not $installer.Contains('AppPublisher=Nguyễn Anh Duy') -or
    -not $installer.Contains('#define AppName "KHÁNG SINH VIRUS"') -or
    -not $installer.Contains('#define AppExeName "KhangSinhVirus.exe"') -or
    -not $installer.Contains('AppVersion=4.5.0') -or
    -not $projectText.Contains('<Version>4.5.0</Version>') -or
    -not $projectText.Contains('<AssemblyName>KhangSinhVirus</AssemblyName>') -or
    -not $projectText.Contains('<Product>KHÁNG SINH VIRUS</Product>')) {
    throw 'Installer or assembly version metadata is not 4.5.0.'
}
if (-not (Test-Path '.\Assets\RedShield_2.0.ico') -or (Get-Item '.\Assets\RedShield_2.0.ico').Length -lt 500) {
    throw 'DUY application icon is missing or unexpectedly small.'
}
if (-not (Test-Path '.\Wpf\Assets\DUY-Wordmark.png') -or
    (Get-Item '.\Wpf\Assets\DUY-Wordmark.png').Length -lt 1500 -or
    -not $projectText.Contains('Assets\DUY-Wordmark.png')) {
    throw 'Transparent DUY wordmark resource is missing from the WPF project.'
}
if (-not $installer.Contains('Name: "{autodesktop}\DUY"')) {
    throw 'Desktop shortcut caption must be DUY.'
}
$brandScript = Get-Content -Raw '.\scripts\apply-khang-sinh-virus-4.4-product-rework.ps1'
foreach ($token in @('Transparent canvas. The only solid object','AddString(''D''','New-DuyWordmarkPng','Extruded purple bevel','virus particles breaking away','DUY-Wordmark.png')) {
    if (-not $brandScript.Contains($token)) { throw "Transparent DUY wordmark script is missing: $token" }
}
$logoImage = $mainDocument.SelectSingleNode("//*[local-name()='Image' and @Source='pack://application:,,,/KhangSinhVirus;component/Assets/DUY-Wordmark.png']")
$sidebarLogo = $mainDocument.SelectSingleNode("//*[local-name()='Border' and @Width='52' and @Height='52']")
if ($null -eq $logoImage -or $null -eq $sidebarLogo) {
    throw 'A single fitted DUY wordmark image must be used in the application shell.'
}
$sidebarHeaderGrid = $sidebarLogo.ParentNode
$sidebarLogoColumn = $sidebarHeaderGrid.SelectSingleNode("./*[local-name()='Grid.ColumnDefinitions']/*[local-name()='ColumnDefinition']")
if ($null -eq $sidebarLogoColumn -or $sidebarLogoColumn.GetAttribute('Width') -ne '62') {
    throw 'Sidebar logo column is too narrow and may clip the DUY wordmark.'
}
if (-not $main.Contains('Background="Transparent"')) {
    throw 'WPF DUY wordmark must not have a filled background tile.'
}

$navScrollNode = $mainDocument.SelectSingleNode("//*[local-name()='ScrollViewer' and @*[local-name()='Name']='NavScrollViewer']")
if ($null -eq $navScrollNode -or
    $navScrollNode.GetAttribute('VerticalScrollBarVisibility') -ne 'Auto' -or
    $navScrollNode.GetAttribute('CanContentScroll') -ne 'False' -or
    $navScrollNode.GetAttribute('HorizontalScrollBarVisibility') -ne 'Disabled') {
    throw 'Sidebar must use a vertical pixel-scrolling ScrollViewer.'
}
if ($navScrollNode.HasAttribute('PreviewMouseWheel')) {
    throw 'Sidebar wheel input must be routed at window level so handled child events are captured.'
}
if (-not $mainCode.Contains('private void RouteNavigationMouseWheel(') -or
    -not $mainCode.Contains('NavScrollViewer.IsMouseOver') -or
    -not $mainCode.Contains('ScrollToVerticalOffset') -or
    -not $mainCode.Contains('e.Handled = true;') -or
    -not $mainCode.Contains('AddHandler(UIElement.PreviewMouseWheelEvent, new MouseWheelEventHandler(RouteNavigationMouseWheel), true);')) {
    throw 'Window-level sidebar mouse-wheel routing is incomplete.'
}
$scrollBarStyle = $appDocument.SelectSingleNode("//*[local-name()='Style' and @TargetType='{x:Type ScrollBar}']")
if ($null -eq $scrollBarStyle -or
    -not $scrollBarStyle.OuterXml.Contains('ControlTemplate') -or
    -not $scrollBarStyle.OuterXml.Contains('PART_Track') -or
    -not $scrollBarStyle.OuterXml.Contains('#A36BFF') -or
    -not $scrollBarStyle.OuterXml.Contains('#1A1227') -or
    -not $scrollBarStyle.OuterXml.Contains('Value="6"')) {
    throw 'Scrollbars must use the slim 6-pixel dark-violet track and thumb template.'
}
$defenderLabel = $mainDocument.SelectSingleNode("//*[local-name()='TextBlock' and @Text='Microsoft Defender']")
$elapsedLabel = $mainDocument.SelectSingleNode("//*[local-name()='TextBlock' and @*[local-name()='Name']='ScanElapsedText']")
if ($null -eq $defenderLabel -or $defenderLabel.GetAttribute('Foreground') -ne '#F2EBFF' -or
    $null -eq $elapsedLabel -or $elapsedLabel.GetAttribute('Foreground') -ne '#DCC4FF') {
    throw 'Dark-on-dark sidebar or scan timer contrast must be corrected.'
}

foreach ($expected in @('KHÁNG SINH VIRUS 4.5.0','DUY','SỬA TỆP • QUÉT VIRUS','Sửa lỗi Office','Toàn máy · virus + macro','TÁC GIẢ: NGUYỄN ANH DUY','OfficeCleanButton','NavScan','NavOffice','DashboardCancelScanButton','FullSystemScanOption')) {
    if (-not $main.Contains($expected)) { throw "Main workspace missing 4.5.0 product element: $expected" }
}
$dialogPath = '.\Wpf\DuyDialogWindow.cs'
if (-not (Test-Path $dialogPath)) { throw 'Branded application dialog source is missing.' }
$dialog = Get-Content -Raw $dialogPath
if (-not $dialog.Contains('Segoe UI') -or -not $dialog.Contains('#8249D5') -or -not $dialog.Contains('WindowStyle.None')) {
    throw 'Application notifications must use the black-violet Segoe UI modal style.'
}
if ($mainCode.Contains('MessageBox.Show(') -or -not $mainCode.Contains('DuyDialogWindow.Show(')) {
    throw 'Native Windows message boxes remain in the application code.'
}
if (-not $mainCode.Contains('private async Task RunFullSystemScanAsync(') -or
    -not $mainCode.Contains('_defender.RunFullScanAsync(') -or
    -not $mainCode.Contains('_officeEngine.RunAsync("scan"') -or
    -not $mainCode.Contains('_officeEngine.RunAsync("clean-batch"') -or
    -not $mainCode.Contains('maxFiles: 250000') -or
    -not $mainCode.Contains('DuyDialogWindow.Show(this, prompt')) {
    throw 'Full-machine Defender + Office scan and the confirmation-before-clean flow are incomplete.'
}
if (-not $service.Contains('int maxFiles = 50000') -or
    -not $service.Contains('maxFiles.ToString(System.Globalization.CultureInfo.InvariantCulture)') -or
    -not $service.Contains('KhangSinhVirus.OfficeEngine.exe')) {
    throw 'Office Engine service is missing the bounded full-drive scan configuration or renamed executable.'
}
if (-not $projectText.Contains('<AssemblyName>KhangSinhVirus</AssemblyName>') -or
    $projectText.Contains('<AssemblyName>RedShield</AssemblyName>') -or
    $installer.Contains('#define AppExeName "RedShield.exe"')) {
    throw 'Old RedShield process/executable identity remains in the installation metadata.'
}
if (-not $main.Contains('ShieldOrbitOuterTransform') -or
    -not $main.Contains('ShieldOrbitInnerTransform') -or
    -not $main.Contains('ShieldGlyphTiltTransform') -or
    -not $mainCode.Contains('private void UpdateShieldMotion(bool scanning)') -or
    -not $mainCode.Contains('BeginAnimation(RotateTransform.AngleProperty')) {
    throw 'Animated 3D shield orbit/tilt transforms are missing.'
}
if (-not $mainDocument.DocumentElement.GetAttribute('Title').StartsWith('KHÁNG SINH VIRUS 4.5.0') -or
    $main.Contains('RED SHIELD 2.0')) {
    throw 'Legacy RED SHIELD window caption remains visible.'
}
if (-not (Test-Path '.\Wpf\RedShieldUiMotion.cs') -or -not $motion.Contains('internal static class RedShieldUiMotion')) { throw 'Shared UI motion helper must survive removal of PC Center.' }
if (-not (Test-Path '.\Wpf\MainWindowChrome.cs') -or -not $chrome.Contains('MinimizeMainWindow_Click') -or -not $chrome.Contains('CloseMainWindow_Click') -or -not $chrome.Contains('WindowDragSurface_MouseLeftButtonDown')) { throw 'Custom title-bar controls must survive removal of the inline AI/PC partial.' }
if (-not $app.Contains('#A36BFF') -or -not $main.Contains('#A36BFF') -or
    -not $main.Contains('Background="#0B0812"')) {
    throw 'Black-violet design tokens are missing from the application shell.'
}
foreach ($oldAccent in @('#0F9388','#C91E3A','#DB6817','#2F7882','#5AB9B3','#3C8390','#9BEDE2','#50CDBD','#B8EAE2','#D5FFF6','#122F48','#1E435A','#7A8B98','#7991A7','#4D5357','#484E52','#34393D')) {
    if ($app.Contains($oldAccent) -or $main.Contains($oldAccent)) { throw "Legacy brand accent remains: $oldAccent" }
}
foreach ($removed in @('AI Defense','Trung tâm PC','OpenAiDefenseInline','OpenPcCenterInline','NavPcCenter')) {
    if ($main.Contains($removed)) { throw "Removed AI/PC UI is still present: $removed" }
}
foreach ($removed in @('AppUsageService','OpenAiDefenseInline_Click','OpenPcCenterInline_Click','StartUsageTracking')) {
    if ($mainCode.Contains($removed)) { throw "Removed AI/PC code is still referenced: $removed" }
}
foreach ($path in @('.\Wpf\AiDefenseWindow.cs','.\Wpf\MainWindowInlineAi.cs','.\Wpf\PcCenterWindow.cs',
    '.\Wpf\Services\AiAssistantService.cs','.\Wpf\Services\AiDefenseService.cs',
    '.\Wpf\Services\AppUsageService.cs','.\Wpf\Services\PcDiagnosticsService.cs','.\Wpf\Services\SafeCacheCleanupService.cs')) {
    if (Test-Path $path) { throw "Removed product module was copied into the 4.5.0 build: $path" }
}

if ($mainCode.Contains('LicenseService') -or $mainCode.Contains('LicenseStatusSnapshot') -or
    $mainCode.Contains('LicenseValidity') -or $mainCode.Contains('EnsureLicensed') -or
    $mainCode.Contains('_licenseGateReady') -or $mainCode.Contains('_licenseSnapshot')) {
    throw 'Free edition must not contain an activation or expiry gate.'
}
if (-not $mainCode.Contains('private void InitializeFreeEdition()') -or
    -not $mainCode.Contains('CheckUpdatesOnStartupAsync()') -or
    -not $mainCode.Contains('MIỄN PHÍ · TRỌN ĐỜI')) {
    throw 'Lifetime-free initialization or automatic update check is missing.'
}

foreach ($oldBrandCode in @(
    'Color.FromRgb(15, 147, 136)',
    'Color.FromRgb(23, 59, 83)',
    'Color.FromRgb(45, 102, 119)',
    'Color.FromRgb(93, 229, 207)'
)) {
    if ($mainCode.Contains($oldBrandCode)) { throw "Legacy teal navigation/banner color remains: $oldBrandCode" }
}
foreach ($requiredVioletCode in @(
    'nav.Background = selected ? new SolidColorBrush(Color.FromRgb(55, 34, 80))',
    'nav.BorderBrush = selected ? new SolidColorBrush(Color.FromRgb(163, 107, 255))',
    'Color.FromRgb(220, 196, 255)',
    'HeaderLicenseBanner.Background = new SolidColorBrush(Color.FromRgb(163, 107, 255))'
)) {
    if (-not $mainCode.Contains($requiredVioletCode)) { throw "DUY violet navigation/banner accent missing: $requiredVioletCode" }
}

if (-not $mainCode.Contains('RedShieldUiMotion.Reveal(activePage);') -or
    -not $mainCode.Contains('RedShieldUiMotion.AttachButtons(activePage);') -or
    -not $mainCode.Contains('RedShieldUiMotion.AttachButtons(this);')) {
    throw 'Main window page transitions or button feedback are not wired.'
}

foreach ($expected in @(
    'OfficeEngine', 'OfficeClean_Click', 'clean.OriginalsDeleted', 'clean.OriginalsRetained',
    'Tệp gốc có VBA chỉ bị xóa khi bản sạch đã được mở lại và xác minh',
    'các tệp chưa xử lý thành công vẫn được giữ nguyên'
)) {
    if (-not $mainCode.Contains($expected)) { throw "Office repair safety/UI message missing: $expected" }
}
foreach ($expected in @(
    'cleaned-original-deleted','cleaned-original-retained',
    'OriginalsDeleted','OriginalsRetained'
)) {
    if (-not $service.Contains($expected)) { throw "Office result model is missing: $expected" }
}
foreach ($expected in @(
    'BatchCleanOfficeItemsAndDeleteOriginals',
    'OfficeBatchCleanSummaryWithDeletion',
    'removeOriginalAfterVerifiedCleanCopy',
    'fingerprintRegularOfficeFile',
    'outputInspection.HasOLE',
    'tệp gốc đã thay đổi trong lúc xử lý'
)) {
    if (-not $safeCleanup.Contains($expected)) { throw "Safe Office source deletion guard missing: $expected" }
}
foreach ($expected in @(
    'TestBatchCleanDeletesVBAOriginalOnlyAfterVerifiedCleanCopy',
    'TestBatchCleanKeepsOriginalWhenCopyCreationFails',
    'TestRemoveOriginalKeepsSourceWhenDeleteFails',
    'TestRemoveOriginalRefusesWhenSourceChangesAfterCopy'
)) {
    if (-not $safeTests.Contains($expected)) { throw "Office cleanup safety test missing: $expected" }
}
if (-not $cli.Contains('OfficeBatchCleanSummaryWithDeletion') -or
    -not $cli.Contains('BatchCleanOfficeItemsAndDeleteOriginals')) {
    throw 'Office command-line engine is not wired to verified original deletion.'
}
foreach ($expected in @(
    'KsvFocusVisual','FocusVisualStyle','PrimaryButton','SecondaryButton',
    'TextFormattingMode','MinHeight'
)) {
    if (-not $app.Contains($expected)) { throw "Shared visual style missing: $expected" }
}
foreach ($expected in @(
    'Microsoft Defender','Sửa lỗi Office','OfficeCleanButton',
    'NavDashboard','NavScan','NavOffice','Quarantine','Activity'
)) {
    if (-not $main.Contains($expected)) { throw "Core workspace requirement missing: $expected" }
}

Write-Host 'KHÁNG SINH VIRUS 4.5.0 validation passed: lifetime-free, black-violet DUY identity, Defender and Office repair focus, no AI/PC modules, and verified source deletion safeguards.'
