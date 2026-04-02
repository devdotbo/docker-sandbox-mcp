---
name: sandbox-mcp-diagnose
description: >-
  This skill should be used when the user reports problems with "sandbox MCP",
  "DOCKER_HOST not working", "MCP gateway fails in sandbox", "sandbox network
  blocked", "image not found in sandbox", "docker.sock permission denied",
  or needs to troubleshoot Docker Sandbox MCP setup issues.
version: 1.0.0
---

# Docker Sandbox MCP Diagnostics

Troubleshoot and fix Docker Sandbox MCP issues. Run the checks below in order --
most problems are caught in the first few steps.

## Quick Checks

Run these commands first. Each tests a specific layer of the setup.

**1. Docker Sandbox availability:**

```bash
docker sandbox version
```

If this fails, Docker Desktop needs updating or sandbox support is not enabled.

**2. Sandbox exists and is running:**

```bash
docker sandbox ls
```

The target sandbox must appear in the list. If missing, it was never created.

**3. Socket is accessible:**

```bash
ls -la "$HOME/.docker/sandboxes/vm/<sandbox-name>/docker.sock"
```

The socket file must exist and be a Unix socket (type `s` in ls output). If missing,
the sandbox is stopped or was not properly initialized.

**4. Sandbox Docker daemon responds:**

```bash
DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/<sandbox-name>/docker.sock" docker info
```

If this hangs or errors, the sandbox VM's Docker daemon is unhealthy.

**5. Image is present in sandbox:**

```bash
DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/<sandbox-name>/docker.sock" docker images
```

The MCP server image must appear. If missing, run the sync-image.sh script.

**6. Gateway can start a container:**

```bash
DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/<sandbox-name>/docker.sock" \
    docker run --rm <image> echo "OK"
```

If this fails, the image is corrupt or has a bad entrypoint.

**7. Network policy is correct:**

```bash
docker sandbox exec <sandbox-name> bash -c 'curl -sS --max-time 5 https://<allowed-host>'
```

If this times out, the allowed host is not in the network policy allowlist.

**8. MCP server is registered:**

```bash
claude mcp list
```

The server must appear with the correct command line including DOCKER_HOST.

## Common Failures

| Problem | Quick Fix |
|---------|-----------|
| `docker sandbox: command not found` | Update Docker Desktop to a version with sandbox support |
| Sandbox not in list | `docker sandbox create --name <name> shell` |
| Socket file missing | `docker sandbox start <name>` |
| Permission denied on socket | Restart Docker Desktop; check user ownership |
| Image not in sandbox | `docker save <img> \| DOCKER_HOST=unix://... docker load` |
| Network timeout on allowed host | Re-apply policy: `docker sandbox network proxy <name> --policy deny --allow-host <host>` |
| Gateway error: server not found | Check catalog path and server name match in YAML |
| Container exits immediately | Check logs: `DOCKER_HOST=unix://... docker logs <container>` |
| Secret not injected | `docker mcp secret set <KEY>` |
| Stale container blocking startup | `DOCKER_HOST=unix://... docker rm -f <container>` |

## Full Diagnostic Procedure

When quick checks do not resolve the issue, run the full procedure:

**Step 1: Collect environment info.**

```bash
echo "Docker version:" && docker version --format '{{.Client.Version}}'
echo "Docker Desktop:" && docker info --format '{{.OperatingSystem}}'
echo "Sandbox version:" && docker sandbox version
echo "MCP version:" && docker mcp version
```

**Step 2: Inspect the sandbox VM state.**

```bash
DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/<sandbox-name>/docker.sock" docker info
DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/<sandbox-name>/docker.sock" docker ps -a
DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/<sandbox-name>/docker.sock" docker images
```

**Step 3: Check for port or name conflicts.**

```bash
DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/<sandbox-name>/docker.sock" \
    docker ps -a --format '{{.Names}} {{.Status}}'
```

Remove any exited containers that share the MCP server name.

**Step 4: Test the MCP server container directly.**

```bash
DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/<sandbox-name>/docker.sock" \
    docker run --rm -it <image> <entrypoint-command> --help
```

**Step 5: Check gateway registration.**

```bash
claude mcp list
# Verify the command includes DOCKER_HOST=unix://...
```

**Step 6: Test end-to-end.**

Ask the AI client to invoke a tool from the MCP server. Check both the client
output and the container logs for errors.

## Resetting (Nuclear Option)

If the setup is beyond repair, remove and recreate the sandbox:

```bash
# Remove the sandbox entirely
docker sandbox rm <sandbox-name>

# Recreate from scratch
docker sandbox create --name <sandbox-name> shell

# Re-run the full setup procedure
# (detect, sync image, lock network, register gateway)
```

This destroys all containers, images, and state inside the sandbox VM. The host
Docker daemon and other sandboxes are unaffected.

After recreating, follow the setup skill from Step 1 to rebuild the full
configuration.
