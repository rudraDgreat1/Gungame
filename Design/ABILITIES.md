# GunGameOffline: gun pickup abilities

Design notes only. No code yet.

## Pickup spawns

- **Where:** 5 spots. The centre of the arena, plus the middle of each of the 4 diagonal lanes (the clear X lanes that run corner to corner). These are the blue marks on Rudra's Blender screenshot.
  - Rough positions in Blender units (arena is -12 to 12): centre (0, 0), and about (-5, 5), (5, 5), (-5, -5), (5, -5). Nudge each one in Blender so it sits in open space on its lane.
- **When:** pickups appear every 20 seconds and stay for 5 seconds. If nobody grabs one in those 5 seconds it disappears. Then there is a 15 second gap before the next wave.
- **What:** each spot rolls a random ability from the list below.
- **Holding:** a player can hold 2 abilities at once, and they combine. Each lasts 20 seconds. Picking up a third replaces the oldest one.
- **Ricochet and Phantom Rounds can't be held together.** Picking up one removes the other.

## Base bounce (every bullet)

- Every bullet bounces **once** off a wall or a map edge, even with no abilities. After that it stops at the next wall.
- The **Ricochet** pickup removes the bounce limit: the bullet keeps bouncing until it has travelled its full 800 px, then stops.
- Phantom Rounds replaces the bounce: those bullets pass through walls instead.
- Map edges count as walls for bouncing. Bullets never go through the edges.

## Bullet range

Every bullet disappears after travelling **800 px** (10 Blender units, a bit less than half the map), with or without abilities. Bounces count toward that distance. Shotgun pellets stop sooner, at 400 px.

The numbers are a starting point to tune by playtesting.

## The 15 abilities

| # | Name | What it does |
|---|------|--------------|
| 1 | Ricochet | Bullets keep bouncing off walls and edges, with no limit, until they've travelled 800 px. |
| 2 | Piercing | Bullets go through up to 2 players. They still stop at walls. |
| 3 | Splitter | When a bullet hits a wall, it splits into 3 weaker bullets fanned out from the bounce angle. |
| 4 | Phantom Rounds | Bullets pass through walls, losing 30% damage for each wall. |
| 5 | Boomerang | Bullets curve back to the shooter after about 1.5 s and hit anything on the way back. |
| 6 | Seeker | After a bounce, bullets gently home in on the nearest enemy. |
| 7 | Long Shot | Bullets get +10% damage for every 200 px they travel, up to +40% (at 800 px). Rewards long-range fights. Replaces Wrap Runner. |
| 8 | Twin Barrel | Fires 2 parallel bullets. |
| 9 | Shotgun Burst | 5 bullets in a cone, short range, slower fire. |
| 10 | Cluster Shot | Bullets explode in a small area when they hit a player or when they die on a wall. |
| 11 | Frost Rounds | Players who are hit are slowed by 40% for 2 s. |
| 12 | Incendiary | Bullets leave a short fire patch where they land or hit. |
| 13 | Gravity Well | Bullets leave a small vortex for 1 s that pulls nearby players and enemy bullets toward it. |
| 14 | Big Bore | Bullets are twice as big and do +60% damage, but fly 25% slower and the gun fires 20% slower. Easier to hit with, easier to dodge. |
| 15 | Shock Chain | When a bullet hits a player, a zap jumps to another enemy standing within 75 px of them (measured edge to edge) for 40% of the damage. Once per bullet. The gun fires 25% slower while you hold it, so it can't be spammed. |

Cut: Rapid Fire, Rail Shot, Sticky Mine, Vampire Rounds, Echo Shot.

## Rules that make every pair work

Think of each ability as a tag on the bullet. They act at different moments, so most of them never fight:

- **Gun** (how many bullets come out): Twin Barrel, Shotgun Burst
- **Flight** (how the bullet moves): Boomerang, Seeker, Long Shot
- **Wall** (what happens at a wall): Ricochet, Phantom Rounds, Splitter
- **Hit** (what happens at a player or when the bullet dies): Piercing, Cluster Shot, Frost Rounds, Incendiary, Gravity Well, Shock Chain
- **Body** (the bullet itself): Big Bore

General rules:

1. Bullets made by Splitter keep every other ability the parent had, but they can't split again.
2. Hit effects (explosion, frost, fire, vortex) trigger when the bullet hits a player and when it finally dies. They don't trigger on a bounce.
3. Shotgun with a "leave something behind" effect (fire, vortex) leaves one per shot, not one per pellet. Explosions from pellets are smaller.
4. No self-damage. Your own explosions, fire and vortexes don't hurt or pull you.
5. Range: every bullet, including split children and the return trip of a Boomerang, stops after 800 px of total travel. Split children carry on from the distance their parent already travelled.
6. Safety cap: at most about 40 bullets alive per player, so stacked combos can't lag the game.

## All 105 pairs

**Ricochet +**
- Piercing: bounces off walls, goes through players.
- Splitter: on the first bounce only, the bullet bounces and also throws off 2 side bullets.
- Phantom Rounds: can't be held together. Picking up one removes the other.
- Boomerang: bounces while flying and still curves home.
- Seeker: re-aims at the nearest enemy after every bounce. Great for blind bank shots.
- Long Shot: bank shots travel further, so they hit harder.
- Twin Barrel / Shotgun Burst: every bullet or pellet bounces.
- Cluster Shot: explodes on a player or when the bullet runs out of range, not on each bounce.
- Frost / Incendiary / Gravity Well: the effect lands where the bullet finally stops or hits.

**Piercing +**
- Splitter: splits at walls, children pierce players.
- Phantom Rounds: passes through walls and players. Still dies after 2 players.
- Boomerang: can hit players on the way out and on the way back.
- Seeker: after going through someone, it seeks the next nearest enemy, never the same one.
- Long Shot, Twin Barrel, Shotgun Burst: work as normal.
- Cluster Shot: explodes on each player it goes through.
- Frost / Incendiary: applies to every player it goes through.
- Gravity Well: one vortex per bullet, at the first player hit.

**Splitter +**
- Phantom Rounds: splits as it passes through a wall, children fan out on the far side.
- Boomerang: the children curve back too.
- Seeker: the children seek. Very strong, so they turn more slowly.
- Long Shot: children keep counting from the parent's distance.
- Twin Barrel: both bullets split.
- Shotgun Burst: only the middle pellet splits, to keep the bullet count sane.
- Cluster Shot: the parent explodes at the wall, children explode smaller.
- Frost / Incendiary: children carry it.
- Gravity Well: the vortex forms at the split point and the children fly out of it.

**Phantom Rounds +**
- Boomerang: comes back through walls.
- Seeker: starts seeking after it passes its first wall.
- Long Shot: the distance bonus can win back the damage lost to walls.
- Twin Barrel / Shotgun Burst: every bullet phases.
- Cluster Shot: explodes on players only, since it doesn't stop at walls.
- Frost / Incendiary / Gravity Well: work as normal on hit.

**Boomerang +**
- Seeker: the two clash. Rule: it seeks enemies on the way out, then flies back to you after 1.5 s.
- Long Shot: the return trip counts too, so it hits hardest on the way back.
- Twin Barrel / Shotgun Burst: all bullets curve back.
- Cluster Shot: explodes when it hits someone. If it reaches you, it just vanishes.
- Frost / Incendiary / Gravity Well: work as normal on hit.

**Seeker +**
- Long Shot: works as normal. Seeking curves add distance, so a bit more damage.
- Twin Barrel: both bullets seek.
- Shotgun Burst: pellets turn slowly, so they curve in without all landing on one player.
- Cluster Shot / Frost / Incendiary: work as normal on hit.
- Gravity Well: your own vortex doesn't pull your seekers off course.

**Long Shot +**
- Twin Barrel: every bullet earns its own bonus.
- Shotgun Burst: pellets stop at 400 px, so they top out at +20%.
- Cluster Shot: bigger explosion the further it flew.
- Frost: longer slow the further it flew.
- Incendiary: bigger fire patch the further it flew.
- Gravity Well: stronger pull the further it flew.

**Twin Barrel +**
- Shotgun Burst: the two would be too strong as 10 pellets. Rule: one wider cone of 7 pellets.
- Cluster Shot / Frost / Incendiary / Gravity Well: each bullet carries it.

**Shotgun Burst +**
- Cluster Shot: each pellet pops in a small explosion.
- Frost: slows anyone hit by any pellet (no extra stacking).
- Incendiary: one fire patch per shot.
- Gravity Well: one vortex per shot.

**Cluster Shot +**
- Frost: the explosion slows everyone in it.
- Incendiary: the explosion leaves a ring of fire.
- Gravity Well: the vortex pulls players in, then explodes.

**Frost Rounds +**
- Incendiary: both apply. Players are slowed and burning.
- Gravity Well: slowed players can't escape the pull.

**Incendiary + Gravity Well**: the vortex drags players into the fire.

**Big Bore +**
- Ricochet: big, slow bank shots. Easy to read, painful to take.
- Piercing: a big slug that goes through 2 players.
- Splitter: the parent is big, the 3 children are normal size.
- Phantom Rounds: still loses 30% per wall, but starts from a bigger number.
- Boomerang: a slow, heavy boomerang. Good for area denial.
- Seeker: turns more slowly than a normal seeker.
- Long Shot: the distance bonus stacks on top of the +60%.
- Twin Barrel: two big bullets side by side.
- Shotgun Burst: 5 big pellets, still 400 px range.
- Cluster Shot / Incendiary / Gravity Well: bigger blast, patch or vortex.
- Frost Rounds: works as normal.
- Shock Chain: the zap is 40% of the bigger hit, so it hurts more.

**Shock Chain +**
- Ricochet / Phantom Rounds / Boomerang / Seeker: zaps when the bullet finally hits someone.
- Piercing: zaps from each player it goes through, but never zaps the same player twice.
- Splitter: each child can zap.
- Long Shot: the distance bonus boosts the zap too.
- Twin Barrel: each bullet can zap.
- Shotgun Burst: at most one zap per shot, so a point-blank blast doesn't chain 5 times.
- Cluster Shot: only the direct hit zaps, not the explosion.
- Frost Rounds: the zapped player is slowed too.
- Incendiary: the fire stays where the bullet hit. The zap doesn't start a second fire.
- Gravity Well: the vortex pulls enemies together, which sets up the chain.

Every pair works except Ricochet + Phantom, which can't be held together. Three pairs need a tie-break rule: Boomerang + Seeker, Twin Barrel + Shotgun, and Splitter + Shotgun.
