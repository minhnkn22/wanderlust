export PATH=~/Wanderlust-native/tools/py/bin:$PATH; . ~/Wanderlust-native/tools/build-1480c48.env; export GODOT; cd ~/Wanderlust-native/work/way-wt; export TMPDIR=/tmp/way-tests-a; mkdir -p $TMPDIR
for p in ${@:-picture things streets country light}; do sh tests/run.sh $p > /tmp/et_$p.log 2>&1; r=$?; grep -q "^SKIP" /tmp/et_$p.log && r="$r BUT SKIPPED"; echo "$p exit $r $(date +%T)"; done
