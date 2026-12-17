from pathlib import Path
import sys,json,numpy as np
from scipy.spatial.transform import Rotation
from scipy.ndimage import gaussian_filter1d
# Carnegie Mellon subject 02 (ASF axes in XYZ order). Start each cycle
# at right heel strike. Extract shoulder swing, elbow flexion and torso motion.
def sample(path,start,count):
 rows=path.read_text().splitlines()
 def joint(name):
  return np.array([l.split()[1:] for l in rows if l.startswith(name+' ')],float)[start:start+count]
 # Compute ankle position through hip/femur/tibia in the original ASF
 # basis. Detect forward excursion before retiming the entire performance.
 root=joint('root')
 ankles=[]
 for side,d in [('l',1),('r',-1)]:
  r=Rotation.from_euler('xyz',root[:,3:],degrees=True)
  p=r.apply(np.array([.655637*d,-.713449,.247245])*2.52691)
  axis=Rotation.from_euler('z',20*d,degrees=True)
  for bone,length,axes in [('femur',7.59371,'xyz'),('tibia',7.28717,'x')]:
   r=r*axis*Rotation.from_euler(axes,joint(side+bone),degrees=True)*axis.inv()
   p+=r.apply(np.array([.34202*d,-.939693,0])*length)
  foot=joint(side+'foot')
  base=Rotation.from_euler('xyz',[-90,0,20*d],degrees=True)
  orientation=r*base*Rotation.from_euler('xz',foot,degrees=True)*base.inv()
  tip=orientation.apply([.0886837*d,-.243657,.965798])
  pitch=np.arctan2(-tip[:,1],tip[:,2])
  height=(root[:,1]+p[:,1])*.0254/.45
  ankles.extend([height-np.percentile(height,10),pitch-np.percentile(pitch,30),p[:,0]*.0254/.45,p[:,2]*.0254/.45])
 # Right foot contact occurs a few frames after maximum extension.
 strike=int(np.argmax(ankles[-1])) + (4 if count>100 else 5)
 # Use both parts of the arm. An elbow angle alone loses the pronation
 # and cross-body swing of the original performance.
 reach=[]
 tracks=[]
 for side,d in [('l',1),('r',-1)]:
  axis=Rotation.from_euler('xyz',[180,-30*d,-90*d],degrees=True)
  vector=(axis*Rotation.from_euler('xyz',joint(side+'humerus'),degrees=True)*axis.inv()).apply([d,0,0])
  lower=axis*Rotation.from_euler('xyz',joint(side+'humerus'),degrees=True)*Rotation.from_euler('x',joint(side+'radius'),degrees=True)*axis.inv()
  reach.extend(lower.apply([d,0,0]).T)
  tracks.extend([np.arctan2(-vector[:,2],-vector[:,1]),d*vector[:,0],np.deg2rad(joint(side+'radius')[:,0])])
 root=joint('root')
 spine=joint('lowerback')+joint('upperback')+joint('thorax')
 for t in [root[:,4],root[:,5],spine[:,1],spine[:,0],joint('head')[:,1]]:
  tracks.append(np.deg2rad(t-t.mean()))
 # Root height, lateral weight transfer (remove straight-line drift)
 # and asymmetric left/right tracks. One common trigger for all bones.
 def center(x):return x-x.mean()
 def detrend(x):return center(x-np.linspace(x[0],x[-1],count))
 tracks.extend([detrend(root[:,1])*.0254/.45,detrend(root[:,0])*.0254/.45,*ankles,*reach])
 for x in [root[:,3],spine[:,2],joint('lowerneck')[:,0]+joint('upperneck')[:,0]]:
  tracks.append(np.deg2rad(center(x)))
 data=gaussian_filter1d(np.array(tracks),1.9,axis=1,mode='wrap')
 return np.roll(data,-strike,axis=1)[:,np.round(np.arange(48)*count/48).astype(int)].T.round(4).tolist()
folder=Path(sys.argv[1])
Path('src/data/stride.json').write_text(json.dumps([sample(folder/'02_01.amc',40,133),sample(folder/'02_03.amc',21,90)],separators=(',',':')))
