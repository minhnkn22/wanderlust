# forecourt.sh OUT [VIEW]: the project's own scripts brought up to date, then its forecourt pictures.
. ~/Wanderlust-native/tools/build-1480c48.env; P=~/Wanderlust-native/work/forecourt-game/MalibuOne; W=$HOME/wanderlust
cp $W/godot/malibu/*.gd $P/; cp $W/godot/regions/malibu_forecourt/forecourt.json $P/data/forecourt/
cp $W/godot/regions/roadside_cafe.json $P/data/; rsync -a --delete --exclude '*.uid' $W/godot/malibu/addons/ $P/addons/
for k in charging_post fuel_dispenser; do cp $W/godot/fixtures/$k/*.bin $W/godot/fixtures/$k/sheet.json $P/data/forecourt/$k/; done
for k in pump-1 pump-2; do cp $W/godot/regions/malibu_forecourt/$k/* $P/data/forecourt/$k/; done
if perl -e 'alarm 20; exec @ARGV' "$GODOT" --headless --path $P --check-only --script res://main.gd 2>&1 | grep -A4 "ERROR"; then exit 1; fi
perl -e 'alarm 80; exec @ARGV' "$GODOT" --path $P --audio-driver Dummy --script $W/godot/tests/forecourt_views.gd -- --capture-trial $1 $2 2>&1 | grep -v "^$" | tail -20
