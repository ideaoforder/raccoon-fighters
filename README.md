# Raccoon Fighters

A first-person game. You're a raccoon. You see your two paws, and you throw fireballs.
Rival raccoons hop out of the trash cans and throw purple ones back. Nobody gets hurt: they
flip over and vanish in a puff of stars, and you get singed.

Made with [Godot 4.7](https://godotengine.org/download).

## Running it

Open Godot, click **Import**, pick this folder's `project.godot`, and press **F5** (or ▶).

| | Keyboard + mouse | Controller | iPad |
|---|---|---|---|
| Move | WASD | Left stick | Left thumb |
| Look | Mouse / arrow keys | Right stick | Drag on the right |
| Throw (hold to keep going) | Click / F | Right trigger / X | Fire button (drag from it to aim) |
| Jump | Space | A | Jump button |
| Pause | Esc / P | Start | Pause button |

A rival raises its arms and glows purple just before it throws. Dodge, hide behind a crate, or
hit its fireball with yours.

## Changing things without code

**Rounds** are in `rounds.json`: one list per round, naming who shows up.

**Rivals** are folders in `fighters/`. `fighter.json` has the numbers:

| Field | What it does |
|---|---|
| `health` | How many fireballs it takes |
| `speed` | Meters per second |
| `scale` | `2.0` is twice as big |
| `throw_every` | Seconds between throws |
| `fireball_speed` | How fast its fireballs fly (yours go 24) |

To add one, copy a folder, rename it, and put its name in `rounds.json`.

**Looks:** the rivals and your paws (`paws/raccoon/`) are Minecraft Bedrock models: `model.geo.json` +
`texture.png`. Open them in [Blockbench](https://www.blockbench.net) as a **Bedrock Entity**. Keep the
bone names, since the game moves them (`leftArm`, `rightLeg`, `tail`, `rightFinger0`…).

The starter models come from `ruby tools/build_art.rb` (no gems). Once you've edited one in
Blockbench, delete it from that file so a rebuild doesn't overwrite it.

## The code

- `main.gd`: title, rounds, pause, game over
- `player.gd`: moving, looking, throwing. Speeds, hearts and aim help are constants at the top
- `paws.gd`: how the paws sway and throw
- `rival.gd`, `fireball.gd`, `yard.gd`, `hud.gd`, `touch_controls.gd`, `controls.gd`
- `bedrock_model.gd`: loads Blockbench models (same file as Mr. Mole)

## Testing and publishing

```sh
godot --headless --fixed-fps 60 res://tests/playtest.tscn   # a robot plays two rounds, then loses
.arcade/build build/web                                     # web build
```

`.github/workflows/pages.yml` runs the robot and publishes to GitHub Pages on each push to `main`.
