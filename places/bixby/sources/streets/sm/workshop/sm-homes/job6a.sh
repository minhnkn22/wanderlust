cd ~/Wanderlust-native/work/sm-homes; K="430 438 446 454 462 470 478 486 494 502 510"
sh count1.sh $K > before6.txt
python3 - <<'Y'
p="/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/game/data/journey.json"
s=open(p).read(); a='"res://data/story/sm_homes_5", '; assert s.count(a)==1
if "sm_homes_6" not in s: open(p,"w").write(s.replace(a,a+'"res://data/story/sm_homes_6", '))
Y
sh cycle.sh; sh count1.sh $K > after6.txt; cut -c1-200 after6.txt
