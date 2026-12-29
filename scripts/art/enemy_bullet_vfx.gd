extends RefCounted
class_name EnemyBulletVfx
## 统一怪物/领主子弹、蓄力球、光梭、新月剑气、地面预警环与双端光球激光绘制器
## 严守语义配色：黄=可弹反、青=弹反折返/护盾链/泰坦主束、红=危险不可弹反、蓝=区域延迟、紫=破霸抓取、绿=蜂巢矩阵
## 本类仅负责分层像素辉光视觉表现，不改变任何判定半径、速度、伤害或预警时长。

const ORB_TEX := {
	"gold": preload("res://assets/sprites/vfx/bullets/gold_orb.png"),
	"cyan": preload("res://assets/sprites/vfx/bullets/cyan_orb.png"),
	"red": preload("res://assets/sprites/vfx/bullets/red_orb.png"),
	"purple": preload("res://assets/sprites/vfx/bullets/purple_orb.png"),
	"green": preload("res://assets/sprites/vfx/bullets/green_orb.png"),
	"blue": preload("res://assets/sprites/vfx/bullets/blue_orb.png"),
	"pink": preload("res://assets/sprites/vfx/bullets/pink_orb.png"),
}

const PLASMA_TEX := {
	"gold": preload("res://assets/sprites/vfx/bullets/gold_plasma.png"),
	"blue": preload("res://assets/sprites/vfx/bullets/blue_plasma.png"),
	"red": preload("res://assets/sprites/vfx/bullets/red_plasma.png"),
	"purple": preload("res://assets/sprites/vfx/bullets/purple_plasma.png"),
	"green": preload("res://assets/sprites/vfx/bullets/green_plasma.png"),
	"pink": preload("res://assets/sprites/vfx/bullets/pink_plasma.png"),
}

const KIND_COLOR := {
	"gold": Color(1.0, 0.84, 0.18),
	"cyan": Color(0.18, 0.96, 1.0),
	"red": Color(1.0, 0.22, 0.24),
	"purple": Color(0.76, 0.28, 1.0),
	"green": Color(0.18, 0.96, 0.56),
	"blue": Color(0.24, 0.68, 1.0),
	"pink": Color(1.0, 0.24, 0.68),
}

const TEX_MISSILE := preload("res://assets/sprites/vfx/bullets/enemy_missile.png")
const TEX_MAGMA := preload("res://assets/sprites/vfx/bullets/magma_roller.png")

static func draw_orb(
	ci: CanvasItem,
	pos: Vector2,
	kind: String,
	radius: float,
	vel_dir: Vector2 = Vector2.ZERO,
	t: float = 0.0,
	alpha: float = 1.0,
	show_halo: bool = true
) -> void:
	var tex: Texture2D = ORB_TEX.get(kind, ORB_TEX["gold"])
	var col: Color = KIND_COLOR.get(kind, KIND_COLOR["gold"])
	var pulse := 1.0 + 0.07 * sin(t * 8.5)
	if show_halo:
		ci.draw_circle(pos, radius * 1.65 * pulse, Color(col.r, col.g, col.b, 0.09 * alpha))
		ci.draw_circle(pos, radius * 1.25 * pulse, Color(col.r, col.g, col.b, 0.16 * alpha))
		ci.draw_circle(pos, radius * 0.92 * pulse, Color(col.r, col.g, col.b, 0.22 * alpha))
	# 256x256 原图中球体尾焰朝左下 (3*PI/4)，故有速度时旋转 angle + PI/4 使尾焰严格背向飞行方向
	var rot := (vel_dir.angle() + PI * 0.25) if vel_dir.length_squared() > 0.001 else PI * 0.72
	var sz := radius * 2.85 * pulse
	ci.draw_set_transform(pos, rot, Vector2.ONE)
	ci.draw_texture_rect(tex, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false, Color(1.0, 1.0, 1.0, alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func draw_charge_orb(
	ci: CanvasItem,
	pos: Vector2,
	kind: String,
	radius: float,
	prog: float,
	t: float,
	alpha: float = 1.0
) -> void:
	var p := clampf(prog, 0.0, 1.0)
	var r := radius * lerpf(0.55, 1.08, p)
	draw_orb(ci, pos, kind, r, Vector2.ZERO, t, alpha * lerpf(0.72, 1.0, p), true)
	var col: Color = KIND_COLOR.get(kind, KIND_COLOR["gold"])
	var ring_r := r * 0.95
	var a0 := t * 3.6
	ci.draw_arc(pos, ring_r, a0, a0 + 1.25, 16, Color(1.0, 1.0, 1.0, 0.86 * alpha), 2.2, true)
	ci.draw_arc(pos, ring_r, a0 + PI, a0 + PI + 1.25, 16, Color(col.r, col.g, col.b, 0.90 * alpha).lightened(0.35), 2.2, true)

static func draw_plasma(
	ci: CanvasItem,
	pos: Vector2,
	kind: String,
	length: float,
	angle: float,
	t: float = 0.0,
	alpha: float = 1.0,
	show_halo: bool = true
) -> void:
	var tex: Texture2D = PLASMA_TEX.get(kind, PLASMA_TEX["gold"])
	var col: Color = KIND_COLOR.get(kind, KIND_COLOR["gold"])
	var pulse := 1.0 + 0.05 * sin(t * 11.0)
	if show_halo:
		ci.draw_circle(pos, length * 0.42 * pulse, Color(col.r, col.g, col.b, 0.09 * alpha))
		ci.draw_circle(pos, length * 0.30 * pulse, Color(col.r, col.g, col.b, 0.14 * alpha))
		ci.draw_circle(pos, length * 0.18 * pulse, Color(col.r, col.g, col.b, 0.22 * alpha))
	var w := length * 1.35 * pulse
	var h := w * (106.0 / 320.0)
	ci.draw_set_transform(pos, angle, Vector2.ONE)
	# 将亮弹头 (~68% 宽处) 锚定在 pos，尾焰沿 -X 向后舒展
	ci.draw_texture_rect(tex, Rect2(-w * 0.68, -h * 0.5, w, h), false, Color(1.0, 1.0, 1.0, alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func draw_crescent_wave(
	ci: CanvasItem,
	pos: Vector2,
	kind: String,
	radius: float,
	angle: float,
	blade_col: Color,
	t: float = 0.0,
	alpha: float = 1.0
) -> void:
	draw_plasma(ci, pos, kind, radius * 2.2, angle, t, alpha, true)
	ci.draw_set_transform(pos, angle, Vector2.ONE)
	var arc_c := Vector2(-radius * 0.18, 0.0)
	var arc_r := radius * 0.92
	ci.draw_arc(arc_c, arc_r, -1.05, 1.05, 24, Color(blade_col.r, blade_col.g, blade_col.b, 0.38 * alpha), 14.0, true)
	var mid := blade_col.lightened(0.22)
	ci.draw_arc(arc_c, arc_r, -1.00, 1.00, 24, Color(mid.r, mid.g, mid.b, 0.92 * alpha), 8.5, true)
	ci.draw_arc(arc_c, arc_r, -0.92, 0.92, 24, Color(1.0, 1.0, 1.0, 0.98 * alpha), 3.6, true)
	for s in [-1.0, 1.0]:
		var sf: float = float(s)
		var tip := arc_c + Vector2.from_angle(sf * 1.02) * arc_r
		ci.draw_circle(tip, 3.2, Color(1.0, 1.0, 1.0, 0.92 * alpha))
		ci.draw_circle(tip + Vector2(-7.0, sf * 2.0), 2.0, Color(blade_col.r, blade_col.g, blade_col.b, 0.72 * alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func draw_ground_target_ring(
	ci: CanvasItem,
	pos: Vector2,
	rx: float,
	col: Color,
	prog: float,
	t: float = 0.0
) -> void:
	var p := clampf(prog, 0.0, 1.0)
	var pulse := 0.82 + 0.18 * sin(t * 10.0)
	var rim := col.lightened(0.18)
	ci.draw_set_transform(pos, 0.0, Vector2(1.0, 0.18))
	ci.draw_circle(Vector2.ZERO, rx, Color(col.r, col.g, col.b, (0.14 + 0.12 * p) * pulse))
	ci.draw_arc(Vector2.ZERO, rx, 0.0, TAU, 36, Color(rim.r, rim.g, rim.b, 0.85 * pulse), 5.5, true)
	if p > 0.05:
		ci.draw_arc(Vector2.ZERO, lerpf(rx, rx * 0.22, p), 0.0, TAU, 28, Color(1.0, 1.0, 1.0, 0.38 * p), 3.0, true)
	for s in [-1.0, 1.0]:
		ci.draw_line(Vector2(s * rx * 0.72, 0.0), Vector2(s * rx * 0.98, 0.0), Color(1.0, 1.0, 1.0, 0.88), 4.5)
		ci.draw_line(Vector2(0.0, s * rx * 0.72), Vector2(0.0, s * rx * 0.98), Color(1.0, 1.0, 1.0, 0.88), 4.5)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ci.draw_circle(pos, 3.2, Color(1.0, 1.0, 1.0, 0.92))

static func draw_orb_beam(
	ci: CanvasItem,
	a: Vector2,
	b: Vector2,
	outer_col: Color,
	core_col: Color,
	width: float,
	end_orb_kind: String,
	orb_r: float,
	t: float = 0.0,
	alpha: float = 1.0,
	flow_nodes: int = 3
) -> void:
	ci.draw_line(a, b, Color(outer_col.r, outer_col.g, outer_col.b, 0.22 * alpha), width * 2.5, true)
	ci.draw_line(a, b, Color(outer_col.r, outer_col.g, outer_col.b, 0.56 * alpha), width * 1.45, true)
	ci.draw_line(a, b, Color(core_col.r, core_col.g, core_col.b, 0.92 * alpha), width * 0.76, true)
	ci.draw_line(a, b, Color(1.0, 1.0, 1.0, 0.98 * alpha), maxf(2.0, width * 0.34), true)
	for i in range(flow_nodes):
		var u := fposmod(t * 0.85 + float(i) / float(maxi(1, flow_nodes)), 1.0)
		var np := a.lerp(b, u)
		ci.draw_circle(np, width * 0.62, Color(outer_col.r, outer_col.g, outer_col.b, 0.42 * alpha))
		ci.draw_circle(np, maxf(2.4, width * 0.28), Color(1.0, 1.0, 1.0, 0.92 * alpha))
	if end_orb_kind != "" and orb_r > 0.5:
		var dir := (b - a).normalized() if a.distance_squared_to(b) > 1.0 else Vector2.RIGHT
		draw_orb(ci, a, end_orb_kind, orb_r, -dir, t, alpha, false)
		draw_orb(ci, b, end_orb_kind, orb_r, dir, t + 0.4, alpha, false)


class BossRadialWaveVfx extends Node2D:
	var kind: String = "red"
	var max_radius: float = 220.0
	var duration: float = 0.44
	var show_pillar: bool = false
	var _age: float = 0.0

	static func spawn(parent: Node, world_pos: Vector2, p_kind: String = "red", p_radius: float = 220.0, p_dur: float = 0.44, p_pillar: bool = false) -> void:
		if parent == null:
			return
		var fx := BossRadialWaveVfx.new()
		fx.global_position = world_pos
		fx.kind = p_kind
		fx.max_radius = p_radius
		fx.duration = p_dur
		fx.show_pillar = p_pillar
		fx.z_index = 36
		parent.add_child(fx)

	func _process(delta: float) -> void:
		_age += delta
		if _age >= duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var u := clampf(_age / maxf(0.01, duration), 0.0, 1.0)
		var ease_u := 1.0 - pow(1.0 - u, 2.5)
		var fade := clampf(1.0 - u, 0.0, 1.0)
		var col: Color = EnemyBulletVfx.KIND_COLOR.get(kind, EnemyBulletVfx.KIND_COLOR["red"])
		var r := lerpf(22.0, max_radius, ease_u)
		if show_pillar:
			var pw := lerpf(58.0, 14.0, u)
			draw_line(Vector2.ZERO, Vector2(0.0, -340.0), Color(col.r, col.g, col.b, 0.36 * fade), pw * 1.9, true)
			draw_line(Vector2.ZERO, Vector2(0.0, -320.0), Color(col.r, col.g, col.b, 0.72 * fade), pw, true)
			draw_line(Vector2.ZERO, Vector2(0.0, -300.0), Color(1.0, 1.0, 1.0, 0.90 * fade), pw * 0.35, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.22))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 36, Color(col.r, col.g, col.b, 0.88 * fade), lerpf(18.0, 4.0, u), true)
		draw_arc(Vector2.ZERO, r * 0.72, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.92 * fade), lerpf(8.0, 2.0, u), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for i in range(6):
			var ang := float(i) * (TAU / 6.0) + u * 0.45
			var sp_in := Vector2.from_angle(ang) * Vector2(r * 0.55, r * 0.14)
			var sp_out := Vector2.from_angle(ang) * Vector2(r * 1.06, r * 0.25)
			draw_line(sp_in, sp_out, Color(col.r, col.g, col.b, 0.85 * fade), 3.6, true)
			draw_circle(sp_out, 3.8 * fade + 1.0, Color(1.0, 1.0, 1.0, 0.92 * fade))
		EnemyBulletVfx.draw_orb(self, Vector2(0.0, -10.0), kind, lerpf(42.0, 14.0, u), Vector2.ZERO, _age * 8.0, fade * 0.85, false)


class BossEnergyBoltNode extends Node2D:
	var kind: String = "red" # 严禁使用 "gold"，保留黄色=可弹反语义
	var style: String = "PLASMA" # "PLASMA" | "CRESCENT"
	var vel: Vector2 = Vector2.LEFT * 620.0
	var damage: float = 34.0
	var bolt_size: float = 54.0
	var target_player: Node2D = null
	var _age: float = 0.0
	var _max_life: float = 2.3
	var _trail: Array[Vector2] = []

	static func spawn(
		parent: Node,
		world_pos: Vector2,
		p_vel: Vector2,
		p_dmg: float,
		p_kind: String,
		p_player: Node2D,
		p_style: String = "PLASMA",
		p_size: float = 54.0
	) -> void:
		if parent == null:
			return
		var b := BossEnergyBoltNode.new()
		b.global_position = world_pos
		b.vel = p_vel
		b.damage = p_dmg
		b.kind = "red" if p_kind == "gold" else p_kind
		b.target_player = p_player
		b.style = p_style
		b.bolt_size = p_size
		parent.add_child(b)

	func _ready() -> void:
		z_index = 41
		add_to_group("enemy_projectiles")

	func _physics_process(delta: float) -> void:
		_age += delta
		if _age >= _max_life:
			queue_free()
			return
		_trail.append(global_position)
		if _trail.size() > 8:
			_trail.pop_front()
		global_position += vel * delta
		if is_instance_valid(target_player):
			if not GameManager.is_ult_active and float(target_player.get("invuln_timer")) <= 0.0 and float(target_player.get("hp")) > 0.0:
				var p_c := target_player.global_position + Vector2(0.0, -45.0)
				if global_position.distance_to(p_c) <= 28.0:
					var push_x := signf(vel.x) if absf(vel.x) > 5.0 else -1.0
					if target_player.has_method("take_damage"):
						target_player.call("take_damage", damage, Vector2(push_x * 260.0, -180.0))
					var col: Color = EnemyBulletVfx.KIND_COLOR.get(kind, EnemyBulletVfx.KIND_COLOR["red"])
					VfxManager.spawn_pixelfx("hit_spark", global_position, 1.85)
					VfxManager.spawn_sparks(global_position, col, 10, 1.15)
					queue_free()
					return
		queue_redraw()

	func _draw() -> void:
		var col: Color = EnemyBulletVfx.KIND_COLOR.get(kind, EnemyBulletVfx.KIND_COLOR["red"])
		var n := _trail.size()
		if n >= 2:
			var inv := get_global_transform().affine_inverse()
			for i in range(1, n):
				var u := float(i) / float(n)
				var p0: Vector2 = inv * _trail[i - 1]
				var p1: Vector2 = inv * _trail[i]
				draw_line(p0, p1, Color(col.r, col.g, col.b, 0.42 * u), lerpf(2.0, 12.0, u), true)
				draw_line(p0, p1, Color(1.0, 1.0, 1.0, 0.65 * u), lerpf(0.8, 4.0, u), true)
		var ang := vel.angle()
		if style == "CRESCENT":
			EnemyBulletVfx.draw_crescent_wave(self, Vector2.ZERO, kind, bolt_size * 0.56, ang, col, _age * 6.0, 0.96)
		else:
			EnemyBulletVfx.draw_plasma(self, Vector2.ZERO, kind, bolt_size, ang, _age * 6.0, 0.98, true)
