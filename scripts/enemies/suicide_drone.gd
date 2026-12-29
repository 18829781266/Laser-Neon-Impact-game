extends EnemyBase
class_name SuicideDrone
## 小怪：重制版赛博自爆无人机 (8帧高精度像素动画：喷气悬浮 hover + 红粉过载闪烁 arming)

const DRONE_FRAMES_PATH := "res://assets/sprites/enemies_forge/drone_forge/godot/drone_forge.tres"

var _hover_t: float = 0.0
var _arming: bool = false
var _arm_timer: float = 0.48
const ARM_DURATION: float = 0.48
var _detonated: bool = false
var _anim: AnimatedSprite2D = null
var _lock_fx: Node2D = null

func _ready() -> void:
	super._ready()
	max_hp = 52
	hp = max_hp
	is_elite = false
	uses_gravity = false
	# 飞行无人机不与地形/单向跳台碰撞，避免悬停卡死在平台上无法追击玩家
	collision_mask = 0
	_hover_t = randf_range(0.0, TAU)

	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 22.0
	col.shape = circle
	col.position = Vector2(0.0, -34.0)
	add_child(col)

	_anim = AnimatedSprite2D.new()
	_anim.centered = true
	_anim.offset = Vector2.ZERO
	_anim.position = Vector2(0.0, -38.0)
	_anim.scale = Vector2(0.32, 0.32)
	_anim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	apply_enemy_sprite(_anim, "E01", DRONE_FRAMES_PATH, &"hover")
	add_child(_anim)
	sprite_node = _anim

func _ai_tick(delta: float) -> void:
	_hover_t += delta * 2.6
	if not is_instance_valid(target_player):
		velocity = velocity.move_toward(Vector2.ZERO, 320.0 * delta)
		_anim.position = Vector2(0.0, -38.0 + sin(_hover_t) * 3.2)
		_anim.rotation = lerpf(_anim.rotation, 0.0, minf(1.0, 8.0 * delta))
		return

	var goal := target_player.global_position + Vector2(0.0, -46.0)
	var my_center := global_position + Vector2(0.0, -34.0)
	var diff := goal - my_center
	var dist := diff.length()
	if absf(diff.x) > 24.0:
		facing = signf(diff.x)
	_anim.flip_h = facing < 0.0

	if _arming:
		_arm_timer -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 680.0 * delta)
		_anim.position = Vector2(0.0, -38.0)
		_anim.rotation = lerpf(_anim.rotation, 0.0, minf(1.0, 10.0 * delta))
		if _anim.animation != &"arming":
			_anim.play(&"arming")
		if _arm_timer <= 0.0:
			_self_destruct(my_center)
		return

	var speed_scale := clampf(dist / 36.0, 0.0, 1.0)
	var desired := (diff / maxf(dist, 0.001)) * (230.0 * speed_scale)
	velocity = velocity.lerp(desired, minf(1.0, 5.0 * delta))
	if global_position.y > 640.0 and velocity.y > 0.0:
		velocity.y = 0.0
	_anim.position = Vector2(0.0, -38.0 + sin(_hover_t) * 3.2)
	var target_rot := clampf(velocity.x * 0.00065, -0.14, 0.14)
	_anim.rotation = lerpf(_anim.rotation, target_rot, minf(1.0, 8.0 * delta))

	if dist < 72.0:
		_arming = true
		_arm_timer = ARM_DURATION
		TelegraphBus.play_warn_sfx(TelegraphBus.SEM_BLU, 1.15, -3.5)

func _needs_hud_or_custom_redraw() -> bool:
	return _arming or super._needs_hud_or_custom_redraw()

func _draw() -> void:
	super._draw()
	if _arming and not is_dead_ragdoll:
		var prog := clampf(1.0 - _arm_timer / ARM_DURATION, 0.0, 1.0)
		var center := Vector2(0.0, -36.0)
		TelegraphBus.draw_aoe_box(self, Rect2(-98.0, -132.0, 196.0, 196.0), prog, TelegraphBus.SEM_BLU, _hover_t * 0.25)
		EnemyBulletVfx.draw_charge_orb(self, center, "red", 28.0, prog, _hover_t)
		var ring_r := 72.0
		for i in range(12):
			var a0 := _hover_t * 1.4 + float(i) * (TAU / 12.0)
			draw_arc(center, ring_r, a0, a0 + 0.34, 6, Color(1.0, 0.24, 0.26, 0.72 + 0.22 * prog), 2.4, true)
		for k in range(3):
			var ea := _hover_t * 5.2 + float(k) * (TAU / 3.0)
			var p0 := center + Vector2.from_angle(ea) * 34.0
			var pm := center + Vector2.from_angle(ea + 0.32) * 44.0
			var p1 := center + Vector2.from_angle(ea + 0.65) * 35.0
			draw_polyline(PackedVector2Array([p0, pm, p1]), Color(1.0, 0.92, 0.92, 0.88), 2.0, true)

func _self_destruct(center_pos: Vector2) -> void:
	if _detonated:
		return
	_detonated = true
	set_physics_process(false)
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
			target_player.take_damage(36.0 * atk_mult, Vector2(push_dir * 320.0, -210.0))

	remove_from_group("enemies")
	GameManager.register_kill(false)
	queue_free()
