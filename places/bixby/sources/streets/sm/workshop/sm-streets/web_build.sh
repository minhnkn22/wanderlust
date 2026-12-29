# the drive as a web page, in page/: stage of look.sh made simple and exported without threads
W=$HOME/Wanderlust-native/work/sm-streets; D=$HOME/Wanderlust-native/work/dewey-room; P=${BIXBY:-/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby}; B=$W/stage_web
. ~/Wanderlust-native/tools/build-1480c48.env; mkdir -p $B $W/page
sh $D/stage.sh $P/game; rsync -a --delete $HOME/Wanderlust-native/work/dewey-engine/addons $D/stage/
for c in $HOME/Wanderlust-native/work/dewey-engine/assets/cars/*; do cp $c/far.glb.bin $c/plain.glb.bin $D/stage/assets/cars/$(basename $c)/; done
rsync -a --delete --exclude /shell.html --exclude /streets_drive.gd --exclude /streets_drive.tscn --exclude /streets_route.json --exclude /export_presets.cfg --exclude /project.godot $D/stage/ $B/; cp $D/stage/project.godot $P/tests/streets_drive.gd $P/tests/streets_route.json $B/; [ -n "$DRIVE" ] && cp $DRIVE $B/streets_drive.gd
printf '[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://streets_drive.gd" id="1"]\n[node name="W" type="Node"]\nscript = ExtResource("1")\n' > $B/streets_drive.tscn
sed -i '' -E 's#run/main_scene=.*#run/main_scene="res://streets_drive.tscn"#; s#screen_space_aa=2#screen_space_aa=0#; s#^\[rendering\]$#[rendering]\nrenderer/rendering_method.web="gl_compatibility"#' $B/project.godot
cat > $B/export_presets.cfg <<X
[preset.0]
name="Web"
platform="Web"
runnable=true
export_filter="all_resources"
include_filter="data/story/sm/*,data/story/sm_houses/*,data/story/sm_homes*/*,data/story/sm_streets/*,data/story/sm_dewey/*,data/story/sm_plants/*,data/story/sm_street/*,data/journey.json,assets/cars/model_y/*,assets/cars/*/far.glb.bin,assets/cars/*/plain.glb.bin,assets/cars/*/sheet.json,data/venues/*.json,*.json"
exclude_filter=""
export_path=""
[preset.0.options]
custom_template/release="$HOME/Wanderlust-native/work/web/tpl/web_nothreads_release.zip"
variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/custom_html_shell="res://shell.html"
X
# As story_web.py lays it out: what is on the way, and the town beyond 180 m of Dewey Street, travel later.
rm -rf $W/page/parts; mkdir -p $W/page/parts/data/story/sm; python3 - $B $W/page/parts $GODOT <<'Y'
import json,math,shutil,subprocess,sys
from pathlib import Path
b,parts,godot=Path(sys.argv[1]),Path(sys.argv[2]),sys.argv[3]
for at in json.loads((b/"data/journey.json").read_text())["scenes"]["sm"].get("on_the_way",[]):
    rel=at.removeprefix("res://"); out=parts/(rel+".pck"); out.parent.mkdir(parents=True,exist_ok=True)
    print(subprocess.run([godot,"--headless","--script",Path.home()/"Wanderlust-native/work/dewey-engine/tools/play/parcel.gd","--",b/rel,at,out],capture_output=True,text=True).stdout.strip().splitlines()[-1], out.stat().st_size); shutil.rmtree(b/rel)
n=0
for row in json.loads((b/"data/story/sm/town.json").read_text())["sections"]:
    lo,hi=row["low"],row["high"]
    if math.hypot(max(lo[0]-438.75,438.75-hi[0],0),max(lo[2]-1225.6,1225.6-hi[2],0))>=180:
        f=b/"data/story/sm"/(row["id"]+".glb.bin")
        if f.is_file(): shutil.move(f,parts/"data/story/sm"/f.name); n+=1
print(n,"sections later")
sys.path.insert(0,str(Path.home()/"Wanderlust-native/work/dewey-engine")); from tools.streets.carry import carry
print("carried",carry(b/"data/story/sm",parts/"data/story/sm",b/"data/story/sm_streets"))
Y
# PATCH=1: says how long a parcel takes to come in
[ -n "$PATCH" ] && python3 $W/patch_later.py $B/addons/anka_world/onward/later.gd
A=$HOME/Wanderlust-native/work/dewey-engine/tools/play/web; cp $A/shell.html $B/
timeout 300 $GODOT --headless --path $B --import 2>&1 | grep -E "ERROR|SHADER" | grep -v main.tscn | head -5
timeout 300 $GODOT --headless --path $B --script res://addons/anka_world/display/simple_files.gd 2>&1 | tail -1
# Without the template the rest of the page stays as it was, and only its pack is new.
rm -f $W/page/index.pck; if [ -f $HOME/Wanderlust-native/work/web/tpl/web_nothreads_release.zip ]; then X="--export-release Web $W/page/index.html"; else X="--export-pack Web $W/page/index.pck"; fi
timeout 300 $GODOT --headless --path $B $X 2>&1 | grep -A3 ERROR | grep -v "older.gd\|story.gd" | head -20
python3 - $W/page/index.js <<'Y'
import sys
p=sys.argv[1];t=open(p).read()
for w in ("webGLContextAttributes.renderViaOffscreenBackBuffer=true;webGLContextAttributes.preserveDrawingBuffer=true","contextAttributes.renderViaOffscreenBackBuffer=true}"):
    if t.count(w)==1: t=t.replace(w,"}" if w.endswith("}") else "")
open(p,"w").write(t)
Y
for f in ahead renderer courier steady; do cp $A/$f.js $W/page/; done; echo '{"version":2,"context":{},"extensions":[],"first":0,"occasions":["early","drive"],"lines":[],"shaders":[],"programs":[]}' > $W/page/programs.json; [ -f $W/programs.keep.json ] && cp $W/programs.keep.json $W/page/programs.json
sed -i '' 's#<script src="ahead.js">#<script>if(location.search.includes("record="))window.atumAheadRecord=true</script>&#' $W/page/index.html
 ls -la $W/page | cut -c30-
