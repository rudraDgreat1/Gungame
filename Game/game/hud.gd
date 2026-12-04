# Hud: everything drawn on top of the arena (Design/UI/05_hud.png, 06_respawn.png).
# Bottom-left: health bar (tick at 100) and the dash icon.
# Bottom-right: ammo. Top-left: kill feed. Plus crosshair, respawn screen, toasts.
class_name Hud
extends CanvasLayer

var match_node: Node
var _root: Control
var _hp_fill: ColorRect
var _hp_bar: Control
var _dash: Array[Panel] = []        # one box per dash charge
var _dash_label: Array[Label] = []
var _ammo: Label
var _reserve: Label
var _reload: Label
var _feed: VBoxContainer
var _respawn: Control
var _resp_name: Label
var _resp_count: Label
var _resp_bar: ColorRect
var _resp_left := 0.0
var _invincible: Label
var _hurt: ColorRect
var _low: TextureRect               # red pulsing edges when HP is low
var _beat := 0.0
var _cross: Control
var _flashes: Node2D
var _slots: Control
var _ammo_row: Control
var _board: Control
var _timer: Label                  # top centre: time left in the match
var _menu: Control                  # Esc menu
var menu_open := false
var input_block := 0.0              # a moment after closing the menu, so the click doesn't fire


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# soft vignette like the mockup
	var vig := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.add_point(0.55, Color(0, 0, 0, 0))
	g.set_color(g.get_point_count() - 1, Color(0, 0, 0, 0.55))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.15, 1.15)
	vig.texture = gt
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(vig)

	_hurt = UI.fill(_root, Color(0.77, 0.12, 0.08, 0.0))

	# low HP: red edges that pulse with a heartbeat (see LOW_HP)
	_low = TextureRect.new()
	var lg := Gradient.new()
	lg.set_color(0, Color(0.6, 0.0, 0.02, 0.0))
	lg.add_point(0.5, Color(0.6, 0.0, 0.02, 0.0))
	lg.set_color(lg.get_point_count() - 1, Color(0.75, 0.02, 0.04, 0.85))
	var lgt := GradientTexture2D.new()
	lgt.gradient = lg
	lgt.fill = GradientTexture2D.FILL_RADIAL
	lgt.fill_from = Vector2(0.5, 0.5)
	lgt.fill_to = Vector2(1.05, 1.05)
	_low.texture = lgt
	_low.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_low.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_low.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_low.modulate.a = 0.0
	_root.add_child(_low)

	# bottom-left: health + dash
	var pl := PanelContainer.new()
	var sb := UI.box(Color(15 / 255.0, 13 / 255.0, 12 / 255.0, 0.85))
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	pl.add_theme_stylebox_override("panel", sb)
	pl.anchor_top = 1.0
	pl.anchor_bottom = 1.0
	pl.offset_left = 44
	pl.offset_top = -40 - 104
	pl.offset_bottom = -40
	pl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.add_child(pl)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	pl.add_child(col)
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 10)
	col.add_child(hp_row)
	var plus := Control.new()
	plus.custom_minimum_size = Vector2(28, 28)
	plus.draw.connect(func():
		plus.draw_rect(Rect2(0, 0, 28, 28), UI.INK)
		plus.draw_rect(Rect2(11, 5, 6, 18), Color("#5aa832"))
		plus.draw_rect(Rect2(5, 11, 18, 6), Color("#5aa832")))
	hp_row.add_child(plus)
	_hp_bar = Control.new()
	_hp_bar.custom_minimum_size = Vector2(320, 18)
	_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_row.add_child(_hp_bar)
	var hp_bg := ColorRect.new()
	hp_bg.color = Color("#2a2522")
	hp_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_bar.add_child(hp_bg)
	_hp_fill = ColorRect.new()
	_hp_fill.color = UI.HP_GREEN
	_hp_fill.size = Vector2(320, 18)
	_hp_bar.add_child(_hp_fill)
	var tick := ColorRect.new()
	tick.color = Color(UI.INK, 0.6)
	tick.size = Vector2(2, 26)
	tick.position = Vector2(159, -4)
	_hp_bar.add_child(tick)
	var dash_row := HBoxContainer.new()
	dash_row.add_theme_constant_override("separation", 8)
	col.add_child(dash_row)
	for i in Tuning.DASH_MAX:
		var box := Panel.new()
		box.custom_minimum_size = Vector2(44, 44)
		box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		dash_row.add_child(box)
		var lbl := UI.label("»", "big", 22, UI.DARK)
		lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		box.add_child(lbl)
		_dash.append(box)
		_dash_label.append(lbl)

	# bottom-right: ammo
	var ammo_row := HBoxContainer.new()
	ammo_row.add_theme_constant_override("separation", 14)
	ammo_row.alignment = BoxContainer.ALIGNMENT_END
	ammo_row.anchor_left = 1.0
	ammo_row.anchor_right = 1.0
	ammo_row.anchor_top = 1.0
	ammo_row.anchor_bottom = 1.0
	ammo_row.offset_left = -44 - 300
	ammo_row.offset_right = -44
	ammo_row.offset_top = -40 - 60 - 14 - 70
	ammo_row.offset_bottom = -40 - 60 - 14
	_root.add_child(ammo_row)
	_ammo_row = ammo_row
	_reload = UI.label("", "cap", 14, UI.RUST)
	_reload.size_flags_vertical = Control.SIZE_SHRINK_END
	ammo_row.add_child(_reload)
	_ammo = UI.label("25", "big", 56)
	ammo_row.add_child(_ammo)
	_reserve = UI.label("50", "big", 22, UI.MUTED)
	_reserve.size_flags_vertical = Control.SIZE_SHRINK_END
	ammo_row.add_child(_reserve)

	# bottom-right, under the ammo: held abilities (2 slots)
	_slots = Control.new()
	_slots.anchor_left = 1.0
	_slots.anchor_right = 1.0
	_slots.anchor_top = 1.0
	_slots.anchor_bottom = 1.0
	_slots.offset_left = -44 - 132
	_slots.offset_right = -44
	_slots.offset_top = -40 - 60
	_slots.offset_bottom = -40
	_slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slots.draw.connect(_draw_slots)
	_root.add_child(_slots)

	# top-left: kill feed
	_feed = VBoxContainer.new()
	_feed.add_theme_constant_override("separation", 6)
	_feed.position = Vector2(44, 28)
	_root.add_child(_feed)

	# top centre: match timer
	var tbox := VBoxContainer.new()
	tbox.add_theme_constant_override("separation", -6)
	tbox.anchor_left = 0.5
	tbox.anchor_right = 0.5
	tbox.offset_left = -100
	tbox.offset_right = 100
	tbox.offset_top = 18
	tbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(tbox)
	var tcap := UI.label("Time left", "lbl", 11)
	tcap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tbox.add_child(tcap)
	_timer = UI.label("00:00", "big", 38)
	_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tbox.add_child(_timer)

	# "INVINCIBLE" under you while the spawn shield is on
	_invincible = UI.label("Invincible", "cap", 15, Color("#9fd8ff"))
	_invincible.anchor_left = 0.5
	_invincible.anchor_right = 0.5
	_invincible.anchor_top = 0.5
	_invincible.anchor_bottom = 0.5
	_invincible.offset_left = -100
	_invincible.offset_right = 100
	_invincible.offset_top = 46
	_invincible.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_invincible.visible = false
	_root.add_child(_invincible)

	_build_respawn()

	# muzzle flashes live in the world, not on the HUD layer
	_flashes = Node2D.new()
	_flashes.z_index = 6
	match_node.add_child.call_deferred(_flashes)

	_cross = Control.new()
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cross.draw.connect(_draw_cross)
	_root.add_child(_cross)


func _build_respawn() -> void:
	_respawn = Control.new()
	_respawn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_respawn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_respawn.visible = false
	_root.add_child(_respawn)
	UI.fill(_respawn, Color(0.07, 0.063, 0.063, 0.75))
	var col := VBoxContainer.new()
	col.anchor_left = 0.5
	col.anchor_right = 0.5
	col.offset_left = -400
	col.offset_right = 400
	col.offset_top = 220
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.add_theme_constant_override("separation", 0)
	_respawn.add_child(col)
	var by := UI.label("Eliminated by", "cap", 15)
	_resp_name = UI.label("", "big", 72)
	var r := UI.label("Respawning in", "cap", 15)
	_resp_count = UI.label("3", "big", 170, UI.RUST)
	for l in [by, _resp_name, r, _resp_count]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 30)
	col.add_child(gap)
	col.move_child(gap, 2)
	var track := ColorRect.new()
	track.color = Color("#2a2522")
	track.custom_minimum_size = Vector2(360, 6)
	track.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(track)
	_resp_bar = ColorRect.new()
	_resp_bar.color = UI.RUST
	_resp_bar.size = Vector2(0, 6)
	track.add_child(_resp_bar)


func _process(delta: float) -> void:
	var me: Player = match_node.me
	if me == null:
		return
	if _board == null:
		_board = Control.new()
		_board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_board.draw.connect(_draw_board)
		_board.visible = false
		_root.add_child(_board)
		_root.move_child(_board, _cross.get_index())   # under the crosshair
	var show := Input.is_action_pressed("scores")
	if show != _board.visible:
		_board.visible = show
		_ammo_row.visible = not show
		_slots.visible = not show
		_feed.visible = not show
	if show:
		_board.queue_redraw()
	var tl := maxf(0.0, match_node.time_left)
	_timer.text = "%02d:%02d" % [int(ceilf(tl)) / 60, int(ceilf(tl)) % 60]
	_timer.add_theme_color_override("font_color", UI.RUST if tl <= 30.0 and match_node.running else UI.INK)
	input_block = maxf(0.0, input_block - delta)
	var frac := clampf(float(me.hp) / Tuning.MAX_HP, 0.0, 1.0)
	_hp_fill.size.x = 320.0 * frac
	_hp_fill.color = UI.HP_GREEN if frac > 0.25 else Color("#ff5a3c")
	for i in _dash.size():
		var full: bool = i < me.dashes
		_dash[i].add_theme_stylebox_override("panel", UI.box(UI.INK) if full
			else UI.box(Color(0, 0, 0, 0), Color(UI.INK, 0.25), 2))
		_dash_label[i].add_theme_color_override("font_color", UI.DARK if full else Color(UI.INK, 0.25))
	_ammo.text = str(me.ammo)
	_reserve.text = str(me.reserve)
	_ammo.add_theme_color_override("font_color", UI.RUST if me.ammo == 0 else UI.INK)
	_reload.text = "Reloading" if me.reload_left > 0.0 else ("Press R" if me.ammo == 0 and me.reserve == 0 else "")
	_invincible.visible = me.alive and me.shielded
	_hurt.color.a = move_toward(_hurt.color.a, 0.0, delta * 1.5)
	_update_low_hp(me, frac, delta)
	if _respawn.visible:
		_resp_left = max(0.0, _resp_left - delta)
		_resp_count.text = str(ceili(_resp_left)) if _resp_left > 0.0 else "0"
		_resp_bar.size.x = 360.0 * (1.0 - _resp_left / Tuning.RESPAWN_TIME)
	_cross.queue_redraw()
	_slots.queue_redraw()


## Two 60 px squares like 05_hud.png: ability colour frame, its icon, and a
## bar that drains over its time (full when abilities last until death).
## Empty slots are faint outlines.
func _draw_slots() -> void:
	var list: Array = match_node.held.get(Net.my_id(), [])
	for i in Abilities.MAX_HELD:
		var r := Rect2(i * 72, 0, 60, 60)
		if i >= list.size():
			_slots.draw_rect(r, Color(UI.INK, 0.12), false, 2.0)
			continue
		var a: int = list[i].a
		var t: float = list[i].t
		var col := Abilities.color(a)
		var timed := Abilities.HOLD_TIME > 0.0
		if timed and t < 3.0 and int(t * 6.0) % 2 == 0:
			col.a = 0.45
		_slots.draw_rect(r, Color(0.06, 0.05, 0.05, 0.85))
		var frac := clampf(t / Abilities.HOLD_TIME, 0.0, 1.0) if timed else 1.0
		_slots.draw_rect(Rect2(r.position.x, r.end.y - 60 * frac, 60, 60 * frac), Color(col, 0.16))
		_slots.draw_texture_rect(Abilities.icon(a), r.grow(-8), false, Color(1, 1, 1, col.a))
		_slots.draw_rect(r, col, false, 3.0)
		if timed:
			var f := UI.font("bold")
			var s := str(ceili(t))
			_slots.draw_string(f, r.position + Vector2(4, 72 - 58), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(UI.INK, 0.8))


func _draw_cross() -> void:
	var me: Player = match_node.me
	if me == null or not me.alive or menu_open:
		return
	var m := _cross.get_local_mouse_position()
	var gap := 8.0 + me.spread_now() * 2.0
	var c := UI.RUST
	for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		_cross.draw_line(m + d * gap, m + d * (gap + 18.0), c, 2.5, true)
	_cross.draw_circle(m, 2.5, c)


## Low HP: below LOW_HP the screen edges pulse red with a heartbeat that gets
## faster and stronger the lower you are.
const LOW_HP := 0.25

func _update_low_hp(me: Player, frac: float, delta: float) -> void:
	if not me.alive or frac >= LOW_HP:
		_low.modulate.a = move_toward(_low.modulate.a, 0.0, delta * 2.0)
		_beat = 0.0
		return
	var danger := 1.0 - frac / LOW_HP            # 0 at the line, 1 near death
	var period := lerpf(1.0, 0.6, danger)        # seconds per beat
	_beat += delta
	if _beat >= period:
		_beat = 0.0
		Sfx.play("heartbeat")
	var pulse := exp(-_beat * 7.0)               # sharp on the beat, then eases off
	_low.modulate.a = lerpf(0.35, 0.65, danger) + 0.35 * pulse


func hurt() -> void:
	_hurt.color.a = 0.18


func show_respawn(killer: int) -> void:
	var ch := Game.char_of(killer)
	_resp_name.text = ch.name.to_upper()
	_resp_name.add_theme_color_override("font_color", ch.color)
	_resp_left = Tuning.RESPAWN_TIME
	_respawn.visible = true


func hide_respawn() -> void:
	_respawn.visible = false


func kill_feed(killer: int, victim: int) -> void:
	var row := PanelContainer.new()
	var sb := UI.box(Color(15 / 255.0, 13 / 255.0, 12 / 255.0, 0.8))
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	if killer == Net.my_id() or victim == Net.my_id():
		sb.border_width_left = 3
		sb.border_color = UI.RUST
	row.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	row.add_child(h)
	var k := Game.char_of(killer)
	var v := Game.char_of(victim)
	h.add_child(UI.label(k.name.to_upper(), "text", 16, k.color))
	var gun := TextureRect.new()
	gun.texture = load("res://assets/ui/rifle_side.png")
	gun.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gun.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gun.custom_minimum_size = Vector2(46, 18)
	h.add_child(gun)
	h.add_child(UI.label(v.name.to_upper(), "text", 16, v.color))
	_feed.add_child(row)
	if _feed.get_child_count() > 5:
		_feed.get_child(0).queue_free()
	var tw := row.create_tween()
	tw.tween_interval(5.0)
	tw.tween_property(row, "modulate:a", 0.0, 0.6)
	tw.tween_callback(row.queue_free)


func toast(text: String) -> void:
	UI.toast(_root, text)


## Short flash at the barrel tip in the shooter's colour.
func muzzle_flash(p: Player, origin: Vector2, angle: float) -> void:
	var f := Node2D.new()
	f.position = origin
	f.rotation = angle
	var shape := randi() % 3
	var col := p.color
	f.draw.connect(func():
		var pts := PackedVector2Array()
		var n := 5 + shape
		for i in n * 2:
			var a := -PI / 2.2 + PI / 1.1 * i / (n * 2 - 1)
			var r := (16.0 + shape * 3.0) if i % 2 == 0 else 6.0
			pts.append(Vector2(cos(a) * r * 1.3, sin(a) * r * 0.6))
		pts.append(Vector2.ZERO)
		f.draw_colored_polygon(pts, Color(col, 0.85))
		f.draw_circle(Vector2(3, 0), 4.0, Color(1, 1, 1, 0.9)))
	_flashes.add_child(f)
	get_tree().create_timer(0.05).timeout.connect(f.queue_free)


# ------------------------------------------------------------------ Tab leaderboard (06b_tab_scores.png)

static var _spaced := {}
func _sp(which: String, spacing: int) -> Font:
	var k := "%s%d" % [which, spacing]
	if not _spaced.has(k):
		var fv := FontVariation.new()
		fv.base_font = UI.font(which)
		fv.spacing_glyph = spacing
		_spaced[k] = fv
	return _spaced[k]


func _txt(c: Control, f: Font, pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	c.draw_string(f, pos, s, align, w, size, col)


func _draw_board() -> void:
	var c := _board
	var vs := c.size
	c.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.45))
	var sz := Vector2(720, 606)
	var o := ((vs - sz) / 2.0).floor()
	o.y = maxf(40.0, o.y - 27.0)
	c.draw_rect(Rect2(o, sz), Color(26 / 255.0, 23 / 255.0, 21 / 255.0, 0.94))
	c.draw_rect(Rect2(o, sz), Color(UI.INK, 0.08), false, 1.0)
	var x0 := o.x + 37.0
	var x1 := o.x + sz.x - 37.0
	var mode: String = "%s · %s" % [Game.settings.get("mode", "DEATHMATCH"), Game.settings.get("map", "ALLEY WAY")]
	_txt(c, _sp("bold", 4), Vector2(x0, o.y + 45), mode.to_upper(), 13, UI.RUST)
	_txt(c, UI.font("anton"), Vector2(x0, o.y + 102), "LEADERBOARD", 52, UI.INK)
	_txt(c, _sp("bold", 3), Vector2(x0, o.y + 52), "TIME LEFT", 11, UI.MUTED, HORIZONTAL_ALIGNMENT_RIGHT, x1 - x0)
	var tl := maxf(0.0, match_node.time_left)
	_txt(c, UI.font("anton"), Vector2(x0, o.y + 104), "%02d:%02d" % [int(tl) / 60, int(tl) % 60], 56, UI.INK, HORIZONTAL_ALIGNMENT_RIGHT, x1 - x0)
	c.draw_line(Vector2(x0, o.y + 123), Vector2(x1, o.y + 123), Color(UI.INK, 0.15), 1.0)
	var hy := o.y + 150
	_txt(c, _sp("bold", 3), Vector2(x0, hy), "#", 11, UI.MUTED)
	_txt(c, _sp("bold", 3), Vector2(x0 + 50, hy), "PLAYER", 11, UI.MUTED)
	_txt(c, _sp("bold", 3), Vector2(x1 - 220, hy), "KILLS", 11, UI.MUTED, HORIZONTAL_ALIGNMENT_RIGHT, 130)
	_txt(c, _sp("bold", 3), Vector2(x1 - 100, hy), "DEATHS", 11, UI.MUTED, HORIZONTAL_ALIGNMENT_RIGHT, 100)
	var y := o.y + 166.0
	var rows: Array = match_node.board_rows()
	for i in rows.size():
		var r: Dictionary = rows[i]
		var mine: bool = r.id == Net.my_id()
		if mine:
			c.draw_rect(Rect2(x0, y, x1 - x0, 52), Color(1, 1, 1, 0.06))
			c.draw_rect(Rect2(x0, y, 3, 52), UI.RUST)
		c.draw_line(Vector2(x0, y + 52), Vector2(x1, y + 52), Color(UI.INK, 0.08), 1.0)
		var by := y + 34
		_txt(c, UI.font("semi"), Vector2(x0 + 8, by - 1), str(i + 1), 15, UI.MUTED)
		c.draw_rect(Rect2(x0 + 50, y + 20, 12, 12), r.color)
		var name_f := UI.font("bold")
		_txt(c, name_f, Vector2(x0 + 74, by), r.name, 22, UI.INK)
		if r.leader:
			var nx := x0 + 74 + name_f.get_string_size(r.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 12
			var cy := y + 20
			c.draw_colored_polygon(PackedVector2Array([Vector2(nx, cy + 12), Vector2(nx, cy + 2), Vector2(nx + 6, cy + 7),
				Vector2(nx + 11, cy), Vector2(nx + 16, cy + 7), Vector2(nx + 22, cy + 2), Vector2(nx + 22, cy + 12)]), Color("#FFD23F"))
		_txt(c, name_f, Vector2(x1 - 220, by), str(r.kills), 22, UI.INK, HORIZONTAL_ALIGNMENT_RIGHT, 130)
		_txt(c, name_f, Vector2(x1 - 100, by), str(r.deaths), 22, UI.INK, HORIZONTAL_ALIGNMENT_RIGHT, 100)
		y += 52.0


# ------------------------------------------------------------------ Esc menu
# The match keeps running underneath (it's multiplayer): you stand still while
# it's open and can still be shot.

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if menu_open:
			close_menu()
		else:
			_show_pause()


## Players can't move or shoot while this is true.
func blocks_input() -> bool:
	return menu_open or input_block > 0.0


func _menu_panel(title: String, height: float) -> Control:
	if _menu:
		_menu.queue_free()
	menu_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_menu = Control.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_menu)
	UI.fill(_menu, Color(0.055, 0.047, 0.043, 0.7))
	var s := UI.stage(_menu)
	var p := UI.panel(Rect2(420, (900 - height) / 2.0, 600, height))
	s.add_child(p)
	UI.place(p, UI.label(title, "big", 48), Vector2(48, 36))
	return p


func _show_pause() -> void:
	var p := _menu_panel("PAUSED", 470)
	var back := UI.button("BACK TO GAME", "ESC", "pri", Vector2(504, 64))
	UI.place(p, back, Vector2(48, 120))
	back.pressed.connect(close_menu)
	var set_btn := UI.button("SETTINGS", "", "out", Vector2(504, 64))
	UI.place(p, set_btn, Vector2(48, 196))
	set_btn.pressed.connect(_show_pause_settings)
	var quit := UI.button("QUIT GAME", "FORFEIT", "out", Vector2(504, 64))
	UI.place(p, quit, Vector2(48, 272))
	quit.pressed.connect(func(): match_node.quit_match())
	var note := UI.label("The match keeps going while this is open.\nQuitting forfeits: with 2 players, the other one wins.",
		"typ", 14, Color(UI.INK, 0.6))
	UI.place(p, note, Vector2(48, 362))


func _show_pause_settings() -> void:
	var p := _menu_panel("SETTINGS", 520)
	Prefs.build_rows(p, Vector2(48, 116), _show_pause_settings)
	var back := UI.button("BACK", "", "out", Vector2(504, 60))
	UI.place(p, back, Vector2(48, 424))
	back.pressed.connect(_show_pause)


func close_menu() -> void:
	if _menu:
		_menu.queue_free()
		_menu = null
	menu_open = false
	input_block = 0.2
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
