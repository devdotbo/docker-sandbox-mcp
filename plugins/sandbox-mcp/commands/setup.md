---
description: Set up a Docker MCP Toolkit server inside a Docker Sandbox VM
argument-hint: <image> <sandbox-name> <server-name> <catalog-path> [--allowed-hosts host1,host2]
allowed-tools: [Bash, Read, Glob, Grep]
---

# /sandbox-mcp:setup

Set up a Docker MCP Toolkit server inside a Docker Sandbox VM with full isolation.

## Argument Parsing

Parse `$ARGUMENTS` into the following parameters:

- **image** (required, positional 1): Docker image name (e.g., `perplexity-web-mcp:latest`)
- **sandbox-name** (required, positional 2): Sandbox VM name (e.g., `pwm-docker`)
- **server-name** (required, positional 3): MCP server name matching catalog (e.g., `perplexity-web-mcp`)
- **catalog-path** (required, positional 4): Path to catalog YAML file (e.g., `./docker/perplexity-catalog.yaml`)
- **--allowed-hosts** (optional): Comma-separated list of allowed hostnames (e.g., `www.perplexity.ai,api.example.com`)

If any required argument is missing, ask the user to provide it before proceeding.

## Execution Steps

### 1. Detect the Sandbox

Run the detection script to locate the Docker socket:

```bash
SOCKET=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/detect-sandbox.sh" <sandbox-name>)
```

If the script exits with code 2 (sandbox command unavailable), inform the user that
Docker Desktop with sandbox support is required.

If the script exits with code 1 (sandbox not found), offer to create it:

```bash
docker sandbox create --name <sandbox-name> shell
```

Then re-run detection.

### 2. Transfer the Image

Sync the MCP server image into the sandbox:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/sync-image.sh" <image> <sandbox-name>
```

If the image does not exist on the host, inform the user they need to build it first.

### 3. Lock Down Networking

If `--allowed-hosts` was provided, apply the network policy:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/lock-network.sh" <sandbox-name> <host1> <host2> ...
```

If `--allowed-hosts` was not provided, ask the user which hosts the MCP server
needs to reach. If the server needs no network access, apply deny-all:

```bash
docker sandbox network proxy <sandbox-name> --policy deny
```

### 4. Register the MCP Gateway

Register with Claude Code using the DOCKER_HOST redirect:

```bash
claude mcp add -s user <server-name> -- \
    env DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/<sandbox-name>/docker.sock" \
    docker mcp gateway run \
        --servers <server-name> \
        --additional-catalog <catalog-path>
```

### 5. Verify

Run verification checks:

```bash
# Confirm registration
claude mcp list

# Confirm containers are in the sandbox
DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/<sandbox-name>/docker.sock" docker ps

# Confirm no MCP containers on host
docker ps | grep <server-name>
```

Report the results to the user. If all checks pass, the setup is complete.
