# Main menu (Design/UI/01_menu.png)
extends Control

var _overlay: Control


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UI.fill(self, UI.NIGHT)
	UI.arena_bg(self)
	var shade := TextureRect.new()   # dark on the left, fading to the right
	var g := Gradient.new()
	g.set_color(0, Color(0.07, 0.063, 0.063, 0.96))
	g.add_point(0.55, Color(0.07, 0.063, 0.063, 0.55))
	g.set_color(g.get_point_count() - 1, Color(0.07, 0.063, 0.063, 0.15))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	UI.add_corners(self)

	var s := UI.stage(self)
	UI.place(s, UI.label("Build 0.1", "cap", 13, Color(UI.INK, 0.8)), Vector2(54, 46))
	UI.place(s, UI.status("LAN lobbies"), Vector2(1250, 46))
	UI.place(s, UI.label("Every player for themselves", "cap", 16, UI.RUST), Vector2(134, 150))
	UI.place(s, UI.label("GUNGAME", "big", 150), Vector2(128, 132))
	UI.place(s, UI.label("OFFLINE", "big", 150, UI.RUST), Vector2(190, 264))
	var line := ColorRect.new()
	line.color = Color(UI.INK, 0.25)
	line.size = Vector2(480, 2)
	UI.place(s, line, Vector2(134, 472))
	var tag := UI.label("Grab power-ups. Rack up kills.\nTop the board. Top of the hill.", "typ", 17, Color(UI.INK, 0.85))
	UI.place(s, tag, Vector2(134, 490))

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	UI.place(s, col, Vector2(134, 575))
	var host_btn := UI.button("HOST LOBBY", "01", "pri", Vector2(420, 72))
	var join_btn := UI.button("JOIN LOBBY", "02", "out")
	var how_btn := UI.button("HOW TO PLAY", "03")
	var set_btn := UI.button("SETTINGS", "04")
	for b in [host_btn, join_btn, how_btn, set_btn]:
		col.add_child(b)
	host_btn.pressed.connect(_on_host)
	join_btn.pressed.connect(func(): Game.goto(Game.JOIN))
	how_btn.pressed.connect(_show_how_to_play)
	set_btn.pressed.connect(_show_settings)

	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 22)
	for pair in [["WASD", "MOVE"], ["MOUSE", "AIM"], ["LMB", "FIRE"], ["SPACE", "DASH"]]:
		var k := HBoxContainer.new()
		k.add_theme_constant_override("separation", 6)
		k.add_child(UI.label(pair[0], "text", 16))
		var small := UI.label(pair[1], "text", 12, UI.MUTED)
		small.size_flags_vertical = Control.SIZE_SHRINK_END
		k.add_child(small)
		keys.add_child(k)
	UI.place(s, keys, Vector2(1062, 836))

	if Game.pending_notice != "":
		UI.toast(self, Game.pending_notice)
		Game.pending_notice = ""


func _on_host() -> void:
	var err := Game.host_lobby()
	if err != "":
		UI.toast(self, err)


func _close_overlay() -> void:
	if _overlay:
		_overlay.queue_free()
		_overlay = null


func _make_overlay(title: String) -> Control:
	_close_overlay()
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)
	UI.fill(_overlay, Color(0.055, 0.047, 0.043, 0.85))
	var s := UI.stage(_overlay)
	var p := UI.panel(Rect2(420, 190, 600, 520))
	s.add_child(p)
	UI.place(p, UI.label(title, "big", 48), Vector2(48, 36))
	var back := UI.button("BACK", "ESC", "out", Vector2(504, 60))
	UI.place(p, back, Vector2(48, 424))
	back.pressed.connect(_close_overlay)
	return p


func _show_how_to_play() -> void:
	var p := _make_overlay("HOW TO PLAY")
	var t := UI.label(
		"WASD        move\nMouse       aim\nLeft click  fire (hold)\nR           reload\nSpace/Shift dash\nTab         scores\n\n" +
		"Free for all. Most kills when the\ntimer runs out wins. Walk off an edge\nto come back on the other side (-10 HP).",
		"typ", 18, Color(UI.INK, 0.85))
	UI.place(p, t, Vector2(48, 110))


func _show_settings() -> void:
	var p := _make_overlay("SETTINGS")
	var fs := UI.button("FULLSCREEN", "ON" if _is_fullscreen() else "OFF", "out", Vector2(504, 64))
	UI.place(p, fs, Vector2(48, 130))
	fs.pressed.connect(func():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if _is_fullscreen()
			else DisplayServer.WINDOW_MODE_FULLSCREEN)
		_show_settings())


func _is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_close_overlay()
