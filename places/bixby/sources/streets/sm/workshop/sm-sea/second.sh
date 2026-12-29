#!/bin/sh
W=$HOME/Wanderlust-native/work/sm-streets; H="$HOME/Wanderlust-native/tools/heavy.sh env LIMIT=300"; cd $W
$H sh web_drive.sh "from=0&to=3250&speed=26" > /tmp/web_b.log 2>&1
$H sh web_drive.sh "way=sea&views=500,1000,1500,2000,2500,3000,3500,4000,4500,5000,5170,5300,5500,5800,6000" > /tmp/web_views.log 2>&1
grep -hE "frames:|at the most|longest|MB|TIMEOUT" /tmp/web_b.log /tmp/web_views.log | grep -v "11 MB\|15 MB" | cut -c1-500
