# Sources and licences

Everything in the game is listed here. "Made for this project" means modelled, synthesised or written from scratch for BLACKRIDGE.

| What | Source | Licence |
|---|---|---|
| Props, vegetation, sidearm, marksman rifle (`assets/models`) | [Poly Haven](https://polyhaven.com/models), full list in `tools/fetch_assets.py` | CC0 1.0 |
| Ground, wall, roof and metal materials (`assets/tex`) | [Poly Haven](https://polyhaven.com/textures), full list in `tools/fetch_assets.py` | CC0 1.0 |
| Skies (`assets/sky`) | [Poly Haven](https://polyhaven.com/hdris) | CC0 1.0 |
| Optimised and fractured props (`assets/built`, except the items below) | Derived from the Poly Haven models above with `blender/optimise.py` | CC0 1.0 |
| KV-7 rifle, launcher, rocket, grenade, truck, armoured vehicle, helicopter | Made for this project in Blender. Sources: `blender/src`, scripts: `blender/*.py` | Same as this repository |
| Soldier body and its idle, walk and run clips (`assets/chars/soldier.glb`) | "Vanguard" from [Adobe Mixamo](https://www.mixamo.com), as distributed with the [three.js examples](https://github.com/mrdoob/three.js/tree/dev/examples/models/gltf) | Mixamo terms: free to use inside a game, not to be shared as a separate file. It is therefore **not in this repository**; `tools/setup.sh` fetches it |
| Uniform textures | Repainted from the soldier's own texture by `tools/gen_tex.py` on your machine | As the soldier |
| Terrain, decals, smoke, muzzle flash and other generated images (`assets/gen`) | Made for this project by `tools/gen_*.py` | Same as this repository |
| Weapons, footsteps, weather, ambience, music (`assets/audio`) | Synthesised for this project by `tools/gen_sfx.py` | Same as this repository |
| Voices (`assets/audio/vo`) | Lines written for this project, spoken by [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M) | Model: Apache 2.0 |
| Barlow Condensed typeface | [The Barlow Project Authors](https://github.com/jpt/barlow) | SIL Open Font License 1.1 (`assets/fonts/OFL.txt`) |
| Engine | [Godot 4.7](https://godotengine.org) with Jolt Physics | MIT |

All weapon names, units, places and people are fictional.
