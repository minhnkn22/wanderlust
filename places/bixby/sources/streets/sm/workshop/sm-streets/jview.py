import sys; A=sys.argv; from common import *
sys.argv=["x"]; exec(open("postview.py").read().split("if __name__")[0]); from PIL import ImageDraw,ImageFont
T_=np.load("pw/thin.npy"); f=ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc",18)
S=1000; J=[(int(a),int(b)) for a,b in (s.split(",") for s in A[2:])]; O=Image.new("RGB",(S*2,S*len(J))); half=float(os.environ.get("HALF",32)); k=S/2/half
for i,(cx,cz) in enumerate(J):
    im,b=view(cx,cz,half,k); im=im.resize((S,S)); b=b.resize((S,S))
    for a in (im,b):
        d=ImageDraw.Draw(a)
        for n,r in enumerate(T_):
            if abs(r[0]-cx)<half and abs(r[1]-cz)<half and r[6]<26:
                u=[(r[0]-cx+half)*k,(r[1]-cz+half)*k,(r[3]-cx+half)*k,(r[4]-cz+half)*k]
                if a is im: d.line(u,fill=(255,0,255),width=2)
                d.text((u[2]+4,u[3]),"%d:%.0f"%(n,max(r[2],r[5])),fill=(255,60,255) if a is im else (0,255,255),font=f)
    O.paste(im,(0,S*i)); O.paste(b,(S,S*i))
O.save(A[1],quality=84)
