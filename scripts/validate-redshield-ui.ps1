$ErrorActionPreference = 'Stop'
$app = Get-Content -Raw '.\Wpf\App.xaml'
$main = Get-Content -Raw '.\Wpf\MainWindow.xaml'
$ai = Get-Content -Raw '.\Wpf\AiDefenseWindow.cs'
$pc = Get-Content -Raw '.\Wpf\PcCenterWindow.cs'
$usage = Get-Content -Raw '.\Wpf\Services\AppUsageService.cs'

[xml]$null = $app
[xml]$null = $main

foreach ($expected in @('RED SHIELD 3.3.1', 'BẢO MẬT WINDOWS')) {
    if (-not $main.Contains($expected)) { throw "Main window missing current brand text: $expected" }
}
if ($main.Contains('RED SHIELD 2.0') -or $main.Contains('BẢN THỬ 2.0')) { throw 'Legacy 2.0 branding remains.' }

foreach ($expected in @(
    '<Style TargetType="TextBox">',
    '<Style TargetType="ListBox">',
    '<Style TargetType="ProgressBar">',
    '<Style TargetType="ToolTip">',
    'TextFormattingMode'
)) {
    if (-not $app.Contains($expected)) { throw "Shared visual style missing: $expected" }
}

foreach ($expected in @(
    'RED SHIELD 3.3.1 · Phòng thủ AI',
    'private ContentControl _sectionHost',
    'SectionButton("◉", "Tổng quan"',
    'SectionButton("⌕", "Phân tích tệp"',
    'SectionButton("✦", "Trợ lý AI"',
    'NavigateSection("Overview")',
    'BuildOverviewTab()',
    'BuildFileTab()',
    'BuildAssistantTab()',
    'WindowLayoutHelper.FitToWorkArea',
    'CanContentScroll = false',
    'TimeSpan.FromSeconds(45)',
    '_monitorScanRunning'
)) {
    if (-not $ai.Contains($expected)) { throw "AI Defense workspace requirement missing: $expected" }
}
if (-not $usage.Contains('PollIntervalMilliseconds = 10_000')) { throw 'Foreground usage sampling must use the reduced 10-second interval.' }

foreach ($old in @('#0A1220', '#111C2D', '#121E30', '#14243A')) {
    if ($ai.Contains($old)) { throw "Legacy dark AI palette token remains: $old" }
}

foreach ($expected in @(
    'RED SHIELD 3.3.1 · Trung tâm PC',
    'RefreshNavigationState(page)',
    '_navButtons[page]',
    'ActionButton("↻  Làm mới"',
    'hw?.CpuName',
    'THIẾT BỊ ĐANG ĐƯỢC THEO DÕI',
    'WindowLayoutHelper.FitToWorkArea',
    '_currentPage == "Health"',
    'CanContentScroll = false'
)) {
    if (-not $pc.Contains($expected)) { throw "PC Center workspace requirement missing: $expected" }
}
foreach ($old in @('Color.FromRgb(8, 15, 27)', 'Color.FromRgb(17, 28, 46)', 'Color.FromRgb(22, 36, 57)')) {
    if ($pc.Contains($old)) { throw "Legacy dark PC palette token remains: $old" }
}

Write-Host 'RED SHIELD 3.3.1 UI validation passed: XAML, unified brand, shared controls, AI navigation and PC Center.'