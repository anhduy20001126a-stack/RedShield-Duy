$ErrorActionPreference = 'Stop'
$Version = '4.5.2'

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
    if (-not (Test-Path $path)) { throw "Missing source file for 4.5.2 transformation: $path" }
}

foreach ($name in @('DuyMessageBox.cs','KsvShieldVisual.cs','KsvFullMachineScanService.cs','MainWindowFullMachineScan.cs')) {
    $source = Join-Path $PWD ("src-overrides\Wpf\" + $name)
    if (-not (Test-Path $source)) { throw "Missing 4.5.2 WPF overlay: $source" }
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

# Replace both old DUY wordmark images with a single refined D glyph using the same Segoe UI family and weight as the product name.
$wordmarkImages = @($mainXml.SelectNodes("//*[local-name()='Image' and contains(@Source,'DUY-Wordmark.png')]"))
if ($wordmarkImages.Count -ne 2) { throw "Expected two old wordmark image placements, found $($wordmarkImages.Count)." }
foreach ($image in $wordmarkImages) {
    $hostBorder = $image.ParentNode
    $isTitleBar = $hostBorder.GetAttribute('Width') -eq '40'
    $glyph = $mainXml.CreateElement('TextBlock',$mainXml.DocumentElement.NamespaceURI)
    $glyph.SetAttribute('Text','D')
    $glyph.SetAttribute('FontFamily','Segoe UI')
    $glyph.SetAttribute('FontWeight','ExtraBold')
    $glyph.SetAttribute('FontSize', $(if ($isTitleBar) { '17' } else { '25' }))
    $glyph.SetAttribute('Foreground','#C49AFF')
    $glyph.SetAttribute('HorizontalAlignment','Center')
    $glyph.SetAttribute('VerticalAlignment','Center')
    $glyph.SetAttribute('TextAlignment','Center')
    $glyph.SetAttribute('Margin','0,-1,0,0')
    $glyph.SetAttribute('AutomationProperties.AutomationId', $(if ($isTitleBar) { 'HeaderBrandLetterD' } else { 'SidebarBrandLetterD' }))
    [void]$hostBorder.ReplaceChild($glyph,$image)
}

# Keep the author credit in the sidebar once; remove the duplicate footer credit.
$footerAuthorNode = $mainXml.SelectSingleNode("//*[local-name()='TextBlock' and @Text='TÁC GIẢ: NGUYỄN ANH DUY']")
if ($null -ne $footerAuthorNode) {
    [void]$footerAuthorNode.ParentNode.RemoveChild($footerAuthorNode)
}
$authorCreditNodes = @($mainXml.SelectNodes("//*[local-name()='TextBlock' and @Text='Tác giả: Nguyễn Anh Duy']"))
if ($authorCreditNodes.Count -ne 1) { throw "The interface must retain exactly one sidebar author credit; found $($authorCreditNodes.Count)." }


# Make the full-machine scan a real scan mode instead of a floating button injected over the page.
$xamlNamespace = 'http://schemas.microsoft.com/winfx/2006/xaml'
$scanPageNode = $mainXml.SelectSingleNode("//*[local-name()='Grid' and @*[local-name()='Name']='ScanPage']")
$scanScrollNode = $scanPageNode.SelectSingleNode("./*[local-name()='ScrollViewer']")
if ($null -eq $scanScrollNode) { throw 'Scan page content ScrollViewer is missing.' }
$scanScrollNode.SetAttribute('Name',$xamlNamespace,'ScanContentScrollViewer')
$scanScrollNode.SetAttribute('AutomationProperties.AutomationId','ScanContentScrollViewer')
$scanScrollNode.SetAttribute('VerticalScrollBarVisibility','Auto')
$scanScrollNode.SetAttribute('HorizontalScrollBarVisibility','Disabled')
$scanScrollNode.SetAttribute('CanContentScroll','False')

$fullModeNode = $mainXml.SelectSingleNode("//*[local-name()='RadioButton' and @*[local-name()='Name']='ScanFullOption']")
if ($null -eq $fullModeNode) { throw 'Full-machine scan mode RadioButton is missing.' }
$fullModeNode.SetAttribute('AutomationProperties.AutomationId','FullMachineScanButton')
$fullModeNode.SetAttribute('AutomationProperties.Name','Quét toàn bộ máy và tài liệu Office')

$stopButtonNode = $mainXml.SelectSingleNode("//*[local-name()='Button' and @*[local-name()='Name']='CancelScanButton']")
if ($null -eq $stopButtonNode) { throw 'The existing scan Stop button is missing.' }
$stopButtonNode.SetAttribute('AutomationProperties.AutomationId','CancelScanButton')
$stopButtonNode.SetAttribute('AutomationProperties.Name','Dừng quét toàn bộ máy')
while ($stopButtonNode.HasChildNodes) { [void]$stopButtonNode.RemoveChild($stopButtonNode.FirstChild) }
$stopStack = $mainXml.CreateElement('StackPanel',$mainXml.DocumentElement.NamespaceURI)
$stopStack.SetAttribute('HorizontalAlignment','Center')
$stopLabel = $mainXml.CreateElement('TextBlock',$mainXml.DocumentElement.NamespaceURI)
$stopLabel.SetAttribute('Text','DỪNG')
$stopLabel.SetAttribute('FontSize','18')
$stopLabel.SetAttribute('FontWeight','ExtraBold')
$stopLabel.SetAttribute('Foreground','#FFFFFF')
$stopLabel.SetAttribute('HorizontalAlignment','Center')
$stopHint = $mainXml.CreateElement('TextBlock',$mainXml.DocumentElement.NamespaceURI)
$stopHint.SetAttribute('Text','QUÉT')
$stopHint.SetAttribute('FontSize','8')
$stopHint.SetAttribute('FontWeight','Bold')
$stopHint.SetAttribute('Foreground','#F0E6FF')
$stopHint.SetAttribute('HorizontalAlignment','Center')
[void]$stopStack.AppendChild($stopLabel)
[void]$stopStack.AppendChild($stopHint)
[void]$stopButtonNode.AppendChild($stopStack)

$fullModeLabels = $fullModeNode.SelectNodes("./*[local-name()='StackPanel']/*[local-name()='TextBlock']")
if ($fullModeLabels.Count -ge 2) {
    $fullModeLabels[0].SetAttribute('Text','Toàn bộ máy + Office')
    $fullModeLabels[0].SetAttribute('TextWrapping','Wrap')
    $fullModeLabels[0].SetAttribute('FontSize','10')
    $fullModeLabels[1].SetAttribute('Text','Defender Full Scan và rà soát macro Office.')
    $fullModeLabels[1].SetAttribute('TextWrapping','Wrap')
}
$modeHintNode = $mainXml.SelectSingleNode("//*[local-name()='TextBlock' and @*[local-name()='Name']='ScanModeHint']")
if ($null -ne $modeHintNode) {
    $modeHintNode.SetAttribute('Text','Quét toàn bộ máy kết hợp Microsoft Defender Full Scan và rà soát cấu trúc tài liệu Office trên các ổ đĩa được hỗ trợ.')
}
$mainText = $mainXml.OuterXml.Replace('RedShield;component/','KhangSinhVirus;component/')
$mainText = $mainText.Replace('RED SHIELD','KHÁNG SINH VIRUS').Replace('Red Shield','KHÁNG SINH VIRUS').Replace('4.4.3',$Version).Replace('4.5.1',$Version)
[xml]$null = $mainText
Set-Content -Path $mainPath -Value $mainText -Encoding utf8
foreach ($xamlFile in Get-ChildItem '.\Wpf' -Recurse -Filter '*.xaml' -File) {
    $xamlContent = Get-Content -Raw $xamlFile.FullName
    $xamlContent = $xamlContent.Replace('RedShield;component/','KhangSinhVirus;component/')
    Set-Content -Path $xamlFile.FullName -Value $xamlContent -Encoding utf8
}

$mainCode = Get-Content -Raw $codePath
$mainCode = $mainCode.Replace('RED SHIELD','KHÁNG SINH VIRUS').Replace('Red Shield','KHÁNG SINH VIRUS').Replace('4.4.3',$Version)
$mainCode = $mainCode.Replace('4.5.1',$Version).Replace(' Tác giả: Nguyễn Anh Duy','')
$mainCode = $mainCode.Replace('"RedShield.exe"','"KhangSinhVirus.exe"').Replace("'RedShield.exe'","'KhangSinhVirus.exe'")
$mainCode = $mainCode.Replace(
    'Quét toàn bộ hệ thống bằng Microsoft Defender. Quá trình có thể mất nhiều thời gian tùy dung lượng dữ liệu.',
    'Quét toàn bộ máy bằng Microsoft Defender Full Scan, đồng thời rà soát cấu trúc tài liệu Office. Thời gian phụ thuộc dung lượng dữ liệu.'
)
$fullModePattern = '(?s)(if\s*\(ScanFullOption\.IsChecked\s*==\s*true\)\s*\{\s*)FullScan_Click\(sender,\s*e\);'
if ($mainCode -match $fullModePattern) {
    $mainCode = [regex]::Replace($mainCode,$fullModePattern,'$1FullMachineScan_Click(sender, e);',1)
} elseif (-not $mainCode.Contains('FullMachineScan_Click(sender, e);')) {
    throw 'The selected full-machine scan mode is not routed to the integrated Defender/Office scan.'
}

$scanRevealAnchor = '            RedShieldUiMotion.Reveal(activePage);'
$scanRevealReplacement = $scanRevealAnchor + [Environment]::NewLine + '            if (page == "Scan" && FindName("ScanContentScrollViewer") is ScrollViewer scanScroll)' + [Environment]::NewLine + '                Dispatcher.BeginInvoke(System.Windows.Threading.DispatcherPriority.Loaded, new Action(scanScroll.ScrollToTop));'
if (-not $mainCode.Contains('ScanContentScrollViewer')) {
    if (-not $mainCode.Contains($scanRevealAnchor)) { throw 'Could not locate active-page reveal for scan scroll reset.' }
    $mainCode = $mainCode.Replace($scanRevealAnchor,$scanRevealReplacement)
}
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

# App.xaml already defines the default TextBlock font. Add only the missing Window default style.
# Do not add another implicit TextBlock style: that creates a duplicate WPF resource key and prevents startup.
$appXml = [System.Xml.XmlDocument]::new()
$appXml.PreserveWhitespace = $false
$appXml.Load((Resolve-Path $appPath))
$appResources = $appXml.SelectSingleNode("//*[local-name()='Application.Resources']")
if ($null -eq $appResources) { throw 'Application.Resources is missing.' }

# Use a restrained violet border on cards instead of the previous stark white outline.
$cardStyle = $appResources.SelectSingleNode("./*[local-name()='Style' and @*[local-name()='Key']='Card']")
if ($null -eq $cardStyle) { throw 'Shared Card style is missing.' }
$cardBorder = $cardStyle.SelectSingleNode("./*[local-name()='Setter' and @Property='BorderBrush']")
if ($null -eq $cardBorder) {
    $cardBorder = $appXml.CreateElement('Setter',$appXml.DocumentElement.NamespaceURI)
    $cardBorder.SetAttribute('Property','BorderBrush')
    [void]$cardStyle.AppendChild($cardBorder)
}
$cardBorder.SetAttribute('Value','#4A365F')
$cardEffect = $cardStyle.SelectSingleNode("./*[local-name()='Setter' and @Property='Effect']/*[local-name()='DropShadowEffect']")
if ($null -ne $cardEffect) {
    $cardEffect.SetAttribute('Color','#A36BFF')
    $cardEffect.SetAttribute('Opacity','0.12')
    $cardEffect.SetAttribute('BlurRadius','22')
}

$windowStyle = $appResources.SelectSingleNode("./*[local-name()='Style' and (@TargetType='{x:Type Window}' or @TargetType='Window')]")
if ($null -eq $windowStyle) {
    $style = $appXml.CreateElement('Style',$appXml.DocumentElement.NamespaceURI)
    $style.SetAttribute('TargetType','{x:Type Window}')
    $setter = $appXml.CreateElement('Setter',$appXml.DocumentElement.NamespaceURI)
    $setter.SetAttribute('Property','FontFamily')
    $setter.SetAttribute('Value','Segoe UI')
    [void]$style.AppendChild($setter)
    [void]$appResources.AppendChild($style)
}
$appXml.Save((Resolve-Path $appPath))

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
if (-not $installerText.Contains('OutputBaseFilename=KhangSinhVirus_4.5.2_Setup_x64')) {
    throw 'Inno Setup OutputBaseFilename must match KhangSinhVirus_4.5.2_Setup_x64.'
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
foreach ($required in @('AppName=KHÁNG SINH VIRUS','DefaultGroupName=KHÁNG SINH VIRUS','UninstallDisplayName=KHÁNG SINH VIRUS',"AppVersion=$Version",'OutputBaseFilename=KhangSinhVirus_4.5.2_Setup_x64','[InstallDelete]')) {
    if (-not $installerText.Contains($required)) { throw "Installer metadata missing: $required" }
}
Set-Content -Path $installerPath -Value $installerText -Encoding utf8

$buildText = Get-Content -Raw $buildPath
$buildText = $buildText.Replace('RedShield.exe','KhangSinhVirus.exe').Replace('4.4.3',$Version)
Set-Content -Path $buildPath -Value $buildText -Encoding utf8

Write-Host 'KHÁNG SINH VIRUS 4.5.2: D-only 3D transparent icon, renamed Windows executable, themed WPF dialogs, animated shield and full-machine Defender/Office scan applied.'
