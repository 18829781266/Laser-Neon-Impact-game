extends RefCounted
class_name NeonArtUpgrade
## 可拆卸的矢量机甲精修层。保留原动画、碰撞、攻击判定与预警。

static func attach_enemy(host: EnemyBase, code: String) -> void:
	# 优先使用原目录的完整像素机体；仅资源不可用时保留旧矢量降级。
	var frame_paths := {
		"E01": "res://assets/sprites/enemies_forge/drone_forge/godot/drone_forge.tres",
		"E02": "res://assets/sprites/enemies_forge/shield_mech_forge/godot/shield_mech_forge.tres",
		"E03": "res://assets/sprites/enemies_forge/cyber_ninja_forge/godot/cyber_ninja_forge.tres",
		"E04": "res://assets/sprites/enemies_forge/artillery_mech_forge/godot/artillery_mech_forge.tres",
		"E05": "res://assets/sprites/enemies_forge/artillery_mech_forge/godot/artillery_mech_forge.tres",
		"E06": "res://assets/sprites/enemies_forge/drone_forge/godot/drone_forge.tres",
		"E07": "res://assets/sprites/enemies_forge/hound_forge/godot/hound_forge.tres",
		"E08": "res://assets/sprites/enemies_forge/sniper_forge/godot/sniper_forge.tres",
	}
	var layer: Node2D
	# 新图集（enemies_new/，路径表复用 EnemyBase 的）或旧 forge 任一存在即挂精修层，
	# 防清理旧 forge 后新精灵完好却被矢量装甲隐藏。
	if (EnemyBase.USE_NEW_ENEMY_SPRITES and ResourceLoader.exists(str(EnemyBase.NEW_ENEMY_FRAMES.get(code, "")))) or ResourceLoader.exists(frame_paths.get(code, "")):
		layer = preload("res://scripts/art/enemy_sprite_refinement.gd").new()
	else:
		layer = EnemyArmor.new()
	layer.set("code", code)
	layer.name = "ArmorDetail_" + code
	host.add_child(layer)

static func attach_boss(host: EnemyBase, code: String) -> void:
	var layer := BossArmor.new()
	layer.code = code
	layer.name = "BossArmorDetail_" + code
	host.add_child(layer)

class ArmorPainter extends Node2D:
	var host: EnemyBase
	var code: String = ""
	var t: float = 0.0
	var f: float = -1.0
	var accent := Color(0.12, 0.92, 1.0)
	var metal := Color(0.16, 0.21, 0.29)
	var silver := Color(0.58, 0.69, 0.79)

	func _ready() -> void:
		host = get_parent() as EnemyBase
		z_index = 2
		call_deferred("_repair_missing_animation")

	func _repair_missing_animation() -> void:
		if not is_instance_valid(host) or not (host.sprite_node is AnimatedSprite2D):
			return
		var anim := host.sprite_node as AnimatedSprite2D
		if anim.sprite_frames != null:
			if code == "E06" and not anim.sprite_frames.has_animation(&"relay_hover"):
				anim.sprite_frames.add_animation(&"relay_hover")
				if anim.sprite_frames.has_animation(&"hover"):
					anim.sprite_frames.add_frame(&"relay_hover", anim.sprite_frames.get_frame_texture(&"hover", 0))
				anim.play(&"relay_hover")
			return
		# 远程动画不可用时保留可运行的透明帧驱动；下方精修机体完全承担可见外观。
		var sf := SpriteFrames.new()
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		img.fill(Color.TRANSPARENT)
		var tex := ImageTexture.create_from_image(img)
		for animation in [&"idle", &"hover", &"arming", &"walk", &"run", &"prowl", &"lunge", &"aim", &"aim_rail", &"fire_mortar", &"telegraph", &"iaido_dash", &"bash_windup", &"bash_charge", &"relay_hover"]:
			sf.add_animation(animation)
			sf.add_frame(animation, tex)
		anim.sprite_frames = sf
		anim.visible = false
		anim.play(&"idle")
		if code == "B02":
			anim.offset = Vector2.ZERO

	func _process(delta: float) -> void:
		t += delta
		if is_instance_valid(host):
			f = host.facing
			visible = host.hp > 0 and not host.is_dead_ragdoll
		queue_redraw()

	func plate(points: Array, fill: Color, edge: Color, width: float = 1.5) -> void:
		var p := PackedVector2Array(points)
		# 三层装甲：哑光金属面、窄倒角与顶缘冷光，避免未精修的线框感。
		draw_colored_polygon(p, Color(fill.r * 0.55, fill.g * 0.55, fill.b * 0.60, fill.a))
		if points.size() >= 3:
			var inset := PackedVector2Array()
			var center := Vector2.ZERO
			for pt in p:
				center += pt
			center /= float(p.size())
			for pt in p:
				inset.append(center + (pt - center) * 0.90)
			draw_colored_polygon(inset, fill.lightened(0.10))
		draw_polyline(CyberUiTheme.close_poly(p), edge, width, true)
		if points.size() >= 3:
			draw_line(points[0], points[1], edge.lightened(0.20), maxf(0.8, width * 0.55), true)

	func poly(points: Array, fill: Color) -> void:
		draw_colored_polygon(PackedVector2Array(points), fill)

	func line_glow(a: Vector2, b: Vector2, col: Color, width: float = 2.0) -> void:
		draw_line(a, b, Color(col.r, col.g, col.b, 0.22), width * 3.8, true)
		draw_line(a, b, col, width, true)

	func ellipse(pos: Vector2, rx: float, ry: float, col: Color) -> void:
		draw_set_transform(pos, 0.0, Vector2(1.0, ry / maxf(1.0, rx)))
		draw_circle(Vector2.ZERO, rx, col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func core(pos: Vector2, radius: float, col: Color) -> void:
		var pulse := 0.84 + sin(t * 5.4) * 0.16
		draw_circle(pos, radius * 1.9, Color(col.r, col.g, col.b, 0.13))
		draw_arc(pos, radius * 1.18, t * 1.4, t * 1.4 + PI * 1.4, 16, col, 1.5, true)
		draw_circle(pos, radius, col.darkened(0.24))
		draw_circle(pos + Vector2(-radius * 0.2, -radius * 0.22), radius * 0.47, Color(1.3, 1.4, 1.45, pulse))

	func bolt(pos: Vector2, col: Color = Color(0.52, 0.65, 0.76)) -> void:
		draw_circle(pos, 1.6, Color(0.02, 0.035, 0.06))
		draw_line(pos + Vector2(-0.7, -0.6), pos + Vector2(0.6, 0.4), col, 0.7)

	func hex_ring(pos: Vector2, radius: float, col: Color, phase: float = 0.0) -> void:
		var p := PackedVector2Array()
		for i in range(6):
			p.append(pos + Vector2.from_angle(phase + i * TAU / 6.0) * radius)
		draw_polyline(CyberUiTheme.close_poly(p), col, 1.5, true)

class EnemyArmor extends ArmorPainter:
	func _ready() -> void:
		super._ready()
		match code:
			"E01": accent = Color(1.0, 0.28, 0.24)
			"E02": accent = Color(0.14, 0.88, 1.0)
			"E03": accent = Color(1.0, 0.22, 0.62)
			"E04": accent = Color(1.0, 0.80, 0.18)
			"E05": accent = Color(0.24, 0.62, 1.0)
			"E06": accent = Color(0.28, 1.0, 0.57)
			"E07": accent = Color(0.74, 0.35, 1.0)
			"E08": accent = Color(1.0, 0.26, 0.37)
		call_deferred("_hide_legacy_lineart")

	func _hide_legacy_lineart() -> void:
		# 小怪统一由实体精修装甲承担外观；原 AI 动画节点仍用于状态驱动。
		if is_instance_valid(host) and is_instance_valid(host.sprite_node):
			host.sprite_node.visible = false

	func _process(delta: float) -> void:
		super._process(delta)
		if is_instance_valid(host):
			modulate = Color(1.65, 1.42, 1.48) if host.flash_timer > 0.0 else Color.WHITE

	func _draw() -> void:
		if not is_instance_valid(host) or host.hp <= 0:
			return
		match code:
			"E01": _drone()
			"E02": _shield()
			"E03": _ninja()
			"E04": _railgun()
			"E05": _mortar()
			"E06": _relay()
			"E07": _hound()
			"E08": _sniper()

	func _drone() -> void:
		ellipse(Vector2(0, 8), 26, 5, Color(0.01, 0.02, 0.05, 0.3))
		for s in [-1.0, 1.0]:
			var side: float = s
			plate([Vector2(side * 12, -35), Vector2(side * 34, -27), Vector2(side * 40, -15), Vector2(side * 17, -17)], metal, silver.darkened(0.25))
			line_glow(Vector2(side * 20, -24), Vector2(side * 35, -19), accent, 1.5)
			draw_line(Vector2(side * 16, -9), Vector2(side * 20, 2 + sin(t * 18) * 2), Color(0.28, 0.83, 1.0, 0.7), 3.0, true)
		plate([Vector2(-19, -42), Vector2(12, -44), Vector2(26, -26), Vector2(11, -8), Vector2(-15, -12), Vector2(-24, -27)], metal, accent)
		plate([Vector2(-12, -38), Vector2(11, -37), Vector2(16, -28), Vector2(-10, -25)], Color(0.20, 0.23, 0.28), silver)
		core(Vector2(1, -26), 7, accent)
		for x in [-9.0, 9.0]:
			draw_line(Vector2(x - 3, -37), Vector2(x + 3, -31), Color(0.03, 0.04, 0.07), 2.5)
		draw_circle(Vector2(f * 17, -31), 2.3, Color(1.4, 0.9, 0.46))

	func _shield() -> void:
		# 分段胸甲与外露液压，正面蓝色蜂窝盾对应格挡而非攻击。
		for s in [-1.0, 1.0]:
			plate([Vector2(s * 8 - 10, -52), Vector2(s * 8 + 10, -52), Vector2(s * 12 + 12, -12), Vector2(s * 12 - 13, -10)], metal, silver.darkened(0.35))
			draw_line(Vector2(s * 21, -45), Vector2(s * 24, -15), silver, 3.2)
		plate([Vector2(-27, -112), Vector2(24, -112), Vector2(32, -78), Vector2(20, -48), Vector2(-20, -48), Vector2(-33, -78)], metal, silver)
		plate([Vector2(-22, -103), Vector2(21, -103), Vector2(14, -81), Vector2(-13, -81)], Color(0.18, 0.27, 0.36), accent.darkened(0.2))
		for s in [-1.0, 1.0]:
			plate([Vector2(s * 24, -109), Vector2(s * 42, -102), Vector2(s * 45, -79), Vector2(s * 29, -75)], Color(0.16, 0.22, 0.3), silver)
		core(Vector2(0, -83), 6, accent)
		plate([Vector2(-16, -128), Vector2(16, -128), Vector2(19, -109), Vector2(-19, -109)], metal, silver)
		line_glow(Vector2(f * 2 - 8, -118), Vector2(f * 2 + 9, -118), accent, 2.0)
		var sx := f * 42.0
		plate([Vector2(sx - 10, -112), Vector2(sx + 13, -104), Vector2(sx + 17, -22), Vector2(sx, -4), Vector2(sx - 14, -24)], Color(0.06, 0.16, 0.25, 0.94), accent, 2.5)
		for i in range(3):
			hex_ring(Vector2(sx, -88 + i * 25), 10, Color(accent.r, accent.g, accent.b, 0.72), PI / 6)
		draw_line(Vector2(sx, -104), Vector2(sx, -16), Color(0.77, 0.96, 1.0, 0.65), 1.2)

	func _ninja() -> void:
		var scarf := PackedVector2Array([Vector2(-f * 6, -93), Vector2(-f * 34, -87 + sin(t * 8) * 5), Vector2(-f * 55, -104 + cos(t * 6) * 6), Vector2(-f * 31, -83)])
		draw_polyline(scarf, Color(accent.r, accent.g, accent.b, 0.8), 5.0, true)
		plate([Vector2(-16, -85), Vector2(14, -88), Vector2(22, -47), Vector2(-18, -43)], metal, silver)
		for s in [-1.0, 1.0]:
			plate([Vector2(s * 10, -86), Vector2(s * 28, -77), Vector2(s * 22, -62), Vector2(s * 13, -65)], Color(0.16, 0.15, 0.25), accent)
			plate([Vector2(s * 7 - 7, -42), Vector2(s * 7 + 7, -42), Vector2(s * 13 + 7, -5), Vector2(s * 13 - 10, -4)], metal, silver.darkened(0.2))
		plate([Vector2(-13, -108), Vector2(13, -108), Vector2(16, -86), Vector2(-16, -86)], Color(0.08, 0.10, 0.18), accent)
		line_glow(Vector2(f * 3 - 9, -97), Vector2(f * 3 + 10, -98), accent, 2.4)
		core(Vector2(0, -63), 4, accent)
		for s in [-1.0, 1.0]:
			var hand := Vector2(f * s * 20.0, -54)
			var tip := hand + Vector2(f * 38, -13)
			draw_line(hand - Vector2(f * 4, -5), hand, Color(0.22, 0.26, 0.36), 5)
			line_glow(hand, tip, Color(1.1, 0.36, 0.78), 2.0)

	func _railgun() -> void:
		plate([Vector2(-20, -96), Vector2(18, -98), Vector2(23, -46), Vector2(-20, -42)], metal, silver)
		plate([Vector2(-14, -117), Vector2(15, -117), Vector2(20, -98), Vector2(-18, -98)], Color(0.20, 0.20, 0.24), accent.darkened(0.2))
		line_glow(Vector2(f * 2 - 10, -107), Vector2(f * 2 + 10, -107), accent, 2)
		# 长身磁轨枪：双轨、加速线圈和可弹反黄色电容。
		var start := Vector2(-f * 21, -55)
		var end := Vector2(f * 64, -55)
		draw_line(start, end, Color(0.03, 0.05, 0.09), 14)
		draw_line(start, end, silver.darkened(0.35), 9)
		draw_line(start, end + Vector2(f * 4, -3), silver.lightened(0.15), 1.5)
		for i in range(4):
			var x := f * (9 + i * 12)
			draw_line(Vector2(x, -62), Vector2(x, -48), accent, 2.4)
		core(Vector2(-f * 7, -68), 6, accent)
		draw_line(Vector2(-f * 10, -45), Vector2(-f * 18, -12), silver, 3.0)

	func _mortar() -> void:
		plate([Vector2(-26, -96), Vector2(22, -98), Vector2(28, -38), Vector2(-25, -38)], metal, Color(0.32, 0.49, 0.69))
		core(Vector2(-4, -66), 7, accent)
		plate([Vector2(-17, -116), Vector2(17, -116), Vector2(19, -97), Vector2(-19, -97)], metal, silver)
		line_glow(Vector2(-10, -106), Vector2(10, -106), accent, 2.4)
		var base := Vector2(f * 19, -71)
		var tip := base + Vector2(f * 20, -59)
		draw_line(base, tip, Color(0.03, 0.055, 0.10), 23)
		draw_line(base, tip, Color(0.24, 0.34, 0.45), 17)
		for i in range(3):
			var p := base.lerp(tip, 0.25 + i * 0.23)
			draw_circle(p, 10, metal)
			draw_arc(p, 10, 0, TAU, 16, accent, 2.0, true)
		draw_circle(tip, 7, Color(0.03, 0.06, 0.12))
		core(tip, 3.3, accent)
		for x in [-17.0, 17.0]:
			plate([Vector2(x - 9, -39), Vector2(x + 9, -39), Vector2(x + 12, -2), Vector2(x - 12, -2)], metal, silver.darkened(0.3))

	func _relay() -> void:
		for i in range(3):
			var ang := t * 0.8 + i * TAU / 3
			var p := Vector2.from_angle(ang) * Vector2(39, 12) + Vector2(0, -30)
			plate([p + Vector2(-6, -12), p + Vector2(6, -12), p + Vector2(8, 8), p + Vector2(-8, 8)], metal, accent)
			core(p, 3, accent)
		plate([Vector2(-27, -42), Vector2(-13, -56), Vector2(14, -56), Vector2(29, -40), Vector2(18, -15), Vector2(-19, -15)], metal, accent)
		hex_ring(Vector2(0, -34), 23, accent.lightened(0.3), t * 0.3)
		core(Vector2(0, -34), 9, accent)
		draw_arc(Vector2(0, -34), 33 + sin(t * 3) * 2, 0, TAU, 32, Color(accent.r, accent.g, accent.b, 0.25), 1.3, true)
		for s in [-1.0, 1.0]:
			line_glow(Vector2(s * 13, -9), Vector2(s * 18, 0), accent, 1.8)

	func _hound() -> void:
		for s in [-1.0, 1.0]:
			for y in [-1.0, 1.0]:
				var hip := Vector2(s * 24, -30 + y * 4)
				var knee := hip + Vector2(s * 10, 16)
				plate([hip + Vector2(-6, -4), hip + Vector2(6, -4), knee + Vector2(5, 0), knee + Vector2(-6, 0)], metal, accent.darkened(0.2))
				draw_line(knee, Vector2(knee.x - s * 5, -2), silver, 5)
		plate([Vector2(-36, -42), Vector2(-16, -58), Vector2(17, -56), Vector2(35, -34), Vector2(12, -23), Vector2(-24, -25)], metal, silver)
		for i in range(4):
			var x := -19 + i * 12
			poly([Vector2(x, -54), Vector2(x + 4, -68), Vector2(x + 9, -51)], accent.darkened(0.1))
		core(Vector2(-5, -40), 7, accent)
		var head := Vector2(f * 38, -43)
		plate([head + Vector2(-15, -14), head + Vector2(17, -8), head + Vector2(25, 4), head + Vector2(-8, 12)], Color(0.10, 0.09, 0.19), accent)
		poly([head + Vector2(-8, -10), head + Vector2(-4, -28), head + Vector2(4, -11)], silver)
		line_glow(head + Vector2(3, -5), head + Vector2(16, -2), accent, 2.0)
		var tail := PackedVector2Array([Vector2(-f * 27, -42), Vector2(-f * 46, -55), Vector2(-f * 60, -48 + sin(t * 8) * 4)])
		draw_polyline(tail, metal, 6, true)
		draw_polyline(tail, accent, 1.5, true)
		draw_arc(Vector2(0, -34), 48, t, t + PI, 22, Color(accent.r, accent.g, accent.b, 0.7), 1.6, true)

	func _sniper() -> void:
		# 非对称相位披风、折射瞄准镜与极长消焰枪管。
		poly([Vector2(-f * 8, -104), Vector2(-f * 32, -84), Vector2(-f * 38, -16), Vector2(-f * 12, -35)], Color(0.13, 0.11, 0.23, 0.96))
		plate([Vector2(-16, -99), Vector2(15, -99), Vector2(19, -40), Vector2(-18, -40)], metal, silver)
		plate([Vector2(-13, -121), Vector2(14, -121), Vector2(18, -100), Vector2(-17, -100)], metal, accent)
		line_glow(Vector2(f * 2 - 9, -110), Vector2(f * 2 + 10, -110), accent, 2)
		core(Vector2(0, -75), 5, accent)
		var gun_a := Vector2(-f * 17, -57)
		var gun_b := Vector2(f * 78, -62)
		draw_line(gun_a, gun_b, Color(0.025, 0.04, 0.085), 9)
		draw_line(gun_a, gun_b, silver.darkened(0.25), 4.8)
		draw_line(gun_a + Vector2(0, -3), gun_b + Vector2(0, -3), accent, 1.3)
		draw_rect(Rect2(f * 3 - 10, -74, 22, 8), metal)
		core(Vector2(f * 8, -70), 3.8, accent)
		for i in range(3):
			var p := Vector2(-f * (20 + i * 7), -93 + i * 12)
			plate([p + Vector2(0, -7), p + Vector2(5, 0), p + Vector2(0, 7), p + Vector2(-5, 0)], Color(0.23, 0.18, 0.38), accent)

class BossArmor extends ArmorPainter:
	var phase2: bool = false
	var phase: int = -1

	func _process(delta: float) -> void:
		super._process(delta)
		if is_instance_valid(host):
			# 各 Boss 的阶段字段并非都有声明，缺失时必须显式按 false 处理。
			phase2 = host.get("is_p2") == true or host.get("is_phase2_berserk") == true
			var v = host.get("phase")
			if v != null:
				phase = int(v)

	func _ready() -> void:
		super._ready()
		match code:
			"B01", "B05": accent = Color(1.0, 0.22, 0.34)
			"B02": accent = Color(0.22, 0.95, 1.0)
			"B03": accent = Color(1.0, 0.82, 0.25)
			"B04": accent = Color(0.22, 1.0, 0.60)
			"B06": accent = Color(1.0, 0.79, 0.27)
			"B07": accent = Color(1.0, 0.39, 0.10)
			"B08": accent = Color(0.24, 0.95, 1.0)
		# 所有领主都补充实体装甲，而不只是加发光附件；原预警层仍在 z=58。
		z_index = 2

	func _draw() -> void:
		if not is_instance_valid(host) or host.hp <= 0:
			return
		# 三帧像素精灵已承担 Boss 本体外观，矢量装甲层不再叠加（关 USE_BOSS_SPRITES 即恢复）。
		if host.boss_sprite_active():
			return
		match code:
			"B01": _ares()
			"B02": _titan()
			"B03": _valkyrie()
			"B04": _carrier()
			"B05": _kagero()
			"B06": _chronos()
			"B07": _surtr()
			"B08": _ouroboros()

	func _joint(p: Vector2, r: float, col: Color) -> void:
		draw_circle(p, r + 3, Color(0.025, 0.04, 0.07))
		draw_circle(p, r, metal.lightened(0.13))
		draw_arc(p, r, -PI * 0.8, PI * 0.45, 16, col, 2.0, true)
		draw_circle(p, r * 0.38, silver)
		bolt(p + Vector2(r * 0.55, 0))

	func _ares() -> void:
		var y := 24.0 if host.stance_broken_timer > 0.0 else sin(t * 4.2) * 3.0
		for s in [-1.0, 1.0]:
			plate([Vector2(s * 29 - 18, -150 + y), Vector2(s * 29 + 16, -143 + y), Vector2(s * 29 + 22, -119 + y), Vector2(s * 29 - 17, -112 + y)], Color(0.21, 0.11, 0.15), silver.darkened(0.3), 2)
			_joint(Vector2(s * 27, -64 + y * 0.5), 10, accent)
			plate([Vector2(s * 23 - 15, -42), Vector2(s * 23 + 15, -42), Vector2(s * 23 + 20, -3), Vector2(s * 23 - 20, -3)], metal, accent.darkened(0.2), 2)
			line_glow(Vector2(s * 22, -36), Vector2(s * 22, -9), accent, 1.5)
		# 赤陶复合胸甲、裙甲与封闭式攻城盔，强化重装守护者体量。
		plate([Vector2(-42, -148 + y), Vector2(42, -148 + y), Vector2(31, -58 + y), Vector2(-31, -58 + y)], Color(0.29, 0.11, 0.15), Color(0.73, 0.43, 0.40), 2.0)
		for s in [-1.0, 1.0]:
			plate([Vector2(s * 4, -133 + y), Vector2(s * 32, -137 + y), Vector2(s * 25, -106 + y), Vector2(s * 6, -91 + y)], Color(0.36, 0.15, 0.17), Color(0.82, 0.59, 0.36), 1.4)
			plate([Vector2(s * 6, -61 + y), Vector2(s * 29, -61 + y), Vector2(s * 25, -39), Vector2(s * 9, -45)], metal, accent.darkened(0.2))
			poly([Vector2(s * 30, -163 + y), Vector2(s * 53, -188 + y), Vector2(s * 44, -148 + y)], Color(0.43, 0.43, 0.49))
			draw_line(Vector2(s * 31, -163 + y), Vector2(s * 51, -186 + y), accent.lightened(0.3), 1.6)
		plate([Vector2(-19, -179 + y), Vector2(19, -179 + y), Vector2(23, -150 + y), Vector2(-23, -150 + y)], Color(0.19, 0.18, 0.24), silver, 1.7)
		line_glow(Vector2(f * 3 - 12, -165 + y), Vector2(f * 3 + 12, -165 + y), Color(1.0, 0.75, 0.23), 2.8)
		hex_ring(Vector2(0, -108 + y), 18, accent, PI / 6)
		core(Vector2(0, -108 + y), 8, Color(0.18, 0.91, 1.0))
		for i in range(4):
			draw_rect(Rect2(-17, -84 + i * 6 + y, 34, 2.2), Color(0.50, 0.59, 0.66))
		if phase in [1, 2]:
			for i in range(3):
				var p := Vector2(-f * (16 + i * 13), -8 + i * 2)
				line_glow(p, p + Vector2(-f * 18, 4), Color(1.0, 0.40, 0.14), 2)

	func _titan() -> void:
		var y: float = float(host.get("_kneel_offset_y"))
		# 原有精修机体之上增加核心旋转环、液冷管与多层肩甲，不移除导弹巢/炮臂。
		var c := Vector2(-18, -178) + Vector2(0, y)
		if host.sprite_node != null and not host.sprite_node.visible:
			# 本地完整机体：分段负重腿、髋部、胸甲、观测舱与液压肘。
			for s in [-1.0, 1.0]:
				plate([Vector2(s * 43 - 26, -126 + y), Vector2(s * 43 + 21, -126 + y), Vector2(s * 45 + 25, -70 + y * 0.5), Vector2(s * 45 - 28, -70 + y * 0.5)], Color(0.18, 0.13, 0.28), silver, 2)
				_joint(Vector2(s * 43, -71 + y * 0.5), 16, accent)
				plate([Vector2(s * 43 - 24, -64 + y * 0.5), Vector2(s * 43 + 24, -64 + y * 0.5), Vector2(s * 43 + 30, -9), Vector2(s * 43 - 32, -9)], metal, accent.darkened(0.18), 2)
				plate([Vector2(s * 43 - 34, -14), Vector2(s * 43 + 27, -14), Vector2(s * 43 + 37, 0), Vector2(s * 43 - 39, 0)], Color(0.12, 0.16, 0.23), silver.darkened(0.3))
			plate([Vector2(-86, -252 + y), Vector2(41, -252 + y), Vector2(63, -193 + y), Vector2(32, -126 + y), Vector2(-65, -126 + y), Vector2(-94, -182 + y)], Color(0.19, 0.11, 0.30), accent, 2.5)
			plate([Vector2(-67, -234 + y), Vector2(23, -234 + y), Vector2(40, -192 + y), Vector2(17, -143 + y), Vector2(-47, -143 + y), Vector2(-73, -187 + y)], Color(0.095, 0.14, 0.23), silver, 1.5)
			plate([Vector2(-66, -291 + y), Vector2(14, -291 + y), Vector2(28, -263 + y), Vector2(10, -244 + y), Vector2(-56, -244 + y)], metal, silver)
			line_glow(Vector2(-52, -265 + y), Vector2(10, -265 + y), accent, 3.5)
			core(c, 17, accent)
		draw_arc(c, 28, t * 0.7, t * 0.7 + PI * 1.65, 32, accent, 2.4, true)
		draw_arc(c, 22, -t, -t + PI * 1.4, 28, Color(1.0, 0.22, 0.57), 2.2, true)
		for s in [-1.0, 1.0]:
			var p := Vector2(s * 65 - 20, -230 + y)
			plate([p + Vector2(-24, 6), p + Vector2(0, -9), p + Vector2(27, 4), p + Vector2(18, 24), p + Vector2(-18, 22)], Color(0.18, 0.12, 0.27, 0.9), silver, 2)
			_joint(Vector2(s * 48 - 20, -74 + y * 0.55), 13, accent)
			var pipe := PackedVector2Array([c + Vector2(s * 23, 0), Vector2(s * 56 - 20, -154 + y), Vector2(s * 62 - 20, -103 + y)])
			draw_polyline(pipe, Color(0.025, 0.04, 0.08), 7, true)
			draw_polyline(pipe, Color(0.17, 0.72, 0.93), 3, true)
		for i in range(3):
			line_glow(Vector2(-54, -112 + i * 9 + y), Vector2(-33, -112 + i * 9 + y), Color(0.35, 0.94, 1.0), 1.5)
		if phase2:
			for i in range(5):
				var ang := t * 3 + i * TAU / 5
				core(c + Vector2.from_angle(ang) * 37, 2.5, Color(1.0, 0.22, 0.51))

	func _valkyrie() -> void:
		var c := Vector2(0, -112)
		for s in [-1.0, 1.0]:
			for i in range(3):
				var root := c + Vector2(s * 17, i * 13 - 10)
				var tip := root + Vector2(s * (124 - i * 15), -47 + i * 42 + sin(t * 6 + i) * 4)
				var n := (tip - root).normalized().orthogonal()
				plate([root, root.lerp(tip, 0.52) + n * 14, tip, root.lerp(tip, 0.75) - n * 9], Color(0.10, 0.21, 0.32, 0.65), accent if i == 1 else Color(0.27, 0.90, 1.0), 1.8)
				line_glow(root, tip, Color(0.77, 0.96, 1.0, 0.65), 1)
				_joint(root, 5, accent)
		draw_arc(c, 42, t * 0.7, t * 0.7 + PI * 1.8, 32, Color(accent.r, accent.g, accent.b, 0.55), 1.8, true)
		var kneel := 26.0 if host.stance_broken_timer > 0.0 else 0.0
		for s in [-1.0, 1.0]:
			plate([Vector2(s * 8 - 9, -56 + kneel), Vector2(s * 8 + 9, -56 + kneel), Vector2(s * 15 + 9, -4), Vector2(s * 15 - 9, -4)], Color(0.40, 0.49, 0.59), Color(0.33, 0.81, 0.92), 1.6)
			plate([Vector2(s * 13, -121 + kneel), Vector2(s * 34, -108 + kneel), Vector2(s * 27, -83 + kneel), Vector2(s * 15, -88 + kneel)], Color(0.43, 0.54, 0.66), accent, 1.6)
		plate([Vector2(-21, -127 + kneel), Vector2(21, -127 + kneel), Vector2(15, -53 + kneel), Vector2(0, -43 + kneel), Vector2(-15, -53 + kneel)], Color(0.31, 0.40, 0.54), Color(0.63, 0.82, 0.91), 2.0)
		plate([Vector2(-13, -120 + kneel), Vector2(13, -120 + kneel), Vector2(8, -82 + kneel), Vector2(-8, -82 + kneel)], Color(0.12, 0.22, 0.31), Color(0.22, 0.89, 1.0))
		core(Vector2(0, -94 + kneel), 6.5, accent)
		plate([Vector2(-13, -152 + kneel), Vector2(13, -152 + kneel), Vector2(18, -131 + kneel), Vector2(-18, -131 + kneel)], Color(0.37, 0.47, 0.59), accent)
		line_glow(Vector2(f * 3 - 9, -141 + kneel), Vector2(f * 3 + 9, -141 + kneel), Color(0.20, 0.93, 1.0), 2.2)
		var hand := Vector2(f * 23, -87 + kneel)
		var spear_tip := hand + Vector2(f * 112, -15)
		line_glow(hand - Vector2(f * 27, 2), spear_tip, accent, 3)
		poly([spear_tip + Vector2(-f * 22, -8), spear_tip, spear_tip + Vector2(-f * 22, 8)], Color(0.83, 0.95, 1.0))

	func _carrier() -> void:
		var c := Vector2(0, -68)
		for s in [-1.0, 1.0]:
			plate([c + Vector2(s * 42, -47), c + Vector2(s * 132, -67), c + Vector2(s * 166, -39), c + Vector2(s * 130, -13), c + Vector2(s * 54, -21)], Color(0.30, 0.37, 0.43), Color(0.90, 0.76, 0.34), 2)
			for i in range(3):
				var p := c + Vector2(s * (78 + i * 24), -35)
				core(p, 5, accent)
			line_glow(c + Vector2(s * 69, -52), c + Vector2(s * 139, -47), accent, 1.5)
		draw_arc(c, 86, -t * 0.45, -t * 0.45 + PI * 1.75, 48, Color(0.96, 0.84, 0.47, 0.65), 2, true)
		hex_ring(c, 54, Color(accent.r, accent.g, accent.b, 0.42), t * 0.2)
		# 陶瓷与钛合金分舱，保留绿色中央复眼和可破坏机腹。
		plate([c + Vector2(-123, -10), c + Vector2(-73, -48), c + Vector2(73, -48), c + Vector2(123, -10), c + Vector2(88, 30), c + Vector2(-88, 30)], Color(0.39, 0.48, 0.52), Color(0.95, 0.76, 0.36), 2.4)
		for s in [-1.0, 1.0]:
			plate([c + Vector2(s * 34, -36), c + Vector2(s * 71, -38), c + Vector2(s * 103, -12), c + Vector2(s * 72, 13), c + Vector2(s * 34, 6)], Color(0.56, 0.60, 0.58), Color(0.82, 0.69, 0.38), 1.4)
			for i in range(3):
				draw_line(c + Vector2(s * (45 + i * 12), -22), c + Vector2(s * (49 + i * 12), -7), Color(0.14, 0.26, 0.28), 2.5)
			core(c + Vector2(s * 104, 18), 5.5, accent)
		plate([c + Vector2(-38, 14), c + Vector2(38, 14), c + Vector2(27, 42), c + Vector2(-27, 42)], metal, accent.darkened(0.2), 2)
		core(c, 19, accent)
		hex_ring(c, 31, Color(0.99, 0.85, 0.49), PI / 6)

	func _kagero() -> void:
		# 斗笠层叠金属片、腰甲和入鞘导轨；不覆盖居合闪斩与弹反提示。
		for i in range(3):
			var y := -157 + i * 5
			draw_polyline(PackedVector2Array([Vector2(-42 + i * 5, y), Vector2(0, y - 18 + i * 2), Vector2(42 - i * 5, y)]), Color(0.46 + i * 0.1, 0.39 + i * 0.1, 0.53 + i * 0.1), 1.3, true)
		for s in [-1.0, 1.0]:
			for i in range(3):
				plate([Vector2(s * 12, -68 + i * 11), Vector2(s * 31, -64 + i * 11), Vector2(s * 35, -51 + i * 11), Vector2(s * 17, -52 + i * 11)], Color(0.16, 0.12, 0.23), silver.darkened(0.3))
		var a := Vector2(-f * 28, -64)
		var b := Vector2(-f * 72, -19)
		draw_line(a, b, Color(0.04, 0.03, 0.09), 10)
		draw_line(a, b, accent, 2)
		for i in range(5):
			var p := a.lerp(b, i / 4.0)
			draw_line(p + Vector2(-4, -3), p + Vector2(4, 3), silver, 1.6)
		# 黑钛胸铠、束袖与胫甲，维持武士轮廓而不遮盖刀光。
		var crouch := 16.0 if host.stance_broken_timer > 0.0 else sin(t * 5.5) * 2.5
		for s in [-1.0, 1.0]:
			plate([Vector2(s * 8 - 9, -53 + crouch), Vector2(s * 8 + 8, -53 + crouch), Vector2(s * 15 + 9, -5), Vector2(s * 15 - 9, -5)], Color(0.16, 0.15, 0.22), silver.darkened(0.2), 1.5)
			plate([Vector2(s * 17, -123 + crouch), Vector2(s * 33, -111 + crouch), Vector2(s * 28, -85 + crouch), Vector2(s * 19, -90 + crouch)], Color(0.22, 0.13, 0.24), accent.darkened(0.16))
		plate([Vector2(-20, -127 + crouch), Vector2(20, -127 + crouch), Vector2(24, -61 + crouch), Vector2(-24, -61 + crouch)], Color(0.16, 0.12, 0.22), Color(0.65, 0.46, 0.61), 1.8)
		line_glow(Vector2(-13, -116 + crouch), Vector2(12, -81 + crouch), accent, 2)
		var mask_y := -137 + crouch
		plate([Vector2(-14, mask_y - 12), Vector2(14, mask_y - 12), Vector2(11, mask_y + 11), Vector2(-11, mask_y + 11)], Color(0.21, 0.14, 0.25), silver.darkened(0.24))
		line_glow(Vector2(f * 3 - 8, mask_y), Vector2(f * 3 + 8, mask_y), accent, 2)
		if host.get("hat_shattered") == true:
			for s in [-1.0, 1.0]:
				line_glow(Vector2(s * 8, mask_y - 9), Vector2(s * 19, mask_y - 29), accent, 2.5)
		if phase in [5, 6, 9, 10, 11]:
			for i in range(3):
				var off := Vector2(-f * (22 + i * 16), -70 + sin(t * 9 + i) * 9)
				line_glow(off, off + Vector2(f * 25, -9), Color(0.70, 0.31, 1.0, 0.62), 1.5)

	func _chronos() -> void:
		var c := Vector2(0, -96)
		for i in range(12):
			var ang := t * 0.14 + i * TAU / 12
			var p := c + Vector2.from_angle(ang) * 125
			draw_set_transform(p, ang, Vector2.ONE)
			plate([Vector2(-7, -12), Vector2(7, -12), Vector2(11, 4), Vector2(0, 13), Vector2(-11, 4)], Color(0.18, 0.14, 0.26), accent, 1.3)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			line_glow(c + Vector2.from_angle(ang) * 111, p - Vector2.from_angle(ang) * 7, accent, 1)
		for s in [-1.0, 1.0]:
			plate([c + Vector2(s * 18, -33), c + Vector2(s * 53, -15), c + Vector2(s * 60, 23), c + Vector2(s * 35, 39)], Color(0.17, 0.15, 0.26), silver, 1.7)
			_joint(c + Vector2(s * 48, 12), 8, accent)
		plate([c + Vector2(-32, -38), c + Vector2(32, -38), c + Vector2(47, 69), c + Vector2(19, 90), c + Vector2(0, 73), c + Vector2(-19, 90), c + Vector2(-47, 69)], Color(0.14, 0.13, 0.24), accent, 2.2)
		for s in [-1.0, 1.0]:
			plate([c + Vector2(s * 4, 18), c + Vector2(s * 31, 11), c + Vector2(s * 36, 62), c + Vector2(s * 16, 74)], Color(0.23, 0.17, 0.32), Color(0.72, 0.60, 0.48), 1.4)
			line_glow(c + Vector2(s * 20, 25), c + Vector2(s * 22, 55), Color(0.72, 0.39, 1.0), 1.5)
		plate([c + Vector2(-23, -45), c + Vector2(23, -45), c + Vector2(16, -66), c + Vector2(-16, -66)], metal, accent, 1.5)
		for s in [-1.0, 1.0]:
			line_glow(c + Vector2(s * 13, -64), c + Vector2(s * 23, -91), accent, 2.2)
		line_glow(c + Vector2(-12, -54), c + Vector2(12, -54), Color(0.70, 0.43, 1.0), 2)
		core(c, 17, Color(0.34, 0.91, 1.0))

	func _surtr() -> void:
		# 黑曜岩质外层与橙色断层；双臂炮口在真正攻击相位升温。
		for s in [-1.0, 1.0]:
			for i in range(2):
				var shoulder := Vector2(s * (47 + i * 16), -169 + i * 54)
				plate([shoulder + Vector2(-21, -15), shoulder + Vector2(14, -19), shoulder + Vector2(25, 7), shoulder + Vector2(-10, 21)], Color(0.12, 0.10, 0.14), Color(0.50, 0.35, 0.31), 2)
				line_glow(shoulder + Vector2(-15, -9), shoulder + Vector2(13, 6), accent, 2.2)
				_joint(shoulder + Vector2(s * 16, 22), 10, accent)
			plate([Vector2(s * 34 - 20, -70), Vector2(s * 34 + 18, -70), Vector2(s * 34 + 25, -5), Vector2(s * 34 - 26, -5)], metal, Color(0.47, 0.32, 0.28), 2)
		var chest := Vector2(0, -141)
		var kneel := 38.0 if host.stance_broken_timer > 0.0 else sin(t * 3.6) * 3.0
		# 非均匀岩块叠层与熔融裂隙，区别普通霓虹机甲。
		for s in [-1.0, 1.0]:
			plate([Vector2(s * 7, -179 + kneel), Vector2(s * 59, -178 + kneel), Vector2(s * 46, -138 + kneel), Vector2(s * 25, -118 + kneel), Vector2(s * 8, -137 + kneel)], Color(0.18, 0.13, 0.16), Color(0.57, 0.39, 0.30), 2)
			line_glow(Vector2(s * 22, -171 + kneel), Vector2(s * 34, -137 + kneel), accent, 2.4)
			plate([Vector2(s * 16, -119 + kneel), Vector2(s * 47, -114 + kneel), Vector2(s * 40, -76 + kneel), Vector2(s * 11, -76 + kneel)], Color(0.16, 0.13, 0.17), Color(0.51, 0.37, 0.30), 1.7)
		plate([Vector2(-24, -215 + kneel), Vector2(24, -215 + kneel), Vector2(19, -182 + kneel), Vector2(-19, -182 + kneel)], Color(0.20, 0.15, 0.17), Color(0.60, 0.41, 0.32), 2)
		line_glow(Vector2(f * 3 - 13, -199 + kneel), Vector2(f * 3 + 13, -199 + kneel), Color(1.0, 0.73, 0.22), 2.8)
		hex_ring(chest + Vector2(0, kneel), 36, accent, t * 0.12)
		core(chest + Vector2(0, kneel), 13, accent)
		for i in range(5):
			var x := (i - 2) * 12.0
			line_glow(Vector2(x, -193 + absf(x) * 0.4 + kneel), Vector2(x * 1.5, -219 + absf(x) * 0.4 + kneel), accent, 2.2)
		if phase in [2, 6, 7]:
			core(Vector2(f * 67, -116), 10 + sin(t * 13) * 2, accent)

	func _ouroboros() -> void:
		var c := Vector2(0, -98)
		for r in [151.0, 164.0]:
			draw_arc(c, r, t * 0.12 + r, t * 0.12 + r + PI * 1.70, 64, Color(accent.r, accent.g, accent.b, 0.26), 1.3, true)
		for i in range(8):
			var ang := t * 0.17 + i * TAU / 8
			var p := c + Vector2.from_angle(ang) * 145
			hex_ring(p, 7, accent if i % 2 == 0 else Color(1.0, 0.35, 0.62), ang)
			line_glow(c + Vector2.from_angle(ang) * 135, p, accent, 1)
		for s in [-1.0, 1.0]:
			var head = host.call("_get_serpent_head_local", s)
			var col := accent if s < 0 else Color(1.0, 0.25, 0.52)
			for j in range(3):
				var off := Vector2(-s * (j * 9 + 5), -12 + j * 7)
				plate([head + off + Vector2(-10, -8), head + off + Vector2(11, -5), head + off + Vector2(17, 7), head + off + Vector2(-5, 11)], Color(0.11, 0.15, 0.22), col, 1.5)
			line_glow(head + Vector2(s * 10, -3), head + Vector2(s * 34, 9), col, 2.4)
			plate([head + Vector2(-19, -15), head + Vector2(10, -19), head + Vector2(29, -3), head + Vector2(18, 15), head + Vector2(-16, 12)], Color(0.17, 0.21, 0.29), col, 2)
			core(head + Vector2(s * 8, -5), 4, col)
			for tooth in range(3):
				poly([head + Vector2(s * (15 + tooth * 5), 7), head + Vector2(s * (18 + tooth * 5), 17), head + Vector2(s * (20 + tooth * 5), 7)], silver.lightened(0.16))
		plate([c + Vector2(0, -67), c + Vector2(44, -25), c + Vector2(31, 68), c + Vector2(0, 99), c + Vector2(-31, 68), c + Vector2(-44, -25)], Color(0.13, 0.15, 0.24), Color(0.89, 0.69, 0.32), 2.6)
		for s in [-1.0, 1.0]:
			plate([c + Vector2(s * 9, -37), c + Vector2(s * 33, -23), c + Vector2(s * 23, 34), c + Vector2(s * 9, 45)], Color(0.19, 0.23, 0.32), accent if s < 0 else Color(1.0, 0.32, 0.57), 1.5)
			line_glow(c + Vector2(s * 21, -17), c + Vector2(s * 16, 26), accent if s < 0 else Color(1.0, 0.32, 0.57), 1.5)
		core(c, 15, Color(0.73, 0.58, 1.0))
		hex_ring(c, 29, Color(0.97, 0.77, 0.39), t * 0.35)
