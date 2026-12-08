<#
.SYNOPSIS
    Starts the GPU-accelerated WebODM / NodeODM processor in WSL2 Debian
    and exposes NodeODM on http://127.0.0.1:3000 for Aalaapi-Sky.

.PARAMETER NodeOnly
    Start only the GPU NodeODM processing container (port 3000) without the
    WebODM web UI, PostgreSQL, or Redis containers.

.PARAMETER BindHost
    Host interface to bind NodeODM port 3000 to (default: 127.0.0.1).
    Use 0.0.0.0 only if you need LAN access (recommended to also configure a token).

.PARAMETER Port
    Host port for NodeODM API (default: 3000).
#>
[CmdletBinding()]
param(
    [switch]$NodeOnly,
    [string]$BindHost = "127.0.0.1",
    [int]$Port = 3000
)

$ErrorActionPreference = "Stop"

$distro = "Debian"
$webodmDir = "/home/bpawletz/WebODM"
$winOverride = Join-Path $PSScriptRoot "docker-compose.aalaapi.yml"
$wslOverride = (wsl -d $distro -- wslpath -a ($winOverride -replace '\\', '/')).Trim()
$keepalivePidFile = Join-Path $env:TEMP "webodm-wsl-keepalive.pid"

Write-Host "[1/4] Ensuring WSL2 ($distro) keepalive is running..." -ForegroundColor Cyan
$keepaliveRunning = $false
if (Test-Path $keepalivePidFile) {
    $savedPid = (Get-Content $keepalivePidFile -ErrorAction SilentlyContinue | Select-Object -First 1)
    if ($savedPid -and (Get-Process -Id $savedPid -ErrorAction SilentlyContinue)) {
        $keepaliveRunning = $true
    }
}
if (-not $keepaliveRunning) {
    # Keeps WSL2 Debian alive in a detached background process so Windows does not
    # auto-suspend Docker when this PowerShell window closes.
    $startup = New-CimInstance -ClassName Win32_ProcessStartup -Property @{ ShowWindow = [uint16]0 } -ClientOnly
    $res = Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{
        CommandLine = "wsl.exe -d $distro -- sleep infinity"
        ProcessStartupInformation = $startup
    }
    if ($res.ReturnValue -ne 0 -or -not $res.ProcessId) {
        throw "Failed to start detached WSL2 keepalive (ReturnValue=$($res.ReturnValue))."
    }
    Set-Content -Path $keepalivePidFile -Value $res.ProcessId
    Write-Host "      Started detached WSL2 keepalive (PID $($res.ProcessId))" -ForegroundColor DarkGray
} else {
    Write-Host "      WSL2 keepalive already running (PID $savedPid)" -ForegroundColor DarkGray
}

Write-Host "[2/4] Starting Docker daemon in WSL2 ($distro)..." -ForegroundColor Cyan
wsl -d $distro -u root -- bash -c "service docker status >/dev/null 2>&1 || service docker start"
if ($LASTEXITCODE -ne 0) {
    throw "Failed to start Docker daemon in WSL2 ($distro)."
}

Write-Host "[3/4] Launching GPU-accelerated NodeODM ($(if ($NodeOnly) { 'NodeODM only' } else { 'Full WebODM + NodeODM' }))..." -ForegroundColor Cyan
$targetService = if ($NodeOnly) { "node-odm" } else { "" }

$composeCmd = @"
export WO_PORT=8000
export WO_HOST=localhost
export WO_DB_DIR=dbdata
export WO_MEDIA_DIR=appmedia
export WO_BROKER=redis://broker
export WO_DEBUG=NO
export WO_DEV=NO
export NODEODM_BIND_HOST='$BindHost'
export NODEODM_PORT='$Port'
cd '$webodmDir'
docker compose -p webodm \
  -f docker-compose.yml \
  -f docker-compose.nodeodm.gpu.nvidia.yml \
  -f '$wslOverride' \
  up -d $targetService
"@

wsl -d $distro -- bash -c ($composeCmd -replace "`r`n", "`n")
if ($LASTEXITCODE -ne 0) {
    throw "docker compose up failed."
}

Write-Host "[4/4] Waiting for NodeODM API at http://127.0.0.1:$Port/info ..." -ForegroundColor Cyan
$ready = $false
$info = $null
for ($i = 0; $i -lt 30; $i++) {
    try {
        $info = Invoke-RestMethod -Uri "http://127.0.0.1:$Port/info" -TimeoutSec 3
        $ready = $true
        break
    } catch {
        Start-Sleep -Seconds 1
    }
}

if (-not $ready) {
    Write-Warning "NodeODM did not respond on http://127.0.0.1:$Port/info within 30 seconds. Check logs with: wsl -d $distro -- docker logs webodm-node-odm-1"
    exit 1
}

Write-Host ""
Write-Host "NodeODM GPU Processor is ONLINE!" -ForegroundColor Green
Write-Host "  Aalaapi-Sky URL : http://127.0.0.1:$Port" -ForegroundColor White
if (-not $NodeOnly) {
    Write-Host "  WebODM Web UI   : http://localhost:8000" -ForegroundColor White
}
Write-Host "  NodeODM Version : $($info.version) (Engine: $($info.engine) $($info.engineVersion))" -ForegroundColor Gray
Write-Host "  Max Concurrency : $($info.maxParallelTasks)" -ForegroundColor Gray
Write-Host "  Task Queue      : $($info.taskQueueCount)" -ForegroundColor Gray
