# View: the tilted 2.5D camera (55 degrees off straight down).
# The game itself stays flat: positions, walls, bullets and the network all
# use ground pixels exactly as before. Only the picture is tilted:
#  - the camera squashes the ground vertically by K (see Match camera zoom),
#  - things that stand up (characters, coins, text) are drawn un-squashed
#    with UPRIGHT and lifted with lift(),
#  - the map, props and characters are pre-rendered in Blender from the same angle.
class_name View
extends RefCounted

const PITCH_DEG := 55.0       # must match tools/tilt_map.py and tilt_chars.py (PITCH)
const K := 0.5735764364       # cos(55): how much the ground is squashed
const H := 0.8191520443       # sin(55): how much height shows on screen
const UPRIGHT := Vector2(1.0, 1.0 / K)

## Bullets fly at gun height: drawn this many ground px higher, and the mouse
## aims at this height so the bullet passes under the cursor.
const GUN_LIFT := 73.0


## Ground-px offset (negative y) that shows something h world-px above the ground.
static func lift(h_px: float) -> float:
	return -h_px * H / K


## Same as lift() but for metres of map height (the map is 32 px per metre).
static func lift_m(h_m: float) -> float:
	return lift(h_m * 32.0)
