extends EnemyBase
class_name HeavyShieldMech
## 重装持盾机械兵 (重制高精度像素动画：液压重步交替行进 walk + 蓄力盾闪 bash_windup + 破城冲撞 bash_charge)

const MECH_FRAMES_PATH := "res://assets/sprites/enemies_forge/shield_mech_forge/godot/shield_mech_forge.tres"
const WALK_BASE_SPEED: float = 105.0
const WALK_STRIDE_PX: float = 15.0

enum MechState { ADVANCE, TURN_DELAY, BASH_WINDUP, BASH_CHARGE, COOLDOWN }

var state: MechState = MechState.ADVANCE
var state_timer: float = 0.0
var _pending_facing: float = -1.0
var _bash_hit_done: bool = false
var _anim: AnimatedSprite2D = null
var _walk_phase: float = 0.0
var _was_walking: bool = false
var _last_step_half: int = -1

func _ready() -> void:
	super._ready()
	max_hp = 230
	hp = max_hp
	is_elite = false
	has_stance_bar = true
	max_stance = 95.0
	stance = max_stance
	has_frontal_shield = true
	facing = -1.0

	var col := CollisionShape2D.new()
	var cap := CapsuleShape2D.new()
	cap.radius = 22.0
	cap.height = 108.0
	col.shape = cap
	col.position = Vector2(0.0, -54.0)
	add_child(col)

	_anim = AnimatedSprite2D.new()
	_anim.centered = false
	_anim.offset = Vector2(-300.0, -492.0)
	_anim.scale = Vector2(1.0 / 3.0, 1.0 / 3.0)
	_anim.flip_h = true # 默认朝左面对玩家
	_anim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var sf := load(MECH_FRAMES_PATH) as SpriteFrames if ResourceLoader.exists(MECH_FRAMES_PATH) else null
	if sf != null:
		_anim.sprite_frames = sf
		_anim.play(&"walk")
	add_child(_anim)
	sprite_node = _anim

func _ai_tick(delta: float) -> void:
	if not is_on_floor():
		velocity.y = minf(velocity.y + 1450.0 * delta, 960.0)

	if not is_instance_valid(target_player):
		velocity.x = move_toward(velocity.x, 0.0, 800.0 * delta)
		if absf(velocity.x) > 10.0 and is_on_floor():
			_drive_walk_frame(delta)
		else:
			_play_idle()
		return

	var dx := target_player.global_position.x - global_position.x
	var dy := target_player.global_position.y - global_position.y

	match state:
		MechState.ADVANCE:
			var desired_dir := signf(dx) if absf(dx) > 12.0 else facing
			if desired_dir != facing:
				_pending_facing = desired_dir
				state = MechState.TURN_DELAY
				state_timer = 0.52
				velocity.x = 0.0
				_play_idle()
				return

			var step_u: float = fmod(_walk_phase, 4.0) / 4.0
			var gait_mult: float = 1.0 - 0.16 * sin(step_u * TAU)
			velocity.x = move_toward(velocity.x, facing * WALK_BASE_SPEED * gait_mult, 900.0 * delta)
			if absf(velocity.x) > 8.0 and is_on_floor():
				_drive_walk_frame(delta)
			else:
				_play_idle()

			if absf(dx) < 185.0 and absf(dy) < 85.0:
				state = MechState.BASH_WINDUP
				state_timer = 0.60
				velocity.x = 0.0
				_was_walking = false
				_last_step_half = -1
				_anim.speed_scale = 1.0
				_anim.play(&"bash_windup")
				TelegraphBus.play_warn_sfx(TelegraphBus.SEM_RED, 0.95, -2.5)

		MechState.TURN_DELAY:
			state_timer -= delta
			_play_idle()
			if state_timer <= 0.0:
				facing = _pending_facing
				_anim.flip_h = facing < 0.0
				state = MechState.ADVANCE

		MechState.BASH_WINDUP:
			state_timer -= delta
			if state_timer <= 0.0:
				state = MechState.BASH_CHARGE
				state_timer = 0.26
				_bash_hit_done = false
				_was_walking = false
				_anim.speed_scale = 1.0
				velocity.x = facing * 520.0
				_anim.play(&"bash_charge")
				VfxManager.spawn_pixelfx("fx_dash", global_position + Vector2(-facing * 18.0, -12.0), 1.9, facing < 0.0, 0.0, Color(0.9, 1.2, 1.3, 1.0))
				AudioSynth.play_sfx("sword_swing", 0.72, 0.82, -2.0)

		MechState.BASH_CHARGE:
			state_timer -= delta
			if fmod(state_timer, 0.05) < delta:
				VfxManager.spawn_afterimage([_anim], Color(0.0, 0.9, 1.0, 0.45))
			if not _bash_hit_done and absf(target_player.global_position.x - global_position.x) < 62.0 and absf(dy) < 85.0:
				_bash_hit_done = true
				target_player.take_damage(38.0 * atk_mult, Vector2(facing * 420.0, -200.0))
			if state_timer <= 0.0:
				state = MechState.COOLDOWN
				state_timer = 0.55
				velocity.x = 0.0
				_play_idle()

		MechState.COOLDOWN:
			state_timer -= delta
			_play_idle()
			if state_timer <= 0.0:
				state = MechState.ADVANCE

## 切换为重装机甲静止待机态并重置行走半周期计数
func _play_idle() -> void:
	_was_walking = false
	_last_step_half = -1
	_anim.speed_scale = 1.0
	if _anim.sprite_frames != null and _anim.sprite_frames.has_animation(&"idle"):
		if _anim.animation != &"idle" or not _anim.is_playing():
			_anim.play(&"idle")
	else:
		_anim.pause()

## 按实际水平位移与步幅推进 8 帧液压步行序列，并在左右重脚踏地瞬间生成尘埃冲击波特效
func _drive_walk_frame(delta: float) -> void:
	if _anim.sprite_frames == null or not _anim.sprite_frames.has_animation(&"walk"):
		return
	if not _was_walking:
		_was_walking = true
		_walk_phase = 0.85
		_last_step_half = -1
	_anim.speed_scale = 1.0
	var walk_fc: int = maxi(1, _anim.sprite_frames.get_frame_count(&"walk"))
	_walk_phase = fposmod(_walk_phase + (absf(velocity.x) / WALK_STRIDE_PX) * delta, float(walk_fc))
	var f_walk: int = int(_walk_phase) % walk_fc
	_anim.animation = &"walk"
	_anim.pause()
	_anim.frame = f_walk
	if f_walk == 1 or f_walk == 5:
		var cur_half: int = 0 if f_walk < 4 else 1
		if cur_half != _last_step_half:
			_last_step_half = cur_half
			var vfx_canvas := VfxManager.get_canvas()
			if vfx_canvas != null:
				var step_fx := MechStepImpactVfx.new()
				step_fx.global_position = global_position + Vector2(facing * 12.0, -1.0)
				step_fx.facing_dir = facing
				vfx_canvas.add_child(step_fx)

## 重装机械兵每步重脚落地时的霓虹液压震波特效
class MechStepImpactVfx extends Node2D:
	var facing_dir: float = -1.0
	var _t: float = 0.0
	const DUR: float = 0.26

	func _ready() -> void:
		z_index = 6

	func _process(delta: float) -> void:
		_t += delta
		if _t >= DUR:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var u := clampf(_t / DUR, 0.0, 1.0)
		var w := lerpf(8.0, 26.0, u)
		draw_line(Vector2(-w, 0.0), Vector2(w, 0.0), Color(0.28, 0.92, 1.0, 0.34 * (1.0 - u)), 2.0, true)
		for i in range(2):
			var puff_x := -facing_dir * (4.0 + float(i) * 6.0 + 8.0 * u)
			var puff_y := -3.0 - float(i) * 3.0 - 12.0 * u
			draw_circle(Vector2(puff_x, puff_y), lerpf(2.2, 4.5, u) * (1.0 - 0.3 * float(i)), Color(0.76, 0.86, 0.96, 0.24 * (1.0 - u)))

func _draw() -> void:
	super._draw()
	if is_dead_ragdoll:
		return
	if state == MechState.BASH_WINDUP:
		var prog := clampf(1.0 - state_timer / 0.60, 0.0, 1.0)
		TelegraphBus.draw_corridor(self, Vector2(0, -48), Vector2(facing, 0), 165.0, 44.0, prog, TelegraphBus.SEM_RED)

func _draw_telegraph_overlay(overlay: CanvasItem) -> void:
	if state == MechState.BASH_WINDUP:
		var prog := clampf(1.0 - state_timer / 0.60, 0.0, 1.0)
		var info := TelegraphBus.clamp_world_to_safe_local(self, global_position + Vector2(0, -158))
		TelegraphBus.draw_badge(overlay, info["pos"] as Vector2, TelegraphBus.SEM_RED, prog, "盾冲", 0.92, float(info["dir"]))
