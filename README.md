# Raccoon Fighters

A first-person, one-on-one fighting game. You see your own two hands, and your opponent across the
ring. Best of three rounds, against the computer or a friend on a split screen.

Made with [Godot 4.7](https://godotengine.org/download). Open Godot, click **Import**, pick this
folder's `project.godot`, and press **F5**.

## Controls

| | Keyboard, left side | Keyboard, right side | Controller |
|---|---|---|---|
| Circle, closer, back | WASD | Arrows | Left stick / d-pad |
| Punch | F | J | X |
| Fireball | G | K | B, Y or right trigger |
| Block (hold) | Shift | L | Either bumper or left trigger |
| Jump | Space | I | A |
| Pause | Esc | Esc | Start |

On an iPad, touch the screen and buttons appear. With one player, all of these work at once. With two,
each player presses a button to join, and any mix works.

## How to fight

- **Punches** are quick but only land up close.
- **Fireballs** take a moment to charge. Jump over them, sidestep, block, or hit them with your own.
- **Sidestep:** hold block and push left or right. Nothing can hit you partway through.
- **Blocking** stops most damage but uses up your guard (the thin blue bar). Run out and you're dizzy.
- Landing hits, and taking them, fills your **meter**. When it's full, your next fireball is a **giant**.

Against the computer, the level goes up by one each time you win (up to 6).

## Changing fighters

Each fighter is a folder in `fighters/`. There are two today: the raccoon, and a practice dummy standing
in for whoever you really fight.

```
fighters/<id>/fighter.json   name, health, speed, fireball colors, and every move's numbers
fighters/<id>/body/          what the other player sees
fighters/<id>/hands/         what you see when you play as them
```

To add one, copy a folder and change it, then put its name in `FIGHTERS` at the top of
`scripts/main.gd`. Player 1 is first.

| Move setting | What it does |
|---|---|
| `windup` | Seconds of warning before it hits |
| `active` | Seconds it can hit |
| `recover` | Seconds you're stuck afterward |
| `damage`, `push`, `stun` | How much it hurts, shoves, and stops them |
| `guard` | How much guard it burns when blocked (out of 100) |
| `meter` | How much meter you gain for landing it (out of 100) |
| `range` | How far a punch reaches, in meters |
| `speed`, `size` | For fireballs |

The models are Minecraft Bedrock models (`model.geo.json` + `texture.png`). Open them in
[Blockbench](https://www.blockbench.net) as a **Bedrock Entity**. Keep the bone names, since the game moves them:

- Body: `head`, `leftArm`, `rightArm`, `leftLeg`, `rightLeg`, `tail`
- Hands: `leftPaw` > `leftHand`, and the same for right. Fingers (`leftFinger0`…`3`, `leftTip0`…`3`,
  `leftThumb`) are optional, so mittens, claws or tentacles all work.

The starter models come from `ruby tools/build_art.rb` (no gems). Once you've edited one in
Blockbench, delete it from that file so a rebuild doesn't overwrite it.

## The code

- `match.gd`: one match. Rounds, the clock, who hit whom
- `fighter.gd`: one fighter's moves and rules. `fighter_body.gd` and `hands.gd` pose the two models
- `pad.gd`: what a fighter is being told to do. `human_pad.gd` and `cpu_pad.gd` fill it in; a network
  player would be a third kind
- `view.gd`: the world through one fighter's eyes. Split screen is two of these
- `main.gd`: title, joining, pausing. `hud.gd`, `touch_controls.gd`, `fireball.gd`, `arena.gd`
- `bedrock_model.gd`: loads Blockbench models (same file as Mr. Mole)

## Testing and publishing

```sh
godot --headless --fixed-fps 60 res://tests/playtest.tscn   # robots check the rules and play matches
.arcade/build build/web                                     # web build
```

`.github/workflows/pages.yml` runs the robots and publishes to GitHub Pages on each push to `main`.
