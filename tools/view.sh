#!/bin/sh
# view.sh LIMIT_SECONDS args...  Runs the viewpoint photographer; stops on finish, parse error or time limit.
L=$1; shift; G=shots/view_$$.log; godot --path . ${SCENE:-res://src/dev/view.tscn} --disable-vsync --resolution ${RES:-1280x800} -- "$@" > $G 2>&1 & P=$!
E=$(($(date +%s)+L)); while [ $(date +%s) -lt $E ]; do sleep 1; kill -0 $P 2>/dev/null || break; grep -qE "Parse Error|SCRIPT ERROR" $G && break; done; kill $P 2>/dev/null; grep -E "ms/frame|^ERROR|SCRIPT ERROR|SHADER|^built|^QA" $G | awk "!s[\$0]++" | head -40; grep -A3 "SCRIPT ERROR" $G | head -6
