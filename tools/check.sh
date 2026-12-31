#!/bin/sh
# Compiles every script and prints errors with file and line.
perl -e 'alarm 45; exec @ARGV' godot --headless --import 2>&1 | grep -A1 -E "SCRIPT ERROR|Parse Error|Shader|SHADER" | grep -vE "^--" | paste - - | sed -E 's/SCRIPT ERROR: //; s/ +at: GDScript::reload//' | grep -v "depended scripts" | sort -u | head -${1:-20}
