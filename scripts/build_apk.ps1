param(
    [string]$ApiBaseUrl = "https://walks-rochester-adam-andrews.trycloudflare.com",
    [string]$GoogleServerClientId = "295525966709-qcfcu0v4h59rass9eptdapl3g9s8ah6g.apps.googleusercontent.com"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot

if ([string]::IsNullOrWhiteSpace($ApiBaseUrl)) {
    throw "ApiBaseUrl kosong."
}

Write-Host "Membangun APK release dengan API_BASE_URL=$ApiBaseUrl" -ForegroundColor Green
Set-Location (Join-Path $root "app")
$env:HTTP_PROXY = ""
$env:HTTPS_PROXY = ""
$env:NO_PROXY = "*"

flutter build apk --release --dart-define="API_BASE_URL=$ApiBaseUrl" --dart-define="GOOGLE_SERVER_CLIENT_ID=$GoogleServerClientId"

if ($LASTEXITCODE -ne 0) {
    throw "flutter build apk gagal (exit $LASTEXITCODE). APK lama tidak diganti."
}

$apk = Join-Path $root "app\build\app\outputs\flutter-apk\app-release.apk"

$venvPython = Join-Path $root "server\.venv\Scripts\python.exe"
$python = if (Test-Path $venvPython) { $venvPython } else { "python" }
& $python (Join-Path $root "scripts\audit_apk.py") $apk
if ($LASTEXITCODE -ne 0) {
    throw "Audit keamanan APK gagal (exit $LASTEXITCODE). APK tidak disalin ke dist."
}

$versionMatch = Select-String -Path (Join-Path $root "app\pubspec.yaml") -Pattern '^version:\s*(\S+)\s*$' |
    Select-Object -First 1
if (-not $versionMatch) {
    throw "Versi di app/pubspec.yaml tidak ditemukan."
}
$versionName = ($versionMatch.Matches[0].Groups[1].Value -split '\+')[0]
$distDir = Join-Path $root "dist"
New-Item -ItemType Directory -Force -Path $distDir | Out-Null
$distApk = Join-Path $distDir "EarthGoGreen-$versionName.apk"
Copy-Item -Path $apk -Destination $distApk -Force

$hash = (Get-FileHash $distApk -Algorithm SHA256).Hash
$size = (Get-Item $distApk).Length
$buildTools = Get-ChildItem "$env:LOCALAPPDATA\Android\Sdk\build-tools" -Directory -ErrorAction SilentlyContinue |
    Sort-Object Name -Descending |
    Select-Object -First 1
$sha1 = "tidak dicek"
if ($buildTools) {
    $apksigner = Join-Path $buildTools.FullName "apksigner.bat"
    if (Test-Path $apksigner) {
        $sha1 = (& $apksigner verify --print-certs $distApk | Select-String "SHA-1 digest" | Select-Object -First 1).Line.Trim()
    }
}

Write-Host ""
Write-Host "APK siap : $distApk" -ForegroundColor Green
Write-Host "Ukuran   : $size byte" -ForegroundColor Green
Write-Host "SHA-256  : $hash" -ForegroundColor Green
Write-Host "Sertifikat: $sha1" -ForegroundColor Green

exit 0
