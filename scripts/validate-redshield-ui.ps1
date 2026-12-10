$ErrorActionPreference = 'Stop'
$app = Get-Content -Raw '.\Wpf\App.xaml'
$main = Get-Content -Raw '.\Wpf\MainWindow.xaml'
$ai = Get-Content -Raw '.\Wpf\AiDefenseWindow.cs'
$pc = Get-Content -Raw '.\Wpf\PcCenterWindow.cs'

[xml]$null = $app
[xml]$null = $main

foreach ($expected in @('RED SHIELD 3.2', 'BẢO MẬT WINDOWS')) {
    if (-not $main.Contains($expected)) { throw "Main window missing current brand text: $expected" }
}
if ($main.Contains('RED SHIELD 2.0') -or $main.Contains('BẢN THỬ 2.0')) { throw 'Legacy 2.0 branding remains.' }
foreach ($expected in @('<Style TargetType="TextBox">', '<Style TargetType="ListBox">', 'DropShadowEffect')) {
    if (-not $app.Contains($expected)) { throw "Shared visual style missing: $expected" }
}
foreach ($expected in @('SelectedIndex = 0', 'ContentSourceProperty', 'RED SHIELD 3.2 · AI Defense Center')) {
    if (-not $ai.Contains($expected)) { throw "AI Defense UI requirement missing: $expected" }
}
foreach ($old in @('#0A1220', '#111C2D', '#121E30', '#14243A')) {
    if ($ai.Contains($old)) { throw "AI Defense dark palette token remains: $old" }
}
foreach ($expected in @('RED SHIELD 3.2 · PC Center', 'RefreshNavigationState(page)', '_navButtons[page]')) {
    if (-not $pc.Contains($expected)) { throw "PC Center UI requirement missing: $expected" }
}
foreach ($old in @('Color.FromRgb(8, 15, 27)', 'Color.FromRgb(17, 28, 46)', 'Color.FromRgb(22, 36, 57)')) {
    if ($pc.Contains($old)) { throw "PC Center dark palette remains: $old" }
}
Write-Host 'Unified UI validation passed: XAML, branding, controls, AI tabs and PC navigation.'
