extends EnemyBase
class_name BossTitanMech
## B02 (S06) 关底巨型赛博机甲领主 —— 「TITAN-09 霓虹粉碎者」 (概念原画 1:1 高精视觉重制版)
## - 机体美术：霓虹紫粉重装甲 + 顶部青光勾边 + 胸口青核粉环反应炉 + 肘部无缝铰接斜持重型等离子巨炮 + 背肩微缩导弹巢
## - 落弹美术：高精度垂直巡航导弹 + 超音速炽白橙红喷射尾焰 + 贯通天顶体积浓烟柱 + 触地双层冲击波光环/飞溅岩块/火光滚烟!

signal boss_defeated

const TITAN_FRAMES_PATH := "res://assets/sprites/enemies_forge/titan_forge/godot/titan_forge.tres"
const TEX_POD := preload("res://assets/sprites/boss/titan_pod.png")
const TEX_CANNON := preload("res://assets/sprites/boss/titan_cannon.png")
const TEX_MISSILE := preload("res://assets/sprites/boss/titan_missile.png")

enum BossPhase { IDLE_COOL, MISSILE_SALVO, LASER_CHARGE, LASER_SWEEP, HYDRAULIC_STOMP, P2_DOOM_CHARGE, LASER_RECOVER }

const SALVO_DURATION := 0.78
const LASER_CHARGE_DURATION := 0.88
const LASER_SWEEP_DURATION := 1.25
const LASER_RECOVER_DURATION := 0.68

var phase: BossPhase = BossPhase.IDLE_COOL
var phase_timer: float = 1.15
var is_phase2_berserk: bool = false
var _cycle_idx: int = 0
var _anim_t: float = 0.0

var pod_part: BossWeaponPart = null
var cannon_part: BossWeaponPart = null
var pod_alive: bool = true
var cannon_alive: bool = true

# 原画 1:1 精确关节挂载点：背肩导弹巢置于左后肩甲后侧 (z_index=-1)，重型等离子炮铰接于右肘关节 (-74, -150)
var _pod_base_pos := Vector2(24.0, -238.0)
var _elbow_pivot := Vector2(-74.0, -150.0)
var _cannon_rest_offset := Vector2(-32.0, 34.0) # 相对右肘关节偏移 -> 默认中心 (-106, -116)，自然斜向下 38°!
var _cannon_aim_lift: float = 0.0 # 0.0 = 自然斜持待机姿, 1.0 = 抬臂平举横扫激光姿!

var _laser_angle: float = 0.0
var _laser_hit_icd: float = 0.0
var _doom_max_time: float = 4.5
var _kneel_offset_y: float = 0.0

# S06 视频四段连招与行走踏步状态
var _combo_into_laser: bool = false
var _laser_recoil_px: float = 0.0
var _salvo_shots_left: int = 0
var _salvo_shot_timer: float = 0.0
var _salvo_fired_carpet: bool = false
var _last_walk_frame: int = -1

func _ready() -> void:
	super._ready()
	max_hp = 1750
	apply_boss_big_config("B02")
	is_elite = true
	is_boss = true
	uses_gravity = true
	has_stance_bar = true
	max_stance = 260.0
	stance = max_stance
	facing = -1.0

	if not _bounds_init:
		arena_min_x = global_position.x - 860.0
		arena_max_x = global_position.x + 260.0

	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(138.0, 256.0)
	col.shape = rect
	col.position = Vector2(0.0, -128.0)
	add_child(col)

	if not setup_boss_sprite("res://assets/sprites/boss/S06_TITAN-09_霓虹粉碎者_frames.tres", -147.3):
		var body_anim := AnimatedSprite2D.new()
		body_anim.centered = false
		body_anim.offset = Vector2(-150.0, -286.0)
		body_anim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var tsf := load(TITAN_FRAMES_PATH) as SpriteFrames if ResourceLoader.exists(TITAN_FRAMES_PATH) else null
		if tsf != null:
			body_anim.sprite_frames = tsf
			body_anim.play(&"idle")
		add_child(body_anim)
		sprite_node = body_anim

	# 1. 背肩流线型微缩导弹巢 (置于机体后层 z_index = -1，完整保留正面圆润紫粉肩甲轮廓!)
	pod_part = BossWeaponPart.new()
	pod_part.z_index = -1
	pod_part.hide_bar_when_full = true
	pod_part.bar_offset = Vector2(8.0, -44.0)
	if boss_sprite_active():
		_pod_base_pos = Vector2(12.0, -224.0)
	pod_part.setup("背肩导弹巢", TEX_POD, 340, _pod_base_pos, Vector2(92.0, 78.0))
	pod_part.set_linear_filter(true)
	if boss_sprite_active() and pod_part._sp != null:
		pod_part._sp.visible = false
	pod_part.part_destroyed.connect(_on_pod_destroyed)
	add_child(pod_part)

	# 2. 右臂斜持重型等离子磁轨巨炮 (置于机体前层 z_index = 1，无缝衔接右臂肘部轴承!)
	cannon_part = BossWeaponPart.new()
	cannon_part.z_index = 1
	cannon_part.hide_bar_when_full = true
	cannon_part.bar_offset = Vector2(-12.0, -64.0)
	var cannon_init_pos := Vector2(-88.0, -114.0) if boss_sprite_active() else (_elbow_pivot + _cannon_rest_offset)
	cannon_part.setup("右臂等离子炮", TEX_CANNON, 360, cannon_init_pos, Vector2(118.0, 106.0))
	cannon_part.set_linear_filter(true)
	if boss_sprite_active() and cannon_part._sp != null:
		cannon_part._sp.visible = false
	cannon_part.part_destroyed.connect(_on_cannon_destroyed)
	add_child(cannon_part)

	_emit_boss_hud(true)

func _physics_process(delta: float) -> void:
	if not _bounds_init and global_position.x > 10.0:
		arena_min_x = global_position.x - 860.0
		arena_max_x = global_position.x + 260.0
		_bounds_init = true

	if _laser_hit_icd > 0.0:
		_laser_hit_icd -= delta

	# 破防跪姿下沉 55px
	var target_kneel := 55.0 if stance_broken_timer > 0.0 else 0.0
	_kneel_offset_y = move_toward(_kneel_offset_y, target_kneel, 260.0 * delta)
	var idle_bob := 0.0 if stance_broken_timer > 0.0 else sin(_anim_t * (5.6 if is_phase2_berserk else 3.0)) * 3.5
	var total_y := idle_bob + _kneel_offset_y

	var f_dir := _facing_dir()
	if is_instance_valid(sprite_node):
		# 新精灵保持脚底基准线完全锁定 (0.0px 跳位)，不再叠加 idle_bob 或跪姿下沉。
		sprite_node.position.y = 0.0 if boss_sprite_active() else total_y
	if is_instance_valid(pod_part):
		pod_part.position = Vector2(_pod_base_pos.x * f_dir, _pod_base_pos.y + (0.0 if boss_sprite_active() else total_y))

	# 右臂等离子巨炮动态肘部铰接：平时保持斜持待机姿，激光蓄力/扫射时平滑抬臂瞄准，收势期平滑回落!
	var want_lift := 1.0 if (phase == BossPhase.LASER_CHARGE or phase == BossPhase.LASER_SWEEP) else 0.0
	var lift_spd := (2.6 if phase == BossPhase.LASER_RECOVER else (1.8 if phase == BossPhase.LASER_CHARGE else 4.2)) * get_boss_cadence_scale()
	_cannon_aim_lift = move_toward(_cannon_aim_lift, want_lift, lift_spd * delta)

	# 激光发射后坐力衰减与持续震颤
	if phase == BossPhase.LASER_SWEEP:
		_laser_recoil_px = move_toward(_laser_recoil_px, 2.8, 12.0 * delta)
	else:
		_laser_recoil_px = move_toward(_laser_recoil_px, 0.0, 26.0 * delta)

	if is_instance_valid(cannon_part):
		if boss_sprite_active():
			var c_rest := Vector2(-88.0 * f_dir, -114.0)
			var c_aim := Vector2(-88.0 * f_dir, -124.0)
			cannon_part.position = c_rest.lerp(c_aim, _cannon_aim_lift) + Vector2(_laser_recoil_px * f_dir, 0.0)
			cannon_part.rotation = 0.0
		else:
			var lift_rot := _cannon_aim_lift * (0.64 + _laser_angle)
			var pivot := _elbow_pivot + Vector2(0.0, total_y)
			cannon_part.position = pivot + _cannon_rest_offset.rotated(lift_rot)
			cannon_part.rotation = lift_rot

	super._physics_process(delta)
	if hp > 0:
		_emit_boss_hud(true)

func _facing_dir() -> float:
	# 原图默认朝左 (facing <= 0 -> +1.0)，朝右时水平镜像 (-1.0)
	return 1.0 if facing <= 0.0 else -1.0

func _get_x_core_local() -> Vector2:
	if boss_sprite_active():
		var f_dir := _facing_dir()
		var rec_x := _laser_recoil_px * 0.45 * f_dir
		return Vector2(1.2 * f_dir + rec_x, -158.9)
	var idle_bob := 0.0 if stance_broken_timer > 0.0 else sin(_anim_t * (5.6 if is_phase2_berserk else 3.0)) * 3.5
	return Vector2(-35.0, -188.0 + idle_bob + _kneel_offset_y)

func _get_pod_muzzle_local(idx: int) -> Vector2:
	var f_dir := _facing_dir()
	if idx % 2 == 0:
		return Vector2(-38.0 * f_dir, -220.0)
	return Vector2(38.0 * f_dir, -226.0)

## 霸体免僵直：常规阶段打空体势仅爆火星不中断攻击；仅大招蓄力期打断并迅速切回待机（无僵直）。
func _on_stance_broken() -> void:
	super._on_stance_broken()
	if phase == BossPhase.P2_DOOM_CHARGE:
		phase = BossPhase.IDLE_COOL
		phase_timer = 0.22
		_combo_into_laser = false
		_laser_recoil_px = 0.0
		VfxManager.spawn_sparks(to_global(_get_x_core_local()), VfxManager.COLOR_TECH_CYAN, 32, 1.5, true)

func _ai_tick(delta: float) -> void:
	_anim_t += delta
	if not is_on_floor():
		velocity.y = minf(velocity.y + 1400.0 * delta, 900.0)

	if not is_phase2_berserk and hp <= int(max_hp * 0.52):
		_enter_phase2_berserk()

	if is_phase2_berserk and flash_timer <= 0.0 and stance_broken_timer <= 0.0:
		sprite_node.modulate = Color(1.16, 0.88, 1.08, 1.0)

	match phase:
		BossPhase.IDLE_COOL:
			if is_instance_valid(target_player):
				var dx_p := target_player.global_position.x - global_position.x
				if absf(dx_p) > 48.0:
					facing = -1.0 if dx_p < 0.0 else 1.0
				var target_x := clampf(target_player.global_position.x + 420.0, arena_min_x + 260.0, arena_max_x - 80.0)
				velocity.x = move_toward(velocity.x, signf(target_x - global_position.x) * (115.0 if is_phase2_berserk else 75.0), 600.0 * delta)
			phase_timer -= delta
			if phase_timer <= 0.0:
				_pick_next_attack()

		BossPhase.MISSILE_SALVO:
			velocity.x = 0.0
			if delta > 0.0 and is_instance_valid(target_player) and _salvo_shots_left > 0:
				_salvo_shot_timer -= delta
				if _salvo_shot_timer <= 0.0:
					_salvo_shot_timer = 0.085
					var pod_idx := _salvo_shots_left
					_salvo_shots_left -= 1
					_spawn_pod_launch_missile(pod_idx)
			if delta > 0.0 and not _salvo_fired_carpet and phase_timer <= SALVO_DURATION * 0.56:
				_salvo_fired_carpet = true
				_fire_carpet_missiles()
			phase_timer -= delta
			if phase_timer <= 0.0:
				if not _salvo_fired_carpet and delta > 0.0:
					_salvo_fired_carpet = true
					_fire_carpet_missiles()
				if _combo_into_laser and cannon_alive:
					# 招牌四段连招：肩上导弹巢齐射 → 无缝切入 X 核心蓄力!
					_combo_into_laser = false
					phase = BossPhase.LASER_CHARGE
					phase_timer = LASER_CHARGE_DURATION
					_laser_angle = -0.08
					TelegraphBus.play_warn_sfx(TelegraphBus.SEM_RED, 1.0, -1.5)
				else:
					_combo_into_laser = false
					phase = BossPhase.IDLE_COOL
					phase_timer = 1.15 if is_phase2_berserk else 1.45

		BossPhase.LASER_CHARGE:
			velocity.x = 0.0
			_laser_angle = -0.08
			phase_timer -= delta
			if phase_timer <= 0.0:
				phase = BossPhase.LASER_SWEEP
				phase_timer = LASER_SWEEP_DURATION
				_laser_angle = -0.08
				_laser_recoil_px = 5.8
				var muz_w := to_global(_get_cannon_muzzle_local())
				var vfx_c := VfxManager.get_canvas()
				EnemyBulletVfx.BossRadialWaveVfx.spawn(vfx_c, muz_w, "cyan", 190.0, 0.38)
				var b_angs: Array = [-110.0, 0.0, 110.0] if is_phase2_berserk else [-80.0, 80.0]
				for ay in b_angs:
					EnemyBulletVfx.BossEnergyBoltNode.spawn(vfx_c, muz_w, Vector2(-_facing_dir() * 620.0, float(ay)), 34.0 * atk_mult, "pink", target_player, "PLASMA", 56.0)
				AudioSynth.play_sfx("ult_boom", 0.92, 1.04, 0.5)
				AudioSynth.play_sfx("heavy_laser", 0.85, 0.95, 0.5)
				GameManager.request_shake(18.5, 0.38)

		BossPhase.LASER_SWEEP:
			velocity.x = 0.0
			phase_timer -= delta
			_laser_angle = lerpf(0.16, -0.08, clampf(phase_timer / LASER_SWEEP_DURATION, 0.0, 1.0))
			if delta > 0.0 and fmod(maxf(0.0, phase_timer), 0.09) < delta:
				GameManager.request_shake(7.0, 0.09)
				var m_l := _get_cannon_muzzle_local()
				var d_l := Vector2(-_facing_dir(), 0.0).rotated(_facing_dir() * _laser_angle)
				VfxManager.spawn_sparks(to_global(m_l + d_l * _get_laser_beam_len(m_l, d_l)), Color(1.0, 0.28, 0.86), 8, 1.25)
			_check_laser_beam_hit()
			if phase_timer <= 0.0:
				# 激光束收束 → 平滑进入收势待机（炮口冒烟垂臂）!
				phase = BossPhase.LASER_RECOVER
				phase_timer = LASER_RECOVER_DURATION

		BossPhase.LASER_RECOVER:
			velocity.x = 0.0
			phase_timer -= delta
			if phase_timer <= 0.0:
				phase = BossPhase.IDLE_COOL
				phase_timer = 1.05 if is_phase2_berserk else 1.35

		BossPhase.HYDRAULIC_STOMP:
			velocity.x = 0.0
			phase_timer -= delta
			if phase_timer <= 0.0:
				_execute_hydraulic_stomp()
				phase = BossPhase.IDLE_COOL
				phase_timer = 1.15

		BossPhase.P2_DOOM_CHARGE:
			velocity.x = 0.0
			phase_timer -= delta
			if delta > 0.0 and fmod(maxf(0.0, phase_timer), 0.25) < delta:
				GameManager.request_shake(4.5, 0.08)
			if phase_timer <= 0.0:
				_unleash_doom_shockwave()
				phase = BossPhase.IDLE_COOL
				phase_timer = 1.6

	_sync_titan_sprite(delta)

func _sync_titan_sprite(delta: float) -> void:
	if not boss_sprite_active():
		return
	_boss_sprite.visible = hp > 0
	_boss_sprite.flip_h = facing > 0.0

	var want_anim: StringName = &"idle"
	var speed_sc: float = 1.0
	var reverse_walk: bool = false

	if stance_broken_timer > 0.0:
		want_anim = &"break"
	else:
		match phase:
			BossPhase.IDLE_COOL:
				if absf(velocity.x) > 10.0 and _boss_sprite.sprite_frames.has_animation(&"walk"):
					want_anim = &"walk"
					speed_sc = clampf(absf(velocity.x) / 80.0, 0.72, 1.55)
					# facing=-1 朝左且 velocity.x<0 向左迈进 -> velocity.x*facing>0 为正向播放!
					reverse_walk = (velocity.x * facing) < 0.0
				else:
					want_anim = &"idle"
			BossPhase.MISSILE_SALVO:
				want_anim = &"attack"
			BossPhase.LASER_CHARGE:
				want_anim = &"core_charge" if _boss_sprite.sprite_frames.has_animation(&"core_charge") else &"attack"
			BossPhase.LASER_SWEEP:
				want_anim = &"laser_fire" if _boss_sprite.sprite_frames.has_animation(&"laser_fire") else &"attack"
			BossPhase.LASER_RECOVER:
				want_anim = &"recover" if _boss_sprite.sprite_frames.has_animation(&"recover") else &"idle"
			BossPhase.HYDRAULIC_STOMP:
				want_anim = &"stomp" if _boss_sprite.sprite_frames.has_animation(&"stomp") else &"attack"
			BossPhase.P2_DOOM_CHARGE:
				want_anim = &"core_charge" if _boss_sprite.sprite_frames.has_animation(&"core_charge") else &"attack"

	var is_loop := _boss_sprite.sprite_frames.get_animation_loop(want_anim)
	if _boss_sprite.animation != want_anim:
		if want_anim == &"walk" and reverse_walk:
			_boss_sprite.play_backwards(want_anim)
		else:
			_boss_sprite.play(want_anim)
		_last_walk_frame = -1
	elif is_loop:
		if want_anim == &"walk":
			if reverse_walk and _boss_sprite.speed_scale >= 0.0:
				_boss_sprite.play_backwards(want_anim)
			elif not reverse_walk and not _boss_sprite.is_playing():
				_boss_sprite.play(want_anim)
		elif not _boss_sprite.is_playing():
			_boss_sprite.play(want_anim)

	_boss_sprite.speed_scale = -speed_sc if (want_anim == &"walk" and reverse_walk) else speed_sc

	# 重步落地微尘与轻微液压踏地感 (第 1 帧与第 9 帧着地)
	if want_anim == &"walk" and delta > 0.0:
		var wf := _boss_sprite.frame
		if wf != _last_walk_frame and (wf == 1 or wf == 9):
			var foot_x := -38.0 * _facing_dir() if wf == 1 else 28.0 * _facing_dir()
			VfxManager.spawn_sparks(global_position + Vector2(foot_x, -4.0), Color(0.72, 0.66, 0.78, 0.65), 4, 0.55)
			GameManager.request_shake(1.6, 0.04)
		_last_walk_frame = wf

func _get_cannon_muzzle_local() -> Vector2:
	var f_dir := _facing_dir()
	if boss_sprite_active():
		var pivot := Vector2(-32.0 * f_dir, -127.0)
		var rest_muz := Vector2(-96.2 * f_dir, 20.5)
		var aim_muz := Vector2(-98.0 * f_dir, 2.8).rotated(f_dir * _laser_angle)
		var vib := (sin(_anim_t * 58.0) * 1.4) if phase == BossPhase.LASER_SWEEP else 0.0
		return pivot + rest_muz.lerp(aim_muz, _cannon_aim_lift) + Vector2((_laser_recoil_px + vib) * f_dir, 0.0)
	var idle_bob := 0.0 if stance_broken_timer > 0.0 else sin(_anim_t * (5.6 if is_phase2_berserk else 3.0)) * 3.5
	var lift_rot := _cannon_aim_lift * (0.64 + _laser_angle)
	var pivot_old := _elbow_pivot + Vector2(0.0, idle_bob + _kneel_offset_y)
	return pivot_old + Vector2(-78.0, 66.0).rotated(lift_rot)

func _enter_phase2_berserk() -> void:
	is_phase2_berserk = true
	AudioSynth.set_boss_bgm(true, 1.10)
	AudioSynth.play_sfx("ult_trigger", 0.85, 0.95, 0.0)
	TelegraphBus.play_warn_sfx(TelegraphBus.SEM_RED, 0.92, 0.0)
	GameManager.request_shake(18.0, 0.45)
	VfxManager.spawn_sparks(global_position + Vector2(-35, -188), VfxManager.COLOR_NEON_PINK, 36, 1.6)
	stance = minf(stance, 135.0)
	phase = BossPhase.P2_DOOM_CHARGE
	phase_timer = _doom_max_time

func _pick_next_attack() -> void:
	_cycle_idx += 1
	if is_phase2_berserk and (_cycle_idx % 3 == 0):
		stance = minf(max_stance, 150.0)
		phase = BossPhase.P2_DOOM_CHARGE
		phase_timer = _doom_max_time
		TelegraphBus.play_warn_sfx(TelegraphBus.SEM_RED, 0.94, -0.5)
		return

	if is_instance_valid(target_player) and absf(target_player.global_position.x - global_position.x) < 185.0 and (_cycle_idx % 2 == 0):
		phase = BossPhase.HYDRAULIC_STOMP
		phase_timer = 0.68
		TelegraphBus.play_warn_sfx(TelegraphBus.SEM_RED, 1.05, -1.5)
		return

	if pod_alive and (_cycle_idx % 2 == 1 or not cannon_alive):
		phase = BossPhase.MISSILE_SALVO
		phase_timer = SALVO_DURATION
		_combo_into_laser = cannon_alive
		_salvo_shots_left = 7 if is_phase2_berserk else 5
		_salvo_shot_timer = 0.08
		_salvo_fired_carpet = false
		TelegraphBus.play_warn_sfx(TelegraphBus.SEM_BLU, 1.0, -2.0)
	elif cannon_alive:
		phase = BossPhase.LASER_CHARGE
		phase_timer = LASER_CHARGE_DURATION
		_laser_angle = -0.08
		TelegraphBus.play_warn_sfx(TelegraphBus.SEM_RED, 1.0, -1.5)
	else:
		_fire_core_emergency_burst()
		phase = BossPhase.IDLE_COOL
		phase_timer = 1.35

func _spawn_pod_launch_missile(idx: int) -> void:
	var canvas := VfxManager.get_canvas()
	if canvas == null:
		return
	var f_dir := _facing_dir()
	var launch_pos := to_global(_get_pod_muzzle_local(idx))
	VfxManager.spawn_sparks(launch_pos, Color(1.0, 0.36, 0.78), 6, 0.75)
	if idx % 2 == 0:
		VfxManager.spawn_pixelfx("plasma_boom", launch_pos, 1.35)
	TitanPodLaunchMissileVfx.spawn(canvas, launch_pos, Vector2((-260.0 - float(idx % 3) * 70.0) * f_dir, -590.0 - float(idx % 2) * 85.0))

func is_boss_downtime_phase() -> bool:
	return phase in [BossPhase.IDLE_COOL, BossPhase.LASER_RECOVER]

func _execute_hydraulic_stomp() -> void:
	AudioSynth.play_sfx("explode", 0.82, 0.92, -0.5)
	GameManager.request_shake(14.0, 0.24)
	var stomp_pos := global_position + Vector2(-58.0, 0.0)
	var vfx_c := VfxManager.get_canvas()
	TitanMissileExplosionVfx.spawn(vfx_c, stomp_pos, 0.82)
	VfxManager.spawn_pixelfx("skill_ground_slam", stomp_pos, 2.7)
	EnemyBulletVfx.BossRadialWaveVfx.spawn(vfx_c, stomp_pos, "pink", 250.0, 0.44)
	EnemyBulletVfx.BossEnergyBoltNode.spawn(vfx_c, stomp_pos + Vector2(0.0, -28.0), Vector2(-_facing_dir() * 660.0, 0.0), 34.0 * atk_mult, "red", target_player, "CRESCENT", 62.0)
	if is_instance_valid(target_player):
		var p_pos := target_player.global_position
		if absf(p_pos.x - stomp_pos.x) <= 190.0 and absf(p_pos.y - global_position.y) <= 68.0:
			var push_x := signf(p_pos.x - global_position.x)
			if push_x == 0.0:
				push_x = -1.0
			target_player.take_damage(46.0 * atk_mult, Vector2(push_x * 380.0, -240.0))

func _fire_carpet_missiles() -> void:
	if not is_instance_valid(target_player):
		return
	var canvas := VfxManager.get_canvas()
	if canvas == null:
		return
	# 背肩发射巢点火硝烟特效
	var pod_world := to_global(_get_pod_muzzle_local(0))
	VfxManager.spawn_sparks(pod_world, Color(1.0, 0.62, 0.22), 16, 1.25, true)
	var count := 6 if is_phase2_berserk else 4
	var base_x := target_player.global_position.x
	for i in range(count):
		var strike := BossArtilleryStrike.new()
		var tx := clampf(base_x + float(i - count / 2) * 155.0 + randf_range(-16, 16), arena_min_x + 45.0, arena_max_x - 45.0)
		strike.global_position = Vector2(tx, global_position.y)
		strike.player_ref = target_player
		strike.damage = 38.0 * atk_mult
		strike.setup_delay(float(i) * (0.16 if is_phase2_berserk else 0.11))
		canvas.add_child(strike)
	AudioSynth.play_sfx("missile_launch", 0.88, 1.02, -1.0)

func _fire_core_emergency_burst() -> void:
	var canvas := VfxManager.get_canvas()
	if canvas == null or not is_instance_valid(target_player):
		return
	AudioSynth.play_sfx("missile_launch", 0.92, 1.05, -1.5)
	for i in range(3):
		var strike := BossArtilleryStrike.new()
		strike.global_position = Vector2(clampf(target_player.global_position.x + float(i - 1) * 165.0, arena_min_x + 45.0, arena_max_x - 45.0), global_position.y)
		strike.player_ref = target_player
		strike.damage = 38.0 * atk_mult
		strike.setup_delay(float(i) * 0.14)
		canvas.add_child(strike)

func _get_laser_beam_len(muz_local: Vector2, dir: Vector2) -> float:
	var max_len := 1280.0
	# 斜向下扫射触地时精准截断于钢铁地面 (y = 0)，产生灼地爆点而不穿入地下
	if dir.y > 0.015 and muz_local.y < 0.0:
		var floor_dist := -muz_local.y / dir.y
		if floor_dist > 40.0:
			max_len = minf(max_len, floor_dist)
	return max_len

func _check_laser_beam_hit() -> void:
	if _laser_hit_icd > 0.0 or not is_instance_valid(target_player):
		return
	var f_dir := _facing_dir()
	var muz_local := _get_cannon_muzzle_local()
	var origin := to_global(muz_local)
	var dir := Vector2(-f_dir, 0.0).rotated(f_dir * _laser_angle)
	var beam_len := _get_laser_beam_len(muz_local, dir) * absf(scale.x)
	# 检测玩家脚部、胸口、头部三点，巨型光束半宽随体型等比对齐!
	var beam_half_w := 66.0 * absf(scale.y)
	for y_sample in [-18.0, -48.0, -78.0]:
		var to_p := (target_player.global_position + Vector2(0.0, float(y_sample))) - origin
		var proj := to_p.dot(dir)
		if proj > -15.0 and proj < beam_len + 24.0:
			var perp := absf(to_p.cross(dir))
			if perp <= beam_half_w:
				_laser_hit_icd = 0.34
				var beam_dmg := (72.0 if is_phase2_berserk else 58.0) * atk_mult
				target_player.take_damage(beam_dmg, Vector2(-440.0, -220.0))
				VfxManager.spawn_sparks(target_player.global_position + Vector2(0, -46), VfxManager.COLOR_TECH_CYAN, 18, 1.35, true)
				return

func _unleash_doom_shockwave() -> void:
	AudioSynth.play_sfx("ult_boom", 0.82, 0.90, 1.0)
	GameManager.request_shake(24.0, 0.45)
	var vfx_c := VfxManager.get_canvas()
	TitanMissileExplosionVfx.spawn(vfx_c, global_position + Vector2(-40.0, 0.0), 1.45)
	VfxManager.spawn_pixelfx("skill_emp_dome", global_position + Vector2(0, -90), 3.6)
	VfxManager.spawn_pixelfx("fx_holy_judgment", global_position, 3.0)
	EnemyBulletVfx.BossRadialWaveVfx.spawn(vfx_c, global_position, "pink", 360.0, 0.52, true)
	for x_off in [-280.0, -520.0, -760.0]:
		var blast_pt := Vector2(clampf(global_position.x + x_off, arena_min_x + 40.0, arena_max_x - 40.0), global_position.y)
		TitanMissileExplosionVfx.spawn(VfxManager.get_canvas(), blast_pt, 0.95)
	if is_instance_valid(target_player) and target_player.global_position.y > global_position.y - 125.0:
		target_player.take_damage(78.0 * atk_mult, Vector2(-520.0, -320.0))

func _on_pod_destroyed() -> void:
	pod_alive = false
	TitanMissileExplosionVfx.spawn(VfxManager.get_canvas(), to_global(_pod_base_pos), 0.9)
	AudioSynth.play_sfx("explode", 0.78, 0.88, 0.0)
	GameManager.request_shake(16.0, 0.30)
	take_damage(220, Vector2.ZERO, true, 0.0, 135.0, true, global_position.x)

func _on_cannon_destroyed() -> void:
	cannon_alive = false
	_combo_into_laser = false
	_laser_recoil_px = 0.0
	if phase == BossPhase.LASER_CHARGE or phase == BossPhase.LASER_SWEEP or phase == BossPhase.LASER_RECOVER:
		phase = BossPhase.IDLE_COOL
		phase_timer = 0.22
	TitanMissileExplosionVfx.spawn(VfxManager.get_canvas(), to_global(_elbow_pivot + _cannon_rest_offset), 0.95)
	AudioSynth.play_sfx("explode", 0.78, 0.88, 0.0)
	GameManager.request_shake(16.0, 0.30)
	take_damage(240, Vector2.ZERO, true, 0.0, 135.0, true, global_position.x)

func _on_boss_defeated() -> void:
	remove_from_group("enemies")
	collision_layer = 0
	if is_instance_valid(pod_part):
		pod_part.queue_free()
	if is_instance_valid(cannon_part):
		cannon_part.queue_free()
	_emit_boss_hud(false)
	GameManager.boss_mechanic_updated.emit("", Color.WHITE, -1.0)
	GameManager.register_kill(true)
	GameManager.award_run_chips(65)
	TitanMissileExplosionVfx.spawn(VfxManager.get_canvas(), global_position, 1.55)
	TitanMissileExplosionVfx.spawn(VfxManager.get_canvas(), global_position + Vector2(-45, -140), 1.25)
	VfxManager.spawn_pixelfx("neon_custom", global_position + Vector2(30, -160), 3.4)
	AudioSynth.play_sfx("ult_boom", 0.75, 0.85, 1.0)
	GameManager.request_shake(26.0, 0.65)
	boss_defeated.emit()
	queue_free()

func _emit_boss_hud(vis: bool) -> void:
	if vis:
		sync_boss_hud_meta()
	var bname := "TITAN-09 霓虹粉碎者 [P2 聚变狂暴]" if is_phase2_berserk else "TITAN-09 霓虹粉碎者 // 重装机甲统帅"
	GameManager.boss_status_updated.emit(vis, bname, maxi(0, hp), max_hp, stance, max_stance, stance_broken_timer > 0.0)
	if not vis:
		return
	if phase == BossPhase.P2_DOOM_CHARGE:
		var prog := clampf(1.0 - phase_timer / _doom_max_time, 0.0, 1.0)
		GameManager.boss_mechanic_updated.emit("⚡ 湮灭炉过载：速破体势或跃上高台", TelegraphBus.COL_RED, prog)
	else:
		var parts_left := (1 if pod_alive else 0) + (1 if cannon_alive else 0)
		if parts_left > 0:
			GameManager.boss_mechanic_updated.emit("🎯 可拆武装部件：%d / 2（右臂等离子炮 / 背肩导弹巢）" % parts_left, Color(1.0, 0.72, 0.2), float(parts_left) * 0.5)
		else:
			GameManager.boss_mechanic_updated.emit("💥 双武装已拆毁 · 核心完全暴露", VfxManager.COLOR_TECH_CYAN, 0.0)

func _draw() -> void:
	if hp <= 0:
		return
	var f_dir := _facing_dir()
	var idle_bob := 0.0 if stance_broken_timer > 0.0 else sin(_anim_t * (5.6 if is_phase2_berserk else 3.0)) * 3.5
	var ky := idle_bob + _kneel_offset_y
	var core_pos := _get_x_core_local()
	if not boss_sprite_active():
		var pulse := 0.5 + 0.5 * sin(_anim_t * (9.0 if is_phase2_berserk else 4.2))
		draw_circle(core_pos, 18.0 + pulse * 4.0, Color(1.0, 0.16, 0.68, 0.16 + pulse * 0.10))
		draw_circle(core_pos, 8.0 + pulse * 1.5, Color(0.20, 0.96, 1.0, 0.20 + pulse * 0.14))

	# 损毁断口电火花细节（仅旧矢量拆分机体使用；完整像素精灵手臂内置，不再叠加旋转圆弧）
	if not cannon_alive and not boss_sprite_active():
		var c_hole := _elbow_pivot + Vector2(-8.0, 8.0 + ky)
		draw_arc(c_hole, 9.0, -_anim_t * 11.0, -_anim_t * 11.0 + 2.0, 8, VfxManager.COLOR_TECH_CYAN, 2.2)

	# 1:1 真实危险区预警框与视频同款霓虹洋红 X核心/聚能/炮臂激光绘制
	var muz := _get_cannon_muzzle_local()
	if phase == BossPhase.LASER_CHARGE:
		var prog := clampf(1.0 - phase_timer / LASER_CHARGE_DURATION, 0.0, 1.0)
		var pulse := 0.5 + 0.5 * sin(_anim_t * 30.0)

		# 1. 胸口 X 核心聚能十字耀斑 + 沿臂涌向炮口的导能光珠
		var flare_len := (16.0 + prog * 34.0) * (0.9 + 0.2 * pulse)
		draw_circle(core_pos, 14.0 + prog * 28.0, Color(1.0, 0.10, 0.56, 0.24 + 0.30 * prog))
		draw_line(core_pos + Vector2(-flare_len, -flare_len * 0.85), core_pos + Vector2(flare_len, flare_len * 0.85), Color(1.0, 0.24, 0.72, 0.88 * prog), 5.0 + 4.0 * prog)
		draw_line(core_pos + Vector2(-flare_len, flare_len * 0.85), core_pos + Vector2(flare_len, -flare_len * 0.85), Color(1.0, 0.24, 0.72, 0.88 * prog), 5.0 + 4.0 * prog)
		draw_line(core_pos + Vector2(-flare_len * 0.65, -flare_len * 0.55), core_pos + Vector2(flare_len * 0.65, flare_len * 0.55), Color(1.0, 0.94, 1.0, 0.92 * prog), 2.2 + 2.0 * prog)
		draw_line(core_pos + Vector2(-flare_len * 0.65, flare_len * 0.55), core_pos + Vector2(flare_len * 0.65, -flare_len * 0.55), Color(1.0, 0.94, 1.0, 0.92 * prog), 2.2 + 2.0 * prog)
		draw_circle(core_pos, 5.0 + prog * 10.0, Color(1.0, 0.94, 1.0, 0.72 + 0.28 * prog))
		for bi in range(3):
			var bu := fmod(_anim_t * 2.8 + float(bi) * 0.33, 1.0)
			var bead := core_pos.lerp(muz, bu)
			draw_circle(bead, 4.5 + 3.5 * prog, Color(1.0, 0.28, 0.78, 0.72 * (1.0 - bu * 0.3)))
			draw_circle(bead, 2.2 + 1.5 * prog, Color.WHITE)

		# 2. 炮口坍缩双层粉紫聚能环 + 12 道向内汇聚的电浆针刺
		var ring_r := lerpf(62.0, 18.0, fmod(_anim_t * 2.4, 1.0)) * (0.78 + 0.25 * prog)
		draw_arc(muz, ring_r, 0.0, TAU, 32, Color(1.0, 0.16, 0.64, 0.48 + 0.40 * prog), 3.6 + 2.2 * prog, true)
		draw_arc(muz, 38.0 + pulse * 6.0, 0.0, TAU, 28, Color(1.0, 0.44, 0.84, 0.28 + 0.34 * prog), 2.4, true)
		for si in range(12):
			var ang := float(si) * (TAU / 12.0) + _anim_t * 3.8
			var s_out := lerpf(58.0, 26.0, fmod(_anim_t * 2.9 + float(si) * 0.19, 1.0))
			var s_in := maxf(8.0, s_out - (16.0 + prog * 10.0))
			var d_vec := Vector2.from_angle(ang)
			draw_line(muz + d_vec * s_out, muz + d_vec * s_in, Color(1.0, 0.72, 0.96, 0.76 * prog + 0.18), 2.2)

		EnemyBulletVfx.draw_charge_orb(self, muz, "cyan", 38.0, prog, _anim_t)

	elif phase == BossPhase.LASER_SWEEP:
		var dir := Vector2(-f_dir, 0.0).rotated(f_dir * _laser_angle)
		var b_len := _get_laser_beam_len(muz, dir)
		var end_pt := muz + dir * b_len
		var nrm := dir.orthogonal()
		var surge := 1.0 + 0.08 * sin(_anim_t * 46.0)

		# 1. 四层洋红护套 + 霓虹青电浆主束 (128 / 86 / 58 / 28px)
		draw_line(muz, end_pt, Color(0.62, 0.08, 0.42, 0.42), 128.0 * surge)
		draw_line(muz, end_pt, Color(0.12, 0.86, 1.0, 0.72), 86.0 * surge)
		draw_line(muz, end_pt, Color(0.28, 0.98, 1.0, 0.95), 58.0 * surge)
		draw_line(muz, end_pt, Color(1.0, 1.0, 1.0, 0.99), 28.0 * surge)

		# 2. 沿束高速奔涌的双螺旋青白激波丝 + 外层品红电弧裂线
		for strand in [-1.0, 1.0]:
			var pts := PackedVector2Array()
			var steps := 16
			for s_i in range(steps + 1):
				var su := float(s_i) / float(steps)
				var wave := sin(su * 16.0 - _anim_t * 40.0 + float(strand) * 1.6) * (22.0 * float(strand))
				pts.append(muz.lerp(end_pt, su) + nrm * wave)
			draw_polyline(pts, Color(0.84, 1.0, 1.0, 0.82), 3.6, true)
		var arc_pts := PackedVector2Array()
		for a_i in range(13):
			var au := float(a_i) / 12.0
			var jag := sin(au * 37.0 + _anim_t * 62.0) * (36.0 if (a_i > 0 and a_i < 12) else 0.0)
			arc_pts.append(muz.lerp(end_pt, au) + nrm * jag)
		draw_polyline(arc_pts, Color(1.0, 0.22, 0.80, 0.86), 4.2, true)

		# 3. 胸口 X 核心同步过载锐利十字 X 耀斑
		var xf_len := 28.0 * surge
		draw_circle(core_pos, 32.0 * surge, Color(1.0, 0.12, 0.58, 0.30))
		draw_line(core_pos + Vector2(-xf_len, -xf_len * 0.85), core_pos + Vector2(xf_len, xf_len * 0.85), Color(1.0, 0.24, 0.72, 0.92), 8.0 * surge)
		draw_line(core_pos + Vector2(-xf_len, xf_len * 0.85), core_pos + Vector2(xf_len, -xf_len * 0.85), Color(1.0, 0.24, 0.72, 0.92), 8.0 * surge)
		draw_line(core_pos + Vector2(-xf_len * 0.72, -xf_len * 0.62), core_pos + Vector2(xf_len * 0.72, xf_len * 0.62), Color.WHITE, 3.6 * surge)
		draw_line(core_pos + Vector2(-xf_len * 0.72, xf_len * 0.62), core_pos + Vector2(xf_len * 0.72, -xf_len * 0.62), Color.WHITE, 3.6 * surge)

		# 4. 炮口 & 终端青色能量球辉光爆点
		EnemyBulletVfx.draw_orb(self, muz, "cyan", 44.0 * surge, -dir, _anim_t, 1.0, false)
		EnemyBulletVfx.draw_orb(self, end_pt, "cyan", 42.0 * surge, dir, _anim_t + 0.3, 1.0, false)

	elif phase == BossPhase.LASER_RECOVER:
		var ru := clampf(1.0 - phase_timer / LASER_RECOVER_DURATION, 0.0, 1.0)
		var ember := maxf(0.0, 1.0 - ru * 1.45)
		if ember > 0.02:
			draw_circle(muz, 20.0 * ember, Color(1.0, 0.38, 0.22, 0.34 * ember))
			draw_circle(muz, 9.0 * ember, Color(1.0, 0.78, 0.48, 0.62 * ember))
		# 6 团向上袅袅飘散膨胀的灰白散热硝烟
		for si in range(6):
			var su := fmod(ru * 1.35 + float(si) * 0.17, 1.0)
			var sx := muz.x + sin(_anim_t * 3.0 + float(si) * 1.9) * (6.0 + su * 10.0) + su * 8.0 * f_dir
			var sy := muz.y - 8.0 - su * 64.0
			var sr := lerpf(5.0, 14.5, su)
			var sa := (1.0 - su) * (1.0 - ru * 0.65) * 0.44
			draw_circle(Vector2(sx, sy), sr, Color(0.76, 0.74, 0.82, sa))

	elif phase == BossPhase.HYDRAULIC_STOMP:
		var prog := clampf(1.0 - phase_timer / 0.68, 0.0, 1.0)
		TelegraphBus.draw_aoe_box(self, Rect2(-248.0, -56.0, 380.0, 60.0), prog, TelegraphBus.SEM_RED, _anim_t)
	elif phase == BossPhase.P2_DOOM_CHARGE:
		var prog := clampf(1.0 - phase_timer / _doom_max_time, 0.0, 1.0)
		draw_circle(core_pos, 22.0 + prog * 18.0, Color(1.0, 0.12, 0.52, 0.34))
		var r1 := lerpf(118.0, 26.0, fposmod(_anim_t * 1.6, 1.0))
		var r2 := lerpf(118.0, 26.0, fposmod(_anim_t * 1.6 + 0.5, 1.0))
		draw_arc(core_pos, r1, 0.0, TAU, 32, Color(1.0, 0.14, 0.42, 0.72), 4.0, true)
		draw_arc(core_pos, r2, 0.0, TAU, 32, Color(1.0, 0.36, 0.82, 0.68), 3.0, true)
		for li in range(8):
			var la := float(li) * (TAU / 8.0) + _anim_t * 2.4
			var l_out := core_pos + Vector2.from_angle(la) * lerpf(126.0, 48.0, prog)
			var l_mid := core_pos.lerp(l_out, 0.5) + Vector2.from_angle(la + PI * 0.5) * sin(_anim_t * 28.0 + float(li)) * 12.0
			draw_polyline(PackedVector2Array([l_out, l_mid, core_pos]), Color(1.0, 0.48, 0.88, 0.82), 2.4, true)

# =========================================================================
# 通用高扩展性 Boss 独立可锁定破坏部件 (供 B01~B08 全员复用!)
# =========================================================================
class BossWeaponPart extends Area2D:
	signal part_destroyed

	var part_name: String = ""
	var max_hp: int = 350
	var hp: int = 350
	var vuln_mult: float = 1.0
	var bar_color: Color = Color(1.0, 0.68, 0.18)
	var bar_offset: Vector2 = Vector2(0.0, -66.0)
	var hide_bar_when_full: bool = false
	var custom_draw_cb: Callable = Callable()
	var _sp: Sprite2D = null
	var _cs: CollisionShape2D = null
	var _flash: float = 0.0
	var _bar_show_timer: float = 0.0

	func setup(pname: String, tex: Texture2D, max_h: int, local_pos: Vector2, hitbox_size: Vector2 = Vector2(108, 92)) -> void:
		part_name = pname
		max_hp = max_h
		hp = max_h
		position = local_pos

		collision_layer = 2
		collision_mask = 0
		add_to_group("enemies")

		_cs = CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = hitbox_size
		_cs.shape = r
		add_child(_cs)

		if tex != null:
			_sp = Sprite2D.new()
			_sp.texture = tex
			_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			add_child(_sp)

	func set_linear_filter(use_linear: bool) -> void:
		if _sp != null:
			_sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if use_linear else CanvasItem.TEXTURE_FILTER_NEAREST

	func _process(delta: float) -> void:
		if _flash > 0.0:
			_flash -= delta
			if _sp != null:
				_sp.modulate = Color(3.6, 3.6, 3.8, 1.0) if _flash > 0.0 else Color.WHITE
		if _bar_show_timer > 0.0:
			_bar_show_timer -= delta
		queue_redraw()

	func take_damage(amount: int, _k: Vector2 = Vector2.ZERO, is_crit: bool = false, _s: float = 0.0, _sd: float = 0.0, _b: bool = false, _sx: float = 0.0) -> void:
		if hp <= 0:
			return
		var eff_dmg := maxi(1, int(roundf(float(amount) * vuln_mult)))
		if vuln_mult < 0.45:
			AudioSynth.play_sfx("shield_clang", 1.2, 1.3, -5.0)
		hp -= eff_dmg
		_flash = 0.065
		_bar_show_timer = 4.5
		GameManager.register_hit(1)
		var num_col := TelegraphBus.COL_YEL if vuln_mult > 1.2 else Color(0.0, 0.95, 1.0)
		VfxManager.spawn_damage_number(global_position + Vector2(0, -45), eff_dmg, is_crit or vuln_mult > 1.2, num_col)
		if hp <= 0:
			collision_layer = 0
			remove_from_group("enemies")
			part_destroyed.emit()
			queue_free()

	func _draw() -> void:
		if custom_draw_cb.is_valid():
			custom_draw_cb.call(self, _flash > 0.0)
		if hide_bar_when_full and hp >= max_hp and _bar_show_timer <= 0.0 and vuln_mult <= 1.2:
			return
		# 反缩放保持部件血条始终水平且维持 crisp 屏幕像素尺寸 (88x7)
		var inv_s := 1.0 / maxf(0.01, absf(global_scale.x))
		draw_set_transform(bar_offset, -rotation, Vector2(inv_s, inv_s))
		var ratio := clampf(float(hp) / float(maxf(1, max_hp)), 0.0, 1.0)
		var r := Rect2(-44.0, 0.0, 88.0, 7.0)
		draw_rect(r, Color(0.03, 0.03, 0.09, 0.92), true)
		draw_rect(Rect2(r.position.x + 1.0, r.position.y + 1.0, 86.0 * ratio, 5.0), bar_color, true)
		draw_rect(r, Color(1.0, 1.0, 1.0, 0.78), false, 1.1)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# =========================================================================
# 概念原画 1:1 垂直战术巡航导弹落弹 (高精弹体 + 超音速烈焰尾羽 + 贯顶浓烟柱)
# =========================================================================
class BossArtilleryStrike extends Node2D:
	var player_ref: PlayerController = null
	var damage: float = 38.0
	var _delay: float = 0.0
	var _timer: float = 0.90
	var _max_t: float = 0.90
	var _missile_sp: Sprite2D = null
	var _started: bool = false
	var _detonated: bool = false
	var _seed: float = 0.0
	var _smoke_puffs: Array[Dictionary] = []
	# 默认关闭；仅 B08 交错轰炸启用，其他 Boss 的导弹表现与时序不变。
	var _checker_telegraph: bool = false
	var _lead_time: float = 0.0
	var _wave_delay: float = 0.0
	var _wave_index: int = 0

	func setup_delay(d: float) -> void:
		_delay = d

	func setup_checker_telegraph(lead_time: float, wave_delay: float, wave_index: int) -> void:
		_checker_telegraph = true
		_lead_time = lead_time
		_wave_delay = wave_delay
		_wave_index = wave_index
		queue_redraw()

	func _ready() -> void:
		z_index = 26
		add_to_group("enemy_projectiles")
		_seed = randf_range(0.0, 100.0)
		for i in range(22):
			_smoke_puffs.append({
				"u": float(i) / 21.0,
				"jx": randf_range(-9.0, 9.0),
				"r": randf_range(11.0, 24.0),
				"ph": randf_range(0.0, TAU),
			})
		if _delay <= 0.001:
			_begin_fall()

	func _begin_fall() -> void:
		_started = true
		_missile_sp = Sprite2D.new()
		_missile_sp.texture = EnemyBulletVfx.TEX_MISSILE
		_missile_sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		# enemy_missile.png (360x88) 朝右，旋转 +90° 后朝下，offset (-180, 0) 将红弹头锚定在 (0, 0)
		_missile_sp.rotation = PI * 0.5
		_missile_sp.scale = Vector2(0.38, 0.38)
		_missile_sp.offset = Vector2(-180.0, 0.0)
		_missile_sp.position = Vector2(0.0, -640.0)
		add_child(_missile_sp)

	func _process(delta: float) -> void:
		if _detonated:
			return
		if not _started:
			_delay -= delta
			if _delay <= 0.0:
				_begin_fall()
			elif _checker_telegraph:
				queue_redraw()
			return
		_timer -= delta
		if _timer <= 0.0:
			_detonated = true
			set_process(false)
			TitanMissileExplosionVfx.spawn(get_parent(), global_position, 1.0)
			AudioSynth.play_sfx("explode", 0.92, 1.12, -3.5)
			GameManager.request_shake(8.5, 0.18)
			if is_instance_valid(player_ref):
				var p_pos := player_ref.global_position
				if absf(p_pos.x - global_position.x) <= 74.0 and absf(p_pos.y - global_position.y) <= 68.0:
					var push_dir := signf(p_pos.x - global_position.x)
					if push_dir == 0.0:
						push_dir = -1.0
					player_ref.take_damage(damage, Vector2(push_dir * 260.0, -230.0))
			queue_free()
			return

		var p := clampf(1.0 - (_timer / _max_t), 0.0, 1.0)
		# 微加速俯冲曲线：初段悬空可见，末段高速砸地极具重量感!
		var fall_u := lerpf(p, p * p, 0.35)
		if _missile_sp != null:
			_missile_sp.position = Vector2(0.0, lerpf(-640.0, -4.0, fall_u))
		queue_redraw()

	func _draw() -> void:
		if _checker_telegraph and not _detonated:
			var remaining := maxf(_delay, 0.0) + (maxf(_timer, 0.0) if _started else 0.0)
			var total := _lead_time + _wave_delay + _max_t
			var caption := "一波·躲避" if _wave_index == 0 else "二波·换位"
			TelegraphBus.draw_boss_lightning_zone(self, Rect2(-74.0, -136.0, 148.0, 140.0), 1.0 - remaining / total, caption, remaining)
		elif not _detonated:
			var r_prog := clampf(1.0 - (_timer / _max_t), 0.0, 1.0)
			EnemyBulletVfx.draw_ground_target_ring(self, Vector2.ZERO, 68.0, Color(1.0, 0.52, 0.18), r_prog, _seed + _timer * -8.0)
		if not _started or _missile_sp == null:
			return
		var p := clampf(1.0 - (_timer / _max_t), 0.0, 1.0)
		var t_now := _seed + p * 14.0
		var nose_y := _missile_sp.position.y
		var tail_y := nose_y - 128.0
		# 弹头过热激波弧与两侧破风速线
		draw_arc(Vector2(0.0, nose_y - 10.0), 18.0, 0.15, PI - 0.15, 16, Color(1.0, 0.72, 0.24, 0.80), 3.4, true)
		draw_circle(Vector2(0.0, nose_y - 6.0), 12.0, Color(1.0, 0.48, 0.12, 0.28))
		for sx_l in [-22.0, 22.0]:
			draw_line(Vector2(sx_l, nose_y - 16.0), Vector2(sx_l, nose_y - 106.0), Color(0.95, 0.90, 0.92, 0.26), 1.8)

		# 贯通天顶的体积滚滚浓烟尾迹柱 (下部受尾焰映照呈暖橙琥珀光，上部渐变深灰紫工业浓烟!)
		var smoke_start_y := tail_y - 46.0
		var smoke_top_y := -760.0
		if smoke_start_y > smoke_top_y:
			# 中轴烟柱柔化底衬
			draw_line(Vector2(0.0, smoke_start_y), Vector2(0.0, smoke_top_y), Color(0.22, 0.20, 0.28, 0.34), 22.0)
			for sp in _smoke_puffs:
				var su: float = float(sp["u"])
				var sy := lerpf(smoke_start_y, smoke_top_y, su)
				var sway := sin(t_now * 1.8 + float(sp["ph"])) * (4.0 + su * 10.0)
				var sx: float = float(sp["jx"]) * (0.4 + su * 0.9) + sway
				var sr: float = float(sp["r"]) * (0.72 + su * 0.65)
				var fade := (1.0 - su * 0.68) * 0.46
				# 靠近喷口前 28% 的烟团底部被火箭烈焰染成暖金橙色!
				var fire_lit := clampf(1.0 - su / 0.28, 0.0, 1.0)
				var dark_smoke := Color(0.20, 0.19, 0.27, fade)
				var warm_smoke := Color(0.96, 0.54, 0.24, fade * 1.15)
				draw_circle(Vector2(sx, sy), sr, dark_smoke.lerp(warm_smoke, fire_lit * 0.72))
				if fire_lit > 0.15:
					draw_circle(Vector2(sx * 0.6, sy + sr * 0.28), sr * 0.62, Color(1.0, 0.74, 0.36, fade * fire_lit * 0.85))

		# 3. 导弹尾部超音速炽白-金橙-赤红三层倒水滴喷射尾焰! (严格对齐原画烈焰造型)
		var flick1 := sin(t_now * 31.0) * 9.0
		var flick2 := cos(t_now * 23.0) * 6.0
		var flame_h := 94.0 + flick1
		var noz := Vector2(0.0, tail_y + 3.0)

		# 外围柔和橙红火光晕
		draw_circle(noz + Vector2(0.0, -30.0), 32.0, Color(1.0, 0.38, 0.08, 0.26))

		# 外层赤橙咆哮分叉火舌
		var outer_flame := PackedVector2Array([
			noz + Vector2(-9.0, 2.0),
			noz + Vector2(-17.0, -28.0),
			noz + Vector2(-11.0, -flame_h * 0.68),
			noz + Vector2(-15.0, -flame_h * 0.82),
			noz + Vector2(flick2 * 0.35, -flame_h),
			noz + Vector2(14.0, -flame_h * 0.78),
			noz + Vector2(10.0, -flame_h * 0.62),
			noz + Vector2(17.0, -26.0),
			noz + Vector2(9.0, 2.0),
		])
		draw_colored_polygon(outer_flame, Color(1.0, 0.36, 0.08, 0.92))

		# 中层亮金琥珀火焰
		var mid_h := flame_h * 0.72
		var mid_flame := PackedVector2Array([
			noz + Vector2(-6.5, 2.0),
			noz + Vector2(-11.5, -22.0),
			noz + Vector2(flick2 * 0.2, -mid_h),
			noz + Vector2(11.5, -22.0),
			noz + Vector2(6.5, 2.0),
		])
		draw_colored_polygon(mid_flame, Color(1.0, 0.76, 0.20, 0.96))

		# 内层过曝炽白超音速马赫火核
		var core_h := flame_h * 0.44
		var core_flame := PackedVector2Array([
			noz + Vector2(-4.0, 2.0),
			noz + Vector2(-6.5, -14.0),
			noz + Vector2(0.0, -core_h),
			noz + Vector2(6.5, -14.0),
			noz + Vector2(4.0, 2.0),
		])
		draw_colored_polygon(core_flame, Color(1.0, 0.99, 0.90, 1.0))

		# 飞溅上升火星微粒
		for e_i in range(6):
			var eu := fmod(p * 3.2 + float(e_i) * 0.17, 1.0)
			var ex := sin(_seed + float(e_i) * 2.7 + eu * 5.0) * (10.0 + eu * 18.0)
			var ey := noz.y - 24.0 - eu * 135.0
			draw_circle(Vector2(ex, ey), 2.1 * (1.0 - eu * 0.5), Color(1.0, 0.82, 0.32, 0.9 * (1.0 - eu)))


# =========================================================================
# 概念原画 1:1 触地大爆炸特效：
# 半球形金白冲击波穹顶 + 悬浮透视水平光环 + 赛璐璐受光飞溅碎岩 + 火光映照地面滚烟!
# =========================================================================
class TitanMissileExplosionVfx extends Node2D:
	var scale_mult: float = 1.0
	var _age: float = 0.0
	var _duration: float = 0.76
	var _rocks: Array[Dictionary] = []
	var _clouds: Array[Dictionary] = []
	var _rays: Array[Dictionary] = []

	static func spawn(parent_node: Node, world_pos: Vector2, s_mult: float = 1.0) -> void:
		if parent_node == null:
			return
		var fx := TitanMissileExplosionVfx.new()
		fx.global_position = world_pos
		fx.scale_mult = s_mult
		parent_node.add_child(fx)

	func _ready() -> void:
		z_index = 34
		# 生成 12 块带重力抛物线与旋转的赛璐璐多边形碎石残骸
		for i in range(12):
			var side := -1.0 if (i % 2 == 0) else 1.0
			var spd_x := side * randf_range(85.0, 340.0) * scale_mult
			var spd_y := -randf_range(190.0, 460.0) * scale_mult
			var rad := randf_range(6.5, 14.5) * scale_mult
			var poly := PackedVector2Array()
			for v in range(5):
				var va := float(v) * TAU / 5.0 + randf_range(-0.28, 0.28)
				var vr := rad * randf_range(0.65, 1.15)
				poly.append(Vector2.from_angle(va) * vr)
			_rocks.append({
				"pos": Vector2(side * randf_range(4.0, 22.0), -randf_range(4.0, 18.0)),
				"vel": Vector2(spd_x, spd_y),
				"rot": randf_range(0.0, TAU),
				"vrot": side * randf_range(5.0, 13.0),
				"poly": poly,
			})

		# 生成左右翻滚扩散的地面双色浓烟团 (外层深紫灰冷烟 + 内层火光暖橙金烟!)
		for c_i in range(16):
			var side := -1.0 if (c_i < 8) else 1.0
			var slot := float(c_i % 8) / 7.0
			_clouds.append({
				"dir": side,
				"slot": slot,
				"y_off": -randf_range(6.0, 34.0) * scale_mult * (1.0 - slot * 0.35),
				"r_base": randf_range(22.0, 44.0) * scale_mult * (0.75 + (1.0 - absf(slot - 0.45)) * 0.5),
			})

		# 生成向上放射的刺眼金白爆裂光芒射线
		for r_i in range(9):
			var ang := lerpf(-PI + 0.18, -0.18, float(r_i) / 8.0) + randf_range(-0.06, 0.06)
			_rays.append({
				"dir": Vector2.from_angle(ang),
				"len": randf_range(68.0, 138.0) * scale_mult,
				"w": randf_range(5.0, 11.0) * scale_mult,
			})

	func _process(delta: float) -> void:
		_age += delta
		if _age >= _duration:
			queue_free()
			return
		for rk in _rocks:
			var vel: Vector2 = rk["vel"]
			vel.y += 1080.0 * scale_mult * delta
			var np: Vector2 = (rk["pos"] as Vector2) + vel * delta
			if np.y > -3.0 and vel.y > 0.0:
				np.y = -3.0
				vel.y = -vel.y * 0.36
				vel.x *= 0.72
			rk["pos"] = np
			rk["vel"] = vel
			rk["rot"] = float(rk["rot"]) + float(rk["vrot"]) * delta
		queue_redraw()

	func _draw() -> void:
		var u := clampf(_age / _duration, 0.0, 1.0)
		var ease_out := 1.0 - pow(1.0 - u, 2.6)
		var flash_a := clampf(1.0 - u / 0.52, 0.0, 1.0)
		var smoke_a := clampf(1.0 - maxf(0.0, u - 0.25) / 0.75, 0.0, 1.0)
		var s := scale_mult

		# 1. 地面左右翻滚的体积浓烟云 (先画外侧深灰紫烟，再叠中心火光映照的暖金琥珀云!)
		for cl in _clouds:
			var dir_f: float = float(cl["dir"])
			var slot: float = float(cl["slot"])
			var spread := (24.0 + slot * 155.0) * s * (0.35 + 0.65 * ease_out)
			var cy: float = float(cl["y_off"]) - ease_out * 14.0 * (1.0 - slot * 0.5)
			var cr: float = float(cl["r_base"]) * (0.55 + 0.65 * ease_out)
			var cx := dir_f * spread
			# 外层暗紫灰体积烟
			draw_circle(Vector2(cx, cy - 4.0), cr * 1.06, Color(0.24, 0.21, 0.31, 0.72 * smoke_a))
			# 内侧受爆炸中心照亮的暖橙桃金烟团下缘
			var warm_w := clampf(1.0 - slot * 0.85, 0.15, 1.0) * clampf(1.0 - u * 0.85, 0.0, 1.0)
			draw_circle(Vector2(cx - dir_f * cr * 0.24, cy + 3.0), cr * 0.82, Color(0.96, 0.58, 0.28, 0.76 * smoke_a * warm_w))
			if slot < 0.45 and flash_a > 0.05:
				draw_circle(Vector2(cx - dir_f * cr * 0.32, cy + 5.0), cr * 0.54, Color(1.0, 0.86, 0.48, 0.82 * flash_a))

		# 2. 半球形金白冲击波穹顶 (严格复刻原画拱跨爆炸上空的纤细高亮金白弧罩!)
		if u < 0.68:
			var dome_u := clampf(u / 0.68, 0.0, 1.0)
			var dome_e := 1.0 - pow(1.0 - dome_u, 2.4)
			var dome_r := lerpf(36.0, 134.0, dome_e) * s
			var dome_a := (1.0 - dome_u) * 0.95
			draw_arc(Vector2(0.0, -2.0), dome_r, -PI, 0.0, 40, Color(1.0, 0.62, 0.18, dome_a * 0.45), 9.0 * s, true)
			draw_arc(Vector2(0.0, -2.0), dome_r, -PI, 0.0, 40, Color(1.0, 0.96, 0.82, dome_a), 2.8 * s, true)

		# 3. 爆心刺眼放射光芒星芒 & 垂直光柱余晖
		if flash_a > 0.02:
			# 垂直残余尾焰光柱
			draw_line(Vector2(0.0, -4.0), Vector2(0.0, -145.0 * s * flash_a), Color(1.0, 0.68, 0.22, 0.52 * flash_a), 16.0 * s)
			draw_line(Vector2(0.0, -4.0), Vector2(0.0, -125.0 * s * flash_a), Color(1.0, 0.98, 0.88, 0.88 * flash_a), 6.0 * s)
			for ry in _rays:
				var rdir: Vector2 = ry["dir"]
				var rlen: float = float(ry["len"]) * (0.45 + 0.65 * (1.0 - flash_a * 0.4))
				var rw: float = float(ry["w"]) * flash_a
				var nrm := rdir.orthogonal()
				var spike := PackedVector2Array([
					Vector2(0.0, -3.0) - nrm * rw,
					Vector2(0.0, -3.0) + rdir * rlen,
					Vector2(0.0, -3.0) + nrm * rw,
				])
				draw_colored_polygon(spike, Color(1.0, 0.74, 0.22, 0.85 * flash_a))
				var inner_spike := PackedVector2Array([
					Vector2(0.0, -3.0) - nrm * (rw * 0.45),
					Vector2(0.0, -3.0) + rdir * (rlen * 0.72),
					Vector2(0.0, -3.0) + nrm * (rw * 0.45),
				])
				draw_colored_polygon(inner_spike, Color(1.0, 0.99, 0.90, 0.96 * flash_a))
			draw_circle(Vector2(0.0, -6.0), 26.0 * s * flash_a, Color(1.0, 0.98, 0.88, 0.96 * flash_a))

		# 4. 悬浮于爆心上方的水平透视炽白金光环 (原画最具辨识度的腰部椭圆激波环!)
		if u < 0.62:
			var ring_u := clampf(u / 0.62, 0.0, 1.0)
			var ring_rx := lerpf(26.0, 66.0, 1.0 - pow(1.0 - ring_u, 2.2)) * s
			var ring_y := lerpf(-44.0, -68.0, ring_u) * s
			var ring_a := (1.0 - ring_u) * 0.98
			draw_set_transform(Vector2(0.0, ring_y), 0.0, Vector2(1.0, 0.19))
			draw_arc(Vector2.ZERO, ring_rx, 0.0, TAU, 32, Color(1.0, 0.68, 0.22, ring_a * 0.55), 14.0 * s)
			draw_arc(Vector2.ZERO, ring_rx, 0.0, TAU, 32, Color(1.0, 0.99, 0.92, ring_a), 5.2 * s)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 5. 赛璐璐描边受光飞溅碎岩块与火星!
		var rock_a := clampf(1.0 - maxf(0.0, u - 0.55) / 0.45, 0.0, 1.0)
		for rk in _rocks:
			var rp: Vector2 = rk["pos"]
			var rrot: float = float(rk["rot"])
			var poly: PackedVector2Array = rk["poly"]
			draw_set_transform(rp, rrot, Vector2.ONE)
			draw_colored_polygon(poly, Color(0.28, 0.25, 0.34, rock_a))
			# 朝向爆心侧的暖金火光受光面高光边
			draw_line(poly[0], poly[1], Color(1.0, 0.76, 0.34, rock_a), 2.2)
			draw_polyline(CyberUiTheme.close_poly(poly), Color(0.08, 0.06, 0.12, rock_a), 1.6, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# =========================================================================
# S06 肩上导弹巢齐射抛物升空引导导弹 VFX (浓白尾烟 + 粉紫弹头)
# =========================================================================
class TitanPodLaunchMissileVfx extends Node2D:
	var vel: Vector2 = Vector2(-280.0, -600.0)
	var _age: float = 0.0
	var _life: float = 0.62
	var _trail: Array[Vector2] = []

	static func spawn(parent_node: Node, world_pos: Vector2, init_vel: Vector2) -> void:
		if parent_node == null:
			return
		var fx := TitanPodLaunchMissileVfx.new()
		fx.global_position = world_pos
		fx.vel = init_vel
		fx.z_index = 28
		parent_node.add_child(fx)

	func _ready() -> void:
		add_to_group("enemy_projectiles")

	func _process(delta: float) -> void:
		_age += delta
		if _age >= _life:
			queue_free()
			return
		_trail.append(global_position)
		if _trail.size() > 12:
			_trail.pop_front()
		vel.y -= 280.0 * delta
		global_position += vel * delta
		queue_redraw()

	func _draw() -> void:
		var u := clampf(_age / _life, 0.0, 1.0)
		var alpha := 1.0 - maxf(0.0, u - 0.55) / 0.45
		for i in range(_trail.size()):
			var tu := float(i + 1) / float(maxi(1, _trail.size()))
			var lp := to_local(_trail[i])
			draw_circle(lp, lerpf(11.0, 4.5, tu), Color(0.92, 0.90, 0.94, alpha * tu * 0.58))
		var dir := vel.normalized()
		draw_set_transform(Vector2.ZERO, dir.angle(), Vector2.ONE)
		draw_polyline(PackedVector2Array([Vector2(-72.0, 0.0), Vector2(-56.0, -4.0), Vector2(-42.0, 0.0), Vector2(-56.0, 4.0)]), Color(1.0, 0.42, 0.82, 0.86 * alpha), 4.5, true)
		draw_line(Vector2(-70.0, 0.0), Vector2(-44.0, 0.0), Color(1.0, 0.86, 0.48, 0.92 * alpha), 2.6, true)
		draw_texture_rect(EnemyBulletVfx.TEX_MISSILE, Rect2(-52.0, -9.5, 76.0, 19.0), false, Color(1.0, 1.0, 1.0, alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
