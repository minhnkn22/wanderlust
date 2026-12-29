#!/bin/sh
# sheet.sh: the café in Chrome, story/web/cafe.jpg; the way there, story/web/way.jpg
cd ~/Wanderlust-native/work/story/web && ~/Wanderlust-native/tools/py/bin/python3 -c "
from PIL import Image
def lay(names,to):
    w=Image.new('RGB',(640*3,360*((len(names)+2)//3)))
    for i,p in enumerate(names): w.paste(Image.open(p+'.png').convert('RGB').resize((640,360)),(640*(i%3),360*(i//3)))
    w.save(to,quality=88)
lay(['cafe-'+n for n in ['berkeley','bay','mouth','seat','counter','ref12','ref43','ref22','ref29','shelves']],'cafe.jpg')
lay(['dewey-room','dewey-forecourt','dewey-wheel','dewey-drive-0','dewey-drive-1','dewey-drive-2','dewey-drive-3','berkeley-car','berkeley-counter'],'way.jpg')"
[ -f ~/Wanderlust-native/work/story/web/bush-arrive.png ] && cd ~/Wanderlust-native/work/story/web && ~/Wanderlust-native/tools/py/bin/python3 -c "
from PIL import Image
names=['bush-'+n for n in ['arrive','street','bay','uphill','downhill','door','lobby','desk','fire','stairs','room']]
w=Image.new('RGB',(640*3,360*4))
for i,p in enumerate(names): w.paste(Image.open(p+'.png').convert('RGB').resize((640,360)),(640*(i%3),360*(i//3)))
w.save('bush.jpg',quality=88)"
[ -f ~/Wanderlust-native/work/story/web/gate-arrive.png ] && cd ~/Wanderlust-native/work/story/web && ~/Wanderlust-native/tools/py/bin/python3 -c "
from PIL import Image
names=['gate-'+n for n in ['arrive','wall','fort','under','drive']]
w=Image.new('RGB',(960*2,540*3))
for i,p in enumerate(names): w.paste(Image.open(p+'.png').convert('RGB').resize((960,540)),(960*(i%2),540*(i//2)))
w.save('gate.jpg',quality=88)"
