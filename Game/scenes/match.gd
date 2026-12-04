# Match: the arena, the players, bullets, the HUD, and the host's referee logic.
extends Node2D

const MapData := preload("res://data/alley_map.gd")
const TiltMap := preload("res://data/tilt_map.gd")

var players := {}          # peer id -> Player
var me: Player
var camera: Camera2D
var hud: Hud
var bullets: Node2D
var car_lights: Array[CarLights] = []
var car_broken: Array[Sprite2D] = []   # damaged version of each car, shown once it breaks
var blood_layer: Node2D    # hit splatters (visual only)
var shake := 0.0           # screen shake strength in px, fades out
var car_prop: Array = []               # car index -> [intact overlay, wreck overlay]
var car_hits := {}         # host: car index -> hits taken
var fx_layer: Node2D       # ability leftovers: fire, vortexes, blasts, zaps
var pickups := {}          # spot index -> Pickup (everyone)
var heal_packs := {}      # pack number -> HealPack (everyone)
var _heal_next := 0
var held := {}             # id -> [{a: ability, t: seconds left}] (everyone; host decides)
var scores := {}           # id -> [kills, deaths] (everyone; for the Tab leaderboard)

# host-only pickup clock
var _wave_in := Abilities.FIRST_WAVE
var _wave_left := 0.0

# host-only referee state
var hp := {}               # id -> int
var stats := {}            # id -> {kills, deaths, damage, shots, hits, streak, best_streak}
var shield := {}           # id -> bool
var dead := {}             # id -> bool
var time_left := 0.0
var running := false
var ended := false


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_build_arena()
	fx_layer = Node2D.new()
	fx_layer.name = "Effects"
	add_child(fx_layer)
	blood_layer = Node2D.new()
	blood_layer.name = "Blood"
	add_child(blood_layer)
	bullets = Node2D.new()
	bullets.name = "Bullets"
	add_child(bullets)
	var holder := Node2D.new()
	holder.name = "Players"
	holder.y_sort_enabled = true   # players and tall props drawn back to front
	add_child(holder)
	_build_props(holder)
	var ids := Game.sorted_ids()
	for i in ids.size():
		var id: int = ids[i]
		var p := Player.new()
		p.setup(id, Game.players[id].char, MapData.SPAWNS[i % MapData.SPAWNS.size()], self)
		holder.add_child(p)
		players[id] = p
		if id == Net.my_id():
			me = p
		hp[id] = Tuning.MAX_HP
		stats[id] = {"kills": 0, "deaths": 0, "damage": 0, "shots": 0, "hits": 0, "streak": 0, "best_streak": 0}
		shield[id] = false
		dead[id] = false
		held[id] = []
		scores[id] = [0, 0]

	camera = Camera2D.new()
	var z := 1440.0 / Tuning.VIEW_WIDTH
	camera.zoom = Vector2(z, z * View.K)   # tilted view: the ground is squashed
	# Never show past the edge of the arena: near an edge the camera stops
	# and you move off-centre instead.
	camera.limit_left = 0
	camera.limit_top = -int(TiltMap.TOP_PX * TiltMap.PX / View.K)   # tops of the props on the far edge
	camera.limit_right = int(Tuning.ARENA)
	camera.limit_bottom = int(Tuning.ARENA)
	add_child(camera)
	camera.make_current()

	hud = Hud.new()
	hud.match_node = self
	add_child(hud)

	time_left = Game.match_minutes * 60.0
	multiplayer.peer_disconnected.connect(_on_peer_left)
	Game.message.connect(func(t): hud.toast(t))
	# Tell the host we're ready; it starts the match once everyone is.
	Game.report_match_loaded()


func _build_arena() -> void:
	# The map, pre-rendered from the tilted camera. Its rows are squashed
	# ground, so it is stretched back by 1/K and the camera squashes it again.
	var sp := Sprite2D.new()
	sp.texture = load(TiltMap.BG)
	sp.centered = false
	sp.scale = Vector2(TiltMap.PX, TiltMap.PX / View.K)
	sp.position = Vector2(0, -TiltMap.TOP_PX * TiltMap.PX / View.K)
	sp.z_index = -10
	add_child(sp)
	# One body per obstacle, so a bullet knows which car it hit.
	var car_of_wall := {}
	for c in MapData.CARS.size():
		car_of_wall[MapData.CARS[c].wall] = c
	var walls := Node2D.new()
	walls.name = "Walls"
	add_child(walls)
	for i in MapData.WALLS.size():
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		if car_of_wall.has(i):
			body.set_meta("car", car_of_wall[i])
		var cp := CollisionPolygon2D.new()
		cp.polygon = PackedVector2Array(MapData.WALLS[i])
		body.add_child(cp)
		walls.add_child(body)
	for c in MapData.CARS.size():
		var w: Dictionary = TiltMap.WRECKS[c]
		var wreck := Sprite2D.new()
		wreck.texture = load(w.patch)
		wreck.centered = false
		wreck.position = w.at
		wreck.scale = Vector2(TiltMap.PX, TiltMap.PX / View.K)
		wreck.z_index = -9
		wreck.visible = false
		add_child(wreck)
		car_broken.append(wreck)
		var cl := CarLights.new()
		cl.setup(MapData.CARS[c])
		add_child(cl)
		car_lights.append(cl)


## Gunshot sound: a base shot (Big Bore = bass-boosted, Shotgun = blast) plus a
## short layer for each ability held, so every bullet type sounds different.
func _shot_sound(mask: int, origin: Vector2, mine: bool) -> void:
	var base := "shot"
	if Abilities.has(mask, Abilities.BIG_BORE):
		base = "shot_bass"
	elif Abilities.has(mask, Abilities.SHOTGUN):
		base = "shot_shotgun"
	Sfx.play_at(base, origin, mine)
	for a in Abilities.LIST.size():
		var key: String = "ab_" + Abilities.LIST[a].key
		if Abilities.has(mask, a) and Sfx.has(key):
			Sfx.play_at(key, origin, mine)


## Screen shake (your own view only): a shot, a hit you take, a blast nearby.
func add_shake(px: float) -> void:
	shake = maxf(shake, px)


## Tall props cut out of the map render: drawn again over a player who walks
## behind them. Each is sorted by its front edge on the ground.
func _build_props(holder: Node2D) -> void:
	var intact := {}
	for pr in TiltMap.PROPS:
		var spr := _prop_sprite(pr.tex, pr.at, pr.front)
		holder.add_child(spr)
		intact[pr.wall] = spr
	for c in MapData.CARS.size():
		var w: Dictionary = TiltMap.WRECKS[c]
		var wp := _prop_sprite(w.prop, w.prop_at, w.front)
		wp.visible = false
		holder.add_child(wp)
		car_prop.append([intact.get(MapData.CARS[c].wall), wp])


func _prop_sprite(path: String, at: Vector2, front: float) -> Sprite2D:
	var spr := Sprite2D.new()
	spr.texture = load(path)
	spr.centered = false
	spr.scale = Vector2(TiltMap.PX, TiltMap.PX / View.K)
	spr.position = Vector2(at.x, front)
	spr.offset = Vector2(0, (at.y - front) / spr.scale.y)
	spr.z_index = 5
	return spr


func _process(delta: float) -> void:
	if me:
		camera.position = me.position
	shake = move_toward(shake, 0.0, delta * 40.0)
	camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake
	if Net.is_host() and not running:
		_try_start()
	if running and not ended:
		time_left = max(0.0, time_left - delta)
		_tick_held(delta)
		if Net.is_host():
			_host_pickups(delta)
			_host_heal_packs()
			if time_left <= 0.0:
				_finish()


# ---------------------------------------------------------------- start

func _try_start() -> void:
	for id in players:
		if not Game.loaded_ids.has(id):
			return
	running = true
	_go.rpc(time_left)


@rpc("authority", "call_local", "reliable")
func _go(seconds: float) -> void:
	time_left = seconds
	running = true
	for id in players:
		shield[id] = true
		players[id].shielded = true
	if me:
		me.can_act = true
		me.shield_left = Tuning.SPAWN_SHIELD
	hud.toast("GO!")


func _on_peer_left(id: int) -> void:
	if players.has(id):
		players[id].queue_free()
		players.erase(id)
		hp.erase(id)
		dead.erase(id)
		shield.erase(id)
	# Forfeit: once only one player is left, they win.
	if Net.is_host() and running and not ended and players.size() <= 1:
		_finish()


# ---------------------------------------------------------------- firing

## Called by the local player when they shoot.
func fire(id: int, origin: Vector2, angle: float, mask: int) -> void:
	_spawn_bullet(id, origin, angle, mask)
	_remote_fire.rpc(id, origin, angle, mask)
	if Net.is_host():
		_count_shot(id)


@rpc("any_peer", "unreliable_ordered")
func _remote_fire(id: int, origin: Vector2, angle: float, mask: int) -> void:
	if multiplayer.get_remote_sender_id() != id:
		return
	_spawn_bullet(id, origin, angle, mask)
	if Net.is_host():
		_count_shot(id)


func _count_shot(id: int) -> void:
	if stats.has(id):
		stats[id].shots += 1
	if shield.get(id, false):
		shield[id] = false   # shooting ends your spawn shield


func _spawn_bullet(id: int, origin: Vector2, angle: float, mask: int) -> void:
	if not players.has(id):
		return
	players[id].muzzle_flash = 1.0
	var col: Color = players[id].color
	var group := {}
	var shots := []   # [offset along the side, angle offset]
	if Abilities.has(mask, Abilities.SHOTGUN):
		# Twin Barrel + Shotgun: one wider cone of 7, not 10 pellets
		var n := Abilities.SHOTGUN_PELLETS + (2 if Abilities.has(mask, Abilities.TWIN) else 0)
		var cone := deg_to_rad(Abilities.SHOTGUN_CONE * (1.45 if n > 5 else 1.0))
		for i in n:
			shots.append([0.0, lerpf(-cone, cone, float(i) / (n - 1))])
	elif Abilities.has(mask, Abilities.TWIN):
		shots = [[-Abilities.TWIN_GAP, 0.0], [Abilities.TWIN_GAP, 0.0]]
	else:
		shots = [[0.0, 0.0]]
	var side := Vector2.RIGHT.rotated(angle).orthogonal()
	for sh in shots:
		if bullet_count(id) >= Abilities.MAX_BULLETS:
			break
		var b := Bullet.new()
		b.setup(id, origin + side * sh[0], angle + sh[1], col, self, Net.is_host(), mask, group,
			Abilities.has(mask, Abilities.SHOTGUN))
		bullets.add_child(b)
	hud.muzzle_flash(players[id], origin, angle)
	_shot_sound(mask, origin, id == Net.my_id())


func bullet_count(id: int) -> int:
	var n := 0
	for b in bullets.get_children():
		if b.shooter == id and not b.dead:
			n += 1
	return n


func vortexes() -> Array:
	return fx_layer.get_children().filter(func(f): return f.kind == "vortex")


## The abilities a player holds, as a bitmask.
func held_mask(id: int) -> int:
	var m := 0
	for h in held.get(id, []):
		m |= 1 << int(h.a)
	return m


## Closest player the segment a->b passes through (not the shooter).
func bullet_player_hit(a: Vector2, b: Vector2, shooter: int, extra := 3.0, skip: Array = []) -> Dictionary:
	var best := {}
	var d := b - a
	var len2 := d.length_squared()
	if len2 < 0.0001:
		return best
	var r := Tuning.RADIUS + extra
	for id in players:
		if id == shooter or skip.has(id):
			continue
		var p: Player = players[id]
		if not p.alive:
			continue
		# segment / circle intersection
		var f := a - p.position
		var bq := 2.0 * f.dot(d)
		var c := f.dot(f) - r * r
		var disc := bq * bq - 4.0 * len2 * c
		if disc < 0.0:
			continue
		var t := (-bq - sqrt(disc)) / (2.0 * len2)
		if c < 0.0:
			t = 0.0   # starts inside
		if t >= 0.0 and t <= 1.0 and (best.is_empty() or t < best.t):
			best = {"t": t, "id": id}
	return best


# ---------------------------------------------------------------- referee (host)

func host_bullet_hit(victim: int, shooter: int, mult := 1.0, mask := 0, pos := Vector2.ZERO,
		group := {}, pellet := false) -> void:
	if not Net.is_host() or dead.get(victim, true) or not running:
		return
	if stats.has(shooter):
		stats[shooter].hits += 1
	var dmg := int(round(Tuning.roll_damage() * mult))
	host_damage(victim, shooter, dmg, true)
	if Abilities.has(mask, Abilities.FROST) and not shield.get(victim, false):
		_slowed.rpc(victim, Abilities.FROST_TIME)
	if Abilities.has(mask, Abilities.SHOCK) and not group.get("zapped", false):
		var from: Vector2 = players[victim].position
		var best := 0
		var best_d := Abilities.SHOCK_RANGE + Tuning.RADIUS * 2.0
		for id in players:
			if id == victim or id == shooter or dead.get(id, true):
				continue
			var d := from.distance_to(players[id].position)
			if d <= best_d:
				best_d = d
				best = id
		if best != 0:
			if pellet:
				group["zapped"] = true   # one zap per shotgun blast
			_area_fx.rpc("zap", from, shooter, 0.0, players[best].position)
			host_damage(best, shooter, int(round(dmg * Abilities.SHOCK_DAMAGE)), true)
			if Abilities.has(mask, Abilities.FROST):
				_slowed.rpc(best, Abilities.FROST_TIME)
	_bullet_effects(shooter, mask, pos, group, pellet, 0.0)


## A bullet stopped without hitting anyone (wall or out of range).
func host_bullet_end(shooter: int, mask: int, pos: Vector2, group: Dictionary, pellet: bool, travelled: float) -> void:
	if not Net.is_host() or not running:
		return
	_bullet_effects(shooter, mask, pos, group, pellet, travelled)


## Cluster Shot, Incendiary and Gravity Well, where a bullet hits or dies.
func _bullet_effects(shooter: int, mask: int, pos: Vector2, group: Dictionary, pellet: bool, travelled: float) -> void:
	var grow := 1.0
	if Abilities.has(mask, Abilities.LONG_SHOT):
		grow += minf(0.4, floorf(travelled / Abilities.LONG_SHOT_STEP) * 0.1)
	if Abilities.has(mask, Abilities.BIG_BORE):
		grow *= 1.3
	if Abilities.has(mask, Abilities.CLUSTER):
		var r := Abilities.CLUSTER_RADIUS * grow * (0.6 if pellet else 1.0)
		var dmg := int(round(Abilities.CLUSTER_DAMAGE * grow * (0.5 if pellet else 1.0)))
		_area_fx.rpc("boom", pos, shooter, r, pos)
		for id in players:
			if id != shooter and not dead.get(id, true) and players[id].position.distance_to(pos) <= r + Tuning.RADIUS:
				host_damage(id, shooter, dmg, true)
				if Abilities.has(mask, Abilities.FROST):
					_slowed.rpc(id, Abilities.FROST_TIME)
	# One fire patch / vortex per trigger pull for shotgun blasts.
	if Abilities.has(mask, Abilities.INCENDIARY) and not group.get("fire", false):
		if pellet:
			group["fire"] = true
		_area_fx.rpc("fire", pos, shooter, Abilities.FIRE_RADIUS * grow, pos)
	if Abilities.has(mask, Abilities.GRAVITY) and not group.get("vortex", false):
		if pellet:
			group["vortex"] = true
		_area_fx.rpc("vortex", pos, shooter, Abilities.VORTEX_RADIUS * grow, pos)


## All damage goes through here (host only). Returns the damage dealt.
func host_damage(victim: int, shooter: int, amount: int, was_hit: bool) -> int:
	if not Net.is_host() or dead.get(victim, true) or not running or not hp.has(victim):
		return 0
	if shield.get(victim, false):
		_set_hp.rpc(victim, hp[victim], true)   # blocked, just flash
		return 0
	var before: int = hp[victim]
	hp[victim] = max(0, before - amount)
	if stats.has(shooter) and shooter != victim:
		stats[shooter].damage += before - hp[victim]
	var from: Vector2 = players[shooter].position if players.has(shooter) and shooter != victim else players[victim].position
	_set_hp.rpc(victim, hp[victim], was_hit, from)
	if hp[victim] <= 0:
		_kill(victim, shooter)
	return before - hp[victim]


func _kill(victim: int, killer: int) -> void:
	dead[victim] = true
	stats[victim].deaths += 1
	stats[victim].streak = 0
	if stats.has(killer) and killer != victim:
		stats[killer].kills += 1
		stats[killer].streak += 1
		stats[killer].best_streak = max(stats[killer].best_streak, stats[killer].streak)
	_died.rpc(victim, killer, _leader())
	var ids := PackedInt32Array()
	var ks := PackedInt32Array()
	var ds := PackedInt32Array()
	for id in stats:
		ids.append(id)
		ks.append(stats[id].kills)
		ds.append(stats[id].deaths)
	_scores_sync.rpc(ids, ks, ds)
	held[victim] = []
	_held_sync.rpc(victim, PackedInt32Array(), PackedFloat32Array())
	if players.has(victim):
		_heal_next += 1
		_heal_drop.rpc(_heal_next, players[victim].position)
	get_tree().create_timer(Tuning.RESPAWN_TIME).timeout.connect(_respawn_host.bind(victim))


func _respawn_host(id: int) -> void:
	if not players.has(id) or ended:
		return
	hp[id] = Tuning.MAX_HP
	dead[id] = false
	shield[id] = true
	_respawn.rpc(id, _pick_spawn(id))


## The spawn point farthest from everyone who is alive.
func _pick_spawn(id: int) -> Vector2:
	var best: Vector2 = MapData.SPAWNS[0]
	var best_d := -1.0
	for s in MapData.SPAWNS:
		var nearest := INF
		for other in players:
			if other != id and not dead.get(other, false):
				nearest = min(nearest, _wrapped_dist(s, players[other].position))
		if nearest > best_d:
			best_d = nearest
			best = s
	return best


func _wrapped_dist(a: Vector2, b: Vector2) -> float:
	var d := (a - b).abs()
	d.x = min(d.x, Tuning.ARENA - d.x)
	d.y = min(d.y, Tuning.ARENA - d.y)
	return d.length()


func _leader() -> int:
	var best := 0
	var best_k := 0
	for id in stats:
		if stats[id].kills > best_k:
			best_k = stats[id].kills
			best = id
		elif stats[id].kills == best_k and best_k > 0:
			best = 0   # tied: no crown
	return best


## A bullet hit a car (host copy only). Enough hits and its headlights die.
func host_car_hit(car: int) -> void:
	if not Net.is_host() or car < 0 or car >= car_lights.size() or not car_lights[car].on:
		return
	car_hits[car] = car_hits.get(car, 0) + 1
	if car_hits[car] >= CarLights.HITS_TO_BREAK:
		_car_lights_off.rpc(car)


@rpc("authority", "call_local", "reliable")
func _car_lights_off(car: int) -> void:
	if car >= 0 and car < car_lights.size():
		car_lights[car].break_lights()
		_swap_to_wreck(car)
		Sfx.play_at("glass", MapData.CARS[car].lights[0])


## Fade in the broken sprite over the intact car, with a quick white pop.
func _swap_to_wreck(car: int) -> void:
	if car >= car_broken.size() or car_broken[car].visible:
		return
	var w := car_broken[car]
	w.visible = true
	if car < car_prop.size():
		if car_prop[car][0]:
			car_prop[car][0].visible = false
		car_prop[car][1].visible = true
	w.modulate = Color(2.2, 2.2, 2.2, 0.0)
	var t := create_tween()
	t.tween_property(w, "modulate", Color(2.2, 2.2, 2.2, 1.0), 0.08)
	t.tween_property(w, "modulate", Color(1, 1, 1, 1), 0.35)


## Owner reports going through an edge: costs HP but never kills.
func report_portal(id: int) -> void:
	_portal_used.rpc_id(1, id)


@rpc("any_peer", "call_local", "reliable")
func _portal_used(id: int) -> void:
	if not Net.is_host() or multiplayer.get_remote_sender_id() != id or dead.get(id, true):
		return
	hp[id] = max(1, hp[id] - Tuning.PORTAL_COST)
	_set_hp.rpc(id, hp[id], false)


func report_shield(id: int, on: bool) -> void:
	_shield_changed.rpc(id, on)


@rpc("any_peer", "call_local", "reliable")
func _shield_changed(id: int, on: bool) -> void:
	if multiplayer.get_remote_sender_id() != id or not players.has(id):
		return
	players[id].shielded = on
	if Net.is_host() and not on:
		shield[id] = false


# ---------------------------------------------------------------- heal packs

## Host: whoever stands on a heal pack takes it; old ones disappear.
func _host_heal_packs() -> void:
	for n in heal_packs.keys():
		var hp_node: HealPack = heal_packs[n]
		if hp_node.life <= 0.0:
			_heal_gone.rpc(n, 0, 0)
			continue
		for id in players:
			var p: Player = players[id]
			if dead.get(id, true) or p.position.distance_to(hp_node.position) > Tuning.RADIUS + Tuning.HEAL_PACK_RADIUS:
				continue
			var before: int = hp[id]
			var after: int = Tuning.HEAL_TO if before < Tuning.HEAL_TO else before + Tuning.HEAL_BONUS
			hp[id] = mini(Tuning.MAX_HP, after)
			_set_hp.rpc(id, hp[id], false)
			_heal_gone.rpc(n, id, hp[id] - before)
			break


@rpc("authority", "call_local", "reliable")
func _heal_drop(n: int, pos: Vector2) -> void:
	var pack := HealPack.new()
	pack.setup(pos)
	add_child(pack)
	heal_packs[n] = pack


## Pack n is gone: taken by `id` (healed `amount`), or expired when id is 0.
@rpc("authority", "call_local", "reliable")
func _heal_gone(n: int, id: int, amount: int) -> void:
	if not heal_packs.has(n):
		return
	heal_packs[n].queue_free()
	heal_packs.erase(n)
	if id != 0 and players.has(id):
		if id == Net.my_id():
			players[id].refill_ammo()
			hud.toast("+%d HP · AMMO FULL" % amount if amount > 0 else "AMMO FULL")
			Sfx.play("heal")
		else:
			Sfx.play_at("heal", players[id].position)


# ---------------------------------------------------------------- abilities

func _host_pickups(delta: float) -> void:
	# anyone standing on a pickup takes it
	for spot in pickups.keys():
		var pk: Pickup = pickups[spot]
		for id in players:
			var p: Player = players[id]
			if not dead.get(id, true) and p.position.distance_to(pk.position) <= Tuning.RADIUS + Abilities.PICKUP_RADIUS:
				_give(id, pk.ability)
				_pickup_taken.rpc(spot, id)
				break
	# optional lifetime (PICKUP_LIFE 0 = they stay until taken or replaced)
	if Abilities.PICKUP_LIFE > 0.0 and _wave_left > 0.0:
		_wave_left -= delta
		if _wave_left <= 0.0:
			_pickups_clear.rpc()
	# every WAVE_EVERY s a new wave replaces whatever is still lying around
	_wave_in -= delta
	if _wave_in <= 0.0:
		_wave_in = Abilities.WAVE_EVERY
		_wave_left = Abilities.PICKUP_LIFE
		var pool := range(Abilities.LIST.size())
		pool.shuffle()
		_pickups_spawn.rpc(PackedInt32Array(pool.slice(0, Abilities.SPOTS.size())))


## Host: add an ability. Max 2 (a third replaces the oldest). Ricochet and
## Phantom Rounds can't be held together. Picking one you have refreshes it.
func _give(id: int, a: int) -> void:
	var list: Array = held.get(id, []).filter(func(h): return h.a != a)
	if a == Abilities.RICOCHET:
		list = list.filter(func(h): return h.a != Abilities.PHANTOM)
	elif a == Abilities.PHANTOM:
		list = list.filter(func(h): return h.a != Abilities.RICOCHET)
	list.append({"a": a, "t": Abilities.HOLD_TIME})
	while list.size() > Abilities.MAX_HELD:
		list.pop_front()
	held[id] = list
	_send_held(id)


func _send_held(id: int) -> void:
	var ab := PackedInt32Array()
	var ts := PackedFloat32Array()
	for h in held[id]:
		ab.append(h.a)
		ts.append(h.t)
	_held_sync.rpc(id, ab, ts)


func _tick_held(delta: float) -> void:
	if Abilities.HOLD_TIME <= 0.0:
		return   # abilities never run out (cleared on death)
	for id in held:
		var changed := false
		for h in held[id]:
			h.t -= delta
			if h.t <= 0.0:
				changed = true
		if changed:
			held[id] = held[id].filter(func(h): return h.t > 0.0)
			if Net.is_host():
				_send_held(id)


@rpc("authority", "call_local", "reliable")
func _held_sync(id: int, abil: PackedInt32Array, times: PackedFloat32Array) -> void:
	var list := []
	for i in abil.size():
		list.append({"a": abil[i], "t": times[i]})
	held[id] = list


@rpc("authority", "call_local", "reliable")
func _pickups_spawn(abil: PackedInt32Array) -> void:
	_clear_pickups()
	for i in mini(abil.size(), Abilities.SPOTS.size()):
		var pk := Pickup.new()
		pk.setup(abil[i], Abilities.SPOTS[i])
		add_child(pk)
		pickups[i] = pk
	Sfx.play("spawn")


@rpc("authority", "call_local", "reliable")
func _pickup_taken(spot: int, id: int) -> void:
	if not pickups.has(spot):
		return
	var pk: Pickup = pickups[spot]
	pickups.erase(spot)
	if id == Net.my_id():
		hud.toast(Abilities.LIST[pk.ability].name.to_upper())
		Sfx.play("pickup")
	pk.queue_free()


@rpc("authority", "call_local", "reliable")
func _pickups_clear() -> void:
	_clear_pickups()


func _clear_pickups() -> void:
	for k in pickups:
		pickups[k].queue_free()
	pickups.clear()


@rpc("authority", "call_local", "reliable")
func _area_fx(kind: String, pos: Vector2, owner: int, radius: float, end: Vector2) -> void:
	var fx := AreaFx.new()
	fx.setup(kind, pos, owner, radius, end, self)
	fx_layer.add_child(fx)
	if me and kind == "boom":
		add_shake(10.0 * clampf(1.0 - me.position.distance_to(pos) / 600.0, 0.0, 1.0))
	match kind:
		"boom": Sfx.play_at("boom", pos)
		"fire": Sfx.play_at("fire", pos)
		"vortex": Sfx.play_at("vortex", pos)
		"zap": Sfx.play_at("zap", pos)


@rpc("authority", "call_local", "reliable")
func _scores_sync(ids: PackedInt32Array, ks: PackedInt32Array, ds: PackedInt32Array) -> void:
	for i in ids.size():
		scores[ids[i]] = [ks[i], ds[i]]


## Leaderboard rows: most kills first, then fewest deaths.
func board_rows() -> Array:
	var rows := []
	for id in scores:
		if not players.has(id):
			continue
		rows.append({"id": id, "kills": scores[id][0], "deaths": scores[id][1],
			"name": players[id].display_name, "color": players[id].color, "leader": players[id].is_leader})
	rows.sort_custom(func(a, b):
		if a.kills != b.kills:
			return a.kills > b.kills
		return a.deaths < b.deaths)
	return rows


@rpc("authority", "call_local", "reliable")
func _slowed(id: int, seconds: float) -> void:
	if players.has(id):
		players[id].slow_left = seconds


# ---------------------------------------------------------------- everyone

@rpc("authority", "call_local", "reliable")
func _set_hp(id: int, value: int, was_hit: bool, from := Vector2.INF) -> void:
	if not players.has(id):
		return
	var before: int = players[id].hp
	players[id].hp = value
	if value < before and from != Vector2.INF and Prefs.blood:
		var blood := Blood.new()
		blood.setup(players[id].position, players[id].position - from, (before - value) / 30.0)
		blood_layer.add_child(blood)
	if was_hit:
		players[id].flash = 1.0
		if id == Net.my_id():
			hud.hurt()
			if value < before:
				add_shake(7.0)
			Sfx.play("hurt")
		elif value < before:
			Sfx.play_at("hit", players[id].position)
		else:
			Sfx.play_at("block", players[id].position)


@rpc("authority", "call_local", "reliable")
func _died(victim: int, killer: int, leader: int) -> void:
	if players.has(victim):
		var p: Player = players[victim]
		p.alive = false
		p.hp = 0
		p.queue_redraw()
	for id in players:
		players[id].is_leader = id == leader
	hud.kill_feed(killer, victim)
	if players.has(victim):
		Sfx.play_at("death", players[victim].position)
	if killer == Net.my_id() and victim != killer:
		Sfx.play("kill")
	if victim == Net.my_id():
		hud.show_respawn(killer)
	elif killer == Net.my_id() and me:
		me.refill_dash()


@rpc("authority", "call_local", "reliable")
func _respawn(id: int, pos: Vector2) -> void:
	if not players.has(id):
		return
	players[id].reset_for_spawn(pos)
	if id == Net.my_id():
		hud.hide_respawn()


func _finish() -> void:
	ended = true
	Game.end_match(_result_rows())


## Esc menu > Quit game. A player who quits forfeits: they drop out of the
## results, and if only one player is left that player wins. If the host quits,
## the match ends for everyone (there's no one else to run it).
func quit_match() -> void:
	if not Net.is_host():
		Game.leave_lobby("You left the match.")
		return
	if not ended:
		ended = true
		stats.erase(Net.my_id())
	Game.host_quit_match(_result_rows())


func _result_rows() -> Array:
	var rows := []
	for id in stats:
		if not Game.players.has(id):
			continue
		var ch := Game.char_of(id)
		var s: Dictionary = stats[id]
		rows.append({"id": id, "name": ch.name, "color": ch.color.to_html(false), "kills": s.kills,
			"deaths": s.deaths, "damage": s.damage, "shots": s.shots, "hits": s.hits, "best_streak": s.best_streak})
	rows.sort_custom(func(a, b):
		if a.kills != b.kills:
			return a.kills > b.kills
		if a.deaths != b.deaths:
			return a.deaths < b.deaths
		return a.damage > b.damage)
	return rows
