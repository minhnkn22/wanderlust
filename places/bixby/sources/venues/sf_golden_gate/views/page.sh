#!/bin/sh
# The hotel and its block as a page of their own, as the story's page is made (places/bixby/tools/story_web.py):
#   ATUM=... WORK=... GODOT=... TEMPLATE=... sh page.sh   then   ATUM=... node chrome.mjs $WORK/webpage OUT views hours
set -e
# ATUM is Atum World with feat/bush, WORK a scratch folder, GODOT the editor, TEMPLATE Godot's web_nothreads_release.zip.
B=$(cd "$(dirname "$0")/../../../../game" && pwd)
E=${ATUM:?}; W=${WORK:?}; : ${GODOT:?} ${TEMPLATE:?}
G=$W/webgame; O=$W/webpage
/bin/rm -r "$G" "$O" 2>/dev/null || true
mkdir -p $G/story/places $G/data/story $G/assets/story/sm_bubueys $G/assets/cars $O
rsync -a --exclude '*.uid' --exclude __pycache__ $E/addons $G/
for f in look.gd look.tscn sf_golden_gate.gd sf_golden_gate.tscn sf_bush_looks.gd; do cp $B/story/places/$f $G/story/places/; done
rsync -a $B/data/story/sf_bush $B/data/story/sf_golden_gate $G/data/story/
rsync -a $B/assets/story/sf_bush $G/assets/story/
rsync -a $B/assets/story/sm_bubueys/scans $G/assets/story/sm_bubueys/
for c in model_y wrangler_jk defender_110 porsche_930; do rsync -a $B/assets/cars/$c $G/assets/cars/; done
cp $B/assets/cars/*.json $G/assets/cars/ 2>/dev/null || true
cat > $G/project.godot <<'P'
config_version=5
[application]
config/name="Bush Street"
run/main_scene="res://story/places/look.tscn"
[display]
window/size/viewport_width=1280
window/size/viewport_height=720
window/stretch/mode="canvas_items"
[rendering]
renderer/rendering_method="forward_plus"
renderer/rendering_method.web="gl_compatibility"
reflections/reflection_atlas/reflection_count=2
textures/vram_compression/import_etc2_astc=true
anti_aliasing/quality/msaa_3d=2
lights_and_shadows/directional_shadow/size=2048

[shader_globals]
anka_cloud_clock={"type": "float", "value": 0.0}
P
cat > $G/export_presets.cfg <<P
[preset.0]
name="Web"
platform="Web"
runnable=true
export_filter="all_resources"
include_filter="*.bin,*.json,*.glb,*.gz,*.xz"
exclude_filter=""
export_path=""
[preset.0.options]
custom_template/release="$TEMPLATE"
variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/custom_html_shell="res://shell.html"
P
cp $E/tools/play/web/shell.html $G/shell.html
timeout 600 $GODOT --headless --path $G --import > $W/web.log 2>&1 || true
timeout 300 $GODOT --headless --path $G --script res://addons/anka_world/display/simple_files.gd 2>&1 | tail -1
timeout 900 $GODOT --headless --path $G --export-release Web $O/index.html >> $W/web.log 2>&1
python3 - $O/index.js <<'P'
import sys
p = sys.argv[1]; text = open(p).read()
for wordy in ("webGLContextAttributes.renderViaOffscreenBackBuffer=true;webGLContextAttributes.preserveDrawingBuffer=true", "contextAttributes.renderViaOffscreenBackBuffer=true}"):
    if text.count(wordy) == 1: text = text.replace(wordy, "}" if wordy.endswith("}") else "")
old = "FS.writeFile(path,new Uint8Array(buffer))"
if text.count(old) == 1: text = text.replace(old, "try{FS.unlink(path)}catch(e){}FS.createDataFile(dir,path.slice(idx+1),new Uint8Array(buffer),true,true,true)")
open(p, "w").write(text)
P
for f in ahead.js renderer.js courier.js steady.js; do cp $E/tools/play/web/$f $O/; done
echo "[]" > $O/programs.json
node $E/tools/play/web/pack.mjs $O | tail -2
du -sh $O; ls -la $O | head -30
