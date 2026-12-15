$ErrorActionPreference = 'Stop'
function Convert-RedPalette([string]$Text) {
    $Text = [regex]::Replace($Text, '#(?<hex>[0-9A-Fa-f]{6})(?![0-9A-Fa-f])', {
        param($match)
        $hex = $match.Groups['hex'].Value
        $r = [Convert]::ToInt32($hex.Substring(0, 2), 16)
        $g = [Convert]::ToInt32($hex.Substring(2, 2), 16)
        $b = [Convert]::ToInt32($hex.Substring(4, 2), 16)
        if (($r - $g) -ge 18 -and ($r - $b) -ge 18) {
            $sum = $r + $g + $b
            if ($sum -ge 570) { return '#DFF7F3' }
            if ($sum -ge 330) { return '#18B7A4' }
            return '#0D6975'
        }
        return $match.Value
    })
    $Text = [regex]::Replace($Text, 'Color\.FromRgb\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)', {
        param($match)
        $r = [int]$match.Groups[1].Value; $g = [int]$match.Groups[2].Value; $b = [int]$match.Groups[3].Value
        if (($r - $g) -ge 25 -and ($r - $b) -ge 25) {
            $sum = $r + $g + $b
            if ($sum -ge 570) { return 'Color.FromRgb(223, 247, 243)' }
            if ($sum -ge 330) { return 'Color.FromRgb(24, 183, 164)' }
            return 'Color.FromRgb(13, 105, 117)'
        }
        return $match.Value
    })
    return $Text.Replace('Brushes.Red', 'Brushes.Teal').Replace('Colors.Red', 'Colors.Teal')
}
function Set-BrandText([string]$Path) {
    if (-not (Test-Path $Path)) { throw "Missing branding target: $Path" }
    $value = Get-Content -Raw -Path $Path
    foreach ($pair in @(
        @('RED SHIELD 3.9.0', 'KHÁNG SINH VIRUS 4.0.0'),
        @('RED SHIELD 3.8.0', 'KHÁNG SINH VIRUS 4.0.0'),
        @('RED SHIELD', 'KHÁNG SINH VIRUS'),
        @('Red Shield', 'Kháng Sinh Virus'),
        @('INTERNET SECURITY', 'LÁ CHẮN MIỄN DỊCH SỐ'),
        @('3.9.0', '4.0.0'),
        @('BrandRed', 'BrandTeal'),
        @('RedShieldFocusVisual', 'KsvFocusVisual'),
        @('#F1F3F4', '#F3F7FA'),
        @('#FFF5F6', '#ECFAF8'),
        @('#FCECEF', '#DFF7F3'),
        @('#F5C9D1', '#BDECE5'),
        @('#F6CDD5', '#BDECE5'),
        @('#F9E6EA', '#DFF7F3')
    )) { $value = $value.Replace($pair[0], $pair[1]) }
    $value = Convert-RedPalette $value
    Set-Content -Path $Path -Value $value -Encoding utf8
}
$mainPath = '.\Wpf\MainWindow.xaml'; $mainCodePath = '.\Wpf\MainWindow.xaml.cs'; $appPath = '.\Wpf\App.xaml'
$projectPath = '.\Wpf\RedShield.Desktop.csproj'; $buildPath = '.\build.ps1'; $installerPath = '.\Installer\RedShield.iss'
foreach ($path in @($mainPath, $mainCodePath, $appPath, $projectPath, $buildPath, $installerPath)) {
    if (-not (Test-Path $path)) { throw "Missing KHÁNG SINH VIRUS 4.0.0 branding file: $path" }
}
foreach ($path in @($mainPath, $mainCodePath, $appPath)) { Set-BrandText $path }
[xml]$mainXml = Get-Content -Raw $mainPath
$mainXml.DocumentElement.SetAttribute('Title', 'KHÁNG SINH VIRUS 4.0.0 · Lá chắn miễn dịch số')
$mainXml.Save((Resolve-Path $mainPath))
[xml]$projectXml = Get-Content -Raw $projectPath
$authorGroup = $projectXml.SelectSingleNode('/Project/PropertyGroup[@Label="RED SHIELD Author Metadata"]')
if ($null -eq $authorGroup) { throw 'Assembly author metadata group is missing.' }
foreach ($propertyName in @('AssemblyTitle', 'Product')) {
    $property = $authorGroup.SelectSingleNode('./' + $propertyName)
    if ($null -eq $property) { $property = $projectXml.CreateElement($propertyName); [void]$authorGroup.AppendChild($property) }
    $property.InnerText = 'KHÁNG SINH VIRUS'
}
foreach ($propertyName in @('Version', 'AssemblyVersion', 'FileVersion', 'InformationalVersion')) {
    $property = $authorGroup.SelectSingleNode('./' + $propertyName)
    if ($null -eq $property) { $property = $projectXml.CreateElement($propertyName); [void]$authorGroup.AppendChild($property) }
    $property.InnerText = '4.0.0'
}
$projectXml.Save((Resolve-Path $projectPath))
$installerLines = [System.Collections.Generic.List[string]]::new()
foreach ($line in (Get-Content -Path $installerPath)) { $installerLines.Add($line) }

$installerFields = @{
    AppName = 'AppName=KHÁNG SINH VIRUS'
    AppVersion = 'AppVersion=4.0.0'
    AppPublisher = 'AppPublisher=Nguyễn Anh Duy'
    DefaultGroupName = 'DefaultGroupName=KHÁNG SINH VIRUS'
}
foreach ($field in $installerFields.Keys) {
    $fieldIndex = -1
    for ($index = 0; $index -lt $installerLines.Count; $index++) {
        if ($installerLines[$index] -match ('^\s*' + [regex]::Escape($field) + '\s*=')) {
            $fieldIndex = $index
            break
        }
    }
    if ($fieldIndex -ge 0) {
        $installerLines[$fieldIndex] = $installerFields[$field]
    } else {
        $installerLines.Add($installerFields[$field])
    }
}

for ($index = 0; $index -lt $installerLines.Count; $index++) {
    $installerLines[$index] = [regex]::Replace($installerLines[$index], 'RedShield_(?=4\.0\.0_)', 'KhangSinhVirus_')
}

# Inno Setup determines the physical EXE name from OutputBaseFilename, not AppName.
$setupStart = -1
$setupEnd = $installerLines.Count
for ($index = 0; $index -lt $installerLines.Count; $index++) {
    if ($installerLines[$index] -match '^\s*\[Setup\]\s*$installer = [string]::Join([Environment]::NewLine, $installerLines)
foreach ($requiredLine in @('AppName=KHÁNG SINH VIRUS', 'AppVersion=4.0.0', 'AppPublisher=Nguyễn Anh Duy')) {
    if (-not ($installerLines | Where-Object { $_.Trim() -eq $requiredLine })) {
        throw "Installer metadata was not updated: $requiredLine"
    }
}
Set-Content -Path $installerPath -Value $installer -Encoding utf8
$build = (Get-Content -Raw $buildPath).Replace('3.9.0', '4.0.0')
$build = [regex]::Replace($build, 'RedShield_(?=4\.0\.0_)', 'KhangSinhVirus_')
if ($build -notmatch 'KhangSinhVirus_4\.0\.0_Setup_x64\.exe' -or $build -notmatch 'AppVersion=4\.0\.0') { throw 'Build script does not expose the new 4.0.0 setup/version metadata.' }
Set-Content -Path $buildPath -Value $build -Encoding utf8
$finalMain = Get-Content -Raw $mainPath; $finalApp = Get-Content -Raw $appPath
[xml]$null = $finalMain; [xml]$null = $finalApp
foreach ($expected in @('KHÁNG SINH VIRUS 4.0.0', 'LÁ CHẮN MIỄN DỊCH SỐ', 'TÁC GIẢ: NGUYỄN ANH DUY')) {
    if (-not $finalMain.Contains($expected)) { throw "Main window branding missing: $expected" }
}
if ($finalApp.Contains('#C91E3A') -or $finalMain.Contains('#C91E3A')) { throw 'Legacy red brand accent remains in the primary WPF interface.' }
Write-Host 'KHÁNG SINH VIRUS 4.0.0 branding and navy-teal-cyan palette applied.'
) {
        $setupStart = $index
        break
    }
}
if ($setupStart -lt 0) { throw 'Installer [Setup] section is missing.' }
for ($index = $setupStart + 1; $index -lt $installerLines.Count; $index++) {
    if ($installerLines[$index] -match '^\s*\[[^\]]+\]\s*$installer = [string]::Join([Environment]::NewLine, $installerLines)
foreach ($requiredLine in @('AppName=KHÁNG SINH VIRUS', 'AppVersion=4.0.0', 'AppPublisher=Nguyễn Anh Duy')) {
    if (-not ($installerLines | Where-Object { $_.Trim() -eq $requiredLine })) {
        throw "Installer metadata was not updated: $requiredLine"
    }
}
Set-Content -Path $installerPath -Value $installer -Encoding utf8
$build = (Get-Content -Raw $buildPath).Replace('3.9.0', '4.0.0')
$build = [regex]::Replace($build, 'RedShield_(?=4\.0\.0_)', 'KhangSinhVirus_')
if ($build -notmatch 'KhangSinhVirus_4\.0\.0_Setup_x64\.exe' -or $build -notmatch 'AppVersion=4\.0\.0') { throw 'Build script does not expose the new 4.0.0 setup/version metadata.' }
Set-Content -Path $buildPath -Value $build -Encoding utf8
$finalMain = Get-Content -Raw $mainPath; $finalApp = Get-Content -Raw $appPath
[xml]$null = $finalMain; [xml]$null = $finalApp
foreach ($expected in @('KHÁNG SINH VIRUS 4.0.0', 'LÁ CHẮN MIỄN DỊCH SỐ', 'TÁC GIẢ: NGUYỄN ANH DUY')) {
    if (-not $finalMain.Contains($expected)) { throw "Main window branding missing: $expected" }
}
if ($finalApp.Contains('#C91E3A') -or $finalMain.Contains('#C91E3A')) { throw 'Legacy red brand accent remains in the primary WPF interface.' }
Write-Host 'KHÁNG SINH VIRUS 4.0.0 branding and navy-teal-cyan palette applied.'
) {
        $setupEnd = $index
        break
    }
}
$outputNameIndex = -1
for ($index = $setupStart + 1; $index -lt $setupEnd; $index++) {
    if ($installerLines[$index] -match '^\s*OutputBaseFilename\s*=') {
        $outputNameIndex = $index
        break
    }
}
$outputBaseFilename = 'OutputBaseFilename=KhangSinhVirus_4.0.0_Setup_x64'
if ($outputNameIndex -ge 0) {
    $installerLines[$outputNameIndex] = $outputBaseFilename
} else {
    $installerLines.Insert($setupEnd, $outputBaseFilename)
}
$installer = [string]::Join([Environment]::NewLine, $installerLines)
foreach ($requiredLine in @('AppName=KHÁNG SINH VIRUS', 'AppVersion=4.0.0', 'AppPublisher=Nguyễn Anh Duy')) {
    if (-not ($installerLines | Where-Object { $_.Trim() -eq $requiredLine })) {
        throw "Installer metadata was not updated: $requiredLine"
    }
}
Set-Content -Path $installerPath -Value $installer -Encoding utf8
$build = (Get-Content -Raw $buildPath).Replace('3.9.0', '4.0.0')
$build = [regex]::Replace($build, 'RedShield_(?=4\.0\.0_)', 'KhangSinhVirus_')
if ($build -notmatch 'KhangSinhVirus_4\.0\.0_Setup_x64\.exe' -or $build -notmatch 'AppVersion=4\.0\.0') { throw 'Build script does not expose the new 4.0.0 setup/version metadata.' }
Set-Content -Path $buildPath -Value $build -Encoding utf8
$finalMain = Get-Content -Raw $mainPath; $finalApp = Get-Content -Raw $appPath
[xml]$null = $finalMain; [xml]$null = $finalApp
foreach ($expected in @('KHÁNG SINH VIRUS 4.0.0', 'LÁ CHẮN MIỄN DỊCH SỐ', 'TÁC GIẢ: NGUYỄN ANH DUY')) {
    if (-not $finalMain.Contains($expected)) { throw "Main window branding missing: $expected" }
}
if ($finalApp.Contains('#C91E3A') -or $finalMain.Contains('#C91E3A')) { throw 'Legacy red brand accent remains in the primary WPF interface.' }
Write-Host 'KHÁNG SINH VIRUS 4.0.0 branding and navy-teal-cyan palette applied.'
