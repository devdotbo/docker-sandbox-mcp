#!/usr/bin/env bash
set -euo pipefail

# sync-image.sh -- Transfer a Docker image from the host into a sandbox VM's Docker daemon.
#
# Usage: sync-image.sh <image> <sandbox-name>
# Exit codes: 0 = transferred, 1 = failed, 2 = bad args/prereqs

if [ $# -lt 2 ]; then
    echo "Usage: sync-image.sh <image> <sandbox-name>" >&2
    exit 2
fi

IMAGE="$1"
SANDBOX_NAME="$2"

SOCKET="$HOME/.docker/sandboxes/vm/$SANDBOX_NAME/docker.sock"
if [ ! -S "$SOCKET" ]; then
    echo "ERROR: Docker socket not found at $SOCKET -- is the sandbox running?" >&2
    exit 1
fi

# Verify image exists on host
if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
    echo "ERROR: image '$IMAGE' not found on host Docker daemon" >&2
    exit 1
fi

echo "Transferring $IMAGE into sandbox '$SANDBOX_NAME'..." >&2
docker save "$IMAGE" | DOCKER_HOST="unix://$SOCKET" docker load >&2

# Verify transfer
if DOCKER_HOST="unix://$SOCKET" docker image inspect "$IMAGE" >/dev/null 2>&1; then
    echo "OK: $IMAGE loaded into sandbox '$SANDBOX_NAME'" >&2
    echo "$SOCKET"
else
    echo "ERROR: image transfer verification failed" >&2
    exit 1
fi
