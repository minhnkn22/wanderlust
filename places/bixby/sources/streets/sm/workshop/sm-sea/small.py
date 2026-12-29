# small.py OUT KEY FROM TO HALF PX LONG : relief only or both, smaller
import sys
from view import *
out,key,f,t,half,px,long,how=sys.argv[1],sys.argv[2],*map(float,sys.argv[3:8]),sys.argv[8]
R=rows(Street(key),f,t,half,int(px),long); R=R if how=="both" else R[1::2] if how=="relief" else R[0::2]; sheet(out,R)
