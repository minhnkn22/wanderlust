#!/bin/sh
# the page, its shader list from two drives that record it, then the drive that counts
W=$HOME/Wanderlust-native/work/sm-streets; H=$HOME/Wanderlust-native/tools/heavy.sh; cd $W; rm -f /tmp/web_[a-z]*.log
[ "$1" = again ] || $H sh $W/web_build.sh > /tmp/web_build.log 2>&1
cp page/programs.json /tmp/programs0.json
$H env LIMIT=300 sh web_drive.sh "way=sea&from=0&to=6000&speed=40&record=1" > /tmp/web_rec.log 2>&1
ls -la page/programs.json
$H env LIMIT=300 sh web_drive.sh "way=sea&from=0&to=6000&speed=26" > /tmp/web_a.log 2>&1
cut -c1-1500 /tmp/web_a.log
