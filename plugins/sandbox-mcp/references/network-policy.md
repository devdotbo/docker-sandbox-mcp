# Network Policy Reference

## Default State

New Docker Sandboxes allow all outbound traffic by default. This is convenient for
initial setup (pulling images, installing packages) but provides no network isolation
for running MCP servers.

After setup is complete, the sandbox should be locked down to deny-by-default with
explicit allowlists for required domains.

## Deny-by-Default

Apply a deny-by-default policy that blocks all outbound traffic:

```bash
docker sandbox network proxy <sandbox-name> --policy deny
```

To allow specific hosts, add `--allow-host` flags:

```bash
docker sandbox network proxy <sandbox-name> \
    --policy deny \
    --allow-host api.example.com \
    --allow-host cdn.example.com
```

This policy applies to all containers running inside the sandbox VM. DNS resolution
is also filtered -- only allowed hosts will resolve.

## Common Patterns

| Server Type       | Required Hosts                        | Notes                          |
|-------------------|---------------------------------------|--------------------------------|
| Web search API    | api.provider.com                      | Single API endpoint            |
| Web scraper       | www.target-site.com                   | Target domain only             |
| Local-only tool   | (none)                                | Pure computation, no network   |
| Package manager   | registry.npmjs.org, pypi.org          | Only during install phase      |
| Multi-API service | api1.example.com, api2.example.com    | Each API endpoint explicitly   |
| Database client   | db.example.com                        | Database host only             |
| LLM proxy         | api.openai.com or api.anthropic.com   | LLM provider endpoint          |

## Wildcards

Subdomain wildcards are supported:

```bash
docker sandbox network proxy <sandbox-name> \
    --policy deny \
    --allow-host "*.example.com"
```

This allows `api.example.com`, `cdn.example.com`, `sub.api.example.com`, etc.

Use wildcards sparingly -- they broaden the attack surface. Prefer explicit hostnames
when the set of required endpoints is known.

## Verifying

Test that a blocked host is actually blocked:

```bash
docker sandbox exec <sandbox-name> bash -c 'curl -sS --max-time 5 https://blocked-host.com' 2>&1
# Expected: connection timeout or DNS resolution failure
```

Test that an allowed host is reachable:

```bash
docker sandbox exec <sandbox-name> bash -c 'curl -sS --max-time 5 https://allowed-host.com' 2>&1
# Expected: HTTP response
```

Verify the active policy:

```bash
docker sandbox network proxy <sandbox-name> --status
```

## Temporary Access

Some operations require temporary network access that should not persist:

**Pulling images inside the sandbox:**

```bash
# Temporarily allow registry access
docker sandbox network proxy <sandbox-name> \
    --policy deny \
    --allow-host registry-1.docker.io \
    --allow-host production.cloudflare.docker.com \
    --allow-host auth.docker.io

# Pull the image
DOCKER_HOST="unix://$HOME/.docker/sandboxes/vm/<sandbox-name>/docker.sock" \
    docker pull my-image:latest

# Re-lock to production allowlist
docker sandbox network proxy <sandbox-name> \
    --policy deny \
    --allow-host api.production-host.com
```

**Installing system packages:**

```bash
# Temporarily allow package repos
docker sandbox network proxy <sandbox-name> \
    --policy deny \
    --allow-host "*.ubuntu.com" \
    --allow-host "*.debian.org"

# Install packages
docker sandbox exec <sandbox-name> bash -c 'apt-get update && apt-get install -y curl'

# Re-lock
docker sandbox network proxy <sandbox-name> \
    --policy deny \
    --allow-host api.production-host.com
```

The key principle: grant the minimum access needed, then re-apply the strict policy.
