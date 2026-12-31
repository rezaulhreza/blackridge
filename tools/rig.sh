#!/bin/sh
# rig.sh OUT COLS WIDTH name:pose,... Photographs the soldier rig and builds a contact sheet.
O=$1; C=$2; W=$3; shift 3; rm -f $O; find shots -name 'r_*.png' -delete; SCENE=res://src/dev/rigview.tscn tools/view.sh 40 "$@"; ls shots/r_*.png >/dev/null 2>&1 && python3 tools/sheet.py $O $C $W $(ls -tr shots/r_*.png)
