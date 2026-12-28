cd ~/Wanderlust-native/work/sm-streets
sh web_drive.sh "from=$1&to=$2&speed=11.2" 2>&1 | grep -vE "CONSOLE" | cut -c1-600
