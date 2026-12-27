$ErrorActionPreference = 'Stop'
$app = Get-Content -Raw '.\Wpf\App.xaml'
$main = Get-Content -Raw '.\Wpf\MainWindow.xaml'
$mainCode = Get-Content -Raw '.\Wpf\MainWindow.xaml.cs'
$buildScript = Get-Content -Raw '.\build.ps1'
$pdfBuildTransform = Get-Content -Raw '.\scripts\apply-khang-sinh-virus-4.6-premium-square.ps1'
if ([string]::IsNullOrWhiteSpace($buildScript)) { $buildScript = $pdfBuildTransform }
$service = Get-Content -Raw '.\Wpf\Services\OfficeEngineService.cs'
$pdfConverterService = Get-Content -Raw '.\Wpf\Services\PdfConversionService.cs'
$pdfConverterUi = Get-Content -Raw '.\Wpf\MainWindowPdfConverter.cs'
$pdfConverterPage = Get-Content -Raw '.\src-overrides\Wpf\PdfConverterPremium.xaml'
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
    -not $installer.Contains('AppVersion=4.6.4') -or
    -not $projectText.Contains('<Version>4.6.4</Version>')) {
    throw 'Installer or assembly version metadata is not 4.6.4.'
}
if (-not (Test-Path '.\Assets\RedShield_2.0.ico') -or (Get-Item '.\Assets\RedShield_2.0.ico').Length -lt 500) {
    throw 'DUY application icon is missing or unexpectedly small.'
}
$brandGlyphs = @($mainDocument.SelectNodes("//*[local-name()='TextBlock' and @Text='D' and @FontFamily='Segoe UI' and @FontWeight='ExtraBold']"))
$sidebarLogo = $mainDocument.SelectSingleNode("//*[local-name()='Border' and @Width='38' and @Height='36']")
if ($brandGlyphs.Count -ne 2 -or $main.Contains('DUY-Wordmark.png') -or $null -eq $sidebarLogo) {
    throw 'The title bar and sidebar must use only the refined Segoe UI D glyph, not the old DUY wordmark.'
}
$sidebarHeaderGrid = $sidebarLogo.ParentNode
$sidebarLogoColumn = $sidebarHeaderGrid.SelectSingleNode("./*[local-name()='Grid.ColumnDefinitions']/*[local-name()='ColumnDefinition']")
if ($null -eq $sidebarLogoColumn -or $sidebarLogoColumn.GetAttribute('Width') -ne '54') {
    throw 'Sidebar D glyph column must leave sufficient width for the KHÁNG SINH VIRUS wordmark on compact windows.'
}
$navLabels = @($mainDocument.SelectNodes("//*[local-name()='ScrollViewer' and @*[local-name()='Name']='NavScrollViewer']//*[local-name()='TextBlock' and @*[local-name()='Grid.Column']='1']"))
if ($navLabels.Count -lt 8 -or @($navLabels | Where-Object { $_.GetAttribute('FontSize') -ne '10' -or $_.GetAttribute('MaxWidth') -ne '110' -or $_.GetAttribute('TextTrimming') -ne 'None' }).Count -gt 0) {
    throw 'Sidebar navigation labels must use readable 10px typography without ellipsis clipping.'
}
$headerLabel = $mainDocument.SelectSingleNode("//*[local-name()='TextBlock' and @*[local-name()='Name']='HeaderSectionLabel']")
$headerTitle = $mainDocument.SelectSingleNode("//*[local-name()='TextBlock' and @*[local-name()='Name']='HeaderPageTitle']")
if ($null -eq $headerLabel -or $headerLabel.GetAttribute('FontSize') -ne '9' -or
    $null -eq $headerTitle -or $headerTitle.GetAttribute('FontSize') -ne '16' -or
    $headerTitle.GetAttribute('TextTrimming') -ne 'None') {
    throw 'The shared page title must remain visible and readable in the compact top header.'
}
$headerGrid = $headerLabel.ParentNode.ParentNode
$headerActions = $headerGrid.SelectSingleNode("./*[local-name()='StackPanel' and @*[local-name()='Grid.Column']='1']")
if ($null -eq $headerActions -or
    $null -ne $headerActions.SelectSingleNode("./*[local-name()='Button' and @Click='GoSecurity_Click']") -or
    $null -ne $headerActions.SelectSingleNode("./*[local-name()='Button' and @Tag='Help']")) {
    throw 'The top header must not duplicate sidebar destinations and crowd out the active page title.'
}
$authorCredits = @($mainDocument.SelectNodes("//*[local-name()='TextBlock' and contains(@Text,'Tác giả: Nguyễn Anh Duy')]"))
if ($authorCredits.Count -ne 1 -or $main.Contains('TÁC GIẢ: NGUYỄN ANH DUY') -or $mainCode.Contains('Tác giả: Nguyễn Anh Duy')) {
    throw 'The visible Nguyễn Anh Duy author credit must appear once only.'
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
    -not $scrollBarStyle.OuterXml.Contains('#62577C') -or
    -not $scrollBarStyle.OuterXml.Contains('#0D1728') -or
    -not $scrollBarStyle.OuterXml.Contains('Value="5"')) {
    throw 'Scrollbars must use the slim 5-pixel muted track and low-contrast idle thumb.'
}
$scanPage = $mainDocument.SelectSingleNode("//*[local-name()='Grid' and @*[local-name()='Name']='ScanPage']")
$scanScroll = $mainDocument.SelectSingleNode("//*[local-name()='ScrollViewer' and @*[local-name()='Name']='ScanContentScrollViewer']")
$scanModes = $mainDocument.SelectSingleNode("//*[local-name()='UniformGrid' and @*[local-name()='Name']='ScanModePanel']")
$scanSecondary = $mainDocument.SelectSingleNode("//*[local-name()='Grid' and @*[local-name()='Name']='ScanSecondaryGrid']")
$scanProgressCard = $mainDocument.SelectSingleNode("//*[local-name()='Border' and @*[local-name()='Name']='ScanProgressCard']")
$scanResultCard = $mainDocument.SelectSingleNode("//*[local-name()='Border' and @*[local-name()='Name']='ScanResultCard']")
$scanStatusText = $mainDocument.SelectSingleNode("//*[local-name()='TextBlock' and @*[local-name()='Name']='ScanTargetText']")
if ($null -eq $scanPage -or $null -eq $scanScroll -or
    $scanScroll.GetAttribute('VerticalScrollBarVisibility') -ne 'Auto' -or
    $scanScroll.GetAttribute('HorizontalScrollBarVisibility') -ne 'Disabled' -or
    $null -eq $scanModes -or $scanModes.GetAttribute('Columns') -ne '3' -or
    $null -eq $scanSecondary -or
    $null -eq $scanSecondary.SelectSingleNode("./*[local-name()='Grid.ColumnDefinitions']/*[local-name()='ColumnDefinition'][2]") -or
    $null -eq $scanProgressCard -or $null -eq $scanResultCard -or
    $null -eq $scanStatusText -or $scanStatusText.GetAttribute('Text') -notmatch 'Sẵn sàng') {
    throw 'The redesigned scan workspace must keep full-width scan modes, adaptive progress/results, and an honest idle state.'
}
foreach ($scanControl in @('ScanQuickOption','ScanFullOption','ScanCustomOption',
    'ScanTargetPickerPanel','SelectedTargets','ScanModeHint','ScanElapsedText',
    'ScanProgress','ScanProgressText','ScanResultSummaryText','ScanStartButton',
    'CancelScanButton','ScanStatus','ScanScopeText','ScanExitCodeText','ScanProtectionText')) {
    if ($null -eq $mainDocument.SelectSingleNode("//*[ @*[local-name()='Name']='$scanControl']")) {
        throw "Redesigned scan workspace is missing existing control: $scanControl"
    }
}
$scanOverlayPath = '.\src-overrides\Wpf\ScanPremium.xaml'
$scanTransform = Get-Content -Raw '.\scripts\apply-khang-sinh-virus-4.6-premium-square.ps1'
if (-not (Test-Path $scanOverlayPath) -or
    -not $scanTransform.Contains('ScanPremium.xaml') -or
    -not $scanTransform.Contains('$oldScanPage.ParentNode.ReplaceChild($newScanPage,$oldScanPage)')) {
    throw 'The full scan workspace overlay is not integrated into the transformation pipeline.'
}

# Offline PDF conversion must be a real WPF page, with a Defender pre-scan and valid Office package export.
$pdfNav = $mainDocument.SelectSingleNode("//*[local-name()='Button' and @*[local-name()='Name']='NavPdfConverter']")
if ($null -eq $pdfNav -or $pdfNav.GetAttribute('Tag') -ne 'PdfConverter' -or
    $null -eq $mainDocument.SelectSingleNode("//*[local-name()='Grid' and @*[local-name()='Name']='PdfConverterPage']")) {
    throw 'PDF Converter navigation or page is missing from the desktop application.'
}
foreach ($pdfControl in @('PdfChooseFileButton','PdfSelectedFileText','PdfChooseOutputFolderButton','PdfTextLayerSupportNotice',
    'PdfConvertWordButton','PdfConvertExcelButton',
    'PdfCancelButton','PdfConversionStatusText','PdfConversionOutputText','PdfOpenOutputButton')) {
    if ($null -eq $pdfConverterPage -or -not $pdfConverterPage.Contains($pdfControl)) {
        throw "PDF converter page is missing required control: $pdfControl"
    }
}
foreach ($required in @('RunCustomScanAsync(','disableRemediation: true','MaximumInputBytes','MaximumPages',
    'PdfDocument.Open(','page.Letters','TextOrientation.Horizontal','FontSize','FontName',
    'WordprocessingDocument.Create(','SpreadsheetDocument.Create(','BuildColumnAnchors(',
    'ValidateOfficeFile(','File.Move(temporaryPath, outputPath, overwrite: false)')) {
    if (-not $pdfConverterService.Contains($required)) {
        throw "PDF converter secure-processing/export requirement is missing: $required"
    }
}
foreach ($required in @('PdfChooseFile_Click','PdfDropZone_Drop','PdfConvertToWord_Click',
    'PdfConvertToExcel_Click','PdfCancel_Click','PdfOpenOutput_Click','SetPdfBusy(true)',
    'Microsoft Defender')) {
    if (-not $pdfConverterUi.Contains($required)) {
        throw "PDF converter UI workflow is incomplete: $required"
    }
}
$testProject = '.\tests\PdfConverter.SmokeTests\PdfConverter.SmokeTests.csproj'
if (-not (Test-Path $testProject) -or
    -not (Test-Path '.\tests\PdfConverter.SmokeTests\Program.cs') -or
    -not $buildScript.Contains('PdfConverter.SmokeTests')) {
    throw 'The PDF converter DOCX/XLSX export smoke test must run during the Windows build.'
}
foreach ($package in @('PdfPig','DocumentFormat.OpenXml')) {
    if (-not $projectText.Contains($package)) { throw "PDF converter dependency missing from WPF project: $package" }
}
foreach ($unneededPackage in @('TesseractOCR','PdfPig.Rendering.Skia')) {
    if ($projectText.Contains($unneededPackage)) { throw "Lightweight PDF converter must not bundle heavy optional dependency: $unneededPackage" }
}
if ($pdfConverterService.Contains('TesseractOCR') -or $pdfConverterService.Contains('GetPageAsPng(') -or
    $pdfConverterService.Contains('OCR') -and -not $pdfConverterService.Contains('cần OCR riêng')) {
    throw 'Lightweight PDF conversion must not ship bundled OCR or a native page renderer.'
}
if (-not $buildScript.Contains('Remove-Item -Force') -or
    -not $buildScript.Contains('*.pdb') -or
    -not $pdfBuildTransform.Contains('Removed {0} debug-symbol files')) {
    throw 'Development PDB files must be excluded from the installed and portable release packages.'
}

$defenderLabel = $mainDocument.SelectSingleNode("//*[local-name()='TextBlock' and @Text='Microsoft Defender']")
$elapsedLabel = $mainDocument.SelectSingleNode("//*[local-name()='TextBlock' and @*[local-name()='Name']='ScanElapsedText']")
if ($null -eq $defenderLabel -or $defenderLabel.GetAttribute('Foreground') -ne '#F5F8FF' -or
    $null -eq $elapsedLabel -or $elapsedLabel.GetAttribute('Foreground') -ne '#C4B5FD') {
    throw 'Dark-on-dark sidebar or scan timer contrast must be corrected.'
}

foreach ($expected in @('KHÁNG SINH VIRUS 4.6.4','Text="D"','Tác giả: Nguyễn Anh Duy','SỬA TỆP • QUÉT VIRUS','Sửa lỗi Office','OfficeCleanButton','NavScan','NavOffice')) {
    if (-not $main.Contains($expected)) { throw "Main workspace missing 4.6.4 product element: $expected" }
}
if (-not (Test-Path '.\Wpf\RedShieldUiMotion.cs') -or -not $motion.Contains('internal static class RedShieldUiMotion')) { throw 'Shared UI motion helper must survive removal of PC Center.' }
if (-not (Test-Path '.\Wpf\MainWindowChrome.cs') -or -not $chrome.Contains('MinimizeMainWindow_Click') -or -not $chrome.Contains('CloseMainWindow_Click') -or -not $chrome.Contains('WindowDragSurface_MouseLeftButtonDown')) { throw 'Custom title-bar controls must survive removal of the inline AI/PC partial.' }
if (-not $app.Contains('#8B5CF6') -or -not $main.Contains('#8B5CF6') -or
    -not $main.Contains('Background="#08111F"')) {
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
    if (Test-Path $path) { throw "Removed product module was copied into the 4.6.4 build: $path" }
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
    'nav.Background = selected ? new SolidColorBrush(Color.FromRgb(28, 48, 73))',
    'nav.BorderBrush = selected ? new SolidColorBrush(Color.FromRgb(139, 92, 246))',
    'Color.FromRgb(197, 181, 253)',
    'HeaderLicenseBanner.Background = new SolidColorBrush(Color.FromRgb(139, 92, 246))'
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


$ksvScanUi = Get-Content -Raw '.\Wpf\MainWindowFullMachineScan.cs'
$ksvScanService = Get-Content -Raw '.\Wpf\KsvFullMachineScanService.cs'
$ksvShield = Get-Content -Raw '.\Wpf\KsvShieldVisual.cs'
$defenderService = Get-Content -Raw '.\Wpf\Services\DefenderService.cs'
$premiumUx = Get-Content -Raw '.\Wpf\MainWindowPremiumUx.cs'
$premiumScript = Get-Content -Raw '.\scripts\apply-khang-sinh-virus-4.6-premium-square.ps1'
$dashboard = Get-Content -Raw '.\src-overrides\Wpf\DashboardPremium.xaml'
if (-not $premiumScript.Contains('$Version = ''4.6.4''') -or
    -not $premiumScript.Contains('DashboardPremium.xaml') -or
    -not $premiumScript.Contains("SetAttribute('ResizeMode','CanResize')") -or
    -not $premiumScript.Contains('Window_SizeChanged')) {
    throw 'The 4.6.4 responsive square UI transformation is incomplete.'
}
if (-not $premiumScript.Contains('$sidebarHeaderColumns.ChildNodes[0].SetAttribute(''Width'',''54'')') -or
    -not $premiumScript.Contains('$root.SetAttribute(''Width'',''820'')') -or
    -not $premiumScript.Contains('$root.SetAttribute(''Height'',''820'')') -or
    -not $premiumUx.Contains('dashboardModes.Columns = width < 740 ? 1 : 3;')) {
    throw 'Square window sizing, brand-grid alignment or responsive dashboard columns are incomplete.'
}
[xml]$dashboardDocument = $dashboard
$dashboardTitle = $dashboardDocument.SelectSingleNode("//*[local-name()='TextBlock' and @Text='Tổng quan bảo mật']")
$dashboardHeroStatus = $dashboardDocument.SelectSingleNode("//*[local-name()='TextBlock' and @*[local-name()='Name']='ProtectionStatusText']")
$dashboardScanNow = $dashboardDocument.SelectSingleNode("//*[local-name()='Button' and @*[local-name()='Name']='DashboardScanStartButton']")
if ($null -eq $dashboardTitle -or [double]$dashboardTitle.GetAttribute('FontSize') -lt 20 -or
    $null -eq $dashboardHeroStatus -or [double]$dashboardHeroStatus.GetAttribute('FontSize') -lt 18 -or
    $null -eq $dashboardScanNow -or [double]$dashboardScanNow.GetAttribute('MinHeight') -lt 44 -or
    -not $dashboard.Contains('FontSize="10"') -or -not $dashboard.Contains('FontSize="11"')) {
    throw 'Dashboard typography and primary scan action do not meet the minimum readability hierarchy.'
}
foreach ($required in @('DashboardScanQuickOption','DashboardScanFullOption','DashboardScanCustomOption',
    'DashboardScanStartButton','DashboardScanStopButton','DashboardProtectionMessage','DashboardSecuritySummaryText',
    'DashboardCurrentVersionText','DashboardUpdateSummaryText','DashboardElapsedText','QUÉT NGAY')) {
    if (-not $dashboard.Contains($required)) { throw "Premium dashboard element missing: $required" }
}
foreach ($required in @('DashboardScanMode_Changed','DashboardScanStart_Click','CopyDashboardScanModeToDetailPage',
    'SyncDashboardScanModeFromDetailPage','UpdatePageHeader','SyncDashboardSecurityDisplay','SyncDashboardUpdateDisplay',
    'ApplyResponsiveLayout','Window_SizeChanged')) {
    if (-not $premiumUx.Contains($required)) { throw "Premium dashboard interaction missing: $required" }
}
foreach ($required in @(
    'ResponsiveElementMetrics',
    'ApplyResponsiveDensity',
    'ScaleReadableFont',
    'ScaleThickness',
    'Math.Clamp(shortSide / 820.0, 0.72, 1.08)',
    '_responsiveMetrics',
    'element.Margin = ScaleThickness(metrics.Margin, density)',
    'control.Padding = scaledPadding',
    'card.CornerRadius = ScaleCornerRadius(cornerRadius, density)',
    'ResponsiveElement_Loaded',
    'DependencyPropertyHelper.GetValueSource',
    'inheritedFont / _currentDensityScale'
)) {
    if (-not $premiumUx.Contains($required)) { throw "Responsive density behavior missing: $required" }
}
if (-not $premiumUx.Contains('var sidebarWidth = width < 700 ? 156 : width < 760 ? 172 : width < 900 ? 194 : 216;') -or
    -not $premiumUx.Contains('securityCards.Columns = width < 700 ? 1 : width < 900 ? 2 : 3;') -or
    -not $premiumUx.Contains('ScanModePanel.Columns = width < 760 ? 1 : 3;') -or
    -not $premiumUx.Contains('var stackPanels = width < 900;') -or
    -not $premiumUx.Contains('Grid.SetRow(scanResultCard, stackPanels ? 1 : 0);')) {
    throw 'Compact windows must rebalance scan mode cards and stack scan progress/results when space is limited.'
}
if (-not $main.Contains('Width="820"') -or -not $main.Contains('Height="820"') -or
    -not $main.Contains('ResizeMode="CanResize"') -or
    -not $main.Contains('x:Name="SettingsPage"') -or
    -not $main.Contains('AutomationProperties.AutomationId="NavSettings"')) {
    throw 'The main window must be square/resizable and retain a Settings navigation destination.'
}
if (-not $main.Contains('x:Name="DashboardScanModePanel"') -or
    -not $main.Contains('x:Name="DashboardScanStartButton"') -or
    -not $main.Contains('x:Name="DashboardScanStopButton"')) {
    throw 'The live scan controls must be present on the overview dashboard.'
}
if (-not $mainCode.Contains('ShowPage("Dashboard");') -or
    -not $mainCode.Contains('UpdatePageHeader(page);') -or
    -not $mainCode.Contains('SyncDashboardSecurityDisplay(snapshot);') -or
    -not $mainCode.Contains('DashboardScanStopButton.Visibility = busy ? Visibility.Visible : Visibility.Collapsed;')) {
    throw 'Startup routing, live security state or dashboard scan-state synchronization is missing.'
}
if (-not $main.Contains('#08111F') -or -not $main.Contains('#8B5CF6') -or
    -not $main.Contains('#41D6C7')) {
    throw 'The visible shell/dashboard must use the Premium Dark navy/violet/security-teal palette.'
}

$stopControl = $mainDocument.SelectSingleNode("//*[local-name()='Button' and @*[local-name()='Name']='CancelScanButton']")
if ($null -eq $stopControl -or $stopControl.GetAttribute('Click') -ne 'CancelScan_Click' -or
    -not $stopControl.OuterXml.Contains('DỪNG')) {
    throw 'The scan workspace must contain its dedicated DỪNG button wired to CancelScan_Click.'
}
$ksvDialog = Get-Content -Raw '.\Wpf\DuyMessageBox.cs'
$ksvBuildScript = Get-Content -Raw '.\scripts\apply-khang-sinh-virus-4.5-finish.ps1'
$globalUsings = Get-Content -Raw '.\Wpf\GlobalUsings.cs'

$assemblyName = $project.SelectSingleNode('/Project/PropertyGroup/AssemblyName')
if ($null -eq $assemblyName -or $assemblyName.InnerText -ne 'KhangSinhVirus') {
    throw 'Main executable AssemblyName must be KhangSinhVirus, not the legacy RedShield name.'
}
if (-not $installer.Contains('AppName=KHÁNG SINH VIRUS') -or
    -not $installer.Contains('DefaultGroupName=KHÁNG SINH VIRUS') -or
    -not $installer.Contains('UninstallDisplayName=KHÁNG SINH VIRUS')) {
    throw 'Windows installed-app and Start menu names must use KHÁNG SINH VIRUS.'
}
if (-not $installer.Contains('OutputBaseFilename=KhangSinhVirus_4.6.4_Setup_x64')) {
    throw 'Inno Setup output filename must be KhangSinhVirus_4.6.4_Setup_x64.'
}
if ($mainDocument.DocumentElement.GetAttribute('Title') -ne 'KHÁNG SINH VIRUS 4.6.4') {
    throw 'Main window title must use the new KHÁNG SINH VIRUS product name and version.'
}
$installerWithoutLegacyCleanup = $installer.Replace('Type: files; Name: "{app}\RedShield.exe"','')
if ($mainCode.Contains('"RedShield.exe"') -or $mainCode.Contains("'RedShield.exe'") -or
    $buildScript.Contains('RedShield.exe') -or $installerWithoutLegacyCleanup.Contains('RedShield.exe')) {
    throw 'The main Windows executable still uses the legacy RedShield.exe file name.'
}
if (-not $ksvBuildScript.Contains('New-KsvDIcon') -or
    -not $ksvBuildScript.Contains("AddString('D'") -or
    -not $ksvBuildScript.Contains('Color]::Transparent') -or
    -not $ksvBuildScript.Contains('KhangSinhVirus')) {
    throw 'The single-letter transparent 3D D icon or new executable identity is missing.'
}
if (-not $globalUsings.Contains('global using MessageBox = RedShield.Desktop.DuyMessageBox;') -or
    -not $ksvDialog.Contains('FontFamily("Segoe UI")') -or
    -not $ksvDialog.Contains('KHÁNG SINH VIRUS')) {
    throw 'Native default-font message boxes must be routed to the themed Segoe UI dialogs.'
}
if (-not $app.Contains('<Style TargetType="TextBlock">') -or
    -not $app.Contains('<Style TargetType="{x:Type Window}">')) {
    throw 'Existing WPF global Segoe UI TextBlock/Window styles must be preserved without duplicate resource keys.'
}
if (-not $app.Contains('Value="#2A3D58"')) {
    throw 'Shared cards must use the softened navy border palette, not high-contrast white outlines.'
}
if (-not $main.Contains('AutomationProperties.AutomationId="FullMachineScanButton"') -or
    -not $main.Contains('Toàn bộ máy + Office') -or
    -not $ksvScanUi.Contains('FullMachineScan_Click') -or
    -not $mainCode.Contains('InitializeKsvFullScanExperience();') -or
    -not $main.Contains('x:Name="ScanContentScrollViewer"') -or
    -not $main.Contains('AutomationProperties.AutomationId="ScanContentScrollViewer"')) {
    throw 'The integrated full-machine scan mode, shield or scan-page scroll reset is missing.'
}
if (-not $ksvScanUi.Contains('ScanTargetText.Text = message;') -or
    -not $ksvScanUi.Contains('ScanProgressText.Text = message;') -or
    -not $ksvScanUi.Contains('ScanResultSummaryText.Text = shortSummary;')) {
    throw 'Full-machine scan progress, current target and final summary must stay synchronized.'
}
if (-not $ksvScanUi.Contains('AutomationProperties.SetAutomationId(CancelScanButton, "CancelScanButton")') -or
    -not $ksvScanUi.Contains('_scanCts = scanCancellation;') -or
    -not $ksvScanUi.Contains('SetBusy(true, "ĐANG QUÉT TOÀN BỘ MÁY"') -or
    -not $ksvScanUi.Contains('catch (OperationCanceledException) when (scanCancellation.IsCancellationRequested)') -or
    -not $mainCode.Contains('private void CancelScan_Click(') -or
    -not $mainCode.Contains('_scanCts.Cancel();')) {
    throw 'The visible Stop button must be connected to real Defender cancellation and Office process cancellation.'
}
if (-not $mainCode.Contains('Dispatcher.BeginInvoke(System.Windows.Threading.DispatcherPriority.Loaded') -or
    -not $mainCode.Contains('FullMachineScan_Click(sender, e);')) {
    throw 'The scan page must reset to the top and the full mode must launch the combined scan.'
}
foreach ($expected in @(
    'RunDefenderFullScanAsync',
    'Start-MpScan -ScanType FullScan -AsJob',
    'MpCmdRun.exe',
    '-Scan -Cancel',
    'cancelled|',
    'DriveType.Fixed',
    'DriveType.Removable',
    '.docm',
    '.xlsx',
    'ksv-office-scan',
    'ksv-office-clean',
    'Kill(entireProcessTree: true)'
)) {
    if (-not $ksvScanService.Contains($expected)) {
        throw "Full-machine Defender/Office scan component missing: $expected"
    }
}
foreach ($expected in @(
    'RequestOfficialScanCancellationAsync',
    'Arguments = "-Scan -Cancel"',
    'WindowsPrincipal',
    'Verb = isElevated ? string.Empty : "runas"',
    'Microsoft Defender không chấp nhận yêu cầu dừng',
    'MpCmdRun documents -Scan -Cancel'
)) {
    if (-not $defenderService.Contains($expected)) {
        throw "Quick/full scan cancellation contract missing: $expected"
    }
}
if (-not $ksvScanService.Contains('Id = 1002') -or
    -not $ksvScanService.Contains('sự kiện xác nhận dừng (1002)') -or
    -not $ksvScanUi.Contains('Defender xác nhận dừng · sự kiện 1002')) {
    throw 'Full-machine scan must only report stopped after Defender Event 1002 confirmation.'
}
if (-not $ksvScanService.Contains('MaxOfficeFilesPerRun = 250_000') -or
    -not $ksvScanService.Contains('EnumerationLimitReached') -or
    -not $ksvScanUi.Contains('officeResult.EnumerationLimitReached') -or
    -not $ksvScanUi.Contains('kết quả Office chỉ là một phần')) {
    throw 'Office crawler must be bounded and clearly disclose partial coverage when its limit is reached.'
}
if (-not $ksvShield.Contains('ScaleTransform') -or
    -not $ksvShield.Contains('RotateTransform') -or
    -not $ksvShield.Contains('DispatcherTimer') -or
    -not $ksvShield.Contains('IsActive ? 0.055 : 0.0045') -or
    -not $ksvShield.Contains('Layered extrusion gives the emblem a visible 3D side')) {
    throw 'The scan shield needs ambient idle movement, faster scan motion and layered 3D depth.'
}
if (-not $cli.Contains('ksvTryHandleFullMachineCommand') -or
    -not $cli.Contains('ksv-office-scan') -or
    -not $cli.Contains('ksv-office-clean') -or
    -not $cli.Contains('BatchCleanOfficeItemsAndDeleteOriginals')) {
    throw 'The Office Engine must support non-destructive full-machine macro inspection and confirmed safe cleanup.'
}
if (-not $ksvScanUi.Contains('DuyMessageBox.Show(this, prompt') -or
    -not $ksvScanUi.Contains('userAcceptedCleanup') -or
    -not $ksvScanUi.Contains('cleaned.OriginalsDeleted')) {
    throw 'The app must ask before creating clean copies and report original-file deletion/retention.'
}
if ($installer -notmatch '(?s)\[InstallDelete\].*?RedShield\.exe') {
    throw 'The installer must remove the obsolete executable when upgrading an existing installation.'
}

Write-Host 'KHÁNG SINH VIRUS 4.6.4 validation passed: new D icon, KhangSinhVirus.exe identity, branded Segoe UI dialogs, animated shield, full Defender scan, macro inspection and confirm-before-clean flow.'

