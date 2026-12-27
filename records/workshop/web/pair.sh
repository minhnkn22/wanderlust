# pair.sh NAME HOUR VIEWS: the same views in Chrome on a dense screen (left) and in the full renderer (right), with the mean of each eighth of the picture. For a page built by site.sh
W=~/Wanderlust-native/work; O=$W/web/pairs/$1; mkdir -p $O; rm -f /tmp/try/[0-9]*.png
SIZE=1470,830,2 HOUR=$2 VIEWS="$3" LIMIT=100 sh $W/web/try.sh 5 | cut -c1-200 | grep "PASS\|FAIL\|ERROR\|CRASH\|renderer"
for f in /tmp/try/[0-9]*.png; do cp $f $O/b-$(basename $f); done
[ -n "$ONLY" ] || HOUR=$2 R=forward_plus sh $W/audit/lowsun.sh ../web/pairs/$1 "$3"
~/Wanderlust-native/tools/py/bin/python3 - $O <<'P'
import sys,glob,os
from PIL import Image
import numpy as np
o=sys.argv[1]; b=sorted(glob.glob(o+'/b-*.png')); s=Image.new('RGB',(1600,450*len(b)))
for i,p in enumerate(b):
    f=o+'/'+os.path.basename(p)[2:]; x=Image.open(p).convert('RGB'); w,h=x.size; t=w*9//16; x=x.crop((0,(h-t)//2,w,(h-t)//2+t)).resize((800,450),1)
    s.paste(x,(0,450*i)); y=Image.open(f).convert('RGB').resize((800,450),1); s.paste(y,(800,450*i))
    q=lambda im:np.asarray(im.resize((4,2),4)).astype(int).tolist(); print(os.path.basename(f)); [print('  web ',r) for r in q(x)]; [print('  full',r) for r in q(y)]
s.save(o+'/pair.png')
P
