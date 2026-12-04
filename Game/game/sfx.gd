# Sfx (autoload): plays the sounds in assets/sfx/<name>.wav.
# To replace a sound, drop in a new .wav (or .ogg) with the same name.
# play(): flat, for your own actions. play_at(): fades with distance from you.
extends Node

const DIR := "res://assets/sfx/"
const VOLUME := {          # dB per sound, to balance them
	"shot": -9.0, "shot_big": -6.0, "hit": -6.0, "hurt": -3.0, "block": -10.0,
	"empty": -6.0, "reload": -8.0, "dash": -8.0, "portal": -8.0, "kill": -5.0,
	"death": -4.0, "pickup": -6.0, "spawn": -10.0, "boom": -3.0, "fire": -6.0,
	"vortex": -6.0, "zap": -8.0, "glass": -6.0, "click": -10.0, "heartbeat": -4.0, "heal": -7.0,
	# gunshot per ability: base shots, then one layer per ability (ab_<key>)
	"shot_bass": -4.0, "shot_shotgun": -6.0,
	"ab_ricochet": -13.0, "ab_piercing": -12.0, "ab_splitter": -14.0, "ab_phantom": -12.0,
	"ab_boomerang": -13.0, "ab_seeker": -16.0, "ab_long_shot": -9.0, "ab_twin_barrel": -11.0,
	"ab_cluster": -9.0, "ab_frost": -12.0, "ab_incendiary": -10.0, "ab_gravity": -8.0, "ab_shock": -12.0,
}
const MAX_SAME := 4         # at most this many copies of one sound at once
const HEAR_RANGE := 1300.0  # px

var master_db := 0.0
var _streams := {}
var _flat: Array[AudioStreamPlayer] = []
var _spatial: Array[AudioStreamPlayer2D] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in VOLUME:
		for ext in ["ogg", "wav"]:
			var path: String = DIR + n + "." + ext
			if ResourceLoader.exists(path):
				_streams[n] = load(path)
				break
	for i in 16:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_flat.append(p)
	for i in 24:
		var p := AudioStreamPlayer2D.new()
		p.max_distance = HEAR_RANGE
		p.attenuation = 1.6
		p.bus = "SFX"
		add_child(p)
		_spatial.append(p)


func play(n: String, pitch_var := 0.05) -> void:
	var p: AudioStreamPlayer = _free_player(_flat, n)
	if p == null:
		return
	p.stream = _streams[n]
	p.volume_db = VOLUME.get(n, 0.0) + master_db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()


func has(n: String) -> bool:
	return _streams.has(n)


## Positional. mine = true plays it flat (your own gun).
func play_at(n: String, pos: Vector2, mine := false) -> void:
	if mine:
		play(n)
		return
	var p: AudioStreamPlayer2D = _free_player(_spatial, n)
	if p == null:
		return
	p.stream = _streams[n]
	p.global_position = pos
	p.volume_db = VOLUME.get(n, 0.0) + master_db
	p.pitch_scale = 1.0 + randf_range(-0.06, 0.06)
	p.play()


func _free_player(pool: Array, n: String):
	if not _streams.has(n):
		return null
	var same := 0
	var free = null
	var oldest = null
	for p in pool:
		if p.playing:
			if p.stream == _streams[n]:
				same += 1
				if oldest == null or p.get_playback_position() > oldest.get_playback_position():
					oldest = p
		elif free == null:
			free = p
	if same >= MAX_SAME:
		return oldest   # restart the oldest copy instead of stacking more
	return free
