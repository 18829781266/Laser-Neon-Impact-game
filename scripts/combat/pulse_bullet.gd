extends Area2D
class_name PulseBullet
## 全像素精灵表化多形态脉冲弹 / 散射激光[S] / 连锁电弧弹[E] / 高真实感热熔火箭[R] 与 雷恩过载剑气波

const SHADER_ROCKET_PLUME := preload("res://assets/shaders/rocket_plume.gdshader")
# 步枪两发弹反计数有效期：VALKYRIE 弹反窗为瞄准末 0.38s + 俯冲 0.65s ≈ 1.03s，取 1.1s 覆盖全窗内两发
const PARRY_RIFLE_HIT_WINDOW_SEC := 1.1

var direction: Vector2 = Vector2.RIGHT
var speed: float = 1180.0
var damage: int = 18
var stance_damage: float = 10.0
var is_crit: bool = false
var pierce_left: int = 0
var weapon_mode: String = "" # "" | "S" | "E" | "R" | "SWORD_BEAM" | "FLAME_BLADE"
var bypass_shield: bool = false
var trigger_leech: bool = false
var trigger_cryo: bool = false
var distance_damage_boost: bool = false
var shotgun_falloff: bool = false
var acid_bullet: bool = false
var chrono_slow: bool = false
var weakpoint_scope: bool = false
var rail_charge_boom: bool = false
var owner_player: Node2D = null

var _spawn_pos: Vector2 = Vector2.ZERO

var _life: float = 1.15
var _t: float = 0.0
var _hit_ids: Dictionary = {}
var _use_sleek_lance: bool = false
var _is_thermal_rocket: bool = false
var _rocket_cur_speed: float = 520.0
var _rocket_max_speed: float = 1380.0
var _rocket_wobble_seed: float = 0.0
var _plume_rect: ColorRect = null
var _plume_mat: ShaderMaterial = null
var _rocket_trail: ThermalRocketTrailVfx = null

func _ready() -> void:
	collision_layer = 4
	collision_mask = 2 | 16 # 2: Enemies & Boss Parts, 16: Destructible Stage Props
	monitoring = true
	monitorable = false
	z_index = 40

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	if weapon_mode == "SWORD_BEAM":
		rect.size = Vector2(46.0, 38.0)
	elif weapon_mode == "FLAME_BLADE":
		rect.size = Vector2(44.0, 86.0)
	elif weapon_mode == "R":
		rect.size = Vector2(38.0, 20.0)
	else:
		rect.size = Vector2(30.0, 14.0)
	shape.shape = rect
	add_child(shape)

	_spawn_pos = global_position
	rotation = direction.angle()
	_attach_pixel_projectile_sprite()

	body_entered.connect(_on_target_hit)
	area_entered.connect(_on_target_hit)

func _exit_tree() -> void:
	if is_instance_valid(_rocket_trail):
		_rocket_trail.detach_from_rocket()

func _attach_pixel_projectile_sprite() -> void:
	match weapon_mode:
		"R":
			_use_sleek_lance = false
			_is_thermal_rocket = true
			_life = 1.45
			_rocket_cur_speed = 540.0
			_rocket_max_speed = maxf(1380.0, speed * 1.20)
			_rocket_wobble_seed = randf_range(0.0, TAU)
			VfxManager.attach_looping_pixelfx(self, "proj_rocket", 1.08, Color(1.22, 1.10, 1.02, 1.0))
			_setup_realistic_thermal_rocket()
		"SWORD_BEAM":
			_use_sleek_lance = false
			# 雷恩三连发发射旋转火焰齿轮。
			add_child(SwordGearVisual.new())
		"FLAME_BLADE":
			_use_sleek_lance = false
			# 重新设计的霓虹发魂斩新月剑气（无火箭！）。
			VfxManager.attach_looping_pixelfx(self, "proj_sword_beam", 1.18, Color(1.24, 1.04, 1.22, 1.0))
		_:
			# 所有枪械子弹（普通 / S散射分裂 / E电弧 / DRONE僚机）统一为完全相同的尖梭弹体大小与形状。
			_use_sleek_lance = false
			var pulse_visual := HoshinoPulseLanceVisual.new()
			pulse_visual.is_crit = is_crit
			if weapon_mode == "E":
				pulse_visual.mode_tint = Color(0.95, 1.04, 1.14, 1.0)
			elif weapon_mode == "DRONE":
				pulse_visual.mode_tint = Color(0.90, 1.06, 1.10, 1.0)
			add_child(pulse_visual)

func _setup_realistic_thermal_rocket() -> void:
	# pixelfx 已包含火箭弹体与喷焰时，不再叠加旧的 GPU 尾焰。
	if not VfxManager.has_pixelfx("proj_rocket"):
		_plume_mat = ShaderMaterial.new()
		_plume_mat.shader = SHADER_ROCKET_PLUME
		_plume_mat.set_shader_parameter("thrust", 0.72)
		_plume_rect = ColorRect.new()
		_plume_rect.size = Vector2(86.0, 42.0)
		_plume_rect.position = Vector2(-102.0, -21.0)
		_plume_rect.color = Color.WHITE
		_plume_rect.material = _plume_mat
		_plume_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_plume_rect)

	# 2. 世界空间独立残存浓烟与炽热熔渣火星拖尾 (火箭爆炸后仍会在空中自然翻卷滞留消散!)
	var canvas := VfxManager.get_canvas()
	if canvas != null:
		_rocket_trail = ThermalRocketTrailVfx.new()
		canvas.add_child(_rocket_trail)
		_rocket_trail.emit_launch_backblast(global_position - direction * 12.0, direction)

func _physics_process(delta: float) -> void:
	_life -= delta
	_t += delta
	if _life <= 0.0:
		if _is_thermal_rocket:
			_explode_rocket()
		queue_free()
		return

	if _is_thermal_rocket:
		# 真实火箭两段式助推加速：出膛 0.08s 固燃点火 -> 猛烈加速飙至超音速 + 细微推进器高频气动微振!
		var accel: float = 2800.0 if _t < 0.08 else 5200.0
		_rocket_cur_speed = minf(_rocket_max_speed, _rocket_cur_speed + accel * delta)
		var speed_u: float = clampf((_rocket_cur_speed - 500.0) / maxf(1.0, _rocket_max_speed - 500.0), 0.0, 1.0)
		var wobble_ang: float = sin(_t * 36.0 + _rocket_wobble_seed) * 0.022 * (1.0 - 0.55 * speed_u)
		var fly_dir: Vector2 = direction.rotated(wobble_ang)
		global_position += fly_dir * _rocket_cur_speed * delta
		rotation = fly_dir.angle()

		# 动态更新 GPU 马赫激波尾焰长度与推力亮度
		var thrust_val: float = lerpf(0.68, 1.32, speed_u) * (0.94 + 0.06 * sin(_t * 72.0))
		if _plume_mat:
			_plume_mat.set_shader_parameter("time_sec", _t)
			_plume_mat.set_shader_parameter("thrust", thrust_val)
		if _plume_rect:
			var plen: float = lerpf(56.0, 98.0, speed_u)
			_plume_rect.size = Vector2(plen, 42.0)
			_plume_rect.position = Vector2(-17.0 - plen, -21.0)

		if is_instance_valid(_rocket_trail):
			var nozzle_world: Vector2 = global_position - fly_dir * 19.0
			_rocket_trail.push_rocket_sample(nozzle_world, fly_dir, speed_u, delta)

		queue_redraw()
		return

	global_position += direction * speed * delta
	rotation = direction.angle()
	if _use_sleek_lance or weapon_mode == "FLAME_BLADE":
		queue_redraw()

func _draw() -> void:
	if _is_thermal_rocket:
		if not VfxManager.has_pixelfx("proj_rocket"):
			_draw_thermal_rocket_body()
		return
	if weapon_mode == "FLAME_BLADE":
		# 轻量发魂斩尾迹弧光，强化新月魂刃破空速度感（无任何烟球/火箭元素）。
		var shimmer := 0.78 + 0.22 * sin(_t * 42.0)
		for k in range(2):
			var ox := -18.0 - float(k) * 18.0
			var rad := 48.0 - float(k) * 7.0
			var alpha := (0.42 - float(k) * 0.16) * shimmer
			var col := Color(1.0, 0.24, 0.68, alpha) if k == 0 else Color(0.42, 0.92, 1.0, alpha)
			draw_arc(Vector2(ox - 24.0, 0.0), rad, -0.92, 0.92, 18, col, 3.2 - float(k), true)
		return
	if not _use_sleek_lance:
		return
	if weapon_mode == "DRONE":
		# 护航机专用小型青色针束，短尾迹不会与黄色弹反光球混淆。
		draw_line(Vector2(-29, 0), Vector2(-7, 0), Color(0.10, 0.70, 1.0, 0.16), 8, true)
		draw_line(Vector2(-24, 0), Vector2(2, 0), Color(0.18, 0.94, 1.0, 0.65), 3, true)
		draw_colored_polygon(PackedVector2Array([Vector2(13, 0), Vector2(1, -3.8), Vector2(-7, 0), Vector2(1, 3.8)]), Color(0.30, 1.10, 1.28))
		draw_line(Vector2(-5, 0), Vector2(12, 0), Color(1.3, 1.4, 1.4), 1.8, true)
		draw_circle(Vector2(-26 - fmod(_t * 100, 7), 0), 1.0, Color(0.25, 0.9, 1.0, 0.6))
		return

	# 1:1 还原图2流线型水平尖梭电光蓝等离子弹 (右端尖锐菱梭弹头 + 纯白高亮内核 + 水平渐变深蓝彗尾 + 尾端离子星点)
	var sc: float = 1.12 if weapon_mode == "E" else (0.90 if weapon_mode == "S" else (1.08 if is_crit else 1.0))
	var pulse: float = 1.0 + 0.07 * sin(_t * 58.0)
	var h_scale: float = sc * pulse
	var l_scale: float = sc

	# 1. 外层柔和宝蓝辉光晕底衬
	var halo_pts := PackedVector2Array([
		Vector2(21.0 * l_scale, 0.0),
		Vector2(5.0 * l_scale, -10.5 * h_scale),
		Vector2(-14.0 * l_scale, -5.8 * h_scale),
		Vector2(-50.0 * l_scale, -1.2 * h_scale),
		Vector2(-50.0 * l_scale, 1.2 * h_scale),
		Vector2(-14.0 * l_scale, 5.8 * h_scale),
		Vector2(5.0 * l_scale, 10.5 * h_scale),
	])
	draw_colored_polygon(halo_pts, Color(0.02, 0.44, 1.0, 0.24))

	# 2. 笔直修长水平渐变尾焰 (深钴蓝渐隐长尾 -> 亮电光蓝中尾)
	draw_line(Vector2(-52.0 * l_scale, 0.0), Vector2(-24.0 * l_scale, 0.0), Color(0.04, 0.42, 0.98, 0.42), 2.2 * h_scale, true)
	var tail_outer := PackedVector2Array([
		Vector2(6.0 * l_scale, -4.8 * h_scale),
		Vector2(-18.0 * l_scale, -3.2 * h_scale),
		Vector2(-46.0 * l_scale, 0.0),
		Vector2(-18.0 * l_scale, 3.2 * h_scale),
		Vector2(6.0 * l_scale, 4.8 * h_scale),
	])
	draw_colored_polygon(tail_outer, Color(0.03, 0.56, 1.0, 0.82))

	# 尾端分离式微型蓝色离子拖尾星点 (还原图2尾端细微像素光点细节!)
	var spark_shift: float = fmod(_t * 90.0, 8.0)
	draw_circle(Vector2((-50.0 - spark_shift) * l_scale, 0.0), 1.4 * sc, Color(0.18, 0.78, 1.0, 0.78))
	draw_circle(Vector2((-56.0 - spark_shift * 0.6) * l_scale, 0.0), 1.0 * sc, Color(0.10, 0.58, 1.0, 0.52))

	# 3. 尖梭泪滴形高亮青蓝等离子弹体主轮廓
	var body_pts := PackedVector2Array([
		Vector2(18.5 * l_scale, 0.0),
		Vector2(10.5 * l_scale, -4.4 * h_scale),
		Vector2(4.5 * l_scale, -6.4 * h_scale),
		Vector2(-4.5 * l_scale, -4.6 * h_scale),
		Vector2(-22.0 * l_scale, -1.6 * h_scale),
		Vector2(-32.0 * l_scale, 0.0),
		Vector2(-22.0 * l_scale, 1.6 * h_scale),
		Vector2(-4.5 * l_scale, 4.6 * h_scale),
		Vector2(4.5 * l_scale, 6.4 * h_scale),
		Vector2(10.5 * l_scale, 4.4 * h_scale),
	])
	draw_colored_polygon(body_pts, Color(0.06, 0.88, 1.18, 0.98))

	# 4. 次内层冰青高能包络
	var inner_cyan := PackedVector2Array([
		Vector2(16.5 * l_scale, 0.0),
		Vector2(5.5 * l_scale, -4.4 * h_scale),
		Vector2(-8.5 * l_scale, -2.0 * h_scale),
		Vector2(-16.0 * l_scale, 0.0),
		Vector2(-8.5 * l_scale, 2.0 * h_scale),
		Vector2(5.5 * l_scale, 4.4 * h_scale),
	])
	draw_colored_polygon(inner_cyan, Color(0.45, 1.08, 1.28, 0.98))

	# 5. 最内层炽白尖钻核心 (HDR > 1.0 触发柔和边缘霓虹辉光)
	var core_pts := PackedVector2Array([
		Vector2(14.5 * l_scale, 0.0),
		Vector2(6.0 * l_scale, -2.8 * h_scale),
		Vector2(-3.5 * l_scale, 0.0),
		Vector2(6.0 * l_scale, 2.8 * h_scale),
	])
	var core_col := Color(1.38, 1.36, 1.18, 1.0) if is_crit else Color(1.28, 1.36, 1.42, 1.0)
	draw_colored_polygon(core_pts, core_col)

	# 若为 [E] 电弧过载弹，附加紧贴水平弹体轴线的细微高频电丝 (绝不斜垂变形!)
	if weapon_mode == "E":
		var j1: float = sin(_t * 85.0) * 3.2 * h_scale
		var j2: float = cos(_t * 73.0) * 2.8 * h_scale
		var arc := PackedVector2Array([
			Vector2(12.0 * l_scale, 0.0),
			Vector2(2.0 * l_scale, j1),
			Vector2(-10.0 * l_scale, -j2),
			Vector2(-24.0 * l_scale, j1 * 0.5),
		])
		draw_polyline(arc, Color(0.78, 0.98, 1.35, 0.85), 1.3, true)

func _on_target_hit(target: Node) -> void:
	if target == null or _hit_ids.has(target.get_instance_id()):
		return
	if not target.has_method("take_damage"):
		return
	_hit_ids[target.get_instance_id()] = true

	if weapon_mode == "R":
		_explode_rocket()
		queue_free()
		return

	if weapon_mode == "FLAME_BLADE":
		var fpos := global_position
		VfxManager.spawn_pixelfx("crit_burst", fpos, 2.15, direction.x < 0.0, 0.0, Color(1.35, 0.55, 1.25, 1.0))
		VfxManager.spawn_sparks(fpos, Color(1.0, 0.24, 0.68), 16, 1.35, true)
		AudioSynth.play_sfx("sword_hit_heavy", 0.94, 1.06, -2.5)
		GameManager.request_shake(7.5, 0.14)
		for node in VfxManager.get_cached_combat_targets():
			if is_instance_valid(node) and node is Node2D and node.has_method("take_damage"):
				if (node as Node2D).global_position.distance_to(fpos) <= 130.0:
					node.take_damage(damage, direction * 280.0 + Vector2(0.0, -180.0), true, 0.22, stance_damage, true, fpos.x)
		queue_free()
		return

	# 支持星野远程子弹直接点射触发处于 黄●[反] 俯冲窗口的 Boss 弹反!
	if target.has_method("try_parry_melee"):
		if bypass_shield or is_crit:
			if bool(target.call("try_parry_melee", owner_player)):
				# 一击弹反成功也清掉普通计数，防止残留计数让下个窗口只需一发
				target.set_meta("parry_rifle_hits", 0)
				target.set_meta("parry_rifle_hit_time", -999.0)
				queue_free()
				return
		else:
			# 计数带游戏时钟时间戳（stage_time 暂停不走）：超窗的旧命中不算数
			var now_sec := GameManager.stage_time
			var cur_p := int(target.get_meta("parry_rifle_hits", 0))
			if now_sec - float(target.get_meta("parry_rifle_hit_time", -999.0)) > PARRY_RIFLE_HIT_WINDOW_SEC:
				cur_p = 0
			cur_p += 1
			target.set_meta("parry_rifle_hits", cur_p)
			target.set_meta("parry_rifle_hit_time", now_sec)
			if cur_p >= 2 and bool(target.call("try_parry_melee", owner_player)):
				target.set_meta("parry_rifle_hits", 0)
				target.set_meta("parry_rifle_hit_time", -999.0)
				queue_free()
				return

	var eff_dmg: int = damage
	var travel_d: float = global_position.distance_to(_spawn_pos)
	if shotgun_falloff:
		var s_mult: float = 2.0 if travel_d <= 220.0 else lerpf(1.0, 0.55, clampf((travel_d - 220.0) / 300.0, 0.0, 1.0))
		eff_dmg = int(roundf(float(eff_dmg) * s_mult))
	if distance_damage_boost:
		var dist_mult: float = 1.0 + clampf(travel_d / 750.0, 0.0, 0.45)
		eff_dmg = int(roundf(float(eff_dmg) * dist_mult))

	var eff_crit: bool = is_crit
	var eff_bypass: bool = bypass_shield
	if weakpoint_scope and not target.is_in_group("destructibles") and is_instance_valid(owner_player) and owner_player.has_method("consume_weakpoint_hit"):
		if bool(owner_player.call("consume_weakpoint_hit", target.get_instance_id(), (target as Node2D).global_position)):
			eff_crit = true
			eff_bypass = true
			eff_dmg = int(roundf(float(eff_dmg) * 1.65))

	var knock := direction * (220.0 if weapon_mode == "SWORD_BEAM" else 135.0) + Vector2(0.0, -35.0)
	target.take_damage(eff_dmg, knock, eff_crit, 0.05, stance_damage, eff_bypass, global_position.x)

	if not target.is_in_group("destructibles"):
		if acid_bullet and target.has_method("apply_acid"):
			target.call("apply_acid", 1)
		if chrono_slow and target.has_method("apply_slow"):
			target.call("apply_slow", 0.70, 2.2)

	if rail_charge_boom and not target.is_in_group("destructibles"):
		var bpos: Vector2 = (target as Node2D).global_position + Vector2(0.0, -42.0)
		VfxManager.spawn_pixelfx("emp_nova", bpos, 2.1, false, 0.0, Color(0.28, 1.15, 1.65, 1.0))
		VfxManager.spawn_sparks(bpos, Color(0.24, 0.94, 1.0), 16, 1.25)
		AudioSynth.play_sfx("emp_blast", 1.12, 1.25, -4.0)
		for en in VfxManager.get_cached_enemies():
			if is_instance_valid(en) and en != target and en is Node2D and en.has_method("take_damage"):
				if ((en as Node2D).global_position + Vector2(0.0, -42.0)).distance_to(bpos) <= 145.0:
					en.take_damage(int(roundf(float(eff_dmg) * 0.65)), direction * 180.0, true, 0.16, 36.0, true, bpos.x)

	# 仅当子弹实际命中敌人（非场景木箱/油桶）时，才为角色积攒大招能量!
	if not target.is_in_group("destructibles") and is_instance_valid(owner_player) and owner_player.has_method("add_energy"):
		var egain: float = 2.8
		match weapon_mode:
			"S":
				egain = 1.6
			"E":
				egain = 3.2
			"SWORD_BEAM":
				egain = 2.5
		owner_player.call("add_energy", egain)

	if trigger_cryo and not target.is_in_group("destructibles"):
		if target.has_method("apply_slow"):
			target.call("apply_slow", 0.40, 1.8)
		var c_stacks: int = int(target.get_meta("cryo_stacks", 0)) + 1
		if c_stacks >= 6:
			target.set_meta("cryo_stacks", 0)
			var canvas_c := VfxManager.get_canvas()
			if canvas_c:
				TacticalProjectiles.spawn_hoshino_cryo_shatter(canvas_c, (target as Node2D).global_position + Vector2(0.0, -45.0), int(72.0 * SaveManager.get_damage_multiplier()), owner_player)
		else:
			target.set_meta("cryo_stacks", c_stacks)

	if not target.is_in_group("destructibles") and is_instance_valid(owner_player) and owner_player.has_method("on_hoshino_bullet_hit"):
		owner_player.call("on_hoshino_bullet_hit")

	if weapon_mode == "E" or (SaveManager.has_chip("hoshino_arc_conductor") and randf() < 0.35):
		_trigger_chain_lightning(target)

	if trigger_leech and not target.is_in_group("destructibles") and is_instance_valid(owner_player) and owner_player.has_method("apply_leech_heal"):
		owner_player.apply_leech_heal(5.0)

	GameManager.trigger_hitstop(0.032 if not is_crit else 0.05, 0.08)
	if weapon_mode == "E":
		AudioSynth.play_sfx("emp_blast", 1.05, 1.22, -4.5)
	elif is_crit:
		AudioSynth.play_sfx("bullet_crit", 0.96, 1.10, -2.5)
	else:
		AudioSynth.play_sfx("bullet_hit", 0.92, 1.14, -3.2)
	if weapon_mode == "DRONE":
		VfxManager.spawn_sparks(global_position, Color(0.20, 0.98, 1.0), 5, 0.55)
	elif is_crit:
		VfxManager.spawn_pixelfx("crit_burst", global_position + Vector2(0, 18), 2.1, direction.x < 0.0)
	else:
		VfxManager.spawn_pixelfx("hit_spark", global_position + Vector2(0, 18), 1.9, direction.x < 0.0)
	if weapon_mode != "DRONE":
		var spk_col := VfxManager.COLOR_TECH_CYAN if weapon_mode == "E" else (VfxManager.COLOR_CRIT_GOLD if is_crit else VfxManager.COLOR_NEON_PINK)
		VfxManager.spawn_sparks(global_position, spk_col, 7, 0.85)

	if pierce_left > 0:
		pierce_left -= 1
	else:
		queue_free()

func _explode_rocket() -> void:
	var canvas := VfxManager.get_canvas()
	if canvas != null:
		var blast := RocketImpactBlastVfx.new()
		blast.global_position = global_position
		blast.blast_radius = 128.0
		canvas.add_child(blast)
	VfxManager.spawn_pixelfx("barrel_boom", global_position, 2.35, false, 0.0, Color(1.30, 1.08, 0.88, 1.0), 47)
	VfxManager.spawn_pixelfx("shatter_debris", global_position, 1.65, false, 0.0, Color(1.25, 0.92, 0.72, 1.0), 46)
	VfxManager.spawn_sparks(global_position, Color(1.0, 0.56, 0.18), 18, 1.45, true)
	AudioSynth.play_sfx("missile_hit", 0.84, 0.96, -1.8)
	GameManager.request_shake(8.5, 0.16)
	var hit_enemy: bool = false
	var rkt_mult: float = 1.30 if SaveManager.has_chip("hoshino_heavy_arsenal") else 1.0
	for node in VfxManager.get_cached_combat_targets():
		if is_instance_valid(node) and node is Node2D and node.has_method("take_damage"):
			var d := (node as Node2D).global_position.distance_to(global_position)
			if d <= 155.0:
				var push := ((node as Node2D).global_position - global_position).normalized() * 340.0 + Vector2(0, -180)
				node.take_damage(int(roundf(float(damage) * rkt_mult)), push, true, 0.18, 55.0, true, global_position.x)
				if not node.is_in_group("destructibles"):
					hit_enemy = true
	if hit_enemy and is_instance_valid(owner_player) and owner_player.has_method("add_energy"):
		owner_player.call("add_energy", 5.5)

func _trigger_chain_lightning(first_target: Node) -> void:
	var chained: int = 0
	var origin := global_position
	for node in VfxManager.get_cached_enemies():
		if chained >= 2 or not is_instance_valid(node) or node == first_target or not (node is Node2D):
			continue
		var npos: Vector2 = (node as Node2D).global_position + Vector2(0, -50)
		if npos.distance_to(origin) <= 245.0 and node.has_method("take_damage"):
			chained += 1
			node.take_damage(int(damage * 0.65), Vector2(0, -80), false, 0.08, 38.0, true, origin.x)
			VfxManager.spawn_pixelfx("chain_zap", npos, 2.2, npos.x < origin.x)
			VfxManager.spawn_sparks(npos, VfxManager.COLOR_TECH_CYAN, 8, 0.9)
			# 光束和命中电花共用实际攻击方向，长距离也能看清分叉。
			VfxManager.spawn_beam_pixelfx("fx_chain_arc_beam", origin, npos, 0.90, Color(1.18, 1.32, 1.45, 1.0))

func _draw_thermal_rocket_body() -> void:
	var speed_u: float = clampf((_rocket_cur_speed - 500.0) / maxf(1.0, _rocket_max_speed - 500.0), 0.0, 1.0)
	var heat_pulse: float = 0.82 + 0.18 * sin(_t * 48.0)

	# 1. 喷口处灼热橙红环境光晕 (照亮周围空气与箭尾金属!)
	draw_circle(Vector2(-19.0, 0.0), 17.0 + 4.0 * speed_u, Color(1.0, 0.42, 0.08, 0.24 * heat_pulse))

	# 2. 超音速飞行时的鼻锥气动激波锥 (Aerodynamic Mach Bow Shock Cone — 速度拉满时隐约显现!)
	if speed_u > 0.22:
		var shock_a: float = (speed_u - 0.22) * 0.48
		var bow_top := PackedVector2Array([Vector2(23.5, 0.0), Vector2(15.0, -7.5), Vector2(4.0, -14.5)])
		var bow_bot := PackedVector2Array([Vector2(23.5, 0.0), Vector2(15.0, 7.5), Vector2(4.0, 14.5)])
		draw_polyline(bow_top, Color(1.0, 0.90, 0.72, shock_a * 0.52), 2.4, true)
		draw_polyline(bow_bot, Color(1.0, 0.90, 0.72, shock_a * 0.52), 2.4, true)
		draw_polyline(bow_top, Color(1.25, 1.22, 1.15, shock_a * 0.75), 1.0, true)
		draw_polyline(bow_bot, Color(1.25, 1.22, 1.15, shock_a * 0.75), 1.0, true)

	# 3. 后掠式暗钢战术稳定尾翼 (上下对称 + 亮金属前缘)
	var fin_top := PackedVector2Array([Vector2(-6.0, -4.5), Vector2(-15.5, -11.5), Vector2(-19.0, -10.5), Vector2(-15.5, -4.5)])
	var fin_bot := PackedVector2Array([Vector2(-6.0, 4.5), Vector2(-15.5, 11.5), Vector2(-19.0, 10.5), Vector2(-15.5, 4.5)])
	draw_colored_polygon(fin_top, Color(0.14, 0.16, 0.22, 1.0))
	draw_colored_polygon(fin_bot, Color(0.10, 0.12, 0.18, 1.0))
	draw_line(Vector2(-6.0, -4.5), Vector2(-15.5, -11.5), Color(0.62, 0.68, 0.78, 0.85), 1.2, true)
	draw_line(Vector2(-6.0, 4.5), Vector2(-15.5, 11.5), Color(0.35, 0.38, 0.46, 0.75), 1.0, true)

	# 4. 烧至赤红的锥形金属尾喷管 (Nozzle Bell)
	var nozzle_pts := PackedVector2Array([
		Vector2(-14.0, -4.0),
		Vector2(-19.0, -5.4),
		Vector2(-19.0, 5.4),
		Vector2(-14.0, 4.0),
	])
	draw_colored_polygon(nozzle_pts, Color(0.28, 0.16, 0.14, 1.0))
	draw_line(Vector2(-19.0, -4.8), Vector2(-19.0, 4.8), Color(1.4, 0.65, 0.16, 0.95), 2.0, true)

	# 5. 圆柱形拉丝枪钢弹体 (上亮下暗真实金属圆柱立体明暗!)
	draw_rect(Rect2(-14.5, -5.2, 24.5, 10.4), Color(0.18, 0.21, 0.28, 1.0))
	draw_rect(Rect2(-14.5, -5.2, 24.5, 3.6), Color(0.36, 0.40, 0.50, 1.0))
	draw_rect(Rect2(-14.5, -4.2, 24.5, 1.3), Color(0.76, 0.82, 0.92, 0.82))
	draw_rect(Rect2(-14.5, 2.2, 24.5, 3.0), Color(0.08, 0.10, 0.15, 0.95))
	# 弹身黑黄工业警戒环箍
	draw_rect(Rect2(-5.5, -5.3, 3.2, 10.6), Color(0.95, 0.70, 0.14, 0.95))
	draw_rect(Rect2(-3.5, -5.3, 1.2, 10.6), Color(0.10, 0.10, 0.14, 0.95))

	# 6. 弹体中部 3 道炽热发光热熔核心散热槽 (脉动熔岩橙白 HDR 辉光!)
	for v_i in range(3):
		var vx: float = -12.0 + float(v_i) * 4.2
		draw_rect(Rect2(vx, -1.8, 2.4, 3.6), Color(1.38, 0.56, 0.10, 0.95 * heat_pulse))
		draw_rect(Rect2(vx + 0.5, -1.0, 1.4, 2.0), Color(1.45, 1.32, 0.78, 0.98 * heat_pulse))

	# 7. 流线尖锐穿甲热熔弹头 (深赤红金属罩 + 顶部金属高光 + 灼热尖端)
	var nose_pts := PackedVector2Array([
		Vector2(10.0, -5.2),
		Vector2(16.5, -3.4),
		Vector2(22.0, 0.0),
		Vector2(16.5, 3.4),
		Vector2(10.0, 5.2),
	])
	draw_colored_polygon(nose_pts, Color(0.76, 0.16, 0.10, 1.0))
	var nose_hi := PackedVector2Array([
		Vector2(10.0, -4.6),
		Vector2(16.0, -2.9),
		Vector2(20.5, -0.5),
		Vector2(10.0, -1.8),
	])
	draw_colored_polygon(nose_hi, Color(1.0, 0.48, 0.24, 0.88))
	# 金属弹头接缝高光与超高温炽白鼻尖
	draw_line(Vector2(10.0, -5.2), Vector2(10.0, 5.2), Color(0.92, 0.82, 0.65, 0.85), 1.4, true)
	draw_circle(Vector2(21.2, 0.0), 2.1, Color(1.45, 1.15, 0.65, 0.92 * heat_pulse))
	# 锐利黑色外描边
	draw_polyline(PackedVector2Array([
		Vector2(-14.5, -5.2), Vector2(10.0, -5.2), Vector2(22.0, 0.0),
		Vector2(10.0, 5.2), Vector2(-14.5, 5.2), Vector2(-14.5, -5.2),
	]), Color(0.04, 0.04, 0.08, 0.92), 1.1, true)


# =========================================================================
# 导弹连续超音速等离子尾流 + 马赫激波环 + 精炼火花（彻底告别褐色散点圆圈！）
# =========================================================================
class ThermalRocketTrailVfx extends Node2D:
	const MAX_POINTS: int = 20
	var _pts: Array[Vector2] = []
	var _ember_pos := PackedVector2Array()
	var _ember_vel := PackedVector2Array()
	var _ember_age: Array[float] = []
	var _ember_max: Array[float] = []
	var _last_dir: Vector2 = Vector2.RIGHT
	var _backblast_age: float = -1.0
	var _backblast_pos: Vector2 = Vector2.ZERO
	var _backblast_dir: Vector2 = Vector2.RIGHT
	var _detached: bool = false
	var _fade_after_detach: float = 0.0
	var _ember_accum: float = 0.0
	var _speed_u: float = 0.0
	var _t: float = 0.0

	func _ready() -> void:
		z_index = 39

	func detach_from_rocket() -> void:
		_detached = true
		_fade_after_detach = 0.24

	func emit_launch_backblast(origin: Vector2, dir: Vector2) -> void:
		_backblast_pos = origin
		_backblast_dir = dir.normalized()
		_last_dir = _backblast_dir
		_backblast_age = 0.0
		_pts.append(origin)
		for _j in range(6):
			var sp_v := (-_backblast_dir).rotated(randf_range(-0.62, 0.62)) * randf_range(120.0, 290.0)
			_ember_pos.append(origin)
			_ember_vel.append(sp_v)
			_ember_age.append(0.0)
			_ember_max.append(randf_range(0.14, 0.28))

	func push_rocket_sample(nozzle_world: Vector2, fly_dir: Vector2, speed_u: float, delta: float) -> void:
		_last_dir = fly_dir
		_speed_u = speed_u
		if _pts.is_empty() or _pts[0].distance_to(nozzle_world) >= 6.0:
			_pts.push_front(nozzle_world)
			if _pts.size() > MAX_POINTS:
				_pts.resize(MAX_POINTS)
		else:
			_pts[0] = nozzle_world

		_ember_accum += delta
		if _ember_accum >= 0.024 and _ember_pos.size() < 14:
			_ember_accum = 0.0
			var eject_dir := (-fly_dir).rotated(randf_range(-0.32, 0.32))
			_ember_pos.append(nozzle_world)
			_ember_vel.append(eject_dir * randf_range(140.0, 320.0))
			_ember_age.append(0.0)
			_ember_max.append(randf_range(0.12, 0.24))

	func _process(delta: float) -> void:
		_t += delta
		if _backblast_age >= 0.0:
			_backblast_age += delta
			if _backblast_age >= 0.20:
				_backblast_age = -1.0

		var i := _ember_pos.size() - 1
		while i >= 0:
			var age := _ember_age[i] + delta
			if age >= _ember_max[i]:
				_ember_pos.remove_at(i)
				_ember_vel.remove_at(i)
				_ember_age.remove_at(i)
				_ember_max.remove_at(i)
			else:
				_ember_age[i] = age
				var v := _ember_vel[i] * (1.0 - 3.2 * delta)
				_ember_vel[i] = v
				_ember_pos[i] = _ember_pos[i] + v * delta
			i -= 1

		if _detached:
			_fade_after_detach -= delta
			if _fade_after_detach <= 0.0 and _ember_pos.is_empty() and _backblast_age < 0.0:
				queue_free()
				return
		queue_redraw()

	func _draw() -> void:
		var life_mult := clampf(_fade_after_detach / 0.24, 0.0, 1.0) if _detached else 1.0
		var cnt := _pts.size()
		if cnt >= 2 and life_mult > 0.02:
			for i in range(cnt - 1):
				var u0 := float(i) / float(cnt - 1)
				var u1 := float(i + 1) / float(cnt - 1)
				var fade := (1.0 - u0) * life_mult
				var p0 := _pts[i]
				var p1 := _pts[i + 1]
				# 1. 外层超音速青金气动尾流带
				var w_outer := lerpf(16.0, 2.0, u0)
				draw_line(p0, p1, Color(1.0, 0.44, 0.14, 0.22 * fade), w_outer, true)
				# 2. 中层炽烈橙红推进火焰带
				var w_mid := lerpf(9.5, 1.4, u0)
				draw_line(p0, p1, Color(1.18, 0.50, 0.12, 0.78 * fade * fade), w_mid, true)
				# 3. 内层炽白金核心尾焰（紧贴喷口前 45% 路段）
				if u1 <= 0.52:
					var core_f := clampf(1.0 - u0 / 0.52, 0.0, 1.0) * life_mult
					draw_line(p0, p1, Color(1.45, 1.32, 0.88, 0.94 * core_f), lerpf(4.8, 1.2, u0 * 1.9), true)

			# 喷口马赫钻锥辉光与菱形激波节
			if not _detached:
				var tip := _pts[0]
				var pulse := 0.88 + 0.12 * sin(_t * 70.0)
				draw_circle(tip, 8.5 * pulse, Color(1.30, 0.72, 0.22, 0.48))
				draw_circle(tip, 4.2 * pulse, Color(1.45, 1.40, 1.05, 0.92))
				var nrm := _last_dir.orthogonal()
				for m in range(2):
					var mp := tip - _last_dir * (14.0 + float(m) * 14.0)
					var ms := (4.2 - float(m) * 1.2) * pulse
					var diamond := PackedVector2Array([mp + _last_dir * (ms * 1.5), mp + nrm * ms, mp - _last_dir * (ms * 1.5), mp - nrm * ms])
					draw_colored_polygon(diamond, Color(1.35, 1.20, 0.75, 0.55 - float(m) * 0.20))

		# 发射瞬间的 3D 透视点火冲击波圆环
		if _backblast_age >= 0.0:
			var bu := clampf(_backblast_age / 0.20, 0.0, 1.0)
			var ba := 1.0 - bu
			var ry := lerpf(9.0, 34.0, 1.0 - pow(1.0 - bu, 2.4))
			draw_set_transform(_backblast_pos, _backblast_dir.angle(), Vector2(0.36, 1.0))
			draw_arc(Vector2.ZERO, ry, 0.0, TAU, 24, Color(1.25, 0.74, 0.24, 0.75 * ba), 3.6 * ba + 0.9, true)
			draw_arc(Vector2.ZERO, ry * 0.76, 0.0, TAU, 20, Color(0.55, 1.25, 1.45, 0.65 * ba), 1.8 * ba + 0.5, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 锐利高能火星拉丝
		for j in range(_ember_pos.size()):
			var eu := clampf(_ember_age[j] / _ember_max[j], 0.0, 1.0)
			var ea := 1.0 - eu
			var ep := _ember_pos[j]
			var ev := _ember_vel[j]
			var tail := ep - ev.normalized() * clampf(ev.length() * 0.04 * ea, 4.0, 16.0)
			draw_line(tail, ep, Color(1.22, 0.44, 0.10, 0.85 * ea), 2.4 * ea + 0.6, true)
			draw_line(ep.lerp(tail, 0.45), ep, Color(1.45, 1.32, 0.82, 0.96 * ea), 1.2, true)


# =========================================================================
# 导弹击中分层冲击波爆轰 VFX（白热闪光 + 1:1 范围超音速激波环 + 锐利火刺）
# =========================================================================
class RocketImpactBlastVfx extends Node2D:
	const DURATION: float = 0.36
	var blast_radius: float = 128.0
	var _t: float = 0.0
	var _angles: PackedFloat32Array = PackedFloat32Array()

	func _ready() -> void:
		z_index = 48
		for i in range(10):
			_angles.append(float(i) * (TAU / 10.0) + randf_range(-0.18, 0.18))

	func _process(delta: float) -> void:
		_t += delta
		if _t >= DURATION:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var u := clampf(_t / DURATION, 0.0, 1.0)
		var ease_out := 1.0 - pow(1.0 - u, 3.0)
		var fade := 1.0 - u

		# 1. 初瞬白热核心闪光 + 四向战术星芒（0.00~0.11s）
		if _t < 0.11:
			var fu := 1.0 - (_t / 0.11)
			draw_circle(Vector2.ZERO, blast_radius * 0.46 * fu, Color(1.38, 0.92, 0.34, 0.55 * fu))
			draw_circle(Vector2.ZERO, blast_radius * 0.24 * fu, Color(1.45, 1.42, 1.25, 0.92 * fu))
			var star_r := blast_radius * lerpf(0.28, 0.72, 1.0 - fu)
			for s in range(4):
				var sd := Vector2.from_angle(float(s) * PI * 0.5)
				draw_line(-sd * star_r, sd * star_r, Color(1.45, 1.28, 0.78, 0.85 * fu), 3.2 * fu, true)

		# 2. 超音速膨胀激波环（外橙金压浪 + 内青白真空激波面）
		var ring_r := lerpf(blast_radius * 0.15, blast_radius, ease_out)
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 36, Color(1.28, 0.58, 0.16, 0.88 * fade), 7.5 * fade + 1.4, true)
		draw_arc(Vector2.ZERO, ring_r * 0.88, 0.0, TAU, 32, Color(1.42, 1.26, 0.74, 0.90 * fade * fade), 3.0 * fade + 0.8, true)
		draw_arc(Vector2.ZERO, ring_r * 1.05, 0.0, TAU, 32, Color(0.45, 1.18, 1.40, 0.42 * fade), 1.6, true)

		# 3. 10 道放射马赫火焰破片刺线
		for ang in _angles:
			var dvec := Vector2.from_angle(ang)
			var r0 := blast_radius * lerpf(0.18, 0.56, ease_out)
			var r1 := blast_radius * lerpf(0.48, 1.08, ease_out)
			draw_line(dvec * r0, dvec * r1, Color(1.30, 0.62, 0.18, 0.85 * fade), 3.6 * fade + 0.8, true)
			draw_line(dvec * lerpf(r0, r1, 0.35), dvec * r1, Color(1.45, 1.38, 0.92, 0.92 * fade), 1.4, true)
