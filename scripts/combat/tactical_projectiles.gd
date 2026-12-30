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

static func spawn_ryan_magma_eruption(
	parent: Node2D,
	base_pos: Vector2,
	facing_dir: float,
	base_dmg: int,
	owner_p: Node2D = null,
	enable_burn_dot: bool = true
) -> RyanMagmaPiranhaSwarm:
	var fdir: float = -1.0 if facing_dir < 0.0 else 1.0
	var ground_y: float = base_pos.y
	var world := parent.get_world_2d()
	if world != null and world.direct_space_state != null:
		var q := PhysicsRayQueryParameters2D.create(base_pos + Vector2(0.0, -32.0), base_pos + Vector2(0.0, 260.0))
		q.collision_mask = 8
		q.collide_with_areas = false
		var hit := world.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			ground_y = float((hit["position"] as Vector2).y)
	var ground_pos := Vector2(base_pos.x, ground_y)

	var swarm := RyanMagmaPiranhaSwarm.new()
	swarm.global_position = ground_pos
	swarm.facing_dir = fdir
	parent.add_child(swarm)

	if base_dmg > 0:
		var offsets: Array[float] = [65.0, 195.0, 325.0, 455.0]
		for i in range(offsets.size()):
			var z := RyanMagmaPillarZone.new()
			z.global_position = ground_pos + Vector2(fdir * offsets[i], 0.0)
			z.damage = base_dmg
			z.delay = float(i) * 0.05
			z.enable_burn_dot = enable_burn_dot
			z.owner_player = owner_p
			parent.add_child(z)
	return swarm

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

static func spawn_ryan_twin_vortex(parent: Node2D, origin_pos: Vector2, facing_dir: float, dmg: int, owner_p: Node2D = null) -> void:
	for s_i in range(2):
		var v := RyanCrimsonVortex.new()
		v.global_position = origin_pos + Vector2(facing_dir * 38.0, -34.0 - float(s_i) * 32.0)
		v.facing_dir = facing_dir
		v.damage = dmg
		v.phase_off = float(s_i) * PI
		v.owner_player = owner_p
		parent.add_child(v)

static func spawn_ryan_soul_pillar(parent: Node2D, world_pos: Vector2, dmg: int, owner_p: Node2D = null) -> void:
	var p := RyanSoulPillarZone.new()
	p.global_position = world_pos
	p.damage = dmg
	p.owner_player = owner_p
	parent.add_child(p)

static func spawn_ryan_afterimage_slash(parent: Node2D, world_pos: Vector2, delay_s: float, dmg: int, owner_p: Node2D = null) -> void:
	var a := RyanAfterimageSlash.new()
	a.global_position = world_pos
	a.delay = delay_s
	a.damage = dmg
	a.owner_player = owner_p
	parent.add_child(a)

static func spawn_ryan_gravity_collapse(parent: Node2D, center_pos: Vector2, dmg: int, owner_p: Node2D = null) -> void:
	var g := RyanGravityCollapseVfx.new()
	g.global_position = center_pos
	g.damage = dmg
	g.owner_player = owner_p
	parent.add_child(g)

static func spawn_hoshino_acid_cloud(parent: Node2D, center_pos: Vector2, spread_stacks: int, dmg: int, owner_p: Node2D = null) -> void:
	var c := HoshinoAcidCloudVfx.new()
	c.global_position = center_pos
	c.spread_stacks = spread_stacks
	c.damage = dmg
	c.owner_player = owner_p
	parent.add_child(c)

static func spawn_hoshino_orbital_beacon(parent: Node2D, target_pos: Vector2, track_boss: Node2D, dmg: int, owner_p: Node2D = null) -> void:
	var o := HoshinoOrbitalStrikeNode.new()
	o.global_position = target_pos
	o.tracked_boss = track_boss
	o.damage = dmg
	o.owner_player = owner_p
	parent.add_child(o)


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
		var nodes := VfxManager.get_cached_combat_targets()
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
		for sm in _after_smoke:
			var d0: float = float(sm["delay"])
			if _t < d0:
				continue
			var su: float = clampf((_t - d0) / (DURATION - d0), 0.0, 1.0)
			var sa: float = sin(PI * su) * 0.62 * (1.0 - su * 0.35)
			var sr: float = lerpf(float(sm["r0"]), float(sm["r1"]), 1.0 - pow(1.0 - su, 2.0))
			var scol := Color(0.231, 0.180, 0.388, sa) if bool(sm["warm"]) else Color(0.137, 0.114, 0.259, sa)
			draw_circle(sm["pos"], sr, scol)

		# --- LAYER 1A (Dome): 半透明青蓝 EMP 球形能量罩与柔和外晕 (0.00s ~ 0.38s) ---
		if _t < 0.38:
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
			for bs in _blast_smoke:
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
		if _t < 0.34:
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
	var damage: int = 82
	var delay: float = 0.0
	var enable_burn_dot: bool = true
	var owner_player: Node2D = null
	var _age: float = 0.0
	var _erupted: bool = false
	var _burn_tick: float = 0.0
	const HALF_WIDTH: float = 68.0
	const PIRANHA_ACTIVE_LIFE: float = 2.82
	const DOT_LIFE: float = 3.65
	const BURST_LIFE: float = 2.85
	const BITE_INTERVAL: float = 0.42

	func _process(delta: float) -> void:
		_age += delta
		var total_life: float = DOT_LIFE if enable_burn_dot else BURST_LIFE
		if _age >= total_life:
			queue_free()
			return
		if not _erupted and _age >= delay:
			_erupted = true
			_burn_tick = BITE_INTERVAL
			for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
				if is_instance_valid(node) and node is Node2D and node.has_method("take_damage"):
					var npos := (node as Node2D).global_position
					if absf(npos.x - global_position.x) <= HALF_WIDTH and npos.y >= global_position.y - 315.0 and npos.y <= global_position.y + 48.0:
						node.take_damage(damage, Vector2(0.0, -290.0), true, 0.24, 38.0, true, global_position.x)
		if _erupted:
			_burn_tick -= delta
			if _burn_tick <= 0.0:
				if _age <= PIRANHA_ACTIVE_LIFE:
					_burn_tick = BITE_INTERVAL
					var bite_dmg: int = maxi(14, int(float(damage) * 0.45))
					for e in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
						if is_instance_valid(e) and e is Node2D and e.has_method("take_damage") and e.get("is_dead_ragdoll") != true:
							var ep := (e as Node2D).global_position
							if absf(ep.x - global_position.x) <= HALF_WIDTH and ep.y >= global_position.y - 315.0 and ep.y <= global_position.y + 48.0:
								if enable_burn_dot and e.has_method("apply_slow"):
									e.call("apply_slow", 0.35, 0.75)
								e.take_damage(bite_dmg, Vector2.ZERO, false, 0.04, 14.0, true, global_position.x)
				elif enable_burn_dot:
					_burn_tick = 0.50
					var ember_dmg: int = maxi(12, int(float(damage) * 0.34))
					for e in get_tree().get_nodes_in_group("enemies"):
						if is_instance_valid(e) and e is Node2D and e.has_method("take_damage") and e.get("is_dead_ragdoll") != true:
							var ep := (e as Node2D).global_position
							if absf(ep.x - global_position.x) <= HALF_WIDTH and absf(ep.y - global_position.y) <= 48.0:
								if e.has_method("apply_slow"):
									e.call("apply_slow", 0.35, 0.75)
								e.take_damage(ember_dmg, Vector2.ZERO, false, 0.02, 10.0, true, global_position.x)


class RyanMagmaPiranhaSwarm extends Node2D:
	const TEX_CRATER: Texture2D = preload("res://assets/sprites/vfx/ryan_ult_magma_crater.png")
	const TEX_FISSURE: Texture2D = preload("res://assets/sprites/vfx/ryan_magma_fissure_decal.png")
	const TEX_MOLTEN_PIRANHA: Texture2D = preload("res://assets/sprites/vfx/ryan_molten_orange_piranha.png")
	const TEX_FLAME_BOUQUET: Texture2D = preload("res://assets/sprites/vfx/ryan_flame_bouquet.png")
	const TEX_FLAME_CLUMP: Texture2D = preload("res://assets/sprites/vfx/ryan_flame_clump.png")
	const SFX_PIRANHA_SWARM: AudioStreamWAV = preload("res://assets/audio/lava_piranha_swarm_user.wav")

	const ACTIVE_LEAP_WINDOW: float = 2.88
	const RELAUNCH_CUTOFF: float = 2.10
	const FADE_START: float = 2.94
	const DURATION: float = 3.38
	const SMALL_COUNT: int = 30
	const LEADER_COUNT: int = 2
	const COLUMN_COUNT: int = 20
	const GRAVITY_Y: float = 1350.0
	const BASE_SPRITE_ANGLE: float = -0.36
	const MOUTH_UV := Vector2(0.809, 0.300)
	const TRAIL_POINTS: int = 5
	const MAX_SMOKE: int = 26
	const MAX_CROWNS: int = 36
	const MAX_BLOBS: int = 260
	const MAX_FLAMELETS: int = 48

	var facing_dir: float = 1.0
	var fish_list: Array[Dictionary] = []
	var last_dive_time: float = 0.0
	var total_splash_count: int = 0
	var _web_lite: bool = OS.has_feature("web") or OS.has_feature("mobile")

	var _t: float = 0.0
	var _sfx_player: AudioStreamPlayer = null
	var _rng := RandomNumberGenerator.new()
	var _steam_clouds: Array[Dictionary] = []
	var _smoke_puffs: Array[Dictionary] = []
	var _base_billows: Array[Dictionary] = []
	var _scatter_flames: Array[Dictionary] = []
	var _blisters: Array[Dictionary] = []
	var _crown_splashes: Array[Dictionary] = []
	var _blobs: Array[Dictionary] = []
	var _rings: Array[Dictionary] = []
	var _flamelets: Array[Dictionary] = []
	var _sparks: Array[Dictionary] = []
	var _shards: Array[Dictionary] = []
	var _droplets: Array[Dictionary] = []

	func _ready() -> void:
		z_index = 28
		_rng.randomize()
		var sfx_wav: AudioStreamWAV = SFX_PIRANHA_SWARM
		sfx_wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
		_sfx_player = AudioStreamPlayer.new()
		_sfx_player.stream = sfx_wav
		_sfx_player.volume_db = -1.0
		add_child(_sfx_player)
		_sfx_player.play()
		_init_swarm()

	func get_audio_player() -> AudioStreamPlayer:
		return _sfx_player

	func get_fish_count() -> int:
		return fish_list.size()

	func get_leader_count() -> int:
		var c: int = 0
		for f in fish_list:
			if f["is_leader"]:
				c += 1
		return c

	func get_double_jump_count() -> int:
		var c: int = 0
		for f in fish_list:
			if int(f["max_jumps"]) >= 2:
				c += 1
		return c

	func get_total_splash_count() -> int:
		return total_splash_count

	func _crater_cx() -> float:
		return facing_dir * 260.0

	func _init_swarm() -> void:
		var cx: float = _crater_cx()

		# 1. Flanking cool slate-blue floor steam clouds
		var steam_n := 10 if _web_lite else 22
		for i in range(steam_n):
			var side: float = -1.0 if i % 2 == 0 else 1.0
			_steam_clouds.append({
				"side": side,
				"x": cx + side * _rng.randf_range(145.0, 460.0),
				"y": _rng.randf_range(-95.0, 6.0),
				"vx": side * _rng.randf_range(16.0, 42.0),
				"vy": _rng.randf_range(-16.0, -4.0),
				"rx": _rng.randf_range(42.0, 88.0),
				"ry": _rng.randf_range(20.0, 42.0),
				"alpha": _rng.randf_range(0.10, 0.19),
			})

		# 2. Churning short-lived curly flame bouquets at the crater mouth
		for _i in range(10 if _web_lite else 18):
			var bw: Dictionary = {}
			_respawn_billow(bw, true)
			_base_billows.append(bw)

		# 3. Physics-driven dispersing flame clumps across a wide 148 deg fan
		for _i in range(38 if _web_lite else 74):
			var w: Dictionary = {}
			_respawn_wisp(w, true)
			_scatter_flames.append(w)

		# 4. Bubbling molten blisters along the crater floor
		for i in range(12 if _web_lite else 24):
			var bl: Dictionary = {}
			_respawn_blister(bl, true)
			_blisters.append(bl)

		# 5. Radial flying ember sparks
		for i in range(28 if _web_lite else 64):
			var sp: Dictionary = {}
			_respawn_spark(sp, true)
			_sparks.append(sp)

		# 6. Shattered obsidian rock shards on opening ground breach
		for i in range(8 if _web_lite else 16):
			var ang: float = _rng.randf_range(-PI * 0.86, -PI * 0.14)
			var spd: float = _rng.randf_range(240.0, 580.0)
			_shards.append({
				"pos": Vector2(cx + _rng.randf_range(-82.0, 82.0), -2.0),
				"vel": Vector2(cos(ang) * spd, sin(ang) * spd - _rng.randf_range(40.0, 120.0)),
				"sz": _rng.randf_range(4.0, 10.0),
				"rot": _rng.randf_range(0.0, TAU),
				"vrot": _rng.randf_range(-14.0, 14.0),
				"age": 0.0,
				"life": _rng.randf_range(0.50, 0.96),
			})

		# 7. Opening warm smoke puffs + crown bursts
		for _i in range(6):
			_spawn_smoke_puff(cx + _rng.randf_range(-130.0, 130.0), _rng.randf_range(-14.0, 0.0))
		_spawn_crown_splash(cx - 56.0, 0.78)
		_spawn_crown_splash(cx + 56.0, 0.78)
		_spawn_crown_splash(cx, 1.05)

		# 8. Two-tier 32-fish launch: 20 steep central-column + 12 wide-sweeping hero/leader fish
		var total: int = SMALL_COUNT + LEADER_COUNT
		for i in range(total):
			var is_leader: bool = i >= SMALL_COUNT
			var is_hero: bool = i >= COLUMN_COUNT
			var hero_idx: int = i - COLUMN_COUNT
			var slot_u: float = (float(i) + 0.5) / float(COLUMN_COUNT) if not is_hero else ((0.14 if hero_idx % 2 == 0 else 0.86) + _rng.randf_range(-0.08, 0.08))
			var f: Dictionary = {
				"is_leader": is_leader,
				"is_hero": is_hero,
				"hero_side": -1.0 if hero_idx % 2 == 0 else 1.0,
				"slot_u": clampf(slot_u, 0.04, 0.96),
				"jump_idx": 0,
				"max_jumps": 5,
				"phase": _rng.randf_range(0.0, TAU),
				"trail": [] as Array[Vector2],
			}
			_launch_fountain_fish(f, float(f["slot_u"]), true, i < 14)
			fish_list.append(f)

	func _respawn_billow(bw: Dictionary, pre_age: bool) -> void:
		var u: float = _rng.randf()
		var center_w: float = 1.0 - absf(u - 0.5) * 2.0
		var x0: float = _crater_cx() + lerpf(-96.0, 96.0, u) + _rng.randf_range(-10.0, 10.0)
		var y0: float = _rng.randf_range(4.0, 14.0)
		var tilt: float = lerpf(-0.62, 0.62, u) + _rng.randf_range(-0.12, 0.12)
		var dir := Vector2(sin(tilt), -cos(tilt))
		var spd: float = _rng.randf_range(75.0, 165.0)
		var life: float = _rng.randf_range(0.36, 0.64)
		var age: float = _rng.randf_range(0.0, life) if pre_age else 0.0
		bw["pos"] = Vector2(x0, y0) + dir * (spd * age)
		bw["vel"] = dir * spd
		bw["w"] = _rng.randf_range(68.0, 116.0)
		bw["h"] = lerpf(78.0, 142.0, center_w * 0.65 + _rng.randf() * 0.35)
		bw["tilt"] = tilt
		bw["flip"] = _rng.randf() < 0.5
		bw["sway_ph"] = _rng.randf_range(0.0, TAU)
		bw["age"] = age
		bw["life"] = life

	func _respawn_wisp(w: Dictionary, pre_age: bool) -> void:
		var u: float = clampf(0.5 + _rng.randfn(0.0, 0.22), 0.0, 1.0) if _rng.randf() < 0.55 else _rng.randf()
		var ang: float = lerpf(-PI * 0.91, -PI * 0.09, u) + _rng.randf_range(-0.10, 0.10)
		var spd: float = _rng.randf_range(210.0, 490.0)
		var drag: float = _rng.randf_range(1.45, 2.35)
		var life: float = _rng.randf_range(0.42, 0.88)
		var age: float = _rng.randf_range(0.0, life) if pre_age else 0.0
		var p0 := Vector2(_crater_cx() + lerpf(-96.0, 96.0, u), _rng.randf_range(-6.0, 8.0))
		var v0 := Vector2(cos(ang), sin(ang)) * spd
		if pre_age:
			var eff_t: float = (1.0 - exp(-drag * age)) / drag
			w["pos"] = p0 + v0 * eff_t + Vector2(0.0, 45.0 * age * age)
			w["vel"] = v0 * exp(-drag * age) + Vector2(0.0, 90.0 * age)
		else:
			w["pos"] = p0
			w["vel"] = v0
		w["drag"] = drag
		w["sz"] = _rng.randf_range(24.0, 58.0)
		w["curl_amp"] = _rng.randf_range(-85.0, 85.0)
		w["curl_freq"] = _rng.randf_range(6.0, 12.0)
		w["ph"] = _rng.randf_range(0.0, TAU)
		w["rot_off"] = _rng.randf_range(-0.45, 0.45)
		w["flip"] = _rng.randf() < 0.5
		w["age"] = age
		w["life"] = life

	func _respawn_blister(bl: Dictionary, pre_age: bool) -> void:
		var life: float = _rng.randf_range(0.28, 0.62)
		bl["x"] = _crater_cx() + _rng.randf_range(-195.0, 195.0)
		bl["y"] = _rng.randf_range(-2.0, 12.0)
		bl["max_r"] = _rng.randf_range(6.0, 16.0)
		bl["age"] = _rng.randf_range(0.0, life) if pre_age else 0.0
		bl["life"] = life

	func _respawn_spark(sp: Dictionary, pre_age: bool) -> void:
		var u: float = _rng.randf()
		var ang: float = lerpf(-PI * 0.86, -PI * 0.14, u)
		var spd: float = _rng.randf_range(250.0, 700.0)
		var life: float = _rng.randf_range(0.40, 0.90)
		var age: float = _rng.randf_range(0.0, life) if pre_age else 0.0
		var p0 := Vector2(_crater_cx() + lerpf(-90.0, 90.0, u), _rng.randf_range(-4.0, 8.0))
		var vel := Vector2(cos(ang) * spd, sin(ang) * spd)
		sp["pos"] = p0 + vel * age + Vector2(0.0, 0.5 * 460.0 * age * age)
		sp["vel"] = vel + Vector2(0.0, 460.0 * age)
		sp["r"] = _rng.randf_range(1.5, 3.5)
		sp["age"] = age
		sp["life"] = life

	func _launch_fountain_fish(f: Dictionary, slot_u: float, first_wave: bool, pre_launch: bool = false) -> void:
		var cx: float = _crater_cx()
		var x_min: float = minf(0.0, facing_dir * 520.0) + 8.0
		var x_max: float = maxf(0.0, facing_dir * 520.0) - 8.0
		var is_leader: bool = bool(f["is_leader"])
		var is_hero: bool = bool(f["is_hero"])

		var ang: float
		var spd: float
		var x0: float
		if is_hero:
			var side: float = float(f["hero_side"])
			x0 = clampf(cx + side * _rng.randf_range(18.0, 78.0), x_min, x_max)
			ang = deg_to_rad(_rng.randf_range(-136.0, -108.0) if side < 0.0 else _rng.randf_range(-72.0, -44.0))
			spd = _rng.randf_range(710.0, 920.0)
		else:
			x0 = clampf(cx + lerpf(-68.0, 68.0, slot_u) + _rng.randf_range(-10.0, 10.0), x_min, x_max)
			ang = deg_to_rad(lerpf(-118.0, -62.0, slot_u) + _rng.randf_range(-4.0, 4.0))
			spd = _rng.randf_range(660.0, 980.0)
		var y0: float = _rng.randf_range(-2.0, 8.0)
		var vel := Vector2(cos(ang), sin(ang)) * spd

		# Keep final relaunched waves finishing cleanly around ~2.85s (accounting for relaunch delay)
		var relaunch_delay: float = 0.0 if first_wave else _rng.randf_range(0.02, 0.09)
		if not first_wave:
			var rem_t: float = maxf(0.32, ACTIVE_LEAP_WINDOW + 0.04 - _t - relaunch_delay)
			var max_vy: float = rem_t * GRAVITY_Y * 0.5
			if absf(vel.y) > max_vy:
				var sc: float = max_vy / maxf(1.0, absf(vel.y))
				vel *= sc

		var flight_t: float = maxf(0.18, (2.0 * absf(vel.y)) / GRAVITY_Y)
		var x1_raw: float = x0 + vel.x * flight_t
		if x1_raw < x_min:
			vel.x = (x_min - x0) / flight_t
		elif x1_raw > x_max:
			vel.x = (x_max - x0) / flight_t
		var x1: float = clampf(x0 + vel.x * flight_t, x_min, x_max)

		var sz: float
		if is_leader:
			sz = _rng.randf_range(48.0, 54.0)
		elif is_hero:
			sz = _rng.randf_range(38.0, 46.0)
		else:
			sz = _rng.randf_range(28.0, 38.0)
		var trail: Array[Vector2] = f["trail"]
		trail.clear()

		f["size"] = sz
		f["x0"] = x0
		f["x1"] = x1
		f["pos"] = Vector2(x0, y0)
		f["vel"] = vel
		f["age"] = 0.0
		if first_wave:
			if pre_launch:
				var adv: float = _rng.randf_range(0.05, 0.52)
				for k in range(TRAIL_POINTS):
					var tk: float = maxf(0.0, adv - float(TRAIL_POINTS - 1 - k) * 0.022)
					trail.push_front(Vector2(x0, y0) + vel * tk + Vector2(0.0, 0.5 * GRAVITY_Y * tk * tk))
				f["pos"] = Vector2(x0, y0) + vel * adv + Vector2(0.0, 0.5 * GRAVITY_Y * adv * adv)
				f["vel"] = vel + Vector2(0.0, GRAVITY_Y * adv)
				f["age"] = adv
				f["delay"] = 0.0
				f["active"] = true
			else:
				f["delay"] = _rng.randf_range(0.04, 0.58)
				f["active"] = false
		else:
			f["delay"] = _t + relaunch_delay
			f["active"] = false

	func _process(delta: float) -> void:
		_t += delta
		if _t >= DURATION:
			queue_free()
			return

		var fade: float = _fade_alpha()
		if _t >= FADE_START and is_instance_valid(_sfx_player) and _sfx_player.playing:
			_sfx_player.volume_db = linear_to_db(maxf(0.02, fade)) - 1.0

		var cx: float = _crater_cx()
		for st in _steam_clouds:
			st["x"] = float(st["x"]) + float(st["vx"]) * delta
			st["y"] = float(st["y"]) + float(st["vy"]) * delta
			if absf(float(st["x"]) - cx) > 480.0 or float(st["y"]) < -115.0:
				var sd: float = float(st["side"])
				st["x"] = cx + sd * _rng.randf_range(135.0, 260.0)
				st["y"] = _rng.randf_range(-38.0, 6.0)

		var kept_sm: Array[Dictionary] = []
		for sm in _smoke_puffs:
			sm["age"] = float(sm["age"]) + delta
			if float(sm["age"]) < float(sm["life"]):
				sm["pos"] = (sm["pos"] as Vector2) + (sm["vel"] as Vector2) * delta
				kept_sm.append(sm)
		_smoke_puffs = kept_sm

		for bw in _base_billows:
			bw["age"] = float(bw["age"]) + delta
			if float(bw["age"]) >= float(bw["life"]):
				if _t < FADE_START:
					_respawn_billow(bw, false)
			else:
				var bv: Vector2 = (bw["vel"] as Vector2) * exp(-1.4 * delta)
				bw["vel"] = bv
				bw["pos"] = (bw["pos"] as Vector2) + bv * delta

		for w in _scatter_flames:
			w["age"] = float(w["age"]) + delta
			if float(w["age"]) >= float(w["life"]):
				if _t < FADE_START:
					_respawn_wisp(w, false)
			else:
				var wa: float = float(w["age"])
				var wu: float = clampf(wa / float(w["life"]), 0.0, 1.0)
				var wv: Vector2 = (w["vel"] as Vector2) * exp(-float(w["drag"]) * delta)
				wv.y += lerpf(-95.0, 185.0, wu) * delta
				var wnrm := Vector2(-wv.y, wv.x)
				var wlen: float = wnrm.length()
				if wlen > 1.0:
					wv += (wnrm / wlen) * (sin(wa * float(w["curl_freq"]) + float(w["ph"])) * float(w["curl_amp"]) * delta)
				var wp: Vector2 = (w["pos"] as Vector2) + wv * delta
				wp.y = minf(wp.y, 10.0)
				w["vel"] = wv
				w["pos"] = wp

		for bl in _blisters:
			bl["age"] = float(bl["age"]) + delta
			if float(bl["age"]) >= float(bl["life"]):
				if _t < FADE_START:
					_respawn_blister(bl, false)

		for sp in _sparks:
			sp["age"] = float(sp["age"]) + delta
			if float(sp["age"]) >= float(sp["life"]):
				if _t < FADE_START:
					_respawn_spark(sp, false)
			else:
				sp["vel"] = (sp["vel"] as Vector2) + Vector2(0.0, 460.0 * delta)
				sp["pos"] = (sp["pos"] as Vector2) + (sp["vel"] as Vector2) * delta

		var kept_cs: Array[Dictionary] = []
		for cs in _crown_splashes:
			cs["age"] = float(cs["age"]) + delta
			if float(cs["age"]) < float(cs["life"]):
				var lobes: Array = cs["lobes"]
				for lb in lobes:
					var lv: Vector2 = lb["vel"]
					lv.y += 820.0 * delta
					lv.x *= exp(-2.2 * delta)
					var lp: Vector2 = (lb["pos"] as Vector2) + lv * delta
					lp.y = minf(lp.y, 6.0)
					lb["vel"] = lv
					lb["pos"] = lp
				kept_cs.append(cs)
		_crown_splashes = kept_cs

		var kept_b: Array[Dictionary] = []
		for b in _blobs:
			b["age"] = float(b["age"]) + delta
			if float(b["age"]) < float(b["life"]):
				var v: Vector2 = (b["vel"] as Vector2) + Vector2(0.0, 960.0 * delta)
				var p: Vector2 = (b["pos"] as Vector2) + v * delta
				b["vel"] = v
				b["pos"] = p
				if p.y <= 10.0:
					kept_b.append(b)
		_blobs = kept_b

		var kept_r: Array[Dictionary] = []
		for rg in _rings:
			rg["age"] = float(rg["age"]) + delta
			if float(rg["age"]) < float(rg["life"]):
				kept_r.append(rg)
		_rings = kept_r

		var kept_fl: Array[Dictionary] = []
		for fl in _flamelets:
			fl["age"] = float(fl["age"]) + delta
			if float(fl["age"]) < float(fl["life"]):
				kept_fl.append(fl)
		_flamelets = kept_fl

		var kept_s: Array[Dictionary] = []
		for sh in _shards:
			sh["age"] = float(sh["age"]) + delta
			if float(sh["age"]) < float(sh["life"]):
				var v: Vector2 = (sh["vel"] as Vector2) + Vector2(0.0, 1180.0 * delta)
				var p: Vector2 = (sh["pos"] as Vector2) + v * delta
				sh["vel"] = v
				sh["pos"] = p
				sh["rot"] = float(sh["rot"]) + float(sh["vrot"]) * delta
				if p.y <= 14.0:
					kept_s.append(sh)
		_shards = kept_s

		var kept_d: Array[Dictionary] = []
		for d in _droplets:
			d["age"] = float(d["age"]) + delta
			if float(d["age"]) < float(d["life"]):
				var v: Vector2 = (d["vel"] as Vector2) + Vector2(0.0, 960.0 * delta)
				var p: Vector2 = (d["pos"] as Vector2) + v * delta
				d["vel"] = v
				d["pos"] = p
				if p.y <= 8.0:
					kept_d.append(d)
		_droplets = kept_d

		for f in fish_list:
			if not bool(f["active"]):
				if _t >= float(f["delay"]) and _t <= ACTIVE_LEAP_WINDOW:
					f["active"] = true
					f["age"] = 0.0
					_spawn_crown_splash(float(f["x0"]), 0.68 if bool(f["is_leader"]) else 0.44)
				continue
			f["age"] = float(f["age"]) + delta
			var v: Vector2 = (f["vel"] as Vector2) + Vector2(0.0, GRAVITY_Y * delta)
			var p: Vector2 = (f["pos"] as Vector2) + v * delta
			f["vel"] = v
			f["pos"] = p
			var trail: Array[Vector2] = f["trail"]
			trail.push_front(p)
			while trail.size() > TRAIL_POINTS:
				trail.pop_back()
			if p.y >= 6.0 and v.y > 0.0:
				last_dive_time = maxf(last_dive_time, _t)
				_spawn_dive_splash(p.x, bool(f["is_leader"]))
				f["jump_idx"] = int(f["jump_idx"]) + 1
				if int(f["jump_idx"]) < int(f["max_jumps"]) and _t <= RELAUNCH_CUTOFF:
					var next_slot: float = clampf(float(f["slot_u"]) + _rng.randf_range(-0.08, 0.08), 0.02, 0.98)
					if bool(f["is_hero"]):
						f["hero_side"] = -float(f["hero_side"])
					_launch_fountain_fish(f, next_slot, false, false)
				else:
					f["active"] = false

		queue_redraw()

	func _spawn_smoke_puff(sx: float, sy: float) -> void:
		if _smoke_puffs.size() >= (10 if _web_lite else MAX_SMOKE):
			return
		_smoke_puffs.append({
			"pos": Vector2(sx, sy),
			"vel": Vector2(_rng.randf_range(-28.0, 28.0), _rng.randf_range(-48.0, -20.0)),
			"r0": _rng.randf_range(16.0, 28.0),
			"r1": _rng.randf_range(42.0, 68.0),
			"age": 0.0,
			"life": _rng.randf_range(0.55, 0.95),
		})

	func _spawn_crown_splash(sx: float, scale: float) -> void:
		if _crown_splashes.size() >= (14 if _web_lite else MAX_CROWNS):
			return
		var lobes: Array[Dictionary] = []
		var lobes_per_side := 2 if _web_lite else 3
		for side_i in range(2):
			var is_right: bool = side_i == 1
			for _k in range(lobes_per_side):
				var ang: float = deg_to_rad(_rng.randf_range(-68.0, -16.0) if is_right else _rng.randf_range(-164.0, -112.0))
				var spd: float = _rng.randf_range(120.0, 250.0) * scale
				lobes.append({
					"pos": Vector2(sx + (8.0 if is_right else -8.0) * scale, -2.0),
					"vel": Vector2(cos(ang) * spd, sin(ang) * spd),
					"sz": _rng.randf_range(18.0, 34.0) * scale,
					"flip": _rng.randf() < 0.5,
				})
		_crown_splashes.append({
			"x": sx,
			"scale": scale,
			"lobes": lobes,
			"age": 0.0,
			"life": _rng.randf_range(0.28, 0.38),
		})

	func _spawn_dive_splash(dx: float, is_leader: bool) -> void:
		total_splash_count += 1
		_spawn_crown_splash(dx, 1.08 if is_leader else _rng.randf_range(0.68, 0.88))
		_spawn_smoke_puff(dx, -6.0)

		var max_blobs := 90 if _web_lite else MAX_BLOBS
		var blob_n: int = _rng.randi_range(16, 20) if is_leader else _rng.randi_range(8, 14)
		if _web_lite:
			blob_n = maxi(4, blob_n / 2)
		for _k in range(blob_n):
			if _blobs.size() >= max_blobs:
				break
			var ang: float = _rng.randf_range(-PI * 0.84, -PI * 0.16)
			var spd: float = _rng.randf_range(210.0, 440.0 if is_leader else 360.0)
			_blobs.append({
				"pos": Vector2(dx, -2.0),
				"vel": Vector2(cos(ang) * spd, sin(ang) * spd),
				"r": _rng.randf_range(4.2, 8.2 if is_leader else 6.4),
				"age": 0.0,
				"life": _rng.randf_range(0.24, 0.44),
			})

		var max_drops := 60 if _web_lite else 140
		var drop_n := (3 if is_leader else 2) if _web_lite else (6 if is_leader else 4)
		for _k in range(drop_n):
			if _droplets.size() >= max_drops:
				break
			_droplets.append({
				"pos": Vector2(dx, -2.0),
				"vel": Vector2(_rng.randf_range(-145.0, 145.0), _rng.randf_range(-290.0, -120.0)),
				"r": _rng.randf_range(2.2, 4.4),
				"age": 0.0,
				"life": _rng.randf_range(0.28, 0.48),
			})

		if _rings.size() < (12 if _web_lite else 24):
			_rings.append({
				"x": dx,
				"max_rx": 54.0 if is_leader else 34.0,
				"age": 0.0,
				"life": 0.24,
			})

		if _flamelets.size() < (22 if _web_lite else MAX_FLAMELETS):
			_flamelets.append({
				"x": dx,
				"h": _rng.randf_range(34.0, 56.0) if is_leader else _rng.randf_range(22.0, 40.0),
				"w": _rng.randf_range(16.0, 24.0) if is_leader else _rng.randf_range(10.0, 16.0),
				"ph": _rng.randf_range(0.0, TAU),
				"age": 0.0,
				"life": 0.32,
			})

	func _fade_alpha() -> float:
		if _t < FADE_START:
			return 1.0
		return clampf((DURATION - _t) / (DURATION - FADE_START), 0.0, 1.0)

	func _draw_ellipse(center: Vector2, rx: float, ry: float, col: Color, segs: int = 18) -> void:
		var use_segs := mini(segs, 10) if _web_lite else segs
		var pts := PackedVector2Array()
		for i in range(use_segs):
			var a: float = float(i) * (TAU / float(use_segs))
			pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		draw_colored_polygon(pts, col)

	func _draw() -> void:
		var fade: float = _fade_alpha()
		var pulse: float = 1.0 + 0.07 * sin(_t * 16.0)
		var cx: float = _crater_cx()

		# -- Layer 1: Cool slate-blue flanking floor steam clouds + warm grey-red smoke puffs --
		for st in _steam_clouds:
			var sa: float = float(st["alpha"]) * fade
			var c := Vector2(float(st["x"]), float(st["y"]))
			_draw_ellipse(c, float(st["rx"]), float(st["ry"]), Color(0.26, 0.33, 0.58, sa), 14)
			_draw_ellipse(c + Vector2(0.0, -float(st["ry"]) * 0.25), float(st["rx"]) * 0.65, float(st["ry"]) * 0.6, Color(0.36, 0.44, 0.72, sa * 0.6), 12)
		for sm in _smoke_puffs:
			var su: float = clampf(float(sm["age"]) / float(sm["life"]), 0.0, 1.0)
			var sr: float = lerpf(float(sm["r0"]), float(sm["r1"]), su)
			var sma: float = (1.0 - su) * 0.19 * fade
			_draw_ellipse(sm["pos"] as Vector2, sr * 1.15, sr * 0.72, Color(0.40, 0.22, 0.20, sma), 14)

		# -- Layer 2: Soft ambient fire glow + churning curly flame bouquets + naturally dispersing clumps --
		var glow_layers := 3 if _web_lite else 5
		for gi in range(glow_layers):
			var gu: float = float(gi) / float(maxi(1, glow_layers - 1))
			_draw_ellipse(
				Vector2(cx, lerpf(-78.0, -24.0, gu)),
				lerpf(288.0, 128.0, gu) * pulse,
				lerpf(148.0, 62.0, gu) * pulse,
				Color(1.0, lerpf(0.18, 0.60, gu), lerpf(0.03, 0.12, gu), lerpf(0.028, 0.075, gu) * fade),
				26
			)

		for bw in _base_billows:
			var bu: float = clampf(float(bw["age"]) / float(bw["life"]), 0.0, 1.0)
			var ba: float = sin(bu * PI) * 0.86 * fade
			if ba <= 0.02:
				continue
			var bsc: float = lerpf(0.82, 1.26, bu)
			var bw_sz: float = float(bw["w"]) * bsc
			var bh_sz: float = float(bw["h"]) * bsc
			var bcol := Color(1.0, 0.96, 0.82, ba).lerp(Color(0.95, 0.36, 0.08, ba), bu)
			var brot: float = float(bw["tilt"]) + sin(_t * 9.0 + float(bw["sway_ph"])) * 0.08
			var bflip: float = -1.0 if bool(bw["flip"]) else 1.0
			draw_set_transform(bw["pos"] as Vector2, brot, Vector2(bflip, 1.0))
			draw_texture_rect(TEX_FLAME_BOUQUET, Rect2(-bw_sz * 0.5, -bh_sz * 0.86, bw_sz, bh_sz), false, bcol)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		for w in _scatter_flames:
			var wa_t: float = float(w["age"])
			var wu: float = clampf(wa_t / float(w["life"]), 0.0, 1.0)
			var wa: float = sin(minf(1.0, wu * 4.5) * PI * 0.5) * pow(1.0 - wu, 0.78) * fade
			if wa <= 0.02:
				continue
			var wp: Vector2 = w["pos"]
			var wv: Vector2 = w["vel"]
			var ws: float = float(w["sz"]) * lerpf(0.82, 1.24, wu) * (1.0 - 0.28 * wu * wu)
			if wu < 0.45:
				draw_circle(wp, ws * 0.34, Color(1.0, 0.74, 0.22, 0.22 * (1.0 - wu / 0.45) * wa))
			var wcol: Color
			if wu < 0.45:
				wcol = Color(1.0, 0.98, 0.84, 0.92 * wa).lerp(Color(1.0, 0.52, 0.14, 0.88 * wa), wu / 0.45)
			else:
				wcol = Color(1.0, 0.52, 0.14, 0.88 * wa).lerp(Color(0.82, 0.18, 0.04, 0.75 * wa), (wu - 0.45) / 0.55)
			var wang: float = atan2(wv.y, wv.x) + PI * 0.5 + float(w["rot_off"]) + sin(wa_t * 7.0 + float(w["ph"])) * 0.22
			var wflip: float = -1.0 if bool(w["flip"]) else 1.0
			draw_set_transform(wp, wang, Vector2(wflip, 1.0))
			draw_texture_rect(TEX_FLAME_CLUMP, Rect2(-ws * 0.5, -ws * 0.55, ws, ws * (128.0 / 112.0)), false, wcol)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# -- Layer 3: Volcanic chasm crater / fissure decal + molten pool + blisters + rings + flamelets --
		var open_u: float = clampf(_t / 0.10, 0.0, 1.0)
		draw_set_transform(Vector2(cx, 0.0), 0.0, Vector2(lerpf(0.86, 1.0, open_u), lerpf(0.88, 1.0, open_u)))
		if global_position.y >= 560.0:
			draw_texture_rect(TEX_CRATER, Rect2(-348.0, -42.3, 696.0, 145.7), false, Color(1.0, 0.94, 0.88, fade))
		else:
			draw_texture_rect(TEX_FISSURE, Rect2(-340.0, -52.0, 680.0, 110.0), false, Color(1.0, 0.90, 0.82, fade))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for ci in range(glow_layers):
			var cu: float = float(ci) / float(maxi(1, glow_layers - 1))
			_draw_ellipse(
				Vector2(cx, 5.0),
				lerpf(196.0, 66.0, cu) * pulse,
				lerpf(52.0, 15.0, cu) * pulse,
				Color(1.0, lerpf(0.42, 0.96, cu), lerpf(0.06, 0.62, cu), lerpf(0.10, 0.25, cu) * fade),
				24
			)
		for bl in _blisters:
			var bu: float = clampf(float(bl["age"]) / float(bl["life"]), 0.0, 1.0)
			var br: float = float(bl["max_r"]) * sin(bu * PI)
			var bc := Vector2(float(bl["x"]), float(bl["y"]))
			if br > 1.0:
				_draw_ellipse(bc, br * 1.15, br * 0.55, Color(1.0, 0.45, 0.06, (1.0 - bu * 0.5) * 0.52 * fade), 10)
				_draw_ellipse(bc, br * 0.52, br * 0.28, Color(1.0, 0.94, 0.56, (1.0 - bu * 0.6) * 0.72 * fade), 8)
		for rg in _rings:
			var ru: float = clampf(float(rg["age"]) / float(rg["life"]), 0.0, 1.0)
			var rx: float = lerpf(8.0, float(rg["max_rx"]), ru)
			var ry: float = rx * 0.24
			var rpts := PackedVector2Array()
			for k in range(17):
				var ka: float = float(k) * (TAU / 16.0)
				rpts.append(Vector2(float(rg["x"]) + cos(ka) * rx, 2.0 + sin(ka) * ry))
			draw_polyline(rpts, Color(1.0, lerpf(0.88, 0.30, ru), lerpf(0.40, 0.06, ru), (1.0 - ru) * 0.78 * fade), lerpf(3.2, 1.0, ru))
		for fl in _flamelets:
			var fu: float = clampf(float(fl["age"]) / float(fl["life"]), 0.0, 1.0)
			var fa: float = (1.0 - fu) * fade
			var fx: float = float(fl["x"])
			var fw: float = float(fl["w"]) * (1.0 - fu * 0.25)
			var fh: float = float(fl["h"]) * (1.0 - fu * 0.38) * (0.88 + 0.12 * sin(_t * 24.0 + float(fl["ph"])))
			var sway: float = sin(_t * 16.0 + float(fl["ph"])) * 0.14
			_draw_ellipse(Vector2(fx, 2.0), fw * 0.95, 5.5, Color(1.0, 0.56, 0.12, 0.45 * fa), 10)
			draw_set_transform(Vector2(fx, 2.0), sway, Vector2.ONE)
			draw_texture_rect(TEX_FLAME_CLUMP, Rect2(-fw * 0.70, -fh, fw * 1.40, fh * 1.10), false, Color(1.0, lerpf(0.92, 0.46, fu), lerpf(0.62, 0.12, fu), 0.86 * fa))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# -- Layer 4: Fluid outward-scattering lava splashes + fan gravity flame blobs --
		for cs in _crown_splashes:
			var cu: float = clampf(float(cs["age"]) / float(cs["life"]), 0.0, 1.0)
			var ca: float = (1.0 - cu * cu) * fade
			var sx: float = float(cs["x"])
			var sc: float = float(cs["scale"])
			_draw_ellipse(Vector2(sx, 2.0), lerpf(26.0, 44.0, cu) * sc, 13.0 * sc * (1.0 - cu * 0.35), Color(1.0, 0.42, 0.08, 0.55 * ca), 14)
			_draw_ellipse(Vector2(sx, 1.0), lerpf(15.0, 26.0, cu) * sc, 8.5 * sc * (1.0 - cu * 0.40), Color(1.0, 0.94, 0.58, 0.72 * ca), 12)
			var lobes: Array = cs["lobes"]
			for lb in lobes:
				var lp: Vector2 = lb["pos"]
				var lv: Vector2 = lb["vel"]
				var lsz: float = float(lb["sz"]) * lerpf(0.85, 1.25, cu)
				var lang: float = atan2(lv.y, lv.x) + PI * 0.5
				var lflip: float = -1.0 if bool(lb["flip"]) else 1.0
				draw_set_transform(lp, lang, Vector2(lflip, 1.0))
				draw_texture_rect(TEX_FLAME_CLUMP, Rect2(-lsz * 0.5, -lsz * 0.5, lsz, lsz * (128.0 / 112.0)), false, Color(1.0, lerpf(0.92, 0.44, cu), lerpf(0.56, 0.12, cu), 0.88 * ca))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				_draw_ellipse(lp + lv.normalized() * (lsz * 0.18), lsz * 0.16, lsz * 0.12, Color(1.0, 0.94, 0.56, 0.72 * ca), 8)
		for b in _blobs:
			var bu: float = clampf(float(b["age"]) / float(b["life"]), 0.0, 1.0)
			var bp: Vector2 = b["pos"]
			var br: float = float(b["r"]) * (1.0 - bu * 0.42)
			draw_circle(bp, br * 1.18, Color(0.96, 0.28, 0.04, (1.0 - bu) * 0.72 * fade))
			draw_circle(bp, br * 0.56, Color(1.0, 0.90, 0.48, (1.0 - bu) * 0.88 * fade))

		# -- Layer 5: Curved parallel speed lines + molten orange-red piranhas + apex jaw flash --
		for f in fish_list:
			if not bool(f["active"]):
				continue
			var pos: Vector2 = f["pos"]
			var vel: Vector2 = f["vel"]
			var sz: float = float(f["size"])
			var trail: Array[Vector2] = f["trail"]
			var f_alpha: float = fade * clampf((pos.y * -1.0 + 18.0) / 28.0, 0.0, 1.0)
			if f_alpha <= 0.02:
				continue

			# Motion speed lines hugging the tail (compact single streak on WebGL2/mobile)
			if trail.size() >= 2:
				if _web_lite:
					var seg_n := mini(2, trail.size() - 1)
					for ti in range(seg_n):
						var frac: float = 1.0 - float(ti) / float(trail.size())
						var p_a: Vector2 = trail[ti]
						var p_b: Vector2 = trail[ti + 1]
						if p_a.distance_to(p_b) > 42.0:
							p_b = p_a + (p_b - p_a).normalized() * 42.0
						draw_line(p_a, p_b, Color(1.0, 0.66, 0.22, 0.42 * frac * f_alpha), 1.8 * frac)
				else:
					var vnorm: Vector2 = vel.normalized()
					var side := Vector2(-vnorm.y, vnorm.x)
					var offsets := [-sz * 0.20, 0.0, sz * 0.20]
					for li in range(3):
						for ti in range(trail.size() - 1):
							var frac: float = 1.0 - float(ti) / float(trail.size())
							var p_a: Vector2 = trail[ti] + side * (float(offsets[li]) * frac)
							var frac_b: float = 1.0 - float(ti + 1) / float(trail.size())
							var p_b: Vector2 = trail[ti + 1] + side * (float(offsets[li]) * frac_b)
							if p_a.distance_to(p_b) > 42.0:
								p_b = p_a + (p_b - p_a).normalized() * 42.0
							var lcol: Color = Color(1.0, 0.92, 0.52, 0.44 * frac * f_alpha) if li == 1 else Color(1.0, 0.38, 0.06, 0.38 * frac * f_alpha)
							draw_line(p_a, p_b, lcol, (1.8 if li == 1 else 1.2) * frac)

			if not _web_lite:
				for ti in range(trail.size()):
					var frac: float = 1.0 - float(ti) / float(maxi(1, trail.size()))
					var pt: Vector2 = trail[ti]
					var r_t: float = sz * 0.12 * frac
					draw_circle(pt, r_t * 1.25, Color(0.92, 0.18, 0.03, 0.18 * frac * f_alpha))
					draw_circle(pt, r_t * 0.72, Color(1.0, 0.52, 0.08, 0.22 * frac * f_alpha))

			var flip_x: bool = vel.x < 0.0
			var ang: float = atan2(vel.y, vel.x) - BASE_SPRITE_ANGLE if not flip_x else -(atan2(vel.y, absf(vel.x)) - BASE_SPRITE_ANGLE)
			var apex_u: float = clampf(1.0 - absf(vel.y) / 180.0, 0.0, 1.0)
			var sc_bite: float = 1.0 + 0.14 * apex_u
			var w: float = sz * 1.18 * sc_bite
			var h: float = w * (224.0 / 256.0)
			var wag: float = sin(_t * 36.0 + float(f["phase"])) * 0.07
			draw_set_transform(pos, ang + wag, Vector2(-1.0 if flip_x else 1.0, 1.0))
			draw_texture_rect(TEX_MOLTEN_PIRANHA, Rect2(-w * 0.5, -h * 0.5, w, h), false, Color(1.0, 1.0, 1.0, f_alpha))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

			var mouth_local := Vector2((MOUTH_UV.x - 0.5) * w * (-1.0 if flip_x else 1.0), (MOUTH_UV.y - 0.5) * h)
			var mouth_world := pos + mouth_local.rotated(ang + wag)
			draw_circle(mouth_world, sz * (0.055 + 0.055 * apex_u), Color(1.0, 0.94, 0.54, (0.42 + 0.24 * apex_u) * f_alpha))

		# -- Layer 6: Shards, droplets, and ember sparks --
		for sh in _shards:
			var sa: float = clampf(1.0 - float(sh["age"]) / float(sh["life"]), 0.0, 1.0) * fade
			var sz_r: float = float(sh["sz"])
			draw_set_transform(sh["pos"] as Vector2, float(sh["rot"]), Vector2.ONE)
			_draw_ellipse(Vector2.ZERO, sz_r * 0.55, sz_r * 0.42, Color(0.16, 0.06, 0.05, sa), 8)
			_draw_ellipse(Vector2(0.0, -sz_r * 0.14), sz_r * 0.34, sz_r * 0.18, Color(1.0, 0.46, 0.10, sa * 0.85), 8)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		for d in _droplets:
			var du: float = clampf(float(d["age"]) / float(d["life"]), 0.0, 1.0)
			var dp: Vector2 = d["pos"]
			var dr: float = float(d["r"]) * (1.0 - du * 0.35)
			draw_circle(dp, dr * 1.25, Color(1.0, 0.38, 0.06, (1.0 - du) * 0.58 * fade))
			draw_circle(dp, dr * 0.55, Color(1.0, 0.92, 0.52, (1.0 - du) * 0.80 * fade))

		for sp in _sparks:
			var su: float = clampf(float(sp["age"]) / float(sp["life"]), 0.0, 1.0)
			var sa: float = (1.0 - su) * fade
			draw_circle(sp["pos"] as Vector2, float(sp["r"]) * (1.0 - 0.35 * su), Color(1.0, lerpf(0.92, 0.38, su), lerpf(0.45, 0.08, su), sa))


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

	func _ready() -> void:
		z_index = 41
		if is_instance_valid(target_node):
			_vel = ((target_node.global_position + Vector2(0.0, -45.0)) - global_position).normalized() * 820.0
		rotation = _vel.angle()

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
		var poly := PackedVector2Array([Vector2(18.0, 0.0), Vector2(-4.0, -5.0), Vector2(-14.0, 0.0), Vector2(-4.0, 5.0)])
		draw_colored_polygon(poly, Color(1.0, 0.24, 0.64, 0.96))
		draw_line(Vector2(-24.0, 0.0), Vector2(14.0, 0.0), Color.WHITE, 2.2, true)


class RyanJudgmentPillarVfx extends Node2D:
	var damage: int = 115
	var owner_player: Node2D = null
	var _t: float = 0.0
	var _hit_done: bool = false

	func _ready() -> void:
		z_index = 46

	func _process(delta: float) -> void:
		_t += delta
		if not _hit_done:
			_hit_done = true
			AudioSynth.play_sfx("parry_clash", 0.85, 0.95, -1.5)
			VfxManager.spawn_pixelfx("crit_burst", global_position + Vector2(0.0, -48.0), 2.5)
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
		queue_redraw()

	func _draw() -> void:
		var a: float = clampf(1.0 - _t / 0.42, 0.0, 1.0)
		var w: float = 54.0 * a
		draw_rect(Rect2(-w, -460.0, w * 2.0, 470.0), Color(1.0, 0.82, 0.22, 0.38 * a), true)
		draw_rect(Rect2(-w * 0.42, -460.0, w * 0.84, 470.0), Color(1.0, 0.98, 0.85, 0.92 * a), true)


class RyanWhirlwindRingVfx extends Node2D:
	var damage: int = 58
	var owner_player: Node2D = null
	var _t: float = 0.0
	var _did_hit: bool = false

	func _ready() -> void:
		z_index = 43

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
		queue_redraw()

	func _draw() -> void:
		var u: float = clampf(_t / 0.30, 0.0, 1.0)
		var a: float = 1.0 - u
		var r: float = lerpf(85.0, 168.0, u)
		draw_arc(Vector2.ZERO, r, _t * 16.0, _t * 16.0 + TAU * 0.82, 32, Color(1.0, 0.22, 0.62, 0.92 * a), 10.0 * a, true)
		draw_arc(Vector2.ZERO, r * 0.84, -_t * 14.0, -_t * 14.0 + TAU * 0.72, 28, Color(1.0, 0.88, 0.32, 0.88 * a), 4.0 * a, true)


class RyanIaidoDashSlashVfx extends Node2D:
	var p0: Vector2 = Vector2.ZERO
	var p1: Vector2 = Vector2.ZERO
	var _t: float = 0.0

	func _ready() -> void:
		z_index = 44

	func _process(delta: float) -> void:
		_t += delta
		if _t >= 0.28:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var a: float = clampf(1.0 - _t / 0.28, 0.0, 1.0)
		draw_line(p0, p1, Color(1.0, 0.18, 0.56, 0.72 * a), 14.0 * a, true)
		draw_line(p0, p1, Color(1.0, 0.92, 0.98, 0.98 * a), 4.2 * a, true)


# =========================================================================
# 星野(女枪)专属卡片技能实体组 (微型追踪飞弹 / 浮游僚机 / 绝对零度冰爆 / 子母感电力场)
# =========================================================================
class HoshinoMicroMissile extends Node2D:
	const MISSILE_TEX_PATH := "res://assets/sprites/hoshino/hoshino_homing_missile.png"
	const DISPLAY_WIDTH := 58.0
	# 原图 1959x456 中黑曜石弹体+弹头 x=555..1957 (长 1403 -> 缩放后 ~41.5px)，弹体中部 x=1256，中轴线 y=224.5
	const ANCHOR_UV := Vector2(1256.0 / 1959.0, 224.5 / 456.0)
	const NOZZLE_BACK_PX := 20.8
	static var _cached_tex: Texture2D = null
	static var _tex_checked: bool = false

	var facing_dir: float = 1.0
	var damage: int = 38
	var launch_angle: float = -0.55
	var belly_launch: bool = false
	var owner_player: Node2D = null
	var force_fallback_draw: bool = false
	var _vel: Vector2 = Vector2.ZERO
	var _target: Node2D = null
	var _t: float = 0.0
	var _exploded: bool = false
	var _sp: Sprite2D = null

	static func _get_missile_texture() -> Texture2D:
		if not _tex_checked:
			_tex_checked = true
			if ResourceLoader.exists(MISSILE_TEX_PATH):
				_cached_tex = load(MISSILE_TEX_PATH) as Texture2D
		return _cached_tex

	func _ready() -> void:
		z_index = 42
		if belly_launch:
			_vel = Vector2(facing_dir * 380.0, 72.0).rotated(launch_angle)
		else:
			_vel = Vector2(facing_dir * 320.0, -340.0).rotated(launch_angle)
		rotation = _vel.angle()
		_setup_sprite()
		AudioSynth.play_sfx("missile_launch", 1.15, 1.32, -8.0)

	func _setup_sprite() -> void:
		if force_fallback_draw:
			return
		var tex := _get_missile_texture()
		if tex == null:
			return
		_sp = Sprite2D.new()
		_sp.texture = tex
		_sp.centered = false
		_sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var sc := DISPLAY_WIDTH / maxf(1.0, float(tex.get_width()))
		_sp.scale = Vector2(sc, sc)
		_sp.offset = Vector2(-float(tex.get_width()) * ANCHOR_UV.x, -float(tex.get_height()) * ANCHOR_UV.y)
		_sp.set_meta("pixelfx_key", "fx_micro_missile")
		add_child(_sp)

	func _process(delta: float) -> void:
		if _exploded:
			return
		_t += delta
		if _t >= 1.65:
			_detonate()
			return
		if is_instance_valid(_sp):
			_sp.visible = not force_fallback_draw
		if not is_instance_valid(_target) or _target.get("is_dead_ragdoll") == true:
			var best_d := 780.0
			for e in VfxManager.get_cached_enemies():
				if is_instance_valid(e) and e is Node2D and e.get("is_dead_ragdoll") != true:
					var d := (e as Node2D).global_position.distance_to(global_position)
					if d < best_d:
						best_d = d
						_target = e as Node2D
		if _t >= 0.08 and is_instance_valid(_target):
			var goal := _target.global_position + Vector2(0.0, -45.0)
			var desired := (goal - global_position).normalized() * 880.0
			_vel = _vel.lerp(desired, 8.2 * delta)
		else:
			_vel = _vel.lerp(Vector2(facing_dir * 640.0, -40.0), 3.0 * delta)
		global_position += _vel * delta
		rotation = _vel.angle()
		for node in VfxManager.get_cached_combat_targets():
			if is_instance_valid(node) and node is Node2D and node.has_method("take_damage"):
				var np := (node as Node2D).global_position + Vector2(0.0, -42.0)
				if np.distance_to(global_position) <= 40.0:
					_detonate()
					return
		queue_redraw()

	func _detonate() -> void:
		_exploded = true
		VfxManager.spawn_pixelfx("hit_spark", global_position, 2.1)
		VfxManager.spawn_sparks(global_position, Color(1.0, 0.36, 0.76), 12, 1.15)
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
		# 紧贴喷口的短促锥形炽白-品红霓虹尾焰脉冲（与参考图一致，无长拖尾光带/烟雾/星芒）
		if not force_fallback_draw and is_instance_valid(_sp) and _sp.texture != null:
			var flick := 0.5 + 0.5 * sin(_t * 58.0)
			var jitter_y := sin(_t * 73.0) * 0.45
			draw_circle(Vector2(-NOZZLE_BACK_PX - 2.2, 0.0), 3.8 + flick * 0.7, Color(1.0, 0.18, 0.76, 0.22 + 0.08 * flick))
			draw_colored_polygon(PackedVector2Array([
				Vector2(-NOZZLE_BACK_PX, -2.7),
				Vector2(-33.0 - flick * 2.2, jitter_y),
				Vector2(-NOZZLE_BACK_PX, 2.7),
			]), Color(0.96, 0.16, 0.82, 0.28))
			draw_colored_polygon(PackedVector2Array([
				Vector2(-NOZZLE_BACK_PX, -1.3),
				Vector2(-27.5 - flick * 1.6, jitter_y * 0.4),
				Vector2(-NOZZLE_BACK_PX, 1.3),
			]), Color(1.0, 0.88, 0.98, 0.42))
		# 纹理缺失或测试降级时回退紧凑黑曜石品红导弹绘制
		if force_fallback_draw or not is_instance_valid(_sp) or _sp.texture == null:
			draw_colored_polygon(PackedVector2Array([Vector2(-24.0, 0.0), Vector2(-12.0, -3.2), Vector2(-12.0, 3.2)]), Color(0.86, 0.14, 0.76, 0.92))
			draw_colored_polygon(PackedVector2Array([Vector2(-19.0, 0.0), Vector2(-12.0, -1.7), Vector2(-12.0, 1.7)]), Color(1.0, 0.42, 0.90, 0.95))
			draw_colored_polygon(PackedVector2Array([Vector2(-12.0, -3.0), Vector2(8.0, -2.8), Vector2(18.0, 0.0), Vector2(8.0, 2.8), Vector2(-12.0, 3.0)]), Color(0.10, 0.11, 0.17))
			draw_colored_polygon(PackedVector2Array([Vector2(-12.0, -3.0), Vector2(-16.0, -6.2), Vector2(-7.0, -2.6)]), Color(0.16, 0.12, 0.22))
			draw_colored_polygon(PackedVector2Array([Vector2(-12.0, 3.0), Vector2(-16.0, 6.2), Vector2(-7.0, 2.6)]), Color(0.16, 0.12, 0.22))
			draw_colored_polygon(PackedVector2Array([Vector2(9.0, -2.4), Vector2(19.0, 0.0), Vector2(9.0, 2.4)]), Color(1.0, 0.16, 0.72))
			draw_circle(Vector2(6.5, 0.2), 1.4, Color(1.0, 0.12, 0.24, 0.95))


class HoshinoOrbitDroneNode extends Node2D:
	const TEX_WINGMAN := preload("res://assets/sprites/hoshino/wingman_drone.png")
	const TEX_WINGMAN_SALVO := preload("res://assets/sprites/hoshino/wingman_drone_salvo.png")
	const DRONE_SCALE: float = 0.21
	const SALVO_SCALE: float = 0.19 # 对齐 484x254 腹下齐射帧机身比例
	# 图2裁剪后 (383x265) 机腹导弹发射口相对中心偏移 (143.5, 104.5) * 0.21 -> (30.1, 21.9)
	const BELLY_MUZZLE_LOCAL := Vector2(30.0, 22.0)

	var host_player: CharacterBody2D = null
	var _t: float = 0.0
	var _shoot_cd: float = 0.45
	var _swarm_salvo_cd: float = 4.0
	var _drone_hp: float = 80.0
	var _redeploy_timer: float = 0.0
	var _muzzle_flash_t: float = 0.0
	var _salvo_pose_t: float = 0.0
	var _sp: Sprite2D = null

	func _ready() -> void:
		z_index = 14
		_sp = Sprite2D.new()
		_sp.texture = TEX_WINGMAN
		_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sp.scale = Vector2(DRONE_SCALE, DRONE_SCALE)
		add_child(_sp)

	func get_belly_muzzle_world(facing_dir: float) -> Vector2:
		return global_position + Vector2(facing_dir * BELLY_MUZZLE_LOCAL.x, BELLY_MUZZLE_LOCAL.y)

	func take_drone_damage(dmg: float) -> void:
		if _redeploy_timer > 0.0 or not SaveManager.has_chip("hoshino_drone_swarm"):
			return
		_drone_hp -= dmg
		if _drone_hp <= 0.0:
			_redeploy_timer = 12.0
			visible = false
			VfxManager.spawn_pixelfx("plasma_boom", global_position, 1.5)
			VfxManager.spawn_sparks(global_position, Color(1.0, 0.34, 0.72), 14, 1.1)
			AudioSynth.play_sfx("explode", 1.15, 1.32, -6.0)

	func _process(delta: float) -> void:
		if not is_instance_valid(host_player):
			return
		var swarm_on: bool = SaveManager.has_chip("hoshino_drone_swarm")
		var unlocked: bool = str(host_player.get("char_id")) == "hoshino" and (SaveManager.has_chip("hoshino_orbit_drone") or swarm_on)
		if not unlocked:
			visible = false
			return
		if _redeploy_timer > 0.0:
			_redeploy_timer = maxf(0.0, _redeploy_timer - delta)
			visible = false
			if _redeploy_timer <= 0.0:
				_drone_hp = 80.0
				_swarm_salvo_cd = 1.2
				VfxManager.spawn_pixelfx("cyber_warp", global_position, 1.35)
			return
		visible = true
		_t += delta * 4.2
		if _muzzle_flash_t > 0.0:
			_muzzle_flash_t = maxf(0.0, _muzzle_flash_t - delta)
		if _salvo_pose_t > 0.0:
			_salvo_pose_t = maxf(0.0, _salvo_pose_t - delta)
		var f: float = float(host_player.get("facing"))
		if f == 0.0:
			f = 1.0
		position = Vector2(-f * 54.0, -118.0 + sin(_t) * 6.0)
		if is_instance_valid(_sp):
			var want_tex: Texture2D = TEX_WINGMAN_SALVO if _salvo_pose_t > 0.0 else TEX_WINGMAN
			if _sp.texture != want_tex:
				_sp.texture = want_tex
				var sc := SALVO_SCALE if _salvo_pose_t > 0.0 else DRONE_SCALE
				_sp.scale = Vector2(sc, sc)
			_sp.flip_h = f < 0.0
			_sp.rotation = f * sin(_t * 0.85) * 0.05

		if swarm_on:
			# 敌方贴身碰撞损耗僚机耐久（仅蜂群协议开启时可被击毁，12s 后重部署）
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e is Node2D and e.get("is_dead_ragdoll") != true:
					if ((e as Node2D).global_position + Vector2(0.0, -40.0)).distance_to(global_position) < 42.0:
						take_drone_damage(26.0 * delta)
			_swarm_salvo_cd -= delta
			if _swarm_salvo_cd <= 0.0:
				var sc := VfxManager.get_canvas()
				var muz := get_belly_muzzle_world(f)
				if sc != null and not get_tree().get_nodes_in_group("enemies").is_empty():
					_swarm_salvo_cd = 4.0
					for ang in [-0.28, 0.0, 0.28]:
						var sm := HoshinoMicroMissile.new()
						sm.global_position = muz
						sm.facing_dir = f
						sm.belly_launch = true
						sm.launch_angle = ang
						sm.damage = int(34.0 * SaveManager.get_damage_multiplier() * (1.30 if SaveManager.has_archetype_synergy("蜂群召唤") else 1.0))
						sm.owner_player = host_player
						sc.add_child(sm)
					_muzzle_flash_t = 0.22
					_salvo_pose_t = 0.28
					VfxManager.spawn_sparks(muz, Color(1.0, 0.34, 0.78), 10, 0.95)
				else:
					_swarm_salvo_cd = 0.4

		_shoot_cd -= delta
		if _shoot_cd <= 0.0:
			var canvas := VfxManager.get_canvas()
			var muzzle_world := get_belly_muzzle_world(f)
			# 优先自动点破附近黄●可弹反光球，其次从机腹发射追踪微导弹!
			var found := false
			for orb in get_tree().get_nodes_in_group("parryables"):
				if is_instance_valid(orb) and orb is Node2D and orb.has_method("trigger_parry"):
					if (orb as Node2D).global_position.distance_to(global_position) <= 440.0:
						orb.call("trigger_parry", host_player)
						VfxManager.spawn_sparks((orb as Node2D).global_position, Color(0.18, 0.96, 1.0), 8, 0.9)
						_muzzle_flash_t = 0.10
						_shoot_cd = 0.42
						found = true
						break
			if not found:
				var best_d := 720.0
				var best_e: Node2D = null
				for e in get_tree().get_nodes_in_group("enemies"):
					if is_instance_valid(e) and e is Node2D and e.get("is_dead_ragdoll") != true:
						var d := (e as Node2D).global_position.distance_to(global_position)
						if d < best_d:
							best_d = d
							best_e = e as Node2D
				if best_e != null and canvas != null:
					var m := HoshinoMicroMissile.new()
					m.global_position = muzzle_world
					m.facing_dir = f
					m.belly_launch = true
					m.launch_angle = randf_range(-0.12, 0.12)
					m.damage = int(28.0 * SaveManager.get_damage_multiplier() * (1.30 if SaveManager.has_archetype_synergy("蜂群召唤") else 1.0))
					m.owner_player = host_player
					canvas.add_child(m)
					_muzzle_flash_t = 0.14
					VfxManager.spawn_sparks(muzzle_world, Color(1.0, 0.32, 0.78), 6, 0.75)
					_shoot_cd = 0.62
				else:
					_shoot_cd = 0.25
		queue_redraw()

	func _draw() -> void:
		if _muzzle_flash_t > 0.0 and is_instance_valid(host_player):
			var f: float = float(host_player.get("facing"))
			if f == 0.0:
				f = 1.0
			var m_local := Vector2(f * BELLY_MUZZLE_LOCAL.x, BELLY_MUZZLE_LOCAL.y)
			var u := _muzzle_flash_t / 0.14
			draw_circle(m_local, 9.5 * u, Color(1.0, 0.26, 0.74, 0.65 * u))
			draw_circle(m_local, 4.5 * u, Color(1.0, 0.94, 0.98, 0.95 * u))


class HoshinoCryoShatterVfx extends Node2D:
	var damage: int = 74
	var owner_player: Node2D = null
	var _t: float = 0.0
	var _hit: bool = false

	func _ready() -> void:
		z_index = 45

	func _process(delta: float) -> void:
		_t += delta
		if not _hit:
			_hit = true
			AudioSynth.play_sfx("stance_break", 1.15, 1.28, -5.0)
			VfxManager.spawn_pixelfx("emp_nova", global_position, 2.2, false, 0.0, Color(0.45, 1.35, 1.65, 1.0))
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
		queue_redraw()

	func _draw() -> void:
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


# =========================================================================
# 新增 16 张武器卡专属战术实体（雷恩：双生旋涡/镇魂柱/残影居合/引力塌缩；星野：蜂群母机/自爆小机/酸雾/轨道炮）
# =========================================================================
class RyanCrimsonVortex extends Node2D:
	var facing_dir: float = 1.0
	var damage: int = 24
	var phase_off: float = 0.0
	var owner_player: Node2D = null
	var _t: float = 0.0
	var _tick_cd: float = 0.08
	const LIFE: float = 2.5

	func _ready() -> void:
		z_index = 41

	func _process(delta: float) -> void:
		_t += delta
		if _t >= LIFE:
			queue_free()
			return
		position.x += facing_dir * 265.0 * delta
		position.y += sin(_t * 8.0 + phase_off) * 78.0 * delta
		_tick_cd -= delta
		if _tick_cd <= 0.0:
			_tick_cd = 0.24
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e is Node2D and e.has_method("take_damage") and e.get("is_dead_ragdoll") != true:
					var ep := (e as Node2D).global_position + Vector2(0.0, -42.0)
					if ep.distance_to(global_position) <= 108.0:
						if e.get("is_boss") != true:
							(e as Node2D).global_position = (e as Node2D).global_position.lerp(global_position + Vector2(0.0, 42.0), 0.28)
						e.take_damage(damage, Vector2(facing_dir * 85.0, -35.0), false, 0.08, 18.0, true, global_position.x)
		queue_redraw()

	func _draw() -> void:
		var a: float = clampf((LIFE - _t) / 0.45, 0.0, 1.0)
		var rot: float = _t * 14.0 + phase_off
		# 外层绯红旋涡暗红光晕
		draw_circle(Vector2.ZERO, 48.0, Color(0.86, 0.08, 0.22, 0.22 * a))
		draw_circle(Vector2.ZERO, 26.0, Color(1.0, 0.16, 0.36, 0.26 * a))
		# 双层反向旋转旋涡刀气弧线
		for k in range(4):
			var sa: float = rot + float(k) * (TAU / 4.0)
			draw_arc(Vector2.ZERO, 40.0, sa, sa + 1.15, 14, Color(1.0, 0.18, 0.34, 0.92 * a), 4.8, true)
			draw_arc(Vector2.ZERO, 26.0, -sa, -sa + 1.35, 12, Color(1.0, 0.72, 0.80, 0.88 * a), 2.8, true)
		# 中央高速旋转交叉双太刀剪影（对齐卡面双生绯红旋涡）
		draw_set_transform(Vector2.ZERO, rot * 0.85, Vector2.ONE)
		for ang_b in [PI * 0.25, -PI * 0.25]:
			var dir := Vector2.from_angle(ang_b)
			var nrm := Vector2(-dir.y, dir.x)
			draw_line(-dir * 34.0, dir * 34.0, Color(1.0, 0.26, 0.46, 0.92 * a), 5.0, true)
			draw_line(-dir * 32.0, dir * 32.0, Color(1.0, 0.92, 0.96, 0.96 * a), 2.0, true)
			draw_line(-dir * 16.0 - nrm * 6.0, -dir * 16.0 + nrm * 6.0, Color(1.0, 0.80, 0.28, 0.90 * a), 2.5, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class RyanSoulPillarZone extends Node2D:
	var damage: int = 28
	var owner_player: Node2D = null
	var _t: float = 0.0
	var _tick_cd: float = 0.05
	const LIFE: float = 2.0

	func _ready() -> void:
		z_index = 39
		AudioSynth.play_sfx("emp_blast", 0.92, 1.04, -3.0)
		VfxManager.spawn_sparks(global_position + Vector2(0.0, -40.0), Color(1.0, 0.84, 0.24), 16, 1.2)

	func _process(delta: float) -> void:
		_t += delta
		if _t >= LIFE:
			queue_free()
			return
		_tick_cd -= delta
		if _tick_cd <= 0.0:
			_tick_cd = 0.25
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e is Node2D and e.has_method("take_damage") and e.get("is_dead_ragdoll") != true:
					var ep := (e as Node2D).global_position
					if absf(ep.x - global_position.x) <= 95.0 and absf(ep.y - global_position.y) <= 220.0:
						var is_b: bool = e.get("is_boss") == true
						if not is_b:
							e.set("stun_timer", maxf(float(e.get("stun_timer")), 0.34))
						e.take_damage(damage, Vector2.ZERO, false, 0.30 if not is_b else 0.0, 63.0 if is_b else 28.0, true, global_position.x)
		queue_redraw()

	func _draw() -> void:
		var a: float = clampf((LIFE - _t) / 0.35, 0.0, 1.0)
		var pulse: float = 1.0 + 0.08 * sin(_t * 28.0)
		# 三层金色镇魂光柱
		draw_rect(Rect2(-68.0 * pulse, -420.0, 136.0 * pulse, 424.0), Color(1.0, 0.78, 0.16, 0.22 * a), true)
		draw_rect(Rect2(-36.0 * pulse, -420.0, 72.0 * pulse, 424.0), Color(1.0, 0.90, 0.40, 0.46 * a), true)
		draw_rect(Rect2(-12.0, -420.0, 24.0, 424.0), Color(1.2, 1.15, 0.90, 0.88 * a), true)
		# 地面金色碎裂纹与震荡环
		draw_arc(Vector2(0.0, -2.0), 86.0 * pulse, 0.0, TAU, 24, Color(1.0, 0.84, 0.24, 0.88 * a), 3.2, true)
		for ci in range(6):
			var ca := float(ci) * (TAU / 6.0) + 0.2
			var cp := Vector2(cos(ca) * 76.0, sin(ca) * 16.0 - 2.0)
			draw_line(Vector2(0.0, -2.0), cp, Color(1.0, 0.86, 0.28, 0.82 * a), 2.4, true)
		# 中央镇压插地的金色巨剑剪影（对齐卡面天罚镇魂柱）
		draw_colored_polygon(PackedVector2Array([Vector2(0.0, 0.0), Vector2(-10.0, -24.0), Vector2(-7.0, -148.0), Vector2(7.0, -148.0), Vector2(10.0, -24.0)]), Color(1.0, 0.94, 0.62, 0.96 * a))
		draw_line(Vector2(0.0, -6.0), Vector2(0.0, -146.0), Color(1.0, 1.0, 0.95, 0.98 * a), 3.2, true)
		draw_rect(Rect2(-24.0, -156.0, 48.0, 8.0), Color(1.0, 0.82, 0.20, 0.98 * a), true)
		draw_rect(Rect2(-5.0, -196.0, 10.0, 40.0), Color(0.24, 0.14, 0.04, 0.95 * a), true)
		draw_rect(Rect2(-7.0, -202.0, 14.0, 8.0), Color(1.0, 0.84, 0.22, 0.98 * a), true)
		# 上升金色符文火花
		for si in range(6):
			var sy: float = -fmod(_t * 140.0 + float(si) * 68.0, 340.0) - 10.0
			var sx: float = sin(_t * 6.0 + float(si) * 1.9) * 34.0
			draw_rect(Rect2(sx - 2.5, sy - 2.5, 5.0, 5.0), Color(1.0, 0.96, 0.65, 0.88 * a), true)


class RyanAfterimageSlash extends Node2D:
	const TEX_RYAN_SIL := preload("res://assets/sprites/ryan/ryan_full.png")
	var delay: float = 0.4
	var damage: int = 58
	var owner_player: Node2D = null
	var _t: float = 0.0
	var _slashed: bool = false
	var _slash_p0: Vector2 = Vector2.ZERO
	var _slash_p1: Vector2 = Vector2.ZERO

	func _ready() -> void:
		z_index = 38

	func _process(delta: float) -> void:
		_t += delta
		if not _slashed and _t >= delay:
			_slashed = true
			var best_d := 520.0
			var target: Node2D = null
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e is Node2D and e.get("is_dead_ragdoll") != true:
					var d := (e as Node2D).global_position.distance_to(global_position)
					if d < best_d:
						best_d = d
						target = e as Node2D
			if target != null:
				_slash_p0 = Vector2(0.0, -42.0)
				_slash_p1 = (target.global_position + Vector2(0.0, -42.0)) - global_position
				var final_dmg := int(float(damage) * (1.22 if SaveManager.has_archetype_synergy("残影居合") else 1.0))
				target.take_damage(final_dmg, Vector2(signf(_slash_p1.x) * 200.0, -100.0), true, 0.16, 36.0, true, global_position.x)
				VfxManager.spawn_pixelfx("crit_burst", target.global_position + Vector2(0.0, -42.0), 1.65)
				AudioSynth.play_sfx("sword_slash_2", 1.18, 1.32, -6.5)
		if _t >= delay + 0.22:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var a: float = 1.0 - clampf((_t - delay) / 0.22, 0.0, 1.0)
		if not _slashed:
			# 暗紫全息雷恩残影剪影 + 紫色护目镜光点（取代原火柴人矩形）
			draw_circle(Vector2(0.0, -48.0), 36.0, Color(0.76, 0.24, 1.0, 0.18))
			draw_texture_rect(TEX_RYAN_SIL, Rect2(-40.0, -106.0, 80.0, 106.0), false, Color(0.78, 0.28, 1.0, 0.62))
			draw_circle(Vector2(8.0, -76.0), 3.0, Color(1.0, 0.85, 1.0, 0.92))
		elif _slash_p1 != Vector2.ZERO:
			draw_texture_rect(TEX_RYAN_SIL, Rect2(-40.0, -106.0, 80.0, 106.0), false, Color(0.88, 0.42, 1.0, 0.45 * a))
			draw_line(_slash_p0, _slash_p1, Color(0.84, 0.30, 1.0, 0.90 * a), 10.0 * a, true)
			draw_line(_slash_p0, _slash_p1, Color(1.0, 0.94, 1.0, 0.98 * a), 3.2 * a, true)


class RyanGravityCollapseVfx extends Node2D:
	var damage: int = 68
	var owner_player: Node2D = null
	var _t: float = 0.0
	var _hit: bool = false

	func _ready() -> void:
		z_index = 44

	func _process(delta: float) -> void:
		_t += delta
		if not _hit:
			_hit = true
			AudioSynth.play_sfx("stance_break", 0.78, 0.90, -2.5)
			GameManager.request_shake(12.0, 0.24)
			VfxManager.spawn_pixelfx("emp_nova", global_position, 2.7, false, 0.0, Color(0.85, 0.35, 1.65, 1.0))
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e is Node2D and e.has_method("take_damage") and e.get("is_dead_ragdoll") != true:
					if e.get("is_boss") != true:
						(e as Node2D).global_position = Vector2(global_position.x + randf_range(-42.0, 42.0), minf((e as Node2D).global_position.y, global_position.y + 42.0))
						e.set("stun_timer", maxf(float(e.get("stun_timer")), 0.80))
					e.take_damage(damage, Vector2(0.0, -90.0), true, 0.80 if e.get("is_boss") != true else 0.0, 55.0, true, global_position.x)
		if _t >= 0.42:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var u: float = clampf(_t / 0.42, 0.0, 1.0)
		var r: float = lerpf(220.0, 18.0, u)
		draw_circle(Vector2.ZERO, r * 0.42, Color(0.28, 0.04, 0.48, 0.55 * (1.0 - u)))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Color(0.82, 0.36, 1.0, 0.92 * (1.0 - u)), 5.0, true)
		draw_arc(Vector2.ZERO, r * 0.65, 0.0, TAU, 20, Color(1.0, 0.92, 1.0, 0.85 * (1.0 - u)), 2.5, true)


class HoshinoMiniSeekerDrone extends Node2D:
	var damage: int = 68
	var owner_player: Node2D = null
	var _t: float = 0.0
	var _target: Node2D = null
	var _vel: Vector2 = Vector2.ZERO
	var _exploded: bool = false

	func _ready() -> void:
		z_index = 41
		_vel = Vector2(randf_range(-160.0, 160.0), -220.0)

	func _process(delta: float) -> void:
		if _exploded:
			return
		_t += delta
		if _t >= 3.2:
			_boom()
			return
		if not is_instance_valid(_target) or _target.get("is_dead_ragdoll") == true:
			var best_d := 900.0
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e is Node2D and e.get("is_dead_ragdoll") != true:
					var d := (e as Node2D).global_position.distance_to(global_position)
					if d < best_d:
						best_d = d
						_target = e as Node2D
		if is_instance_valid(_target):
			var des := ((_target.global_position + Vector2(0.0, -40.0)) - global_position).normalized() * 640.0
			_vel = _vel.lerp(des, 7.5 * delta)
		global_position += _vel * delta
		if is_instance_valid(_target) and (_target.global_position + Vector2(0.0, -40.0)).distance_to(global_position) <= 34.0:
			_boom()
			return
		queue_redraw()

	func _boom() -> void:
		_exploded = true
		VfxManager.spawn_pixelfx("plasma_boom", global_position, 1.55)
		VfxManager.spawn_sparks(global_position, Color(0.24, 0.94, 1.0), 10, 1.0)
		AudioSynth.play_sfx("missile_hit", 1.25, 1.38, -8.5)
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and e is Node2D and e.has_method("take_damage"):
				if ((e as Node2D).global_position + Vector2(0.0, -40.0)).distance_to(global_position) <= 105.0:
					e.take_damage(damage, _vel.normalized() * 140.0, true, 0.12, 32.0, true, global_position.x)
		queue_free()

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 7.5, Color(0.08, 0.22, 0.34))
		draw_arc(Vector2.ZERO, 8.5, 0.0, TAU, 10, Color(0.18, 0.96, 1.0), 2.0, true)
		draw_circle(Vector2.ZERO, 3.2, Color(1.0, 0.32, 0.78))


class HoshinoMothershipNode extends Node2D:
	const TEX_MOTHERSHIP := preload("res://assets/sprites/hoshino/mothership_wingman.png")
	const MOTHERSHIP_SCALE: float = 0.165 # ~87x61 px，匹配角色比例并与战术浮游炮协调
	const CANNON_MUZZLE_LOCAL := Vector2(21.0, 23.0) # 机腹脉冲炮口相对中心偏移 (127.0, 139.5) * 0.165

	var host_player: CharacterBody2D = null
	var _t: float = 0.0
	var _spawn_cd: float = 2.4
	var _muzzle_flash_t: float = 0.0
	var _sp: Sprite2D = null

	func _ready() -> void:
		z_index = 15
		_sp = Sprite2D.new()
		_sp.texture = TEX_MOTHERSHIP
		_sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_sp.scale = Vector2(MOTHERSHIP_SCALE, MOTHERSHIP_SCALE)
		add_child(_sp)

	func _process(delta: float) -> void:
		if not is_instance_valid(host_player):
			return
		var active: bool = str(host_player.get("char_id")) == "hoshino" and SaveManager.has_chip("hoshino_mothership_swarm")
		if visible != active:
			visible = active
		if not active:
			return
		_t += delta * 2.8
		if _muzzle_flash_t > 0.0:
			_muzzle_flash_t = maxf(0.0, _muzzle_flash_t - delta)
		var f: float = float(host_player.get("facing"))
		if f == 0.0:
			f = 1.0
		position = Vector2(-f * 90.0, -150.0 + sin(_t) * 6.5)
		if is_instance_valid(_sp):
			_sp.flip_h = f < 0.0
			_sp.rotation = f * sin(_t * 0.85) * 0.045
		_spawn_cd -= delta
		if _spawn_cd <= 0.0:
			var canvas := VfxManager.get_canvas()
			if canvas != null and not get_tree().get_nodes_in_group("enemies").is_empty():
				_spawn_cd = 3.2
				var muz := global_position + Vector2(f * CANNON_MUZZLE_LOCAL.x, CANNON_MUZZLE_LOCAL.y)
				var seeker := HoshinoMiniSeekerDrone.new()
				seeker.global_position = muz
				seeker.damage = int(68.0 * SaveManager.get_damage_multiplier() * (1.30 if SaveManager.has_archetype_synergy("蜂群召唤") else 1.0))
				seeker.owner_player = host_player
				canvas.add_child(seeker)
				_muzzle_flash_t = 0.16
				VfxManager.spawn_sparks(muz, Color(0.24, 0.94, 1.0), 6, 0.75)
			else:
				_spawn_cd = 0.4
		queue_redraw()

	func _draw() -> void:
		if _muzzle_flash_t > 0.0 and is_instance_valid(host_player):
			var f: float = float(host_player.get("facing"))
			if f == 0.0:
				f = 1.0
			var m_local := Vector2(f * CANNON_MUZZLE_LOCAL.x, CANNON_MUZZLE_LOCAL.y)
			var u := _muzzle_flash_t / 0.16
			draw_circle(m_local, 9.0 * u, Color(0.16, 0.94, 1.0, 0.65 * u))
			draw_circle(m_local, 4.2 * u, Color(1.0, 0.98, 1.0, 0.95 * u))


class HoshinoAcidCloudVfx extends Node2D:
	var spread_stacks: int = 2
	var damage: int = 16
	var owner_player: Node2D = null
	var _t: float = 0.0
	var _tick_cd: float = 0.05
	const LIFE: float = 2.8

	func _ready() -> void:
		z_index = 26

	func _process(delta: float) -> void:
		_t += delta
		if _t >= LIFE:
			queue_free()
			return
		_tick_cd -= delta
		if _tick_cd <= 0.0:
			_tick_cd = 0.45
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e is Node2D and e.has_method("take_damage") and e.get("is_dead_ragdoll") != true:
					if ((e as Node2D).global_position + Vector2(0.0, -40.0)).distance_to(global_position) <= 135.0:
						if e.has_method("apply_acid"):
							e.call("apply_acid", maxi(1, spread_stacks / 2))
						var acid_dmg := int(float(damage) * (1.20 if SaveManager.has_archetype_synergy("弹幕爆破") else 1.0))
						e.take_damage(acid_dmg, Vector2.ZERO, false, 0.0, 4.0, true, global_position.x)
		queue_redraw()

	func _draw() -> void:
		var a: float = clampf((LIFE - _t) / 0.6, 0.0, 1.0)
		draw_circle(Vector2.ZERO, 96.0, Color(0.36, 0.95, 0.18, 0.18 * a))
		draw_circle(Vector2(-30.0, -10.0), 52.0, Color(0.56, 0.22, 0.92, 0.14 * a))
		draw_arc(Vector2.ZERO, 96.0, 0.0, TAU, 24, Color(0.46, 1.0, 0.24, 0.55 * a), 2.2, true)


class HoshinoOrbitalStrikeNode extends Node2D:
	var tracked_boss: Node2D = null
	var damage: int = 195
	var owner_player: Node2D = null
	var _t: float = 0.0
	var _fired: bool = false
	const DELAY: float = 2.0
	const BEAM_DUR: float = 0.65

	func _ready() -> void:
		z_index = 46
		AudioSynth.play_sfx("ui_hover", 0.75, 0.88, -3.0)

	func _process(delta: float) -> void:
		_t += delta
		if is_instance_valid(tracked_boss) and tracked_boss.get("is_dead_ragdoll") != true:
			global_position = Vector2(tracked_boss.global_position.x, tracked_boss.global_position.y)
		if not _fired and _t >= DELAY:
			_fired = true
			AudioSynth.play_sfx("emp_blast", 0.72, 0.84, 0.0)
			GameManager.request_shake(18.0, 0.36)
			VfxManager.spawn_pixelfx("emp_nova", global_position + Vector2(0.0, -40.0), 2.9, false, 0.0, Color(0.42, 0.92, 1.65, 1.0))
			for e in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
				if is_instance_valid(e) and e is Node2D and e.has_method("take_damage"):
					if absf((e as Node2D).global_position.x - global_position.x) <= 135.0:
						e.take_damage(damage, Vector2(0.0, -280.0), true, 0.35, 120.0, true, global_position.x)
		if _t >= DELAY + BEAM_DUR:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if not _fired:
			var u: float = _t / DELAY
			var r: float = lerpf(110.0, 28.0, u)
			draw_arc(Vector2(0.0, -4.0), r, 0.0, TAU, 24, Color(1.0, 0.24, 0.68, 0.88), 2.6, true)
			# 双层旋转卫星锁定准星
			var rot_s := _t * 3.8
			for k in range(4):
				var sa := rot_s + float(k) * (PI * 0.5)
				draw_arc(Vector2(0.0, -4.0), r * 0.68, sa, sa + 0.55, 8, Color(0.24, 0.96, 1.0, 0.92), 2.2, true)
			draw_line(Vector2(0.0, -680.0), Vector2(0.0, -4.0), Color(0.24, 0.94, 1.0, 0.28 + 0.48 * u), 2.0 + 4.5 * u, true)
			draw_circle(Vector2(0.0, -4.0), 8.5, Color(1.0, 0.28, 0.68, 0.95))
		else:
			var a: float = clampf(1.0 - (_t - DELAY) / BEAM_DUR, 0.0, 1.0)
			draw_rect(Rect2(-98.0 * a, -760.0, 196.0 * a, 770.0), Color(0.18, 0.82, 1.0, 0.46 * a), true)
			draw_rect(Rect2(-48.0 * a, -760.0, 96.0 * a, 770.0), Color(0.92, 0.32, 1.0, 0.70 * a), true)
			draw_rect(Rect2(-20.0 * a, -760.0, 40.0 * a, 770.0), Color(1.4, 1.4, 1.5, 0.98 * a), true)
			# 地面青品红双色冲击扩散环
			var ring_r := lerpf(42.0, 168.0, 1.0 - a)
			draw_arc(Vector2(0.0, -4.0), ring_r, 0.0, TAU, 28, Color(0.24, 0.96, 1.0, 0.90 * a), 4.0 * a, true)
			draw_arc(Vector2(0.0, -4.0), ring_r * 0.72, 0.0, TAU, 24, Color(1.0, 0.30, 0.78, 0.85 * a), 3.0 * a, true)
