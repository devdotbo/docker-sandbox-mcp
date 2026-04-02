# docker-sandbox-mcp

A Claude Code plugin that runs any Docker MCP Toolkit server inside a Docker Sandbox VM for maximum isolation.

## What This Does

Docker MCP Toolkit runs MCP servers as containers, but those containers share the host Docker daemon and kernel. This plugin redirects the MCP Gateway into a Docker Sandbox VM by setting `DOCKER_HOST` to the sandbox's Docker socket. The result: MCP server containers run inside a microVM with a separate kernel and deny-by-default networking, adding VM-level isolation on top of container isolation.

## Installation

Add the marketplace and install the plugin:

```
/plugin marketplace add devdotbo/docker-sandbox-mcp
/plugin install sandbox-mcp@docker-sandbox-mcp
```

Or install from a local clone:

```bash
git clone https://github.com/devdotbo/docker-sandbox-mcp.git
claude --plugin-dir ./docker-sandbox-mcp/plugins/sandbox-mcp
```

## Quick Start

After installation, tell Claude Code:

> "Set up perplexity-web-mcp in a Docker sandbox"

Or use the command directly:

```
/sandbox-mcp:setup perplexity-web-mcp:latest pwm-docker perplexity-web-mcp ./docker/perplexity-catalog.yaml --allowed-hosts www.perplexity.ai
```

The plugin handles sandbox detection, image transfer, network lockdown, and gateway registration.

## How It Works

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

The key insight: Docker CLI respects the `DOCKER_HOST` environment variable. By pointing it at the sandbox VM's Docker socket (`~/.docker/sandboxes/vm/<name>/docker.sock`), all container operations are transparently routed into the VM. No code changes needed in the gateway, the MCP server, or the AI client.

## Plugin Contents

| Type       | Name                  | Description                                                |
|------------|-----------------------|------------------------------------------------------------|
| Skill      | sandbox-mcp-setup     | Full setup guide for sandboxing any MCP server             |
| Skill      | sandbox-mcp-diagnose  | Troubleshoot sandbox MCP issues                            |
| Command    | /sandbox-mcp:setup    | Automated setup: detect, sync, lock, register              |
| Command    | /sandbox-mcp:status   | Check status of sandbox MCP servers                        |
| Script     | detect-sandbox.sh     | Detect sandbox VM and emit Docker socket path              |
| Script     | sync-image.sh         | Transfer Docker image from host into sandbox               |
| Script     | lock-network.sh       | Apply deny-by-default network policy                       |
| Reference  | architecture.md       | DOCKER_HOST socket redirect technique explained            |
| Reference  | network-policy.md     | Network policy configuration guide                         |
| Reference  | troubleshooting.md    | Common issues and diagnostic commands                      |
| Example    | perplexity-web-mcp.md | Worked example with Perplexity Web MCP                     |
| Example    | generic-server.md     | Template and hypothetical weather-mcp example              |

## Requirements

- Docker Desktop with `docker sandbox` command support
- Docker MCP Toolkit (`docker mcp` commands)
- A built Docker image for the MCP server you want to sandbox
- A catalog YAML file for the MCP server

Verify prerequisites:

```bash
docker sandbox version
docker mcp version
```

## License

MIT
