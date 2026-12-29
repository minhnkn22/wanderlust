. ~/Wanderlust-native/tools/build-1480c48.env; cd ~/Wanderlust-native/work/sm-homes; mkdir -p $1; rm -f $1/free*; O=$1; shift
timeout 110 $GODOT --path ~/Wanderlust-native/work/sm-sea/links --script $PWD/cafe.gd -- $PWD/$O $(~/Wanderlust-native/tools/py/bin/python3 eyes.py "$@") 2>&1 | grep -E "ERROR|free" | cut -c1-160 | head -20; ~/Wanderlust-native/tools/py/bin/python3 nine.py $O
