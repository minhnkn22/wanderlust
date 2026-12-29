# how far the ground of the grid lies from the laser's own ground in the driven strip
from view import *
from scipy.ndimage import map_coordinates
h=np.load(W+"src/heights.npz"); 
for k,w in (("olympic",11),("lincoln",8),("smb",5),("ocean",8),("incline",4),("pch",10)):
    st=Street(k); s=np.arange(62,st.step.shape[0]*.25-62,2.); 
    for o in (-w,0,w) if k!="olympic" else (-11,-5,11):
        q=st.at(s,o); y=map_coordinates(h["height"].astype(float),[(q[:,1]-h["at"][1])/8,(q[:,0]-h["at"][0])/8],order=1); l=st.h[(s/.25).astype(int),int((st.half-o)/.1)]; d=(y-l)[np.isfinite(l)]
        print(k,o,"middle %.2f, 5/95 %.2f %.2f, worst %.2f at %.0f"%(np.median(d),*np.percentile(d,(5,95)),abs(d).max(),s[np.isfinite(l)][abs(d).argmax()]))
