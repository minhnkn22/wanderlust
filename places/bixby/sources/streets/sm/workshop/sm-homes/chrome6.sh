#!/bin/sh
# chrome6.sh N FROM TO PLACE...: the page, pictures of a stretch from the driver's seat and from behind, and the drive through it at 25 mph
N=$1 F0=$2 T0=$3; shift 3; cd ~/Wanderlust-native/work/sm-streets; V=$(for k in "$@"; do printf "%s,%sc," $k $k; done)
[ -z "$NOBUILD" ] && sh web_build.sh 2>&1 | grep -iE "error|sections|homes|carried|index.pck" | tail -12
F='frames|most|from |steps|longest|parcels|phys_footprint|gpu|error|SCRIPT'
sh web_drive.sh "views=${V%,}&air=.06,0" 2>&1 | grep -iE "$F|MB" | cut -c1-260; mkdir -p ../sm-homes/web_$N; for k in "$@"; do n=$(printf "%04d" $k); cp shots/web/$n.jpg shots/web/${n}c.jpg ../sm-homes/web_$N/; done
for i in 1 2; do echo "== drive $i"; sh web_drive.sh "from=$F0&to=$T0&late=$((F0+40))&speed=11.2" 2>&1 | grep -E "$F" | cut -c1-900; done
