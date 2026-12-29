H=~/Wanderlust-native/tools/heavy.sh; cd ~/Wanderlust-native/work/sm-streets
while pgrep -f "sh chain2.sh" >/dev/null; do sleep 3; done
$H sh web_drive.sh 'from=0&to=600' > drive3.log 2>&1
