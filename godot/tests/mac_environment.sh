#!/bin/sh
# Validate the signed app itself, including its shader compilation log.
set -eu
cd "$(dirname "$0")/../.."
build=${1:?absolute Mac build directory}
out=${2:?new output directory}
app="$build/Wanderlust · Malibu One.app"
codesign --verify --deep --strict "$app"
mkdir "$out"
profile=$(mktemp -d)
trap 'rm -rf "$profile"' EXIT
# A valid signature does not guarantee the right section files were packed.
script="$PWD/godot/tests/pack_data.gd"
(
  cd "$profile"
  HOME="$profile" "${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}" --headless \
    --main-pack "$app/Contents/Resources/Wanderlust · Malibu One.pck" \
    --script "$script" --quit-after 10 -- "$build/MalibuOne/data"
) >"$out/pack.log" 2>&1 || { cat "$out/pack.log"; exit 1; }
if grep -q 'ERROR:' "$out/pack.log"; then cat "$out/pack.log"; exit 1; fi
grep '^Verified package data ' "$out/pack.log"
shore=${3:-}
case "$shore" in
  "") modes="enabled control" ;;
  --shore) modes="enabled control no-shore" ;;
  --architecture) modes="enabled no-architecture" ;;
  *) echo "Expected --shore or --architecture" >&2; exit 1 ;;
esac
for mode in $modes; do
  mkdir "$out/$mode"
  set --
  if [ "$mode" = control ]; then set -- --no-flora; fi
  if [ "$mode" = no-shore ]; then set -- --no-shore; fi
  if [ "$mode" = no-architecture ]; then set -- --no-architecture; fi
  log="$out/$mode.log"
  HOME="$profile" "$app/Contents/MacOS/Wanderlust · Malibu One" --audio-driver Dummy --quit-after 2200 \
    -- --capture "$out/$mode" --offscreen "$@" -NSAppSleepDisabled YES >"$log" 2>&1
  if grep -E 'ERROR:|[Ff]ailed to compile|[Tt]imeout waiting for fence' "$log"; then exit 1; fi
  set --
  if [ "$mode" != control ]; then set -- --require-flora; fi
  python3 godot/tests/verify_views.py "$build/MalibuOne/data/views.json" "$out/$mode" --require-landscape "$@"
done
if [ "$shore" = --architecture ]; then
  exec python3 godot/tests/architecture_pixels.py "$build/MalibuOne/data/architecture.json" "$out"
fi
python3 - "$out" <<'PY'
import json, sys
from pathlib import Path
from PIL import Image, ImageChops, ImageStat
on, off = [Path(sys.argv[1])/mode for mode in ("enabled","control")]
a, b = [json.loads((d/"metrics.json").read_text()) for d in (on, off)]
for name in ("coast", "carbon"):
    for field in ("eye_m", "forward", "up", "fov_degrees"):
        if a[name]["lab"][field] != b[name]["lab"][field]:
            sys.exit("Unmatched camera " + name)
    extra = a[name]["primitives"] - b[name]["primitives"]
    left, right = [Image.open(d/(name+".png")).convert("RGB") for d in (on,off)]
    delta = sum(ImageStat.Stat(ImageChops.difference(left,right)).mean)/3
    print(name, "extra primitives", extra, "mean absolute RGB delta", round(delta,4))
    if extra <= 0 or delta < .05:
        sys.exit("Missing rendered vegetation response in " + name)
PY
if [ "$shore" = --shore ]; then
  python3 godot/tests/shore_pixels.py "$out/enabled" "$out/no-shore"
fi
