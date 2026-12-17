$ErrorActionPreference = 'Stop'
$mainPath = '.\Wpf\MainWindow.xaml'
$appPath = '.\Wpf\App.xaml'
$codePath = '.\Wpf\MainWindow.xaml.cs'
$inlinePath = '.\Wpf\MainWindowInlineAi.cs'
$servicePath = '.\Wpf\Services\OfficeEngineService.cs'
$batchPath = '.\OfficeEngine\engine\office_batch.go'
$corePath = '.\OfficeEngine\engine\office_core.go'
$projectPath = '.\Wpf\RedShield.Desktop.csproj'
$mainXml = [System.Xml.XmlDocument]::new()
$mainXml.Load((Resolve-Path $mainPath))
[xml]$appXml = Get-Content -Raw $appPath
$mainRaw = Get-Content -Raw $mainPath
$appRaw = Get-Content -Raw $appPath
$mainCode = Get-Content -Raw $codePath
$inlineCode = Get-Content -Raw $inlinePath
$service = Get-Content -Raw $servicePath
$batch = Get-Content -Raw $batchPath
$core = Get-Content -Raw $corePath
$project = Get-Content -Raw $projectPath

if ($mainXml.DocumentElement.LocalName -ne 'Window') { throw 'MainWindow.xaml root is not a WPF Window.' }
if ($mainXml.DocumentElement.GetAttribute('Title') -notmatch '4\.4\.0') { throw 'Window title does not identify 4.4.0.' }
if ($mainXml.DocumentElement.GetAttribute('WindowStyle') -ne 'None') { throw 'Compact chrome must use WindowStyle=None.' }
if ($mainXml.DocumentElement.GetAttribute('ResizeMode') -notmatch 'NoResize') { throw 'Maximize/resize must remain disabled.' }

foreach ($id in @('NavOffice','OfficeAnalyzeAction','OfficeCleanAction')) {
    $expectedId = 'AutomationProperties.AutomationId="' + $id + '"'
    if (-not $mainRaw.Contains($expectedId)) { throw "Missing UI automation id: $id" }
}
if (-not $mainRaw.Contains('Sửa chữa tệp Office')) { throw 'Office repair page title is missing.' }
if (-not $mainRaw.Contains('Làm sạch macro &amp; thay tệp gốc') -and -not $mainRaw.Contains('Làm sạch macro & thay tệp gốc')) {
    throw 'The clean-and-replace action label is missing.'
}

foreach ($forbidden in @('OpenAiDefenseInline','OpenPcCenterInline','NavAiDefense','NavPcCenter','OpenAiDefense_Click','OpenPcCenter_Click')) {
    if ($mainRaw.Contains($forbidden) -or $mainCode.Contains($forbidden) -or $inlineCode.Contains($forbidden)) {
        throw "AI/PC navigation reference remains: $forbidden"
    }
}
foreach ($forbidden in @('AiDefenseView','PcCenterView','StartUsageTracking','AppUsageService','EnsureLicensed','LicenseService','_licenseGateReady','_licenseSnapshot')) {
    if ($mainCode.Contains($forbidden) -or $inlineCode.Contains($forbidden)) {
        throw "Removed activation/AI/usage code remains: $forbidden"
    }
}
foreach ($removedFile in @(
    '.\Wpf\AiDefenseWindow.cs', '.\Wpf\PcCenterWindow.cs',
    '.\Wpf\Services\AiAssistantService.cs', '.\Wpf\Services\AiDefenseService.cs',
    '.\Wpf\Services\PcDiagnosticsService.cs', '.\Wpf\Services\AppUsageService.cs'
)) {
    if (Test-Path $removedFile) { throw "Legacy feature source is still included: $removedFile" }
}
if (-not $mainCode.Contains('InitializeFreeEdition();') -or
    -not $mainCode.Contains('CheckUpdatesOnStartupAsync()') -or
    -not $mainCode.Contains('CheckForUpdatesAsync')) {
    throw 'Free edition or official release updater initialization is missing.'
}
if ($project -notmatch '<Version>4\.4\.0</Version>') { throw 'WPF project version is not 4.4.0.' }

if (-not $appRaw.Contains('#A855F7') -or -not $mainRaw.Contains('#090510') -or -not $mainRaw.Contains('#171021')) {
    throw 'Dark black-purple UI palette is incomplete.'
}
if (-not (Test-Path '.\Assets\RedShield_2.0.ico') -or (Get-Item '.\Assets\RedShield_2.0.ico').Length -lt 1000) {
    throw 'DUY application icon was not generated.'
}

foreach ($required in @(
    'hashRegularOfficeFile', 'verifiedMacroFreeOutput',
    'OriginalsDeleted', 'OriginalsKept',
    'cleaned-original-deleted', 'cleaned-original-kept',
    'os.Remove(item.Path)'
)) {
    if (-not $batch.Contains($required)) { throw "Safe Office cleanup is missing: $required" }
}
if (-not $core.Contains('after.HasOLE')) { throw 'Office output verification does not reject embedded OLE.' }
if (-not $service.Contains('OriginalsDeleted') -or -not $service.Contains('OriginalsKept')) {
    throw 'WPF summary DTO does not expose original-file deletion/retention counts.'
}
if ($batch.IndexOf('verifiedMacroFreeOutput(output)') -gt $batch.IndexOf('os.Remove(item.Path)')) {
    throw 'Original source deletion occurs before the clean output verification.'
}
if ($batch.IndexOf('originalHash != currentHash') -gt $batch.IndexOf('os.Remove(item.Path)')) {
    throw 'Original source deletion occurs before the source SHA-256 recheck.'
}

Write-Host 'KHÁNG SINH VIRUS 4.4.0 source validation passed: no AI/activation, DUY purple brand, Office cleanup verifies output and source before deletion.'
