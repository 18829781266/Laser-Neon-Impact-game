extends Node2D
class_name TacticalProjectiles
## 星野 E 键战技「EMP脉冲黏性雷」与 芯片质变「残像脉冲雷阵」全像素特效实体

static func spawn_emp_grenade(parent: Node2D, start_pos: Vector2, throw_vel: Vector2, base_dmg: int, floor_y: float = 620.0, owner_p: Node2D = null, spawn_field: bool = false) -> void:
	var g := EmpGrenadeNode.new()
	g.global_position = start_pos
	g.vel = throw_vel
	g.damage = base_dmg
	g.floor_limit = floor_y
	g.owner_player = owner_p
	g.spawn_shock_field = spawn_field
	parent.add_child(g)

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
	var vel: Vector2 = Vector2.ZERO
	var damage: int = 72
	var floor_limit: float = 620.0
	var owner_player: Node2D = null
	var spawn_shock_field: bool = false
	var _fuse: float = 0.52
	var _exploded: bool = false

	func _ready() -> void:
		z_index = 42
		# 飞行态像素高能EMP核心球 (scifi/energy-core)
		VfxManager.attach_looping_pixelfx(self, "proj_emp_orb", 0.92, Color(1.25, 1.4, 1.55, 1.0))

	func _process(delta: float) -> void:
		if _exploded:
			return

		_fuse -= delta
		vel.y += 980.0 * delta
		global_position += vel * delta
		rotation += 10.0 * delta

		# 触碰地面或靠近敌人立即引爆巨型EMP故障扫描穹顶!
		var hit_enemy := false
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and e is Node2D:
				if (e as Node2D).global_position.distance_to(global_position) < 62.0:
					hit_enemy = true
					break

		if global_position.y >= floor_limit - 8.0 or hit_enemy or _fuse <= 0.0:
			_detonate_emp()

	func _detonate_emp() -> void:
		_exploded = true
		AudioSynth.play_sfx("emp_blast", 0.92, 1.05, -1.0)
		GameManager.request_shake(11.5, 0.24)
		# 瞬发 scifi/emp-blast 像素故障扫描穹顶 + 电浆超新星冲击波!
		VfxManager.spawn_pixelfx("skill_emp_dome", global_position + Vector2(0, 12), 2.85, false, 0.0, Color(1.3, 1.35, 1.5, 1.0), 46)
		VfxManager.spawn_pixelfx("emp_nova", global_position, 2.65, false, 0.0, Color(1.25, 1.3, 1.45, 1.0), 45)
		VfxManager.spawn_sparks(global_position, VfxManager.COLOR_TECH_CYAN, 20, 1.35)

		var hit_enemy: bool = false
		# 1. 瞬发引爆立即触发半径 215px 内所有 黄●[反] 弹丸与 Boss 俯冲弹反，并击碎 B05 见切架势!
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
					# 165 点巨额破盾体势伤害 —— 机械护盾一发直接瘫痪!
					node.take_damage(damage, Vector2(0, -160), true, 0.35, 165.0, true, global_position.x)
					if not node.is_in_group("destructibles"):
						hit_enemy = true
		# 2. 挂载 0.45s 驻留气浪弹反场 (消除手机触屏星野抛雷弹反的飞行延迟误差!)
		if get_parent() != null:
			var field := EmpParryLingeringField.new()
			field.global_position = global_position
			field.owner_player = owner_player
			get_parent().add_child(field)
			if spawn_shock_field:
				var sf := HoshinoEmpShockField.new()
				sf.global_position = Vector2(global_position.x, floor_limit)
				sf.tick_damage = maxi(14, int(float(damage) * 0.24))
				sf.owner_player = owner_player
				get_parent().add_child(sf)
		if hit_enemy and is_instance_valid(owner_player):
			if owner_player.has_method("add_energy"):
				owner_player.call("add_energy", 14.0)
			if SaveManager.has_chip("hoshino_nano_barrier") and owner_player.has_method("apply_leech_heal"):
				owner_player.call("apply_leech_heal", 5.0)
		queue_free()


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
	var facing_dir: float = 1.0
	var damage: int = 38
	var launch_angle: float = -0.55
	var owner_player: Node2D = null
	var _vel: Vector2 = Vector2.ZERO
	var _target: Node2D = null
	var _t: float = 0.0
	var _exploded: bool = false

	func _ready() -> void:
		z_index = 42
		_vel = Vector2(facing_dir * 320.0, -340.0).rotated(launch_angle)
		rotation = _vel.angle()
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
		VfxManager.spawn_pixelfx("hit_spark", global_position, 2.1)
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
		draw_rect(Rect2(-12.0, -2.5, 16.0, 5.0), Color(0.22, 0.92, 1.0), true)
		draw_colored_polygon(PackedVector2Array([Vector2(4.0, -3.5), Vector2(12.0, 0.0), Vector2(4.0, 3.5)]), Color(1.0, 0.42, 0.72))
		draw_circle(Vector2(-13.0, 0.0), 4.0, Color(1.0, 0.84, 0.28, 0.85))


class HoshinoOrbitDroneNode extends Node2D:
	var host_player: CharacterBody2D = null
	var _t: float = 0.0
	var _shoot_cd: float = 0.45

	func _process(delta: float) -> void:
		if not is_instance_valid(host_player):
			return
		var active: bool = str(host_player.get("char_id")) == "hoshino" and SaveManager.has_chip("hoshino_orbit_drone")
		if visible != active:
			visible = active
		if not active:
			return
		_t += delta * 4.5
		var f: float = float(host_player.get("facing"))
		position = Vector2(-f * 38.0, -96.0 + sin(_t) * 8.0)

		_shoot_cd -= delta
		if _shoot_cd <= 0.0:
			var canvas := VfxManager.get_canvas()
			# 优先自动点破附近黄●可弹反光球，其次点射最近敌人!
			var target_p := Vector2.ZERO
			var found := false
			for orb in get_tree().get_nodes_in_group("parryables"):
				if is_instance_valid(orb) and orb is Node2D and orb.has_method("trigger_parry"):
					if (orb as Node2D).global_position.distance_to(global_position) <= 440.0:
						orb.call("trigger_parry", host_player)
						VfxManager.spawn_sparks((orb as Node2D).global_position, Color(0.18, 0.96, 1.0), 8, 0.9)
						_shoot_cd = 0.42
						found = true
						break
			if not found:
				var best_d := 640.0
				var best_e: Node2D = null
				for e in get_tree().get_nodes_in_group("enemies"):
					if is_instance_valid(e) and e is Node2D and e.get("is_dead_ragdoll") != true:
						var d := (e as Node2D).global_position.distance_to(global_position)
						if d < best_d:
							best_d = d
							best_e = e as Node2D
				if best_e != null and canvas != null:
					target_p = best_e.global_position + Vector2(0.0, -45.0)
					var b := PulseBullet.new()
					b.global_position = global_position
					b.direction = (target_p - global_position).normalized()
					b.speed = 1120.0
					b.damage = int(19.0 * SaveManager.get_damage_multiplier())
					b.stance_damage = 11.0
					b.bypass_shield = true
					b.owner_player = host_player
					canvas.add_child(b)
					AudioSynth.play_sfx("rifle_shot", 1.32, 1.44, -12.0)
					_shoot_cd = 0.62
				else:
					_shoot_cd = 0.25
		queue_redraw()

	func _draw() -> void:
		var poly := PackedVector2Array([Vector2(-12.0, 0.0), Vector2(-4.0, -9.0), Vector2(10.0, -6.0), Vector2(14.0, 0.0), Vector2(10.0, 6.0), Vector2(-4.0, 9.0)])
		draw_colored_polygon(poly, Color(0.08, 0.14, 0.26, 0.96))
		draw_polyline(CyberUiTheme.close_poly(poly), Color(0.08, 0.96, 1.0), 1.8, true)
		draw_circle(Vector2(2.0, 0.0), 4.0, Color(0.24, 0.98, 1.0))
		draw_circle(Vector2(2.0, 0.0), 1.8, Color.WHITE)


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
