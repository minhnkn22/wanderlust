#!/bin/sh
# look.sh NAME VIEWS: pictures only, of the page as it is built; to look_NAME
cd ~/Wanderlust-native/work/sm-streets; sh web_drive.sh "views=$2&air=.06,0" 2>&1 | grep -E "MB|ERR|SCRIPT" | cut -c1-200; mkdir -p ../sm-homes/look_$1; for v in $(echo $2 | tr , ' '); do k=${v%c}; n=$(printf "%04d" $k); [ "$k" = "$v" ] || n=${n}c; cp shots/web/$n.jpg ../sm-homes/look_$1/; done
