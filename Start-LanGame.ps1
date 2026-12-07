param(
    [int]$Port = 8769,
    [switch]$NoBrowser
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $Root 'server\HttpServer.ps1')
. (Join-Path $Root 'server\Game.ps1')
. (Join-Path $Root 'server\Routes.ps1')

$ip = Get-LanIpAddress
Write-Host ''
Write-Host '  LAN Game - Tic-Tac-Toe' -ForegroundColor Cyan
Write-Host '  ----------------------' -ForegroundColor Cyan
Write-Host "  HP/TV : http://${ip}:$Port/" -ForegroundColor Yellow
Write-Host ''
if (-not $NoBrowser) { Start-Process "http://localhost:$Port/" }

try {
    Start-LanGameServer -Port $Port -Handler {
        param($req, $stream)
        Invoke-LanGameRoute -Request $req -Stream $stream -Root $Root -Port $Port
    }
} catch [System.Net.Sockets.SocketException] {
    Write-Host "Tidak bisa memakai port $Port. Coba -Port 8770." -ForegroundColor Red
} finally {
    Write-Host 'Server berhenti.' -ForegroundColor DarkGray
}
