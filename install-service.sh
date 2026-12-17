#!/usr/bin/env bash
#
# Install the countdown page as a systemd service so it starts on reboot.
# Run this on the Linux box (Raspbian etc.) from the project directory.
#
#   ./install-service.sh              # install on port 80 (needs root/sudo)
#   ./install-service.sh -p 8080      # install on port 8080
#   ./install-service.sh --uninstall  # remove the service
#
set -euo pipefail

SERVICE="bryn-countdown"
UNIT="/etc/systemd/system/${SERVICE}.service"
PORT=80
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

usage() {
  cat <<EOF
Usage: $(basename "$0") [options]

Installs '$SERVICE.service' (python3 http.server) and enables it at boot.

Options:
  -p, --port <port>   Port to serve on (default: 80)
  --uninstall         Disable + remove the service
  -h, --help          Show this help
EOF
}

UNINSTALL=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    -p|--port)
      [[ $# -ge 2 ]] || { echo "error: $1 requires a value" >&2; exit 1; }
      PORT="$2"; shift 2 ;;
    --port=*)
      PORT="${1#*=}"; shift ;;
    --uninstall)
      UNINSTALL=1; shift ;;
    -h|--help)
      usage; exit 0 ;;
    *)
      echo "error: unknown argument '$1'" >&2; usage >&2; exit 1 ;;
  esac
done

[[ "$PORT" =~ ^[0-9]+$ ]] || { echo "error: port must be a number, got '$PORT'" >&2; exit 1; }

command -v systemctl >/dev/null 2>&1 || {
  echo "error: systemctl not found — this installer needs systemd (standard on Raspbian/Debian)" >&2
  exit 1
}

if [[ "$UNINSTALL" -eq 1 ]]; then
  SUDO_ARR=()
  if [[ "$(id -u)" -ne 0 ]]; then
    command -v sudo >/dev/null 2>&1 || { echo "error: need root or sudo to uninstall" >&2; exit 1; }
    SUDO_ARR=(sudo)
  fi
  "${SUDO_ARR[@]}" systemctl disable --now "$SERVICE" >/dev/null 2>&1 || true
  "${SUDO_ARR[@]}" rm -f "$UNIT"
  "${SUDO_ARR[@]}" systemctl daemon-reload
  echo "✅ Service '$SERVICE' uninstalled."
  exit 0
fi

PYTHON="$(command -v python3 || true)"
[[ -n "$PYTHON" ]] || {
  echo "error: python3 not found — on Debian/Raspbian: sudo apt-get install -y python3" >&2
  exit 1
}

# http.server serves index.html at "/"; make sure it exists.
if [[ ! -f "$SCRIPT_DIR/index.html" ]]; then
  cp "$SCRIPT_DIR/countdown.html" "$SCRIPT_DIR/index.html"
fi

SUDO_ARR=()
if [[ "$(id -u)" -ne 0 ]]; then
  command -v sudo >/dev/null 2>&1 || {
    echo "error: installing a system service needs root or sudo" >&2
    exit 1
  }
  SUDO_ARR=(sudo)
fi

echo "==> Writing $UNIT (port ${PORT})…"
"${SUDO_ARR[@]}" tee "$UNIT" >/dev/null <<EOF
[Unit]
Description=Bryn is Back countdown page (python3 http.server, port ${PORT})
After=network.target

[Service]
Type=simple
WorkingDirectory=${SCRIPT_DIR}
ExecStart=${PYTHON} -m http.server ${PORT}
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

echo "==> Enabling + starting '$SERVICE'…"
"${SUDO_ARR[@]}" systemctl daemon-reload
"${SUDO_ARR[@]}" systemctl enable --now "$SERVICE"

sleep 1
if "${SUDO_ARR[@]}" systemctl is-active --quiet "$SERVICE"; then
  LAN_IP="$(hostname -I 2>/dev/null | awk '{print $1}' || true)"
  echo
  echo "✅ '$SERVICE' is active and enabled — it will start on every reboot."
  if [[ -n "$LAN_IP" ]]; then
    echo "   On the network: http://${LAN_IP}:${PORT}/"
  fi
  echo "   Manage it: systemctl status $SERVICE / systemctl stop $SERVICE"
else
  echo "error: service installed but not active — check: systemctl status $SERVICE" >&2
  exit 1
fi