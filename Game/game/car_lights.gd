# CarLights: the headlights of one parked car. Bright beams until the car has
# been shot HITS_TO_BREAK times, then they flicker and go dark for the rest of the match.
class_name CarLights
extends Node2D

const HITS_TO_BREAK := 8
const BEAM_LENGTH := 300.0
const BEAM_SPREAD := deg_to_rad(20.0)   # half-angle of each cone
const WARM := Color(1.0, 0.93, 0.75)
const LAMP_HEIGHT := 0.7     # metres

var lamps: Array = []       # Vector2 positions (world)
var dir := Vector2.RIGHT
var on := true
var _flicker := 0.0         # > 0 while breaking
var _sparks: Array = []     # [pos, vel, life]
var _needs_final_draw := false


func setup(data: Dictionary) -> void:
	lamps = data.lights
	dir = data.dir
	z_index = 3
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat


func break_lights() -> void:
	if not on:
		return
	on = false
	_flicker = 0.6
	_needs_final_draw = true
	for p in lamps:
		for i in 10:
			var v := dir.rotated(randf_range(-1.2, 1.2)) * randf_range(80, 260)
			_sparks.append([p, v, randf_range(0.25, 0.5)])


func _process(delta: float) -> void:
	if _flicker > 0.0:
		_flicker -= delta
	for s in _sparks:
		s[0] += s[1] * delta
		s[1] *= 0.9
		s[2] -= delta
	_sparks = _sparks.filter(func(s): return s[2] > 0.0)
	if _flicker > 0.0 or not _sparks.is_empty() or _needs_final_draw:
		_needs_final_draw = _flicker > 0.0 or not _sparks.is_empty()
		queue_redraw()


func _draw() -> void:
	var lit := on
	if _flicker > 0.0:
		lit = randf() < 0.45   # stutter on and off while breaking
	for p in lamps:
		var lamp: Vector2 = p + Vector2(0, View.lift_m(LAMP_HEIGHT))   # 2.5D: the lamp sits up on the car
		if lit:
			_beam(p)
			draw_circle(lamp, 16.0, Color(WARM, 0.35))
			draw_circle(lamp, 7.0, Color(1, 1, 1, 0.95))
		else:
			draw_circle(lamp, 4.0, Color(0.35, 0.3, 0.25, 0.4))
	for s in _sparks:
		draw_circle(s[0], 2.0, Color(1.0, 0.8, 0.4, s[2] * 2.0))


func _beam(p: Vector2) -> void:
	# A fan of triangles, bright at the lamp and fading to nothing at the far end.
	var steps := 10
	var base := dir.angle()
	for i in steps:
		var a0 := base - BEAM_SPREAD + 2.0 * BEAM_SPREAD * i / steps
		var a1 := base - BEAM_SPREAD + 2.0 * BEAM_SPREAD * (i + 1) / steps
		var edge := 1.0 - absf((i + 0.5) / steps * 2.0 - 1.0)   # brighter in the middle
		var pts := PackedVector2Array([p, p + Vector2.from_angle(a0) * BEAM_LENGTH, p + Vector2.from_angle(a1) * BEAM_LENGTH])
		var cols := PackedColorArray([Color(WARM, 0.30 * (0.5 + edge * 0.5)), Color(WARM, 0.0), Color(WARM, 0.0)])
		draw_polygon(pts, cols)
