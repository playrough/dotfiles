#!/usr/bin/env bash
set -euo pipefail

save_capture() {
  local mode="$1"
  local tmp="" path_pattern path dir file="" saved=false copied=false body=""
  local save copy summary display_path source

  cleanup() {
    if [[ -n "${tmp:-}" && -f "${tmp:-}" ]]; then
      rm -f -- "$tmp"
    fi
  }
  trap cleanup EXIT

  path_pattern="$(umbriel config get screenshot.path 2>/dev/null || true)"
  [[ -n "$path_pattern" ]] || path_pattern="~/Pictures/Screenshots/%Y-%m-%d_%H-%M-%S.png"

  case "$path_pattern" in
  "~") path_pattern="$HOME" ;;
  "~/"*) path_pattern="$HOME/${path_pattern#\~/}" ;;
  esac

  path="$(date +"$path_pattern")"
  dir="$(dirname -- "$path")"
  mkdir -p -- "$dir"
  tmp="$(mktemp "$dir/.screenshot-XXXXXX")"

  cat >"$tmp"
  if [[ ! -s "$tmp" ]]; then
    return 0
  fi

  save="$(umbriel config get screenshot.save_to_file 2>/dev/null || echo true)"
  copy="$(umbriel config get screenshot.copy_to_clipboard 2>/dev/null || echo true)"

  if [[ "$save" == "true" ]]; then
    mv -f -- "$tmp" "$path"
    tmp=""
    file="$path"
    saved=true
  fi

  if [[ "$copy" == "true" ]]; then
    source="${file:-$tmp}"
    if command -v wl-copy >/dev/null 2>&1 && wl-copy --type image/png <"$source" 2>/dev/null; then
      copied=true
    fi
  fi

  if [[ "$saved" != "true" && "$copied" != "true" ]]; then
    return 0
  fi

  case "$mode" in
  region) summary="Region captured" ;;
  window) summary="Window captured" ;;
  all) summary="All outputs captured" ;;
  *) summary="Screenshot captured" ;;
  esac

  if [[ "$saved" == "true" ]]; then
    display_path="$file"
    if [[ "$file" == "$HOME/"* ]]; then
      display_path="~/${file#"$HOME/"}"
    fi
    body="Saved to $display_path"
    if [[ "$copied" == "true" ]]; then
      body+=" · copied to clipboard"
    fi

    # Wait for the default action in the background so the screenshot
    # pipeline can finish immediately.
    (
      action="$(notify-send -a "Screenshot" -i camera -A "default=Open with feh" --wait "$summary" "$body" 2>/dev/null || true)"
      if [[ "$action" == "default" && -f "$file" ]]; then
        max_w=1200
        max_h=800
        img_w=""
        img_h=""
        read -r img_w img_h < <(magick identify -format '%w %h\n' -- "$file" 2>/dev/null) || true
        if [[ "$img_w" =~ ^[0-9]+$ && "$img_h" =~ ^[0-9]+$ && "$img_w" -gt 0 && "$img_h" -gt 0 ]]; then
          if ((img_w > max_w || img_h > max_h)); then
            if ((img_w * max_h > img_h * max_w)); then
              new_w=$max_w
              new_h=$(((img_h * max_w + img_w / 2) / img_w))
            else
              new_h=$max_h
              new_w=$(((img_w * max_h + img_h / 2) / img_h))
            fi
            ((new_w < 1)) && new_w=1
            ((new_h < 1)) && new_h=1
          else
            new_w=$img_w
            new_h=$img_h
          fi
          geometry="${new_w}x${new_h}"
        else
          geometry="${max_w}x${max_h}"
        fi
        setsid feh -B "#000000" --geometry "$geometry" --scale-down -- "$file" >/dev/null 2>&1 </dev/null &
      fi
    ) >/dev/null 2>&1 </dev/null &
  else
    body="Copied to clipboard"
    notify-send -a "Screenshot" -i camera "$summary" "$body" >/dev/null 2>&1 || true
  fi
}

if [[ "${1:-}" == "--pipe" ]]; then
  save_capture "${2:-output}"
  exit 0
fi

mode="${1:-output}"
case "$mode" in
output | region | window | all) ;;
*)
  echo "usage: $(basename -- "$0") [output|region|window|all]" >&2
  exit 2
  ;;
esac

self="$(cd -- "$(dirname -- "$0")" && pwd)/$(basename -- "$0")"
printf -v pipe_cmd '%q --pipe %q' "$self" "$mode"
exec umbriel msg "screenshot-$mode" --pipe "$pipe_cmd"
