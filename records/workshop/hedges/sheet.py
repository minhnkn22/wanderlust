# python3 sheet.py SIDE(-1 sea,1 hill) FROM LEN OUT : height, light and the 2025 photograph, pulled straight, metres from the line down
import numpy as np, sys
from scipy import ndimage
from PIL import Image, ImageDraw
from matplotlib import cm
from look import su
import os
side,frm,ln,out=int(sys.argv[1]),float(sys.argv[2])-15100,float(sys.argv[3]),sys.argv[4]
if not os.path.exists('flat2.npz'):
    d=np.load('both.npz'); p=np.c_[d['x'],d['z']]; a,u=su(p); k=d['kind']; ok=np.isin(k,(1,2)); a,u,y,k,n,l=a[ok],u[ok],d['y'][ok],k[ok],d['nth'][ok],d['light'][ok]
    i,j=(a/2).astype(int).clip(0),((u+36)/2).astype(int).clip(0); g=k==2; c=np.zeros((37,i.max()+1)); v=c.copy(); np.add.at(c,(j[g],i[g]),1); np.add.at(v,(j[g],i[g]),y[g]); m=v/np.maximum(c,1)
    m=m[tuple(ndimage.distance_transform_edt(c==0,return_distances=False,return_indices=True))]
    h=y-ndimage.map_coordinates(m,[(u+36)/2-.5,a/2-.5],order=1,mode='nearest')
    np.savez('flat2.npz',a=a.astype('f4'),u=u.astype('f4'),h=h.astype('f4'),kind=k,nth=n,light=l)
d=np.load('flat2.npz'); a,u,h,l,n=(d[k] for k in('a','u','h','light','nth')); u=u*side
q=(a>=frm)&(a<frm+ln)&(u>5)&(u<33)&(h<7); a,u,h,l,n=a[q]-frm,u[q],h[q],l[q],n[q]
P=0.15; W,H=int(ln/P),int(28/P); i,j=(a/P).astype(int).clip(0,W-1),((u-5)/P).astype(int).clip(0,H-1)
o=np.argsort(h); top=np.zeros((H,W)); lt=np.zeros((H,W)); top[j[o],i[o]]=h[o]; f=(h>.35)
lt[j[o],i[o]]=l[o]
im1=(cm.turbo(np.clip(top/5,0,1))[...,:3]*255).astype('u1'); im1[top<.25]=0
im2=np.repeat((np.clip(lt/np.percentile(l,97),0,1)*255).astype('u1')[...,None],3,2)
s=np.load('../kerbs/moved.npy',mmap_mode='r')
r=lambda v:int(round((18-v)/.075))
half=np.asarray(s[r(18):r(5)] if side<0 else s[r(-5):r(-18)])[:,int(frm/.075):int((frm+ln)/.075)]
half=half[::-1] if side<0 else half
f3=(half/255.)**2.2; g=f3.mean(2); k=ndimage.gaussian_filter(g,(14,20),mode='nearest'); half=(np.clip(f3*(.30/(k+.02))[...,None]**.6,0,1)**(1/2.2)*255).astype('u1')
im3=np.asarray(Image.fromarray(half).resize((W,int(half.shape[0]*.075/P))))
f=int(sys.argv[5]) if len(sys.argv)>5 else 1
def grid(im):
    im=Image.fromarray(im); im=im.resize((im.width*f,im.height*f),0 if im.height>150 else 1); r=ImageDraw.Draw(im)
    for m in range(int(ln/10)+1): r.line([(m*10/P*f,0),(m*10/P*f,5)],fill='white'); r.text((m*10/P*f+2,2),str(int(frm+15100+m*10)),fill='white')
    for m in (10,15,20): r.line([(0,(m-5)/P*f),(6,(m-5)/P*f)],fill='white')
    return im
ims=[grid(im3),grid(im1[:int(15/P)]),grid(im2[:int(15/P)])]
sh=Image.new('RGB',(W*f,sum(k.height+4 for k in ims))); y=0
for k in ims: sh.paste(k,(0,y)); y+=k.height+4
sh.save(out)
