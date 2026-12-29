extends Node2D
class_name PlasmaSlashVfx
## 雷恩等离子霓虹巨剑像素弧形剑光特效 (agent-sprite-forge codeart2d 像素刀光 + 阶梯像素电弧残影)

var facing: float = 1.0
var combo_stage: int = 1 # 1: 下劈, 2: 上挑, 3: 重砸终结
var element_mode: String = "" # "" | "ice" | "fire"
var radius: float = 135.0
var _age: float = 0.0
var _duration: float = 0.28

func _ready() -> void:
	z_index = 36
	if combo_stage == 3:
		radius = 182.0
		_duration = 0.35

	var tint_primary := Color(1.35, 1.15, 1.35, 1.0)
	var tint_alt := Color(1.2, 1.3, 1.4, 1.0)
	if element_mode == "ice":
		tint_primary = Color(0.32, 1.38, 1.72, 1.0)
		tint_alt = Color(0.65, 1.50, 1.80, 1.0)
	elif element_mode == "fire":
		tint_primary = Color(1.70, 0.64, 0.20, 1.0)
		tint_alt = Color(1.80, 0.92, 0.24, 1.0)

	# 每段攻击使用与其轨迹一致的独立像素帧动画，脚底锚点与原攻击判定保持一致。
	var flip_x: bool = facing < 0.0
	var feet_pos: Vector2 = global_position + Vector2(-facing * 18.0, 52.0)
	if combo_stage == 1:
		VfxManager.spawn_pixelfx("ryan_slash_1", feet_pos, 2.35, flip_x, 0.0, tint_primary, 37)
	elif combo_stage == 2:
		VfxManager.spawn_pixelfx("ryan_slash_2", feet_pos, 2.45, flip_x, -0.08 * facing, tint_alt, 37)
	else:
		VfxManager.spawn_pixelfx("ryan_cleave", feet_pos, 2.45, flip_x, 0.06 * facing, tint_primary, 37)
		VfxManager.spawn_pixelfx("ryan_slash_1", feet_pos + Vector2(facing * 22.0, -8.0), 1.85, flip_x, -0.12 * facing, tint_alt, 36)

func _process(delta: float) -> void:
	_age += delta
	if _age >= _duration:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	# 像素风离散方格剑气余烬颗粒 (严格整数4px网格对齐，杜绝矢量平滑多边形违和感)
	var p: float = clampf(_age / _duration, 0.0, 1.0)
	var alpha: float = (1.0 - p) * 0.85
	var start_ang: float = -1.25 if combo_stage != 2 else 1.15
	var end_ang: float = 1.05 if combo_stage != 2 else -1.20
	var count: int = 10 if combo_stage < 3 else 16
	for i in range(count):
		var u: float = float(i) / float(maxi(1, count - 1))
		if u > minf(1.0, p * 2.8):
			continue
		var ang: float = lerpf(start_ang, end_ang, u)
		var r_cur: float = radius * (0.82 + 0.22 * p)
		var raw_pt := Vector2(cos(ang) * facing, sin(ang)) * r_cur
		var px_pt := Vector2(snappedf(raw_pt.x, 4.0), snappedf(raw_pt.y, 4.0))
		var col := Color(0.0, 0.95, 1.0, alpha) if (i % 3 == 0) else Color(1.0, 0.22, 0.65, alpha)
		if element_mode == "ice":
			col = Color(0.82, 0.99, 1.0, alpha) if (i % 2 == 0) else Color(0.22, 0.86, 1.0, alpha)
		elif element_mode == "fire":
			col = Color(1.0, 0.88, 0.30, alpha) if (i % 2 == 0) else Color(1.0, 0.34, 0.12, alpha)
		var sz: float = 8.0 if (combo_stage == 3 and i % 2 == 0) else 4.0
		draw_rect(Rect2(px_pt - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), col)
