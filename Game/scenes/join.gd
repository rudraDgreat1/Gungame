# Join lobby (Design/UI/02_join.png): type the host's 6-character code.
extends Control

var _input: LineEdit
var _boxes: Array[Label] = []
var _box_bgs: Array[Panel] = []
var _join_btn: Button
var _status: Label
var _busy := false


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UI.fill(self, UI.NIGHT)
	UI.arena_bg(self)
	UI.fill(self, Color(0.055, 0.047, 0.043, 0.8))
	UI.add_corners(self)
	var s := UI.stage(self)
	UI.place(s, UI.label("GUNGAME OFFLINE", "big", 28, Color(UI.INK, 0.6)), Vector2(54, 40))

	var p := UI.panel(Rect2(440, 225, 560, 450))
	s.add_child(p)
	UI.place(p, UI.label("Join lobby", "cap", 15, UI.RUST), Vector2(48, 44))
	UI.place(p, UI.label("ENTER THE CODE", "big", 52), Vector2(48, 64))
	UI.place(p, UI.label("Ask your host for the 6-character lobby code.", "typ", 15, Color(UI.INK, 0.75)), Vector2(48, 142))

	# Six boxes, with a dash after the third, like the mockup.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	UI.place(p, row, Vector2(48, 196))
	for i in 6:
		if i == 3:
			var dash := UI.label("–", "big", 32, UI.MUTED)
			dash.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			dash.custom_minimum_size = Vector2(20, 78)
			dash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(dash)
		var bg := Panel.new()
		bg.custom_minimum_size = Vector2(62, 78)
		bg.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(bg)
		var l := UI.label("", "big", 40)
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bg.add_child(l)
		_boxes.append(l)
		_box_bgs.append(bg)
		bg.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: _input.grab_focus())

	# The real text field is invisible; the boxes above show what's typed.
	_input = LineEdit.new()
	_input.max_length = 15   # room for a plain IP address too
	_input.modulate.a = 0.0
	_input.size = Vector2(10, 10)
	_input.position = Vector2(48, 196)
	_input.context_menu_enabled = false
	p.add_child(_input)
	_input.text_changed.connect(_on_text_changed)
	_input.text_submitted.connect(func(_t): _on_join())

	_status = UI.label("", "typ", 14, UI.MUTED)
	UI.place(p, _status, Vector2(48, 290))

	var back := UI.button("BACK", "ESC", "out", Vector2(225, 64))
	UI.place(p, back, Vector2(48, 340))
	back.pressed.connect(_on_back)
	_join_btn = UI.button("JOIN", "ENTER", "pri", Vector2(225, 64))
	UI.place(p, _join_btn, Vector2(287, 340))
	_join_btn.pressed.connect(_on_join)

	Game.message.connect(_on_message)
	_input.grab_focus.call_deferred()
	_on_text_changed("")


func _on_text_changed(t: String) -> void:
	var up := t.to_upper()
	if up != t:
		var caret := _input.caret_column
		_input.text = up
		_input.caret_column = caret
	var is_ip := "." in up
	var clean := up.replace("-", "").replace(" ", "")
	for i in 6:
		_boxes[i].text = "" if is_ip else (clean[i] if i < clean.length() else "")
		var active: bool = i == mini(clean.length(), 5) and not is_ip
		_box_bgs[i].add_theme_stylebox_override("panel",
			UI.box(UI.FIELD, UI.RUST if active else Color(UI.INK, 0.25), 2 if active else 1))
	_status.text = ("Joining by IP address: " + up) if is_ip else ""


func _on_join() -> void:
	if _busy:
		return
	var err := Game.join_lobby(_input.text)
	if err != "":
		_status.text = err
		_status.add_theme_color_override("font_color", UI.RUST)
		return
	_busy = true
	_status.text = "Connecting…"
	_status.add_theme_color_override("font_color", UI.MUTED)


func _on_message(text: String) -> void:
	_busy = false
	_status.text = text
	_status.add_theme_color_override("font_color", UI.RUST)


func _on_back() -> void:
	Net.leave()
	Game.goto(Game.MENU)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_back()
