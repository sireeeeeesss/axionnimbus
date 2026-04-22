#!/usr/bin/env bash
# generate-wallpaper.sh :: procedurally paints a unique "portal" wallpaper
# every container boot. frutiger-aero meets a cloud rift.
set -euo pipefail

OUT="${1:-/config/Pictures/nimbus-wallpaper.png}"
W="${NIMBUS_W:-2560}"
H="${NIMBUS_H:-1440}"
mkdir -p "$(dirname "$OUT")"

# randomised hue so no two boots look the same
SEED=$(( RANDOM % 360 ))
HUE_A=$(( (SEED)       % 360 ))     # inner portal
HUE_B=$(( (SEED + 40)  % 360 ))     # halo
HUE_C=$(( (SEED + 200) % 360 ))     # deep space

# map HSL -> hex via imagemagick itself
inner=$(magick -size 1x1 "xc:hsl($HUE_A,95%,70%)" -format "%[pixel:u.p{0,0}]" info:)
halo=$(magick  -size 1x1 "xc:hsl($HUE_B,80%,60%)" -format "%[pixel:u.p{0,0}]" info:)
deep=$(magick  -size 1x1 "xc:hsl($HUE_C,60%,10%)" -format "%[pixel:u.p{0,0}]" info:)

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# 1. base: dark nebula — plasma noise, heavy blur, tinted deep
magick -size "${W}x${H}" plasma:fractal \
       -blur 0x40 -modulate 60,140,100 \
       -fill "$deep" -colorize 55 \
       "$TMP/bg.png"

# 2. portal: radial gradient disc, soft bloom
PORTAL=$(( H * 70 / 100 ))
magick -size "${PORTAL}x${PORTAL}" \
       radial-gradient:"$inner"-"$halo" \
       -alpha set -channel A \
       -evaluate multiply 1.0 +channel \
       \( +clone -blur 0x25 \) -compose screen -composite \
       "$TMP/portal.png"

# 3. inner light ring
magick -size "${PORTAL}x${PORTAL}" xc:none \
       -fill none -stroke "$inner" -strokewidth 4 \
       -draw "circle $((PORTAL/2)),$((PORTAL/2)) $((PORTAL/2)),$((PORTAL/6))" \
       -blur 0x6 \
       "$TMP/ring.png"

# 4. composite portal slightly off-centre for that cinematic vibe
OX=$(( (W - PORTAL) / 2 + (RANDOM % 200 - 100) ))
OY=$(( (H - PORTAL) / 2 - 80 ))
magick "$TMP/bg.png" \
       \( "$TMP/portal.png" -alpha set -channel A -evaluate multiply 0.85 +channel \) \
       -geometry +${OX}+${OY} -compose screen -composite \
       \( "$TMP/ring.png" -alpha set -channel A -evaluate multiply 0.6 +channel \) \
       -geometry +${OX}+${OY} -compose screen -composite \
       "$TMP/stage1.png"

# 5. star dust
magick "$TMP/stage1.png" \
       \( +clone -fill black -colorize 100 \
          -seed "$SEED" +noise Random -channel R -threshold 0.08% \
          -channel G -separate -blur 0x0.6 \) \
       -compose screen -composite \
       "$TMP/stage2.png"

# 6. glowing NIMBUS wordmark in bottom-right corner
FONT_CANDIDATES=(
  "/usr/share/fonts/google-noto-sans-fonts/NotoSans-Bold.ttf"
  "/usr/share/fonts/dejavu-sans-fonts/DejaVuSans-Bold.ttf"
  "/usr/share/fonts/liberation-sans-fonts/LiberationSans-Bold.ttf"
)
FONT=""
for f in "${FONT_CANDIDATES[@]}"; do [[ -f "$f" ]] && FONT="$f" && break; done

LABEL_ARGS=()
if [[ -n "$FONT" ]]; then LABEL_ARGS+=( -font "$FONT" ); fi

# two-pass glow: blurred copy underneath the crisp text
magick -background none -fill "$inner" "${LABEL_ARGS[@]}" \
       -pointsize 140 -kerning 6 label:"NIMBUS" \
       \( +clone -background none -shadow 100x25+0+0 -channel A -level 0,60% +channel \) \
       +swap -background none -layers merge +repage \
       "$TMP/mark.png"

MW=$(magick identify -format "%w" "$TMP/mark.png")
MH=$(magick identify -format "%h" "$TMP/mark.png")
MX=$(( W - MW - 80 ))
MY=$(( H - MH - 60 ))

magick "$TMP/stage2.png" "$TMP/mark.png" \
       -geometry +${MX}+${MY} -compose over -composite \
       -quality 92 "$OUT"

echo "[nimbus] wallpaper -> $OUT (seed=$SEED)"
