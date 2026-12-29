# sheets.py OUT: the pictures of the newest round (all small, those of the town large).
import glob,os,sys
from PIL import Image
f=sorted(glob.glob('*.png'),key=os.path.getmtime)
new=[a for a in f if os.path.getmtime(a)>os.path.getmtime(f[-1])-1800]
print(len(f),len(new),[a for a in f if a not in new])
s=Image.new('RGB',(1800,((len(new)+5)//6)*169))
for k,a in enumerate(new): s.paste(Image.open(a).convert('RGB').resize((300,169)),(k%6*300,k//6*169))
s.save(sys.argv[1]+'/all.jpg',quality=85)
t=['dewey-forecourt','dewey-drive-0','dewey-drive-1','dewey-drive-3']+[a[:-4] for a in new if a.startswith('town-')]
s=Image.new('RGB',(1800,((len(t)+1)//2)*506))
for k,a in enumerate(t): s.paste(Image.open(a+'.png').convert('RGB').resize((900,506)),(k%2*900,k//2*506))
s.save(sys.argv[1]+'/t.jpg',quality=85);print(t)
