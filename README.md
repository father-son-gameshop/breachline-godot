# Breachline (Godot)

*A game from [Father & Son Game Shop](https://github.com/father-son-gameshop).*

![Facing an enemy on site B](docs/images/enemy.png)

![Site B with its crates and sandstone walls](docs/images/site-b.png)

5 v 5 round-based desert shooter for Mac, built with Godot 4. Own game and own map ("Sandgate"), inspired by classic
bomb-site shooters. It is a port of the web game `breachline-gameplay-pass`: the pure simulation (movement, 18 guns, damage,
grenades, bots, rounds, money) is ported to GDScript, so numbers and behaviour match; Godot draws it.
Plan and rules: [SPEC.md](./SPEC.md) (the spec wins).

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
| Click (dead) | Watch the next living teammate |

Rules: first to 8 rounds, 105 s per round, 10 s freeze, no revive, 3 s pause between rounds. Money: start $800, kill $300,
win $3250, loss $1400 (+$500 per loss in a row, up to $2900), cap $16000. Health regenerates after 4 s; armour does not.

## Checks

```
godot --headless --path . --script tests/run_tests.gd     # step-1 checks (old hand-made B site): jump, grenade, crate, enemy
godot --headless --path . --script tests/sim_test.gd      # the ported sim: movement, guns, frag, A*, buying, a whole 15-round bot match
godot --headless --path . --script tests/game_smoke.gd    # boots the real game: menu, match, HUD, buy, spectate, restart
python3 tools/parity_check.py                             # every tuning number against the web game's tuning.ts
godot --path . --resolution 1280x720 --script tools/shots2.gd   # window; screenshots to shots/
godot --path . --resolution 1600x900 --script tools/perf.gd     # window; frame rate over 20 s of play
```
After adding a new `class_name` script run `godot --headless --path . --import` once.

## Layout

`scripts/sim/` the simulation (no rendering): `tuning` numbers, `gamemap` map + waypoints + A*, `actor`, `move`, `weapons`, `dmg`,
`grenades`, `bots`, `sim` (tick, rounds, money, buying). `scripts/view/` drawing and UI: `sandgate_view`, `soldier_view`,
`gun_model`, `hud`. `scripts/game.gd` ties them together. `data/sandgate.json` is the web game's map data.
`scripts/map_b.gd`, `player.gd`, `enemy.gd`, `grenade.gd`, `rules.gd`, `main.gd` and `tests/run_tests.gd` are step 1 (the hand-made
B site) and are kept for now; `map_b.gd` also supplies the look helpers that `sandgate_view.gd` extends.
Assets: CC0 Poly Haven photo textures and a photographed sky in `assets/textures/` (listed in its CREDITS.md); everything else (gun and soldier models,
icons, crate texture, sounds) is made in code. Real Counter-Strike / Dust2 pictures were looked at for reference only (kept outside the project) and are not used.
