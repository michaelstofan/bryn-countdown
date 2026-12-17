# Bryn is Back!!!!! 🎉 Countdown

A self-contained single-page countdown app targeting **AA 1826 (PHL → SFO)**:
**December 27, 2026 · 10:11 PM PST**. Hard-coded, no APIs, no external assets.

## Files

- `countdown.html` — the entire app (HTML/CSS/JS in one file)
- `Dockerfile` — nginx:alpine serving it on port 80
- `run.sh` — build + launch helper (docker or podman, auto-detected)
- `serve.sh` — no-Docker launcher: serves the page with `python3 -m http.server`
- `install-service.sh` — installs a systemd service so it starts on reboot
- `index.html` — the app copy served as the site entry point (Pages / local servers)

## Host online (GitHub Pages — free)

The repo is Pages-ready: `index.html` at the repo root **is** the site.

1. Create a **public** repo on GitHub (e.g. `bryn-countdown`) — free Pages
   requires a public repo.
2. Push it:
   ```sh
   git remote add origin https://github.com/<you>/bryn-countdown.git
   git push -u origin main
   ```
3. On GitHub: **Settings → Pages → Build and deployment → Source:
   Deploy from a branch**, then Branch **main** / **/ (root)**, Save.
4. The site goes live at `https://<you>.github.io/bryn-countdown/` within a
   minute or two. (A repo named `<you>.github.io` serves at the domain root
   instead.)

Updates: edit the page, commit, push — Pages redeploys automatically.

Note: with a public repo, the helper scripts/Dockerfile are publicly
downloadable; they contain no secrets.

## Deploy without Docker (Raspberry Pi OS / Raspbian)

For one static page you don't need a container engine at all:

```sh
./serve.sh              # port 80 (auto-escalates with sudo)
./serve.sh -p 8080      # unprivileged port, no sudo needed
```

`serve.sh` uses the preinstalled `python3` (`http.server`), copies
`countdown.html` → `index.html` on first run, and serves in the foreground
(Ctrl-C to stop).

For a permanent, boot-surviving setup, lighttpd is the lightweight classic:

```sh
sudo apt-get update && sudo apt-get install -y lighttpd
sudo cp countdown.html /var/www/html/index.html
# lighttpd serves on port 80 automatically
```

Or install it as a systemd service — starts on every reboot, auto-restarts
on failure:

```sh
./install-service.sh            # port 80
./install-service.sh -p 8080    # custom port
./install-service.sh --uninstall
```

The script writes `/etc/systemd/system/bryn-countdown.service`, enables it,
and starts it immediately. Port 80 needs root (the service runs as root by
default — fine for a Pi); pick a port ≥ 1024 to run unprivileged.
Note: the unit embeds the project's absolute path — if you move the folder,
re-run the installer.

## Can't see it from other computers?

Checklist, in order of likelihood:

1. **Use the Pi's IP, not `localhost`** — `localhost` on another machine means
   *that* machine. Get the Pi's address with `hostname -I`, then open
   `http://<pi-ip>:<port>/` (`serve.sh` prints this URL at startup).
2. **Verify it listens on all interfaces** — on the Pi:
   `ss -tlnp | grep <port>` should show `0.0.0.0:<port>` (python's default).
3. **Firewall on the Pi** — `sudo ufw status` / `sudo iptables -L -n`.
   If a firewall is active: `sudo ufw allow <port>/tcp`.
4. **Router/client isolation** — guest WiFi networks and "AP isolation" /
   "client isolation" settings block computer-to-computer traffic. Use the
   main SSID or disable isolation; a wired Pi + wired client avoids WiFi
   issues entirely.
5. **Same subnet** — the other computer must be on the same LAN/subnet as
   the Pi. Test from another computer: `ping <pi-ip>`, then
   `curl http://<pi-ip>:<port>/`.

## Deploy with Docker (Linux)

```sh
./run.sh              # build + run on port 80
./run.sh -p 8080      # custom host port
./run.sh --help       # usage
```

The launcher needs a container engine: **docker or podman** (auto-detected,
in that order). If neither is installed, the script prints distro-aware
install hints. To use a specific engine or binary:

```sh
CONTAINER_ENGINE=podman ./run.sh
CONTAINER_ENGINE=/opt/bin/docker ./run.sh
```

Then open `http://<host>/` (or `http://<host>:8080/`).

Notes:

- The container restarts automatically (`--restart unless-stopped`); if the
  engine can't apply a restart policy, the script warns and starts anyway.
- Re-running `./run.sh` rebuilds and replaces the old container.
- To tear down: `docker rm -f bryn-countdown`.
- Host port 80 usually requires the docker daemon to have permission to
  bind low ports (standard on Linux; rootless docker may need
  `sysctl net.ipv4.ip_unprivileged_port_start=80`).