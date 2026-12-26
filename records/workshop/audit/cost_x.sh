. ~/Wanderlust-native/tools/build-1480c48.env
P=${GAME:-~/Wanderlust-native/work/hw-build/MalibuOne}; cp ~/Wanderlust-native/work/audit/cost_hill.gd $P/_cost_hill.gd
HOME=/tmp/way-boot ~/Wanderlust-native/tools/gd 110 --path $P --audio-driver Dummy --script res://_cost_hill.gd -- --capture-trial /tmp/hw-cost $EXTRA 2>&1 | grep -vE "^$|Vulkan|Metal|Godot Engine" | grep -E "ms, cpu|timeout|MB|OK|SCRIPT"
rm -f $P/_cost_hill.gd*
