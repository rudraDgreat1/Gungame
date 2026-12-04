# Player: one per person in the match.
# The person who owns it moves it and sends their position to everyone.
# HP, deaths and respawns are decided by the host (see match.gd).
class_name Player
extends CharacterBody2D

const ARENA := Tuning.ARENA

var peer_id := 0
var char_idx := 0
var color := Color.WHITE
var display_name := ""
var is_local := false
var match_node: Node      # the Match scene, for firing and portal reports

# shared state
var hp := Tuning.MAX_HP
var alive := true
var aim := 0.0            # radians
var shielded := false
var is_leader := false
var flash := 0.0          # white flash when hit
var slow_left := 0.0      # Frost Rounds

# local-only state
var ammo := Tuning.MAG
var reserve := Tuning.RESERVE
var reload_left := 0.0
var fire_cooldown := 0.0
var dashes := Tuning.DASH_MAX   # dash charges left
var has_dash: bool:
	get: return dashes > 0
var dash_left := 0.0
var dash_vel := Vector2.ZERO
var dash_refill := 0.0
var move_blend := 0.0     # 0 standing still, 1 moving (for spread)
var shield_left := 0.0
var can_act := false      # false until the match starts
var aim_at = null         # tests only: aim here instead of at the mouse
var pull := Vector2.ZERO  # Gravity Well pull this frame (px/s)
var vel := Vector2.ZERO   # measured velocity (every peer), for aim assist leading
var muzzle_flash := 0.0   # 1 right after a shot, fades fast

# Tilted model (assets/chars/tilt/<name>.png), rendered from
# Design/Characters/gungame_characters.blend with the game's tilted camera:
# 16 rows = aim directions (row 0 faces east, then clockwise), 9 columns =
# 8 walk frames + 1 idle. Each frame is 192 x 192; the feet are at ANCHOR.
const FRAME := 192
const DIRS := 16
const ANCHOR := Vector2(96.0, 143.2)
const MODEL_SCALE := 0.767
const HEAD := 98.0          # screen px from the feet to above the head
var sheet: Texture2D
var _anim := 0.0
var _move_speed := 0.0
var _last_pos := Vector2.ZERO

# remote smoothing
var _target_pos := Vector2.ZERO
var _sent := 0.0


func setup(id: int, idx: int, start: Vector2, m: Node) -> void:
	peer_id = id
	char_idx = idx
	color = Game.CHARACTERS[idx].color
	display_name = Game.CHARACTERS[idx].name
	name = "P%d" % id
	position = start
	_target_pos = start
	match_node = m
	_last_pos = start
	var path := "res://assets/chars/tilt/%s.png" % display_name.to_lower()
	if ResourceLoader.exists(path):
		sheet = load(path)
	set_multiplayer_authority(id)
	is_local = id == Net.my_id()


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = Tuning.RADIUS
	shape.shape = c
	add_child(shape)
	z_index = 5


func _physics_process(delta: float) -> void:
	flash = max(0.0, flash - delta * 6.0)
	muzzle_flash = max(0.0, muzzle_flash - delta * 14.0)
	slow_left = max(0.0, slow_left - delta)
	# walk animation speed follows how fast we really move (works for remote players too)
	var moved := position.distance_to(_last_pos)
	if moved < 100.0 and delta > 0.0:
		vel = vel.lerp((position - _last_pos) / delta, clampf(delta * 15.0, 0.0, 1.0))
	_last_pos = position
	if moved < 100.0 and delta > 0.0:
		_move_speed = lerpf(_move_speed, moved / delta, clampf(delta * 12.0, 0.0, 1.0))
	_anim += delta * clampf(_move_speed / Tuning.SPEED, 0.0, 1.5)
	if is_local:
		_local_update(delta)
	else:
		_remote_update(delta)
	queue_redraw()


# ------------------------------------------------------------------ local

func _local_update(delta: float) -> void:
	if not alive or not can_act or Game.phase != "match" or (match_node.hud and match_node.hud.blocks_input()):
		velocity = Vector2.ZERO
		pull = Vector2.ZERO
		return
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	# The cursor points at gun height, not at the ground (see View.GUN_LIFT).
	var target: Vector2 = get_global_mouse_position() + Vector2(0, View.GUN_LIFT) if aim_at == null else aim_at
	aim = (target - global_position).angle()

	# timers
	fire_cooldown = max(0.0, fire_cooldown - delta)
	if shield_left > 0.0:
		shield_left -= delta
		if shield_left <= 0.0:
			_set_shield(false)
	if reload_left > 0.0:
		reload_left -= delta
		if reload_left <= 0.0:
			var take: int = min(Tuning.MAG - ammo, reserve)
			ammo += take
			reserve -= take
	if dashes < Tuning.DASH_MAX and Tuning.DASH_REFILL_TIME > 0.0:
		dash_refill -= delta
		if dash_refill <= 0.0:
			dashes += 1
			dash_refill = Tuning.DASH_REFILL_TIME

	# dash: the way you're moving, or the way you face if standing still
	if Input.is_action_just_pressed("dash") and has_dash and dash_left <= 0.0:
		var dir := input.normalized() if input.length() > 0.1 else Vector2.RIGHT.rotated(aim)
		dash_vel = dir * (Tuning.DASH_DISTANCE / Tuning.DASH_TIME)
		dash_left = Tuning.DASH_TIME
		if dashes == Tuning.DASH_MAX:
			dash_refill = Tuning.DASH_REFILL_TIME
		dashes -= 1
		Sfx.play("dash")

	if dash_left > 0.0:
		dash_left -= delta
		velocity = dash_vel
	else:
		var speed := Tuning.SPEED * (1.0 - Abilities.FROST_SLOW if slow_left > 0.0 else 1.0)
		velocity = input.limit_length(1.0) * speed + pull
	pull = Vector2.ZERO
	move_and_slide()
	_wrap()

	var moving := velocity.length() > 5.0
	move_blend = move_toward(move_blend, 1.0 if moving else 0.0, delta / Tuning.SPREAD_BLEND)

	# reload
	if Input.is_action_just_pressed("reload"):
		start_reload()
	# fire (hold)
	if Input.is_action_pressed("fire") and fire_cooldown <= 0.0 and reload_left <= 0.0:
		if ammo > 0:
			_fire()
		else:
			if reserve <= 0 and Input.is_action_just_pressed("fire"):
				Sfx.play("empty")
			start_reload()

	# tell everyone where we are (about 30 times a second)
	_sent -= delta
	if _sent <= 0.0 and Game.phase == "match":
		_sent = 1.0 / 30.0
		_state.rpc(position, aim)


func start_reload() -> void:
	if reload_left > 0.0 or ammo >= Tuning.MAG or reserve <= 0:
		return
	reload_left = Tuning.RELOAD_TIME
	Sfx.play("reload")


func _fire() -> void:
	var mask: int = match_node.held_mask(peer_id)
	fire_cooldown = 1.0 / (Tuning.FIRE_RATE * Abilities.fire_rate_mult(mask))
	ammo -= 1
	if shield_left > 0.0:
		shield_left = 0.0
		_set_shield(false)
	var spread := lerpf(Tuning.SPREAD_STILL, Tuning.SPREAD_MOVING, move_blend)
	var origin := global_position + Vector2.RIGHT.rotated(aim) * Tuning.MUZZLE
	# Gun poking into a wall: fire from just in front of the wall instead, so
	# bullets can't start on the far side of it.
	var q := PhysicsRayQueryParameters2D.create(global_position, origin, 1)
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		origin = global_position + (hit.position - global_position) * 0.9
	origin = origin.clamp(Vector2(1, 1), Vector2(ARENA - 1, ARENA - 1))
	var angle := _assisted_aim(origin) + deg_to_rad(randf_range(-spread, spread) * 0.5)
	match_node.fire(peer_id, origin, angle, mask)
	match_node.add_shake(2.0)
	if ammo == 0:
		start_reload()


## Aim assist: if an enemy we can see is within AIM_ASSIST_DEG of where we
## aim, shoot at where they will be when the bullet arrives.
func _assisted_aim(origin: Vector2) -> float:
	if Tuning.AIM_ASSIST_DEG <= 0.0:
		return aim
	var best := aim
	var best_diff := deg_to_rad(Tuning.AIM_ASSIST_DEG)
	var space := get_world_2d().direct_space_state
	for p in match_node.players.values():
		if p == self or not p.alive:
			continue
		var dist := origin.distance_to(p.position)
		if dist > Tuning.RANGE:
			continue
		var lead: Vector2 = p.position + p.vel * (dist / Tuning.BULLET_SPEED)
		var a := (lead - origin).angle()
		var diff := absf(angle_difference(aim, a))
		if diff > best_diff:
			continue
		var q := PhysicsRayQueryParameters2D.create(origin, p.position, 1)
		if not space.intersect_ray(q).is_empty():
			continue   # behind a wall: no help
		best = a
		best_diff = diff
	return best


func _set_shield(on: bool) -> void:
	shielded = on
	match_node.report_shield(peer_id, on)


## Portal edges: out one side, in the other. Costs HP (the host applies it).
func _wrap() -> void:
	var p := position
	if p.x < 0.0:
		p.x += ARENA
	elif p.x >= ARENA:
		p.x -= ARENA
	if p.y < 0.0:
		p.y += ARENA
	elif p.y >= ARENA:
		p.y -= ARENA
	if p == position:
		return
	if not _space_free(p):
		# Something is in the way on the other side: stay on this side.
		position = position.clamp(Vector2(0.5, 0.5), Vector2(ARENA - 0.5, ARENA - 0.5))
		return
	position = p
	Sfx.play("portal")
	match_node.report_portal(peer_id)


func _space_free(p: Vector2) -> bool:
	var q := PhysicsShapeQueryParameters2D.new()
	var c := CircleShape2D.new()
	c.radius = Tuning.RADIUS
	q.shape = c
	q.transform = Transform2D(0.0, p)
	q.collision_mask = 1
	return get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


## Called when we respawn (all peers) or a kill refills the dash (owner).
func reset_for_spawn(pos: Vector2) -> void:
	position = pos
	_target_pos = pos
	hp = Tuning.MAX_HP
	alive = true
	visible = true
	ammo = Tuning.MAG
	reserve = Tuning.RESERVE
	reload_left = 0.0
	dashes = Tuning.DASH_MAX
	dash_left = 0.0
	shield_left = Tuning.SPAWN_SHIELD
	shielded = true
	slow_left = 0.0


## Owner: we got a kill. Dash back, plus a spare magazine.
func refill_dash() -> void:
	dashes = mini(Tuning.DASH_MAX, dashes + 1)
	reserve = mini(Tuning.RESERVE, reserve + Tuning.KILL_AMMO)


## Heal pack: full magazine and full reserve.
func refill_ammo() -> void:
	ammo = Tuning.MAG
	reserve = Tuning.RESERVE
	reload_left = 0.0


func spread_now() -> float:
	return lerpf(Tuning.SPREAD_STILL, Tuning.SPREAD_MOVING, move_blend)


# ------------------------------------------------------------------ remote

@rpc("authority", "unreliable_ordered")
func _state(pos: Vector2, a: float) -> void:
	# A jump of more than half the arena means they went through a portal.
	if pos.distance_to(position) > ARENA * 0.5:
		position = pos
	_target_pos = pos
	aim = a


func _remote_update(delta: float) -> void:
	position = position.lerp(_target_pos, clampf(delta * 18.0, 0.0, 1.0))


# ------------------------------------------------------------------ drawing
# Matches the HUD mockup: shadow, gun, coloured disc with a dark outline.

func _draw() -> void:
	if not alive:
		return
	_draw_body(Vector2.ZERO)


func _draw_body(o: Vector2) -> void:
	# 2.5D: soft shadow cast away from the moon, like the props' shadows
	var off := Shadows.offset_for(0.9)
	draw_circle(o + off, 23.0, Color(0, 0, 0, 0.22))
	draw_circle(o + off * 0.55, 22.0, Color(0, 0, 0, 0.22))
	draw_set_transform(o + off * 0.8, aim, Vector2.ONE)
	draw_rect(Rect2(8, -4, Tuning.MUZZLE - 8.0, 8), Color(0, 0, 0, 0.3))
	draw_set_transform(o, 0.0, Vector2.ONE)
	draw_circle(o + Vector2(1, 2), 22.0, Color(0, 0, 0, 0.3))
	draw_set_transform(o, 0.0, Vector2.ONE)
	if is_leader:
		draw_circle(Vector2.ZERO, 34.0, Color(1.0, 0.82, 0.25, 0.3))
		draw_arc(Vector2.ZERO, 25.0, 0, TAU, 40, Color("#FFD23F"), 3.0, true)
	if shielded:
		draw_circle(Vector2.ZERO, 40.0, Color(0.62, 0.85, 1.0, 0.22))
		_dashed_ring(32.0, Color("#9fd8ff"))
	if sheet:
		_draw_model(o)
	else:
		_draw_disc(o)
	if shielded:
		draw_arc(Vector2.ZERO, 19.0, 0, TAU, 40, Color("#CFEFFF"), 2.5, true)
	if slow_left > 0.0:
		var ice := Abilities.color(Abilities.FROST)
		draw_circle(Vector2.ZERO, 20.0, Color(ice, 0.35))
		for i in 6:
			var a := TAU * i / 6.0 + 0.3
			draw_line(Vector2.RIGHT.rotated(a) * 21.0, Vector2.RIGHT.rotated(a) * 29.0, ice, 2.5, true)
	if muzzle_flash > 0.0:
		_draw_muzzle_flash(o)
	if not is_local:
		_draw_tag()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The character model: a ring in the player's colour on the ground (like the
## neon ring in the renders), then the pre-rendered frame for the aim direction,
## standing up out of the squashed ground.
func _draw_model(o: Vector2) -> void:
	draw_circle(o, 23.0, Color(color, 0.16))
	draw_arc(o, 23.0, 0, TAU, 48, Color(color, 0.95), 3.0, true)
	var moving := _move_speed > 30.0
	var col := (int(_anim * 8.0) % 8) if moving else 8
	var row := posmod(roundi(aim / (TAU / DIRS)), DIRS)
	draw_set_transform(o, 0.0, View.UPRIGHT * MODEL_SCALE)
	var tint := Color(1, 1, 1).lerp(Color(3, 3, 3), flash)
	draw_texture_rect_region(sheet, Rect2(-ANCHOR, Vector2(FRAME, FRAME)),
		Rect2(col * FRAME, row * FRAME, FRAME, FRAME), tint)
	draw_set_transform(o, 0.0, Vector2.ONE)


## A short burst of light at the gun tip, and a warm glow on the ground around it.
func _draw_muzzle_flash(o: Vector2) -> void:
	var f := muzzle_flash
	var tip := o + Vector2.RIGHT.rotated(aim) * Tuning.MUZZLE
	draw_circle(tip, 70.0 * f, Color(1.0, 0.75, 0.35, 0.10 * f))       # light on the ground
	draw_circle(tip, 36.0 * f, Color(1.0, 0.8, 0.45, 0.12 * f))
	var up := tip + Vector2(0, -View.GUN_LIFT)
	draw_set_transform(up, 0.0, View.UPRIGHT)
	draw_circle(Vector2.ZERO, 11.0 * f + 3.0, Color(1.0, 0.85, 0.5, 0.55 * f))
	draw_circle(Vector2.ZERO, 5.0 * f + 2.0, Color(1, 1, 0.9, 0.95 * f))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Fallback if a model sheet is missing: the coloured disc from the mockup.
func _draw_disc(o: Vector2) -> void:
	draw_set_transform(o, aim, Vector2.ONE)
	draw_rect(Rect2(8, -5, 34, 10), Color("#1c1a18"))
	draw_rect(Rect2(8, -5, 34, 10), Color.BLACK, false, 1.0)
	draw_set_transform(o, 0.0, Vector2.ONE)
	var body := color.lerp(Color.WHITE, flash)
	draw_circle(Vector2.ZERO, 20.0, body)
	draw_arc(Vector2.ZERO, 20.0, 0, TAU, 40, Color("#111111"), 3.0, true)
	# lit from the moon side, darker on the far side: reads as a rounded top
	draw_arc(Vector2.ZERO, 15.0, PI * 0.25, PI * 1.25, 24, Color(0, 0, 0, 0.18), 6.0, true)
	draw_arc(Vector2.ZERO, 14.0, PI * 1.35, PI * 2.15, 24, Color(1, 1, 1, 0.16), 4.0, true)
	draw_circle(Vector2.ZERO, 8.0, Color(0, 0, 0, 0.25))


func _dashed_ring(r: float, c: Color) -> void:
	var n := 18
	for i in n:
		var a0 := TAU * i / n
		draw_arc(Vector2.ZERO, r, a0, a0 + TAU / n * 0.58, 4, c, 3.0, true)


func _draw_tag() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, View.UPRIGHT)
	var top := -HEAD
	var f := UI.font("bold")
	var txt := display_name.to_upper()
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + txt.length() * 1.5
	draw_string(f, Vector2(-w / 2 + 1, top - 9), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0, 0, 0, 0.6))
	draw_string(f, Vector2(-w / 2, top - 10), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)
	# small health bar under the name
	var frac := float(hp) / Tuning.MAX_HP
	draw_rect(Rect2(-16, top - 4, 32, 3), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(-16, top - 4, 32 * frac, 3), color)
	if is_leader:
		var c := Vector2(0, top - 28)
		var crown := PackedVector2Array([c + Vector2(-15, 0), c + Vector2(-15, -12), c + Vector2(-8, -6), c + Vector2(0, -17),
			c + Vector2(8, -6), c + Vector2(15, -12), c + Vector2(15, 0)])
		draw_colored_polygon(crown, Color("#FFD23F"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
