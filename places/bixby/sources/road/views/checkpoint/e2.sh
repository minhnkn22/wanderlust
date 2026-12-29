W=$HOME/Wanderlust-native/work/hw; H=$HOME/Wanderlust-native/tools/heavy.sh
E=$HOME/Wanderlust-native/work/fable-engine
. $HOME/Wanderlust-native/tools/build-1480c48.env; export GODOT
export PATH=$HOME/Wanderlust-native/tools/py/bin:$PATH
cd $E || exit 1
HEAVY_LIMIT=3000 $H sh tests/run.sh country > $W/country.log 2>&1; echo "country exit $?"; grep "ERROR\|FAILED" $W/country.log | cut -c1-300 | head -12
HEAVY_LIMIT=3000 $H sh tests/run.sh streets > $W/streets.log 2>&1; echo "streets exit $?"; grep "ERROR\|FAILED" $W/streets.log | cut -c1-300 | head -12
$H "$GODOT" --headless --path . --script res://tests/anka_browser.gd > $W/br.log 2>&1; grep "^ANKA BROWSER OK\|ERROR" $W/br.log | head -5
echo E2 DONE
