#!/bin/sh
# roundheld.sh WORKTREE: round.sh with the machine held from its first step to its last, so that nothing else runs between its builds and checks.
HEAVY_LIMIT=5400 exec ~/Wanderlust-native/tools/heavy.sh sh ~/Wanderlust-native/work/story/round.sh "$1"
