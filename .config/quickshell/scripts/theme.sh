#!/usr/bin/env bash
# Apply a wallpaper and regenerate the shell palette from it.
#
# Order matters: the palette is written before the visible image changes, so the
# bar never renders a new wallpaper with the previous colors.
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
STATE="$ROOT/state"

usage() {
  echo "usage: theme.sh <image> [source-color-index] [scheme]" >&2
  exit 2
}

[[ $# -ge 1 && $# -le 3 ]] || usage
[[ -f "$1" ]] || {
  echo "theme.sh: no such image: $1" >&2; exit 1
}

SOURCE_INDEX="${2:-}"
if [[ "$SOURCE_INDEX" == "auto" ]]; then
  SOURCE_INDEX=""
fi
if [[ -n "$SOURCE_INDEX" && ! "$SOURCE_INDEX" =~ ^[0-4]$ ]]; then
  echo "theme.sh: source-color-index must be 0-4: $SOURCE_INDEX" >&2
  exit 2
fi

SCHEME="${3:-scheme-tonal-spot}"
case "$SCHEME" in
  scheme-content|scheme-expressive|scheme-fidelity|scheme-fruit-salad|scheme-monochrome|scheme-neutral|scheme-rainbow|scheme-tonal-spot|scheme-vibrant|scheme-smart) ;;
  *)
    echo "theme.sh: invalid matugen scheme: $SCHEME" >&2
    exit 2
    ;;
esac

IMG="$(realpath -- "$1")"

mkdir -p "$STATE" "$ROOT/theme"

# 1. Palette first. A chosen source color index selects one of matugen's
# extracted colors; without one, fall back to its most saturated candidate.
MATUGEN_ARGS=(image "$IMG" -m dark -t "$SCHEME" --config "$ROOT/matugen/config.toml")
if [[ -n "$SOURCE_INDEX" ]]; then
  MATUGEN_ARGS+=(--source-color-index "$SOURCE_INDEX")
else
  MATUGEN_ARGS+=(--prefer saturation)
fi

matugen "${MATUGEN_ARGS[@]}"

jq -e . "$ROOT/theme/colors.json" >/dev/null 2>&1 || {
  echo "theme.sh: matugen produced an invalid colors.json" >&2
  exit 1
}

# 2. Make sure the wallpaper daemon is ready, then show the image on every
# connected output (including a second monitor). Random across every awww
# transition, with a smooth bezier curve and a randomized origin/angle so
# repeated changes never feel identical.
POSITIONS=(center top-left top-right bottom-left bottom-right top bottom left right)
ANGLES=(0 45 90 135 180 225 270 315)
POS="${POSITIONS[$((RANDOM % ${#POSITIONS[@]}))]}"
ANGLE="${ANGLES[$((RANDOM % ${#ANGLES[@]}))]}"

"$ROOT/scripts/awww-wallpaper.sh" "$IMG" \
  --transition-type random \
  --transition-duration 1.3 \
  --transition-fps 60 \
  --transition-pos "$POS" \
  --transition-angle "$ANGLE" \
  --transition-bezier 0.22,1.0,0.36,1.0

# 3. Remember the choice for the picker UI.
printf '%s\n' "$IMG" >"$STATE/wallpaper"
printf '%s\n' "${SOURCE_INDEX:-auto}" >"$STATE/wallpaper-source"
printf '%s\n' "$SCHEME" >"$STATE/wallpaper-scheme"
