# Local GPU WebODM / NodeODM Processor (for Aalaapi-Sky)

This workspace manages the local **NVIDIA GPU-accelerated NodeODM + WebODM** processor running in **WSL2 Debian (Docker Engine)** and exposes NodeODM on **`http://127.0.0.1:3000`** for direct photo submission from **Aalaapi-Sky**.

## Quick Start

From PowerShell in this directory (`c:\Users\bpawl\OneDrive\code\webodm`):

```powershell
# Start full WebODM (UI on :8000) + GPU NodeODM (API on :3000)
.\start.ps1

# Or start ONLY the GPU NodeODM processor (port 3000, lighter RAM usage)
.\start.ps1 -NodeOnly

# Check container status, GPU visibility, and NodeODM /info probe
.\status.ps1

# Stop containers cleanly (preserves all WebODM project volumes)
.\stop.ps1
```

## Connecting Aalaapi-Sky

Aalaapi-Sky's NodeODM connector (`tools/companion/nodeodm_client.js`) defaults to:

- **URL**: `http://127.0.0.1:3000`
- **Token**: *(none required when bound to `127.0.0.1`)*

Once `.\start.ps1` reports `NodeODM GPU Processor is ONLINE!`, Aalaapi-Sky will automatically detect the live GPU processor instead of using the offline simulation fallback.

## Architecture Notes

- Uses the existing WSL2 Debian Docker installation (`/home/bpawletz/WebODM`) and preserves `webodm_dbdata` and `webodm_appmedia` volumes.
- `docker-compose.aalaapi.yml` adds the `127.0.0.1:3000:3000` port mapping to `node-odm` (`opendronemap/nodeodm:gpu`) so Windows apps like Aalaapi-Sky can reach it directly.
- `start.ps1` launches a hidden WSL2 keepalive (`wsl -d Debian -- sleep infinity`) so Windows does not auto-suspend WSL2 Debian and stop Docker when no WSL terminal is open.
