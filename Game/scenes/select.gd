# Character select (Design/UI/04_select.png, 04b host start, 04c locked in)
# Everyone picks and presses Lock In. Once the host has locked in, their button
# becomes Start Game. Anyone who hasn't locked in by then keeps what they picked.
extends Control

var _s: Control
var _list: VBoxContainer
var _portrait: TextureRect
var _num: Label
var _name: Label
var _swatch: Panel
var _colour: Label
var _action: Button
var _status: Label
var _view := -1       # character shown in the middle


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UI.fill(self, UI.PAPER)
	_s = UI.stage(self)

	var back := Button.new()
	back.flat = true
	back.focus_mode = Control.FOCUS_NONE
	back.add_child(UI.label("← Leave", "cap", 15, UI.DARK))
	back.size = Vector2(140, 30)
	UI.place(_s, back, Vector2(64, 44))
	back.pressed.connect(func(): Game.leave_lobby())

	var sub := UI.label("Choose your fighter", "cap", 15, UI.RUST)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.size = Vector2(1440, 20)
	UI.place(_s, sub, Vector2(0, 34))
	var title := UI.label("WHO OWNS THE NIGHT?", "big", 64, UI.DARK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size = Vector2(1440, 80)
	UI.place(_s, title, Vector2(0, 46))

	# Left: list of all 8
	var scroll := ScrollContainer.new()
	scroll.size = Vector2(270, 690)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UI.place(_s, scroll, Vector2(64, 170))
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	_list.custom_minimum_size = Vector2(256, 0)
	scroll.add_child(_list)

	# Middle: big portrait
	var stage_bg := Panel.new()
	stage_bg.size = Vector2(570, 690)
	stage_bg.clip_contents = true
	stage_bg.add_theme_stylebox_override("panel", UI.box(Color("#05060b")))
	UI.place(_s, stage_bg, Vector2(364, 170))
	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait.size = Vector2(570, 745)
	_portrait.position = Vector2(0, -20)
	stage_bg.add_child(_portrait)
	var vignette := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.02, 0.024, 0.043, 0))
	g.add_point(0.6, Color(0.02, 0.024, 0.043, 0.0))
	g.set_color(g.get_point_count() - 1, Color(0.02, 0.024, 0.043, 0.85))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.55)
	gt.fill_to = Vector2(1.1, 1.1)
	vignette.texture = gt
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.size = stage_bg.size
	stage_bg.add_child(vignette)
	_num = UI.label("", "cap", 13, Color(UI.INK, 0.7))
	_num.position = Vector2(22, 18)
	stage_bg.add_child(_num)

	# Right: name, colour, button
	var right := Control.new()
	UI.place(_s, right, Vector2(964, 178))
	right.add_child(UI.label("Your fighter", "cap", 14, UI.DARK))
	var slashes := UI.label("///", "big", 18, UI.RUST)
	slashes.position = Vector2(380, -4)
	right.add_child(slashes)
	var rule := ColorRect.new()
	rule.color = Color(UI.DARK, 0.3)
	rule.size = Vector2(412, 1)
	rule.position = Vector2(0, 30)
	right.add_child(rule)
	_name = UI.label("", "big", 72, UI.DARK)
	_name.position = Vector2(0, 38)
	right.add_child(_name)
	_swatch = Panel.new()
	_swatch.size = Vector2(44, 44)
	_swatch.position = Vector2(0, 150)
	right.add_child(_swatch)
	var yc := UI.label("Your colour", "lbl", 13, Color("#6d665b"))
	yc.position = Vector2(58, 150)
	right.add_child(yc)
	_colour = UI.label("", "cap", 20, UI.DARK)
	_colour.position = Vector2(58, 166)
	right.add_child(_colour)
	var info := UI.label("%s · %d min · %s" % [str(Game.settings.mode).capitalize(), Game.settings.minutes,
		str(Game.settings.map).capitalize()], "lbl", 13, Color("#6d665b"))
	info.position = Vector2(0, 214)
	right.add_child(info)
	_status = UI.label("", "typ", 14, Color("#4d473f"))
	_status.position = Vector2(0, 560)
	right.add_child(_status)

	Game.lobby_changed.connect(_refresh)
	Game.message.connect(func(t): UI.toast(self, t))
	_refresh()


func _me() -> Dictionary:
	return Game.players.get(Net.my_id(), {})


func _refresh() -> void:
	var me := _me()
	if me.is_empty():
		return
	if me.char >= 0:
		_view = me.char
	elif _view < 0 or (Game.char_taken_by(_view) != 0):
		_view = _first_free()

	# list
	for c in _list.get_children():
		c.queue_free()
	for i in Game.CHARACTERS.size():
		_list.add_child(_row(i))

	# middle + right
	var ch: Dictionary = Game.CHARACTERS[_view]
	_portrait.texture = load(ch.img)
	_num.text = "%02d / 08" % (_view + 1)
	_name.text = ch.name.to_upper()
	_name.add_theme_font_size_override("font_size", 60 if ch.name.length() > 7 else 72)
	_swatch.add_theme_stylebox_override("panel", UI.box(ch.color, UI.DARK, 2))
	_colour.text = ch.color_name.to_upper()

	# action button
	if _action:
		_action.queue_free()
	var host := Net.is_host()
	if me.locked and host:
		_action = UI.button("START GAME", "→", "pri", Vector2(412, 70))
		_action.pressed.connect(Game.start_match)
		var waiting := 0
		for p in Game.players.values():
			if not p.locked:
				waiting += 1
		_status.text = "Everyone is locked in." if waiting == 0 else \
			"%d still choosing. They'll get what they picked." % waiting
	elif me.locked:
		_action = UI.button("LOCKED IN", "WAITING FOR HOST", "ghost_paper", Vector2(412, 70))
		_action.disabled = true
		_status.text = ""
	else:
		_action = UI.button("LOCK IN", "", "dark", Vector2(412, 70))
		_action.pressed.connect(_on_lock)
		_status.text = ""
	UI.place(_s, _action, Vector2(964, 790))


func _first_free() -> int:
	for i in Game.CHARACTERS.size():
		if Game.char_taken_by(i) == 0:
			return i
	return 0


func _row(i: int) -> Control:
	var ch: Dictionary = Game.CHARACTERS[i]
	var owner_id := Game.char_taken_by(i)
	var mine := owner_id == Net.my_id()
	var taken := owner_id != 0 and not mine
	var selected := i == _view
	var b := Button.new()
	b.custom_minimum_size = Vector2(256, 76)
	b.focus_mode = Control.FOCUS_NONE
	var bg := UI.DARK if selected else Color(UI.INK, 0.6)
	var sb := UI.box(bg)
	if selected:
		sb.border_width_left = 4
		sb.border_color = ch.color
	b.add_theme_stylebox_override("normal", sb)
	var hov := sb.duplicate()
	if not selected:
		hov.bg_color = Color(UI.INK, 0.85)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_stylebox_override("disabled", sb)
	if taken:
		b.modulate = Color(1, 1, 1, 0.45)
		b.disabled = true
	else:
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(_on_pick.bind(i))

	var avatar := TextureRect.new()
	avatar.texture = load(ch.img)
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_SCALE
	avatar.size = Vector2(52, 52)
	avatar.position = Vector2(12, 12)
	avatar.material = _circle_material(taken)
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(avatar)
	var ring := Control.new()
	ring.position = Vector2(12, 12)
	ring.size = Vector2(52, 52)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring_col: Color = Color(0.5, 0.5, 0.5) if taken else ch.color
	ring.draw.connect(func(): ring.draw_arc(Vector2(26, 26), 26, 0, TAU, 48, ring_col, 2.0, true))
	b.add_child(ring)
	var fg := UI.INK if selected else (Color(UI.DARK, 0.6) if taken else UI.DARK)
	var num := UI.label("%02d" % (i + 1), "text", 11, Color(fg, 0.7))
	num.position = Vector2(76, 16)
	b.add_child(num)
	var n := UI.label(ch.name.to_upper(), "big", 24, fg)
	n.position = Vector2(76, 26)
	b.add_child(n)
	var tag := ""
	if mine:
		tag = "LOCKED" if _me().locked else "YOU"
	elif taken:
		tag = "TAKEN"
	if tag != "":
		var pl := UI.label(tag, "lbl", 10, Color(UI.INK, 0.999))
		var pc := PanelContainer.new()
		var psb := UI.box(UI.RUST if mine else Color("#6d665b"))
		psb.content_margin_left = 6
		psb.content_margin_right = 6
		psb.content_margin_top = 1
		psb.content_margin_bottom = 1
		pc.add_theme_stylebox_override("panel", psb)
		pc.add_child(pl)
		pc.position = Vector2(196 if tag != "LOCKED" else 186, 28)
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pc)
	else:
		var sw := ColorRect.new()
		sw.color = ch.color
		sw.size = Vector2(12, 12)
		sw.position = Vector2(232, 32)
		sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(sw)
	return b


static var _circle_shader: Shader

## Round crop of the portrait's head; grey when the character is taken.
func _circle_material(grey: bool) -> ShaderMaterial:
	if _circle_shader == null:
		_circle_shader = Shader.new()
		_circle_shader.code = """shader_type canvas_item;
uniform bool grey = false;
void fragment() {
	vec2 d = UV - vec2(0.5, 0.5);
	vec4 c = texture(TEXTURE, UV * vec2(0.6, 0.533) + vec2(0.2, 0.05));
	if (grey) { float l = dot(c.rgb, vec3(0.3, 0.59, 0.11)); c.rgb = vec3(l); }
	COLOR = c;
	COLOR.a *= smoothstep(0.5, 0.47, length(d));
}"""
	var m := ShaderMaterial.new()
	m.shader = _circle_shader
	m.set_shader_parameter("grey", grey)
	return m


func _on_pick(i: int) -> void:
	if _me().locked:
		_view = i
		_refresh()
		return
	_view = i
	Game.pick_character(i)
	_refresh()


func _on_lock() -> void:
	if _me().char != _view:
		Game.pick_character(_view)
	Game.lock_in()
