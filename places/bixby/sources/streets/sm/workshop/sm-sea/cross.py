# cross.py KEY s...: heights across, right (-) to left (+), ground and the highest of the rest within 1.5 m of the line
import sys; from view import *; from points import around
key=sys.argv[1]; st=Street(key); 
for s in map(float,sys.argv[2:]):
    c=st.at(s,0.); r=st.at(s+1,0.)-c; u=r/np.hypot(*r); l=st.at(s,1.)-c; p,k=around(c[0]-62,c[1]-62,c[0]+62,c[1]+62); d=p[:,:2]-c; a=d@u; o=d@l; m=(abs(a)<1.2)&(abs(o)<60); p,k,o=p[m],k[m],o[m]; row=[]
    for e in np.r_[np.arange(-56,-12,4),np.arange(-12,13,1),np.arange(16,60,6)]:
        w=2 if abs(e)>12 else .5; q=abs(o-e)<=w; g=p[q&(k==2),2]; h=p[q&(k==1),2]; row.append("%d:%s/%s"%(e,"%.1f"%np.median(g) if len(g) else "-","%.1f"%np.percentile(h,95) if len(h)>2 else "-"))
    print(int(s)," ".join(row))
