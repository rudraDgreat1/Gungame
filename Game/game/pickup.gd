# Pickup: an ability lying on the map until someone takes it or the next wave
# replaces it. A coin with the ability's face spins in a round plate set into
# the ground (the approved coin design), with its name under it.
class_name Pickup
extends Node2D

const PLATE_R := 30.0
const COIN_R := 21.0
const SPIN_TIME := 3.0       # seconds per full turn
const EDGE := 4.0            # coin thickness in px

var ability := 0
var life := Abilities.PICKUP_LIFE
var _t := 0.0
var _phase := 0.0


func setup(a: int, pos: Vector2) -> void:
	ability = a
	position = pos
	z_index = 3
	_phase = randf() * TAU      # coins in one wave don't spin in step
	scale = Vector2(0.2, 0.2)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_t += delta
	if Abilities.PICKUP_LIFE > 0.0:
		life = max(0.0, life - delta)
	queue_redraw()


func _draw() -> void:
	var col := Abilities.color(ability)
	var fade := 1.0
	if Abilities.PICKUP_LIFE > 0.0 and life < 1.5 and int(_t * 8.0) % 2 == 0:
		fade = 0.35   # blink for the last 1.5 s
	_draw_plate(col)
	# spin: the coin turns around its vertical axis
	var ang := _phase + _t * TAU / SPIN_TIME
	var c := cos(ang)
	var s := sin(ang)
	var w := absf(c)
	# the coin stands up in the plate (2.5D): lifted, drawn un-squashed
	var up := COIN_R * 0.75 / View.K
	# shadow in the plate, narrow when the coin is edge-on
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(0.25 + 0.75 * w, 0.35))
	draw_circle(Vector2.ZERO, COIN_R * 1.05, Color(0, 0, 0, 0.55 * fade))
	# edge: stacked slices of the rim colour across the coin's thickness
	var rim := col.darkened(0.45)
	rim.a = fade
	var n := 7
	for i in n:
		var off := (float(i) / (n - 1) - 0.5) * EDGE * s
		draw_set_transform(Vector2(off, -up), 0.0, Vector2(maxf(w, 0.02), 1.0 / View.K))
		draw_circle(Vector2.ZERO, COIN_R, rim)
	# face on the side turned to us
	var face_off := EDGE * 0.5 * s * (1.0 if c >= 0.0 else -1.0)
	draw_set_transform(Vector2(face_off, -up), 0.0, Vector2(maxf(w, 0.02), 1.0 / View.K))
	var shade := lerpf(0.55, 1.0, w)   # darker as it turns away from the light
	draw_texture_rect(Abilities.icon(ability), Rect2(-COIN_R, -COIN_R, COIN_R * 2, COIN_R * 2), false,
		Color(shade, shade, shade, fade))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# label, standing up like the coin
	draw_set_transform(Vector2.ZERO, 0.0, View.UPRIGHT)
	var ly := PLATE_R * View.K
	var f := UI.font("bold")
	var txt: String = Abilities.LIST[ability].name.to_upper()
	if Abilities.PICKUP_LIFE > 0.0:
		txt += " · %ds" % ceili(life)
	var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(f, Vector2(-tw / 2 + 1, ly + 17), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0, 0, 0, 0.7))
	draw_string(f, Vector2(-tw / 2, ly + 16), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(UI.INK, fade))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A recessed round plate in the ground: dark well, raised rim, faint ring in
## the ability's colour.
func _draw_plate(col: Color) -> void:
	draw_circle(Vector2(1, 2), PLATE_R + 3.0, Color(0, 0, 0, 0.45))          # contact shadow
	draw_circle(Vector2.ZERO, PLATE_R, Color("#211e1f"))                     # outer rim
	draw_arc(Vector2.ZERO, PLATE_R - 1.0, PI * 1.05, PI * 1.95, 24, Color(1, 1, 1, 0.12), 2.0, true)
	draw_circle(Vector2.ZERO, PLATE_R * 0.86, Color("#4a4445"))              # rim bevel
	draw_circle(Vector2.ZERO, PLATE_R * 0.80, Color("#151314"))
	draw_circle(Vector2.ZERO, PLATE_R * 0.74, Color("#0c0b0c"))              # well
	draw_arc(Vector2(0, -2), PLATE_R * 0.70, PI * 1.1, PI * 1.9, 24, Color(0, 0, 0, 0.6), 4.0, true)   # inner shadow
	draw_arc(Vector2.ZERO, PLATE_R - 5.0, 0, TAU, 48, Color(col, 0.35), 2.0, true)
	# soft glow so it reads from a distance
	draw_arc(Vector2.ZERO, PLATE_R + 5.0, 0, TAU, 48, Color(col, 0.18), 6.0, true)
