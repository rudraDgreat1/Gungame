# Blood: a little splatter when a player takes damage. Drops fly out at body
# height away from the shot, fall, and leave small stains on the ground that
# fade after a few seconds. Purely visual, runs on every peer.
class_name Blood
extends Node2D

const DROPS := 12
const GRAVITY := 900.0        # px/s^2 (height)
const STAIN_TIME := 6.0       # seconds a stain stays before fading out
const FADE := 1.5
const COLOR := Color(0.55, 0.03, 0.04)

var _drops: Array = []        # [pos, vel, z, vz, size]
var _stains: Array = []       # [pos, radius, age]
var _mist := 0.0
var _dir := Vector2.RIGHT
var _air: Node2D              # drops in the air are drawn above players


func setup(at: Vector2, dir: Vector2, amount: float) -> void:
	position = at
	_dir = dir.normalized() if dir.length() > 0.1 else Vector2.RIGHT.rotated(randf() * TAU)
	z_index = -8                # stains lie on the ground, under everyone
	_air = Node2D.new()
	_air.z_as_relative = false
	_air.z_index = 6
	_air.draw.connect(_draw_air)
	add_child(_air)
	var n := int(DROPS * clampf(amount, 0.5, 1.6))
	for i in n:
		var v := _dir.rotated(randf_range(-0.7, 0.7)) * randf_range(90.0, 320.0)
		_drops.append([Vector2.ZERO, v, 34.0 + randf() * 14.0, randf_range(-60.0, 160.0), randf_range(1.6, 3.4)])
	_mist = 1.0


func _process(delta: float) -> void:
	_mist = maxf(0.0, _mist - delta * 6.0)
	for d in _drops:
		d[0] += d[1] * delta
		d[1] *= 0.985
		d[3] -= GRAVITY * delta
		d[2] += d[3] * delta
		if d[2] <= 0.0:
			_stains.append([d[0], d[4] * randf_range(1.4, 2.6), 0.0])
	_drops = _drops.filter(func(d): return d[2] > 0.0)
	for s in _stains:
		s[2] += delta
	if _drops.is_empty() and not _stains.is_empty() and _stains.all(func(s): return s[2] > STAIN_TIME + FADE):
		queue_free()
	queue_redraw()
	_air.queue_redraw()


func _draw() -> void:
	for s in _stains:
		var a := 1.0 - clampf((s[2] - STAIN_TIME) / FADE, 0.0, 1.0)
		draw_circle(s[0], s[1], Color(COLOR.darkened(0.25), 0.85 * a))


func _draw_air() -> void:
	var up := View.lift(36.0)
	if _mist > 0.0:
		_air.draw_set_transform(Vector2(0, up), 0.0, View.UPRIGHT)
		_air.draw_circle(_dir * (10.0 * (1.0 - _mist)), 14.0 * (1.4 - _mist), Color(COLOR.lightened(0.15), 0.45 * _mist))
		_air.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for d in _drops:
		_air.draw_circle(d[0] + Vector2(0, View.lift(d[2])), d[4], COLOR)
