H=~/Wanderlust-native/tools/heavy.sh; cd ~/Wanderlust-native/work/sm-streets
while pgrep -f "sm-streets.*grow.sh|sh grow.sh" >/dev/null; do sleep 3; done
$H sh web_build.sh > build.log 2>&1
for q in 'from=0&to=1150' 'from=1150&to=2300' 'from=2300&to=3480' 'from=0&to=600&plants=0'; do $H sh web_drive.sh "$q" >> drive.log 2>&1; done
$H sh web_drive.sh 'views=0,500,1000,1500,2000,2500,3000,3400' >> drive.log 2>&1
