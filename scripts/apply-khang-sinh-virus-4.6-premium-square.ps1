$ErrorActionPreference = 'Stop'
$Version = '4.6.3'
$mainPath = '.\Wpf\MainWindow.xaml'
$codePath = '.\Wpf\MainWindow.xaml.cs'
$appPath = '.\Wpf\App.xaml'
$projectPath = '.\Wpf\RedShield.Desktop.csproj'
$installerPath = '.\Installer\RedShield.iss'
$buildPath = '.\build.ps1'

foreach ($path in @($mainPath,$codePath,$appPath,$projectPath,$installerPath,$buildPath,
    '.\src-overrides\Wpf\MainWindowPremiumUx.cs','.\src-overrides\Wpf\DashboardPremium.xaml',
    '.\src-overrides\Wpf\ScanPremium.xaml',
    '.\src-overrides\Wpf\PdfConverterPremium.xaml',
    '.\src-overrides\Wpf\MainWindowPdfConverter.cs',
    '.\src-overrides\Wpf\Services\PdfConversionService.cs')) {
    if (-not (Test-Path $path)) { throw "Missing 4.6.2 source asset: $path" }
}
Copy-Item '.\src-overrides\Wpf\MainWindowPremiumUx.cs' '.\Wpf\' -Force
Copy-Item '.\src-overrides\Wpf\MainWindowPdfConverter.cs' '.\Wpf\' -Force
Copy-Item '.\src-overrides\Wpf\Services\PdfConversionService.cs' '.\Wpf\Services\' -Force

# Assembly/product version.
[xml]$projectXml = Get-Content -Raw $projectPath
foreach ($tag in @('Version','AssemblyVersion','FileVersion','InformationalVersion')) {
    foreach ($node in $projectXml.SelectNodes('/Project/PropertyGroup/' + $tag)) { $node.InnerText = $Version }
}
# PDF conversion dependencies are pinned to stable versions; OCR models are bundled for offline use.
$packageGroup = $projectXml.SelectSingleNode('/Project/ItemGroup[PackageReference]')
if ($null -eq $packageGroup) {
    $packageGroup = $projectXml.CreateElement('ItemGroup')
    [void]$projectXml.DocumentElement.AppendChild($packageGroup)
}
$packageVersions = [ordered]@{
    'PdfPig'='0.1.16'
    'PdfPig.Rendering.Skia'='0.1.16.8'
    'DocumentFormat.OpenXml'='3.5.1'
    'SkiaSharp.NativeAssets.Win32'='3.119.4'
    'TesseractOCR'='5.5.11'
}
foreach ($packageName in $packageVersions.Keys) {
    $reference = $projectXml.SelectSingleNode("/Project/ItemGroup/PackageReference[@Include='$packageName']")
    if ($null -eq $reference) {
        $reference = $projectXml.CreateElement('PackageReference')
        $reference.SetAttribute('Include',$packageName)
        $reference.SetAttribute('Version',$packageVersions[$packageName])
        [void]$packageGroup.AppendChild($reference)
    }
}
$contentNode = $projectXml.SelectSingleNode("/Project/ItemGroup/Content[@Include='tessdata\*.traineddata']")
if ($null -eq $contentNode) {
    $contentNode = $projectXml.CreateElement('Content')
    $contentNode.SetAttribute('Include','tessdata\*.traineddata')
    $contentNode.SetAttribute('CopyToOutputDirectory','PreserveNewest')
    $contentNode.SetAttribute('CopyToPublishDirectory','PreserveNewest')
    [void]$packageGroup.AppendChild($contentNode)
}
$projectXml.Save((Resolve-Path $projectPath))

# Bundle official Tesseract fast models so OCR never needs a runtime network download.
$ocrDataPath = Join-Path $PWD 'Wpf\tessdata'
New-Item -ItemType Directory -Force -Path $ocrDataPath | Out-Null
$ocrBaseUri = 'https://raw.githubusercontent.com/tesseract-ocr/tessdata_fast/4.1.0'
foreach ($language in @('vie','eng')) {
    $modelPath = Join-Path $ocrDataPath ($language + '.traineddata')
    if (-not (Test-Path $modelPath) -or (Get-Item $modelPath).Length -lt 250000) {
        Invoke-WebRequest -Uri ($ocrBaseUri + '/' + $language + '.traineddata') -OutFile $modelPath
    }
    $modelInfo = Get-Item $modelPath
    if ($modelInfo.Length -lt 250000 -or $modelInfo.Length -gt 25000000) {
        throw "Tesseract model $language has an unexpected size: $($modelInfo.Length) bytes."
    }
    Write-Host ("Bundled OCR model {0}: {1:N1} MB" -f $language,($modelInfo.Length / 1MB))
}

# Shared Premium Dark design tokens: navy surfaces, violet actions, teal security accents.
$palette = [ordered]@{
    '#0B0812'='#08111F'; '#10091D'='#0D1728'; '#100A1A'='#0D1728'; '#17101F'='#0A1424'
    '#171020'='#101B2D'; '#181020'='#101B2D'; '#1A1227'='#121F33'; '#21172F'='#14223A'
    '#211532'='#16263D'; '#1D152A'='#16263D'; '#1B1428'='#14233A'; '#2B1C3F'='#1E3048'
    '#302047'='#1C2D47'; '#56318A'='#203B5A'; '#3B2555'='#2A3C55'; '#3B2A50'='#293A55'
    '#3B2A51'='#293A55'; '#3B2B50'='#293A55'; '#4A365F'='#2A3D58'; '#6C43A5'='#6456A0'
    '#7545C9'='#6D4CCB'; '#A36BFF'='#8B5CF6'; '#9860EA'='#775BE6'; '#C49AFF'='#A78BFA'
    '#C7A2FF'='#41D6C7'; '#DCC4FF'='#C4B5FD'; '#D5C9E7'='#D5E0F0'; '#B7AACF'='#9BAEC8'
    '#B9ACD0'='#9BAEC8'; '#C1B5D6'='#BECDE0'; '#C4B7D7'='#B8C8DC'; '#D7CBE8'='#CAD7E8'
    '#F0E9FC'='#EDF4FF'; '#F2EBFF'='#F5F8FF'; '#EDE5FA'='#E6EEF9'; '#16865B'='#34D399'
    '#0D6975'='#F59E0B'
}
foreach ($file in @($appPath,$mainPath)) {
    $text = Get-Content -Raw $file
    foreach ($old in $palette.Keys) { $text = $text.Replace($old,$palette[$old]) }
    $text = $text.Replace('Background="#FFFFFF"','Background="#101B2D"')
    $text = $text.Replace('Foreground="#FFFFFF"','Foreground="#F5F8FF"')
    Set-Content -Path $file -Value $text -Encoding utf8
}

# App-level card/button/radio design refinements.
$appXml = [System.Xml.XmlDocument]::new()
$appXml.PreserveWhitespace = $false
$appXml.Load((Resolve-Path $appPath))
foreach ($brand in @(
    @{ Key = 'BrandTeal'; Value = '#8B5CF6' },
    @{ Key = 'BrandTealDark'; Value = '#6D4CCB' },
    @{ Key = 'BrandGold'; Value = '#41D6C7' }
)) {
    $token = $appXml.SelectSingleNode("//*[local-name()='Color' and @*[local-name()='Key']='$($brand.Key)']")
    if ($null -eq $token) { throw "Missing application color resource: $($brand.Key)" }
    $token.InnerText = $brand.Value
}
$card = $appXml.SelectSingleNode("//*[local-name()='Style' and @*[local-name()='Key']='Card']")
if ($null -ne $card) {
    foreach ($setter in $card.SelectNodes("./*[local-name()='Setter']")) {
        switch ($setter.GetAttribute('Property')) {
            'Background' { $setter.SetAttribute('Value','#101C30') }
            'BorderBrush' { $setter.SetAttribute('Value','#2A3D58') }
            'CornerRadius' { $setter.SetAttribute('Value','16') }
            'Padding' { $setter.SetAttribute('Value','16') }
        }
        $shadow = $setter.SelectSingleNode("./*[local-name()='DropShadowEffect']")
        if ($null -ne $shadow) {
            $shadow.SetAttribute('BlurRadius','12')
            $shadow.SetAttribute('ShadowDepth','1')
            $shadow.SetAttribute('Opacity','0.035')
            $shadow.SetAttribute('Color','#64748B')
        }
    }
}

# Keep scrollbars discreet: narrow track, muted idle thumb, brighter only on interaction.
$scrollBarStyle = $appXml.SelectSingleNode("//*[local-name()='Style' and @TargetType='{x:Type ScrollBar}']")
if ($null -eq $scrollBarStyle) { throw 'Shared ScrollBar style is missing.' }
foreach ($setter in $scrollBarStyle.SelectNodes("./*[local-name()='Setter']")) {
    switch ($setter.GetAttribute('Property')) {
        'Background' { $setter.SetAttribute('Value','#0D1728') }
        'Foreground' { $setter.SetAttribute('Value','#62577C') }
        'BorderBrush' { $setter.SetAttribute('Value','#25334A') }
    }
}
$verticalThumb = $scrollBarStyle.SelectSingleNode(".//*[local-name()='Thumb']")
if ($null -ne $verticalThumb) { $verticalThumb.SetAttribute('Opacity','0.78') }
foreach ($setter in $scrollBarStyle.SelectNodes(".//*[local-name()='Trigger' and @*[local-name()='Property']='Orientation' and @*[local-name()='Value']='Vertical']/*[local-name()='Setter']")) {
    if ($setter.GetAttribute('Property') -eq 'Width') { $setter.SetAttribute('Value','5') }
}

$appXml.Save((Resolve-Path $appPath))

# Install the new dashboard while retaining the real Defender, Office and Windows Security pages.
$mainXml = [System.Xml.XmlDocument]::new()
$mainXml.PreserveWhitespace = $false
$mainXml.Load((Resolve-Path $mainPath))
$oldDashboard = $mainXml.SelectSingleNode("//*[local-name()='Grid' and @*[local-name()='Name']='DashboardPage']")
if ($null -eq $oldDashboard) { throw 'DashboardPage was not found.' }
$dashboardDoc = [System.Xml.XmlDocument]::new()
$dashboardDoc.Load((Resolve-Path '.\src-overrides\Wpf\DashboardPremium.xaml'))
$newDashboard = $mainXml.ImportNode($dashboardDoc.DocumentElement,$true)
[void]$oldDashboard.ParentNode.ReplaceChild($newDashboard,$oldDashboard)

# Replace the cramped legacy scan workspace with a full-width, readable layout.
$oldScanPage = $mainXml.SelectSingleNode("//*[local-name()='Grid' and @*[local-name()='Name']='ScanPage']")
if ($null -eq $oldScanPage) { throw 'ScanPage was not found.' }
$scanDoc = [System.Xml.XmlDocument]::new()
$scanDoc.Load((Resolve-Path '.\src-overrides\Wpf\ScanPremium.xaml'))
$newScanPage = $mainXml.ImportNode($scanDoc.DocumentElement,$true)
[void]$oldScanPage.ParentNode.ReplaceChild($newScanPage,$oldScanPage)

# Add the secure offline PDF converter as a first-class product page.
$pdfPageDoc = [System.Xml.XmlDocument]::new()
$pdfPageDoc.Load((Resolve-Path '.\src-overrides\Wpf\PdfConverterPremium.xaml'))
$newPdfPage = $mainXml.ImportNode($pdfPageDoc.DocumentElement,$true)
$pdfPageHost = $newScanPage.ParentNode
[void]$pdfPageHost.AppendChild($newPdfPage)

$navStack = $mainXml.SelectSingleNode("//*[local-name()='StackPanel' and @*[local-name()='Name']='NavItems']")
$navOffice = $mainXml.SelectSingleNode("//*[local-name()='Button' and @*[local-name()='Name']='NavOffice']")
$navQuarantine = $mainXml.SelectSingleNode("//*[local-name()='Button' and @*[local-name()='Name']='NavQuarantine']")
if ($null -eq $navStack -or $null -eq $navOffice -or $null -eq $navQuarantine) {
    throw 'Cannot locate sidebar insertion points for PDF converter.'
}
$navFragment = @'
<Button xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        x:Name="NavPdfConverter" Style="{StaticResource NavButton}"
        Tag="PdfConverter" Click="Nav_Click"
        AutomationProperties.AutomationId="NavPdfConverter">
  <StackPanel Orientation="Horizontal">
    <TextBlock Text="⇧" FontSize="17" Width="28"/>
    <TextBlock Text="Chuyển đổi PDF" VerticalAlignment="Center"/>
  </StackPanel>
</Button>
'@
$navFragmentDoc = [System.Xml.XmlDocument]::new()
$navFragmentDoc.LoadXml($navFragment)
[void]$navStack.InsertBefore($mainXml.ImportNode($navFragmentDoc.DocumentElement,$true),$navQuarantine)

# Default window is near-square (820x820), but shrinks to fit the current Windows work area.
$root = $mainXml.DocumentElement
$root.SetAttribute('Title',"KHÁNG SINH VIRUS $Version")
$root.SetAttribute('Width','820')
$root.SetAttribute('Height','820')
$root.SetAttribute('MinWidth','640')
$root.SetAttribute('MinHeight','640')
$root.SetAttribute('ResizeMode','CanResize')
$root.SetAttribute('SizeChanged','Window_SizeChanged')
$appShell = $mainXml.SelectSingleNode("//*[local-name()='Grid' and @*[local-name()='Name']='AppShell']")
$appRows = $appShell.SelectSingleNode("./*[local-name()='Grid.RowDefinitions']")
$appCols = $appShell.SelectSingleNode("./*[local-name()='Grid.ColumnDefinitions']")
$appRows.ChildNodes[0].SetAttribute('Height','38')
$appCols.ChildNodes[0].SetAttribute('Width','204')
$rightShell = $appShell.SelectSingleNode("./*[local-name()='Grid' and @Grid.Column='1']")
$rightRows = $rightShell.SelectSingleNode("./*[local-name()='Grid.RowDefinitions']")
$rightRows.ChildNodes[0].SetAttribute('Height','64')
$rightRows.ChildNodes[2].SetAttribute('Height','24')
$pageHost = $mainXml.SelectSingleNode("//*[local-name()='Grid' and @*[local-name()='Name']='PageHost']")
$pageHost.SetAttribute('Margin','17,14,17,14')

# Compact sidebar branding and labels so they remain readable at 640-700px square windows.
$sidebar = $appShell.SelectSingleNode("./*[local-name()='Border' and @Grid.Column='0']")
$sidebarGrid = $sidebar.SelectSingleNode("./*[local-name()='Grid']")
if ($null -eq $sidebarGrid) { throw 'Sidebar content grid is missing.' }
$sidebarGrid.SetAttribute('Margin','12,14,8,12')
$sidebarLogo = $sidebarGrid.SelectSingleNode(".//*[local-name()='Border' and @Width='68' and @Height='32']")
if ($null -eq $sidebarLogo) { throw 'Sidebar D mark host is missing.' }
$sidebarLogo.SetAttribute('Width','38')
$sidebarLogo.SetAttribute('Height','36')

# The logo and product name share a nested header Grid; adjust that Grid, not the outer sidebar layout.
$sidebarHeaderGrid = $sidebarLogo.ParentNode
$sidebarHeaderColumns = $sidebarHeaderGrid.SelectSingleNode("./*[local-name()='Grid.ColumnDefinitions']")
if ($null -eq $sidebarHeaderColumns -or $sidebarHeaderColumns.ChildNodes.Count -lt 2) {
    throw 'Sidebar logo/product-name column definitions are missing.'
}
$sidebarHeaderColumns.ChildNodes[0].SetAttribute('Width','54')
foreach ($brandLabel in $sidebarGrid.SelectNodes(".//*[local-name()='TextBlock' and (@Text='KHÁNG SINH' or @Text='VIRUS')]")) {
    $brandLabel.SetAttribute('FontSize','9.5')
    $brandLabel.SetAttribute('FontWeight','SemiBold')
    $brandLabel.SetAttribute('TextWrapping','NoWrap')
    $brandLabel.SetAttribute('TextTrimming','None')
}
$sidebarNav = $mainXml.SelectSingleNode("//*[local-name()='ScrollViewer' and @*[local-name()='Name']='NavScrollViewer']")
foreach ($navButton in $sidebarNav.SelectNodes(".//*[local-name()='Button']")) {
    $navButton.SetAttribute('Padding','6,4')
    $navButton.SetAttribute('MinHeight','39')
    foreach ($navLabel in $navButton.SelectNodes(".//*[local-name()='TextBlock' and @Grid.Column='1']")) {
        $navLabel.SetAttribute('FontSize','10')
        $navLabel.SetAttribute('TextWrapping','NoWrap')
        $navLabel.SetAttribute('TextTrimming','None')
        $navLabel.SetAttribute('MaxWidth','110')
    }
}

# Page header now names the active section; updater is presented as Settings.
$headerSection = $mainXml.SelectSingleNode("//*[local-name()='TextBlock' and @Text='KHÔNG GIAN BẢO VỆ']")
$headerTitle = $mainXml.SelectSingleNode("//*[local-name()='TextBlock' and @Text='An ninh kỹ thuật số']")
if ($null -eq $headerSection -or $null -eq $headerTitle) { throw 'Shared page header labels were not found.' }
$headerSection.SetAttribute('Name','http://schemas.microsoft.com/winfx/2006/xaml','HeaderSectionLabel')
$headerTitle.SetAttribute('Name','http://schemas.microsoft.com/winfx/2006/xaml','HeaderPageTitle')
$headerGrid = $headerSection.ParentNode.ParentNode
$headerGrid.SetAttribute('Margin','22,0,22,0')
$headerLeftStack = $headerSection.ParentNode
$headerSection.SetAttribute('FontSize','9')
$headerSection.SetAttribute('TextWrapping','NoWrap')
$headerTitle.SetAttribute('FontSize','16')
$headerTitle.SetAttribute('TextWrapping','NoWrap')
$headerTitle.SetAttribute('TextTrimming','None')
$headerActions = $headerGrid.SelectSingleNode("./*[local-name()='StackPanel' and @*[local-name()='Grid.Column']='1']")
if ($null -eq $headerActions) { throw 'Shared header action stack is missing.' }
# The security and Help destinations already exist in the sidebar; remove duplicate top-row shortcuts
# so the active page title has enough horizontal space at 820x820 and on smaller displays.
foreach ($button in @($headerActions.SelectNodes("./*[local-name()='Button']"))) {
    if ($button.GetAttribute('Click') -eq 'GoSecurity_Click' -or $button.GetAttribute('Tag') -eq 'Help') {
        [void]$headerActions.RemoveChild($button)
    }
}
$settingsPage = $mainXml.SelectSingleNode("//*[local-name()='Grid' and @*[local-name()='Name']='LicensePage']")
if ($null -eq $settingsPage) { throw 'The existing update page is missing.' }
$settingsPage.SetAttribute('Name','http://schemas.microsoft.com/winfx/2006/xaml','SettingsPage')
foreach ($node in $settingsPage.SelectNodes(".//*[local-name()='TextBlock']")) {
    if ($node.GetAttribute('Text') -eq 'CẬP NHẬT PHẦN MỀM') { $node.SetAttribute('Text','CÀI ĐẶT & CẬP NHẬT') }
    if ($node.GetAttribute('Text') -eq 'Cập nhật phần mềm') { $node.SetAttribute('Text','Cài đặt ứng dụng') }
}
$settingsStack = $settingsPage.SelectSingleNode(".//*[local-name()='ScrollViewer']/*[local-name()='StackPanel']")
if ($null -ne $settingsStack) {
    $info = @'
<Border xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Style="{StaticResource Card}" Margin="0,0,0,10">
  <StackPanel>
    <TextBlock Text="GIAO DIỆN ỨNG DỤNG" FontSize="8" FontWeight="Bold" Foreground="#41D6C7"/>
    <TextBlock Text="Premium Dark · Navy / Violet" FontSize="13" FontWeight="Bold" Margin="0,5,0,3"/>
    <TextBlock Text="Cửa sổ gần vuông, thay đổi kích thước theo màn hình. Trạng thái bảo mật lấy từ Windows; ứng dụng không tự thay đổi chính sách của Defender." FontSize="8" Foreground="#9BAEC8" TextWrapping="Wrap"/>
  </StackPanel>
</Border>
'@
    $infoDoc = [System.Xml.XmlDocument]::new()
    $infoDoc.LoadXml($info)
    [void]$settingsStack.InsertBefore($mainXml.ImportNode($infoDoc.DocumentElement,$true),$settingsStack.FirstChild)
}
$settingsNav = $mainXml.SelectSingleNode("//*[local-name()='Button' and @Tag='License']")
if ($null -eq $settingsNav) { throw 'The updater navigation item is missing.' }
$settingsNav.SetAttribute('Tag','Settings')
$settingsNav.SetAttribute('AutomationProperties.AutomationId','NavSettings')
foreach ($label in $settingsNav.SelectNodes(".//*[local-name()='TextBlock']")) {
    if ($label.GetAttribute('Text') -eq 'Cập nhật phần mềm') { $label.SetAttribute('Text','Cài đặt') }
}
# Preserve Help as an additional destination; the eight requested main destinations remain present.
$mainText = $mainXml.OuterXml.Replace('4.5.2',$Version)
foreach ($old in $palette.Keys) { $mainText = $mainText.Replace($old,$palette[$old]) }
Set-Content -Path $mainPath -Value $mainText -Encoding utf8

# Keep existing scan actions and settings page intact; synchronize the new Dashboard controls.
$code = Get-Content -Raw $codePath
$code = $code.Replace('4.5.2',$Version).Replace('4.5.1',$Version)
$code = $code.Replace('LicensePage','SettingsPage')
$code = $code.Replace('"License" => SettingsPage','"Settings" => SettingsPage')
$code = $code.Replace('page == "License"','page == "Settings"')
$code = $code.Replace('ShowPage("License")','ShowPage("Settings")')
$showPageRoute = '        _currentPage = page;'
if (-not $code.Contains($showPageRoute)) { throw 'ShowPage route anchor is missing.' }
$code = $code.Replace($showPageRoute,$showPageRoute + [Environment]::NewLine +
    '        PdfConverterPage.Visibility = page == "PdfConverter" ? Visibility.Visible : Visibility.Collapsed;')
$dashboardCtorPattern = '(?m)(AddLog\("Engine quét mã độc: Microsoft Defender; kiểm tra cấu trúc Office: RedShield\.OfficeEngine\."\);\s*)ShowPage\("Scan"\);'
$dashboardCtorReplacement = '$1_premiumDashboardReady = true;' + [Environment]::NewLine +
    '        ShowPage("Dashboard");' + [Environment]::NewLine +
    '        SyncDashboardScanModeFromDetailPage();' + [Environment]::NewLine +
    '        ApplyResponsiveLayout();'
if ([regex]::Matches($code,$dashboardCtorPattern).Count -ne 1) {
    throw 'Could not find the single initial Scan-page route after the startup log.'
}
$code = [regex]::Replace($code,$dashboardCtorPattern,$dashboardCtorReplacement,1)
if (-not $code.Contains('ShowPage("Dashboard");') -or -not $code.Contains('_premiumDashboardReady = true;')) {
    throw 'The application must enter the live overview only after all WPF controls have loaded.'
}
$windowStart = $code.IndexOf('    private void ConfigureWindowForDisplay()')
$windowEnd = $code.IndexOf('    private async void Window_Loaded', $windowStart)
if ($windowStart -lt 0 -or $windowEnd -lt 0) { throw 'ConfigureWindowForDisplay method was not found.' }
$windowMethod = @'
    private void ConfigureWindowForDisplay()
    {
        var workArea = SystemParameters.WorkArea;
        var available = Math.Max(480.0, Math.Min(workArea.Width - 28, workArea.Height - 42));
        var size = Math.Min(820.0, available);
        Width = size;
        Height = size;
        MinWidth = Math.Min(640.0, size);
        MinHeight = Math.Min(640.0, size);
        WindowStyle = WindowStyle.None;
        ResizeMode = ResizeMode.CanResize;
        ShowInTaskbar = true;
        WindowStartupLocation = WindowStartupLocation.Manual;
        WindowState = WindowState.Normal;
        SourceInitialized += (_, _) => RemoveNativeMaximizeButton();
        Left = workArea.Left + Math.Max(0, (workArea.Width - Width) / 2);
        Top = workArea.Top + Math.Max(0, (workArea.Height - Height) / 2);
    }

'@
$code = $code.Substring(0,$windowStart) + $windowMethod + $code.Substring($windowEnd)
$showPage = '        _currentPage = page;'
if (-not $code.Contains($showPage)) { throw 'ShowPage method was not found.' }
$code = $code.Replace($showPage,$showPage + [Environment]::NewLine + '        UpdatePageHeader(page);')
$modeChanged = '    private void ScanMode_Changed(object sender, RoutedEventArgs e)' + [Environment]::NewLine + '    {' + [Environment]::NewLine + '        UpdateScanModeLayout();'
if (-not $code.Contains($modeChanged)) { throw 'ScanMode_Changed method was not found.' }
$code = $code.Replace($modeChanged,$modeChanged + [Environment]::NewLine + '        if (!_syncingDashboardScanModes) SyncDashboardScanModeFromDetailPage();')
$code = $code.Replace('        ShowPage("Scan");' + [Environment]::NewLine + '        await RunQuickScanAsync();',
    '        if (_currentPage != "Dashboard") ShowPage("Scan");' + [Environment]::NewLine + '        await RunQuickScanAsync();')
$code = $code.Replace('        ShowPage("Scan");' + [Environment]::NewLine + '        await RunScanWithHistoryAsync(',
    '        if (_currentPage != "Dashboard") ShowPage("Scan");' + [Environment]::NewLine + '        await RunScanWithHistoryAsync(')
$busyAnchor = '        ScanStartButton.IsEnabled = !busy;'
if (-not $code.Contains($busyAnchor)) { throw 'SetBusy method was not found.' }
$code = $code.Replace($busyAnchor,$busyAnchor + [Environment]::NewLine +
    '        DashboardScanModePanel.IsEnabled = !busy;' + [Environment]::NewLine +
    '        DashboardScanStartButton.Visibility = busy ? Visibility.Collapsed : Visibility.Visible;' + [Environment]::NewLine +
    '        DashboardScanStartButton.IsEnabled = !busy;' + [Environment]::NewLine +
    '        DashboardScanStopButton.Visibility = busy ? Visibility.Visible : Visibility.Collapsed;' + [Environment]::NewLine +
    '        DashboardScanStopButton.IsEnabled = busy;')
$cancelAnchor = '        CancelScanButton.IsEnabled = false;'
if ($code.Contains($cancelAnchor)) {
    $code = $code.Replace($cancelAnchor,$cancelAnchor + [Environment]::NewLine + '        DashboardScanStopButton.IsEnabled = false;')
}
$securityGood = '            ProtectionStatusText.Foreground = StatusBrush(overallHealthy);'
if (-not $code.Contains($securityGood)) { throw 'Live security state update was not found.' }
$code = $code.Replace($securityGood,$securityGood + [Environment]::NewLine + '            SyncDashboardSecurityDisplay(snapshot);')
$securityUnknown = '            ProtectionStatusText.Foreground = StatusBrush(false);'
if (-not $code.Contains($securityUnknown)) { throw 'Unknown security state update was not found.' }
$code = $code.Replace($securityUnknown,$securityUnknown + [Environment]::NewLine + '            SyncDashboardSecurityDisplay(null);')
$versionInit = '        CurrentVersionText.Text = "Phiên bản hiện tại: " + GetCurrentVersion();'
if (-not $code.Contains($versionInit)) { throw 'Current version initialization was not found.' }
$code = $code.Replace($versionInit,$versionInit + [Environment]::NewLine + '        SyncDashboardUpdateDisplay();')
$code = $code.Replace('return version is null ? "4.0.0"', 'return version is null ? "4.6.2"')
$code = $code.Replace('new SolidColorBrush(enabled ? Color.FromRgb(22, 134, 91) : Color.FromRgb(13, 105, 117))',
    'new SolidColorBrush(enabled ? Color.FromRgb(52, 211, 153) : Color.FromRgb(245, 158, 11))')
$code = $code.Replace('Color.FromRgb(55, 34, 80)','Color.FromRgb(28, 48, 73)')
$code = $code.Replace('Color.FromRgb(163, 107, 255)','Color.FromRgb(139, 92, 246)')
$code = $code.Replace('Color.FromRgb(220, 196, 255)','Color.FromRgb(197, 181, 253)')
$code = $code.Replace('Color.FromRgb(183, 170, 207)','Color.FromRgb(155, 174, 200)')
$clock = '                ScanElapsedText.Text = (DateTimeOffset.Now - started).ToString(@"hh\:mm\:ss");'
if ($code.Contains($clock)) {
    $dashboardClock = '            if (DashboardElapsedText is not null && _scanUiStartedAt is DateTimeOffset dashboardStarted) DashboardElapsedText.Text = (DateTimeOffset.Now - dashboardStarted).ToString(@"hh\:mm\:ss");'
    $code = $code.Replace($clock,$clock + [Environment]::NewLine + $dashboardClock)
}
$code = $code.Replace('            ReleaseNotesText.Text = _latestRelease?.ReleaseNotes ?? "Chưa có ghi chú phát hành.";','            ReleaseNotesText.Text = _latestRelease?.ReleaseNotes ?? "Chưa có ghi chú phát hành.";'+[Environment]::NewLine+'            SyncDashboardUpdateDisplay();')
$code = $code.Replace('            UpdateStatusText.Text = result.Message;','            UpdateStatusText.Text = result.Message;'+[Environment]::NewLine+'            SyncDashboardUpdateDisplay();')
Set-Content -Path $codePath -Value $code -Encoding utf8

# Preserve the established Installer AppId; update version and artifact name only.
$installer = Get-Content -Raw $installerPath
$installer = $installer.Replace('4.5.2',$Version).Replace('4.5.1',$Version)
$installer = [regex]::Replace($installer,'(?im)^AppVersion=.*$',"AppVersion=$Version")
$installer = [regex]::Replace($installer,'(?im)^OutputBaseFilename=.*
$build = Get-Content -Raw $buildPath
$build = $build.Replace('4.5.2',$Version).Replace('4.5.1',$Version)
$publishAnchor = 'if ($LASTEXITCODE -ne 0) { throw "dotnet publish thất bại với mã $LASTEXITCODE" }'
if (-not $build.Contains($publishAnchor)) { throw 'Cannot find the publish checkpoint for PDF converter smoke tests.' }
$pdfSmokeStep = $publishAnchor + [Environment]::NewLine +
    "Write-Host '[PDF] Kiểm tra tạo và mở lại DOCX/XLSX...' -ForegroundColor Cyan" + [Environment]::NewLine +
    "& dotnet run --project (Join-Path $root 'tests\PdfConverter.SmokeTests\PdfConverter.SmokeTests.csproj') -c Release" + [Environment]::NewLine +
    'if ($LASTEXITCODE -ne 0) { throw "PDF converter DOCX/XLSX smoke test failed: $LASTEXITCODE" }'
$build = $build.Replace($publishAnchor,$pdfSmokeStep)
Set-Content -Path $buildPath -Value $build -Encoding utf8

# Update the product guide with the offline PDF conversion scope and limitations.
$readmePath = '.\README.md'
if (Test-Path $readmePath) {
    $readme = Get-Content -Raw $readmePath
    $readme = $readme.Replace('# KHÁNG SINH VIRUS 4.6.1 — Premium Dark Windows Security',
        '# KHÁNG SINH VIRUS 4.6.3 — Premium Dark Windows Security')
    $pdfSection = @'
## Điểm mới trong 4.6.3 — Chuyển đổi PDF ngoại tuyến

- **PDF sang Word / Excel:** dùng PdfPig để đọc lớp văn bản và tọa độ; tạo DOCX/XLSX thật bằng Open XML SDK, không chèn toàn bộ PDF thành ảnh.
- **OCR cục bộ:** Tesseract 5 với dữ liệu tiếng Việt và tiếng Anh được đóng gói; không cần tải tài liệu lên mạng.
- **Quét trước khi xử lý:** Microsoft Defender quét PDF ở chế độ -DisableRemediation; nếu quét không xác nhận thành công, ứng dụng không mở PDF để chuyển đổi.
- **Giới hạn đầu vào:** tối đa 100 MB và 250 trang mỗi tài liệu; PDF gốc luôn được giữ nguyên.
- **Giới hạn định dạng:** văn bản, dòng và khoảng cách được tái tạo; bảng Excel được suy ra theo khoảng cách tọa độ. Ảnh, biểu mẫu, chữ ký và bố cục phức tạp có thể không khớp hoàn toàn; OCR cần rà soát thủ công.

'@
    if (-not $readme.Contains('## Điểm mới trong 4.6.3')) {
        $readme = $readme.Replace('## Điểm mới trong 4.6.1', $pdfSection + '## Điểm mới trong 4.6.1')
    }
    Set-Content -Path $readmePath -Value $readme -Encoding utf8
}

# Lower idle shield refresh rate; retain smooth 30fps motion during scans.
$shieldPath = '.\Wpf\KsvShieldVisual.cs'
$shield = Get-Content -Raw $shieldPath
$shield = $shield.Replace('Interval = TimeSpan.FromMilliseconds(32)','Interval = TimeSpan.FromMilliseconds(80)')
$shield = $shield.Replace('        IsActive = active;' + [Environment]::NewLine + '        UpdateTimer();',
    '        IsActive = active;' + [Environment]::NewLine +
    '        _timer.Interval = TimeSpan.FromMilliseconds(active ? 33 : 80);' + [Environment]::NewLine +
    '        UpdateTimer();')
Set-Content -Path $shieldPath -Value $shield -Encoding utf8

Write-Host 'KHÁNG SINH VIRUS 4.6.3 Premium Dark + offline PDF conversion transformation applied.'
,("OutputBaseFilename=KhangSinhVirus_" + $Version + "_Setup_x64"))
if (-not $installer.Contains("OutputBaseFilename=KhangSinhVirus_" + $Version + "_Setup_x64")) { throw 'Inno Setup output filename is not 4.6.3.' }

# Bundle the official Microsoft Visual C++ 2026 x64 runtime required by the
# Tesseract OCR native binaries. Verify the Authenticode signer before packaging.
$vcRedistPath = Join-Path $PWD 'Tools\vc_redist.x64.exe'
New-Item -ItemType Directory -Force -Path (Split-Path $vcRedistPath) | Out-Null
if (-not (Test-Path $vcRedistPath) -or (Get-Item $vcRedistPath).Length -lt 1000000) {
    Invoke-WebRequest -Uri 'https://aka.ms/vs/18/release/vc_redist.x64.exe' -OutFile $vcRedistPath
}
$vcSignature = Get-AuthenticodeSignature -FilePath $vcRedistPath
if ($vcSignature.Status -ne 'Valid' -or $vcSignature.SignerCertificate.Subject -notmatch 'Microsoft Corporation') {
    throw 'The downloaded Visual C++ runtime does not have a valid Microsoft Authenticode signature.'
}

# Install the signed runtime silently if it is not present. The OCR remains optional;
# text-layer PDF conversion still works when OCR is not selected.
$vcCode = @'
function IsVC18RuntimeInstalled: Boolean;
var
  Installed: Cardinal;
begin
  Result := RegQueryDWordValue(HKLM64, 'SOFTWARE\Microsoft\VisualStudio\18.0\VC\Runtimes\x64', 'Installed', Installed) and (Installed = 1);
end;
'@
if (-not $installer.Contains('function IsVC18RuntimeInstalled: Boolean;')) {
    $installer += [Environment]::NewLine + '[Code]' + [Environment]::NewLine + $vcCode + [Environment]::NewLine
}
$vcFileLine = 'Source: "..\Tools\vc_redist.x64.exe"; DestDir: "{tmp}"; Flags: deleteafterinstall'
if (-not $installer.Contains($vcFileLine)) {
    $installer = $installer.Replace('Source: "{#PublishDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs',
        'Source: "{#PublishDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs' + [Environment]::NewLine + $vcFileLine)
}
$vcRunLine = 'Filename: "{tmp}\vc_redist.x64.exe"; Parameters: "/install /quiet /norestart"; StatusMsg: "Cài thư viện OCR Microsoft Visual C++..."; Flags: runhidden waituntilterminated; Check: not IsVC18RuntimeInstalled'
if (-not $installer.Contains($vcRunLine)) {
    $installer = $installer.Replace('Filename: "{app}\{#AppExeName}"; Description:', $vcRunLine + [Environment]::NewLine + 'Filename: "{app}\{#AppExeName}"; Description:')
}
Set-Content -Path $installerPath -Value $installer -Encoding utf8
$build = Get-Content -Raw $buildPath
$build = $build.Replace('4.5.2',$Version).Replace('4.5.1',$Version)
$publishAnchor = 'if ($LASTEXITCODE -ne 0) { throw "dotnet publish thất bại với mã $LASTEXITCODE" }'
if (-not $build.Contains($publishAnchor)) { throw 'Cannot find the publish checkpoint for PDF converter smoke tests.' }
$pdfSmokeStep = $publishAnchor + [Environment]::NewLine +
    "Write-Host '[PDF] Kiểm tra tạo và mở lại DOCX/XLSX...' -ForegroundColor Cyan" + [Environment]::NewLine +
    "& dotnet run --project (Join-Path $root 'tests\PdfConverter.SmokeTests\PdfConverter.SmokeTests.csproj') -c Release" + [Environment]::NewLine +
    'if ($LASTEXITCODE -ne 0) { throw "PDF converter DOCX/XLSX smoke test failed: $LASTEXITCODE" }'
$build = $build.Replace($publishAnchor,$pdfSmokeStep)
Set-Content -Path $buildPath -Value $build -Encoding utf8

# Update the product guide with the offline PDF conversion scope and limitations.
$readmePath = '.\README.md'
if (Test-Path $readmePath) {
    $readme = Get-Content -Raw $readmePath
    $readme = $readme.Replace('# KHÁNG SINH VIRUS 4.6.1 — Premium Dark Windows Security',
        '# KHÁNG SINH VIRUS 4.6.3 — Premium Dark Windows Security')
    $pdfSection = @'
## Điểm mới trong 4.6.3 — Chuyển đổi PDF ngoại tuyến

- **PDF sang Word / Excel:** dùng PdfPig để đọc lớp văn bản và tọa độ; tạo DOCX/XLSX thật bằng Open XML SDK, không chèn toàn bộ PDF thành ảnh.
- **OCR cục bộ:** Tesseract 5 với dữ liệu tiếng Việt và tiếng Anh được đóng gói; không cần tải tài liệu lên mạng.
- **Quét trước khi xử lý:** Microsoft Defender quét PDF ở chế độ -DisableRemediation; nếu quét không xác nhận thành công, ứng dụng không mở PDF để chuyển đổi.
- **Giới hạn đầu vào:** tối đa 100 MB và 250 trang mỗi tài liệu; PDF gốc luôn được giữ nguyên.
- **Giới hạn định dạng:** văn bản, dòng và khoảng cách được tái tạo; bảng Excel được suy ra theo khoảng cách tọa độ. Ảnh, biểu mẫu, chữ ký và bố cục phức tạp có thể không khớp hoàn toàn; OCR cần rà soát thủ công.

'@
    if (-not $readme.Contains('## Điểm mới trong 4.6.3')) {
        $readme = $readme.Replace('## Điểm mới trong 4.6.1', $pdfSection + '## Điểm mới trong 4.6.1')
    }
    Set-Content -Path $readmePath -Value $readme -Encoding utf8
}

# Lower idle shield refresh rate; retain smooth 30fps motion during scans.
$shieldPath = '.\Wpf\KsvShieldVisual.cs'
$shield = Get-Content -Raw $shieldPath
$shield = $shield.Replace('Interval = TimeSpan.FromMilliseconds(32)','Interval = TimeSpan.FromMilliseconds(80)')
$shield = $shield.Replace('        IsActive = active;' + [Environment]::NewLine + '        UpdateTimer();',
    '        IsActive = active;' + [Environment]::NewLine +
    '        _timer.Interval = TimeSpan.FromMilliseconds(active ? 33 : 80);' + [Environment]::NewLine +
    '        UpdateTimer();')
Set-Content -Path $shieldPath -Value $shield -Encoding utf8

Write-Host 'KHÁNG SINH VIRUS 4.6.3 Premium Dark + offline PDF conversion transformation applied.'
