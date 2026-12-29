cd ~/Wanderlust-native/work/sm-streets
sh web_drive.sh "from=0&to=600&late=40&speed=11.2" 2>&1 | grep -E "frames|longest|parcels|Footprint: [2-9][0-9][0-9]" | cut -c1-500
