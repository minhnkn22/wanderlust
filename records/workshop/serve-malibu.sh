#!/bin/sh
# The native Malibu, played on this Mac and shown in a browser on the tailnet at port 8448.
export GODOT="/Applications/Godot.app/Contents/MacOS/Godot"
cd ~/Wanderlust-native/play
exec node stream/serve.mjs MalibuOne --port 8010 --host HOST.TAILNET.ts.net --name "Malibu, the native build" --share 75 --idle 90 --home ~/Wanderlust-native/play/home \
  --touch "E:Use,F:In / out,Space:Brake / jump,Shift:Run,C:View,G:Drive for me,T:Next place,L:Next light,Tab:Hide text"
