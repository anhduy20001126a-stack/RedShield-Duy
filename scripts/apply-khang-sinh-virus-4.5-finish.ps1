$ErrorActionPreference = 'Stop'
$Version = '4.5.0'

function New-KsvDIcon([string]$Path) {
    Add-Type -AssemblyName System.Drawing
    $sizes = @(16,32,48,256)
    $payloads = [System.Collections.Generic.List[byte[]]]::new()
    $family = $null
    try {
        try { $family = [System.Drawing.FontFamily]::new('Arial Black') } catch { $family = [System.Drawing.FontFamily]::new('Arial') }
        foreach ($size in $sizes) {
            $bitmap = [System.Drawing.Bitmap]::new($size,$size,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
            $g = [System.Drawing.Graphics]::FromImage($bitmap)
            $glyph = [System.Drawing.Drawing2D.GraphicsPath]::new()
            $png = [System.IO.MemoryStream]::new()
            $format = [System.Drawing.StringFormat]::new()
            $glow = $null; $outline = $null; $inner = $null; $face = $null; $side = $null; $orbit = $null
            try {
                $g.Clear([System.Drawing.Color]::Transparent)
                $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
                $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
                $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
                $g.ScaleTransform([single]($size / 256.0),[single]($size / 256.0))
                $orbit = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(150,151,94,236),4)
                $orbit.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
                $orbit.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
                $g.DrawArc($orbit,35,47,184,158,205,222)
                $g.DrawArc($orbit,55,61,164,133,24,112)
                $particleBrush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(210,206,177,255))
                foreach ($point in @(@(49,69),@(205,54),@(221,146),@(59,202),@(190,212))) {
                    $g.FillEllipse($particleBrush,[single]$point[0],[single]$point[1],5,5)
                }
                $particleBrush.Dispose()
                $format.Alignment = [System.Drawing.StringAlignment]::Center
                $format.LineAlignment = [System.Drawing.StringAlignment]::Center
                $glyph.AddString('D',$family,[int][System.Drawing.FontStyle]::Bold,[single]184,
                    [System.Drawing.RectangleF]::new(31,24,194,208),$format)
                $side = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(255,35,17,58))
                for ($depth = 8; $depth -ge 1; $depth--) {
                    $state = $g.Save()
                    $g.TranslateTransform([single]($depth * 1.6),[single]($depth * 1.7))
                    $g.FillPath($side,$glyph)
                    $g.Restore($state)
                }
                $glow = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(72,164,105,255),25)
                $outline = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(255,133,78,219),13)
                $inner = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(255,224,203,255),3)
                $face = [System.Drawing.Drawing2D.LinearGradientBrush]::new(
                    [System.Drawing.RectangleF]::new(31,24,194,208),
                    [System.Drawing.Color]::FromArgb(255,31,23,42),
                    [System.Drawing.Color]::FromArgb(255,3,2,8),
                    [System.Drawing.Drawing2D.LinearGradientMode]::Vertical)
                foreach ($pen in @($glow,$outline,$inner)) { $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round }
                $g.DrawPath($glow,$glyph)
                $g.DrawPath($outline,$glyph)
                $g.FillPath($face,$glyph)
                $g.DrawPath($inner,$glyph)
                $highlight = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(220,211,178,255),2.5)
                $g.DrawLine($highlight,73,64,73,188)
                $highlight.Dispose()
                $bitmap.Save($png,[System.Drawing.Imaging.ImageFormat]::Png)
                $payloads.Add($png.ToArray())
            } finally {
                foreach ($item in @($face,$inner,$outline,$glow,$side,$orbit,$format,$glyph,$g,$bitmap,$png)) {
                    if ($null -ne $item) { $item.Dispose() }
                }
            }
        }
        $ico = [System.IO.MemoryStream]::new()
        $writer = [System.IO.BinaryWriter]::new($ico)
        try {
            $writer.Write([UInt16]0); $writer.Write([UInt16]1); $writer.Write([UInt16]$sizes.Count)
            $offset = [UInt32](6 + 16 * $sizes.Count)
            for ($i=0; $i -lt $sizes.Count; $i++) {
                $dimension = if ($sizes[$i] -eq 256) { [byte]0 } else { [byte]$sizes[$i] }
                $bytes = $payloads[$i]
                $writer.Write($dimension); $writer.Write($dimension); $writer.Write([byte]0); $writer.Write([byte]0)
                $writer.Write([UInt16]1); $writer.Write([UInt16]32); $writer.Write([UInt32]$bytes.Length); $writer.Write($offset)
                $offset += [UInt32]$bytes.Length
            }
            foreach ($bytes in $payloads) { $writer.Write($bytes) }
            $writer.Flush()
            [System.IO.File]::WriteAllBytes($Path,$ico.ToArray())
        } finally { $writer.Dispose(); $ico.Dispose() }
    } finally {
        if ($null -ne $family) { $family.Dispose() }
    }
}

$mainPath = '.\Wpf\MainWindow.xaml'
$codePath = '.\Wpf\MainWindow.xaml.cs'
$appPath = '.\Wpf\App.xaml'
$projectPath = '.\Wpf\RedShield.Desktop.csproj'
$installerPath = '.\Installer\RedShield.iss'
$cliPath = '.\OfficeEngine\cmd\redshield-office\main.go'
$buildPath = '.\build.ps1'
foreach ($path in @($mainPath,$codePath,$appPath,$projectPath,$installerPath,$cliPath,$buildPath)) {
    if (-not (Test-Path $path)) { throw "Missing source file for 4.5.0 transformation: $path" }
}

foreach ($name in @('DuyMessageBox.cs','KsvShieldVisual.cs','KsvFullMachineScanService.cs','MainWindowFullMachineScan.cs')) {
    $source = Join-Path $PWD ("src-overrides\Wpf\" + $name)
    if (-not (Test-Path $source)) { throw "Missing 4.5.0 WPF overlay: $source" }
    Copy-Item $source '.\Wpf\' -Force
}
New-KsvDIcon (Join-Path $PWD '.\Assets\RedShield_2.0.ico')

# New AssemblyName means Windows process/title bar no longer identifies itself as RedShield.exe.
[xml]$projectXml = Get-Content -Raw $projectPath
$propertyGroups = $projectXml.SelectNodes('/Project/PropertyGroup')
$firstGroup = $propertyGroups | Select-Object -First 1
if ($null -eq $firstGroup) { throw 'No project PropertyGroup found.' }
$assemblyNode = $projectXml.SelectSingleNode('/Project/PropertyGroup/AssemblyName')
if ($null -eq $assemblyNode) { $assemblyNode = $projectXml.CreateElement('AssemblyName'); [void]$firstGroup.AppendChild($assemblyNode) }
$assemblyNode.InnerText = 'KhangSinhVirus'
$versionNode = $projectXml.SelectSingleNode('/Project/PropertyGroup/Version')
if ($null -eq $versionNode) { $versionNode = $projectXml.CreateElement('Version'); [void]$firstGroup.AppendChild($versionNode) }
$versionNode.InnerText = $Version
$authorGroup = $projectXml.SelectSingleNode('/Project/PropertyGroup[@Label="RED SHIELD Author Metadata"]')
if ($null -eq $authorGroup) { throw 'Author metadata group is missing.' }
$metadata = @{
    AssemblyTitle = 'KHÁNG SINH VIRUS'
    Product = 'KHÁNG SINH VIRUS'
    Company = 'Nguyễn Anh Duy'
    Authors = 'Nguyễn Anh Duy'
    Copyright = 'Copyright © Nguyễn Anh Duy'
}
foreach ($key in $metadata.Keys) {
    $node = $authorGroup.SelectSingleNode('./' + $key)
    if ($null -eq $node) { $node = $projectXml.CreateElement($key); [void]$authorGroup.AppendChild($node) }
    $node.InnerText = $metadata[$key]
}
$projectXml.Save((Resolve-Path $projectPath))

# Rename the user-visible WPF title and update application pack URIs to the new assembly.
$mainXml = [System.Xml.XmlDocument]::new()
$mainXml.PreserveWhitespace = $false
$mainXml.Load((Resolve-Path $mainPath))
$mainXml.DocumentElement.SetAttribute('Title',"KHÁNG SINH VIRUS $Version")
$mainText = $mainXml.OuterXml.Replace('RedShield;component/','KhangSinhVirus;component/')
$mainText = $mainText.Replace('RED SHIELD','KHÁNG SINH VIRUS').Replace('Red Shield','KHÁNG SINH VIRUS').Replace('4.4.3',$Version)
[xml]$null = $mainText
Set-Content -Path $mainPath -Value $mainText -Encoding utf8
foreach ($xamlFile in Get-ChildItem '.\Wpf' -Recurse -Filter '*.xaml' -File) {
    $xamlContent = Get-Content -Raw $xamlFile.FullName
    $xamlContent = $xamlContent.Replace('RedShield;component/','KhangSinhVirus;component/')
    Set-Content -Path $xamlFile.FullName -Value $xamlContent -Encoding utf8
}

$mainCode = Get-Content -Raw $codePath
$mainCode = $mainCode.Replace('RED SHIELD','KHÁNG SINH VIRUS').Replace('Red Shield','KHÁNG SINH VIRUS').Replace('4.4.3',$Version)
$mainCode = $mainCode.Replace('"RedShield.exe"','"KhangSinhVirus.exe"').Replace("'RedShield.exe'","'KhangSinhVirus.exe'")
if (-not $mainCode.Contains('InitializeKsvFullScanExperience();')) {
    $initAnchor = '        InitializeComponent();'
    if (-not $mainCode.Contains($initAnchor)) { throw 'Could not locate MainWindow.InitializeComponent.' }
    $mainCode = $mainCode.Replace($initAnchor,$initAnchor + [Environment]::NewLine + '        InitializeKsvFullScanExperience();')
}
Set-Content -Path $codePath -Value $mainCode -Encoding utf8

$globalUsings = '.\Wpf\GlobalUsings.cs'
if (-not (Test-Path $globalUsings)) { throw 'GlobalUsings.cs is missing.' }
$globalText = Get-Content -Raw $globalUsings
$dialogAlias = 'global using MessageBox = RedShield.Desktop.DuyMessageBox;'
if (-not $globalText.Contains($dialogAlias)) {
    $globalText = $globalText.TrimEnd() + [Environment]::NewLine + $dialogAlias + [Environment]::NewLine
}
Set-Content -Path $globalUsings -Value $globalText -Encoding utf8

# Ensure WPF text defaults to the same Segoe UI family as the new custom dialogs.
$appXml = [System.Xml.XmlDocument]::new()
$appXml.PreserveWhitespace = $false
$appXml.Load((Resolve-Path $appPath))
$appResources = $appXml.SelectSingleNode("//*[local-name()='Application.Resources']")
if ($null -eq $appResources) { throw 'Application.Resources is missing.' }
foreach ($typeName in @('TextBlock','Window')) {
    $existing = $appResources.SelectSingleNode("./*[local-name()='Style' and @TargetType='{x:Type $typeName}']")
    if ($null -eq $existing) {
        $style = $appXml.CreateElement('Style',$appXml.DocumentElement.NamespaceURI)
        $style.SetAttribute('TargetType','{x:Type ' + $typeName + '}')
        $setter = $appXml.CreateElement('Setter',$appXml.DocumentElement.NamespaceURI)
        $setter.SetAttribute('Property','FontFamily')
        $setter.SetAttribute('Value','Segoe UI')
        [void]$style.AppendChild($setter)
        [void]$appResources.AppendChild($style)
    }
}
$appXml.Save((Resolve-Path $appPath))

# Add safe Office inspection and cleanup commands to the existing CLI process.
$mainGo = Get-Content -Raw $cliPath
$importMatch = [regex]::Match($mainGo,'(?s)import\s*\((?<body>.*?)\)')
if (-not $importMatch.Success) { throw 'Office CLI import block not found.' }
$importBody = $importMatch.Groups['body'].Value
foreach ($package in @('"encoding/json"','"fmt"','"os"','"path/filepath"')) {
    if (-not $importBody.Contains($package)) { $importBody += [Environment]::NewLine + [char]9 + $package }
}
$mainGo = $mainGo.Substring(0,$importMatch.Groups['body'].Index) + $importBody + $mainGo.Substring($importMatch.Groups['body'].Index + $importMatch.Groups['body'].Length)

$goExtension = @'
type ksvOfficeScanFinding struct {
    Path string
    HasVBA bool
    HasXLMMacro bool
    HasActiveX bool
    HasCustomUI bool
    HasSignature bool
    HasOLE bool
    Error string
}
type ksvOfficeScanEnvelope struct {
    Scanned int
    Findings []ksvOfficeScanFinding
}
type ksvOfficeCleanEnvelope struct {
    Items []engine.OfficeScanItem
    Summary engine.OfficeBatchCleanSummaryWithDeletion
}

func ksvTryHandleFullMachineCommand() bool {
    if len(os.Args) < 3 { return false }
    command := os.Args[1]
    if command != "ksv-office-scan" && command != "ksv-office-clean" { return false }
    raw, err := os.ReadFile(os.Args[2])
    if err != nil { fmt.Fprintln(os.Stderr, err); os.Exit(2) }
    var paths []string
    if err := json.Unmarshal(raw, &paths); err != nil { fmt.Fprintln(os.Stderr, err); os.Exit(2) }

    if command == "ksv-office-scan" {
        envelope := ksvOfficeScanEnvelope{Scanned: len(paths), Findings: make([]ksvOfficeScanFinding, 0)}
        for _, path := range paths {
            inspection, inspectErr := engine.InspectOfficeFile(path)
            if inspectErr != nil { continue }
            finding := ksvOfficeScanFinding{
                Path: path, HasVBA: inspection.HasVBA, HasXLMMacro: inspection.HasXLMMacro,
                HasActiveX: inspection.HasActiveX, HasCustomUI: inspection.HasCustomUI,
                HasSignature: inspection.HasSignature, HasOLE: inspection.HasOLE,
            }
            if finding.HasVBA || finding.HasXLMMacro || finding.HasActiveX ||
                finding.HasCustomUI || finding.HasSignature || finding.HasOLE {
                envelope.Findings = append(envelope.Findings, finding)
            }
        }
        if err := json.NewEncoder(os.Stdout).Encode(envelope); err != nil { fmt.Fprintln(os.Stderr, err); os.Exit(2) }
        return true
    }

    items := make([]engine.OfficeScanItem, 0, len(paths))
    failedItems := make([]engine.OfficeScanItem, 0)
    for _, path := range paths {
        inspection, inspectErr := engine.InspectOfficeFile(path)
        if inspectErr != nil {
            failedItems = append(failedItems, engine.OfficeScanItem{
                Path: path, Extension: filepath.Ext(path), Outcome: "failed", Err: inspectErr.Error(),
            })
            continue
        }
        hasActivePart := inspection.HasVBA || inspection.HasXLMMacro || inspection.HasActiveX ||
            inspection.HasCustomUI || inspection.HasSignature || inspection.HasOLE
        if !hasActivePart { continue }
        items = append(items, engine.OfficeScanItem{
            Path: path, Extension: filepath.Ext(path), Inspection: inspection, NeedsClean: true,
        })
    }
    updated, summary := engine.BatchCleanOfficeItemsAndDeleteOriginals(items, func(message string) {
        fmt.Fprintln(os.Stderr, message)
    })
    updated = append(failedItems, updated...)
    summary.Failed += len(failedItems)
    summary.OriginalsRetained += len(failedItems)
    envelope := ksvOfficeCleanEnvelope{Items: updated, Summary: summary}
    if err := json.NewEncoder(os.Stdout).Encode(envelope); err != nil { fmt.Fprintln(os.Stderr, err); os.Exit(2) }
    return true
}
'@
if (-not $mainGo.Contains('func ksvTryHandleFullMachineCommand() bool')) {
    $mainMarker = 'func main() {'
    if (-not $mainGo.Contains($mainMarker)) { throw 'Could not locate Office CLI main() entry point.' }
    $mainGo = $mainGo.Replace($mainMarker,$mainMarker + [Environment]::NewLine + [char]9 + 'if ksvTryHandleFullMachineCommand() { return }')
    $mainGo += [Environment]::NewLine + $goExtension + [Environment]::NewLine
}
Set-Content -Path $cliPath -Value $mainGo -Encoding utf8

# Keep the previous AppId so this installer upgrades the existing product registration.
$installerText = Get-Content -Raw $installerPath
$installerText = [regex]::Replace($installerText,'(?im)^AppName=.*$','AppName=KHÁNG SINH VIRUS')
$installerText = [regex]::Replace($installerText,'(?im)^DefaultGroupName=.*$','DefaultGroupName=KHÁNG SINH VIRUS')
$installerText = [regex]::Replace($installerText,'(?im)^UninstallDisplayName=.*$','UninstallDisplayName=KHÁNG SINH VIRUS')
$installerText = [regex]::Replace($installerText,'(?im)^AppVersion=.*$',"AppVersion=$Version")
if ($installerText -notmatch '(?im)^AppName=') {
    $installerText = $installerText.Replace('[Setup]','[Setup]' + [Environment]::NewLine + 'AppName=KHÁNG SINH VIRUS')
}
if ($installerText -notmatch '(?im)^DefaultGroupName=') {
    $installerText = $installerText.Replace('[Setup]','[Setup]' + [Environment]::NewLine + 'DefaultGroupName=KHÁNG SINH VIRUS')
}
if ($installerText -notmatch '(?im)^UninstallDisplayName=') {
    $installerText = $installerText.Replace('[Setup]','[Setup]' + [Environment]::NewLine + 'UninstallDisplayName=KHÁNG SINH VIRUS')
}
if ($installerText -notmatch '(?im)^AppVersion=') {
    $installerText = $installerText.Replace('[Setup]','[Setup]' + [Environment]::NewLine + "AppVersion=$Version")
}
$installerText = $installerText.Replace('RedShield.exe','KhangSinhVirus.exe')
# The source installer carries its previous version in OutputBaseFilename.
$installerText = $installerText.Replace('4.4.3',$Version)
if (-not $installerText.Contains('OutputBaseFilename=KhangSinhVirus_4.5.0_Setup_x64')) {
    throw 'Inno Setup OutputBaseFilename must match KhangSinhVirus_4.5.0_Setup_x64.'
}
$installerText = $installerText.Replace('RED SHIELD','KHÁNG SINH VIRUS').Replace('Red Shield','KHÁNG SINH VIRUS')
if (-not $installerText.Contains('[InstallDelete]')) {
    $cleanupSection = @'
[InstallDelete]
Type: files; Name: "{app}\RedShield.exe"
Type: filesandordirs; Name: "{autoprograms}\RED SHIELD"
Type: files; Name: "{autodesktop}\RED SHIELD.lnk"
Type: files; Name: "{autodesktop}\Red Shield.lnk"

'@
    $installerText = $installerText.Replace('[Files]', $cleanupSection + '[Files]')
}
foreach ($required in @('AppName=KHÁNG SINH VIRUS','DefaultGroupName=KHÁNG SINH VIRUS','UninstallDisplayName=KHÁNG SINH VIRUS',"AppVersion=$Version",'[InstallDelete]')) {
    if (-not $installerText.Contains($required)) { throw "Installer metadata missing: $required" }
}
Set-Content -Path $installerPath -Value $installerText -Encoding utf8

$buildText = Get-Content -Raw $buildPath
$buildText = $buildText.Replace('RedShield.exe','KhangSinhVirus.exe').Replace('4.4.3',$Version)
Set-Content -Path $buildPath -Value $buildText -Encoding utf8

Write-Host "KHÁNG SINH VIRUS ${Version}: D-only 3D transparent icon, renamed Windows executable, themed WPF dialogs, animated shield and full-machine Defender/Office scan applied."
) {
    $installerText = [regex]::Replace($installerText,'(?im)^OutputBaseFilename=.*
$installerText = $installerText.Replace('RED SHIELD','KHÁNG SINH VIRUS').Replace('Red Shield','KHÁNG SINH VIRUS')
if (-not $installerText.Contains('[InstallDelete]')) {
    $cleanupSection = @'
[InstallDelete]
Type: files; Name: "{app}\RedShield.exe"
Type: filesandordirs; Name: "{autoprograms}\RED SHIELD"
Type: files; Name: "{autodesktop}\RED SHIELD.lnk"
Type: files; Name: "{autodesktop}\Red Shield.lnk"

'@
    $installerText = $installerText.Replace('[Files]', $cleanupSection + '[Files]')
}
foreach ($required in @('AppName=KHÁNG SINH VIRUS','DefaultGroupName=KHÁNG SINH VIRUS','UninstallDisplayName=KHÁNG SINH VIRUS',"AppVersion=$Version",'[InstallDelete]')) {
    if (-not $installerText.Contains($required)) { throw "Installer metadata missing: $required" }
}
Set-Content -Path $installerPath -Value $installerText -Encoding utf8

$buildText = Get-Content -Raw $buildPath
$buildText = $buildText.Replace('RedShield.exe','KhangSinhVirus.exe').Replace('4.4.3',$Version)
Set-Content -Path $buildPath -Value $buildText -Encoding utf8

Write-Host "KHÁNG SINH VIRUS ${Version}: D-only 3D transparent icon, renamed Windows executable, themed WPF dialogs, animated shield and full-machine Defender/Office scan applied."
,("OutputBaseFilename=KhangSinhVirus_" + $Version + "_Setup_x64"))
}
if ($installerText -notmatch '(?im)^OutputBaseFilename=KhangSinhVirus_4\.5\.0_Setup_x64
$installerText = $installerText.Replace('RED SHIELD','KHÁNG SINH VIRUS').Replace('Red Shield','KHÁNG SINH VIRUS')
if (-not $installerText.Contains('[InstallDelete]')) {
    $cleanupSection = @'
[InstallDelete]
Type: files; Name: "{app}\RedShield.exe"
Type: filesandordirs; Name: "{autoprograms}\RED SHIELD"
Type: files; Name: "{autodesktop}\RED SHIELD.lnk"
Type: files; Name: "{autodesktop}\Red Shield.lnk"

'@
    $installerText = $installerText.Replace('[Files]', $cleanupSection + '[Files]')
}
foreach ($required in @('AppName=KHÁNG SINH VIRUS','DefaultGroupName=KHÁNG SINH VIRUS','UninstallDisplayName=KHÁNG SINH VIRUS',"AppVersion=$Version",'[InstallDelete]')) {
    if (-not $installerText.Contains($required)) { throw "Installer metadata missing: $required" }
}
Set-Content -Path $installerPath -Value $installerText -Encoding utf8

$buildText = Get-Content -Raw $buildPath
$buildText = $buildText.Replace('RedShield.exe','KhangSinhVirus.exe').Replace('4.4.3',$Version)
Set-Content -Path $buildPath -Value $buildText -Encoding utf8

Write-Host "KHÁNG SINH VIRUS ${Version}: D-only 3D transparent icon, renamed Windows executable, themed WPF dialogs, animated shield and full-machine Defender/Office scan applied."
) {
    throw 'Inno Setup OutputBaseFilename must match KhangSinhVirus_4.5.0_Setup_x64.'
}

$installerText = $installerText.Replace('RED SHIELD','KHÁNG SINH VIRUS').Replace('Red Shield','KHÁNG SINH VIRUS')
if (-not $installerText.Contains('[InstallDelete]')) {
    $cleanupSection = @'
[InstallDelete]
Type: files; Name: "{app}\RedShield.exe"
Type: filesandordirs; Name: "{autoprograms}\RED SHIELD"
Type: files; Name: "{autodesktop}\RED SHIELD.lnk"
Type: files; Name: "{autodesktop}\Red Shield.lnk"

'@
    $installerText = $installerText.Replace('[Files]', $cleanupSection + '[Files]')
}
foreach ($required in @('AppName=KHÁNG SINH VIRUS','DefaultGroupName=KHÁNG SINH VIRUS','UninstallDisplayName=KHÁNG SINH VIRUS',"AppVersion=$Version",'[InstallDelete]')) {
    if (-not $installerText.Contains($required)) { throw "Installer metadata missing: $required" }
}
Set-Content -Path $installerPath -Value $installerText -Encoding utf8

$buildText = Get-Content -Raw $buildPath
$buildText = $buildText.Replace('RedShield.exe','KhangSinhVirus.exe').Replace('4.4.3',$Version)
Set-Content -Path $buildPath -Value $buildText -Encoding utf8

Write-Host "KHÁNG SINH VIRUS ${Version}: D-only 3D transparent icon, renamed Windows executable, themed WPF dialogs, animated shield and full-machine Defender/Office scan applied."
