class_name HoshinoPulseLanceVisual
extends Node2D
## 图2同款青色尖梭弹体：细长离子尾迹、菱形亮芯与少量跟随尾部的星点。

const TEX_PULSE_LANCE := preload("res://assets/sprites/vfx/hoshino_pulse_lance.png")
const BASE_SCALE: float = 0.66

var is_crit: bool = false
var _sprite: Sprite2D = null
var _t: float = 0.0

func _ready() -> void:
	name = "HoshinoPulseLance"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sprite = Sprite2D.new()
	_sprite.texture = TEX_PULSE_LANCE
	_sprite.centered = false
	# 弹体原点位于尖头附近的射击轴线上，不随放大而偏离枪口。
	_sprite.offset = Vector2(-120.0, -20.0)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sprite.modulate = Color(1.34, 1.16, 0.72, 1.0) if is_crit else Color(0.98, 1.13, 1.24, 1.0)
	add_child(_sprite)
	scale = Vector2.ONE * BASE_SCALE

func _process(delta: float) -> void:
	_t += delta
	var pulse := 1.0 + sin(_t * 38.0) * 0.035
	scale = Vector2(BASE_SCALE, BASE_SCALE * pulse)
	queue_redraw()

func _draw() -> void:
	# 仅给普通子弹增加尾端离子星点，不复制弹体或改变弹道碰撞。
	for i in range(3):
		var drift := fmod(_t * 92.0 + float(i) * 13.0, 26.0)
		var x := -112.0 - drift
		var y := sin(_t * 26.0 + float(i) * 2.4) * 1.8
		var color := Color(0.22, 0.72, 1.30, 0.68 - float(i) * 0.15)
		draw_line(Vector2(x - 5.0, y), Vector2(x, y), color, 1.5, true)
		draw_circle(Vector2(x, y), 1.25 - float(i) * 0.18, Color(0.66, 1.16, 1.42, color.a))
