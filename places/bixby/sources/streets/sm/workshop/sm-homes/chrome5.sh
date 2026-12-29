cd ~/Wanderlust-native/work/sm-streets
echo "== without"; sh web_drive.sh "views=620,780&late=99999" 2>&1 | grep -E "draws" | cut -c1-200
echo "== with"; sh web_drive.sh "views=620,780" 2>&1 | grep -E "draws" | cut -c1-200
