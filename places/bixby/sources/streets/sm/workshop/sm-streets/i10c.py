from common import *
from PIL import Image,ImageDraw
P=np.load("pw/i10.npy"); m=np.array([-167,-605.75]); d=np.array([.95577901,-.29408585]); n=np.array([-d[1],d[0]])
s=(P[:,[0,2]]-m)@d; o=(P[:,[0,2]]-m)@n; y=P[:,1]; K=P[:,3]
# deck extent along s for each o by kind 17, and the ground beside it (kind 2) lower than 51
for u in range(-20,21,4):
    q=(abs(o-u)<.6)&(K==17); g=(abs(o-u)<.6)&(K==2)&(y>52)
    print(u,"deck s %.1f..%.1f"%tuple(np.percentile(s[q],(.3,99.7))), "road before to %.1f, after from %.1f"%(s[g&(s<0)].max(),s[g&(s>0)].min()))
# walls: points .4 to 4.5 above the deck near the edges
for side in(-1,1):
    for c in range(-60,61,10):
        q=(abs(s-c)<5)&(o*side>19.5)&(o*side<24)&(y>53.6); 
        if q.sum()>5: print(side,c,"wall o %.2f..%.2f top %.2f n%d"%(*np.percentile(o[q]*side,(10,90)),np.percentile(y[q],95),q.sum()), end=" | ")
    print()
q=(abs(o)<2)&(y>53.35)&(abs(s)<40); print("median o",np.percentile(o[q],(5,50,95)),"top",np.percentile(y[q],95))
# plan pictures: height, and a view from the side
k=8; X=(s+60)*k; Y=(o+45)*k; I=np.zeros((90*k,120*k,3),"u1"); w=(X>=0)&(X<120*k)&(Y>=0)&(Y<90*k); r=np.argsort(y[w]); h=np.clip((y[w][r]-44)/14,0,1)
import colorsys
C=(np.array([colorsys.hsv_to_rgb(.7-.7*t,1,1) for t in np.linspace(0,1,64)])*255).astype("u1")
I[Y[w][r].astype(int),X[w][r].astype(int)]=C[(h*63).astype(int)]; Image.fromarray(I).save("i10plan.png")
