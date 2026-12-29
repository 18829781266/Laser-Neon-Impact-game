extends RefCounted
class_name BossesTier5
## Tier 5 终局双王高颜值精修合集 (多拍异色复合读招 [1➔2➔3] × 环境极性柱克制 × 极致程序化机甲神明美术)：
## - B07 (S23): BossSurtrColossus 「SURTR-08 炼狱熔炉巨神」
##   视觉：四臂黑曜恶魔巨神 + 胸腔沸腾岩浆炉 Shader + 三角熔火王冠 + 165px 炽白符文大剑 + 背部弹出式冰蓝液氮散热阀
##   反套路 #3：【赤热反震熔甲】(18击积满 + 0.75s汽笛宽限；远程仅减伤绝不瞬时反死星野，近身1.0s周期热浪；击打散热阀/液冷柱/弹反触发热冲击脆裂 -300HP & 3.8s冰封破防!)
## - B08 (S25): BossOuroborosPrime 「OUROBOROS-Ω 衔尾蛇神明核心」
##   视觉：黑瓷鎏金神明躯干 + 双重逆旋神圣日轮星环 + 五刃浮游金冠 + 左右10节实时波浪游动的机械巨龙双翼(冰青「苍雷之蛇」& 绯红「绯焰之蛇」)
##   反套路 #4：【衔尾蛇自适应双相位】+ 终焉三拍异色交响 [1:蓝■半场火海 ➔ 2:紫◆虚空锁链 ➔ 3:黄●终焉奇点弹反轰爆神明核心!]

const SHADER_LIQUID := preload("res://assets/shaders/cannon_liquid_chamber.gdshader")


# ==============================================================================
# B07 附属可击毁滚动熔渣球 (65 HP)
# ==============================================================================
class MoltenSlagRoller extends Area2D:
	var hp: int = 65
	var dir_x: float = -1.0
	var speed: float = 310.0
	var damage: float = 36.0
	var target_player: PlayerController = null
	var _age: float = 0.0

	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		z_index = 28
		add_to_group("enemies")
		add_to_group("enemy_projectiles")
		var cs := CollisionShape2D.new()
		var cir := CircleShape2D.new()
		cir.radius = 26.0
		cs.shape = cir
		add_child(cs)

	func take_damage(amount: int, _k: Vector2 = Vector2.ZERO, is_crit: bool = false, _s: float = 0.0, _sd: float = 0.0, _b: bool = false, _sx: float = 0.0) -> void:
		hp -= amount
		VfxManager.spawn_damage_number(global_position + Vector2(0, -30), amount, is_crit)
		if hp <= 0:
			remove_from_group("enemies")
			VfxManager.spawn_pixelfx("plasma_boom", global_position, 1.7)
			AudioSynth.play_sfx("explode", 1.15, 1.25, -4.0)
			queue_free()

	func _physics_process(delta: float) -> void:
		_age += delta
		if _age >= 3.8:
			queue_free()
			return
		global_position.x += dir_x * speed * delta
		if is_instance_valid(target_player):
			if global_position.distance_to(target_player.global_position + Vector2(0, -28)) <= 36.0:
				target_player.take_damage(damage, Vector2(dir_x * 280.0, -200.0))
				VfxManager.spawn_pixelfx("plasma_boom", global_position, 1.7)
				queue_free()
				return
		queue_redraw()

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 28.0, Color(1.0, 0.44, 0.08, 0.22))
		var sx := -1.0 if dir_x > 0.0 else 1.0
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(sx, 1.0))
		draw_texture_rect(EnemyBulletVfx.TEX_MAGMA, Rect2(-34.0, -33.0, 104.0, 66.0), false, Color.WHITE)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for i in range(3):
			var eu := fposmod(_age * 2.4 + float(i) * 0.33, 1.0)
			draw_circle(Vector2(-dir_x * (18.0 + eu * 48.0), -8.0 - sin(eu * PI) * 14.0), 2.2 * (1.0 - eu * 0.5), Color(1.0, 0.72, 0.22, 0.88 * (1.0 - eu)))


# ==============================================================================
# B07 (S23): 「SURTR-08 炼狱熔炉巨神」 —— 赤热熔甲 & 热冲击脆裂 & 双拍异色大考
# ==============================================================================
class BossSurtrColossus extends EnemyBase:
	signal boss_defeated

	enum Phase {
		IDLE_MARCH,
		SIG_BEAT1_FOUNTAIN, # 第1拍 BLU 0.85s
		SIG_BEAT_GAP,       # 0.55s 拍间缓冲
		SIG_BEAT2_CLEAVE,   # 第2拍 RED 0.78s
		CLAW_BEAT1_PUR,     # 第1拍 PUR 0.86s
		CLAW_BEAT_GAP,      # 0.50s 拍间缓冲
		CLAW_BEAT2_YEL,     # 第2拍 YEL 0.72s
		MAGMA_WAVE_WINDUP,
		SLAG_ROLLERS,
		RECOVER
	}

	var floor_y: float = 620.0

	var phase: Phase = Phase.IDLE_MARCH
	var phase_timer: float = 1.25
	var is_p2: bool = false
	var _cycle_idx: int = 0
	var _anim_t: float = 0.0

	var cryo_vent: BossTitanMech.BossWeaponPart = null
	var vent_open_timer: float = 0.0
	var _furnace_mat: ShaderMaterial = null
	var _furnace_rect: ColorRect = null

	# 反套路 #3：赤热反震熔甲 (18击积满 -> 0.75s汽笛宽限 -> 6.0s熔甲：65%减伤 + 1.0s周期近身热浪，绝不按子弹频率反死星野!)
	var _heat_hits: int = 0
	var _thorns_grace_t: float = 0.0
	var _thorns_active_t: float = 0.0
	var _heat_pulse_cd: float = 1.0

	var _wave_active: bool = false
	var _wave_x: float = 0.0
	var _wave_dir: float = -1.0
	var _wave_hit_done: bool = false
	var _last_walk_step: int = -1
	var _recover_is_cleave: bool = false
	var _thermal_shock_icd: float = 0.0

	func _ready() -> void:
		super._ready()
		max_hp = 3650
		apply_boss_big_config("B07")
		is_elite = true
		is_boss = true
		uses_gravity = true
		has_stance_bar = true
		max_stance = 310.0
		stance = max_stance
		facing = -1.0
		floor_y = global_position.y

		if not _bounds_init:
			arena_min_x = global_position.x - 860.0
			arena_max_x = global_position.x + 260.0

		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(126.0, 224.0)
		col.shape = rect
		col.position = Vector2(0.0, -112.0)
		add_child(col)

		if not setup_boss_sprite("res://assets/sprites/boss/S23_SURTR-08_炼狱熔炉巨神_frames.tres", -124.4):
			var vis := Node2D.new()
			add_child(vis)
			sprite_node = vis

		# 胸腔沸腾岩浆熔炉 Shader 视窗
		if SHADER_LIQUID != null:
			_furnace_mat = ShaderMaterial.new()
			_furnace_mat.shader = SHADER_LIQUID
			_furnace_rect = ColorRect.new()
			_furnace_rect.material = _furnace_mat
			_furnace_rect.position = Vector2(-24.0, -152.0)
			_furnace_rect.size = Vector2(48.0, 56.0)
			_furnace_rect.modulate = Color(2.4, 0.52, 0.12, 0.96)
			_furnace_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_furnace_rect.visible = not boss_sprite_active()
			add_child(_furnace_rect)

		# 背部弹出式冰蓝液氮散热阀 (平时闭合装甲 0.2x，重招收招与熔甲期弹出 3.4s 承受 2.0x 暴击!)
		cryo_vent = BossTitanMech.BossWeaponPart.new()
		cryo_vent.hide_bar_when_full = boss_sprite_active()
		cryo_vent.setup("液氮散热阀", null, 220, Vector2(56.0, -148.0), Vector2(86.0, 88.0))
		cryo_vent.bar_color = Color(0.18, 0.96, 1.0)
		cryo_vent.vuln_mult = 0.20
		cryo_vent.custom_draw_cb = Callable(self, "_draw_cryo_vent_part")
		cryo_vent.part_destroyed.connect(_on_cryo_vent_burst)
		add_child(cryo_vent)

		_emit_hud(true)

	func _draw_cryo_vent_part(part: CanvasItem, is_flashing: bool) -> void:
		var is_open := vent_open_timer > 0.0
		if boss_sprite_active():
			if is_open or is_flashing:
				var c := Color.WHITE if is_flashing else Color(0.18, 0.96, 1.0, 0.9)
				part.draw_rect(Rect2(-20.0, -30.0, 40.0, 56.0), c, false, 2.2)
				if is_open:
					part.draw_circle(Vector2(0.0, -10.0), 10.0, Color(0.45, 1.0, 1.0, 0.72))
			return
		var col := Color.WHITE if is_flashing else (Color(0.18, 0.96, 1.0) if is_open else Color(0.28, 0.26, 0.32))
		var ext := 14.0 if is_open else 0.0
		part.draw_rect(Rect2(-20.0, -28.0 - ext, 40.0, 56.0), Color(0.08, 0.14, 0.22), true)
		part.draw_rect(Rect2(-20.0, -28.0 - ext, 40.0, 56.0), col, false, 2.6)
		if is_open:
			part.draw_circle(Vector2(0.0, -ext), 12.0, Color(0.55, 1.0, 1.0, 0.9))

	## 响应场地「极性液冷柱」或黄球弹反命中：直接熄灭熔甲并触发 THERMAL SHOCK 热冲击冰封破防!
	func on_polarity_pillar_triggered(_mode: String) -> void:
		_trigger_thermal_shock()

	func on_parry_orb_reflected_hit(_hit_node: Node2D, _orb: ParryOrbNode) -> void:
		if _thorns_active_t > 0.0 or _thorns_grace_t > 0.0:
			_trigger_thermal_shock()

	func _on_cryo_vent_burst() -> void:
		_trigger_thermal_shock()

	func is_boss_downtime_phase() -> bool:
		return phase in [Phase.IDLE_MARCH, Phase.RECOVER, Phase.SIG_BEAT_GAP, Phase.CLAW_BEAT_GAP]

	func _trigger_thermal_shock() -> void:
		if _thermal_shock_icd > 0.0:
			return
		_thermal_shock_icd = 0.8
		_thorns_active_t = 0.0
		_thorns_grace_t = 0.0
		_heat_hits = 0
		vent_open_timer = 0.0
		var vfx_c := VfxManager.get_canvas()
		AudioSynth.play_sfx("stance_break", 1.15, 1.25, 1.0)
		GameManager.request_shake(16.0, 0.28)
		VfxManager.spawn_pixelfx("emp_nova", global_position + Vector2(0, -120), 3.4)
		VfxManager.spawn_pixelfx("fx_cryo_shatter", global_position + Vector2(0, -96), 2.6)
		EnemyBulletVfx.BossRadialWaveVfx.spawn(vfx_c, global_position + Vector2(0, -90), "cyan", 250.0, 0.44)
		VfxManager.spawn_sparks(global_position + Vector2(0, -120), Color(0.25, 0.98, 1.0), 36, 1.8, true)
		var lost := apply_boss_self_damage(300)
		VfxManager.spawn_damage_number(global_position + Vector2(0, -175), lost if lost > 0 else 300, true, Color(0.25, 0.98, 1.0))
		stance = max_stance

	func take_damage(amount: int, knockback: Vector2, is_crit: bool = false, hit_stun: float = 0.05, stance_dmg: float = 14.0, bypass_frontal_shield: bool = false, source_x: float = -99999.0) -> void:
		if hp <= 0:
			return
		if boss_bar_invuln_timer > 0.0:
			super.take_damage(amount, knockback, is_crit, hit_stun, stance_dmg, bypass_frontal_shield, source_x)
			return
		var adj_amt := amount
		var adj_stance := stance_dmg

		if _thorns_active_t > 0.0 and stance_broken_timer <= 0.0 and not bypass_frontal_shield:
			adj_amt = maxi(1, int(roundf(float(amount) * 0.35)))
			adj_stance *= 0.35
			AudioSynth.play_sfx("shield_clang", 0.85, 0.95, -5.0)
		elif stance_broken_timer <= 0.0 and _thorns_grace_t <= 0.0 and _thorns_active_t <= 0.0:
			_heat_hits += 1
			if _heat_hits >= 18:
				_heat_hits = 0
				_thorns_grace_t = 0.75 # 0.75s 蒸汽汽笛预警宽限期!
				vent_open_timer = maxf(vent_open_timer, 6.8)
				TelegraphBus.play_warn_sfx(TelegraphBus.SEM_GRN, 0.92, 0.0)

		super.take_damage(adj_amt, Vector2.ZERO, is_crit, hit_stun, adj_stance, true, source_x)

	func _physics_process(delta: float) -> void:
		if _thermal_shock_icd > 0.0:
			_thermal_shock_icd -= delta
		if not _bounds_init and global_position.x > 10.0:
			arena_min_x = global_position.x - 860.0
			arena_max_x = global_position.x + 260.0
			floor_y = global_position.y
			_bounds_init = true

		if _furnace_mat != null:
			_furnace_mat.set_shader_parameter("time_sec", _anim_t)
			_furnace_mat.set_shader_parameter("charge_level", 1.5 if _thorns_active_t > 0.0 else 1.05)
			_furnace_mat.set_shader_parameter("flow_speed", 3.2 if is_p2 else 2.1)

		if vent_open_timer > 0.0:
			vent_open_timer -= delta
		if is_instance_valid(cryo_vent):
			cryo_vent.position = Vector2(-facing * 56.0, -142.0 + (34.0 if stance_broken_timer > 0.0 else 0.0))
			cryo_vent.vuln_mult = 2.0 if (vent_open_timer > 0.0 or stance_broken_timer > 0.0) else 0.20

		# 赤热熔甲计时与 1.0s 周期近身热浪脉冲 (<115px)
		if _thorns_grace_t > 0.0:
			_thorns_grace_t -= delta
			if _thorns_grace_t <= 0.0:
				_thorns_active_t = 6.0
				_heat_pulse_cd = 0.95
				AudioSynth.play_sfx("ult_boom", 1.15, 1.25, -2.0)
		elif _thorns_active_t > 0.0:
			_thorns_active_t -= delta
			_heat_pulse_cd -= delta
			if _heat_pulse_cd <= 0.0:
				_heat_pulse_cd = 1.0
				VfxManager.spawn_pixelfx("plasma_boom", global_position + Vector2(0, -85), 2.2)
				if is_instance_valid(target_player) and target_player.global_position.distance_to(global_position) <= 125.0:
					var push := signf(target_player.global_position.x - global_position.x)
					if push == 0.0:
						push = -facing
					target_player.take_damage(28.0 * atk_mult, Vector2(push * 310.0, -180.0))

		# 地面翻滚熔岩浪推进
		if _wave_active:
			_wave_x += _wave_dir * 560.0 * delta
			if fmod(_anim_t, 0.08) < delta:
				VfxManager.spawn_sparks(Vector2(_wave_x, floor_y - 24.0), Color(1.0, 0.56, 0.14), 5, 1.15)
			if not _wave_hit_done and is_instance_valid(target_player):
				var p := target_player.global_position
				if absf(p.x - _wave_x) <= 46.0 and p.y > floor_y - 74.0:
					_wave_hit_done = true
					target_player.take_damage(50.0 * atk_mult, Vector2(_wave_dir * 340.0, -250.0))
			if _wave_x < arena_min_x - 60.0 or _wave_x > arena_max_x + 60.0:
				_wave_active = false

		super._physics_process(delta)
		if hp > 0:
			_emit_hud(true)

	func _ai_tick(delta: float) -> void:
		_anim_t += delta
		if not is_on_floor():
			velocity.y = minf(velocity.y + 1450.0 * delta, 900.0)

		if not is_p2 and hp <= int(max_hp * 0.52):
			is_p2 = true
			AudioSynth.play_sfx("ult_trigger", 0.85, 0.95, 0.5)
			GameManager.request_shake(18.0, 0.38)
			_start_sig_two_beat()
			return

		match phase:
			Phase.IDLE_MARCH:
				if is_instance_valid(target_player):
					var dx := target_player.global_position.x - global_position.x
					if absf(dx) > 16.0:
						facing = signf(dx)
					if absf(dx) > 220.0:
						velocity.x = move_toward(velocity.x, facing * (135.0 if is_p2 else 100.0), 650.0 * delta)
					else:
						velocity.x = move_toward(velocity.x, 0.0, 750.0 * delta)
				phase_timer -= delta
				if phase_timer <= 0.0:
					_pick_next_move()

			Phase.SIG_BEAT1_FOUNTAIN:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					_erupt_lava_fountains()
					phase = Phase.SIG_BEAT_GAP
					phase_timer = 0.55

			Phase.SIG_BEAT_GAP:
				phase_timer -= delta
				if phase_timer <= 0.0:
					if is_instance_valid(target_player) and absf(target_player.global_position.x - global_position.x) > 12.0:
						facing = signf(target_player.global_position.x - global_position.x)
					phase = Phase.SIG_BEAT2_CLEAVE
					phase_timer = 0.78
					TelegraphBus.play_warn_sfx(TelegraphBus.SEM_RED, 0.94, 0.0)

			Phase.SIG_BEAT2_CLEAVE:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					_execute_guillotine_cleave()
					vent_open_timer = maxf(vent_open_timer, 3.4) # 重劈后背部液氮散热阀弹出 3.4s!
					_recover_is_cleave = true
					phase = Phase.RECOVER
					phase_timer = 0.64

			Phase.CLAW_BEAT1_PUR:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					_execute_molten_claw_grab()
					phase = Phase.CLAW_BEAT_GAP
					phase_timer = 0.50

			Phase.CLAW_BEAT_GAP:
				phase_timer -= delta
				if phase_timer <= 0.0:
					phase = Phase.CLAW_BEAT2_YEL
					phase_timer = 0.72
					TelegraphBus.play_warn_sfx(TelegraphBus.SEM_YEL, 0.98, 0.0)

			Phase.CLAW_BEAT2_YEL:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					_fire_magma_parry_core()
					vent_open_timer = maxf(vent_open_timer, 3.0)
					_recover_is_cleave = false
					phase = Phase.RECOVER
					phase_timer = 0.45

			Phase.MAGMA_WAVE_WINDUP:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					_launch_rolling_magma_wave()
					_recover_is_cleave = false
					phase = Phase.RECOVER
					phase_timer = 0.42

			Phase.SLAG_ROLLERS:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					_spawn_slag_rollers()
					phase = Phase.IDLE_MARCH
					phase_timer = 1.2

			Phase.RECOVER:
				velocity.x = move_toward(velocity.x, 0.0, 850.0 * delta)
				phase_timer -= delta
				if phase_timer <= 0.0:
					phase = Phase.IDLE_MARCH
					phase_timer = 1.0

		_sync_surtr_sprite(delta)

	func _sync_surtr_sprite(delta: float) -> void:
		if not boss_sprite_active():
			return
		var clip: StringName = &"idle"
		var spd := 1.0
		var rev := false
		match phase:
			Phase.IDLE_MARCH:
				if absf(velocity.x) > 12.0:
					clip = &"walk"
					spd = clampf(absf(velocity.x) / 100.0, 0.72, 1.45)
					rev = (velocity.x * facing) < 0.0
			Phase.SIG_BEAT1_FOUNTAIN:
				clip = &"attack"
			Phase.SIG_BEAT_GAP, Phase.SIG_BEAT2_CLEAVE:
				clip = &"cleave_windup"
			Phase.CLAW_BEAT1_PUR, Phase.CLAW_BEAT_GAP, Phase.CLAW_BEAT2_YEL, Phase.MAGMA_WAVE_WINDUP, Phase.SLAG_ROLLERS:
				clip = &"claw_sweep"
			Phase.RECOVER:
				clip = &"attack" if (_recover_is_cleave and phase_timer > 0.36) else &"recover"
		play_boss_clip(clip, false, spd, rev)
		if clip == &"walk" and delta > 0.0 and is_instance_valid(_boss_sprite):
			var wf := _boss_sprite.frame
			if wf != _last_walk_step and (wf == 1 or wf == 8):
				VfxManager.spawn_sparks(global_position + Vector2(facing * 26.0, -4.0), Color(1.0, 0.56, 0.18, 0.65), 4, 0.55)
				GameManager.request_shake(1.8, 0.04)
			_last_walk_step = wf

	func _pick_next_move() -> void:
		_cycle_idx += 1
		if _cycle_idx % 4 == 1:
			_start_sig_two_beat()
		elif _cycle_idx % 4 == 2:
			phase = Phase.CLAW_BEAT1_PUR
			phase_timer = 0.86
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_PUR, 0.96, 0.0)
		elif _cycle_idx % 4 == 3:
			phase = Phase.MAGMA_WAVE_WINDUP
			phase_timer = 0.80
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_RED, 1.0, -1.0)
		else:
			phase = Phase.SLAG_ROLLERS
			phase_timer = 0.76
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_BLU, 1.0, -1.5)

	func _start_sig_two_beat() -> void:
		phase = Phase.SIG_BEAT1_FOUNTAIN
		phase_timer = 0.85
		TelegraphBus.play_warn_sfx(TelegraphBus.SEM_BLU, 0.95, 0.0)

	func _erupt_lava_fountains() -> void:
		var canvas := VfxManager.get_canvas()
		if canvas == null or not is_instance_valid(target_player):
			return
		var bx := target_player.global_position.x
		for i in range(4):
			var strike := BossTitanMech.BossArtilleryStrike.new()
			strike.global_position = Vector2(clampf(bx + float(i - 1.5) * 165.0, arena_min_x + 55.0, arena_max_x - 55.0), floor_y)
			strike.player_ref = target_player
			strike.damage = 38.0 * atk_mult
			strike.setup_delay(float(i) * 0.10)
			canvas.add_child(strike)

	func _execute_guillotine_cleave() -> void:
		global_position.x = clampf(global_position.x + facing * 135.0, arena_min_x + 90.0, arena_max_x - 90.0)
		var cleave_pos := global_position + Vector2(facing * 125.0, 0.0)
		var vfx_c := VfxManager.get_canvas()
		AudioSynth.play_sfx("ult_boom", 0.86, 0.95, 0.5)
		GameManager.request_shake(19.0, 0.30)
		VfxManager.spawn_pixelfx("skill_ground_slam", cleave_pos, 2.9)
		VfxManager.spawn_pixelfx("barrel_boom", cleave_pos + Vector2(0, -40), 2.4)
		VfxManager.spawn_pixelfx("fx_holy_judgment", cleave_pos, 2.8, false, 0.0, Color(1.45, 0.55, 0.18, 1.0))
		BossTitanMech.TitanMissileExplosionVfx.spawn(vfx_c, cleave_pos, 1.15)
		EnemyBulletVfx.BossRadialWaveVfx.spawn(vfx_c, cleave_pos, "red", 290.0, 0.48, true)
		for ba in [-0.24, 0.0, 0.24]:
			EnemyBulletVfx.BossEnergyBoltNode.spawn(vfx_c, cleave_pos + Vector2(0, -34), Vector2(facing, 0.0).rotated(float(ba)) * 600.0, 38.0 * atk_mult, "red", target_player, "PLASMA", 56.0)
		if is_instance_valid(target_player):
			var p := target_player.global_position
			var reach_c := 340.0 * absf(scale.x)
			var min_c := minf(global_position.x, global_position.x + facing * reach_c)
			var max_c := maxf(global_position.x, global_position.x + facing * reach_c)
			if p.x >= min_c and p.x <= max_c and absf(p.y - floor_y) <= 95.0:
				target_player.take_damage(62.0 * atk_mult, Vector2(facing * 420.0, -280.0))

	func _execute_molten_claw_grab() -> void:
		var claw_c := to_global(Vector2(facing * 115.0, -86.0))
		var vfx_c := VfxManager.get_canvas()
		AudioSynth.play_sfx("parry_clash", 0.72, 0.80, 0.0)
		VfxManager.spawn_pixelfx("chain_zap", claw_c, 2.4)
		VfxManager.spawn_pixelfx("fx_enemy_slash", claw_c, 2.6, facing < 0.0, 0.0, Color(1.25, 0.35, 1.45, 1.0))
		EnemyBulletVfx.BossRadialWaveVfx.spawn(vfx_c, claw_c, "purple", 185.0, 0.38)
		if is_instance_valid(target_player):
			var p_c := target_player.global_position + Vector2(0, -48)
			if p_c.distance_to(claw_c) <= 105.0 * absf(scale.x) * 0.88:
				target_player.take_damage(54.0 * atk_mult, Vector2(facing * 380.0, -260.0), true)

	func _fire_magma_parry_core() -> void:
		if get_parent() == null:
			return
		var muzzle := global_position + Vector2(facing * 56.0, -124.0)
		var aim := Vector2(facing, 0.0)
		if is_instance_valid(target_player):
			aim = ((target_player.global_position + Vector2(0, -48)) - muzzle).normalized()
		AudioSynth.play_sfx("heavy_laser", 1.15, 1.25, -1.0)
		var orb := ParryOrbNode.new()
		orb.global_position = muzzle
		orb.visual_style = "ORB"
		orb.speed = 640.0
		orb.velocity_vec = aim * orb.speed
		orb.player_damage = 48.0 * atk_mult
		orb.reflect_damage = 230
		orb.reflect_stance_damage = 175.0
		orb.source_boss = self
		orb.target_player = target_player
		get_parent().add_child(orb)

	func _launch_rolling_magma_wave() -> void:
		_wave_active = true
		_wave_dir = facing
		_wave_x = global_position.x + facing * 64.0
		_wave_hit_done = false
		BossTitanMech.TitanMissileExplosionVfx.spawn(VfxManager.get_canvas(), Vector2(_wave_x, floor_y), 0.78)
		AudioSynth.play_sfx("explode", 0.85, 0.95, 0.0)
		GameManager.request_shake(13.0, 0.22)

	func _spawn_slag_rollers() -> void:
		if get_parent() == null:
			return
		AudioSynth.play_sfx("missile_launch", 0.90, 1.0, -1.5)
		VfxManager.spawn_pixelfx("barrel_boom", global_position + Vector2(0, -60), 2.1)
		if is_p2:
			var vfx_c := VfxManager.get_canvas()
			for ea in [-0.45, 0.0, 0.45]:
				EnemyBulletVfx.BossEnergyBoltNode.spawn(vfx_c, global_position + Vector2(0, -90), Vector2(facing, -0.35).normalized().rotated(float(ea)) * 560.0, 34.0 * atk_mult, "red", target_player, "PLASMA", 50.0)
		for dir_s in [-1.0, 1.0]:
			var r := MoltenSlagRoller.new()
			r.global_position = Vector2(global_position.x + dir_s * 54.0, floor_y - 22.0)
			r.dir_x = dir_s
			r.damage = 36.0 * atk_mult
			r.target_player = target_player
			get_parent().add_child(r)

	func _on_boss_defeated() -> void:
		remove_from_group("enemies")
		collision_layer = 0
		if is_instance_valid(cryo_vent):
			cryo_vent.queue_free()
		_emit_hud(false)
		GameManager.boss_mechanic_updated.emit("", Color.WHITE, -1.0)
		GameManager.register_kill(true)
		GameManager.award_run_chips(120)
		VfxManager.spawn_pixelfx("barrel_boom", global_position + Vector2(0, -90), 4.0)
		VfxManager.spawn_pixelfx("plasma_boom", global_position + Vector2(0, -150), 3.8)
		AudioSynth.play_sfx("ult_boom", 0.76, 0.86, 1.0)
		GameManager.request_shake(28.0, 0.7)
		boss_defeated.emit()
		queue_free()

	func _emit_hud(vis: bool) -> void:
		if vis:
			sync_boss_hud_meta()
		var title := "SURTR-08 炼狱熔炉巨神 [P2 诸神黄昏]" if is_p2 else "SURTR-08 炼狱熔炉巨神 // 四臂黑曜炎魔"
		GameManager.boss_status_updated.emit(vis, title, maxi(0, hp), max_hp, stance, max_stance, stance_broken_timer > 0.0)
		if not vis:
			return
		if _thorns_active_t > 0.0 or _thorns_grace_t > 0.0:
			GameManager.boss_mechanic_updated.emit("🔥 赤热熔甲激活：击碎液冷柱 / 背部散热阀 / 弹反黄球触发热冲击破甲!", TelegraphBus.COL_GRN, clampf(_thorns_active_t / 6.0, 0.1, 1.0))
		elif vent_open_timer > 0.0:
			GameManager.boss_mechanic_updated.emit("❄ 背部液氮散热阀弹出 (2.0x 暴击弱点) · 速集火引爆热冲击!", Color(0.25, 0.98, 1.0), vent_open_timer / 3.4)
		else:
			GameManager.boss_mechanic_updated.emit("🌡 熔炉热量积蓄：%d / 18" % _heat_hits, Color(1.0, 0.52, 0.16), float(_heat_hits) / 18.0)

	func _draw() -> void:
		if hp <= 0:
			return
		var f := facing
		var kneel := 38.0 if stance_broken_timer > 0.0 else sin(_anim_t * 3.6) * 3.0
		var lava := Color(1.0, 0.44, 0.10)
		var obsidian := Color(0.11, 0.09, 0.13)

		# 0. 四层卷曲熔岩浪实体绘制 + 浪头金色辉光球与余烬
		if _wave_active:
			begin_world_draw()
			var wx_l := _wave_x
			var gy := floor_y
			var w_outer := PackedVector2Array([Vector2(wx_l - _wave_dir * 68.0, gy), Vector2(wx_l - _wave_dir * 26.0, gy - 54.0), Vector2(wx_l + _wave_dir * 16.0, gy - 76.0), Vector2(wx_l + _wave_dir * 42.0, gy - 44.0), Vector2(wx_l + _wave_dir * 52.0, gy)])
			draw_colored_polygon(w_outer, Color(0.42, 0.08, 0.04, 0.94))
			var w_mid := PackedVector2Array([Vector2(wx_l - _wave_dir * 52.0, gy), Vector2(wx_l - _wave_dir * 14.0, gy - 46.0), Vector2(wx_l + _wave_dir * 18.0, gy - 66.0), Vector2(wx_l + _wave_dir * 40.0, gy - 28.0), Vector2(wx_l + _wave_dir * 44.0, gy)])
			draw_colored_polygon(w_mid, lava)
			var w_core := PackedVector2Array([Vector2(wx_l - _wave_dir * 34.0, gy), Vector2(wx_l + _wave_dir * 8.0, gy - 50.0), Vector2(wx_l + _wave_dir * 32.0, gy)])
			draw_colored_polygon(w_core, Color(1.0, 0.78, 0.22, 0.94))
			draw_polyline(PackedVector2Array([Vector2(wx_l - _wave_dir * 22.0, gy - 48.0), Vector2(wx_l + _wave_dir * 16.0, gy - 74.0), Vector2(wx_l + _wave_dir * 40.0, gy - 42.0)]), Color(1.0, 0.98, 0.86, 0.95), 3.6, true)
			EnemyBulletVfx.draw_orb(self, Vector2(wx_l + _wave_dir * 20.0, gy - 66.0), "gold", 18.0, Vector2(_wave_dir, 0.0), _anim_t, 0.92, true)
			for ei in range(4):
				var eu := fposmod(_anim_t * 1.8 + float(ei) * 0.25, 1.0)
				draw_circle(Vector2(wx_l - _wave_dir * (18.0 + eu * 56.0), gy - 24.0 - eu * 48.0), 2.5, Color(1.0, 0.82, 0.28, 0.85 * (1.0 - eu)))
			end_world_draw()

		if not boss_sprite_active():
			# 2. 巨神重型熔岩柱双腿
			for s in [-1.0, 1.0]:
				draw_rect(Rect2(s * 28.0 - 18.0, -76.0 + kneel * 0.5, 36.0, 76.0 - kneel * 0.5), obsidian, true)
				draw_line(Vector2(s * 28.0, -70.0 + kneel * 0.5), Vector2(s * 28.0, -10.0), lava, 3.2)

			# 3. 四臂黑曜恶魔宽阔胸甲 + 三角熔火王冠!
			var chest := PackedVector2Array([
				Vector2(-64.0, -184.0 + kneel),
				Vector2(64.0, -184.0 + kneel),
				Vector2(44.0, -74.0 + kneel),
				Vector2(-44.0, -74.0 + kneel),
			])
			draw_colored_polygon(chest, obsidian)
			draw_polyline(CyberUiTheme.close_poly(chest), lava if _thorns_active_t <= 0.0 else TelegraphBus.COL_YEL, 3.2, true)
			# 恶魔三角烈焰王冠头颅
			var hc := Vector2(0.0, -206.0 + kneel)
			draw_rect(Rect2(hc.x - 22.0, hc.y - 16.0, 44.0, 32.0), obsidian, true)
			for horn_x in [-24.0, 0.0, 24.0]:
				var h_h := 36.0 if horn_x == 0.0 else 26.0
				draw_colored_polygon(PackedVector2Array([
					hc + Vector2(horn_x - 8.0, -16.0),
					hc + Vector2(horn_x, -16.0 - h_h),
					hc + Vector2(horn_x + 8.0, -16.0),
				]), lava)
			draw_rect(Rect2(hc.x + f * 4.0 - 11.0, hc.y - 4.0, 22.0, 6.0), TelegraphBus.COL_YEL, true)

			# 4. 下方副臂液压熔铁巨钳 + 上方主臂 165px 炽白符文大剑!
			var lower_hand := Vector2(f * 74.0, -96.0 + kneel)
			draw_line(Vector2(f * 36.0, -116.0 + kneel), lower_hand, Color(0.22, 0.16, 0.18), 11.0)
			draw_circle(lower_hand, 13.0, TelegraphBus.COL_PUR if phase == Phase.CLAW_BEAT1_PUR else lava)

			var sword_base := Vector2(f * 42.0, -166.0 + kneel)
			var sword_ang := (-f * 1.15) if phase == Phase.SIG_BEAT2_CLEAVE else (f * 0.42)
			var sword_tip := sword_base + Vector2(f * 155.0, -45.0).rotated(sword_ang * 0.45)
			draw_line(sword_base, sword_tip, lava, 16.0, true)
			draw_line(sword_base, sword_tip, Color(1.0, 0.94, 0.72), 6.5, true)

		# 5. 1:1 真实危险区框
		if phase == Phase.SIG_BEAT2_CLEAVE:
			var rx := 0.0 if f > 0.0 else -340.0
			var cprog := clampf(1.0 - phase_timer / 0.78, 0.0, 1.0)
			TelegraphBus.draw_aoe_box(self, Rect2(rx, -92.0, 340.0, 96.0), cprog, TelegraphBus.SEM_RED, _anim_t)
			EnemyBulletVfx.draw_charge_orb(self, Vector2(f * 84.0, -184.0), "red", 34.0, cprog, _anim_t)
		elif phase == Phase.CLAW_BEAT1_PUR:
			var rx := 10.0 if f > 0.0 else -220.0
			TelegraphBus.draw_aoe_box(self, Rect2(rx, -155.0, 210.0, 140.0), 1.0 - phase_timer / 0.86, TelegraphBus.SEM_PUR, _anim_t)
		elif phase == Phase.MAGMA_WAVE_WINDUP:
			TelegraphBus.draw_corridor(self, Vector2(f * 48.0, -36.0), Vector2(f, 0.0), 680.0, 36.0, 1.0 - phase_timer / 0.80, TelegraphBus.SEM_RED)

# ==============================================================================
# B08 (S25): 「OUROBOROS-Ω 衔尾蛇神明核心」 —— 终章双机械巨蛇神明 × 终焉三拍异色交响!
# ==============================================================================
class BossOuroborosPrime extends EnemyBase:
	signal boss_defeated

	enum Phase {
		IDLE_SOVEREIGN,
		# B08-SIG 终焉三拍 [1:BLU 半场火海 ➔ 2:PUR 虚空锁链 ➔ 3:YEL 终焉奇点弹反!]
		SIG_BEAT1_HALF_SEA,
		SIG_GAP_1_2,
		SIG_BEAT2_VOID_CHAIN,
		SIG_GAP_2_3,
		SIG_BEAT3_SINGULARITY,
		# B08-A01-NEW 双蛇内外环交替斩
		RING_INNER_RED,
		RING_OUTER_RED,
		# B08-A02 ~ A05
		CHECKER_LIGHTNING,
		PINCER_GRAB_PUR,
		SERPENT_BONK_STUN,
		MIRROR_BOUNCE_YEL,
		OUROBOROS_REGEN_GRN,
		RECOVER
	}

	var floor_y: float = 620.0

	var phase: Phase = Phase.IDLE_SOVEREIGN
	var phase_timer: float = 1.35
	var is_p2: bool = false
	var _cycle_idx: int = 0
	var _anim_t: float = 0.0

	# 双蛇首独立破坏部件：击碎永久废除对应自适应拒远/拒近相位!
	var cyan_serpent_part: BossTitanMech.BossWeaponPart = null
	var crimson_serpent_part: BossTitanMech.BossWeaponPart = null
	var cyan_serpent_alive: bool = true
	var crimson_serpent_alive: bool = true

	# 反套路 #4：衔尾蛇自适应双相位协议 (0=无, 1=苍雷拒远相位[近战1.3x易伤], 2=绯焰拒近相位[远程1.3x易伤])
	var adaptive_phase: int = 0
	var _ranged_dmg_acc: int = 0
	var _melee_dmg_acc: int = 0
	var _last_attacker_char_id: String = ""

	var _scorched_right_half: bool = false
	var _locked_chain_pos: Vector2 = Vector2.ZERO
	var _phase_shatter_icd: float = 0.0

	# 外环雷留出 0.88s 贴近时间；交错轰炸第二波为 0.62s，列间保留安全带。
	const RING_OUTER_WARNING: float = 0.88
	const CHECKER_LEAD_TIME: float = 0.82
	const CHECKER_SECOND_WAVE_DELAY: float = 0.62
	const CHECKER_FALL_TIME: float = 0.90
	const CHECKER_HIT_RADIUS: float = 74.0

	func _ready() -> void:
		super._ready()
		max_hp = 4500
		apply_boss_big_config("B08")
		is_elite = true
		is_boss = true
		uses_gravity = false
		collision_mask = 0
		has_stance_bar = true
		max_stance = 320.0
		stance = max_stance
		floor_y = global_position.y
		global_position.y = floor_y - 148.0

		if not _bounds_init:
			arena_min_x = global_position.x - 860.0
			arena_max_x = global_position.x + 260.0

		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(114.0, 186.0)
		col.shape = rect
		col.position = Vector2(0.0, -93.0)
		add_child(col)

		if not setup_boss_sprite("res://assets/sprites/boss/S25_OUROBOROS-Ω_衔尾蛇神明核心_frames.tres", -103.3):
			var vis := Node2D.new()
			add_child(vis)
			sprite_node = vis

		cyan_serpent_part = BossTitanMech.BossWeaponPart.new()
		cyan_serpent_part.hide_bar_when_full = boss_sprite_active()
		cyan_serpent_part.setup("苍雷蛇首", null, 350, Vector2(-138.0, -112.0), Vector2(90.0, 84.0))
		cyan_serpent_part.bar_color = Color(0.10, 0.95, 1.0)
		cyan_serpent_part.part_destroyed.connect(_on_cyan_serpent_destroyed)
		add_child(cyan_serpent_part)

		crimson_serpent_part = BossTitanMech.BossWeaponPart.new()
		crimson_serpent_part.hide_bar_when_full = boss_sprite_active()
		crimson_serpent_part.setup("绯焰蛇首", null, 350, Vector2(138.0, -112.0), Vector2(90.0, 84.0))
		crimson_serpent_part.bar_color = Color(1.0, 0.22, 0.56)
		crimson_serpent_part.part_destroyed.connect(_on_crimson_serpent_destroyed)
		add_child(crimson_serpent_part)

		_emit_hud(true)

	## 响应 A06 场地「极性逆转塔」或黄球弹反：直接震碎自适应相位护盾并打断再生（无僵直）
	func on_polarity_pillar_triggered(_mode: String) -> void:
		if _phase_shatter_icd > 0.0:
			return
		_shatter_adaptive_phase("⚡ 极性逆转塔轰击")
		if phase == Phase.OUROBOROS_REGEN_GRN:
			phase = Phase.IDLE_SOVEREIGN
			phase_timer = 0.20

	func on_parry_orb_reflected_hit(_hit_node: Node2D, _orb: ParryOrbNode) -> void:
		_shatter_adaptive_phase("★ 黄核弹反破相")

	func _shatter_adaptive_phase(_reason: String) -> void:
		if _phase_shatter_icd > 0.0:
			return
		_phase_shatter_icd = 0.8
		var vfx_c := VfxManager.get_canvas()
		if adaptive_phase == 0 and phase != Phase.OUROBOROS_REGEN_GRN:
			stance = maxf(0.0, stance - 95.0)
			if stance <= 0.0:
				_on_stance_broken()
			return
		adaptive_phase = 0
		_ranged_dmg_acc = 0
		_melee_dmg_acc = 0
		AudioSynth.play_sfx("stance_break", 1.12, 1.22, 0.5)
		GameManager.request_shake(14.0, 0.22)
		VfxManager.spawn_pixelfx("emp_nova", global_position + Vector2(0, -96), 2.8)
		EnemyBulletVfx.BossRadialWaveVfx.spawn(vfx_c, global_position + Vector2(0, -96), "cyan", 240.0, 0.42)
		stance = maxf(0.0, stance - 125.0)
		if stance <= 0.0:
			_on_stance_broken()

	func take_damage(amount: int, knockback: Vector2, is_crit: bool = false, hit_stun: float = 0.05, stance_dmg: float = 14.0, bypass_frontal_shield: bool = false, source_x: float = -99999.0) -> void:
		if hp <= 0:
			return
		if boss_bar_invuln_timer > 0.0:
			super.take_damage(amount, knockback, is_crit, hit_stun, stance_dmg, bypass_frontal_shield, source_x)
			return
		var cur_char := "ryan"
		var is_melee_hit := true
		if is_instance_valid(target_player):
			cur_char = target_player.char_id
			is_melee_hit = (cur_char == "ryan") or (absf(target_player.global_position.x - global_position.x) < 175.0)

		# Tab 双角色瞬切合击破相奖赏：切换角色命中自适应护盾立即触发 PHASE SHATTER!
		if adaptive_phase != 0 and _last_attacker_char_id != "" and cur_char != _last_attacker_char_id:
			_last_attacker_char_id = cur_char
			_shatter_adaptive_phase("⚡ 双角协力瞬切破相!")
			super.take_damage(int(float(amount) * 1.45), Vector2.ZERO, true, hit_stun, stance_dmg * 1.5, true, source_x)
			return
		_last_attacker_char_id = cur_char

		var adj_amt := amount
		var adj_stance := stance_dmg
		var adj_crit := is_crit

		if adaptive_phase == 1 and not bypass_frontal_shield and stance_broken_timer <= 0.0:
			# 苍雷拒远相位：远程减至 35%，近战 1.30x 易伤!
			if not is_melee_hit:
				adj_amt = maxi(1, int(roundf(float(amount) * 0.35)))
				adj_stance *= 0.4
			else:
				adj_amt = int(roundf(float(amount) * 1.30))
				adj_crit = true
		elif adaptive_phase == 2 and not bypass_frontal_shield and stance_broken_timer <= 0.0:
			# 绯焰拒近相位：近战减至 35%，远程 1.30x 易伤!
			if is_melee_hit:
				adj_amt = maxi(1, int(roundf(float(amount) * 0.35)))
				adj_stance *= 0.4
			else:
				adj_amt = int(roundf(float(amount) * 1.30))
				adj_crit = true
		elif adaptive_phase == 0 and stance_broken_timer <= 0.0:
			if is_melee_hit:
				_melee_dmg_acc += amount
				if _melee_dmg_acc >= 520 and crimson_serpent_alive:
					adaptive_phase = 2
					_melee_dmg_acc = 0
					TelegraphBus.play_warn_sfx(TelegraphBus.SEM_GRN, 1.08, -0.5)
			else:
				_ranged_dmg_acc += amount
				if _ranged_dmg_acc >= 520 and cyan_serpent_alive:
					adaptive_phase = 1
					_ranged_dmg_acc = 0
					TelegraphBus.play_warn_sfx(TelegraphBus.SEM_GRN, 1.02, -0.5)

		if phase == Phase.SERPENT_BONK_STUN:
			adj_amt = int(roundf(float(adj_amt) * 1.4))
			adj_crit = true

		super.take_damage(adj_amt, Vector2.ZERO, adj_crit, hit_stun, adj_stance, true, source_x)

	func _physics_process(delta: float) -> void:
		if _phase_shatter_icd > 0.0:
			_phase_shatter_icd -= delta
		if not _bounds_init and global_position.x > 10.0:
			arena_min_x = global_position.x - 860.0
			arena_max_x = global_position.x + 260.0
			_bounds_init = true

		# 动态更新双机械龙首空间游动锚点!
		if is_instance_valid(cyan_serpent_part):
			cyan_serpent_part.position = _get_serpent_head_local(-1.0)
		if is_instance_valid(crimson_serpent_part):
			crimson_serpent_part.position = _get_serpent_head_local(1.0)

		super._physics_process(delta)
		if hp > 0:
			_emit_hud(true)

	func _get_serpent_head_local(side: float) -> Vector2:
		if phase == Phase.SERPENT_BONK_STUN:
			return Vector2(side * 34.0, -48.0)
		var sway_x := sin(_anim_t * 3.2 + side * 1.4) * 22.0
		var sway_y := cos(_anim_t * 2.6 + side) * 20.0
		return Vector2(side * 142.0 + sway_x, -106.0 + sway_y)

	func _ai_tick(delta: float) -> void:
		_anim_t += delta
		if not is_p2 and hp <= int(max_hp * 0.55):
			is_p2 = true
			AudioSynth.set_boss_bgm(true, 1.15)
			AudioSynth.play_sfx("ult_trigger", 0.82, 0.92, 1.0)
			GameManager.request_shake(22.0, 0.45)
			_start_three_beat_finale()
			return

		var hover_y := floor_y - 148.0 + sin(_anim_t * 2.2) * 14.0
		velocity.y = (hover_y - global_position.y) * 4.2

		match phase:
			Phase.IDLE_SOVEREIGN:
				var mid_x := (arena_min_x + arena_max_x) * 0.5 + sin(_anim_t * 0.95) * 160.0
				velocity.x = lerp(velocity.x, clampf((mid_x - global_position.x) * 2.2, -200.0, 200.0), 4.0 * delta)
				phase_timer -= delta
				if phase_timer <= 0.0:
					_pick_next_move()

			# --- 终焉三拍 [1:BLU ➔ 2:PUR ➔ 3:YEL] ---
			Phase.SIG_BEAT1_HALF_SEA:
				var mid_x := (arena_min_x + arena_max_x) * 0.5
				velocity.x = (mid_x - global_position.x) * 3.5
				phase_timer -= delta
				if phase_timer <= 0.0:
					_detonate_half_arena_sea()
					phase = Phase.SIG_GAP_1_2
					phase_timer = 0.55

			Phase.SIG_GAP_1_2:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					_locked_chain_pos = target_player.global_position + Vector2(0, -44) if is_instance_valid(target_player) else Vector2(global_position.x, floor_y - 44)
					phase = Phase.SIG_BEAT2_VOID_CHAIN
					phase_timer = 0.74
					TelegraphBus.play_warn_sfx(TelegraphBus.SEM_PUR, 0.98, 0.0)

			Phase.SIG_BEAT2_VOID_CHAIN:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					_snap_void_chain_grab()
					phase = Phase.SIG_GAP_2_3
					phase_timer = 0.65

			Phase.SIG_GAP_2_3:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					phase = Phase.SIG_BEAT3_SINGULARITY
					phase_timer = 0.80
					TelegraphBus.play_warn_sfx(TelegraphBus.SEM_YEL, 0.94, 0.5)

			Phase.SIG_BEAT3_SINGULARITY:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					_launch_singularity_parry_orb()
					phase = Phase.RECOVER
					phase_timer = 0.50

			# --- B08-A01-NEW 双蛇内外环交替斩 ---
			Phase.RING_INNER_RED:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					_strike_inner_ring()
					phase = Phase.RING_OUTER_RED
					phase_timer = RING_OUTER_WARNING
					TelegraphBus.play_warn_sfx(TelegraphBus.SEM_RED, 1.08, -0.5)

			Phase.RING_OUTER_RED:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					_strike_outer_ring()
					phase = Phase.RECOVER
					phase_timer = 0.46

			Phase.CHECKER_LIGHTNING:
				velocity.x *= 0.8
				phase_timer -= delta
				if phase_timer <= 0.0:
					_spawn_checker_lightning()
					phase = Phase.RECOVER
					phase_timer = 0.46

			Phase.PINCER_GRAB_PUR:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					var hit := _execute_twin_pincer_grab()
					if not hit:
						# 闪避双蛇钳咬 -> 短暂回势 0.45s
						phase = Phase.SERPENT_BONK_STUN
						phase_timer = 0.45
						AudioSynth.play_sfx("shield_clang", 0.78, 0.86, 0.0)
					else:
						phase = Phase.IDLE_SOVEREIGN
						phase_timer = 1.2

			Phase.SERPENT_BONK_STUN:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					phase = Phase.IDLE_SOVEREIGN
					phase_timer = 1.0

			Phase.MIRROR_BOUNCE_YEL:
				velocity.x *= 0.85
				phase_timer -= delta
				if phase_timer <= 0.0:
					_fire_mirror_bounce_orb()
					phase = Phase.IDLE_SOVEREIGN
					phase_timer = 1.3

			Phase.OUROBOROS_REGEN_GRN:
				velocity.x = 0.0
				phase_timer -= delta
				stance = minf(max_stance, stance + 25.0 * delta)
				if phase_timer <= 0.0:
					heal_boss_in_current_bar(180)
					AudioSynth.play_sfx("powerup", 0.85, 0.95, 0.0)
					phase = Phase.IDLE_SOVEREIGN
					phase_timer = 1.2

			Phase.RECOVER:
				velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
				phase_timer -= delta
				if phase_timer <= 0.0:
					phase = Phase.IDLE_SOVEREIGN
					phase_timer = 1.05

		_sync_ouroboros_sprite()

	func _sync_ouroboros_sprite() -> void:
		if not boss_sprite_active():
			return
		var clip: StringName = &"idle"
		match phase:
			Phase.SIG_BEAT1_HALF_SEA, Phase.SIG_GAP_2_3, Phase.SIG_BEAT3_SINGULARITY, Phase.MIRROR_BOUNCE_YEL:
				clip = &"attack"
			Phase.SIG_BEAT2_VOID_CHAIN, Phase.RING_INNER_RED, Phase.RING_OUTER_RED, Phase.CHECKER_LIGHTNING, Phase.PINCER_GRAB_PUR:
				clip = &"serpent_strike"
			Phase.RECOVER:
				clip = &"genesis_release" if phase_timer > 0.28 else &"recover"
		play_boss_clip(clip, phase == Phase.SERPENT_BONK_STUN)

	func _pick_next_move() -> void:
		_cycle_idx += 1
		if _cycle_idx % 5 == 0:
			_start_three_beat_finale()
		elif is_p2 and (_cycle_idx % 6 == 3):
			phase = Phase.OUROBOROS_REGEN_GRN
			phase_timer = 3.2
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_GRN, 0.96, 0.0)
		elif _cycle_idx % 4 == 1:
			phase = Phase.MIRROR_BOUNCE_YEL
			phase_timer = 0.75
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_YEL, 1.0, -0.5)
		elif _cycle_idx % 4 == 2:
			phase = Phase.RING_INNER_RED
			phase_timer = 0.78
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_RED, 0.98, -0.5)
		elif _cycle_idx % 4 == 3:
			phase = Phase.PINCER_GRAB_PUR
			phase_timer = 0.86
			_locked_chain_pos = target_player.global_position + Vector2(0, -44) if is_instance_valid(target_player) else Vector2(global_position.x, floor_y - 44)
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_PUR, 1.0, -0.5)
		else:
			phase = Phase.CHECKER_LIGHTNING
			phase_timer = CHECKER_LEAD_TIME
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_BLU, 1.0, -1.0)

	func _start_three_beat_finale() -> void:
		var mid_x := (arena_min_x + arena_max_x) * 0.5
		_scorched_right_half = is_instance_valid(target_player) and (target_player.global_position.x >= mid_x)
		phase = Phase.SIG_BEAT1_HALF_SEA
		phase_timer = 0.90
		TelegraphBus.play_warn_sfx(TelegraphBus.SEM_BLU, 0.92, 0.5)

	func is_boss_downtime_phase() -> bool:
		return phase in [Phase.IDLE_SOVEREIGN, Phase.RECOVER, Phase.SIG_GAP_1_2, Phase.SIG_GAP_2_3]

	func _detonate_half_arena_sea() -> void:
		var mid_x := (arena_min_x + arena_max_x) * 0.5
		var s_min := mid_x if _scorched_right_half else arena_min_x
		var s_max := arena_max_x if _scorched_right_half else mid_x
		var vfx_c := VfxManager.get_canvas()
		AudioSynth.play_sfx("ult_boom", 0.92, 1.0, 0.5)
		GameManager.request_shake(17.0, 0.28)
		for i in range(4):
			var fx_x := lerpf(s_min + 70.0, s_max - 70.0, float(i) / 3.0)
			BossTitanMech.TitanMissileExplosionVfx.spawn(vfx_c, Vector2(fx_x, floor_y), 0.92)
			VfxManager.spawn_pixelfx("skill_rising_pillar", Vector2(fx_x, floor_y), 2.2)
		if is_instance_valid(target_player):
			var p := target_player.global_position
			if p.x >= s_min and p.x <= s_max and p.y > floor_y - 115.0:
				target_player.take_damage(62.0 * atk_mult, Vector2(0.0, -290.0))

	func _snap_void_chain_grab() -> void:
		var vfx_c := VfxManager.get_canvas()
		AudioSynth.play_sfx("parry_clash", 0.72, 0.80, 0.5)
		VfxManager.spawn_pixelfx("chain_zap", _locked_chain_pos, 2.8)
		VfxManager.spawn_sparks(_locked_chain_pos, TelegraphBus.COL_PUR, 24, 1.5, true)
		VfxManager.spawn_beam_pixelfx("fx_chain_arc_beam", to_global(_get_serpent_head_local(-1.0)), _locked_chain_pos, 1.15, Color(1.25, 0.40, 1.55, 1.0))
		VfxManager.spawn_beam_pixelfx("fx_chain_arc_beam", to_global(_get_serpent_head_local(1.0)), _locked_chain_pos, 1.15, Color(1.25, 0.40, 1.55, 1.0))
		EnemyBulletVfx.BossRadialWaveVfx.spawn(vfx_c, _locked_chain_pos, "purple", 180.0, 0.38)
		if is_instance_valid(target_player):
			var p_c := target_player.global_position + Vector2(0, -46)
			if p_c.distance_to(_locked_chain_pos) <= 92.0:
				target_player.take_damage(56.0 * atk_mult, Vector2(0.0, -260.0), true)

	func _launch_singularity_parry_orb() -> void:
		if get_parent() == null:
			return
		var muzzle := global_position + Vector2(0.0, -96.0)
		var aim := Vector2.DOWN
		if is_instance_valid(target_player):
			aim = ((target_player.global_position + Vector2(0, -48)) - muzzle).normalized()
		AudioSynth.play_sfx("ult_trigger", 1.15, 1.25, 0.5)
		EnemyBulletVfx.BossRadialWaveVfx.spawn(VfxManager.get_canvas(), muzzle, "pink", 220.0, 0.42)
		var orb := ParryOrbNode.new()
		orb.global_position = muzzle
		orb.visual_style = "SINGULARITY"
		orb.speed = 590.0
		orb.velocity_vec = aim * orb.speed
		orb.player_damage = 72.0 * atk_mult
		orb.reflect_damage = 350
		orb.reflect_stance_damage = 9999.0
		orb.instant_break_on_hit = true
		orb.source_boss = self
		orb.target_player = target_player
		get_parent().add_child(orb)

	func _strike_inner_ring() -> void:
		var vfx_c := VfxManager.get_canvas()
		AudioSynth.play_sfx("explode", 0.90, 1.0, 0.0)
		GameManager.request_shake(14.0, 0.22)
		VfxManager.spawn_pixelfx("emp_nova", Vector2(global_position.x, floor_y - 48.0), 2.8)
		VfxManager.spawn_pixelfx("skill_emp_dome", Vector2(global_position.x, floor_y), 3.0)
		EnemyBulletVfx.BossRadialWaveVfx.spawn(vfx_c, Vector2(global_position.x, floor_y - 24.0), "red", 235.0, 0.44, true)
		if is_instance_valid(target_player) and absf(target_player.global_position.x - global_position.x) <= 230.0:
			var push := signf(target_player.global_position.x - global_position.x)
			target_player.take_damage(52.0 * atk_mult, Vector2((1.0 if push >= 0.0 else -1.0) * 380.0, -240.0))

	func _strike_outer_ring() -> void:
		var vfx_c := VfxManager.get_canvas()
		AudioSynth.play_sfx("emp_blast", 0.92, 1.02, 0.5)
		GameManager.request_shake(15.0, 0.24)
		for s in [-1.0, 1.0]:
			var pt := Vector2(clampf(global_position.x + float(s) * 360.0, arena_min_x, arena_max_x), floor_y)
			VfxManager.spawn_pixelfx("ult_lightning", pt, 2.3)
			VfxManager.spawn_pixelfx("fx_holy_judgment", pt, 2.5)
			BossTitanMech.TitanMissileExplosionVfx.spawn(vfx_c, pt, 0.92)
			VfxManager.spawn_beam_pixelfx("fx_chain_arc_beam", to_global(_get_serpent_head_local(float(s))), pt, 1.15)
		if is_instance_valid(target_player):
			var d_x := absf(target_player.global_position.x - global_position.x)
			if d_x > 230.0 and d_x <= 540.0:
				var pull := signf(global_position.x - target_player.global_position.x)
				target_player.take_damage(52.0 * atk_mult, Vector2(pull * 340.0, -230.0))

	func _get_checker_strike_x(column: int) -> float:
		var step_w := (arena_max_x - arena_min_x - 140.0) / 4.0
		return arena_min_x + 70.0 + float(column) * step_w

	func _spawn_checker_lightning() -> void:
		var canvas := VfxManager.get_canvas()
		if canvas == null:
			return
		EnemyBulletVfx.BossRadialWaveVfx.spawn(canvas, global_position + Vector2(0, -96), "blue", 210.0, 0.40)
		for s in [-1.0, 1.0]:
			var h_w := to_global(_get_serpent_head_local(float(s)))
			VfxManager.spawn_beam_pixelfx("fx_chain_arc_beam", h_w, h_w + Vector2(float(s) * 80.0, -260.0), 1.0)
		for i in range(5):
			var wave_delay := 0.0 if (i % 2 == 0) else CHECKER_SECOND_WAVE_DELAY
			var strike := BossTitanMech.BossArtilleryStrike.new()
			strike.global_position = Vector2(_get_checker_strike_x(i), floor_y)
			strike.player_ref = target_player
			strike.damage = 46.0 * atk_mult
			strike.setup_delay(wave_delay)
			strike.setup_checker_telegraph(CHECKER_LEAD_TIME, wave_delay, i % 2)
			canvas.add_child(strike)

	func _execute_twin_pincer_grab() -> bool:
		var vfx_c := VfxManager.get_canvas()
		AudioSynth.play_sfx("parry_clash", 0.75, 0.85, 0.5)
		VfxManager.spawn_pixelfx("chain_zap", _locked_chain_pos, 2.5)
		VfxManager.spawn_beam_pixelfx("fx_chain_arc_beam", to_global(_get_serpent_head_local(-1.0)), _locked_chain_pos, 1.15, Color(1.25, 0.40, 1.55, 1.0))
		VfxManager.spawn_beam_pixelfx("fx_chain_arc_beam", to_global(_get_serpent_head_local(1.0)), _locked_chain_pos, 1.15, Color(1.25, 0.40, 1.55, 1.0))
		EnemyBulletVfx.BossRadialWaveVfx.spawn(vfx_c, _locked_chain_pos, "purple", 180.0, 0.38)
		if is_instance_valid(target_player):
			var p_c := target_player.global_position + Vector2(0, -46)
			if p_c.distance_to(_locked_chain_pos) <= 88.0:
				target_player.take_damage(56.0 * atk_mult, Vector2(0.0, -280.0), true)
				return true
		return false

	func _fire_mirror_bounce_orb() -> void:
		if get_parent() == null:
			return
		var muzzle := global_position + Vector2(0.0, -110.0)
		var p_x := target_player.global_position.x if is_instance_valid(target_player) else (arena_min_x + 300.0)
		var mirror_pos := Vector2(clampf((global_position.x + p_x) * 0.5, arena_min_x + 140.0, arena_max_x - 140.0), floor_y - 290.0)
		AudioSynth.play_sfx("heavy_laser", 1.25, 1.35, -1.0)
		var orb := ParryOrbNode.new()
		orb.global_position = muzzle
		orb.mode = ParryOrbNode.OrbMode.MODE_MIRROR_BOUNCE
		orb.mirror_world_pos = mirror_pos
		orb.visual_style = "ORB"
		orb.speed = 650.0
		orb.velocity_vec = (mirror_pos - muzzle).normalized() * orb.speed
		orb.player_damage = 48.0 * atk_mult
		orb.reflect_damage = 225
		orb.reflect_stance_damage = 175.0
		orb.source_boss = self
		orb.target_player = target_player
		get_parent().add_child(orb)

	func _on_cyan_serpent_destroyed() -> void:
		cyan_serpent_alive = false
		if adaptive_phase == 1:
			adaptive_phase = 0
		VfxManager.spawn_pixelfx("emp_nova", global_position + Vector2(-130, -110), 3.0)
		AudioSynth.play_sfx("explode", 0.80, 0.90, 0.5)
		GameManager.request_shake(19.0, 0.34)
		take_damage(260, Vector2.ZERO, true, 0.0, 155.0, true, global_position.x)

	func _on_crimson_serpent_destroyed() -> void:
		crimson_serpent_alive = false
		if adaptive_phase == 2:
			adaptive_phase = 0
		VfxManager.spawn_pixelfx("barrel_boom", global_position + Vector2(130, -110), 3.0)
		AudioSynth.play_sfx("explode", 0.80, 0.90, 0.5)
		GameManager.request_shake(19.0, 0.34)
		take_damage(260, Vector2.ZERO, true, 0.0, 155.0, true, global_position.x)

	func _on_boss_defeated() -> void:
		remove_from_group("enemies")
		collision_layer = 0
		if is_instance_valid(cyan_serpent_part):
			cyan_serpent_part.queue_free()
		if is_instance_valid(crimson_serpent_part):
			crimson_serpent_part.queue_free()
		_emit_hud(false)
		GameManager.boss_mechanic_updated.emit("", Color.WHITE, -1.0)
		BossesTier4.trigger_noir_impact_flash(get_tree(), 0.14)
		GameManager.register_kill(true)
		GameManager.award_run_chips(180)
		VfxManager.spawn_pixelfx("emp_nova", global_position + Vector2(0, -100), 4.4)
		VfxManager.spawn_pixelfx("barrel_boom", global_position + Vector2(-60, -80), 4.0)
		VfxManager.spawn_pixelfx("plasma_boom", global_position + Vector2(60, -120), 4.0)
		AudioSynth.play_sfx("ult_boom", 0.72, 0.82, 1.5)
		GameManager.request_shake(32.0, 0.85)
		boss_defeated.emit()
		queue_free()

	func _emit_hud(vis: bool) -> void:
		if vis:
			sync_boss_hud_meta()
		var title := "OUROBOROS-Ω 衔尾蛇神明核心 [终焉审判]" if is_p2 else "OUROBOROS-Ω 衔尾蛇神明核心 // 双蛇创世主脑"
		GameManager.boss_status_updated.emit(vis, title, maxi(0, hp), max_hp, stance, max_stance, stance_broken_timer > 0.0)
		if not vis:
			return
		if adaptive_phase == 1:
			GameManager.boss_mechanic_updated.emit("🐍 苍雷拒远相位：Tab切雷恩近战破相(1.3x) / 击打极性塔 / 弹反黄球!", Color(0.15, 0.96, 1.0), 1.0)
		elif adaptive_phase == 2:
			GameManager.boss_mechanic_updated.emit("🐍 绯焰拒近相位：Tab切星野射击破相(1.3x) / 击打极性塔 / 弹反黄球!", Color(1.0, 0.25, 0.58), 1.0)
		else:
			var heads := (1 if cyan_serpent_alive else 0) + (1 if crimson_serpent_alive else 0)
			GameManager.boss_mechanic_updated.emit("👑 双机械巨蛇护体 (%d/2) · 击碎蛇首永久废除对应自适应相位" % heads, TelegraphBus.COL_YEL, float(heads) * 0.5)

	func _draw_articulated_serpent(side: float, alive: bool, main_col: Color) -> void:
		var shoulder := Vector2(side * 34.0, -112.0)
		var head := _get_serpent_head_local(side)
		if not alive:
			# 断首电火花残桩
			draw_line(shoulder, shoulder + Vector2(side * 36.0, -12.0), Color(0.18, 0.18, 0.24), 12.0)
			draw_arc(shoulder + Vector2(side * 36.0, -12.0), 9.0, _anim_t * 10.0, _anim_t * 10.0 + 2.0, 8, main_col, 2.4)
			return

		# 10 节波浪游动装甲龙脊!
		var segs := 10
		var prev := shoulder
		for i in range(1, segs + 1):
			var u := float(i) / float(segs)
			var arch := Vector2(side * sin(u * PI) * 44.0, -sin(u * PI) * 58.0 + sin(_anim_t * 5.0 + u * 5.5 + side) * 12.0)
			var pt := shoulder.lerp(head, u) + arch * (1.0 - u * 0.45)
			var thick := lerpf(20.0, 11.0, u)
			draw_line(prev, pt, Color(0.09, 0.09, 0.15), thick + 4.0, true)
			draw_line(prev, pt, main_col.darkened(0.25 if i % 2 == 0 else 0.0), thick, true)
			# 背鳍光棘
			var nrm := (pt - prev).normalized().orthogonal() * side
			draw_line(pt, pt - nrm * (14.0 * (1.1 - u * 0.4)), main_col.lightened(0.3), 2.6)
			prev = pt

		# 机械巨龙首与发光獠牙巨颚
		var jaw_dir := Vector2(side * 0.7, 0.55).normalized()
		var n := jaw_dir.orthogonal()
		var skull := PackedVector2Array([
			head - jaw_dir * 14.0 - n * 18.0,
			head + jaw_dir * 32.0 - n * 7.0,
			head + jaw_dir * 18.0 + n * 16.0,
			head - jaw_dir * 14.0 + n * 14.0,
		])
		draw_colored_polygon(skull, Color(0.10, 0.10, 0.16))
		draw_polyline(CyberUiTheme.close_poly(skull), main_col.lightened(0.22), 2.8, true)
		draw_circle(head + jaw_dir * 6.0 - n * 5.0, 5.2, Color.WHITE)
		draw_circle(head + jaw_dir * 6.0 - n * 5.0, 3.0, main_col)

	func _draw() -> void:
		if hp <= 0:
			return
		var c := Vector2(0.0, -98.0)
		var gold := Color(1.0, 0.84, 0.28)
		var cyan := Color(0.10, 0.95, 1.0)
		var crim := Color(1.0, 0.20, 0.54)

		# 1. 双重逆旋衔尾蛇神圣日轮法阵 (新精灵模式下仅在相位护盾激活或攻击期绘制，待机保持干净原画轮廓!)
		if not boss_sprite_active() or adaptive_phase != 0 or phase != Phase.IDLE_SOVEREIGN:
			draw_circle(c, 134.0, Color(0.06, 0.04, 0.14, 0.24))
			draw_arc(c, 134.0, _anim_t * 0.7, _anim_t * 0.7 + PI * 1.75, 48, cyan if adaptive_phase == 1 else gold, 3.2, true)
			draw_arc(c, 114.0, -_anim_t * 1.1, -_anim_t * 1.1 + PI * 1.65, 42, crim if adaptive_phase == 2 else Color(0.85, 0.45, 1.0, 0.8), 2.4, true)

		# 自适应双相位护体光环 & 双蛇能量吐息/再生光束
		if adaptive_phase == 1:
			draw_arc(c, 148.0, 0.0, TAU, 40, Color(cyan.r, cyan.g, cyan.b, 0.72), 4.0, true)
			if cyan_serpent_alive:
				EnemyBulletVfx.draw_orb(self, Vector2(-148.0, -138.0), "cyan", 18.0, Vector2.LEFT, _anim_t, 0.85, false)
		elif adaptive_phase == 2:
			draw_arc(c, 148.0, 0.0, TAU, 40, Color(crim.r, crim.g, crim.b, 0.72), 4.0, true)
			if crimson_serpent_alive:
				EnemyBulletVfx.draw_orb(self, Vector2(148.0, -138.0), "pink", 18.0, Vector2.RIGHT, _anim_t, 0.85, false)
		if phase == Phase.OUROBOROS_REGEN_GRN:
			if cyan_serpent_alive:
				EnemyBulletVfx.draw_orb_beam(self, Vector2(-150.0, -140.0), c, TelegraphBus.COL_GRN, Color(0.84, 1.0, 0.90), 8.0, "green", 15.0, _anim_t, 0.92, 3)
			if crimson_serpent_alive:
				EnemyBulletVfx.draw_orb_beam(self, Vector2(150.0, -140.0), c, TelegraphBus.COL_GRN, Color(0.84, 1.0, 0.90), 8.0, "green", 15.0, _anim_t, 0.92, 3)
		elif phase == Phase.RING_INNER_RED and phase_timer < 0.22:
			if cyan_serpent_alive:
				EnemyBulletVfx.draw_orb_beam(self, Vector2(-150.0, -140.0), to_local(Vector2(global_position.x - 220.0, floor_y)), cyan, Color.WHITE, 12.0, "cyan", 18.0, _anim_t, 0.94, 2)
			if crimson_serpent_alive:
				EnemyBulletVfx.draw_orb_beam(self, Vector2(150.0, -140.0), to_local(Vector2(global_position.x + 220.0, floor_y)), crim, Color.WHITE, 12.0, "pink", 18.0, _anim_t, 0.94, 2)

		if not boss_sprite_active():
			# 2. 左右 10 节实时游动机械巨龙双翼 (冰青「苍雷之蛇」 & 绯红「绯焰之蛇」)!
			_draw_articulated_serpent(-1.0, cyan_serpent_alive, cyan)
			_draw_articulated_serpent(1.0, crimson_serpent_alive, crim)

			# 3. 黑瓷鎏金神明主躯干与虹彩创世核心
			var body := PackedVector2Array([
				c + Vector2(0.0, -64.0),
				c + Vector2(40.0, -24.0),
				c + Vector2(26.0, 74.0),
				c + Vector2(0.0, 96.0),
				c + Vector2(-26.0, 74.0),
				c + Vector2(-40.0, -24.0),
			])
			draw_colored_polygon(body, Color(0.07, 0.07, 0.12))
			draw_polyline(CyberUiTheme.close_poly(body), gold, 3.2, true)
			# 5 刃悬浮黄金浮游神冠
			for k in range(5):
				var kx := float(k - 2) * 16.0
				var ky := -82.0 - (12.0 if k == 2 else (6.0 if k % 2 == 1 else 0.0)) + sin(_anim_t * 4.0 + float(k)) * 3.5
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(kx, ky - 16.0),
					c + Vector2(kx + 5.0, ky),
					c + Vector2(kx, ky + 7.0),
					c + Vector2(kx - 5.0, ky),
				]), gold)
			# 胸口虹彩创世棱镜核心
			var core_col := Color.from_hsv(fmod(_anim_t * 0.25, 1.0), 0.65, 1.0)
			draw_circle(c, 22.0, Color(core_col.r, core_col.g, core_col.b, 0.38))
			draw_circle(c, 13.0, core_col)
			draw_circle(c, 6.0, Color.WHITE)

		if phase == Phase.SIG_BEAT3_SINGULARITY:
			var sr1 := lerpf(155.0, 26.0, fposmod(_anim_t * 1.9, 1.0))
			var sr2 := lerpf(155.0, 26.0, fposmod(_anim_t * 1.9 + 0.5, 1.0))
			draw_arc(c, sr1, 0.0, TAU, 36, Color(1.0, 0.84, 0.28, 0.78), 3.8, true)
			draw_arc(c, sr2, 0.0, TAU, 36, Color(0.84, 0.24, 1.0, 0.78), 3.4, true)
			draw_circle(c, 34.0 + sin(_anim_t * 24.0) * 6.0, Color(0.14, 0.02, 0.24, 0.65))
		# 4. 1:1 战场危险区精确预警框
		begin_world_draw()
		if phase == Phase.SIG_BEAT1_HALF_SEA:
			var mid_x := (arena_min_x + arena_max_x) * 0.5
			var s_min := mid_x if _scorched_right_half else arena_min_x
			var s_w := (arena_max_x - mid_x) if _scorched_right_half else (mid_x - arena_min_x)
			TelegraphBus.draw_aoe_box(self, Rect2(s_min, floor_y - 112.0, s_w, 116.0), 1.0 - phase_timer / 0.90, TelegraphBus.SEM_BLU, _anim_t)
		elif phase in [Phase.SIG_BEAT2_VOID_CHAIN, Phase.PINCER_GRAB_PUR]:
			var dur := 0.74 if phase == Phase.SIG_BEAT2_VOID_CHAIN else 0.86
			TelegraphBus.draw_aoe_box(self, Rect2(_locked_chain_pos.x - 86.0, _locked_chain_pos.y - 68.0, 172.0, 136.0), 1.0 - phase_timer / dur, TelegraphBus.SEM_PUR, _anim_t)
		elif phase == Phase.RING_INNER_RED:
			TelegraphBus.draw_aoe_box(self, Rect2(global_position.x - 230.0, floor_y - 130.0, 460.0, 134.0), 1.0 - phase_timer / 0.78, TelegraphBus.SEM_RED, _anim_t)
		elif phase == Phase.RING_OUTER_RED:
			var p := 1.0 - phase_timer / RING_OUTER_WARNING
			TelegraphBus.draw_boss_lightning_zone(self, Rect2(global_position.x - 540.0, floor_y - 136.0, 310.0, 140.0), p, "外环雷·贴近内环", phase_timer)
			TelegraphBus.draw_boss_lightning_zone(self, Rect2(global_position.x + 230.0, floor_y - 136.0, 310.0, 140.0), p, "外环雷·贴近内环", phase_timer)
			draw_rect(Rect2(global_position.x - 226.0, floor_y - 7.0, 452.0, 9.0), Color(0.14, 0.90, 1.0, 0.70), true)
		elif phase == Phase.CHECKER_LIGHTNING:
			for i in range(5):
				var wave_delay := 0.0 if i % 2 == 0 else CHECKER_SECOND_WAVE_DELAY
				var remaining := phase_timer + wave_delay + CHECKER_FALL_TIME
				var total := CHECKER_LEAD_TIME + wave_delay + CHECKER_FALL_TIME
				var caption := "一波·躲避" if i % 2 == 0 else "二波·换位"
				var rect := Rect2(_get_checker_strike_x(i) - CHECKER_HIT_RADIUS, floor_y - 136.0, CHECKER_HIT_RADIUS * 2.0, 140.0)
				TelegraphBus.draw_boss_lightning_zone(self, rect, 1.0 - remaining / total, caption, remaining)
		end_world_draw()
