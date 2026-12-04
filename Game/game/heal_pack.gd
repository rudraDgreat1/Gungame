# HealPack: dropped where a player dies (Design/docs/DAMAGE.md). Anyone can
# take it, the killer too. Below HEAL_TO HP it heals you up to HEAL_TO; at or
# above, +HEAL_BONUS. It also refills all your ammo. Gone after HEAL_PACK_LIFE s.
# The host decides who takes it; every PC just draws it.
class_name HealPack
extends Node2D

const BOX := Vector2(36, 27)      # medkit size in px (upright)
const LIFT := 16.0                # floats this high above the ground

var life := Tuning.HEAL_PACK_LIFE
var _t := 0.0


func setup(pos: Vector2) -> void:
	position = pos
	z_index = 3
	scale = Vector2(0.2, 0.2)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_t += delta
	life = maxf(0.0, life - delta)
	queue_redraw()


func _draw() -> void:
	var fade := 1.0
	if life < 2.0 and int(_t * 8.0) % 2 == 0:
		fade = 0.35   # blinks for its last 2 s
	var green := Color("#3FCB55")
	var bob := sin(_t * 3.0) * 3.0
	# on the ground: shadow and a pulsing green ring
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 1.0))
	var sh := 1.0 - (bob + 3.0) / 12.0
	draw_circle(Vector2.ZERO, 15.0 * sh, Color(0, 0, 0, 0.45 * fade))
	var pulse := fmod(_t, 1.2) / 1.2
	draw_arc(Vector2.ZERO, 18.0 + pulse * 14.0, 0, TAU, 40, Color(green, 0.5 * (1.0 - pulse) * fade), 2.0, true)
	draw_arc(Vector2.ZERO, 20.0, 0, TAU, 40, Color(green, 0.25 * fade), 3.0, true)
	# the medkit, standing up (2.5D) and bobbing
	var up := (LIFT + bob) / View.K
	draw_set_transform(Vector2(0, -up), 0.0, View.UPRIGHT)
	var r := Rect2(-BOX / 2.0, BOX)
	draw_rect(r.grow(5.0), Color(green, 0.12 * fade))                   # glow
	draw_rect(Rect2(r.position + Vector2(0, BOX.y - 5), Vector2(BOX.x, 5)), Color("#b9b0a0", fade))   # bottom edge
	draw_rect(Rect2(r.position, BOX - Vector2(0, 4)), Color(UI.INK, fade))
	draw_rect(r, Color(0.08, 0.07, 0.07, fade), false, 1.5)
	draw_rect(Rect2(-7, -BOX.y / 2.0 - 6, 14, 6), Color(0.08, 0.07, 0.07, fade), false, 1.5)   # handle
	draw_rect(Rect2(-3.5, -10, 7, 17), Color(green.darkened(0.1), fade))   # cross
	draw_rect(Rect2(-9.5, -5, 19, 7), Color(green.darkened(0.1), fade))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
