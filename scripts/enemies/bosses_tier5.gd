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
	var target_player: PlayerController = null
	var _age: float = 0.0

	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		z_index = 28
		add_to_group("enemies")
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
				target_player.take_damage(36.0, Vector2(dir_x * 280.0, -200.0))
				VfxManager.spawn_pixelfx("plasma_boom", global_position, 1.7)
				queue_free()
				return
		queue_redraw()

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 22.0, Color(0.28, 0.08, 0.04))
		draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 20, Color(1.0, 0.48, 0.12), 3.0)
		var rot := _age * 9.0 * dir_x
		for i in range(3):
			var a := rot + float(i) * TAU / 3.0
			draw_line(Vector2.ZERO, Vector2.from_angle(a) * 18.0, TelegraphBus.COL_YEL, 3.0)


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
		SLAG_ROLLERS
	}

	var arena_min_x: float = 5180.0
	var arena_max_x: float = 6320.0
	var floor_y: float = 620.0
	var _bounds_init: bool = false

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

	func set_arena_bounds(min_x: float, max_x: float) -> void:
		arena_min_x = min_x
		arena_max_x = max_x
		_bounds_init = true

	func _ready() -> void:
		super._ready()
		max_hp = 3650
		hp = max_hp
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
		cryo_vent.setup("液氮散热阀", null, 220, Vector2(56.0, -148.0), Vector2(86.0, 88.0))
		cryo_vent.bar_color = Color(0.18, 0.96, 1.0)
		cryo_vent.vuln_mult = 0.20
		cryo_vent.custom_draw_cb = Callable(self, "_draw_cryo_vent_part")
		cryo_vent.part_destroyed.connect(_on_cryo_vent_burst)
		add_child(cryo_vent)

		_emit_hud(true)

	func _draw_cryo_vent_part(part: CanvasItem, is_flashing: bool) -> void:
		var is_open := vent_open_timer > 0.0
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

	func _trigger_thermal_shock() -> void:
		if stance_broken_timer > 0.0:
			return # 破防中不重复触发，防轮转极性柱刷新破防锁死
		_thorns_active_t = 0.0
		_thorns_grace_t = 0.0
		_heat_hits = 0
		vent_open_timer = 0.0
		AudioSynth.play_sfx("stance_break", 1.15, 1.25, 1.0)
		GameManager.trigger_hitstop(0.11, 0.03)
		GameManager.request_shake(22.0, 0.38)
		VfxManager.spawn_pixelfx("emp_nova", global_position + Vector2(0, -120), 3.4)
		VfxManager.spawn_sparks(global_position + Vector2(0, -120), Color(0.25, 0.98, 1.0), 36, 1.8, true)
		hp = maxi(1, hp - 300)
		VfxManager.spawn_damage_number(global_position + Vector2(0, -175), 300, true, Color(0.25, 0.98, 1.0))
		stance = 0.0
		_on_stance_broken()
		stance_broken_timer = 3.8
		stun_timer = 3.8

	func take_damage(amount: int, knockback: Vector2, is_crit: bool = false, hit_stun: float = 0.05, stance_dmg: float = 14.0, bypass_frontal_shield: bool = false, source_x: float = -99999.0) -> void:
		if hp <= 0:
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

	func _on_stance_broken() -> void:
		super._on_stance_broken()
		_thorns_active_t = 0.0
		_thorns_grace_t = 0.0
		stance_broken_timer = 4.0
		stun_timer = 4.0
		phase = Phase.IDLE_MARCH
		phase_timer = 1.2

	func _physics_process(delta: float) -> void:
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
					target_player.take_damage(28.0, Vector2(push * 310.0, -180.0))

		# 地面翻滚熔岩浪推进
		if _wave_active:
			_wave_x += _wave_dir * 560.0 * delta
			if not _wave_hit_done and is_instance_valid(target_player):
				var p := target_player.global_position
				if absf(p.x - _wave_x) <= 46.0 and p.y > floor_y - 74.0:
					_wave_hit_done = true
					target_player.take_damage(50.0, Vector2(_wave_dir * 340.0, -250.0))
			if _wave_x < arena_min_x - 60.0 or _wave_x > arena_max_x + 60.0:
				_wave_active = false

		super._physics_process(delta)
		if hp > 0:
			_emit_hud(true)

	func _ai_tick(delta: float) -> void:
		update_boss_sprite(phase != Phase.IDLE_MARCH)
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
					phase = Phase.IDLE_MARCH
					phase_timer = 1.35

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
					phase = Phase.IDLE_MARCH
					phase_timer = 1.25

			Phase.MAGMA_WAVE_WINDUP:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					_launch_rolling_magma_wave()
					phase = Phase.IDLE_MARCH
					phase_timer = 1.2

			Phase.SLAG_ROLLERS:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					_spawn_slag_rollers()
					phase = Phase.IDLE_MARCH
					phase_timer = 1.2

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
			strike.setup_delay(float(i) * 0.10)
			canvas.add_child(strike)

	func _execute_guillotine_cleave() -> void:
		global_position.x = clampf(global_position.x + facing * 135.0, arena_min_x + 90.0, arena_max_x - 90.0)
		var cleave_pos := global_position + Vector2(facing * 125.0, 0.0)
		AudioSynth.play_sfx("ult_boom", 0.86, 0.95, 0.5)
		GameManager.request_shake(19.0, 0.30)
		VfxManager.spawn_pixelfx("skill_ground_slam", cleave_pos, 2.9)
		VfxManager.spawn_pixelfx("barrel_boom", cleave_pos + Vector2(0, -40), 2.4)
		if is_instance_valid(target_player):
			var p := target_player.global_position
			var min_c := minf(global_position.x, global_position.x + facing * 340.0)
			var max_c := maxf(global_position.x, global_position.x + facing * 340.0)
			if p.x >= min_c and p.x <= max_c and absf(p.y - floor_y) <= 95.0:
				target_player.take_damage(62.0, Vector2(facing * 420.0, -280.0))

	func _execute_molten_claw_grab() -> void:
		var claw_c := global_position + Vector2(facing * 115.0, -86.0)
		AudioSynth.play_sfx("parry_clash", 0.72, 0.80, 0.0)
		VfxManager.spawn_pixelfx("chain_zap", claw_c, 2.4)
		if is_instance_valid(target_player):
			var p_c := target_player.global_position + Vector2(0, -48)
			if p_c.distance_to(claw_c) <= 105.0:
				target_player.take_damage(54.0, Vector2(facing * 380.0, -260.0), true)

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
		orb.player_damage = 48.0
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
		AudioSynth.play_sfx("explode", 0.85, 0.95, 0.0)
		GameManager.request_shake(13.0, 0.22)

	func _spawn_slag_rollers() -> void:
		if get_parent() == null:
			return
		AudioSynth.play_sfx("missile_launch", 0.90, 1.0, -1.5)
		for dir_s in [-1.0, 1.0]:
			var r := MoltenSlagRoller.new()
			r.global_position = Vector2(global_position.x + dir_s * 54.0, floor_y - 22.0)
			r.dir_x = dir_s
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
		var title := "SURTR-08 炼狱熔炉巨神 [P2 诸神黄昏]" if is_p2 else "SURTR-08 炼狱熔炉巨神 // 四臂黑曜炎魔"
		GameManager.boss_status_updated.emit(vis, title, maxi(0, hp), max_hp, stance, max_stance, stance_broken_timer > 0.0)
		if not vis:
			return
		if _thorns_active_t > 0.0 or _thorns_grace_t > 0.0:
			GameManager.boss_mechanic_updated.emit("🔥 赤热熔甲激活：击碎液冷柱 / 背部散热阀 / 弹反黄球触发热冲击冰封!", TelegraphBus.COL_GRN, clampf(_thorns_active_t / 6.0, 0.1, 1.0))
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

		# 0. 翻滚熔岩浪实体绘制
		if _wave_active:
			var wx_l := _wave_x - global_position.x
			var gy := floor_y - global_position.y
			var wave_poly := PackedVector2Array([
				Vector2(wx_l - _wave_dir * 52.0, gy),
				Vector2(wx_l + _wave_dir * 16.0, gy - 72.0),
				Vector2(wx_l + _wave_dir * 46.0, gy),
			])
			draw_colored_polygon(wave_poly, lava)
			draw_polyline(CyberUiTheme.close_poly(wave_poly), TelegraphBus.COL_YEL, 3.0, true)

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
			TelegraphBus.draw_aoe_box(self, Rect2(rx, -92.0, 340.0, 96.0), 1.0 - phase_timer / 0.78, TelegraphBus.SEM_RED, _anim_t)
		elif phase == Phase.CLAW_BEAT1_PUR:
			var rx := 10.0 if f > 0.0 else -220.0
			TelegraphBus.draw_aoe_box(self, Rect2(rx, -155.0, 210.0, 140.0), 1.0 - phase_timer / 0.86, TelegraphBus.SEM_PUR, _anim_t)
		elif phase == Phase.MAGMA_WAVE_WINDUP:
			TelegraphBus.draw_corridor(self, Vector2(f * 48.0, -36.0), Vector2(f, 0.0), 680.0, 36.0, 1.0 - phase_timer / 0.80, TelegraphBus.SEM_RED)

	func _draw_telegraph_overlay(overlay: CanvasItem) -> void:
		if hp <= 0 or stance_broken_timer > 0.0:
			return
		var host := overlay as Node2D
		var safe := TelegraphBus.clamp_world_to_safe_local(host, global_position + Vector2(0.0, -264.0))
		var pos: Vector2 = safe["pos"]
		var d := float(safe["dir"])
		match phase:
			Phase.SIG_BEAT1_FOUNTAIN:
				var p := 1.0 - phase_timer / 0.85
				TelegraphBus.draw_multi_beat_strip(overlay, pos + Vector2(0, -48), [TelegraphBus.SEM_BLU, TelegraphBus.SEM_RED], 0, p)
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_BLU, p, "1拍·熔泉", 1.02, d)
			Phase.SIG_BEAT_GAP:
				TelegraphBus.draw_multi_beat_strip(overlay, pos + Vector2(0, -48), [TelegraphBus.SEM_BLU, TelegraphBus.SEM_RED], 1, 0.0)
			Phase.SIG_BEAT2_CLEAVE:
				var p := 1.0 - phase_timer / 0.78
				TelegraphBus.draw_multi_beat_strip(overlay, pos + Vector2(0, -48), [TelegraphBus.SEM_BLU, TelegraphBus.SEM_RED], 1, p)
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_RED, p, "2拍·重剑斩", 1.08, d)
			Phase.CLAW_BEAT1_PUR:
				var p := 1.0 - phase_timer / 0.86
				TelegraphBus.draw_multi_beat_strip(overlay, pos + Vector2(0, -48), [TelegraphBus.SEM_PUR, TelegraphBus.SEM_YEL], 0, p)
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_PUR, p, "1拍·破霸钳", 1.04, d)
			Phase.CLAW_BEAT_GAP:
				TelegraphBus.draw_multi_beat_strip(overlay, pos + Vector2(0, -48), [TelegraphBus.SEM_PUR, TelegraphBus.SEM_YEL], 1, 0.0)
			Phase.CLAW_BEAT2_YEL:
				var p := 1.0 - phase_timer / 0.72
				TelegraphBus.draw_multi_beat_strip(overlay, pos + Vector2(0, -48), [TelegraphBus.SEM_PUR, TelegraphBus.SEM_YEL], 1, p)
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_YEL, p, "2拍·弹反核", 1.06, d)
			Phase.MAGMA_WAVE_WINDUP:
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_RED, 1.0 - phase_timer / 0.80, "跳避熔浪", 1.02, d)
			Phase.SLAG_ROLLERS:
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_BLU, 1.0 - phase_timer / 0.76, "清熔渣球", 0.98, d)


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
		OUROBOROS_REGEN_GRN
	}

	var arena_min_x: float = 5180.0
	var arena_max_x: float = 6320.0
	var floor_y: float = 620.0
	var _bounds_init: bool = false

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

	# 外环雷留出 0.88s 贴近时间；交错轰炸第二波为 0.62s，列间保留安全带。
	const RING_OUTER_WARNING: float = 0.88
	const CHECKER_LEAD_TIME: float = 0.82
	const CHECKER_SECOND_WAVE_DELAY: float = 0.62
	const CHECKER_FALL_TIME: float = 0.90
	const CHECKER_HIT_RADIUS: float = 74.0

	func set_arena_bounds(min_x: float, max_x: float) -> void:
		arena_min_x = min_x
		arena_max_x = max_x
		_bounds_init = true

	func _ready() -> void:
		super._ready()
		max_hp = 4500
		hp = max_hp
		is_elite = true
		is_boss = true
		uses_gravity = false
		collision_mask = 0
		has_stance_bar = true
		max_stance = 320.0
		stance = max_stance
		floor_y = global_position.y
		global_position.y = floor_y - 128.0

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
		cyan_serpent_part.setup("苍雷蛇首", null, 350, Vector2(-138.0, -112.0), Vector2(90.0, 84.0))
		cyan_serpent_part.bar_color = Color(0.10, 0.95, 1.0)
		cyan_serpent_part.part_destroyed.connect(_on_cyan_serpent_destroyed)
		add_child(cyan_serpent_part)

		crimson_serpent_part = BossTitanMech.BossWeaponPart.new()
		crimson_serpent_part.setup("绯焰蛇首", null, 350, Vector2(138.0, -112.0), Vector2(90.0, 84.0))
		crimson_serpent_part.bar_color = Color(1.0, 0.22, 0.56)
		crimson_serpent_part.part_destroyed.connect(_on_crimson_serpent_destroyed)
		add_child(crimson_serpent_part)

		_emit_hud(true)

	## 响应 A06 场地「极性逆转塔」或黄球弹反：直接震碎自适应相位护盾并打断再生!
	func on_polarity_pillar_triggered(_mode: String) -> void:
		if stance_broken_timer > 0.0:
			return
		_shatter_adaptive_phase("⚡ 极性逆转塔轰击")
		if phase == Phase.OUROBOROS_REGEN_GRN:
			phase = Phase.SERPENT_BONK_STUN
			phase_timer = 2.0

	func on_parry_orb_reflected_hit(_hit_node: Node2D, _orb: ParryOrbNode) -> void:
		_shatter_adaptive_phase("★ 黄核弹反破相")

	func _shatter_adaptive_phase(_reason: String) -> void:
		if stance_broken_timer > 0.0:
			return # 破防中不重复触发，防轮转极性柱刷新破防锁死
		if adaptive_phase == 0 and phase != Phase.OUROBOROS_REGEN_GRN:
			stance = maxf(0.0, stance - 95.0)
			if stance <= 0.0:
				_on_stance_broken()
			return
		adaptive_phase = 0
		_ranged_dmg_acc = 0
		_melee_dmg_acc = 0
		AudioSynth.play_sfx("stance_break", 1.12, 1.22, 0.5)
		GameManager.request_shake(16.0, 0.26)
		VfxManager.spawn_pixelfx("emp_nova", global_position + Vector2(0, -96), 2.8)
		stance = maxf(0.0, stance - 125.0)
		if stance <= 0.0:
			_on_stance_broken()

	func take_damage(amount: int, knockback: Vector2, is_crit: bool = false, hit_stun: float = 0.05, stance_dmg: float = 14.0, bypass_frontal_shield: bool = false, source_x: float = -99999.0) -> void:
		if hp <= 0:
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

	func _on_stance_broken() -> void:
		adaptive_phase = 0
		super._on_stance_broken()
		stance_broken_timer = 4.5
		stun_timer = 4.5
		phase = Phase.IDLE_SOVEREIGN
		phase_timer = 1.4

	func _physics_process(delta: float) -> void:
		if not _bounds_init and global_position.x > 10.0:
			arena_min_x = global_position.x - 860.0
			arena_max_x = global_position.x + 260.0
			_bounds_init = true

		# 动态更新双机械龙首空间游动锚点!
		if is_instance_valid(cyan_serpent_part):
			cyan_serpent_part.position = _get_serpent_head_local(-1.0)
		if is_instance_valid(crimson_serpent_part):
			crimson_serpent_part.position = _get_serpent_head_local(1.0)

		if stance_broken_timer > 0.0:
			global_position.y = move_toward(global_position.y, floor_y - 26.0, 420.0 * delta)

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
		update_boss_sprite(phase != Phase.IDLE_SOVEREIGN, phase == Phase.SERPENT_BONK_STUN)
		_anim_t += delta
		if not is_p2 and hp <= int(max_hp * 0.55):
			is_p2 = true
			AudioSynth.set_boss_bgm(true, 1.15)
			AudioSynth.play_sfx("ult_trigger", 0.82, 0.92, 1.0)
			GameManager.request_shake(22.0, 0.45)
			_start_three_beat_finale()
			return

		var hover_y := floor_y - 130.0 + sin(_anim_t * 2.2) * 14.0
		velocity.y = (hover_y - global_position.y) * 4.2

		match phase:
			Phase.IDLE_SOVEREIGN:
				var mid_x := (arena_min_x + arena_max_x) * 0.5 + sin(_anim_t * 0.95) * 210.0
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
					phase = Phase.IDLE_SOVEREIGN
					phase_timer = 1.55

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
					phase = Phase.IDLE_SOVEREIGN
					phase_timer = 1.25

			Phase.CHECKER_LIGHTNING:
				velocity.x *= 0.8
				phase_timer -= delta
				if phase_timer <= 0.0:
					_spawn_checker_lightning()
					phase = Phase.IDLE_SOVEREIGN
					phase_timer = 1.25

			Phase.PINCER_GRAB_PUR:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					var hit := _execute_twin_pincer_grab()
					if not hit:
						# 闪避双蛇钳咬 -> 双蛇头对撞眩晕 1.8s!
						phase = Phase.SERPENT_BONK_STUN
						phase_timer = 1.8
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
					hp = mini(max_hp, hp + 180)
					AudioSynth.play_sfx("powerup", 0.85, 0.95, 0.0)
					phase = Phase.IDLE_SOVEREIGN
					phase_timer = 1.2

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

	func _detonate_half_arena_sea() -> void:
		var mid_x := (arena_min_x + arena_max_x) * 0.5
		var s_min := mid_x if _scorched_right_half else arena_min_x
		var s_max := arena_max_x if _scorched_right_half else mid_x
		AudioSynth.play_sfx("ult_boom", 0.92, 1.0, 0.5)
		GameManager.request_shake(17.0, 0.28)
		for i in range(3):
			var fx_x := lerpf(s_min + 80.0, s_max - 80.0, float(i) / 2.0)
			VfxManager.spawn_pixelfx("plasma_boom", Vector2(fx_x, floor_y - 36.0), 2.8)
		if is_instance_valid(target_player):
			var p := target_player.global_position
			if p.x >= s_min and p.x <= s_max and p.y > floor_y - 115.0:
				target_player.take_damage(62.0, Vector2(0.0, -290.0))

	func _snap_void_chain_grab() -> void:
		AudioSynth.play_sfx("parry_clash", 0.72, 0.80, 0.5)
		VfxManager.spawn_pixelfx("chain_zap", _locked_chain_pos, 2.8)
		VfxManager.spawn_sparks(_locked_chain_pos, TelegraphBus.COL_PUR, 24, 1.5, true)
		if is_instance_valid(target_player):
			var p_c := target_player.global_position + Vector2(0, -46)
			if p_c.distance_to(_locked_chain_pos) <= 92.0:
				target_player.take_damage(56.0, Vector2(0.0, -260.0), true)

	func _launch_singularity_parry_orb() -> void:
		if get_parent() == null:
			return
		var muzzle := global_position + Vector2(0.0, -96.0)
		var aim := Vector2.DOWN
		if is_instance_valid(target_player):
			aim = ((target_player.global_position + Vector2(0, -48)) - muzzle).normalized()
		AudioSynth.play_sfx("ult_trigger", 1.15, 1.25, 0.5)
		var orb := ParryOrbNode.new()
		orb.global_position = muzzle
		orb.visual_style = "SINGULARITY"
		orb.speed = 590.0
		orb.velocity_vec = aim * orb.speed
		orb.player_damage = 72.0
		orb.reflect_damage = 350
		orb.reflect_stance_damage = 9999.0
		orb.instant_break_on_hit = true
		orb.source_boss = self
		orb.target_player = target_player
		get_parent().add_child(orb)

	func _strike_inner_ring() -> void:
		AudioSynth.play_sfx("explode", 0.90, 1.0, 0.0)
		GameManager.request_shake(14.0, 0.22)
		VfxManager.spawn_pixelfx("emp_nova", Vector2(global_position.x, floor_y - 48.0), 2.8)
		if is_instance_valid(target_player) and absf(target_player.global_position.x - global_position.x) <= 230.0:
			var push := signf(target_player.global_position.x - global_position.x)
			target_player.take_damage(52.0, Vector2((1.0 if push >= 0.0 else -1.0) * 380.0, -240.0))

	func _strike_outer_ring() -> void:
		AudioSynth.play_sfx("emp_blast", 0.92, 1.02, 0.5)
		GameManager.request_shake(15.0, 0.24)
		for s in [-1.0, 1.0]:
			VfxManager.spawn_pixelfx("ult_lightning", Vector2(clampf(global_position.x + s * 360.0, arena_min_x, arena_max_x), floor_y), 2.3)
		if is_instance_valid(target_player):
			var d_x := absf(target_player.global_position.x - global_position.x)
			if d_x > 230.0 and d_x <= 540.0:
				var pull := signf(global_position.x - target_player.global_position.x)
				target_player.take_damage(52.0, Vector2(pull * 340.0, -230.0))

	func _get_checker_strike_x(column: int) -> float:
		var step_w := (arena_max_x - arena_min_x - 140.0) / 4.0
		return arena_min_x + 70.0 + float(column) * step_w

	func _spawn_checker_lightning() -> void:
		var canvas := VfxManager.get_canvas()
		if canvas == null:
			return
		for i in range(5):
			var wave_delay := 0.0 if (i % 2 == 0) else CHECKER_SECOND_WAVE_DELAY
			var strike := BossTitanMech.BossArtilleryStrike.new()
			strike.global_position = Vector2(_get_checker_strike_x(i), floor_y)
			strike.player_ref = target_player
			strike.damage = 46.0
			strike.setup_delay(wave_delay)
			strike.setup_checker_telegraph(CHECKER_LEAD_TIME, wave_delay, i % 2)
			canvas.add_child(strike)

	func _execute_twin_pincer_grab() -> bool:
		AudioSynth.play_sfx("parry_clash", 0.75, 0.85, 0.5)
		VfxManager.spawn_pixelfx("chain_zap", _locked_chain_pos, 2.5)
		if is_instance_valid(target_player):
			var p_c := target_player.global_position + Vector2(0, -46)
			if p_c.distance_to(_locked_chain_pos) <= 88.0:
				target_player.take_damage(56.0, Vector2(0.0, -280.0), true)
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
		orb.player_damage = 48.0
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
		take_damage(260, Vector2.ZERO, true, 0.25, 155.0, true, global_position.x)

	func _on_crimson_serpent_destroyed() -> void:
		crimson_serpent_alive = false
		if adaptive_phase == 2:
			adaptive_phase = 0
		VfxManager.spawn_pixelfx("barrel_boom", global_position + Vector2(130, -110), 3.0)
		AudioSynth.play_sfx("explode", 0.80, 0.90, 0.5)
		GameManager.request_shake(19.0, 0.34)
		take_damage(260, Vector2.ZERO, true, 0.25, 155.0, true, global_position.x)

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

		# 1. 双重逆旋衔尾蛇神圣日轮法阵!
		draw_circle(c, 134.0, Color(0.06, 0.04, 0.14, 0.34))
		draw_arc(c, 134.0, _anim_t * 0.7, _anim_t * 0.7 + PI * 1.75, 48, cyan if adaptive_phase == 1 else gold, 3.6, true)
		draw_arc(c, 114.0, -_anim_t * 1.1, -_anim_t * 1.1 + PI * 1.65, 42, crim if adaptive_phase == 2 else Color(0.85, 0.45, 1.0, 0.8), 2.6, true)

		# 自适应双相位护体光环视觉提示
		if adaptive_phase == 1:
			draw_arc(c, 148.0, 0.0, TAU, 40, Color(cyan.r, cyan.g, cyan.b, 0.72), 4.0, true)
		elif adaptive_phase == 2:
			draw_arc(c, 148.0, 0.0, TAU, 40, Color(crim.r, crim.g, crim.b, 0.72), 4.0, true)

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

		# 4. 1:1 战场危险区精确预警框
		var gy := floor_y - global_position.y
		if phase == Phase.SIG_BEAT1_HALF_SEA:
			var mid_x := (arena_min_x + arena_max_x) * 0.5
			var s_min := (mid_x if _scorched_right_half else arena_min_x) - global_position.x
			var s_w := (arena_max_x - mid_x) if _scorched_right_half else (mid_x - arena_min_x)
			TelegraphBus.draw_aoe_box(self, Rect2(s_min, gy - 112.0, s_w, 116.0), 1.0 - phase_timer / 0.90, TelegraphBus.SEM_BLU, _anim_t)
		elif phase in [Phase.SIG_BEAT2_VOID_CHAIN, Phase.PINCER_GRAB_PUR]:
			var dur := 0.74 if phase == Phase.SIG_BEAT2_VOID_CHAIN else 0.86
			var lp := to_local(_locked_chain_pos)
			TelegraphBus.draw_aoe_box(self, Rect2(lp.x - 86.0, lp.y - 68.0, 172.0, 136.0), 1.0 - phase_timer / dur, TelegraphBus.SEM_PUR, _anim_t)
		elif phase == Phase.RING_INNER_RED:
			TelegraphBus.draw_aoe_box(self, Rect2(-230.0, gy - 130.0, 460.0, 134.0), 1.0 - phase_timer / 0.78, TelegraphBus.SEM_RED, _anim_t)
		elif phase == Phase.RING_OUTER_RED:
			var p := 1.0 - phase_timer / RING_OUTER_WARNING
			TelegraphBus.draw_boss_lightning_zone(self, Rect2(-540.0, gy - 136.0, 310.0, 140.0), p, "外环雷·贴近内环", phase_timer)
			TelegraphBus.draw_boss_lightning_zone(self, Rect2(230.0, gy - 136.0, 310.0, 140.0), p, "外环雷·贴近内环", phase_timer)
			draw_rect(Rect2(-226.0, gy - 7.0, 452.0, 9.0), Color(0.14, 0.90, 1.0, 0.70), true)
		elif phase == Phase.CHECKER_LIGHTNING:
			for i in range(5):
				var wave_delay := 0.0 if i % 2 == 0 else CHECKER_SECOND_WAVE_DELAY
				var remaining := phase_timer + wave_delay + CHECKER_FALL_TIME
				var total := CHECKER_LEAD_TIME + wave_delay + CHECKER_FALL_TIME
				var caption := "一波·躲避" if i % 2 == 0 else "二波·换位"
				var rect := Rect2(_get_checker_strike_x(i) - global_position.x - CHECKER_HIT_RADIUS, gy - 136.0, CHECKER_HIT_RADIUS * 2.0, 140.0)
				TelegraphBus.draw_boss_lightning_zone(self, rect, 1.0 - remaining / total, caption, remaining)

	func _draw_telegraph_overlay(overlay: CanvasItem) -> void:
		if hp <= 0 or stance_broken_timer > 0.0:
			return
		var host := overlay as Node2D
		var safe := TelegraphBus.clamp_world_to_safe_local(host, global_position + Vector2(0.0, -238.0))
		var pos: Vector2 = safe["pos"]
		var d := float(safe["dir"])
		var three_beats := [TelegraphBus.SEM_BLU, TelegraphBus.SEM_PUR, TelegraphBus.SEM_YEL]
		match phase:
			Phase.SIG_BEAT1_HALF_SEA:
				var p := 1.0 - phase_timer / 0.90
				TelegraphBus.draw_multi_beat_strip(overlay, pos + Vector2(0, -50), three_beats, 0, p)
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_BLU, p, "1拍·半场火海", 1.04, d)
			Phase.SIG_GAP_1_2:
				TelegraphBus.draw_multi_beat_strip(overlay, pos + Vector2(0, -50), three_beats, 1, 0.0)
			Phase.SIG_BEAT2_VOID_CHAIN:
				var p := 1.0 - phase_timer / 0.74
				TelegraphBus.draw_multi_beat_strip(overlay, pos + Vector2(0, -50), three_beats, 1, p)
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_PUR, p, "2拍·虚空抓", 1.06, d)
			Phase.SIG_GAP_2_3:
				TelegraphBus.draw_multi_beat_strip(overlay, pos + Vector2(0, -50), three_beats, 2, 0.0)
			Phase.SIG_BEAT3_SINGULARITY:
				var p := 1.0 - phase_timer / 0.80
				TelegraphBus.draw_multi_beat_strip(overlay, pos + Vector2(0, -50), three_beats, 2, p)
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_YEL, p, "3拍·终焉弹反!", 1.12, d)
			Phase.RING_INNER_RED:
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_RED, 1.0 - phase_timer / 0.78, "内环退开", 1.02, d)
			Phase.RING_OUTER_RED:
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_RED, 1.0 - phase_timer / RING_OUTER_WARNING, "外环贴近", 1.02, d)
			Phase.PINCER_GRAB_PUR:
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_PUR, 1.0 - phase_timer / 0.86, "双蛇破霸钳", 1.04, d)
			Phase.MIRROR_BOUNCE_YEL:
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_YEL, 1.0 - phase_timer / 0.75, "折跃弹反", 1.04, d)
			Phase.CHECKER_LIGHTNING:
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_BLU, 1.0 - phase_timer / CHECKER_LEAD_TIME, "交错轰炸·横向躲避", 0.98, d)
			Phase.OUROBOROS_REGEN_GRN:
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_GRN, 1.0 - phase_timer / 3.2, "极性塔打断", 1.06, d)
