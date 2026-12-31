#!/bin/sh
# bot.sh LIMIT OUT mission=N,cp [god] [speed=x] [every=s] [limit=s]   The bot plays the real game; prints the log, builds a contact sheet.
L=$1; O=$2; shift 2; rm -f $O; find shots -name 'p_*.png' -delete; SCENE=res://scenes/main.tscn tools/view.sh $L "$@"; ls shots/p_*.png >/dev/null 2>&1 && python3 tools/sheet.py $O 4 480 $(ls -tr shots/p_*.png)
