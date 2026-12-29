W=$HOME/Wanderlust-native/work/hw
sh $W/mem.sh ${1}110 --mode full-road --speed 110 --arrive 20 > /dev/null; grep -E "^ARRIVE|^LINE" $W/mem/${1}110/out.txt
sh $W/mem.sh ${1}55 --mode full-road --speed 55 --arrive 20 > /dev/null; grep -E "^ARRIVE|^LINE" $W/mem/${1}55/out.txt
grep -c "^ERROR\|SCRIPT ERROR" $W/mem/${1}110/out.txt $W/mem/${1}55/out.txt
echo S2 DONE
