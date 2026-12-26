#!/bin/sh
# Takes the place as it is now to where it is played. Nobody may be playing.
pgrep -f 'play-bixby/Bixby|--path .*Bixby' && { echo "Somebody plays"; exit 1; }
. ~/Wanderlust-native/tools/build-1480c48.env
rsync -a --delete --exclude .godot --exclude '*.uid' ~/wanderlust/places/bixby/game/ ~/Wanderlust-native/play-bixby/Bixby/
[ "$1" = import ] && $GODOT --headless --path ~/Wanderlust-native/play-bixby/Bixby --import 2>&1 | grep -iE '^(script )?error'
echo up to date
