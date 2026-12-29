#!/bin/sh
# see.sh FOLDER OUT VIEWS... with the engine of my branch
D=$HOME/Wanderlust-native/work/sm-homes/stage; mkdir -p $D; [ -f $D/project.godot ] || printf 'config_version=5\n[application]\nconfig/name="see"\n[rendering]\nanti_aliasing/quality/msaa_3d=2\n' > $D/project.godot
for f in architecture display kerbside props roomlight; do mkdir -p $D/addons/anka_world/$f; rsync -a --delete $HOME/Wanderlust-native/work/dewey-engine/addons/anka_world/$f/ $D/addons/anka_world/$f/; done; cp $HOME/Wanderlust-native/work/dewey-engine/addons/anka_world/*.gd* $D/addons/anka_world/
. ~/Wanderlust-native/tools/build-1480c48.env; [ -d $D/.godot ] || $GODOT --headless --path $D --import >/dev/null 2>&1
timeout 90 $GODOT --path $D --script $HOME/Wanderlust-native/work/sm-homes/see.gd -- "$@" 2>&1 | grep -vE "^Godot|^$|^OpenGL|^Metal" | cut -c1-300 | head -30
