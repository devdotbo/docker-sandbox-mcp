---
description: Check status of Docker Sandbox MCP servers
argument-hint: [sandbox-name]
allowed-tools: [Bash, Read]
---

# /sandbox-mcp:status

Display the status of Docker Sandbox MCP servers, including sandbox state, images,
running containers, registered MCP servers, and network policy.

## Argument Parsing

- **sandbox-name** (optional, positional 1): Name of a specific sandbox to check.
  If omitted, list all sandboxes and their status.

## Execution Steps

### 1. List Sandboxes

```bash
docker sandbox ls
```

If a specific sandbox-name was provided, filter for that name. If the sandbox is not
found, report it and stop.

### 2. Check Socket

For each sandbox (or the specified one):

```bash
SOCKET="$HOME/.docker/sandboxes/vm/<sandbox-name>/docker.sock"
if [ -S "$SOCKET" ]; then
    echo "Socket: OK ($SOCKET)"
else
    echo "Socket: NOT FOUND ($SOCKET)"
fi
```

### 3. Show Images in Sandbox

```bash
DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/<sandbox-name>/docker.sock" \
    docker images --format "table {{.Repository}}\t{{.Tag}}\t{{.Size}}\t{{.CreatedSince}}"
```

### 4. Show Running Containers

```bash
DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/<sandbox-name>/docker.sock" \
    docker ps --format "table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}"
```

Also show stopped containers:

```bash
DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/<sandbox-name>/docker.sock" \
    docker ps -a --filter "status=exited" \
    --format "table {{.Names}}\t{{.Image}}\t{{.Status}}"
```

### 5. Show MCP Server Registration

```bash
claude mcp list
```

Highlight entries that include `DOCKER_HOST` pointing at the sandbox socket --
these are sandbox-isolated MCP servers.

### 6. Show Network Policy

```bash
docker sandbox network proxy <sandbox-name> --status
```

Report whether the policy is deny-by-default and which hosts are allowed.

### 7. Summary

Present a summary table:

```
Sandbox:     <name> (running/stopped)
Socket:      OK / NOT FOUND
Images:      N images
Containers:  N running, N stopped
MCP Servers: <list of registered sandbox MCP servers>
Network:     deny-by-default, allowed: host1, host2
```
