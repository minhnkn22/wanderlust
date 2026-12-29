"""Check the canopy and visible-colour classifier on two independent palettes."""
import numpy as np
from greenness import features,fit,estimate,metrics

def trial(a,b,canopy):
    rng=np.random.default_rng(71)
    h,w=256,512
    green=rng.random((h,w))>.55
    height=np.where(green,canopy,0.0)
    colour=np.clip(np.where(green[:,:,None],np.asarray(a),np.asarray(b))+rng.normal(0,3,(h,w,3)),0,255).astype('u1')
    alpha=np.where(green,.72,.05).astype('f4')
    keys=features(colour,height)
    support=rng.random((h,w))>.45
    trained=fit(keys[support],alpha[support])
    guessed=estimate(trained,keys)
    report=metrics(guessed[~support],alpha[~support])
    assert report['mae']<.10 and report['overlap_green']>.97,report
    assert np.all((guessed>=0)&(guessed<=1))
trial([83,111,65],[115,89,72],0.)
trial([105,105,105],[105,105,105],9.)
print("GREENS OK")
