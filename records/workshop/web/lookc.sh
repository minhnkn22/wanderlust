# lookc.sh NAME VIEWS: as look.sh, in the simple renderer, from work/web/MalibuOne, beside the same views of the full one when FULL is a folder of theirs
. ~/Wanderlust-native/tools/build-1480c48.env; export GODOT; cd ~/Wanderlust-native/work/audit; P=~/Wanderlust-native/work/web/MalibuOne
rm -rf $1; mkdir -p $1; cp look.gd $P/_audit.gd
HOME=/tmp/way-boot VIEWS=$2 ~/Wanderlust-native/tools/gd 100 --rendering-method gl_compatibility --path $P --audio-driver Dummy --script res://_audit.gd -- --capture-trial $PWD/$1 > /tmp/lookc.log 2>&1
rm -f $P/_audit.gd $P/_audit.gd.uid
grep -E "ERROR|VIEWS OK" /tmp/lookc.log | sort | uniq -c | sort -rn | cut -c1-230 | head -12
