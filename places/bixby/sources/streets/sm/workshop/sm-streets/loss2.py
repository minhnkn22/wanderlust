from cover import *
gr=np.asarray(Image.open("pw/seen.png"))[...,3]/255.
m=shapely.contains_xy(WAY.buffer(40),gx.ravel(),gz.ravel()).reshape(h.shape)&~sq
c=m&(h>3); print("green share of crown", [(q,round((gr[c]>q).mean(),3)) for q in (.05,.12,.2,.3,.5)])
r=shapely.distance(shapely.points(np.c_[gx[c],gz[c]]),WAY)
for a,b_ in ((0,3),(3,6),(6,10),(10,20),(20,40)):
    k=(r>=a)&(r<b_); print(a,b_,"m: green>.3 %.2f"%(gr[c][k]>.3).mean(),"height med %.1f"%np.median(h[c][k]))
# colour of not green tall
im=Image.fromarray((np.dstack([c&(gr<.3),c&(gr>=.3)&drawn,c&(gr>=.3)&~drawn])*255).astype("u1"))
im.crop((1000-300,2500-300,1330,2850)).resize((1260,1300),0).save("lossmap.png")
ph=np.asarray(Image.open("pw/seen.png").convert("RGB")); Image.fromarray(ph).crop((700,2200,1330,2850)).resize((1260,1300)).save("lossph.png")
