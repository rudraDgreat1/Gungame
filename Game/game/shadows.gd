# Shadows: the 2.5D look. Every obstacle casts a soft shadow away from the
# moon (Moonlight in alley_arena.blend), as long as it is tall, plus a dark
# contact edge where it meets the ground. Players and pickups use SUN too.
class_name Shadows
extends Node2D

## Ground offset in px for each metre of height (moon direction, a bit shortened).
const SUN := Vector2(10.2, -17.9)
const LAYERS := 4             # soft edge: several shadows, short to long
const ALPHA := 0.16           # per layer
const CONTACT := 5.0          # px of contact shadow around each object

var _shadow: Array = []       # [layer] -> Array of PackedVector2Array
var _contact: Array = []


func setup(walls: Array, heights: Array) -> void:
	z_index = -9
	for k in LAYERS:
		_shadow.append([])
	for i in walls.size():
		var poly := PackedVector2Array(walls[i])
		var h: float = heights[i] if i < heights.size() else 1.2
		for k in LAYERS:
			var off := SUN * h * float(k + 1) / LAYERS
			var moved := PackedVector2Array()
			for v in poly:
				moved.append(v + off)
			var hull := Geometry2D.convex_hull(poly + moved)
			for piece in Geometry2D.clip_polygons(hull, poly):
				_shadow[k].append(piece)
		for grown in Geometry2D.offset_polygon(poly, CONTACT, Geometry2D.JOIN_ROUND):
			for piece in Geometry2D.clip_polygons(grown, poly):
				_contact.append(piece)
	queue_redraw()


## Where a round thing of this height drops its shadow.
static func offset_for(height_m: float) -> Vector2:
	return SUN * height_m


func _draw() -> void:
	for k in LAYERS:
		for piece in _shadow[k]:
			draw_colored_polygon(piece, Color(0, 0, 0, ALPHA))
	for piece in _contact:
		draw_colored_polygon(piece, Color(0, 0, 0, 0.22))
