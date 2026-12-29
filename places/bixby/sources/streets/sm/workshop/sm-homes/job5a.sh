cd ~/Wanderlust-native/work/sm-homes; sh count1.sh 342 350 358 366 374 382 390 398 406 414 422 > before5.txt; cat before5.txt
python3 - <<'Y'
p="/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/game/data/journey.json"
s=open(p).read(); a='"res://data/story/sm_homes_4", '; assert s.count(a)==1
if "sm_homes_5" not in s: open(p,"w").write(s.replace(a,a+'"res://data/story/sm_homes_5", '))
Y
sh cycle.sh
