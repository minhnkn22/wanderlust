#!/bin/sh
# see.sh SHEET NAMES...: waits for a running look, or makes one, and lays the pictures side by side (12 at most)
S=$1; shift; cd $HOME/Wanderlust-native/work/sm-streets; N=$(echo $* | tr ' ' ,)
$HOME/Wanderlust-native/tools/heavy.sh sh look.sh $N; cd shots; F=; for n in $*; do F="$F ${n}_fp.jpg"; done
$HOME/Wanderlust-native/tools/py/bin/python3 ../../sm-sea/sheet.py ../../sm-sea/$S $F
