# Tuning: every gameplay number in one place.
# Values come from Design/GAME_MODE.md, DAMAGE.md and WRAPAROUND.md
# (Rudra's numbers from the gun test range).
class_name Tuning
extends RefCounted

# Arena
const ARENA := 1920.0
const VIEW_WIDTH := 1200.0          # px of arena across the screen (was 1480 before the 55° camera)

# Player
const MAX_HP := 200
const SPEED := 260.0                # px/s
const RADIUS := 20.0
const PORTAL_COST := 10             # HP per edge pass, never below 1
const RESPAWN_TIME := 3.0
const SPAWN_SHIELD := 1.5           # seconds, ends early when you shoot

# Heal pack: dropped where a player dies (DAMAGE.md). Below HEAL_TO HP it heals
# you up to HEAL_TO, at or above it gives +HEAL_BONUS (never over MAX_HP).
# It also refills all your ammo. Gone after HEAL_PACK_LIFE s if nobody takes it.
const HEAL_TO := 100
const HEAL_BONUS := 25
const HEAL_PACK_LIFE := 7.0
const HEAL_PACK_RADIUS := 24.0

# Dash: up to DASH_MAX charges, you spawn full, a kill gives one back.
const DASH_MAX := 2
const DASH_DISTANCE := 170.0
const DASH_TIME := 0.12
# GAME_MODE.md also mentions a 7 s refill. The UI notes say kill only.
# Set this to 7.0 to turn the timed refill on (one charge each time); 0 means kill only.
const DASH_REFILL_TIME := 0.0

# Rifle
const FIRE_RATE := 15.0             # shots per second (was 7.5; doubled, damage halved)
const BULLET_SPEED := 1600.0
const RANGE := 800.0
const BOUNCES := 1                  # every bullet bounces once
const SPREAD_STILL := 0.75          # degrees
const SPREAD_MOVING := 5.0         # was 8: too many misses on the run
const SPREAD_BLEND := 0.15          # seconds to blend between the two
const MAG := 50                     # was 25: doubled with the fire rate
const RESERVE := 100                # 2 spare magazines, never more (was 50)
const RELOAD_TIME := 1.4
const MUZZLE := 70.0                # barrel tip distance from the centre (character model)
const KILL_AMMO := 50               # a kill gives back one spare magazine (still never above RESERVE)

# Aim assist: a shot fired within this many degrees of an enemy (that you can
# see, in range) goes straight at them, leading them if they move. 0 = off.
const AIM_ASSIST_DEG := 5.0

# Damage roll per hit (top-down, so the hit spot is random)
const DMG_BODY := 20                # 70%   (10 body hits kill; was 40 at half the fire rate)
const DMG_LIMB := 16                # 25%   (was 32)
const DMG_HEAD := 25                # 5%    (was 50)


static func roll_damage() -> int:
	var r := randf()
	if r < 0.70:
		return DMG_BODY
	if r < 0.95:
		return DMG_LIMB
	return DMG_HEAD
