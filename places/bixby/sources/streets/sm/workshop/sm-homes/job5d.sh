cd ~/Wanderlust-native/work/sm-homes; B=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby
(cd $B; find game/data sources/streets/sm/homes/drawn.json -type f | sort | xargs shasum) > sums_a.txt
sh all.sh 1 2 3 4 5
(cd $B; find game/data sources/streets/sm/homes/drawn.json -type f | sort | xargs shasum) > sums_b.txt
echo "== other files than before"; diff sums_a.txt sums_b.txt | grep ">" | awk '{print $3}'
sh count1.sh 342 350 358 366 374 382 390 398 406 414 422 > after5.txt; cut -c1-200 after5.txt
