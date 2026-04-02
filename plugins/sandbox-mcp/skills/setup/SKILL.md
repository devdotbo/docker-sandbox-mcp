---
name: sandbox-mcp-setup
description: >-
  This skill should be used when the user asks to "run MCP in a sandbox",
  "sandbox an MCP server", "isolate MCP with Docker", "set up Docker sandbox
  for MCP", "DOCKER_HOST redirect", "run MCP inside a VM", "secure MCP server",
  mentions "docker sandbox mcp", or wants to run any Docker MCP Toolkit server
  inside a Docker Sandbox VM for maximum isolation.
version: 1.0.0
---

# Docker Sandbox MCP Setup

Run any Docker MCP Toolkit server inside a Docker Sandbox VM using the DOCKER_HOST
socket redirect technique for maximum isolation.

## How It Works

1. **Sandbox exposes a Docker socket.** Each Docker Sandbox VM runs its own Docker
   daemon and exposes the socket at `~/.docker/sandboxes/vm/<name>/docker.sock`.

2. **DOCKER_HOST redirects all Docker API calls.** Setting `DOCKER_HOST` to the
   sandbox socket causes the Docker CLI (and anything using the Docker API) to
   target the VM's daemon instead of the host daemon.

3. **The MCP Gateway launches containers inside the VM.** When the gateway runs with
   `DOCKER_HOST` pointed at the sandbox, every `docker run` it performs creates
   containers inside the VM -- not on the host.

4. **Network policy locks egress.** The sandbox proxy enforces deny-by-default
   networking, allowing only explicitly listed hosts.

## Prerequisites

- Docker Desktop with `docker sandbox` command support
- Docker MCP Toolkit (`docker mcp` commands)
- An MCP server image (already built)
- A catalog YAML file for the MCP server

Verify prerequisites:

```bash
docker sandbox version
docker mcp version
```

Both commands must succeed before proceeding.

## Decision Tree

Use this to determine the best isolation tier:

```
Is `docker sandbox version` available?
  YES --> DOCKER_HOST redirect (this guide) -- VM isolation, best security
  NO  --> Is `docker mcp version` available?
            YES --> Plain Docker MCP -- container isolation, good security
            NO  --> Bare host fallback -- no isolation, warn the user
```

Always prefer the sandbox path when available. Fall back only when the required
Docker features are missing.

## Step 0: Create a Sandbox (if needed)

If the sandbox does not already exist, create one:

```bash
docker sandbox create --name <sandbox-name> shell
```

Verify it appears in the list:

```bash
docker sandbox ls
```

The sandbox starts automatically after creation. If it was created previously and
is stopped, start it:

```bash
docker sandbox start <sandbox-name>
```

## Step 1: Detect the Sandbox

Use the detection script to locate the Docker socket:

```bash
SOCKET=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/detect-sandbox.sh" <sandbox-name>)
echo "Socket: $SOCKET"
```

Or detect manually:

```bash
# Verify sandbox exists
docker sandbox ls | grep <sandbox-name>

# Check socket path
SOCKET="$HOME/.docker/sandboxes/vm/<sandbox-name>/docker.sock"
ls -la "$SOCKET"

# Test connectivity to the sandbox Docker daemon
DOCKER_HOST="unix://$SOCKET" docker info
```

The socket path is needed for all subsequent steps.

## Step 2: Transfer the Image

The MCP server image exists on the host Docker daemon. It must be transferred
into the sandbox VM's Docker daemon.

Use the sync script:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/sync-image.sh" <image> <sandbox-name>
```

Or transfer manually:

```bash
# Save from host, load into sandbox
docker save <image> | DOCKER_HOST="unix://$SOCKET" docker load

# Verify the image is present in the sandbox
DOCKER_HOST="unix://$SOCKET" docker images | grep <image>
```

For large images, this transfer may take a minute. Consider slimming images with
multi-stage Docker builds if transfer time is a concern.

## Step 3: Lock Down Networking

Apply deny-by-default network policy with allowlisted hosts:

Use the lock script:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/lock-network.sh" <sandbox-name> <allowed-host-1> [allowed-host-2] ...
```

Or apply manually:

```bash
docker sandbox network proxy <sandbox-name> \
    --policy deny \
    --allow-host <allowed-host-1> \
    --allow-host <allowed-host-2>
```

Verify the policy is active:

```bash
# This should fail (blocked host)
docker sandbox exec <sandbox-name> bash -c 'curl -sS --max-time 5 https://example.com' 2>&1

# This should succeed (allowed host)
docker sandbox exec <sandbox-name> bash -c 'curl -sS --max-time 5 https://<allowed-host-1>' 2>&1
```

## Step 4: Register the MCP Gateway

This is the key step. Register the MCP server with your AI client, using
`DOCKER_HOST` to redirect the gateway into the sandbox.

**Claude Code:**

```bash
claude mcp add -s user <server-name> -- \
    env DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/<sandbox-name>/docker.sock" \
    docker mcp gateway run \
        --servers <server-name> \
        --additional-catalog <catalog-path>
```

**Cursor (settings.json):**

```json
{
  "mcpServers": {
    "<server-name>": {
      "command": "env",
      "args": [
        "DOCKER_HOST=unix:///Users/<you>/.docker/sandboxes/vm/<sandbox-name>/docker.sock",
        "docker", "mcp", "gateway", "run",
        "--servers", "<server-name>",
        "--additional-catalog", "<catalog-path>"
      ]
    }
  }
}
```

**Codex:**

```bash
codex mcp add --name <server-name> -- \
    env DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/<sandbox-name>/docker.sock" \
    docker mcp gateway run \
        --servers <server-name> \
        --additional-catalog <catalog-path>
```

**Generic (any stdio-based MCP client):**

The command pattern is always the same -- prefix the gateway command with
`env DOCKER_HOST="unix://<socket-path>"`:

```bash
env DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/<sandbox-name>/docker.sock" \
    docker mcp gateway run \
        --servers <server-name> \
        --additional-catalog <catalog-path>
```

## Step 5: Verify

After registration, verify the setup:

```bash
# Check the server is registered
claude mcp list

# Check containers are running inside the sandbox (not on host)
DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/<sandbox-name>/docker.sock" docker ps

# Check no MCP containers on the host daemon
docker ps | grep <server-name>
# (should return nothing -- containers are in the sandbox)
```

Test a tool call through your AI client to confirm end-to-end connectivity.

## Parameters

| Parameter       | Description                                         | Example                              |
|-----------------|-----------------------------------------------------|--------------------------------------|
| sandbox-name    | Name of the Docker Sandbox VM                       | `pwm-docker`                         |
| image           | Docker image for the MCP server                     | `perplexity-web-mcp:latest`          |
| server-name     | MCP server name (matches catalog YAML)              | `perplexity-web-mcp`                 |
| catalog-path    | Path to the MCP catalog YAML file                   | `./docker/perplexity-catalog.yaml`   |
| allowed-hosts   | Domains the server needs to reach                   | `www.perplexity.ai`                  |

## Secrets Handling

MCP secrets work transparently with the DOCKER_HOST redirect. The `docker mcp secret`
commands operate through the gateway, which injects secrets into containers at runtime.

```bash
# Set a secret (this works regardless of DOCKER_HOST)
docker mcp secret set MY_API_KEY

# The gateway will inject MY_API_KEY into the MCP server container
# No additional configuration needed for sandbox mode
```

Secrets are stored in Docker's credential store, not in the sandbox VM. The gateway
reads them at container creation time and passes them as environment variables.

## After Code Changes

When the MCP server source code changes, the image must be rebuilt and re-synced:

```bash
# 1. Rebuild the image on the host
docker build -f <Dockerfile> -t <image> .

# 2. Transfer the updated image into the sandbox
bash "${CLAUDE_PLUGIN_ROOT}/scripts/sync-image.sh" <image> <sandbox-name>
# Or manually:
docker save <image> | DOCKER_HOST="unix://$SOCKET" docker load

# 3. Restart the gateway (the AI client handles this on reconnect)
```

No changes to the gateway registration or network policy are needed -- only the
image needs to be refreshed.

## Script Reference

| Script               | Purpose                                          | Path                                              |
|----------------------|--------------------------------------------------|----------------------------------------------------|
| detect-sandbox.sh    | Locate sandbox and emit Docker socket path       | `bash "${CLAUDE_PLUGIN_ROOT}/scripts/detect-sandbox.sh"`   |
| sync-image.sh        | Transfer Docker image from host into sandbox VM  | `bash "${CLAUDE_PLUGIN_ROOT}/scripts/sync-image.sh"`       |
| lock-network.sh      | Apply deny-by-default network policy             | `bash "${CLAUDE_PLUGIN_ROOT}/scripts/lock-network.sh"`     |

All scripts print usage when called with no arguments. Exit codes follow the
convention: 0 = success, 1 = runtime failure, 2 = bad arguments or missing
prerequisites.
