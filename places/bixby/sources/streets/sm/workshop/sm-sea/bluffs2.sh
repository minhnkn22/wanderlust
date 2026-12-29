#!/bin/sh
sh $HOME/Wanderlust-native/work/sm-sea/bluffs.sh > /tmp/bluffs.log 2>&1; tail -1 /tmp/bluffs.log
cd $HOME/Wanderlust-native/work/sm-streets; sh look.sh sea5250,sea5450,sea5650,sea5950,sea_pier_incline,sea_pier_park above > /tmp/above.log 2>&1; tail -13 /tmp/above.log; cd shots; $HOME/Wanderlust-native/tools/py/bin/python3 ../../sm-sea/sheet.py ../../sm-sea/w4.jpg sea5250_fp.jpg sea5250_above_fp.jpg sea5450_fp.jpg sea5450_above_fp.jpg sea5650_fp.jpg sea5650_above_fp.jpg sea5950_fp.jpg sea5950_above_fp.jpg sea_pier_incline_fp.jpg sea_pier_park_fp.jpg
