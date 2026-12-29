#!/bin/sh
# join.sh PROJECT, such as story/game that the web page was made of : pictures of the join, story/join/sheet.jpg
. ~/Wanderlust-native/tools/build-1480c48.env; S=$HOME/Wanderlust-native/work/story
 $HOME/Wanderlust-native/tools/heavy.sh sh -c "timeout 120 $GODOT --path $1 --rendering-method gl_compatibility --resolution 1280x720 -s $S/join.gd -- $S/join 2>&1 | grep -v '^$\|OpenGL' | cut -c1-200 | tail -12"
cd $S/join && $HOME/Wanderlust-native/tools/py/bin/python3 -c "
from PIL import Image;import glob
f=sorted(glob.glob('[abc]*.jpg'));print(f)
w=Image.new('RGB',(640*3,360*((len(f)+2)//3)))
for i,p in enumerate(f): w.paste(Image.open(p).resize((640,360)),(640*(i%3),360*(i//3)))
w.save('sheet.jpg',quality=88)"
