#!/bin/sh
# Ocean Park on this computer, from hanoi/:
#   sh tools/try.sh            plays it, middle quality. `sh tools/try.sh full` and `sh tools/try.sh cheap` are the other two
#   sh tools/try.sh numbers    measures the showcase drive in middle quality, about two minutes, into numbers.txt. `numbers full` and `numbers cheap` do the others
#   sh tools/try.sh pictures   takes the pictures of the showcase drive, full quality, 1920 x 1080, into pictures/
#   sh tools/try.sh browser    plays it here and shows it in a browser elsewhere, on your own Tailscale network: phone, tablet, laptop. One plays, others watch. Ctrl+C ends it
# The first time it makes the place, which takes about ten minutes, and again after `git pull` brought something new to make it from. It fetches the version of Atum World that it needs by itself, into build/.
set -eu
cd "$(dirname "$0")/.."
: "${GODOT:=$(command -v godot || echo /Applications/Godot.app/Contents/MacOS/Godot)}"
export GODOT
[ -x "$GODOT" ] || { echo "Godot 4.7.2 is missing: brew install --cask godot"; exit 1; }
case "$("$GODOT" --version)" in 4.7.*) ;; *) echo "This place wants Godot 4.7.2, and here is $("$GODOT" --version): brew upgrade --cask godot"; exit 1;; esac
if [ -z "${PYTHON:-}" ]; then
  for one in python3.13 python3.12 python3.14 python3; do
    if command -v $one >/dev/null && $one -c 'import sys; sys.exit(not (3, 12) <= sys.version_info[:2] <= (3, 14))'; then PYTHON=$(command -v $one); break; fi
  done
  [ -n "${PYTHON:-}" ] || { echo "Python 3.12, 3.13 or 3.14 is missing: brew install python@3.13"; exit 1; }
fi
export PYTHON
# What the place is made from, as Git has it. A folder in which this script never made anything is somebody's workshop: it is left as it is.
from=$(git ls-tree HEAD atum.lock.json sources tools game/data game/assets 2>/dev/null | cksum)
old() { [ -d build/atum-world ] && [ "$(cat build/made 2>/dev/null)" != "$from" ]; }
if [ ! -f game/data/finish/finish.json ] || old; then
  command -v node >/dev/null || { echo "Node is missing: brew install node"; exit 1; }
  # What the tools need, in a folder of its own, in the versions they were tried with.
  if [ ! -f build/venv/ready ]; then
    echo "Fetching what the tools need"
    "$PYTHON" -m venv build/venv
    build/venv/bin/pip install -q --disable-pip-version-check --only-binary=:all: numpy==2.5.5 shapely==2.2.0 mapbox_earcut==2.1.0 pillow==13.0.0 rasterio==1.5.1 pyproj==3.8.0 opencv-python-headless==5.0.0.93 scipy==1.18.1
    touch build/venv/ready
  fi
  PYTHON=$PWD/build/venv/bin/python
  if [ -z "${ENGINE:-}" ]; then
    ENGINE=$PWD/build/atum-world
    pin=$("$PYTHON" -c 'import json; print(json.load(open("atum.lock.json"))["commit"])')
    [ -d "$ENGINE/.git" ] || { git init -q "$ENGINE"; git -C "$ENGINE" remote add origin https://github.com/anka-ventures-labs/atum-world; }
    git -C "$ENGINE" cat-file -e "$pin^{commit}" 2>/dev/null || { echo "Fetching Atum World $pin"; git -C "$ENGINE" fetch -q --depth 1 origin "$pin"; }
  fi
  export ENGINE
  # What an older state made or brought would stand beside the new. All of it is ignored by Git and is made again.
  if old; then
    [ ! -f game/data/finish/finish.json ] || echo "There is something new: making the place again"
    git clean -fdXq game/assets game/data; rm -rf game/.godot
  fi
  sh tools/all.sh
  echo "$from" >build/made
fi
[ -d game/.godot ] || "$GODOT" --headless --path game --import >/dev/null 2>&1 || :
# Pictures as the graphics card likes them: a quarter of their memory. Once, some minutes. After that only what is new.
pack() { echo "Packing the pictures for the graphics card, once, about ten minutes"; "$GODOT" --headless --path game --script "$PWD/atum/tools/play/pack.gd"; }
if [ -f atum/tools/play/packed.py ]; then "$PYTHON" atum/tools/play/packed.py game || pack
elif [ ! -d game/data/pictures ]; then pack
fi
case "${1:-middle}" in
  numbers)
    level=${2:-middle}; [ "$level" = full ] && level="" || level="--$level"
    "$GODOT" --path game --resolution 1920x1080 --script "$PWD/tools/numbers.gd" -- $level;;
  pictures)
    mkdir -p build pictures
    "$PYTHON" -c 'import json; json.dump(json.load(open("game/data/drive.json"))["views"], open("build/views.json", "w"))'
    "$GODOT" --path game --resolution 1920x1080 -- --views "$PWD/build/views.json" --capture "$PWD/pictures";;
  browser)
    command -v node >/dev/null || { echo "Node is missing: brew install node"; exit 1; }
    command -v ffmpeg >/dev/null || { echo "ffmpeg is missing: brew install ffmpeg"; exit 1; }
    # What this computer is called on the Tailscale network, unless it is said: `browser NAME`.
    net=$(command -v tailscale || echo /Applications/Tailscale.app/Contents/MacOS/Tailscale)
    name=${2:-$("$net" status --json 2>/dev/null | node -e 'let t="";process.stdin.on("data",d=>t+=d).on("end",()=>{try{console.log(JSON.parse(t).Self.DNSName.replace(/\.$/,""))}catch{}})')}
    port=${PORT:-8030}
    echo "On this computer: http://localhost:$port"
    if [ -n "$name" ]; then
      echo "On your other devices: https://$name:8460"
      echo "Once, in another window, so that they get there: tailscale serve --bg --https=8460 http://127.0.0.1:$port"
    else echo "For other devices this computer has to be on Tailscale"; fi
    exec node atum/tools/play/stream/serve.mjs game --port "$port" --host "$name" --name "Ocean Park" --share 75 --idle 90 --home build/browser \
      --touch "F:In / out,G:Drive for me,T:Where to,C:Camera,L:Later,Space:Brake,Tab:Hide text" -- --middle;;
  full) "$GODOT" --path game;;
  *) "$GODOT" --path game -- "--${1:-middle}";;
esac
