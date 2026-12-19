$ErrorActionPreference = 'Stop'
$buildPath = '.\build.ps1'
$build = Get-Content -Raw $buildPath

$publishMarker = @'
if (-not (Test-Path (Join-Path $publishDir 'Tools\KhangSinhVirus.OfficeEngine.exe'))) { throw 'Office Engine chưa được đưa vào thư mục publish (Tools\KhangSinhVirus.OfficeEngine.exe).' }
'@
if (-not $build.Contains($publishMarker)) {
    throw 'Không tìm thấy điểm tích hợp ký số sau khi publish WPF/Office Engine.'
}

$signingSetup = @'
# Authenticode signing is enabled only when a real CA-issued code-signing PFX is supplied.
$script:RedShieldSigningThumbprint = $null
$script:RedShieldSignTool = $null
$signingCertificateBase64 = $env:RED_SHIELD_SIGNING_CERT_BASE64
$signingCertificatePassword = $env:RED_SHIELD_SIGNING_CERT_PASSWORD

if ([string]::IsNullOrWhiteSpace($signingCertificateBase64) -and
    [string]::IsNullOrWhiteSpace($signingCertificatePassword)) {
    Write-Warning 'No Authenticode certificate configured. This build will be unsigned and Windows may display Unknown Publisher.'
}
elseif ([string]::IsNullOrWhiteSpace($signingCertificateBase64) -or
        [string]::IsNullOrWhiteSpace($signingCertificatePassword)) {
    throw 'Configure both RED_SHIELD_SIGNING_CERT_BASE64 and RED_SHIELD_SIGNING_CERT_PASSWORD.'
}
else {
    $programFilesX86 = [Environment]::GetFolderPath('ProgramFilesX86')
    $kitsRoot = Join-Path $programFilesX86 'Windows Kits\10\bin'
    $signToolCommand = Get-Command signtool.exe -ErrorAction SilentlyContinue
    if ($signToolCommand) {
        $script:RedShieldSignTool = $signToolCommand.Source
    }
    elseif (Test-Path $kitsRoot) {
        $script:RedShieldSignTool = Get-ChildItem -Path $kitsRoot -Filter signtool.exe -Recurse -File -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -match '\\x64\\signtool\.exe$' } |
            Sort-Object FullName -Descending |
            Select-Object -First 1 -ExpandProperty FullName
    }
    if (-not $script:RedShieldSignTool) { throw 'Windows SDK signtool.exe was not found.' }

    $pfxPath = Join-Path $env:TEMP ('redshield-signing-' + [Guid]::NewGuid().ToString('N') + '.pfx')
    try {
        [System.IO.File]::WriteAllBytes($pfxPath, [Convert]::FromBase64String($signingCertificateBase64))
        $securePassword = ConvertTo-SecureString $signingCertificatePassword -AsPlainText -Force
        $importedCertificates = @(Import-PfxCertificate -FilePath $pfxPath -CertStoreLocation 'Cert:\CurrentUser\My' -Password $securePassword)
        $codeSigningCertificate = $null

        foreach ($candidate in $importedCertificates) {
            if (-not $candidate.HasPrivateKey) { continue }
            if ($candidate.Subject -eq $candidate.Issuer) { continue }
            if ($candidate.NotBefore -gt (Get-Date) -or $candidate.NotAfter -le (Get-Date)) { continue }

            $hasCodeSigningEku = $false
            foreach ($extension in $candidate.Extensions) {
                if ($extension -is [System.Security.Cryptography.X509Certificates.X509EnhancedKeyUsageExtension]) {
                    foreach ($usage in $extension.EnhancedKeyUsages) {
                        if ($usage.Value -eq '1.3.6.1.5.5.7.3.3') { $hasCodeSigningEku = $true }
                    }
                }
            }
            if ($hasCodeSigningEku) {
                $codeSigningCertificate = $candidate
                break
            }
        }

        if ($null -eq $codeSigningCertificate) {
            throw 'The PFX must contain a currently valid, CA-issued certificate with a private key and Code Signing EKU.'
        }

        $script:RedShieldSigningThumbprint = $codeSigningCertificate.Thumbprint
        Write-Host "Authenticode publisher: $($codeSigningCertificate.Subject)"
        Write-Host "Certificate expiry: $($codeSigningCertificate.NotAfter.ToUniversalTime().ToString('u'))"
    }
    finally {
        Remove-Item $pfxPath -Force -ErrorAction SilentlyContinue
    }
}

function Invoke-RedShieldAuthenticodeSign([string]$FilePath) {
    if (-not $script:RedShieldSigningThumbprint) { return }
    if (-not (Test-Path $FilePath)) { throw "Cannot sign missing file: $FilePath" }

    & $script:RedShieldSignTool sign /sha1 $script:RedShieldSigningThumbprint /s My /fd SHA256 /tr http://timestamp.digicert.com /td SHA256 $FilePath
    if ($LASTEXITCODE -ne 0) { throw "Authenticode signing failed: $FilePath (exit $LASTEXITCODE)" }

    & $script:RedShieldSignTool verify /pa /all $FilePath
    if ($LASTEXITCODE -ne 0) { throw "Authenticode verification failed: $FilePath" }

    Write-Host "Authenticode signature verified: $([System.IO.Path]::GetFileName($FilePath))"
}

if ($script:RedShieldSigningThumbprint) {
    Invoke-RedShieldAuthenticodeSign (Join-Path $publishDir 'KhangSinhVirus.exe')
    Invoke-RedShieldAuthenticodeSign (Join-Path $publishDir 'Tools\KhangSinhVirus.OfficeEngine.exe')
}

'@
$build = $build.Replace($publishMarker, $publishMarker + [Environment]::NewLine + $signingSetup)

$setupMarker = @'
if (-not (Test-Path $setup)) { throw "Inno Setup trả về thành công nhưng không tìm thấy $setup" }
'@
if (-not $build.Contains($setupMarker)) { throw 'Không tìm thấy điểm ký số Setup sau Inno Setup.' }

$setupSigning = @'
if ($script:RedShieldSigningThumbprint) {
    Invoke-RedShieldAuthenticodeSign $setup
    $signedMarker = Join-Path $distDir 'RED-SHIELD-AUTHENTICODE-SIGNED.txt'
    Set-Content -Path $signedMarker -Value ("Publisher certificate thumbprint: " + $script:RedShieldSigningThumbprint) -Encoding ascii
    Remove-Item ("Cert:\CurrentUser\My\" + $script:RedShieldSigningThumbprint) -Force -ErrorAction SilentlyContinue
}
else {
    Remove-Item (Join-Path $distDir 'RED-SHIELD-AUTHENTICODE-SIGNED.txt') -Force -ErrorAction SilentlyContinue
    Write-Warning 'RED SHIELD Setup is unsigned. Configure the publisher certificate before making an official release.'
}
'@
$build = $build.Replace($setupMarker, $setupMarker + [Environment]::NewLine + $setupSigning)
Set-Content -Path $buildPath -Value $build -Encoding utf8
Write-Host 'Authenticode signing integration configured. A real CA-issued PFX is required to emit the signed release marker.'
