# Example: Perplexity Web MCP in Docker Sandbox

This is a complete worked example using the perplexity-web-mcp project.

## Parameters

| Parameter     | Value                               |
|---------------|-------------------------------------|
| Sandbox       | `pwm-docker`                        |
| Image         | `perplexity-web-mcp:latest`         |
| Server        | `perplexity-web-mcp`                |
| Catalog       | `docker/perplexity-catalog.yaml`    |
| Allowed Host  | `www.perplexity.ai`                 |
| Secret        | `PERPLEXITY_SESSION_TOKEN`          |

## Prerequisites

Ensure the image is built and the sandbox exists:

```bash
# Build the image (from the perplexity-web-mcp repo root)
docker build -f Dockerfile.mcp -t perplexity-web-mcp:latest .

# Create the sandbox (skip if it already exists)
docker sandbox create --name pwm-docker shell
```

## Full Command Sequence

```bash
# Step 1: Detect the sandbox
SOCKET=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/detect-sandbox.sh" pwm-docker)
echo "Socket: $SOCKET"
# Expected output: /Users/<you>/.docker/sandboxes/vm/pwm-docker/docker.sock

# Step 2: Transfer the image into the sandbox
bash "${CLAUDE_PLUGIN_ROOT}/scripts/sync-image.sh" perplexity-web-mcp:latest pwm-docker
# Expected: "OK: perplexity-web-mcp:latest loaded into sandbox 'pwm-docker'"

# Step 3: Lock down networking (only allow www.perplexity.ai)
bash "${CLAUDE_PLUGIN_ROOT}/scripts/lock-network.sh" pwm-docker www.perplexity.ai
# Expected: "OK: network policy applied to 'pwm-docker'"

# Step 4: Set the session token secret
docker mcp secret set PERPLEXITY_SESSION_TOKEN
# (paste your token when prompted)

# Step 5: Register the MCP gateway with Claude Code
claude mcp add -s user perplexity-web-mcp -- \
    env DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/pwm-docker/docker.sock" \
    docker mcp gateway run \
        --servers perplexity-web-mcp \
        --additional-catalog docker/perplexity-catalog.yaml
```

## Verification

```bash
# Confirm registration
claude mcp list
# Should show perplexity-web-mcp with DOCKER_HOST=unix://...pwm-docker/docker.sock

# Confirm image is in the sandbox
DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/pwm-docker/docker.sock" \
    docker images | grep perplexity-web-mcp
# Should show perplexity-web-mcp:latest

# Confirm containers run inside the sandbox
DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/pwm-docker/docker.sock" docker ps
# Should show the MCP server container after first tool call

# Confirm no MCP containers on the host
docker ps | grep perplexity-web-mcp
# Should return nothing

# Test network isolation -- blocked host
docker sandbox exec pwm-docker bash -c 'curl -sS --max-time 5 https://example.com' 2>&1
# Should timeout or fail (blocked by deny-by-default)

# Test network isolation -- allowed host
docker sandbox exec pwm-docker bash -c 'curl -sS --max-time 5 https://www.perplexity.ai' 2>&1
# Should succeed
```

## After Code Changes

When the perplexity-web-mcp source changes:

```bash
# Rebuild the image on the host
docker build -f Dockerfile.mcp -t perplexity-web-mcp:latest .

# Re-sync into the sandbox
bash "${CLAUDE_PLUGIN_ROOT}/scripts/sync-image.sh" perplexity-web-mcp:latest pwm-docker

# The gateway will pick up the new image on next container creation
# (restart the MCP server from your AI client if needed)
```

## Cursor Configuration

For Cursor users, add this to your MCP settings JSON:

```json
{
  "mcpServers": {
    "perplexity-web-mcp": {
      "command": "env",
      "args": [
        "DOCKER_HOST=unix:///Users/<you>/.docker/sandboxes/vm/pwm-docker/docker.sock",
        "docker", "mcp", "gateway", "run",
        "--servers", "perplexity-web-mcp",
        "--additional-catalog", "docker/perplexity-catalog.yaml"
      ]
    }
  }
}
```

Replace `<you>` with your macOS username.
