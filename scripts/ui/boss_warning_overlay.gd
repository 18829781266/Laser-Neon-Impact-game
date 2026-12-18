extends CanvasLayer
class_name BossWarningOverlay
## 屏幕居中横向 Boss 登场红黑危险警示横幅条 (上下游行红黑斜纹警戒带 + 左右对称圆角[!]三角 + 醒目红色 WARNING，不遮挡上下战场)

signal warning_finished

var _canvas: WarningBannerCanvas
var _active: bool = false
var _elapsed: float = 0.0
var _duration: float = 2.15

func _ready() -> void:
	layer = 27
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	_canvas = WarningBannerCanvas.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)

func play_warning(duration: float = 2.15) -> void:
	_duration = maxf(0.6, duration)
	_elapsed = 0.0
	_active = true
	visible = true
	_canvas.t_time = 0.0
	_canvas.open_y = 0.02
	_canvas.alpha_mul = 0.0
	_canvas.queue_redraw()

func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	var t := _elapsed
	var dur := _duration
	var close_start := dur - 0.23

	var open_y := 1.0
	var alpha_m := 1.0
	if t < 0.16:
		var u := t / 0.16
		open_y = lerpf(0.04, 1.0, 1.0 - pow(1.0 - u, 3.0))
		alpha_m = clampf(u * 1.4, 0.0, 1.0)
	elif t >= close_start:
		var cu := clampf((t - close_start) / 0.23, 0.0, 1.0)
		open_y = lerpf(1.0, 0.02, cu * cu)
		alpha_m = 1.0 - cu

	_canvas.t_time = t
	_canvas.open_y = open_y
	_canvas.alpha_mul = alpha_m
	_canvas.queue_redraw()

	if t >= dur:
		_active = false
		visible = false
		warning_finished.emit()


class WarningBannerCanvas extends Control:
	var t_time: float = 0.0
	var open_y: float = 1.0
	var alpha_mul: float = 1.0

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 4.0 or h <= 4.0 or alpha_mul <= 0.01:
			return

		var s: float = minf(w / 1280.0, h / 720.0)
		var cx: float = w * 0.5
		var cy: float = h * 0.5
		var a: float = alpha_mul

		# 垂直快门缩放聚焦（在屏幕正中横带范围内张开/收束，不覆盖上下画面）
		draw_set_transform(Vector2(cx, cy), 0.0, Vector2(1.0, maxf(0.02, open_y)))
		var ox: float = -cx
		var half_h: float = 94.0 * s

		# 1. 横条上下边缘柔和投影（仅外延 16px，绝不遮挡上下方战场）
		var sh_steps: int = 6
		for i in range(sh_steps):
			var frac: float = float(sh_steps - i) / float(sh_steps)
			var sh_h: float = (16.0 * s) * frac / float(sh_steps)
			var sh_a: float = 0.065 * frac * a
			var y_top: float = -half_h - (16.0 * s) * (1.0 - float(i) / float(sh_steps))
			var y_bot: float = half_h + (16.0 * s) * (float(i) / float(sh_steps))
			draw_rect(Rect2(ox, y_top, w, sh_h + 1.0), Color(0.0, 0.0, 0.0, sh_a), true)
			draw_rect(Rect2(ox, y_bot, w, sh_h + 1.0), Color(0.0, 0.0, 0.0, sh_a), true)

		# 2. 横向警示条深红血色底幕 + 内核暗黑高对比区
		draw_rect(Rect2(ox, -half_h, w, half_h * 2.0), Color(0.20, 0.0, 0.01, 0.92 * a), true)
		draw_rect(Rect2(ox, -62.0 * s, w, 124.0 * s), Color(0.05, 0.0, 0.0, 0.72 * a), true)
		for i in range(4):
			var u: float = 1.0 - float(i) / 4.0
			var vw: float = w * (0.42 + 0.36 * u)
			var vh: float = (58.0 * s) * (0.55 + 0.45 * u)
			draw_rect(Rect2(-vw * 0.5, -vh, vw, vh * 2.0), Color(lerpf(0.02, 0.14, u), 0.0, 0.0, 0.14 * a), true)

		# 3. 上下流动红黑斜纹警示带 + 鲜红内侧分隔线
		var top_y0: float = -half_h
		var top_y1: float = -70.0 * s
		var bot_y0: float = 70.0 * s
		var bot_y1: float = half_h
		_draw_hazard_band(ox, w, top_y0, top_y1, t_time * 160.0, s, a, true)
		_draw_hazard_band(ox, w, bot_y0, bot_y1, -t_time * 160.0, s, a, false)

		# 4. 横条正中「[!] WARNING [!]」警示徽章 (同步高危高频闪烁)
		var pulse: float = 0.80 + 0.20 * (0.5 + 0.5 * sin(t_time * 17.5))
		var red_vivid := Color(0.98, 0.02, 0.02, a * pulse)
		var red_glow := Color(0.98, 0.02, 0.02, 0.24 * a * pulse)

		var font := CyberUiTheme.get_display_font()
		if font == null:
			font = CyberUiTheme.get_num_font()
		var font_sz: int = int(68.0 * s)
		var text_box_w: float = 420.0 * s
		var text_pos := Vector2(-text_box_w * 0.5, float(font_sz) * 0.35)
		draw_string_outline(font, text_pos, "WARNING", HORIZONTAL_ALIGNMENT_CENTER, text_box_w, font_sz, int(7.0 * s), red_glow)
		draw_string(font, text_pos, "WARNING", HORIZONTAL_ALIGNMENT_CENTER, text_box_w, font_sz, red_vivid)

		# 左右对称圆角三角形感叹号标志（按比例缩放入驻 125px 内框）
		_draw_warning_triangle(Vector2(-272.0 * s, 2.0 * s), s * 0.62, a, pulse)
		_draw_warning_triangle(Vector2(272.0 * s, 2.0 * s), s * 0.62, a, pulse)

		# 三次锁定蜂鸣对应三段扫描线、靶环和确认刻印，不做无意义乱闪。
		var lock_times := [0.10, 0.60, 1.10]
		for i in range(3):
			var lt: float = t_time - float(lock_times[i])
			var target := Vector2((-112.0 + i * 112.0) * s, 63.0 * s)
			if lt >= 0.0:
				var confirmed: float = 1.0 if lt < 0.24 else 0.42
				draw_arc(target, 13.0 * s, 0.0, TAU, 24, Color(1.0, 0.24, 0.16, a * confirmed), 1.8 * s, true)
				draw_line(target + Vector2(-21, 0) * s, target + Vector2(-8, 0) * s, red_vivid, 2.0 * s, true)
				draw_line(target + Vector2(8, 0) * s, target + Vector2(21, 0) * s, red_vivid, 2.0 * s, true)
				if lt < 0.24:
					var sweep_x: float = lerpf(ox, -ox, lt / 0.24)
					draw_line(Vector2(sweep_x, -58.0 * s), Vector2(sweep_x - 22.0 * s, 58.0 * s), Color(1.0, 0.18, 0.10, 0.34 * a), 2.0 * s, true)
					draw_arc(target, (13.0 + lt * 35.0) * s, 0.0, TAU, 24, Color(1.0, 0.42, 0.22, a * (1.0 - lt / 0.24)), 1.5 * s, true)
		if t_time >= 1.88:
			draw_line(Vector2(-226, 66) * s, Vector2(226, 66) * s, Color(1.0, 0.78, 0.45, a), 2.2 * s, true)

		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw_hazard_band(ox: float, w: float, y0: float, y1: float, scroll_x: float, s: float, a: float, is_top: bool) -> void:
		var red_col := Color(0.98, 0.015, 0.015, a)
		var black_col := Color(0.02, 0.0, 0.0, 0.98 * a)
		draw_rect(Rect2(ox, y0, w, y1 - y0), black_col, true)

		var stripe_w: float = 24.0 * s
		var period: float = 48.0 * s
		var slant: float = 18.0 * s
		var shift: float = fposmod(scroll_x * s, period)
		var sx: float = ox - period * 2.0 + shift
		while sx < ox + w + period * 2.0:
			var poly := PackedVector2Array([
				Vector2(sx + slant, y0),
				Vector2(sx + slant + stripe_w, y0),
				Vector2(sx + stripe_w, y1),
				Vector2(sx, y1),
			])
			draw_colored_polygon(poly, red_col)
			sx += period

		# 水平边线：外侧细红线 + 靠中心内侧分隔线
		var lw_outer: float = 2.2 * s
		var lw_inner: float = 3.2 * s
		draw_line(Vector2(ox, y0), Vector2(ox + w, y0), red_col, lw_outer, true)
		draw_line(Vector2(ox, y1), Vector2(ox + w, y1), red_col, lw_outer, true)
		var sep_y: float = (y1 + 7.5 * s) if is_top else (y0 - 7.5 * s)
		draw_line(Vector2(ox, sep_y), Vector2(ox + w, sep_y), red_col, lw_inner, true)

	func _draw_warning_triangle(center: Vector2, s: float, a: float, pulse: float) -> void:
		var red_vivid := Color(0.98, 0.02, 0.02, a * pulse)
		var black_ink := Color(0.02, 0.0, 0.0, a)
		var hw: float = 84.0 * s
		var th: float = 144.0 * s
		var top_p := center + Vector2(0.0, -th * 0.56)
		var br_p := center + Vector2(hw, th * 0.44)
		var bl_p := center + Vector2(-hw, th * 0.44)
		var tri_outer := PackedVector2Array([top_p, br_p, bl_p, top_p])

		# 1. 外层鲜红圆角三角框
		draw_polyline(tri_outer, red_vivid, 18.0 * s, true)
		draw_colored_polygon(PackedVector2Array([top_p, br_p, bl_p]), red_vivid)

		# 2. 内嵌粗黑描边三角槽
		var tri_mid := PackedVector2Array([
			center.lerp(top_p, 0.84),
			center.lerp(br_p, 0.84),
			center.lerp(bl_p, 0.84),
		])
		var tri_mid_cl := PackedVector2Array([tri_mid[0], tri_mid[1], tri_mid[2], tri_mid[0]])
		draw_polyline(tri_mid_cl, black_ink, 13.0 * s, true)
		draw_colored_polygon(tri_mid, black_ink)

		# 3. 内部高亮红色实心三角面板
		var tri_in := PackedVector2Array([
			center.lerp(top_p, 0.72),
			center.lerp(br_p, 0.72),
			center.lerp(bl_p, 0.72),
		])
		draw_colored_polygon(tri_in, red_vivid)

		# 4. 居中加粗黑色「！」感叹号
		var bar_top: float = center.y - 34.0 * s
		var bar_bot: float = center.y + 18.0 * s
		var bar_poly := PackedVector2Array([
			Vector2(center.x - 9.5 * s, bar_top),
			Vector2(center.x + 9.5 * s, bar_top),
			Vector2(center.x + 6.5 * s, bar_bot),
			Vector2(center.x - 6.5 * s, bar_bot),
		])
		draw_colored_polygon(bar_poly, black_ink)
		draw_circle(Vector2(center.x, bar_top), 9.5 * s, black_ink)
		draw_circle(Vector2(center.x, center.y + 39.0 * s), 9.2 * s, black_ink)
