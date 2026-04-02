# Example: Generic MCP Server in Docker Sandbox

This is a template for sandboxing any MCP server. Replace the placeholders with
your actual values.

## Placeholders

| Placeholder    | Description                              | Your Value |
|----------------|------------------------------------------|------------|
| `MY_SANDBOX`   | Docker Sandbox VM name                   |            |
| `MY_IMAGE`     | Docker image for the MCP server          |            |
| `MY_SERVER`    | MCP server name (matches catalog YAML)   |            |
| `MY_CATALOG`   | Path to the catalog YAML file            |            |
| `MY_HOST`      | Allowed outbound hostname(s)             |            |

## Template Command Sequence

```bash
# Step 0: Create the sandbox (if it does not exist)
docker sandbox create --name MY_SANDBOX shell

# Step 1: Detect the sandbox
SOCKET=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/detect-sandbox.sh" MY_SANDBOX)

# Step 2: Transfer the image
bash "${CLAUDE_PLUGIN_ROOT}/scripts/sync-image.sh" MY_IMAGE MY_SANDBOX

# Step 3: Lock down networking
bash "${CLAUDE_PLUGIN_ROOT}/scripts/lock-network.sh" MY_SANDBOX MY_HOST

# Step 4: Register the MCP gateway
claude mcp add -s user MY_SERVER -- \
    env DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/MY_SANDBOX/docker.sock" \
    docker mcp gateway run \
        --servers MY_SERVER \
        --additional-catalog MY_CATALOG

# Step 5: Verify
claude mcp list
DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/MY_SANDBOX/docker.sock" docker ps
```

---

## Concrete Example: Weather MCP Server

A hypothetical weather-mcp server that queries a weather API.

### Parameters

| Parameter     | Value                                |
|---------------|--------------------------------------|
| Sandbox       | `weather-sandbox`                    |
| Image         | `weather-mcp:latest`                 |
| Server        | `weather-mcp`                        |
| Catalog       | `./catalog/weather-catalog.yaml`     |
| Allowed Host  | `api.weatherapi.com`                 |
| Secret        | `WEATHER_API_KEY`                    |

### Command Sequence

```bash
# Build the image
docker build -f Dockerfile -t weather-mcp:latest .

# Create the sandbox
docker sandbox create --name weather-sandbox shell

# Detect
SOCKET=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/detect-sandbox.sh" weather-sandbox)
echo "Socket: $SOCKET"

# Transfer image
bash "${CLAUDE_PLUGIN_ROOT}/scripts/sync-image.sh" weather-mcp:latest weather-sandbox

# Lock networking -- only allow the weather API
bash "${CLAUDE_PLUGIN_ROOT}/scripts/lock-network.sh" weather-sandbox api.weatherapi.com

# Set the API key secret
docker mcp secret set WEATHER_API_KEY

# Register with Claude Code
claude mcp add -s user weather-mcp -- \
    env DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/weather-sandbox/docker.sock" \
    docker mcp gateway run \
        --servers weather-mcp \
        --additional-catalog ./catalog/weather-catalog.yaml
```

### Verification

```bash
# Check registration
claude mcp list

# Check image is in sandbox
DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/weather-sandbox/docker.sock" \
    docker images | grep weather-mcp

# Test blocked host
docker sandbox exec weather-sandbox bash -c 'curl -sS --max-time 5 https://example.com' 2>&1
# Should fail

# Test allowed host
docker sandbox exec weather-sandbox bash -c 'curl -sS --max-time 5 https://api.weatherapi.com' 2>&1
# Should succeed
```

### Catalog YAML (weather-catalog.yaml)

For reference, the catalog YAML for this example would look like:

```yaml
description: Weather MCP server
icon: cloud
tools:
  - name: get_weather
    description: Get current weather for a location
image: weather-mcp:latest
env:
  - WEATHER_API_KEY
```

This is the file referenced by `--additional-catalog` in the gateway command.
