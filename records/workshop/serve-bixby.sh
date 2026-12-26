#!/bin/sh
# Bixby Creek, played on this Mac and shown in a browser on the tailnet at port 8449.
export GODOT="/Applications/Godot.app/Contents/MacOS/Godot"
cd ~/Wanderlust-native/play-bixby
exec node stream/serve.mjs Bixby --port 8011 --host HOST.TAILNET.ts.net --name "Bixby Creek, Big Sur" --share 75 --idle 90 --home ~/Wanderlust-native/play-bixby/home \
  --touch "F:In / out,Space:Brake / jump,Shift:Run,V:View,G:Drive for me,R:Back on road,T:Next light,H:All keys"
