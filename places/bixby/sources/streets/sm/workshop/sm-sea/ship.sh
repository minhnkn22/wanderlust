#!/bin/sh
# street things and bluff again, then the page, then Chrome: ship.sh
X=$HOME/Wanderlust-native/work/sm-sea; W=$HOME/Wanderlust-native/work/sm-streets; H=$HOME/Wanderlust-native/tools/heavy.sh; rm -f /tmp/web*.log
$H sh $X/rebuild.sh nobuild > /tmp/rebuild.log 2>&1; $H sh $W/web_build.sh > /tmp/web_build.log 2>&1; tail -20 /tmp/web_build.log
cd $W; H="$H env LIMIT=170"
$H sh web_drive.sh "way=sea&views=1000,1250,2500,4600,5000,5170,5250,5350,5450,5650,5800" > /tmp/web_views.log 2>&1
$H sh web_drive.sh "way=sea&from=0&to=3000&speed=26" > /tmp/web_a.log 2>&1
$H sh web_drive.sh "way=sea&from=3000&to=6000&speed=26" > /tmp/web_b.log 2>&1
