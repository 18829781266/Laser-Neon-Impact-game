extends EnemyBase
class_name HeavyShieldMech
## 重装持盾机械兵 (重制高精度像素动画：液压重步交替行进 walk + 蓄力盾闪 bash_windup + 破城冲撞 bash_charge)

const MECH_FRAMES_PATH := "res://assets/sprites/enemies_forge/shield_mech_forge/godot/shield_mech_forge.tres"

enum MechState { ADVANCE, TURN_DELAY, BASH_WINDUP, BASH_CHARGE, COOLDOWN }

var state: MechState = MechState.ADVANCE
var state_timer: float = 0.0
var _pending_facing: float = -1.0
var _bash_hit_done: bool = false
var _anim: AnimatedSprite2D = null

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
	_anim.offset = Vector2(-88.0, -148.0)
	_anim.flip_h = true # 默认朝左面对玩家
	_anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sf := load(MECH_FRAMES_PATH) as SpriteFrames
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
				_anim.pause()
				return

			velocity.x = move_toward(velocity.x, facing * 105.0, 900.0 * delta)
			if _anim.animation != &"walk" or not _anim.is_playing():
				_anim.play(&"walk")

			if absf(dx) < 185.0 and absf(dy) < 85.0:
				state = MechState.BASH_WINDUP
				state_timer = 0.48
				velocity.x = 0.0
				_anim.play(&"bash_windup")
				AudioSynth.play_sfx("ui_hover", 0.7, 0.85, -4.0)

		MechState.TURN_DELAY:
			state_timer -= delta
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
				velocity.x = facing * 520.0
				_anim.play(&"bash_charge")
				VfxManager.spawn_forge_fx("dash_burst", global_position + Vector2(-facing * 18.0, -52.0), Vector2(2.1 * facing, 2.1))
				AudioSynth.play_sfx("sword_swing", 0.72, 0.82, -2.0)

		MechState.BASH_CHARGE:
			state_timer -= delta
			if fmod(state_timer, 0.05) < delta:
				VfxManager.spawn_afterimage([_anim], Color(0.0, 0.9, 1.0, 0.45))
			if not _bash_hit_done and absf(target_player.global_position.x - global_position.x) < 62.0 and absf(dy) < 85.0:
				_bash_hit_done = true
				target_player.take_damage(24.0, Vector2(facing * 420.0, -200.0))
			if state_timer <= 0.0:
				state = MechState.COOLDOWN
				state_timer = 0.55
				velocity.x = 0.0
				_anim.play(&"walk")
				_anim.pause()

		MechState.COOLDOWN:
			state_timer -= delta
			if state_timer <= 0.0:
				state = MechState.ADVANCE

func _draw() -> void:
	super._draw()
	if is_dead_ragdoll:
		return
	if state == MechState.BASH_WINDUP:
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(-36, -142), "⚠ 盾击冲撞", HORIZONTAL_ALIGNMENT_CENTER, 72, 13, Color(1.0, 0.78, 0.2))
