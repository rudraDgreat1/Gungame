# Bullet: moves in straight lines, bounces off walls and the arena edge
# (once for the plain rifle), and stops after RANGE px.
# Abilities (see abilities.gd) change how it flies and what it does on a hit.
# Every PC simulates every bullet so they look the same everywhere.
# Only the host's copy deals damage.
class_name Bullet
extends Node2D

const A = preload("res://game/abilities.gd")
const TRAIL := 50.0       # tracer length in px

var shooter := 0
var color := Color.WHITE
var dir := Vector2.RIGHT
var travelled := 0.0
var bounces_left := Tuning.BOUNCES
var deals_damage := false
var match_node: Node
var dead := false

# abilities
var mask := 0
var group := {}           # shared by every bullet of one trigger pull
var max_range := Tuning.RANGE
var speed := Tuning.BULLET_SPEED
var dmg_mult := 1.0
var hit_extra := 3.0      # added to the player radius for hits
var pellet := false
var can_split := true
var pierce_left := 0
var hit_ids: Array = []   # players this bullet already went through
var seeking := false
var returning := false
var walls_passed: Array[RID] = []
var _width := 3.0

var _points: Array[Vector2] = []   # recent path, newest last (for the tracer)
var _fade := 0.0


func setup(id: int, origin: Vector2, angle: float, col: Color, m: Node, host_copy: bool,
		abil := 0, grp := {}, is_pellet := false) -> void:
	shooter = id
	position = Vector2.ZERO
	dir = Vector2.RIGHT.rotated(angle)
	color = col
	match_node = m
	deals_damage = host_copy
	_points = [origin]
	z_index = 4
	mask = abil
	group = grp
	pellet = is_pellet
	if pellet:
		max_range = A.SHOTGUN_RANGE
		dmg_mult = A.SHOTGUN_DAMAGE
	if _has(A.RICOCHET):
		bounces_left = 1_000_000
	if _has(A.PIERCING):
		pierce_left = A.PIERCE_COUNT
	if _has(A.BIG_BORE):
		dmg_mult *= A.BIG_BORE_DAMAGE
		speed *= A.BIG_BORE_SPEED
		hit_extra += 6.0
		_width = 6.0


## A copy of this bullet that starts here, for Splitter.
func make_child(angle: float) -> Bullet:
	var b := Bullet.new()
	b.setup(shooter, head(), angle, color, match_node, deals_damage, mask, group, pellet)
	b.travelled = travelled
	b.max_range = max_range
	b.dmg_mult = dmg_mult
	b.can_split = false
	b.bounces_left = bounces_left
	b.seeking = seeking
	b.returning = returning
	b.walls_passed = walls_passed.duplicate()
	b.hit_extra = 3.0       # Big Bore: children are normal size
	b._width = 3.0
	return b


func head() -> Vector2:
	return _points[-1]


func _has(a: int) -> bool:
	return mask & (1 << a) != 0


func _physics_process(delta: float) -> void:
	if dead:
		_fade -= delta
		if _fade <= 0.0:
			queue_free()
		queue_redraw()
		return
	_steer(delta)
	var step := speed * delta
	step = min(step, max_range - travelled)
	var pos := head()
	var space := get_world_2d().direct_space_state
	var guard := 0
	while step > 0.01 and not dead and guard < 6:
		guard += 1
		var to := pos + dir * step
		# nearest of: wall, arena edge, player
		var hit_t := 1.0
		var hit_normal := Vector2.ZERO
		var hit_car := -1
		var hit_rid := RID()
		var q := PhysicsRayQueryParameters2D.create(pos, to, 1, walls_passed)
		var r := space.intersect_ray(q)
		if not r.is_empty():
			hit_t = pos.distance_to(r.position) / step
			hit_normal = r.normal
			hit_rid = r.rid
			if r.collider and r.collider.has_meta("car"):
				hit_car = r.collider.get_meta("car")
		var is_edge := false
		var et := _edge_hit(pos, to)
		if et.t < hit_t:
			hit_t = et.t
			hit_normal = et.normal
			hit_car = -1
			is_edge = true
		var victim := 0
		var pt := match_node.bullet_player_hit(pos, to, shooter, hit_extra, hit_ids) as Dictionary
		if not pt.is_empty() and pt.t <= hit_t:
			hit_t = pt.t
			victim = pt.id
		var end := pos.lerp(to, hit_t)
		travelled += step * hit_t
		pos = end
		_points.append(pos)
		if victim != 0:
			_hit_player(victim, pos)
			if pierce_left > 0:
				pierce_left -= 1
				hit_ids.append(victim)
				step *= (1.0 - hit_t)
				continue
			_die(true)
			break
		if hit_car >= 0 and deals_damage:
			match_node.host_car_hit(hit_car)
		if hit_t < 1.0:
			var rest := step * (1.0 - hit_t)
			if _has(A.PHANTOM) and not is_edge:
				# pass through the wall, weaker for it
				walls_passed.append(hit_rid)
				dmg_mult *= A.PHANTOM_WALL_LOSS
				if _has(A.SEEKER):
					seeking = true
				if _has(A.SPLITTER) and can_split:
					_split(dir)
				step = rest
				continue
			if bounces_left <= 0 and not (_has(A.SPLITTER) and can_split):
				_die(false)
				break
			bounces_left -= 1
			dir = dir.bounce(hit_normal).normalized()
			pos += hit_normal * 0.5   # step off the wall
			_points.append(pos)
			if _has(A.SEEKER):
				seeking = true
			if _has(A.SPLITTER) and can_split:
				_split(dir)
			step = rest
		else:
			step = 0.0
	if not dead and travelled >= max_range - 0.01:
		_die(false)
	_trim_trail()
	queue_redraw()


## Seeker, Boomerang and other players' Gravity Wells bend the path.
func _steer(delta: float) -> void:
	var pos := head()
	if _has(A.BOOMERANG) and not returning and travelled >= A.BOOMERANG_TURN_AT:
		returning = true
		seeking = false   # Boomerang + Seeker: seek on the way out, then come home
	if returning:
		var home: Player = match_node.players.get(shooter)
		if home and home.alive:
			if pos.distance_to(home.position) < Tuning.RADIUS + 6.0:
				_die(false, false)   # caught it: just vanish
				return
			_turn_toward(home.position - pos, A.BOOMERANG_TURN * delta)
	elif seeking:
		var target := _nearest_enemy(pos)
		if target != Vector2.INF:
			var rate := A.SEEK_TURN
			if _has(A.BIG_BORE) or not can_split or pellet:
				rate *= 0.6
			_turn_toward(target - pos, rate * delta)
	for v in match_node.vortexes():
		var fx: AreaFx = v
		if fx.owner_id == shooter:
			continue
		var d := fx.position - pos
		if d.length() < fx.radius:
			_turn_toward(d, 5.0 * delta)


func _turn_toward(v: Vector2, max_turn: float) -> void:
	var diff := wrapf(v.angle() - dir.angle(), -PI, PI)
	dir = dir.rotated(clampf(diff, -max_turn, max_turn))


func _nearest_enemy(pos: Vector2) -> Vector2:
	var best := Vector2.INF
	var best_d := A.SEEK_RANGE
	for id in match_node.players:
		var p: Player = match_node.players[id]
		if id == shooter or not p.alive or hit_ids.has(id):
			continue
		var d := pos.distance_to(p.position)
		if d < best_d:
			best_d = d
			best = p.position
	return best


func _split(new_dir: Vector2) -> void:
	can_split = false
	dmg_mult *= A.SPLIT_DAMAGE
	# Shotgun + Splitter: only the middle pellet splits.
	if pellet and not group.get("split_ok", true):
		return
	group["split_ok"] = false
	for s in [-1.0, 1.0]:
		if match_node.bullet_count(shooter) >= A.MAX_BULLETS:
			return
		var c := make_child(new_dir.angle() + deg_to_rad(A.SPLIT_ANGLE) * s)
		match_node.bullets.add_child(c)


func _hit_player(victim: int, pos: Vector2) -> void:
	if not deals_damage:
		return
	var mult := dmg_mult
	if _has(A.LONG_SHOT):
		mult *= 1.0 + minf(0.4, floorf(travelled / A.LONG_SHOT_STEP) * 0.1)
	match_node.host_bullet_hit(victim, shooter, mult, mask, pos, group, pellet)


## hit: true when it died in a player (the host already ran the hit effects).
func _die(hit: bool, effects := true) -> void:
	dead = true
	_fade = 0.08
	if effects and not hit and deals_damage:
		match_node.host_bullet_end(shooter, mask, head(), group, pellet, travelled)


## Where the segment a->b leaves the arena, as a fraction (t) and the wall normal.
func _edge_hit(a: Vector2, b: Vector2) -> Dictionary:
	var best := {"t": 2.0, "normal": Vector2.ZERO}
	var d := b - a
	var ar := Tuning.ARENA
	if d.x < 0.0 and b.x < 0.0:
		_consider(best, (0.0 - a.x) / d.x, Vector2.RIGHT)
	if d.x > 0.0 and b.x > ar:
		_consider(best, (ar - a.x) / d.x, Vector2.LEFT)
	if d.y < 0.0 and b.y < 0.0:
		_consider(best, (0.0 - a.y) / d.y, Vector2.DOWN)
	if d.y > 0.0 and b.y > ar:
		_consider(best, (ar - a.y) / d.y, Vector2.UP)
	return best


func _consider(best: Dictionary, t: float, n: Vector2) -> void:
	if t >= 0.0 and t < best.t:
		best.t = t
		best.normal = n


func _trim_trail() -> void:
	# keep only the last TRAIL px of path
	var total := 0.0
	var i := _points.size() - 1
	while i > 0:
		var seg := _points[i].distance_to(_points[i - 1])
		if total + seg >= TRAIL:
			var keep := (TRAIL - total) / seg if seg > 0.0 else 0.0
			_points[i - 1] = _points[i].lerp(_points[i - 1], keep)
			_points = _points.slice(i - 1)
			return
		total += seg
		i -= 1


func _draw() -> void:
	if _points.size() < 2:
		return
	var a := 1.0 if not dead else clampf(_fade / 0.08, 0.0, 1.0)
	var n := _points.size()
	var cols := PackedColorArray()
	var glow := PackedColorArray()
	for i in n:
		var f := float(i) / (n - 1)
		cols.append(Color(color, f * a))
		glow.append(Color(color, f * 0.35 * a))
	var pts := PackedVector2Array(_points)
	# 2.5D: a faint streak on the ground under the bullet, the bullet itself at gun height
	draw_polyline(pts, Color(0, 0, 0, 0.18 * a), _width + 1.0, true)
	draw_set_transform(Vector2(0, -View.GUN_LIFT), 0.0, Vector2.ONE)
	draw_polyline_colors(pts, glow, _width + 4.0, true)
	draw_polyline_colors(pts, cols, _width, true)
	if not dead:
		draw_circle(_points[-1], _width * 0.85, Color(1, 1, 1, 0.95))
		if _has(A.PHANTOM):
			draw_circle(_points[-1], _width + 4.0, Color(A.color(A.PHANTOM), 0.35))
		if _has(A.FROST):
			draw_circle(_points[-1], _width + 2.5, Color(A.color(A.FROST), 0.45))
		if _has(A.INCENDIARY):
			draw_circle(_points[-1], _width + 2.5, Color(A.color(A.INCENDIARY), 0.45))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
