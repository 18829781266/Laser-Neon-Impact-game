class_name SwordGearVisual
extends Node2D
## 剑士三向剑气专用：参考图2的八齿金属飞轮与橙红尾焰，24帧透明图集。

const PROJECTILE_TEXTURE: Texture2D = preload("res://assets/vfx/sword_gear/projectile.png")
const FRAME_COUNT: int = 24
const FPS: float = 30.0

var _clock: float = 0.0
var _sprite: Sprite2D = null

func _ready() -> void:
	set_meta("pixelfx_key", "proj_sword_gear")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite = Sprite2D.new()
	_sprite.texture = PROJECTILE_TEXTURE
	_sprite.hframes = 3
	_sprite.vframes = 8
	_sprite.centered = false
	_sprite.offset = Vector2(-86.0, -32.0)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)

func _process(delta: float) -> void:
	_clock += delta
	if is_instance_valid(_sprite):
		_sprite.frame = int(_clock * FPS) % FRAME_COUNT
