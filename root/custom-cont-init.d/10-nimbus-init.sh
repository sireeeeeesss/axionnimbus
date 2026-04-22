#!/usr/bin/env bash
# 10-nimbus-init.sh :: orchestrates first-boot + every-boot setup.
# Runs as root during s6 init (linuxserver.io convention).
set -euo pipefail

USER_HOME="${NIMBUS_HOME:-/config}"
MARK="$USER_HOME/.nimbus-installed"

echo "┌──────────────────────────────────────────┐"
echo "│  Nimbus  ☁  liquid-glass cloud desktop   │"
echo "└──────────────────────────────────────────┘"

mkdir -p \
    "$USER_HOME/Pictures" \
    "$USER_HOME/.config" \
    "$USER_HOME/.local/share/applications"

# -------- every-boot: roll a fresh portal wallpaper --------
/opt/nimbus/bin/generate-wallpaper.sh "$USER_HOME/Pictures/nimbus-wallpaper.png" || \
    echo "[nimbus] wallpaper gen failed, carrying on"

# -------- every-boot: re-apply glass theme + kwin blur --------
/opt/nimbus/bin/apply-theme.sh "$USER_HOME/Pictures/nimbus-wallpaper.png" || \
    echo "[nimbus] theme apply failed, carrying on"

# -------- first-boot only: flatpak apps --------
if [[ ! -f "$MARK" ]]; then
    echo "[nimbus] first boot — installing flatpak apps (this takes a minute)"

    flatpak remote-add --if-not-exists flathub \
        https://dl.flathub.org/repo/flathub.flatpakrepo || true

    # non-fatal: if flathub is unreachable during build/first-boot we just log it
    flatpak install -y --noninteractive flathub org.mozilla.firefox    || echo "[nimbus] firefox install deferred"
    flatpak install -y --noninteractive flathub io.github.vinegarhq.Sober || \
    flatpak install -y --noninteractive flathub org.vinegarhq.Vinegar  || echo "[nimbus] roblox (sober/vinegar) deferred"

    touch "$MARK"
fi

# ownership fix (the desktop session runs as 'abc' in lsio webtops)
if id abc >/dev/null 2>&1; then
    chown -R abc:abc "$USER_HOME" 2>/dev/null || true
fi

echo "[nimbus] init done — stream should be live on :3000"
