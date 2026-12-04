# Where to change the numbers

Every setting is a `const` near the top of the file, with a comment saying what it does.
Change the number, save, press F5.

| File | What you can change |
|---|---|
| `game/tuning.gd` | **Main gameplay**: HP, speed, dash, fire rate, bullet speed, range, bounces, spread, ammo (mag/reserve), reload time, damage (body/limb/head), aim assist, ammo per kill, heal pack (`HEAL_TO`, `HEAL_BONUS`, `HEAL_PACK_LIFE`), edge-wrap HP cost, respawn time, spawn shield, camera zoom (`VIEW_WIDTH`) |
| `game/abilities.gd` | **Abilities**: pickup timing (first wave, every N s, how long they stay), how long you hold one, max held, and every ability's numbers (pierce count, splitter angle, seeker turn, shotgun pellets, frost slow, fire damage, gravity pull, big bore damage...) |
| `game/game.gd` | Characters (names, colours) and the match lengths you can pick (`MATCH_TIMES`) |
| `net/net.gd` | LAN port (7777), max players (8), join timeout |
| `game/car_lights.gd` | Hits to break a car, headlight beam length and width |
| `game/sfx.gd` | Volume of each sound (`VOLUME`), how far sounds are heard |
| `game/view.gd` | Tilted camera: angle constants and `GUN_LIFT` (bullet height). The angle must match the renders, so leave it unless you re-render |
| `game/pickup.gd` | Coin look: plate and coin size, spin speed (`SPIN_TIME`) |
| `game/player.gd` | Character drawing: `MODEL_SCALE` (size on screen) |
| `game/prefs.gd` | Player settings defaults (music 60%, sound effects 100%, blood on), how loud the music sits (`MUSIC_DB`). Each PC saves its own choices in `user://settings.cfg` |
| `assets/music/theme.ogg` | The background music. Replace it with any .ogg of the same name (it loops) |
