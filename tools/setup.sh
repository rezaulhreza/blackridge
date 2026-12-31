#!/bin/sh
# Fetches the third-party files that are not in the repository, repaints the uniforms and imports the project. Needs python3 with numpy and Pillow, and Godot 4.7.
set -e
cd "$(dirname "$0")/.."
python3 tools/fetch_assets.py
mkdir -p assets/chars
[ -s assets/chars/soldier.glb ] || curl -fL -o assets/chars/soldier.glb https://raw.githubusercontent.com/mrdoob/three.js/dev/examples/models/gltf/Soldier.glb
python3 tools/gen_tex.py uniforms
godot --headless --import
echo "Ready. Start with: godot --path ."
