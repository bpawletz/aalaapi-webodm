<#
.SYNOPSIS
    Stops the WebODM / NodeODM containers and the WSL2 keepalive process.
    Preserves all WebODM volumes and project data.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"

$distro = "Debian"
$webodmDir = "/home/bpawletz/WebODM"
$winOverride = Join-Path $PSScriptRoot "docker-compose.aalaapi.yml"
$wslOverride = (wsl -d $distro -- wslpath -a ($winOverride -replace '\\', '/')).Trim()
$keepalivePidFile = Join-Path $env:TEMP "webodm-wsl-keepalive.pid"

Write-Host "Stopping WebODM / NodeODM containers..." -ForegroundColor Cyan
$composeCmd = @"
export WO_PORT=8000
export WO_HOST=localhost
export WO_DB_DIR=dbdata
export WO_MEDIA_DIR=appmedia
export WO_BROKER=redis://broker
if service docker status >/dev/null 2>&1; then
  cd '$webodmDir'
  docker compose -p webodm \
    -f docker-compose.yml \
    -f docker-compose.nodeodm.gpu.nvidia.yml \
    -f '$wslOverride' \
    stop
else
  echo "Docker is already stopped."
fi
"@
wsl -d $distro -- bash -c ($composeCmd -replace "`r`n", "`n")

if (Test-Path $keepalivePidFile) {
    $savedPid = (Get-Content $keepalivePidFile -ErrorAction SilentlyContinue | Select-Object -First 1)
    if ($savedPid) {
        $proc = Get-Process -Id $savedPid -ErrorAction SilentlyContinue
        if ($proc) {
            Stop-Process -Id $savedPid -Force -ErrorAction SilentlyContinue
            Write-Host "Stopped WSL2 keepalive (PID $savedPid)." -ForegroundColor DarkGray
        }
    }
    Remove-Item $keepalivePidFile -Force -ErrorAction SilentlyContinue
}

Write-Host "WebODM / NodeODM stopped cleanly." -ForegroundColor Green
