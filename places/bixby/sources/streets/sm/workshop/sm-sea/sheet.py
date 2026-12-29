import sys; from PIL import Image,ImageDraw
out,*f=sys.argv[1:]; I=[Image.open(x).resize((960,540)) for x in f]; S=Image.new("RGB",(1920,540*((len(I)+1)//2)))
for i,(im,n) in enumerate(zip(I,f)): ImageDraw.Draw(im).text((5,5),n.split("/")[-1],fill=(255,0,0)); S.paste(im,(i%2*960,i//2*540))
S.save(out,quality=88)
