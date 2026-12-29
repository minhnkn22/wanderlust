#!/bin/sh
# cafe.sh PROJECT (story/game): pictures of the café in the story, story/cafe/sheet.jpg
. ~/Wanderlust-native/tools/build-1480c48.env; S=$HOME/Wanderlust-native/work/story; mkdir -p $S/cafe
$HOME/Wanderlust-native/tools/heavy.sh sh -c "timeout 120 $GODOT --path $1 --rendering-method gl_compatibility --resolution 1280x720 -s $S/cafe.gd -- $S/cafe 2>&1 | grep -v '^$\|OpenGL' | cut -c1-200 | tail -12"
cd $S/cafe && $HOME/Wanderlust-native/tools/py/bin/python3 -c "
from PIL import Image
f=['berkeley','bay','mouth','seat','counter','ref12','ref43','ref22','ref29','leaving','shelves']
w=Image.new('RGB',(640*3,360*4))
for i,p in enumerate(f): w.paste(Image.open(p+'.jpg').resize((640,360)),(640*(i%3),360*(i//3)))
w.save('sheet.jpg',quality=88)"
