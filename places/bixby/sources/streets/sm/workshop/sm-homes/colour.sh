#!/bin/sh
export PATH=$HOME/Wanderlust-native/tools/py/bin:$PATH; cd $HOME/Wanderlust-native/work/dewey-engine; G=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/game/data/story
time python3 -m tools.streets.coloured $G/sm $HOME/Wanderlust-native/work/sm-sea/photo/naip2022 --pixels 128 --known road=0.113,0.122,0.125 concrete_road=0.34,0.335,0.32 pavement=0.325,0.295,0.25 kerb=0.31,0.29,0.255 path=0.3 2>&1 | tail -2; ls -la $G/sm/colours.bin
