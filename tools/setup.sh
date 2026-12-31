#!/bin/sh
# Fetches the third-party files that are not in the repository, repaints the uniforms and imports the project. Needs python3 with numpy and Pillow, and Godot 4.7.
set -e
cd "$(dirname "$0")/.."
python3 tools/fetch_assets.py
mkdir -p assets/chars shots build; touch shots/.gdignore build/.gdignore
[ -s assets/chars/soldier.glb ] || curl -fL -o assets/chars/soldier.glb https://raw.githubusercontent.com/mrdoob/three.js/dev/examples/models/gltf/Soldier.glb
python3 tools/gen_tex.py uniforms
godot --headless --import
# Store textures in the format Apple GPUs read directly: a quarter of the memory.
find assets/tex assets/built assets/models assets/chars -name "*.import" -exec grep -l 'importer="texture"' {} + | while read -r f; do
  sed -i '' 's/^compress\/mode=0/compress\/mode=2/' "$f"; case "$f" in *_nor*) sed -i '' 's/^compress\/normal_map=0/compress\/normal_map=1/' "$f";; esac
done
godot --headless --import
echo "Ready. Start with: godot --path ."
