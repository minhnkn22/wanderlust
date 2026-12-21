#!/bin/sh
# Run one renderer at a time. Always use an isolated profile.
set -eu
cd "$(dirname "$0")/../.."
project=${1:?generated Godot project}
out=${2:?fresh output directory}
mode=${3:-cinematic}
manifest=${4:-"$PWD/godot/regions/malibu_study.json"}
test -f "$project/project.godot" && test -f "$manifest" || exit 1
case "$mode" in
  verify|cinematic) set -- ;;
  balanced) set -- --economy ;;
  reference) set -- --reference ;;
  *) echo 'Use verify, cinematic, balanced or reference' >&2; exit 1 ;;
esac
mkdir "$out"
out=$(cd "$out" && pwd)
dest="$out"
if [ "$mode" = verify ]; then dest=--verify; fi
profile=$(mktemp -d)
trap 'rm -rf "$profile"' EXIT
if [ "$mode" = verify ]; then
  set -- --headless --path "$project" --script "$PWD/godot/tests/world_study.gd" -- --capture-trial "$manifest" "$dest"
else
  if [ "${OFFSCREEN:-0}" = 1 ]; then
    set -- "$@" --offscreen
    if [ "$(uname -s)" = Darwin ]; then set -- "$@" -NSAppSleepDisabled YES; fi
  fi
  set -- --path "$project" --script "$PWD/godot/tests/world_study.gd" -- --capture-trial "$manifest" "$dest" "$@"
fi
if ! HOME="$profile" "${GODOT:-godot}" --audio-driver Dummy --quit-after 2400 "$@" >"$out.log" 2>&1; then
  tail -30 "$out.log"; exit 1
fi
if grep -q 'ERROR:' "$out.log" || ! grep -q '^Study passed ' "$out.log"; then
  tail -30 "$out.log"; exit 1
fi
grep -E 'displacement_m=|^Study passed ' "$out.log"
if [ "$mode" != verify ]; then
  python3 godot/tests/verify_views.py "$manifest" "$out" --tier "$mode"
fi
