#!/usr/bin/env bash
# Ensure awww-daemon is running and apply one wallpaper to all outputs.
#
# Usage: awww-wallpaper.sh <image> [awww img options...]
#
# NSHELL_EXPECTED_OUTPUTS may list comma-separated output names that must be
# visible before applying. This prevents a hotplugged monitor from being missed
# while awww-daemon is still registering it.
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
STATE="$ROOT/state"

[[ $# -ge 1 ]] || {
  echo "usage: awww-wallpaper.sh <image> [awww img options...]" >&2
  exit 2
}

IMG="$(realpath -- "$1")"
shift
[[ -f "$IMG" ]] || {
  echo "awww-wallpaper.sh: no such image: $IMG" >&2
  exit 1
}

mkdir -p "$STATE"

query_outputs() {
  local json outputs
  json="$(awww query --json 2>/dev/null)" || return 0
  outputs="$(jq -r '
    if type == "object" then
      [.[] | if type == "array" then .[] else . end | .name // empty]
      | unique
      | join(",")
    else
      ""
    end
  ' <<<"$json" 2>/dev/null)" || outputs=""
  printf '%s' "$outputs"
}

has_expected_outputs() {
  local found="$1" expected="$2" wanted
  [[ -z "$expected" ]] && return 0
  IFS=',' read -ra wanted <<<"$expected"
  for output_name in "${wanted[@]}"; do
    [[ -z "$output_name" ]] && continue
    case ",$found," in
      *",$output_name,"*) ;;
      *) return 1 ;;
    esac
  done
  return 0
}

wait_for_outputs() {
  local expected="${NSHELL_EXPECTED_OUTPUTS:-}" found=""
  for _ in $(seq 1 150); do
    found="$(query_outputs)"
    if [[ -n "$found" ]] && has_expected_outputs "$found" "$expected"; then
      printf '%s' "$found"
      return 0
    fi
    sleep 0.1
  done
  return 1
}

# Start the daemon if it is not yet running. On first shell startup there is no
# awww-daemon, so the compositor stays black until it is launched and fed the
# remembered wallpaper.
if ! awww query >/dev/null 2>&1; then
  if ! pgrep -x awww-daemon >/dev/null 2>&1; then
    nohup awww-daemon >>"$STATE/awww.log" 2>&1 </dev/null &
  fi
  for _ in $(seq 1 100); do
    awww query >/dev/null 2>&1 && break
    sleep 0.1
  done
fi

if ! awww query >/dev/null 2>&1; then
  echo "awww-wallpaper.sh: awww-daemon is not responding" >&2
  exit 1
fi

OUTPUTS="$(wait_for_outputs)" || {
  echo "awww-wallpaper.sh: no matching outputs available" >&2
  exit 1
}

awww img "$IMG" --outputs "$OUTPUTS" "$@"
