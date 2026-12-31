#!/bin/sh
# lint.sh FILES... Parses each script on its own (three at a time), so one broken class does not hide the errors of another.
printf '%s\n' "$@" | xargs -P 3 -I{} sh -c 'godot --headless --path . --check-only --script res://{} 2>&1 | grep -A1 "Parse Error" | grep -v "^--" | paste - - | grep "{}" | sed -E "s/SCRIPT ERROR: Parse Error: //; s/ +at: GDScript::reload//"'
