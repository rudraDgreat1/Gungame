# AreaFx: what an ability leaves behind. "boom" (Cluster Shot), "fire"
# (Incendiary), "vortex" (Gravity Well), "zap" (Shock Chain).
# Every PC draws it. The host deals fire damage. Each PC pulls its own
# player into vortexes, since players move themselves.
class_name AreaFx
extends Node2D

var kind := ""
var owner_id := 0
var radius := 0.0
var to := Vector2.ZERO        # zap end point
var life := 0.0
var total := 0.0
var color := Color.WHITE
var match_node: Node
var _tick := 0.0
var _t := 0.0


func setup(k: String, pos: Vector2, owner: int, r: float, end: Vector2, m: Node) -> void:
	kind = k
	position = pos
	owner_id = owner
	radius = r
	to = end - pos
	match_node = m
	match k:
		"boom":
			total = 0.35
			color = Abilities.color(Abilities.CLUSTER)
			z_index = 6
		"fire":
			total = Abilities.FIRE_TIME
			color = Abilities.color(Abilities.INCENDIARY)
			z_index = 2
			_tick = Abilities.FIRE_TICK
		"vortex":
			total = Abilities.VORTEX_TIME
			color = Abilities.color(Abilities.GRAVITY)
			z_index = 2
		"zap":
			total = 0.25
			color = Abilities.color(Abilities.SHOCK)
			z_index = 6
	life = total


func _physics_process(delta: float) -> void:
	_t += delta
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	if kind == "fire" and Net.is_host():
		_tick -= delta
		if _tick <= 0.0:
			_tick += Abilities.FIRE_TICK
			for id in match_node.players:
				var p: Player = match_node.players[id]
				if id != owner_id and p.alive and p.position.distance_to(position) <= radius + Tuning.RADIUS:
					match_node.host_damage(id, owner_id, Abilities.FIRE_DAMAGE, true)
	if kind == "vortex":
		var me: Player = match_node.me
		if me and me.alive and me.peer_id != owner_id:
			var d := position - me.position
			var dist := d.length()
			if dist < radius and dist > 4.0:
				me.pull += d / dist * Abilities.VORTEX_PULL * (1.0 - dist / radius * 0.6)
	queue_redraw()


func _draw() -> void:
	var f := clampf(life / total, 0.0, 1.0)
	match kind:
		"boom":
			var k := 1.0 - f
			draw_circle(Vector2.ZERO, radius * (0.4 + 0.6 * k), Color(color, 0.35 * f))
			draw_arc(Vector2.ZERO, radius * (0.4 + 0.6 * k), 0, TAU, 40, Color(1, 0.9, 0.7, f), 4.0 * f + 1.0, true)
			draw_circle(Vector2.ZERO, radius * 0.35 * f, Color(1, 0.95, 0.8, f))
		"fire":
			var a := minf(1.0, life * 2.0) * minf(1.0, _t * 6.0)
			draw_circle(Vector2.ZERO, radius, Color(color, 0.18 * a))
			for i in 9:
				var ang := i * TAU / 9 + _t * 0.6
				var rr := radius * (0.25 + 0.55 * fmod(i * 0.37, 1.0))
				var p := Vector2.RIGHT.rotated(ang) * rr
				var fl := 9.0 + 5.0 * sin(_t * 14.0 + i * 1.7)
				draw_circle(p, fl, Color(color, 0.55 * a))
				draw_circle(p + Vector2(0, -2), fl * 0.5, Color(1, 0.85, 0.4, 0.7 * a))
		"vortex":
			var a := minf(1.0, life * 3.0) * minf(1.0, _t * 8.0)
			draw_circle(Vector2.ZERO, radius, Color(color, 0.10 * a))
			for i in 3:
				var pts := PackedVector2Array()
				for s in 24:
					var t := s / 23.0
					var ang := i * TAU / 3 + t * 3.4 - _t * 7.0
					pts.append(Vector2.RIGHT.rotated(ang) * (8.0 + t * radius * 0.9))
				draw_polyline(pts, Color(color, 0.75 * a), 3.0, true)
			draw_circle(Vector2.ZERO, 9.0, Color(0.05, 0.0, 0.1, a))
			draw_arc(Vector2.ZERO, 9.0, 0, TAU, 20, Color(color, a), 2.0, true)
		"zap":
			var pts := PackedVector2Array([Vector2.ZERO])
			var n := 7
			var side := to.orthogonal().normalized()
			for i in range(1, n):
				var t := float(i) / n
				pts.append(to * t + side * randf_range(-10.0, 10.0))
			pts.append(to)
			draw_polyline(pts, Color(color, 0.4 * f), 7.0, true)
			draw_polyline(pts, Color(1, 1, 0.9, f), 2.5, true)
