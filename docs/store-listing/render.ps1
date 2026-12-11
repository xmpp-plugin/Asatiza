# Renders the Google Play graphics with headless Chrome (or Edge).
#   output/feature-graphic-1024x500.png
#   output/screenshot-0N-1620x2880.png for every raw/0N.png that exists (N = 1..6)
# Run from anywhere:  powershell -ExecutionPolicy Bypass -File docs\store-listing\render.ps1

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$out = Join-Path $here 'output'
New-Item -ItemType Directory -Force $out | Out-Null

$browser = @(
  'C:\Program Files\Google\Chrome\Application\chrome.exe',
  'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
) | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $browser) { throw 'Chrome or Edge not found.' }

$profileDir = Join-Path $env:TEMP 'asatiza-render'
$base = 'file:///' + ($here -replace '\\', '/')

function Invoke-Render([string]$page, [string]$file, [int]$w, [int]$h, [int]$scale) {
  $argList = @('--headless=new', '--disable-gpu', '--hide-scrollbars', '--allow-file-access-from-files',
    "--user-data-dir=$profileDir", "--force-device-scale-factor=$scale", "--window-size=$w,$h",
    '--virtual-time-budget=3000', "--screenshot=$(Join-Path $out $file)", "$base/$page")
  Start-Process -FilePath $browser -ArgumentList $argList -Wait -NoNewWindow 2>$null
  Write-Host "Rendered $file"
}

Invoke-Render 'feature-graphic.html' 'feature-graphic-1024x500.png' 1024 500 1

foreach ($n in 1..6) {
  if (Test-Path (Join-Path $here "raw\0$n.png")) {
    Invoke-Render "screenshot.html?n=$n" "screenshot-0$n-1620x2880.png" 540 960 3
  }
}
