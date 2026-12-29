#!/bin/sh
set -eu
WORK="$HOME/.t3/worktrees/wanderlust/t3-af7b0914-f3df6215702db535"
ENGINE="$HOME/Wanderlust-native/work/neon-engine"
SCRATCH="$HOME/.t3/userdata/providers/antigravity/ac0a3dfd6dddb20962cecff6ee5fe65e19d3923be20e52c5ab52ff877f7e4c32/antigravity-acp/brain/61fad069-9fb0-49c0-a380-a14f4ba8a2d2/scratch"
OUT="$HOME/Wanderlust-native/work/neon/p_astra"
BASE="$HOME/Wanderlust-native/play-browser/page/story"
METAL="$(getconf DARWIN_USER_CACHE_DIR)/com.google.Chrome.helper/com.apple.metal"

cleanup() {
  rm -rf "$OUT"
}
trap cleanup EXIT

. "$HOME/Wanderlust-native/tools/build-1480c48.env"
export GODOT
export PATH="$HOME/Wanderlust-native/tools/py/bin:$PATH"
export ATUM="$ENGINE"

echo "=== PRE-BUILD DISK & METAL ==="
df -h / | tail -n 1
du -sk "$METAL"

echo "=== 1. BUILD p_astra ==="
cd "$WORK"
rm -rf "$OUT"
"$HOME/Wanderlust-native/tools/py/bin/python3" places/bixby/tools/story_web.py \
  --out "$OUT" \
  --template "$HOME/Wanderlust-native/work/web/tpl/web_nothreads_release.zip" \
  --cache "$HOME/Wanderlust-native/work/neon/stretch_cache" \
  --stretches "$HOME/wanderlust/places/bixby/game/data/stretches"
rm -rf "$OUT/game"
df -h / | tail -n 1

echo "=== 2. F6 (3 interleaved warm pairs, committed 3-element story_programs.json.xz) ==="
node "$SCRATCH/check_astra_fixes.mjs" --only f6 --base "$BASE" --new "$OUT/page" --out "$SCRATCH/astra_f6_legacy.json"

echo "=== 3. WARM STORY (dpr=1) ==="
node places/bixby/tools/story_browser_check.mjs --page "$OUT/page" --port 8039 --mode story --dpr 1 --out "$SCRATCH/astra_warm_story.json"

echo "=== 4. WARM ROAD (dpr=1) ==="
node places/bixby/tools/story_browser_check.mjs --page "$OUT/page" --port 8039 --mode road --dpr 1 --out "$SCRATCH/astra_warm_road.json"

echo "=== 5. F2 (Bixby->SM), F3 (Evening Dewey+Bush), F4 (30fps CDP) ==="
node "$SCRATCH/check_astra_fixes.mjs" --only f234 --new "$OUT/page" --out "$SCRATCH/astra_f234.json"

echo "=== 6. F6 with F9 density-tagged pipelines (temp copy only, NOT committed) ==="
cp "$OUT/page/programs.json" "$OUT/programs.json.orig"
cp "$OUT/page/programs.json.br" "$OUT/programs.json.br.orig"
node -e '
const fs = require("fs"), zlib = require("zlib");
const p = process.argv[1];
const data = JSON.parse(fs.readFileSync(p, "utf8"));
const fbos = data.pipelines.fbos;
const fboMask = fbos.map((f) => {
  const fmts = (f.att || []).map((a) => a[2]);
  if (fmts.includes(0x881a)) return 2; // RGBA16F (dpr=2 HDR only)
  if (fmts.includes(0x8059)) return 1; // RGB10_A2 (dpr=1 only)
  return 3;
});
data.pipelines.byProgram = data.pipelines.byProgram.map((arr, i) => {
  const rowMask = data.programs[i][2];
  return arr.map(([fi, vi, si]) => [fi, vi, si, (fboMask[fi] & rowMask) || rowMask]);
});
const text = JSON.stringify(data);
fs.writeFileSync(p, text);
fs.writeFileSync(p + ".br", zlib.brotliCompressSync(Buffer.from(text), { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 9 } }));
' "$OUT/page/programs.json"
node "$SCRATCH/check_astra_fixes.mjs" --only f6 --base "$BASE" --new "$OUT/page" --out "$SCRATCH/astra_f6_f9.json"
mv "$OUT/programs.json.orig" "$OUT/page/programs.json"
mv "$OUT/programs.json.br.orig" "$OUT/page/programs.json.br"

echo "=== 7. ONE COLD RUN (--cold, dpr=1) ==="
echo "METAL_BEFORE_COLD:"
du -sk "$METAL"
node places/bixby/tools/story_browser_check.mjs --page "$OUT/page" --port 8039 --mode story --dpr 1 --cold --out "$SCRATCH/astra_cold_story.json"
echo "METAL_AFTER_COLD:"
du -sk "$METAL"

echo "=== 8. DELETE p_astra & CHECK DISK ==="
rm -rf "$OUT"
df -h / | tail -n 1

echo "=== 9. ATUM WORLD tests/run.sh country ==="
cd "$ENGINE"
sh tests/run.sh country
echo "=== ALL HEAVY CHECKS DONE ==="
