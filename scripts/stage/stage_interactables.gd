extends Node2D
class_name StageInteractables
## 《合金弹头》×《超合金冲击》场景交互与可破坏机关集合：
## 1. 霓虹军火补给箱 (SupplyCrate -> 掉落 [E]/[R]/[S] 过载武装模块)
## 2. 被困赛博技师 POW (CaptiveTech -> 击破枷锁解救获得芯片 + 护盾扩容 + 过载武装)
## 3. 不稳定等离子爆炸桶 (ExplosiveBarrel -> 大范围火焰连环爆炸)
## 4. 高压 EMP 配电箱 (EmpJunctionBox -> 全屏附近机械护盾瞬间瘫痪)
## 5. 工业加速传送带 (ConveyorPlatform -> 动态霓虹履带推力)

const TEX_CRATE := preload("res://assets/sprites/props/supply_crate.png")
const TEX_BARREL := preload("res://assets/sprites/props/explosive_barrel.png")
const TEX_EMP_BOX := preload("res://assets/sprites/props/emp_box.png")
const TEX_POW := preload("res://assets/sprites/props/captive_tech.png")
const TEX_GIRDER := preload("res://assets/env/tile_girder.png")
const TEX_PLATFORM := preload("res://assets/env/platform_slab.png")
const TEX_AMMO_PICKUPS := preload("res://assets/sprites/vfx/ammo_pickups_strip.png")

## 按当前出战角色映射实际生效的过载武装代号（雷恩禁用枪械代号，统一映射为 [F] 烈焰斩魄 或 [B] 裂空剑波）
static func resolve_effective_ammo_mode(raw_mode: String) -> String:
	if GameManager.selected_char == "ryan":
		return "F" if raw_mode == "R" else "B"
	return raw_mode

## 返回过载弹药/剑波模式对应的霓虹主题发光色
static func get_ammo_mode_color(eff_mode: String) -> Color:
	match eff_mode:
		"R":
			return Color(1.0, 0.54, 0.12)
		"S":
			return Color(1.0, 0.18, 0.54)
		"E":
			return Color(0.06, 0.94, 1.0)
		"B":
			return Color(1.0, 0.16, 0.42)
		"F":
			return Color(1.0, 0.65, 0.14)
		_:
			return Color(1.0, 0.54, 0.12)

## 返回统一 5 槽八角弹药图集 (ammo_pickups_strip.png: R/S/E/B/F) 对应的 128x128 裁剪区域
static func get_ammo_badge_region(eff_mode: String) -> Rect2:
	var idx: int = 0
	match eff_mode:
		"R":
			idx = 0
		"S":
			idx = 1
		"E":
			idx = 2
		"B":
			idx = 3
		"F":
			idx = 4
		_:
			idx = 1
	return Rect2(float(idx) * 128.0, 0.0, 128.0, 128.0)

## 绘制统一的八角全息弹药/过载徽章（外圈柔光背板 + 128x128 高清贴图 + 可选环绕青金星火微粒）
static func draw_ammo_pickup_badge(
	item: CanvasItem,
	center: Vector2,
	eff_mode: String,
	draw_size: float,
	t: float,
	alpha: float = 1.0,
	with_sparks: bool = true
) -> void:
	var col := get_ammo_mode_color(eff_mode)
	var pulse := 0.5 + 0.5 * sin(t * 6.2)
	var half := draw_size * 0.5

	# 匹配八角霓虹装甲框的双层全息柔光背衬
	item.draw_circle(center, half * (0.98 + 0.12 * pulse), Color(col.r, col.g, col.b, (0.13 + 0.08 * pulse) * alpha))
	item.draw_circle(center, half * 0.68, Color(col.r, col.g, col.b, (0.10 + 0.06 * pulse) * alpha))

	# 从 5 模式图集裁切并绘制统一 R/S/E/B/F 八角金属霓虹徽章贴图
	item.draw_texture_rect_region(
		TEX_AMMO_PICKUPS,
		Rect2(center - Vector2(half, half), Vector2(draw_size, draw_size)),
		get_ammo_badge_region(eff_mode),
		Color(1.0, 1.0, 1.0, alpha)
	)

	# 环绕全息徽章四角的轻盈青/金漂浮星火粒子
	if with_sparks:
		for i in range(6):
			var phase := t * 2.1 + float(i) * 1.0472
			var orbit_r := half * (0.92 + 0.14 * sin(phase * 1.6))
			var sp_pos := center + Vector2(cos(phase) * orbit_r, sin(phase * 1.3) * orbit_r - absf(sin(phase)) * 3.0)
			var sp_col := Color(0.08, 0.96, 1.0, 0.85 * alpha) if (i % 3 == 0) else Color(col.r, clampf(col.g + 0.25, 0.0, 1.0), 0.35, 0.85 * alpha)
			item.draw_circle(sp_pos, 1.4 + 0.6 * sin(t * 8.0 + float(i)), sp_col)


# =========================================================================
# 掉落物：自适应过载武装悬浮模块 (全系升级为 R/RKT 风格八角霓虹装甲全息徽章)
# =========================================================================
class OverdrivePickup extends Area2D:
	var mode: String = "S" # "E" | "R" | "S"
	var charges: int = 36
	var _t: float = 0.0
	var _base_y: float = 0.0
	var _has_base_y: bool = false

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 1 # Player layer
		z_index = 28
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_base_y = position.y
		_has_base_y = true
		var cs := CollisionShape2D.new()
		var c := CircleShape2D.new()
		c.radius = 34.0
		cs.shape = c
		add_child(cs)
		body_entered.connect(_on_body_entered)

	func _process(delta: float) -> void:
		_t += delta
		if not _has_base_y:
			_base_y = position.y
			_has_base_y = true
		position.y = _base_y + sin(_t * 4.2) * 4.5
		queue_redraw()

	func _on_body_entered(body: Node) -> void:
		if body is PlayerController:
			(body as PlayerController).grant_overdrive(mode, charges)
			(body as PlayerController).apply_leech_heal(18.0)
			GameManager.award_run_chips(8)
			VfxManager.spawn_pixelfx("pickup_star", global_position + Vector2(0, 26), 2.4)
			VfxManager.spawn_sparks(global_position, StageInteractables.get_ammo_mode_color(StageInteractables.resolve_effective_ammo_mode(mode)), 14, 1.1)
			queue_free()

	func _draw() -> void:
		var eff_mode: String = StageInteractables.resolve_effective_ammo_mode(mode)
		StageInteractables.draw_ammo_pickup_badge(self, Vector2.ZERO, eff_mode, 84.0, _t, 1.0, true)


# =========================================================================
# 掉落物：翠绿霓虹加血包 (击败小怪概率掉落，落地回弹悬浮，拾取恢复部分血量)
# =========================================================================
class HealthPackPickup extends Area2D:
	const HEAL_RATIO: float = 0.28
	const MIN_HEAL_HP: float = 24.0
	const MAX_LIFE: float = 18.0

	var heal_override: float = 0.0
	var _t: float = 0.0
	var _vel_y: float = -185.0
	var _landed: bool = false
	var _landing_y: float = 594.0

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 1 # Player layer
		z_index = 29
		var cs := CollisionShape2D.new()
		var c := CircleShape2D.new()
		c.radius = 32.0
		cs.shape = c
		add_child(cs)
		var hit_y := maxf(global_position.y + 28.0, 620.0) if global_position.y < 620.0 else global_position.y
		var space := get_world_2d().direct_space_state
		if space != null:
			var q := PhysicsRayQueryParameters2D.create(global_position + Vector2(0.0, -10.0), Vector2(global_position.x, 650.0), 8)
			q.collide_with_bodies = true
			q.collide_with_areas = false
			var hit := space.intersect_ray(q)
			if not hit.is_empty() and (hit["normal"] as Vector2).y < -0.5:
				hit_y = (hit["position"] as Vector2).y
		_landing_y = hit_y - 26.0
		body_entered.connect(_on_body_entered)

	func _process(delta: float) -> void:
		_t += delta
		if _t >= MAX_LIFE:
			queue_free()
			return
		if not _landed:
			_vel_y += 980.0 * delta
			global_position.y += _vel_y * delta
			if _vel_y > 0.0 and global_position.y >= _landing_y:
				global_position.y = _landing_y
				_landed = true
		queue_redraw()

	func apply_to_player(p: PlayerController) -> float:
		if p == null or p.hp <= 0.0:
			return 0.0
		var before_hp := p.hp
		var amt := heal_override if heal_override > 0.0 else maxf(MIN_HEAL_HP, roundf(p.max_hp * HEAL_RATIO))
		if p.hp < p.max_hp - 0.01:
			p.hp = minf(p.max_hp, p.hp + amt)
		else:
			p.shield = minf(p.max_shield, p.shield + 10.0)
		var actual_popup := int(roundf(maxf(10.0, (p.hp - before_hp) if p.hp > before_hp else 10.0)))
		GameManager.hp_changed.emit(p.hp, p.max_hp, p.shield, p.max_shield)
		AudioSynth.play_sfx("powerup", 1.12, 1.22, -2.5)
		VfxManager.spawn_pixelfx("fx_leech_heal", p.global_position, 1.75)
		VfxManager.spawn_pixelfx("pickup_star", global_position, 2.0)
		VfxManager.spawn_sparks(global_position, Color(0.18, 1.0, 0.54), 12, 1.05)
		VfxManager.spawn_damage_number(p.global_position + Vector2(0.0, -76.0), actual_popup, false, Color(0.22, 1.0, 0.56))
		queue_free()
		return p.hp - before_hp

	func _on_body_entered(body: Node) -> void:
		if body is PlayerController:
			apply_to_player(body as PlayerController)

	func _draw() -> void:
		var bob := sin(_t * 4.6) * 4.0 if _landed else 0.0
		var c := Vector2(0.0, bob)
		var alpha := 0.35 if (_t > MAX_LIFE - 3.0 and fmod(_t * 9.0, 1.0) > 0.55) else 1.0
		var col := Color(0.18, 1.0, 0.56, alpha)
		draw_circle(c, 26.0, Color(0.10, 0.96, 0.48, 0.14 * alpha))
		draw_circle(c, 18.0, Color(0.18, 1.0, 0.58, 0.22 * alpha))
		# 顶部提手与倒角装甲盒体
		draw_rect(Rect2(c.x - 8.0, c.y - 19.0, 16.0, 6.0), Color(0.06, 0.16, 0.12, alpha), true)
		draw_rect(Rect2(c.x - 8.0, c.y - 19.0, 16.0, 6.0), col, false, 1.8)
		var body_poly := CyberUiTheme.make_chamfer_rect(Rect2(c.x - 18.0, c.y - 14.0, 36.0, 28.0), 5.0, 5.0, 5.0, 5.0)
		draw_colored_polygon(body_poly, Color(0.04, 0.12, 0.10, 0.95 * alpha))
		draw_polyline(CyberUiTheme.close_poly(body_poly), col, 2.2, true)
		# 中央高对比翠绿/炽白十字
		draw_rect(Rect2(c.x - 9.0, c.y - 3.5, 18.0, 7.0), Color(0.18, 1.0, 0.56, 0.92 * alpha), true)
		draw_rect(Rect2(c.x - 3.5, c.y - 9.0, 7.0, 18.0), Color(0.18, 1.0, 0.56, 0.92 * alpha), true)
		draw_rect(Rect2(c.x - 7.5, c.y - 2.0, 15.0, 4.0), Color(0.92, 1.0, 0.96, alpha), true)
		draw_rect(Rect2(c.x - 2.0, c.y - 7.5, 4.0, 15.0), Color(0.92, 1.0, 0.96, alpha), true)
		# 4 颗环绕翠绿微粒
		for i in range(4):
			var ang := _t * 2.8 + float(i) * (TAU / 4.0)
			var sp := c + Vector2(cos(ang) * 24.0, sin(ang) * 18.0)
			draw_circle(sp, 1.8, Color(0.32, 1.0, 0.78, 0.85 * alpha))


# =========================================================================
# 1. 可破坏霓虹军火补给箱
# =========================================================================
class SupplyCrate extends Area2D:
	var hp: int = 28
	var drop_mode: String = "S"
	var _sp: Sprite2D
	var _flash: float = 0.0
	var _t: float = 0.0

	func _ready() -> void:
		collision_layer = 16
		collision_mask = 0
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_to_group("destructibles")
		var cs := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(76, 76)
		cs.shape = r
		cs.position = Vector2(0, -38)
		add_child(cs)

		_sp = Sprite2D.new()
		_sp.texture = TEX_CRATE
		_sp.position = Vector2(0, -39)
		_sp.scale = Vector2(0.92, 0.92)
		_sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(_sp)

	func _process(delta: float) -> void:
		_t += delta
		if _flash > 0.0:
			_flash -= delta
			_sp.modulate = Color(3.5, 3.5, 3.5, 1.0) if _flash > 0.0 else Color.WHITE
		queue_redraw()

	func _draw() -> void:
		# 还原原画补给箱中心青色发光核与顶部粉红灯条的环境辉光
		draw_circle(Vector2(0.0, -37.0), 34.0, Color(0.0, 0.94, 1.0, 0.14))
		draw_rect(Rect2(-34.0, -78.0, 68.0, 6.0), Color(1.0, 0.22, 0.68, 0.22), true)
		# 在补给箱上方投影与掉落物一致的八角全息弹药徽章预览 (R / S / E / B / F)
		var eff_mode: String = StageInteractables.resolve_effective_ammo_mode(drop_mode)
		var holo_col := StageInteractables.get_ammo_mode_color(eff_mode)
		var holo_center := Vector2(0.0, -106.0 + sin(_t * 4.0) * 3.0)
		draw_colored_polygon(
			PackedVector2Array([Vector2(-18.0, -76.0), Vector2(18.0, -76.0), Vector2(28.0, holo_center.y + 18.0), Vector2(-28.0, holo_center.y + 18.0)]),
			Color(holo_col.r, holo_col.g, holo_col.b, 0.08)
		)
		StageInteractables.draw_ammo_pickup_badge(self, holo_center, eff_mode, 50.0, _t, 0.90, false)

	func take_damage(amount: int, _k: Vector2 = Vector2.ZERO, _c: bool = false, _s: float = 0.0, _sd: float = 0.0, _b: bool = false, _sx: float = 0.0) -> void:
		if hp <= 0:
			return
		hp -= amount
		_flash = 0.06
		if hp <= 0:
			VfxManager.spawn_sparks(global_position + Vector2(0, -40), VfxManager.COLOR_TECH_CYAN, 18, 1.1, true)
			AudioSynth.play_sfx("explode", 1.15, 1.3, -5.0)
			var pickup := OverdrivePickup.new()
			pickup.mode = drop_mode
			pickup.charges = 38 if drop_mode == "S" else (30 if drop_mode == "E" else 16)
			pickup.global_position = global_position + Vector2(0, -48)
			get_parent().call_deferred("add_child", pickup)
			queue_free()


# =========================================================================
# 2. 被困赛博技师 (赛博版《合金弹头》POW 解救系统!)
# =========================================================================
class CaptiveTech extends Area2D:
	var cuffs_hp: int = 18
	var drop_mode: String = "E"
	var rescued: bool = false
	var _sp: Sprite2D
	var _t: float = 0.0

	func _ready() -> void:
		collision_layer = 16
		collision_mask = 1
		add_to_group("destructibles")
		var cs := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(72, 108)
		cs.shape = r
		cs.position = Vector2(0, -54)
		add_child(cs)

		_sp = Sprite2D.new()
		_sp.texture = TEX_POW
		_sp.position = Vector2(0, -60)
		_sp.scale = Vector2(0.92, 0.92)
		_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_sp)

	func _process(delta: float) -> void:
		_t += delta
		if not rescued:
			_sp.position.y = -60.0 + sin(_t * 6.0) * 2.5
		queue_redraw()

	func take_damage(amount: int, _k: Vector2 = Vector2.ZERO, _c: bool = false, _s: float = 0.0, _sd: float = 0.0, _b: bool = false, _sx: float = 0.0) -> void:
		if rescued:
			return
		cuffs_hp -= amount
		if cuffs_hp <= 0:
			_rescue()

	func _rescue() -> void:
		rescued = true
		collision_layer = 0
		remove_from_group("destructibles")
		GameManager.rescued_count += 1
		GameManager.award_run_chips(25)
		AudioSynth.play_sfx("powerup", 1.05, 1.15, -2.0)
		VfxManager.spawn_pixelfx("pickup_star", global_position, 2.7)
		VfxManager.spawn_sparks(global_position + Vector2(0, -55), VfxManager.COLOR_TECH_CYAN, 16, 1.1)

		var pickup := OverdrivePickup.new()
		pickup.mode = drop_mode
		pickup.charges = 34 if drop_mode != "R" else 18
		pickup.global_position = global_position + Vector2(28, -48)
		get_parent().call_deferred("add_child", pickup)

		var tw := create_tween()
		tw.tween_property(_sp, "position:y", -115.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(_sp, "modulate:a", 0.0, 0.35)
		tw.tween_callback(queue_free)

	func _draw() -> void:
		var f_ui := CyberUiTheme.get_ui_font()
		if not rescued:
			var r := Rect2(-48.0, -142.0, 96.0, 22.0)
			var poly := CyberUiTheme.make_chamfer_rect(r, 5.0, 5.0, 5.0, 5.0)
			CyberUiTheme.draw_cyber_poly(self, poly, Color(0.03, 0.06, 0.15, 0.90), CyberUiTheme.COL_CYAN, 0.18, 1.4)
			CyberUiTheme.draw_outlined_string(self, f_ui, Vector2(-48.0, -126.5), "SOS! 击破枷锁", HORIZONTAL_ALIGNMENT_CENTER, 96.0, 11, CyberUiTheme.COL_CYAN, CyberUiTheme.COL_OUTLINE, 2)
		else:
			CyberUiTheme.draw_outlined_string(self, f_ui, Vector2(-60.0, -134.0), "THANK YOU! +25◆", HORIZONTAL_ALIGNMENT_CENTER, 120.0, 14, Color(1.0, 0.92, 0.25), CyberUiTheme.COL_OUTLINE, 3)


# =========================================================================
# 3. 不稳定等离子爆炸桶 & 4. 高压 EMP 配电箱
# =========================================================================
class HazardProp extends Area2D:
	var is_emp: bool = false
	var hp: int = 24
	var _exploded: bool = false
	var _sp: Sprite2D

	func _ready() -> void:
		collision_layer = 16
		collision_mask = 0
		add_to_group("destructibles")
		var cs := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(68, 98)
		cs.shape = r
		cs.position = Vector2(0, -49)
		add_child(cs)

		_sp = Sprite2D.new()
		_sp.texture = TEX_EMP_BOX if is_emp else TEX_BARREL
		_sp.position = Vector2(0, -52)
		_sp.scale = Vector2(0.9, 0.9)
		_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_sp)

	func take_damage(amount: int, _k: Vector2 = Vector2.ZERO, _c: bool = false, _s: float = 0.0, _sd: float = 0.0, _b: bool = false, _sx: float = 0.0) -> void:
		if _exploded:
			return
		hp -= amount
		_sp.modulate = Color(3.8, 3.8, 3.8, 1.0)
		if hp <= 0:
			_detonate()

	func _detonate() -> void:
		_exploded = true
		collision_layer = 0
		remove_from_group("destructibles")
		var center := global_position + Vector2(0, -48)
		var radius := 265.0 if is_emp else 235.0
		var col := VfxManager.COLOR_TECH_CYAN if is_emp else Color(1.0, 0.32, 0.18)

		VfxManager.spawn_pixelfx("emp_nova" if is_emp else "barrel_boom", global_position if not is_emp else center, 3.1 if is_emp else 2.8)
		VfxManager.spawn_sparks(center, col, 24, 1.55, true)
		AudioSynth.play_sfx("emp_blast" if is_emp else "explode", 0.85, 1.0, 0.0)
		GameManager.request_shake(15.0, 0.26)

		# 对半径内所有敌机造成巨额爆破/感电破盾伤害 (支持引爆相邻油桶!)
		for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
			if is_instance_valid(node) and node != self and node is Node2D and node.has_method("take_damage"):
				var npos: Vector2 = (node as Node2D).global_position + Vector2(0, -48)
				if npos.distance_to(center) <= radius:
					var push := (npos - center).normalized() * 440.0 + Vector2(0, -220)
					var dmg := 95 if is_emp else 155
					var s_dmg := 190.0 if is_emp else 110.0
					node.call_deferred("take_damage", dmg, push, true, 0.38, s_dmg, true, center.x)
		queue_free()


# =========================================================================
# 5. 工业加速传送带平台 (Zone 2 上层高架核心机关)
# =========================================================================
class ConveyorPlatform extends StaticBody2D:
	var width: float = 340.0
	var belt_speed: float = 155.0 # 正数向右加速，负数向左阻力
	var player_ref: PlayerController = null
	var _t: float = 0.0

	func _ready() -> void:
		collision_layer = 8
		collision_mask = 0
		var cs := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(width, 26.0)
		cs.shape = rect
		cs.position = Vector2(0, 13.0)
		cs.one_way_collision = true
		add_child(cs)

		var plat_sp := TextureRect.new()
		plat_sp.texture = TEX_PLATFORM
		plat_sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		plat_sp.stretch_mode = TextureRect.STRETCH_SCALE
		plat_sp.position = Vector2(-width * 0.5, -2.0)
		plat_sp.size = Vector2(width, 42.0)
		plat_sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(plat_sp)

	func _physics_process(delta: float) -> void:
		_t += delta
		if is_instance_valid(player_ref) and player_ref.is_on_floor():
			var px := player_ref.global_position.x - global_position.x
			var py := player_ref.global_position.y - global_position.y
			if absf(px) <= width * 0.5 + 14.0 and absf(py) <= 10.0:
				player_ref.conveyor_speed_x = belt_speed
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(-width * 0.5, -3.0, width, 4.0), Color(1.0, 0.78, 0.18, 0.95))
		var dir := signf(belt_speed)
		var scroll := fmod(_t * absf(belt_speed), 36.0) * dir
		var count := int(width / 36.0)
		for i in range(-1, count + 1):
			var cx := -width * 0.5 + float(i) * 36.0 + scroll
			if cx > -width * 0.5 + 8.0 and cx < width * 0.5 - 8.0:
				draw_line(Vector2(cx - 6.0 * dir, 6.0), Vector2(cx, 12.0), Color(0.0, 0.96, 1.0, 0.9), 2.5)
				draw_line(Vector2(cx, 12.0), Vector2(cx - 6.0 * dir, 18.0), Color(0.0, 0.96, 1.0, 0.9), 2.5)


# =========================================================================
# 6. 可充能战术环境克制立柱 (PolarityPillar: "EMP"电桩 / "CRYO"液冷柱 / "POLARITY"极性逆转塔)
# 保障单角色不换人通关 B04(断绿链)/B07(灭熔甲触发热冲击)/B08(破自适应双相位) 永不卡死!
# =========================================================================
class PolarityPillar extends Area2D:
	var pillar_mode: String = "EMP" # "EMP" | "CRYO" | "POLARITY"
	var max_hp: int = 42
	var hp: int = 42
	var recharge_duration: float = 13.5
	var _cooldown: float = 0.0
	var _flash: float = 0.0
	var _t: float = 0.0

	func _ready() -> void:
		collision_layer = 16
		collision_mask = 0
		z_index = 8
		add_to_group("destructibles")
		var cs := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(64.0, 118.0)
		cs.shape = r
		cs.position = Vector2(0.0, -59.0)
		add_child(cs)

	func _process(delta: float) -> void:
		_t += delta
		if _flash > 0.0:
			_flash -= delta
		if _cooldown > 0.0:
			_cooldown -= delta
			if _cooldown <= 0.0:
				hp = max_hp
				collision_layer = 16
				if not is_in_group("destructibles"):
					add_to_group("destructibles")
				AudioSynth.play_sfx("powerup", 1.15, 1.25, -4.5)
		queue_redraw()

	func take_damage(amount: int, _k: Vector2 = Vector2.ZERO, _c: bool = false, _s: float = 0.0, _sd: float = 0.0, _b: bool = false, _sx: float = 0.0) -> void:
		if _cooldown > 0.0:
			return
		hp -= amount
		_flash = 0.08
		if hp <= 0:
			_activate_pillar_pulse()

	func _activate_pillar_pulse() -> void:
		_cooldown = recharge_duration
		collision_layer = 0
		remove_from_group("destructibles")
		var center := global_position + Vector2(0.0, -64.0)
		var col := _get_mode_color()
		VfxManager.spawn_pixelfx("emp_nova", center, 3.2)
		VfxManager.spawn_sparks(center, col, 28, 1.65, true)
		AudioSynth.play_sfx("emp_blast", 0.95, 1.08, 0.5)
		GameManager.request_shake(14.0, 0.24)

		for node in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(node) or not (node is Node2D):
				continue
			if node.has_method("on_polarity_pillar_triggered"):
				node.call("on_polarity_pillar_triggered", pillar_mode)
			elif node is EnemyBase:
				var eb := node as EnemyBase
				if is_instance_valid(eb.shield_link_source):
					eb.shield_link_source = null
				if eb.global_position.distance_to(global_position) <= 440.0:
					if pillar_mode == "CRYO":
						eb.apply_slow(0.45, 3.2)
					eb.take_damage(75, Vector2(0, -180), true, 0.3, 155.0, true, global_position.x)

	func _get_mode_color() -> Color:
		match pillar_mode:
			"CRYO":
				return Color(0.18, 0.96, 1.0)
			"POLARITY":
				return Color(1.0, 0.82, 0.24)
			_:
				return TelegraphBus.COL_GRN

	func _get_mode_title() -> String:
		match pillar_mode:
			"CRYO":
				return "❄ 极性液冷柱"
			"POLARITY":
				return "⚡ 极性逆转塔"
			_:
				return "⚡ EMP断链桩"

	func _draw() -> void:
		var col := Color.WHITE if _flash > 0.0 else _get_mode_color()
		var ready_flag := (_cooldown <= 0.0)
		var alpha := 1.0 if ready_flag else 0.36
		var body_col := Color(0.08, 0.12, 0.22, 0.94)
		# 基座与方尖塔柱体
		draw_rect(Rect2(-24.0, -16.0, 48.0, 16.0), Color(0.14, 0.16, 0.26), true)
		var obelisk := PackedVector2Array([
			Vector2(-18.0, -16.0),
			Vector2(-14.0, -96.0),
			Vector2(0.0, -116.0),
			Vector2(14.0, -96.0),
			Vector2(18.0, -16.0),
		])
		draw_colored_polygon(obelisk, body_col)
		draw_polyline(CyberUiTheme.close_poly(obelisk), Color(col.r, col.g, col.b, alpha), 2.4, true)

		# 柱心浮动晶体核
		var core_y := -66.0 + sin(_t * 5.0) * 4.0
		draw_circle(Vector2(0.0, core_y), 16.0, Color(col.r, col.g, col.b, 0.22 * alpha))
		draw_circle(Vector2(0.0, core_y), 8.5, Color(col.r, col.g, col.b, alpha))
		if ready_flag:
			draw_circle(Vector2(0.0, core_y), 4.0, Color.WHITE)
			var f_ui := CyberUiTheme.get_ui_font()
			CyberUiTheme.draw_outlined_string(self, f_ui, Vector2(-58.0, -126.0), _get_mode_title(), HORIZONTAL_ALIGNMENT_CENTER, 116.0, 12, col.lightened(0.22), TelegraphBus.COL_BG_INK, 2)
		else:
			var u := clampf(1.0 - _cooldown / recharge_duration, 0.0, 1.0)
			draw_arc(Vector2(0.0, core_y), 20.0, -PI * 0.5, -PI * 0.5 + TAU * u, 24, col, 3.0, true)
			var f_num := CyberUiTheme.get_num_font()
			CyberUiTheme.draw_outlined_string(self, f_num, Vector2(-36.0, -124.0), "%.0fs" % ceilf(_cooldown), HORIZONTAL_ALIGNMENT_CENTER, 72.0, 12, Color(0.75, 0.85, 0.95), TelegraphBus.COL_BG_INK, 2)
