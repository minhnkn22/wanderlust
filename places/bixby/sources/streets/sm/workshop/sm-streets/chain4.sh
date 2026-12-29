H=~/Wanderlust-native/tools/heavy.sh; cd ~/Wanderlust-native/work/sm-streets
while pgrep -f "sh chain[23].sh" >/dev/null; do sleep 3; done
$H sh story.sh > story.log 2>&1
$H sh web_build.sh > build.log 2>&1
$H sh web_drive.sh 'from=0&to=1150' > drive4.log 2>&1
$H sh web_drive.sh 'from=2300&to=3480' >> drive4.log 2>&1
$H sh web_drive.sh 'from=950&to=1150&plants=0' >> drive4.log 2>&1
