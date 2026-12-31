#!/bin/sh
# play.sh LIMIT OUT COLS WIDTH -- weather x,z,yaw script...   Runs the scripted player and builds a contact sheet.
L=$1; O=$2; C=$3; W=$4; shift 5; rm -f $O; find shots -name 'p_*.png' -delete; SCENE=res://src/dev/play.tscn tools/view.sh $L "$@"; ls shots/p_*.png >/dev/null 2>&1 && python3 tools/sheet.py $O $C $W $(ls -tr shots/p_*.png)
