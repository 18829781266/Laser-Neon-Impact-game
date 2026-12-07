extends EnemyBase
class_name SuicideDrone
## 小怪：重制版赛博自爆无人机 (8帧高精度像素动画：喷气悬浮 hover + 红粉过载闪烁 arming)

const DRONE_FRAMES_PATH := "res://assets/sprites/enemies_forge/drone_forge/godot/drone_forge.tres"

var _hover_t: float = 0.0
var _arming: bool = false
var _arm_timer: float = 0.44
var _anim: AnimatedSprite2D = null
var _lock_fx: Node2D = null

func _ready() -> void:
	super._ready()
	max_hp = 52
	hp = max_hp
	is_elite = false
	uses_gravity = false
	_hover_t = randf_range(0.0, TAU)

	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 22.0
	col.shape = circle
	col.position = Vector2(0.0, -34.0)
	add_child(col)

	_anim = AnimatedSprite2D.new()
	_anim.centered = false
	_anim.offset = Vector2(-48.0, -48.0)
	_anim.position = Vector2(0.0, -34.0)
	_anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sf := load(DRONE_FRAMES_PATH) as SpriteFrames
	if sf != null:
		_anim.sprite_frames = sf
		_anim.play(&"hover")
	add_child(_anim)
	sprite_node = _anim

func _ai_tick(delta: float) -> void:
	_hover_t += delta * 6.5
	if not is_instance_valid(target_player):
		velocity = Vector2(0.0, sin(_hover_t) * 35.0)
		return

	var goal := target_player.global_position + Vector2(0.0, -46.0)
	var my_center := global_position + Vector2(0.0, -34.0)
	var diff := goal - my_center
	var dist := diff.length()
	if absf(diff.x) > 8.0:
		facing = signf(diff.x)
	_anim.flip_h = facing < 0.0

	if _arming:
		_arm_timer -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 680.0 * delta)
		if _anim.animation != &"arming":
			_anim.play(&"arming")
		if _arm_timer <= 0.0:
			_self_destruct(my_center)
		return

	var desired := diff.normalized() * 235.0 + Vector2(0.0, sin(_hover_t) * 44.0)
	velocity = velocity.lerp(desired, 5.2 * delta)
	_anim.rotation = clampf(velocity.x * 0.0009, -0.22, 0.22)

	if dist < 68.0:
		_arming = true
		_arm_timer = 0.44
		_lock_fx = VfxManager.attach_looping_pixelfx(self, "ult_lock_ring", 0.95, Color(1.4, 0.7, 1.2, 0.9), Vector2(0, -34))
		AudioSynth.play_sfx("ui_hover", 1.4, 1.6, -5.0)

func _self_destruct(center_pos: Vector2) -> void:
	VfxManager.spawn_pixelfx("plasma_boom", center_pos, 2.2)
	VfxManager.spawn_sparks(center_pos, VfxManager.COLOR_NEON_PINK, 20, 1.35, true)
	AudioSynth.play_sfx("explode", 0.95, 1.1, -2.0)
	GameManager.request_shake(9.0, 0.18)

	if is_instance_valid(target_player):
		var p_center := target_player.global_position + Vector2(0.0, -45.0)
		if p_center.distance_to(center_pos) <= 108.0:
			var push_dir := signf(p_center.x - center_pos.x)
			if push_dir == 0.0:
				push_dir = 1.0
			target_player.take_damage(22.0, Vector2(push_dir * 320.0, -210.0))

	remove_from_group("enemies")
	GameManager.register_kill(false)
	queue_free()
