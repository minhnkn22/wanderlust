# cafe.sh OUT: what one sees around Bubuey's, desktop Forward+
. ~/Wanderlust-native/tools/build-1480c48.env; cd ~/Wanderlust-native/work/sm-homes; D=$HOME/Wanderlust-native/work/sm-sea/links; B=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby
ln -sfn $B/game/story $D/story; ln -sfn $B/game/data $D/data; mkdir -p $1; rm -f $1/free*
V=$(python3 - <<'Y'
import math
y=-2.3706411432532475; o=(-163.758+9.6,-1182.714-1.28)
f=lambda x,z:(o[0]+x*math.cos(y)+z*math.sin(y),o[1]-x*math.sin(y)+z*math.cos(y))
for a,b,h in (((-3.6,10),(-32,10),1.6),((-9,.6),(20,.6),1.6),((30,1),(-30,.6),1.6),((-14,12),(-14,60),1.6),((-14,-8),(-14,-60),1.6),((-18.5,8),(0,8),1.6),((-13,-55),(-12,0),1.25),((-13,60),(-12,0),1.25)):
    p,q=f(*a),f(*b); print("eye=%.2f,%.2f,%.2f,%.2f,%.2f,%.2f"%(p[0],h,p[1],q[0],h,q[1]),end=" ")
p=f(5,5); print("eye=%.2f,120,%.2f,%.2f,0,%.2f"%(p[0],p[1],p[0]+.01,p[1]))
Y
)
timeout 110 $GODOT --path $D --script $PWD/cafe.gd -- $PWD/$1 $V 2>&1 | grep -E "ERROR|free" | cut -c1-200 | head -20
