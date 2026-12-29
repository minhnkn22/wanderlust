"""The two photographs may share a season or may have visibly different exposure."""
import numpy as np
from greenness import repair_joint

y,x = np.mgrid[:256,:320]
scene = np.stack([66+x//6,88+y//5,77+(x+y)//9],axis=-1).astype('u1')
peer = scene[:224,:288].copy()
use = np.ones(192,bool)
use[5::11] = False

# A matching neighbour needs no correction.
same = scene.copy()
status = repair_joint(same, peer, 48, use)
assert status['changed_rgb_samples'] == 0
assert np.array_equal(same,scene)

# Another flight measured a cooler, brighter surface. Match only inside the common area.
other = (scene.astype('i2') + np.array([12,27,45])).astype('u1')
out = other.copy()
status = repair_joint(out, peer, 48, use)
assert status['changed_rgb_samples'] > 0
assert status['after'] < 1 and status['before'] > 20
assert np.array_equal(out[48,:192],scene[48,:192])
assert np.array_equal(out[144:],other[144:])
assert np.array_equal(out[:,288:],other[:,288:])
assert np.all((scene<=out)&(out<=other))
assert np.max(abs(np.diff(out[47:146,:192].astype('i2'),axis=0))) <= 3
assert np.max(abs(np.diff(out[1,191:289].astype('i2'),axis=0))) <= 3
assert np.all((scene[96,:192]<out[96,:192])&(out[96,:192]<other[96,:192]))
print('ORDINARY AND SHIFTED PHOTOS OK')
