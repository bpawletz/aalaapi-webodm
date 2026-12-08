<#
.SYNOPSIS
    Checks the status of WSL2 Docker, GPU passthrough, NodeODM API (:3000),
    and WebODM Web UI (:8000).
#>
[CmdletBinding()]
param(
    [int]$Port = 3000
)

$distro = "Debian"

Write-Host "=== Docker Containers (WSL2 $distro) ===" -ForegroundColor Cyan
wsl -d $distro -- bash -c "if service docker status >/dev/null 2>&1; then docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}'; else echo 'Docker is NOT running.'; fi"

Write-Host ""
Write-Host "=== GPU Inside NodeODM Container ===" -ForegroundColor Cyan
wsl -d $distro -- bash -c "if docker ps --format '{{.Names}}' 2>/dev/null | grep -q '^webodm-node-odm-1$'; then docker exec webodm-node-odm-1 nvidia-smi --query-gpu=name,memory.used,memory.total,utilization.gpu --format=csv,noheader 2>&1; else echo 'webodm-node-odm-1 is not running.'; fi"

Write-Host ""
Write-Host "=== NodeODM API Probe (http://127.0.0.1:$Port/info) ===" -ForegroundColor Cyan
try {
    $info = Invoke-RestMethod -Uri "http://127.0.0.1:$Port/info" -TimeoutSec 3
    Write-Host "ONLINE - NodeODM v$($info.version) | Engine: $($info.engine) $($info.engineVersion) | Queue: $($info.taskQueueCount) | MaxParallel: $($info.maxParallelTasks)" -ForegroundColor Green
} catch {
    Write-Host "OFFLINE - $($_.Exception.Message)" -ForegroundColor Red
}

Write-Host ""
Write-Host "=== WebODM Web UI (http://localhost:8000) ===" -ForegroundColor Cyan
try {
    $resp = Invoke-WebRequest -Uri "http://localhost:8000" -UseBasicParsing -TimeoutSec 3
    Write-Host "ONLINE - HTTP $($resp.StatusCode)" -ForegroundColor Green
} catch {
    Write-Host "OFFLINE or starting - $($_.Exception.Message)" -ForegroundColor Yellow
}
