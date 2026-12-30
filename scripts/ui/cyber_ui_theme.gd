class_name CyberUiTheme
extends RefCounted
## 《霓虹冲击：Neon Breaker》统一赛博霓虹视觉系统与复用控件库
## - 提供高清晰度粗体中英文字体、统一切角/斜切装甲绘图工具、3D立体霓虹键帽、扫描线与发光扫光按钮

const COL_CYAN := Color(0.06, 0.95, 1.0, 1.0)
const COL_CYAN_SOFT := Color(0.28, 0.96, 1.0, 0.85)
const COL_PINK := Color(1.0, 0.20, 0.58, 1.0)
const COL_PINK_SOFT := Color(1.0, 0.42, 0.72, 0.90)
const COL_GOLD := Color(1.0, 0.84, 0.24, 1.0)
const COL_ORANGE := Color(1.0, 0.44, 0.18, 1.0)
const COL_PURPLE := Color(0.76, 0.34, 1.0, 1.0)
const COL_GREEN := Color(0.18, 0.96, 0.62, 1.0)

const COL_TEXT_PRI := Color(0.97, 0.985, 1.0, 1.0)
const COL_TEXT_SEC := Color(0.78, 0.86, 0.96, 0.94)
const COL_TEXT_MUTED := Color(0.56, 0.66, 0.80, 0.90)
const COL_OUTLINE := Color(0.02, 0.035, 0.09, 0.96)

const BUNDLED_CJK_FONT: FontFile = preload("res://assets/fonts/NotoSansSC-VF.ttf")

static var _font_display: Font = null
static var _font_ui: Font = null
static var _font_body: Font = null
static var _font_num: Font = null
static var _is_web: bool = OS.has_feature("web") or OS.has_feature("mobile")
static var _keycap_base_st: StyleBoxFlat = null
static var _keycap_cap_st: StyleBoxFlat = null

static func _make_cjk_variation(weight: int) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = BUNDLED_CJK_FONT
	fv.variation_opentype = {"wght": weight}
	return fv

static func get_display_font() -> Font:
	if _font_display == null:
		var cjk := _make_cjk_variation(800)
		if OS.has_feature("web"):
			_font_display = cjk
		else:
			var sf := SystemFont.new()
			sf.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "SimHei"])
			sf.font_weight = 800
			sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
			sf.fallbacks = [cjk]
			_font_display = sf
	return _font_display

static func get_ui_font() -> Font:
	if _font_ui == null:
		var cjk := _make_cjk_variation(700)
		if OS.has_feature("web"):
			_font_ui = cjk
		else:
			var sf := SystemFont.new()
			sf.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "SimHei"])
			sf.font_weight = 700
			sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
			sf.fallbacks = [cjk]
			_font_ui = sf
	return _font_ui

static func get_body_font() -> Font:
	if _font_body == null:
		var cjk := _make_cjk_variation(500)
		if OS.has_feature("web"):
			_font_body = cjk
		else:
			var sf := SystemFont.new()
			sf.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC"])
			sf.font_weight = 500
			sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			sf.fallbacks = [cjk]
			_font_body = sf
	return _font_body

static func get_num_font() -> Font:
	if _font_num == null:
		var cjk := _make_cjk_variation(700)
		if OS.has_feature("web"):
			_font_num = cjk
		else:
			var sf := SystemFont.new()
			sf.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Consolas", "Microsoft YaHei UI"])
			sf.font_weight = 700
			sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			sf.fallbacks = [cjk]
			_font_num = sf
	return _font_num

static func style_label(lbl: Label, font_size: int, col: Color = COL_TEXT_PRI, bold: bool = true, outline_px: int = 4) -> void:
	lbl.add_theme_font_override("font", get_ui_font() if bold else get_body_font())
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", col)
	if outline_px > 0:
		lbl.add_theme_color_override("font_outline_color", COL_OUTLINE)
		lbl.add_theme_constant_override("outline_size", outline_px)

static func style_num_label(lbl: Label, font_size: int, col: Color = COL_TEXT_PRI, outline_px: int = 4) -> void:
	lbl.add_theme_font_override("font", get_num_font())
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", col)
	if outline_px > 0:
		lbl.add_theme_color_override("font_outline_color", COL_OUTLINE)
		lbl.add_theme_constant_override("outline_size", outline_px)

static func make_chamfer_rect(rect: Rect2, tl: float, tr: float, br: float, bl: float) -> PackedVector2Array:
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	var pts := PackedVector2Array()
	if tl > 0.0:
		pts.append(Vector2(x0, y0 + tl))
		pts.append(Vector2(x0 + tl, y0))
	else:
		pts.append(Vector2(x0, y0))
	if tr > 0.0:
		pts.append(Vector2(x1 - tr, y0))
		pts.append(Vector2(x1, y0 + tr))
	else:
		pts.append(Vector2(x1, y0))
	if br > 0.0:
		pts.append(Vector2(x1, y1 - br))
		pts.append(Vector2(x1 - br, y1))
	else:
		pts.append(Vector2(x1, y1))
	if bl > 0.0:
		pts.append(Vector2(x0 + bl, y1))
		pts.append(Vector2(x0, y1 - bl))
	else:
		pts.append(Vector2(x0, y1))
	return pts

static func make_slanted_rect(rect: Rect2, skew_x: float) -> PackedVector2Array:
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	return PackedVector2Array([
		Vector2(x0 + skew_x, y0),
		Vector2(x1, y0),
		Vector2(x1 - skew_x, y1),
		Vector2(x0, y1),
	])

static func close_poly(pts: PackedVector2Array) -> PackedVector2Array:
	var cl := pts.duplicate()
	if cl.size() > 0:
		cl.append(cl[0])
	return cl

static func draw_cyber_poly(
	ci: CanvasItem,
	poly: PackedVector2Array,
	bg_col: Color,
	border_col: Color,
	glow_alpha: float = 0.22,
	border_w: float = 1.8
) -> void:
	ci.draw_colored_polygon(poly, bg_col)
	var cl := close_poly(poly)
	if _is_web:
		if glow_alpha > 0.005:
			ci.draw_polyline(cl, Color(border_col.r, border_col.g, border_col.b, glow_alpha), border_w * 2.4, false)
		ci.draw_polyline(cl, border_col, border_w, false)
		return
	if glow_alpha > 0.005:
		ci.draw_polyline(cl, Color(border_col.r, border_col.g, border_col.b, glow_alpha * 0.45), border_w * 4.5, true)
		ci.draw_polyline(cl, Color(border_col.r, border_col.g, border_col.b, glow_alpha), border_w * 2.2, true)
	ci.draw_polyline(cl, border_col, border_w, true)

static func draw_scanlines(ci: CanvasItem, rect: Rect2, col: Color = Color(0.4, 0.85, 1.0, 0.035), step: float = 4.0) -> void:
	if _is_web:
		return
	var y := rect.position.y + 2.0
	while y < rect.end.y - 1.0:
		ci.draw_line(Vector2(rect.position.x + 2.0, y), Vector2(rect.end.x - 2.0, y), col, 1.0)
		y += step

static func draw_corner_brackets(ci: CanvasItem, rect: Rect2, arm: float, col: Color, width: float = 1.8) -> void:
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	var aa := not _is_web
	ci.draw_polyline(PackedVector2Array([Vector2(x0, y0 + arm), Vector2(x0, y0), Vector2(x0 + arm, y0)]), col, width, aa)
	ci.draw_polyline(PackedVector2Array([Vector2(x1 - arm, y0), Vector2(x1, y0), Vector2(x1, y0 + arm)]), col, width, aa)
	ci.draw_polyline(PackedVector2Array([Vector2(x1, y1 - arm), Vector2(x1, y1), Vector2(x1 - arm, y1)]), col, width, aa)
	ci.draw_polyline(PackedVector2Array([Vector2(x0 + arm, y1), Vector2(x0, y1), Vector2(x0, y1 - arm)]), col, width, aa)

static func draw_hazard_stripes(ci: CanvasItem, x0: float, y0: float, count: int, stripe_w: float, gap: float, h: float, skew: float, col: Color, flip_x: bool = false) -> void:
	for i in range(count):
		if not flip_x:
			var sx := x0 + float(i) * (stripe_w + gap)
			ci.draw_colored_polygon(PackedVector2Array([
				Vector2(sx + skew, y0),
				Vector2(sx + skew + stripe_w, y0),
				Vector2(sx + stripe_w, y0 + h),
				Vector2(sx, y0 + h),
			]), col)
		else:
			var sx := x0 - float(i) * (stripe_w + gap)
			ci.draw_colored_polygon(PackedVector2Array([
				Vector2(sx - skew, y0),
				Vector2(sx - skew - stripe_w, y0),
				Vector2(sx - stripe_w, y0 + h),
				Vector2(sx, y0 + h),
			]), col)

static func draw_keycap(
	ci: CanvasItem,
	center: Vector2,
	sz: Vector2,
	label_txt: String,
	accent: Color = COL_CYAN,
	lit: bool = true,
	font_size: int = 11
) -> void:
	var r := Rect2(center - sz * 0.5, sz)
	# 底部 3D 立体阴影基座（缓存 StyleBoxFlat，避免每帧重复分配）
	if _keycap_base_st == null:
		_keycap_base_st = StyleBoxFlat.new()
		_keycap_base_st.bg_color = Color(0.015, 0.025, 0.06, 0.96)
		_keycap_base_st.corner_radius_top_left = 4
		_keycap_base_st.corner_radius_top_right = 4
		_keycap_base_st.corner_radius_bottom_left = 4
		_keycap_base_st.corner_radius_bottom_right = 4
	ci.draw_style_box(_keycap_base_st, Rect2(r.position + Vector2(0.0, 2.0), r.size))

	# 键帽主体
	if _keycap_cap_st == null:
		_keycap_cap_st = StyleBoxFlat.new()
		_keycap_cap_st.border_width_left = 1
		_keycap_cap_st.border_width_right = 1
		_keycap_cap_st.border_width_top = 1
		_keycap_cap_st.border_width_bottom = 2
		_keycap_cap_st.corner_radius_top_left = 4
		_keycap_cap_st.corner_radius_top_right = 4
		_keycap_cap_st.corner_radius_bottom_left = 4
		_keycap_cap_st.corner_radius_bottom_right = 4
	_keycap_cap_st.bg_color = Color(0.075, 0.115, 0.215, 0.97) if lit else Color(0.05, 0.07, 0.14, 0.90)
	_keycap_cap_st.border_color = Color(accent.r, accent.g, accent.b, 0.88 if lit else 0.35)
	ci.draw_style_box(_keycap_cap_st, r)

	# 顶部高光细线
	ci.draw_line(
		Vector2(r.position.x + 4.0, r.position.y + 1.5),
		Vector2(r.end.x - 4.0, r.position.y + 1.5),
		Color(1.0, 1.0, 1.0, 0.22 if lit else 0.08),
		1.0
	)

	var fnt := get_num_font()
	var txt_col := Color(0.98, 0.99, 1.0, 1.0) if lit else Color(0.62, 0.70, 0.82, 0.85)
	var baseline_y := r.position.y + sz.y * 0.5 + float(font_size) * 0.34
	ci.draw_string(fnt, Vector2(r.position.x, baseline_y), label_txt, HORIZONTAL_ALIGNMENT_CENTER, sz.x, font_size, txt_col)

static func draw_slanted_bar(
	ci: CanvasItem,
	x0: float,
	y0: float,
	w: float,
	h: float,
	skew_x: float,
	ratio: float,
	col: Color
) -> void:
	var actual_w := maxf(0.0, w * clampf(ratio, 0.0, 1.0))
	if actual_w <= 0.5:
		return
	var pts := PackedVector2Array([
		Vector2(x0 + skew_x, y0),
		Vector2(x0 + skew_x + actual_w, y0),
		Vector2(x0 + actual_w, y0 + h),
		Vector2(x0, y0 + h),
	])
	ci.draw_colored_polygon(pts, col)

static func draw_outlined_string(
	ci: CanvasItem,
	font: Font,
	pos: Vector2,
	text: String,
	align: HorizontalAlignment,
	width: float,
	font_size: int,
	col: Color,
	outline_col: Color = COL_OUTLINE,
	outline_size: int = 3
) -> void:
	if outline_size > 0:
		ci.draw_string_outline(font, pos, text, align, width, font_size, outline_size, outline_col)
	ci.draw_string(font, pos, text, align, width, font_size, col)


# =========================================================================
# 通用高级赛博交互按钮 (切角/斜切装甲框 + 悬停动态霓虹扫光 + 微弹反馈 + 键帽角标)
# =========================================================================
class CyberActionButton extends Control:
	signal pressed

	var text: String = "" :
		set(v):
			text = v
			queue_redraw()
	var sub_text: String = "" :
		set(v):
			sub_text = v
			queue_redraw()
	var key_hint: String = "" :
		set(v):
			key_hint = v
			queue_redraw()
	var accent: Color = COL_CYAN :
		set(v):
			accent = v
			queue_redraw()
	var primary_fill: bool = false :
		set(v):
			primary_fill = v
			queue_redraw()
	var show_accent_bar: bool = true :
		set(v):
			show_accent_bar = v
			queue_redraw()
	var slanted: bool = true
	var chamfer: float = 10.0
	var font_size: int = 16
	var disabled: bool = false :
		set(v):
			disabled = v
			mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
			queue_redraw()

	var _hovered: bool = false
	var _down: bool = false
	var _hover_t: float = 0.0
	var _sweep_t: float = -1.0
	var _pulse_t: float = 0.0

	func _init(
		p_text: String = "",
		p_accent: Color = COL_CYAN,
		p_primary: bool = false,
		p_font_size: int = 16
	) -> void:
		text = p_text
		accent = p_accent
		primary_fill = p_primary
		font_size = p_font_size
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _ready() -> void:
		mouse_entered.connect(_on_enter)
		mouse_exited.connect(_on_exit)

	func _on_enter() -> void:
		if disabled:
			return
		_hovered = true
		_sweep_t = 0.0
		if Engine.has_singleton("AudioSynth") or get_node_or_null("/root/AudioSynth") != null:
			AudioSynth.play_sfx("ui_hover", 0.96, 1.08, -7.0)
		queue_redraw()

	func _on_exit() -> void:
		_hovered = false
		_down = false
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if disabled:
			return
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mb := event as InputEventMouseButton
			if mb.pressed:
				_down = true
				accept_event()
				queue_redraw()
			else:
				var was_down := _down
				_down = false
				queue_redraw()
				if was_down and Rect2(Vector2.ZERO, size).has_point(mb.position):
					accept_event()
					pressed.emit()

	func _process(delta: float) -> void:
		_pulse_t += delta
		var target_h := 1.0 if (_hovered and not disabled) else 0.0
		if absf(_hover_t - target_h) > 0.005:
			_hover_t = move_toward(_hover_t, target_h, 7.5 * delta)
			queue_redraw()
		if _sweep_t >= 0.0:
			_sweep_t += delta * 2.6
			if _sweep_t > 1.35:
				_sweep_t = -1.0
			queue_redraw()
		elif primary_fill and not disabled:
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 2.0 or h <= 2.0:
			return
		var y_off := 1.5 if _down else 0.0
		var r := Rect2(0.0, y_off, w, h - y_off)
		var sk := minf(12.0, h * 0.28)
		var poly := CyberUiTheme.make_slanted_rect(r, sk) if slanted else CyberUiTheme.make_chamfer_rect(r, chamfer, chamfer * 0.4, chamfer, chamfer * 0.4)

		var eff_accent := Color(0.42, 0.48, 0.58, 0.65) if disabled else accent
		var bg: Color
		if disabled:
			bg = Color(0.05, 0.065, 0.11, 0.80)
		elif primary_fill:
			var pulse := 0.5 + 0.5 * sin(_pulse_t * 3.6)
			var base_p := Color(eff_accent.r * 0.24, eff_accent.g * 0.24, eff_accent.b * 0.28, 0.94)
			var hov_p := Color(eff_accent.r * 0.46, eff_accent.g * 0.44, eff_accent.b * 0.50, 0.98)
			bg = base_p.lerp(hov_p, clampf(_hover_t + pulse * 0.12, 0.0, 1.0))
		else:
			var base_s := Color(0.045, 0.072, 0.155, 0.88)
			var hov_s := Color(eff_accent.r * 0.28, eff_accent.g * 0.24, eff_accent.b * 0.34, 0.95)
			bg = base_s.lerp(hov_s, _hover_t)

		var border_col := eff_accent.lightened(0.24 * _hover_t) if not disabled else eff_accent
		var glow_a := (0.36 + 0.24 * _hover_t) if (primary_fill and not disabled) else (0.14 + 0.30 * _hover_t)
		if disabled:
			glow_a = 0.0
		CyberUiTheme.draw_cyber_poly(self, poly, bg, border_col, glow_a, 2.2 if (primary_fill or _hovered) else 1.5)

		# 左侧霓虹竖条装饰块
		if not disabled and show_accent_bar:
			var bar_x := (sk + 5.0) if slanted else 6.0
			var strip := PackedVector2Array([
				Vector2(bar_x, y_off + 6.0),
				Vector2(bar_x + 4.0, y_off + 6.0),
				Vector2(bar_x + 4.0 - (sk * 0.35 if slanted else 0.0), h - 6.0),
				Vector2(bar_x - (sk * 0.35 if slanted else 0.0), h - 6.0),
			])
			draw_colored_polygon(strip, eff_accent.lightened(0.15))

		# 悬停高光斜向扫光束
		if _sweep_t >= 0.0 and not disabled:
			var sx := lerpf(-40.0, w + 40.0, _sweep_t)
			var sw := 28.0
			var sweep_poly := PackedVector2Array([
				Vector2(clampf(sx + 14.0, sk, w), y_off + 2.0),
				Vector2(clampf(sx + 14.0 + sw, sk, w), y_off + 2.0),
				Vector2(clampf(sx + sw, 0.0, w - sk), h - 2.0),
				Vector2(clampf(sx, 0.0, w - sk), h - 2.0),
			])
			draw_colored_polygon(sweep_poly, Color(1.0, 1.0, 1.0, 0.18 * (1.0 - absf(_sweep_t - 0.55))))

		# 顶部微高光边
		draw_line(
			Vector2((sk if slanted else chamfer) + 4.0, y_off + 2.0),
			Vector2(w - 8.0, y_off + 2.0),
			Color(1.0, 1.0, 1.0, 0.14 + 0.12 * _hover_t),
			1.0
		)

		# 文字与可选键帽渲染
		var fnt := CyberUiTheme.get_ui_font()
		var txt_col := Color(0.55, 0.62, 0.72, 0.85) if disabled else CyberUiTheme.COL_TEXT_PRI
		var right_reserve := 0.0
		if key_hint != "":
			var kw := maxf(30.0, float(key_hint.length()) * 7.8 + 14.0)
			right_reserve = kw + 14.0
			CyberUiTheme.draw_keycap(
				self,
				Vector2(w - (sk if slanted else 6.0) - kw * 0.5 - 10.0, y_off + (h - y_off) * 0.5),
				Vector2(kw, 20.0),
				key_hint,
				eff_accent,
				not disabled,
				10
			)

		var left_pad := ((sk + 12.0) if slanted else 14.0) if (not disabled and show_accent_bar) else 10.0
		var right_pad := (right_reserve + 8.0) if key_hint != "" else 10.0
		var text_x := left_pad
		var text_w := maxf(20.0, w - left_pad - right_pad)
		if sub_text == "":
			var by := y_off + (h - y_off) * 0.5 + float(font_size) * 0.35
			CyberUiTheme.draw_outlined_string(self, fnt, Vector2(text_x, by), text, HORIZONTAL_ALIGNMENT_CENTER, text_w, font_size, txt_col, CyberUiTheme.COL_OUTLINE, 3)
		else:
			var by1 := y_off + (h - y_off) * 0.44 + float(font_size) * 0.25
			var by2 := y_off + (h - y_off) * 0.78 + 3.0
			CyberUiTheme.draw_outlined_string(self, fnt, Vector2(text_x, by1), text, HORIZONTAL_ALIGNMENT_CENTER, text_w, font_size, txt_col, CyberUiTheme.COL_OUTLINE, 3)
			draw_string(CyberUiTheme.get_body_font(), Vector2(text_x, by2), sub_text, HORIZONTAL_ALIGNMENT_CENTER, text_w, 11, eff_accent.lightened(0.22))
