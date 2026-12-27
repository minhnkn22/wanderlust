# stones.sh OUT [SCRIPT]: the working engine and scripts in the trial project, then pictures of the boulders.
. ~/Wanderlust-native/tools/build-1480c48.env; P=~/Wanderlust-native/work/forecourt-game/MalibuOne; W=~/wanderlust; S=/private/tmp/claude-501/-Users-nmmacmini-wanderlust/66b77940-ee36-4232-a668-931b6b177d2b/scratchpad
cp $W/godot/malibu/*.gd $P/; rsync -a --exclude '*.uid' ~/anka-world/addons/ $P/addons/
mkdir -p $P/data/boulders/scans; cp $W/godot/regions/malibu_boulders/stones.json $P/data/boulders/; cp ~/anka-world/assets/stones/boulders/*.bin ~/anka-world/assets/stones/boulders/sheet.json $P/data/boulders/scans/
if perl -e 'alarm 25; exec @ARGV' "$GODOT" --headless --path $P --check-only --script res://main.gd 2>&1 | grep -A4 "ERROR"; then exit 1; fi
sh ~/Wanderlust-native/tools/run/shots.sh $P ${2:-$S/places.gd} $1
