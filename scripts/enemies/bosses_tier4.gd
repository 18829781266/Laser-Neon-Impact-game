extends RefCounted
class_name BossesTier4
## Tier 4 两位高颜值反套路试炼领主合集：
## - B05 (S18): BossKageroZero 「KAGERO-ZERO 影流剑圣·零式」
##   视觉：绯红霓虹斗笠(P3碎裂露鬼面) + 紫电故障羽织 + 超导刀鞘弱点 + 弹反/破防 0.09s 黑白动漫时停抽帧!
##   反套路 #1：【残心·见切架势】(0.55s零反击宽限 + 1.10s 银白镜面盾[绕]，严禁与黄●混淆；背击或星野E雷直接破招!)
## - B06 (S20): BossChronosArbiter 「CHRONOS-IV 时空裁决官」
##   视觉：黑金审判官法袍 + 220px 旋转十二刻度黄金星盘 + 左右悬浮紫晶八面体折射棱镜部件
##   反套路 #2：<480px 黄金甜点圈 vs 远距折射减伤 + 墙角驻留 >2.4s 蓝框磁暴驱离 + 天顶重力反转锚定罩 & 0.36s 悬停钟摆黄轮!

const SHADER_NOIR := preload("res://shaders/noir_timestop.gdshader")


static func trigger_noir_impact_flash(tree: SceneTree, duration: float = 0.09) -> void:
	if tree == null or SHADER_NOIR == null:
		return
	var cl := CanvasLayer.new()
	cl.layer = 92
	var cr := ColorRect.new()
	cr.set_anchors_preset(Control.PRESET_FULL_RECT)
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_NOIR
	mat.set_shader_parameter("strength", 0.92)
	cr.material = mat
	cl.add_child(cr)
	tree.current_scene.add_child(cl)
	var tw := cl.create_tween()
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("strength", v), 0.92, 0.0, duration)
	tw.tween_callback(cl.queue_free)


# ==============================================================================
# B05 (S18): 「KAGERO-ZERO 影流剑圣·零式」 —— 反无脑站桩灌伤 & 银白见切博弈
# ==============================================================================
class BossKageroZero extends EnemyBase:
	signal boss_defeated

	enum Phase {
		IDLE_STALK,
		ZANSHIN_PREPOSE,  # 0.55s 零反击起手宽限窗
		ZANSHIN_GUARD,    # 1.10s 银白镜面盾 [绕] (正面累计2击反击；背击/EMP直接破架势!)
		COUNTER_SLASH,
		SIG_CLONE_1,
		SIG_CLONE_2,
		SIG_FINAL_CRESCENT,
		PUR_THROAT_GRAB_AIM,
		PUR_THROAT_LUNGE,
		WHIFF_STAGGER,
		IAI_FLOOR_SWEEP,
		CRESCENT_WAVE,
		RECOVER
	}

	var floor_y: float = 620.0

	var phase: Phase = Phase.IDLE_STALK
	var phase_timer: float = 1.05
	var is_p2: bool = false
	var hat_shattered: bool = false # <42% HP 斗笠崩碎露出赤鬼面具!
	var _cycle_idx: int = 0
	var _anim_t: float = 0.0

	var scabbard_part: BossTitanMech.BossWeaponPart = null
	var scabbard_broken: bool = false

	var _guard_hits_taken: int = 0
	var _grab_lockout_cd: float = 0.0 # 反击后 1.5s 内禁接紫◆抓取防连死
	var _grab_landed: bool = false
	var _clone_positions: Array[Vector2] = []
	var _slash_flash_t: float = 0.0
	var _slash_line_a: Vector2 = Vector2.ZERO
	var _slash_line_b: Vector2 = Vector2.ZERO

	func _ready() -> void:
		super._ready()
		max_hp = 2750
		apply_boss_big_config("B05")
		is_elite = true
		is_boss = true
		uses_gravity = true
		has_stance_bar = true
		max_stance = 250.0
		stance = max_stance
		facing = -1.0
		floor_y = global_position.y

		if not _bounds_init:
			arena_min_x = global_position.x - 860.0
			arena_max_x = global_position.x + 260.0

		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(72.0, 158.0)
		col.shape = rect
		col.position = Vector2(0.0, -79.0)
		add_child(col)

		if not setup_boss_sprite("res://assets/sprites/boss/S18_KAGERO-ZERO_影流剑圣零式_frames.tres", -137.4):
			var vis := Node2D.new()
			add_child(vis)
			sprite_node = vis

		scabbard_part = BossTitanMech.BossWeaponPart.new()
		scabbard_part.hide_bar_when_full = boss_sprite_active()
		scabbard_part.setup("超导居合刀鞘", null, 280, Vector2(24.0, -72.0), Vector2(84.0, 74.0))
		scabbard_part.bar_color = TelegraphBus.COL_PUR.lightened(0.25)
		scabbard_part.vuln_mult = 0.75
		scabbard_part.part_destroyed.connect(_on_scabbard_destroyed)
		add_child(scabbard_part)

		_emit_hud(true)

	## 星野 E 技能脉冲手雷直接震碎银白见切架势!
	func on_emp_grenade_hit() -> void:
		if phase == Phase.ZANSHIN_PREPOSE or phase == Phase.ZANSHIN_GUARD:
			_shatter_zanshin_stance(true)

	func on_parry_orb_reflected_hit(_hit_node: Node2D, _orb: ParryOrbNode) -> void:
		BossesTier4.trigger_noir_impact_flash(get_tree(), 0.06)
		EnemyBulletVfx.BossRadialWaveVfx.spawn(VfxManager.get_canvas(), global_position + Vector2(0, -76), "purple", 160.0, 0.34)
		if phase in [Phase.ZANSHIN_PREPOSE, Phase.ZANSHIN_GUARD]:
			phase = Phase.IDLE_STALK
			phase_timer = 0.18

	func take_damage(amount: int, knockback: Vector2, is_crit: bool = false, hit_stun: float = 0.05, stance_dmg: float = 14.0, bypass_frontal_shield: bool = false, source_x: float = -99999.0) -> void:
		if hp <= 0:
			return
		if boss_bar_invuln_timer > 0.0:
			super.take_damage(amount, knockback, is_crit, hit_stun, stance_dmg, bypass_frontal_shield, source_x)
			return
		# 1. 见切起手 0.55s 宽限期：正常吃伤但绝不触发反击惩罚!
		if phase == Phase.ZANSHIN_PREPOSE:
			super.take_damage(int(float(amount) * 0.65), Vector2.ZERO, is_crit, 0.0, stance_dmg * 0.6, true, source_x)
			return

		# 2. 银白镜面见切架势激活期 (1.10s)：
		if phase == Phase.ZANSHIN_GUARD and stance_broken_timer <= 0.0:
			var from_back := (source_x > -90000.0) and (signf(source_x - global_position.x) != facing)
			if from_back or bypass_frontal_shield:
				_shatter_zanshin_stance(true)
				super.take_damage(int(float(amount) * 1.45), Vector2.ZERO, true, hit_stun, stance_dmg * 2.0, true, source_x)
				return
			else:
				_guard_hits_taken += 1
				AudioSynth.play_sfx("shield_clang", 1.30, 1.42, -1.0)
				VfxManager.spawn_sparks(global_position + Vector2(facing * 42.0, -86.0), TelegraphBus.COL_MIRROR, 12, 1.1)
				if _guard_hits_taken >= 2:
					_trigger_zanshin_counter()
				return

		var mult := 1.35 if phase == Phase.WHIFF_STAGGER else 1.0
		super.take_damage(int(roundf(float(amount) * mult)), Vector2.ZERO, is_crit or phase == Phase.WHIFF_STAGGER, hit_stun, stance_dmg, true, source_x)

	func _shatter_zanshin_stance(deal_bonus: bool) -> void:
		phase = Phase.IDLE_STALK
		phase_timer = 0.18
		BossesTier4.trigger_noir_impact_flash(get_tree(), 0.06)
		AudioSynth.play_sfx("stance_break", 1.08, 1.16, 0.5)
		GameManager.request_shake(12.0, 0.18)
		VfxManager.spawn_pixelfx("chain_zap", global_position + Vector2(0, -86), 2.5)
		EnemyBulletVfx.BossRadialWaveVfx.spawn(VfxManager.get_canvas(), global_position + Vector2(0, -76), "purple", 190.0, 0.36)
		if deal_bonus:
			var lost := apply_boss_self_damage(125)
			stance = maxf(0.0, stance - 130.0)
			VfxManager.spawn_damage_number(global_position + Vector2(0, -135), lost if lost > 0 else 125, true, TelegraphBus.COL_MIRROR)
			if stance <= 0.0:
				_on_stance_broken()

	func is_boss_downtime_phase() -> bool:
		return phase in [Phase.IDLE_STALK, Phase.RECOVER]

	func _trigger_zanshin_counter() -> void:
		phase = Phase.COUNTER_SLASH
		phase_timer = 0.32
		_grab_lockout_cd = 1.5 # 反击后 1.5s 锁定紫光抓取!
		AudioSynth.play_sfx("parry_clash", 1.18, 1.25, 0.5)
		GameManager.request_shake(14.0, 0.22)
		var start_p := global_position + Vector2(0, -82)
		var end_p := global_position + Vector2(facing * 260.0, -82)
		_slash_line_a = start_p
		_slash_line_b = end_p
		_slash_flash_t = 0.25
		if is_instance_valid(_boss_sprite):
			VfxManager.spawn_afterimage([_boss_sprite], Color(0.96, 0.24, 0.62, 0.60))
		VfxManager.spawn_pixelfx("fx_enemy_slash", global_position + Vector2(facing * 56.0, -74.0), 2.5, facing < 0.0)
		VfxManager.spawn_sparks(start_p + Vector2(facing * 90.0, 0), TelegraphBus.COL_MIRROR, 22, 1.4, true)
		if is_instance_valid(target_player):
			var p_c := target_player.global_position + Vector2(0, -48)
			if signf(p_c.x - global_position.x) == facing and absf(p_c.x - global_position.x) <= 265.0 and absf(p_c.y - start_p.y) <= 75.0:
				target_player.take_damage(48.0 * atk_mult, Vector2(facing * 380.0, -210.0))

	func _on_stance_broken() -> void:
		super._on_stance_broken()
		BossesTier4.trigger_noir_impact_flash(get_tree(), 0.06)

	func _physics_process(delta: float) -> void:
		if not _bounds_init and global_position.x > 10.0:
			arena_min_x = global_position.x - 860.0
			arena_max_x = global_position.x + 260.0
			floor_y = global_position.y
			_bounds_init = true

		if _grab_lockout_cd > 0.0:
			_grab_lockout_cd -= delta
		if _slash_flash_t > 0.0:
			_slash_flash_t -= delta

		if is_instance_valid(scabbard_part):
			scabbard_part.position = Vector2(-facing * 22.0, -72.0)
			scabbard_part.vuln_mult = 1.65 if (phase == Phase.WHIFF_STAGGER or stance_broken_timer > 0.0) else 0.75

		super._physics_process(delta)
		if hp > 0:
			_emit_hud(true)

	func _ai_tick(delta: float) -> void:
		_anim_t += delta
		if not is_on_floor():
			velocity.y = minf(velocity.y + 1450.0 * delta, 900.0)

		if not is_p2 and hp <= int(max_hp * 0.62):
			is_p2 = true
			AudioSynth.play_sfx("ult_trigger", 1.08, 1.16, 0.0)
			GameManager.request_shake(14.0, 0.28)
		if not hat_shattered and hp <= int(max_hp * 0.40):
			hat_shattered = true
			VfxManager.spawn_pixelfx("shatter_debris", global_position + Vector2(0, -148), 2.2)
			VfxManager.spawn_sparks(global_position + Vector2(0, -148), TelegraphBus.COL_RED, 24, 1.5, true)

		var iai_slow := 0.18 if scabbard_broken else 0.0

		match phase:
			Phase.IDLE_STALK:
				if is_instance_valid(target_player):
					var dx := target_player.global_position.x - global_position.x
					if absf(dx) > 12.0:
						facing = signf(dx)
					if absf(dx) > 220.0:
						velocity.x = move_toward(velocity.x, facing * 245.0, 950.0 * delta)
					else:
						velocity.x = move_toward(velocity.x, 0.0, 950.0 * delta)
				phase_timer -= delta
				if phase_timer <= 0.0:
					_pick_next_move(iai_slow)

			Phase.ZANSHIN_PREPOSE:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					phase = Phase.ZANSHIN_GUARD
					phase_timer = 1.10
					_guard_hits_taken = 0
					TelegraphBus.play_warn_sfx(TelegraphBus.SEM_MIRROR, 1.15, -0.5)

			Phase.ZANSHIN_GUARD:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					phase = Phase.IDLE_STALK
					phase_timer = 0.75

			Phase.COUNTER_SLASH:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					phase = Phase.IDLE_STALK
					phase_timer = 1.05

			Phase.WHIFF_STAGGER:
				velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
				phase_timer -= delta
				if phase_timer <= 0.0:
					phase = Phase.IDLE_STALK
					phase_timer = 0.85

			Phase.PUR_THROAT_GRAB_AIM:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					phase = Phase.PUR_THROAT_LUNGE
					phase_timer = 0.30
					_grab_landed = false
					AudioSynth.play_sfx("enemy_dash", 1.12, 1.22, 0.0)

			Phase.PUR_THROAT_LUNGE:
				phase_timer -= delta
				velocity.x = facing * 1060.0
				if fmod(_anim_t, 0.06) < delta and is_instance_valid(_boss_sprite):
					VfxManager.spawn_afterimage([_boss_sprite], Color(0.92, 0.22, 0.88, 0.56))
				if not _grab_landed and is_instance_valid(target_player):
					var p_c := target_player.global_position + Vector2(0, -48)
					if p_c.distance_to(global_position + Vector2(facing * 32.0, -78.0)) <= 62.0:
						_grab_landed = true
						# 紫◆[破] 破霸体锁喉斩!
						target_player.take_damage(54.0 * atk_mult, Vector2(facing * 380.0, -260.0), true)
						VfxManager.spawn_pixelfx("chain_zap", p_c, 2.5)
						VfxManager.spawn_pixelfx("fx_enemy_slash", p_c, 2.4, facing < 0.0)
						AudioSynth.play_sfx("parry_clash", 0.76, 0.84, 0.5)
						phase_timer = 0.04
				if phase_timer <= 0.0:
					velocity.x = 0.0
					if not _grab_landed:
						phase = Phase.RECOVER
						phase_timer = 0.36
						AudioSynth.play_sfx("shield_clang", 0.80, 0.88, -1.5)
					else:
						phase = Phase.IDLE_STALK
						phase_timer = 1.15

			Phase.IAI_FLOOR_SWEEP:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					_execute_iai_floor_sweep()
					phase = Phase.RECOVER
					phase_timer = 0.56

			Phase.CRESCENT_WAVE:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					_fire_crescent_parry_orb(175, 145.0)
					phase = Phase.RECOVER
					phase_timer = 0.52

			Phase.SIG_CLONE_1:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					_do_dimension_dash_cut()
					phase = Phase.SIG_CLONE_2
					phase_timer = 0.68 + iai_slow
					TelegraphBus.play_warn_sfx(TelegraphBus.SEM_RED, 1.08, -1.0)

			Phase.SIG_CLONE_2:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					_do_dimension_dash_cut()
					_clone_positions.clear()
					phase = Phase.SIG_FINAL_CRESCENT
					phase_timer = 0.74 + iai_slow
					TelegraphBus.play_warn_sfx(TelegraphBus.SEM_YEL, 0.98, 0.0)

			Phase.SIG_FINAL_CRESCENT:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					_fire_crescent_parry_orb(210, 185.0)
					phase = Phase.RECOVER
					phase_timer = 0.58

			Phase.RECOVER:
				velocity.x = move_toward(velocity.x, 0.0, 950.0 * delta)
				phase_timer -= delta
				if phase_timer <= 0.0:
					phase = Phase.IDLE_STALK
					phase_timer = 0.92

		_sync_kagero_sprite()

	func _sync_kagero_sprite() -> void:
		if not boss_sprite_active():
			return
		var clip: StringName = &"idle"
		var spd := 1.0
		var rev := false
		match phase:
			Phase.IDLE_STALK:
				if absf(velocity.x) > 16.0:
					clip = &"walk"
					spd = clampf(absf(velocity.x) / 220.0, 0.72, 1.35)
					rev = (velocity.x * facing) < 0.0
			Phase.ZANSHIN_PREPOSE, Phase.ZANSHIN_GUARD:
				clip = &"zanshin_guard"
			Phase.IAI_FLOOR_SWEEP, Phase.CRESCENT_WAVE, Phase.PUR_THROAT_GRAB_AIM, Phase.SIG_FINAL_CRESCENT:
				clip = &"iai_windup"
			Phase.SIG_CLONE_1, Phase.COUNTER_SLASH:
				clip = &"attack"
			Phase.PUR_THROAT_LUNGE, Phase.SIG_CLONE_2:
				clip = &"dash_lunge"
			Phase.RECOVER:
				clip = &"attack" if phase_timer > 0.26 else &"recover"
		play_boss_clip(clip, phase == Phase.WHIFF_STAGGER, spd, rev)

	func _pick_next_move(iai_slow: float) -> void:
		_cycle_idx += 1
		if is_instance_valid(target_player):
			var dx := target_player.global_position.x - global_position.x
			if absf(dx) > 10.0:
				facing = signf(dx)

		if _cycle_idx % 5 == 2:
			# 发动反套路 #1：残心·见切架势 (先给 0.55s 零反击起手提示)
			phase = Phase.ZANSHIN_PREPOSE
			phase_timer = 0.55
			AudioSynth.play_sfx("ui_hover", 1.2, 1.3, -2.0)
		elif is_p2 and (_cycle_idx % 4 == 0):
			_start_clone_dimension_combo(iai_slow)
		elif _grab_lockout_cd <= 0.0 and (_cycle_idx % 4 == 3):
			phase = Phase.PUR_THROAT_GRAB_AIM
			phase_timer = 0.84 + iai_slow
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_PUR, 1.0, -0.5)
		elif _cycle_idx % 2 == 1:
			phase = Phase.CRESCENT_WAVE
			phase_timer = 0.72 + iai_slow
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_YEL, 1.0, -1.0)
		else:
			phase = Phase.IAI_FLOOR_SWEEP
			phase_timer = 0.75 + iai_slow
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_RED, 1.02, -1.0)

	func _start_clone_dimension_combo(iai_slow: float) -> void:
		_clone_positions = [
			Vector2(clampf(global_position.x - 220.0, arena_min_x + 70.0, arena_max_x - 70.0), floor_y),
			Vector2(clampf(global_position.x + 220.0, arena_min_x + 70.0, arena_max_x - 70.0), floor_y),
		]
		phase = Phase.SIG_CLONE_1
		phase_timer = 0.72 + iai_slow
		TelegraphBus.play_warn_sfx(TelegraphBus.SEM_RED, 1.0, -0.5)

	func _do_dimension_dash_cut() -> void:
		var old_pos := global_position + Vector2(0, -76)
		if is_instance_valid(_boss_sprite):
			VfxManager.spawn_afterimage([_boss_sprite], Color(0.86, 0.24, 1.0, 0.65))
		var dest_x := clampf(global_position.x + facing * 420.0, arena_min_x + 85.0, arena_max_x - 85.0)
		if is_instance_valid(target_player):
			dest_x = clampf(target_player.global_position.x + facing * 130.0, arena_min_x + 85.0, arena_max_x - 85.0)
		global_position.x = dest_x
		var new_pos := global_position + Vector2(0, -76)
		if is_instance_valid(_boss_sprite):
			VfxManager.spawn_afterimage([_boss_sprite], Color(0.86, 0.24, 1.0, 0.65))
		_slash_line_a = old_pos
		_slash_line_b = new_pos
		_slash_flash_t = 0.24
		AudioSynth.play_sfx("dash", 1.25, 1.35, 0.0)
		VfxManager.spawn_pixelfx("cyber_warp", new_pos, 1.9)
		VfxManager.spawn_beam_pixelfx("fx_chain_arc_beam", old_pos, new_pos, 1.15, Color(1.35, 0.35, 1.45, 1.0))
		if is_instance_valid(target_player):
			var p_c := target_player.global_position + Vector2(0, -46)
			var seg := new_pos - old_pos
			var len_s := seg.length()
			if len_s > 10.0:
				var d := seg / len_s
				var proj := (p_c - old_pos).dot(d)
				if proj >= -20.0 and proj <= len_s + 20.0 and absf((p_c - old_pos).cross(d)) <= 42.0:
					target_player.take_damage(45.0 * atk_mult, Vector2(facing * 320.0, -210.0))
			facing = signf(target_player.global_position.x - global_position.x) if absf(target_player.global_position.x - global_position.x) > 8.0 else facing

	func _execute_iai_floor_sweep() -> void:
		var a := Vector2(maxf(arena_min_x, global_position.x - 520.0), floor_y - 42.0)
		var b := Vector2(minf(arena_max_x, global_position.x + 520.0), floor_y - 42.0)
		var vfx_c := VfxManager.get_canvas()
		_slash_line_a = a
		_slash_line_b = b
		_slash_flash_t = 0.26
		AudioSynth.play_sfx("heavy_laser", 1.35, 1.45, -0.5)
		GameManager.request_shake(13.0, 0.20)
		VfxManager.spawn_pixelfx("fx_enemy_slash", global_position + Vector2(facing * 56.0, -54.0), 2.8, facing < 0.0)
		EnemyBulletVfx.BossRadialWaveVfx.spawn(vfx_c, global_position, "purple", 280.0, 0.44)
		EnemyBulletVfx.BossEnergyBoltNode.spawn(vfx_c, global_position + Vector2(0, -34), Vector2(-700.0, 0.0), 36.0 * atk_mult, "red", target_player, "CRESCENT", 64.0)
		EnemyBulletVfx.BossEnergyBoltNode.spawn(vfx_c, global_position + Vector2(0, -34), Vector2(700.0, 0.0), 36.0 * atk_mult, "red", target_player, "CRESCENT", 64.0)
		if is_instance_valid(target_player):
			var p := target_player.global_position
			if p.x >= a.x and p.x <= b.x and p.y > floor_y - 78.0:
				target_player.take_damage(48.0 * atk_mult, Vector2(facing * 340.0, -240.0))

	func _fire_crescent_parry_orb(ref_dmg: int, ref_stance: float) -> void:
		if get_parent() == null:
			return
		var muzzle := global_position + Vector2(facing * 44.0, -82.0)
		var aim := Vector2(facing, 0.0)
		if is_instance_valid(target_player):
			aim = ((target_player.global_position + Vector2(0, -48)) - muzzle).normalized()
		AudioSynth.play_sfx("heavy_laser", 1.32, 1.42, -1.5)
		var orb := ParryOrbNode.new()
		orb.global_position = muzzle
		orb.visual_style = "CRESCENT"
		orb.speed = 680.0
		orb.velocity_vec = aim * orb.speed
		orb.player_damage = 44.0 * atk_mult
		orb.reflect_damage = ref_dmg
		orb.reflect_stance_damage = ref_stance
		orb.source_boss = self
		orb.target_player = target_player
		get_parent().add_child(orb)
		if is_p2:
			var vfx_c := VfxManager.get_canvas()
			for fang in [-0.35, 0.35]:
				EnemyBulletVfx.BossEnergyBoltNode.spawn(vfx_c, muzzle, aim.rotated(float(fang)) * 620.0, 36.0 * atk_mult, "purple", target_player, "CRESCENT", 58.0)

	func _on_scabbard_destroyed() -> void:
		scabbard_broken = true
		VfxManager.spawn_pixelfx("chain_zap", global_position + Vector2(-facing * 22.0, -72.0), 2.6)
		VfxManager.spawn_sparks(global_position + Vector2(-facing * 22.0, -72.0), TelegraphBus.COL_PUR, 28, 1.6, true)
		AudioSynth.play_sfx("explode", 0.88, 0.96, 0.5)
		GameManager.request_shake(16.0, 0.28)
		take_damage(230, Vector2.ZERO, true, 0.0, 145.0, true, global_position.x)

	func _on_boss_defeated() -> void:
		remove_from_group("enemies")
		collision_layer = 0
		if is_instance_valid(scabbard_part):
			scabbard_part.queue_free()
		_emit_hud(false)
		GameManager.boss_mechanic_updated.emit("", Color.WHITE, -1.0)
		BossesTier4.trigger_noir_impact_flash(get_tree(), 0.12)
		GameManager.register_kill(true)
		GameManager.award_run_chips(95)
		VfxManager.spawn_pixelfx("crit_burst", global_position + Vector2(0, -80), 3.6)
		VfxManager.spawn_pixelfx("chain_zap", global_position + Vector2(0, -90), 3.4)
		AudioSynth.play_sfx("ult_boom", 0.85, 0.95, 1.0)
		GameManager.request_shake(24.0, 0.6)
		boss_defeated.emit()
		queue_free()

	func _emit_hud(vis: bool) -> void:
		if vis:
			sync_boss_hud_meta()
		var title := "KAGERO-ZERO 影流剑圣·零式 [鬼面解放]" if hat_shattered else "KAGERO-ZERO 影流剑圣·零式 // 雨夜拔刀浪人"
		GameManager.boss_status_updated.emit(vis, title, maxi(0, hp), max_hp, stance, max_stance, stance_broken_timer > 0.0)
		if not vis:
			return
		if phase == Phase.ZANSHIN_PREPOSE or phase == Phase.ZANSHIN_GUARD:
			GameManager.boss_mechanic_updated.emit("🪞 银白见切架势：停火 / 闪避绕背击破 / 星野E雷震碎!", TelegraphBus.COL_MIRROR, 1.0)
		elif phase == Phase.WHIFF_STAGGER:
			GameManager.boss_mechanic_updated.emit("★ 纳刀破绽暴露：超导刀鞘承受 1.65x 弱点重创!", TelegraphBus.COL_YEL, 1.0)
		elif not scabbard_broken:
			GameManager.boss_mechanic_updated.emit("⚔ 诱骗扑空或弹反弦月波，击碎腰际超导刀鞘减速居合", TelegraphBus.COL_PUR.lightened(0.25), float(scabbard_part.hp) / 280.0 if is_instance_valid(scabbard_part) else 1.0)
		else:
			GameManager.boss_mechanic_updated.emit("💥 超导刀鞘已毁 · 全居合拔刀起手延长 +0.18s", TelegraphBus.COL_YEL, 0.0)

	func _draw_ronin_silhouette(offset_local: Vector2, alpha_mult: float) -> void:
		var f := facing
		var crouch := 16.0 if (phase in [Phase.IAI_FLOOR_SWEEP, Phase.PUR_THROAT_GRAB_AIM, Phase.WHIFF_STAGGER] or stance_broken_timer > 0.0) else sin(_anim_t * 5.5) * 2.5
		var base := offset_local + Vector2(0.0, crouch)

		# 1. 紫电全息故障羽织披风
		var cloak_wave := sin(_anim_t * 9.0) * 12.0
		var haori := PackedVector2Array([
			base + Vector2(-f * 10.0, -124.0),
			base + Vector2(-f * (48.0 + cloak_wave), -26.0),
			base + Vector2(-f * 20.0, -14.0),
			base + Vector2(f * 14.0, -56.0),
		])
		draw_colored_polygon(haori, Color(0.26, 0.08, 0.42, 0.85 * alpha_mult))
		draw_polyline(CyberUiTheme.close_poly(haori), Color(0.82, 0.28, 1.0, 0.9 * alpha_mult), 2.0, true)

		# 2. 修长黑曜义体武士胫甲与胸甲
		draw_line(base + Vector2(-9.0, -52.0), offset_local + Vector2(-15.0, 0.0), Color(0.12, 0.12, 0.18, alpha_mult), 9.0)
		draw_line(base + Vector2(9.0, -52.0), offset_local + Vector2(15.0, 0.0), Color(0.16, 0.15, 0.24, alpha_mult), 9.0)
		draw_rect(Rect2(base.x - 16.0, base.y - 122.0, 32.0, 70.0), Color(0.11, 0.10, 0.17, alpha_mult), true)
		draw_line(base + Vector2(-12.0, -114.0), base + Vector2(12.0, -76.0), Color(1.0, 0.18, 0.36, alpha_mult), 2.8)

		# 3. 头部：绯红霓虹竹编斗笠 vs P3 碎裂后双角赛博赤鬼面具!
		var head_c := base + Vector2(0.0, -136.0)
		draw_circle(head_c, 13.0, Color(0.14, 0.12, 0.20, alpha_mult))
		draw_rect(Rect2(head_c.x + f * 3.0 - 7.0, head_c.y - 3.0, 14.0, 5.0), Color(1.0, 0.18, 0.32, alpha_mult), true)
		if not hat_shattered:
			var kasa := PackedVector2Array([
				head_c + Vector2(-46.0, -2.0),
				head_c + Vector2(0.0, -24.0),
				head_c + Vector2(46.0, -2.0),
			])
			draw_colored_polygon(kasa, Color(0.09, 0.07, 0.14, alpha_mult))
			draw_polyline(CyberUiTheme.close_poly(kasa), Color(1.0, 0.18, 0.35, alpha_mult), 2.6, true)
		else:
			draw_line(head_c + Vector2(-6.0, -10.0), head_c + Vector2(-16.0, -28.0), TelegraphBus.COL_RED, 3.2)
			draw_line(head_c + Vector2(6.0, -10.0), head_c + Vector2(18.0, -30.0), TelegraphBus.COL_RED, 3.2)

		# 4. 115px 高频绯红紫电野太刀
		var hand := base + Vector2(f * 14.0, -86.0)
		var tip := hand + Vector2(f * 92.0, -38.0)
		if phase in [Phase.ZANSHIN_PREPOSE, Phase.ZANSHIN_GUARD]:
			tip = hand + Vector2(f * 26.0, -74.0) # 竖刀见切格挡姿!
		elif phase in [Phase.IAI_FLOOR_SWEEP, Phase.CRESCENT_WAVE, Phase.SIG_FINAL_CRESCENT]:
			tip = base + Vector2(-f * 58.0, -64.0) # 蓄力纳刀入鞘姿!
		draw_line(hand, tip, Color(1.0, 0.18, 0.52, 0.55 * alpha_mult), 8.0, true)
		draw_line(hand, tip, Color(1.0, 0.92, 0.98, alpha_mult), 3.0, true)

	func _draw() -> void:
		if hp <= 0:
			return
		# 绘制全息残影分身
		for cp in _clone_positions:
			_draw_ronin_silhouette(to_local(cp), 0.42)

		if not boss_sprite_active():
			_draw_ronin_silhouette(Vector2.ZERO, 1.0)

		# 银白镜面六边形见切护盾 (严禁使用琥珀黄，彻底杜绝与黄●弹反混淆!)
		if phase == Phase.ZANSHIN_PREPOSE or phase == Phase.ZANSHIN_GUARD:
			var sc := Vector2(facing * 36.0, -88.0)
			var r_s := 52.0 if phase == Phase.ZANSHIN_GUARD else 36.0
			var hex := PackedVector2Array()
			for i in range(6):
				hex.append(sc + Vector2.from_angle(float(i) * TAU / 6.0) * Vector2(22.0, r_s))
			var fill_a := 0.34 if phase == Phase.ZANSHIN_GUARD else 0.14
			draw_colored_polygon(hex, Color(0.88, 0.95, 1.0, fill_a))
			draw_polyline(CyberUiTheme.close_poly(hex), TelegraphBus.COL_MIRROR, 3.2 if phase == Phase.ZANSHIN_GUARD else 1.8, true)
			draw_line(sc + Vector2(-12, -22), sc + Vector2(12, 22), TelegraphBus.COL_PUR, 2.8, true)

		# 拔刀斩痕分层紫光束与端点能量球
		if _slash_flash_t > 0.0:
			var la := to_local(_slash_line_a)
			var lb := to_local(_slash_line_b)
			EnemyBulletVfx.draw_orb_beam(self, la, lb, Color(0.76, 0.24, 1.0), Color(0.94, 0.80, 1.0), 13.0, "purple", 20.0, _anim_t, clampf(_slash_flash_t * 3.5, 0.0, 1.0), 3)

		# 1:1 危险走廊与地面框
		if phase == Phase.PUR_THROAT_GRAB_AIM:
			var dur := 0.84 + (0.18 if scabbard_broken else 0.0)
			TelegraphBus.draw_corridor(self, Vector2(facing * 20.0, -78.0), Vector2(facing, 0.0), 340.0, 34.0, 1.0 - phase_timer / dur, TelegraphBus.SEM_PUR)
		elif phase == Phase.IAI_FLOOR_SWEEP:
			var dur := 0.75 + (0.18 if scabbard_broken else 0.0)
			var left_w := maxf(arena_min_x, global_position.x - 520.0)
			var right_w := minf(arena_max_x, global_position.x + 520.0)
			begin_world_draw()
			TelegraphBus.draw_aoe_box(self, Rect2(left_w, floor_y - 74.0, right_w - left_w, 76.0), 1.0 - phase_timer / dur, TelegraphBus.SEM_RED, _anim_t)
			end_world_draw()
		elif phase in [Phase.CRESCENT_WAVE, Phase.SIG_FINAL_CRESCENT]:
			var cdur := (0.72 if phase == Phase.CRESCENT_WAVE else 0.74) + (0.18 if scabbard_broken else 0.0)
			EnemyBulletVfx.draw_charge_orb(self, Vector2(-facing * 22.0, -72.0), "purple", 26.0, clampf(1.0 - phase_timer / cdur, 0.0, 1.0), _anim_t)
		elif phase in [Phase.SIG_CLONE_1, Phase.SIG_CLONE_2]:
			TelegraphBus.draw_corridor(self, Vector2(0, -76), Vector2(facing, 0.0), 440.0, 38.0, clampf(1.0 - phase_timer / 0.72, 0.0, 1.0), TelegraphBus.SEM_RED)

# ==============================================================================
# B06 (S20): 「CHRONOS-IV 时空裁决官」 —— 反角落站桩炮台 × 天顶重力反转 × 停滞钟摆黄轮
# ==============================================================================
class BossChronosArbiter extends EnemyBase:
	signal boss_defeated

	enum Phase { IDLE_ORBIT, SIG_GRAV_WARN, SIG_GRAV_ACTIVE, CLOCK_HOVER_ORB, TIME_DOME_SPEAR, CLOCK_HAND_CHARGE, CLOCK_HAND_SWEEP, RECOVER }

	var floor_y: float = 620.0

	var phase: Phase = Phase.IDLE_ORBIT
	var phase_timer: float = 1.25
	var is_p2: bool = false
	var _cycle_idx: int = 0
	var _anim_t: float = 0.0

	var left_prism: BossTitanMech.BossWeaponPart = null
	var right_prism: BossTitanMech.BossWeaponPart = null
	var prisms_alive: int = 2

	# 固定落点磁暴：1.05s 预警，蓝框宽度与真实水平伤害判定完全一致。
	const CORNER_WARNING_DURATION: float = 1.05
	const CORNER_STRIKE_RADIUS: float = 88.0
	var _corner_dwell_t: float = 0.0
	var _corner_strike_t: float = 0.0
	var _corner_strike_x: float = 0.0

	var _anchor_world_xs: Array[float] = []
	var _ceil_hit_icd: float = 0.0
	var _hand_angle: float = 0.0
	var _hand_hit_icd: float = 0.0

	func _ready() -> void:
		super._ready()
		max_hp = 3100
		apply_boss_big_config("B06")
		is_elite = true
		is_boss = true
		uses_gravity = false
		collision_mask = 0
		has_stance_bar = true
		max_stance = 290.0
		stance = max_stance
		floor_y = global_position.y
		global_position.y = floor_y - 118.0

		if not _bounds_init:
			arena_min_x = global_position.x - 860.0
			arena_max_x = global_position.x + 260.0

		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(96.0, 168.0)
		col.shape = rect
		col.position = Vector2(0.0, -84.0)
		add_child(col)

		if not setup_boss_sprite("res://assets/sprites/boss/S20_CHRONOS-IV_时空裁决官_frames.tres", -103.4):
			var vis := Node2D.new()
			add_child(vis)
			sprite_node = vis

		left_prism = BossTitanMech.BossWeaponPart.new()
		left_prism.hide_bar_when_full = boss_sprite_active()
		left_prism.setup("左折射棱镜", null, 250, Vector2(-116.0, -96.0), Vector2(76.0, 82.0))
		left_prism.bar_color = TelegraphBus.COL_PUR.lightened(0.25)
		left_prism.custom_draw_cb = Callable(self, "_draw_octa_prism_part")
		left_prism.part_destroyed.connect(_on_prism_destroyed)
		add_child(left_prism)

		right_prism = BossTitanMech.BossWeaponPart.new()
		right_prism.hide_bar_when_full = boss_sprite_active()
		right_prism.setup("右折射棱镜", null, 250, Vector2(116.0, -96.0), Vector2(76.0, 82.0))
		right_prism.bar_color = TelegraphBus.COL_PUR.lightened(0.25)
		right_prism.custom_draw_cb = Callable(self, "_draw_octa_prism_part")
		right_prism.part_destroyed.connect(_on_prism_destroyed)
		add_child(right_prism)

		_emit_hud(true)

	func _draw_octa_prism_part(part: CanvasItem, is_flashing: bool) -> void:
		if boss_sprite_active():
			if is_flashing:
				var oct_f := PackedVector2Array([Vector2(0, -28), Vector2(20, -6), Vector2(0, 28), Vector2(-20, -6)])
				part.draw_polyline(CyberUiTheme.close_poly(oct_f), Color(1.0, 1.0, 1.0, 0.8), 2.2, true)
			return
		var c := Color.WHITE if is_flashing else TelegraphBus.COL_PUR.lightened(0.2)
		var oct := PackedVector2Array([Vector2(0, -34), Vector2(24, -8), Vector2(0, 34), Vector2(-24, -8)])
		part.draw_colored_polygon(oct, Color(0.18, 0.08, 0.34, 0.9))
		part.draw_polyline(CyberUiTheme.close_poly(oct), c, 2.5, true)
		part.draw_line(Vector2(0, -34), Vector2(0, 34), Color(0.85, 0.95, 1.0, 0.8), 1.6)

	func take_damage(amount: int, knockback: Vector2, is_crit: bool = false, hit_stun: float = 0.05, stance_dmg: float = 14.0, bypass_frontal_shield: bool = false, source_x: float = -99999.0) -> void:
		var adj_amt := amount
		var adj_stance := stance_dmg
		# 反套路 #2：棱镜存活时，距离 >480px 外远程攻击受折射力场衰减 (2枚棱镜=30%伤害，1枚棱镜=65%伤害；<480px 甜点圈内 100% 全额!)
		if prisms_alive > 0 and stance_broken_timer <= 0.0 and not bypass_frontal_shield and source_x > -90000.0:
			var dist_x := absf(source_x - global_position.x)
			if dist_x > 480.0:
				var mult := 0.30 if prisms_alive >= 2 else 0.65
				adj_amt = maxi(1, int(roundf(float(amount) * mult)))
				adj_stance *= mult
				AudioSynth.play_sfx("shield_clang", 1.35, 1.45, -5.0)
		super.take_damage(adj_amt, Vector2.ZERO, is_crit, hit_stun, adj_stance, true, source_x)

	func _clear_player_gravity() -> void:
		if is_instance_valid(target_player):
			target_player.external_gravity_y = 0.0
			target_player.under_gravity_anchor = false

	func _exit_tree() -> void:
		_clear_player_gravity()

	func _physics_process(delta: float) -> void:
		if not _bounds_init and global_position.x > 10.0:
			arena_min_x = global_position.x - 860.0
			arena_max_x = global_position.x + 260.0
			_bounds_init = true
		if _ceil_hit_icd > 0.0:
			_ceil_hit_icd -= delta
		if _hand_hit_icd > 0.0:
			_hand_hit_icd -= delta

		if is_instance_valid(left_prism):
			left_prism.position = Vector2(-116.0, -96.0 + sin(_anim_t * 3.5) * 10.0)
		if is_instance_valid(right_prism):
			right_prism.position = Vector2(116.0, -96.0 - sin(_anim_t * 3.5) * 10.0)

		_tick_anti_corner_coil(delta)
		super._physics_process(delta)
		if hp > 0:
			_emit_hud(true)

	func is_boss_downtime_phase() -> bool:
		return phase in [Phase.IDLE_ORBIT, Phase.RECOVER]

	func _tick_anti_corner_coil(delta: float) -> void:
		if _corner_strike_t > 0.0:
			_corner_strike_t -= delta
			if _corner_strike_t <= 0.0:
				VfxManager.spawn_pixelfx("ult_lightning", Vector2(_corner_strike_x, floor_y), 2.3)
				EnemyBulletVfx.BossRadialWaveVfx.spawn(VfxManager.get_canvas(), Vector2(_corner_strike_x, floor_y), "blue", 145.0, 0.38)
				AudioSynth.play_sfx("emp_blast", 1.15, 1.25, -1.0)
				if is_instance_valid(target_player) and absf(target_player.global_position.x - _corner_strike_x) <= CORNER_STRIKE_RADIUS:
					var push_in := 1.0 if _corner_strike_x < (arena_min_x + arena_max_x) * 0.5 else -1.0
					target_player.take_damage(42.0 * atk_mult, Vector2(push_in * 360.0, -210.0))
			return

		if hp <= 0 or stance_broken_timer > 0.0 or not is_instance_valid(target_player):
			_corner_dwell_t = 0.0
			return
		var px := target_player.global_position.x
		var in_corner := (px <= arena_min_x + 128.0) or (px >= arena_max_x - 128.0)
		if in_corner:
			_corner_dwell_t += delta
			if _corner_dwell_t >= 2.4:
				_corner_dwell_t = 0.0
				_corner_strike_t = CORNER_WARNING_DURATION
				_corner_strike_x = px  # 起手即锁定落点，预警期间绝不追踪玩家
				TelegraphBus.play_warn_sfx(TelegraphBus.SEM_BLU, 1.12, -1.0)
		else:
			_corner_dwell_t = maxf(0.0, _corner_dwell_t - delta * 1.5)

	func _ai_tick(delta: float) -> void:
		_anim_t += delta
		if not is_p2 and hp <= int(max_hp * 0.55):
			is_p2 = true
			AudioSynth.play_sfx("ult_trigger", 0.96, 1.05, 0.0)
			GameManager.request_shake(16.0, 0.35)
			_start_gravity_inversion()
			return

		var hover_y := floor_y - 122.0 + sin(_anim_t * 2.4) * 14.0
		velocity.y = (hover_y - global_position.y) * 4.5

		match phase:
			Phase.IDLE_ORBIT:
				_clear_player_gravity()
				var mid_x := (arena_min_x + arena_max_x) * 0.5 + sin(_anim_t * 1.15) * 195.0
				velocity.x = lerp(velocity.x, clampf((mid_x - global_position.x) * 2.4, -210.0, 210.0), 4.0 * delta)
				phase_timer -= delta
				if phase_timer <= 0.0:
					_pick_next_move()

			Phase.SIG_GRAV_WARN:
				var mid_x := (arena_min_x + arena_max_x) * 0.5
				velocity.x = (mid_x - global_position.x) * 3.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					phase = Phase.SIG_GRAV_ACTIVE
					phase_timer = 3.2
					AudioSynth.play_sfx("emp_blast", 0.85, 0.95, 0.5)
					GameManager.request_shake(12.0, 0.25)

			Phase.SIG_GRAV_ACTIVE:
				velocity.x = 0.0
				phase_timer -= delta
				if is_instance_valid(target_player):
					var px := target_player.global_position.x
					var anchored := false
					for ax in _anchor_world_xs:
						if absf(px - ax) <= 110.0:
							anchored = true
							break
					target_player.under_gravity_anchor = anchored
					target_player.external_gravity_y = -680.0
					# 天顶红激光电网触碰判定 (floor_y - 340px 高度)
					var ceil_y := floor_y - 340.0
					if not anchored and target_player.global_position.y <= ceil_y + 42.0 and _ceil_hit_icd <= 0.0:
						_ceil_hit_icd = 1.05
						target_player.take_damage(48.0 * atk_mult, Vector2(0.0, 340.0))
						target_player.velocity.y = 320.0
				if phase_timer <= 0.0:
					_clear_player_gravity()
					phase = Phase.RECOVER
					phase_timer = 0.46

			Phase.CLOCK_HOVER_ORB:
				velocity.x *= 0.8
				phase_timer -= delta
				if phase_timer <= 0.0:
					_fire_clock_hover_orb()
					phase = Phase.IDLE_ORBIT
					phase_timer = 1.25

			Phase.TIME_DOME_SPEAR:
				velocity.x *= 0.8
				phase_timer -= delta
				if phase_timer <= 0.0:
					_fire_time_spear_salvo()
					phase = Phase.IDLE_ORBIT
					phase_timer = 1.2

			Phase.CLOCK_HAND_CHARGE:
				var mid_x := (arena_min_x + arena_max_x) * 0.5
				velocity.x = (mid_x - global_position.x) * 3.5
				phase_timer -= delta
				if phase_timer <= 0.0:
					phase = Phase.CLOCK_HAND_SWEEP
					phase_timer = 1.15
					_hand_angle = 0.15
					AudioSynth.play_sfx("heavy_laser", 0.92, 1.02, 0.5)

			Phase.CLOCK_HAND_SWEEP:
				velocity.x = 0.0
				phase_timer -= delta
				var u := clampf(1.0 - phase_timer / 1.15, 0.0, 1.0)
				_hand_angle = lerpf(0.15, PI - 0.15, u)
				if fmod(_anim_t, 0.08) < delta:
					var hdir := Vector2.from_angle(_hand_angle)
					if hdir.y > 0.05:
						var h_orig := to_global(Vector2(0.0, -96.0))
						var t_fl := (floor_y - h_orig.y) / hdir.y
						if t_fl > 10.0 and t_fl < 880.0:
							VfxManager.spawn_sparks(h_orig + hdir * t_fl, Color(1.0, 0.72, 0.22), 5, 1.05)
				_check_clock_hand_hit()
				if phase_timer <= 0.0:
					var vfx_c := VfxManager.get_canvas()
					var orig_c := to_global(Vector2(0.0, -96.0))
					for ri in range(5):
						var ra := lerpf(0.25, PI - 0.25, float(ri) / 4.0)
						var rk: String = "purple" if ri % 2 == 0 else "blue"
						EnemyBulletVfx.BossEnergyBoltNode.spawn(vfx_c, orig_c, Vector2.from_angle(ra) * 540.0, 36.0 * atk_mult, rk, target_player, "PLASMA", 52.0)
					phase = Phase.RECOVER
					phase_timer = 0.46

			Phase.RECOVER:
				velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
				phase_timer -= delta
				if phase_timer <= 0.0:
					phase = Phase.IDLE_ORBIT
					phase_timer = 1.05

		_sync_chronos_sprite()

	func _sync_chronos_sprite() -> void:
		if not boss_sprite_active():
			return
		var clip: StringName = &"idle"
		match phase:
			Phase.SIG_GRAV_WARN, Phase.CLOCK_HAND_CHARGE, Phase.CLOCK_HOVER_ORB, Phase.TIME_DOME_SPEAR:
				clip = &"attack"
			Phase.SIG_GRAV_ACTIVE, Phase.CLOCK_HAND_SWEEP:
				clip = &"cast_sustain"
			Phase.RECOVER:
				clip = &"recover"
		play_boss_clip(clip)

	func _pick_next_move() -> void:
		_cycle_idx += 1
		if _cycle_idx % 4 == 0:
			_start_gravity_inversion()
		elif _cycle_idx % 3 == 1:
			phase = Phase.CLOCK_HOVER_ORB
			phase_timer = 0.74
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_YEL, 1.0, -1.0)
		elif _cycle_idx % 3 == 2:
			phase = Phase.CLOCK_HAND_CHARGE
			phase_timer = 0.82
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_RED, 0.98, -1.0)
		else:
			phase = Phase.TIME_DOME_SPEAR
			phase_timer = 0.80
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_BLU, 1.0, -1.5)

	func _start_gravity_inversion() -> void:
		var mid_x := (arena_min_x + arena_max_x) * 0.5
		_anchor_world_xs = [arena_min_x + 260.0, mid_x, arena_max_x - 260.0]
		phase = Phase.SIG_GRAV_WARN
		phase_timer = 0.95
		TelegraphBus.play_warn_sfx(TelegraphBus.SEM_BLU, 0.94, 0.0)

	func _fire_clock_hover_orb() -> void:
		if get_parent() == null:
			return
		var muzzle := global_position + Vector2(0.0, -96.0)
		var aim := Vector2.LEFT
		if is_instance_valid(target_player):
			aim = ((target_player.global_position + Vector2(0, -48)) - muzzle).normalized()
		AudioSynth.play_sfx("ui_click", 1.15, 1.25, -1.0)
		var orb := ParryOrbNode.new()
		orb.global_position = muzzle
		orb.mode = ParryOrbNode.OrbMode.MODE_CLOCK_HOVER
		orb.visual_style = "CLOCK"
		orb.speed = 620.0
		orb.velocity_vec = aim * orb.speed
		orb.player_damage = 44.0 * atk_mult
		orb.reflect_damage = 195
		orb.reflect_stance_damage = 160.0
		orb.source_boss = self
		orb.target_player = target_player
		get_parent().add_child(orb)

	func _fire_time_spear_salvo() -> void:
		var canvas := VfxManager.get_canvas()
		if canvas == null or not is_instance_valid(target_player):
			return
		VfxManager.spawn_pixelfx("fx_holy_judgment", global_position + Vector2(0, 30), 2.3)
		for sa in [-0.36, 0.0, 0.36]:
			EnemyBulletVfx.BossEnergyBoltNode.spawn(canvas, global_position + Vector2(0, -88), Vector2.DOWN.rotated(float(sa)) * 580.0, 34.0 * atk_mult, "blue", target_player, "PLASMA", 52.0)
		var bx := target_player.global_position.x
		for i in range(3):
			var strike := BossTitanMech.BossArtilleryStrike.new()
			strike.global_position = Vector2(clampf(bx + float(i - 1) * 165.0, arena_min_x + 55.0, arena_max_x - 55.0), floor_y)
			strike.player_ref = target_player
			strike.damage = 38.0 * atk_mult
			strike.setup_delay(float(i) * 0.14)
			canvas.add_child(strike)

	func _check_clock_hand_hit() -> void:
		if _hand_hit_icd > 0.0 or not is_instance_valid(target_player):
			return
		var orig := to_global(Vector2(0.0, -96.0))
		var dir := Vector2.from_angle(_hand_angle)
		var p_c := target_player.global_position + Vector2(0, -46)
		var rel := p_c - orig
		var proj := rel.dot(dir)
		if proj > 0.0 and proj < 740.0 and absf(rel.cross(dir)) < 26.0:
			_hand_hit_icd = 0.42
			target_player.take_damage(50.0 * atk_mult, Vector2(signf(dir.x) * 300.0, -210.0))

	func _on_prism_destroyed() -> void:
		prisms_alive = maxi(0, prisms_alive - 1)
		VfxManager.spawn_pixelfx("emp_nova", global_position + Vector2(0, -96), 2.7)
		VfxManager.spawn_sparks(global_position + Vector2(0, -96), TelegraphBus.COL_PUR, 28, 1.6, true)
		AudioSynth.play_sfx("explode", 0.85, 0.95, 0.5)
		GameManager.request_shake(17.0, 0.30)
		take_damage(210, Vector2.ZERO, true, 0.0, 135.0, true, global_position.x)

	func _on_boss_defeated() -> void:
		_clear_player_gravity()
		remove_from_group("enemies")
		collision_layer = 0
		if is_instance_valid(left_prism):
			left_prism.queue_free()
		if is_instance_valid(right_prism):
			right_prism.queue_free()
		_emit_hud(false)
		GameManager.boss_mechanic_updated.emit("", Color.WHITE, -1.0)
		GameManager.register_kill(true)
		GameManager.award_run_chips(105)
		VfxManager.spawn_pixelfx("emp_nova", global_position + Vector2(0, -90), 3.8)
		VfxManager.spawn_pixelfx("plasma_boom", global_position + Vector2(0, -100), 3.5)
		AudioSynth.play_sfx("ult_boom", 0.80, 0.90, 1.0)
		GameManager.request_shake(26.0, 0.65)
		boss_defeated.emit()
		queue_free()

	func _emit_hud(vis: bool) -> void:
		if vis:
			sync_boss_hud_meta()
		var title := "CHRONOS-IV 时空裁决官 [P2 逆时审判]" if is_p2 else "CHRONOS-IV 时空裁决官 // 黄金星盘仲裁者"
		GameManager.boss_status_updated.emit(vis, title, maxi(0, hp), max_hp, stance, max_stance, stance_broken_timer > 0.0)
		if not vis:
			return
		if _corner_strike_t > 0.0:
			GameManager.boss_mechanic_updated.emit("⚡ 磁暴落点已锁定：横向离开蓝框！", TelegraphBus.COL_BLU, 1.0)
		elif phase in [Phase.SIG_GRAV_WARN, Phase.SIG_GRAV_ACTIVE]:
			GameManager.boss_mechanic_updated.emit("🔵 天顶重力反转：速踏入青色重力锚定护罩免疫上浮!", VfxManager.COLOR_TECH_CYAN, 1.0)
		elif prisms_alive > 0:
			GameManager.boss_mechanic_updated.emit("🔮 远距折射力场激活：切入 <480px 金环内全额输出或拆毁双棱镜 (%d/2)" % prisms_alive, TelegraphBus.COL_PUR.lightened(0.25), float(prisms_alive) * 0.5)
		else:
			GameManager.boss_mechanic_updated.emit("💥 双折射棱镜已粉碎 · 全距离 100% 无衰减输出", TelegraphBus.COL_YEL, 0.0)

	func _draw() -> void:
		if hp <= 0:
			return
		if _corner_strike_t > 0.0:
			var warning_rect := Rect2(_corner_strike_x - CORNER_STRIKE_RADIUS, floor_y - 136.0, CORNER_STRIKE_RADIUS * 2.0, 140.0)
			var progress := 1.0 - _corner_strike_t / CORNER_WARNING_DURATION
			begin_world_draw()
			TelegraphBus.draw_boss_lightning_zone(self, warning_rect, progress, "离开蓝框", _corner_strike_t)
			end_world_draw()
		var c := Vector2(0.0, -96.0)
		var gold := Color(0.98, 0.82, 0.24)
		var pur := TelegraphBus.COL_PUR

		# 天顶重力反转：顶部赤红激光电网 + 3座青色重力锚定护罩实体!
		if phase in [Phase.SIG_GRAV_WARN, Phase.SIG_GRAV_ACTIVE]:
			begin_world_draw()
			var w_arena := arena_max_x - arena_min_x
			var ceil_y_w := floor_y - 345.0
			var grid_col := Color(1.0, 0.16, 0.24, 0.88 if phase == Phase.SIG_GRAV_ACTIVE else 0.45)
			draw_rect(Rect2(arena_min_x, ceil_y_w - 16.0, w_arena, 22.0), Color(1.0, 0.12, 0.2, 0.22), true)
			draw_line(Vector2(arena_min_x, ceil_y_w), Vector2(arena_max_x, ceil_y_w), grid_col, 4.5)
			draw_line(Vector2(arena_min_x, ceil_y_w), Vector2(arena_max_x, ceil_y_w), Color(1.0, 0.96, 0.92, 0.85), 1.6)
			for ni in range(6):
				var nu := fposmod(_anim_t * 0.42 + float(ni) / 6.0, 1.0)
				var nx := arena_min_x + nu * w_arena
				draw_circle(Vector2(nx, ceil_y_w), 5.5, Color(1.0, 0.25, 0.30, 0.82))
				draw_circle(Vector2(nx, ceil_y_w), 2.5, Color.WHITE)
				draw_polyline(PackedVector2Array([Vector2(nx, ceil_y_w + 2.0), Vector2(nx + sin(_anim_t * 14.0 + float(ni)) * 7.0, ceil_y_w + 22.0), Vector2(nx - 4.0, ceil_y_w + 42.0)]), Color(1.0, 0.88, 0.92, 0.72), 1.8, true)
			for ax in _anchor_world_xs:
				var breath := 0.5 + 0.5 * sin(_anim_t * 5.0)
				draw_circle(Vector2(ax, floor_y - 44.0), 96.0, Color(0.08, 0.92, 1.0, 0.14))
				draw_arc(Vector2(ax, floor_y - 44.0), 96.0, PI, TAU, 24, Color(0.25, 0.98, 1.0, 0.78), 2.8, true)
				draw_arc(Vector2(ax, floor_y - 44.0), 72.0 + breath * 10.0, PI, TAU, 20, Color(0.84, 1.0, 1.0, 0.48 + 0.22 * breath), 2.0, true)
			for s_i in range(8):
				var su := fposmod(_anim_t * 0.9 + float(s_i) * 0.125, 1.0)
				var sx := arena_min_x + (float(s_i) + 0.5) / 8.0 * w_arena
				var sy := lerpf(floor_y - 20.0, ceil_y_w + 20.0, su)
				draw_line(Vector2(sx, sy), Vector2(sx, sy - 42.0), Color(0.24, 0.96, 1.0, 0.48 * sin(su * PI)), 2.8, true)
			end_world_draw()

		if boss_sprite_active() and phase != Phase.IDLE_ORBIT:
			draw_arc(c, 114.0, _anim_t * 0.5, _anim_t * 0.5 + PI * 1.75, 42, Color(gold.r, gold.g, gold.b, 0.58), 3.0, true)
			for ti in range(12):
				var ta := _anim_t * 0.5 + float(ti) * TAU / 12.0
				draw_line(c + Vector2.from_angle(ta) * 98.0, c + Vector2.from_angle(ta) * 113.0, Color(gold.r, gold.g, gold.b, 0.65), 2.2)
			if is_instance_valid(left_prism):
				EnemyBulletVfx.draw_charge_orb(self, left_prism.position, "purple", 20.0, 0.65, _anim_t, 0.72)
			if is_instance_valid(right_prism):
				EnemyBulletVfx.draw_charge_orb(self, right_prism.position, "purple", 20.0, 0.65, _anim_t + 0.4, 0.72)

		if not boss_sprite_active():
			# 3. 背部 220px 十二刻度黄金旋转日晷星盘!
			draw_circle(c, 108.0, Color(0.08, 0.06, 0.16, 0.42))
			draw_arc(c, 108.0, 0.0, TAU, 48, gold, 3.4, true)
			draw_arc(c, 88.0, 0.0, TAU, 36, Color(gold.r, gold.g, gold.b, 0.55), 1.8, true)
			for i in range(12):
				var a := _anim_t * 0.45 + float(i) * TAU / 12.0
				draw_line(c + Vector2.from_angle(a) * 88.0, c + Vector2.from_angle(a) * 107.0, Color.WHITE if i % 3 == 0 else gold, 2.8 if i % 3 == 0 else 1.6)
			# 星盘长短指针
			draw_line(c, c + Vector2.from_angle(_anim_t * 1.4) * 78.0, gold, 3.2, true)
			draw_line(c, c + Vector2.from_angle(-_anim_t * 0.5) * 52.0, Color.WHITE, 2.4, true)

			# 4. 黑金高阶裁决官悬浮法袍与皇冠面甲
			var robe := PackedVector2Array([
				c + Vector2(-28.0, -34.0),
				c + Vector2(28.0, -34.0),
				c + Vector2(40.0, 74.0),
				c + Vector2(0.0, 92.0),
				c + Vector2(-40.0, 74.0),
			])
			draw_colored_polygon(robe, Color(0.09, 0.08, 0.16))
			draw_polyline(CyberUiTheme.close_poly(robe), gold, 2.6, true)
			draw_line(c + Vector2(0, -30), c + Vector2(0, 78), pur.lightened(0.25), 4.5)
			draw_circle(c + Vector2(0, -4.0), 11.0, gold)
			# 皇冠审判头盔
			var crown := PackedVector2Array([
				c + Vector2(-18.0, -38.0),
				c + Vector2(-22.0, -66.0),
				c + Vector2(-8.0, -54.0),
				c + Vector2(0.0, -74.0),
				c + Vector2(8.0, -54.0),
				c + Vector2(22.0, -66.0),
				c + Vector2(18.0, -38.0),
			])
			draw_colored_polygon(crown, Color(0.14, 0.12, 0.24))
			draw_polyline(CyberUiTheme.close_poly(crown), gold, 2.4, true)
			draw_circle(c + Vector2(0.0, -48.0), 5.0, Color(0.4, 0.98, 1.0))

		# 5. 因果回溯激光刻针 1:1 扇形锥与光束
		if phase == Phase.CLOCK_HAND_CHARGE:
			TelegraphBus.draw_fan_cone(self, c, Vector2.RIGHT, 0.15, PI - 0.15, 660.0, 1.0 - phase_timer / 0.82, TelegraphBus.SEM_RED)
		elif phase == Phase.CLOCK_HAND_SWEEP:
			var end_p := c + Vector2.from_angle(_hand_angle) * (740.0 / maxf(0.01, absf(scale.x)))
			EnemyBulletVfx.draw_orb_beam(self, c, end_p, Color(1.0, 0.20, 0.16), Color(1.0, 0.84, 0.26), 16.0, "red", 22.0, _anim_t, 0.96, 3)
			var min_end := c + Vector2.from_angle(-_hand_angle * 1.45) * (260.0 / maxf(0.01, absf(scale.x)))
			EnemyBulletVfx.draw_orb_beam(self, c, min_end, gold, Color.WHITE, 9.0, "purple", 14.0, _anim_t, 0.84, 2)
			draw_arc(c, 34.0, _anim_t * 6.0, _anim_t * 6.0 + TAU, 24, Color(1.0, 0.84, 0.26, 0.72), 2.8, true)
