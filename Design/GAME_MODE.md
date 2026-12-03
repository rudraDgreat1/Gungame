# GunGameOffline: game mode

Design notes only. No code yet.

## Free-for-all deathmatch

- Every player for themselves (1v1v1v1...), up to 8 players, one per character.
- A match timer is set before the match, from 5 to 15 minutes.
- When the timer runs out, the player with the most kills wins.
- **Ties:** if kills are tied, fewer deaths wins. If deaths are tied too, the player who dealt the most damage wins (damage from fire, explosions, vortexes and zaps counts).
- Players respawn after dying.

## Dash

- You spawn with **1 dash**, and you can never hold more than 1.
- After you use it, it comes back when you get a kill **or after 7 seconds**, whichever happens first.
- Dashes don't stack. A kill while you still have your dash gives nothing extra.
- Dying resets you to 1 dash when you respawn.
- Kills from fire, explosions, vortexes and zaps count for the refill, same as for the scoreboard.
- The dash goes in the **direction you're moving** (the keys you're holding, e.g. W = up), not toward the mouse. If you're standing still, it goes the way you're facing.
- Dash distance: **170 px**, over **0.12 s**. A dash can carry you through a portal edge like normal movement (still costs 10 HP).

## Map edges (portal)

- The edges are a simple portal: out the bottom, in at the top; out the right, in at the left, and the reverse. No rotation.
- Only players go through. Bullets stop at the edge like a wall.
- Every pass costs **10 HP**, but it can't kill you: it stops at 1 HP. It's there to punish abusing the portal, not to kill.
- Full details in WRAPAROUND.md.

## Movement and camera

- Player speed: **260 px/s**, so crossing the 1920 px map takes about 7.4 s. Lowered from 280 because fast players were too hard to hit.
- Camera view width: **1480 px** of the arena across the screen, centred on the player.
- These numbers come from Rudra's tests in the gun test range.

## Things this decides for the abilities

- **You lose your abilities when you die.** You respawn with the plain rifle, so a strong combo can't snowball forever.
- **Kills from effects count.** A kill from fire, an explosion, a vortex or a Shock Chain zap goes to the player who fired the bullet.
- **No self-damage** (already a rule), so you can't lose a point by blowing yourself up.
- **Respawn points stay away from the 5 pickup spots,** so nobody respawns straight onto a power-up.
- **Short spawn protection** (about 1.5 s, lost the moment you shoot), so fire patches, vortexes and long ricochets can't kill someone the instant they appear.
- **Shock Chain fits FFA well.** Its zap needs two enemies within 75 px of each other, which happens most when several players crowd a pickup.

## Open questions (to decide later)

- **Respawn delay:** suggest 3 s.
