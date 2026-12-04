# Game: lobby and match state shared by every screen.
# The host owns the truth (who is in the lobby, who picked which character,
# HP, kills) and sends it to everyone else.
extends Node

signal lobby_changed          # players or settings changed: redraw lobby / select
signal message(text: String)  # a short notice for the current screen

const MENU := "res://scenes/menu.tscn"
const JOIN := "res://scenes/join.tscn"
const LOBBY := "res://scenes/lobby.tscn"
const SELECT := "res://scenes/select.tscn"
const MATCH := "res://scenes/match.tscn"
const RESULTS := "res://scenes/results.tscn"

# name, colour, colour name, portrait
const CHARACTERS := [
	{"name": "Arya", "color": Color("#E84A3C"), "color_name": "Red", "img": "res://assets/chars/arya.jpg"},
	{"name": "Vinay", "color": Color("#F2C14E"), "color_name": "Gold", "img": "res://assets/chars/vinay.jpg"},
	{"name": "Anagh", "color": Color("#2EC4B6"), "color_name": "Teal", "img": "res://assets/chars/anagh.jpg"},
	{"name": "Abhyudeet", "color": Color("#8AC926"), "color_name": "Lime", "img": "res://assets/chars/abhyudeet.jpg"},
	{"name": "Tan", "color": Color("#9B5DE5"), "color_name": "Violet", "img": "res://assets/chars/tan.jpg"},
	{"name": "Smit", "color": Color("#FF5DA2"), "color_name": "Pink", "img": "res://assets/chars/smit.jpg"},
	{"name": "Aryan", "color": Color("#3A86FF"), "color_name": "Blue", "img": "res://assets/chars/aryan.jpg"},
	{"name": "Rudransh", "color": Color("#EDEDED"), "color_name": "White", "img": "res://assets/chars/rudransh.jpg"},
]

const MATCH_TIMES := [5, 8, 10, 12, 15]

# peer id -> {"slot": int, "name": String, "char": int (-1 = none), "locked": bool}
var players := {}
var settings := {"minutes": 10, "mode": "DEATHMATCH", "map": "ALLEY WAY"}
var phase := "menu"           # menu, lobby, select, match, results
var last_results := []        # rows for the results screen
var match_minutes := 10
var pending_notice := ""      # shown by the next screen (e.g. "Host left the game")
var loaded_ids := {}          # host: players whose match scene has finished loading


func _ready() -> void:
	_setup_input()
	get_tree().root.theme = UI.make_theme()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	Net.joined.connect(_on_joined)
	Net.join_failed.connect(func(reason): message.emit(reason))
	Net.host_lost.connect(_on_host_lost)
	# Automated two-PC test (used while developing): run with  -- --autotest=host  or  --autotest=client
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autotest=") and ResourceLoader.exists("res://tests/autotest.gd"):
			var t: Node = load("res://tests/autotest.gd").new()
			t.role = a.get_slice("=", 1)
			add_child(t)


# Controls are added here so they work without touching Project Settings.
func _setup_input() -> void:
	var keys := {
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"dash": [KEY_SPACE, KEY_SHIFT], "reload": [KEY_R], "scores": [KEY_TAB],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	if not InputMap.has_action("fire"):
		InputMap.add_action("fire")
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("fire", mb)


func goto(scene: String) -> void:
	get_tree().call_deferred("change_scene_to_file", scene)


func char_of(peer_id: int) -> Dictionary:
	if players.has(peer_id) and players[peer_id].char >= 0:
		return CHARACTERS[players[peer_id].char]
	return {"name": "Player", "color": Color("#E8DFCC"), "color_name": "", "img": ""}


func display_name(peer_id: int) -> String:
	if not players.has(peer_id):
		return "?"
	var p: Dictionary = players[peer_id]
	return CHARACTERS[p.char].name if p.char >= 0 else p.name


func sorted_ids() -> Array:
	var ids := players.keys()
	ids.sort_custom(func(a, b): return players[a].slot < players[b].slot)
	return ids


func char_taken_by(idx: int) -> int:
	for id in players:
		if players[id].char == idx:
			return id
	return 0


# ------------------------------------------------------------------ lobby flow

func host_lobby() -> String:
	var err := Net.host()
	if err != "":
		return err
	players = {1: _new_player(1)}
	phase = "lobby"
	goto(LOBBY)
	return ""


func join_lobby(code: String) -> String:
	players.clear()
	return Net.join(code)


func leave_lobby(notice := "") -> void:
	Net.leave()
	players.clear()
	phase = "menu"
	pending_notice = notice
	goto(MENU)


func _new_player(id: int) -> Dictionary:
	var used := []
	for p in players.values():
		used.append(p.slot)
	var slot := 0
	while slot in used:
		slot += 1
	return {"slot": slot, "name": "Player %d" % (slot + 1), "char": -1, "locked": false}


func _on_joined() -> void:
	_request_join.rpc_id(1)


func _on_host_lost() -> void:
	if phase == "results":
		# Stay on the results screen; its Leave button goes back to the menu.
		Net.leave()
		message.emit("The host left. Press Leave when you're done.")
		return
	leave_lobby("The host closed the lobby.")


func _on_peer_connected(_id: int) -> void:
	pass  # the new player introduces itself with _request_join


func _on_peer_disconnected(id: int) -> void:
	if not Net.is_host():
		return
	var who := display_name(id)
	if players.erase(id):
		_broadcast_lobby()
		message.emit("%s left the match." % who if phase == "match" else "A player left.")


@rpc("any_peer", "reliable")
func _request_join() -> void:
	if not Net.is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	if phase != "lobby":
		_refuse.rpc_id(id, "That match has already started.")
		return
	if players.size() >= Net.MAX_PLAYERS:
		_refuse.rpc_id(id, "That lobby is full (8 / 8).")
		return
	players[id] = _new_player(id)
	_broadcast_lobby()


@rpc("authority", "reliable")
func _refuse(reason: String) -> void:
	leave_lobby(reason)


func _broadcast_lobby() -> void:
	_sync_lobby.rpc(players, settings, phase)
	lobby_changed.emit()


@rpc("authority", "reliable")
func _sync_lobby(p: Dictionary, s: Dictionary, ph: String) -> void:
	players = p
	settings = s
	var scene_for := {"lobby": LOBBY, "select": SELECT}
	if ph != phase and scene_for.has(ph):
		goto(scene_for[ph])
	elif phase == "menu" and ph == "lobby":
		goto(LOBBY)
	phase = ph
	lobby_changed.emit()


func set_match_minutes(m: int) -> void:
	if Net.is_host() and m in MATCH_TIMES:
		settings.minutes = m
		_broadcast_lobby()


## Host only: move everyone from the waiting room to character select.
func open_character_select() -> void:
	if not Net.is_host():
		return
	for p in players.values():
		p.locked = false
		p.char = -1
	phase = "select"
	_broadcast_lobby()
	goto(SELECT)


## Host only: back to the waiting room (from results).
func back_to_lobby() -> void:
	if not Net.is_host():
		return
	phase = "lobby"
	for p in players.values():
		p.locked = false
		p.char = -1
	_broadcast_lobby()
	goto(LOBBY)


func pick_character(idx: int) -> void:
	_request_pick.rpc_id(1, idx)


func lock_in() -> void:
	_request_lock.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _request_pick(idx: int) -> void:
	if not Net.is_host() or phase != "select":
		return
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id) or players[id].locked:
		return
	if idx < 0 or idx >= CHARACTERS.size():
		return
	var owner_id := char_taken_by(idx)
	if owner_id != 0 and owner_id != id:
		return
	players[id].char = idx
	_broadcast_lobby()


@rpc("any_peer", "call_local", "reliable")
func _request_lock() -> void:
	if not Net.is_host() or phase != "select":
		return
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id) or players[id].char < 0:
		return
	players[id].locked = true
	_broadcast_lobby()


## Host only. Players who haven't picked get a free character.
func start_match() -> void:
	if not Net.is_host() or phase != "select":
		return
	if players[1].locked == false:
		return
	var free := []
	for i in CHARACTERS.size():
		if char_taken_by(i) == 0:
			free.append(i)
	free.shuffle()
	for id in players:
		if players[id].char < 0:
			players[id].char = free.pop_back()
		players[id].locked = true
	phase = "match"
	_begin_match.rpc(players, settings)


@rpc("authority", "call_local", "reliable")
func _begin_match(p: Dictionary, s: Dictionary) -> void:
	players = p
	settings = s
	match_minutes = s.minutes
	phase = "match"
	loaded_ids.clear()
	goto(MATCH)


## Called by the match scene once it is ready on this PC.
func report_match_loaded() -> void:
	_match_loaded.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _match_loaded() -> void:
	if Net.is_host():
		loaded_ids[multiplayer.get_remote_sender_id()] = true


## Host only: called by the match when the timer runs out.
func end_match(rows: Array) -> void:
	if not Net.is_host():
		return
	_show_results.rpc(rows)
	# The host leaves the match a moment later, so late packets from players still find it.
	phase = "results"
	get_tree().create_timer(0.4).timeout.connect(_show_results.bind(rows))


## Host only: the host quit from the Esc menu. Everyone else gets the results
## (without the host), then the host goes back to the menu.
func host_quit_match(rows: Array) -> void:
	if not Net.is_host():
		return
	if players.size() > 1:
		_show_results.rpc(rows)
		phase = "results"
		get_tree().create_timer(0.5).timeout.connect(leave_lobby.bind("You left the match."))
	else:
		leave_lobby("You left the match.")


@rpc("authority", "reliable")
func _show_results(rows: Array) -> void:
	last_results = rows
	phase = "results"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	goto(RESULTS)
