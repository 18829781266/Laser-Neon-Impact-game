extends Node2D
class_name TacticalProjectiles
## 星野 E 键战技「高频脉冲 EMP 手雷」贴地高速滚行运动、分步抗穿模碰撞、青紫渐变拖尾光带与 5 层赛博爆炸特效实体

## 在世界特效画布生成一颗贴地前滚型高频脉冲 EMP 手雷并绑定引爆伤害与簇射升级参数
static func spawn_emp_grenade(
	parent: Node2D,
	start_pos: Vector2,
	throw_vel: Vector2,
	base_dmg: int,
	floor_y: float = 620.0,
	owner_p: Node2D = null,
	spawn_field: bool = false,
	cluster_upgrade: bool = false
) -> EmpGrenadeNode:
	var g := EmpGrenadeNode.new()
	g.global_position = start_pos
	g.vel = throw_vel
	g.damage = base_dmg
	g.floor_limit = floor_y
	g.owner_player = owner_p
	g.spawn_shock_field = spawn_field
	g.cluster_upgrade = cluster_upgrade
	parent.add_child(g)
	return g

static func spawn_phantom_echo_mine(parent: Node2D, world_pos: Vector2, base_dmg: int, owner_p: Node2D = null) -> void:
	var m := PhantomEchoMine.new()
	m.global_position = world_pos
	m.damage = base_dmg
	m.owner_player = owner_p
	parent.add_child(m)

static func spawn_ryan_magma_eruption(parent: Node2D, base_pos: Vector2, facing_dir: float, base_dmg: int, owner_p: Node2D = null) -> void:
	for i in range(3):
		var z := RyanMagmaPillarZone.new()
		z.global_position = base_pos + Vector2(facing_dir * (82.0 + float(i) * 96.0), 0.0)
		z.damage = base_dmg
		z.delay = float(i) * 0.09
		z.owner_player = owner_p
		parent.add_child(z)

static func spawn_ryan_phantom_clone(parent: Node2D, origin_pos: Vector2, facing_dir: float, dmg: int, reach_x: float, owner_p: Node2D = null) -> void:
	var cl := RyanPhantomCloneSlash.new()
	cl.global_position = origin_pos
	cl.facing = facing_dir
	cl.damage = dmg
	cl.reach_x = reach_x
	cl.owner_player = owner_p
	parent.add_child(cl)

static func spawn_ryan_judgment_pillar(parent: Node2D, target_pos: Vector2, dmg: int, owner_p: Node2D = null) -> void:
	var jp := RyanJudgmentPillarVfx.new()
	jp.global_position = target_pos
	jp.damage = dmg
	jp.owner_player = owner_p
	parent.add_child(jp)

static func spawn_ryan_whirlwind(parent: Node2D, center_pos: Vector2, dmg: int, owner_p: Node2D = null) -> void:
	var ww := RyanWhirlwindRingVfx.new()
	ww.global_position = center_pos
	ww.damage = dmg
	ww.owner_player = owner_p
	parent.add_child(ww)

static func spawn_ryan_iaido_trace(parent: Node2D, p0: Vector2, p1: Vector2) -> void:
	var tr := RyanIaidoDashSlashVfx.new()
	tr.global_position = Vector2.ZERO
	tr.p0 = p0
	tr.p1 = p1
	parent.add_child(tr)

static func spawn_hoshino_micro_missile(parent: Node2D, start_pos: Vector2, facing_dir: float, base_dmg: int, angle_spread: float, owner_p: Node2D = null) -> void:
	var m := HoshinoMicroMissile.new()
	m.global_position = start_pos
	m.facing_dir = facing_dir
	m.damage = base_dmg
	m.launch_angle = angle_spread
	m.owner_player = owner_p
	parent.add_child(m)

static func spawn_hoshino_cryo_shatter(parent: Node2D, center_pos: Vector2, dmg: int, owner_p: Node2D = null) -> void:
	var cr := HoshinoCryoShatterVfx.new()
	cr.global_position = center_pos
	cr.damage = dmg
	cr.owner_player = owner_p
	parent.add_child(cr)


class EmpGrenadeNode extends Node2D:
	signal grenade_detonated(world_pos: Vector2)
	signal explosion_finished

	const ROLL_SPEED: float = 560.0 # 贴地水平高速滚行速度 (px/s)
	const DROP_GRAVITY: float = 2600.0 # 空中投掷/滚落平台边缘时的纯向下贴地重力 (px/s^2)
	const GROUND_CLEARANCE: float = 13.0 # 手雷旋转中心相对地面/平台顶面的贴地离地间隙 (px)
	const MAX_THROW_DIST_X: float = 540.0 # 最大水平滚行引爆距离 (px)
	const MAX_FLIGHT_TIME: float = 1.18 # 最大存活时间阈值，超时自动引爆 (s)
	const GRENADE_RADIUS: float = 9.0 # 实心竖直墙体扫掠判定半径 (px)
	const ENEMY_HIT_RADIUS: float = 36.0 # 敌人/可破坏机关连续线段胶囊碰撞判定半径 (px)
	const MAX_SUBSTEP_PX: float = 10.0 # 抗穿模时间子步的最大单步位移上限 (px)
	const EXPLOSION_DURATION: float = 0.56 # 5 层赛博电磁爆炸演出总时长 (s)
	const TEX_EMP_STRIP := preload("res://assets/sprites/vfx/emp_grenade_strip.png")

	var vel: Vector2 = Vector2.ZERO
	var damage: int = 56
	var floor_limit: float = 620.0
	var owner_player: Node2D = null
	var spawn_shock_field: bool = false
	var cluster_upgrade: bool = false
	var grounded: bool = false

	var _start_pos: Vector2 = Vector2.ZERO
	var _current_surface_y: float = 620.0
	var _flight_time: float = 0.0
	var _spin_angle: float = 0.0
	var _holo_angle: float = 0.0
	var _arc_timer: float = 0.0
	var _skid_spark_accum: float = 0.0
	var _arc_seed: int = 7
	var _exploded: bool = false
	var _ribbon: EmpParabolicRibbonVfx = null

	func _ready() -> void:
		z_index = 43
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_start_pos = global_position
		_current_surface_y = floor_limit
		_arc_seed = int(Time.get_ticks_usec() % 9973) + 1
		if get_parent() != null:
			_ribbon = EmpParabolicRibbonVfx.new()
			_ribbon.global_position = Vector2.ZERO
			get_parent().add_child(_ribbon)
			_ribbon.push_point(_start_pos)
		queue_redraw()

	func _physics_process(delta: float) -> void:
		if _exploded:
			return

		var dir_x: float = signf(vel.x) if absf(vel.x) > 1.0 else 1.0
		vel.x = dir_x * (absf(vel.x) if absf(vel.x) > 50.0 else ROLL_SPEED)

		var est_disp: Vector2 = vel * delta + Vector2(0.0, 0.5 * DROP_GRAVITY * delta * delta if not grounded else 0.0)
		var substeps: int = clampi(ceili(est_disp.length() / MAX_SUBSTEP_PX), 1, 12)
		var dt: float = delta / float(substeps)
		var hit_surface_y: float = _current_surface_y
		var detonated_now := false

		for _s in range(substeps):
			var p0: Vector2 = global_position
			_flight_time += dt
			var p1: Vector2
			if grounded:
				vel.y = 0.0
				p1 = Vector2(p0.x + vel.x * dt, p0.y)
			else:
				# 空中扔出或滚落平台边缘时仅向下贴地降落，绝不向上划高抛物线
				vel.y = minf(maxf(vel.y, 0.0) + DROP_GRAVITY * dt, 1180.0)
				p1 = p0 + vel * dt

			# 1. 连续线段-胶囊体扫描：命中怪物/可破坏箱桶立即引爆
			var enemy_hit := _sweep_enemies_and_destructibles(p0, p1)
			if enemy_hit.get("hit", false):
				global_position = enemy_hit["pos"]
				hit_surface_y = float(enemy_hit["surface_y"])
				if is_instance_valid(_ribbon):
					_ribbon.push_point(global_position)
				detonated_now = true
				break

			# 2. 前向非单向实心墙体/闭合激光门碰撞检测（忽略 28px 单向平台侧面）
			var wall_hit := _check_forward_wall(p0, p1, dir_x)
			if wall_hit.get("hit", false):
				global_position = wall_hit["pos"]
				hit_surface_y = _current_surface_y
				if is_instance_valid(_ribbon):
					_ribbon.push_point(global_position)
				detonated_now = true
				break

			# 3. 贴地滚行与着陆吸附（触地不引爆，紧贴平台/地面向前滚动！）
			p1 = _follow_ground_surface(p0, p1)
			global_position = p1
			if is_instance_valid(_ribbon):
				_ribbon.push_point(global_position)

			# 4. 达到最大水平滚动距离或最大存活时间自动引爆
			if absf(global_position.x - _start_pos.x) >= MAX_THROW_DIST_X or _flight_time >= MAX_FLIGHT_TIME:
				hit_surface_y = _current_surface_y
				detonated_now = true
				break

		if detonated_now:
			_detonate_emp(hit_surface_y)
			return

		_spin_angle += dir_x * (20.0 if grounded else 14.0) * delta
		_holo_angle -= dir_x * 7.8 * delta
		_arc_timer += delta
		if _arc_timer >= 0.04:
			_arc_timer = 0.0
			_arc_seed += 1
		if grounded:
			_skid_spark_accum += delta
			if _skid_spark_accum >= 0.065:
				_skid_spark_accum = 0.0
				VfxManager.spawn_sparks(global_position + Vector2(-dir_x * 6.0, GROUND_CLEARANCE - 2.0), Color(0.12, 0.96, 1.0), 2, 0.45)
		queue_redraw()

	## 连续线段-胶囊体扫掠检测：防止手雷高速滚行时漏判或穿透薄目标
	func _sweep_enemies_and_destructibles(p0: Vector2, p1: Vector2) -> Dictionary:
		var nodes := get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles")
		for node in nodes:
			if not is_instance_valid(node) or not (node is Node2D):
				continue
			if node.get("is_dead_ragdoll") == true:
				continue
			if not node.has_method("take_damage"):
				continue
			var npos: Vector2 = (node as Node2D).global_position
			var is_prop := node.is_in_group("destructibles")
			var seg_foot: Vector2 = npos + Vector2(0.0, -2.0)
			var seg_head: Vector2 = npos + Vector2(0.0, -52.0 if is_prop else -82.0)
			var closest: PackedVector2Array = Geometry2D.get_closest_points_between_segments(p0, p1, seg_foot, seg_head)
			var hit_r: float = 30.0 if is_prop else ENEMY_HIT_RADIUS
			if closest[0].distance_to(closest[1]) <= hit_r:
				return {"hit": true, "pos": closest[0], "surface_y": npos.y}
		return {"hit": false}

	## 判断射线命中的碰撞形状是否启用了单向通行平台标记（单向平台仅承托不阻挡手雷水平滚行）
	func _is_hit_one_way(hit: Dictionary) -> bool:
		var collider: Variant = hit.get("collider", null)
		var hit_shape_idx: int = int(hit.get("shape", 0))
		if collider is CollisionObject2D:
			var co := collider as CollisionObject2D
			var owner_id: int = co.shape_find_owner(hit_shape_idx)
			if owner_id != -1:
				return co.is_shape_owner_one_way_collision_enabled(owner_id)
		return false

	## 检测前向实心竖直墙体或闭合战区激光门，自动跳过单向高台侧面碰撞体
	func _check_forward_wall(p0: Vector2, p1: Vector2, dir_x: float) -> Dictionary:
		var space := get_world_2d().direct_space_state
		if space == null:
			return {"hit": false}
		# 从离地 16px 高度水平扫掠，彻底避免地板拼缝误判，仅碰撞实心竖直墙体/激光门
		var r0 := Vector2(p0.x, p0.y - 3.0)
		var r1 := Vector2(p1.x + dir_x * GRENADE_RADIUS, p0.y - 3.0)
		var exclude: Array[RID] = []
		for _attempt in range(6):
			var q := PhysicsRayQueryParameters2D.create(r0, r1, 8)
			q.collide_with_bodies = true
			q.collide_with_areas = false
			q.exclude = exclude
			var hit: Dictionary = space.intersect_ray(q)
			if hit.is_empty():
				return {"hit": false}
			if _is_hit_one_way(hit):
				exclude.append(hit["rid"])
				continue
			var hit_norm: Vector2 = hit["normal"]
			var hit_pos: Vector2 = hit["position"]
			if absf(hit_norm.x) > 0.55:
				return {"hit": true, "pos": Vector2(hit_pos.x + hit_norm.x * 5.0, p0.y)}
			exclude.append(hit["rid"])
		return {"hit": false}

	## 贴地跟随逻辑：已落地则紧密吸附平台/地面向前滚行，滚出边缘或空中出手则平稳坠落至下层地面并吸附，不弹跳不引爆
	func _follow_ground_surface(p0: Vector2, p1: Vector2) -> Vector2:
		var space := get_world_2d().direct_space_state
		var out_p := p1
		if grounded:
			if space != null:
				var probe_top := Vector2(p1.x, p0.y - 6.0)
				var probe_bot := Vector2(p1.x, p0.y + GROUND_CLEARANCE + 14.0)
				var q := PhysicsRayQueryParameters2D.create(probe_top, probe_bot, 8)
				q.collide_with_bodies = true
				q.collide_with_areas = false
				var hit: Dictionary = space.intersect_ray(q)
				if not hit.is_empty() and (hit["normal"] as Vector2).y < -0.5:
					var sy: float = (hit["position"] as Vector2).y
					if sy >= p0.y - 4.0:
						out_p.y = sy - GROUND_CLEARANCE
						_current_surface_y = sy
						return out_p
			if p0.y >= floor_limit - GROUND_CLEARANCE - 3.0:
				out_p.y = floor_limit - GROUND_CLEARANCE
				_current_surface_y = floor_limit
				return out_p
			# 滚出高台边缘：离开台面并转为下坠寻找下层地面
			grounded = false
			return out_p
		else:
			if space != null:
				var q2 := PhysicsRayQueryParameters2D.create(p0, Vector2(p1.x, p1.y + GROUND_CLEARANCE), 8)
				q2.collide_with_bodies = true
				q2.collide_with_areas = false
				var hit2: Dictionary = space.intersect_ray(q2)
				if not hit2.is_empty() and (hit2["normal"] as Vector2).y < -0.5:
					var sy2: float = (hit2["position"] as Vector2).y
					if p0.y <= sy2 + 8.0:
						out_p.y = sy2 - GROUND_CLEARANCE
						vel.y = 0.0
						grounded = true
						_current_surface_y = sy2
						return out_p
			if out_p.y >= floor_limit - GROUND_CLEARANCE:
				out_p.y = floor_limit - GROUND_CLEARANCE
				vel.y = 0.0
				grounded = true
				_current_surface_y = floor_limit
			return out_p

	func _draw() -> void:
		if _exploded:
			return
		var charge_u: float = clampf(_flight_time / 0.72, 0.0, 1.0)
		var frame_idx: int = clampi(int(fmod(_flight_time * 16.0, 5.0)), 0, 4)
		if charge_u > 0.85:
			frame_idx = 5

		# 悬浮稳定翼全息刻度外环 (反向旋转)
		draw_set_transform(Vector2.ZERO, _holo_angle, Vector2.ONE)
		for k in range(6):
			var a0: float = float(k) * (TAU / 6.0)
			var col := Color(0.0, 0.94, 1.0, 0.85) if (k % 2 == 0) else Color(1.0, 0.16, 0.52, 0.85)
			draw_arc(Vector2.ZERO, 17.5, a0, a0 + 0.42, 6, col, 1.8, true)

		# 6帧高压EMP核心手雷贴图 (32x32 居中锁定旋转)
		draw_set_transform(Vector2.ZERO, _spin_angle, Vector2.ONE)
		draw_circle(Vector2.ZERO, 15.0, Color(0.0, 0.94, 1.0, 0.16 + 0.12 * charge_u))
		draw_texture_rect_region(
			TEX_EMP_STRIP,
			Rect2(-18.0, -18.0, 36.0, 36.0),
			Rect2(float(frame_idx) * 128.0, 0.0, 128.0, 128.0),
			Color(1.05, 1.08, 1.15, 1.0)
		)

		# 微弱高频电流闪烁丝 (世界朝向重置为 0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var rng := RandomNumberGenerator.new()
		rng.seed = _arc_seed
		for a_i in range(2):
			var ang: float = rng.randf_range(0.0, TAU)
			var p_in := Vector2.from_angle(ang) * 9.0
			var p_mid := Vector2.from_angle(ang + rng.randf_range(-0.45, 0.45)) * 16.0
			var p_out := Vector2.from_angle(ang + rng.randf_range(-0.6, 0.6)) * 22.0
			var arc_c := Color(0.72, 0.99, 1.0, 0.95) if (a_i == 0) else Color(1.0, 0.45, 0.82, 0.90)
			draw_polyline(PackedVector2Array([p_in, p_mid, p_out]), arc_c, 1.5, true)

	## 在当前位置触发 5 层赛博 EMP 爆炸：结算范围伤害、弹反半径内可弹反球体、破防架势并清理自身
	func _detonate_emp(surface_y: float) -> void:
		if _exploded:
			return
		_exploded = true
		visible = false
		set_physics_process(false)

		if is_instance_valid(_ribbon):
			_ribbon.notify_detonated(global_position)

		AudioSynth.play_sfx("emp_blast", 0.92, 1.05, -1.0)
		GameManager.request_shake(11.5, 0.24)

		var parent_node := get_parent()
		if parent_node != null:
			var boom := EmpLayeredExplosionVfx.new()
			boom.global_position = global_position
			boom.surface_y = surface_y
			boom.cluster_upgrade = cluster_upgrade
			boom.bonus_damage = maxi(18, int(float(damage) * 0.55))
			boom.owner_player = owner_player
			boom.finished.connect(_on_explosion_finished)
			parent_node.add_child(boom)

			var field := EmpParryLingeringField.new()
			field.global_position = global_position
			field.owner_player = owner_player
			parent_node.add_child(field)

			if spawn_shock_field:
				var sf := HoshinoEmpShockField.new()
				sf.global_position = Vector2(global_position.x, surface_y)
				sf.tick_damage = maxi(14, int(float(damage) * 0.24))
				sf.owner_player = owner_player
				parent_node.add_child(sf)
		else:
			_on_explosion_finished()

		var hit_enemy: bool = false
		# 1. 瞬发引爆触发半径 215px 内 黄●[反] 弹反与 B05 见切破架势
		for orb in get_tree().get_nodes_in_group("parryables"):
			if is_instance_valid(orb) and orb is Node2D and orb.has_method("trigger_parry"):
				if (orb as Node2D).global_position.distance_to(global_position) <= 215.0:
					orb.call("trigger_parry", owner_player)
		for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
			if is_instance_valid(node) and node is Node2D and node.has_method("take_damage"):
				var raw_p: Vector2 = (node as Node2D).global_position
				var epos: Vector2 = raw_p + Vector2(0, -45)
				if minf(epos.distance_to(global_position), raw_p.distance_to(global_position)) <= 195.0:
					if node.has_method("on_emp_grenade_hit"):
						node.call("on_emp_grenade_hit")
					if node.has_method("try_parry_melee"):
						node.call("try_parry_melee", owner_player)
					node.take_damage(damage, Vector2(0, -160), true, 0.35, 115.0, true, global_position.x)
					if not node.is_in_group("destructibles"):
						hit_enemy = true
		if hit_enemy and is_instance_valid(owner_player):
			if owner_player.has_method("add_energy"):
				owner_player.call("add_energy", 6.0)
			if SaveManager.has_chip("hoshino_nano_barrier") and owner_player.has_method("apply_leech_heal"):
				owner_player.call("apply_leech_heal", 5.0)

		grenade_detonated.emit(global_position)

	func _on_explosion_finished() -> void:
		explosion_finished.emit()
		queue_free()


class EmpParabolicRibbonVfx extends Node2D:
	## 贴地前滚轨迹的青蓝 -> 淡紫渐变拖尾光带与双色星火粒子（引爆后保留 0.38s 优雅渐隐）
	const FLIGHT_SAMPLE_MAX_AGE: float = 0.56
	const POST_DET_FADE: float = 0.38

	var _points: Array[Dictionary] = []
	var _sparks: Array[Dictionary] = []
	var _detonated: bool = false
	var _fade_timer: float = POST_DET_FADE
	var _spark_accum: float = 0.0

	func _ready() -> void:
		z_index = 41

	func push_point(world_pos: Vector2) -> void:
		if _detonated:
			return
		if _points.is_empty() or (_points[_points.size() - 1]["pos"] as Vector2).distance_to(world_pos) >= 4.0:
			_points.append({"pos": world_pos, "age": 0.0})
			if _points.size() > 140:
				_points.remove_at(0)
			if _points.size() >= 2:
				_spark_accum += 1.0
				if _spark_accum >= 2.0:
					_spark_accum = 0.0
					var tangent: Vector2 = (world_pos - (_points[_points.size() - 2]["pos"] as Vector2)).normalized()
					var ortho := Vector2(-tangent.y, tangent.x)
					_sparks.append({
						"pos": world_pos + ortho * randf_range(-5.0, 5.0),
						"vel": -tangent * randf_range(35.0, 85.0) + ortho * randf_range(-40.0, 40.0) + Vector2(0.0, randf_range(-20.0, 20.0)),
						"age": 0.0,
						"life": randf_range(0.26, 0.42),
						"size": randf_range(2.2, 4.0),
						"is_orange": randf() < 0.35,
					})

	func notify_detonated(impact_pos: Vector2) -> void:
		_points.append({"pos": impact_pos, "age": 0.0})
		_detonated = true
		_fade_timer = POST_DET_FADE

	func _process(delta: float) -> void:
		if not _detonated:
			for i in range(_points.size() - 1, -1, -1):
				_points[i]["age"] = float(_points[i]["age"]) + delta
				if float(_points[i]["age"]) > FLIGHT_SAMPLE_MAX_AGE and _points.size() > 6:
					_points.remove_at(i)
		else:
			_fade_timer -= delta
			for i in range(_points.size()):
				_points[i]["age"] = float(_points[i]["age"]) + delta * 0.45

		for i in range(_sparks.size() - 1, -1, -1):
			var sp: Dictionary = _sparks[i]
			sp["age"] = float(sp["age"]) + delta
			if float(sp["age"]) >= float(sp["life"]):
				_sparks.remove_at(i)
				continue
			var v: Vector2 = sp["vel"]
			v.y += 260.0 * delta
			v *= maxf(0.0, 1.0 - 2.4 * delta)
			sp["vel"] = v
			sp["pos"] = (sp["pos"] as Vector2) + v * delta

		if _detonated and _fade_timer <= 0.0 and _sparks.is_empty():
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var global_fade: float = clampf(_fade_timer / POST_DET_FADE, 0.0, 1.0) if _detonated else 1.0
		var n: int = _points.size()
		if n >= 2:
			var col_tail_aura := Color(0.545, 0.420, 1.0, 0.28)
			var col_head_aura := Color(0.0, 0.847, 1.0, 0.44)
			var col_tail_mid := Color(0.616, 0.482, 1.0, 0.82)
			var col_head_mid := Color(0.0, 0.961, 1.0, 0.94)
			var col_tail_core := Color(0.839, 0.784, 1.0, 0.88)
			var col_head_core := Color(0.941, 1.0, 1.0, 0.98)

			for i in range(n - 1):
				var p0: Vector2 = _points[i]["pos"]
				var p1: Vector2 = _points[i + 1]["pos"]
				var t0: float = float(i) / float(maxi(1, n - 1))
				var t1: float = float(i + 1) / float(maxi(1, n - 1))
				var tm: float = 0.5 * (t0 + t1)
				var age_fade: float = clampf(1.0 - float(_points[i]["age"]) / (FLIGHT_SAMPLE_MAX_AGE + 0.18), 0.12, 1.0)
				var alpha: float = clampf(pow(tm, 0.58) * age_fade * global_fade, 0.0, 1.0)
				if alpha <= 0.01:
					continue

				var c_aura := col_tail_aura.lerp(col_head_aura, tm)
				c_aura.a *= alpha
				var c_mid := col_tail_mid.lerp(col_head_mid, tm)
				c_mid.a *= alpha
				var c_core := col_tail_core.lerp(col_head_core, tm)
				c_core.a *= alpha

				draw_line(p0, p1, c_aura, lerpf(3.5, 16.5, tm), true)
				draw_line(p0, p1, c_mid, lerpf(1.6, 8.2, tm), true)
				draw_line(p0, p1, c_core, lerpf(0.8, 3.2, tm), true)

		# 细小青色/橙色星火粒子拖尾
		for sp in _sparks:
			var pos: Vector2 = sp["pos"]
			var u: float = clampf(float(sp["age"]) / maxf(0.01, float(sp["life"])), 0.0, 1.0)
			var sa: float = (1.0 - u) * global_fade
			var sz: float = float(sp["size"]) * (1.0 - 0.5 * u)
			var sc: Color = Color(1.0, 0.620, 0.231, sa) if bool(sp["is_orange"]) else Color(0.235, 0.973, 1.0, sa)
			draw_circle(pos, sz * 0.55, sc)
			draw_line(pos - Vector2(sz * 1.4, 0.0), pos + Vector2(sz * 1.4, 0.0), Color(1.0, 0.98, 1.0, sa * 0.9), 1.1, true)
			draw_line(pos - Vector2(0.0, sz * 1.4), pos + Vector2(0.0, sz * 1.4), Color(1.0, 0.98, 1.0, sa * 0.9), 1.1, true)


class EmpLayeredExplosionVfx extends Node2D:
	## 严格还原参考图的 5 层赛博电磁手雷爆炸特效 (总时长 0.56s)
	## 画家绘制顺序 (由后至前): Layer5余韵烟雾 -> Layer4A黑褐爆轰烟团与金属碎片 -> Layer1核心闪光与EMP电浆罩 -> Layer2双层同心横向椭圆冲击波 -> Layer3电磁闪电链 -> Layer4B橙黄高速火星
	signal finished

	const DURATION: float = 0.56

	var surface_y: float = 620.0
	var scale_mult: float = 1.0
	var cluster_upgrade: bool = false
	var bonus_damage: int = 38
	var owner_player: Node2D = null

	var _t: float = 0.0
	var _cluster_spawned: bool = false
	var _after_smoke: Array[Dictionary] = []
	var _blast_smoke: Array[Dictionary] = []
	var _shards: Array[Dictionary] = []
	var _sparks: Array[Dictionary] = []
	var _arcs: Array[Dictionary] = []
	var _arc_reseed_t: float = 0.0

	func _ready() -> void:
		z_index = 46
		VfxManager.spawn_pixelfx("emp_nova", global_position, 2.5 * scale_mult, false, 0.0, Color(0.90, 1.18, 1.32, 1.0), 47)
		VfxManager.spawn_pixelfx("barrel_boom", global_position, 2.1 * scale_mult, false, 0.0, Color(1.16, 1.06, 1.08, 1.0), 48)
		var rng := RandomNumberGenerator.new()
		rng.seed = int(Time.get_ticks_usec() % 65521) + 31

		# Layer 5: 暗蓝紫色余韵烟雾团 (缓慢上升消散)
		for i in range(9):
			_after_smoke.append({
				"pos": Vector2(rng.randf_range(-52.0, 52.0), rng.randf_range(-24.0, 8.0)) * scale_mult,
				"vel": Vector2(rng.randf_range(-28.0, 28.0), rng.randf_range(-78.0, -38.0)) * scale_mult,
				"r0": rng.randf_range(22.0, 36.0) * scale_mult,
				"r1": rng.randf_range(44.0, 68.0) * scale_mult,
				"delay": rng.randf_range(0.04, 0.14),
				"warm": rng.randf() < 0.35,
			})

		# Layer 4A: 围裹核心闪光的暗色/黑褐色爆轰烟球 (还原参考图核爆外围厚重烟球轮廓)
		for i in range(18):
			var ang: float = (float(i) / 18.0) * TAU + rng.randf_range(-0.15, 0.15)
			if sin(ang) > 0.30:
				ang = -absf(ang) * 0.62
			var spd: float = rng.randf_range(120.0, 228.0) * scale_mult
			_blast_smoke.append({
				"dir": Vector2.from_angle(ang),
				"dist": spd * 0.34,
				"r": rng.randf_range(19.0, 34.0) * scale_mult,
				"rim": rng.randf() < 0.72,
			})

		# Layer 4A: 深色旋转机械碎片
		for i in range(10):
			var ang: float = rng.randf_range(-PI * 0.94, -PI * 0.06)
			var spd: float = rng.randf_range(210.0, 440.0) * scale_mult
			_shards.append({
				"pos": Vector2(rng.randf_range(-10.0, 10.0), rng.randf_range(-12.0, 4.0)),
				"vel": Vector2.from_angle(ang) * spd,
				"ang": rng.randf_range(0.0, TAU),
				"spin": rng.randf_range(-18.0, 18.0),
				"sz": rng.randf_range(4.5, 8.5) * scale_mult,
				"is_cyan": rng.randf() < 0.5,
			})

		# Layer 4B: 四散橙黄/高能青白火花粒子
		for i in range(22):
			var ang: float = rng.randf_range(-PI * 0.96, -PI * 0.04)
			if i % 5 == 0:
				ang = rng.randf_range(0.08, PI - 0.08)
			var spd: float = rng.randf_range(260.0, 560.0) * scale_mult
			_sparks.append({
				"pos": Vector2(rng.randf_range(-8.0, 8.0), rng.randf_range(-8.0, 6.0)),
				"vel": Vector2.from_angle(ang) * spd,
				"life": rng.randf_range(0.28, 0.48),
				"sz": rng.randf_range(2.2, 4.6) * scale_mult,
				"tone": i % 3,
			})

		_rebuild_lightning_chains(rng)

	func _rebuild_lightning_chains(rng: RandomNumberGenerator) -> void:
		_arcs.clear()
		for i in range(8):
			var base_ang: float = (float(i) / 8.0) * TAU + rng.randf_range(-0.22, 0.22)
			var max_len: float = rng.randf_range(88.0, 152.0) * scale_mult
			var pts := PackedVector2Array([Vector2.ZERO])
			var segs: int = 5
			var ortho := Vector2(-sin(base_ang), cos(base_ang))
			for s in range(1, segs + 1):
				var frac: float = float(s) / float(segs)
				var jitter: float = rng.randf_range(-20.0, 20.0) * scale_mult * sin(frac * PI)
				pts.append(Vector2.from_angle(base_ang) * (max_len * frac) + ortho * jitter)
			var fork := PackedVector2Array()
			if i % 2 == 0:
				var f_origin := pts[2]
				fork.append(f_origin)
				var f_ang := base_ang + rng.randf_range(-0.75, 0.75)
				fork.append(f_origin + Vector2.from_angle(f_ang) * (24.0 * scale_mult))
				fork.append(f_origin + Vector2.from_angle(f_ang + rng.randf_range(-0.4, 0.4)) * (48.0 * scale_mult))
			_arcs.append({
				"pts": pts,
				"fork": fork,
				"is_cyan": (i % 2 == 0),
			})

	func _process(delta: float) -> void:
		_t += delta
		var local_ground_y: float = surface_y - global_position.y

		if cluster_upgrade and not _cluster_spawned and _t >= 0.11:
			_cluster_spawned = true
			_trigger_cluster_sub_bursts()

		for sp in _after_smoke:
			if _t >= float(sp["delay"]):
				sp["pos"] = (sp["pos"] as Vector2) + (sp["vel"] as Vector2) * delta
				sp["vel"] = (sp["vel"] as Vector2) * maxf(0.0, 1.0 - 1.8 * delta)

		for sh in _shards:
			var v: Vector2 = sh["vel"]
			v.y += 980.0 * delta
			var np: Vector2 = (sh["pos"] as Vector2) + v * delta
			if np.y >= local_ground_y and v.y > 0.0:
				np.y = local_ground_y
				v.y = -absf(v.y) * 0.36
				v.x *= 0.65
			sh["vel"] = v
			sh["pos"] = np
			sh["ang"] = float(sh["ang"]) + float(sh["spin"]) * delta

		for sk in _sparks:
			var v: Vector2 = sk["vel"]
			v.y += 640.0 * delta
			v *= maxf(0.0, 1.0 - 3.6 * delta)
			var np: Vector2 = (sk["pos"] as Vector2) + v * delta
			if np.y >= local_ground_y and v.y > 0.0:
				np.y = local_ground_y
				v.y = -absf(v.y) * 0.42
			sk["vel"] = v
			sk["pos"] = np

		_arc_reseed_t += delta
		if _arc_reseed_t >= 0.036:
			_arc_reseed_t = 0.0
			var rng := RandomNumberGenerator.new()
			rng.seed = int(Time.get_ticks_usec() % 99991) + int(_t * 1000.0)
			_rebuild_lightning_chains(rng)

		if _t >= DURATION:
			finished.emit()
			queue_free()
			return
		queue_redraw()

	func _trigger_cluster_sub_bursts() -> void:
		var parent_node := get_parent()
		if parent_node == null:
			return
		AudioSynth.play_sfx("emp_blast", 1.16, 1.28, -5.0)
		for dx in [-108.0, 108.0]:
			var sub_pos := Vector2(global_position.x + dx, minf(global_position.y, surface_y - 4.0))
			var sub := EmpLayeredExplosionVfx.new()
			sub.global_position = sub_pos
			sub.surface_y = surface_y
			sub.scale_mult = 0.65
			sub.cluster_upgrade = false
			parent_node.add_child(sub)
			for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
				if is_instance_valid(node) and node is Node2D and node.has_method("take_damage"):
					var np := (node as Node2D).global_position + Vector2(0.0, -42.0)
					if np.distance_to(sub_pos) <= 135.0:
						node.take_damage(bonus_damage, Vector2(signf(dx) * 140.0, -135.0), true, 0.24, 92.0, true, sub_pos.x)

	func _draw() -> void:
		var u_total: float = clampf(_t / DURATION, 0.0, 1.0)

		# --- LAYER 5 (Backmost): 余韵烟雾层 (#231D42 / #3B2E63, 0.04s ~ 0.56s) ---
		# 真实像素爆轰承担烟团主体；保留地面冲击环、电弧与金属碎屑，避免矢量圆遮住像素帧。
		for sm in (_after_smoke if not VfxManager.has_pixelfx("barrel_boom") else []):
			var d0: float = float(sm["delay"])
			if _t < d0:
				continue
			var su: float = clampf((_t - d0) / (DURATION - d0), 0.0, 1.0)
			var sa: float = sin(PI * su) * 0.62 * (1.0 - su * 0.35)
			var sr: float = lerpf(float(sm["r0"]), float(sm["r1"]), 1.0 - pow(1.0 - su, 2.0))
			var scol := Color(0.231, 0.180, 0.388, sa) if bool(sm["warm"]) else Color(0.137, 0.114, 0.259, sa)
			draw_circle(sm["pos"], sr, scol)

		# --- LAYER 1A (Dome): 半透明青蓝 EMP 球形能量罩与柔和外晕 (0.00s ~ 0.38s) ---
		if _t < 0.38 and not VfxManager.has_pixelfx("emp_nova"):
			var du: float = clampf(_t / 0.38, 0.0, 1.0)
			var d_ease: float = 1.0 - pow(1.0 - du, 3.0)
			var d_fade: float = 1.0 - pow(du, 1.55)
			var dome_r: float = lerpf(28.0, 128.0, d_ease) * scale_mult
			draw_circle(Vector2.ZERO, dome_r, Color(0.20, 0.46, 1.0, 0.16 * d_fade))
			draw_circle(Vector2.ZERO, dome_r * 0.78, Color(0.0, 0.847, 1.0, 0.10 * d_fade))
			draw_arc(Vector2.ZERO, dome_r, -PI * 1.02, 0.06, 32, Color(0.0, 0.88, 1.0, 0.62 * d_fade), 3.6 * scale_mult, true)

		# --- LAYER 4A (Mid-Back): 围绕核心翻涌的暗色/黑褐色爆轰烟团 + 机械碎片 (0.00s ~ 0.48s) ---
		if _t < 0.48:
			var bu: float = clampf(_t / 0.48, 0.0, 1.0)
			var b_ease: float = 1.0 - pow(1.0 - bu, 4.0)
			var b_alpha: float = 1.0 if bu < 0.42 else clampf((1.0 - bu) / 0.58, 0.0, 1.0)
			for bs in (_blast_smoke if not VfxManager.has_pixelfx("barrel_boom") else []):
				var bp: Vector2 = (bs["dir"] as Vector2) * float(bs["dist"]) * b_ease
				var br: float = float(bs["r"]) * lerpf(0.58, 1.24, b_ease)
				draw_circle(bp, br, Color(0.118, 0.086, 0.157, 0.92 * b_alpha)) # #1E1628 外烟壳
				draw_circle(bp * 0.84, br * 0.78, Color(0.247, 0.145, 0.216, 0.90 * b_alpha)) # #3F2537 黑褐烟体
				if bool(bs["rim"]) and bu < 0.62:
					draw_circle(bp * 0.68, br * 0.48, Color(0.580, 0.240, 0.340, 0.78 * (1.0 - bu / 0.62))) # 被核心火光照亮的紫红内缘

			for sh in _shards:
				var sha: float = clampf(1.0 - bu * 0.9, 0.0, 1.0)
				var sz: float = float(sh["sz"])
				var pos: Vector2 = sh["pos"]
				var ang: float = float(sh["ang"])
				var p_a := pos + Vector2.from_angle(ang) * sz
				var p_b := pos + Vector2.from_angle(ang + 2.1) * (sz * 0.75)
				var p_c := pos + Vector2.from_angle(ang + 4.3) * (sz * 0.85)
				draw_colored_polygon(PackedVector2Array([p_a, p_b, p_c]), Color(0.169, 0.192, 0.267, sha)) # #2B3144
				var edge_c := Color(0.0, 0.941, 1.0, sha * 0.85) if bool(sh["is_cyan"]) else Color(1.0, 0.620, 0.231, sha * 0.85)
				draw_line(p_a, p_b, edge_c, 1.4, true)

		# --- LAYER 1B (Core Center): 中心高亮度白黄/橙红/品红核心闪光从烟雾中心迸出 (0.00s ~ 0.34s) ---
		if _t < 0.34 and not VfxManager.has_pixelfx("barrel_boom"):
			var cu: float = clampf(_t / 0.34, 0.0, 1.0)
			var c_fade: float = 1.0 - pow(cu, 1.55)
			var core_r: float = lerpf(48.0, 14.0, cu) * scale_mult
			draw_circle(Vector2.ZERO, core_r * 1.48, Color(1.0, 0.165, 0.522, 0.22 * c_fade)) # #FF2A85 柔化品红大晕
			draw_circle(Vector2.ZERO, core_r * 1.15, Color(1.0, 0.165, 0.522, 0.42 * c_fade)) # #FF2A85 品红光团
			draw_circle(Vector2.ZERO, core_r * 0.86, Color(1.0, 0.427, 0.110, 0.82 * c_fade)) # #FF6D1C 橙红火焰核
			draw_circle(Vector2.ZERO, core_r * 0.54, Color(1.0, 0.976, 0.824, 0.98 * c_fade)) # #FFF9D2 高亮白黄中心
			if _t < 0.10:
				var sp_a: float = 1.0 - (_t / 0.10)
				var sp_len: float = lerpf(82.0, 118.0, _t / 0.10) * scale_mult
				draw_line(Vector2(-sp_len, 0.0), Vector2(sp_len, 0.0), Color(1.0, 1.0, 0.96, sp_a), 4.6 * sp_a, true)
				draw_line(Vector2(0.0, -sp_len * 0.85), Vector2(0.0, sp_len * 0.85), Color(1.0, 1.0, 0.96, sp_a), 4.6 * sp_a, true)

		# --- LAYER 2 (Ground/Mid Plane): 2 层同心水平椭圆霓虹冲击波环 (内层亮青 / 外层紫蓝, 0.00s ~ 0.42s) ---
		if _t < 0.42:
			var ru: float = clampf(_t / 0.42, 0.0, 1.0)
			var r_ease_out: float = 1.0 - pow(1.0 - ru, 3.0)
			var r_ease_in: float = 1.0 - pow(1.0 - ru, 4.0)
			var r_fade: float = 1.0 if ru < 0.30 else clampf((1.0 - ru) / 0.70, 0.0, 1.0)

			var rx_outer: float = lerpf(26.0, 186.0, r_ease_out) * scale_mult
			var rx_inner: float = lerpf(18.0, 142.0, r_ease_in) * scale_mult
			var ring_y: float = clampf(surface_y - global_position.y, -4.0, 22.0)

			draw_set_transform(Vector2(0.0, ring_y), 0.0, Vector2(1.0, 0.235))
			# 外层紫蓝冲击波环 (#7B5CFF / #3B82F6)
			draw_arc(Vector2.ZERO, rx_outer, 0.0, TAU, 44, Color(0.231, 0.510, 0.965, 0.32 * r_fade), 18.0 * scale_mult, true)
			draw_arc(Vector2.ZERO, rx_outer, 0.0, TAU, 44, Color(0.482, 0.361, 1.0, 0.92 * r_fade), 7.5 * scale_mult, true)
			# 内层亮青核心冲击波环 (#00F5FF / #E8FFFF)
			draw_arc(Vector2.ZERO, rx_inner, 0.0, TAU, 44, Color(0.0, 0.961, 1.0, 0.38 * r_fade), 14.0 * scale_mult, true)
			draw_arc(Vector2.ZERO, rx_inner, 0.0, TAU, 44, Color(0.0, 0.961, 1.0, 0.96 * r_fade), 6.2 * scale_mult, true)
			draw_arc(Vector2.ZERO, rx_inner, 0.0, TAU, 44, Color(0.910, 1.0, 1.0, 0.98 * r_fade), 2.4 * scale_mult, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# --- LAYER 3 (Front): 紫白色/青色电磁闪电链与电流丝 (0.00s ~ 0.40s) ---
		if _t < 0.40:
			var au: float = clampf(_t / 0.40, 0.0, 1.0)
			var aa: float = clampf(1.0 - pow(au, 1.4), 0.0, 1.0)
			for arc in _arcs:
				var pts: PackedVector2Array = arc["pts"]
				var fork: PackedVector2Array = arc["fork"]
				var gcol: Color = Color(0.0, 0.941, 1.0, 0.72 * aa) if bool(arc["is_cyan"]) else Color(0.780, 0.490, 1.0, 0.72 * aa)
				var ccol: Color = Color(0.937, 1.0, 1.0, 0.98 * aa) if bool(arc["is_cyan"]) else Color(0.980, 0.949, 1.0, 0.98 * aa)
				draw_polyline(pts, gcol, 4.6 * scale_mult, true)
				draw_polyline(pts, ccol, 1.8 * scale_mult, true)
				if fork.size() >= 2:
					draw_polyline(fork, gcol, 3.0 * scale_mult, true)
					draw_polyline(fork, ccol, 1.2 * scale_mult, true)

		# --- LAYER 4B (Frontmost): 四散橙黄高速火花粒子 (0.00s ~ 0.48s) ---
		if u_total < 0.90:
			for sk in _sparks:
				var slife: float = float(sk["life"])
				if _t >= slife:
					continue
				var su: float = clampf(_t / slife, 0.0, 1.0)
				var sa: float = 1.0 - su
				var pos: Vector2 = sk["pos"]
				var v: Vector2 = sk["vel"]
				var tail_p: Vector2 = pos - v.normalized() * clampf(v.length() * 0.022, 4.0, 16.0)
				var tone: int = int(sk["tone"])
				var col: Color = Color(1.0, 0.902, 0.427, sa) if tone == 0 else (Color(1.0, 0.541, 0.118, sa) if tone == 1 else Color(0.282, 0.973, 1.0, sa))
				draw_line(tail_p, pos, col, float(sk["sz"]) * 0.9, true)
				draw_circle(pos, float(sk["sz"]) * 0.55, Color(1.0, 0.98, 0.92, sa))


class PhantomEchoMine extends Node2D:
	var damage: int = 42
	var owner_player: Node2D = null
	var _delay: float = 0.40

	func _ready() -> void:
		z_index = 38
		# 蓄势态像素特斯拉线圈电弧阵 (lightning/tesla-coil)
		VfxManager.attach_looping_pixelfx(self, "fx_echo_trap", 1.55, Color(1.25, 1.35, 1.5, 1.0), Vector2(0, 22))

	func _process(delta: float) -> void:
		_delay -= delta
		if _delay <= 0.0:
			AudioSynth.play_sfx("emp_blast", 1.15, 1.3, -6.0)
			VfxManager.spawn_pixelfx("skill_emp_dome", global_position + Vector2(0, 16), 1.95)
			VfxManager.spawn_pixelfx("chain_zap", global_position, 2.5)
			VfxManager.spawn_sparks(global_position, VfxManager.COLOR_TECH_CYAN, 14, 1.0)
			var hit_any: bool = false
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e is Node2D and e.has_method("take_damage"):
					if (e as Node2D).global_position.distance_to(global_position) <= 140.0:
						e.take_damage(damage, Vector2(0, -140), false, 0.2, 48.0, true, global_position.x)
						hit_any = true
			if hit_any and is_instance_valid(owner_player) and owner_player.has_method("add_energy"):
				owner_player.call("add_energy", 5.0)
			queue_free()


class EmpParryLingeringField extends Node2D:
	var owner_player: Node2D = null
	var _life: float = 0.45

	func _process(delta: float) -> void:
		_life -= delta
		if _life <= 0.0:
			queue_free()
			return
		for orb in get_tree().get_nodes_in_group("parryables"):
			if is_instance_valid(orb) and orb is Node2D and orb.has_method("trigger_parry"):
				if (orb as Node2D).global_position.distance_to(global_position) <= 205.0:
					orb.call("trigger_parry", owner_player)
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(enemy) and enemy is Node2D and enemy.has_method("try_parry_melee"):
				if (enemy as Node2D).global_position.distance_to(global_position) <= 205.0:
					enemy.call("try_parry_melee", owner_player)


# =========================================================================
# 雷恩专属卡片技能实体组 (熔岩裂隙 / 幻影剑魂 / 御剑飞刃 / 见切天罚 / 旋风斩 / 居合痕)
# =========================================================================
class RyanMagmaPillarZone extends Node2D:
	var damage: int = 44
	var delay: float = 0.0
	var owner_player: Node2D = null
	var _age: float = 0.0
	var _erupted: bool = false
	var _burn_tick: float = 0.0
	const TOTAL_LIFE: float = 3.55

	func _ready() -> void:
		z_index = 26

	func _process(delta: float) -> void:
		_age += delta
		if _age >= TOTAL_LIFE:
			queue_free()
			return
		if not _erupted and _age >= delay:
			_erupted = true
			VfxManager.spawn_pixelfx("skill_rising_pillar", global_position, 1.55, false, 0.0, Color(1.45, 0.58, 0.16, 1.0))
			VfxManager.spawn_sparks(global_position + Vector2(0.0, -32.0), Color(1.0, 0.42, 0.14), 10, 1.05)
			AudioSynth.play_sfx("explode", 1.15, 1.32, -8.0)
			for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
				if is_instance_valid(node) and node is Node2D and node.has_method("take_damage"):
					var npos := (node as Node2D).global_position
					if absf(npos.x - global_position.x) <= 56.0 and absf(npos.y - global_position.y) <= 135.0:
						node.take_damage(damage, Vector2(0.0, -290.0), true, 0.24, 34.0, true, global_position.x)
		if _erupted:
			_burn_tick -= delta
			if _burn_tick <= 0.0:
				_burn_tick = 0.55
				for e in get_tree().get_nodes_in_group("enemies"):
					if is_instance_valid(e) and e is Node2D and e.has_method("take_damage"):
						var ep := (e as Node2D).global_position
						if absf(ep.x - global_position.x) <= 58.0 and absf(ep.y - global_position.y) <= 44.0:
							if e.has_method("apply_slow"):
								e.call("apply_slow", 0.35, 0.75)
							e.take_damage(maxi(8, int(float(damage) * 0.28)), Vector2.ZERO, false, 0.02, 10.0, true, global_position.x)
		queue_redraw()

	func _draw() -> void:
		if not _erupted:
			return
		var rem: float = clampf((TOTAL_LIFE - _age) / (TOTAL_LIFE - delay), 0.0, 1.0)
		draw_rect(Rect2(-46.0, -8.0, 92.0, 10.0), Color(1.0, 0.32, 0.08, 0.48 * rem), true)
		draw_line(Vector2(-44.0, -2.0), Vector2(44.0, -2.0), Color(1.0, 0.82, 0.24, 0.85 * rem), 2.6, true)
		var p_age: float = _age - delay
		if p_age < 0.26:
			var pu: float = 1.0 - p_age / 0.26
			draw_rect(Rect2(-18.0 * pu, -138.0 * sin(PI * clampf(p_age / 0.26, 0.0, 1.0)), 36.0 * pu, 138.0), Color(1.25, 0.44, 0.14, 0.55 * pu), true)


class RyanPhantomCloneSlash extends Node2D:
	var facing: float = 1.0
	var damage: int = 62
	var reach_x: float = 195.0
	var owner_player: Node2D = null
	var _t: float = 0.0
	var _slashed: bool = false

	func _ready() -> void:
		z_index = 39

	func _process(delta: float) -> void:
		_t += delta
		if not _slashed and _t >= 0.22:
			_slashed = true
			AudioSynth.play_sfx("sword_slash_2", 1.15, 1.25, -4.5)
			VfxManager.spawn_pixelfx("ryan_cleave", global_position, 2.0, facing < 0.0, 0.0, Color(1.45, 0.35, 0.88, 0.85))
			var box := Rect2(global_position.x + (-20.0 if facing > 0.0 else -reach_x), global_position.y - 145.0, reach_x + 20.0, 160.0)
			for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
				if is_instance_valid(node) and node is Node2D and node.has_method("take_damage"):
					var rp := (node as Node2D).global_position
					if box.has_point(rp + Vector2(0.0, -44.0)) or box.has_point(rp):
						node.take_damage(damage, Vector2(facing * 260.0, -140.0), true, 0.18, 42.0, true, global_position.x)
		if _t >= 0.48:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var a: float = clampf(1.0 - absf(_t - 0.22) / 0.24, 0.0, 1.0)
		var f: float = facing
		# 霓虹绯红幽灵剑魂轮廓与重斩残弧
		draw_circle(Vector2(0.0, -56.0), 16.0, Color(1.0, 0.18, 0.56, 0.42 * a))
		draw_line(Vector2(0.0, -76.0), Vector2(0.0, -12.0), Color(1.0, 0.28, 0.68, 0.72 * a), 14.0, true)
		if _slashed:
			var arc_pts := PackedVector2Array()
			for i in range(13):
				var ang: float = lerpf(-1.2, 0.85, float(i) / 12.0)
				arc_pts.append(Vector2(f * 18.0 + cos(ang) * 115.0 * f, -52.0 + sin(ang) * 90.0))
			draw_polyline(arc_pts, Color(1.25, 0.22, 0.64, 0.92 * a), 8.0, true)
			draw_polyline(arc_pts, Color(1.0, 0.88, 0.95, 0.96 * a), 3.0, true)


class RyanOrbitingBladesController extends Node2D:
	var host_player: CharacterBody2D = null
	var _t: float = 0.0
	var _fire_cd: float = 0.5

	func _process(delta: float) -> void:
		if not is_instance_valid(host_player):
			return
		var active: bool = str(host_player.get("char_id")) == "ryan" and SaveManager.has_chip("ryan_floating_blades")
		if visible != active:
			visible = active
		if not active:
			return
		_t += delta * 3.1
		_fire_cd -= delta
		if _fire_cd <= 0.0:
			var nearest: Node2D = null
			var best_d: float = 520.0
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e is Node2D and e.get("is_dead_ragdoll") != true:
					var d := (e as Node2D).global_position.distance_to(host_player.global_position)
					if d < best_d:
						best_d = d
						nearest = e as Node2D
			if nearest != null:
				_fire_cd = 0.85
				var canvas := VfxManager.get_canvas()
				if canvas != null:
					var fb := RyanFlyingBladeProj.new()
					fb.global_position = host_player.global_position + Vector2(cos(_t) * 44.0, -56.0 + sin(_t) * 18.0)
					fb.target_node = nearest
					fb.damage = int(34.0 * SaveManager.get_damage_multiplier())
					fb.owner_player = host_player
					canvas.add_child(fb)
			else:
				_fire_cd = 0.25
		queue_redraw()

	func _draw() -> void:
		for i in range(3):
			var a: float = _t + float(i) * (TAU / 3.0)
			var p := Vector2(cos(a) * 46.0, -56.0 + sin(a) * 20.0)
			var pts := PackedVector2Array([
				p + Vector2(0.0, -14.0),
				p + Vector2(5.5, 2.0),
				p + Vector2(0.0, 9.0),
				p + Vector2(-5.5, 2.0),
			])
			draw_colored_polygon(pts, Color(1.0, 0.24, 0.62, 0.92))
			draw_colored_polygon(PackedVector2Array([p + Vector2(0.0, -10.0), p + Vector2(2.2, 2.0), p + Vector2(0.0, 5.5), p + Vector2(-2.2, 2.0)]), Color.WHITE)


class RyanFlyingBladeProj extends Node2D:
	var target_node: Node2D = null
	var damage: int = 34
	var owner_player: Node2D = null
	var _vel: Vector2 = Vector2.RIGHT * 780.0
	var _life: float = 1.15
	var _pixel_blade: Node2D = null

	func _ready() -> void:
		z_index = 41
		if is_instance_valid(target_node):
			_vel = ((target_node.global_position + Vector2(0.0, -45.0)) - global_position).normalized() * 820.0
		rotation = _vel.angle()
		_pixel_blade = VfxManager.attach_looping_pixelfx(self, "fx_flying_blade", 1.15, Color(1.18, 1.06, 1.24, 1.0))

	func _process(delta: float) -> void:
		_life -= delta
		if _life <= 0.0:
			queue_free()
			return
		if is_instance_valid(target_node) and target_node.get("is_dead_ragdoll") != true:
			var desired := ((target_node.global_position + Vector2(0.0, -45.0)) - global_position).normalized() * 920.0
			_vel = _vel.lerp(desired, 9.5 * delta)
		global_position += _vel * delta
		rotation = _vel.angle()
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and e is Node2D and e.has_method("take_damage"):
				var ep := (e as Node2D).global_position + Vector2(0.0, -45.0)
				if ep.distance_to(global_position) <= 44.0:
					e.take_damage(damage, _vel.normalized() * 140.0, false, 0.06, 26.0, true, global_position.x)
					VfxManager.spawn_pixelfx("hit_spark", global_position, 1.55)
					AudioSynth.play_sfx("sword_hit", 1.15, 1.28, -8.5)
					queue_free()
					return
		queue_redraw()

	func _draw() -> void:
		if is_instance_valid(_pixel_blade):
			return
		var poly := PackedVector2Array([Vector2(18.0, 0.0), Vector2(-4.0, -5.0), Vector2(-14.0, 0.0), Vector2(-4.0, 5.0)])
		draw_colored_polygon(poly, Color(1.0, 0.24, 0.64, 0.96))
		draw_line(Vector2(-24.0, 0.0), Vector2(14.0, 0.0), Color.WHITE, 2.2, true)


class RyanJudgmentPillarVfx extends Node2D:
	var damage: int = 115
	var owner_player: Node2D = null
	var _t: float = 0.0
	var _hit_done: bool = false
	var _has_pixels: bool = false

	func _ready() -> void:
		z_index = 46
		# 定位法阵负责前摇，金色火柱负责命中语义；原攻击位置与判定保持不变。
		_has_pixels = VfxManager.spawn_pixelfx("fx_holy_judgment", global_position, 1.6, false, 0.0, Color(1.22, 1.15, 0.96, 1.0), 45) != null
		VfxManager.spawn_pixelfx("skill_rising_pillar", global_position, 1.75, false, 0.0, Color(1.12, 1.14, 1.22, 1.0), 46)

	func _process(delta: float) -> void:
		_t += delta
		if not _hit_done:
			_hit_done = true
			AudioSynth.play_sfx("parry_clash", 0.85, 0.95, -1.5)
			VfxManager.spawn_pixelfx("crit_burst", global_position + Vector2(0.0, -48.0), 1.1)
			VfxManager.spawn_sparks(global_position + Vector2(0.0, -32.0), Color(1.0, 0.88, 0.24), 18, 1.35)
			GameManager.request_shake(11.0, 0.20)
			for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
				if is_instance_valid(node) and node is Node2D and node.has_method("take_damage"):
					var np := (node as Node2D).global_position
					if absf(np.x - global_position.x) <= 95.0 and absf(np.y - global_position.y) <= 180.0:
						node.take_damage(damage, Vector2(0.0, -320.0), true, 0.35, 95.0, true, global_position.x)
		if _t >= 0.42:
			queue_free()
			return
		if not _has_pixels:
			queue_redraw()

	func _draw() -> void:
		if _has_pixels:
			return
		var a: float = clampf(1.0 - _t / 0.42, 0.0, 1.0)
		var w: float = 54.0 * a
		draw_rect(Rect2(-w, -460.0, w * 2.0, 470.0), Color(1.0, 0.82, 0.22, 0.38 * a), true)
		draw_rect(Rect2(-w * 0.42, -460.0, w * 0.84, 470.0), Color(1.0, 0.98, 0.85, 0.92 * a), true)


class RyanWhirlwindRingVfx extends Node2D:
	var damage: int = 58
	var owner_player: Node2D = null
	var _t: float = 0.0
	var _did_hit: bool = false
	var _has_pixels: bool = false

	func _ready() -> void:
		z_index = 43
		_has_pixels = VfxManager.spawn_pixelfx("fx_whirlwind", global_position, 1.7, false, 0.0, Color(1.20, 1.08, 1.22, 1.0), 42) != null

	func _process(delta: float) -> void:
		_t += delta
		if not _did_hit:
			_did_hit = true
			for orb in get_tree().get_nodes_in_group("parryables"):
				if is_instance_valid(orb) and orb is Node2D and orb.has_method("trigger_parry"):
					if (orb as Node2D).global_position.distance_to(global_position) <= 185.0:
						orb.call("trigger_parry", owner_player)
			for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
				if is_instance_valid(node) and node is Node2D and node.has_method("take_damage"):
					var ep := (node as Node2D).global_position + Vector2(0.0, -44.0)
					if ep.distance_to(global_position) <= 165.0:
						var push_x := signf(ep.x - global_position.x)
						if push_x == 0.0:
							push_x = 1.0
						node.take_damage(damage, Vector2(push_x * 260.0, -180.0), true, 0.16, 36.0, true, global_position.x)
		if _t >= 0.30:
			queue_free()
			return
		if not _has_pixels:
			queue_redraw()

	func _draw() -> void:
		if _has_pixels:
			return
		var u: float = clampf(_t / 0.30, 0.0, 1.0)
		var a: float = 1.0 - u
		var r: float = lerpf(85.0, 168.0, u)
		draw_arc(Vector2.ZERO, r, _t * 16.0, _t * 16.0 + TAU * 0.82, 32, Color(1.0, 0.22, 0.62, 0.92 * a), 10.0 * a, true)
		draw_arc(Vector2.ZERO, r * 0.84, -_t * 14.0, -_t * 14.0 + TAU * 0.72, 28, Color(1.0, 0.88, 0.32, 0.88 * a), 4.0 * a, true)


class RyanIaidoDashSlashVfx extends Node2D:
	var p0: Vector2 = Vector2.ZERO
	var p1: Vector2 = Vector2.ZERO
	var _t: float = 0.0
	var _has_pixels: bool = false

	func _ready() -> void:
		z_index = 44
		_has_pixels = VfxManager.spawn_beam_pixelfx("fx_chain_arc_beam", p0, p1, 0.62, Color(1.24, 0.96, 1.18, 1.0)) != null

	func _process(delta: float) -> void:
		_t += delta
		if _t >= 0.28:
			queue_free()
			return
		if not _has_pixels:
			queue_redraw()

	func _draw() -> void:
		if _has_pixels:
			return
		var a: float = clampf(1.0 - _t / 0.28, 0.0, 1.0)
		draw_line(p0, p1, Color(1.0, 0.18, 0.56, 0.72 * a), 14.0 * a, true)
		draw_line(p0, p1, Color(1.0, 0.92, 0.98, 0.98 * a), 4.2 * a, true)


# =========================================================================
# 星野(女枪)专属卡片技能实体组 (微型追踪飞弹 / 浮游僚机 / 绝对零度冰爆 / 子母感电力场)
# =========================================================================
class HoshinoMicroMissile extends Node2D:
	var facing_dir: float = 1.0
	var damage: int = 38
	var launch_angle: float = -0.55
	var owner_player: Node2D = null
	var _vel: Vector2 = Vector2.ZERO
	var _target: Node2D = null
	var _t: float = 0.0
	var _exploded: bool = false
	var _pixel_missile: Node2D = null

	func _ready() -> void:
		z_index = 42
		_vel = Vector2(facing_dir * 320.0, -340.0).rotated(launch_angle)
		rotation = _vel.angle()
		_pixel_missile = VfxManager.attach_looping_pixelfx(self, "fx_micro_missile", 1.0, Color(1.12, 1.14, 1.18, 1.0))
		AudioSynth.play_sfx("missile_launch", 1.15, 1.32, -8.0)

	func _process(delta: float) -> void:
		if _exploded:
			return
		_t += delta
		if _t >= 1.65:
			_detonate()
			return
		if not is_instance_valid(_target) or _target.get("is_dead_ragdoll") == true:
			var best_d := 780.0
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e is Node2D and e.get("is_dead_ragdoll") != true:
					var d := (e as Node2D).global_position.distance_to(global_position)
					if d < best_d:
						best_d = d
						_target = e as Node2D
		if _t >= 0.10 and is_instance_valid(_target):
			var goal := _target.global_position + Vector2(0.0, -45.0)
			var desired := (goal - global_position).normalized() * 880.0
			_vel = _vel.lerp(desired, 7.8 * delta)
		else:
			_vel = _vel.lerp(Vector2(facing_dir * 640.0, -40.0), 3.0 * delta)
		global_position += _vel * delta
		rotation = _vel.angle()
		for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
			if is_instance_valid(node) and node is Node2D and node.has_method("take_damage"):
				var np := (node as Node2D).global_position + Vector2(0.0, -42.0)
				if np.distance_to(global_position) <= 40.0:
					_detonate()
					return
		queue_redraw()

	func _detonate() -> void:
		_exploded = true
		VfxManager.spawn_pixelfx("barrel_boom", global_position, 1.4)
		VfxManager.spawn_sparks(global_position, Color(0.18, 0.94, 1.0), 12, 1.15)
		AudioSynth.play_sfx("missile_hit", 1.15, 1.28, -7.0)
		var hit_any := false
		for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
			if is_instance_valid(node) and node is Node2D and node.has_method("take_damage"):
				var np := (node as Node2D).global_position + Vector2(0.0, -42.0)
				if np.distance_to(global_position) <= 108.0:
					node.take_damage(damage, _vel.normalized() * 180.0 + Vector2(0, -120), true, 0.10, 28.0, true, global_position.x)
					if not node.is_in_group("destructibles"):
						hit_any = true
		if hit_any and is_instance_valid(owner_player) and owner_player.has_method("add_energy"):
			owner_player.call("add_energy", 2.5)
		queue_free()

	func _draw() -> void:
		if is_instance_valid(_pixel_missile):
			return
		draw_rect(Rect2(-12.0, -2.5, 16.0, 5.0), Color(0.22, 0.92, 1.0), true)
		draw_colored_polygon(PackedVector2Array([Vector2(4.0, -3.5), Vector2(12.0, 0.0), Vector2(4.0, 3.5)]), Color(1.0, 0.42, 0.72))
		draw_circle(Vector2(-13.0, 0.0), 4.0, Color(1.0, 0.84, 0.28, 0.85))


class HoshinoOrbitDroneNode extends Node2D:
	const FRIENDLY_FRAMES := preload("res://assets/sprites/enemies_forge/drone_forge/godot/drone_forge.tres")
	var host_player: CharacterBody2D = null
	var _t: float = 0.0
	var _shoot_cd: float = 0.45
	var _aim_dir := Vector2.RIGHT
	var _lock_target: Vector2 = Vector2.ZERO
	var _has_lock: bool = false
	var _muzzle_flash: float = 0.0
	var _recoil: float = 0.0
	var _drone_sprite: AnimatedSprite2D = null

	func _ready() -> void:
		z_index = 3
		_drone_sprite = AnimatedSprite2D.new()
		_drone_sprite.sprite_frames = FRIENDLY_FRAMES
		_drone_sprite.centered = false
		_drone_sprite.offset = Vector2(-240.0, -240.0)
		_drone_sprite.scale = Vector2(0.20, 0.20)
		_drone_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_drone_sprite.modulate = Color(0.74, 1.12, 1.20, 1.0)
		add_child(_drone_sprite)
		_drone_sprite.play(&"hover")

	func _process(delta: float) -> void:
		if not is_instance_valid(host_player):
			return
		var active: bool = str(host_player.get("char_id")) == "hoshino" and SaveManager.has_chip("hoshino_orbit_drone")
		if visible != active:
			visible = active
		if not active:
			_has_lock = false
			return
		_t += delta * 4.5
		_muzzle_flash = maxf(0.0, _muzzle_flash - delta)
		_recoil = move_toward(_recoil, 0.0, 44.0 * delta)
		var f: float = float(host_player.get("facing"))
		position = Vector2(-f * 46.0, -102.0 + sin(_t) * 6.0)
		_has_lock = false
		var best_d := 640.0
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and e is Node2D and e.get("is_dead_ragdoll") != true:
				var p: Vector2 = (e as Node2D).global_position + Vector2(0, -45)
				var d := p.distance_to(global_position)
				if d < best_d:
					best_d = d
					_lock_target = p
					_has_lock = true
		if _has_lock:
			_aim_dir = (_lock_target - global_position).normalized()
		else:
			_aim_dir = Vector2(f, 0)
		_shoot_cd -= delta
		if _shoot_cd <= 0.0:
			var canvas := VfxManager.get_canvas()
			var found := false
			for orb in get_tree().get_nodes_in_group("parryables"):
				if is_instance_valid(orb) and orb is Node2D and orb.has_method("trigger_parry"):
					if (orb as Node2D).global_position.distance_to(global_position) <= 440.0:
						orb.call("trigger_parry", host_player)
						_muzzle_flash = 0.13
						VfxManager.spawn_sparks((orb as Node2D).global_position, Color(0.18, 0.96, 1.0), 8, 0.9)
						_shoot_cd = 0.42
						found = true
						break
			if not found and _has_lock and canvas != null:
				_muzzle_flash = 0.13
				_recoil = 5.0
				var b := PulseBullet.new()
				b.global_position = global_position + _aim_dir * 26.0
				b.direction = _aim_dir
				b.weapon_mode = "DRONE"
				b.speed = 1120.0
				b.damage = int(19.0 * SaveManager.get_damage_multiplier())
				b.stance_damage = 11.0
				b.bypass_shield = true
				b.owner_player = host_player
				canvas.add_child(b)
				VfxManager.spawn_pixelfx("muzzle_pulse", b.global_position, 0.34, false, _aim_dir.angle(), Color(0.76, 1.22, 1.34, 1.0), 48, 0.09)
				AudioSynth.play_sfx("rifle_shot", 1.32, 1.44, -12.0)
				_shoot_cd = 0.62
			elif not found:
				_shoot_cd = 0.25
		if is_instance_valid(_drone_sprite):
			_drone_sprite.flip_h = _aim_dir.x < 0.0
			_drone_sprite.position = -_aim_dir * _recoil * 0.55
		queue_redraw()

	func _draw() -> void:
		var cyan := Color(0.14, 0.94, 1.0)
		var dark := Color(0.035, 0.09, 0.16)
		var steel := Color(0.45, 0.69, 0.79)
		# 克制的目标锁定框，不盖住敌人的攻击读招。
		if _has_lock:
			var p := to_local(_lock_target)
			var r := 18.0 + sin(_t * 2.0) * 2.0
			for a in range(4):
				var dir := Vector2.from_angle(a * PI * 0.5 + PI * 0.25)
				var side := dir.orthogonal()
				draw_line(p + dir * r, p + dir * (r - 7) + side * 3, Color(cyan.r, cyan.g, cyan.b, 0.56), 1.2, true)
				draw_line(p + dir * r, p + dir * (r - 7) - side * 3, Color(cyan.r, cyan.g, cyan.b, 0.56), 1.2, true)
		if is_instance_valid(_drone_sprite):
			# 像素机身保留；索敌枪口独立于机身朝向。
			draw_line(_aim_dir * 10, _aim_dir * (25 - _recoil), dark, 5, true)
			draw_line(_aim_dir * 13, _aim_dir * (26 - _recoil), cyan, 2.0, true)
			return
		# 双推进器 + 后掠翼，保留参考图六边形核心的辨识点。
		for s in [-1.0, 1.0]:
			var y: float = s * 11.0
			var flame := 10.0 + sin(_t * 7.0 + s) * 3.0
			draw_colored_polygon(PackedVector2Array([Vector2(-16, y - 3), Vector2(-16 - flame, y), Vector2(-16, y + 3)]), Color(cyan.r, cyan.g, cyan.b, 0.42))
			draw_line(Vector2(-16, y), Vector2(-20 - flame * 0.4, y), Color(0.77, 1.25, 1.40), 1.6, true)
			draw_rect(Rect2(-16, y - 4, 12, 8), dark)
			draw_rect(Rect2(-16, y - 4, 3, 8), steel)
			draw_colored_polygon(PackedVector2Array([Vector2(-5, s * 4.0), Vector2(-13, s * 20.0), Vector2(6, s * 14.0), Vector2(11, s * 5.0)]), Color(0.12, 0.26, 0.36))
			draw_line(Vector2(-12, s * 18), Vector2(7, s * 12), cyan, 1.4, true)
		var hull := PackedVector2Array([Vector2(-17, 0), Vector2(-7, -13), Vector2(11, -11), Vector2(19, 0), Vector2(11, 11), Vector2(-7, 13)])
		draw_colored_polygon(hull, dark)
		draw_polyline(CyberUiTheme.close_poly(hull), cyan, 1.8, true)
		draw_polyline(PackedVector2Array([Vector2(-8, -9), Vector2(8, -7), Vector2(13, -2)]), steel.lightened(0.2), 2.0, true)
		draw_arc(Vector2(1, 0), 9, _t * 0.3, _t * 0.3 + PI * 1.65, 18, steel, 1.3, true)
		draw_circle(Vector2(1, 0), 5.2, cyan.darkened(0.15))
		draw_circle(Vector2(2, -1), 2.4, Color(1.2, 1.35, 1.4))
		# 枪口沿真实索敌方向转动，弹体与后坐力共用同一方向。
		draw_line(_aim_dir * 10, _aim_dir * (25 - _recoil), dark, 7, true)
		draw_line(_aim_dir * 13, _aim_dir * (26 - _recoil), steel, 3.2, true)
		if _muzzle_flash > 0.0:
			var p := _aim_dir * 28.0
			var n := _aim_dir.orthogonal()
			draw_colored_polygon(PackedVector2Array([p - n * 5, p + _aim_dir * 16, p + n * 5, p - _aim_dir * 3]), Color(0.55, 1.18, 1.35, _muzzle_flash / 0.13))
			draw_circle(p, 3.0, Color.WHITE)


class HoshinoCryoShatterVfx extends Node2D:
	var damage: int = 74
	var owner_player: Node2D = null
	var _t: float = 0.0
	var _hit: bool = false
	var _has_pixels: bool = false

	func _ready() -> void:
		z_index = 45
		_has_pixels = VfxManager.spawn_pixelfx("fx_cryo_shatter", global_position + Vector2(0.0, 28.0), 1.7, false, 0.0, Color(0.84, 1.16, 1.28, 1.0), 44) != null

	func _process(delta: float) -> void:
		_t += delta
		if not _hit:
			_hit = true
			AudioSynth.play_sfx("stance_break", 1.15, 1.28, -5.0)
			VfxManager.spawn_sparks(global_position, Color(0.32, 0.96, 1.0), 18, 1.3)
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e is Node2D and e.has_method("take_damage"):
					var ep := (e as Node2D).global_position + Vector2(0.0, -45.0)
					if ep.distance_to(global_position) <= 155.0:
						if e.has_method("apply_slow"):
							e.call("apply_slow", 0.55, 2.6)
						e.take_damage(damage, Vector2(0.0, -140.0), true, 0.24, 72.0, true, global_position.x)
		if _t >= 0.34:
			queue_free()
			return
		if not _has_pixels:
			queue_redraw()

	func _draw() -> void:
		if _has_pixels:
			return
		var u: float = clampf(_t / 0.34, 0.0, 1.0)
		var a: float = 1.0 - u
		var r: float = lerpf(24.0, 145.0, u)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, Color(0.45, 0.98, 1.0, 0.85 * a), 4.5 * a, true)
		for i in range(6):
			var ang: float = float(i) * (TAU / 6.0)
			var p := Vector2.from_angle(ang) * r
			draw_line(p * 0.45, p, Color(0.88, 0.99, 1.0, 0.9 * a), 3.0 * a, true)


class HoshinoEmpShockField extends Node2D:
	var tick_damage: int = 18
	var owner_player: Node2D = null
	var _t: float = 0.0
	var _tick_cd: float = 0.35
	const LIFE: float = 2.5

	func _ready() -> void:
		z_index = 25

	func _process(delta: float) -> void:
		_t += delta
		if _t >= LIFE:
			queue_free()
			return
		_tick_cd -= delta
		if _tick_cd <= 0.0:
			_tick_cd = 0.45
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e is Node2D and e.has_method("take_damage"):
					var ep := (e as Node2D).global_position
					if absf(ep.x - global_position.x) <= 145.0 and absf(ep.y - global_position.y) <= 75.0:
						e.take_damage(tick_damage, Vector2.ZERO, false, 0.05, 22.0, true, global_position.x)
						VfxManager.spawn_pixelfx("chain_zap", ep + Vector2(0.0, -45.0), 1.4)
		queue_redraw()

	func _draw() -> void:
		var a: float = clampf((LIFE - _t) / 0.5, 0.0, 1.0)
		draw_rect(Rect2(-140.0, -10.0, 280.0, 12.0), Color(0.06, 0.92, 1.0, 0.25 * a), true)
		draw_line(Vector2(-140.0, -4.0), Vector2(140.0, -4.0), Color(0.28, 0.98, 1.0, 0.85 * a), 2.5, true)
