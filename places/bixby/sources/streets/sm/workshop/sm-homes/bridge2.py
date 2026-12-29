import numpy as np
q=np.load("s7/homes_points.npz"); zero=np.array([-167.,-605.75]); w=np.array([.95578,-.29409]); w/=np.hypot(*w); s_=np.array([-w[1],w[0]])
d=np.stack([q["x"],q["z"]],1)-zero; s,o,y=d@w,d@s_,q["y"]
print("way over",np.percentile(q["x"],[0,100]),np.percentile(q["z"],[0,100]))
for side in (-1,1):
    print("side",side)
    for b in np.arange(18,25,.25):
        n=(abs(o*side-b-.125)<.125)&(abs(s)<12)
        if n.sum()>3: print(" %.2f"%b,n.sum(),np.percentile(y[n],[5,50,95,100]).round(2),sorted(set(q["kind"][n].tolist())))
n=(abs(o)<1.5)&(abs(s)<30); 
for b in np.arange(-1.5,1.5,.25):
    m=n&(abs(o-b-.125)<.125); print("mid %.2f"%b,m.sum(),np.percentile(y[m],[5,50,95]).round(2))
# the walls' tops along the way
for side,lo,hi in((-1,20,24),(1,20.5,24)):
    m=(o*side>lo)&(o*side<hi)&(abs(s)<80); print("top",side,[(int(t),round(float(np.percentile(y[m&(abs(s-t)<1)],99)),2)) for t in range(-76,80,4) if (m&(abs(s-t)<1)).sum()>2])
