#!/bin/sh
W=$HOME/Wanderlust-native/work/sm-streets; H="$HOME/Wanderlust-native/tools/heavy.sh"; cd $W
$H sh look.sh sea0500,sea1000,sea1500,sea2000,sea2500,sea2930,sea3500,sea3900,sea4450,sea5000,sea5450,sea5950 above > /tmp/above.log 2>&1
$H env LIMIT=300 sh web_drive.sh "way=sea&views=500,1000,1500,2000,2500,2930,3500,3900,4450,5000,5170,5300,5450,5800,5950" > /tmp/web_views2.log 2>&1
$H sh story.sh > /tmp/story.log 2>&1; rm -rf $W/full; tail -8 /tmp/story.log
