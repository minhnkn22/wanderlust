#!/bin/sh
W=$HOME/Wanderlust-native/work/sm-streets; H=$HOME/Wanderlust-native/tools/heavy.sh; cd $W; rm -f /tmp/story.log /tmp/web_a.log
$H sh story.sh > /tmp/story.log 2>&1; cut -c1-220 /tmp/story.log
$H sh saves.sh; rm -rf $W/full
$H sh web_build.sh > /tmp/web_build.log 2>&1; ls -la page/index.pck
$H env LIMIT=300 sh web_drive.sh "way=sea&from=0&to=6000&speed=26" > /tmp/web_a.log 2>&1
grep -E "frames:|at the most|longest|type=gpu|footprint: [3-9]" /tmp/web_a.log | cut -c1-330; ls -la page/programs.json /tmp/programs0.json
