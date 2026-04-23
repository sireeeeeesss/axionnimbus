# Nimbus ☁️💎

A custom **liquid-glass cloud desktop** that runs in your browser.
Built on top of [linuxserver.io webtop](https://docs.linuxserver.io/images/docker-webtop) (Fedora + KDE Plasma + kasmVNC).

## What you get

- **kasmVNC stream** on `http://localhost:3000` (and HTTPS on `:3001`)
- **Frutiger Aero / macOS fusion** vibe — WhiteSur or Sweet KDE theme, heavy KWin blur, translucency & contrast effects
- **Default wallpaper** — leaves the stock webtop/plasma background unless you set `NIMBUS_WALLPAPER` (optional). On boot, stale generated wallpaper entries in `plasma-org.kde.plasma.desktop-appletsrc` are stripped unless `NIMBUS_RESET_WALLPAPER=false`.
- **Flatpak** pre-wired with Flathub — first boot installs **Firefox** and **Sober/Vinegar** (Roblox)
- **Auto-applied** theme + blur on every start, zero manual settings-fiddling

## Project layout

```
Nimbus/
├── Dockerfile
├── README.md
└── root/
    ├── custom-cont-init.d/
    │   └── 10-nimbus-init.sh        # runs at every boot (lsio s6 hook)
    └── opt/nimbus/bin/
        └── apply-theme.sh           # KDE look-and-feel + KWin blur (+ optional wallpaper)
```

## Build

```bash
docker build -t nimbus .
```

## Run

```bash
docker run -d \
  --name nimbus \
  --restart unless-stopped \
  -p 3000:3000 \
  -p 3001:3001 \
  --shm-size=1g \
  --security-opt seccomp=unconfined \
  -v nimbus-config:/config \
  -e PUID=1000 \
  -e PGID=1000 \
  -e TZ=Etc/UTC \
  -e TITLE=Nimbus \
  -e NIMBUS_PANEL_OPACITY=translucent \
  nimbus
```

Then open **http://localhost:3000** and you're in. The first boot takes a bit longer because Flatpak is pulling Firefox + Sober.

### One-liner (if you're lazy)

```bash
docker build -t nimbus . && \
docker rm -f nimbus 2>/dev/null; \
docker run -d --name nimbus --restart unless-stopped \
  -p 3000:3000 -p 3001:3001 --shm-size=1g \
  --security-opt seccomp=unconfined \
  -v nimbus-config:/config \
  nimbus
```

## Notes on the flex

- **Optional custom wallpaper:** `-v /host/wall.jpg:/config/Pictures/wall.jpg:ro -e NIMBUS_WALLPAPER=/config/Pictures/wall.jpg`
- **Panel glass:** set `-e NIMBUS_PANEL_OPACITY=translucent` (default) or `adaptive` / `opaque` — tweaks panel translucency + floating dock + stronger blur/contrast in `apply-theme.sh`
- **Why `--shm-size=1g`?** Chromium-based apps (Firefox, Sober) eat shared memory — without this you'll get black frames.
- **Why `seccomp=unconfined`?** Flatpak sandboxes need a few syscalls Docker blocks by default. If your host policy is strict, swap in a proper profile.
- **Persisting state:** the `nimbus-config` volume holds `/config` (your home, KDE settings, installed Flatpaks). Nuke the volume to reset to factory glass.
- **Apply theme / optional wallpaper without restarting:**
  ```bash
  docker exec nimbus /opt/nimbus/bin/apply-theme.sh
  docker exec nimbus /opt/nimbus/bin/apply-theme.sh /config/Pictures/wall.jpg
  ```
- **Roblox:** Sober is the recommended Flatpak these days (Vinegar is the fallback). The init script tries Sober first.

## Troubleshooting

| Symptom | Fix |
| --- | --- |
| Blur looks flat | KWin needs GPU accel; add `--device /dev/dri` to `docker run` if you have a GPU |
| Flatpak install fails on first boot | Check network; re-run `docker exec nimbus /custom-cont-init.d/10-nimbus-init.sh` |
| Wallpaper didn't change | Only applies if `NIMBUS_WALLPAPER` is set to a real file; run `docker exec nimbus /opt/nimbus/bin/apply-theme.sh /config/Pictures/your.jpg` |
| Plasma is frozen | `docker exec -u abc nimbus qdbus org.kde.KWin /KWin reconfigure` |
