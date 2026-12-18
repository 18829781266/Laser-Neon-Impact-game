extends Node2D
class_name EnemyArmorBurst
## 小怪原地爆甲：无尸体飞行、无整具旋转；碎片仅作视觉，不造成二次伤害。

var accent := Color(1.0, 0.28, 0.54)
var age: float = 0.0
var fragments: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
const DURATION := 0.68

func _ready() -> void:
	z_index = 46
	# 敌人在原坐标消失，爆心固定；只有能量、烟尘和小碎片向外扩散。
	VfxManager.spawn_pixelfx("barrel_boom", global_position, 0.72, false, 0.0, Color(1.22, 1.10, 1.02, 1.0), 45)
	VfxManager.spawn_pixelfx("crit_burst", global_position, 0.90, false, 0.0, Color(1.25, 1.15, 1.05, 1.0), 47)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(global_position.x * 13.0 + global_position.y * 17.0)) + 29
	for i in range(18):
		var a := rng.randf_range(-PI, PI)
		fragments.append({
			"v": Vector2.from_angle(a) * rng.randf_range(90.0, 225.0),
			"a": rng.randf_range(0.0, TAU),
			"s": rng.randf_range(3.5, 7.0),
			"spin": rng.randf_range(-11.0, 11.0),
		})
	for i in range(16):
		var dir := Vector2.from_angle(rng.randf_range(-PI, PI))
		sparks.append({"v": dir * rng.randf_range(180.0, 340.0), "len": rng.randf_range(5.0, 13.0)})

func _process(delta: float) -> void:
	age += delta
	for p in fragments:
		p["v"] = (p["v"] as Vector2) + Vector2(0, 460) * delta
		p["a"] = float(p["a"]) + float(p["spin"]) * delta
	if age >= DURATION:
		queue_free()
	queue_redraw()

func _draw() -> void:
	var u := clampf(age / DURATION, 0.0, 1.0)
	var fade := pow(1.0 - u, 0.85)
	var hot := exp(-age * 10.0)
	# 极短白色点火 → 橙黄高压核心 → 冷色电离环、金属破片和低压余烟。
	if age < 0.045:
		var flash := 1.0 - age / 0.045
		draw_circle(Vector2.ZERO, 14.0, Color(1.0, 0.94, 0.78, flash))
		for i in range(6):
			var dir := Vector2.from_angle(i * TAU / 6.0)
			draw_line(dir * 8, dir * (22 + age * 160), Color(1.0, 0.87, 0.60, flash), 2.2, true)
	var r := 7.0 + u * 52.0
	draw_circle(Vector2.ZERO, 15.0 * hot + 3, Color(1.0, 0.39, 0.08, 0.48 * hot))
	draw_circle(Vector2.ZERO, 6.5 * hot + 1, Color(1.0, 0.82, 0.32, hot))
	draw_arc(Vector2.ZERO, r, 0, TAU, 40, Color(accent.r, accent.g, accent.b, fade * 0.67), 2.8 * fade, true)
	draw_arc(Vector2.ZERO, r * 0.73, PI, PI * 2.8, 36, Color(1.0, 0.56, 0.20, fade * 0.72), 2.0, true)
	for s in sparks:
		var vel: Vector2 = s["v"]
		var pos := vel * age + Vector2(0, 160) * age * age
		var dir := vel.normalized()
		draw_line(pos, pos - dir * float(s["len"]) * fade, Color(1.0, 0.58, 0.15, fade), 1.7, true)
		draw_circle(pos, 1.2, Color(1.0, 0.89, 0.54, fade))
	for p in fragments:
		var v: Vector2 = p["v"]
		var pos := v * age
		var s := float(p["s"])
		var dir := Vector2.from_angle(float(p["a"]))
		var side := dir.orthogonal()
		var plate := PackedVector2Array([pos - dir * s - side * s * 0.55, pos + dir * s, pos + side * s * 0.55])
		draw_colored_polygon(plate, Color(0.25, 0.31, 0.39, fade))
		draw_polyline(CyberUiTheme.close_poly(plate), Color(0.59, 0.66, 0.72, fade), 1.0, true)
		draw_line(pos - dir * s, pos + dir * s, Color(1.0, 0.39, 0.12, hot * fade), 1.8, true)
	for i in range(5):
		var a := i * TAU / 5.0 + 0.4
		var pos := Vector2.from_angle(a) * (10 + age * 42) + Vector2(0, -age * 32)
		var smoke := clampf((age - 0.07) * 3.0, 0.0, 1.0) * (1.0 - u)
		draw_circle(pos, 4.0 + age * 12.0, Color(0.13, 0.12, 0.18, smoke * 0.30))
