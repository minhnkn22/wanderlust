import sys
from PIL import Image
out,cols,*f=sys.argv[1:]; cols=int(cols); W=1920//cols; H=W*9//16
w=Image.new("RGB",(W*cols,H*(-(-len(f)//cols))))
for i,p in enumerate(f): w.paste(Image.open(p).resize((W,H),Image.LANCZOS),(W*(i%cols),H*(i//cols)))
w.save(out,quality=88)
