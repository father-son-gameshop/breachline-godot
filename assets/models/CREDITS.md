# Credits: 3D models

All models are from Poly Haven's sibling site Poly Pizza (https://poly.pizza), each marked 'Public Domain (CC0)' on its page (checked 2026-12-29).
No attribution is required; the credit is given anyway.

| File | Title | Author | Page |
|---|---|---|---|
| soldier_swat.glb | SWAT | Quaternius | https://poly.pizza/m/Btfn3G5Xv4 |
| soldier_alt.glb | Character Soldier | Quaternius | https://poly.pizza/m/PpLF4rt4ah |
| gun_kestrel.glb | Assault Rifle | Quaternius | https://poly.pizza/m/Bgvuu4CUMV |
| gun_ak47.glb | Assault Rifle | Quaternius | https://poly.pizza/m/K2lXTYFSLC |
| gun_aug.glb | Bullpup | Quaternius | https://poly.pizza/m/iKAlIbHUFD |
| gun_harrier.glb | Sniper Material West | Pichuliru | https://poly.pizza/m/hcB4it4UpA |
| gun_longwatch.glb | Sniper Rifle | Quaternius | https://poly.pizza/m/i65hEldsw6 |
| gun_awp.glb | Sniper Rifle | Quaternius | https://poly.pizza/m/TKaBjAEofL |
| gun_hornet.glb | Smg West | Pichuliru | https://poly.pizza/m/7Dh5JSbZcp |
| gun_wren.glb | Submachine Gun | Quaternius | https://poly.pizza/m/nsP3JukU73 |
| gun_p90.glb | Smg Compact West | Pichuliru | https://poly.pizza/m/RmWDMB5bI9 |
| gun_breaker12.glb | Shotgun | CreativeTrio | https://poly.pizza/m/CkSFaW2d7m |
| gun_xm1014.glb | Shotgun | Quaternius | https://poly.pizza/m/DcNE0HVdW8 |
| gun_gannet.glb | Ak47 | Quaternius | https://poly.pizza/m/em1Hi9GuCv |
| gun_m249.glb | Sniper Rifle West | Pichuliru | https://poly.pizza/m/kwJawENuvA |
| gun_hailstone.glb | Sniper Material East | Pichuliru | https://poly.pizza/m/R1qESvHtZH |
| gun_p10.glb | Pistol Full East | Pichuliru | https://poly.pizza/m/pNHeIJFHcQ |
| gun_glock18.glb | F-lock 12 | SomeoneUnknown | https://poly.pizza/m/5pAu7htEoh |
| gun_deagle.glb | Pistol | Quaternius | https://poly.pizza/m/52kQzphmeF |
| gun_petrel.glb | Bazooka | CreativeTrio | https://poly.pizza/m/eJNzLpBsEt |
| grenade_frag.glb | Hand Grenade | CreativeTrio | https://poly.pizza/m/YWhHlmKOtx |
| grenade_smoke.glb | Grenade | Quaternius | https://poly.pizza/m/xnuUzBTsUg |


## Mixamo soldier and animations (2026-12-29)

| File | Source |
|---|---|
| `soldier_mixamo.scn`, `../textures/soldier/*.png` | "Swat Guy" from Mixamo (mixamo.com), downloaded from mixamo.com; textures shrunk from 4096 to 1024 px by `tools/build_mixamo.gd` |
| `soldier_anims.res` | 12 Mixamo animations on that character: Rifle Aiming Idle, Walk Forward, Rifle Run, Run Left, Run Right, Backwards Rifle Walk, Rifle Kneel Idle, Rifle Crouch Walk, Firing Rifle, Reloading, Rifle Jump, Rifle Death |

Licence: Adobe's Mixamo FAQ (helpx.adobe.com/creative-cloud/faq/mixamo-faq.html, read 2026-12-29) says characters and animations are free to use royalty-free for personal, commercial and non-profit projects, including video games. Mixamo's terms also limit use for AI/ML training, which this game does not do.
The 330 MB of original FBX files are kept outside the project. The files built from them (`soldier_mixamo.scn`, `soldier_anims.res`, `arms_mixamo.scn`, `arms_right_mixamo.scn`, `assets/textures/soldier/`) are not committed to the public repository (Adobe's terms allow them inside a game, not as loose files); rebuild them with `tools/build_mixamo.gd` as the README describes.
`soldier_swat.glb` (Quaternius, CC0) is no longer used by the game.
