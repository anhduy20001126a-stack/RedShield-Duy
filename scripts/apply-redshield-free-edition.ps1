$ErrorActionPreference = 'Stop'
$Version = '4.4.0'

function Find-CSharpBlockEnd([string]$Text, [int]$OpenBrace) {
    $depth = 0
    $state = 'code'
    for ($i = $OpenBrace; $i -lt $Text.Length; $i++) {
        $ch = $Text[$i]
        $next = if ($i + 1 -lt $Text.Length) { $Text[$i + 1] } else { [char]0 }
        if ($state -eq 'string') {
            if ($ch -eq '\') { $i++; continue }
            if ($ch -eq '"') { $state = 'code' }
            continue
        }
        if ($state -eq 'char') {
            if ($ch -eq '\') { $i++; continue }
            if ($ch -eq "'") { $state = 'code' }
            continue
        }
        if ($state -eq 'line-comment') {
            if ($ch -eq [char]10) { $state = 'code' }
            continue
        }
        if ($state -eq 'block-comment') {
            if ($ch -eq '*' -and $next -eq '/') { $state = 'code'; $i++ }
            continue
        }
        if ($ch -eq '/' -and $next -eq '/') { $state = 'line-comment'; $i++; continue }
        if ($ch -eq '/' -and $next -eq '*') { $state = 'block-comment'; $i++; continue }
        if ($ch -eq '"') { $state = 'string'; continue }
        if ($ch -eq "'") { $state = 'char'; continue }
        if ($ch -eq '{') { $depth++ }
        if ($ch -eq '}') {
            $depth--
            if ($depth -eq 0) { return $i }
        }
    }
    throw 'Không tìm thấy dấu đóng khối C# tương ứng.'
}

function Remove-CSharpBlock([string]$Text, [string]$Marker) {
    $markerIndex = $Text.IndexOf($Marker, [StringComparison]::Ordinal)
    if ($markerIndex -lt 0) { return $Text }
    $openBrace = $Text.IndexOf('{', $markerIndex)
    if ($openBrace -lt 0) { throw "Khối C# không có dấu mở: $Marker" }
    $closeBrace = Find-CSharpBlockEnd $Text $openBrace
    $lineStart = $Text.LastIndexOf([char]10, $markerIndex)
    $lineStart = if ($lineStart -lt 0) { 0 } else { $lineStart + 1 }
    $end = $closeBrace + 1
    while ($end -lt $Text.Length -and ($Text[$end] -eq [char]13 -or $Text[$end] -eq [char]10)) { $end++ }
    return $Text.Substring(0, $lineStart) + $Text.Substring($end)
}

function Remove-CSharpMethod([string]$Text, [string]$Signature) {
    $methodIndex = $Text.IndexOf($Signature, [StringComparison]::Ordinal)
    if ($methodIndex -lt 0) { throw "Không tìm thấy phương thức cần loại bỏ: $Signature" }
    $openBrace = $Text.IndexOf('{', $methodIndex + $Signature.Length)
    if ($openBrace -lt 0) { throw "Không tìm thấy thân phương thức: $Signature" }
    $closeBrace = Find-CSharpBlockEnd $Text $openBrace
    $lineStart = $Text.LastIndexOf([char]10, $methodIndex)
    $lineStart = if ($lineStart -lt 0) { 0 } else { $lineStart + 1 }
    $end = $closeBrace + 1
    while ($end -lt $Text.Length -and ($Text[$end] -eq [char]13 -or $Text[$end] -eq [char]10)) { $end++ }
    return $Text.Substring(0, $lineStart) + $Text.Substring($end)
}

# Keep the updater page, but remove the activation card entirely.
$mainXamlPath = '.\Wpf\MainWindow.xaml'
$mainXml = [System.Xml.XmlDocument]::new()
$mainXml.PreserveWhitespace = $true
$mainXml.Load((Resolve-Path $mainXamlPath))
$ns = [System.Xml.XmlNamespaceManager]::new($mainXml.NameTable)
$ns.AddNamespace('x', 'http://schemas.microsoft.com/winfx/2006/xaml')

$nav = $mainXml.SelectSingleNode("//*[@Tag='License']")
if ($null -eq $nav) { throw 'Không tìm thấy mục điều hướng cập nhật.' }
$navLabels = $nav.SelectNodes(".//*[local-name()='TextBlock']")
if ($navLabels.Count -lt 2) { throw 'Không tìm thấy nhãn mục cập nhật.' }
$navLabels[$navLabels.Count - 1].SetAttribute('Text', 'Cập nhật phần mềm')

$updatePage = $mainXml.SelectSingleNode("//*[@x:Name='LicensePage']", $ns)
if ($null -eq $updatePage) { throw 'Không tìm thấy trang cập nhật.' }
$pageHeader = $updatePage.SelectSingleNode("./*[local-name()='StackPanel']")
if ($null -eq $pageHeader) { throw 'Không tìm thấy tiêu đề trang cập nhật.' }
$headerLabels = $pageHeader.SelectNodes("./*[local-name()='TextBlock']")
if ($headerLabels.Count -lt 3) { throw 'Tiêu đề trang cập nhật không đủ thành phần.' }
$headerLabels[0].SetAttribute('Text', 'CẬP NHẬT PHẦN MỀM')
$headerLabels[1].SetAttribute('Text', 'Cập nhật phần mềm')
$headerLabels[2].SetAttribute('Text', 'RED SHIELD miễn phí trọn đời. Không cần mã kích hoạt, không giới hạn thời gian sử dụng.')

$scrollStack = $updatePage.SelectSingleNode("./*[local-name()='ScrollViewer']/*[local-name()='StackPanel']")
if ($null -eq $scrollStack) { throw 'Không tìm thấy nội dung trang cập nhật.' }
$cards = $scrollStack.SelectNodes("./*[local-name()='Border']")
if ($cards.Count -lt 2) { throw 'Không tìm thấy cả thẻ kích hoạt và thẻ cập nhật.' }
[void]$scrollStack.RemoveChild($cards[0])
$footer = $scrollStack.SelectSingleNode("./*[local-name()='TextBlock'][last()]")
if ($null -ne $footer) {
    $footer.SetAttribute('Text', 'Trình cập nhật chỉ tải bộ cài từ GitHub Releases chính thức, xác minh SHA-256 và luôn yêu cầu người dùng xác nhận cài đặt/UAC.')
}
$latestText = $updatePage.SelectSingleNode(".//*[@x:Name='LatestVersionText']", $ns)
if ($null -ne $latestText) { $latestText.SetAttribute('Text', 'Phiên bản mới nhất: đang kiểm tra...') }
$updateStatus = $updatePage.SelectSingleNode(".//*[@x:Name='UpdateStatusText']", $ns)
if ($null -ne $updateStatus) { $updateStatus.SetAttribute('Text', 'RED SHIELD miễn phí trọn đời. Đang kiểm tra phiên bản mới...') }
$releaseNotes = $updatePage.SelectSingleNode(".//*[@x:Name='ReleaseNotesText']", $ns)
if ($null -ne $releaseNotes) { $releaseNotes.SetAttribute('Text', 'Ghi chú phát hành sẽ hiển thị tại đây.') }

$headerStatus = $mainXml.SelectSingleNode("//*[@x:Name='HeaderLicenseStatusText']", $ns)
if ($null -eq $headerStatus) { throw 'Không tìm thấy nhãn trạng thái miễn phí trên thanh tiêu đề.' }
$headerStatus.SetAttribute('Text', 'MIỄN PHÍ · TRỌN ĐỜI')
$headerStatus.SetAttribute('ToolTip', 'Không cần mã kích hoạt hoặc gia hạn. RED SHIELD miễn phí sử dụng không giới hạn thời gian.')
$headerBanner = $mainXml.SelectSingleNode("//*[@x:Name='HeaderLicenseBanner']", $ns)
if ($null -ne $headerBanner) {
    $headerBanner.SetAttribute('Background', '#0F9388')
    $headerBanner.SetAttribute('BorderBrush', '#42D8C0')
}
$mainXml.Save((Resolve-Path $mainXamlPath))

# Remove the device-bound 90-day activation gate from the production code.
$mainCodePath = '.\Wpf\MainWindow.xaml.cs'
$code = Get-Content -Raw $mainCodePath
$code = $code.Replace('await InitializeLicenseGateAsync();', 'InitializeFreeEdition();')
$code = [regex]::Replace($code, '(?s)#if RED_SHIELD_UI_SMOKE_TEST\s*if \(_licenseGateReady[^\r\n]*\)\s*#else\s*if \(_licenseGateReady[^\r\n]*\)\s*#endif', 'if (_licenseGateReady && page != "License" && page != "Scan" && page != "Help")', 1)
$code = Remove-CSharpBlock $code 'if (_licenseGateReady && page != "License"'
$code = [regex]::Replace($code, '(?m)^\s*if \(!EnsureLicensed\(\)\) return;[^\r\n]*\r?\n', '')

foreach ($fieldPattern in @(
    '(?m)^\s*private readonly LicenseService _licenseService = new\(\);\r?\n',
    '(?m)^\s*private LicenseStatusSnapshot\? _licenseSnapshot;\r?\n',
    '(?m)^\s*private bool _licenseGateReady;\r?\n'
)) {
    $code = [regex]::Replace($code, $fieldPattern, '')
}
foreach ($signature in @(
    'private Task InitializeLicenseGateAsync()',
    'private void RefreshLicenseUi()',
    'private bool EnsureLicensed()',
    'private void ActivateLicense_Click(object sender, RoutedEventArgs e)',
    'private void RefreshLicense_Click(object sender, RoutedEventArgs e)',
    'private void CopyDeviceId_Click(object sender, RoutedEventArgs e)'
)) {
    $code = Remove-CSharpMethod $code $signature
}

$code = $code.Replace('"3.4.0"', '"4.3.1"')
if (-not $code.Contains('private readonly UpdateService _updateService = new();') -or
    -not $code.Contains('private UpdateReleaseInfo? _latestRelease;')) {
    throw 'Các trường của trình cập nhật không còn trong MainWindow.'
}
if (-not $code.Contains('private void StartUsageTracking()')) {
    throw 'Không tìm thấy bộ theo dõi thời gian sử dụng hiện có.'
}

$freeMethods = @'
    private void InitializeFreeEdition()
    {
        CurrentVersionText.Text = "Phiên bản hiện tại: " + GetCurrentVersion();
        HeaderLicenseStatusText.Text = "MIỄN PHÍ · TRỌN ĐỜI";
        HeaderLicenseStatusText.ToolTip = "Không cần mã kích hoạt, không giới hạn thời gian sử dụng.";
        HeaderLicenseBanner.Background = new SolidColorBrush(Color.FromRgb(15, 147, 136));
        StartUsageTracking();
        _ = CheckUpdatesOnStartupAsync();
    }

    private async Task CheckUpdatesOnStartupAsync()
    {
        CheckUpdatesButton.IsEnabled = false;
        UpdateStatusText.Text = "Đang tự động kiểm tra phiên bản mới...";
        try
        {
            var result = await _updateService.CheckForUpdatesAsync(GetCurrentVersion());
            _latestRelease = result.Release;
            LatestVersionText.Text = _latestRelease is null
                ? "Phiên bản mới nhất: chưa có thông tin"
                : "Phiên bản mới nhất: " + _latestRelease.Version;
            UpdateStatusText.Text = result.UpdateAvailable && _latestRelease is not null
                ? "Đã có RED SHIELD " + _latestRelease.Version + ". Mở mục Cập nhật phần mềm để xem ghi chú và tải về."
                : result.Message;
            ReleaseNotesText.Text = _latestRelease?.ReleaseNotes ?? "Chưa có ghi chú phát hành.";
            DownloadUpdateButton.IsEnabled = result.Success && result.UpdateAvailable && _latestRelease is not null;
            ReleasePageButton.IsEnabled = _latestRelease is not null;
            if (result.UpdateAvailable && _latestRelease is not null)
            {
                var choice = MessageBox.Show(this,
                    "Đã có phiên bản RED SHIELD " + _latestRelease.Version +
                    ". Bạn có muốn mở mục Cập nhật phần mềm để xem ghi chú và tải bản mới?",
                    "RED SHIELD · Có bản cập nhật",
                    MessageBoxButton.YesNo,
                    MessageBoxImage.Information);
                if (choice == MessageBoxResult.Yes) ShowPage("License");
            }
        }
        catch (Exception ex)
        {
            UpdateStatusText.Text = "Không thể tự kiểm tra cập nhật: " + ex.Message;
        }
        finally
        {
            CheckUpdatesButton.IsEnabled = true;
        }
    }

'@
$versionAnchor = '    private string GetCurrentVersion()'
if (-not $code.Contains($versionAnchor)) { throw 'Không tìm thấy vị trí đặt các hàm cập nhật miễn phí.' }
$code = $code.Replace($versionAnchor, $freeMethods + $versionAnchor)

if ($code.Contains('LicenseService') -or $code.Contains('LicenseStatusSnapshot') -or
    $code.Contains('LicenseValidity') -or $code.Contains('EnsureLicensed') -or
    $code.Contains('_licenseGateReady') -or $code.Contains('_licenseSnapshot') -or
    $code.Contains('RED_SHIELD_UI_SMOKE_TEST')) {
    throw 'Mã khóa kích hoạt hoặc ngoại lệ kiểm thử vẫn còn trong MainWindow.'
}
if (-not $code.Contains('InitializeFreeEdition();') -or
    -not $code.Contains('CheckUpdatesOnStartupAsync()') -or
    -not $code.Contains('MIỄN PHÍ · TRỌN ĐỜI')) {
    throw 'Không hoàn tất nối phiên bản miễn phí và tự kiểm tra cập nhật.'
}
Set-Content -Path $mainCodePath -Value $code -Encoding utf8

$licenseSource = '.\Wpf\Services\LicenseService.cs'
if (Test-Path $licenseSource) { Remove-Item $licenseSource -Force }

$versionFiles = @(
    '.\Wpf\MainWindow.xaml',
    '.\Wpf\MainWindow.xaml.cs',
    '.\Wpf\AiDefenseWindow.cs',
    '.\Wpf\PcCenterWindow.cs',
    '.\Wpf\RedShield.Desktop.csproj',
    '.\Installer\RedShield.iss',
    '.\build.ps1'
)
foreach ($path in $versionFiles) {
    if (-not (Test-Path $path)) { throw "Thiếu tệp phiên bản cần cập nhật: $path" }
    $text = Get-Content -Raw $path
    $text = $text.Replace('4.3.1', $Version).Replace('4.3.0', $Version)
    Set-Content -Path $path -Value $text -Encoding utf8
}
$projectPath = '.\Wpf\RedShield.Desktop.csproj'
$project = Get-Content -Raw $projectPath
if ($project -match '<Version>[^<]+</Version>') {
    $project = [regex]::Replace($project, '<Version>[^<]+</Version>', "<Version>$Version</Version>", 1)
} else {
    $project = $project.Replace('</Project>', "  <PropertyGroup><Version>$Version</Version></PropertyGroup>" + [Environment]::NewLine + '</Project>')
}
Set-Content -Path $projectPath -Value $project -Encoding utf8

$installer = Get-Content -Raw '.\Installer\RedShield.iss'
if (-not $installer.Contains("AppVersion=$Version") -or
    -not $installer.Contains("KhangSinhVirus_$($Version)_Setup_x64")) {
    throw "Installer chưa được chuyển đúng sang phiên bản $Version."
}
$build = Get-Content -Raw '.\build.ps1'
if (-not $build.Contains("KhangSinhVirus_$($Version)_Setup_x64.exe")) {
    throw "Build script chưa đặt đúng tên bộ cài $Version."
}

[xml]$null = Get-Content -Raw $mainXamlPath
$finalXaml = Get-Content -Raw $mainXamlPath
$finalCode = Get-Content -Raw $mainCodePath
if ($finalXaml.Contains('MÃ KÍCH HOẠT 90 NGÀY') -or
    $finalXaml.Contains('Kích hoạt RED SHIELD 90 ngày') -or
    $finalXaml.Contains('LicenseKeyInput')) {
    throw 'Giao diện vẫn còn thành phần kích hoạt 90 ngày.'
}
if (-not $finalXaml.Contains('Cập nhật phần mềm') -or
    -not $finalXaml.Contains('MIỄN PHÍ · TRỌN ĐỜI') -or
    -not $finalCode.Contains('private async Task CheckUpdatesOnStartupAsync()')) {
    throw 'Giao diện hoặc tự kiểm tra cập nhật của bản miễn phí chưa hoàn tất.'
}
Write-Host "RED SHIELD $Version Free Edition: no activation/expiry, startup update check, release SHA-256 verification and user-approved installer."
