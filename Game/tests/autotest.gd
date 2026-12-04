# Drives a host and a client through lobby -> select -> match -> results and
# prints what happened. Not part of the game; run from the command line.
extends Node

var role := "host"
var t := 0.0
var step := 0
var log_hp := 0.0


func say(s: String) -> void:
	print("[%s %.1f] %s" % [role, t, s])


func _ready() -> void:
	say("autotest start")


func _process(delta: float) -> void:
	t += delta
	var scene := get_tree().current_scene
	var sname: String = scene.name if scene else ""
	if role == "lights":
		_lights(sname, scene)
		return
	if role == "tilt":
		_tilt(sname, scene)
		return
	if role == "ui":
		_ui(sname, scene)
		return
	if role == "heal":
		_heal(sname, scene)
		return
	if role.begins_with("fq"):
		_fq(sname, scene)
		if t > 60:
			say("TIMEOUT fq step=%d scene=%s" % [_f, sname]); get_tree().quit(1)
		return
	if role == "shots":
		_shots(sname, scene)
		return
	if role == "abil":
		_abil(sname, scene)
		if t > 120:
			say("TIMEOUT abil")
			get_tree().quit(1)
		return
	if role == "host":
		_host(sname, scene)
	else:
		_client(sname, scene)
	if t > 160:
		say("TIMEOUT step=%d scene=%s" % [step, sname])
		get_tree().quit(1)


func _host(sname: String, scene: Node) -> void:
	match step:
		0:
			if sname == "Menu" and t > 0.5:
				var err := Game.host_lobby()
				say("host_lobby -> '%s' code=%s ip=%s" % [err, Net.lobby_code, Net.host_ip])
				step = 1
		1:
			if Game.players.size() >= 2 and sname == "Lobby":
				say("players in lobby: %s" % str(Game.players))
				Game.set_match_minutes(5)
				Game.open_character_select()
				step = 2
		2:
			if sname == "Select":
				Game.pick_character(7)
				Game.lock_in()
				step = 3
		3:
			var all := true
			for p in Game.players.values():
				all = all and p.locked
			if all:
				say("all locked: %s" % str(Game.players))
				Game.start_match()
				step = 4
		4:
			if sname == "Match" and scene.running:
				say("match running")
				scene.time_left = 12.0
				step = 5
		5:
			if sname == "Results":
				step = 6
			if sname != "Match":
				return
			var me: Player = scene.me
			if not me.alive:
				return
			if Engine.get_physics_frames() % 20 == 0 and scene.bullets.get_child_count() > 0:
				var b: Bullet = scene.bullets.get_child(0)
				say("bullet: head=%s dir=%s travelled=%.0f dead=%s bounces_left=%d free=%s" % [b.head().round(), b.dir, b.travelled, b.dead, b.bounces_left, me._space_free(me.position)])
			var other: Player = null
			for id in scene.players:
				if id != Net.my_id():
					other = scene.players[id]
			if other:
				if not get_meta("placed", false):
					set_meta("placed", true)
					for i in 16:
						var cand: Vector2 = other.position + Vector2.RIGHT.rotated(TAU * i / 16) * 250
						var q := PhysicsRayQueryParameters2D.create(cand, other.position, 1)
						if me._space_free(cand) and me.get_world_2d().direct_space_state.intersect_ray(q).is_empty():
							me.position = cand
							say("placed at %s" % cand)
							break
				me.aim_at = other.position
				# walk towards them a bit, and shoot
				Input.action_press("fire")
				if t - log_hp > 1.0:
					log_hp = t
					say("me=%s other=%s hp(other)=%d alive=%s ammo=%d/%d kills=%s" % [me.position.round(), other.position.round(),
						other.hp, other.alive, me.ammo, me.reserve, str(scene.stats[Net.my_id()].kills)])
			if sname == "Results":
				step = 6
		6:
			pass
	if sname == "Results" and step < 7:
		Input.action_release("fire")
		say("RESULTS: %s" % str(Game.last_results))
		step = 7
		get_tree().create_timer(1.0).timeout.connect(func(): get_tree().quit(0))


func _client(sname: String, scene: Node) -> void:
	match step:
		0:
			if sname == "Menu" and t > 1.5:
				var code := Net.code_from_ip(Net.get_lan_ip())
				var err := Game.join_lobby(code)
				say("join %s (%s) -> '%s'" % [code, Net.ip_from_code(code), err])
				step = 1
		1:
			if sname == "Select":
				Game.pick_character(7)   # taken by host: should be refused
				step = 2
				log_hp = t
		2:
			if t - log_hp > 0.5:
				say("after trying a taken pick: my char=%d" % Game.players[Net.my_id()].char)
				Game.pick_character(2)
				Game.lock_in()
				step = 3
		3:
			if sname == "Match" and scene.running:
				say("match running, my pos %s" % scene.me.position)
				step = 4
		4:
			# stay still, then test the portal: walk off the top edge
			if sname == "Results":
				step = 5
			if sname != "Match":
				return
			var me: Player = scene.me
			if t > 9.0 and not get_meta("ported", false) and me.alive:
				set_meta("ported", true)
				me.position = Vector2(me.position.x, 4)
				Input.action_press("move_up")
			if t > 9.3:
				Input.action_release("move_up")
			if t - log_hp > 1.0:
				log_hp = t
				say("my hp=%d alive=%s pos=%s dash=%s" % [scene.me.hp, scene.me.alive, scene.me.position.round(), scene.me.has_dash])
			if sname == "Results":
				step = 5
	if sname == "Results" and step < 9:
		say("RESULTS (client): %s" % str(Game.last_results))
		step = 9
		get_tree().create_timer(0.5).timeout.connect(func(): get_tree().quit(0))


# ---- role "shots": walk through every screen alone and save screenshots to /tmp/shots
var _shot_i := 0
func _shots(sname: String, scene: Node) -> void:
	var plan := [
		[1.0, func(): pass, "menu"],
		[0.3, func(): Game.goto(Game.JOIN), ""],
		[0.6, func(): pass, "join"],
		[0.3, func(): Game.host_lobby(), ""],
		[0.8, func(): pass, "lobby"],
		[0.3, func(): Game.open_character_select(), ""],
		[0.8, func(): pass, "select"],
		[0.3, func(): Game.pick_character(5); Game.lock_in(), ""],
		[0.6, func(): pass, "select_host_locked"],
		[0.3, func(): Game.start_match(), ""],
		[1.5, func(): _aim_and_fire(true), ""],
		[0.25, func(): pass, "hud"],
		[0.1, func(): _aim_and_fire(false), ""],
		[0.3, func(): get_tree().current_scene.hud.show_respawn(1); get_tree().current_scene.hud.kill_feed(1, 1), "respawn"],
		[0.2, func(): get_tree().current_scene.time_left = 0.1, ""],
		[1.0, func(): pass, "results"],
		[0.2, func(): get_tree().quit(0), ""],
	]
	if _shot_i >= plan.size():
		return
	var item: Array = plan[_shot_i]
	if t >= item[0]:
		t = 0.0
		item[1].call()
		if item[2] != "":
			DirAccess.make_dir_recursive_absolute("/tmp/shots")
			get_viewport().get_texture().get_image().save_png("/tmp/shots/%02d_%s.png" % [_shot_i, item[2]])
			say("shot " + item[2])
		_shot_i += 1


func _aim_and_fire(on: bool) -> void:
	var m = get_tree().current_scene
	if m and "me" in m and m.me:
		m.me.aim_at = m.me.position + Vector2(300, -120)
	if on:
		Input.action_press("fire")
	else:
		Input.action_release("fire")


# ---- role "lights": shoot a parked car until its headlights break
var _li := 0
func _lights(sname: String, scene: Node) -> void:
	if _li == 0 and sname == "Menu" and t > 0.5:
		Game.host_lobby(); _li = 1
	elif _li == 1 and sname == "Lobby":
		Game.open_character_select(); _li = 2
	elif _li == 2 and sname == "Select" and t > 1.5:
		Game.pick_character(1); Game.lock_in(); Game.start_match(); _li = 3
	elif _li == 3 and sname == "Match" and scene.running:
		var car: Dictionary = scene.MapData.CARS[4]
		var lamp: Vector2 = (car.lights[0] + car.lights[1]) / 2
		scene.me.position = lamp + car.dir * 150
		scene.me.aim_at = lamp - car.dir * 40
		t = 0.0; _li = 4
	elif _li == 4 and t > 0.6:
		_save(scene, "lights_on"); Input.action_press("fire"); t = 0.0; _li = 5
	elif _li == 5 and t > 2.0:
		Input.action_release("fire")
		say("car hits=%s on=%s" % [str(scene.car_hits), str(scene.car_lights.map(func(c): return c.on))])
		_save(scene, "lights_breaking"); t = 0.0; _li = 6
	elif _li == 6 and t > 1.2:
		_save(scene, "lights_off")
		scene.me.position = Vector2(1880, 1880)
		t = 0.0; _li = 7
	elif _li == 7 and t > 0.5:
		_save(scene, "corner_edge"); Input.action_press("scores"); t = 0.0; _li = 8
	elif _li == 8 and t > 0.3:
		_save(scene, "board"); get_tree().quit(0)


# ---- role "tilt": solo match, screenshots of the 2.5D view (behind / in front of a tall prop, firing)
var _tl := 0
var _box := Rect2()
func _tilt(sname: String, scene: Node) -> void:
	if _tl == 0 and sname == "Menu" and t > 0.5:
		Game.host_lobby(); _tl = 1
	elif _tl == 1 and sname == "Lobby":
		Game.open_character_select(); _tl = 2
	elif _tl == 2 and sname == "Select" and t > 1.5:
		Game.pick_character(3); Game.lock_in(); Game.start_match(); _tl = 3
	elif _tl == 3 and sname == "Match" and scene.running:
		var best := 0
		for i in scene.MapData.HEIGHTS.size():
			var r := Rect2(scene.MapData.WALLS[i][0], Vector2.ZERO)
			for v in scene.MapData.WALLS[i]:
				r = r.expand(v)
			if scene.MapData.HEIGHTS[i] >= scene.MapData.HEIGHTS[best] and r.size.x > 150 and r.position.y > 300:
				best = i; _box = r
		scene.me.position = Vector2(_box.get_center().x, _box.position.y - 26)
		scene.me.aim_at = scene.me.position + Vector2(-200, -60)
		t = 0.0; _tl = 4
	elif _tl == 4 and t > 0.6:
		say("me vis=%s alive=%s sheet=%s pos=%s cam=%s" % [scene.me.visible, scene.me.alive, scene.me.sheet, scene.me.position, scene.camera.get_screen_center_position()])
		_save(scene, "tilt_behind")
		scene.me.position = Vector2(_box.get_center().x, _box.end.y + 30)
		scene.me.aim_at = scene.me.position + Vector2(300, 120)
		t = 0.0; _tl = 5
	elif _tl == 5 and t > 0.6:
		_save(scene, "tilt_front"); Input.action_press("fire"); t = 0.0; _tl = 6
	elif _tl == 6 and t > 0.25:
		_save(scene, "tilt_firing"); Input.action_release("fire")
		scene._set_hp(Net.my_id(), 30, true, scene.me.position + Vector2(-150, 40))
		t = 0.0; _tl = 7
	elif _tl == 7 and t > 0.12:
		_save(scene, "blood_lowhp"); t = 0.0; _tl = 8
	elif _tl == 8 and t > 1.0:
		_save(scene, "blood_stains"); get_tree().quit(0)


func _save(_scene: Node, n: String) -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	get_viewport().get_texture().get_image().save_png("/tmp/shots/%s.png" % n)
	say("shot " + n)


# ---- role "abil": host cycles through abilities and combos, shooting the client
const A = preload("res://game/abilities.gd")
var _ab := 0
var _tests := [[A.RICOCHET], [A.PIERCING], [A.SPLITTER], [A.PHANTOM], [A.BOOMERANG], [A.SEEKER],
	[A.LONG_SHOT], [A.TWIN], [A.SHOTGUN], [A.CLUSTER], [A.FROST], [A.INCENDIARY], [A.GRAVITY],
	[A.BIG_BORE], [A.SHOCK], [A.TWIN, A.SHOTGUN], [A.SPLITTER, A.RICOCHET], [A.PHANTOM, A.SEEKER],
	[A.CLUSTER, A.GRAVITY], [A.SHOTGUN, A.INCENDIARY], [A.RICOCHET, A.PHANTOM]]
var _ti := 0
var _hp0 := 0
func _abil(sname: String, scene: Node) -> void:
	if _ab == 0 and sname == "Menu" and t > 0.5:
		Game.host_lobby(); _ab = 1
	elif _ab == 1 and Game.players.size() >= 2 and sname == "Lobby":
		Game.open_character_select(); _ab = 2
	elif _ab == 2 and sname == "Select":
		Game.pick_character(7); Game.lock_in(); _ab = 3
	elif _ab == 3:
		if Game.players[Net.my_id()].char != 7:
			Game.pick_character(7); Game.lock_in()
		var all := true
		for p in Game.players.values():
			all = all and p.locked
		if all:
			Game.start_match(); _ab = 4
	elif _ab == 4 and sname == "Match" and scene.running:
		scene.time_left = 300.0
		scene._wave_in = 0.3
		t = 0.0; _ab = 5
	elif _ab == 5 and t > 1.0:
		say("pickups on map: %s" % str(scene.pickups.keys().map(func(k): return A.LIST[scene.pickups[k].ability].name)))
		var me: Player = scene.me
		me.position = A.SPOTS[0] + Vector2(70, 0)
		_save(scene, "pickups")
		t = 0.0; _ab = 6
	elif _ab == 6 and t > 0.4:
		scene.me.position = A.SPOTS[0]
		t = 0.0; _ab = 7
	elif _ab == 7 and t > 0.5:
		say("held after walking onto pickup: %s" % str(scene.held[Net.my_id()]))
		_save(scene, "hud_slots")
		t = 0.0; _ab = 8
	elif _ab == 8:
		_abil_round(scene)


func _abil_round(scene: Node) -> void:
	var me: Player = scene.me
	var other: Player = null
	var oid := 0
	for id in scene.players:
		if id != Net.my_id():
			other = scene.players[id]; oid = id
	if not other.alive:
		return
	if t < 0.05:
		if _ti >= _tests.size():
			Input.action_release("fire")
			say("ABIL DONE")
			scene._finish()
			get_tree().create_timer(1.0).timeout.connect(func(): get_tree().quit(0))
			_ab = 9
			return
		# reset target and our gun, then hand ourselves the abilities
		scene.hp[oid] = Tuning.MAX_HP
		scene._set_hp.rpc(oid, Tuning.MAX_HP, false)
		scene.shield[oid] = false
		scene.held[Net.my_id()] = []
		for a in _tests[_ti]:
			scene._give(Net.my_id(), a)
		me.ammo = 25; me.reserve = 50; me.reload_left = 0.0
		if true:
			for i in 16:
				var cand: Vector2 = other.position + Vector2.RIGHT.rotated(TAU * i / 16) * 230
				if cand.x < 40 or cand.y < 40 or cand.x > Tuning.ARENA - 40 or cand.y > Tuning.ARENA - 40:
					continue
				var q := PhysicsRayQueryParameters2D.create(cand, other.position, 1)
				if me._space_free(cand) and me.get_world_2d().direct_space_state.intersect_ray(q).is_empty():
					set_meta("spot", cand); break
		me.position = get_meta("spot", me.position)
		_hp0 = Tuning.MAX_HP
		t = 0.06
	me.aim_at = other.position
	if t < 0.9:
		Input.action_press("fire")
	else:
		Input.action_release("fire")
	if t > 0.5 and t < 0.52 and _ti in [2, 8, 9, 11, 12, 15]:
		_save(scene, "abil_%d" % _ti)
	if t > 1.6:
		var names: Array = _tests[_ti].map(func(a): return A.LIST[a].name)
		say("   host view: hp=%s shield=%s dead=%s other.alive=%s me=%s other=%s" % [scene.hp[oid], scene.shield[oid], scene.dead[oid], other.alive, me.position.round(), other.position.round()])
		say("%-32s held=%s dmg_to_target=%d slowed=%s bullets=%d fx=%d" % [str(names),
			str(scene.held[Net.my_id()].map(func(h): return A.LIST[h.a].name)),
			_hp0 - other.hp, str(other.slow_left > 0.0), scene.bullets.get_child_count(), scene.fx_layer.get_child_count()])
		_ti += 1
		t = 0.0


# ---- role "ui": screenshots of the menu, settings, in-game timer, Esc menu and results
var _u := 0
func _ui(sname: String, scene: Node) -> void:
	if _u == 0 and sname == "Menu" and t > 0.8:
		_save(scene, "ui_menu"); scene._show_settings(); t = 0.0; _u = 1
	elif _u == 1 and t > 0.3:
		_save(scene, "ui_settings"); scene._close_overlay()
		Game.host_lobby(); _u = 2
	elif _u == 2 and sname == "Lobby":
		Game.open_character_select(); _u = 3
	elif _u == 3 and sname == "Select" and t > 1.5:
		Game.pick_character(3); Game.lock_in(); Game.start_match(); _u = 4
	elif _u == 4 and sname == "Match" and scene.running:
		t = 0.0; _u = 5
	elif _u == 5 and t > 0.8:
		_save(scene, "ui_timer")
		var ev := InputEventAction.new(); ev.action = "ui_cancel"; ev.pressed = true
		Input.parse_input_event(ev); t = 0.0; _u = 6
	elif _u == 6 and t > 0.3:
		say("menu open=%s" % scene.hud.menu_open)
		_save(scene, "ui_pause"); scene.hud._show_pause_settings(); t = 0.0; _u = 7
	elif _u == 7 and t > 0.3:
		_save(scene, "ui_pause_settings")
		var ev := InputEventAction.new(); ev.action = "ui_cancel"; ev.pressed = true
		Input.parse_input_event(ev); t = 0.0; _u = 8
	elif _u == 8 and t > 0.3:
		say("menu open after esc=%s" % scene.hud.menu_open)
		scene.time_left = 0.5; _u = 9
	elif _u == 9 and sname == "Results" and t > 1.0:
		_save(scene, "ui_results"); get_tree().quit(0)


# ---- roles "fq_host_<who>" / "fq_client_<who>": 2-player match where <who>
# (host or client) quits from the Esc menu. The other one should get the results.
var _f := 0
func _fq(sname: String, scene: Node) -> void:
	var is_host := role.begins_with("fq_host")
	var quitter := role.ends_with("_host")
	var i_quit := quitter == is_host
	if _f == 0 and sname == "Menu" and t > (0.5 if is_host else 2.0):
		if is_host:
			Game.host_lobby()
		else:
			Game.join_lobby(Net.code_from_ip(Net.get_lan_ip()))
		_f = 1
	elif _f == 1 and is_host and sname == "Lobby" and Game.players.size() >= 2:
		Game.open_character_select(); _f = 2
	elif _f == 1 and not is_host and sname == "Select":
		Game.pick_character(2); Game.lock_in(); _f = 3
	elif _f == 2 and sname == "Select" and Game.players.size() >= 2 and Game.players.values().all(func(p): return p.locked or p.char < 0):
		Game.pick_character(7); Game.lock_in()
		get_tree().create_timer(0.5).timeout.connect(Game.start_match); _f = 3
	elif _f == 3 and sname == "Match" and scene.running:
		t = 0.0; _f = 4
	elif _f == 4 and t > 2.0:
		if i_quit:
			say("quitting from the Esc menu")
			scene.quit_match()
			_f = 5
		else:
			_f = 6
	elif _f == 5 and sname == "Menu":
		say("QUITTER back at menu, notice='%s' phase=%s" % [Game.pending_notice, Game.phase])
		t = 0.0; _f = 7
	elif _f == 6 and sname == "Results":
		say("WINNER sees results: %s" % str(Game.last_results.map(func(r): return r.name)))
		t = 0.0; _f = 8
	elif _f == 7 and t > 1.0:
		get_tree().quit(0)
	elif _f == 8 and t > 2.0:
		say("still on %s after 2 s" % sname); get_tree().quit(0)


# ---- role "heal": solo match. Die, respawn, walk onto your own heal pack.
var _h := 0
var _pack_pos := Vector2.ZERO
func _heal(sname: String, scene: Node) -> void:
	if _h == 0 and sname == "Menu" and t > 0.5:
		Game.host_lobby(); _h = 1
	elif _h == 1 and sname == "Lobby":
		Game.open_character_select(); _h = 2
	elif _h == 2 and sname == "Select" and t > 1.5:
		Game.pick_character(5); Game.lock_in(); Game.start_match(); _h = 3
	elif _h == 3 and sname == "Match" and scene.running and t > 0.5:
		var id := Net.my_id()
		scene.shield[id] = false
		scene.me.position = Vector2(960, 700)
		_pack_pos = scene.me.position
		scene.host_damage(id, id, 999, true)
		say("died, packs=%d" % scene.heal_packs.size())
		t = 0.0; _h = 4
	elif _h == 4 and t > 0.4:
		_h = 5
		scene.camera.position = _pack_pos
		scene.hud._respawn.visible = false
		await get_tree().process_frame
		await get_tree().process_frame
		_save(scene, "heal_pack"); scene.hud._respawn.visible = true
	elif _h == 5 and scene.me.alive:
		var id := Net.my_id()
		scene.hp[id] = 30; scene._set_hp.rpc(id, 30, false)
		scene.me.ammo = 3; scene.me.reserve = 0
		say("respawned, hp=30 ammo=3/0, walking onto the pack (life %.1f)" % scene.heal_packs.values()[0].life)
		scene.me.position = _pack_pos
		t = 0.0; _h = 6
	elif _h == 6 and t > 0.5:
		say("after pack: hp=%d ammo=%d/%d packs=%d" % [scene.me.hp, scene.me.ammo, scene.me.reserve, scene.heal_packs.size()])
		_save(scene, "heal_taken")
		var id := Net.my_id()
		scene.shield[id] = false
		scene.host_damage(id, id, 999, true)
		t = 0.0; _h = 7
	elif _h == 7 and t > 7.6:
		say("pack left alone 7.6 s: packs=%d" % scene.heal_packs.size())
		get_tree().quit(0)
