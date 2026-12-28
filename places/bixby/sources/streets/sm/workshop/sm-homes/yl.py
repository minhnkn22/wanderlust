import io,json,sys; import numpy as np; from PIL import Image,ImageDraw
F="/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/game/data/story/sm_homes/"
j=json.load(open(F+"yards.json")); b=open(F+"yards.bin","rb").read(); o=Image.new("RGB",(5*512,5*512))
for k,(a,n) in j["sections"].items():
    _,x,z=k.split("_"); im=np.asarray(Image.open(io.BytesIO(b[a:a+n])).convert("RGB")).astype(int); c=np.full(im.shape,(120,100,80)); 
    for q,t in ((1,(90,60,30)),(0,(80,150,60)),(2,(200,200,195))): c[im[...,q]>127]=t
    o.paste(Image.fromarray(c.astype("u1")).resize((512,512),0),((int(x)-1)*512,(int(z)-14)*512))
o.save("yl.jpg",quality=88)
