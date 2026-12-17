#!/usr/bin/env bash
#
# Serve the countdown page directly — no Docker/container engine needed.
# Ideal for Raspberry Pi OS (Raspbian) and other bare Linux boxes.
#
#   ./serve.sh              # serve on port 80 (uses sudo for privileged ports)
#   ./serve.sh -p 8080      # serve on port 8080
#   ./serve.sh --port=3000  # long form
#
# Runs in the foreground: Ctrl-C to stop.
#
set -euo pipefail

PORT=80
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

usage() {
  cat <<EOF
Usage: $(basename "$0") [options]

Options:
  -p, --port <port>   Port to serve on (default: 80)
  -h, --help          Show this help

Examples:
  $(basename "$0")              # http://localhost/  (uses sudo if needed)
  $(basename "$0") -p 8080      # http://localhost:8080/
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

# http.server serves index.html at "/"; make sure it exists.
if [[ ! -f "$SCRIPT_DIR/index.html" ]]; then
  cp "$SCRIPT_DIR/countdown.html" "$SCRIPT_DIR/index.html"
fi

PYTHON="$(command -v python3 || command -v python || true)"
if [[ -z "$PYTHON" ]]; then
  echo "error: python3 not found — on Debian/Raspbian: sudo apt-get install -y python3" >&2
  exit 1
fi

cd "$SCRIPT_DIR"

# Show the network URL so other computers know what to open.
LAN_IP="$(hostname -I 2>/dev/null | awk '{print $1}' || true)"
if [[ -z "$LAN_IP" ]]; then
  LAN_IP="$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="src"){print $(i+1); exit}}' || true)"
fi
if [[ -n "$LAN_IP" ]]; then
  echo "==> On the network: http://${LAN_IP}:${PORT}/"
fi

echo "==> Serving countdown on port ${PORT} (Ctrl-C to stop)…"
if [[ "$PORT" -lt 1024 ]] && [[ "$(id -u)" -ne 0 ]]; then
  if command -v sudo >/dev/null 2>&1; then
    echo "==> Port ${PORT} is privileged; escalating with sudo…"
    exec sudo "$PYTHON" -m http.server "$PORT"
  else
    echo "error: port ${PORT} requires root; re-run with sudo or pick a port >= 1024 (e.g. -p 8080)" >&2
    exit 1
  fi
fi

exec "$PYTHON" -m http.server "$PORT"