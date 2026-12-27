# site.sh [data]: the page out of the last native build with the newest scripts over it, in site/page
. ~/Wanderlust-native/tools/build-1480c48.env; export GODOT PATH=~/Wanderlust-native/tools/py/bin:$PATH PYTHONDONTWRITEBYTECODE=1 ATUM=~/Wanderlust-native/work/way-wt
B=~/Wanderlust-native/work/web; cd ~/wanderlust
[ -n "$OVER" ] && O="--overlay godot/malibu $ATUM/addons/anka_world"; T="--template $B/tpl/web_nothreads_release.zip"
[ "$1" = data ] && python3 godot/browser.py ~/Wanderlust-native/work/hw-build $B/site --only data
python3 godot/browser.py ~/Wanderlust-native/work/hw-build $B/site --only page $O $T --beside godot/tests/browser/views.gd
