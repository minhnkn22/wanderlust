#!/bin/sh
W=$HOME/Wanderlust-native/work/sm-streets; H=$HOME/Wanderlust-native/tools/heavy.sh; cd $W; rm -f /tmp/story.log
$H sh story.sh > /tmp/story.log 2>&1; cut -c1-220 /tmp/story.log
$H sh saves.sh; rm -rf $W/full
sh ../sm-sea/solid.sh way sea | grep -E "OK|FAIL|near"
