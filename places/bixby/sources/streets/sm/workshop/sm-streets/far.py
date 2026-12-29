from PIL import Image
W="/Users/nmmacmini/Wanderlust-native/work/sm-streets/"
a=Image.open(W+'plants/far.bin').convert('RGBA');o=Image.new('RGB',a.size,(190,200,215));o.paste(a,(0,0),a);print(a.size);o.thumbnail((1800,1800));o.save(W+'try.jpg')
