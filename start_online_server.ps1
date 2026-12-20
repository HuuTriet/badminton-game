<#
.SYNOPSIS
  Starts the Badminton Pro Global Online Server (WebSocket Relay + Matchmaking + Web Host)
  and optionally opens a FREE public HTTPS/WSS Cloudflare Tunnel so ANY phone/PC on ANY network
  worldwide (4G/5G/Wi-Fi/CGNAT) can connect immediately with ZERO port forwarding!
#>
param(
    [int]$Port = 8765,
    [switch]$PublicTunnel
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$serverPy = Join-Path $root "backend\online_server\server.py"

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "  BADMINTON PRO - GLOBAL ONLINE SERVER (ALL NETWORKS!)" -ForegroundColor Yellow
Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "Local WebSocket : ws://127.0.0.1:$Port/ws" -ForegroundColor Green
Write-Host "Health Endpoint : http://127.0.0.1:$Port/health" -ForegroundColor Green

$env:BADMINTON_ONLINE_PORT = "$Port"

if ($PublicTunnel) {
    $cf = (Get-Command cloudflared -ErrorAction SilentlyContinue).Source
    if (-not $cf) {
        $cf = Get-ChildItem "C:\Program Files (x86)\cloudflared\cloudflared.exe", "C:\Program Files\cloudflared\cloudflared.exe" -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
    }
    if (-not $cf) {
        Write-Host "`n[INFO] cloudflared not found. Installing via winget..." -ForegroundColor Yellow
        winget install --id Cloudflare.cloudflared -e --accept-package-agreements --accept-source-agreements
        $cf = Get-ChildItem "C:\Program Files (x86)\cloudflared\cloudflared.exe", "C:\Program Files\cloudflared\cloudflared.exe" -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
    }
    if ($cf) {
        Write-Host "`n[INFO] Starting Global Relay Server in background + Cloudflare Public HTTPS/WSS Tunnel..." -ForegroundColor Cyan
        $srvProc = Start-Process -FilePath "py" -ArgumentList $serverPy -PassThru
        Start-Sleep -Seconds 2
        Write-Host "`n[SHARE THIS URL] Open the https://xxxx.trycloudflare.com link in ANY browser (Phone/PC) OR paste it into Online Lobby!" -ForegroundColor Green
        Write-Host "Works on ALL 4G/5G/Wi-Fi networks, PCs, Phones, and Web Browsers worldwide!`n" -ForegroundColor Green
        try {
            & $cf tunnel --protocol http2 --url "http://127.0.0.1:$Port"
        } finally {
            if (-not $srvProc.HasExited) { $srvProc.Kill() }
        }
        exit 0
    } else {
        Write-Host "[WARN] cloudflared unavailable — starting local server only." -ForegroundColor Yellow
    }
}

& py $serverPy
