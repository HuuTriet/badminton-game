<#
.SYNOPSIS
    Bind a permanent 24/7 Cloud Server URL (Render / Fly.io / Koyeb) and rebuild all 3 shareable releases (Windows EXE, Android APK, Web HTML5)!
.EXAMPLE
    .\tools\set_cloud_server.ps1 -ServerUrl "https://badminton-pro-online.onrender.com"
    .\tools\set_cloud_server.ps1 -ServerUrl "https://badminton-pro-online.fly.dev"
#>
param(
    [Parameter(Mandatory = $false)]
    [string]$ServerUrl = ""
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

if ($ServerUrl.Trim() -ne "") {
    $u = $ServerUrl.Trim().TrimEnd("/")
    if ($u.StartsWith("https://")) { $ws = "wss://" + $u.Substring(8) }
    elseif ($u.StartsWith("http://")) { $ws = "ws://" + $u.Substring(7) }
    elseif ($u.StartsWith("wss://") -or $u.StartsWith("ws://")) { $ws = $u }
    else { $ws = "wss://" + $u }
    if (-not $ws.EndsWith("/ws")) { $ws = $ws + "/ws" }

    Set-Content -Path (Join-Path $root "data\online_server_default.txt") -Value $ws -NoNewline -Encoding UTF8
    New-Item -ItemType Directory -Force -Path (Join-Path $root "dist\windows") | Out-Null
    Set-Content -Path (Join-Path $root "dist\windows\online_server.txt") -Value $ws -NoNewline -Encoding UTF8
    Write-Host "[CloudBind] Baked 24/7 Online Server URL: $ws" -ForegroundColor Cyan
} else {
    $cur = (Get-Content (Join-Path $root "data\online_server_default.txt") -Raw).Trim()
    Write-Host "[CloudBind] Keeping existing Online Server URL: $cur" -ForegroundColor Cyan
}

$godot = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter "*console.exe" -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
if (-not $godot) { $godot = "$env:LOCALAPPDATA\Microsoft\WinGet\Links\godot.exe" }

New-Item -ItemType Directory -Force -Path "$root\dist\web","$root\dist\windows","$root\dist\android","$root\releases" | Out-Null

Write-Host "[1/3] Exporting Web (HTML5)..." -ForegroundColor Yellow
& $godot --headless --path $root --export-release "Web (All Browsers - PC & Mobile)" "$root\dist\web\index.html"
if ($LASTEXITCODE -ne 0) { throw "Web export failed ($LASTEXITCODE)" }

Write-Host "[2/3] Exporting Windows Desktop (BadmintonPro.exe)..." -ForegroundColor Yellow
& $godot --headless --path $root --export-release "Windows Desktop" "$root\dist\windows\BadmintonPro.exe"
if ($LASTEXITCODE -ne 0) { throw "Windows export failed ($LASTEXITCODE)" }

Write-Host "[3/3] Exporting Android APK (BadmintonPro.apk)..." -ForegroundColor Yellow
& $godot --headless --path $root --export-release "Android APK (Mobile)" "$root\dist\android\BadmintonPro.apk"
if ($LASTEXITCODE -ne 0) { throw "Android export failed ($LASTEXITCODE)" }

# Ensure dist/windows/online_server.txt matches data/online_server_default.txt
Copy-Item -Force "$root\data\online_server_default.txt" "$root\dist\windows\online_server.txt"

# Package clean ZIP/APK releases with Python zipfile (reliable UTF-8 & deflate)
& py -c @"
import shutil, zipfile
from pathlib import Path
root = Path(r'$root')
rel = root / 'releases'
rel.mkdir(exist_ok=True)

win_zip = rel / 'BadmintonPro-Windows-PC.zip'
with zipfile.ZipFile(win_zip, 'w', zipfile.ZIP_DEFLATED, compresslevel=6) as zf:
    for p in sorted((root / 'dist' / 'windows').rglob('*')):
        if p.is_file():
            zf.write(p, Path('BadmintonPro-Windows-PC') / p.relative_to(root / 'dist' / 'windows'))

web_zip = rel / 'BadmintonPro-Web-HTML5.zip'
with zipfile.ZipFile(web_zip, 'w', zipfile.ZIP_DEFLATED, compresslevel=6) as zf:
    for p in sorted((root / 'dist' / 'web').rglob('*')):
        if p.is_file():
            zf.write(p, p.relative_to(root / 'dist' / 'web'))

shutil.copy2(root / 'dist' / 'android' / 'BadmintonPro.apk', rel / 'BadmintonPro-Android.apk')
for f in [win_zip, web_zip]:
    with zipfile.ZipFile(f, 'r') as zf:
        bad = zf.testzip()
        assert bad is None, f'Corrupt entry {bad} in {f}'
print('PACKAGED_OK', win_zip.stat().st_size, web_zip.stat().st_size, (rel / 'BadmintonPro-Android.apk').stat().st_size)
"@
if ($LASTEXITCODE -ne 0) { throw "Packaging failed" }

# Verify Android APK signature if apksigner is installed
$apksigner = Get-ChildItem "$env:LOCALAPPDATA\Android\Sdk\build-tools" -Recurse -Filter "apksigner.bat" -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName
if ($apksigner) {
    $prevEA = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    & $apksigner verify "$root\releases\BadmintonPro-Android.apk" 2>&1 | Out-Null
    $apkExit = $LASTEXITCODE
    $ErrorActionPreference = $prevEA
    if ($apkExit -ne 0) { throw "APK signature verify failed ($apkExit)" }
    Write-Host "[Verify] Android APK signature verified OK!" -ForegroundColor Green
}

Write-Host "[DONE] All 3 releases built & verified in $root\releases!" -ForegroundColor Green
Get-ChildItem "$root\releases" | Select-Object Name, @{N="MB";E={[math]::Round($_.Length/1MB,2)}} | Format-Table -AutoSize
