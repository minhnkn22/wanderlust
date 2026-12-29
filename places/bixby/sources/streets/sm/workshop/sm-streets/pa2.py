exec(open("polesat.py").read().split('side((-385')[0])
w=np.load("pw/wirepts.npy"); n=w[(w[:,2]>9)&(w[:,1]<-1040)&(w[:,0]>-385)&(abs(w[:,0]*0+w[:,1]+w[:,0]+1420)<60)]
m=np.median(n[:,:2],0); vt=np.linalg.svd(n[:,:2]-n[:,:2].mean(0),full_matrices=False)[2][0]; vt*=np.sign(vt[0]); m=n[:,:2].mean(0); s=(n[:,:2]-m)@vt
print("line",m,vt,s.min(),s.max(),np.percentile(n[:,2],[5,50,95])); A=m+vt*(-150); B=m+vt*160
side(A,m+vt*5,"n1.png",4,30,11); side(m+vt*0,B,"n2.png",4,30,11); print(A,B)
c=w[(abs(w[:,1]-1005)<25)&(abs(w[:,0]-200)<30)]; print(c[:,:3].round(1)[:12])
im=[Image.open(f) for f in("n1.png","n2.png")]; o=Image.new("RGB",(max(i.size[0] for i in im),sum(i.size[1]+6 for i in im)),(70,0,0)); y=0
for i in im: o.paste(i,(0,y)); y+=i.size[1]+6
o.save("sides.png"); print(o.size)
