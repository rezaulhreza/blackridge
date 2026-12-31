/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python "$1" -- $2 2>&1 | grep --line-buffered -E "Error|error|Trace|line |EXPORTED|GPU|uv done|DONE"
