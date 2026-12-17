param(
    [string]$Model = "gemini-3.5-flash-lite"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$envPath = Join-Path $root "server\.env"

if (-not (Test-Path $envPath)) {
    throw "server\.env tidak ditemukan. Jalankan dari repository EarthGoGreen."
}

Write-Host "Masukkan Gemini API key (input tidak akan ditampilkan):" -ForegroundColor Cyan
$secure = Read-Host -AsSecureString
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
try {
    $key = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
} finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
}

$key = $key.Trim()
if ($key.Length -lt 20) {
    throw "API key terlalu pendek. Salin ulang key dari Google AI Studio."
}

Write-Host "Memvalidasi API key..." -ForegroundColor Yellow
try {
    $uri = "https://generativelanguage.googleapis.com/v1beta/models"
    $headers = @{ "x-goog-api-key" = $key }
    $models = Invoke-RestMethod -Uri $uri -Headers $headers -Method Get -TimeoutSec 20
    if (-not $models.models) { throw "Tidak ada model yang tersedia untuk key ini." }
    $names = $models.models.name
    if ($names -notcontains "models/$Model") {
        throw "Model $Model tidak tersedia untuk key ini. Pilih model lain dengan -Model."
    }
    Write-Host "API key valid. Model $Model tersedia." -ForegroundColor Green
} catch {
    throw "API key gagal divalidasi. Periksa key dan koneksi internet. Detail: $($_.Exception.Message)"
}

$lines = Get-Content $envPath
$updated = $false
$output = foreach ($line in $lines) {
    if ($line -match "^\s*GEMINI_API_KEY\s*=") {
        $updated = $true
        "GEMINI_API_KEY=$key"
    } elseif ($line -match "^\s*GEMINI_MODEL\s*=") {
        "GEMINI_MODEL=$Model"
    } else {
        $line
    }
}
if (-not $updated) {
    $output += "GEMINI_API_KEY=$key"
    $output += "GEMINI_MODEL=$Model"
}

$utf8 = New-Object System.Text.UTF8Encoding($false)
[IO.File]::WriteAllLines($envPath, [string[]]$output, $utf8)

Write-Host "server\.env diperbarui. Restart backend agar mode Gemini aktif." -ForegroundColor Green
Write-Host "Dari folder root: .\scripts\run_server.ps1" -ForegroundColor Green
