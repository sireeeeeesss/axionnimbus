#!/usr/bin/env bash
# apply-theme.sh :: make KDE actually look like liquid glass.
# - picks WhiteSur if installed, else Sweet
# - turns on kwin blur + contrast + translucency
# - optional: set wallpaper only if NIMBUS_WALLPAPER or $1 points at a file
set -euo pipefail

USER_HOME="${NIMBUS_HOME:-/config}"
WALL="${1:-${NIMBUS_WALLPAPER:-}}"

# pick whichever kwriteconfig is on the image (Plasma 6 = 6, Plasma 5 = 5)
if command -v kwriteconfig6 >/dev/null 2>&1; then
    KWRITE=kwriteconfig6
elif command -v kwriteconfig5 >/dev/null 2>&1; then
    KWRITE=kwriteconfig5
else
    echo "[nimbus] no kwriteconfig found — skipping theme apply"
    exit 0
fi

panel_opacity_mode() {
    # 0 adaptive, 1 opaque, 2 translucent (matches common plasma mapping)
    case "${NIMBUS_PANEL_OPACITY:-translucent}" in
        adaptive|Adaptive|0) echo 0 ;;
        opaque|Opaque|1) echo 1 ;;
        translucent|Translucent|2|*) echo 2 ;;
    esac
}

apply_panel_glass() {
    local PLASMARC="$USER_HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"
    [[ -f "$PLASMARC" ]] || return 0

    local mode
    mode="$(panel_opacity_mode)"

    # scan containments for bottom/top/etc panels and force frosted behavior
    local cid="" plugin=""
    while IFS= read -r line || [[ -n "$line" ]]; do
        if [[ "$line" =~ ^\[Containments\]\[([0-9]+)\]$ ]]; then
            cid="${BASH_REMATCH[1]}"
            plugin=""
            continue
        fi
        if [[ -n "$cid" && "$line" == plugin=* ]]; then
            plugin="${line#plugin=}"
            if [[ "$plugin" == "org.kde.panel" || "$plugin" == "org.kde.plasma.panel" ]]; then
                $KWRITE --file "$PLASMARC" --group Containments --group "$cid" --group General --key panelOpacity "$mode" || true
                $KWRITE --file "$PLASMARC" --group Containments --group "$cid" --group General --key floating --type bool true || true
            fi
            continue
        fi
    done < "$PLASMARC"
}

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
# plasma 6 naming drift: write both spellings so one sticks
$KWRITE --file "$KWIN" --group Effect-blur --key Strength      12 || true
$KWRITE --file "$KWIN" --group Effect-blur --key NoiseStrength  4 || true

# background contrast helps panels/menus read "frosted" instead of flat rgba
$KWRITE --file "$KWIN" --group Effect-BackgroundContrast --key Enabled           true || true
$KWRITE --file "$KWIN" --group Effect-BackgroundContrast --key Contrast          0.45 || true
$KWRITE --file "$KWIN" --group Effect-BackgroundContrast --key Intensity         1.35 || true
$KWRITE --file "$KWIN" --group Effect-BackgroundContrast --key Saturation        1.10 || true
$KWRITE --file "$KWIN" --group Effect-backgroundcontrast --key Enabled           true || true
$KWRITE --file "$KWIN" --group Effect-backgroundcontrast --key Contrast          0.45 || true
$KWRITE --file "$KWIN" --group Effect-backgroundcontrast --key Intensity         1.35 || true
$KWRITE --file "$KWIN" --group Effect-backgroundcontrast --key Saturation        1.10 || true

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

# ---------- plasma shell / desktop theme (more glass than breeze-default) ----------
PLASMASTYLE="breeze-dark"
for candidate in WhiteSur-dark WhiteSur Sweet breeze-dark; do
    if [[ -d "/usr/share/plasma/desktoptheme/$candidate" ]]; then
        PLASMASTYLE="$candidate"
        break
    fi
done
$KWRITE --file "$USER_HOME/.config/plasmarc" --group Theme --key name "$PLASMASTYLE" || true

# ---------- wallpaper (optional; default = leave webtop/plasma as-is) ----------
PLASMARC="$USER_HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"
RESET_WALL="${NIMBUS_RESET_WALLPAPER:-true}"

strip_generated_wallpaper_config() {
    [[ -f "$PLASMARC" ]] || return 0
    [[ "$RESET_WALL" == "true" || "$RESET_WALL" == "1" || "$RESET_WALL" == "yes" ]] || return 0

    # remove stale org.kde.image paths (old nimbus generator wrote these)
    if command -v python3 >/dev/null 2>&1; then
        python3 - "$PLASMARC" <<'PY'
import sys
from pathlib import Path

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8", errors="ignore").splitlines(True)
out = []
skip = False
target_suffix = "[Wallpaper][org.kde.image][General]"

for line in text:
    s = line.rstrip("\r\n")
    if s.startswith("[") and s.endswith("]") and target_suffix in s:
        skip = True
        continue
    if skip:
        if s.startswith("[") and s.endswith("]"):
            skip = False
            out.append(line)
        continue

    if "nimbus-wallpaper" in line:
        continue
    out.append(line)

path.write_text("".join(out), encoding="utf-8", newline="\n")
PY
    else
        echo "[nimbus] python3 not found — cannot safely strip wallpaper config; install python3 or set NIMBUS_WALLPAPER" >&2
    fi
}

if [[ -z "$WALL" ]]; then
    strip_generated_wallpaper_config
    rm -f "$USER_HOME/Pictures/nimbus-wallpaper.png" 2>/dev/null || true

    if command -v qdbus >/dev/null 2>&1; then
        qdbus org.kde.plasmashell /PlasmaShell \
            org.kde.PlasmaShell.evaluateScript \
            "var a=desktops();for(i in a){a[i].wallpaperPlugin='org.kde.image';a[i].currentConfigGroup=['Wallpaper','org.kde.image','General'];a[i].writeConfig('Image','');}" \
            >/dev/null 2>&1 || true
    fi
fi

if [[ -n "$WALL" && -f "$WALL" ]]; then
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

# ---------- panel translucency / floating dock ----------
apply_panel_glass

# ---------- try to reload kwin live (only if a session is running) ----------
if command -v qdbus >/dev/null 2>&1 && qdbus org.kde.KWin >/dev/null 2>&1; then
    qdbus org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
fi

# ownership: we're usually root during init, but the desktop runs as 'abc'
if id abc >/dev/null 2>&1; then
    chown -R abc:abc "$USER_HOME/.config" "$USER_HOME/.local" 2>/dev/null || true
fi

echo "[nimbus] liquid glass applied ✨"
