# sh try.sh ID : the verge's tints of one stretch into verge/ID.json, and what they are as colours
B=$REPO/places/bixby
W=$HOME/Wanderlust-native/work/hw/verge; P=$HOME/Wanderlust-native/tools/py/bin/python3
git -C $B show HEAD:places/bixby/game/data/stretches/$1/roadside.json > $W/$1.json
$P -I -c "
import json
from PIL import Image
Image.MAX_IMAGE_PIXELS=None
w,h=Image.open('$HOME/wanderlust/places/bixby/build/$1/aerial.png').size
json.dump({'photo':'$HOME/wanderlust/places/bixby/build/$1/aerial.png','ground':'$HOME/wanderlust/places/bixby/game/data/stretches/$1/ground.webp','area':{'at':[-w//2,-h//2]},'step':1},open('$W/$1.plan.json','w'))"
cd $HOME/Wanderlust-native/work/fable-engine && $P -m tools.streets.verge_tone $W/$1.json $W/$1.plan.json | cut -d: -f2-
$P -c "
import json,numpy as np
t=np.array(json.load(open('$W/$1.json'))['tints']['at']).reshape(-1,5)
s=lambda v: (np.where(v<=0.0031308,v*12.92,1.055*v**(1/2.4)-0.055)*255).round()
lin=lambda v: np.where(v<=0.04045,v/12.92,((v+0.055)/1.055)**2.4)
c=s(t[:,2:]*lin(np.array([150,130,100])/255))
print('$1 colours: quartiles', np.percentile(c,[10,50,90],axis=0).round().tolist())"
