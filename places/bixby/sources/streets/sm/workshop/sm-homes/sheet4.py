import sys; from PIL import Image
n=sys.argv[2:]; ims=[Image.open(x).convert("RGB").resize((1000,562),Image.LANCZOS) for x in n]; o=Image.new("RGB",(2000,562*((len(ims)+1)//2)))
for i,m in enumerate(ims): o.paste(m,((i%2)*1000,(i//2)*562))
o.save(sys.argv[1],quality=88)
