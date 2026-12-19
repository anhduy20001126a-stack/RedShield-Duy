$ErrorActionPreference = 'Stop'
$Version = '4.5.0'

function New-DuyApplicationIcon([string]$Path) {
    Add-Type -AssemblyName System.Drawing
    $sizes = @(16,32,48,256)
    $pngPayloads = [System.Collections.Generic.List[byte[]]]::new()
    $family = $null
    try {
        try { $family = [System.Drawing.FontFamily]::new('Arial Black') }
        catch { $family = [System.Drawing.FontFamily]::new('Arial') }

        foreach ($size in $sizes) {
            $bitmap = [System.Drawing.Bitmap]::new($size,$size,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
            $g = [System.Drawing.Graphics]::FromImage($bitmap)
            $letters = [System.Drawing.Drawing2D.GraphicsPath]::new()
            $format = [System.Drawing.StringFormat]::new()
            $png = [System.IO.MemoryStream]::new()
            $sideBrush = $null
            $faceBrush = $null
            $outerPen = $null
            $innerPen = $null
            $highlightPen = $null
            try {
                # Transparent canvas. The only solid object is a beveled 3D capital D.
                $g.Clear([System.Drawing.Color]::Transparent)
                $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
                $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
                $format.Alignment = [System.Drawing.StringAlignment]::Center
                $format.LineAlignment = [System.Drawing.StringAlignment]::Center
                $fontSize = [single]($size * 0.78)
                $bounds = [System.Drawing.RectangleF]::new([single]($size * 0.06),[single]($size * 0.025),[single]($size * 0.88),[single]($size * 0.93))
                $letters.AddString('D',$family,[int][System.Drawing.FontStyle]::Bold,$fontSize,$bounds,$format)

                # Extruded purple bevel: stacked, progressively offset silhouettes.
                $sideBrush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(255,56,27,91))
                for ($offset = [Math]::Max(2,[int]($size * 0.065)); $offset -ge 1; $offset--) {
                    $state = $g.Save()
                    $g.TranslateTransform([single]($offset * 0.48),[single]($offset * 0.72))
                    $g.FillPath($sideBrush,$letters)
                    $g.Restore($state)
                }

                $outerWidth = [single][Math]::Max(1.15,($size * 0.075))
                $innerWidth = [single][Math]::Max(0.55,($size * 0.022))
                $outerPen = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(255,170,105,255),$outerWidth)
                $innerPen = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(255,236,219,255),$innerWidth)
                $highlightPen = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(170,255,255,255),[single][Math]::Max(0.4,($size * 0.009)))
                foreach ($pen in @($outerPen,$innerPen,$highlightPen)) {
                    $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
                    $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
                    $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
                }

                $faceRect = [System.Drawing.Rectangle]::new(0,0,$size,$size)
                $faceBrush = [System.Drawing.Drawing2D.LinearGradientBrush]::new(
                    $faceRect,
                    [System.Drawing.Color]::FromArgb(255,34,22,49),
                    [System.Drawing.Color]::FromArgb(255,3,3,8),
                    [single]315)
                $g.DrawPath($outerPen,$letters)
                $g.FillPath($faceBrush,$letters)
                $g.DrawPath($innerPen,$letters)

                # A narrow top-left bevel highlight keeps the D legible at small icon sizes.
                $g.DrawArc($highlightPen,
                    [single]($size * 0.18),[single]($size * 0.16),
                    [single]($size * 0.58),[single]($size * 0.66),190,105)

                # Violet anti-virus particles breaking away from the letter.
                if ($size -ge 48) {
                    $particleColor = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(235,196,146,255))
                    $particleSoft = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(110,139,75,220))
                    $points = @(
                        @(0.13,0.18,0.030), @(0.83,0.13,0.022), @(0.90,0.34,0.018),
                        @(0.85,0.77,0.026), @(0.18,0.87,0.020), @(0.07,0.61,0.015),
                        @(0.72,0.91,0.013), @(0.94,0.56,0.012)
                    )
                    foreach ($point in $points) {
                        $cx = [single]($size * [double]$point[0])
                        $cy = [single]($size * [double]$point[1])
                        $diameter = [single][Math]::Max(1.0,($size * [double]$point[2]))
                        $g.FillEllipse($particleSoft,$cx,$cy,$diameter*2.4,$diameter*2.4)
                        $g.FillEllipse($particleColor,$cx+$diameter*.7,$cy+$diameter*.7,$diameter,$diameter)
                    }
                    $particleSoft.Dispose()
                    $particleColor.Dispose()
                }

                $bitmap.Save($png,[System.Drawing.Imaging.ImageFormat]::Png)
                $pngPayloads.Add($png.ToArray())
            } finally {
                foreach ($item in @($faceBrush,$sideBrush,$highlightPen,$innerPen,$outerPen,$png,$format,$letters,$g,$bitmap)) {
                    if ($null -ne $item) { $item.Dispose() }
                }
            }
        }

        $ico = [System.IO.MemoryStream]::new()
        $writer = [System.IO.BinaryWriter]::new($ico)
        try {
            $writer.Write([UInt16]0); $writer.Write([UInt16]1); $writer.Write([UInt16]$sizes.Count)
            $offset = [UInt32](6 + (16 * $sizes.Count))
            for ($i = 0; $i -lt $sizes.Count; $i++) {
                $dimension = if ($sizes[$i] -eq 256) { [byte]0 } else { [byte]$sizes[$i] }
                $payload = $pngPayloads[$i]
                $writer.Write($dimension); $writer.Write($dimension)
                $writer.Write([byte]0); $writer.Write([byte]0)
                $writer.Write([UInt16]1); $writer.Write([UInt16]32)
                $writer.Write([UInt32]$payload.Length); $writer.Write($offset)
                $offset += [UInt32]$payload.Length
            }
            foreach ($payload in $pngPayloads) { $writer.Write($payload) }
            $writer.Flush()
            [System.IO.File]::WriteAllBytes($Path,$ico.ToArray())
        } finally {
            $writer.Dispose()
            $ico.Dispose()
        }
    } finally {
        if ($null -ne $family) { $family.Dispose() }
    }
}

function New-DuyWordmarkPng([string]$Path) {
    Add-Type -AssemblyName System.Drawing
    $bitmap = [System.Drawing.Bitmap]::new(160,160,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bitmap)
    $letters = [System.Drawing.Drawing2D.GraphicsPath]::new()
    $png = [System.IO.MemoryStream]::new()
    $family = $null
    $format = $null
    $sideBrush = $null
    $faceBrush = $null
    $outerPen = $null
    $innerPen = $null
    try {
        $g.Clear([System.Drawing.Color]::Transparent)
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
        try { $family = [System.Drawing.FontFamily]::new('Arial Black') }
        catch { $family = [System.Drawing.FontFamily]::new('Arial') }
        $format = [System.Drawing.StringFormat]::new()
        $format.Alignment = [System.Drawing.StringAlignment]::Center
        $format.LineAlignment = [System.Drawing.StringAlignment]::Center
        $letters.AddString('D',$family,[int][System.Drawing.FontStyle]::Bold,[single]126,
            [System.Drawing.RectangleF]::new(7,2,146,154),$format)
        $sideBrush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(255,56,27,91))
        for ($offset = 10; $offset -ge 1; $offset--) {
            $state = $g.Save()
            $g.TranslateTransform([single]($offset*0.42),[single]($offset*0.65))
            $g.FillPath($sideBrush,$letters)
            $g.Restore($state)
        }
        $outerPen = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(255,170,105,255),9)
        $innerPen = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(255,236,219,255),2.6)
        $faceBrush = [System.Drawing.Drawing2D.LinearGradientBrush]::new(
            [System.Drawing.Rectangle]::new(0,0,160,160),
            [System.Drawing.Color]::FromArgb(255,34,22,49),
            [System.Drawing.Color]::FromArgb(255,3,3,8),
            [single]315)
        $g.DrawPath($outerPen,$letters)
        $g.FillPath($faceBrush,$letters)
        $g.DrawPath($innerPen,$letters)
        $bitmap.Save($png,[System.Drawing.Imaging.ImageFormat]::Png)
        [System.IO.File]::WriteAllBytes($Path,$png.ToArray())
    } finally {
        foreach ($item in @($faceBrush,$sideBrush,$innerPen,$outerPen,$format,$family,$letters,$g,$bitmap,$png)) {
            if ($null -ne $item) { $item.Dispose() }
        }
    }
}

function Set-LogoImage([System.Xml.XmlDocument]$Xml, [System.Xml.XmlNode]$Parent, [string]$Width, [string]$Height) {
    $ns = $Xml.DocumentElement.NamespaceURI
    while ($Parent.HasChildNodes) { [void]$Parent.RemoveChild($Parent.FirstChild) }
    $image = $Xml.CreateElement('Image',$ns)
    $image.SetAttribute('Source','pack://application:,,,/KhangSinhVirus;component/Assets/DUY-Wordmark.png')
    $image.SetAttribute('Stretch','Uniform')
    $image.SetAttribute('Width',$Width)
    $image.SetAttribute('Height',$Height)
    $image.SetAttribute('SnapsToDevicePixels','True')
    [void]$Parent.AppendChild($image)
}

$mainPath = '.\Wpf\MainWindow.xaml'
$codePath = '.\Wpf\MainWindow.xaml.cs'
$appPath = '.\Wpf\App.xaml'
$servicePath = '.\Wpf\Services\OfficeEngineService.cs'
$cliPath = '.\OfficeEngine\cmd\redshield-office\main.go'
$required = @($mainPath,$codePath,$appPath,$servicePath,$cliPath,'.\Wpf\RedShield.Desktop.csproj','.\Installer\RedShield.iss','.\build.ps1')
foreach ($p in $required) { if (-not (Test-Path $p)) { throw "Thiếu tệp cần thiết cho phiên bản 4.5.0: $p" } }
New-DuyApplicationIcon (Join-Path $PWD '.\Assets\RedShield_2.0.ico')
$wordmarkDirectory = Join-Path $PWD '.\Wpf\Assets'
New-Item -ItemType Directory -Path $wordmarkDirectory -Force | Out-Null
$wordmarkPath = Join-Path $wordmarkDirectory 'DUY-Wordmark.png'
New-DuyWordmarkPng $wordmarkPath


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
Set-StyleSetter $appXml 'NavButton' 'MinHeight' '40'
Set-StyleSetter $appXml 'NavButton' 'Padding' '11,8'
Set-StyleSetter $appXml 'NavButton' 'Margin' '0,0,0,3'

# Give every page and sidebar ScrollViewer a custom dark-violet scrollbar template.
$scrollBarXaml = @'
<Style xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
       xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
       TargetType="{x:Type ScrollBar}">
  <Setter Property="Background" Value="#1A1227"/>
  <Setter Property="Foreground" Value="#A36BFF"/>
  <Setter Property="BorderBrush" Value="#3B2A51"/>
  <Setter Property="Template">
    <Setter.Value>
      <ControlTemplate TargetType="{x:Type ScrollBar}">
        <Grid Background="Transparent" SnapsToDevicePixels="True">
          <Border Background="{TemplateBinding Background}" CornerRadius="4" Margin="1"/>
          <Track x:Name="PART_Track"
                 Orientation="{TemplateBinding Orientation}"
                 IsDirectionReversed="True"
                 Focusable="False">
            <Track.DecreaseRepeatButton>
              <RepeatButton Command="{x:Static ScrollBar.PageUpCommand}" Opacity="0" Focusable="False" IsTabStop="False"/>
            </Track.DecreaseRepeatButton>
            <Track.Thumb>
              <Thumb Background="{TemplateBinding Foreground}" MinHeight="24">
                <Thumb.Template>
                  <ControlTemplate TargetType="{x:Type Thumb}">
                    <Border x:Name="ThumbBorder" Background="{TemplateBinding Background}" CornerRadius="4" Margin="1"/>
                    <ControlTemplate.Triggers>
                      <Trigger Property="IsMouseOver" Value="True">
                        <Setter TargetName="ThumbBorder" Property="Background" Value="#DCC4FF"/>
                      </Trigger>
                      <Trigger Property="IsDragging" Value="True">
                        <Setter TargetName="ThumbBorder" Property="Background" Value="#E9DAFF"/>
                      </Trigger>
                    </ControlTemplate.Triggers>
                  </ControlTemplate>
                </Thumb.Template>
              </Thumb>
            </Track.Thumb>
            <Track.IncreaseRepeatButton>
              <RepeatButton Command="{x:Static ScrollBar.PageDownCommand}" Opacity="0" Focusable="False" IsTabStop="False"/>
            </Track.IncreaseRepeatButton>
          </Track>
        </Grid>
        <ControlTemplate.Triggers>
          <Trigger Property="Orientation" Value="Vertical">
            <Setter Property="Width" Value="6"/>
          </Trigger>
          <Trigger Property="Orientation" Value="Horizontal">
            <Setter Property="Height" Value="6"/>
          </Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate>
    </Setter.Value>
  </Setter>
</Style>
'@
$scrollBarDocument = [System.Xml.XmlDocument]::new()
$scrollBarDocument.LoadXml($scrollBarXaml)
$appResources = $appXml.SelectSingleNode("//*[local-name()='Application.Resources']")
if ($null -eq $appResources) { throw 'Không tìm thấy Application.Resources để tạo kiểu thanh cuộn.' }
[void]$appResources.AppendChild($appXml.ImportNode($scrollBarDocument.DocumentElement,$true))
foreach ($attribute in @($appXml.SelectNodes('//@*'))) {
    if ($attribute.LocalName -eq 'Background' -and $attribute.Value -eq '#FFFFFF') { $attribute.Value = '#1A1227' }
}
$appXml.Save((Resolve-Path $appPath))

$mainXml = [System.Xml.XmlDocument]::new(); $mainXml.PreserveWhitespace = $false; $mainXml.Load((Resolve-Path $mainPath))
# Use one fitted transparent image for both title-bar and sidebar branding.
$smallLogo = $mainXml.SelectSingleNode("//*[local-name()='Border' and @Width='19' and @Height='19']")
if ($null -ne $smallLogo) {
    $smallLogo.SetAttribute('Width','30'); $smallLogo.SetAttribute('Height','30')
    $smallLogo.SetAttribute('Background','Transparent'); $smallLogo.SetAttribute('BorderBrush','Transparent')
    $smallLogo.SetAttribute('BorderThickness','0'); $smallLogo.SetAttribute('CornerRadius','0')
    Set-LogoImage $mainXml $smallLogo '28' '28'
}
$largeLogo = $mainXml.SelectSingleNode("//*[local-name()='Border' and @Width='44' and @Height='44']")
if ($null -ne $largeLogo) {
    $largeLogo.SetAttribute('Width','52'); $largeLogo.SetAttribute('Height','52')
    $largeLogo.SetAttribute('Background','Transparent'); $largeLogo.SetAttribute('BorderBrush','Transparent')
    $largeLogo.SetAttribute('BorderThickness','0'); $largeLogo.SetAttribute('CornerRadius','0')
    Set-LogoImage $mainXml $largeLogo '50' '50'
    $sidebarHeaderGrid = $largeLogo.ParentNode
    $firstColumn = $sidebarHeaderGrid.SelectSingleNode("./*[local-name()='Grid.ColumnDefinitions']/*[local-name()='ColumnDefinition']")
    if ($null -eq $firstColumn) { throw 'Không tìm thấy cột logo trong tiêu đề menu.' }
    $firstColumn.SetAttribute('Width','62')
    $brandTitle = $sidebarHeaderGrid.SelectSingleNode("./*[local-name()='StackPanel' and @Grid.Column='1']")
    if ($null -ne $brandTitle) { $brandTitle.SetAttribute('Margin','8,0,0,0') }
    $sidebarHeader = $sidebarHeaderGrid.ParentNode
    if ($null -ne $sidebarHeader -and $sidebarHeader.LocalName -eq 'StackPanel') {
        $sidebarHeader.SetAttribute('Margin','2,0,0,18')
    }
}

# Make the full sidebar navigation a real vertical ScrollViewer and route wheel input to it.
$navStack = $mainXml.SelectSingleNode("//*[local-name()='StackPanel' and @*[local-name()='Name']='NavItems']")
if ($null -eq $navStack) { throw 'Không tìm thấy NavItems để bọc bằng ScrollViewer.' }
if ($null -eq $navStack.ParentNode -or $navStack.ParentNode.LocalName -eq 'ScrollViewer') {
    throw 'NavItems đã nằm trong cấu trúc cuộn hoặc không có parent hợp lệ.'
}
$navParent = $navStack.ParentNode
$ns = $mainXml.DocumentElement.NamespaceURI
$navScroll = $mainXml.CreateElement('ScrollViewer',$ns)
$navScroll.SetAttribute('Name','http://schemas.microsoft.com/winfx/2006/xaml','NavScrollViewer')
$navScroll.SetAttribute('Grid.Row','2')
$navScroll.SetAttribute('Margin','0,0,0,10')
$navScroll.SetAttribute('VerticalScrollBarVisibility','Auto')
$navScroll.SetAttribute('HorizontalScrollBarVisibility','Disabled')
$navScroll.SetAttribute('CanContentScroll','False')
$navScroll.SetAttribute('PanningMode','VerticalOnly')
$navScroll.SetAttribute('Focusable','True')
$navScroll.SetAttribute('AutomationProperties.AutomationId','NavScrollViewer')

$navParent.InsertBefore($navScroll,$navStack) | Out-Null
[void]$navParent.RemoveChild($navStack)
$navStack.RemoveAttribute('Grid.Row')
$navStack.SetAttribute('Margin','0')
[void]$navScroll.AppendChild($navStack)
$navAutomationIds = @{
    Dashboard = 'NavDashboard'
    Scan = 'NavScan'
    Security = 'NavSecurity'
    Advanced = 'NavAdvanced'
    Office = 'NavOffice'
    Quarantine = 'NavQuarantine'
    Activity = 'NavActivity'
    License = 'NavLicense'
    Help = 'NavHelp'
}
foreach ($tag in $navAutomationIds.Keys) {
    $navButton = $mainXml.SelectSingleNode("//*[local-name()='Button' and @Tag='$tag']")
    if ($null -ne $navButton) { $navButton.SetAttribute('AutomationProperties.AutomationId',$navAutomationIds[$tag]) }
}

# Compact the duplicated Defender engine card so more navigation fits without scrolling.
$engineCard = $mainXml.SelectSingleNode("//*[local-name()='Border' and .//*[local-name()='TextBlock' and @Text='ENGINE QUÉT']]")
if ($null -ne $engineCard) {
    $engineCard.SetAttribute('Padding','9,6')
    $engineCard.SetAttribute('Margin','0,4,0,6')
    $engineCard.SetAttribute('CornerRadius','9')
    $engineDescription = $engineCard.SelectSingleNode(".//*[local-name()='TextBlock' and @Text='Tận dụng engine bảo vệ có sẵn trong Windows.']")
    if ($null -ne $engineDescription -and $null -ne $engineDescription.ParentNode) {
        [void]$engineDescription.ParentNode.RemoveChild($engineDescription)
    }
}

# Correct two dark-on-dark labels found in the shipped scan/sidebar screen.
foreach ($label in @($mainXml.SelectNodes("//*[local-name()='TextBlock' and @Text='Microsoft Defender']"))) {
    $label.SetAttribute('Foreground','#F2EBFF')
}
$elapsedLabel = $mainXml.SelectSingleNode("//*[local-name()='TextBlock' and @*[local-name()='Name']='ScanElapsedText']")
if ($null -ne $elapsedLabel) { $elapsedLabel.SetAttribute('Foreground','#DCC4FF') }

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
$mainText = $mainText.Replace('KHÁNG SINH VIRUS 4.4.0',"KHÁNG SINH VIRUS $Version")
$mainText = $mainText.Replace('KHÁNG SINH VIRUS 4.4.1',"KHÁNG SINH VIRUS $Version")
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
# Run Defender's true Full Scan, then recursively inspect Office packages across all ready local drives.
$fullScanReplacement = @'
    private async void FullScan_Click(object sender, RoutedEventArgs e)
    {
        ShowPage("Dashboard");
        await RunFullSystemScanAsync();
    }
'@
$code = [regex]::Replace($code,'(?s)    private async void FullScan_Click\(object sender, RoutedEventArgs e\)\s*\{.*?\r?\n    \}',$fullScanReplacement,1)

$wholeScanMethod = @'
    private static string[] GetWholeMachineScanRoots()
    {
        var roots = new List<string>();
        foreach (var drive in DriveInfo.GetDrives())
        {
            try
            {
                if (!drive.IsReady || drive.DriveType is not (DriveType.Fixed or DriveType.Removable)) continue;
                roots.Add(drive.RootDirectory.FullName);
            }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
        }
        return roots.Distinct(StringComparer.OrdinalIgnoreCase).ToArray();
    }

    private static int ReadOfficeSummaryInt(object? summary, string propertyName)
    {
        var property = summary?.GetType().GetProperty(propertyName,
            System.Reflection.BindingFlags.Public |
            System.Reflection.BindingFlags.Instance |
            System.Reflection.BindingFlags.IgnoreCase);
        return property is null ? 0 : Convert.ToInt32(property.GetValue(summary) ?? 0);
    }

    private static bool ReadOfficeSummaryBool(object? summary, string propertyName)
    {
        var property = summary?.GetType().GetProperty(propertyName,
            System.Reflection.BindingFlags.Public |
            System.Reflection.BindingFlags.Instance |
            System.Reflection.BindingFlags.IgnoreCase);
        return property is not null && Convert.ToBoolean(property.GetValue(summary) ?? false);
    }

    private async Task RunFullSystemScanAsync()
    {
        if (_scanCts is not null) return;
        var roots = GetWholeMachineScanRoots();
        if (roots.Length == 0)
        {
            DuyDialogWindow.Show(this, "Không tìm thấy ổ đĩa cố định hoặc ổ tháo rời đang sẵn sàng để quét.",
                "Không có ổ đĩa để quét", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }

        const string scanType = "Quét toàn máy · virus + macro";
        var confirmation =
            "KHÁNG SINH VIRUS sẽ thực hiện hai bước:" + Environment.NewLine +
            "1. Microsoft Defender Full Scan quét mã độc theo chính sách bảo vệ Windows." + Environment.NewLine +
            "2. Office Engine duyệt tài liệu Word, Excel và PowerPoint để nhận diện VBA, XLM, ActiveX và OLE." +
            Environment.NewLine + Environment.NewLine +
            "Macro được phát hiện không đồng nghĩa tài liệu bị nhiễm virus. Sau khi quét, bạn sẽ được hỏi có muốn tạo bản Office đã gỡ macro được hỗ trợ hay không. Tệp gốc chỉ bị xóa khi bản sạch mở lại và xác minh thành công; XLM, OLE và tệp lỗi được giữ nguyên." +
            Environment.NewLine + Environment.NewLine +
            "Ổ đĩa: " + string.Join(", ", roots) +
            Environment.NewLine + "Giới hạn duyệt Office: 250.000 tệp. Tác vụ có thể kéo dài và sử dụng CPU/ổ đĩa. Tiếp tục?";
        if (!await ConfirmScanAsync(confirmation)) return;

        SetBusy(true, "Đang quét toàn máy…", true);
        _scanCts = new CancellationTokenSource();
        var token = _scanCts.Token;
        var startedAt = DateTimeOffset.UtcNow;
        StartScanClock(scanType, roots);
        _scanResultRows.Clear();
        _officeResults.Clear();

        var defenderItems = new List<DefenderItemResult>();
        DefenderScanReport? defenderReport = null;
        string? defenderError = null;
        OfficeEngineResponse? officeResponse = null;
        string? officeError = null;
        var finalStatus = "Sẵn sàng";

        try
        {
            AddLog("Bắt đầu Microsoft Defender Full Scan trên toàn máy.");
            try
            {
                defenderReport = await _defender.RunFullScanAsync(
                    new Progress<ScanUpdate>(UpdateProgress), token);
                defenderItems.AddRange(defenderReport.Items);
                foreach (var item in defenderReport.Items)
                    _scanResultRows.Add("MICROSOFT DEFENDER · " + item.Target + Environment.NewLine + item.Verdict +
                        (string.IsNullOrWhiteSpace(item.Output) ? "" : Environment.NewLine + TrimOutput(item.Output)));
                AddLog("Microsoft Defender Full Scan đã kết thúc. Mã thoát không thay thế Protection History.");
            }
            catch (OperationCanceledException) { throw; }
            catch (Exception ex)
            {
                defenderError = ex.Message;
                AddLog("Defender Full Scan không hoàn tất: " + ex.Message + ". Vẫn tiếp tục kiểm tra cấu trúc Office.");
            }

            token.ThrowIfCancellationRequested();
            DashboardStatus.Text = ScanStatus.Text = "Đang duyệt tài liệu Office trên các ổ đĩa…";
            DashboardProgress.IsIndeterminate = ScanProgress.IsIndeterminate = true;
            DashboardProgressText.Text = ScanProgressText.Text = "Office Engine đang tìm Word, Excel và PowerPoint";
            AddLog("Bắt đầu duyệt tài liệu Office trên " + roots.Length + " ổ đĩa.");
            var officeProgress = new Progress<string>(message =>
            {
                DashboardStatus.Text = ScanStatus.Text = message;
                DashboardProgressText.Text = ScanProgressText.Text = message;
                ScanTargetText.Text = message;
                AddLog(message);
            });
            try
            {
                officeResponse = await _officeEngine.RunAsync("scan", Array.Empty<string>(), roots,
                    officeProgress, token, maxFiles: 250000);
                foreach (var item in officeResponse.Items) _officeResults.Add(item);
                UpdateOfficeSummary(officeResponse);

                foreach (var item in officeResponse.Items
                    .Where(x => x.NeedsClean || x.Legacy || !string.IsNullOrWhiteSpace(x.Err))
                    .Take(250))
                    _scanResultRows.Add("OFFICE · " + item.Path + Environment.NewLine + item.StatusText);

                var scanSummary = officeResponse.Summary;
                AddLog($"Office Engine đã duyệt {scanSummary?.FilesVisited ?? 0:N0} tệp; {scanSummary?.OfficeFiles ?? 0:N0} tài liệu Office; VBA {scanSummary?.VBAFiles ?? 0}; XLM {scanSummary?.XLMFiles ?? 0}; ActiveX {scanSummary?.ActiveXFiles ?? 0}; OLE {scanSummary?.OLEFiles ?? 0}.");
                if (scanSummary?.LimitReached == true)
                    AddLog("Đã đạt giới hạn 250.000 tệp; có thể còn tài liệu chưa được duyệt.");
            }
            catch (OperationCanceledException) { throw; }
            catch (Exception ex)
            {
                officeError = ex.Message;
                AddLog("Office Engine không hoàn tất lượt duyệt: " + ex.Message);
            }

            await RefreshThreatDetectionsAsync();
            var activeThreats = _lastThreatSnapshot?.Detections
                .Count(x => x.IsActive == true || x.ActionSuccess == false);
            var threatText = _lastThreatSnapshot?.DefenderAvailable == true
                ? $"Defender ghi nhận {activeThreats ?? 0} mục đang hoạt động/chưa xác nhận xử lý."
                : "Không đọc được Protection History; hãy kiểm tra trực tiếp trong Windows Security.";

            if (officeResponse is not null)
            {
                var eligible = officeResponse.Items
                    .Where(x => x.NeedsClean && !x.Legacy && string.IsNullOrWhiteSpace(x.Err))
                    .ToArray();
                var scanSummary = officeResponse.Summary;
                var filesVisited = ReadOfficeSummaryInt(scanSummary, "FilesVisited");
                var officeFiles = ReadOfficeSummaryInt(scanSummary, "OfficeFiles");
                var vbaFiles = ReadOfficeSummaryInt(scanSummary, "VbaFiles");
                var xlmFiles = ReadOfficeSummaryInt(scanSummary, "XlmFiles");
                var activeXFiles = ReadOfficeSummaryInt(scanSummary, "ActiveXFiles");
                var oleFiles = ReadOfficeSummaryInt(scanSummary, "OleFiles");
                var readErrors = ReadOfficeSummaryInt(scanSummary, "ReadErrors");
                var limitReached = ReadOfficeSummaryBool(scanSummary, "LimitReached");
                var manualReview = officeResponse.Items.Count(x => x.Legacy || !string.IsNullOrWhiteSpace(x.Err)) + xlmFiles + oleFiles;
                var coverage = limitReached
                    ? "Đã chạm giới hạn 250.000 tệp; kết quả có thể chưa bao phủ toàn bộ ổ đĩa."
                    : "Đã duyệt hết các đường dẫn có thể truy cập trong phạm vi.";
                var mainSummary =
                    $"Defender: {(defenderReport is null ? "không hoàn tất" : "đã kết thúc lệnh Full Scan")}. {threatText}" +
                    Environment.NewLine + $"Office: {filesVisited:N0} tệp đã duyệt · {officeFiles:N0} tài liệu Office · VBA {vbaFiles:N0} · XLM {xlmFiles:N0} · ActiveX {activeXFiles:N0} · OLE {oleFiles:N0}." +
                    Environment.NewLine + $"Đủ điều kiện làm sạch: {eligible.Length} · Cần xem riêng/không hỗ trợ: {manualReview} · Lỗi đọc: {readErrors:N0}." +
                    Environment.NewLine + coverage +
                    (defenderError is null ? "" : Environment.NewLine + "Lỗi Defender: " + defenderError) +
                    (officeError is null ? "" : Environment.NewLine + "Lỗi Office Engine: " + officeError);
                DashboardStatus.Text = ScanStatus.Text = "Đã hoàn tất quét toàn máy";
                DashboardProgress.IsIndeterminate = ScanProgress.IsIndeterminate = false;
                DashboardProgress.Value = ScanProgress.Value = 100;
                DashboardProgressText.Text = ScanProgressText.Text = mainSummary;
                AddLog(mainSummary);

                if (eligible.Length > 0)
                {
                    var examples = string.Join(Environment.NewLine, eligible.Take(8).Select(x => "• " + Path.GetFileName(x.Path)));
                    var prompt = mainSummary + Environment.NewLine + Environment.NewLine +
                        $"Có {eligible.Length} tài liệu chứa thành phần macro/ActiveX được hỗ trợ để tạo bản Office sạch." +
                        Environment.NewLine + examples +
                        (eligible.Length > 8 ? Environment.NewLine + $"… và {eligible.Length - 8} tài liệu khác." : "") +
                        Environment.NewLine + Environment.NewLine +
                        "Macro hợp lệ cũng sẽ bị gỡ và có thể làm mất tính năng tự động. Chương trình tạo bản mới, mở lại để xác minh, rồi chỉ xóa bản gốc VBA khi xác minh đạt và dấu vân tay không đổi. Tệp có XLM/OLE, định dạng cũ hoặc lỗi sẽ được giữ nguyên." +
                        Environment.NewLine + Environment.NewLine + "Bạn có muốn làm sạch các tài liệu đủ điều kiện ngay bây giờ?";
                    var answer = DuyDialogWindow.Show(this, prompt,
                        "KHÁNG SINH VIRUS · Xác nhận làm sạch Office",
                        MessageBoxButton.YesNo, MessageBoxImage.Warning);
                    if (answer == MessageBoxResult.Yes)
                    {
                        DashboardStatus.Text = ScanStatus.Text = "Đang tạo và xác minh bản Office sạch…";
                        DashboardProgress.IsIndeterminate = ScanProgress.IsIndeterminate = true;
                        var cleanProgress = new Progress<string>(message =>
                        {
                            DashboardStatus.Text = ScanStatus.Text = message;
                            DashboardProgressText.Text = ScanProgressText.Text = message;
                            AddLog(message);
                        });
                        var cleanResponse = await _officeEngine.RunAsync("clean-batch",
                            eligible.Select(x => x.Path).ToArray(), Array.Empty<string>(),
                            cleanProgress, token, maxFiles: Math.Max(50000, eligible.Length + 10));
                        _officeResults.Clear();
                        foreach (var item in cleanResponse.Items) _officeResults.Add(item);
                        UpdateOfficeSummary(cleanResponse);
                        var clean = cleanResponse.CleanSummary;
                        var cleanText = clean is null
                            ? cleanResponse.Message ?? "Không có tổng kết làm sạch."
                            : $"Tài liệu ứng viên: {clean.Candidates}" + Environment.NewLine +
                              $"Bản sạch đã tạo: {clean.Cleaned}" + Environment.NewLine +
                              $"Tệp gốc đã xóa sau xác minh: {clean.OriginalsDeleted}" + Environment.NewLine +
                              $"Tệp gốc được giữ lại: {clean.OriginalsRetained}" + Environment.NewLine +
                              $"Bỏ qua XLM: {clean.SkippedXLM} · OLE: {clean.SkippedOLE} · Không hỗ trợ: {clean.SkippedUnsupported}" + Environment.NewLine +
                              $"Thất bại: {clean.Failed} · Cảnh báo: {clean.Warnings}";
                        AddLog("Kết thúc làm sạch Office: " + cleanText.Replace(Environment.NewLine, " · "));
                        DuyDialogWindow.Show(this, cleanText + Environment.NewLine + Environment.NewLine +
                            "Bản gốc chỉ bị xóa khi bản sạch được mở lại và xác minh đạt. Tệp chưa thành công được giữ nguyên.",
                            "KHÁNG SINH VIRUS · Kết quả làm sạch",
                            MessageBoxButton.OK,
                            clean is not null && clean.Failed == 0 ? MessageBoxImage.Information : MessageBoxImage.Warning);
                    }
                    else
                    {
                        DuyDialogWindow.Show(this, "Bạn đã chọn chưa làm sạch. Tất cả tài liệu gốc được giữ nguyên.",
                            "Đã giữ nguyên tài liệu", MessageBoxButton.OK, MessageBoxImage.Information);
                    }
                }
                else
                {
                    DuyDialogWindow.Show(this, mainSummary + Environment.NewLine + Environment.NewLine +
                        "Không có tài liệu nào đủ điều kiện tự động tạo bản sạch. Tệp XLM, OLE, định dạng Office cũ và tệp lỗi vẫn được giữ nguyên để kiểm tra riêng.",
                        "KHÁNG SINH VIRUS · Kết quả quét toàn máy",
                        MessageBoxButton.OK,
                        officeError is null && defenderError is null ? MessageBoxImage.Information : MessageBoxImage.Warning);
                }

                finalStatus = "Hoàn tất · quét virus và macro toàn máy";
                await SaveScanHistoryAsync(startedAt, scanType,
                    defenderError is null && officeError is null ? "Hoàn tất" : "Cần xem lại",
                    DateTimeOffset.UtcNow - startedAt, defenderItems, roots, mainSummary);
            }
            else
            {
                finalStatus = "Quét Office thất bại";
                var message = (defenderReport is null ? "Defender: " + defenderError : "Defender đã chạy.") +
                    Environment.NewLine + "Office Engine: " + (officeError ?? "không có kết quả.");
                DuyDialogWindow.Show(this, message, "Quét toàn máy chưa hoàn tất",
                    MessageBoxButton.OK, MessageBoxImage.Warning);
                await SaveScanHistoryAsync(startedAt, scanType, "Lỗi",
                    DateTimeOffset.UtcNow - startedAt, defenderItems, roots, message);
            }
        }
        catch (OperationCanceledException)
        {
            finalStatus = "Đã hủy tác vụ";
            const string message = "Đã hủy lượt quét toàn máy. Thao tác làm sạch chưa được xác nhận sẽ không chạy.";
            _scanResultRows.Add(message);
            AddLog(message);
            await SaveScanHistoryAsync(startedAt, scanType, "Đã hủy",
                DateTimeOffset.UtcNow - startedAt, defenderItems, roots, message);
        }
        catch (Exception ex)
        {
            finalStatus = "Tác vụ thất bại";
            var message = "Quét toàn máy thất bại: " + ex.Message;
            _scanResultRows.Add(message);
            AddLog(message);
            DuyDialogWindow.Show(this, message, "Không thể quét toàn máy",
                MessageBoxButton.OK, MessageBoxImage.Warning);
            await SaveScanHistoryAsync(startedAt, scanType, "Lỗi",
                DateTimeOffset.UtcNow - startedAt, defenderItems, roots, message);
        }
        finally
        {
            FinishScan(finalStatus);
            await RefreshScanHistoryAsync();
        }
    }

'@
$selectedMarker = '    private async void SelectedScan_Click(object sender, RoutedEventArgs e)'
if (-not $code.Contains($selectedMarker)) { throw 'Không tìm thấy SelectedScan_Click để tích hợp quét toàn máy.' }
if (-not $code.Contains('private async Task RunFullSystemScanAsync(')) {
    $code = $code.Replace($selectedMarker,$wholeScanMethod + $selectedMarker)
}


if (-not $code.Contains('using System.Windows.Input;')) {
    $code = $code.Replace('using System.Windows.Media;','using System.Windows.Media;' + [Environment]::NewLine + 'using System.Windows.Input;')
}
if (-not $code.Contains('using System.Windows.Media.Animation;')) {
    $code = $code.Replace('using System.Windows.Media;','using System.Windows.Media;' + [Environment]::NewLine + 'using System.Windows.Media.Animation;')
}


$code = $code.Replace('    private readonly AppUsageService _appUsageService = AppUsageService.Shared;' + [Environment]::NewLine,'')
$code = [regex]::Replace($code,'(?m)^\s*private bool _usageTrackingHooked;\s*\r?\n','')
$code = $code.Replace('        StartUsageTracking();' + [Environment]::NewLine,'')
$code = [regex]::Replace($code,'(?s)\r?\n    private void StartUsageTracking\(\)\s*\{.*?\r?\n    \}\r?\n',[Environment]::NewLine)
$code = [regex]::Replace($code,'(?m)^\s*private void OpenPcCenter_Click\(object sender, RoutedEventArgs e\)\s*=>\s*OpenPcCenterInline_Click\(sender, e\);\s*\r?\n','')
$code = [regex]::Replace($code,'(?m)^\s*private void OpenAiDefense_Click\(object sender, RoutedEventArgs e\)\s*=>\s*OpenAiDefenseInline_Click\(sender, e\);\s*\r?\n','')
$code = $code.Replace('KHÁNG SINH VIRUS 4.3.1 đã khởi động.',"KHÁNG SINH VIRUS $Version đã khởi động.")
$code = $code.Replace('KHÁNG SINH VIRUS 4.4.0 đã khởi động.',"KHÁNG SINH VIRUS $Version đã khởi động.")
$code = $code.Replace('KHÁNG SINH VIRUS 4.4.1 đã khởi động.',"KHÁNG SINH VIRUS $Version đã khởi động.")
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

$wheelHandler = @'
    private void RouteNavigationMouseWheel(object sender, MouseWheelEventArgs e)
    {
        // Capture handled preview events at the window level, but only while the pointer is over the sidebar menu.
        if (NavScrollViewer is null || !NavScrollViewer.IsMouseOver) return;
        e.Handled = true;

        var scrollableHeight = NavScrollViewer.ScrollableHeight;
        if (scrollableHeight <= 0) return;

        var wheelLines = SystemParameters.WheelScrollLines;
        if (wheelLines <= 0) wheelLines = 3;
        wheelLines = Math.Min(wheelLines, 8);
        var notches = e.Delta / 120.0;
        var distance = notches * wheelLines * 30.0;
        var nextOffset = Math.Clamp(
            NavScrollViewer.VerticalOffset - distance,
            0.0,
            scrollableHeight);
        NavScrollViewer.ScrollToVerticalOffset(nextOffset);
    }

'@
$bottomNavMarker = '    private void BottomNav_Click(object sender, RoutedEventArgs e)'
if (-not $code.Contains($bottomNavMarker)) { throw 'Không tìm thấy BottomNav_Click để gắn cuộn menu.' }

# Remove the old control-level handler; the window-level hook also receives already-handled preview events.
$code = [regex]::Replace($code,'(?s)\s*private void NavScrollViewer_PreviewMouseWheel\(object sender, MouseWheelEventArgs e\)\s*\{.*?\r?\n    \}\s*',[Environment]::NewLine)
if (-not $code.Contains('private void RouteNavigationMouseWheel(')) {
    $code = $code.Replace($bottomNavMarker,$wheelHandler + $bottomNavMarker)
}
$initializeMarker = '        InitializeComponent();'
if (-not $code.Contains('AddHandler(UIElement.PreviewMouseWheelEvent, new MouseWheelEventHandler(RouteNavigationMouseWheel), true);')) {
    if (-not $code.Contains($initializeMarker)) { throw 'Không tìm thấy InitializeComponent để gắn wheel handler.' }
    $code = $code.Replace($initializeMarker,
        $initializeMarker + [Environment]::NewLine +
        '        AddHandler(UIElement.PreviewMouseWheelEvent, new MouseWheelEventHandler(RouteNavigationMouseWheel), true);')
}


# Keep every scan visible on the dashboard hero so the shield animation remains in view.
$firstScanPage = $code.IndexOf('ShowPage("Scan");')
if ($firstScanPage -ge 0) {
    $code = $code.Remove($firstScanPage,'ShowPage("Scan");'.Length).Insert($firstScanPage,'ShowPage("Dashboard");')
}
$code = [regex]::Replace($code,'(?s)(private async void QuickScan_Click\(object sender, RoutedEventArgs e\)\s*\{.*?)ShowPage\("Scan"\);',
    '$1ShowPage("Dashboard");',1)
$targetsAnchor = 'var targets = _scanTargets.ToArray();' + [Environment]::NewLine + '        await RunScanWithHistoryAsync('
if ($code.Contains($targetsAnchor)) {
    $code = $code.Replace($targetsAnchor,
        'var targets = _scanTargets.ToArray();' + [Environment]::NewLine +
        '        ShowPage("Dashboard");' + [Environment]::NewLine +
        '        await RunScanWithHistoryAsync(')
}

$shieldMotionMethods = @'
    private void UpdateShieldMotion(bool scanning)
    {
        if (ShieldOrbitOuterTransform is null || ShieldOrbitInnerTransform is null ||
            ShieldCorePulseTransform is null || ShieldGlyphTiltTransform is null) return;

        var outerSeconds = scanning ? 3.2 : 18.0;
        var innerSeconds = scanning ? 4.6 : 24.0;
        var pulseSeconds = scanning ? 1.15 : 3.0;
        var flipSeconds = scanning ? 1.45 : 4.2;

        ShieldOrbitOuterTransform.BeginAnimation(RotateTransform.AngleProperty,
            new DoubleAnimation(0, 360, TimeSpan.FromSeconds(outerSeconds))
            { RepeatBehavior = RepeatBehavior.Forever });
        ShieldOrbitInnerTransform.BeginAnimation(RotateTransform.AngleProperty,
            new DoubleAnimation(360, 0, TimeSpan.FromSeconds(innerSeconds))
            { RepeatBehavior = RepeatBehavior.Forever });
        ShieldCorePulseTransform.BeginAnimation(ScaleTransform.ScaleYProperty,
            new DoubleAnimation(0.86, 1.04, TimeSpan.FromSeconds(pulseSeconds))
            { AutoReverse = true, RepeatBehavior = RepeatBehavior.Forever,
              EasingFunction = new SineEase { EasingMode = EasingMode.EaseInOut } });
        ShieldGlyphTiltTransform.BeginAnimation(ScaleTransform.ScaleYProperty,
            new DoubleAnimation(0.58, 1.0, TimeSpan.FromSeconds(flipSeconds))
            { AutoReverse = true, RepeatBehavior = RepeatBehavior.Forever,
              EasingFunction = new SineEase { EasingMode = EasingMode.EaseInOut } });
    }

'@
if (-not $code.Contains('private void UpdateShieldMotion(bool scanning)')) {
    $code = $code.Replace($bottomNavMarker,$shieldMotionMethods + $bottomNavMarker)
}
$initializeMarker = '        InitializeComponent();'
if (-not $code.Contains('UpdateShieldMotion(false);')) {
    $code = $code.Replace($initializeMarker,
        $initializeMarker + [Environment]::NewLine + '        UpdateShieldMotion(false);')
}
$busyStatusMarker = '        ScanStatus.Text = DashboardStatus.Text = status;'
if (-not $code.Contains('UpdateShieldMotion(busy);')) {
    $code = $code.Replace($busyStatusMarker,
        '        UpdateShieldMotion(busy);' + [Environment]::NewLine + $busyStatusMarker)
}
$dashboardBusyMarker = '        ScanStartButton.IsEnabled = !busy;'
if (-not $code.Contains('DashboardCancelScanButton.Visibility = busy ? Visibility.Visible : Visibility.Collapsed;')) {
    $code = $code.Replace($dashboardBusyMarker,
        $dashboardBusyMarker + [Environment]::NewLine +
        '        foreach (var button in FindVisualChildren<Button>(DashboardPage)) button.IsEnabled = !busy;' + [Environment]::NewLine +
        '        DashboardCancelScanButton.Visibility = busy ? Visibility.Visible : Visibility.Collapsed;' + [Environment]::NewLine +
        '        DashboardCancelScanButton.IsEnabled = busy;')
}
$cancelBusyMarker = '        CancelScanButton.IsEnabled = false;'
if (-not $code.Contains('DashboardCancelScanButton.IsEnabled = false;')) {
    $code = $code.Replace($cancelBusyMarker,
        $cancelBusyMarker + [Environment]::NewLine + '        DashboardCancelScanButton.IsEnabled = false;')
}

$code = $code.Replace('MessageBox.Show(','DuyDialogWindow.Show(')
$code = $code.Replace('RED SHIELD','KHÁNG SINH VIRUS').Replace('Red Shield','KHÁNG SINH VIRUS')
$code = $code.Replace(
    'Quét toàn bộ hệ thống bằng Microsoft Defender. Quá trình có thể mất nhiều thời gian tùy dung lượng dữ liệu.',
    'Microsoft Defender Full Scan kết hợp Office Engine kiểm tra VBA/XLM/ActiveX/OLE trên các ổ đĩa đang sẵn sàng. Sau quét, chương trình hỏi trước khi tạo bản Office sạch.')
$code = $code.Replace(
    'Có thể chuyển sang Toàn bộ máy khi cần kiểm tra sâu hơn.',
    'Chọn Toàn máy · virus + macro để kiểm tra cả tài liệu Office.')


$dialogSource = @'
using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Effects;

namespace RedShield.Desktop;

internal static class DuyDialogWindow
{
    public static MessageBoxResult Show(Window owner, string message, string caption,
        MessageBoxButton buttons, MessageBoxImage image)
    {
        var dialog = new BrandedDialog(message, caption, buttons, image, owner);
        dialog.ShowDialog();
        return dialog.Result;
    }

    private sealed class BrandedDialog : Window
    {
        private readonly MessageBoxButton _buttons;
        public MessageBoxResult Result { get; private set; } = MessageBoxResult.None;

        public BrandedDialog(string message, string caption, MessageBoxButton buttons,
            MessageBoxImage image, Window owner)
        {
            _buttons = buttons;
            Owner = owner;
            Title = caption;
            Width = 560;
            MinWidth = 480;
            MaxWidth = 640;
            SizeToContent = SizeToContent.Height;
            MinHeight = 210;
            MaxHeight = 560;
            WindowStartupLocation = owner is null ? WindowStartupLocation.CenterScreen : WindowStartupLocation.CenterOwner;
            WindowStyle = WindowStyle.None;
            ResizeMode = ResizeMode.NoResize;
            AllowsTransparency = true;
            Background = Brushes.Transparent;
            ShowInTaskbar = false;
            FontFamily = new FontFamily("Segoe UI");
            FontSize = 13;
            Content = BuildContent(message, caption, image);
            KeyDown += (_, e) =>
            {
                if (e.Key != Key.Escape) return;
                Result = buttons switch
                {
                    MessageBoxButton.YesNoCancel or MessageBoxButton.OKCancel => MessageBoxResult.Cancel,
                    MessageBoxButton.YesNo => MessageBoxResult.No,
                    _ => MessageBoxResult.OK
                };
                Close();
            };
        }

        private UIElement BuildContent(string message, string caption, MessageBoxImage image)
        {
            var shell = new Border
            {
                Background = new LinearGradientBrush(Color.FromRgb(25, 16, 38), Color.FromRgb(15, 10, 23), 90),
                BorderBrush = Brush("#925DE0"),
                BorderThickness = new Thickness(1),
                CornerRadius = new CornerRadius(18),
                Padding = new Thickness(22),
                Effect = new DropShadowEffect
                {
                    Color = Color.FromRgb(145, 88, 226),
                    BlurRadius = 28,
                    ShadowDepth = 0,
                    Opacity = 0.28
                }
            };
            var layout = new Grid();
            layout.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            layout.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            layout.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });

            var header = new Grid { Margin = new Thickness(0, 0, 0, 16) };
            header.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            header.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            header.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            var badge = new Border
            {
                Width = 42,
                Height = 42,
                CornerRadius = new CornerRadius(13),
                Background = Brush("#302047"),
                BorderBrush = Brush("#A36BFF"),
                BorderThickness = new Thickness(1),
                Child = new TextBlock
                {
                    Text = ImageGlyph(image),
                    FontFamily = new FontFamily("Segoe UI Semibold"),
                    FontWeight = FontWeights.Bold,
                    FontSize = 22,
                    Foreground = Brush("#E6D4FF"),
                    HorizontalAlignment = HorizontalAlignment.Center,
                    VerticalAlignment = VerticalAlignment.Center
                }
            };
            header.Children.Add(badge);
            var title = new TextBlock
            {
                Text = caption,
                FontFamily = new FontFamily("Segoe UI Semibold"),
                FontSize = 15,
                FontWeight = FontWeights.SemiBold,
                Foreground = Brush("#F5EEFF"),
                VerticalAlignment = VerticalAlignment.Center,
                TextTrimming = TextTrimming.CharacterEllipsis,
                Margin = new Thickness(13, 0, 10, 0)
            };
            Grid.SetColumn(title, 1);
            header.Children.Add(title);
            var close = MakeButton("×", false);
            close.Width = 32;
            close.Height = 32;
            close.MinWidth = 32;
            close.FontSize = 20;
            close.Click += (_, _) =>
            {
                Result = _buttons switch
                {
                    MessageBoxButton.YesNoCancel or MessageBoxButton.OKCancel => MessageBoxResult.Cancel,
                    MessageBoxButton.YesNo => MessageBoxResult.No,
                    _ => MessageBoxResult.OK
                };
                Close();
            };
            Grid.SetColumn(close, 2);
            header.Children.Add(close);
            header.MouseLeftButtonDown += (_, e) =>
            {
                if (e.ButtonState == MouseButtonState.Pressed) DragMove();
            };
            Grid.SetRow(header, 0);
            layout.Children.Add(header);

            var messageText = new TextBlock
            {
                Text = message,
                FontFamily = new FontFamily("Segoe UI"),
                FontSize = 13,
                Foreground = Brush("#E4D9F2"),
                TextWrapping = TextWrapping.Wrap,
                LineHeight = 20
            };
            var messageScroll = new ScrollViewer
            {
                Content = messageText,
                MaxHeight = 300,
                VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
                HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled,
                Margin = new Thickness(2, 0, 4, 18)
            };
            Grid.SetRow(messageScroll, 1);
            layout.Children.Add(messageScroll);

            var footer = new StackPanel
            {
                Orientation = Orientation.Horizontal,
                HorizontalAlignment = HorizontalAlignment.Right
            };
            foreach (var choice in Choices(_buttons))
            {
                var primary = choice.Result == PrimaryResult(_buttons);
                var button = MakeButton(choice.Label, primary);
                button.MinWidth = 94;
                button.Height = 38;
                button.Margin = new Thickness(8, 0, 0, 0);
                button.Padding = new Thickness(16, 7, 16, 7);
                button.IsDefault = primary;
                button.Click += (_, _) =>
                {
                    Result = choice.Result;
                    DialogResult = choice.Result is MessageBoxResult.Yes or MessageBoxResult.OK;
                };
                footer.Children.Add(button);
            }
            Grid.SetRow(footer, 2);
            layout.Children.Add(footer);
            shell.Child = layout;
            return shell;
        }

        private static string ImageGlyph(MessageBoxImage image) => image switch
        {
            MessageBoxImage.Error or MessageBoxImage.Hand or MessageBoxImage.Stop => "×",
            MessageBoxImage.Warning or MessageBoxImage.Exclamation => "!",
            MessageBoxImage.Question => "?",
            _ => "D"
        };

        private static MessageBoxResult PrimaryResult(MessageBoxButton buttons) => buttons switch
        {
            MessageBoxButton.YesNo or MessageBoxButton.YesNoCancel => MessageBoxResult.Yes,
            _ => MessageBoxResult.OK
        };

        private static (string Label, MessageBoxResult Result)[] Choices(MessageBoxButton buttons) => buttons switch
        {
            MessageBoxButton.YesNo => new[] { ("Không", MessageBoxResult.No), ("Có, tiếp tục", MessageBoxResult.Yes) },
            MessageBoxButton.YesNoCancel => new[] { ("Hủy", MessageBoxResult.Cancel), ("Không", MessageBoxResult.No), ("Có, tiếp tục", MessageBoxResult.Yes) },
            MessageBoxButton.OKCancel => new[] { ("Hủy", MessageBoxResult.Cancel), ("Đã hiểu", MessageBoxResult.OK) },
            _ => new[] { ("Đã hiểu", MessageBoxResult.OK) }
        };

        private static SolidColorBrush Brush(string value) =>
            new((Color)ColorConverter.ConvertFromString(value));

        private static Button MakeButton(string text, bool primary)
        {
            var button = new Button
            {
                Content = text,
                MinWidth = 92,
                Height = 38,
                Padding = new Thickness(14, 7, 14, 7),
                FontFamily = new FontFamily("Segoe UI Semibold"),
                FontSize = 12,
                FontWeight = FontWeights.SemiBold,
                Foreground = Brush(primary ? "#FFFFFF" : "#E3D6F5"),
                Background = Brush(primary ? "#8249D5" : "#241832"),
                BorderBrush = Brush(primary ? "#B88CFF" : "#60427E"),
                BorderThickness = new Thickness(1),
                Cursor = Cursors.Hand,
                Template = ButtonTemplate()
            };
            button.MouseEnter += (_, _) => button.Background = Brush(primary ? "#9A63EA" : "#38234F");
            button.MouseLeave += (_, _) => button.Background = Brush(primary ? "#8249D5" : "#241832");
            return button;
        }

        private static ControlTemplate ButtonTemplate()
        {
            var template = new ControlTemplate(typeof(Button));
            var border = new FrameworkElementFactory(typeof(Border));
            border.SetValue(Border.BackgroundProperty, new TemplateBindingExtension(Control.BackgroundProperty));
            border.SetValue(Border.BorderBrushProperty, new TemplateBindingExtension(Control.BorderBrushProperty));
            border.SetValue(Border.BorderThicknessProperty, new TemplateBindingExtension(Control.BorderThicknessProperty));
            border.SetValue(Border.CornerRadiusProperty, new CornerRadius(10));
            border.SetValue(Border.PaddingProperty, new TemplateBindingExtension(Control.PaddingProperty));
            var presenter = new FrameworkElementFactory(typeof(ContentPresenter));
            presenter.SetValue(ContentPresenter.HorizontalAlignmentProperty, HorizontalAlignment.Center);
            presenter.SetValue(ContentPresenter.VerticalAlignmentProperty, VerticalAlignment.Center);
            presenter.SetValue(ContentPresenter.RecognizesAccessKeyProperty, true);
            border.AppendChild(presenter);
            template.VisualTree = border;
            return template;
        }
    }
}
'@
Set-Content -Path '.\Wpf\DuyDialogWindow.cs' -Value $dialogSource -Encoding utf8
Set-Content -Path $codePath -Value $code -Encoding utf8

$service = Get-Content -Raw $servicePath
# Allow the full-machine Office crawler to set a higher, bounded file limit.
$service = $service.Replace('CancellationToken cancellationToken = default)',
    'CancellationToken cancellationToken = default, int maxFiles = 50000)')
$service = $service.Replace('start.ArgumentList.Add("50000");',
    'start.ArgumentList.Add(maxFiles.ToString(System.Globalization.CultureInfo.InvariantCulture));')
$service = $service.Replace('RedShield.OfficeEngine.exe','KhangSinhVirus.OfficeEngine.exe')
$service = $service.Replace('RED SHIELD','KHÁNG SINH VIRUS').Replace('RedShield.OfficeEngine.exe','KhangSinhVirus.OfficeEngine.exe')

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
    $text = $text.Replace('4.3.1',$Version).Replace('4.4.0',$Version).Replace('4.4.1',$Version).Replace('4.4.2',$Version).Replace('4.4.3',$Version)
    Set-Content -Path $p -Value $text -Encoding utf8
}
$projectPath = '.\Wpf\RedShield.Desktop.csproj'
$project = Get-Content -Raw $projectPath
$project = $project.Replace('<AssemblyName>RedShield</AssemblyName>','<AssemblyName>KhangSinhVirus</AssemblyName>')
$project = $project.Replace('<Product>RED SHIELD</Product>','<Product>KHÁNG SINH VIRUS</Product>')
$project = $project.Replace('<AssemblyTitle>RED SHIELD</AssemblyTitle>','<AssemblyTitle>KHÁNG SINH VIRUS</AssemblyTitle>')
$project = $project.Replace('RedShield.OfficeEngine.exe','KhangSinhVirus.OfficeEngine.exe')
$project = $project.Replace('Red Shield — bảo vệ thiết bị và tài liệu Windows','KHÁNG SINH VIRUS — bảo vệ thiết bị và tài liệu Windows')

$svgResourceMarker = '<Resource Include="..\Assets\RedShield-D.svg" Link="Assets\RedShield-D.svg" />'
if (-not $project.Contains('Assets\DUY-Wordmark.png')) {
    if (-not $project.Contains($svgResourceMarker)) { throw 'Không tìm thấy resource marker để đưa wordmark DUY vào WPF.' }
    $project = $project.Replace($svgResourceMarker,
        $svgResourceMarker + [Environment]::NewLine +
        '    <Resource Include="Assets\DUY-Wordmark.png" />')
}
if ($project -match '<Version>[^<]+</Version>') {
    $project = [regex]::Replace($project,'<Version>[^<]+</Version>',"<Version>$Version</Version>",1)
}

[xml]$projectDocument = $project
$authorMetadata = $projectDocument.SelectSingleNode('/Project/PropertyGroup[@Label="RED SHIELD Author Metadata"]')
if ($null -ne $authorMetadata) {
    $titleNode = $authorMetadata.SelectSingleNode('./AssemblyTitle')
    $productNode = $authorMetadata.SelectSingleNode('./Product')
    if ($null -ne $titleNode) { $titleNode.InnerText = 'KHÁNG SINH VIRUS' }
    if ($null -ne $productNode) { $productNode.InnerText = 'KHÁNG SINH VIRUS' }
}
$project = $projectDocument.OuterXml
Set-Content -Path $projectPath -Value $project -Encoding utf8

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

# The desktop shortcut is deliberately named DUY (the product name remains in Programs and Apps).
$installerScript = '.\Installer\RedShield.iss'
$installerText = Get-Content -Raw $installerScript
$iconsMatch = [regex]::Match($installerText,'(?ms)(^\[Icons\]\s*\r?\n)(.*?)(?=^\[|\z)')
if (-not $iconsMatch.Success) { throw 'Không tìm thấy [Icons] trong Inno Setup script.' }
$iconSection = $iconsMatch.Groups[2].Value
$iconSection = [regex]::Replace($iconSection,'(?im)(Name:\s*"\{autodesktop\}\\)[^"]+(?=";\s*Filename:)','$1DUY')
if ($iconSection -notmatch '(?im)Name:\s*"\{autodesktop\}\\DUY"') {
    throw 'Không thể đổi tên shortcut Desktop thành DUY một cách an toàn.'
}
$installerText = $installerText.Substring(0,$iconsMatch.Groups[2].Index) + $iconSection + $installerText.Substring($iconsMatch.Groups[2].Index + $iconsMatch.Groups[2].Length)
$installerText = $installerText.Replace('#define AppName "RED SHIELD"','#define AppName "KHÁNG SINH VIRUS"')
$installerText = $installerText.Replace('#define AppExeName "RedShield.exe"','#define AppExeName "KhangSinhVirus.exe"')
$installerText = $installerText.Replace('RedShield.exe','KhangSinhVirus.exe')
$installerText = $installerText.Replace('RED SHIELD','KHÁNG SINH VIRUS')
$installerText = $installerText.Replace('Red Shield','KHÁNG SINH VIRUS')
$installerText = $installerText.Replace('OutputBaseFilename=RedShield_{#AppVersion}_Setup_x64','OutputBaseFilename=KhangSinhVirus_{#AppVersion}_Setup_x64')
if (-not $installerText.Contains('[InstallDelete]')) {
    $installDelete = '[InstallDelete]' + [Environment]::NewLine +
        'Type: files; Name: "{app}\RedShield.exe"' + [Environment]::NewLine +
        'Type: files; Name: "{app}\Tools\RedShield.OfficeEngine.exe"' + [Environment]::NewLine +
        'Type: files; Name: "{group}\RED SHIELD.lnk"' + [Environment]::NewLine + [Environment]::NewLine
    $installerText = $installerText.Replace('[Files]',$installDelete + '[Files]')
}
Set-Content -Path $installerScript -Value $installerText -Encoding utf8

# Product identity: no legacy Red Shield title survives in the window caption or visible labels.
$mainXml.DocumentElement.SetAttribute('Title',"KHÁNG SINH VIRUS $Version")
foreach ($attribute in @($mainXml.SelectNodes('//@Text'))) {
    $attribute.Value = $attribute.Value.Replace('RED SHIELD','KHÁNG SINH VIRUS').Replace('Red Shield','KHÁNG SINH VIRUS').Replace('Red shield','KHÁNG SINH VIRUS')
}
$fullScanOption = $mainXml.SelectSingleNode("//*[local-name()='RadioButton' and @*[local-name()='Name']='ScanFullOption']")
if ($null -ne $fullScanOption) {
    $fullScanOption.SetAttribute('AutomationProperties.AutomationId','FullSystemScanOption')
    $optionTitle = $fullScanOption.SelectSingleNode(".//*[local-name()='TextBlock'][1]")
    $optionDescription = $fullScanOption.SelectSingleNode(".//*[local-name()='TextBlock'][2]")
    if ($null -ne $optionTitle) { $optionTitle.SetAttribute('Text','Toàn máy · virus + macro') }
    if ($null -ne $optionDescription) { $optionDescription.SetAttribute('Text','Microsoft Defender quét toàn hệ thống; Office Engine duyệt tài liệu trên các ổ đĩa.') }
}
$scanStartButton = $mainXml.SelectSingleNode("//*[local-name()='Button' and @*[local-name()='Name']='ScanStartButton']")
if ($null -ne $scanStartButton) { $scanStartButton.SetAttribute('AutomationProperties.AutomationId','ScanStartButton') }

# Animate the dashboard shield as a 3D-inspired rotating orbit, with a vertical flip on the shield core.
$heroShield = $mainXml.SelectSingleNode("//*[local-name()='Grid' and @Width='190' and @Height='190' and .//*[local-name()='Path' and starts-with(@Data,'M58,13')]]")
if ($null -eq $heroShield) { throw 'Không tìm thấy vùng khiên bảo vệ 190x190 để gắn hiệu ứng chuyển động.' }
function Add-DuyRenderTransform([System.Xml.XmlDocument]$Xml,[System.Xml.XmlNode]$Node,[string]$TransformType,[string]$TransformName,[hashtable]$Attributes) {
    $ns = $Xml.DocumentElement.NamespaceURI
    $xns = 'http://schemas.microsoft.com/winfx/2006/xaml'
    $Node.SetAttribute('RenderTransformOrigin','0.5,0.5')
    $property = $Xml.CreateElement($Node.LocalName + '.RenderTransform',$ns)
    $transform = $Xml.CreateElement($TransformType,$ns)
    $transform.SetAttribute('Name',$xns,$TransformName)
    foreach ($key in $Attributes.Keys) { $transform.SetAttribute([string]$key,[string]$Attributes[$key]) }
    [void]$property.AppendChild($transform)
    [void]$Node.AppendChild($property)
}
$outerOrbit = $heroShield.SelectSingleNode("./*[local-name()='Ellipse' and @Width='186']")
$innerOrbit = $heroShield.SelectSingleNode("./*[local-name()='Ellipse' and @Width='160']")
$coreRing = $heroShield.SelectSingleNode("./*[local-name()='Ellipse' and @Width='138']")
$shieldGlyph = $heroShield.SelectSingleNode("./*[local-name()='Path' and starts-with(@Data,'M58,13')]")
if ($null -eq $outerOrbit -or $null -eq $innerOrbit -or $null -eq $coreRing -or $null -eq $shieldGlyph) {
    throw 'Thiếu vòng quỹ đạo hoặc hình khiên trong vùng chuyển động.'
}
Add-DuyRenderTransform $mainXml $outerOrbit 'RotateTransform' 'ShieldOrbitOuterTransform' @{ CenterX='93'; CenterY='93'; Angle='0' }
Add-DuyRenderTransform $mainXml $innerOrbit 'RotateTransform' 'ShieldOrbitInnerTransform' @{ CenterX='80'; CenterY='80'; Angle='0' }
Add-DuyRenderTransform $mainXml $coreRing 'ScaleTransform' 'ShieldCorePulseTransform' @{ ScaleX='1'; ScaleY='1' }
Add-DuyRenderTransform $mainXml $shieldGlyph 'ScaleTransform' 'ShieldGlyphTiltTransform' @{ ScaleX='1'; ScaleY='1'; CenterX='27'; CenterY='29' }

# Add a dashboard cancel control so a full-machine scan can be stopped while the animated shield is visible.
if ($null -eq $mainXml.SelectSingleNode("//*[local-name()='Button' and @*[local-name()='Name']='DashboardCancelScanButton']")) {
    $dashboardProgress = $mainXml.SelectSingleNode("//*[local-name()='TextBlock' and @*[local-name()='Name']='DashboardProgressText']")
    if ($null -eq $dashboardProgress) { throw 'Không tìm thấy DashboardProgressText để gắn nút Hủy quét.' }
    $statusStack = $dashboardProgress.ParentNode
    $cancel = $mainXml.CreateElement('Button',$mainXml.DocumentElement.NamespaceURI)
    $cancel.SetAttribute('Name','http://schemas.microsoft.com/winfx/2006/xaml','DashboardCancelScanButton')
    $cancel.SetAttribute('AutomationProperties.AutomationId','DashboardCancelScanButton')
    $cancel.SetAttribute('Style','{StaticResource SecondaryButton}')
    $cancel.SetAttribute('Content','Hủy quét')
    $cancel.SetAttribute('Click','CancelScan_Click')
    $cancel.SetAttribute('Visibility','Collapsed')
    $cancel.SetAttribute('IsEnabled','False')
    $cancel.SetAttribute('HorizontalAlignment','Left')
    $cancel.SetAttribute('Margin','0,10,0,0')
    [void]$statusStack.AppendChild($cancel)
}

# The full-system radio option is a combined Defender + Office document scan.
$fullOption = $mainXml.SelectSingleNode("//*[local-name()='RadioButton' and @*[local-name()='Name']='ScanFullOption']")
if ($null -ne $fullOption) {
    $fullOption.SetAttribute('AutomationProperties.AutomationId','FullSystemScanOption')
    $fullTitle = $fullOption.SelectSingleNode(".//*[local-name()='TextBlock'][1]")
    $fullDescription = $fullOption.SelectSingleNode(".//*[local-name()='TextBlock'][2]")
    if ($null -ne $fullTitle) { $fullTitle.SetAttribute('Text','Toàn máy · virus + macro') }
    if ($null -ne $fullDescription) { $fullDescription.SetAttribute('Text','Microsoft Defender quét virus; Office Engine duyệt tài liệu trên các ổ đĩa.') }
}
$scanStart = $mainXml.SelectSingleNode("//*[local-name()='Button' and @*[local-name()='Name']='ScanStartButton']")
if ($null -ne $scanStart) { $scanStart.SetAttribute('AutomationProperties.AutomationId','ScanStartButton') }

# Animate the shield as two counter-rotating orbits plus a vertical-axis shield flip.
$heroShield = $mainXml.SelectSingleNode("//*[local-name()='Grid' and @Width='190' and @Height='190' and .//*[local-name()='Path' and starts-with(@Data,'M58,13')]]")
if ($null -eq $heroShield) { throw 'Không tìm thấy vùng khiên bảo vệ 190x190 để gắn hiệu ứng chuyển động.' }
function Add-DuyRenderTransform([System.Xml.XmlDocument]$Xml,[System.Xml.XmlNode]$Node,[string]$TransformType,[string]$TransformName,[hashtable]$Attributes) {
    $ns = $Xml.DocumentElement.NamespaceURI
    $xns = 'http://schemas.microsoft.com/winfx/2006/xaml'
    $Node.SetAttribute('RenderTransformOrigin','0.5,0.5')
    $property = $Xml.CreateElement($Node.LocalName + '.RenderTransform',$ns)
    $transform = $Xml.CreateElement($TransformType,$ns)
    $transform.SetAttribute('Name',$xns,$TransformName)
    foreach ($key in $Attributes.Keys) { $transform.SetAttribute([string]$key,[string]$Attributes[$key]) }
    [void]$property.AppendChild($transform)
    [void]$Node.AppendChild($property)
}
$outerOrbit = $heroShield.SelectSingleNode("./*[local-name()='Ellipse' and @Width='186']")
$innerOrbit = $heroShield.SelectSingleNode("./*[local-name()='Ellipse' and @Width='160']")
$coreRing = $heroShield.SelectSingleNode("./*[local-name()='Ellipse' and @Width='138']")
$shieldGlyph = $heroShield.SelectSingleNode("./*[local-name()='Path' and starts-with(@Data,'M58,13')]")
if ($null -eq $outerOrbit -or $null -eq $innerOrbit -or $null -eq $coreRing -or $null -eq $shieldGlyph) {
    throw 'Thiếu vòng quỹ đạo hoặc hình khiên trong vùng chuyển động.'
}
if ($null -eq $heroShield.SelectSingleNode(".//*[local-name()='RotateTransform' and @*[local-name()='Name']='ShieldOrbitOuterTransform']")) {
    Add-DuyRenderTransform $mainXml $outerOrbit 'RotateTransform' 'ShieldOrbitOuterTransform' @{ CenterX='93'; CenterY='93'; Angle='0' }
    Add-DuyRenderTransform $mainXml $innerOrbit 'RotateTransform' 'ShieldOrbitInnerTransform' @{ CenterX='80'; CenterY='80'; Angle='0' }
    Add-DuyRenderTransform $mainXml $coreRing 'ScaleTransform' 'ShieldCorePulseTransform' @{ ScaleX='1'; ScaleY='1' }
    Add-DuyRenderTransform $mainXml $shieldGlyph 'ScaleTransform' 'ShieldGlyphTiltTransform' @{ ScaleX='1'; ScaleY='1'; CenterX='27'; CenterY='29' }
}

# Rename the installed desktop executable while preserving the existing installer AppId.
$buildScriptPath = '.\build.ps1'
$buildText = Get-Content -Raw $buildScriptPath
$buildText = $buildText.Replace('RedShield.exe','KhangSinhVirus.exe')
$buildText = $buildText.Replace('RedShield.OfficeEngine.exe','KhangSinhVirus.OfficeEngine.exe')
Set-Content -Path $buildScriptPath -Value $buildText -Encoding utf8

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
if (-not $finalMain.Contains('DUY-Wordmark.png') -or -not $finalMain.Contains('Sửa lỗi Office') -or -not $finalApp.Contains('#A36BFF') -or -not $finalMain.Contains('NavScrollViewer') -or -not $finalCode.Contains('RouteNavigationMouseWheel') -or -not $finalCode.Contains('AddHandler(UIElement.PreviewMouseWheelEvent, new MouseWheelEventHandler(RouteNavigationMouseWheel), true);')) {
    throw 'Nhận diện DUY hoặc xử lý cuộn menu không được áp dụng đầy đủ.'
}
if (-not $finalCode.Contains('clean.OriginalsDeleted') -or -not $finalCode.Contains('clean.OriginalsRetained')) {
    throw 'Tổng kết xóa/giữ tệp gốc chưa được đưa lên giao diện.'
}
Write-Host "KHÁNG SINH VIRUS $Version applied: 3D D emblem, shield orbit, whole-machine Defender and Office scan, and branded dialogs."
