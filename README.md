# BLACKRIDGE

A single-player, first-person military game for Mac. You lead a three-person team through one 500 by 500 metre valley: a village, an industrial compound and a landing zone. There are three connected missions and an endless skirmish mode.

![The village in mission one](docs/village.jpg)

| Blackout | Last Stand |
|---|---|
| ![The compound at night](docs/compound.jpg) | ![The landing zone at dawn](docs/dawn.jpg) |

## Play

Download the app from [Releases](../../releases), unzip it and open it. It needs a Mac with Apple silicon. The app is not notarised by Apple, so macOS blocks the first start: open System Settings, Privacy & Security, and choose Open Anyway. A PS5 DualSense, an Xbox controller, or a keyboard and mouse all work.

The first start takes longer because the Mac prepares the graphics. Later starts are faster.

| Action | DualSense | Keyboard and mouse |
|---|---|---|
| Move, look | Sticks | WASD, mouse |
| Sprint, steady aim | L3 | Shift |
| Aim, fire | L2, R2 | Right, left button |
| Reload, hold to interact | Square | R, E |
| Jump, vault | Cross | Space |
| Crouch, hold for prone | Circle | C |
| Switch weapon | Triangle | Q |
| Torch, hold to bandage | L1 | F |
| Grenade | R1 | G |
| Melee | R3 | V |
| Squad orders | D-pad | 1 to 4 |
| Pause | Options | Esc |

You can change every control, the stick dead zones, the aim assist and the vibration in the menus. If the game does not hold a steady frame rate, set Quality to Low or Frame rate to 30.

## Build it yourself

You need [Godot 4.7](https://godotengine.org) and Python 3 with numpy and Pillow.

```sh
tools/setup.sh
godot --path .
```

`tools/setup.sh` downloads the third-party files that are not in this repository. [CREDITS.md](CREDITS.md) lists every source and licence.

## How it is made

- `src` holds the game code. The world is assembled at load from baked terrain, tree and navigation data in `assets/gen`.
- `blender` holds the editable models and the scripts that make them.
- `tools` holds the generators for terrain, textures, sound and voices.
- `tools/bot.sh` plays a mission by itself and leaves a sheet of pictures. Example: `tools/bot.sh 90 shots/out.png mission=1 god`.
- After you move a building, run `godot --headless --path . res://src/dev/view.tscn -- bakenav`, then `tools/nav.sh` to check that soldiers can reach every room.
