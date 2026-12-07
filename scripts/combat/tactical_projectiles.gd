extends Node2D
class_name TacticalProjectiles
## 星野 E 键战技「EMP脉冲黏性雷」与 芯片质变「残像脉冲雷阵」全像素特效实体

static func spawn_emp_grenade(parent: Node2D, start_pos: Vector2, throw_vel: Vector2, base_dmg: int, floor_y: float = 620.0, owner_p: Node2D = null) -> void:
	var g := EmpGrenadeNode.new()
	g.global_position = start_pos
	g.vel = throw_vel
	g.damage = base_dmg
	g.floor_limit = floor_y
	g.owner_player = owner_p
	parent.add_child(g)

static func spawn_phantom_echo_mine(parent: Node2D, world_pos: Vector2, base_dmg: int, owner_p: Node2D = null) -> void:
	var m := PhantomEchoMine.new()
	m.global_position = world_pos
	m.damage = base_dmg
	m.owner_player = owner_p
	parent.add_child(m)


class EmpGrenadeNode extends Node2D:
	var vel: Vector2 = Vector2.ZERO
	var damage: int = 72
	var floor_limit: float = 620.0
	var owner_player: Node2D = null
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
		for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
			if is_instance_valid(node) and node is Node2D and node.has_method("take_damage"):
				var epos: Vector2 = (node as Node2D).global_position + Vector2(0, -45)
				if epos.distance_to(global_position) <= 195.0:
					# 165 点巨额破盾体势伤害 —— 机械护盾一发直接瘫痪!
					node.take_damage(damage, Vector2(0, -160), true, 0.35, 165.0, true, global_position.x)
					if not node.is_in_group("destructibles"):
						hit_enemy = true
		if hit_enemy and is_instance_valid(owner_player):
			if owner_player.has_method("add_energy"):
				owner_player.call("add_energy", 14.0)
			if SaveManager.has_chip("plasma_leech") and owner_player.has_method("apply_leech_heal"):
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
