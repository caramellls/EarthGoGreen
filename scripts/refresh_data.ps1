param(
    [switch]$SkipFetch,
    [switch]$SkipApply
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$python = Join-Path $root "server\.venv\Scripts\python.exe"

if (-not (Test-Path $python)) {
    throw "Python venv tidak ditemukan: $python"
}

if (-not $SkipFetch) {
    Write-Host "== 1/4 Unduh data mentah ==" -ForegroundColor Green
    & $python scripts\fetch_raw_data.py
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Sebagian sumber gagal diunduh. Pipeline tetap memakai data mentah yang ada." -ForegroundColor Yellow
    }
} else {
    Write-Host "== 1/4 Unduh data mentah: dilewati ==" -ForegroundColor DarkGray
}

Write-Host "== 2/4 Olah snapshot bank sampah ==" -ForegroundColor Green
& $python scripts\build_bank_snapshot.py
if ($LASTEXITCODE -ne 0) { throw "build_bank_snapshot.py gagal. Snapshot lama tidak diubah." }

Write-Host "== 3/4 Olah data provinsi SIPSN ==" -ForegroundColor Green
& $python scripts\build_province_data.py
if ($LASTEXITCODE -ne 0) { throw "build_province_data.py gagal. snapshot provinsi tidak diubah." }

if (-not $SkipApply) {
    Write-Host "== 4/4 Terapkan snapshot ke database ==" -ForegroundColor Green
    & $python scripts\apply_snapshot.py
    if ($LASTEXITCODE -ne 0) { throw "apply_snapshot.py gagal." }
} else {
    Write-Host "== 4/4 Terapkan snapshot: dilewati ==" -ForegroundColor DarkGray
}

Write-Host ""
Write-Host "Selesai. Snapshot bank : server\app\data\bank_sampah_snapshot.json" -ForegroundColor Green
Write-Host "          Snapshot provinsi: server\app\data\province_waste.json" -ForegroundColor Green
