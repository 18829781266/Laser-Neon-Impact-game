extends Node2D
class_name StageIdentity
## 六地区建筑语言 + 25 关局部变体；只绘制背景，不新增碰撞或阻挡预警。

var arena_id: String = "A01"
var stage_id: String = "S01"
var accent := Color(0.2, 1.0, 1.0)
var t: float = 0.0
var variant: int = 0
var _vis_l: float = -100000.0 # 本帧可见横坐标区间 (含余量)，区间外建筑跳过绘制
var _vis_r: float = 100000.0
var _fast_bg: bool = false
var _redraw_accum: float = 0.0
var _last_cam_x: float = -99999.0
const INK := Color(0.045, 0.065, 0.12, 0.80)
const MID := Color(0.09, 0.13, 0.21, 0.88)

func _ready() -> void:
	variant = maxi(0, int(stage_id.trim_prefix("S")) - 1)
	_fast_bg = OS.has_feature("web") or OS.has_feature("mobile")

func _process(delta: float) -> void:
	t += delta
	if _fast_bg:
		_redraw_accum += delta
		var cam_x := (get_canvas_transform().affine_inverse() * Vector2.ZERO).x
		if absf(cam_x - _last_cam_x) >= 6.0 or _redraw_accum >= 0.10:
			_last_cam_x = cam_x
			_redraw_accum = 0.0
			queue_redraw()
		return
	queue_redraw()

func _box(x: float, y: float, w: float, h: float, col: Color, edge: Color) -> void:
	draw_rect(Rect2(x, y, w, h), col)
	draw_line(Vector2(x, y), Vector2(x + w, y), edge, 1.3)
	draw_line(Vector2(x, y), Vector2(x, y + h), edge.darkened(0.3), 1.0)
	# 中景立面分缝和铆接腰线，降低大块纯黑遮挡并保持远景层级。
	for yy in range(int(y + 42), int(y + h - 8), 64):
		draw_line(Vector2(x + 5, yy), Vector2(x + w - 5, yy), Color(edge.r, edge.g, edge.b, 0.18), 1)
	for xx in range(int(x + 26), int(x + w - 6), 76):
		draw_line(Vector2(xx, y + 5), Vector2(xx, y + h), Color(edge.r, edge.g, edge.b, 0.10), 1)

func _pipe(points: Array, width: float = 12.0, glow: Color = Color(0.30, 0.52, 0.66)) -> void:
	var p := PackedVector2Array(points)
	var aa := not _fast_bg
	draw_polyline(p, Color(0.02, 0.035, 0.06), width + 4, aa)
	draw_polyline(p, Color(0.16, 0.22, 0.29), width, aa)
	draw_polyline(p, glow, 1.5, aa)

func _ring(c: Vector2, r: float, col: Color, width: float = 3.0) -> void:
	var segs := 28 if _fast_bg else 64
	var aa := not _fast_bg
	draw_arc(c, r, 0.0, TAU, segs, Color(col.r, col.g, col.b, 0.12), width * 3, aa)
	draw_arc(c, r, t * 0.09, t * 0.09 + PI * 1.8, segs, col, width, aa)

func _windows(x: float, y: float, w: float, h: float, col: Color, spacing: float = 28.0) -> void:
	for xx in range(int(x + 12), int(x + w - 8), int(spacing)):
		for yy in range(int(y + 20), int(y + h - 10), 34):
			if (xx + yy + variant * 13) % 5 != 0:
				draw_rect(Rect2(xx, yy, 8, 3), Color(col.r, col.g, col.b, 0.22 + 0.08 * sin(t + xx)))

func _offscreen(x0: float, x1: float) -> bool:
	return x1 < _vis_l or x0 > _vis_r

func _draw() -> void:
	# 只画相机可见横坐标区间 (128px 余量覆盖镜头平滑/震屏的帧间移动)，画面效果不变
	var inv := get_canvas_transform().affine_inverse()
	var vp_size := get_viewport().get_visible_rect().size
	_vis_l = to_local(inv * Vector2.ZERO).x - 128.0
	_vis_r = to_local(inv * vp_size).x + 128.0
	var tint := Color(accent.r, accent.g, accent.b, 0.45)
	# 天际线消光，使人物、敌人与读招始终优先。
	var dim_l := maxf(-200.0, _vis_l)
	draw_rect(Rect2(dim_l, 0, minf(6600.0, _vis_r) - dim_l, 620), Color(0.015, 0.025, 0.07, 0.12))
	match arena_id:
		"A01": _city(tint)
		"A02": _factory(tint)
		"A03": _maglev(tint)
		"A04": _hive(tint)
		"A05": _storm(tint)
		"A06": _reactor(tint)
	# 各关施工编号与分区标记，让同地区关卡也有明确路线变化。
	for zone in range(4):
		var x := zone * 1650.0 + 1150.0
		if _offscreen(x - 150.0, x + 310.0):
			continue
		draw_line(Vector2(x - 150, 600), Vector2(x + 150, 600), Color(accent.r, accent.g, accent.b, 0.23), 2)
		draw_string(CyberUiTheme.get_num_font(), Vector2(x, 594), "%s // SECTOR %02d" % [stage_id, zone + 1], HORIZONTAL_ALIGNMENT_LEFT, 310, 15, Color(accent.r, accent.g, accent.b, 0.40))

func _city(col: Color) -> void:
	for i in range(20):
		var x := i * 340.0 - 100.0
		if _offscreen(x, x + 205.0):
			continue
		var h := 170.0 + float((i * 73 + variant * 31) % 170)
		_box(x, 485 - h, 205, h + 135, INK, Color(0.16, 0.24, 0.38))
		_windows(x, 485 - h, 205, h, col)
		_pipe([Vector2(x + 20, 480 - h), Vector2(x + 20, 360), Vector2(x + 155, 360), Vector2(x + 155, 615)], 8, col)
		var y := 420 - float(i % 3) * 54
		_box(x + 30, y, 138, 44, Color(0.035, 0.05, 0.10, 0.95), col)
		draw_string(CyberUiTheme.get_display_font(), Vector2(x + 40, y + 30), ["NOVA", "夜市 09", "PULSE", "SECTOR 7"][i % 4], HORIZONTAL_ALIGNMENT_LEFT, 122, 20, Color(accent.r, accent.g, accent.b, 0.72))
		draw_line(Vector2(x + 38, y + 35), Vector2(x + 151, y + 35), Color(1.0, 0.18, 0.58, 0.65), 2)

func _factory(col: Color) -> void:
	for i in range(14):
		var x := i * 470.0
		if _offscreen(x - 20.0, x + 410.0):
			continue
		_box(x, 390, 410, 230, INK, Color(0.25, 0.19, 0.18))
		for j in range(3):
			var cx := x + 65 + j * 127
			var h := 130 + float((i + j + variant) % 3) * 42
			_box(cx - 29, 420 - h, 58, h + 190, MID, Color(0.42, 0.28, 0.20))
			for yy in range(int(420 - h + 24), 564, 36):
				draw_line(Vector2(cx - 30, yy), Vector2(cx + 30, yy), Color(0.52, 0.36, 0.23), 3)
			draw_line(Vector2(cx, 420 - h), Vector2(cx, 398 - h), Color(1.0, 0.47, 0.16), 6)
		_pipe([Vector2(x - 20, 500), Vector2(x + 110, 500), Vector2(x + 110, 456), Vector2(x + 380, 456), Vector2(x + 380, 620)], 18, col)
		for s in range(5):
			draw_line(Vector2(x + 24 + s * 19, 580), Vector2(x + 36 + s * 19, 602), Color(0.83, 0.49, 0.15, 0.35), 6)
		draw_string(CyberUiTheme.get_num_font(), Vector2(x + 224, 425), "FOUNDRY // %02d" % (i + variant), HORIZONTAL_ALIGNMENT_LEFT, 160, 13, Color(1.0, 0.59, 0.25, 0.55))

func _maglev(col: Color) -> void:
	for i in range(10):
		var x := i * 690.0
		if _offscreen(x, x + 845.0):
			continue
		# 车顶流线型舱体、受电弓、轨道消隐线和远处风力机。
		var hull := PackedVector2Array([Vector2(x, 566), Vector2(x + 70, 520), Vector2(x + 560, 520), Vector2(x + 670, 572), Vector2(x + 640, 616), Vector2(x + 18, 616)])
		draw_colored_polygon(hull, Color(0.07, 0.14, 0.20, 0.94))
		draw_polyline(CyberUiTheme.close_poly(hull), col, 2, not _fast_bg)
		for w in range(7):
			_box(x + 98 + w * 65, 537, 49, 22, Color(0.05, 0.15, 0.24), Color(0.30, 0.87, 0.96, 0.45))
		_pipe([Vector2(x + 250, 520), Vector2(x + 300, 421), Vector2(x + 365, 520)], 7, col)
		_pipe([Vector2(x + 298, 421), Vector2(x + 394, 421)], 5, col)
		for k in range(3):
			var px := x + 85 + k * 242
			draw_line(Vector2(px, 448), Vector2(px, 157), Color(0.19, 0.31, 0.39), 7)
			var hub := Vector2(px, 175)
			for a in range(3):
				var dir := Vector2.from_angle(t * 0.24 + a * TAU / 3)
				draw_line(hub, hub + dir * 53, Color(0.44, 0.72, 0.75, 0.40), 3)
		for k in range(4):
			var yy := 120 + k * 81
			var off := fposmod(t * 550 + k * 90 + variant * 23, 680.0)
			draw_line(Vector2(x + off, yy), Vector2(x + off + 165, yy), Color(0.23, 0.92, 1.0, 0.20), 2)

func _hive(col: Color) -> void:
	for i in range(16):
		var x := i * 420.0
		if _offscreen(x, x + 355.0):
			continue
		_box(x, 140, 355, 480, INK, Color(0.15, 0.31, 0.28))
		for s in [-1.0, 1.0]:
			_box(x + 175 + s * 113, 70, 24, 550, MID, col)
		for row in range(5):
			for c in range(4):
				var p := Vector2(x + 72 + c * 70 + (row % 2) * 35, 195 + row * 73)
				var hex := PackedVector2Array()
				for v in range(6):
					hex.append(p + Vector2.from_angle(v * TAU / 6) * 31)
				draw_colored_polygon(hex, Color(0.05, 0.19, 0.16, 0.65))
				draw_polyline(CyberUiTheme.close_poly(hex), Color(col.r, col.g, col.b, 0.38), 1.5, not _fast_bg)
		var lift_y := 250 + sin(t * 0.4 + i) * 55
		_box(x + 100, lift_y, 165, 20, Color(0.18, 0.27, 0.28), col)
		draw_string(CyberUiTheme.get_num_font(), Vector2(x + 118, lift_y - 8), "LIFT %02d" % (i + variant), HORIZONTAL_ALIGNMENT_LEFT, 140, 13, Color(0.40, 1.0, 0.67, 0.7))

func _storm(col: Color) -> void:
	for i in range(13):
		var x := i * 530.0
		if _offscreen(x, x + 420.0):
			continue
		_box(x, 342, 420, 278, INK, Color(0.22, 0.19, 0.35))
		var cx := x + 210
		_box(cx - 60, 204, 120, 416, Color(0.055, 0.06, 0.13), Color(0.37, 0.30, 0.51))
		var roof := PackedVector2Array([Vector2(cx - 83, 210), Vector2(cx, 125), Vector2(cx + 83, 210)])
		draw_colored_polygon(roof, MID)
		draw_polyline(CyberUiTheme.close_poly(roof), col, 2, not _fast_bg)
		draw_line(Vector2(cx, 127), Vector2(cx, 63), Color(0.49, 0.46, 0.66), 4)
		core_clock(Vector2(cx, 277), 45, col, i + variant)
		for s in [-1.0, 1.0]:
			_pipe([Vector2(cx, 98), Vector2(cx + s * 85, 144), Vector2(cx + s * 174, 310)], 3, Color(0.40, 0.33, 0.55))
		draw_rect(Rect2(x + 18, 583, 375, 12), Color(col.r, col.g, col.b, 0.14))
		for r in range(4):
			draw_line(Vector2(x + 24 + r * 88, 594), Vector2(x + 64 + r * 88, 594), Color(0.65, 0.57, 1.0, 0.35), 2)

func core_clock(c: Vector2, r: float, col: Color, offset: int) -> void:
	draw_circle(c, r, Color(0.03, 0.04, 0.10))
	draw_arc(c, r, 0, TAU, 24 if _fast_bg else 40, Color(col.r, col.g, col.b, 0.68), 3, not _fast_bg)
	for i in range(12):
		var a := i * TAU / 12
		draw_line(c + Vector2.from_angle(a) * (r - 7), c + Vector2.from_angle(a) * r, col, 1.5)
	draw_line(c, c + Vector2.from_angle(t * 0.09 + offset) * (r - 12), col.lightened(0.35), 2)
	draw_line(c, c + Vector2(0, -r * 0.57), Color(0.75, 0.71, 0.93), 3)

func _reactor(col: Color) -> void:
	for i in range(8):
		var x := i * 850.0 + 280
		if _offscreen(x - 219.0, x + 219.0):
			continue
		var c := Vector2(x, 318)
		draw_circle(c, 165, Color(0.035, 0.035, 0.07, 0.95))
		_ring(c, 160, col, 8)
		_ring(c, 130, Color(1.0, 0.39, 0.15, 0.55), 4)
		for s in [-1.0, 1.0]:
			_box(x + s * 194 - 25, 110, 50, 510, MID, Color(0.38, 0.28, 0.27))
			_pipe([Vector2(x + s * 195, 180), Vector2(x + s * 140, 235), Vector2(x + s * 140, 620)], 17, col)
		draw_circle(c, 54 + sin(t * 2 + i) * 3, Color(1.0, 0.35, 0.09, 0.14))
		draw_circle(c, 33, Color(1.0, 0.56, 0.18, 0.25))
		draw_circle(c, 16, Color(1.4, 1.14, 0.57, 0.70))
		for j in range(8):
			var a := j * TAU / 8
			draw_line(c + Vector2.from_angle(a) * 66, c + Vector2.from_angle(a) * 117, Color(0.47, 0.31, 0.25), 8)
		draw_string(CyberUiTheme.get_display_font(), Vector2(x - 66, 531), "CORE %02d" % (i + 1 + variant), HORIZONTAL_ALIGNMENT_LEFT, 160, 18, Color(1.0, 0.70, 0.31, 0.6))
