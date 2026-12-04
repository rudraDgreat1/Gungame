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

## Make the .exe
The ready-made game is in `GunGame\Build`: double-click `MAKE_EXE.bat` once and it joins the
pieces into `GunGame.exe` (one file, about 130 MB, nothing else needed). Copy that file to the
other PC. To export again after changes: Project > Export > Windows > Export Project. The first
time, Godot asks for export templates: Editor > Manage Export Templates > Download and Install.
The `Build` folder is ignored by git, so the big .exe never gets committed.

## Where things are
- `net/net.gd`: how players connect (LAN now; swap this file for Steam later)
- `game/game.gd`: lobby, character select, match start/end
- `game/tuning.gd`: every gameplay number (HP, speed, damage, ammo, dash...)
- `game/player.gd`, `game/bullet.gd`, `game/hud.gd`, `scenes/match.gd`: the match
- `scenes/*.gd`: the screens (menu, join, waiting room, character select, results)
- `data/alley_map.gd`: wall shapes and spawn points, generated from `alley_arena.blend`
- `game/view.gd`: the tilted 2.5D camera (55 degrees). The game logic is still flat; only the picture is tilted
- `data/tilt_map.gd`, `assets/map/tilt/`: the map and its tall props rendered from the tilted camera
- `assets/chars/tilt/`: character sheets, 16 aim directions x (8 walk frames + idle)
- `game/prefs.gd`: this PC's settings (music, sound effects, blood, fullscreen) and the background music
- `game/hud.gd`: in-game HUD, including the match timer and the Esc menu (back to game, settings, quit = forfeit)
- `tests/autotest.gd`: automatic two-copy test used during development

## Credits
Some ability icons come from game-icons.net (CC BY 3.0). See `CREDITS.md`.
