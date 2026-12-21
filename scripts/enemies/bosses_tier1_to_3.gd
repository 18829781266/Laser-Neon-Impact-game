extends RefCounted
class_name BossesTier1To3
## Tier 1 ~ Tier 3 三位高颜值精修领主合集：
## - B01 (S03): BossAresBastion 「ARES-01 重盾破城者」 (蜂巢能量巨盾 + 沸腾玻璃电容液罐着色器 + 撞墙眩晕露背)
## - B03 (S10): BossTempestValkyrie 「VALKYRIE-07 苍穹裂风使」 (六翼等离子光羽 + 流金飘带 + 天坠断罪枪黄●交锋坠机)
## - B04 (S15): BossArcadiaCarrier 「ARCADIA-X 神圣蜂巢母舰」 (白金八角神圣几何舰体 + 翡翠复眼 + 三角矩阵断链反噬 + V字剪刀交叉激光)

const SHADER_LIQUID := preload("res://assets/shaders/cannon_liquid_chamber.gdshader")


# ==============================================================================
# B01 (S03): 「ARES-01 重盾破城者」 —— 正面巨盾减伤 × 绕后拆电容罐 × 蛮牛撞墙硬直教学
# ==============================================================================
class BossAresBastion extends EnemyBase:
	signal boss_defeated

	enum Phase { IDLE, BULL_WINDUP, BULL_CHARGE, WALL_STUN, HAMMER_SLAM, SHIELD_BASH, MORTAR_VOLLEY, SHIELD_RECHARGE }

	var arena_min_x: float = 5180.0
	var arena_max_x: float = 6320.0
	var floor_y: float = 620.0
	var _bounds_init: bool = false

	var phase: Phase = Phase.IDLE
	var phase_timer: float = 1.2
	var is_p2: bool = false
	var _cycle_idx: int = 0
	var _anim_t: float = 0.0
	var _turn_cd: float = 0.0 # 0.72s 转向延迟，确保玩家绕后偷背手感极佳!

	var tank_part: BossTitanMech.BossWeaponPart = null
	var tank_alive: bool = true
	var _tank_shader_rect: ColorRect = null
	var _tank_mat: ShaderMaterial = null
	var _charge_hit_done: bool = false

	func set_arena_bounds(min_x: float, max_x: float) -> void:
		arena_min_x = min_x
		arena_max_x = max_x
		_bounds_init = true

	func _ready() -> void:
		super._ready()
		max_hp = 1250
		hp = max_hp
		is_elite = true
		is_boss = true
		uses_gravity = true
		has_stance_bar = true
		max_stance = 190.0
		stance = max_stance
		facing = -1.0
		floor_y = global_position.y

		if not _bounds_init:
			arena_min_x = global_position.x - 860.0
			arena_max_x = global_position.x + 260.0

		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(104.0, 184.0)
		col.shape = rect
		col.position = Vector2(0.0, -92.0)
		add_child(col)

		if not setup_boss_sprite("res://assets/sprites/boss/S03_ARES-01_重盾破城者_frames.tres", -120.6):
			var vis := Node2D.new()
			add_child(vis)
			sprite_node = vis

		# 背部高压玻璃电容液罐 (240 HP，内嵌真实沸腾等离子流体 Shader!)
		tank_part = BossTitanMech.BossWeaponPart.new()
		tank_part.setup("背部电容液罐", null, 240, Vector2(46.0, -106.0), Vector2(76.0, 96.0))
		tank_part.bar_color = Color(0.15, 0.92, 1.0)
		tank_part.custom_draw_cb = Callable(self, "_draw_back_tank_part")
		tank_part.part_destroyed.connect(_on_tank_destroyed)
		add_child(tank_part)

		if SHADER_LIQUID != null:
			_tank_mat = ShaderMaterial.new()
			_tank_mat.shader = SHADER_LIQUID
			_tank_shader_rect = ColorRect.new()
			_tank_shader_rect.material = _tank_mat
			_tank_shader_rect.position = Vector2(-16.0, -34.0)
			_tank_shader_rect.size = Vector2(32.0, 68.0)
			_tank_shader_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tank_part.add_child(_tank_shader_rect)

		_emit_hud(true)

	func _draw_back_tank_part(part: CanvasItem, is_flashing: bool) -> void:
		var frame_col := Color.WHITE if is_flashing else Color(0.16, 0.22, 0.34)
		part.draw_rect(Rect2(-20.0, -40.0, 40.0, 80.0), frame_col, true)
		part.draw_rect(Rect2(-20.0, -40.0, 40.0, 80.0), Color(0.25, 0.95, 1.0), false, 2.2)
		part.draw_rect(Rect2(-22.0, -44.0, 44.0, 8.0), Color(0.88, 0.72, 0.22), true)
		part.draw_rect(Rect2(-22.0, 36.0, 44.0, 8.0), Color(0.88, 0.72, 0.22), true)

	func take_damage(amount: int, knockback: Vector2, is_crit: bool = false, hit_stun: float = 0.05, stance_dmg: float = 14.0, bypass_frontal_shield: bool = false, source_x: float = -99999.0) -> void:
		if hp <= 0:
			return
		var adj_amt := amount
		var adj_crit := is_crit
		var adj_stance := stance_dmg

		# 正面蜂巢巨盾减伤博弈：液罐存活时正面减伤 90% (破罐后暴跌至 35%)；绕后背击 1.4x 必暴击 + 双倍削韧!
		if stance_broken_timer <= 0.0 and phase != Phase.WALL_STUN and not bypass_frontal_shield and source_x > -90000.0:
			var from_front := signf(source_x - global_position.x) == facing
			if from_front:
				var dr := 0.90 if tank_alive else 0.35
				adj_amt = maxi(1, int(roundf(float(amount) * (1.0 - dr))))
				adj_stance = stance_dmg * (0.35 if tank_alive else 0.85)
				adj_crit = false
				AudioSynth.play_sfx("shield_clang", 0.90, 1.08, -4.0)
				VfxManager.spawn_pixelfx("shield_ricochet", global_position + Vector2(facing * 56.0, -88.0), 2.3, facing < 0.0)
			else:
				adj_amt = int(roundf(float(amount) * 1.40))
				adj_stance = stance_dmg * 2.15
				adj_crit = true
				if phase == Phase.SHIELD_RECHARGE:
					_interrupt_recharge()
		elif phase == Phase.WALL_STUN:
			adj_amt = int(roundf(float(amount) * 1.45))
			adj_crit = true

		super.take_damage(adj_amt, Vector2.ZERO, adj_crit, hit_stun, adj_stance, true, source_x)

	func _on_stance_broken() -> void:
		super._on_stance_broken()
		stance_broken_timer = 3.2
		stun_timer = 3.2
		phase = Phase.IDLE
		phase_timer = 1.1

	func _physics_process(delta: float) -> void:
		if not _bounds_init and global_position.x > 10.0:
			arena_min_x = global_position.x - 860.0
			arena_max_x = global_position.x + 260.0
			floor_y = global_position.y
			_bounds_init = true

		if _tank_mat != null:
			_tank_mat.set_shader_parameter("time_sec", _anim_t)
			_tank_mat.set_shader_parameter("charge_level", 1.35 if is_p2 else 0.95)
			_tank_mat.set_shader_parameter("flow_speed", 2.8 if is_p2 else 1.8)
		if is_instance_valid(tank_part):
			tank_part.position = Vector2(-facing * 46.0, -104.0)
			tank_part.vuln_mult = 1.45 if (phase == Phase.WALL_STUN or stance_broken_timer > 0.0) else 1.0

		super._physics_process(delta)
		if hp > 0:
			_emit_hud(true)

	func _ai_tick(delta: float) -> void:
		update_boss_sprite(phase in [Phase.BULL_WINDUP, Phase.BULL_CHARGE, Phase.HAMMER_SLAM, Phase.SHIELD_BASH, Phase.MORTAR_VOLLEY], phase == Phase.WALL_STUN)
		_anim_t += delta
		if not is_on_floor():
			velocity.y = minf(velocity.y + 1400.0 * delta, 900.0)

		if not is_p2 and hp <= int(max_hp * 0.55):
			is_p2 = true
			AudioSynth.play_sfx("ult_trigger", 0.92, 1.0, -1.0)
			GameManager.request_shake(14.0, 0.3)
			VfxManager.spawn_sparks(global_position + Vector2(0, -110), TelegraphBus.COL_RED, 26, 1.4)

		match phase:
			Phase.IDLE:
				if is_instance_valid(target_player):
					var dx := target_player.global_position.x - global_position.x
					# 0.72s 转向延迟：玩家滑铲绕到背后时 Boss 不会瞬间秒转身!
					if signf(dx) != facing and absf(dx) > 16.0:
						_turn_cd += delta
						if _turn_cd >= 0.72:
							facing = signf(dx)
							_turn_cd = 0.0
					else:
						_turn_cd = 0.0

					if absf(dx) > 210.0:
						velocity.x = move_toward(velocity.x, facing * (135.0 if is_p2 else 105.0), 650.0 * delta)
					else:
						velocity.x = move_toward(velocity.x, 0.0, 750.0 * delta)
				phase_timer -= delta
				if phase_timer <= 0.0:
					_pick_next_move()

			Phase.BULL_WINDUP:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					phase = Phase.BULL_CHARGE
					phase_timer = 1.15
					_charge_hit_done = false
					AudioSynth.play_sfx("enemy_dash", 0.78, 0.86, 0.0)
					GameManager.request_shake(8.0, 0.18)

			Phase.BULL_CHARGE:
				phase_timer -= delta
				velocity.x = facing * (820.0 if is_p2 else 740.0)
				if fmod(_anim_t, 0.07) < delta:
					VfxManager.spawn_sparks(global_position + Vector2(facing * 42.0, -16.0), VfxManager.COLOR_TECH_CYAN, 6, 0.85)
				if not _charge_hit_done and is_instance_valid(target_player):
					var p_c := target_player.global_position + Vector2(0, -45)
					if p_c.distance_to(global_position + Vector2(facing * 42.0, -76.0)) <= 72.0:
						_charge_hit_done = true
						target_player.take_damage(46.0, Vector2(facing * 440.0, -260.0))

				var hit_arena_edge := (facing < 0.0 and global_position.x <= arena_min_x + 76.0) or (facing > 0.0 and global_position.x >= arena_max_x - 76.0)
				if hit_arena_edge or is_on_wall():
					velocity.x = -facing * 140.0
					if not _charge_hit_done:
						# 闪避蛮牛冲撞 -> 撞墙卡盾眩晕 1.7s，后背电容罐完全暴露!
						phase = Phase.WALL_STUN
						phase_timer = 1.7
						AudioSynth.play_sfx("explode", 0.85, 0.95, -0.5)
						GameManager.request_shake(16.0, 0.28)
						VfxManager.spawn_pixelfx("shatter_debris", global_position + Vector2(facing * 52.0, -70.0), 2.1)
					else:
						phase = Phase.IDLE
						phase_timer = 1.2
				elif phase_timer <= 0.0:
					phase = Phase.IDLE
					phase_timer = 1.15

			Phase.WALL_STUN:
				velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
				phase_timer -= delta
				if phase_timer <= 0.0:
					phase = Phase.IDLE
					phase_timer = 0.9

			Phase.HAMMER_SLAM:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					_do_hammer_slam()
					phase = Phase.IDLE
					phase_timer = 1.25

			Phase.SHIELD_BASH:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					_do_shield_bash()
					phase = Phase.IDLE
					phase_timer = 1.05

			Phase.MORTAR_VOLLEY:
				velocity.x = 0.0
				phase_timer -= delta
				if phase_timer <= 0.0:
					_do_mortar_volley()
					phase = Phase.IDLE
					phase_timer = 1.3

			Phase.SHIELD_RECHARGE:
				velocity.x = 0.0
				phase_timer -= delta
				stance = minf(max_stance, stance + 32.0 * delta)
				if phase_timer <= 0.0:
					hp = mini(max_hp, hp + 95)
					AudioSynth.play_sfx("emp_blast", 1.15, 1.25, -2.0)
					phase = Phase.IDLE
					phase_timer = 1.1

	func _interrupt_recharge() -> void:
		phase = Phase.WALL_STUN
		phase_timer = 1.5
		take_damage(90, Vector2.ZERO, true, 0.2, 85.0, true, global_position.x)
		VfxManager.spawn_pixelfx("chain_zap", global_position + Vector2(0, -96), 2.4)

	func _pick_next_move() -> void:
		_cycle_idx += 1
		if is_instance_valid(target_player):
			var dx := target_player.global_position.x - global_position.x
			if absf(dx) > 12.0:
				facing = signf(dx)
			if absf(dx) < 155.0 and (_cycle_idx % 2 == 1):
				phase = Phase.SHIELD_BASH
				phase_timer = 0.66
				TelegraphBus.play_warn_sfx(TelegraphBus.SEM_RED, 1.08, -1.5)
				return

		if is_p2 and tank_alive and (_cycle_idx % 5 == 0):
			phase = Phase.SHIELD_RECHARGE
			phase_timer = 2.2
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_GRN, 1.0, -1.0)
		elif _cycle_idx % 3 == 1:
			phase = Phase.BULL_WINDUP
			phase_timer = 0.95
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_RED, 0.95, -1.0)
		elif is_p2 and (_cycle_idx % 3 == 0):
			phase = Phase.MORTAR_VOLLEY
			phase_timer = 0.80
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_BLU, 1.0, -1.5)
		else:
			phase = Phase.HAMMER_SLAM
			phase_timer = 0.82
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_RED, 1.0, -1.5)

	func _do_hammer_slam() -> void:
		var impact := global_position + Vector2(facing * 96.0, 0.0)
		AudioSynth.play_sfx("explode", 0.85, 0.95, -0.5)
		GameManager.request_shake(15.0, 0.25)
		VfxManager.spawn_pixelfx("skill_ground_slam", impact, 2.5)
		VfxManager.spawn_sparks(impact + Vector2(0, -18), TelegraphBus.COL_RED, 24, 1.4, true)
		if is_instance_valid(target_player):
			var p := target_player.global_position
			var wave_min := minf(global_position.x, global_position.x + facing * 330.0)
			var wave_max := maxf(global_position.x, global_position.x + facing * 330.0)
			if p.x >= wave_min and p.x <= wave_max and absf(p.y - global_position.y) <= 64.0:
				target_player.take_damage(42.0, Vector2(facing * 360.0, -235.0))

	func _do_shield_bash() -> void:
		AudioSynth.play_sfx("shield_clang", 0.78, 0.86, 0.0)
		GameManager.request_shake(10.0, 0.18)
		var bash_c := global_position + Vector2(facing * 74.0, -76.0)
		VfxManager.spawn_pixelfx("emp_nova", bash_c, 1.85)
		if is_instance_valid(target_player):
			var p_c := target_player.global_position + Vector2(0, -45)
			if p_c.distance_to(bash_c) <= 115.0:
				target_player.take_damage(35.0, Vector2(facing * 420.0, -200.0))

	func _do_mortar_volley() -> void:
		if not is_instance_valid(target_player) or get_parent() == null:
			return
		AudioSynth.play_sfx("missile_launch", 0.95, 1.05, -2.0)
		var base_x := target_player.global_position.x
		for i in range(3):
			var shell := TacticalEnemies.PlasmaMortarShell.new()
			shell.start_pos = global_position + Vector2(0.0, -162.0)
			shell.target_pos = Vector2(clampf(base_x + float(i - 1) * 175.0, arena_min_x + 50.0, arena_max_x - 50.0), global_position.y)
			shell.flight_duration = 0.78 + float(i) * 0.12
			shell.target_player = target_player
			shell.impact_damage = 38.0
			shell.zone_width = 170.0
			shell.zone_duration = 2.8
			get_parent().add_child(shell)

	func _on_tank_destroyed() -> void:
		tank_alive = false
		VfxManager.spawn_pixelfx("plasma_boom", global_position + Vector2(-facing * 46.0, -108.0), 2.75)
		VfxManager.spawn_sparks(global_position + Vector2(-facing * 46.0, -108.0), VfxManager.COLOR_TECH_CYAN, 28, 1.6, true)
		AudioSynth.play_sfx("explode", 0.80, 0.90, 0.5)
		GameManager.request_shake(18.0, 0.32)
		take_damage(180, Vector2.ZERO, true, 0.25, 120.0, true, global_position.x)

	func _on_boss_defeated() -> void:
		remove_from_group("enemies")
		collision_layer = 0
		if is_instance_valid(tank_part):
			tank_part.queue_free()
		_emit_hud(false)
		GameManager.boss_mechanic_updated.emit("", Color.WHITE, -1.0)
		GameManager.register_kill(true)
		GameManager.award_run_chips(50)
		VfxManager.spawn_pixelfx("barrel_boom", global_position + Vector2(0, -60), 3.4)
		VfxManager.spawn_pixelfx("plasma_boom", global_position + Vector2(0, -120), 3.2)
		AudioSynth.play_sfx("ult_boom", 0.80, 0.90, 1.0)
		GameManager.request_shake(22.0, 0.55)
		boss_defeated.emit()
		queue_free()

	func _emit_hud(vis: bool) -> void:
		var title := "ARES-01 重盾破城者 [P2 熔炉过载]" if is_p2 else "ARES-01 重盾破城者 // 街区重装守门人"
		GameManager.boss_status_updated.emit(vis, title, maxi(0, hp), max_hp, stance, max_stance, stance_broken_timer > 0.0)
		if not vis:
			return
		if tank_alive:
			GameManager.boss_mechanic_updated.emit("🛡 正面蜂巢巨盾 90%减伤 · 绕后击碎背部液罐!", VfxManager.COLOR_TECH_CYAN, float(tank_part.hp) / 240.0 if is_instance_valid(tank_part) else 1.0)
		else:
			GameManager.boss_mechanic_updated.emit("💥 背部电容已爆裂 · 正面巨盾衰减至 35%", TelegraphBus.COL_YEL, 0.0)

	func _draw() -> void:
		if hp <= 0:
			return
		var f := facing
		var bob := 0.0 if stance_broken_timer > 0.0 else sin(_anim_t * 4.2) * 3.0
		var kneel := 24.0 if (stance_broken_timer > 0.0 or phase == Phase.WALL_STUN) else 0.0
		var y_off := bob + kneel

		if not boss_sprite_active():
			# 1. 重装百夫长液压双腿与接地履带靴
			var stride := sin(_anim_t * 14.0) * (14.0 if phase == Phase.BULL_CHARGE else 3.0)
			for s in [-1.0, 1.0]:
				var sf: float = float(s)
				var lx: float = sf * 22.0 + (stride * sf if absf(velocity.x) > 35.0 else 0.0)
				draw_rect(Rect2(lx - 14.0, -56.0 + y_off * 0.5, 28.0, 56.0 - y_off * 0.5), Color(0.16, 0.17, 0.25), true)
				draw_rect(Rect2(lx - 18.0, -14.0, 36.0, 14.0), Color(0.32, 0.12, 0.16), true)

			# 2. 赤红黑铁重装胸甲 + 斯巴达激光冠冕
			var torso := PackedVector2Array([
				Vector2(-44.0, -148.0 + y_off),
				Vector2(44.0, -148.0 + y_off),
				Vector2(34.0, -54.0 + y_off),
				Vector2(-34.0, -54.0 + y_off),
			])
			draw_colored_polygon(torso, Color(0.24, 0.09, 0.14) if not is_p2 else Color(0.38, 0.10, 0.16))
			draw_polyline(CyberUiTheme.close_poly(torso), Color(0.95, 0.35, 0.25), 2.6, true)
			# 胸口金边装甲V纹与核心
			draw_line(Vector2(-26.0, -126.0 + y_off), Vector2(0.0, -96.0 + y_off), TelegraphBus.COL_YEL, 3.2)
			draw_line(Vector2(26.0, -126.0 + y_off), Vector2(0.0, -96.0 + y_off), TelegraphBus.COL_YEL, 3.2)
			draw_circle(Vector2(0.0, -108.0 + y_off), 10.0, Color(0.1, 0.92, 1.0) if tank_alive else TelegraphBus.COL_RED)

			# 斯巴达角冠头盔
			draw_rect(Rect2(-18.0, -176.0 + y_off, 36.0, 28.0), Color(0.15, 0.15, 0.22), true)
			draw_colored_polygon(PackedVector2Array([
				Vector2(-f * 14.0, -176.0 + y_off),
				Vector2(f * 8.0, -198.0 + y_off),
				Vector2(f * 22.0, -176.0 + y_off),
			]), TelegraphBus.COL_RED)
			draw_rect(Rect2(f * 5.0 - 9.0, -166.0 + y_off, 18.0, 6.0), Color(1.0, 0.9, 0.25), true)

			# 3. 后手过载攻城重锤 (蓄力时高举迸发金红电弧)
			var hammer_ang := -f * (1.15 if phase == Phase.HAMMER_SLAM else 0.35)
			var shoulder_back := Vector2(-f * 26.0, -134.0 + y_off)
			var hammer_head := shoulder_back + Vector2(-f * 16.0, -68.0).rotated(hammer_ang)
			draw_line(shoulder_back, hammer_head, Color(0.45, 0.48, 0.58), 8.0)
			draw_set_transform(hammer_head, hammer_ang, Vector2.ONE)
			draw_rect(Rect2(-24.0, -18.0, 48.0, 36.0), Color(0.22, 0.24, 0.32), true)
			draw_rect(Rect2(-24.0, -18.0, 48.0, 36.0), TelegraphBus.COL_RED if phase == Phase.HAMMER_SLAM else TelegraphBus.COL_YEL, false, 2.8)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

			# 4. 前臂 144px 半透明青蓝蜂巢能量塔盾 (液罐击毁后呈碎裂残框!)
			var sx := f * 54.0
			var shield_top := -158.0 + y_off
			var shield_h := 144.0
			draw_rect(Rect2(sx - 8.0, shield_top, 16.0, shield_h), Color(0.14, 0.20, 0.30, 0.9), true)
			if tank_alive:
				var sh_poly := PackedVector2Array([
					Vector2(sx, shield_top - 8.0),
					Vector2(sx + f * 22.0, shield_top + 16.0),
					Vector2(sx + f * 22.0, shield_top + shield_h - 16.0),
					Vector2(sx, shield_top + shield_h + 6.0),
				])
				draw_colored_polygon(sh_poly, Color(0.04, 0.85, 1.0, 0.28 + 0.08 * sin(_anim_t * 7.0)))
				draw_polyline(CyberUiTheme.close_poly(sh_poly), Color(0.35, 0.98, 1.0, 0.95), 3.0, true)
				for row in range(4):
					var hy := shield_top + 26.0 + float(row) * 28.0
					draw_line(Vector2(sx + f * 4.0, hy), Vector2(sx + f * 18.0, hy + 8.0), Color(0.8, 1.0, 1.0, 0.65), 1.8)
			else:
				draw_rect(Rect2(sx - 5.0, shield_top + 24.0, 10.0, 88.0), Color(0.2, 0.75, 0.9, 0.25), false, 1.8)

		# 5. 1:1 地面危险区与走廊预警
		if phase == Phase.BULL_WINDUP:
			var prog := clampf(1.0 - phase_timer / 0.95, 0.0, 1.0)
			TelegraphBus.draw_corridor(self, Vector2(f * 48.0, -78.0), Vector2(f, 0.0), 660.0, 62.0, prog, TelegraphBus.SEM_RED)
		elif phase == Phase.HAMMER_SLAM:
			var prog := clampf(1.0 - phase_timer / 0.82, 0.0, 1.0)
			var rx := 0.0 if f > 0.0 else -330.0
			TelegraphBus.draw_aoe_box(self, Rect2(rx, -58.0, 330.0, 62.0), prog, TelegraphBus.SEM_RED, _anim_t)
		elif phase == Phase.SHIELD_BASH:
			var prog := clampf(1.0 - phase_timer / 0.66, 0.0, 1.0)
			var rx := 0.0 if f > 0.0 else -165.0
			TelegraphBus.draw_aoe_box(self, Rect2(rx, -135.0, 165.0, 138.0), prog, TelegraphBus.SEM_RED, _anim_t)

	func _draw_telegraph_overlay(overlay: CanvasItem) -> void:
		if hp <= 0 or stance_broken_timer > 0.0:
			return
		var host := overlay as Node2D
		var safe := TelegraphBus.clamp_world_to_safe_local(host, global_position + Vector2(0.0, -222.0))
		var pos: Vector2 = safe["pos"]
		var d := float(safe["dir"])
		match phase:
			Phase.BULL_WINDUP:
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_RED, 1.0 - phase_timer / 0.95, "冲锋引撞墙", 1.04, d)
			Phase.HAMMER_SLAM:
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_RED, 1.0 - phase_timer / 0.82, "裂地锤", 1.0, d)
			Phase.SHIELD_BASH:
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_RED, 1.0 - phase_timer / 0.66, "盾击", 0.96, d)
			Phase.MORTAR_VOLLEY:
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_BLU, 1.0 - phase_timer / 0.80, "电浆雨", 0.98, d)
			Phase.SHIELD_RECHARGE:
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_GRN, 1.0 - phase_timer / 2.2, "背击打断", 1.02, d)


# ==============================================================================
# B03 (S10): 「VALKYRIE-07 苍穹裂风使」 —— 六翼女武神 × 天坠断罪枪黄●交锋坠机大考
# ==============================================================================
class BossTempestValkyrie extends EnemyBase:
	signal boss_defeated

	enum Phase { IDLE_GROUND, AIR_HOVER, SIG_DIVE_AIM, SIG_DIVING, TWIN_LANCES, RAZOR_SWEEP, FEATHER_STORM, UPDRAFT_SPIN }

	var arena_min_x: float = 5180.0
	var arena_max_x: float = 6320.0
	var floor_y: float = 620.0
	var _bounds_init: bool = false

	var phase: Phase = Phase.IDLE_GROUND
	var phase_timer: float = 1.1
	var is_p2: bool = false
	var _cycle_idx: int = 0
	var _anim_t: float = 0.0
	var _air_elapsed: float = 0.0

	var wing_part: BossTitanMech.BossWeaponPart = null
	var wings_intact: bool = true
	var _dive_dir: Vector2 = Vector2.DOWN
	var _dive_target_world: Vector2 = Vector2.ZERO
	var _lances_fired: int = 0
	var _ribbon_trail: Array[Vector2] = []

	func set_arena_bounds(min_x: float, max_x: float) -> void:
		arena_min_x = min_x
		arena_max_x = max_x
		_bounds_init = true

	func _ready() -> void:
		super._ready()
		max_hp = 2150
		hp = max_hp
		is_elite = true
		is_boss = true
		uses_gravity = false
		collision_mask = 8
		has_stance_bar = true
		max_stance = 240.0
		stance = max_stance
		facing = -1.0
		floor_y = global_position.y

		if not _bounds_init:
			arena_min_x = global_position.x - 860.0
			arena_max_x = global_position.x + 260.0

		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(82.0, 154.0)
		col.shape = rect
		col.position = Vector2(0.0, -77.0)
		add_child(col)

		if not setup_boss_sprite("res://assets/sprites/boss/S10_VALKYRIE-07_苍穹裂风使_frames.tres", -85.6):
			var vis := Node2D.new()
			add_child(vis)
			sprite_node = vis

		wing_part = BossTitanMech.BossWeaponPart.new()
		wing_part.setup("六翼推进器", null, 320, Vector2(32.0, -118.0), Vector2(96.0, 88.0))
		wing_part.bar_color = Color(0.25, 0.96, 1.0)
		wing_part.part_destroyed.connect(_on_wings_destroyed)
		add_child(wing_part)

		_emit_hud(true)

	## 核心高潮机制：天坠螺旋断罪枪最后 0.38s 瞄准窗或俯冲全途中，玩家挥刀/E雷/子弹命中即触发黄●天坠弹反坠机!!
	func try_parry_melee(by_player: Node2D) -> bool:
		var in_parry_window := (phase == Phase.SIG_DIVING) or (phase == Phase.SIG_DIVE_AIM and phase_timer <= 0.38)
		if not in_parry_window or stance_broken_timer > 0.0:
			return false
		phase = Phase.IDLE_GROUND
		phase_timer = 1.2
		velocity = Vector2(-facing * 240.0, 320.0)
		AudioSynth.play_sfx("parry_clash", 0.95, 1.04, 1.0)
		GameManager.trigger_hitstop(0.11, 0.03)
		GameManager.request_shake(20.0, 0.34)
		VfxManager.spawn_pixelfx("crit_burst", global_position + Vector2(0, -72), 3.0)
		VfxManager.spawn_pixelfx("emp_nova", global_position + Vector2(0, -72), 2.7)
		VfxManager.spawn_sparks(global_position + Vector2(0, -72), TelegraphBus.COL_YEL, 34, 1.75, true)
		if is_instance_valid(by_player) and by_player.has_method("add_energy"):
			by_player.call("add_energy", 22.0)
		# 直接扣减 195 HP 并强制坠落地面进入 3.8s BREAK 瘫痪处决窗!
		hp = maxi(1, hp - 195)
		VfxManager.spawn_damage_number(global_position + Vector2(0, -120), 195, true, TelegraphBus.COL_YEL)
		stance = 0.0
		_on_stance_broken()
		stance_broken_timer = 3.8
		stun_timer = 3.8
		return true

	func _on_stance_broken() -> void:
		super._on_stance_broken()
		uses_gravity = true
		stance_broken_timer = 3.5
		stun_timer = 3.5
		phase = Phase.IDLE_GROUND
		phase_timer = 1.2

	func _physics_process(delta: float) -> void:
		if not _bounds_init and global_position.x > 10.0:
			arena_min_x = global_position.x - 860.0
			arena_max_x = global_position.x + 260.0
			floor_y = global_position.y
			_bounds_init = true

		if stance_broken_timer <= 0.0 and uses_gravity and phase != Phase.IDLE_GROUND:
			uses_gravity = false

		if is_instance_valid(wing_part):
			wing_part.position = Vector2(-facing * 32.0, -118.0)

		_ribbon_trail.push_front(global_position + Vector2(-facing * 18.0, -124.0))
		if _ribbon_trail.size() > 12:
			_ribbon_trail.resize(12)

		super._physics_process(delta)
		if hp > 0:
			_emit_hud(true)

	func _ai_tick(delta: float) -> void:
		update_boss_sprite(phase not in [Phase.IDLE_GROUND, Phase.AIR_HOVER])
		_anim_t += delta
		if not is_p2 and hp <= int(max_hp * 0.52):
			is_p2 = true
			AudioSynth.play_sfx("ult_trigger", 1.02, 1.12, 0.0)
			GameManager.request_shake(15.0, 0.32)
			VfxManager.spawn_sparks(global_position + Vector2(0, -90), VfxManager.COLOR_TECH_CYAN, 30, 1.5)

		if is_instance_valid(target_player) and phase in [Phase.IDLE_GROUND, Phase.AIR_HOVER]:
			var dx := target_player.global_position.x - global_position.x
			if absf(dx) > 14.0:
				facing = signf(dx)

		var max_air_sec := 6.5 if wings_intact else 3.5

		match phase:
			Phase.IDLE_GROUND:
				_air_elapsed = 0.0
				var gy := floor_y - global_position.y
				velocity.y = clampf(gy * 7.5, -420.0, 620.0)
				if is_instance_valid(target_player):
					var desired_x := clampf(target_player.global_position.x - facing * 280.0, arena_min_x + 90.0, arena_max_x - 90.0)
					velocity.x = move_toward(velocity.x, (desired_x - global_position.x) * 3.0, 750.0 * delta)
				phase_timer -= delta
				if phase_timer <= 0.0:
					_pick_next_move(max_air_sec)

			Phase.AIR_HOVER:
				_air_elapsed += delta
				var hover_y := floor_y - (210.0 if wings_intact else 130.0) + sin(_anim_t * 5.0) * 18.0
				velocity.y = (hover_y - global_position.y) * 5.5
				if is_instance_valid(target_player):
					var desired_x := clampf(target_player.global_position.x - facing * 340.0, arena_min_x + 110.0, arena_max_x - 110.0)
					velocity.x = lerp(velocity.x, clampf((desired_x - global_position.x) * 3.5, -320.0, 320.0), 5.0 * delta)
				phase_timer -= delta
				if _air_elapsed >= max_air_sec:
					# 严格执行滞空上限 <=6.5s，主动俯冲落地确保雷恩近战体验!
					_start_signature_dive()
				elif phase_timer <= 0.0:
					_pick_air_move()

			Phase.SIG_DIVE_AIM:
				velocity = velocity.move_toward(Vector2.ZERO, 950.0 * delta)
				if is_instance_valid(target_player) and phase_timer > 0.25:
					_dive_target_world = Vector2(clampf(target_player.global_position.x, arena_min_x + 70.0, arena_max_x - 70.0), floor_y)
					_dive_dir = (_dive_target_world - (global_position + Vector2(0, -64))).normalized()
					if absf(_dive_dir.x) > 0.05:
						facing = signf(_dive_dir.x)
				phase_timer -= delta
				if phase_timer <= 0.0:
					phase = Phase.SIG_DIVING
					phase_timer = 0.65
					AudioSynth.play_sfx("enemy_dash", 1.08, 1.18, 0.5)

			Phase.SIG_DIVING:
				phase_timer -= delta
				velocity = _dive_dir * 1160.0
				if is_instance_valid(target_player):
					var p_c := target_player.global_position + Vector2(0, -46)
					if p_c.distance_to(global_position + Vector2(facing * 24.0, -54.0)) <= 64.0:
						target_player.take_damage(52.0, Vector2(facing * 380.0, -250.0))
						_finish_dive_impact()
						return
				if global_position.y >= floor_y - 6.0 or phase_timer <= 0.0:
					global_position.y = floor_y
					_finish_dive_impact()

			Phase.TWIN_LANCES:
				velocity = velocity.move_toward(Vector2.ZERO, 800.0 * delta)
				phase_timer -= delta
				if _lances_fired == 0 and phase_timer <= 0.26:
					_lances_fired = 1
					_spawn_valkyrie_parry_lance(0.0)
				if phase_timer <= 0.0:
					if is_p2:
						_spawn_valkyrie_parry_lance(0.10)
					phase = Phase.IDLE_GROUND if global_position.y > floor_y - 60.0 else Phase.AIR_HOVER
					phase_timer = 1.05

			Phase.RAZOR_SWEEP:
				phase_timer -= delta
				if phase_timer > 0.42:
					# 0.76s 起手阶段
					var prep_y := floor_y - 26.0
					velocity = Vector2(0.0, (prep_y - global_position.y) * 8.0)
				else:
					velocity = Vector2(facing * 1050.0, 0.0)
					if is_instance_valid(target_player):
						var p_c := target_player.global_position + Vector2(0, -45)
						if p_c.distance_to(global_position + Vector2(0, -58)) <= 68.0 and fmod(phase_timer, 0.35) < delta * 2.0:
							target_player.take_damage(44.0, Vector2(facing * 340.0, -220.0))
				if phase_timer <= 0.0:
					velocity.x = 0.0
					phase = Phase.IDLE_GROUND
					phase_timer = 1.15

			Phase.FEATHER_STORM:
				velocity = velocity.move_toward(Vector2.ZERO, 800.0 * delta)
				phase_timer -= delta
				if phase_timer <= 0.0:
					_drop_feather_blades()
					phase = Phase.AIR_HOVER
					phase_timer = 1.0

			Phase.UPDRAFT_SPIN:
				velocity = Vector2.ZERO
				phase_timer -= delta
				if phase_timer <= 0.0:
					_do_updraft_spin()
					phase = Phase.AIR_HOVER
					phase_timer = 0.95

	func _pick_next_move(_max_air: float) -> void:
		_cycle_idx += 1
		if is_instance_valid(target_player) and absf(target_player.global_position.x - global_position.x) < 155.0 and (_cycle_idx % 3 == 0):
			phase = Phase.UPDRAFT_SPIN
			phase_timer = 0.68
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_RED, 1.08, -1.5)
			return
		if _cycle_idx % 3 == 1:
			phase = Phase.RAZOR_SWEEP
			phase_timer = 0.76 + 0.42
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_RED, 1.02, -1.5)
		elif _cycle_idx % 3 == 2:
			phase = Phase.TWIN_LANCES
			phase_timer = 0.72 + 0.26
			_lances_fired = 0
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_YEL, 1.0, -1.0)
		else:
			phase = Phase.AIR_HOVER
			phase_timer = 0.75

	func _pick_air_move() -> void:
		_cycle_idx += 1
		if _cycle_idx % 2 == 0:
			_start_signature_dive()
		else:
			phase = Phase.FEATHER_STORM
			phase_timer = 0.75
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_BLU, 1.04, -1.5)

	func _start_signature_dive() -> void:
		phase = Phase.SIG_DIVE_AIM
		phase_timer = 0.85
		if is_instance_valid(target_player):
			_dive_target_world = Vector2(clampf(target_player.global_position.x, arena_min_x + 70.0, arena_max_x - 70.0), floor_y)
		else:
			_dive_target_world = Vector2(global_position.x + facing * 220.0, floor_y)
		_dive_dir = (_dive_target_world - (global_position + Vector2(0, -64))).normalized()
		TelegraphBus.play_warn_sfx(TelegraphBus.SEM_YEL, 0.98, 0.0)

	func _finish_dive_impact() -> void:
		velocity = Vector2.ZERO
		AudioSynth.play_sfx("explode", 0.92, 1.02, -1.0)
		GameManager.request_shake(12.0, 0.20)
		VfxManager.spawn_pixelfx("skill_ground_slam", global_position, 2.2)
		VfxManager.spawn_sparks(global_position + Vector2(0, -24), TelegraphBus.COL_YEL, 18, 1.3)
		phase = Phase.IDLE_GROUND
		phase_timer = 1.25

	func _spawn_valkyrie_parry_lance(angle_offset: float) -> void:
		if get_parent() == null:
			return
		var muzzle := global_position + Vector2(facing * 42.0, -82.0)
		var aim := Vector2(facing, 0.0)
		if is_instance_valid(target_player):
			aim = ((target_player.global_position + Vector2(0, -48)) - muzzle).normalized().rotated(angle_offset)
		AudioSynth.play_sfx("heavy_laser", 1.25, 1.35, -2.0)
		var orb := ParryOrbNode.new()
		orb.global_position = muzzle
		orb.visual_style = "LANCE"
		orb.speed = 680.0
		orb.velocity_vec = aim * orb.speed
		orb.player_damage = 40.0
		orb.reflect_damage = 170
		orb.reflect_stance_damage = 135.0
		orb.source_boss = self
		orb.target_player = target_player
		get_parent().add_child(orb)

	func _drop_feather_blades() -> void:
		var canvas := VfxManager.get_canvas()
		if canvas == null or not is_instance_valid(target_player):
			return
		AudioSynth.play_sfx("missile_launch", 1.15, 1.25, -2.0)
		var bx := target_player.global_position.x
		var count := 4 if is_p2 else 3
		for i in range(count):
			var strike := BossTitanMech.BossArtilleryStrike.new()
			strike.global_position = Vector2(clampf(bx + float(i - count / 2) * 155.0, arena_min_x + 55.0, arena_max_x - 55.0), floor_y)
			strike.player_ref = target_player
			strike.setup_delay(float(i) * 0.14)
			canvas.add_child(strike)

	func _do_updraft_spin() -> void:
		AudioSynth.play_sfx("dash", 1.15, 1.25, -0.5)
		VfxManager.spawn_pixelfx("skill_rising_pillar", global_position, 2.3)
		VfxManager.spawn_sparks(global_position + Vector2(0, -75), VfxManager.COLOR_TECH_CYAN, 22, 1.4)
		if is_instance_valid(target_player):
			if target_player.global_position.distance_to(global_position) <= 170.0:
				var push := signf(target_player.global_position.x - global_position.x)
				if push == 0.0:
					push = -facing
				target_player.take_damage(38.0, Vector2(push * 360.0, -290.0))

	func _on_wings_destroyed() -> void:
		wings_intact = false
		VfxManager.spawn_pixelfx("plasma_boom", global_position + Vector2(-facing * 32.0, -118.0), 2.7)
		VfxManager.spawn_sparks(global_position + Vector2(-facing * 32.0, -118.0), TelegraphBus.COL_YEL, 30, 1.6, true)
		AudioSynth.play_sfx("explode", 0.85, 0.95, 0.5)
		GameManager.request_shake(17.0, 0.30)
		take_damage(230, Vector2.ZERO, true, 0.25, 145.0, true, global_position.x)

	func _on_boss_defeated() -> void:
		remove_from_group("enemies")
		collision_layer = 0
		if is_instance_valid(wing_part):
			wing_part.queue_free()
		_emit_hud(false)
		GameManager.boss_mechanic_updated.emit("", Color.WHITE, -1.0)
		GameManager.register_kill(true)
		GameManager.award_run_chips(75)
		VfxManager.spawn_pixelfx("emp_nova", global_position + Vector2(0, -80), 3.6)
		VfxManager.spawn_pixelfx("plasma_boom", global_position + Vector2(0, -110), 3.4)
		AudioSynth.play_sfx("ult_boom", 0.85, 0.95, 1.0)
		GameManager.request_shake(24.0, 0.6)
		boss_defeated.emit()
		queue_free()

	func _emit_hud(vis: bool) -> void:
		var title := "VALKYRIE-07 苍穹裂风使 [P2 飓风神罚]" if is_p2 else "VALKYRIE-07 苍穹裂风使 // 磁浮天穹女武神"
		GameManager.boss_status_updated.emit(vis, title, maxi(0, hp), max_hp, stance, max_stance, stance_broken_timer > 0.0)
		if not vis:
			return
		if phase == Phase.SIG_DIVE_AIM or phase == Phase.SIG_DIVING:
			GameManager.boss_mechanic_updated.emit("🟡 天坠断罪枪：迎面挥刀 / E雷 / 点射弹反击落!", TelegraphBus.COL_YEL, 1.0)
		elif wings_intact:
			GameManager.boss_mechanic_updated.emit("🪽 六翼推进器完好 · 击毁可大幅削减滞空时间", VfxManager.COLOR_TECH_CYAN, float(wing_part.hp) / 320.0 if is_instance_valid(wing_part) else 1.0)
		else:
			GameManager.boss_mechanic_updated.emit("💥 六翼折翼重创 · 滞空上限已压制至 3.5s", TelegraphBus.COL_YEL, 0.0)

	func _draw() -> void:
		if hp <= 0:
			return
		var f := facing
		var flap := sin(_anim_t * 9.0) * 0.14
		var kneel := 26.0 if stance_broken_timer > 0.0 else 0.0

		# 1. 流金全息女武神飘带尾迹
		if _ribbon_trail.size() >= 2:
			var pts := PackedVector2Array()
			for i in range(_ribbon_trail.size()):
				pts.append(to_local(_ribbon_trail[i]) + Vector2(0, float(i) * 2.2))
			draw_polyline(pts, Color(1.0, 0.84, 0.22, 0.65), 4.5, true)

		if not boss_sprite_active():
			# 2. 六翼半透明青金等离子光羽 (折翼后剩残破三羽)
			var wing_count := 3 if wings_intact else 2
			var wing_root := Vector2(-f * 14.0, -112.0 + kneel)
			for i in range(wing_count):
				var base_ang := (-0.52 + float(i) * 0.42 + flap * (1.0 + float(i) * 0.3)) * (-f)
				var w_len := (118.0 - float(i) * 18.0) * (1.0 if wings_intact else 0.58)
				var dir_w := Vector2(-f, -0.35).normalized().rotated(base_ang * 0.45)
				var tip := wing_root + dir_w * w_len
				var side_n := Vector2(-dir_w.y, dir_w.x) * 14.0
				var feather := PackedVector2Array([wing_root, wing_root + dir_w * (w_len * 0.45) + side_n, tip, wing_root + dir_w * (w_len * 0.55) - side_n * 0.6])
				var f_col := Color(0.12, 0.94, 1.0, 0.55) if i % 2 == 0 else Color(1.0, 0.84, 0.22, 0.52)
				draw_colored_polygon(feather, f_col)
				draw_polyline(CyberUiTheme.close_poly(feather), Color.WHITE, 1.6, true)

			# 3. 银白流线女武神装甲修长机身与金环头冠
			draw_line(Vector2(-8.0, -54.0 + kneel), Vector2(-14.0, 0.0), Color(0.78, 0.86, 0.96), 8.0)
			draw_line(Vector2(8.0, -54.0 + kneel), Vector2(12.0, 0.0), Color(0.88, 0.94, 1.0), 8.0)
			var armor := PackedVector2Array([
				Vector2(-18.0, -124.0 + kneel),
				Vector2(18.0, -124.0 + kneel),
				Vector2(12.0, -54.0 + kneel),
				Vector2(-12.0, -54.0 + kneel),
			])
			draw_colored_polygon(armor, Color(0.86, 0.92, 1.0))
			draw_polyline(CyberUiTheme.close_poly(armor), Color(0.15, 0.85, 1.0), 2.2, true)
			draw_circle(Vector2(0.0, -96.0 + kneel), 7.5, TelegraphBus.COL_YEL)
			# 头盔与天使光环
			draw_circle(Vector2(0.0, -138.0 + kneel), 13.0, Color(0.90, 0.95, 1.0))
			draw_rect(Rect2(f * 3.0 - 7.0, -141.0 + kneel, 14.0, 5.0), Color(0.08, 0.95, 1.0), true)
			draw_arc(Vector2(0.0, -158.0 + kneel), 18.0, 0.0, TAU, 24, TelegraphBus.COL_YEL, 2.4, true)

			# 4. 螺旋苍穹骑枪 (天坠断罪时闪耀纯金黄●辉光!)
			var lance_dir := _dive_dir if (phase in [Phase.SIG_DIVE_AIM, Phase.SIG_DIVING]) else Vector2(f, 0.06)
			var lance_base := Vector2(f * 6.0, -88.0 + kneel)
			var lance_tip := lance_base + lance_dir * 86.0
			var lance_col := TelegraphBus.COL_YEL if (phase in [Phase.SIG_DIVE_AIM, Phase.SIG_DIVING]) else Color(0.35, 0.96, 1.0)
			draw_colored_polygon(PackedVector2Array([
				lance_base - lance_dir.orthogonal() * 9.0,
				lance_tip,
				lance_base + lance_dir.orthogonal() * 9.0,
			]), lance_col)
			draw_line(lance_base - lance_dir * 26.0, lance_tip, Color.WHITE, 2.6, true)

		# 5. 1:1 真实危险走廊预警
		if phase == Phase.SIG_DIVE_AIM:
			var prog := clampf(1.0 - phase_timer / 0.85, 0.0, 1.0)
			var dist_d := (global_position + Vector2(0, -64)).distance_to(_dive_target_world)
			TelegraphBus.draw_corridor(self, Vector2(0, -64), _dive_dir, dist_d + 40.0, 42.0, prog, TelegraphBus.SEM_YEL)
		elif phase == Phase.RAZOR_SWEEP and phase_timer > 0.42:
			var prog := clampf(1.0 - (phase_timer - 0.42) / 0.76, 0.0, 1.0)
			TelegraphBus.draw_corridor(self, Vector2(0, -58), Vector2(f, 0.0), 760.0, 48.0, prog, TelegraphBus.SEM_RED)
		elif phase == Phase.UPDRAFT_SPIN:
			var prog := clampf(1.0 - phase_timer / 0.68, 0.0, 1.0)
			TelegraphBus.draw_aoe_box(self, Rect2(-168.0, -160.0, 336.0, 164.0), prog, TelegraphBus.SEM_RED, _anim_t)

	func _draw_telegraph_overlay(overlay: CanvasItem) -> void:
		if hp <= 0 or stance_broken_timer > 0.0:
			return
		var host := overlay as Node2D
		var safe := TelegraphBus.clamp_world_to_safe_local(host, global_position + Vector2(0.0, -188.0))
		var pos: Vector2 = safe["pos"]
		var d := float(safe["dir"])
		match phase:
			Phase.SIG_DIVE_AIM, Phase.SIG_DIVING:
				var prog := 1.0 if phase == Phase.SIG_DIVING else clampf(1.0 - phase_timer / 0.85, 0.0, 1.0)
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_YEL, prog, "天坠弹反!", 1.10, d)
			Phase.TWIN_LANCES:
				if phase_timer > 0.26:
					TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_YEL, 1.0 - (phase_timer - 0.26) / 0.72, "光梭弹反", 1.0, d)
			Phase.RAZOR_SWEEP:
				if phase_timer > 0.42:
					TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_RED, 1.0 - (phase_timer - 0.42) / 0.76, "掠袭起跳", 1.0, d)
			Phase.FEATHER_STORM:
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_BLU, 1.0 - phase_timer / 0.75, "羽刃雨", 0.98, d)
			Phase.UPDRAFT_SPIN:
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_RED, 1.0 - phase_timer / 0.68, "旋风远离", 0.98, d)


# ==============================================================================
# B04 专属翡翠水晶卫队子机 (110 HP 独立可锁定，支持发射 MODE_DRONE_RETURN 黄球与矩阵连线!)
# ==============================================================================
class CarrierGuardDrone extends Area2D:
	signal drone_destroyed(drone: CarrierGuardDrone)

	var max_hp: int = 110
	var hp: int = 110
	var orbit_offset: Vector2 = Vector2.ZERO
	var host_carrier: Node2D = null
	var matrix_linked: bool = false
	var _t: float = 0.0
	var _flash: float = 0.0

	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		add_to_group("enemies")
		var cs := CollisionShape2D.new()
		var cir := CircleShape2D.new()
		cir.radius = 34.0
		cs.shape = cir
		add_child(cs)

	func _process(delta: float) -> void:
		_t += delta * 4.5
		if _flash > 0.0:
			_flash -= delta
		if is_instance_valid(host_carrier):
			var goal := host_carrier.global_position + orbit_offset + Vector2(sin(_t * 0.7) * 14.0, cos(_t) * 12.0)
			global_position = global_position.lerp(goal, 7.5 * delta)
		queue_redraw()

	func take_damage(amount: int, _k: Vector2 = Vector2.ZERO, is_crit: bool = false, _s: float = 0.0, _sd: float = 0.0, _b: bool = false, _sx: float = 0.0) -> void:
		if hp <= 0:
			return
		hp -= amount
		_flash = 0.07
		GameManager.register_hit(1)
		VfxManager.spawn_damage_number(global_position + Vector2(0, -36), amount, is_crit, TelegraphBus.COL_GRN)
		if hp <= 0:
			_explode()

	func _explode() -> void:
		collision_layer = 0
		remove_from_group("enemies")
		VfxManager.spawn_pixelfx("emp_nova", global_position, 2.0)
		VfxManager.spawn_sparks(global_position, TelegraphBus.COL_GRN, 18, 1.3, true)
		AudioSynth.play_sfx("explode", 1.05, 1.18, -2.5)
		drone_destroyed.emit(self)
		queue_free()

	func _draw() -> void:
		var col := Color.WHITE if _flash > 0.0 else (TelegraphBus.COL_GRN if matrix_linked else Color(0.25, 0.95, 0.85))
		var dm := PackedVector2Array([Vector2(0, -28), Vector2(24, 0), Vector2(0, 28), Vector2(-24, 0)])
		draw_colored_polygon(dm, Color(0.05, 0.18, 0.15, 0.92))
		draw_polyline(CyberUiTheme.close_poly(dm), col, 2.6, true)
		draw_circle(Vector2.ZERO, 8.0, col)
		draw_rect(Rect2(-26.0, -40.0, 52.0, 5.0), Color(0.03, 0.05, 0.08, 0.9), true)
		draw_rect(Rect2(-25.0, -39.0, 50.0 * clampf(float(hp) / float(max_hp), 0.0, 1.0), 3.5), TelegraphBus.COL_GRN, true)


# ==============================================================================
# B04 (S15): 「ARCADIA-X 神圣蜂巢母舰」 —— 绿✚三角共鸣断链反噬 × 子机折返黄球 × V字剪刀交叉激光
# ==============================================================================
class BossArcadiaCarrier extends EnemyBase:
	signal boss_defeated

	enum Phase { IDLE_FLOAT, SIG_TRINITY_MATRIX, ION_PILLARS, DRONE_PARRY_ORB, SCISSOR_CHARGE, SCISSOR_SWEEP }

	var arena_min_x: float = 5180.0
	var arena_max_x: float = 6320.0
	var floor_y: float = 620.0
	var _bounds_init: bool = false

	var phase: Phase = Phase.IDLE_FLOAT
	var phase_timer: float = 1.3
	var is_p2: bool = false
	var _cycle_idx: int = 0
	var _anim_t: float = 0.0

	var hatch_part: BossTitanMech.BossWeaponPart = null
	var hatch_broken: bool = false
	var drones: Array[CarrierGuardDrone] = []
	var _matrix_drones_lost: int = 0
	var _scissor_u: float = 0.0
	var _scissor_hit_icd: float = 0.0

	func set_arena_bounds(min_x: float, max_x: float) -> void:
		arena_min_x = min_x
		arena_max_x = max_x
		_bounds_init = true

	func _ready() -> void:
		super._ready()
		max_hp = 2600
		hp = max_hp
		is_elite = true
		is_boss = true
		uses_gravity = false
		collision_mask = 0
		has_stance_bar = true
		max_stance = 280.0
		stance = max_stance
		floor_y = global_position.y
		global_position.y = floor_y - 165.0

		if not _bounds_init:
			arena_min_x = global_position.x - 860.0
			arena_max_x = global_position.x + 260.0

		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(186.0, 128.0)
		col.shape = rect
		col.position = Vector2(0.0, -64.0)
		add_child(col)

		if not setup_boss_sprite("res://assets/sprites/boss/S15_ARCADIA-X_神圣蜂巢母舰_frames.tres", -104.8):
			var vis := Node2D.new()
			add_child(vis)
			sprite_node = vis

		hatch_part = BossTitanMech.BossWeaponPart.new()
		hatch_part.setup("机腹陶瓷闸门", null, 380, Vector2(0.0, -34.0), Vector2(126.0, 68.0))
		hatch_part.bar_color = Color(1.0, 0.82, 0.28)
		hatch_part.part_destroyed.connect(_on_hatch_destroyed)
		add_child(hatch_part)

		call_deferred("_replenish_drones", 2)
		_emit_hud(true)

	func take_damage(amount: int, knockback: Vector2, is_crit: bool = false, hit_stun: float = 0.05, stance_dmg: float = 14.0, bypass_frontal_shield: bool = false, source_x: float = -99999.0) -> void:
		var adj_amt := amount
		var adj_stance := stance_dmg
		# 机腹闸门击碎后，核心永久暴露承受 +25% 伤害!
		if hatch_broken:
			adj_amt = int(roundf(float(adj_amt) * 1.25))
		# 三位一体绿盾矩阵维持期间减伤 75% (必须先打爆子机/弹反子机黄球/击发EMP电桩断链!)
		if phase == Phase.SIG_TRINITY_MATRIX and stance_broken_timer <= 0.0 and not bypass_frontal_shield:
			adj_amt = maxi(1, int(roundf(float(adj_amt) * 0.25)))
			adj_stance *= 0.25
			AudioSynth.play_sfx("shield_clang", 1.25, 1.35, -5.0)
		super.take_damage(adj_amt, Vector2.ZERO, is_crit or hatch_broken, hit_stun, adj_stance, true, source_x)

	## 响应 A04 场地「EMP过载电桩」交互：一键震碎所有翡翠卫队并直接引爆矩阵反噬!
	func on_polarity_pillar_triggered(_pillar_mode: String) -> void:
		var alive_copy := drones.duplicate()
		for d in alive_copy:
			if is_instance_valid(d) and d.hp > 0:
				d._explode()
		if phase == Phase.SIG_TRINITY_MATRIX:
			_trigger_matrix_backlash()

	## 子机发射的 MODE_DRONE_RETURN 黄球弹反命中子机后，同步连锁重创母舰!
	func on_parry_orb_reflected_hit(_hit_node: Node2D, _orb: ParryOrbNode) -> void:
		take_damage(165, Vector2.ZERO, true, 0.25, 130.0, true, global_position.x)

	func _replenish_drones(target_count: int) -> void:
		_clean_drone_list()
		if get_parent() == null or hp <= 0:
			return
		var offsets := [Vector2(-155.0, -35.0), Vector2(155.0, -35.0), Vector2(0.0, -148.0)]
		while drones.size() < target_count:
			var idx := drones.size()
			var d := CarrierGuardDrone.new()
			d.host_carrier = self
			d.orbit_offset = offsets[idx % offsets.size()]
			d.global_position = global_position + d.orbit_offset
			d.matrix_linked = (phase == Phase.SIG_TRINITY_MATRIX)
			d.drone_destroyed.connect(_on_guard_drone_destroyed)
			get_parent().add_child(d)
			drones.append(d)

	func _clean_drone_list() -> void:
		var valid: Array[CarrierGuardDrone] = []
		for d in drones:
			if is_instance_valid(d) and d.hp > 0:
				valid.append(d)
		drones = valid

	func _on_guard_drone_destroyed(_d: CarrierGuardDrone) -> void:
		_clean_drone_list()
		if phase == Phase.SIG_TRINITY_MATRIX:
			_matrix_drones_lost += 1
			if _matrix_drones_lost >= 2 or drones.is_empty():
				_trigger_matrix_backlash()

	func _trigger_matrix_backlash() -> void:
		for d in drones:
			if is_instance_valid(d):
				d.matrix_linked = false
		phase = Phase.IDLE_FLOAT
		phase_timer = 1.4
		AudioSynth.play_sfx("emp_blast", 0.90, 1.0, 1.0)
		GameManager.trigger_hitstop(0.10, 0.03)
		GameManager.request_shake(20.0, 0.36)
		VfxManager.spawn_pixelfx("emp_nova", global_position + Vector2(0, -64), 3.2)
		VfxManager.spawn_pixelfx("chain_zap", global_position + Vector2(0, -64), 3.0)
		hp = maxi(1, hp - 260)
		VfxManager.spawn_damage_number(global_position + Vector2(0, -130), 260, true, TelegraphBus.COL_GRN)
		stance = 0.0
		_on_stance_broken()
		stance_broken_timer = 4.0
		stun_timer = 4.0

	func _on_stance_broken() -> void:
		super._on_stance_broken()
		stance_broken_timer = 3.8
		stun_timer = 3.8
		phase = Phase.IDLE_FLOAT
		phase_timer = 1.3

	func _physics_process(delta: float) -> void:
		if not _bounds_init and global_position.x > 10.0:
			arena_min_x = global_position.x - 860.0
			arena_max_x = global_position.x + 260.0
			_bounds_init = true
		if _scissor_hit_icd > 0.0:
			_scissor_hit_icd -= delta

		# 破防坠落至低空 (floor_y - 42px)，确保雷恩平地挥刀痛快暴打暴露核心!
		if stance_broken_timer > 0.0:
			global_position.y = move_toward(global_position.y, floor_y - 42.0, 420.0 * delta)

		super._physics_process(delta)
		if hp > 0:
			_emit_hud(true)

	func _ai_tick(delta: float) -> void:
		update_boss_sprite(phase != Phase.IDLE_FLOAT)
		_anim_t += delta
		_clean_drone_list()
		if not is_p2 and hp <= int(max_hp * 0.52):
			is_p2 = true
			AudioSynth.play_sfx("ult_trigger", 0.95, 1.05, 0.0)
			GameManager.request_shake(16.0, 0.35)
			_start_trinity_matrix()
			return

		var target_hover_y := floor_y - 175.0 + sin(_anim_t * 2.8) * 14.0
		velocity.y = (target_hover_y - global_position.y) * 4.2

		match phase:
			Phase.IDLE_FLOAT:
				var center_x := (arena_min_x + arena_max_x) * 0.5 + sin(_anim_t * 1.1) * 210.0
				velocity.x = lerp(velocity.x, clampf((center_x - global_position.x) * 2.2, -190.0, 190.0), 4.0 * delta)
				phase_timer -= delta
				if phase_timer <= 0.0:
					_pick_next_move()

			Phase.SIG_TRINITY_MATRIX:
				var mid_x := (arena_min_x + arena_max_x) * 0.5
				velocity.x = (mid_x - global_position.x) * 2.5
				phase_timer -= delta
				if phase_timer <= 0.0:
					for d in drones:
						if is_instance_valid(d):
							d.matrix_linked = false
					_unleash_matrix_nova()
					phase = Phase.IDLE_FLOAT
					phase_timer = 1.4

			Phase.ION_PILLARS:
				velocity.x *= 0.85
				phase_timer -= delta
				if phase_timer <= 0.0:
					_spawn_ion_pillars()
					phase = Phase.IDLE_FLOAT
					phase_timer = 1.25

			Phase.DRONE_PARRY_ORB:
				velocity.x *= 0.85
				phase_timer -= delta
				if phase_timer <= 0.0:
					_fire_drone_return_orb()
					phase = Phase.IDLE_FLOAT
					phase_timer = 1.25

			Phase.SCISSOR_CHARGE:
				var mid_x := (arena_min_x + arena_max_x) * 0.5
				velocity.x = (mid_x - global_position.x) * 3.5
				phase_timer -= delta
				if phase_timer <= 0.0:
					phase = Phase.SCISSOR_SWEEP
					phase_timer = 1.10
					_scissor_u = 0.0
					AudioSynth.play_sfx("heavy_laser", 0.90, 1.0, 0.5)
					GameManager.request_shake(10.0, 0.25)

			Phase.SCISSOR_SWEEP:
				velocity.x = 0.0
				phase_timer -= delta
				_scissor_u = clampf(1.0 - phase_timer / 1.10, 0.0, 1.0)
				_check_scissor_beams_hit()
				if phase_timer <= 0.0:
					phase = Phase.IDLE_FLOAT
					phase_timer = 1.35

	func _pick_next_move() -> void:
		_cycle_idx += 1
		if drones.is_empty():
			_replenish_drones(3 if is_p2 else 2)
		if _cycle_idx % 4 == 0:
			_start_trinity_matrix()
		elif _cycle_idx % 3 == 1:
			phase = Phase.DRONE_PARRY_ORB
			phase_timer = 0.74
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_YEL, 1.0, -1.0)
		elif _cycle_idx % 3 == 2:
			phase = Phase.SCISSOR_CHARGE
			phase_timer = 0.80
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_RED, 0.98, -1.0)
		else:
			phase = Phase.ION_PILLARS
			phase_timer = 0.82
			TelegraphBus.play_warn_sfx(TelegraphBus.SEM_BLU, 1.0, -1.5)

	func _start_trinity_matrix() -> void:
		_replenish_drones(3)
		_matrix_drones_lost = 0
		for d in drones:
			if is_instance_valid(d):
				d.matrix_linked = true
		phase = Phase.SIG_TRINITY_MATRIX
		phase_timer = 4.2
		TelegraphBus.play_warn_sfx(TelegraphBus.SEM_GRN, 0.96, 0.0)

	func _unleash_matrix_nova() -> void:
		AudioSynth.play_sfx("ult_boom", 0.88, 0.96, 0.5)
		GameManager.request_shake(18.0, 0.35)
		VfxManager.spawn_pixelfx("skill_emp_dome", Vector2(global_position.x, floor_y), 3.4)
		if is_instance_valid(target_player) and target_player.global_position.y > floor_y - 115.0:
			target_player.take_damage(60.0, Vector2(0.0, -310.0))

	func _spawn_ion_pillars() -> void:
		var canvas := VfxManager.get_canvas()
		if canvas == null or not is_instance_valid(target_player):
			return
		var count := 5 if is_p2 else 4
		var span := (arena_max_x - arena_min_x - 160.0) / float(maxi(1, count - 1))
		for i in range(count):
			var strike := BossTitanMech.BossArtilleryStrike.new()
			var px := arena_min_x + 80.0 + float(i) * span + randf_range(-24.0, 24.0)
			strike.global_position = Vector2(clampf(px, arena_min_x + 50.0, arena_max_x - 50.0), floor_y)
			strike.player_ref = target_player
			strike.setup_delay(float(i) * 0.10)
			canvas.add_child(strike)

	func _fire_drone_return_orb() -> void:
		if get_parent() == null:
			return
		_clean_drone_list()
		var shooter: Node2D = drones[0] if not drones.is_empty() else self
		var muzzle := shooter.global_position
		var aim := Vector2.DOWN
		if is_instance_valid(target_player):
			aim = ((target_player.global_position + Vector2(0, -48)) - muzzle).normalized()
		AudioSynth.play_sfx("heavy_laser", 1.28, 1.36, -2.0)
		var orb := ParryOrbNode.new()
		orb.global_position = muzzle
		orb.mode = ParryOrbNode.OrbMode.MODE_DRONE_RETURN
		orb.visual_style = "ORB"
		orb.speed = 610.0
		orb.velocity_vec = aim * orb.speed
		orb.player_damage = 42.0
		orb.reflect_damage = 180
		orb.reflect_stance_damage = 140.0
		orb.source_boss = self
		orb.priority_return_target = shooter if shooter != self else null
		orb.target_player = target_player
		get_parent().add_child(orb)

	func _get_scissor_ray(side: float, u: float) -> Dictionary:
		var orig := global_position + Vector2(side * 104.0, -42.0)
		# 从外侧斜下 (0.95 rad) 向中心交叉剪合 (-0.35 rad)
		var ang := PI * 0.5 + side * lerpf(0.78, -0.34, u)
		return {"orig": orig, "dir": Vector2.from_angle(ang)}

	func _check_scissor_beams_hit() -> void:
		if _scissor_hit_icd > 0.0 or not is_instance_valid(target_player):
			return
		var p_c := target_player.global_position + Vector2(0, -46)
		for side in [-1.0, 1.0]:
			var ray := _get_scissor_ray(side, _scissor_u)
			var orig: Vector2 = ray["orig"]
			var dir: Vector2 = ray["dir"]
			var rel := p_c - orig
			var proj := rel.dot(dir)
			if proj > 0.0 and proj < 760.0 and absf(rel.cross(dir)) < 26.0:
				_scissor_hit_icd = 0.42
				target_player.take_damage(48.0, Vector2(side * -240.0, -200.0))
				return

	func _on_hatch_destroyed() -> void:
		hatch_broken = true
		VfxManager.spawn_pixelfx("barrel_boom", global_position + Vector2(0, -34), 2.8)
		VfxManager.spawn_sparks(global_position + Vector2(0, -34), TelegraphBus.COL_YEL, 30, 1.6, true)
		AudioSynth.play_sfx("explode", 0.80, 0.90, 0.5)
		GameManager.request_shake(18.0, 0.32)
		take_damage(240, Vector2.ZERO, true, 0.25, 145.0, true, global_position.x)

	func _on_boss_defeated() -> void:
		remove_from_group("enemies")
		collision_layer = 0
		if is_instance_valid(hatch_part):
			hatch_part.queue_free()
		for d in drones:
			if is_instance_valid(d):
				d.queue_free()
		_emit_hud(false)
		GameManager.boss_mechanic_updated.emit("", Color.WHITE, -1.0)
		GameManager.register_kill(true)
		GameManager.award_run_chips(85)
		VfxManager.spawn_pixelfx("barrel_boom", global_position + Vector2(0, -60), 3.8)
		VfxManager.spawn_pixelfx("emp_nova", global_position + Vector2(0, -70), 3.6)
		AudioSynth.play_sfx("ult_boom", 0.78, 0.88, 1.0)
		GameManager.request_shake(26.0, 0.65)
		boss_defeated.emit()
		queue_free()

	func _emit_hud(vis: bool) -> void:
		var title := "ARCADIA-X 神圣蜂巢母舰 [P2 圣殿矩阵]" if is_p2 else "ARCADIA-X 神圣蜂巢母舰 // 翡翠蜂巢空母"
		GameManager.boss_status_updated.emit(vis, title, maxi(0, hp), max_hp, stance, max_stance, stance_broken_timer > 0.0)
		if not vis:
			return
		if phase == Phase.SIG_TRINITY_MATRIX:
			var prog := clampf(1.0 - phase_timer / 4.2, 0.0, 1.0)
			GameManager.boss_mechanic_updated.emit("🟢 三位一体绿盾矩阵：速拆2台子机或击发EMP电桩断链!", TelegraphBus.COL_GRN, prog)
		elif not hatch_broken:
			GameManager.boss_mechanic_updated.emit("🎯 机腹陶瓷闸门完好 · 击碎永久暴露核心(+25%易伤)", TelegraphBus.COL_YEL, float(hatch_part.hp) / 380.0 if is_instance_valid(hatch_part) else 1.0)
		else:
			GameManager.boss_mechanic_updated.emit("💥 核心完全暴露 (+25%全易伤) · 弹反子机黄球秒拆卫队", TelegraphBus.COL_GRN, 0.0)

	func _draw() -> void:
		if hp <= 0:
			return
		var c := Vector2(0.0, -68.0)
		var gold := Color(0.96, 0.80, 0.30)
		var ivory := Color(0.92, 0.94, 0.98)
		var em := TelegraphBus.COL_GRN

		# 1. 三位一体翡翠能量三角矩阵光束
		if phase == Phase.SIG_TRINITY_MATRIX:
			for i in range(drones.size()):
				var d := drones[i]
				if is_instance_valid(d):
					var dl := to_local(d.global_position)
					draw_line(c, dl, Color(em.r, em.g, em.b, 0.42), 10.0, true)
					draw_line(c, dl, Color.WHITE, 2.8, true)
					var next_d := drones[(i + 1) % drones.size()]
					if is_instance_valid(next_d) and next_d != d:
						draw_line(dl, to_local(next_d.global_position), Color(em.r, em.g, em.b, 0.78), 3.5, true)

		# 2. 舰体背部旋转黄金神圣几何星环
		draw_arc(c, 118.0, _anim_t * 0.8, _anim_t * 0.8 + PI * 1.65, 36, Color(gold.r, gold.g, gold.b, 0.65), 3.0, true)
		draw_arc(c, 106.0, -_anim_t * 1.2, -_anim_t * 1.2 + PI * 1.35, 32, Color(em.r, em.g, em.b, 0.55), 2.2, true)

		if not boss_sprite_active():
			# 3. 象牙白瓷镶金八角神圣几何母舰装甲外壳
			var hull := PackedVector2Array([
				c + Vector2(-128.0, -8.0),
				c + Vector2(-78.0, -52.0),
				c + Vector2(78.0, -52.0),
				c + Vector2(128.0, -8.0),
				c + Vector2(96.0, 38.0),
				c + Vector2(-96.0, 38.0),
			])
			draw_colored_polygon(hull, ivory if flash_timer <= 0.0 else Color.WHITE)
			draw_polyline(CyberUiTheme.close_poly(hull), gold, 3.6, true)
			# 左右鎏金浮游炮翼尖
			for s in [-1.0, 1.0]:
				draw_rect(Rect2(c.x + s * 104.0 - 14.0, c.y + 8.0, 28.0, 24.0), Color(0.18, 0.22, 0.30), true)
				draw_rect(Rect2(c.x + s * 104.0 - 14.0, c.y + 8.0, 28.0, 24.0), gold, false, 2.0)

			# 4. 中央九透镜翡翠复眼与机腹暴露炉心
			draw_circle(c, 28.0, Color(0.04, 0.16, 0.14))
			draw_arc(c, 28.0, 0.0, TAU, 24, gold, 2.8, true)
			draw_circle(c, 16.0, em if not hatch_broken else TelegraphBus.COL_RED)
			draw_circle(c + Vector2(sin(_anim_t * 3.0) * 4.0, 0.0), 6.5, Color.WHITE)
			if hatch_broken:
				draw_circle(Vector2(0.0, -32.0), 18.0, Color(1.0, 0.25, 0.35, 0.7 + 0.25 * sin(_anim_t * 14.0)))
				draw_circle(Vector2(0.0, -32.0), 8.5, Color.WHITE)

		# 5. 双轨 V 字剪刀交叉切割光束 1:1 扇形锥与等离子激光束
		if phase == Phase.SCISSOR_CHARGE:
			var prog := clampf(1.0 - phase_timer / 0.80, 0.0, 1.0)
			for side in [-1.0, 1.0]:
				var orig := Vector2(side * 104.0, -42.0)
				TelegraphBus.draw_fan_cone(self, orig, Vector2.DOWN, side * 0.78, -side * 0.34, 620.0, prog, TelegraphBus.SEM_RED)
		elif phase == Phase.SCISSOR_SWEEP:
			for side in [-1.0, 1.0]:
				var ray := _get_scissor_ray(side, _scissor_u)
				var orig_l := to_local(ray["orig"])
				var end_l := orig_l + (ray["dir"] as Vector2) * 760.0
				draw_line(orig_l, end_l, Color(1.0, 0.18, 0.42, 0.48), 32.0)
				draw_line(orig_l, end_l, Color(0.2, 0.98, 0.85, 0.95), 14.0)
				draw_line(orig_l, end_l, Color.WHITE, 5.5)

	func _draw_telegraph_overlay(overlay: CanvasItem) -> void:
		if hp <= 0 or stance_broken_timer > 0.0:
			return
		var host := overlay as Node2D
		var safe := TelegraphBus.clamp_world_to_safe_local(host, global_position + Vector2(0.0, -158.0))
		var pos: Vector2 = safe["pos"]
		var d := float(safe["dir"])
		match phase:
			Phase.SIG_TRINITY_MATRIX:
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_GRN, 1.0 - phase_timer / 4.2, "断绿链/电桩", 1.08, d)
			Phase.DRONE_PARRY_ORB:
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_YEL, 1.0 - phase_timer / 0.74, "弹反炸子机", 1.02, d)
			Phase.SCISSOR_CHARGE:
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_RED, 1.0 - phase_timer / 0.80, "交叉激光", 1.04, d)
			Phase.ION_PILLARS:
				TelegraphBus.draw_badge(overlay, pos, TelegraphBus.SEM_BLU, 1.0 - phase_timer / 0.82, "光柱阵", 0.98, d)
