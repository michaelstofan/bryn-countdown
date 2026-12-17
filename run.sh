#!/usr/bin/env bash
#
# Launch helper for the Bryn countdown app.
#
#   ./run.sh              # build + run on port 80
#   ./run.sh -p 8080      # build + run on port 8080
#   ./run.sh --port=3000  # same thing, long form
#
# Container engine is auto-detected (docker, then podman).
# Override with:  CONTAINER_ENGINE=/path/to/engine ./run.sh
#
set -euo pipefail

IMAGE="bryn-countdown"
CONTAINER="bryn-countdown"
PORT=80
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

usage() {
  cat <<EOF
Usage: $(basename "$0") [options]

Options:
  -p, --port <port>   Host port to publish (default: 80)
  -h, --help          Show this help

Examples:
  $(basename "$0")              # http://localhost/
  $(basename "$0") -p 8080      # http://localhost:8080/

Environment:
  CONTAINER_ENGINE   Container engine to use (auto-detected: docker, podman)
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -p|--port)
      [[ $# -ge 2 ]] || { echo "error: $1 requires a value" >&2; exit 1; }
      PORT="$2"; shift 2 ;;
    --port=*)
      PORT="${1#*=}"; shift ;;
    -h|--help)
      usage; exit 0 ;;
    *)
      echo "error: unknown argument '$1'" >&2; usage >&2; exit 1 ;;
  esac
done

[[ "$PORT" =~ ^[0-9]+$ ]] || { echo "error: port must be a number, got '$PORT'" >&2; exit 1; }

# --- Container engine detection (docker or podman; override via CONTAINER_ENGINE) ---
ENGINE="${CONTAINER_ENGINE:-}"
if [[ -z "$ENGINE" ]]; then
  for candidate in docker podman; do
    if command -v "$candidate" >/dev/null 2>&1; then
      ENGINE="$candidate"
      break
    fi
  done
fi
if [[ -z "$ENGINE" ]]; then
  # Fall back to common install locations in case PATH is incomplete.
  for candidate in docker podman; do
    for location in /usr/local/bin/"$candidate" /usr/bin/"$candidate" /opt/homebrew/bin/"$candidate"; do
      if [[ -x "$location" ]]; then
        ENGINE="$location"
        break 2
      fi
    done
  done
fi
if [[ -z "$ENGINE" ]]; then
  DISTRO="this Linux system"
  if [[ -f /etc/os-release ]]; then
    # shellcheck disable=SC1091
    DISTRO="$(. /etc/os-release && echo "${PRETTY_NAME:-this Linux system}")"
  fi
  cat >&2 <<EOF
error: no container engine found (looked for 'docker' and 'podman').

On $DISTRO, install one of them, e.g.:
  Debian/Ubuntu : sudo apt-get update && sudo apt-get install -y docker.io
  Fedora/RHEL   : sudo dnf install -y podman
  Any distro    : see https://docs.docker.com/engine/install/

If a container engine IS installed but not on your PATH, re-run with:
  CONTAINER_ENGINE=/path/to/engine ./run.sh
EOF
  exit 1
fi

echo "==> Building image '$IMAGE' with ${ENGINE}…"
"$ENGINE" build --tag "$IMAGE" "$SCRIPT_DIR"

echo "==> Replacing any previous '$CONTAINER' container…"
"$ENGINE" rm --force "$CONTAINER" >/dev/null 2>&1 || true

echo "==> Starting container on port ${PORT}…"
RUN_ARGS=(--detach --name "$CONTAINER" --publish "$PORT:80")
if "$ENGINE" run "${RUN_ARGS[@]}" --restart unless-stopped "$IMAGE" >/dev/null; then
  :
else
  # Some engines/versions don't support --restart at run time; retry without it.
  echo "warning: engine could not apply the --restart policy; starting without it" >&2
  "$ENGINE" run "${RUN_ARGS[@]}" "$IMAGE" >/dev/null
fi

echo
echo "✅ Countdown is live:  http://localhost:${PORT}/"
echo "   Container: ${CONTAINER}   (${ENGINE} logs -f ${CONTAINER} / ${ENGINE} rm -f ${CONTAINER} to remove)"