# paint.py OUT KEY FROM TO HALF PX LONG [MID]: the photograph alone, with kerbs
import sys
from view import *
out,key=sys.argv[1:3]; f,t,half,px,long=map(float,sys.argv[3:8]); K=json.load(open("kerbs.json"))[key]
def marks(d,at,a,b):
    for l in K.values(): d.line([at(*p) for p in l],fill=(0,255,0),width=1)
# holes of one photograph are filled from the other
g0=get
def get2(x,z,k=("noaa",)):
    a=g0(x,z,("noaa",)); b=a.max(-1)<9
    if b.any(): a[b]=g0(x,z,("naip2022",))[b]
    return a
import view; view.get=get2
sheet(out,view.rows(Street(key),f,t,half,int(px),long,relief=False,marks=marks))
