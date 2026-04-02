#!/usr/bin/env bash
set -euo pipefail

# detect-sandbox.sh -- Detect a Docker Sandbox VM and emit its Docker socket path.
#
# Usage: detect-sandbox.sh <sandbox-name>
# Exit codes: 0 = found, 1 = not found/not running, 2 = docker sandbox unavailable

if [ $# -lt 1 ]; then
    echo "Usage: detect-sandbox.sh <sandbox-name>" >&2
    exit 2
fi

SANDBOX_NAME="$1"

# Check docker sandbox is available
if ! docker sandbox version >/dev/null 2>&1; then
    echo "ERROR: 'docker sandbox' command not available. Requires Docker Desktop with sandbox support." >&2
    exit 2
fi

# Check sandbox exists
if ! docker sandbox ls 2>/dev/null | grep -Fq "$SANDBOX_NAME"; then
    echo "ERROR: sandbox '$SANDBOX_NAME' not found. Run: docker sandbox create --name $SANDBOX_NAME shell" >&2
    exit 1
fi

# Locate the Docker daemon socket for this sandbox VM
SOCKET="$HOME/.docker/sandboxes/vm/$SANDBOX_NAME/docker.sock"
if [ ! -S "$SOCKET" ]; then
    echo "ERROR: Docker socket not found at $SOCKET -- sandbox may not be running" >&2
    exit 1
fi

# Emit the socket path (used by other scripts via DOCKER_HOST)
echo "$SOCKET"
