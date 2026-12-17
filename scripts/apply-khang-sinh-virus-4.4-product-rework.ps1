$ErrorActionPreference = 'Stop'
$Version = '4.4.1'

function New-DuyApplicationIcon([string]$Path) {
    Add-Type -AssemblyName System.Drawing
    $size = 256
    $bitmap = [System.Drawing.Bitmap]::new($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $glyph = [System.Drawing.Drawing2D.GraphicsPath]::new()
    $png = [System.IO.MemoryStream]::new()
    $ico = [System.IO.MemoryStream]::new()
    $writer = [System.IO.BinaryWriter]::new($ico)
    $family = [System.Drawing.FontFamily]::new('Arial')
    $format = [System.Drawing.StringFormat]::new()
    $glowPen = $null
    $outlinePen = $null
    $blackBrush = $null
    try {
        $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $graphics.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
        $graphics.Clear([System.Drawing.Color]::Transparent)
        $format.Alignment = [System.Drawing.StringAlignment]::Center
        $format.LineAlignment = [System.Drawing.StringAlignment]::Center
        # Only the DUY lettering is drawn. There is deliberately no tile,
        # rounded square, fill panel, or opaque background behind the mark.
        $glyph.AddString('DUY', $family, [int][System.Drawing.FontStyle]::Bold, 112,
            [System.Drawing.RectangleF]::new(4, 58, 248, 140), $format)
        $glowPen = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(100,163,107,255),24)
        $glowPen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
        $graphics.DrawPath($glowPen, $glyph)
        $outlinePen = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(255,163,107,255),10)
        $outlinePen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
        $graphics.DrawPath($outlinePen, $glyph)
        $blackBrush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(255,7,4,13))
        $graphics.FillPath($blackBrush, $glyph)

        $pngPath = Join-Path (Split-Path $Path -Parent) 'DUY-Transparent.png'
        $bitmap.Save($png, [System.Drawing.Imaging.ImageFormat]::Png)
        [System.IO.File]::WriteAllBytes($pngPath, $png.ToArray())

        # PNG-in-ICO preserves the 32-bit alpha channel for transparent desktop icons.
        $bytes = $png.ToArray()
        $writer.Write([UInt16]0); $writer.Write([UInt16]1); $writer.Write([UInt16]1)
        $writer.Write([byte]0); $writer.Write([byte]0); $writer.Write([byte]0); $writer.Write([byte]0)
        $writer.Write([UInt16]1); $writer.Write([UInt16]32)
        $writer.Write([UInt32]$bytes.Length); $writer.Write([UInt32]22)
        $writer.Write($bytes); $writer.Flush()
        [System.IO.File]::WriteAllBytes($Path, $ico.ToArray())
    } finally {
        foreach ($item in @($blackBrush,$outlinePen,$glowPen,$format,$family,$glyph,$graphics,$bitmap,$writer,$ico,$png)) {
            if ($null -ne $item) { $item.Dispose() }
        }
    }
}

function Set-LogoImage([System.Xml.XmlDocument]$Xml, [System.Xml.XmlNode]$Parent, [string]$Width, [string]$Height) {
    $ns = $Xml.DocumentElement.NamespaceURI
    $image = $Xml.CreateElement('Image', $ns)
    $image.SetAttribute('Source','pack://application:,,,/Assets/DUY-Transparent.png')
    $image.SetAttribute('Width',$Width)
    $image.SetAttribute('Height',$Height)
    $image.SetAttribute('Stretch','Uniform')
    $image.SetAttribute('SnapsToDevicePixels','True')
    $image.SetAttribute('IsHitTestVisible','False')
    [void]$Parent.AppendChild($image)
}

$mainPath = '.\Wpf\MainWindow.xaml'
$codePath = '.\Wpf\MainWindow.xaml.cs'
$appPath = '.\Wpf\App.xaml'
$servicePath = '.\Wpf\Services\OfficeEngineService.cs'
$cliPath = '.\OfficeEngine\cmd\redshield-office\main.go'
$required = @($mainPath,$codePath,$appPath,$servicePath,$cliPath,'.\Wpf\RedShield.Desktop.csproj','.\Installer\RedShield.iss','.\build.ps1')
foreach ($p in $required) { if (-not (Test-Path $p)) { throw "Thiếu tệp cần thiết cho phiên bản ${Version}: $p" } }
New-DuyApplicationIcon (Join-Path $PWD '.\Assets\RedShield_2.0.ico')

# Black-violet palette. Status colors remain semantic; product accents become purple.
$palette = [ordered]@{
 '#F3F7FB'='#0B0812'; '#F0F3F4'='#100A1A'; '#FBFCFE'='#181020'; '#F5F9FC'='#1D152A'
 '#F8F9FC'='#1B1428'; '#F7FAFC'='#1A1227'; '#F5FAFF'='#1B142B'; '#F4F6F7'='#17101F'
 '#FAFAFA'='#171020'; '#FCFDFE'='#1C1429'; '#F2F5F6'='#21172F'; '#E7F8F4'='#2A1D3B'
 '#EAF7F4'='#2B1C3F'; '#E5FAF5'='#2B1D3D'; '#EFFAF8'='#2D1E43'; '#DDE5E9'='#3B2A51'
 '#E8EAF0'='#3B2B50'; '#E2EAF1'='#3B2A50'; '#E5EBF1'='#3D2C55'; '#E0EAF1'='#3B2A50'
 '#DDE7EF'='#3B2A50'; '#DDE8EF'='#3B2A50'; '#D9DDE0'='#3B2A50'; '#EEF0F4'='#332441'
 '#C6EDE4'='#594174'; '#D5FFF8'='#F0E6FF'; '#F2FFFC'='#F4EDFF'; '#F5FFFE'='#F4EDFF'
 '#F5F6F6'='#F0E9FA'; '#0A1D31'='#10091D'; '#0A1E33'='#130C21'; '#102C43'='#211532'
 '#22465F'='#2B1C43'; '#123A50'='#302047'; '#183F51'='#302047'; '#1E4A60'='#3B2555'
 '#2D6B77'='#6C43A5'; '#174E5A'='#38234F'; '#1B4051'='#35214A'; '#0E555C'='#56318A'
 '#0F9388'='#A36BFF'; '#0B766F'='#7545C9'; '#0F766E'='#7545C9'; '#147C72'='#8050D4'
 '#167D72'='#8050D4'; '#159C81'='#9860EA'; '#159F94'='#9860EA'; '#42D8C0'='#C49AFF'
 '#58DCC8'='#C49AFF'; '#49D6B9'='#BD8CFF'; '#65E4CE'='#D1B0FF'; '#6AC9BE'='#C39BFA'
 '#78DCCC'='#D1B3FF'; '#81DFD0'='#D8BFFF'; '#7BE3D1'='#DCC4FF'; '#8CDCCF'='#D6BDFF'
 '#9FEADB'='#E7D8FF'; '#A6F2E6'='#E5D3FF'; '#B5F7EC'='#E8DAFF'; '#C8FFF4'='#F0E6FF'
 '#BDCAD8'='#DCD2EC'; '#8FA6B9'='#B9ACD0'; '#A8BDCE'='#C7BADB'; '#8EA8BD'='#B9ACD0'
 '#8293A4'='#B7AACF'; '#8293A3'='#B7AACF'; '#8294A6'='#B7AACF'; '#8394A5'='#B7AACF'
 '#8494A5'='#B7AACF'; '#858D9C'='#B9ACD0'; '#8A92A1'='#B9ACD0'; '#9299A7'='#B9ACD0'
 '#97A6B4'='#C4B7D7'; '#8B9AAA'='#B7AACF'; '#8798A8'='#B7AACF'; '#8193A5'='#B7AACF'
 '#8091A2'='#B7AACF'; '#747C82'='#B7AACF'; '#7A8293'='#B7AACF'; '#718499'='#B7AACF'
 '#718AA0'='#B7AACF'; '#728499'='#B7AACF'; '#6D8094'='#B7AACF'; '#6F8194'='#B7AACF'
 '#687284'='#B7AACF'; '#687078'='#B7AACF'; '#687589'='#B7AACF'; '#536A7E'='#C4B7D7'
 '#596273'='#C1B5D6'; '#60758A'='#C1B5D6'; '#64768A'='#B7AACF'; '#52786F'='#C7B9DA'
 '#30363A'='#F2ECFF'; '#303849'='#F0E9FC'; '#282B30'='#F0E9FC'; '#17283C'='#F0E9FC'
 '#172A3F'='#F2EBFF'; '#1E354A'='#EDE5FA'; '#1F354A'='#EDE5FA'; '#1F3449'='#EDE5FA'
 '#1D3147'='#EDE5FA'; '#2A4055'='#EDE5FA'; '#25384D'='#EDE5FA'; '#20354A'='#EDE5FA'
 '#43596D'='#D5C9E7'; '#B65F68'='#C7A4FF'; '#F4E5E8'='#2D1D3E'; '#FFF8EB'='#281D3A'
 '#F0E3C9'='#CAB4EF'; '#D8A64E'='#C7A2FF'; '#D8E3EC'='#49345F'; '#75D9CB'='#C59BFF'
 '#E1EAF1'='#3B2A50'; '#A7B7C6'='#C4B7D7'; '#50647A'='#C4B7D7'
 '#2F7882'='#6C43A5'; '#5AB9B3'='#B78AFF'; '#3C8390'='#6C43A5'
 '#9BEDE2'='#DCC4FF'; '#50CDBD'='#A36BFF'; '#B8EAE2'='#DCC4FF'; '#D5FFF6'='#F0E6FF'
 '#C2D5E1'='#D7CBE8'
 '#122F48'='#211532'; '#1E435A'='#3B2A50'; '#7A8B98'='#B7AACF'; '#7991A7'='#B7AACF'
 '#4D5357'='#241A35'; '#484E52'='#2A1B3D'; '#34393D'='#2A1B3D'
}
foreach ($p in @($appPath,$mainPath)) {
    $text = Get-Content -Raw $p
    foreach ($entry in $palette.GetEnumerator()) { $text = $text.Replace($entry.Key,$entry.Value) }
    Set-Content -Path $p -Value $text -Encoding utf8
}

$appXml = [System.Xml.XmlDocument]::new(); $appXml.PreserveWhitespace = $false; $appXml.Load((Resolve-Path $appPath))
function Set-StyleSetter([System.Xml.XmlDocument]$Xml,[string]$Key,[string]$Property,[string]$Value) {
    $style = $Xml.SelectSingleNode("//*[local-name()='Style' and @*[local-name()='Key']='$Key']")
    if ($null -eq $style) { return }
    $setter = $style.SelectSingleNode("./*[local-name()='Setter' and @Property='$Property']")
    if ($null -ne $setter) { $setter.SetAttribute('Value',$Value) }
}
Set-StyleSetter $appXml 'SecondaryButton' 'Background' '#241A35'
Set-StyleSetter $appXml 'SecondaryButton' 'Foreground' '#F2ECFF'
Set-StyleSetter $appXml 'SecondaryButton' 'BorderBrush' '#5A4077'
Set-StyleSetter $appXml 'TextBox' 'Background' '#171020'
Set-StyleSetter $appXml 'ListBox' 'Background' '#171020'
Set-StyleSetter $appXml 'ToolTip' 'Background' '#2A1B3D'
Set-StyleSetter $appXml 'ToolTip' 'Foreground' '#F2ECFF'
Set-StyleSetter $appXml 'Card' 'Background' '#1A1227'
foreach ($attribute in @($appXml.SelectNodes('//@*'))) {
    if ($attribute.LocalName -eq 'Background' -and $attribute.Value -eq '#FFFFFF') { $attribute.Value = '#1A1227' }
}
$appXml.Save((Resolve-Path $appPath))

$mainXml = [System.Xml.XmlDocument]::new(); $mainXml.PreserveWhitespace = $false; $mainXml.Load((Resolve-Path $mainPath))
# Transparent DUY mark: black lettering with a violet contour, no backing tile.
$smallLogo = $mainXml.SelectSingleNode("//*[local-name()='Border' and @Width='19' and @Height='19']")
if ($null -ne $smallLogo) {
    $smallLogo.SetAttribute('Width','40'); $smallLogo.SetAttribute('Height','28')
    $smallLogo.SetAttribute('Background','Transparent'); $smallLogo.SetAttribute('BorderBrush','Transparent')
    $smallLogo.SetAttribute('BorderThickness','0'); $smallLogo.SetAttribute('CornerRadius','0')
    while ($smallLogo.HasChildNodes) { [void]$smallLogo.RemoveChild($smallLogo.FirstChild) }
    Set-LogoImage $mainXml $smallLogo '40' '28'
}
$largeLogo = $mainXml.SelectSingleNode("//*[local-name()='Border' and @Width='44' and @Height='44']")
if ($null -ne $largeLogo) {
    $largeLogo.SetAttribute('Width','58'); $largeLogo.SetAttribute('Height','58')
    $largeLogo.SetAttribute('Background','Transparent'); $largeLogo.SetAttribute('BorderBrush','Transparent')
    $largeLogo.SetAttribute('BorderThickness','0'); $largeLogo.SetAttribute('CornerRadius','0')
    while ($largeLogo.HasChildNodes) { [void]$largeLogo.RemoveChild($largeLogo.FirstChild) }
    Set-LogoImage $mainXml $largeLogo '58' '58'
}

foreach ($button in @($mainXml.SelectNodes("//*[local-name()='Button' and (@Click='OpenAiDefenseInline_Click' or @Click='OpenPcCenterInline_Click' or @Click='OpenPcCenter_Click')]"))) {
    if ($null -ne $button.ParentNode) { [void]$button.ParentNode.RemoveChild($button) }
}
$pcNav = $mainXml.SelectSingleNode("//*[local-name()='Button' and @Tag='PcCenter']")
if ($null -ne $pcNav -and $null -ne $pcNav.ParentNode) { [void]$pcNav.ParentNode.RemoveChild($pcNav) }
foreach ($labelText in @('AI Defense','Trung tâm PC')) {
    foreach ($label in @($mainXml.SelectNodes("//*[local-name()='TextBlock' and @Text='$labelText']"))) {
        $ancestor = $label.ParentNode
        while ($null -ne $ancestor -and $ancestor.LocalName -ne 'Border') { $ancestor = $ancestor.ParentNode }
        if ($null -ne $ancestor -and $null -ne $ancestor.ParentNode) { [void]$ancestor.ParentNode.RemoveChild($ancestor) }
    }
}
$grid = $mainXml.SelectSingleNode("//*[local-name()='UniformGrid' and @Columns='2' and @Rows='3']")
if ($null -ne $grid) { $grid.SetAttribute('Rows','2') }

foreach ($attribute in @($mainXml.SelectNodes("//@Text"))) {
    switch ($attribute.Value) {
        'LÁ CHẮN MIỄN DỊCH SỐ' { $attribute.Value = 'SỬA TỆP • QUÉT VIRUS' }
        'Office & Macro' { $attribute.Value = 'Sửa lỗi Office' }
        'NÂNG CAO' { $attribute.Value = 'CÔNG CỤ CHÍNH' }
    }
}
$mainText = $mainXml.OuterXml
$mainText = $mainText.Replace('Office &amp; Macro','Sửa lỗi Office').Replace('Office & Macro','Sửa lỗi Office')
$mainText = $mainText.Replace('Quét virus Macro bằng Defender','Quét virus bằng Microsoft Defender')
$mainText = $mainText.Replace('Tạo bản sao không macro','Tạo bản sạch Office')
$mainText = $mainText.Replace('Thêm tài liệu hoặc thư mục trong Office và Macro. Dùng Defender để quét nội dung; phân tích cấu trúc Office nhận diện VBA, XLM, ActiveX và OLE. Tạo bản sao không macro giữ nguyên tệp gốc nhưng có thể làm mất tính năng hợp lệ.','Thêm tài liệu hoặc thư mục Office. Ứng dụng kiểm tra VBA, XLM, ActiveX và OLE. Chỉ xóa file gốc có VBA sau khi bản sạch được mở lại, xác minh không còn thành phần chủ động và dấu vân tay file gốc không thay đổi. File có XLM/OLE hoặc xử lý lỗi sẽ được giữ nguyên.')
$mainText = $mainText.Replace('Thêm tài liệu hoặc thư mục trong Office và Macro. Dùng Defender để quét nội dung; phân tích cấu trúc Office nhận diện VBA, XLM, ActiveX và OLE. Tạo bản sao không macro giữ nguyên tệp gốc nhưng có thể làm mất tính năng hợp lệ.','Thêm tài liệu hoặc thư mục Office. Ứng dụng kiểm tra VBA, XLM, ActiveX và OLE. Chỉ xóa file gốc có VBA sau khi bản sạch được mở lại, xác minh không còn thành phần chủ động và dấu vân tay file gốc không thay đổi. File có XLM/OLE hoặc xử lý lỗi sẽ được giữ nguyên.')
$mainText = $mainText.Replace('Phân tích cấu trúc tài liệu, quét bằng Defender và tạo bản sao không macro.','Kiểm tra thành phần macro, tạo bản sạch có xác minh và quét virus bằng Defender.')
$mainText = $mainText.Replace('Phân tích nhiều tài liệu và thư mục; tạo bản sao đã loại bỏ các thành phần macro được hỗ trợ.','Kiểm tra và xử lý an toàn Word, Excel và PowerPoint; tạo bản sạch cho thành phần macro được hỗ trợ.')
$mainText = $mainText.Replace('Tệp gốc luôn được giữ. Macro hợp lệ cũng sẽ bị loại khỏi bản sao. XLM và OLE nhúng cần kiểm tra riêng.','Tệp VBA chỉ bị xóa sau khi bản sạch được mở lại và xác minh. Nếu tạo bản sạch thất bại, có XLM hoặc OLE cần kiểm tra, tệp gốc sẽ được giữ nguyên.')
$mainText = $mainText.Replace('Kiểm tra tình trạng bảo vệ, khởi chạy quét hoặc mở các công cụ phân tích khi cần.','Quét mã độc bằng Microsoft Defender và kiểm tra, tạo bản sạch cho tài liệu Office.')
$mainText = $mainText.Replace('Các công cụ bảo vệ và quản lý hệ thống của KHÁNG SINH VIRUS.','Các công cụ cốt lõi để sửa tệp Office và kiểm tra mã độc.')
$mainText = $mainText.Replace('KHÁNG SINH VIRUS 4.3.1',"KHÁNG SINH VIRUS $Version")
$mainText = $mainText.Replace('  ·  4.3.1',"  ·  $Version")
$mainText = $mainText.Replace('4.3.1  ·  WINDOWS x64',"$Version  ·  WINDOWS x64")
[xml]$null = $mainText
Set-Content -Path $mainPath -Value $mainText -Encoding utf8

# Preserve the shared navigation/button motion helper before removing the PC workspace source file.
$pcSourcePath = '.\Wpf\PcCenterWindow.cs'
if (-not (Test-Path $pcSourcePath)) { throw 'PC Center source is required until the shared motion helper is extracted.' }
$pcSourceText = Get-Content -Raw $pcSourcePath
$motionPattern = '(?s)(internal static class RedShieldUiMotion\s*\{.*?\r?\n\})\s*\r?\n\s*/// <summary>\s*\r?\n/// Compatibility wrapper for callers that still need PC Center as a standalone window\.'
$motionMatch = [regex]::Match($pcSourceText, $motionPattern)
if (-not $motionMatch.Success) { throw 'Could not extract the shared RedShieldUiMotion class from PC Center.' }
$motionPath = '.\Wpf\RedShieldUiMotion.cs'
$motionSource = @"
using System;
using System.Runtime.CompilerServices;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Animation;

namespace RedShield.Desktop;

$($motionMatch.Groups[1].Value)
"@
Set-Content -Path $motionPath -Value $motionSource -Encoding utf8

# Preserve the custom title-bar controls from the embedded-workspace partial before removing AI/PC navigation.
$inlineSourcePath = '.\Wpf\MainWindowInlineAi.cs'
if (-not (Test-Path $inlineSourcePath)) { throw 'Inline workspace source is required until the custom title-bar handlers are extracted.' }
$inlineSourceText = Get-Content -Raw $inlineSourcePath
$chromeStart = $inlineSourceText.IndexOf('    private void MinimizeMainWindow_Click', [StringComparison]::Ordinal)
$chromeEnd = $inlineSourceText.IndexOf('    private static SolidColorBrush InlineBrush', $chromeStart, [StringComparison]::Ordinal)
if ($chromeStart -lt 0 -or $chromeEnd -le $chromeStart) { throw 'Could not extract custom title-bar event handlers.' }
$chromeMethods = $inlineSourceText.Substring($chromeStart, $chromeEnd - $chromeStart)
$chromePath = '.\Wpf\MainWindowChrome.cs'
$chromeSource = @"
using System;
using System.Windows;
using System.Windows.Input;

namespace RedShield.Desktop;

public partial class MainWindow
{
$($chromeMethods)
}
"@
Set-Content -Path $chromePath -Value $chromeSource -Encoding utf8

# Delete modules that are no longer part of the product build.
foreach ($p in @('.\Wpf\AiDefenseWindow.cs','.\Wpf\MainWindowInlineAi.cs','.\Wpf\PcCenterWindow.cs',
    '.\Wpf\Services\AiAssistantService.cs','.\Wpf\Services\AiDefenseService.cs','.\Wpf\Services\AppUsageService.cs',
    '.\Wpf\Services\PcDiagnosticsService.cs','.\Wpf\Services\SafeCacheCleanupService.cs')) {
    if (Test-Path $p) { Remove-Item $p -Force }
}

$code = Get-Content -Raw $codePath
$code = $code.Replace('    private readonly AppUsageService _appUsageService = AppUsageService.Shared;' + [Environment]::NewLine,'')
$code = [regex]::Replace($code,'(?m)^\s*private bool _usageTrackingHooked;\s*\r?\n','')
$code = $code.Replace('        StartUsageTracking();' + [Environment]::NewLine,'')
$code = [regex]::Replace($code,'(?s)\r?\n    private void StartUsageTracking\(\)\s*\{.*?\r?\n    \}\r?\n',[Environment]::NewLine)
$code = [regex]::Replace($code,'(?m)^\s*private void OpenPcCenter_Click\(object sender, RoutedEventArgs e\)\s*=>\s*OpenPcCenterInline_Click\(sender, e\);\s*\r?\n','')
$code = [regex]::Replace($code,'(?m)^\s*private void OpenAiDefense_Click\(object sender, RoutedEventArgs e\)\s*=>\s*OpenAiDefenseInline_Click\(sender, e\);\s*\r?\n','')
$code = $code.Replace('KHÁNG SINH VIRUS 4.3.1 đã khởi động.',"KHÁNG SINH VIRUS $Version đã khởi động.")
$code = $code.Replace('KHÁNG SINH VIRUS sẽ tạo các bản sao tài liệu đã loại bỏ VBA/ActiveX/Custom UI được hỗ trợ. Tệp gốc không bị sửa. Macro hợp lệ cũng sẽ bị loại khỏi bản sao; XLM và OLE nhúng có thể bị bỏ qua hoặc cần kiểm tra riêng.\n\nTiếp tục?',
'KHÁNG SINH VIRUS sẽ tạo bản sạch cho tài liệu Office. Với file có VBA, chỉ khi bản sạch được mở lại và xác minh không còn VBA/XLM/ActiveX/Custom UI/chữ ký/OLE, đồng thời dấu vân tay file gốc không thay đổi, chương trình mới xóa file gốc. Nếu xử lý lỗi, có XLM/OLE hoặc xác minh không đạt, file gốc được giữ nguyên. Macro hợp lệ cũng bị loại khỏi bản sạch.\n\nTiếp tục?')
$code = $code.Replace('Xác nhận tạo bản sao không macro','Xác nhận làm sạch tài liệu Office')
$code = $code.Replace('Tệp gốc không bị sửa. Macro hợp lệ cũng sẽ bị loại khỏi bản sao;','Tệp VBA chỉ bị xóa sau khi bản sạch đã được xác minh;')
$code = $code.Replace('Xác nhận tạo bản sao không macro','Xác nhận làm sạch tài liệu Office')
$code = $code.Replace('OfficeStatus.Text = action == "scan" ? "Đang phân tích tài liệu…" : "Đang tạo bản sao…";','OfficeStatus.Text = action == "scan" ? "Đang phân tích tài liệu…" : "Đang tạo và xác minh bản sạch…";')
$code = $code.Replace('Bản gốc được giữ nguyên. Hãy kiểm tra từng đường dẫn kết quả trong danh sách.','Tệp gốc có VBA chỉ bị xóa khi bản sạch đã được mở lại và xác minh; các tệp chưa xử lý thành công vẫn được giữ nguyên.')
$code = $code.Replace('OfficeStatus.Text = action == "scan" ? "Đang phân tích tài liệu…" : "Đang tạo bản sao…";','OfficeStatus.Text = action == "scan" ? "Đang phân tích tài liệu…" : "Đang tạo và xác minh bản sạch…";')
$code = $code.Replace('Tạo bản sao thành công: {clean.Cleaned}\nBỏ qua XLM:', 'Tạo bản sạch thành công: {clean.Cleaned}\nTệp gốc đã xóa sau xác minh: {clean.OriginalsDeleted}\nTệp gốc được giữ lại: {clean.OriginalsRetained}\nBỏ qua XLM:')
$code = $code.Replace(
    'OfficeSummaryText.Text = $"Đã tạo {c.Cleaned} bản sao · {c.Failed} thất bại · {c.SkippedXLM} bỏ qua XLM · {c.SkippedOLE} cần kiểm tra OLE.";',
    'OfficeSummaryText.Text = $"Bản sạch {c.Cleaned} · Gốc đã xóa {c.OriginalsDeleted} · Gốc giữ lại {c.OriginalsRetained} · Lỗi {c.Failed} · XLM {c.SkippedXLM} · OLE {c.SkippedOLE}.";'
)

# Replace the remaining teal/blue navigation and free-edition banner accents with the DUY violet palette.
$brandCodeReplacements = @(
    [pscustomobject]@{
        Old = 'nav.Background = selected ? new SolidColorBrush(Color.FromRgb(23, 59, 83)) : Brushes.Transparent;'
        New = 'nav.Background = selected ? new SolidColorBrush(Color.FromRgb(55, 34, 80)) : Brushes.Transparent;'
    },
    [pscustomobject]@{
        Old = 'nav.BorderBrush = selected ? new SolidColorBrush(Color.FromRgb(45, 102, 119)) : Brushes.Transparent;'
        New = 'nav.BorderBrush = selected ? new SolidColorBrush(Color.FromRgb(163, 107, 255)) : Brushes.Transparent;'
    },
    [pscustomobject]@{
        Old = 'nav.Foreground = selected ? new SolidColorBrush(Color.FromRgb(93, 229, 207)) : new SolidColorBrush(Color.FromRgb(189, 202, 216));'
        New = 'nav.Foreground = selected ? new SolidColorBrush(Color.FromRgb(220, 196, 255)) : new SolidColorBrush(Color.FromRgb(183, 170, 207));'
    },
    [pscustomobject]@{
        Old = 'button.BorderBrush = new SolidColorBrush(selected ? Color.FromRgb(13, 105, 117) : Color.FromRgb(85, 91, 95));'
        New = 'button.BorderBrush = new SolidColorBrush(selected ? Color.FromRgb(131, 82, 197) : Color.FromRgb(55, 42, 72));'
    },
    [pscustomobject]@{
        Old = 'button.Background = new SolidColorBrush(selected ? Color.FromRgb(66, 70, 74) : Color.FromRgb(85, 91, 95));'
        New = 'button.Background = new SolidColorBrush(selected ? Color.FromRgb(55, 34, 80) : Color.FromRgb(35, 25, 47));'
    },
    [pscustomobject]@{
        Old = 'HeaderLicenseBanner.Background = new SolidColorBrush(Color.FromRgb(15, 147, 136));'
        New = 'HeaderLicenseBanner.Background = new SolidColorBrush(Color.FromRgb(163, 107, 255));'
    }
)
foreach ($replacement in $brandCodeReplacements) {
    if (-not $code.Contains($replacement.Old)) {
        throw "Không tìm thấy điểm màu giao diện cần chuyển sang tím: $($replacement.Old)"
    }
    $code = $code.Replace($replacement.Old, $replacement.New)
}

Set-Content -Path $codePath -Value $code -Encoding utf8

$service = Get-Content -Raw $servicePath
$service = $service.Replace('"cleaned" => "Đã tạo bản sao không macro được hỗ trợ",',
'"cleaned" => "Đã tạo bản sao; tệp gốc được giữ nguyên",' + [Environment]::NewLine +
'                "cleaned-original-deleted" => "Đã xác minh bản sạch và xóa tệp VBA gốc",' + [Environment]::NewLine +
'                "cleaned-original-retained" => "Đã tạo bản sạch; giữ tệp gốc để bảo đảm an toàn",')
$warningProperty = '    public int Warnings { get; set; }'
if (-not $service.Contains('OriginalsDeleted')) {
    if (-not $service.Contains($warningProperty)) { throw 'OfficeCleanSummaryDto warning property is missing.' }
    $service = $service.Replace($warningProperty,
        $warningProperty + [Environment]::NewLine +
        '    public int OriginalsDeleted { get; set; }' + [Environment]::NewLine +
        '    public int OriginalsRetained { get; set; }')
}
Set-Content -Path $servicePath -Value $service -Encoding utf8

# CLI: call the verified deletion function and serialize its extra counters.
$cli = Get-Content -Raw $cliPath
$tag = [string][char]96 + 'json:"cleanSummary,omitempty"'
$cli = $cli.Replace('*engine.OfficeBatchCleanSummary ' + $tag,'*engine.OfficeBatchCleanSummaryWithDeletion ' + $tag)
$cli = $cli.Replace('engine.BatchCleanOfficeItems(items, func(s string)','engine.BatchCleanOfficeItemsAndDeleteOriginals(items, func(s string)')
$cli = $cli.Replace('out.Message = "Đã hoàn tất xử lý hàng loạt; bản gốc được giữ nguyên."','out.Message = "Đã hoàn tất xử lý. Chỉ tệp VBA có bản sạch được mở lại và xác minh mới bị xóa; XLM, OLE và tệp lỗi được giữ nguyên."')
if (-not $cli.Contains('BatchCleanOfficeItemsAndDeleteOriginals')) { throw 'CLI chưa gọi luồng xử lý Office an toàn.' }
Set-Content -Path $cliPath -Value $cli -Encoding utf8

foreach ($p in @($mainPath,$codePath,'.\Wpf\RedShield.Desktop.csproj','.\Installer\RedShield.iss','.\build.ps1')) {
    $text = Get-Content -Raw $p
    $text = $text.Replace('4.3.1',$Version)
    Set-Content -Path $p -Value $text -Encoding utf8
}
$projectPath = '.\Wpf\RedShield.Desktop.csproj'
$project = Get-Content -Raw $projectPath
if ($project -match '<Version>[^<]+</Version>') {
    $project = [regex]::Replace($project,'<Version>[^<]+</Version>',"<Version>$Version</Version>",1)
}
Set-Content -Path $projectPath -Value $project -Encoding utf8

$projectXml = [System.Xml.XmlDocument]::new()
$projectXml.PreserveWhitespace = $false
$projectXml.Load((Resolve-Path $projectPath))
$resourceExists = $projectXml.SelectSingleNode("//*[local-name()='Resource' and @Include='..\Assets\DUY-Transparent.png']")
if ($null -eq $resourceExists) {
    $resource = $projectXml.CreateElement('Resource')
    $resource.SetAttribute('Include','..\Assets\DUY-Transparent.png')
    $resource.SetAttribute('Link','Assets\DUY-Transparent.png')
    $resourceGroup = $projectXml.SelectSingleNode("//*[local-name()='ItemGroup' and ./*[local-name()='Resource']]")
    if ($null -eq $resourceGroup) {
        $resourceGroup = $projectXml.CreateElement('ItemGroup')
        [void]$projectXml.DocumentElement.AppendChild($resourceGroup)
    }
    [void]$resourceGroup.AppendChild($resource)
}
$projectXml.Save((Resolve-Path $projectPath))


$mainXml = [System.Xml.XmlDocument]::new(); $mainXml.PreserveWhitespace = $false; $mainXml.Load((Resolve-Path $mainPath))
foreach ($attribute in @($mainXml.SelectNodes('//@*'))) {
    if ($attribute.LocalName -eq 'Background' -and $attribute.Value -eq '#FFFFFF') { $attribute.Value = '#1A1227' }
    if ($attribute.LocalName -eq 'BorderBrush' -and $attribute.Value -eq '#FFFFFF') { $attribute.Value = '#593D78' }
}
$scanNav = $mainXml.SelectSingleNode("//*[local-name()='Button' and @Tag='Scan']")
if ($null -ne $scanNav) { $scanNav.SetAttribute('AutomationProperties.AutomationId','NavScan') }
$officeNav = $mainXml.SelectSingleNode("//*[local-name()='Button' and @Tag='Office']")
if ($null -ne $officeNav) { $officeNav.SetAttribute('AutomationProperties.AutomationId','NavOffice') }
$cleanButton = $mainXml.SelectSingleNode("//*[local-name()='Button' and @Click='OfficeClean_Click']")
if ($null -ne $cleanButton) { $cleanButton.SetAttribute('AutomationProperties.AutomationId','OfficeCleanButton') }
$mainXml.Save((Resolve-Path $mainPath))

# Compact the shell and keep only four primary work areas in the left navigation.
$window = $mainXml.DocumentElement
$window.SetAttribute('Title',"KHÁNG SINH VIRUS $Version · DUY")
$window.SetAttribute('Width','1160')
$window.SetAttribute('Height','760')
$window.SetAttribute('MinWidth','1000')
$window.SetAttribute('MinHeight','680')

$appShell = $mainXml.SelectSingleNode("//*[local-name()='Grid' and @*[local-name()='Name']='AppShell']")
if ($null -eq $appShell) { throw 'Không tìm thấy AppShell để thu gọn giao diện.' }
$sideColumn = $appShell.SelectSingleNode("./*[local-name()='Grid.ColumnDefinitions']/*[local-name()='ColumnDefinition'][1]")
if ($null -ne $sideColumn) { $sideColumn.SetAttribute('Width','208') }

$sideLayout = $mainXml.SelectSingleNode("//*[local-name()='Grid' and @Margin='18,22,17,18']")
if ($null -ne $sideLayout) { $sideLayout.SetAttribute('Margin','15,16,14,14') }

$pageHost = $mainXml.SelectSingleNode("//*[local-name()='Grid' and @*[local-name()='Name']='PageHost']")
if ($null -ne $pageHost) { $pageHost.SetAttribute('Margin','18,14,18,14') }

$contentGrid = $mainXml.SelectSingleNode("//*[local-name()='Grid' and @Grid.Row='1' and @Grid.Column='1']")
if ($null -ne $contentGrid) {
    $rows = $contentGrid.SelectSingleNode("./*[local-name()='Grid.RowDefinitions']")
    if ($null -ne $rows) {
        $firstRow = $rows.SelectSingleNode("./*[local-name()='RowDefinition'][1]")
        $lastRow = $rows.SelectSingleNode("./*[local-name()='RowDefinition'][3]")
        if ($null -ne $firstRow) { $firstRow.SetAttribute('Height','58') }
        if ($null -ne $lastRow) { $lastRow.SetAttribute('Height','22') }
    }
}

$navPanel = $mainXml.SelectSingleNode("//*[local-name()='StackPanel' and @*[local-name()='Name']='NavItems']")
if ($null -eq $navPanel) { throw 'Không tìm thấy danh sách điều hướng chính.' }
foreach ($navButton in @($navPanel.SelectNodes("./*[local-name()='Button']"))) {
    $tag = $navButton.GetAttribute('Tag')
    if ($tag -in @('Security','Advanced','Activity','License','Help')) {
        [void]$navPanel.RemoveChild($navButton)
    }
    if ($tag -eq 'Quarantine') { $navButton.SetAttribute('AutomationProperties.AutomationId','NavQuarantine') }
}
$requiredNavTags = @()
foreach ($navButton in @($navPanel.SelectNodes("./*[local-name()='Button']"))) { $requiredNavTags += $navButton.GetAttribute('Tag') }
foreach ($requiredTag in @('Dashboard','Scan','Office','Quarantine')) {
    if ($requiredTag -notin $requiredNavTags) { throw "Thiếu lối điều hướng chính: $requiredTag" }
}
if ($navPanel.SelectNodes("./*[local-name()='Button']").Count -ne 4) {
    throw 'Thanh điều hướng phải chỉ giữ đúng bốn khu vực chính.'
}

# The large top-right action cluster is redundant: security tools remain reachable from Tổng quan.
$headerLicenseHost = $mainXml.SelectSingleNode("//*[local-name()='Border' and @*[local-name()='Name']='HeaderLicenseHost']")
if ($null -ne $headerLicenseHost) { $headerLicenseHost.SetAttribute('Visibility','Collapsed') }
$headerActions = if ($null -ne $headerLicenseHost) { $headerLicenseHost.ParentNode } else { $null }
if ($null -ne $headerActions -and $headerActions.LocalName -eq 'StackPanel') {
    $headerActions.SetAttribute('Visibility','Collapsed')
}

# Replace the visually heavy engine tile with one quiet status line.
if ($null -ne $sideLayout) {
    $engineTile = $sideLayout.SelectSingleNode("./*[local-name()='Border' and @Grid.Row='3']")
    if ($null -ne $engineTile) {
        $engineTile.SetAttribute('Background','Transparent')
        $engineTile.SetAttribute('BorderBrush','Transparent')
        $engineTile.SetAttribute('BorderThickness','0')
        $engineTile.SetAttribute('CornerRadius','0')
        $engineTile.SetAttribute('Padding','0')
        $engineTile.SetAttribute('Margin','0,8,0,10')
        while ($engineTile.HasChildNodes) { [void]$engineTile.RemoveChild($engineTile.FirstChild) }
        $stack = $mainXml.CreateElement('StackPanel',$mainXml.DocumentElement.NamespaceURI)
        $free = $mainXml.CreateElement('TextBlock',$mainXml.DocumentElement.NamespaceURI)
        $free.SetAttribute('Text','MIỄN PHÍ  ·  TRỌN ĐỜI')
        $free.SetAttribute('FontSize','8'); $free.SetAttribute('FontWeight','Bold')
        $free.SetAttribute('Foreground','#C9AFFF')
        $engine = $mainXml.CreateElement('TextBlock',$mainXml.DocumentElement.NamespaceURI)
        $engine.SetAttribute('Text','Microsoft Defender')
        $engine.SetAttribute('FontSize','9'); $engine.SetAttribute('Foreground','#9584B2')
        $engine.SetAttribute('Margin','0,4,0,0')
        [void]$stack.AppendChild($free); [void]$stack.AppendChild($engine)
        [void]$engineTile.AppendChild($stack)
    }
}

# Hide the repeated Defender pill on the scan page; the hero already identifies the scan engine.
$defenderPillText = $mainXml.SelectSingleNode("//*[local-name()='TextBlock' and @Text='DEFENDER ENGINE']")
if ($null -ne $defenderPillText) {
    $pill = $defenderPillText.ParentNode
    while ($null -ne $pill -and $pill.LocalName -ne 'Border') { $pill = $pill.ParentNode }
    if ($null -ne $pill -and $null -ne $pill.ParentNode) { [void]$pill.ParentNode.RemoveChild($pill) }
}

# Make the scan hero shorter and calmer while retaining all scan controls.
$heroLabel = $mainXml.SelectSingleNode("//*[local-name()='TextBlock' and @Text='BẢO VỆ CHỦ ĐỘNG  ·  DIGITAL IMMUNITY']")
if ($null -ne $heroLabel) {
    $hero = $heroLabel.ParentNode
    while ($null -ne $hero -and $hero.LocalName -ne 'Border') { $hero = $hero.ParentNode }
    if ($null -ne $hero) {
        $hero.SetAttribute('Padding','19,15')
        $hero.SetAttribute('CornerRadius','16')
    }
}
$scanStart = $mainXml.SelectSingleNode("//*[local-name()='Button' and @*[local-name()='Name']='ScanStartButton']")
if ($null -ne $scanStart) { $scanStart.SetAttribute('Width','128'); $scanStart.SetAttribute('Height','128') }
$scanCancel = $mainXml.SelectSingleNode("//*[local-name()='Button' and @*[local-name()='Name']='CancelScanButton']")
if ($null -ne $scanCancel) { $scanCancel.SetAttribute('Width','128'); $scanCancel.SetAttribute('Height','128') }
$scanGraphic = $mainXml.SelectSingleNode("//*[local-name()='Grid' and @Width='190' and @Height='190' and .//*[local-name()='Button' and @*[local-name()='Name']='ScanStartButton']]")
if ($null -ne $scanGraphic) { $scanGraphic.SetAttribute('Width','158'); $scanGraphic.SetAttribute('Height','158') }
foreach ($size in @(@('186','186','154','154'),@('160','160','132','132'),@('138','138','112','112'),@('116','116','98','98'))) {
    $ellipse = $mainXml.SelectSingleNode("//*[local-name()='Ellipse' and @Width='$($size[0])' and @Height='$($size[1])']")
    if ($null -ne $ellipse) { $ellipse.SetAttribute('Width',$size[2]); $ellipse.SetAttribute('Height',$size[3]) }
}
foreach ($heroHeadline in @($mainXml.SelectNodes("//*[local-name()='TextBlock']"))) {
    if ($heroHeadline.GetAttribute('Text').StartsWith('Kiểm tra an toàn.')) {
        $heroHeadline.SetAttribute('FontSize','23')
        $heroHeadline.SetAttribute('LineHeight','27')
    }
}

$mainXml.Save((Resolve-Path $mainPath))


$finalCode = Get-Content -Raw $codePath
$finalMain = Get-Content -Raw $mainPath
$finalApp = Get-Content -Raw $appPath
if ($finalCode.Contains('AppUsageService') -or $finalCode.Contains('OpenAiDefenseInline_Click') -or $finalCode.Contains('OpenPcCenterInline_Click')) {
    throw 'Mã nguồn chính vẫn tham chiếu đến chức năng AI/PC đã gỡ.'
}
if ($finalMain.Contains('AI Defense') -or $finalMain.Contains('Trung tâm PC') -or $finalMain.Contains('OpenAiDefense') -or $finalMain.Contains('NavPcCenter')) {
    throw 'Giao diện vẫn còn lối vào AI Defense hoặc Trung tâm PC.'
}
if ($finalCode.Contains('LicenseService') -or $finalCode.Contains('EnsureLicensed') -or $finalCode.Contains('LicenseStatusSnapshot')) {
    throw 'Không được đưa cơ chế kích hoạt hoặc hết hạn trở lại.'
}
if (-not $finalMain.Contains('DUY') -or -not $finalMain.Contains('Sửa lỗi Office') -or -not $finalApp.Contains('#A36BFF')) {
    throw 'Nhận diện DUY hoặc giao diện đen-tím chưa được áp dụng.'
}
if (-not $finalCode.Contains('clean.OriginalsDeleted') -or -not $finalCode.Contains('clean.OriginalsRetained')) {
    throw 'Tổng kết xóa/giữ tệp gốc chưa được đưa lên giao diện.'
}
Write-Host "KHÁNG SINH VIRUS $Version product rework applied: DUY wordmark, black-violet theme, Office/Defender focus, AI and PC modules removed."
