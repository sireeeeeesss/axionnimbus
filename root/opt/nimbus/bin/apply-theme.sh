#!/usr/bin/env bash
# apply-theme.sh :: make KDE actually look like liquid glass.
# - picks WhiteSur if installed, else Sweet
# - turns on kwin blur + contrast + translucency
# - points the wallpaper at the procedurally-generated portal
set -euo pipefail

USER_HOME="${NIMBUS_HOME:-/config}"
WALL="${1:-$USER_HOME/Pictures/nimbus-wallpaper.png}"

# pick whichever kwriteconfig is on the image (Plasma 6 = 6, Plasma 5 = 5)
if command -v kwriteconfig6 >/dev/null 2>&1; then
    KWRITE=kwriteconfig6
elif command -v kwriteconfig5 >/dev/null 2>&1; then
    KWRITE=kwriteconfig5
else
    echo "[nimbus] no kwriteconfig found — skipping theme apply"
    exit 0
fi

mkdir -p "$USER_HOME/.config" "$USER_HOME/.local/share"

# ---------- pick a look-and-feel ----------
LNF=""
for candidate in \
    "com.github.vinceliuice.WhiteSur" \
    "com.github.vinceliuice.WhiteSur-dark" \
    "Sweet" \
    "org.kde.breezedark.desktop"
do
    if [[ -d "/usr/share/plasma/look-and-feel/$candidate" ]] \
    || [[ -d "$USER_HOME/.local/share/plasma/look-and-feel/$candidate" ]]; then
        LNF="$candidate"
        break
    fi
done

if [[ -n "$LNF" ]] && command -v plasma-apply-lookandfeel >/dev/null 2>&1; then
    plasma-apply-lookandfeel -a "$LNF" || true
    echo "[nimbus] look-and-feel -> $LNF"
fi

# ---------- kwin: blur, contrast, translucency ----------
KWIN="$USER_HOME/.config/kwinrc"
$KWRITE --file "$KWIN" --group Plugins --key blurEnabled              true
$KWRITE --file "$KWIN" --group Plugins --key contrastEnabled          true
$KWRITE --file "$KWIN" --group Plugins --key translucencyEnabled      true
$KWRITE --file "$KWIN" --group Plugins --key kwin4_effect_fadeEnabled true
$KWRITE --file "$KWIN" --group Plugins --key wobblywindowsEnabled     false

# crank the blur strength and let it touch inactive windows too
$KWRITE --file "$KWIN" --group Effect-Blur --key BlurStrength  15
$KWRITE --file "$KWIN" --group Effect-Blur --key NoiseStrength 4

# compositing on, OpenGL, vsync off for smoother web-stream
$KWRITE --file "$KWIN" --group Compositing --key Enabled        true
$KWRITE --file "$KWIN" --group Compositing --key Backend        OpenGL
$KWRITE --file "$KWIN" --group Compositing --key GLCore         true
$KWRITE --file "$KWIN" --group Compositing --key AllowTearing   false
$KWRITE --file "$KWIN" --group Compositing --key LatencyPolicy  Low
$KWRITE --file "$KWIN" --group Compositing --key WindowsBlockCompositing false

# ---------- plasma: icon theme, cursor, color scheme ----------
KDEGLOBALS="$USER_HOME/.config/kdeglobals"
if [[ -d /usr/share/icons/WhiteSur ]]; then
    $KWRITE --file "$KDEGLOBALS" --group Icons --key Theme WhiteSur
fi
if [[ -f /usr/share/color-schemes/WhiteSurDark.colors ]]; then
    $KWRITE --file "$KDEGLOBALS" --group General --key ColorScheme WhiteSurDark
elif [[ -f /usr/share/color-schemes/Sweet.colors ]]; then
    $KWRITE --file "$KDEGLOBALS" --group General --key ColorScheme Sweet
fi

# ---------- wallpaper ----------
# set the plasma containment wallpaper via config + a hotplug via qdbus if available
PLASMARC="$USER_HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"
if [[ -f "$WALL" ]]; then
    # group 1 == the default Activity containment on a fresh profile
    $KWRITE --file "$PLASMARC" \
        --group Containments --group 1 --group Wallpaper \
        --group org.kde.image --group General \
        --key Image "file://$WALL"
    $KWRITE --file "$PLASMARC" \
        --group Containments --group 1 --group Wallpaper \
        --group org.kde.image --group General \
        --key FillMode 2

    if command -v qdbus >/dev/null 2>&1; then
        qdbus org.kde.plasmashell /PlasmaShell \
            org.kde.PlasmaShell.evaluateScript \
            "var a=desktops();for(i in a){a[i].wallpaperPlugin='org.kde.image';a[i].currentConfigGroup=['Wallpaper','org.kde.image','General'];a[i].writeConfig('Image','file://$WALL');}" \
            >/dev/null 2>&1 || true
    fi
fi

# ---------- try to reload kwin live (only if a session is running) ----------
if command -v qdbus >/dev/null 2>&1 && qdbus org.kde.KWin >/dev/null 2>&1; then
    qdbus org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
fi

# ownership: we're usually root during init, but the desktop runs as 'abc'
if id abc >/dev/null 2>&1; then
    chown -R abc:abc "$USER_HOME/.config" "$USER_HOME/.local" 2>/dev/null || true
fi

echo "[nimbus] liquid glass applied ✨"
