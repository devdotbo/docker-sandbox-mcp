#!/usr/bin/env bash
set -euo pipefail

# lock-network.sh -- Apply deny-by-default network policy to a Docker Sandbox VM.
#
# Usage: lock-network.sh <sandbox-name> <allowed-host> [allowed-host...]
# Exit codes: 0 = applied, 1 = failed, 2 = bad args

if [ $# -lt 2 ]; then
    echo "Usage: lock-network.sh <sandbox-name> <allowed-host> [allowed-host...]" >&2
    exit 2
fi

SANDBOX_NAME="$1"
shift

# Build allow-host flags
ALLOW_FLAGS=()
for host in "$@"; do
    ALLOW_FLAGS+=("--allow-host" "$host")
done

echo "Applying deny-by-default network policy to sandbox '$SANDBOX_NAME'..." >&2
echo "Allowed hosts: $*" >&2

docker sandbox network proxy "$SANDBOX_NAME" --policy deny "${ALLOW_FLAGS[@]}"

echo "OK: network policy applied to '$SANDBOX_NAME'" >&2
