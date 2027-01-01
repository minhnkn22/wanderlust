#!/bin/sh
# Writes story_programs.json.xz anew, from nothing: every shader the page meets, so that none stops the picture.
#   sh places/bixby/tools/story_record.sh PAGE        PAGE: the folder "page" of story_web.py's --out
# Do it whenever a shader, a kind of surface or a place in the story has changed; "missed" in the check says so.
# Runs the story, the coastal approach and the detailed highway at two pixel densities.
# RUN: a command to put before each round (one that waits for its turn on the machine).
set -e
P=$(cd "$1" && pwd); T=$(cd "$(dirname "$0")" && pwd); L=$(mktemp -d)
put() { cp "$1" "$P/programs.json"; node -e '
const f = require("fs"), z = require("zlib"), p = process.argv[1], w = {}
new Function("window", f.readFileSync(p + "/pieces.js", "utf8"))(w)   // It names every file with its length.
w.atumPieces["programs.json"] = [["programs.json", f.statSync(p + "/programs.json").size]]
f.writeFileSync(p + "/pieces.js", "window.atumPieces = " + JSON.stringify(w.atumPieces) + ";")
for (const n of ["programs.json", "pieces.js"]) f.writeFileSync(`${p}/${n}.br`, z.brotliCompressSync(f.readFileSync(`${p}/${n}`), { params: { [z.constants.BROTLI_PARAM_QUALITY]: 9, [z.constants.BROTLI_PARAM_LGWIN]: 24 } }))' "$P"; }
echo '{"version":2,"context":{},"extensions":[],"first":0,"occasions":["early","drive"],"lines":[],"shaders":[],"programs":[]}' > "$L/list.json"; put "$L/list.json"
for round in "tour 1" "story 1" "coast 1" "coast 2" "story 2" "tour 2" "road 2" "road 1"; do
  $RUN node "$T/story_browser_check.mjs" --page "$P" --port 8031 --mode ${round% *} --dpr ${round#* } --record "$L/next.json" > "$L/check.json" 2> "$L/check.err" || { tail -3 "$L/check.err"; echo "$round: some checks failed ($L/check.json)" >&2; exit 1; }
  [ -s "$L/next.json" ] || exit 1
  mv "$L/next.json" "$L/list.json"; put "$L/list.json"
  python3 -c "import json,sys; print(sys.argv[2], json.load(open(sys.argv[1]))['ahead'])" "$L/check.json" "$round"
done
python3 -c "
import json, lzma, sys
d = open(sys.argv[1], 'rb').read(); o = json.loads(d); x = lzma.compress(d, preset=9 | lzma.PRESET_EXTREME)
open(sys.argv[2], 'wb').write(x); print(len(o['programs']), 'programs,', len(x), 'bytes')" "$L/list.json" "$T/story_programs.json.xz"
