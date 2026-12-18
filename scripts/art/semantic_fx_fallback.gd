extends Node2D
class_name SemanticFxFallback
## 本地矢量语义特效：资源包不可用时仍保持攻击颜色、方向与轮廓可读。

var effect_key: String = "hit_spark"
var life: float = 0.58
var persistent: bool = false
var tint: Color = Color(0.3, 1.0, 1.2)
var age: float = 0.0
var seed_value: int = 17

func _ready() -> void:
	seed_value = int(absf(global_position.x * 7.0 + global_position.y * 13.0)) + 17

func _process(delta: float) -> void:
	age += delta
	if not persistent and age >= life:
		queue_free()
	queue_redraw()

func _draw() -> void:
	var phase := fposmod(age, 0.58) / 0.58 if persistent else clampf(age / maxf(life, 0.1), 0.0, 1.0)
	var fade := 1.0 if persistent else pow(1.0 - phase, 0.65)
	var col := tint
	var key := effect_key
	if key.contains("leech") or key.contains("echo"):
		col = Color(0.66, 0.36, 1.0)
	elif key.contains("barrel") or key.contains("ground_slam"):
		col = Color(1.0, 0.42, 0.13)
	elif key.contains("pickup"):
		col = Color(1.0, 0.86, 0.30)
	if key.contains("slash") or key.contains("cleave") or key.contains("uppercut"):
		_draw_slash(phase, col, fade)
	elif key.contains("chain") or key.contains("lightning") or key.contains("zap"):
		_draw_lightning(col, fade)
	elif key.contains("shield") or key.contains("lock") or key.contains("warp") or key.contains("echo"):
		_draw_ring(phase, col, fade)
	elif key.contains("proj_"):
		_draw_projectile(col, fade)
	elif key.contains("pickup"):
		_draw_star(col, fade)
	else:
		_draw_burst(phase, col, fade)

func _draw_burst(u: float, col: Color, fade: float) -> void:
	var r := lerpf(6.0, 38.0, u)
	draw_circle(Vector2.ZERO, r * 0.62, Color(col.r, col.g, col.b, fade * 0.12))
	draw_arc(Vector2.ZERO, r, -PI * 0.2, PI * 1.65, 36, Color(col.r, col.g, col.b, fade * 0.85), 2.8 * fade, true)
	draw_arc(Vector2.ZERO, r * 0.70, PI, TAU * 1.05, 32, Color(1.2, 1.3, 1.4, fade * 0.58), 1.8 * fade, true)
	for i in range(9):
		var a := i * TAU / 9.0 + seed_value * 0.13
		var dir := Vector2.from_angle(a)
		draw_line(dir * r * 0.42, dir * (r + 13 * (1.0 - u)), Color(col.r, col.g, col.b, fade), 1.8, true)
		draw_circle(dir * (r + 3), maxf(0.6, 2.2 * fade), Color(1.15, 1.25, 1.3, fade))

func _draw_slash(u: float, col: Color, fade: float) -> void:
	var sweep := lerpf(-0.9, 0.8, u)
	for i in range(3):
		var r := 23.0 + i * 4.0
		draw_arc(Vector2.ZERO, r, sweep - 1.0, sweep + 1.25, 28, Color(col.r, col.g, col.b, fade * (0.22 + i * 0.12)), 3.2 - i * 0.6, true)
	draw_arc(Vector2.ZERO, 28.0, sweep - 0.8, sweep + 0.7, 24, Color(1.2, 1.3, 1.4, fade), 1.6, true)

func _draw_lightning(col: Color, fade: float) -> void:
	for i in range(4):
		var a := i * TAU / 4.0 + sin(age * 7.0) * 0.3
		var dir := Vector2.from_angle(a)
		var side := dir.orthogonal()
		var pts := PackedVector2Array([dir * 3.0, dir * 13.0 + side * 6.0, dir * 22.0 - side * 4.0, dir * 35.0])
		draw_polyline(pts, Color(col.r, col.g, col.b, fade * 0.20), 5.0, true)
		draw_polyline(pts, Color(col.r, col.g, col.b, fade), 1.8, true)
		draw_line(pts[1], pts[2], Color(1.25, 1.35, 1.4, fade), 1.1, true)

func _draw_ring(u: float, col: Color, fade: float) -> void:
	var r := 18.0 + u * 12.0
	draw_arc(Vector2.ZERO, r, age, age + PI * 1.7, 32, Color(col.r, col.g, col.b, fade), 2.0, true)
	for i in range(3):
		var p := Vector2.from_angle(i * TAU / 3.0 + age) * r
		draw_line(p - Vector2(3, 0), p + Vector2(3, 0), Color(col.r, col.g, col.b, fade), 1.5, true)

func _draw_projectile(col: Color, fade: float) -> void:
	draw_line(Vector2(-18, 0), Vector2(4, 0), Color(col.r, col.g, col.b, fade * 0.4), 5, true)
	draw_colored_polygon(PackedVector2Array([Vector2(11, 0), Vector2(2, -4), Vector2(-7, 0), Vector2(2, 4)]), Color(col.r, col.g, col.b, fade))
	draw_line(Vector2(-3, 0), Vector2(8, 0), Color(1.2, 1.3, 1.4, fade), 1.8, true)

func _draw_star(col: Color, fade: float) -> void:
	var pts := PackedVector2Array()
	for i in range(8):
		pts.append(Vector2.from_angle(i * PI / 4.0) * (14.0 if i % 2 == 0 else 5.0))
	draw_colored_polygon(pts, Color(col.r, col.g, col.b, fade * 0.72))
