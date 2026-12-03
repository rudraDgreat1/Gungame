# GunGameOffline: health and damage

Design notes only. No code yet. All numbers are a starting point to tune by playtesting.

## Health

- Every player has **200 HP**.
- **No health regen.** The only way to heal is a heal pack.

## Heal packs

- When a player dies, they drop a heal pack where they died.
- Anyone can pick it up, including the killer.
- If you're **below 100 HP**, it heals you **up to 100 HP** (for example 30 HP becomes 100).
- If you're **at 100 HP or above**, it heals **+25 HP**.
- Health can't go over 200.
- The pack disappears after **7 s** if nobody takes it.
- Numbers are subject to change.

## The rifle (no abilities)

All 8 characters carry the same rifle with **identical stats**, so no character is stronger or weaker than another. Only pickups change the gun.

Top-down means you can't aim at a body part, so each hit rolls where it landed:

| Hit location | Chance | Damage |
|---|---|---|
| Body | 70% | 31 |
| Hands / feet | 25% | 25 |
| Head | 5% | 37 |

- Average hit: about **29.8** damage.
- Hits to kill: **7** about 80% of the time, **8** about 20% of the time (6 is very rare).
- Fire rate: **7.5 shots per second**. A perfect kill takes about **0.80 s** (7 hits) or **0.93 s** (8 hits).
- Bullet speed: **1600 px/s**.
- These are Rudra's final numbers from the gun test range.
- Spread: **0.75°** standing still, **8°** while moving. It blends between the two over about 0.15 s when you start or stop.
- Range: 800 px (see ABILITIES.md).

## Ammo

- **25 rounds** per magazine, plus **2 spare magazines** (50 rounds) in reserve. HUD shows **25 / 50**.
- That's 75 rounds in total, enough for about 3 kills per magazine if most shots land.
- **Max reserve is 50.** You can never carry more than 50 spare rounds (2 magazines), even when you pick up more. Anything over 50 is ignored.
- Picking up a **heal pack refills all ammo** (full magazine + 2 spares), as well as healing.
- You respawn with full ammo.
- Reload time: **1.4 s**.
- Each trigger pull uses 1 round, even with Twin Barrel (2 bullets) or Shotgun Burst (5 pellets).

## Damage with abilities

Every bullet still rolls body / hands-feet / head. The changes below multiply that rolled damage. Numbers in brackets are for a body hit (31).

| Ability | Damage change |
|---|---|
| Ricochet | Normal (31). Every bullet already bounces once; Ricochet lets it bounce without limit until 800 px. |
| Piercing | 1st player full (31), 2nd player 75% (23). |
| Splitter | Each of the 3 children does 50% (16). |
| Phantom Rounds | -30% for each wall passed (22 after 1 wall, 15 after 2). |
| Boomerang | Normal (31), on the way out and back. |
| Seeker | 85% (26), since it partly aims for you. |
| Long Shot | +10% per 200 px travelled, max +40% (34 / 37 / 40 / 43). |
| Twin Barrel | Each bullet 65% (20). Both hitting = 40. |
| Shotgun Burst | 5 pellets, 14 each (70 if all hit). 1.5 shots per second, 400 px range. About 3 point-blank blasts to kill. |
| Cluster Shot | Normal hit, plus a 15 damage blast to everyone else within 60 px. |
| Frost Rounds | Normal (31). The slow is the bonus. |
| Incendiary | Normal hit, plus a fire patch: 10 damage per second while standing in it, patch lasts 2 s. |
| Gravity Well | Normal (31). The pull is the bonus. |
| Big Bore | +60% (50 body, 40 hands/feet, 59 head). Fires 20% slower. About 5 hits to kill. |
| Shock Chain | Normal hit, plus a zap of 40% (12) to an enemy within 75 px. Fires 25% slower. |

When two abilities combine, their multipliers multiply. For example Big Bore + Piercing on the 2nd player: 31 x 1.6 x 0.75 = 37 on a body hit.

Explosions, fire, zaps and vortexes never roll for headshots, and they count toward "damage dealt" for the tiebreak.

## Gun visuals (so bullets are easy to see)

- **Muzzle flash:** a regular muzzle flash shape, tinted in the shooter's character colour so you can tell who's who. A short flash animation at the barrel tip on every shot, about 2 to 3 frames (around 0.05 s). Pick from 2 or 3 flash shapes at random so it doesn't look repetitive.
- **Bullet tracers:** every bullet draws a short glowing streak behind it, about 40 to 60 px long, fading toward the tail. The streak follows the bullet through bounces.
- **Tracer colour = character colour.** Each of the 8 characters has its own colour, and their tracers and muzzle flash use it, so you can tell who is shooting at you.
- **Maybe later, only if needed:** a small hint of the active ability on the tracer (for example a blue glow at the tip for Frost), kept on top of the character colour.
