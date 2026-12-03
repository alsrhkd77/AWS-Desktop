<#
.SYNOPSIS
  Builds a release and packs it into build\dist\AWS-Desktop-<version>-windows-x64.zip.

.DESCRIPTION
  Unsigned by default. To sign aws_desktop.exe and the bundled DLLs first, set:
    WINDOWS_SIGN_CERT_SHA1   thumbprint of a code-signing certificate in the
                             current user's store (signtool must be on PATH)
    WINDOWS_SIGN_TIMESTAMP   optional RFC 3161 timestamp URL
                             (default http://timestamp.digicert.com)

.EXAMPLE
  ./scripts/package_windows.ps1
#>
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$flutter = if (Get-Command fvm -ErrorAction SilentlyContinue) { @('fvm', 'flutter') } else { @('flutter') }
$version = (Select-String -Path pubspec.yaml -Pattern '^version:\s*([^+\s]+)').Matches[0].Groups[1].Value

& $flutter[0] $flutter[1..($flutter.Length - 1)] build windows --release
if ($LASTEXITCODE -ne 0) { throw "flutter build failed ($LASTEXITCODE)" }

$release = Join-Path $root 'build\windows\x64\runner\Release'

if ($env:WINDOWS_SIGN_CERT_SHA1) {
  $timestamp = if ($env:WINDOWS_SIGN_TIMESTAMP) { $env:WINDOWS_SIGN_TIMESTAMP } else { 'http://timestamp.digicert.com' }
  $targets = Get-ChildItem $release -Recurse -Include *.exe, *.dll | ForEach-Object FullName
  signtool sign /sha1 $env:WINDOWS_SIGN_CERT_SHA1 /fd SHA256 /tr $timestamp /td SHA256 $targets
  if ($LASTEXITCODE -ne 0) { throw "signtool failed ($LASTEXITCODE)" }
  Write-Host "Signed $($targets.Count) files."
} else {
  Write-Host 'Not signed: WINDOWS_SIGN_CERT_SHA1 is not set. SmartScreen may warn on first run.'
}

$dist = Join-Path $root 'build\dist'
New-Item -ItemType Directory -Force $dist | Out-Null
$zip = Join-Path $dist "AWS-Desktop-$version-windows-x64.zip"
if (Test-Path $zip) { Remove-Item $zip }

# The zip holds one AWS-Desktop folder, so unpacking doesn't scatter files.
$staging = Join-Path $dist 'AWS-Desktop'
if (Test-Path $staging) { Remove-Item $staging -Recurse -Force }
Copy-Item $release $staging -Recurse
Compress-Archive -Path $staging -DestinationPath $zip
Remove-Item $staging -Recurse -Force

Write-Host "Created $zip"
