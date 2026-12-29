extends EnemyBase
class_name CyberNinja
## 精英怪：重制版高精度赛博忍者 (8帧生物力学交替疾跑 run + 拔刀蓄势 telegraph + 等离子太刀居合突刺 iaido_dash)

const NINJA_FRAMES_PATH := "res://assets/sprites/enemies_forge/cyber_ninja_forge/godot/cyber_ninja_forge.tres"
const RUN_STRIDE_PX: float = 10.2 # 16 帧 @ ~24.0 FPS 对齐参考视频忍者疾跑节奏

enum State { CHASE, TELEPORT_PREP, SLASH_TELEGRAPH, IAIDO_DASH, RECOVER }

var state: State = State.CHASE
var state_timer: float = 0.0
var blink_cooldown: float = 2.2
var _anim_t: float = 0.0
var _slash_dir: float = 1.0
var _slash_hit_player: bool = false
var _anim: AnimatedSprite2D = null
var _run_phase: float = 3.0
var _was_running: bool = false
var _idle_hold_t: float = 0.0

func _ready() -> void:
	super._ready()
	max_hp = 380
	hp = max_hp
	is_elite = true
	uses_gravity = true

	var col := CollisionShape2D.new()
	var cap := CapsuleShape2D.new()
	cap.radius = 16.0
	cap.height = 94.0
	col.shape = cap
	col.position = Vector2(0.0, -47.0)
	add_child(col)

	_anim = AnimatedSprite2D.new()
	_anim.centered = false
	_anim.offset = Vector2(-288.0, -480.0)
	_anim.scale = Vector2(1.0 / 3.0, 1.0 / 3.0)
	_anim.flip_h = facing < 0.0
	_anim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	apply_enemy_sprite(_anim, "E03", NINJA_FRAMES_PATH, &"run")
	add_child(_anim)
	sprite_node = _anim

func _ai_tick(delta: float) -> void:
	_anim_t += delta
	if not is_on_floor():
		velocity.y = minf(velocity.y + 1420.0 * delta, 950.0)

	if blink_cooldown > 0.0:
		blink_cooldown -= delta

	if not is_instance_valid(target_player):
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		_play_idle_or_run(delta)
		return

	var dx := target_player.global_position.x - global_position.x
	var dy := target_player.global_position.y - global_position.y

	match state:
		State.CHASE:
			if absf(dx) > 10.0:
				facing = signf(dx)
			_anim.flip_h = facing < 0.0

			if dy < -90.0 and is_on_floor() and absf(dx) < 280.0:
				velocity.y = -640.0

			velocity.x = move_toward(velocity.x, facing * 245.0, 1400.0 * delta)
			_play_idle_or_run(delta)

			if blink_cooldown <= 0.0 and absf(dx) < 460.0:
				state = State.TELEPORT_PREP
				state_timer = 0.38
				velocity.x = 0.0
				_was_running = false
				_anim.speed_scale = 1.0
				_anim.play(&"telegraph")
				AudioSynth.play_sfx("dash", 1.35, 1.5, -4.0)
			elif absf(dx) < 98.0 and absf(dy) < 82.0:
				_enter_slash_telegraph()

		State.TELEPORT_PREP:
			state_timer -= delta
			_anim.modulate = Color(0.2, 2.2, 2.5, 0.75)
			if state_timer <= 0.0:
				_anim.modulate = Color.WHITE
				_perform_shadow_blink()

		State.SLASH_TELEGRAPH:
			velocity.x = move_toward(velocity.x, 0.0, 1800.0 * delta)
			state_timer -= delta
			if state_timer <= 0.0:
				state = State.IAIDO_DASH
				state_timer = 0.18
				_slash_hit_player = false
				_was_running = false
				_anim.speed_scale = 1.0
				velocity.x = _slash_dir * 860.0
				_anim.play(&"iaido_dash")
				AudioSynth.play_sfx("sword_swing", 1.25, 1.4, -2.0)
				VfxManager.spawn_pixelfx("fx_dash", global_position + Vector2(-_slash_dir * 14.0, -12.0), 1.6, _slash_dir < 0.0, 0.0, Color(0.9, 1.2, 1.3, 1.0))
				VfxManager.spawn_pixelfx("fx_enemy_slash", global_position + Vector2(_slash_dir * 18.0, -8.0), 1.75, _slash_dir < 0.0, 0.0, Color(0.9, 1.2, 1.3, 1.0), 39)

		State.IAIDO_DASH:
			state_timer -= delta
			velocity.x = _slash_dir * 860.0 # 每帧重申，防受击击退覆写后空转（同猎犬扑咬）
			if fmod(state_timer, 0.04) < delta:
				VfxManager.spawn_afterimage([_anim], Color(0.0, 0.94, 1.0, 0.6))
			_check_iaido_hit()
			if state_timer <= 0.0:
				state = State.RECOVER
				state_timer = 0.52
				blink_cooldown = 2.3
				velocity.x *= 0.2

		State.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 1500.0 * delta)
			_play_idle_or_run(delta)
			state_timer -= delta
			if state_timer <= 0.0:
				state = State.CHASE

## 依据水平移动速度与步幅 STRIDE 耦合驱动 8 帧疾跑动画，防止滑步与跳帧
func _play_idle_or_run(delta: float) -> void:
	if _anim.sprite_frames == null:
		return
	_anim.speed_scale = 1.0
	var has_run: bool = _anim.sprite_frames.has_animation(&"run")
	if not is_on_floor():
		_was_running = false
		if has_run:
			var run_fc: int = maxi(1, _anim.sprite_frames.get_frame_count(&"run"))
			_anim.animation = &"run"
			_anim.pause()
			var air_a: int = 5 if run_fc >= 16 else 3
			var air_b: int = 13 if run_fc >= 16 else 7
			_anim.frame = mini(air_a if _run_phase < (float(run_fc) * 0.5) else air_b, run_fc - 1)
		return
	var fwd_spd: float = maxf(0.0, velocity.x * facing)
	if fwd_spd > 14.0 and has_run:
		_idle_hold_t = 0.0
		if not _was_running:
			_was_running = true
		var run_fc: int = maxi(1, _anim.sprite_frames.get_frame_count(&"run"))
		_run_phase = fposmod(_run_phase + (fwd_spd / RUN_STRIDE_PX) * delta, float(run_fc))
		_anim.animation = &"run"
		_anim.pause()
		_anim.frame = int(_run_phase) % run_fc
	else:
		_idle_hold_t += delta
		if _idle_hold_t < 0.12 and _anim.animation == &"run":
			_anim.pause()
			return
		_was_running = false
		var idle_name: StringName = &"idle" if _anim.sprite_frames.has_animation(&"idle") else &"telegraph"
		if _anim.animation != idle_name or not _anim.is_playing():
			_anim.play(idle_name)

func _perform_shadow_blink() -> void:
	VfxManager.spawn_pixelfx("cyber_warp", global_position, 2.0)
	VfxManager.spawn_afterimage([_anim], Color(0.0, 0.95, 1.0, 0.75))

	var behind_x := target_player.global_position.x - target_player.facing * 110.0
	behind_x = clampf(behind_x, 95.0, 4950.0)
	global_position = Vector2(behind_x, target_player.global_position.y)
	VfxManager.spawn_pixelfx("cyber_warp", global_position, 2.0, true)
	VfxManager.spawn_sparks(global_position + Vector2(0, -50), VfxManager.COLOR_NEON_PINK, 10, 1.0)
	AudioSynth.play_sfx("dash", 0.85, 0.98, -3.0)
	_enter_slash_telegraph()

func _enter_slash_telegraph() -> void:
	state = State.SLASH_TELEGRAPH
	state_timer = 0.48
	_was_running = false
	_anim.speed_scale = 1.0
	_anim.play(&"telegraph")
	TelegraphBus.play_warn_sfx(TelegraphBus.SEM_RED, 1.08, -2.0)
	if is_instance_valid(target_player):
		var dx := target_player.global_position.x - global_position.x
		_slash_dir = signf(dx) if absf(dx) > 1.0 else facing
		facing = _slash_dir
		_anim.flip_h = facing < 0.0

func _check_iaido_hit() -> void:
	if _slash_hit_player or not is_instance_valid(target_player):
		return
	var p_pos := target_player.global_position
	if absf(p_pos.x - global_position.x) < 70.0 and absf(p_pos.y - global_position.y) < 82.0:
		_slash_hit_player = true
		target_player.take_damage(42.0 * atk_mult, Vector2(_slash_dir * 380.0, -180.0))

func _needs_hud_or_custom_redraw() -> bool:
	return state == State.IAIDO_DASH or super._needs_hud_or_custom_redraw()

func _draw() -> void:
	super._draw()
	if is_dead_ragdoll:
		return
	if state == State.IAIDO_DASH:
		var ang := 0.0 if _slash_dir >= 0.0 else PI
		EnemyBulletVfx.draw_crescent_wave(self, Vector2(_slash_dir * 38.0, -48.0), "pink", 36.0, ang, Color(1.0, 0.24, 0.74), _anim_t, 0.96)
