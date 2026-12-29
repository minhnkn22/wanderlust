from common import *
import numpy as np
P=np.load("pw/up.npy").astype("f8")
G={"ocean_park_23rd":[(-74.4,580.1,-78.9,583.2),(-87.8,595.1,-84.4,600.3),(-57.3,599.5,-61.2,594.2),(-68.6,611.4,-66.1,609.4)],
"ocean_park_25th":[(29.7,538.1,25.5,531.8),(-.4,533.1,3.5,539),(16.9,547.1,18.7,545.5)],
"ocean_park_mid":[(221.5,381.2,228,390.4),(250.4,390.9,244.5,383)],
"ocean_park_28th":[(473.9,198.3,469.8,201.2),(460,212.2,466.8,222.8),(496.6,217.1,490,208.9),(475.7,235.6,480.8,232.1)],
"pico_28th":[(42.6,-401,39.2,-398.6),(28.5,-386.5,33.1,-379.9),(68.9,-387.5,64.4,-395),(51.7,-372,56.1,-373.9)],
"rail":[(-370.3,-947.3,-378,-945.6),(-386.9,-916.2,-379.2,-918.5)],
"olympic_stewart":[(-422.1,-993.5,-417,-983.9),(-396.4,-1014.1,-403.6,-1008.6),(-374.1,-983.3,-382.4,-995.4),(-399.2,-962.8,-386,-967.9)]}
out=[]
for g,rows in G.items():
    for n,(a,b,c,d) in enumerate(rows):
        p=np.array([a,b]);u=np.array([c-a,d-b]);L=np.hypot(*u);u/=L; w=np.array([-u[1],u[0]])
        for it in range(3):
            v=P[(np.hypot(*(P[:,:2]-p).T)<L+6)]; s=(v[:,:2]-p)@u; o=(v[:,:2]-p)@w
            k=(abs(o)<(.9,.6,.4)[it])&(s>-1.2)&(s<L+3.5)&(v[:,2]>4.7)&(v[:,2]<8.3)
            if k.sum()<4: break
            m=v[k][:,:2].mean(0); vt=np.linalg.svd(v[k][:,:2]-m,full_matrices=False)[2][0]; vt=vt*np.sign(vt@u); 
            if abs(vt@u)>.95: u=vt; w=np.array([-u[1],u[0]]); p=m+u*((p-m)@u)
        s=(v[:,:2]-p)@u; o=(v[:,:2]-p)@w; k=(abs(o)<.45)&(s>-1.5)&(s<L+4)&(v[:,2]>4.7)&(v[:,2]<8.3)
        # contiguous tip
        q=np.sort(s[k]); tip=q[0] if len(q) else 0
        for z in q:
            if z-tip<1.8: tip=max(tip,z)
        col=v[(np.hypot(*(v[:,:2]-p).T)<.7)]; hc=np.sort(col[:,2])
        lk=(abs(o)<.7)&(s>-1)&(s<6)&(v[:,2]>8.6)&(v[:,2]<12.5); ls=s[lk]
        ends=v[k][:,2]; far=ends[s[k]>tip-1.5]; root=ends[s[k]<1.5]
        print(g,n,"foot",p.round(1),"dir",u.round(2),"tip %.1f n%d"%(tip,k.sum()),"h tip %.1f root %.1f"%(np.median(far) if len(far) else 0,np.median(root) if len(root) else 0),"lamp n%d reach %.1f h %.1f"%(lk.sum(),ls.max() if lk.any() else 0,np.median(v[lk][:,2]) if lk.any() else 0),"start %.1f"%(q[0] if len(q) else 0),"col",len(hc))
        hd=np.sort(s[k&(v[:,2]<np.interp(s,[0,max(tip,1)],[5,6.3]))])
