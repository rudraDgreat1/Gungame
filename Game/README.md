# GunGame (Godot 4.7)

Open this folder in Godot 4.7 (Project Manager > Import > pick `project.godot`).
Press F5 to play.

## Test on one PC (two copies)
Debug menu > Customize Run Instances > tick Enable Multiple Instances > set 2 > OK.
Press F5: two windows open. Host in one, and type the code shown into Join in the other.

## Test on two PCs
Both PCs on the same Wi-Fi / router. One presses Host Lobby, the other types the 6-letter code.
The first time you host, Windows asks to let Godot through the firewall: click Allow
(tick Private networks).

## Where things are
- `net/net.gd`: how players connect (LAN now; swap this file for Steam later)
- `game/game.gd`: lobby, character select, match start/end
- `game/tuning.gd`: every gameplay number (HP, speed, damage, ammo, dash...)
- `game/player.gd`, `game/bullet.gd`, `game/hud.gd`, `scenes/match.gd`: the match
- `scenes/*.gd`: the screens (menu, join, waiting room, character select, results)
- `data/alley_map.gd`: wall shapes and spawn points, generated from `alley_arena.blend`
- `tests/autotest.gd`: automatic two-copy test used during development

## Credits
Some ability icons come from game-icons.net (CC BY 3.0). See `CREDITS.md`.
