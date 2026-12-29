# Breachline (Godot)

*A game from [Father & Son Game Shop](https://github.com/father-son-gameshop).*

![Facing an enemy on site B](docs/images/enemy.png)

![Site B with its crates and sandstone walls](docs/images/site-b.png)

5 v 5 round-based desert shooter for Mac, built with Godot 4. Own game and own map, inspired by classic bomb-site shooters.
The plan and rules are in [SPEC.md](./SPEC.md) (the spec wins). **Step 1 (done): site B only.**

## Play (step 1)

```
godot --path .   # run from the repo folder
```
(or open the folder in the Godot editor and press F5). You start in the tunnel and walk north into site B.

| Key | Action |
|---|---|
| W A S D | Move (walk) |
| Shift | Run (faster, louder) |
| Space | Jump (1.25 m; 1.1 m crates can be climbed) |
| Mouse / click | Look / fire |
| R | Reload (after death: restart) |
| G | Frag grenade (3) |
| Esc | Free the mouse (click to capture again) |

## Checks

```
godot --headless --path . --script tests/run_tests.gd     # 25 checks: jump, grenade, crate, map, enemy, blast
godot --path . --resolution 1280x720 --script tools/shots.gd   # opens a window, saves screenshots to shots/
```

## Layout

`scripts/rules.gd` numbers and maths · `map_b.gd` the map · `player.gd` · `enemy.gd` · `grenade.gd` · `sfx.gd` sounds made in code · `fx.gd` effects.
No outside assets yet: textures and sounds are made in code (placeholders). Only CC0 assets will be added, each listed in a CREDITS file.
