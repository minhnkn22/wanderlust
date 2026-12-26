#!/bin/bash
# commit + push the engine branch, then pin it in the game. The game's addon must equal its pinned commit.
set -e; cd ~/Wanderlust-native/work/way-wt; git add -A; git diff --cached --quiet || git commit -qm "$1

Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
gitleaks git --no-banner --log-opts=origin/main..HEAD 2>&1 | grep -c "no leaks"; git push -q origin feat/hedges
S=$(git rev-parse HEAD); cd ~/wanderlust; node godot/engine.mjs candidate ~/Wanderlust-native/work/way-wt $S feat/hedges 2>&1 | tail -1 | cut -c1-200
