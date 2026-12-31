#!/bin/sh
# ui.sh LIMIT OUT   Works through every menu with controller events, then plays, pauses, dies and retries.
rm -f "$2"; find shots -name 'p_*.png' -delete; LITE=1 SCENE=res://scenes/main.tscn tools/view.sh $1 ui; ls shots/p_*.png >/dev/null 2>&1 && python3 tools/sheet.py "$2" 4 480 $(ls shots/p_*.png)
