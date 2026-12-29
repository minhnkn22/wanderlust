import sys,os,json,numpy as np
W=os.path.expanduser('~/Wanderlust-native/work/'); f=sys.argv[1]; out=sys.argv[2]
sys.argv=['bluff.py',W+'dewey-engine',W+'sm-sea']; sys.path.insert(0,os.getcwd())
import bluff
from scipy import ndimage as nd
from PIL import Image,ImageDraw
B,known=bluff.raster(); known=nd.distance_transform_edt(~known)<2.5
d=np.load(f); h=d["height"].astype(float); at=d["at"]; s=float(d["step"]); c=bluff.CORNER
z,x=np.mgrid[0:B.shape[0],0:B.shape[1]]
g=nd.map_coordinates(h,[(z+c[1]+.5-at[1])/s,(x+c[0]+.5-at[0])/s],order=1)
e=np.where(known,g-B,0)
im=np.full(B.shape+(3,),255,"u1"); a=np.clip(abs(e)/8,0,1)
im[...,0]=np.where(e>0,255,255*(1-a)); im[...,1]=255*(1-a); im[...,2]=np.where(e>0,255*(1-a),255); im[~known]=225
im=Image.fromarray(im).crop((130,0,900,760)).resize((1540,1520)); w=ImageDraw.Draw(im)
for r in json.load(open("bluff.json"))["outline"]: w.line([((p[0]-c[0]-130)*2,(p[1]-c[1])*2) for p in r],fill=(0,0,0))
im.save(out)
