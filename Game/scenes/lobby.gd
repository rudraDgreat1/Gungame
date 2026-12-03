# Waiting room (Design/UI/03_lobby.png host view, 03b_lobby_player.png player view)
extends Control

var _s: Control
var _slots: VBoxContainer
var _count: Label
var _time_big: Label
var _time_row: HBoxContainer


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UI.fill(self, UI.NIGHT)
	UI.add_corners(self)
	_s = UI.stage(self)
	var host := Net.is_host()

	var leave := Button.new()
	leave.flat = true
	leave.focus_mode = Control.FOCUS_NONE
	leave.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	leave.add_child(UI.label("← Leave lobby", "cap", 15))
	leave.size = Vector2(200, 30)
	UI.place(_s, leave, Vector2(64, 44))
	leave.pressed.connect(func(): Game.leave_lobby())

	UI.place(_s, UI.status("Lobby open"), Vector2(1258, 48))
	UI.place(_s, UI.label("Lobby · you are the host" if host else "Lobby", "cap", 15, UI.RUST), Vector2(64, 96))
	UI.place(_s, UI.label("WAITING FOR PLAYERS", "big", 64), Vector2(64, 112))

	# Lobby code
	var code_p := UI.panel(Rect2(64, 230, 560, 230))
	_s.add_child(code_p)
	UI.place(code_p, UI.label("Lobby code", "lbl", 13), Vector2(32, 28))
	var code := UI.label(Net.pretty_code(Net.lobby_code), "big", 88)
	var fv := FontVariation.new()
	fv.base_font = UI.font("anton")
	fv.spacing_glyph = 6
	code.add_theme_font_override("font", fv)
	UI.place(code_p, code, Vector2(32, 34))
	var copy := UI.button("COPY CODE", "", "pri", Vector2(117, 42), 15, true)
	UI.place(code_p, copy, Vector2(32, 152))
	copy.pressed.connect(func():
		DisplayServer.clipboard_set(Net.pretty_code(Net.lobby_code))
		UI.toast(self, "Code copied."))
	var share := UI.label("Share this with your crew.\nLAN address " + Net.host_ip, "typ", 13, Color(UI.INK, 0.65))
	UI.place(code_p, share, Vector2(168, 156))

	# Players
	var pl := UI.panel(Rect2(64, 480, 560, 350))
	_s.add_child(pl)
	UI.place(pl, UI.label("Players", "lbl", 13), Vector2(32, 24))
	_count = UI.label("", "cap", 15)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count.size = Vector2(100, 20)
	UI.place(pl, _count, Vector2(428, 22))
	_slots = VBoxContainer.new()
	_slots.add_theme_constant_override("separation", 0)
	_slots.size = Vector2(496, 280)
	UI.place(pl, _slots, Vector2(32, 56))

	# Match settings
	var ms := UI.panel(Rect2(660, 230, 716, 540))
	_s.add_child(ms)
	UI.place(ms, UI.label("Match settings", "lbl", 13), Vector2(36, 28))
	if host:
		var tag := UI.label("Host can edit", "cap", 12, UI.RUST)
		var tagbox := PanelContainer.new()
		var sb := UI.box(Color(0, 0, 0, 0), UI.RUST, 1)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		tagbox.add_theme_stylebox_override("panel", sb)
		tagbox.add_child(tag)
		UI.place(ms, tagbox, Vector2(540, 22))
	UI.place(ms, UI.label("Game mode", "lbl", 13), Vector2(36, 70))
	ms.add_child(_field(Vector2(36, 96), _setting("mode")))
	UI.place(ms, UI.label("Match time", "lbl", 13), Vector2(36, 174))
	_time_big = UI.label("", "big", 56)
	UI.place(ms, _time_big, Vector2(36, 176))
	var mins := UI.label("minutes", "lbl", 13)
	UI.place(ms, mins, Vector2(166, 230))
	_time_row = HBoxContainer.new()
	_time_row.add_theme_constant_override("separation", 8)
	UI.place(ms, _time_row, Vector2(36, 258))
	UI.place(ms, UI.label("Map", "lbl", 13), Vector2(36, 330))
	ms.add_child(_field(Vector2(36, 354), _setting("map")))
	var div := ColorRect.new()
	div.color = Color(UI.INK, 0.12)
	div.size = Vector2(644, 1)
	UI.place(ms, div, Vector2(36, 436))
	UI.place(ms, UI.label("Players", "lbl", 12), Vector2(36, 452))
	UI.place(ms, UI.label("UP TO 8", "text", 20), Vector2(36, 466))

	if host:
		var go := UI.button("CHARACTER SELECT", "→", "pri", Vector2(360, 58), 24)
		UI.place(_s, go, Vector2(1016, 790))
		go.pressed.connect(Game.open_character_select)
	else:
		var wait := UI.button("WAITING FOR HOST", "", "ghost", Vector2(360, 58), 22)
		wait.disabled = true
		wait.mouse_default_cursor_shape = Control.CURSOR_ARROW
		UI.place(_s, wait, Vector2(1016, 790))

	Game.lobby_changed.connect(_refresh)
	Game.message.connect(func(t): UI.toast(self, t))
	_refresh()


func _setting(key: String) -> String:
	return str(Game.settings[key])


func _field(pos: Vector2, text: String) -> Panel:
	var f := Panel.new()
	f.position = pos
	f.size = Vector2(644, 64)
	f.add_theme_stylebox_override("panel", UI.box(UI.FIELD, Color(UI.INK, 0.2), 1))
	var l := UI.label(text, "big", 30)
	l.position = Vector2(20, 10)
	f.add_child(l)
	var arrow := UI.label("▾", "text", 22)
	arrow.position = Vector2(608, 16)
	f.add_child(arrow)
	return f


func _refresh() -> void:
	var host := Net.is_host()
	_count.text = "%d / 8" % Game.players.size()
	for c in _slots.get_children():
		c.queue_free()
	var ids := Game.sorted_ids()
	for i in 8:
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(496, 33)
		row.add_theme_constant_override("separation", 14)
		row.add_child(UI.label("%02d" % (i + 1), "text", 14, UI.MUTED))
		var name_l: Label
		var state_l := UI.label("", "lbl", 13)
		if i < ids.size():
			var id: int = ids[i]
			name_l = UI.label(Game.players[id].name, "text", 18)
			if id == 1:
				state_l.text = "HOST · YOU" if host else "HOST"
				state_l.add_theme_color_override("font_color", UI.RUST if host else UI.MUTED)
			elif id == Net.my_id():
				state_l.text = "YOU"
				state_l.add_theme_color_override("font_color", UI.RUST)
			else:
				state_l.text = "JOINED"
				state_l.add_theme_color_override("font_color", UI.MUTED)
		else:
			name_l = UI.label("Waiting for player…", "typ", 14, Color(UI.INK, 0.4))
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_l)
		row.add_child(state_l)
		_slots.add_child(row)
		var line := ColorRect.new()
		line.color = Color(UI.INK, 0.08)
		line.custom_minimum_size = Vector2(496, 1)
		_slots.add_child(line)

	_time_big.text = "%d:00" % Game.settings.minutes
	for c in _time_row.get_children():
		c.queue_free()
	for m in Game.MATCH_TIMES:
		var on: bool = m == Game.settings.minutes
		var b := UI.button("%d MIN" % m, "", "pri" if on else "out", Vector2(120, 52), 18, true)
		if not on:
			b.add_theme_stylebox_override("normal", UI.box(UI.FIELD, Color(UI.INK, 0.2), 1))
			b.modulate.a = 0.8
		b.disabled = not host
		if not host:
			b.mouse_default_cursor_shape = Control.CURSOR_ARROW
		b.pressed.connect(Game.set_match_minutes.bind(m))
		_time_row.add_child(b)
