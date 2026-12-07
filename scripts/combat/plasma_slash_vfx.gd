extends Node2D
class_name PlasmaSlashVfx
## 雷恩等离子霓虹巨剑像素弧形剑光特效 (agent-sprite-forge codeart2d 像素刀光 + 阶梯像素电弧残影)

var facing: float = 1.0
var combo_stage: int = 1 # 1: 下劈, 2: 上挑, 3: 重砸终结
var radius: float = 135.0
var _age: float = 0.0
var _duration: float = 0.28

func _ready() -> void:
	z_index = 36
	if combo_stage == 3:
		radius = 182.0
		_duration = 0.35

	# 挂载 agent-sprite-forge codeart2d 编译导出的描边像素刀光精灵动画
	var flip_x: bool = facing < 0.0
	if combo_stage == 1:
		VfxManager.spawn_forge_fx("forge_slash_arc", global_position + Vector2(facing * 26.0, 4.0), Vector2(2.85 * facing, 2.85), 0.0, Color(1.35, 1.15, 1.35, 1.0), 37)
	elif combo_stage == 2:
		# 二段逆向挑斩：垂直翻转像素刀光
		VfxManager.spawn_forge_fx("forge_slash_arc", global_position + Vector2(facing * 30.0, -6.0), Vector2(2.95 * facing, -2.95), -0.15 * facing, Color(1.2, 1.3, 1.4, 1.0), 37)
	else:
		# 三段裂地重劈：双层巨型交错像素剑弧
		VfxManager.spawn_forge_fx("forge_slash_arc", global_position + Vector2(facing * 44.0, -4.0), Vector2(3.85 * facing, 3.85), 0.12 * facing, Color(1.45, 1.2, 1.4, 1.0), 37)
		VfxManager.spawn_forge_fx("forge_slash_arc", global_position + Vector2(facing * 22.0, 8.0), Vector2(3.15 * facing, 3.15), -0.22 * facing, Color(0.85, 1.45, 1.55, 0.9), 36)
		if flip_x:
			pass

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
		var sz: float = 8.0 if (combo_stage == 3 and i % 2 == 0) else 4.0
		draw_rect(Rect2(px_pt - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), col)
