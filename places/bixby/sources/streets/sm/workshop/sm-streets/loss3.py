from cover import *
gr=np.asarray(Image.open("pw/seen.png"))[...,3]/255.; ph=np.asarray(Image.open("pw/seen.png").convert("RGB")).astype(float)
d=shapely.distance(shapely.points(np.c_[gx.ravel(),gz.ravel()]),WAY).reshape(h.shape)
c=(d<40)&(h>3)&~sq; lost=c&~drawn
# windows of 110 m with most loss within 6 m of the way
L=(lost&(d<6)).astype(float); from scipy import ndimage
S=ndimage.uniform_filter(L,100); out=[]
for _ in range(4):
    j,i=np.unravel_index(S.argmax(),S.shape); out.append((i,j)); S[max(j-110,0):j+110,max(i-110,0):i+110]=0
o=Image.new("RGB",(1840,920)); 
for n,(i,j) in enumerate(out):
    s=np.s_[max(j-55,0):j+55,max(i-55,0):i+55]; p=ph[s].copy(); q=p.copy(); q[lost[s]&(gr[s]>.1)]=(255,0,0); q[lost[s]&(gr[s]<=.1)]=(255,160,0); q[(drawn&c)[s]]=(0,220,0); q[(drawn&~c)[s]]=(0,90,255); q[(d<.6)[s]]=(255,255,255)
    for k,a in enumerate((p,q)): o.paste(Image.fromarray(a.astype("u1")).resize((460,460),0),(n%2*920+k*460,n//2*460))
    print(gx[0,i],gz[j,0],int(L[s].sum()),"heights",np.percentile(h[s][(lost&(d<6))[s]],[10,50,90]))
o.save("lossb.jpg",quality=88)
