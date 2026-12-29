#!/bin/sh
# Stretches of the road without the story as a page, as the story's page is made (places/bixby/tools/story_web.py):
#   ATUM=... WORK=... GODOT=... TEMPLATE=... SCANS=... [STRETCHES="bixby little_sur"] [LOOK=look.json] sh road_page.sh
#   then   ATUM=... QUERY='?stretch=bixby' node road_chrome.mjs $WORK/roadpage OUT views hours [mph]
# ATUM is Atum World, WORK a scratch folder, GODOT the editor, TEMPLATE Godot's web_nothreads_release.zip, SCANS the game's restored assets/scans.
# LOOK is a JSON file whose keys are laid over `look` in the page's copy of data/place.json, to try what the game's data does not say yet.
set -e
H=$(cd "$(dirname "$0")" && pwd)
E=${ATUM:?}; W=${WORK:?}; : ${GODOT:?} ${TEMPLATE:?}
G=$W/roadgame; O=$W/roadpage; D=$H/../../../game
/bin/rm -r "$G" "$O" 2>/dev/null || true
mkdir -p $G/data/stretches $G/assets/scans $G/assets/plants $G/assets/cars $O
rsync -a --exclude '*.uid' --exclude __pycache__ $E/addons $G/
cp $H/road_look.gd $H/road_look.tscn $H/views.json $G/
cp $D/data/place.json $D/data/road.json $D/data/far.bin $D/data/far.json $D/data/far.webp $G/data/
for s in ${STRETCHES:-bixby}; do rsync -a --exclude '*.import' $D/data/stretches/$s $G/data/stretches/; done
if [ -n "$LOOK" ]; then python3 - $G/data/place.json $LOOK <<'L'
import json, sys
place = json.load(open(sys.argv[1])); place["look"].update(json.load(open(sys.argv[2])))
json.dump(place, open(sys.argv[1], "w"))
L
fi
cp ${SCANS:?}/polyhaven.json $G/assets/scans/
for scan in grass_ground dry_ground_rocks rock_face_03 aerial_rocks_02 forest_leaves_04 clean_asphalt gravel_road concrete_wall_008 weathered_plank_siding rustic_stone_wall_02; do rsync -a --exclude '*.exr' $SCANS/$scan $G/assets/scans/; done
rsync -a ${PLANTS:-$D/assets/plants/big_sur} $G/assets/plants/
mkdir -p $G/assets/stones && rsync -a $D/assets/stones/boulders $G/assets/stones/
for car in ${CARS_ASKED:-}; do rsync -a ${CARS:-$D/assets/cars}/$car $G/assets/cars/; done
# Pictures that are read at run time, packed for the graphics card (pictures_pack.gd), as at Fort Point: the same parcel serves both.
PACK="$G/assets/plants $G/assets/stones"
cat > $G/project.godot <<'P'
config_version=5
[application]
config/name="Road"
run/main_scene="res://road_look.tscn"
[display]
window/size/viewport_width=1280
window/size/viewport_height=720
window/stretch/mode="canvas_items"
[rendering]
renderer/rendering_method="forward_plus"
renderer/rendering_method.web="gl_compatibility"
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
timeout 600 $GODOT --headless --path $G --script res://addons/anka_world/pictures_pack.gd -- --pad4 ${ATLAS:+--resize far.bin:$ATLAS --resize far_n.bin:$ATLAS} $PACK 2>&1 | tail -1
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
du -sh $O
