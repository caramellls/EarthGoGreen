param(
    [int]$Port = 8000
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location (Join-Path $root "server")

$lanIp = Get-NetIPAddress -AddressFamily IPv4 |
    Where-Object {
        $_.IPAddress -notlike "127.*" -and
        $_.IPAddress -notlike "169.254.*" -and
        $_.InterfaceAlias -notlike "*vEthernet*" -and
        $_.InterfaceAlias -notlike "*Loopback*"
    } |
    Sort-Object -Property @{ Expression = { if ($_.InterfaceAlias -like "Wi-Fi*") { 0 } else { 1 } } } |
    Select-Object -First 1 -ExpandProperty IPAddress

if ($lanIp) {
    Write-Host "Server berjalan di http://${lanIp}:${Port} untuk HP di Wi-Fi yang sama." -ForegroundColor Green
    Write-Host "Jika HP tidak bisa terhubung, izinkan port ${Port} di Windows Firewall." -ForegroundColor Yellow
}

.\.venv\Scripts\python.exe -m uvicorn app.main:app --host 0.0.0.0 --port $Port
