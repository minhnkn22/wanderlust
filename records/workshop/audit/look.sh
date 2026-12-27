# hill.sh OUT "s,s,s": the hill side from the opposite pavement and as one drives, eight at a time.
. ~/Wanderlust-native/tools/build-1480c48.env; cd ~/Wanderlust-native/work/audit; P=${GAME:-../hw-build/MalibuOne}
rm -rf $1; mkdir -p $1; cp look.gd $P/_audit.gd
HOME=/tmp/way-boot VIEWS=$2 ~/Wanderlust-native/tools/gd 100 --path $P --audio-driver Dummy --script res://_audit.gd -- --capture-trial $PWD/$1 $EXTRA 2>&1 | grep -i "error\|OK\|at:" | head -5
rm -f $P/_audit.gd*
~/Wanderlust-native/tools/py/bin/python - $1 <<'P'
import sys
from PIL import Image,ImageDraw
from pathlib import Path
f=sorted(Path(sys.argv[1]).glob('*.png')); s=Image.new('RGB',(1920,(len(f)+1)//2*542))
for i,p in enumerate(f):
    im=Image.open(p).convert('RGB'); ImageDraw.Draw(im).text((6,6),p.stem,fill='red'); s.paste(im,(962*(i%2),542*(i//2)))
s.save(sys.argv[1]+'.jpg',quality=86)
P
