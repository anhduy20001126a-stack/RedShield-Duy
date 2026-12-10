# Insert a license and software update page into the reconstructed WPF application.
$mainXamlPath = '.\Wpf\MainWindow.xaml'
$mainXaml = Get-Content -Raw $mainXamlPath
if (-not $mainXaml.Contains('x:Name="NavLicense"')) {
  $licenseNav = '      <Button x:Name="NavLicense" Style="{StaticResource NavButton}" Tag="License" Click="Nav_Click"><StackPanel Orientation="Horizontal"><TextBlock Text="◉" FontSize="17" Width="28"/><TextBlock Text="Cập nhật &amp; Bản quyền" VerticalAlignment="Center"/></StackPanel></Button>'
  $navMarker = '      <Button x:Name="NavSecurity"'
  if (-not $mainXaml.Contains($navMarker)) { throw 'Security navigation insertion point missing.' }
  $mainXaml = $mainXaml.Replace($navMarker, $licenseNav + [Environment]::NewLine + $navMarker)
}
if (-not $mainXaml.Contains('x:Name="LicensePage"')) {
  $licensePage = @'
    <Grid x:Name="LicensePage" Visibility="Collapsed">
     <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
     <StackPanel Grid.Row="0" Margin="0,0,0,14">
      <TextBlock Text="PHIÊN BẢN &amp; GIẤY PHÉP" Style="{StaticResource Eyebrow}"/>
      <TextBlock Text="Cập nhật &amp; Bản quyền" FontSize="28" FontWeight="Bold" Margin="0,3,0,4"/>
      <TextBlock Text="Kích hoạt RED SHIELD 90 ngày và kiểm tra bản cập nhật chính thức." Foreground="#7A8293" TextWrapping="Wrap"/>
     </StackPanel>
     <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto">
      <StackPanel>
       <Border Style="{StaticResource Card}" Margin="0,0,0,12">
        <StackPanel>
         <TextBlock Text="TRẠNG THÁI GIẤY PHÉP" FontSize="10" Foreground="#858D9C" FontWeight="Bold"/>
         <Grid Margin="0,6,0,0"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
          <StackPanel>
           <TextBlock x:Name="LicenseStatusText" Text="Đang kiểm tra…" FontSize="22" FontWeight="Bold" Foreground="#B9852A"/>
           <TextBlock x:Name="LicenseExpiryText" Text="Chưa có thời hạn" FontSize="11" Foreground="#687284" Margin="0,5,0,0"/>
          </StackPanel>
          <Border Grid.Column="1" Background="#FFF4E5" BorderBrush="#F2DFBF" BorderThickness="1" CornerRadius="13" Padding="18,10">
           <StackPanel><TextBlock x:Name="LicenseDaysText" Text="--" FontSize="28" FontWeight="Bold" Foreground="#93621A" HorizontalAlignment="Center"/><TextBlock Text="NGÀY CÒN LẠI" FontSize="9" Foreground="#93621A" FontWeight="Bold"/></StackPanel>
          </Border>
         </Grid>
         <TextBlock Text="DEVICE ID" FontSize="10" Foreground="#858D9C" FontWeight="Bold" Margin="0,16,0,5"/>
         <Grid><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
          <TextBox x:Name="DeviceIdText" IsReadOnly="True" FontFamily="Consolas" Padding="9" Background="#F7F8FB" BorderBrush="#E8EAF0"/>
          <Button Grid.Column="1" Style="{StaticResource SecondaryButton}" Click="CopyDeviceId_Click" Margin="8,0,0,0">Sao chép ID</Button>
         </Grid>
         <TextBlock Text="MÃ KÍCH HOẠT 90 NGÀY" FontSize="10" Foreground="#858D9C" FontWeight="Bold" Margin="0,14,0,5"/>
         <TextBox x:Name="LicenseKeyInput" Height="72" AcceptsReturn="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" FontFamily="Consolas" FontSize="11" Padding="9" BorderBrush="#E8EAF0"/>
         <WrapPanel Margin="0,10,0,0">
          <Button Style="{StaticResource PrimaryButton}" Click="ActivateLicense_Click" Margin="0,0,8,8">Kích hoạt 90 ngày</Button>
          <Button Style="{StaticResource SecondaryButton}" Click="RefreshLicense_Click" Margin="0,0,8,8">Kiểm tra giấy phép</Button>
         </WrapPanel>
         <TextBlock x:Name="LicenseMessageText" Text="Mã kích hoạt được ký số và gắn với Device ID." FontSize="10" Foreground="#8A6A37" TextWrapping="Wrap"/>
        </StackPanel>
       </Border>
       <Border Style="{StaticResource Card}" Margin="0,0,0,12">
        <StackPanel>
         <TextBlock Text="CẬP NHẬT PHẦN MỀM" FontSize="11" FontWeight="Bold" Foreground="#596273"/>
         <TextBlock x:Name="CurrentVersionText" Text="Phiên bản hiện tại: đang đọc…" FontSize="12" FontWeight="SemiBold" Margin="0,8,0,0"/>
         <TextBlock x:Name="LatestVersionText" Text="Phiên bản mới nhất: chưa kiểm tra" FontSize="11" Foreground="#687284" Margin="0,5,0,0"/>
         <TextBlock x:Name="UpdateStatusText" Text="Kiểm tra GitHub Releases." FontSize="10" Foreground="#858D9C" TextWrapping="Wrap" Margin="0,5,0,0"/>
         <WrapPanel Margin="0,10,0,8">
          <Button x:Name="CheckUpdatesButton" Style="{StaticResource PrimaryButton}" Click="CheckUpdates_Click" Margin="0,0,8,8">Kiểm tra cập nhật</Button>
          <Button x:Name="DownloadUpdateButton" Style="{StaticResource SecondaryButton}" Click="DownloadAndInstallUpdate_Click" IsEnabled="False" Margin="0,0,8,8">Tải &amp; cài đặt</Button>
          <Button x:Name="ReleasePageButton" Style="{StaticResource SecondaryButton}" Click="OpenReleasePage_Click" IsEnabled="False" Margin="0,0,0,8">Trang phát hành</Button>
         </WrapPanel>
         <ProgressBar x:Name="UpdateDownloadProgress" Height="7" Minimum="0" Maximum="100" Value="0" Foreground="#C91E3A" Background="#F4E5E8"/>
         <TextBox x:Name="ReleaseNotesText" Text="Chưa có ghi chú phiên bản." IsReadOnly="True" AcceptsReturn="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" Height="100" FontSize="10" Background="#FBFCFE" BorderBrush="#E8EAF0" Padding="8" Margin="0,10,0,0"/>
        </StackPanel>
       </Border>
       <TextBlock Text="Giấy phép ngoại tuyến dùng chữ ký số và DPAPI, có kiểm tra lùi đồng hồ. Cơ chế ngoại tuyến không chống được mọi hình thức khôi phục toàn bộ hệ điều hành. Trình cập nhật xác minh SHA-256 và yêu cầu người dùng xác nhận cài đặt/UAC." FontSize="10" Foreground="#8A6A37" TextWrapping="Wrap" Margin="2,0,2,14"/>
      </StackPanel>
     </ScrollViewer>
    </Grid>
'@
  $pageMarker = '    <Grid x:Name="SecurityPage"'
  if (-not $mainXaml.Contains($pageMarker)) { throw 'Security page insertion point missing.' }
  $mainXaml = $mainXaml.Replace($pageMarker, $licensePage + [Environment]::NewLine + $pageMarker)
}
Set-Content -Path $mainXamlPath -Value $mainXaml -Encoding utf8

$aiNavMarker = '      <Button x:Name="NavLicense"'
if (-not $mainXaml.Contains('x:Name="NavAiDefense"')) {
  if (-not $mainXaml.Contains($aiNavMarker)) { throw 'License navigation insertion point missing for AI Defense.' }
  $aiNavButton = '      <Button x:Name="NavAiDefense" Style="{StaticResource NavButton}" Tag="AiDefense" Click="OpenAiDefense_Click"><StackPanel Orientation="Horizontal"><TextBlock Text="✦" FontSize="17" Width="28" Foreground="#F06A78"/><TextBlock Text="AI Defense Center" VerticalAlignment="Center"/></StackPanel></Button>'
  $mainXaml = $mainXaml.Replace($aiNavMarker, $aiNavButton + [Environment]::NewLine + $aiNavMarker)
}

Set-Content -Path $mainXamlPath -Value $mainXaml -Encoding utf8

$pcNavMarker = '      <Button x:Name="NavAiDefense"'
if (-not $mainXaml.Contains('x:Name="NavPcCenter"')) {
  if (-not $mainXaml.Contains($pcNavMarker)) { throw 'AI Defense navigation insertion point missing for PC Center.' }
  $pcNavButton = '      <Button x:Name="NavPcCenter" Style="{StaticResource NavButton}" Tag="PcCenter" Click="OpenPcCenter_Click"><StackPanel Orientation="Horizontal"><TextBlock Text="◫" FontSize="17" Width="28" Foreground="#69B8F2"/><TextBlock Text="PC Center" VerticalAlignment="Center"/></StackPanel></Button>'
  $mainXaml = $mainXaml.Replace($pcNavMarker, $pcNavButton + [Environment]::NewLine + $pcNavMarker)
}
Set-Content -Path $mainXamlPath -Value $mainXaml -Encoding utf8


$mainCodePath = '.\Wpf\MainWindow.xaml.cs'
$mainCode = Get-Content -Raw $mainCodePath
if (-not $mainCode.Contains('private readonly AppUsageService _appUsageService')) {
  $usageFields = @'
    private readonly AppUsageService _appUsageService = AppUsageService.Shared;
    private bool _usageTrackingHooked;
'@
  $classPattern = '(public partial class MainWindow : Window\s*\{)'
  if (-not [regex]::IsMatch($mainCode, $classPattern)) { throw 'MainWindow class declaration missing for usage tracking.' }
  $mainCode = [regex]::Replace($mainCode, $classPattern, '$1' + [Environment]::NewLine + $usageFields, 1)
}
if (-not $mainCode.Contains('private readonly LicenseService _licenseService')) {
  $classPattern = '(public partial class MainWindow : Window\s*\{)'
  $licenseFields = @'
    private readonly LicenseService _licenseService = new();
    private readonly UpdateService _updateService = new();
    private LicenseStatusSnapshot? _licenseSnapshot;
    private UpdateReleaseInfo? _latestRelease;
    private bool _licenseGateReady;
'@
  if (-not [regex]::IsMatch($mainCode, $classPattern)) { throw 'MainWindow class declaration missing.' }
  $mainCode = [regex]::Replace($mainCode, $classPattern, '$1' + [Environment]::NewLine + $licenseFields, 1)
}

$loadedPattern = '(private async void Window_Loaded\(object sender, RoutedEventArgs e\)\s*\{)'
if (-not $mainCode.Contains('await InitializeLicenseGateAsync();')) {
  if (-not [regex]::IsMatch($mainCode, $loadedPattern)) { throw 'Window_Loaded handler missing.' }
  $mainCode = [regex]::Replace($mainCode, $loadedPattern, '$1' + [Environment]::NewLine + '        await InitializeLicenseGateAsync();', 1)
}

$showPattern = '(private void ShowPage\(string page\)\s*\{)'
if (-not $mainCode.Contains('if (_licenseGateReady && page != "License")')) {
  $gateCode = @'
        if (_licenseGateReady && page != "License")
        {
            try { _licenseSnapshot = _licenseService.GetStatus(); }
            catch (Exception ex)
            {
                _licenseSnapshot = new LicenseStatusSnapshot(
                    LicenseValidity.StorageError, "Không đọc được giấy phép", "", null, null, 0, ex.Message);
            }
            RefreshLicenseUi();
            if (_licenseSnapshot?.IsActive != true) page = "License";
        }
'@
  if (-not [regex]::IsMatch($mainCode, $showPattern)) { throw 'ShowPage handler missing.' }
  $mainCode = [regex]::Replace($mainCode, $showPattern, '$1' + [Environment]::NewLine + $gateCode, 1)
}

$securityVisibility = '        SecurityPage.Visibility = page == "Security" ? Visibility.Visible : Visibility.Collapsed;'
if (-not $mainCode.Contains($securityVisibility)) { throw 'SecurityPage visibility assignment missing.' }
if (-not $mainCode.Contains('LicensePage.Visibility = page == "License"')) {
  $mainCode = $mainCode.Replace($securityVisibility, $securityVisibility + [Environment]::NewLine +
    '        LicensePage.Visibility = page == "License" ? Visibility.Visible : Visibility.Collapsed;')
}

foreach ($signature in @(
  'private async void QuickScan_Click(object sender, RoutedEventArgs e)',
  'private async void SelectedScan_Click(object sender, RoutedEventArgs e)',
  'private async Task RunOfficeAsync(string action)',
  'private async void QuarantineFile_Click(object sender, RoutedEventArgs e)',
  'private async void RestoreSelected_Click(object sender, RoutedEventArgs e)'
)) {
  $pattern = '(' + [regex]::Escape($signature) + '\s*\{)'
  if (-not [regex]::IsMatch($mainCode, $pattern)) { throw "License-gated handler not found: $signature" }
  if (-not $mainCode.Contains('if (!EnsureLicensed()) return; // ' + $signature)) {
    $mainCode = [regex]::Replace($mainCode, $pattern, '$1' + [Environment]::NewLine +
      '        if (!EnsureLicensed()) return; // ' + $signature, 1)
  }
}

$licenseMethods = @'
    private Task InitializeLicenseGateAsync()
    {
        try { _licenseSnapshot = _licenseService.GetStatus(); }
        catch (Exception ex)
        {
            _licenseSnapshot = new LicenseStatusSnapshot(
                LicenseValidity.StorageError, "Không đọc được giấy phép", "", null, null, 0, ex.Message);
        }
        _licenseGateReady = true;
        RefreshLicenseUi();
        CurrentVersionText.Text = "Phiên bản đang dùng: " + GetCurrentVersion();
        if (_licenseSnapshot?.IsActive == true) StartUsageTracking();
        if (_licenseSnapshot?.IsActive != true) ShowPage("License");
        return Task.CompletedTask;
    }

    private void RefreshLicenseUi()
    {
        if (_licenseSnapshot is null) return;
        DeviceIdText.Text = string.IsNullOrWhiteSpace(_licenseSnapshot.DeviceId) ? "Không đọc được Device ID" : _licenseSnapshot.DeviceId;
        LicenseStatusText.Text = _licenseSnapshot.StatusText;
        LicenseStatusText.Foreground = _licenseSnapshot.IsActive ? Brushes.ForestGreen : Brushes.DarkGoldenrod;
        LicenseDaysText.Text = _licenseSnapshot.IsActive ? _licenseSnapshot.RemainingDays.ToString() : "--";
        LicenseExpiryText.Text = _licenseSnapshot.ExpiresUtc is DateTimeOffset expiry
            ? "Hết hạn: " + expiry.ToLocalTime().ToString("dd/MM/yyyy HH:mm") : "Chưa có thời hạn hợp lệ";
        LicenseMessageText.Text = _licenseSnapshot.Detail ?? "RED SHIELD 90 ngày.";
        CurrentVersionText.Text = "Phiên bản đang dùng: " + GetCurrentVersion();
    }

    private string GetCurrentVersion()
    {
        var version = typeof(MainWindow).Assembly.GetName().Version;
        return version is null ? "2.1.0" : $"{version.Major}.{version.Minor}.{Math.Max(0, version.Build)}";
    }

    private bool EnsureLicensed()
    {
        try { _licenseSnapshot = _licenseService.GetStatus(); }
        catch (Exception ex)
        {
            _licenseSnapshot = new LicenseStatusSnapshot(
                LicenseValidity.StorageError, "Không đọc được giấy phép", "", null, null, 0, ex.Message);
        }
        RefreshLicenseUi();
        if (_licenseSnapshot.IsActive) return true;
        ShowPage("License");
        MessageBox.Show(this, "RED SHIELD cần mã kích hoạt hợp lệ 90 ngày trước khi sử dụng tính năng này.",
            "Yêu cầu kích hoạt", MessageBoxButton.OK, MessageBoxImage.Information);
        return false;
    }

    private void ActivateLicense_Click(object sender, RoutedEventArgs e)
    {
        _licenseSnapshot = _licenseService.Activate(LicenseKeyInput.Text);
        _licenseGateReady = true;
        RefreshLicenseUi();
        if (_licenseSnapshot.IsActive)
        {
            LicenseKeyInput.Clear();
            StartUsageTracking();
            AddLog("Đã kích hoạt giấy phép RED SHIELD 90 ngày cho thiết bị này.");
            MessageBox.Show(this, "Kích hoạt thành công. Giấy phép có hiệu lực 90 ngày.",
                "RED SHIELD", MessageBoxButton.OK, MessageBoxImage.Information);
            ShowPage("Dashboard");
        }
        else
        {
            MessageBox.Show(this, _licenseSnapshot.Detail ?? _licenseSnapshot.StatusText,
                "Không thể kích hoạt", MessageBoxButton.OK, MessageBoxImage.Warning);
        }
    }

    private void RefreshLicense_Click(object sender, RoutedEventArgs e)
    {
        _licenseSnapshot = _licenseService.GetStatus();
        RefreshLicenseUi();
    }

    private void CopyDeviceId_Click(object sender, RoutedEventArgs e)
    {
        if (string.IsNullOrWhiteSpace(DeviceIdText.Text) || DeviceIdText.Text.StartsWith("Không đọc", StringComparison.Ordinal)) return;
        Clipboard.SetText(DeviceIdText.Text);
        LicenseMessageText.Text = "Đã sao chép Device ID. Gửi ID này cho nhà phát hành để nhận mã 90 ngày.";
    }

    private async void CheckUpdates_Click(object sender, RoutedEventArgs e)
    {
        CheckUpdatesButton.IsEnabled = false;
        DownloadUpdateButton.IsEnabled = false;
        UpdateStatusText.Text = "Đang kiểm tra GitHub Releases...";
        try
        {
            var result = await _updateService.CheckForUpdatesAsync(GetCurrentVersion());
            _latestRelease = result.Release;
            LatestVersionText.Text = _latestRelease is null ? "Chưa có phiên bản phát hành." : "Phiên bản GitHub: " + _latestRelease.Version;
            UpdateStatusText.Text = result.Message;
            ReleaseNotesText.Text = _latestRelease?.ReleaseNotes ?? "Chưa có ghi chú.";
            DownloadUpdateButton.IsEnabled = result.Success && result.UpdateAvailable && _latestRelease is not null;
            ReleasePageButton.IsEnabled = _latestRelease is not null;
        }
        catch (Exception ex) { UpdateStatusText.Text = "Kiểm tra cập nhật thất bại: " + ex.Message; }
        finally { CheckUpdatesButton.IsEnabled = true; }
    }

    private async void DownloadAndInstallUpdate_Click(object sender, RoutedEventArgs e)
    {
        if (_latestRelease is null || !_latestRelease.IsNewer) return;
        var choice = MessageBox.Show(this,
            "Tải RED SHIELD " + _latestRelease.Version + ", xác minh SHA-256 và mở installer có UAC?",
            "Xác nhận cập nhật", MessageBoxButton.YesNo, MessageBoxImage.Question);
        if (choice != MessageBoxResult.Yes) return;
        DownloadUpdateButton.IsEnabled = false;
        UpdateDownloadProgress.Value = 0;
        UpdateDownloadProgress.IsIndeterminate = true;
        try
        {
            var progress = new Progress<(long Received, long? Total)>(value =>
            {
                if (value.Total is long total && total > 0)
                {
                    UpdateDownloadProgress.IsIndeterminate = false;
                    UpdateDownloadProgress.Value = Math.Min(100, value.Received * 100.0 / total);
                }
            });
            var installer = await _updateService.DownloadAndVerifyInstallerAsync(_latestRelease, progress);
            UpdateDownloadProgress.IsIndeterminate = false;
            UpdateDownloadProgress.Value = 100;
            UpdateStatusText.Text = "SHA-256 hợp lệ. Đang mở trình cài đặt...";
            var process = _updateService.LaunchInstallerForUserApproval(installer);
            if (process is null) throw new InvalidOperationException("Windows không mở được installer.");
            AddLog("Đã tải và xác minh SHA-256 bản cập nhật " + _latestRelease.Version + ".");
            UpdateStatusText.Text = "Trình cài đặt đã mở. Hoàn tất xác nhận trong Windows.";
        }
        catch (Exception ex)
        {
            UpdateStatusText.Text = "Cập nhật thất bại: " + ex.Message;
            MessageBox.Show(this, ex.Message, "Cập nhật thất bại", MessageBoxButton.OK, MessageBoxImage.Error);
            DownloadUpdateButton.IsEnabled = true;
        }
        finally { UpdateDownloadProgress.IsIndeterminate = false; }
    }

    private void OpenReleasePage_Click(object sender, RoutedEventArgs e)
    {
        if (_latestRelease is not null)
            System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo(_latestRelease.ReleaseUrl) { UseShellExecute = true });
    }
'@
if (-not $mainCode.Contains('private Task InitializeLicenseGateAsync()')) {
  $endClass = $mainCode.LastIndexOf('}')
  if ($endClass -lt 0) { throw 'MainWindow class closing brace missing.' }
  $mainCode = $mainCode.Insert($endClass, [Environment]::NewLine + $licenseMethods + [Environment]::NewLine)
}
Set-Content -Path $mainCodePath -Value $mainCode -Encoding utf8


if (-not $mainCode.Contains('private void OpenAiDefense_Click(')) {
  $aiWindowHandler = @'
    private void StartUsageTracking()
    {
        _appUsageService.Start();
        if (_usageTrackingHooked || Application.Current is null) return;
        Application.Current.Exit += (_, _) => _appUsageService.Dispose();
        _usageTrackingHooked = true;
    }

    private void OpenPcCenter_Click(object sender, RoutedEventArgs e)
    {
        if (!EnsureLicensed()) return;
        var window = new PcCenterWindow { Owner = this };
        window.ShowDialog();
    }

    private void OpenAiDefense_Click(object sender, RoutedEventArgs e)
    {
        if (!EnsureLicensed()) return;
        var window = new AiDefenseWindow { Owner = this };
        window.ShowDialog();
    }
'@
  $endClass = $mainCode.LastIndexOf('}')
  if ($endClass -lt 0) { throw 'MainWindow class closing brace missing for AI Defense handler.' }
  $mainCode = $mainCode.Insert($endClass, [Environment]::NewLine + $aiWindowHandler + [Environment]::NewLine)
}
Set-Content -Path $mainCodePath -Value $mainCode -Encoding utf8

$version = '3.1.0'

$version = '3.0.0'
if ($env:GITHUB_REF -match '^refs/tags/v(\d+\.\d+\.\d+)$') { $version = $Matches[1] }
$projectPath = '.\Wpf\RedShield.Desktop.csproj'
$projectText = Get-Content -Raw $projectPath
if ($projectText -match '<Version>[^<]+</Version>') {
  $projectText = [regex]::Replace($projectText, '<Version>[^<]+</Version>', ("<Version>" + $version + "</Version>"))
} else {
  $projectText = $projectText.Replace('</Project>', ('  <PropertyGroup><Version>' + $version + '</Version></PropertyGroup>' + [Environment]::NewLine + '</Project>'))
}
Set-Content -Path $projectPath -Value $projectText -Encoding utf8
$buildScriptPath = '.\build.ps1'
$buildScript = Get-Content -Raw $buildScriptPath
$buildScript = $buildScript.Replace("'/DAppVersion=2.0.0'", ("'/DAppVersion=" + $version + "'"))
$buildScript = $buildScript.Replace('RedShield_2.0.0_Setup_x64.exe', ('RedShield_' + $version + '_Setup_x64.exe'))
if ($buildScript -notmatch [regex]::Escape("'/DAppVersion=" + $version + "'")) { throw 'Could not set Inno Setup version.' }
Set-Content -Path $buildScriptPath -Value $buildScript -Encoding utf8
