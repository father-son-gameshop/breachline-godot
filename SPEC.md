# Breachline Godot — spec (v2: step 1 approved; "go auto" 2026-12-29 = build the full game)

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


---

## 7. Parity with the web game (added 2026-12-29, owner: "go auto, make sure the features match the original web game")

Source of truth: `/Users/haimengzhou/apps/breachline-gameplay-pass` (read only; its `specs/` win). The Godot game **ports its pure simulation** (`src/sim/`) to GDScript, so numbers and behaviour are the same, and draws it with Godot. Map: the web game's own Sandgate data (`maps/sandgate.json`, 244 boxes, 422 waypoints, 104 cover points, 10 pads), not a hand-made copy.

**Carried over (decided: these fit a 5 v 5 round-based game on one map):**

| Area | What | Web source |
|---|---|---|
| Movement | walk 4.5, sprint toggle 6.5, crouch 2.2, ADS walk 2.7, slide, jump (7.1 m/s, apex 1.26 m), step-up 0.35 m, AABB collision | movement.ts, BL-5..8 |
| Body | 0.6 x 1.8 m, eye 1.65 (crouch 1.05); head top 0.25 m x4, body x1, limbs x0.75 | BL-20 |
| Health | 100, regenerates after 4 s, full in 2 s; armour 100 at every spawn (wear 0.5, per-gun `pen`) | BL-21, BL-119 |
| Guns | all 18 guns of `GUNS` (rifles, SMGs, shotguns, snipers, LMGs, pistols, Petrel launcher): falloff damage, fire rate, magazine, reserve, reload, shell-by-shell shotguns, semi-auto | BL-16..19, BL-125..131 |
| Aim | hip spread, ADS (zoom, scope overlay on Longwatch / Harrier / AWP / AUG), air spread x3, spray patterns, recoil recovery | BL-22, BL-23, BL-76..80, BL-121 |
| Grenades | frag (150 centre, 12 m, 2.5 s fuse, hold G to cook, release to throw) and smoke (H; blocks bot sight, 18 s) | BL-55, BL-201 |
| Guns on the ground | dead soldier's gun, E takes it, 30 s | BL-207 |
| Rounds | first to 8, 105 s, 10 s freeze, 3 s pause, elimination, no respawn | BL-213..216 |
| Money | 800 start, kill 300, win 3250, loss 1400 +500/loss up to 2900, cap 16000; buy menu B with the 17 for-sale guns at the approved prices, within 8 m of an own pad, freeze + 15 s | BL-190..195, 215, 216 |
| Dead player | watches a living teammate, click for the next | BL-217 |
| Bots | 4 friendly + 5 enemy bots; ROAM / ENGAGE / SEEK / RETREAT; waypoint A*, cover points, 110 degree view cone, hearing 40 m, reaction and aim error by difficulty (recruit / regular / veteran), bursts, swap / reload rules, smoke blocks sight | BL-31..39, BL-177..182 |
| HUD | health and armour bars with damage / regen cues, ammo, grenade count and fuse, crosshair that follows spread, hitmarker and kill marker, damage arcs, kill feed, round score and timer, scoreboard (Tab), radar | BL-25..29, 46, 47, 77, 96, 183 |
| Feel | muzzle flash, tracers, bullet holes, camera kick, blood on a hit (no gore), step sounds, per-gun shot and reload sounds | BL-27, 28, 69, 112..116, 184 |
| Ammo | a gun with nothing left is refilled after 20 s; crates dropped by killed enemy bots (+500 reserve, max 8) | BL-132, 133 |

**Not carried over (decided: they do not fit one 5 v 5 round map, or the owner said no):** the other four maps (Ridgeline, Longshore, Saltworks, Foundry); Team Deathmatch and Control modes; killstreaks (Echo Ping, Barrage, Drone), XP, levels and unlocks; attachments; animals; bodyguards (owner said no); the loadout screen (buying replaces it); online play. Any of these can be added on request.

**Order of work:** (1) port sim + Sandgate data, headless bot-vs-bot test; (2) draw map, soldiers, first-person guns; (3) HUD, buy menu, scoreboard, spectate, radar; (4) sound and feel; (5) parity check against the web game's own test numbers.


---

## 8. Look and UI pass (2026-12-29, owner: "check the Dust map images, make the UI look closer to the real game, download resources to understand image and UI quality")

Reference pictures (Dust2 in CS 1.6, CS:Source and CS:GO; the CS buy menu, scoreboard, kill feed and HUD) were downloaded from the Counter-Strike wiki into a scratch
folder **outside the project, for looking only**. Nothing from them is in the game: no textures, icons, fonts, names or layouts are copied; the shapes below are our own.

What the pictures showed, and what we did about it:

| Reference showed | Our change |
|---|---|
| Smooth plaster walls with faint stone courses, wall caps with merlons, arched doors | CC0 plaster photo, tinted tan; faint block courses; caps and merlons on the 6 m houses; dark plank doors (the map data has no arches) |
| Sandy ground in patches, grey paving in courtyards | sand colour patches with the cracked-earth photo as faint relief and normal map; worn-concrete photo on raised floors |
| Pale hazy blue sky with clouds, warm soft light | CC0 photographed sky; softer, lower sun; fog; filmic tone map; slight desaturation |
| Palms, domes, distant town, rocky hills | skyline of 46 blocky buildings with blue domes, 22 palms behind the walls, a noisy ridge ring |
| Condensed bold type, dark glass panels, pale-blue icons | system condensed font (DIN Condensed first), dark translucent panels, pale-blue gun silhouettes drawn in code |
| Score bar with team scores, timer and alive pips | top bar: team A score, round and timer, team B score, five alive pips each |
| Circular radar top-left | clipped circular radar top-left (range by held gun, as the web game) |
| Health, armour, money bottom-left; gun icon and ammo bottom-right | health and armour block with icons and bars, money with +/- pop-ups, ammo block with gun icon and grenade counts |
| Kill feed rows with a gun icon between the names | dark rows: killer, gun icon, headshot mark, victim; team colours; red outline for your kills |
| Buy menu in numbered columns of gun tiles, "Buy time remaining", money, key hints | five columns (Pistols, Mid-tier, Rifles, Snipers, Heavy); keys 1-5 then 1-5, or click |
| Scoreboard as a table with big team score circles | the same: two team blocks, big round-score circles, K / A / D, your row highlighted, dead rows dimmed |

Assets added: `assets/textures/` (CC0 Poly Haven, copied from the web game's own `public/textures/world/`, listed in its CREDITS.md). Still made in code: gun and soldier models,
icons, crate texture, all sounds.
