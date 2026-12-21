extends Area2D
class_name ParryOrbNode
## 全局 黄●[反] 高能可弹反投射物实体 (配备 48px 远程子弹弹反辅助吸附框，完美兼容雷恩挥刀/升龙 与 星野 E雷/平射点核)
## 支持四大差异化运动学模式：
## - MODE_STRAIGHT: 匀速直线光梭/拔刀波/熔核球 (E04, B03-A01, B05-A02, B07-A01, B08-SIG 终焉奇点)
## - MODE_DRONE_RETURN: B04 卫队聚焦球 (弹反后自动折返精准轰爆发射它的空中卫队舱!)
## - MODE_CLOCK_HOVER: B06 停滞钟摆轮 (飞至玩家身前 95px 减速悬停旋转 0.35s “咔·咔·叮叮” 后回旋背刺!)
## - MODE_MIRROR_BOUNCE: B08 棱镜折跃球 (先射向半空全息反射镜呈 45° 台球折线袭来，弹反后二次撞镜暴击 Boss 背心!)

enum OrbMode { MODE_STRAIGHT, MODE_DRONE_RETURN, MODE_CLOCK_HOVER, MODE_MIRROR_BOUNCE }

signal orb_parried(orb: ParryOrbNode)

var mode: OrbMode = OrbMode.MODE_STRAIGHT
var visual_style: String = "ORB" # "ORB" | "LANCE" | "CRESCENT" | "CLOCK" | "SINGULARITY"
var velocity_vec: Vector2 = Vector2.LEFT * 640.0
var speed: float = 640.0
var player_damage: float = 22.0
var reflect_damage: int = 165
var reflect_stance_damage: float = 140.0
var instant_break_on_hit: bool = false

var source_boss: Node2D = null
var priority_return_target: Node2D = null # 如发射子机、折射棱镜等优先折返轰击目标
var target_player: Node2D = null

var is_parried: bool = false
var _rifle_hits_taken: int = 0
var _age: float = 0.0
var _max_life: float = 4.6

# MODE_CLOCK_HOVER 专用状态
var _hover_stage: int = 0 # 0: 飞向身前, 1: 悬停 0.35s, 2: 回旋折返
var _hover_timer: float = 0.35
var _hover_tick_played: bool = false

# MODE_MIRROR_BOUNCE 专用状态
var mirror_world_pos: Vector2 = Vector2.ZERO
var _mirror_bounced: bool = false
var _parry_mirror_bounced: bool = false

func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	monitoring = false
	monitorable = true
	z_index = 49
	add_to_group("parryables")

	# 48px 宽裕远程子弹/近战吸附碰撞圆，彻底消除手机端星野 14px 细子弹点射弹反的瞄准焦虑!
	var cs := CollisionShape2D.new()
	var cir := CircleShape2D.new()
	cir.radius = 48.0
	cs.shape = cir
	add_child(cs)

func take_damage(
	amount: int,
	_knock: Vector2 = Vector2.ZERO,
	is_crit: bool = false,
	_stun: float = 0.0,
	stance_dmg: float = 0.0,
	bypass_shield: bool = false,
	_sx: float = 0.0
) -> void:
	if is_parried:
		return
	# 雷恩挥刀/战技、星野 E 雷(高削韧 >= 35)、过载重火(bypass_shield) 或暴击 一击即弹反；普通步枪弹 2 发稳定弹反!
	if bypass_shield or stance_dmg >= 30.0 or is_crit or amount >= 32:
		trigger_parry(target_player)
	else:
		_rifle_hits_taken += 1
		AudioSynth.play_sfx("sfx_warn_yel_parry", 1.12, 1.18, -4.0)
		VfxManager.spawn_sparks(global_position, TelegraphBus.COL_YEL, 6, 0.8)
		if _rifle_hits_taken >= 2:
			trigger_parry(target_player)

func trigger_parry(by_player: Node2D = null) -> void:
	if is_parried:
		return
	is_parried = true
	remove_from_group("parryables")
	collision_layer = 0

	AudioSynth.play_sfx("parry_clash", 0.96, 1.05, 0.5)
	GameManager.trigger_hitstop(0.09, 0.03)
	GameManager.request_shake(14.0, 0.22)
	GameManager.register_hit(2)
	VfxManager.spawn_pixelfx("crit_burst", global_position, 2.55)
	VfxManager.spawn_sparks(global_position, TelegraphBus.COL_YEL, 22, 1.45, true)

	if is_instance_valid(by_player) and by_player.has_method("add_energy"):
		by_player.call("add_energy", 18.0)

	speed = 1480.0
	_age = 0.0
	_max_life = 2.2
	orb_parried.emit(self)

func _spawn_parry_banner(wpos: Vector2) -> void:
	var canvas := VfxManager.get_canvas()
	if canvas == null:
		return
	var holder := Node2D.new()
	holder.global_position = wpos
	holder.z_index = 62
	canvas.add_child(holder)
	var lbl := Label.new()
	lbl.text = "★ PARRY!! 弹反破招 ★"
	CyberUiTheme.style_label(lbl, 22, TelegraphBus.COL_YEL, true, 5)
	lbl.position = Vector2(-120.0, -16.0)
	lbl.size = Vector2(240.0, 32.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	holder.add_child(lbl)
	holder.scale = Vector2(1.45, 1.45)
	var tw := holder.create_tween()
	tw.set_parallel(true)
	tw.tween_property(holder, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "position:y", wpos.y - 52.0, 0.55)
	tw.tween_property(holder, "modulate:a", 0.0, 0.22).set_delay(0.34)
	tw.chain().tween_callback(holder.queue_free)

func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= _max_life:
		queue_free()
		return

	if is_parried:
		_step_parried_return(delta)
		queue_redraw()
		return

	match mode:
		OrbMode.MODE_CLOCK_HOVER:
			_step_clock_hover(delta)
		OrbMode.MODE_MIRROR_BOUNCE:
			_step_mirror_bounce(delta)
		_:
			global_position += velocity_vec * delta

	# 检测是否命中玩家 (带护体与无敌帧判定)
	if is_instance_valid(target_player):
		var p_center := target_player.global_position + Vector2(0.0, -45.0)
		var hit_r := 44.0 if visual_style == "SINGULARITY" else 32.0
		if global_position.distance_to(p_center) <= hit_r:
			# 玩家无敌/大招演出/已死亡时不消费黄球，穿过去保留弹反机会
			if GameManager.is_ult_active or float(target_player.get("invuln_timer")) > 0.0 or float(target_player.get("hp")) <= 0.0:
				queue_redraw()
				return
			var push_x := signf(velocity_vec.x) if absf(velocity_vec.x) > 5.0 else 1.0
			if target_player.has_method("take_damage"):
				target_player.call("take_damage", player_damage, Vector2(push_x * 320.0, -190.0))
			VfxManager.spawn_pixelfx("plasma_boom", global_position, 1.9)
			AudioSynth.play_sfx("explode", 1.0, 1.15, -3.0)
			queue_free()
			return

	queue_redraw()

func _step_clock_hover(delta: float) -> void:
	if _hover_stage == 0:
		global_position += velocity_vec * delta
		if is_instance_valid(target_player):
			var p_center := target_player.global_position + Vector2(0.0, -48.0)
			if global_position.distance_to(p_center) <= 105.0 or _age >= 0.62:
				_hover_stage = 1
				_hover_timer = 0.36 # 0.36s 黄金停滞甜点窗!
				AudioSynth.play_sfx("ui_click", 1.25, 1.35, -3.0)
	elif _hover_stage == 1:
		_hover_timer -= delta
		if not _hover_tick_played and _hover_timer <= 0.18:
			_hover_tick_played = true
			AudioSynth.play_sfx("sfx_warn_yel_parry", 1.04, 1.08, -1.0)
		if _hover_timer <= 0.0:
			_hover_stage = 2
			if is_instance_valid(source_boss):
				var back_dir := ((source_boss.global_position + Vector2(0, -110)) - global_position).normalized()
				velocity_vec = back_dir * 820.0
			else:
				velocity_vec = -velocity_vec.normalized() * 820.0
	else:
		global_position += velocity_vec * delta
		if is_instance_valid(source_boss) and global_position.distance_to(source_boss.global_position + Vector2(0, -110)) < 55.0:
			queue_free()

func _step_mirror_bounce(delta: float) -> void:
	if not _mirror_bounced:
		var to_m := mirror_world_pos - global_position
		var step := speed * delta
		if to_m.length() <= step + 8.0:
			global_position = mirror_world_pos
			_mirror_bounced = true
			AudioSynth.play_sfx("shield_clang", 1.35, 1.45, -2.0)
			AudioSynth.play_sfx("sfx_warn_yel_parry", 1.0, 1.04, -1.0)
			VfxManager.spawn_sparks(mirror_world_pos, Color(0.2, 0.96, 1.0), 14, 1.1)
			if is_instance_valid(target_player):
				var p_aim := target_player.global_position + Vector2(0.0, -46.0)
				velocity_vec = (p_aim - mirror_world_pos).normalized() * (speed * 1.08)
			else:
				velocity_vec = velocity_vec.rotated(deg_to_rad(85.0))
		else:
			global_position += to_m.normalized() * step
	else:
		global_position += velocity_vec * delta

func _step_parried_return(delta: float) -> void:
	# 若为 B08 镜面折跃球，弹反后先飞回空中镜面再二次折射暴击 Boss!
	if mode == OrbMode.MODE_MIRROR_BOUNCE and not _parry_mirror_bounced and mirror_world_pos != Vector2.ZERO:
		var to_m := mirror_world_pos - global_position
		if to_m.length() <= speed * delta + 16.0:
			global_position = mirror_world_pos
			_parry_mirror_bounced = true
			AudioSynth.play_sfx("shield_clang", 1.45, 1.55, -1.5)
			VfxManager.spawn_sparks(mirror_world_pos, TelegraphBus.COL_YEL, 16, 1.3)
		else:
			global_position += to_m.normalized() * speed * delta
			return

	var goal_node: Node2D = null
	if is_instance_valid(priority_return_target):
		goal_node = priority_return_target
	elif is_instance_valid(source_boss):
		goal_node = source_boss

	if is_instance_valid(goal_node):
		var offset_y := 0.0 if (goal_node == priority_return_target and goal_node.get_parent() == source_boss) else -85.0
		var gpos := goal_node.global_position + Vector2(0.0, offset_y)
		var diff := gpos - global_position
		if diff.length() <= speed * delta + 36.0:
			_impact_reflected_target(goal_node, gpos)
			return
		velocity_vec = diff.normalized() * speed
		global_position += velocity_vec * delta
	else:
		global_position += (-velocity_vec.normalized()) * speed * delta
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and e is Node2D and e.has_method("take_damage"):
				var ep := (e as Node2D).global_position + Vector2(0.0, -52.0)
				if global_position.distance_to(ep) <= 68.0:
					_impact_reflected_target(e as Node2D, ep)
					return

func _impact_reflected_target(hit_node: Node2D, hit_pos: Vector2) -> void:
	VfxManager.spawn_pixelfx("emp_nova", hit_pos, 2.55)
	VfxManager.spawn_pixelfx("crit_burst", hit_pos, 2.4)
	VfxManager.spawn_sparks(hit_pos, TelegraphBus.COL_YEL, 26, 1.6, true)
	AudioSynth.play_sfx("missile_hit", 0.92, 1.04, 0.5)
	GameManager.request_shake(16.0, 0.28)

	# 对目标及其周围 150px 友军造成破盾反射轰爆 (支持 S07 弹反炮手炸碎前排盾兵!)
	if hit_node.has_method("take_damage"):
		var s_dmg := 9999.0 if instant_break_on_hit else reflect_stance_damage
		hit_node.call("take_damage", reflect_damage, Vector2(signf(velocity_vec.x) * 320.0, -180.0), true, 0.35, s_dmg, true, global_position.x)

	if is_instance_valid(source_boss) and source_boss != hit_node and source_boss.has_method("on_parry_orb_reflected_hit"):
		source_boss.call("on_parry_orb_reflected_hit", hit_node, self)
	elif hit_node.has_method("on_parry_orb_reflected_hit"):
		hit_node.call("on_parry_orb_reflected_hit", hit_node, self)

	for other in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(other) and other != hit_node and other != source_boss and other is Node2D and other.has_method("take_damage"):
			var op := (other as Node2D).global_position + Vector2(0.0, -48.0)
			if op.distance_to(hit_pos) <= 165.0:
				other.call("take_damage", int(reflect_damage * 0.75), Vector2(0, -160), true, 0.25, 110.0, true, hit_pos.x)

	queue_free()

func _draw() -> void:
	var yel := Color(0.25, 0.98, 1.0) if is_parried else TelegraphBus.COL_YEL
	var core := Color(1.38, 1.38, 1.42, 1.0)
	var r_base := 34.0 if visual_style == "SINGULARITY" else 24.0

	# B08 空中全息反射镜实体
	if mode == OrbMode.MODE_MIRROR_BOUNCE and mirror_world_pos != Vector2.ZERO:
		var m_local := to_local(mirror_world_pos)
		draw_set_transform(m_local, -0.42, Vector2.ONE)
		draw_rect(Rect2(-34.0, -5.0, 68.0, 10.0), Color(0.12, 0.95, 1.0, 0.85), true)
		draw_rect(Rect2(-34.0, -5.0, 68.0, 10.0), Color.WHITE, false, 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 外围柔和琥珀辉光
	draw_circle(Vector2.ZERO, r_base * 1.45, Color(yel.r, yel.g, yel.b, 0.24))

	match visual_style:
		"CRESCENT":
			var dir_a := velocity_vec.angle()
			draw_set_transform(Vector2.ZERO, dir_a, Vector2.ONE)
			draw_arc(Vector2(-10.0, 0.0), 46.0, -0.95, 0.95, 24, yel, 12.0, true)
			draw_arc(Vector2(-8.0, 0.0), 46.0, -0.82, 0.82, 24, core, 4.5, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"CLOCK":
			draw_circle(Vector2.ZERO, r_base, Color(0.08, 0.06, 0.02, 0.92))
			draw_arc(Vector2.ZERO, r_base, 0.0, TAU, 28, yel, 3.6, true)
			for i in range(12):
				var a := float(i) * TAU / 12.0
				draw_line(Vector2.from_angle(a) * (r_base - 6.0), Vector2.from_angle(a) * (r_base - 1.5), Color.WHITE, 1.6)
			var hand_a := _age * (18.0 if _hover_stage == 1 else 7.0)
			draw_line(Vector2.ZERO, Vector2.from_angle(hand_a) * (r_base - 5.0), core, 2.8, true)
			draw_line(Vector2.ZERO, Vector2.from_angle(-hand_a * 0.4) * (r_base * 0.58), yel, 2.2, true)
		"LANCE":
			var la := velocity_vec.angle()
			draw_set_transform(Vector2.ZERO, la, Vector2.ONE)
			var pts := PackedVector2Array([Vector2(34, 0), Vector2(4, -14), Vector2(-28, 0), Vector2(4, 14)])
			draw_colored_polygon(pts, yel)
			draw_polyline(CyberUiTheme.close_poly(pts), Color.WHITE, 2.0, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_:
			draw_circle(Vector2.ZERO, r_base, yel)
			draw_circle(Vector2.ZERO, r_base * 0.58, core)
			draw_arc(Vector2.ZERO, r_base + 3.0, 0.0, TAU, 28, Color.WHITE, 2.0, true)
