# UI: colours, fonts and small builders so every screen matches the mockups
# (Design/UI). Screens are 1440 x 900 like the mockups.
class_name UI
extends RefCounted

const NIGHT := Color("#121010")
const INK := Color("#E8DFCC")      # cream text
const RUST := Color("#C4532E")     # accent
const MUTED := Color("#8A8275")
const PAPER := Color("#D9D0BC")
const DARK := Color("#161412")
const PANEL := Color(26 / 255.0, 23 / 255.0, 21 / 255.0, 0.95)
const FIELD := Color("#0F0D0C")
const GREEN := Color("#7BC043")
const HP_GREEN := Color("#3FCB55")

static var _fonts := {}


static func font(which: String) -> Font:
	if not _fonts.has(which):
		var path: String = {
			"anton": "res://assets/fonts/Anton-Regular.ttf",
			"bold": "res://assets/fonts/BarlowCondensed-Bold.ttf",
			"semi": "res://assets/fonts/BarlowCondensed-SemiBold.ttf",
			"medium": "res://assets/fonts/BarlowCondensed-Medium.ttf",
			"mono": "res://assets/fonts/CourierPrime-Regular.ttf",
		}[which]
		_fonts[which] = load(path)
	return _fonts[which]


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font("semi")
	t.default_font_size = 18
	t.set_color("font_color", "Label", INK)
	t.set_color("font_color", "LineEdit", INK)
	return t


## Label. kind: "big" (Anton), "cap" (spaced capitals), "lbl" (small muted capitals),
## "typ" (typewriter), "text" (plain Barlow).
static func label(text: String, kind := "text", size := 18, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	match kind:
		"big":
			l.add_theme_font_override("font", font("anton"))
		"cap":
			l.add_theme_font_override("font", font("bold"))
			l.text = text.to_upper()
			_spacing(l, 3)
		"lbl":
			l.add_theme_font_override("font", font("bold"))
			l.text = text.to_upper()
			if color == INK:
				l.add_theme_color_override("font_color", MUTED)
			_spacing(l, 2)
		"typ":
			l.add_theme_font_override("font", font("mono"))
		_:
			l.add_theme_font_override("font", font("bold"))
	return l


static func _spacing(l: Label, px: int) -> void:
	var fv := FontVariation.new()
	fv.base_font = l.get_theme_font("font")
	fv.spacing_glyph = px
	l.add_theme_font_override("font", fv)


static func box(bg: Color, border := Color(0, 0, 0, 0), width := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	return s


static func panel(rect: Rect2, bg := PANEL) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	p.add_theme_stylebox_override("panel", box(bg, Color(INK, 0.12), 1))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Menu-style button: big text on the left, small hint on the right.
## style: "pri" (rust), "out" (outlined), "plain", "dark" (for paper screens), "ghost" (disabled look)
static func button(text: String, hint := "", style := "plain", size := Vector2(420, 64), font_size := 22, center := false) -> Button:
	var b := Button.new()
	b.custom_minimum_size = size
	b.size = size
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var bg := Color(0, 0, 0, 0)
	var border := Color(0, 0, 0, 0)
	var bw := 0
	var fg := INK
	var hint_col := MUTED
	match style:
		"pri":
			bg = RUST
			hint_col = Color("#f3d2c4")
		"out":
			border = Color(INK, 0.6)
			bw = 2
		"dark":
			bg = DARK
		"ghost":
			border = Color(INK, 0.25)
			bw = 2
			fg = Color(INK, 0.45)
			hint_col = Color(INK, 0.45)
		"ghost_paper":
			border = Color(DARK, 0.35)
			bw = 2
			fg = Color(DARK, 0.5)
			hint_col = Color(DARK, 0.5)
		"outline_dark":
			border = DARK
			bw = 2
			fg = DARK
			hint_col = DARK
	var normal := box(bg, border, bw)
	if style == "plain":
		normal.border_width_bottom = 1
		normal.border_color = Color(INK, 0.18)
	var hover := normal.duplicate()
	hover.bg_color = bg.lightened(0.12) if bg.a > 0 else Color(INK, 0.08)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("disabled", normal)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 24
	row.offset_right = -24
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := label(text, "text", font_size, fg)
	_spacing(t, 2)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if center:
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.offset_left = 0
		row.offset_right = 0
	row.add_child(t)
	if hint != "":
		var h := label(hint, "text", 16, hint_col)
		h.add_theme_font_override("font", font("semi"))
		h.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(h)
	b.add_child(row)
	b.pressed.connect(func(): Sfx.play("click", 0.02))
	return b


## The four corner brackets used on the dark screens.
static func add_corners(parent: Control) -> void:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var w := c.size.x
		var h := c.size.y
		var col := Color(INK, 0.5)
		for corner in [Vector2(30, 30), Vector2(w - 30, 30), Vector2(30, h - 30), Vector2(w - 30, h - 30)]:
			var sx := 1.0 if corner.x < w / 2 else -1.0
			var sy := 1.0 if corner.y < h / 2 else -1.0
			c.draw_line(corner, corner + Vector2(34 * sx, 0), col, 2)
			c.draw_line(corner, corner + Vector2(0, 34 * sy), col, 2))
	parent.add_child(c)


## Full-screen background picture (the arena render), cropped to fill.
static func arena_bg(parent: Control, path := "res://assets/ui/menu_bg.jpg") -> TextureRect:
	var r := TextureRect.new()
	r.texture = load(path)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


static func fill(parent: Control, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


static func place(parent: Control, node: Control, pos: Vector2) -> Control:
	node.position = pos
	parent.add_child(node)
	return node


## Small toast at the bottom of the screen.
static func toast(parent: Control, text: String) -> void:
	if text == "":
		return
	var l := label(text, "typ", 16, INK)
	var bg := PanelContainer.new()
	var sb := box(Color(DARK, 0.95), RUST, 0)
	sb.border_width_left = 3
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	bg.add_theme_stylebox_override("panel", sb)
	bg.add_child(l)
	bg.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bg.position = Vector2(parent.size.x / 2 - 260, parent.size.y - 110)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)
	var tw := bg.create_tween()
	tw.tween_interval(3.5)
	tw.tween_property(bg, "modulate:a", 0.0, 0.5)
	tw.tween_callback(bg.queue_free)


## "● Lobby open" style status with a green dot.
static func status(text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var dot := Control.new()
	dot.custom_minimum_size = Vector2(8, 8)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.draw.connect(func(): dot.draw_circle(Vector2(4, 4), 4, GREEN))
	h.add_child(dot)
	h.add_child(label(text, "cap", 13, Color(INK, 0.8)))
	return h


## A centred 1440 x 900 area to lay a screen out in, so wide monitors just get
## more background on the sides.
static func stage(parent: Control) -> Control:
	var c := Control.new()
	c.anchor_left = 0.5
	c.anchor_right = 0.5
	c.anchor_top = 0.5
	c.anchor_bottom = 0.5
	c.offset_left = -720
	c.offset_right = 720
	c.offset_top = -450
	c.offset_bottom = 450
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c
