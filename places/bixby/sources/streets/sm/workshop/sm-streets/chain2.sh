H=~/Wanderlust-native/tools/heavy.sh; cd ~/Wanderlust-native/work/sm-streets
while pgrep -f "sh chain.sh" >/dev/null; do sleep 3; done
$H sh story.sh > story.log 2>&1
$H sh web_build.sh > build.log 2>&1
$H sh web_drive.sh 'from=0&to=1150' > drive2.log 2>&1
$H sh look.sh 0095,0500,0750,free3,3000,3500 > look.log 2>&1
