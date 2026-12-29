cd ~/Wanderlust-native/work/sm-homes; K="502 510 518 526 534 542 550 558 566 574 590 610 630 650 670 682"
sh count1.sh $K > before7.txt
python3 - <<'P'
p="/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/game/data/journey.json"
s=open(p).read(); a='"res://data/story/sm_homes_6", '; assert s.count(a)==1
if "sm_homes_7" not in s: open(p,"w").write(s.replace(a,a+'"res://data/story/sm_homes_7", '))
P
sh cycle.sh > cycle7a.out 2>&1; sh count1.sh $K > after7.txt
sh see7.sh see_a 2590 2620:-30 2650:-40 2690:-30 2700:30 2740:30 2780 2830:25 2880 > see_a.out 2>&1
sh see7.sh see_b 3095:30 3130 3150:40 3180:-30 3210 3240:30 3270:-30 3310:20 3340 > see_b.out 2>&1
sh cafe.sh cafe_d > cafe_d.out 2>&1
sh see7.sh see_c 1650:35 1665:35 1700 1760 2150 2800 2825 2850:25 2850:-25 > see_c.out 2>&1
