extends Node2D
class_name EnemySpriteRefinement
## 以原始高精度像素动画为主体，仅补充兵种配色、轮廓与功能光效。
## 不再隐藏 AnimatedSprite2D，不修改碰撞、伤害或 AI 时序。

const POLISH_SHADER := preload("res://shaders/enemy_sprite_polish.gdshader")
const ACCENTS := {
	"E01": Color(1.00, 0.30, 0.22),
	"E02": Color(0.18, 0.82, 1.00),
	"E03": Color(1.00, 0.24, 0.66),
	"E04": Color(1.00, 0.72, 0.20),
	"E05": Color(0.22, 0.60, 1.00),
	"E06": Color(0.28, 1.00, 0.56),
	"E07": Color(0.75, 0.37, 1.00),
	"E08": Color(1.00, 0.24, 0.38),
}

static var _material_cache: Dictionary = {}

var host: EnemyBase = null
var code: String = ""
var sprite: AnimatedSprite2D = null
var polish: ShaderMaterial = null
var accent := Color.WHITE
var t: float = 0.0
var _last_visible: bool = true
var _last_facing: float = -1.0
var _needs_per_frame: bool = true

func _ready() -> void:
	z_index = 0
	accent = ACCENTS.get(code, Color(0.2, 0.9, 1.0))
	call_deferred("_apply_sprite_art")

func _apply_sprite_art() -> void:
	if not is_instance_valid(host):
		host = get_parent() as EnemyBase
	if not is_instance_valid(host) or not (host.sprite_node is AnimatedSprite2D):
		return
	sprite = host.sprite_node as AnimatedSprite2D
	if sprite.sprite_frames == null:
		return
	sprite.visible = true
	sprite.z_index = 1
	# Skip 5-tap outline/polish fragment shader on WebGL2/mobile for new pixel-art enemies so they batch cleanly
	if (OS.has_feature("web") or OS.has_feature("mobile")) and host.new_enemy_sprite_active:
		sprite.material = null
		_needs_per_frame = false
		queue_redraw()
		return
	var mat_key := "%s_%d" % [code, 1 if host.new_enemy_sprite_active else 0]
	if _material_cache.has(mat_key):
		polish = _material_cache[mat_key] as ShaderMaterial
	else:
		polish = ShaderMaterial.new()
		polish.shader = POLISH_SHADER
		polish.set_shader_parameter("accent", accent)
		# 新精灵本身已带兵种色，降低染色强度保留原色层次；旧 forge 外观维持原强度。
		var strength := 0.88 if code in ["E04", "E05", "E06"] else 0.76
		if host.new_enemy_sprite_active:
			strength = 0.32
		polish.set_shader_parameter("accent_strength", strength)
		_material_cache[mat_key] = polish
	sprite.material = polish
	# 新精灵自带完整发光/喷焰/护盾动画，仅 E02(盾牌发射点)与 E07/E08(朝向光点)随朝向低频刷新。
	_needs_per_frame = not host.new_enemy_sprite_active
	queue_redraw()

func _process(delta: float) -> void:
	if not is_instance_valid(host):
		return
	var vis := host.hp > 0 and not host.is_dead_ragdoll
	if vis != _last_visible:
		_last_visible = vis
		visible = vis
		if is_instance_valid(sprite):
			sprite.visible = vis
		queue_redraw()
	if not vis:
		return
	if _needs_per_frame:
		t += delta
		queue_redraw()
	elif absf(host.facing - _last_facing) > 0.1:
		_last_facing = host.facing
		queue_redraw()

func _ellipse(pos: Vector2, rx: float, ry: float, col: Color) -> void:
	draw_set_transform(pos, 0.0, Vector2(1.0, ry / maxf(rx, 0.01)))
	draw_circle(Vector2.ZERO, rx, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _soft_glow(pos: Vector2, radius: float, alpha: float = 0.08) -> void:
	draw_circle(pos, radius, Color(accent.r, accent.g, accent.b, alpha * 0.35))
	draw_circle(pos, radius * 0.72, Color(accent.r, accent.g, accent.b, alpha * 0.60))

func _core(pos: Vector2, radius: float) -> void:
	draw_circle(pos, radius * 2.0, Color(accent.r, accent.g, accent.b, 0.10))
	draw_circle(pos, radius, accent.darkened(0.12))
	draw_circle(pos + Vector2(-0.5, -0.7), radius * 0.46, Color(1.0, 0.98, 0.93, 0.90))

func _draw() -> void:
	if not is_instance_valid(host) or not visible:
		return
	var airborne := code in ["E01", "E06"]
	var shadow_width := 28.0 if airborne else (43.0 if code in ["E02", "E04", "E05"] else 31.0)
	_ellipse(Vector2(0, 3), shadow_width, 5.0, Color(0.005, 0.009, 0.022, 0.42))
	_ellipse(Vector2(0, 3), shadow_width * 0.75, 2.0, Color(accent.r, accent.g, accent.b, 0.10))
	_soft_glow(Vector2(0, -38 if airborne else -67), 42 if airborne else 51, 0.045)
	match code:
		"E01", "E06":
			if not host.new_enemy_sprite_active:
				_draw_thrusters()
		"E02":
			_draw_shield_emitter()
		"E03":
			_draw_blade_glints()
		"E04", "E05":
			_draw_weapon_capacitors()
		"E07":
			_draw_hound_spine()
		"E08":
			_draw_sniper_scope()

func _draw_thrusters() -> void:
	var hover_y := -38.0
	if is_instance_valid(sprite):
		hover_y = sprite.position.y
	for side in [-1.0, 1.0]:
		var origin := Vector2(side * 10.0, hover_y + 34.0)
		var length := 9.0 + sin(t * 19.0 + side) * 2.0
		draw_line(origin, origin + Vector2(side, length), Color(accent.r, accent.g, accent.b, 0.17), 8.0, true)
		draw_colored_polygon(PackedVector2Array([origin + Vector2(-2.5, 0), origin + Vector2(2.5, 0), origin + Vector2(0.5, length)]), Color(0.23, 0.75, 1.0, 0.65))
		draw_line(origin, origin + Vector2(0, length * 0.55), Color(0.82, 0.97, 1.0, 0.90), 1.8, true)
	if code == "E06":
		for i in range(3):
			var a := t * 0.75 + i * TAU / 3.0
			var p := Vector2(0, hover_y) + Vector2(cos(a) * 39, sin(a) * 13)
			draw_line(p, p + Vector2(0, 5), Color(accent.r, accent.g, accent.b, 0.24), 1.0, true)
			_core(p, 2.7)

func _draw_shield_emitter() -> void:
	var x := host.facing * 46.0
	_ellipse(Vector2(x, -62), 9, 47, Color(accent.r, accent.g, accent.b, 0.065))
	for y in [-101.0, -24.0]:
		draw_line(Vector2(x - 5, y), Vector2(x + 5, y), accent, 1.5, true)
		_core(Vector2(x, y), 2.2)
	if host.has_frontal_shield and host.stance_broken_timer <= 0:
		draw_line(Vector2(x, -91), Vector2(x, -34), Color(0.66, 0.94, 1.0, 0.38 + sin(t * 3) * 0.07), 1.0, true)

func _draw_blade_glints() -> void:
	for side in [-1.0, 1.0]:
		var tip := Vector2(host.facing * (30 + side * 14), -26 + side * 8)
		draw_line(tip - Vector2(4, 0), tip + Vector2(4, 0), Color(1.0, 0.64, 0.88, 0.70), 1.0, true)
		draw_line(tip - Vector2(0, 4), tip + Vector2(0, 4), Color(0.85, 0.95, 1.0, 0.80), 1.0, true)

func _draw_weapon_capacitors() -> void:
	var charge := 0.0
	if host.get("_windup") != null:
		charge = clampf(float(host.get("_windup")) / 0.72, 0.0, 1.0)
	var start := Vector2(host.facing * 24, -66 if code == "E05" else -56)
	for i in range(3):
		var p := start + Vector2(host.facing * i * 9, -i * 2 if code == "E05" else 0)
		var col := Color(accent.r, accent.g, accent.b, 0.50 + charge * 0.45)
		draw_arc(p, 4.5, -PI * 0.8, PI * 0.8, 12, col, 1.3, true)
	if charge > 0.05:
		_core(start + Vector2(host.facing * 29, -4 if code == "E05" else 0), 2.5 + charge * 2.0)

func _draw_hound_spine() -> void:
	if host.new_enemy_sprite_active:
		# 新猎犬精灵自带紫色磁链脊柱，仅保留沿背部的呼吸光点，避免旧三角/尾线悬浮错位。
		for i in range(3):
			_core(Vector2(host.facing * (-14 + i * 14), -54 + abs(i - 1) * 3), 1.6)
		return
	for i in range(3):
		var p := Vector2(-19 + i * 14, -62 + abs(i - 1) * 3)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-4, 4), p + Vector2(0, -5), p + Vector2(4, 4)]), accent.darkened(0.12))
	var tail := PackedVector2Array([Vector2(-host.facing * 30, -39), Vector2(-host.facing * 45, -49), Vector2(-host.facing * 55, -42 + sin(t * 7) * 4)])
	draw_polyline(tail, Color(0.13, 0.10, 0.23), 4.0, true)
	draw_polyline(tail, accent, 1.2, true)
	_core(tail[-1], 1.8)

func _draw_sniper_scope() -> void:
	var scope := Vector2(host.facing * 26, -84)
	_core(scope, 2.2)
	var muzzle := Vector2(host.facing * 58, -59)
	draw_line(muzzle - Vector2(host.facing * 5, 0), muzzle, Color(accent.r, accent.g, accent.b, 0.65), 1.4, true)
