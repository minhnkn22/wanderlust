# what each kind of thing costs from Dewey Street to 420 m, uncapped: an ordinary screen, a sharp one with 3D at one pixel a point
cd ~/Wanderlust-native/work/sm-streets
U="--disable-gpu-vsync --disable-frame-rate-limit"
for at in 60,200 330,900; do
echo "== ordinary $at"; sh web_drive.sh "cost=$at&air=.06,0" $U 2>&1 | grep -E "ms|rror" | cut -c1-900
echo "== sharp $at"; sh web_drive.sh "cost=$at&half=1&air=.06,0" $U --force-device-scale-factor=2 2>&1 | grep -E "ms|rror" | cut -c1-900
done
