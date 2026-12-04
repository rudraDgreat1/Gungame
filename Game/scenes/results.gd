# Results (Design/UI/07_results.png). Ranked by kills, then fewest deaths, then most damage.
extends Control


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UI.fill(self, UI.PAPER)
	var s := UI.stage(self)
	var side := TextureRect.new()
	side.texture = load("res://assets/ui/menu_bg.jpg")
	side.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	side.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	side.anchor_left = 1.0
	side.anchor_right = 1.0
	side.anchor_bottom = 1.0
	side.offset_left = -430
	side.modulate = Color(1, 1, 1, 0.75)
	add_child(side)
	move_child(side, 1)
	var fade := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, UI.PAPER)
	g.set_color(1, Color(UI.PAPER, 0.15))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	fade.texture = gt
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.anchor_left = 1.0
	fade.anchor_right = 1.0
	fade.anchor_bottom = 1.0
	fade.offset_left = -430
	add_child(fade)
	move_child(fade, 2)

	var rows: Array = Game.last_results
	var me := Net.my_id()
	var my_place := 0
	for i in rows.size():
		if rows[i].id == me:
			my_place = i + 1
	var winner: String = rows[0].name if rows.size() > 0 else "NOBODY"

	UI.place(s, UI.label("Match complete · %s · %d:00" % [str(Game.settings.map).capitalize(), Game.match_minutes],
		"cap", 15, UI.RUST), Vector2(64, 66))
	UI.place(s, UI.label("%s IS ON TOP OF THE HILL." % winner.to_upper(), "big", 76, UI.DARK), Vector2(64, 84))
	var fin := VBoxContainer.new()
	fin.alignment = BoxContainer.ALIGNMENT_END
	fin.size = Vector2(300, 170)
	fin.add_theme_constant_override("separation", -8)
	for l in [UI.label("You finished", "cap", 13, UI.DARK), UI.label(_ordinal(my_place), "big", 110, UI.DARK),
			UI.label("of %d" % rows.size(), "cap", 15, UI.DARK)]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		fin.add_child(l)
	UI.place(s, fin, Vector2(1076, 50))
	var rule := ColorRect.new()
	rule.color = UI.DARK
	rule.size = Vector2(1312, 2)
	UI.place(s, rule, Vector2(64, 240))

	# Table
	var cols := [56, 400, 140, 140, 180]   # #, player, kills, deaths, damage
	var heads := ["#", "Player", "Kills", "Deaths", "Damage"]
	var y := 276
	var x := 64
	for c in heads.size():
		var h := UI.label(heads[c], "lbl", 13, Color("#6d665b"))
		h.size = Vector2(cols[c] - 20, 20)
		if c >= 2:
			h.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		UI.place(s, h, Vector2(x + 10, y))
		x += cols[c]
	var hl := ColorRect.new()
	hl.color = UI.DARK
	hl.size = Vector2(916, 1)
	UI.place(s, hl, Vector2(64, y + 28))
	y += 30
	for i in rows.size():
		var r: Dictionary = rows[i]
		if r.id == me:
			var you := ColorRect.new()
			you.color = Color(UI.INK, 0.65)
			you.size = Vector2(916, 56)
			UI.place(s, you, Vector2(64, y))
			var bar := ColorRect.new()
			bar.color = UI.RUST
			bar.size = Vector2(3, 56)
			UI.place(s, bar, Vector2(64, y))
		x = 64
		var cells := ["%02d" % (i + 1), r.name, str(r.kills), str(r.deaths), _thousands(r.damage)]
		for c in cells.size():
			var cell := UI.label(cells[c], "text", 22, UI.DARK if c > 0 else Color("#8a8275"))
			cell.size = Vector2(cols[c] - 20, 56)
			cell.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			if c >= 2:
				cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			if c == 1:
				var sw := ColorRect.new()
				sw.color = Color(r.color)
				sw.size = Vector2(12, 12)
				UI.place(s, sw, Vector2(x + 10, y + 22))
				cell.position = Vector2(x + 34, y)
				s.add_child(cell)
				var pill := ""
				if i == 0:
					pill = "WINNER"
				elif r.id == me:
					pill = "YOU"
				if pill != "":
					var pl := UI.label(pill, "lbl", 11, Color(UI.INK, 0.999))
					var pc := PanelContainer.new()
					var sb := UI.box(UI.RUST if pill == "WINNER" else UI.DARK)
					sb.content_margin_left = 7
					sb.content_margin_right = 7
					sb.content_margin_top = 2
					sb.content_margin_bottom = 2
					pc.add_theme_stylebox_override("panel", sb)
					pc.add_child(pl)
					var w := UI.font("bold").get_string_size(r.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
					UI.place(s, pc, Vector2(x + 44 + w, y + 17))
			else:
				UI.place(s, cell, Vector2(x + 10, y))
			x += cols[c]
		var line := ColorRect.new()
		line.color = Color(UI.DARK, 0.18)
		line.size = Vector2(916, 1)
		UI.place(s, line, Vector2(64, y + 55))
		y += 56

	# Your match
	var mine: Dictionary = {}
	for r in rows:
		if r.id == me:
			mine = r
	var card := UI.panel(Rect2(1022, 290, 354, 300), Color(UI.INK, 0.92))
	card.add_theme_stylebox_override("panel", UI.box(Color(UI.INK, 0.92), Color(UI.DARK, 0.15), 1))
	s.add_child(card)
	UI.place(card, UI.label("Your match", "cap", 15, UI.RUST), Vector2(28, 28))
	if not mine.is_empty():
		var acc := 0 if mine.shots == 0 else roundi(100.0 * mine.hits / mine.shots)
		var stats := [["Damage dealt", _thousands(mine.damage)], ["Accuracy", "%d%%" % acc],
			["Best streak", str(mine.best_streak)], ["Kills", str(mine.kills)], ["Deaths", str(mine.deaths)]]
		var sy := 62
		for st in stats:
			UI.place(card, UI.label(st[0], "text", 16, Color("#4d473f")), Vector2(28, sy))
			var v := UI.label(st[1], "text", 18, UI.DARK)
			v.size = Vector2(298, 24)
			v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			UI.place(card, v, Vector2(28, sy))
			var ln := ColorRect.new()
			ln.color = Color(UI.DARK, 0.15)
			ln.size = Vector2(298, 1)
			UI.place(card, ln, Vector2(28, sy + 34))
			sy += 44

	if Net.is_host():
		var back := UI.button("BACK TO LOBBY", "", "outline_dark", Vector2(180, 64), 18)
		UI.place(s, back, Vector2(1022, 742))
		back.pressed.connect(Game.back_to_lobby)
		var again := UI.button("PLAY AGAIN", "↻", "pri", Vector2(162, 64), 21)
		UI.place(s, again, Vector2(1214, 742))
		again.pressed.connect(Game.open_character_select)
	else:
		var leave := UI.button("LEAVE", "", "outline_dark", Vector2(140, 64), 18)
		UI.place(s, leave, Vector2(1022, 742))
		leave.pressed.connect(func(): Game.leave_lobby())
		UI.place(s, UI.label("Waiting for the host…", "typ", 14, Color("#4d473f")), Vector2(1180, 764))
	Game.message.connect(func(t): UI.toast(self, t))


func _ordinal(n: int) -> String:
	if n <= 0:
		return "-"
	var suffix := "TH"
	if n % 100 < 11 or n % 100 > 13:
		suffix = {1: "ST", 2: "ND", 3: "RD"}.get(n % 10, "TH")
	return "%d%s" % [n, suffix]


func _thousands(v: int) -> String:
	var s := str(v)
	return s if s.length() <= 3 else s.substr(0, s.length() - 3) + "," + s.substr(s.length() - 3)
