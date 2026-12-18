extends RefCounted
class_name TacticalEnemies
## 战役扩展教学敌人与高阶精英合集 (E04 ~ E08)
## 每一类敌人均承担明确的 Boss 机制前置教学职责，并严格接入 TelegraphBus 三件套读招系统：
## - E04 RailgunTrooper (磁轨蓄力铳兵): 黄●[反] 直线光矛弹反教学 -> 对应 B03/B04/B05/B08 弹反核心
## - E05 PlasmaMortarTech (等离子迫击炮兵): 蓝■[退] 延迟落点封区与地面电浆池教学 -> 对应 B02/B04/B07 场地压缩
## - E06 AegisRelayDrone (纳米护盾信标机): 绿✚[断] 护盾共生链路与断链 EMP 反噬教学 -> 对应 B04 矩阵 / B08 再生环
## - E07 MagChainHound (磁链猎犬精英): 紫◆[破] 无视霸体飞扑抓取与扑空卡死奖赏教学 -> 对应 B05/B07/B08 破霸体抓投
## - E08 PhaseRefractSniper (相位折射狙击手): >420px 远距折射盾 + Tier 5 双拍异色时序 [1:蓝■ ➔ 2:黄●] 教学 -> 对应 B06/B07/B08

const ARTILLERY_FRAMES_PATH := "res://assets/sprites/enemies_forge/artillery_mech_forge/godot/artillery_mech_forge.tres"
const HOUND_FRAMES_PATH := "res://assets/sprites/enemies_forge/hound_forge/godot/hound_forge.tres"
const SNIPER_FRAMES_PATH := "res://assets/sprites/enemies_forge/sniper_forge/godot/sniper_forge.tres"

## 通用地面敌人步幅-动画耦合驱动器：根据真实水平移动速度 vx 乘以面向符号推进走跑帧率，确保前进/后退步态均不滑步
static func update_stride_locomotion(
	anim: AnimatedSprite2D,
	vx: float,
	facing_dir: float,
	on_floor: bool,
	phase: float,
	stride_px: float,
	delta: float,
	move_anim: StringName = &"walk",
	idle_anim: StringName = &"idle",
	airborne_frame: int = 3
) -> float:
	if anim == null or anim.sprite_frames == null:
		return phase
	anim.speed_scale = 1.0
	var has_move := anim.sprite_frames.has_animation(move_anim)
	if not on_floor and has_move:
		var fc_air: int = maxi(1, anim.sprite_frames.get_frame_count(move_anim))
		anim.animation = move_anim
		anim.pause()
		anim.frame = mini(airborne_frame, fc_air - 1)
		return phase
	if absf(vx) > 12.0 and has_move:
		var fc: int = maxi(1, anim.sprite_frames.get_frame_count(move_anim))
		var signed_spd: float = vx * facing_dir
		var next_phase: float = fposmod(phase + (signed_spd / maxf(4.0, stride_px)) * delta, float(fc))
		anim.animation = move_anim
		anim.pause()
		anim.frame = int(next_phase) % fc
		return next_phase
	if anim.sprite_frames.has_animation(idle_anim):
		if anim.animation != idle_anim or not anim.is_playing():
			anim.play(idle_anim)
	elif has_move:
		anim.animation = move_anim
		anim.pause()
		anim.frame = 0
	return 0.0


# ==============================================================================
# 附属投射物与地面危险区：等离子迫击炮弹 & 持续电浆封锁池
# ==============================================================================
class PlasmaHazardZone extends Node2D:
	var target_player: PlayerController = null
	var zone_width: float = 200.0
	var duration: float = 3.5
	var tick_damage: float = 17.0
	var _age: float = 0.0
	var _dmg_cd: float = 0.15

	func _ready() -> void:
		z_index = 12

	func _physics_process(delta: float) -> void:
		_age += delta
		if _age >= duration:
			queue_free()
			return
		_dmg_cd -= delta
		if _dmg_cd <= 0.0 and is_instance_valid(target_player):
			var px := target_player.global_position.x
			var py := target_player.global_position.y
			if absf(px - global_position.x) <= zone_width * 0.5 and absf(py - global_position.y) <= 44.0:
				_dmg_cd = 0.55
				target_player.take_damage(tick_damage, Vector2(0.0, -120.0))
				VfxManager.spawn_sparks(target_player.global_position + Vector2(0, -24), TelegraphBus.COL_BLU, 8, 0.8)
		queue_redraw()

	func _draw() -> void:
		var remain_u := clampf(1.0 - _age / maxf(0.1, duration), 0.0, 1.0)
		var hw := zone_width * 0.5
		var col := TelegraphBus.COL_BLU
		draw_rect(Rect2(-hw, -18.0, zone_width, 22.0), Color(col.r, col.g, col.b, 0.24 * remain_u), true)
		draw_rect(Rect2(-hw, -4.0, zone_width, 8.0), Color(0.35, 0.88, 1.0, 0.65 * remain_u), true)
		draw_rect(Rect2(-hw, -18.0, zone_width, 22.0), Color(1.0, 1.0, 1.0, 0.55 * remain_u), false, 1.6)
		# 液体电浆的水平折射纹、能量网格与边缘电弧，判定范围保持原样。
		for gx in range(int(-hw), int(hw), 20):
			draw_line(Vector2(gx, -17), Vector2(gx + 10, 3), Color(0.35, 0.84, 1.0, 0.20 * remain_u), 1.0, true)
		for i in range(4):
			var y: float = -2.0 - i * 4.0
			var wave := PackedVector2Array()
			for j in range(17):
				wave.append(Vector2(lerpf(-hw, hw, j / 16.0), y + sin(j * 1.1 + _age * 6.0 + i) * 2.2))
			draw_polyline(wave, Color(0.44, 0.88, 1.0, (0.28 + i * 0.07) * remain_u), 1.3, true)
		for i in range(7):
			var bx := lerpf(-hw + 16.0, hw - 16.0, float(i) / 6.0) + sin(_age * 7.0 + float(i) * 1.3) * 8.0
			var bh := 10.0 + 12.0 * absf(sin(_age * 9.5 + float(i)))
			draw_line(Vector2(bx, 0.0), Vector2(bx, -bh * remain_u), Color(0.75, 0.96, 1.0, 0.85 * remain_u), 2.2)


class PlasmaMortarShell extends Node2D:
	var start_pos: Vector2 = Vector2.ZERO
	var target_pos: Vector2 = Vector2.ZERO
	var flight_duration: float = 0.80
	var target_player: PlayerController = null
	var impact_damage: float = 34.0
	var zone_tick_damage: float = 17.0
	var zone_width: float = 200.0
	var zone_duration: float = 3.5
	var _t: float = 0.0
	var _detonated: bool = false

	func _ready() -> void:
		z_index = 46
		global_position = start_pos

	func _physics_process(delta: float) -> void:
		if _detonated:
			return
		_t += delta
		var u := clampf(_t / maxf(0.15, flight_duration), 0.0, 1.0)
		var arc_h := 220.0 * 4.0 * u * (1.0 - u)
		global_position = start_pos.lerp(target_pos, u) + Vector2(0.0, -arc_h)
		if u >= 1.0:
			_detonate()
			return
		queue_redraw()

	func _detonate() -> void:
		if _detonated:
			return
		_detonated = true
		set_physics_process(false)
		VfxManager.spawn_pixelfx("plasma_boom", target_pos + Vector2(0, -18), 2.15)
		VfxManager.spawn_sparks(target_pos + Vector2(0, -14), TelegraphBus.COL_BLU, 18, 1.25, true)
		AudioSynth.play_sfx("explode", 0.96, 1.08, -2.5)
		GameManager.request_shake(7.5, 0.16)
		if is_instance_valid(target_player):
			var p_pos := target_player.global_position
			if absf(p_pos.x - target_pos.x) <= zone_width * 0.48 and absf(p_pos.y - target_pos.y) <= 68.0:
				var dir_x := signf(p_pos.x - target_pos.x)
				if dir_x == 0.0:
					dir_x = 1.0
				target_player.take_damage(impact_damage, Vector2(dir_x * 260.0, -195.0))
		if get_parent() != null:
			var hz := PlasmaHazardZone.new()
			hz.global_position = target_pos
			hz.target_player = target_player
			hz.tick_damage = zone_tick_damage
			hz.zone_width = zone_width
			hz.duration = zone_duration
			get_parent().add_child(hz)
		queue_free()

	func _draw() -> void:
		# 蓝色电浆迫击炮弹：陶瓷尾翼、旋转约束环、内芯和飞行方向尾迹。
		var velocity_dir := (target_pos - start_pos + Vector2(0, -220 * (1.0 - 2.0 * _t / maxf(flight_duration, 0.1)))).normalized()
		var n := velocity_dir.orthogonal()
		draw_line(-velocity_dir * 12, -velocity_dir * 36, Color(0.16, 0.52, 1.0, 0.30), 9, true)
		for s in [-1.0, 1.0]:
			draw_colored_polygon(PackedVector2Array([-velocity_dir * 7, -velocity_dir * 19 + n * s * 10, velocity_dir * 4 + n * s * 5]), Color(0.12, 0.23, 0.40))
		draw_circle(Vector2.ZERO, 15, Color(0.16, 0.52, 1.0, 0.19))
		draw_arc(Vector2.ZERO, 12, _t * 11, _t * 11 + PI * 1.65, 24, TelegraphBus.COL_BLU.lightened(0.3), 2.6, true)
		draw_circle(Vector2.ZERO, 7.5, TelegraphBus.COL_BLU)
		draw_circle(Vector2(-1.5, -2.0), 3.6, Color(1.3, 1.4, 1.5))
		for i in range(3):
			draw_circle(-velocity_dir * (28 + i * 9), 2.0 - i * 0.4, Color(0.27, 0.78, 1.0, 0.50 - i * 0.1))


# ==============================================================================
# E04: 磁轨蓄力铳兵 (RailgunTrooper) —— 黄●[反] 弹反入门教官
# ==============================================================================
class RailgunTrooper extends EnemyBase:
	const WINDUP_SEC := 0.72
	var _anim_t: float = 0.0
	var _fire_cd: float = 1.6
	var _windup: float = 0.0
	var _recoil: float = 0.0
	var _aim_dir: Vector2 = Vector2.LEFT
	var _anim: AnimatedSprite2D = null
	var _walk_phase: float = 0.0

	func _ready() -> void:
		super._ready()
		max_hp = 160
		hp = max_hp
		is_elite = false
		has_stance_bar = true
		max_stance = 75.0
		stance = max_stance

		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(38.0, 88.0)
		col.shape = rect
		col.position = Vector2(0.0, -44.0)
		add_child(col)

		_anim = AnimatedSprite2D.new()
		_anim.centered = false
		_anim.offset = Vector2(-288.0, -480.0)
		_anim.scale = Vector2(1.0 / 3.0, 1.0 / 3.0)
		_anim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var sf := load(ARTILLERY_FRAMES_PATH) as SpriteFrames if ResourceLoader.exists(ARTILLERY_FRAMES_PATH) else null
		if sf != null:
			_anim.sprite_frames = sf
			_anim.play(&"walk")
		add_child(_anim)
		sprite_node = _anim

	func _ai_tick(delta: float) -> void:
		_anim_t += delta
		_recoil = move_toward(_recoil, 0.0, 28.0 * delta)
		if not is_on_floor():
			velocity.y += 1350.0 * delta
		if not is_instance_valid(target_player):
			velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
			_anim.flip_h = facing < 0.0
			_walk_phase = TacticalEnemies.update_stride_locomotion(_anim, velocity.x, facing, is_on_floor(), _walk_phase, 16.0, delta, &"walk", &"idle")
			return

		var dx := target_player.global_position.x - global_position.x
		var adx := absf(dx)
		if _windup <= 0.0 and adx > 10.0:
			facing = signf(dx)
		_anim.flip_h = facing < 0.0

		if _windup > 0.0:
			_windup -= delta
			velocity.x = move_toward(velocity.x, 0.0, 950.0 * delta)
			_anim.speed_scale = 1.0
			if _anim.animation != &"aim_rail" or not _anim.is_playing():
				_anim.play(&"aim_rail")
			if _windup <= 0.0:
				_fire_parry_lance()
			return

		# 保持 260~440px 中距离射击姿态 (叠加液压重步律动，进退均随真实水平位移反向/正向驱动步态)
		var step_u: float = fmod(_walk_phase, 4.0) / 4.0
		var gait_mult: float = 1.0 - 0.12 * sin(step_u * TAU)
		if adx < 210.0:
			velocity.x = -facing * 125.0 * gait_mult
		elif adx > 470.0:
			velocity.x = facing * 145.0 * gait_mult
		else:
			velocity.x = move_toward(velocity.x, 0.0, 680.0 * delta)
		_walk_phase = TacticalEnemies.update_stride_locomotion(_anim, velocity.x, facing, is_on_floor(), _walk_phase, 16.0, delta, &"walk", &"idle")

		_fire_cd -= delta
		if _fire_cd <= 0.0 and adx <= 760.0 and TelegraphBus.try_acquire_heavy_slot(get_instance_id(), WINDUP_SEC + 0.15):
			_windup = WINDUP_SEC
			_fire_cd = 2.95
			var p_aim := target_player.global_position + Vector2(0.0, -46.0)
			var muzzle := global_position + Vector2(facing * 36.0, -56.0)
			_aim_dir = (p_aim - muzzle).normalized()
			if _aim_dir.length_squared() < 0.01:
				_aim_dir = Vector2(facing, 0.0)
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_YEL, 1.0, -1.5)

	func _fire_parry_lance() -> void:
		TelegraphBus.release_heavy_slot(get_instance_id())
		_recoil = 11.0
		AudioSynth.play_sfx("heavy_laser", 1.25, 1.35, -3.0)
		var muzzle := global_position + Vector2(facing * 38.0, -56.0)
		VfxManager.spawn_sparks(muzzle, TelegraphBus.COL_YEL, 12, 1.0)
		if get_parent() == null:
			return
		var orb := ParryOrbNode.new()
		orb.global_position = muzzle
		orb.visual_style = "LANCE"
		orb.mode = ParryOrbNode.OrbMode.MODE_STRAIGHT
		orb.speed = 620.0
		orb.velocity_vec = _aim_dir * orb.speed
		orb.player_damage = 34.0 * atk_mult
		orb.reflect_damage = 155
		orb.reflect_stance_damage = 140.0
		orb.instant_break_on_hit = true
		orb.source_boss = self
		orb.target_player = target_player
		get_parent().add_child(orb)

	func _draw() -> void:
		super._draw()
		if is_dead_ragdoll:
			return
		var f := facing
		var muzzle_local := Vector2(f * 42.0 - f * _recoil, -56.0)
		if _windup > 0.0:
			var prog := clampf(1.0 - _windup / WINDUP_SEC, 0.0, 1.0)
			TelegraphBus.draw_corridor(self, Vector2(f * 38.0, -56.0), _aim_dir, 640.0, 16.0, prog, TelegraphBus.SEM_YEL)
			draw_circle(muzzle_local, 7.0 + 9.0 * prog, Color(1.0, 0.88, 0.18, 0.45 + 0.45 * prog))
			draw_circle(muzzle_local, 4.5, Color.WHITE)

	func _draw_telegraph_overlay(overlay: CanvasItem) -> void:
		if _windup > 0.0 and not is_dead_ragdoll:
			var prog := clampf(1.0 - _windup / WINDUP_SEC, 0.0, 1.0)
			var safe := TelegraphBus.clamp_world_to_safe_local(overlay as Node2D, global_position + Vector2(0.0, -124.0))
			TelegraphBus.draw_badge(overlay, safe["pos"], TelegraphBus.SEM_YEL, prog, "弹反", 0.96, float(safe["dir"]))


# ==============================================================================
# E05: 等离子迫击炮兵 (PlasmaMortarTech) —— 蓝■[退] 场地延迟封锁教官
# ==============================================================================
class PlasmaMortarTech extends EnemyBase:
	const WINDUP_SEC := 0.80
	var _anim_t: float = 0.0
	var _fire_cd: float = 2.0
	var _windup: float = 0.0
	var _locked_target_pos: Vector2 = Vector2.ZERO
	var _anim: AnimatedSprite2D = null
	var _walk_phase: float = 0.0

	func _ready() -> void:
		super._ready()
		max_hp = 190
		hp = max_hp
		is_elite = false
		has_stance_bar = true
		max_stance = 85.0
		stance = max_stance

		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(44.0, 88.0)
		col.shape = rect
		col.position = Vector2(0.0, -44.0)
		add_child(col)

		_anim = AnimatedSprite2D.new()
		_anim.centered = false
		_anim.offset = Vector2(-288.0, -480.0)
		_anim.scale = Vector2(1.0 / 3.0, 1.0 / 3.0)
		_anim.modulate = Color(0.86, 0.96, 1.12, 1.0)
		_anim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var sf := load(ARTILLERY_FRAMES_PATH) as SpriteFrames if ResourceLoader.exists(ARTILLERY_FRAMES_PATH) else null
		if sf != null:
			_anim.sprite_frames = sf
			_anim.play(&"walk")
		add_child(_anim)
		sprite_node = _anim

	func _ai_tick(delta: float) -> void:
		_anim_t += delta
		if not is_on_floor():
			velocity.y += 1350.0 * delta
		if not is_instance_valid(target_player):
			velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
			_anim.flip_h = facing < 0.0
			_walk_phase = TacticalEnemies.update_stride_locomotion(_anim, velocity.x, facing, is_on_floor(), _walk_phase, 15.5, delta, &"walk", &"idle")
			return

		var dx := target_player.global_position.x - global_position.x
		var adx := absf(dx)
		if _windup <= 0.0 and adx > 10.0:
			facing = signf(dx)
		_anim.flip_h = facing < 0.0

		if _windup > 0.0:
			_windup -= delta
			velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
			_anim.speed_scale = 1.0
			if _anim.animation != &"fire_mortar" or not _anim.is_playing():
				_anim.play(&"fire_mortar")
			if _windup <= 0.0:
				_launch_mortar_shell()
			return

		var step_u: float = fmod(_walk_phase, 4.0) / 4.0
		var gait_mult: float = 1.0 - 0.12 * sin(step_u * TAU)
		if adx < 280.0:
			velocity.x = -facing * 110.0 * gait_mult
		elif adx > 580.0:
			velocity.x = facing * 125.0 * gait_mult
		else:
			velocity.x = move_toward(velocity.x, 0.0, 650.0 * delta)
		_walk_phase = TacticalEnemies.update_stride_locomotion(_anim, velocity.x, facing, is_on_floor(), _walk_phase, 15.5, delta, &"walk", &"idle")

		_fire_cd -= delta
		if _fire_cd <= 0.0 and adx <= 860.0 and TelegraphBus.try_acquire_heavy_slot(get_instance_id(), WINDUP_SEC + 0.15):
			_windup = WINDUP_SEC
			_fire_cd = 3.6
			_locked_target_pos = Vector2(target_player.global_position.x, maxf(target_player.global_position.y, global_position.y))
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_BLU, 0.98, -2.0)

	func _launch_mortar_shell() -> void:
		TelegraphBus.release_heavy_slot(get_instance_id())
		AudioSynth.play_sfx("missile_launch", 0.92, 1.05, -2.5)
		var muzzle := global_position + Vector2(facing * 16.0, -86.0)
		VfxManager.spawn_sparks(muzzle, TelegraphBus.COL_BLU, 12, 1.0)
		if get_parent() == null:
			return
		var shell := PlasmaMortarShell.new()
		shell.start_pos = muzzle
		shell.target_pos = _locked_target_pos
		shell.flight_duration = 0.78
		shell.target_player = target_player
		shell.impact_damage = 34.0 * atk_mult
		shell.zone_tick_damage = 17.0 * atk_mult
		shell.zone_width = 200.0
		shell.zone_duration = 3.5
		get_parent().add_child(shell)

	func _draw() -> void:
		super._draw()
		if is_dead_ragdoll:
			return
		var f := facing
		var tube_tip := Vector2(f * 20.0, -88.0)
		if _windup > 0.0:
			var prog := clampf(1.0 - _windup / WINDUP_SEC, 0.0, 1.0)
			draw_circle(tube_tip, 8.0 + 7.0 * prog, Color(0.2, 0.65, 1.0, 0.55))
			var tgt_local := to_local(_locked_target_pos)
			TelegraphBus.draw_aoe_box(self, Rect2(tgt_local.x - 100.0, tgt_local.y - 42.0, 200.0, 46.0), prog, TelegraphBus.SEM_BLU, _anim_t)

	func _draw_telegraph_overlay(overlay: CanvasItem) -> void:
		if _windup > 0.0 and not is_dead_ragdoll:
			var prog := clampf(1.0 - _windup / WINDUP_SEC, 0.0, 1.0)
			var safe := TelegraphBus.clamp_world_to_safe_local(overlay as Node2D, global_position + Vector2(0.0, -126.0))
			TelegraphBus.draw_badge(overlay, safe["pos"], TelegraphBus.SEM_BLU, prog, "轰炸", 0.94, float(safe["dir"]))


# ==============================================================================
# E06: 纳米护盾信标机 (AegisRelayDrone) —— 实体像素无人机外观 (无绿十字加血图标)
# ==============================================================================
class AegisRelayDrone extends EnemyBase:
	const RELAY_FRAMES_PATH := "res://assets/sprites/enemies_forge/drone_forge/godot/drone_forge.tres"
	var _hover_t: float = 0.0
	var _linked_allies: Array[EnemyBase] = []
	var _backlash_triggered: bool = false
	var _warn_cd: float = 0.4
	var _anim: AnimatedSprite2D = null

	func _ready() -> void:
		super._ready()
		max_hp = 135
		hp = max_hp
		is_elite = false
		uses_gravity = false
		collision_mask = 0
		_hover_t = randf_range(0.0, TAU)

		var col := CollisionShape2D.new()
		var cir := CircleShape2D.new()
		cir.radius = 24.0
		col.shape = cir
		col.position = Vector2(0.0, -36.0)
		add_child(col)

		_anim = AnimatedSprite2D.new()
		_anim.centered = true
		_anim.offset = Vector2.ZERO
		_anim.position = Vector2(0.0, -38.0)
		_anim.scale = Vector2(0.34, 0.34)
		_anim.modulate = Color.WHITE
		_anim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var sf := load(RELAY_FRAMES_PATH) as SpriteFrames
		if sf != null:
			_anim.sprite_frames = sf
			_anim.play(&"relay_hover")
		add_child(_anim)
		sprite_node = _anim

	func _ai_tick(delta: float) -> void:
		_hover_t += delta * 2.4
		_refresh_shield_links(delta)

		var anchor := global_position
		if not _linked_allies.is_empty() and is_instance_valid(_linked_allies[0]):
			anchor = _linked_allies[0].global_position + Vector2(-_linked_allies[0].facing * 120.0, -135.0)
		elif is_instance_valid(target_player):
			var away := signf(global_position.x - target_player.global_position.x)
			if away == 0.0:
				away = 1.0
			anchor = Vector2(target_player.global_position.x + away * 320.0, minf(global_position.y, 440.0))

		anchor.y = clampf(anchor.y, 260.0, 500.0)
		var diff := anchor - global_position
		var dist := diff.length()
		var desired_v := (diff / maxf(dist, 0.001)) * minf(185.0, dist * 2.8) if dist > 3.0 else Vector2.ZERO
		velocity = velocity.lerp(desired_v, minf(1.0, 4.2 * delta))
		if is_instance_valid(target_player):
			var pdx := target_player.global_position.x - global_position.x
			if absf(pdx) > 24.0:
				facing = signf(pdx)
		elif absf(velocity.x) > 18.0:
			facing = signf(velocity.x)
		_anim.flip_h = facing < 0.0
		_anim.position = Vector2(0.0, -38.0 + sin(_hover_t) * 3.2)
		_anim.rotation = lerpf(_anim.rotation, clampf(velocity.x * 0.0006, -0.12, 0.12), minf(1.0, 7.5 * delta))

		_warn_cd -= delta
		if not _linked_allies.is_empty() and _warn_cd <= 0.0:
			_warn_cd = 3.8
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_GRN, 1.0, -3.5)

	func _refresh_shield_links(delta: float) -> void:
		# 清理失效友军
		var valid_prev: Array[EnemyBase] = []
		for a in _linked_allies:
			if is_instance_valid(a) and not a.is_dead_ragdoll and a.hp > 0:
				valid_prev.append(a)
		_linked_allies = valid_prev

		# 搜寻 640px 内最多 2 名非信标友军建立 75% 减伤绿盾共生链
		if _linked_allies.size() < 2:
			for n in get_tree().get_nodes_in_group("enemies"):
				if _linked_allies.size() >= 2:
					break
				if n == self or not (n is EnemyBase) or n is AegisRelayDrone:
					continue
				var eb := n as EnemyBase
				if eb.is_dead_ragdoll or eb.hp <= 0 or _linked_allies.has(eb):
					continue
				if is_instance_valid(eb.shield_link_source) and eb.shield_link_source != self:
					continue
				if eb.global_position.distance_to(global_position) <= 640.0:
					eb.shield_link_source = self
					_linked_allies.append(eb)

		for ally in _linked_allies:
			ally.shield_link_source = self
			if ally.has_stance_bar and ally.stance_broken_timer <= 0.0:
				ally.stance = minf(ally.max_stance, ally.stance + 14.0 * delta)

	func _enter_parabolic_ragdoll_death(knockback: Vector2) -> void:
		_trigger_link_backlash()
		super._enter_parabolic_ragdoll_death(knockback)

	func _exit_tree() -> void:
		for a in _linked_allies:
			if is_instance_valid(a) and a.shield_link_source == self:
				a.shield_link_source = null

	func _trigger_link_backlash() -> void:
		if _backlash_triggered:
			return
		_backlash_triggered = true
		VfxManager.spawn_pixelfx("emp_nova", global_position + Vector2(0, -48), 2.35)
		AudioSynth.play_sfx("emp_blast", 1.05, 1.15, -1.0)
		for a in _linked_allies:
			if is_instance_valid(a) and not a.is_dead_ragdoll and a.hp > 0:
				if a.shield_link_source == self:
					a.shield_link_source = null
				VfxManager.spawn_pixelfx("chain_zap", a.global_position + Vector2(0, -56), 2.3)
				# 断链过载奖励：对受保护目标造成 85 点破盾真伤 + 180 削韧瞬间击溃!
				a.take_damage(85, Vector2(0, -180), true, 0.35, 180.0, true, global_position.x)
		_linked_allies.clear()

	func _draw() -> void:
		super._draw()
		if is_dead_ragdoll:
			return
		var center := Vector2(0.0, -36.0)
		var beam_col := Color(0.18, 0.92, 1.0)

		# 仅绘制通向受保护友军的纤细青蓝护盾供能光束 (彻底去掉绿十字与绿色六边形/方块图标!)
		for a in _linked_allies:
			if is_instance_valid(a) and not a.is_dead_ragdoll:
				var target_local := to_local(a.global_position + Vector2(0.0, -56.0))
				draw_line(center, target_local, Color(beam_col.r, beam_col.g, beam_col.b, 0.26), 6.0, true)
				draw_line(center, target_local, Color(0.75, 0.98, 1.0, 0.85), 2.0, true)

	func _draw_telegraph_overlay(overlay: CanvasItem) -> void:
		if not _linked_allies.is_empty() and not is_dead_ragdoll:
			var pulse := 0.5 + 0.5 * sin(_hover_t * 1.4)
			var safe := TelegraphBus.clamp_world_to_safe_local(overlay as Node2D, global_position + Vector2(0.0, -108.0))
			TelegraphBus.draw_badge(overlay, safe["pos"], TelegraphBus.SEM_GRN, pulse, "先断", 0.92, float(safe["dir"]))


# ==============================================================================
# E07: 磁链猎犬精英 (MagChainHound) —— 紫◆[破] 破霸体抓投 & 扑空硬直教官
# ==============================================================================
class MagChainHound extends EnemyBase:
	const WINDUP_SEC := 0.90
	const LUNGE_SEC := 0.34
	var _anim_t: float = 0.0
	var _grab_cd: float = 1.8
	var _windup: float = 0.0
	var _lunge_t: float = 0.0
	var _lunge_hit_landed: bool = false
	var _whiff_jam_t: float = 0.0
	var _anim: AnimatedSprite2D = null
	var _prowl_phase: float = 0.0

	func _ready() -> void:
		super._ready()
		max_hp = 290
		hp = max_hp
		is_elite = true
		has_stance_bar = true
		max_stance = 105.0
		stance = max_stance

		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(64.0, 56.0)
		col.shape = rect
		col.position = Vector2(0.0, -28.0)
		add_child(col)

		_anim = AnimatedSprite2D.new()
		_anim.centered = false
		_anim.offset = Vector2(-288.0, -384.0)
		_anim.scale = Vector2(1.0 / 3.0, 1.0 / 3.0)
		_anim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var sf := load(HOUND_FRAMES_PATH) as SpriteFrames if ResourceLoader.exists(HOUND_FRAMES_PATH) else null
		if sf != null:
			_anim.sprite_frames = sf
			_anim.play(&"prowl")
		add_child(_anim)
		sprite_node = _anim

	func take_damage(amount: int, knockback: Vector2, is_crit: bool = false, hit_stun: float = 0.05, stance_dmg: float = 14.0, bypass_frontal_shield: bool = false, source_x: float = -99999.0) -> void:
		var mult_amt := int(float(amount) * 1.5) if _whiff_jam_t > 0.0 else amount
		var force_crit := true if _whiff_jam_t > 0.0 else is_crit
		super.take_damage(mult_amt, knockback, force_crit, hit_stun, stance_dmg * (1.6 if _whiff_jam_t > 0.0 else 1.0), bypass_frontal_shield, source_x)

## 同步磁链猎犬在硬直卡颚、飞扑突刺、蓄力前摇与潜行巡逻四状态下的精灵帧与俯仰倾角
	func _sync_hound_anim(delta: float = 0.0) -> void:
		_anim.flip_h = facing < 0.0
		_anim.speed_scale = 1.0
		if _whiff_jam_t > 0.0:
			_anim.rotation = facing * 0.16
			if _anim.sprite_frames != null and _anim.sprite_frames.has_animation(&"lunge"):
				var lfc: int = maxi(1, _anim.sprite_frames.get_frame_count(&"lunge"))
				_anim.animation = &"lunge"
				_anim.pause()
				_anim.frame = mini(1, lfc - 1)
			return
		_anim.rotation = 0.0
		if _lunge_t > 0.0:
			if _anim.sprite_frames != null and _anim.sprite_frames.has_animation(&"lunge"):
				var lfc2: int = maxi(1, _anim.sprite_frames.get_frame_count(&"lunge"))
				_anim.animation = &"lunge"
				_anim.pause()
				_anim.frame = mini(1, lfc2 - 1)
			return
		if _windup > 0.0:
			if _anim.sprite_frames != null and _anim.sprite_frames.has_animation(&"lunge"):
				_anim.animation = &"lunge"
				_anim.pause()
				_anim.frame = 0
			return
		_prowl_phase = TacticalEnemies.update_stride_locomotion(_anim, velocity.x, facing, is_on_floor(), _prowl_phase, 21.0, delta, &"prowl", &"idle", 3)

	func _ai_tick(delta: float) -> void:
		_anim_t += delta
		if not is_on_floor():
			velocity.y += 1350.0 * delta

		if _whiff_jam_t > 0.0:
			_whiff_jam_t -= delta
			velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
			_sync_hound_anim(delta)
			return

		if not is_instance_valid(target_player):
			velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
			_sync_hound_anim(delta)
			return

		var dx := target_player.global_position.x - global_position.x
		var adx := absf(dx)

		if _lunge_t > 0.0:
			_lunge_t -= delta
			velocity.x = facing * 920.0
			if not _lunge_hit_landed:
				var p_center := target_player.global_position + Vector2(0.0, -42.0)
				var jaw_pos := global_position + Vector2(facing * 32.0, -34.0)
				if jaw_pos.distance_to(p_center) <= 58.0:
					_lunge_hit_landed = true
					# 紫◆[破] 铁律：ignore_armor = true 无视雷恩重劈霸体与星野护盾!
					target_player.take_damage(42.0 * atk_mult, Vector2(facing * 360.0, -245.0), true)
					AudioSynth.play_sfx("parry_clash", 0.72, 0.78, -1.0)
					VfxManager.spawn_pixelfx("chain_zap", p_center, 2.3)
					_lunge_t = 0.04
			if _lunge_t <= 0.0:
				velocity.x *= 0.25
				if not _lunge_hit_landed:
					# 闪避成功奖赏：猎犬铁颚咬地卡死 2.0s，承受 1.5x 必暴击!
					_whiff_jam_t = 2.0
					AudioSynth.play_sfx("shield_clang", 0.75, 0.85, -2.0)
					VfxManager.spawn_sparks(global_position + Vector2(facing * 28.0, -12.0), TelegraphBus.COL_YEL, 14, 1.1)
			_sync_hound_anim(delta)
			return

		if _windup > 0.0:
			_windup -= delta
			velocity.x = move_toward(velocity.x, 0.0, 1100.0 * delta)
			if _windup <= 0.0:
				TelegraphBus.release_heavy_slot(get_instance_id())
				_lunge_t = LUNGE_SEC
				_lunge_hit_landed = false
				velocity.y = -185.0
				AudioSynth.play_sfx("enemy_dash", 0.88, 0.96, -1.0)
				VfxManager.spawn_sparks(global_position + Vector2(0, -22), TelegraphBus.COL_PUR, 14, 1.2)
			_sync_hound_anim(delta)
			return

		if adx > 10.0:
			facing = signf(dx)
		if adx > 260.0:
			velocity.x = facing * 265.0
		elif adx < 130.0:
			velocity.x = -facing * 140.0
		else:
			velocity.x = move_toward(velocity.x, 0.0, 750.0 * delta)

		_grab_cd -= delta
		if _grab_cd <= 0.0 and adx <= 460.0 and TelegraphBus.try_acquire_heavy_slot(get_instance_id(), WINDUP_SEC + 0.2):
			_windup = WINDUP_SEC
			_grab_cd = 3.4
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_PUR, 1.0, -1.0)
		_sync_hound_anim(delta)

	func _draw() -> void:
		super._draw()
		if is_dead_ragdoll:
			return
		var f := facing
		if _windup > 0.0:
			var prog := clampf(1.0 - _windup / WINDUP_SEC, 0.0, 1.0)
			TelegraphBus.draw_corridor(self, Vector2(f * 24.0, -32.0), Vector2(f, 0.0), 340.0, 26.0, prog, TelegraphBus.SEM_PUR)

	func _draw_telegraph_overlay(overlay: CanvasItem) -> void:
		if _windup > 0.0 and not is_dead_ragdoll:
			var prog := clampf(1.0 - _windup / WINDUP_SEC, 0.0, 1.0)
			var safe := TelegraphBus.clamp_world_to_safe_local(overlay as Node2D, global_position + Vector2(0.0, -108.0))
			TelegraphBus.draw_badge(overlay, safe["pos"], TelegraphBus.SEM_PUR, prog, "破霸", 0.96, float(safe["dir"]))


# ==============================================================================
# E08: 相位折射狙击手 (PhaseRefractSniper) —— >420px 远距折射盾 & Tier 5 双拍异色时序教官
# ==============================================================================
class PhaseRefractSniper extends EnemyBase:
	const SINGLE_WINDUP_SEC := 0.85
	const BEAT1_BLU_SEC := 0.75
	const BEAT_GAP_SEC := 0.55
	const BEAT2_YEL_SEC := 0.65

	var dual_beat_mode: bool = false # Tier 5 (S21+) 开启双拍 [1:蓝■ ➔ 2:黄●]!
	var _anim_t: float = 0.0
	var _fire_cd: float = 2.1
	var _phase_state: int = 0 # 0: idle, 1: single RED, 2: beat1 BLU, 3: beat gap, 4: beat2 YEL
	var _state_t: float = 0.0
	var _aim_dir: Vector2 = Vector2.LEFT
	var _laser_flash_t: float = 0.0
	var _laser_end_world: Vector2 = Vector2.ZERO
	var _anim: AnimatedSprite2D = null
	var _walk_phase: float = 0.0

	func _ready() -> void:
		super._ready()
		max_hp = 320
		hp = max_hp
		is_elite = true
		has_stance_bar = true
		max_stance = 120.0
		stance = max_stance

		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(40.0, 98.0)
		col.shape = rect
		col.position = Vector2(0.0, -49.0)
		add_child(col)

		_anim = AnimatedSprite2D.new()
		_anim.centered = false
		_anim.offset = Vector2(-288.0, -480.0)
		_anim.scale = Vector2(1.0 / 3.0, 1.0 / 3.0)
		_anim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var sf := load(SNIPER_FRAMES_PATH) as SpriteFrames if ResourceLoader.exists(SNIPER_FRAMES_PATH) else null
		if sf != null:
			_anim.sprite_frames = sf
			_anim.play(&"idle")
		add_child(_anim)
		sprite_node = _anim

	func take_damage(amount: int, knockback: Vector2, is_crit: bool = false, hit_stun: float = 0.05, stance_dmg: float = 14.0, bypass_frontal_shield: bool = false, source_x: float = -99999.0) -> void:
		var adj_amt := amount
		var adj_stance := stance_dmg
		# >420px 正面远距相位折射棱镜：逼迫星野滑铲突进至 420px 甜点圈内或弹反破盾 (预演 B06 棱镜折射机制!)
		if stance_broken_timer <= 0.0 and not bypass_frontal_shield and source_x > -90000.0:
			var from_front := signf(source_x - global_position.x) == facing
			var dist_x := absf(source_x - global_position.x)
			if from_front and dist_x > 420.0:
				adj_amt = maxi(1, int(float(amount) * 0.25))
				adj_stance = stance_dmg * 0.30
				AudioSynth.play_sfx("shield_clang", 1.32, 1.42, -5.0)
				VfxManager.spawn_sparks(global_position + Vector2(facing * 44.0, -56.0), Color(0.7, 0.45, 1.0), 6, 0.75)
		super.take_damage(adj_amt, knockback, is_crit, hit_stun, adj_stance, bypass_frontal_shield, source_x)

## 同步相位折射狙击手在瞄准蓄力与 8 帧机械走位步态间的动画切换
	func _sync_sniper_anim(delta: float = 0.0) -> void:
		_anim.flip_h = facing < 0.0
		if _phase_state != 0:
			_anim.speed_scale = 1.0
			if _anim.animation != &"aim" or not _anim.is_playing():
				_anim.play(&"aim")
			return
		_walk_phase = TacticalEnemies.update_stride_locomotion(_anim, velocity.x, facing, is_on_floor(), _walk_phase, 17.5, delta, &"walk", &"idle")

	func _ai_tick(delta: float) -> void:
		_anim_t += delta
		if _laser_flash_t > 0.0:
			_laser_flash_t -= delta
		if not is_on_floor():
			velocity.y += 1350.0 * delta
		if not is_instance_valid(target_player):
			velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
			_sync_sniper_anim(delta)
			return

		var dx := target_player.global_position.x - global_position.x
		var adx := absf(dx)

		if _phase_state != 0:
			velocity.x = move_toward(velocity.x, 0.0, 950.0 * delta)
			_tick_attack_sequence(delta)
			_sync_sniper_anim(delta)
			return

		if adx > 10.0:
			facing = signf(dx)
		if adx < 330.0:
			velocity.x = -facing * 135.0
		elif adx > 640.0:
			velocity.x = facing * 120.0
		else:
			velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)

		_fire_cd -= delta
		if _fire_cd <= 0.0 and adx <= 920.0:
			var lock_dur := (BEAT1_BLU_SEC + BEAT_GAP_SEC + BEAT2_YEL_SEC) if dual_beat_mode else SINGLE_WINDUP_SEC
			if TelegraphBus.try_acquire_heavy_slot(get_instance_id(), lock_dur + 0.2):
				_fire_cd = 3.8
				_lock_aim()
				if dual_beat_mode:
					_phase_state = 2
					_state_t = BEAT1_BLU_SEC
					TelegraphBus.play_warn_sfx(TelegraphBus.SEM_BLU, 1.0, -1.5)
				else:
					_phase_state = 1
					_state_t = SINGLE_WINDUP_SEC
					TelegraphBus.play_warn_sfx(TelegraphBus.SEM_RED, 1.05, -1.5)
		_sync_sniper_anim(delta)

	func _lock_aim() -> void:
		if not is_instance_valid(target_player):
			_aim_dir = Vector2(facing, 0.0)
			return
		var muzzle := global_position + Vector2(facing * 44.0, -62.0)
		var p_aim := target_player.global_position + Vector2(0.0, -46.0)
		_aim_dir = (p_aim - muzzle).normalized()
		if _aim_dir.length_squared() < 0.01:
			_aim_dir = Vector2(facing, 0.0)

	func _tick_attack_sequence(delta: float) -> void:
		_state_t -= delta
		if _state_t > 0.0:
			return
		match _phase_state:
			1:
				TelegraphBus.release_heavy_slot(get_instance_id())
				_fire_instant_beam(40.0 * atk_mult)
				_phase_state = 0
			2:
				# 第 1 拍：发射水平电浆灼烧激光带 + 在玩家脚下留下短时电浆池
				_fire_instant_beam(30.0 * atk_mult)
				if is_instance_valid(target_player) and get_parent() != null:
					var hz := PlasmaHazardZone.new()
					hz.global_position = Vector2(target_player.global_position.x, global_position.y)
					hz.target_player = target_player
					hz.tick_damage = 17.0 * atk_mult
					hz.zone_width = 165.0
					hz.duration = 2.4
					get_parent().add_child(hz)
				_phase_state = 3
				_state_t = BEAT_GAP_SEC
			3:
				_lock_aim()
				_phase_state = 4
				_state_t = BEAT2_YEL_SEC
				TelegraphBus.play_warn_sfx(TelegraphBus.SEM_YEL, 1.02, -1.0)
			4:
				TelegraphBus.release_heavy_slot(get_instance_id())
				_fire_parry_orb()
				_phase_state = 0

	func _fire_instant_beam(dmg: float) -> void:
		var muzzle := global_position + Vector2(facing * 44.0, -62.0)
		_laser_end_world = muzzle + _aim_dir * 820.0
		_laser_flash_t = 0.22
		AudioSynth.play_sfx("heavy_laser", 1.15, 1.25, -1.5)
		GameManager.request_shake(7.0, 0.14)
		VfxManager.spawn_sparks(muzzle, TelegraphBus.COL_RED, 14, 1.1)
		if is_instance_valid(target_player):
			var p_center := target_player.global_position + Vector2(0.0, -46.0)
			var rel := p_center - muzzle
			var proj := rel.dot(_aim_dir)
			if proj >= 0.0 and proj <= 820.0:
				var perp := absf(rel.cross(_aim_dir))
				if perp <= 24.0:
					target_player.take_damage(dmg, Vector2(facing * 290.0, -180.0))

	func _fire_parry_orb() -> void:
		if get_parent() == null:
			return
		var muzzle := global_position + Vector2(facing * 44.0, -62.0)
		AudioSynth.play_sfx("heavy_laser", 1.30, 1.38, -2.5)
		var orb := ParryOrbNode.new()
		orb.global_position = muzzle
		orb.visual_style = "ORB"
		orb.speed = 650.0
		orb.velocity_vec = _aim_dir * orb.speed
		orb.player_damage = 36.0 * atk_mult
		orb.reflect_damage = 175
		orb.reflect_stance_damage = 160.0
		orb.instant_break_on_hit = true
		orb.source_boss = self
		orb.target_player = target_player
		get_parent().add_child(orb)

	func _draw() -> void:
		super._draw()
		if is_dead_ragdoll:
			return
		var f := facing
		var bob := sin(_anim_t * 4.5) * 1.6

		# 身前悬浮六边形相位折射盾 (>420px 远程减伤 75% 视觉反馈)
		if stance_broken_timer <= 0.0:
			var sc := Vector2(f * 38.0, -56.0 + bob)
			var hex := PackedVector2Array()
			for i in range(6):
				hex.append(sc + Vector2.from_angle(float(i) * TAU / 6.0) * Vector2(9.0, 26.0))
			draw_colored_polygon(hex, Color(0.45, 0.25, 0.95, 0.22))
			draw_polyline(CyberUiTheme.close_poly(hex), Color(0.55, 0.88, 1.0, 0.85), 2.0, true)

		# 预瞄走廊与开火瞬时激光束
		if _phase_state == 1:
			var prog := clampf(1.0 - _state_t / SINGLE_WINDUP_SEC, 0.0, 1.0)
			TelegraphBus.draw_corridor(self, Vector2(f * 44.0, -62.0), _aim_dir, 820.0, 18.0, prog, TelegraphBus.SEM_RED)
		elif _phase_state == 2:
			var prog := clampf(1.0 - _state_t / BEAT1_BLU_SEC, 0.0, 1.0)
			TelegraphBus.draw_corridor(self, Vector2(f * 44.0, -62.0), _aim_dir, 820.0, 20.0, prog, TelegraphBus.SEM_BLU)
		elif _phase_state == 4:
			var prog := clampf(1.0 - _state_t / BEAT2_YEL_SEC, 0.0, 1.0)
			TelegraphBus.draw_corridor(self, Vector2(f * 44.0, -62.0), _aim_dir, 720.0, 16.0, prog, TelegraphBus.SEM_YEL)

		if _laser_flash_t > 0.0:
			var end_local := to_local(_laser_end_world)
			var muzzle := Vector2(f * 44.0, -62.0)
			var col := TelegraphBus.COL_RED
			var text := "RED // PIERCE"
			if dual_beat_mode:
				col = TelegraphBus.COL_BLU
				text = "BLUE // PLASMA"
			var fade := clampf(_laser_flash_t / 0.22, 0.0, 1.0)
			var dir := (end_local - muzzle).normalized()
			var side := dir.orthogonal()
			draw_line(muzzle, end_local, Color(col.r, col.g, col.b, 0.16 * fade), 30.0, true)
			for offset in [-5.0, 5.0]:
				draw_line(muzzle + side * offset, end_local + side * offset, Color(col.r, col.g, col.b, 0.72 * fade), 1.8, true)
			draw_line(muzzle, end_local, Color(col.r, col.g, col.b, fade), 11.0, true)
			draw_line(muzzle, end_local, Color(1.35, 1.45, 1.5, fade), 3.2, true)
			for i in range(5):
				var p := muzzle.lerp(end_local, 0.08 + i * 0.16)
				draw_line(p - side * 12.0, p + side * 12.0, Color(col.r, col.g, col.b, 0.45 * fade), 1.5, true)
			draw_circle(muzzle, 15.0 * fade, Color(col.r, col.g, col.b, 0.30 * fade))
			draw_circle(muzzle, 6.0, Color.WHITE)
			draw_string(CyberUiTheme.get_num_font(), muzzle + side * 25.0 + dir * 90.0, text, HORIZONTAL_ALIGNMENT_LEFT, 140, 10, Color(col.r, col.g, col.b, fade))

	func _draw_telegraph_overlay(overlay: CanvasItem) -> void:
		if _phase_state == 0 or is_dead_ragdoll:
			return
		var safe := TelegraphBus.clamp_world_to_safe_local(overlay as Node2D, global_position + Vector2(0.0, -134.0))
		var pos: Vector2 = safe["pos"]
		var dir_f := float(safe["dir"])
		if _phase_state == 1:
			var prog := clampf(1.0 - _state_t / SINGLE_WINDUP_SEC, 0.0, 1.0)
			TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_RED, prog, "狙击", 0.95, dir_f)
		elif _phase_state == 2:
			var prog := clampf(1.0 - _state_t / BEAT1_BLU_SEC, 0.0, 1.0)
			TelegraphBus.draw_multi_beat_strip(overlay, pos + Vector2(0, -44.0), [TelegraphBus.SEM_BLU, TelegraphBus.SEM_YEL], 0, prog)
			TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_BLU, prog, "1拍灼带", 0.94, dir_f)
		elif _phase_state == 3:
			TelegraphBus.draw_multi_beat_strip(overlay, pos + Vector2(0, -44.0), [TelegraphBus.SEM_BLU, TelegraphBus.SEM_YEL], 1, 0.0)
		elif _phase_state == 4:
			var prog := clampf(1.0 - _state_t / BEAT2_YEL_SEC, 0.0, 1.0)
			TelegraphBus.draw_multi_beat_strip(overlay, pos + Vector2(0, -44.0), [TelegraphBus.SEM_BLU, TelegraphBus.SEM_YEL], 1, prog)
			TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_YEL, prog, "2拍弹反", 0.94, dir_f)
