# Abilities: the 15 gun pickups from Design/ABILITIES.md.
# A player's held abilities are a bitmask (bit i = LIST[i]) that travels
# with every shot, so all PCs simulate the same bullet.
class_name Abilities
extends RefCounted

enum { RICOCHET, PIERCING, SPLITTER, PHANTOM, BOOMERANG, SEEKER, LONG_SHOT, TWIN,
	SHOTGUN, CLUSTER, FROST, INCENDIARY, GRAVITY, BIG_BORE, SHOCK }

const LIST := [
	{"key": "ricochet", "name": "Ricochet", "color": Color("#4CC9F0")},
	{"key": "piercing", "name": "Piercing", "color": Color("#FF5D8F")},
	{"key": "splitter", "name": "Splitter", "color": Color("#FFB703")},
	{"key": "phantom", "name": "Phantom Rounds", "color": Color("#B8A6FF")},
	{"key": "boomerang", "name": "Boomerang", "color": Color("#FB8500")},
	{"key": "seeker", "name": "Seeker", "color": Color("#FF4D4D")},
	{"key": "long_shot", "name": "Long Shot", "color": Color("#8ECAE6")},
	{"key": "twin_barrel", "name": "Twin Barrel", "color": Color("#E9C46A")},
	{"key": "shotgun", "name": "Shotgun Burst", "color": Color("#F4A261")},
	{"key": "cluster", "name": "Cluster Shot", "color": Color("#E76F51")},
	{"key": "frost", "name": "Frost Rounds", "color": Color("#A8E6FF")},
	{"key": "incendiary", "name": "Incendiary", "color": Color("#FF6B35")},
	{"key": "gravity", "name": "Gravity Well", "color": Color("#9D4EDD")},
	{"key": "big_bore", "name": "Big Bore", "color": Color("#E63946")},
	{"key": "shock", "name": "Shock Chain", "color": Color("#FFE066")},
]

# Pickups
const SPOTS := [Vector2(960, 960), Vector2(480, 480), Vector2(1380, 530), Vector2(480, 1440), Vector2(1450, 1490)]
const FIRST_WAVE := 10.0       # seconds after GO
const WAVE_EVERY := 20.0       # a new wave appears every 20 s ...
const PICKUP_LIFE := 0.0       # ... and each pickup stays until someone takes it or the
                               # next wave replaces it (set > 0 to make them vanish after that many s)
const PICKUP_RADIUS := 26.0
const HOLD_TIME := 20.0        # each ability lasts 20 s (0 = keep it until you die)
const MAX_HELD := 2

# Effect numbers (starting points, tune by playtesting)
const PIERCE_COUNT := 2
const SPLIT_ANGLE := 25.0      # degrees either side
const SPLIT_DAMAGE := 0.5
const PHANTOM_WALL_LOSS := 0.7 # x damage for each wall passed
const BOOMERANG_TURN_AT := 300.0
const BOOMERANG_TURN := 14.0   # rad/s
const SEEK_TURN := 6.0         # rad/s
const SEEK_RANGE := 520.0
const LONG_SHOT_STEP := 200.0  # +10% per 200 px, max +40%
const TWIN_GAP := 9.0
const SHOTGUN_PELLETS := 5
const SHOTGUN_CONE := 14.0     # degrees either side
const SHOTGUN_RANGE := 400.0
const SHOTGUN_DAMAGE := 0.55
const CLUSTER_RADIUS := 70.0
const CLUSTER_DAMAGE := 11     # was 22: halved with the gun (twice as many shots now)
const FROST_SLOW := 0.4
const FROST_TIME := 2.0
const FIRE_RADIUS := 46.0
const FIRE_TIME := 3.0
const FIRE_TICK := 0.5
const FIRE_DAMAGE := 4         # per tick (was 7: twice as many fire patches now)
const VORTEX_RADIUS := 130.0
const VORTEX_TIME := 1.0
const VORTEX_PULL := 330.0     # px/s at the centre
const BIG_BORE_DAMAGE := 1.6
const BIG_BORE_SPEED := 0.75
const SHOCK_RANGE := 75.0      # edge to edge
const SHOCK_DAMAGE := 0.4
const MAX_BULLETS := 40        # per player, so stacked combos can't lag

static var _icons := {}


static func has(mask: int, a: int) -> bool:
	return mask & (1 << a) != 0


static func icon(a: int) -> Texture2D:
	if not _icons.has(a):
		_icons[a] = load("res://assets/abilities/%s.png" % LIST[a].key)
	return _icons[a]


static func color(a: int) -> Color:
	return LIST[a].color


## Shots per second multiplier for the abilities in mask.
static func fire_rate_mult(mask: int) -> float:
	var m := 1.0
	if has(mask, SHOTGUN):
		m *= 0.45
	if has(mask, BIG_BORE):
		m *= 0.8
	if has(mask, SHOCK):
		m *= 0.75
	return m
