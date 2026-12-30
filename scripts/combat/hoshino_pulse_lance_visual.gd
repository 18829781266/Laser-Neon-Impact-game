class_name HoshinoPulseLanceVisual
extends Node2D
## 统一规格青蓝尖梭弹体：所有枪械子弹出膛尺寸与形状完全一致，仅保留简洁尾端离子星点。

const TEX_PULSE_LANCE := preload("res://assets/sprites/vfx/hoshino_pulse_lance.png")
const BASE_SCALE: float = 0.66
const SPRITE_OFFSET := Vector2(-68.0, -20.0)
const MUZZLE_CLEARANCE_PX: float = 18.0

var is_crit: bool = false
var mode_tint: Color = Color.WHITE
var _sprite: Sprite2D = null
var _t: float = 0.0
var _mobile_lite: bool = OS.has_feature("web") or OS.has_feature("mobile")

func _ready() -> void:
	name = "HoshinoPulseLance"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sprite = Sprite2D.new()
	_sprite.texture = TEX_PULSE_LANCE
	_sprite.centered = false
	# 弹体居中对齐 30x14 碰撞箱，避免长拖尾向后穿入枪口/角色身体。
	_sprite.offset = SPRITE_OFFSET
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var base_mod := Color(1.06, 1.15, 1.24, 1.0)
	_sprite.modulate = base_mod * mode_tint
	add_child(_sprite)
	# 出膛瞬间置于枪口闪光前方，随后 1-2 帧内过渡到满长度统一规格。
	position.x = MUZZLE_CLEARANCE_PX
	scale = Vector2(BASE_SCALE * 0.62, BASE_SCALE)

func _process(delta: float) -> void:
	_t += delta
	var emerge_u := clampf(_t * 34.0, 0.0, 1.0)
	position.x = lerpf(MUZZLE_CLEARANCE_PX, 0.0, emerge_u)
	scale = Vector2(BASE_SCALE * lerpf(0.62, 1.0, emerge_u), BASE_SCALE)
	if _mobile_lite:
		if emerge_u >= 1.0:
			position.x = 0.0
			scale = Vector2(BASE_SCALE, BASE_SCALE)
			set_process(false)
		return
	queue_redraw()

func _draw() -> void:
	if _mobile_lite:
		return
	for i in range(2):
		var drift := fmod(_t * 92.0 + float(i) * 14.0, 22.0)
		var x := -66.0 - drift
		var y := sin(_t * 24.0 + float(i) * 2.4) * 1.4
		var color := Color(0.22, 0.78, 1.28, 0.56 - float(i) * 0.16)
		draw_line(Vector2(x - 4.0, y), Vector2(x, y), color, 1.4, true)
		draw_circle(Vector2(x, y), 1.15 - float(i) * 0.18, Color(0.66, 1.16, 1.42, color.a))
