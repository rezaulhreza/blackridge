#!/bin/sh
# nav.sh   Lists how much of each building the baked navigation can reach.
godot --headless --path . -s src/dev/navtest.gd </dev/null > shots/nav.log 2>&1 & P=$!; i=0; while [ $i -lt 50 ] && kill -0 $P 2>/dev/null; do sleep 1; i=$((i+1)); done; kill $P 2>/dev/null; grep -E "QA|SCRIPT|query failed" shots/nav.log | head -24
