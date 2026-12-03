# Tuning: every gameplay number in one place.
# Values come from Design/GAME_MODE.md, DAMAGE.md and WRAPAROUND.md
# (Rudra's numbers from the gun test range).
class_name Tuning
extends RefCounted

# Arena
const ARENA := 1920.0
const VIEW_WIDTH := 1480.0          # px of arena across the screen

# Player
const MAX_HP := 200
const SPEED := 260.0                # px/s
const RADIUS := 20.0
const PORTAL_COST := 10             # HP per edge pass, never below 1
const RESPAWN_TIME := 3.0
const SPAWN_SHIELD := 1.5           # seconds, ends early when you shoot

# Dash: 1 charge, refilled by a kill (never stacks).
const DASH_DISTANCE := 170.0
const DASH_TIME := 0.12
# GAME_MODE.md also mentions a 7 s refill. The UI notes say kill only.
# Set this to 7.0 to turn the timed refill on; 0 means kill only.
const DASH_REFILL_TIME := 0.0

# Rifle
const FIRE_RATE := 7.5              # shots per second
const BULLET_SPEED := 1600.0
const RANGE := 800.0
const BOUNCES := 1                  # every bullet bounces once
const SPREAD_STILL := 0.75          # degrees
const SPREAD_MOVING := 8.0
const SPREAD_BLEND := 0.15          # seconds to blend between the two
const MAG := 25
const RESERVE := 50                 # 2 spare magazines, never more
const RELOAD_TIME := 1.4
const MUZZLE := 70.0                # barrel tip distance from the centre (character model)

# Damage roll per hit (top-down, so the hit spot is random)
const DMG_BODY := 31                # 70%
const DMG_LIMB := 25                # 25%
const DMG_HEAD := 37                # 5%


static func roll_damage() -> int:
	var r := randf()
	if r < 0.70:
		return DMG_BODY
	if r < 0.95:
		return DMG_LIMB
	return DMG_HEAD
