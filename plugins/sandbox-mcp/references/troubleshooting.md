# Troubleshooting Reference

## Common Issues

| Symptom | Diagnosis | Root Cause | Fix |
|---------|-----------|------------|-----|
| `docker sandbox: command not found` | Run `docker --version` and check Docker Desktop version | Docker Desktop is too old or sandbox feature not enabled | Update Docker Desktop to a version with sandbox support; enable the sandbox feature in settings |
| Socket not found at expected path | Check `ls ~/.docker/sandboxes/vm/<name>/docker.sock` | Sandbox exists but is not currently running | Start the sandbox: `docker sandbox start <name>` |
| `permission denied` on docker.sock | Check `ls -la` on the socket file | File permissions do not allow current user to access the socket | Verify your user owns the socket; restart Docker Desktop if permissions are stale |
| Image not found when gateway starts | Run `DOCKER_HOST=unix://... docker images` inside the sandbox | Image was built on host but never transferred to sandbox | Run `sync-image.sh <image> <sandbox-name>` to transfer the image |
| Gateway connects but tool calls fail with network errors | Run `DOCKER_HOST=unix://... docker logs <container>` to see the server logs | Network deny policy is blocking the MCP server's required API endpoint | Add the required host: `docker sandbox network proxy <name> --policy deny --allow-host <host>` |
| `server not found` error from gateway | Check `docker mcp catalog list` and verify the server name | Catalog path is wrong, server name does not match, or catalog was not loaded | Verify `--additional-catalog` path is correct and server name in YAML matches `--servers` flag |
| Secrets not available inside the MCP server | Run `docker mcp secret list` and check for the expected key | Secret was never set or was set on host daemon instead of via MCP | Run `docker mcp secret set <KEY>` -- the gateway injects secrets into the container at runtime |
| Container exits immediately after starting | Check `DOCKER_HOST=unix://... docker ps -a` for exit code, then `docker logs` | Missing required environment variable, bad entrypoint command, or crash on startup | Inspect logs for the error message; ensure all required env vars and secrets are configured |
| Image transfer is very slow | Check image size with `docker images <image>` | Image is very large (multi-GB) | Use multi-stage builds to reduce image size; only include runtime dependencies |
| Sandbox not listed in `docker sandbox ls` | Run `docker sandbox ls` and check output | Sandbox was never created | Create it: `docker sandbox create --name <name> shell` |
| Gateway hangs on startup, never becomes ready | Check for leftover containers: `DOCKER_HOST=unix://... docker ps -a` | Stale container from a previous failed run is occupying the name or port | Remove the stale container: `DOCKER_HOST=unix://... docker rm -f <container-name>` |

## Diagnostic Command Quick Reference

```bash
# Check sandbox exists and is running
docker sandbox ls

# Check sandbox socket
ls -la ~/.docker/sandboxes/vm/<name>/docker.sock

# List images inside sandbox
DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/<name>/docker.sock" docker images

# List containers inside sandbox
DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/<name>/docker.sock" docker ps -a

# Check container logs inside sandbox
DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/<name>/docker.sock" docker logs <container>

# Test network connectivity from sandbox
docker sandbox exec <name> bash -c 'curl -sS --max-time 5 https://target-host.com'

# Check MCP catalog
docker mcp catalog list

# Check MCP secrets
docker mcp secret list

# Check registered MCP servers in Claude Code
claude mcp list
```
