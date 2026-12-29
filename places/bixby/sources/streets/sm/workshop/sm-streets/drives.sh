cd ~/Wanderlust-native/work/sm-streets; H=~/Wanderlust-native/tools/heavy.sh
$H sh web_build.sh | grep "ERROR" | grep -v "older\|story.gd\|Older\|imported"
for p in 0:850 850:1700 1700:2500 2500:3270; do $H sh web_drive.sh "from=${p%:*}&to=${p#*:}" | grep -v "CONSOLE.*Godot\|OpenGL\|Emscr\|2[0-9] MB (16\|1[0-9] MB (16" | cut -c1-700; done
