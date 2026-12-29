# Sound credits (all CC0 / public domain; licence read on each OpenGameArt page on 2026-12-29)

| Used for | Source page | Files | Made by `tools/make_sounds.py` |
|---|---|---|---|
| Gunshots (all 8 gun classes) | https://opengameart.org/content/gunshots ("Gunshots" by kurt, CC0) | 22 Pistol.wav, 22 Magnum.wav, Black Powder.wav, Unkown.wav | single shots cut out, mono 44.1 kHz, pitched per gun class (`shot_<class>_<n>.wav`) |
| Smoke hiss | https://opengameart.org/content/steam-release-sounds ("Steam release sounds", CC0) | steam hisses - Marker #1..#5.wav | mono, normalised, fade in/out (`smoke_hiss_<n>.wav`) |
| Sand and stone steps | https://opengameart.org/content/fantozzis-footsteps-grasssand-stone ("Fantozzi's Footsteps", CC0) | Fantozzi-SandL1..R3.ogg, Fantozzi-StoneL1..R3.ogg | copied as is (`steps/sand_*.ogg`, `steps/stone_*.ogg`) |
| Wood steps | https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud ("Different steps...", CC0) | wood01..03.ogg | copied as is (`steps/wood_*.ogg`) |

Not used: OpenGameArt "Gunshot Sounds" (sounds.zip). Its page says CC0 but the zip's own text file says CC-BY 3.0, so the licence is unclear.
The recordings are small-calibre (.22 and black powder), so rifles, sniper and launcher are pitched down; the real fix is a better recorded pack.
Reload, hit, hurt, pickup, buy, UI and the explosion are still made in code.
