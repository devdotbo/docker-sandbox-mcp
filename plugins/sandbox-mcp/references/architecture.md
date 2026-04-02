# Architecture: DOCKER_HOST Socket Redirect

## How Docker Sandbox VMs Work

Each Docker Sandbox runs a lightweight microVM with its own Linux kernel, filesystem,
and Docker daemon. The host Docker Desktop exposes the VM's Docker socket at a
well-known path:

```
~/.docker/sandboxes/vm/<sandbox-name>/docker.sock
```

This socket speaks the standard Docker Engine API. Any Docker CLI pointed at this
socket will operate on the sandbox VM's daemon instead of the host daemon.

## The Redirect Technique

The core idea: set `DOCKER_HOST` to the sandbox socket so the Docker MCP Gateway
launches containers inside the VM rather than on the host.

```
AI Client (Claude Code, Cursor, Codex, etc.)
     | stdio
     v
Docker MCP Gateway (DOCKER_HOST = sandbox socket)
     | docker run (routed to sandbox Docker daemon)
     v
+------------------------------------------+
| Sandbox microVM                          |
|   MCP Server Container                   |
|     | https (deny-by-default)            |
|     v                                    |
|   allowed-host.com                       |
+------------------------------------------+
```

The gateway process itself runs on the host, but every Docker API call it makes
(pull, create, start, exec, logs) is routed into the sandbox VM through the
redirected socket. The MCP server container runs entirely inside the VM.

## Why This Works

The Docker CLI and Docker SDK respect the `DOCKER_HOST` environment variable for
all API calls. The MCP Gateway uses the Docker API internally to manage server
containers. By setting `DOCKER_HOST` before launching the gateway, all container
operations are transparently routed into the sandbox VM.

No code changes are needed in the gateway, the MCP server image, or the AI client.
The redirect is purely an environment variable override at the process level.

Key properties of this approach:

- **Transparent** - The gateway does not know it is targeting a VM.
- **Composable** - Works with any MCP server image and any AI client.
- **Reversible** - Remove the `DOCKER_HOST` override to fall back to the host daemon.

## Security Properties

| Property               | Plain Docker MCP           | Docker Sandbox MCP              |
|------------------------|----------------------------|---------------------------------|
| Process isolation      | Shared host kernel         | Separate VM kernel              |
| Filesystem isolation   | Container layer on host    | Separate VM filesystem          |
| Network isolation      | Host network (open)        | Deny-by-default proxy           |
| Credential isolation   | Shared host environment    | Separate VM environment         |
| Kernel exploits        | Direct host exposure       | Contained within VM             |
| Container escapes      | Access to host daemon      | Access only to VM daemon        |
| DNS resolution         | Host DNS                   | VM DNS (filtered by proxy)      |

## Comparison with Plain Docker MCP

**Without sandbox (plain Docker MCP):**
Containers run on the host Docker daemon. They share the host kernel and have
standard container isolation (namespaces, cgroups). Network is open by default.
A container escape grants host-level access.

**With sandbox (DOCKER_HOST redirect):**
Containers run inside a microVM with a separate kernel. Even if a container
escapes, it lands in the VM -- not on the host. The network proxy enforces
deny-by-default egress, so a compromised container cannot reach arbitrary
endpoints. The host filesystem and credentials are not accessible from inside
the VM.

The sandbox approach adds one layer of indirection (the VM) without changing
the developer workflow. The same `docker mcp gateway run` command works in
both modes -- the only difference is the `DOCKER_HOST` variable.
