# Breachline (Godot)

*A game from [Father & Son Game Shop](https://github.com/father-son-gameshop).*

![First-person view with real arms and a rifle](docs/images/first-person.png)

![Facing enemy soldiers on site B](docs/images/soldiers.png)

![Site B with its crates and sandstone walls](docs/images/site-b.png)

5 v 5 round-based desert shooter for Mac, built with Godot 4. Own game and own map ("Sandgate"), inspired by classic
bomb-site shooters. It is a port of the web game `breachline-gameplay-pass`: the pure simulation (movement, 18 guns, damage,
grenades, bots, rounds, money) is ported to GDScript, so numbers and behaviour match; Godot draws it.
Plan and rules: [SPEC.md](./SPEC.md) (the spec wins).

## What it looks and sounds like

- **Map:** sandstone houses, plaster and paving photo textures, a photographed sky, palms, domes and distant hills.
- **Screen:** a Counter-Strike-style layout of our own: score bar with alive pips, round radar, health, armour and money, ammo,
  kill feed with gun icons, buy menu and scoreboard. The gun icons are rendered from the 3D models at start-up.
- **Soldiers and arms:** the Mixamo "Swat Guy" with 12 rifle animations (idle, walk, run, strafe, back-walk, crouch, fire, reload,
  jump, death), picked by what the soldier is doing. Your own first-person arms are the same model cut down to the arms.
  **These Mixamo files are not in this repository** (see below); without them the game still runs, with a plain capsule for each
  soldier and just the gun in your hands.
- **Guns:** 18 CC0 models, each normalised at load (real length, muzzle at the front).
- **Sound:** CC0 gunshot, footstep and smoke-hiss recordings; the other sounds are made in code. Smoke is a rolling cloud of soft puffs.
- **Screen size:** starts full-screen (F11 toggles), the interface scales, and the sideways field of view is capped so
  ultrawide screens do not stretch.

## Play

```
godot --path .                  # run from the repo folder
bash tools/make_mac_app.sh v2   # builds build/Breachline-v2.app (double-click it)
```
Pick the enemy's skill in the menu. You are on team A with 4 bots against 5.

| Key | Action |
|---|---|
| W A S D | Move |
| Shift | Sprint (toggle) |
| C | Crouch; while sprinting, slide |
| Space | Jump (1.26 m; 1.1 m crates can be climbed) |
| Mouse / left click | Look / fire |
| Right mouse | Aim down sights (scope on Longwatch, Harrier, AWP, AUG) |
| R | Reload (shotguns load one shell at a time; fire interrupts) |
| 1 / 2 / 3 | Gun slots (after buying, 1 = main gun, 3 = pistol) |
| G | Frag grenade: hold to arm (countdown shows), release to throw; it can kill you |
| H | Smoke grenade (blocks sight for 18 s) |
| E | Take a dead soldier's gun |
| B | Buy menu: freeze + first 15 s of a round, within 8 m of your start pad |
| Tab | Scoreboard |
| Esc | Pause (sensitivity, volume, quit) |
| F11 | Full-screen on / off |
| Click (dead) | Watch the next living teammate |

Rules: first to 8 rounds, 105 s per round, 10 s freeze, no revive, 3 s pause between rounds. Money: start $800, kill $300,
win $3250, loss $1400 (+$500 per loss in a row, up to $2900), cap $16000. Health regenerates after 4 s; armour does not.

## Adding the Mixamo soldier (optional, gives the full look)

Adobe's Mixamo terms allow its characters and animations inside a game but not as loose files in a public repository, so they are
left out. To get them (free Adobe login at mixamo.com):

1. Character: **Swat Guy**, FBX Binary, T-pose. Save it as `Ch15_nonPBR.fbx`.
2. Animations on that character, FBX Binary, 30 fps, "Without Skin": Rifle Aiming Idle, Walk Forward, Rifle Run, Run Left, Run Right,
   Backwards Rifle Walk, Rifle Kneel Idle, Rifle Crouch Walk, Firing Rifle, Reloading, Rifle Jump, Rifle Death. Keep the default file names.
3. Put all the files in one folder (outside the repo), then:

```
godot --headless --path . --script tools/build_mixamo.gd -- textures <folder>
godot --headless --path . --import
godot --headless --path . --script tools/build_mixamo.gd -- scene <folder>
```
This writes `assets/models/soldier_mixamo.scn`, `soldier_anims.res`, `arms_mixamo.scn`, `arms_right_mixamo.scn` and
`assets/textures/soldier/` (about 12 MB; the textures are shrunk from 4096 to 1024 px). They are listed in `.gitignore` so they stay out of commits.

## Checks

```
godot --headless --path . --script tests/run_tests.gd     # step-1 checks (old hand-made B site): jump, grenade, crate, enemy
godot --headless --path . --script tests/sim_test.gd      # the ported sim: movement, guns, frag, A*, buying, a whole 15-round bot match
godot --headless --path . --script tests/game_smoke.gd    # boots the real game: menu, match, HUD, buy, spectate, restart
godot --headless --path . --script tests/models_test.gd   # every gun's size and muzzle end; the Mixamo soldier and arms (skipped if absent)
godot --headless --path . --script tests/sounds_test.gd   # the recorded sounds load
python3 tools/parity_check.py                             # every tuning number against the web game's tuning.ts
```
Screenshot and look tools (open a window, save pictures to `shots/`): `tools/shots2.gd`, `smoke_shot.gd`, `soldier_shot.gd`, `arms_shot.gd`,
`guns_sheet.gd`, `gun_row.gd` (all 18 guns side-on with the muzzle marked), `perf.gd` (frame rate over 20 s). Run them like
`godot --path . --windowed --resolution 1280x720 --script tools/arms_shot.gd`.
After adding a new `class_name` script run `godot --headless --path . --import` once.

## Layout

`scripts/sim/` the simulation (no rendering): `tuning` numbers, `gamemap` map + waypoints + A*, `actor`, `move`, `weapons`, `dmg`,
`grenades`, `bots`, `sim` (tick, rounds, money, buying). `scripts/view/` drawing and UI: `sandgate_view`, `soldier_view`,
`gun_model`, `gun_icons`, `smoke_cloud`, `hud`. `scripts/game.gd` ties them together (camera, first-person arms, sounds, effects).
`scripts/sfx.gd` loads the recorded sounds and makes the rest in code. `data/sandgate.json` is the web game's map data.
`scripts/map_b.gd`, `player.gd`, `enemy.gd`, `grenade.gd`, `rules.gd`, `main.gd` and `tests/run_tests.gd` are step 1 (the hand-made
B site) and are kept for now; `map_b.gd` also supplies the look helpers that `sandgate_view.gd` extends.

## Assets and credits

- Textures and sky: CC0 Poly Haven, listed in `assets/textures/CREDITS.md`.
- Guns, grenades and a spare soldier: CC0 models from Poly Pizza, listed in `assets/models/CREDITS.md`.
- Sounds: CC0 recordings from OpenGameArt (gunshots, footsteps, steam hiss), listed in `assets/sounds/CREDITS.md`.
- Mixamo "Swat Guy" and its animations: from mixamo.com, not included (see above).
- Made in code: icons, crate texture, smoke, and the other sounds.
- Real Counter-Strike / Dust2 pictures were looked at for reference only (kept outside the project) and are not used.
