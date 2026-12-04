# Prefs (autoload): this PC's own settings (music, SFX, blood, fullscreen),
# saved to user://settings.cfg. Also plays the background music.
# To change the music, replace assets/music/theme.ogg (keep the name).
extends Node

const FILE := "user://settings.cfg"
const MUSIC_PATH := "res://assets/music/theme.ogg"
const MUSIC_DB := -8.0          # music sits under the sound effects

var music := 0.6                # 0..1
var sfx := 1.0                  # 0..1
var blood := true
var fullscreen := false

var _player: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	_load()
	_player = AudioStreamPlayer.new()
	_player.bus = "Music"
	_player.volume_db = MUSIC_DB
	add_child(_player)
	if ResourceLoader.exists(MUSIC_PATH):
		var s = load(MUSIC_PATH)
		if s is AudioStreamOggVorbis:
			s.loop = true
		_player.stream = s
		_player.play()
	apply()


func apply() -> void:
	_set_bus("Music", music)
	_set_bus("SFX", sfx)
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want and not (want == DisplayServer.WINDOW_MODE_WINDOWED
			and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MAXIMIZED):
		DisplayServer.window_set_mode(want)


func save() -> void:
	apply()
	var c := ConfigFile.new()
	c.set_value("audio", "music", music)
	c.set_value("audio", "sfx", sfx)
	c.set_value("video", "blood", blood)
	c.set_value("video", "fullscreen", fullscreen)
	c.save(FILE)


func _load() -> void:
	var c := ConfigFile.new()
	if c.load(FILE) != OK:
		return
	music = clampf(c.get_value("audio", "music", music), 0.0, 1.0)
	sfx = clampf(c.get_value("audio", "sfx", sfx), 0.0, 1.0)
	blood = c.get_value("video", "blood", blood)
	fullscreen = c.get_value("video", "fullscreen", fullscreen)


func _set_bus(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return
	AudioServer.set_bus_mute(i, v <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))


## The settings rows, used by the main menu and the in-game Esc menu.
## Builds them into `parent` starting at `at`; calls `redraw` after a change
## so the caller can rebuild the rows with the new values.
func build_rows(parent: Control, at: Vector2, redraw: Callable) -> void:
	var y := at.y
	var fs := UI.button("FULLSCREEN", "ON" if fullscreen else "OFF", "out", Vector2(504, 60))
	UI.place(parent, fs, Vector2(at.x, y))
	fs.pressed.connect(func():
		fullscreen = not fullscreen
		save()
		redraw.call())
	y += 72
	for row in [["MUSIC", "music"], ["SOUND EFFECTS", "sfx"]]:
		_volume_row(parent, Vector2(at.x, y), row[0], row[1], redraw)
		y += 72
	var bl := UI.button("BLOOD SPLATTER", "ON" if blood else "OFF", "out", Vector2(504, 60))
	UI.place(parent, bl, Vector2(at.x, y))
	bl.pressed.connect(func():
		blood = not blood
		save()
		redraw.call())


## "MUSIC   [-]  60%  [+]"
func _volume_row(parent: Control, pos: Vector2, title: String, key: String, redraw: Callable) -> void:
	var frame := Panel.new()
	frame.size = Vector2(504, 60)
	frame.add_theme_stylebox_override("panel", UI.box(Color(0, 0, 0, 0), Color(UI.INK, 0.6), 2))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(parent, frame, pos)
	var t := UI.label(title, "text", 22)
	t.size = Vector2(260, 60)
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UI.place(frame, t, Vector2(24, 0))
	var v: float = get(key)
	var pct := UI.label("%d%%" % roundi(v * 100.0) if v > 0.0 else "OFF", "text", 20, UI.INK)
	pct.size = Vector2(80, 60)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pct.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UI.place(frame, pct, Vector2(344, 0))
	for d in [-1, 1]:
		var b := UI.button("-" if d < 0 else "+", "", "plain", Vector2(44, 44), 24, true)
		UI.place(frame, b, Vector2(300 if d < 0 else 432, 8))
		b.pressed.connect(func():
			set(key, clampf(snappedf(get(key) + d * 0.1, 0.1), 0.0, 1.0))
			save()
			if key == "sfx":
				Sfx.play("click", 0.0)
			redraw.call())
