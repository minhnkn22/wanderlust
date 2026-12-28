#!/bin/sh
. ~/Wanderlust-native/tools/build-1480c48.env
cd "$1/places/bixby" && $HOME/Wanderlust-native/tools/heavy.sh sh -c "timeout 200 $GODOT --headless --path game -s $HOME/Wanderlust-native/work/story/drive.gd 2>&1 | tail -40"
