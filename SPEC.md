# Breachline Godot — spec (draft, waiting for the owner's yes)

Written 2026-12-29. A downloadable Mac game, built with Godot 4. Own game, own map, own sounds.
Words in **[default]** are my choice, not yours. Change any of them and I will update this file first.

## 1. What the game is

- 5 v 5 round-based shooter, first person, one desert map.
- Dust2 *feel*, not a copy: A and B sites, long A, mid with doors, short, upper and lower tunnels.
- Look: sandy ground, stone block walls, arched wooden doors, stacked crates, mountains and sky, warm sun with shadows, light haze.
- **Map layout:** our own "Sandgate" layout (`breachline-gameplay-pass`, 90 x 80 m, sites A and B, long, mid, short, two tunnels), dressed in the Dust2 look. Real Dust2 pictures are for looking only. No tracing, no copied layout.
- **No Valve content:** no names, models, textures, sounds or map files. Only CC0 assets or things we make.

## 2. Rules (all steps)

| Rule | Value |
|---|---|
| Match | first to 8 rounds |
| Round | 105 s; 10 s freeze at the start (nobody moves) |
| Death | no revive; round ends when one side is all dead (time out: more living wins, equal = draw) **[default]** |
| After I die | I watch a living teammate |
| Money | start 800, kill +300, win +3250, loss +1400 (+500 for each loss in a row, up to 2900), cap 16000 |
| Buying | key B, only near my start, during the freeze and the first 15 s after |
| Bodyguards | none |
| Frag grenade | kills within about 4 m, hurts up to 12 m, can kill me; a wall in the way blocks the blast **[default]** |
| Smoke grenade | blocks sight, no damage |
| Jump | about 1.25 m high, so I can stand on a 1.1 m crate |
| Step sounds | soldiers make them when they move |
| Dropped gun | a dead soldier's gun can be picked up (key E) |

These replace the shorter match and the 10 min round of the web game where they differ.

## 3. Step 1 — the B site (the only thing built now)

I stop after this step so you can judge it.

**Map slice:** site B (a walled yard about 25 x 22 m), the "door / window" side opening, the way out toward mid with a pair of arched wooden doors, and the mouth of the tunnel. Everything else is closed off by walls. Crates: singles, a stack of two, and 1.1 m crates you can jump onto. Mountains and sky are visible past the walls.

**Player (all numbers [default], tune by feel):**
- Mouse look, W A S D. Walk 4 m/s; hold Shift to run 6.5 m/s. Jump 1.25 m (gravity 20 m/s², same as the web game). Walk up onto the crate; walls block.
- Health 100, shown on screen. Dying ends step 1 with "You died — R to restart".

**Gun:** one rifle, hitscan (the shot hits at once), click to fire, 30-round magazine, R to reload, small recoil and spread that grows while firing. Body 27 damage, head 100. Muzzle flash, tracer, bullet marks on walls, dust where it hits sand.

**One enemy:** a soldier that holds the site, turns toward sounds, shoots back with a delay and some misses (never an aimbot), 100 health, dies with a short fall. It walks along a short path so you can hear it before you see it. Placeholder body now; a better model later.

**Sounds:** step sounds that change with the ground (sand, stone, wood), played in 3D so you can tell where the enemy is; gun shot, reload, hit, grenade bounce, explosion. Heard louder when running, quieter when walking.

**One grenade:** key G, frag, 2.5 s fuse, bounces, kills within about 4 m, hurts up to 12 m (damage falls with distance), can hurt me.

**Not in step 1:** rounds, money, buying, A site, the other 9 soldiers, smoke, gun pickup, watching a teammate, menus, the Mac app export.

**Done for step 1 means:** I can open the project, walk, run, jump onto a crate, shoot the enemy, hear its steps, throw a grenade, and the map looks clearly better than the web game. You judge it.

## 4. Checks

- A small headless test script (`tests/run_tests.gd`) checks the numbers that are easy to get wrong: jump height reaches 1.25 m and clears a 1.1 m crate, grenade damage is lethal at 4 m, partial at 8 m, zero past 12 m, a wall blocks it.
- I run the game myself and look at screenshots before I call anything done. A skipped check is reported as skipped.

## 5. How it is built

- Godot 4 (Forward+ renderer), GDScript. Map is built from a small table of boxes, arches and crates in code, so the layout is easy to change; CSG shapes for the arches in step 1.
- Assets: only CC0. Step 1 uses sounds and textures I make in code, until you say which downloads are OK (Poly Haven textures, Kenney sounds). BigSoundBank files you download by hand.
- Git is local only. Nothing is pushed or published. Your web game is read only.

## 6. Questions for the owner

1. Yes to this spec?
2. OK to install Godot with `brew install --cask godot`?
3. Downloads for textures and sounds: not now (I make placeholders), asked later when I name the files.
4. The Mac export needs the Godot export templates (about 1 GB). Not needed until the "downloadable" step; I ask then.
