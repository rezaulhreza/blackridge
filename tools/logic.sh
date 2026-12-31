#!/bin/sh
# logic.sh LIMIT mission=N,cp [god] [speed=x] [limit=s]   The bot plays without a window, so several can run at once. Prints the log.
L=$1; shift; G=shots/logic_$(echo "$1" | tr -c 'a-z0-9\n' _).log; godot --headless --path . res://scenes/main.tscn -- "$@" </dev/null > $G 2>&1 & P=$!
E=$(($(date +%s)+L)); while [ $(date +%s) -lt $E ] && kill -0 $P 2>/dev/null; do sleep 1; done; kill $P 2>/dev/null; echo "== $*"; grep -E "^QA|SCRIPT ERROR" $G | grep -v "QA load" | awk '/SCRIPT/{if(s[$0]++)next}1' | cut -c1-190; grep -A3 "SCRIPT ERROR" $G | grep "at:" | sort | uniq -c | sort -rn | head -4
