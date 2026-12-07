extends CanvasLayer
class_name ChipSelectModal
## 赛博霓虹机甲风“选择升级芯片”三选一实时悬浮面板
## - 1:1 还原切角机甲外框 + 凸起顶冠标题栏 + 品红斜纹警示条 + 青/粉紫/金三色切角卡片
## - 每枚芯片均配备专属发光矢量徽章插画、斜切数字角标 [1][2][3]、数值高亮双行说明与【安装芯片 >>】按钮
## - 游戏全程不暂停、战斗继续进行，支持按 1 / 2 / 3 或鼠标点击卡片即时安装!

signal chip_chosen(chip_id: String)

const POD_W: float = 748.0
const POD_H: float = 306.0
const CARD_W: float = 224.0
const CARD_H: float = 222.0

const SLOT_THEMES: Array[Dictionary] = [
	{
		"accent": Color(0.04, 0.94, 1.0, 1.0),
		"hex": "#18f2ff",
		"glow": Color(0.0, 0.85, 1.0, 0.24),
		"header_bg": Color(0.03, 0.17, 0.24, 0.92),
	},
	{
		"accent": Color(0.92, 0.30, 0.97, 1.0),
		"hex": "#f25cff",
		"glow": Color(0.88, 0.22, 0.95, 0.24),
		"header_bg": Color(0.18, 0.05, 0.24, 0.92),
	},
	{
		"accent": Color(1.0, 0.80, 0.20, 1.0),
		"hex": "#ffd23f",
		"glow": Color(1.0, 0.72, 0.12, 0.24),
		"header_bg": Color(0.22, 0.16, 0.04, 0.92),
	}
]

var _pod_frame: CyberPodFrame
var _cards_hbox: HBoxContainer
var _current_options: Array[Dictionary] = []

func _ready() -> void:
	layer = 26
	visible = false
	_build_ui()

func _unhandled_input(event: InputEvent) -> void:
	if not visible or _current_options.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: Key = (event as InputEventKey).physical_keycode
		if (k == KEY_1 or k == KEY_KP_1) and _current_options.size() >= 1:
			_select_option(0)
			get_viewport().set_input_as_handled()
		elif (k == KEY_2 or k == KEY_KP_2) and _current_options.size() >= 2:
			_select_option(1)
			get_viewport().set_input_as_handled()
		elif (k == KEY_3 or k == KEY_KP_3) and _current_options.size() >= 3:
			_select_option(2)
			get_viewport().set_input_as_handled()

func _build_ui() -> void:
	# 顶部居中自适应锚点 (避开 y=12..60 的战区灯牌，完整露出下方战场与角色!)
	_pod_frame = CyberPodFrame.new()
	_pod_frame.anchor_left = 0.5
	_pod_frame.anchor_right = 0.5
	_pod_frame.anchor_top = 0.0
	_pod_frame.anchor_bottom = 0.0
	_pod_frame.offset_left = -POD_W * 0.5
	_pod_frame.offset_right = POD_W * 0.5
	_pod_frame.offset_top = 68.0
	_pod_frame.offset_bottom = 68.0 + POD_H
	_pod_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pod_frame)

	var title_lbl := Label.new()
	title_lbl.text = "选择升级芯片"
	title_lbl.position = Vector2(0.0, 5.0)
	title_lbl.size = Vector2(POD_W, 30.0)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_lbl.add_theme_font_override("font", CyberUiTheme.get_display_font())
	title_lbl.add_theme_font_size_override("font_size", 21)
	title_lbl.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.12))
	title_lbl.add_theme_constant_override("outline_size", 5)
	_pod_frame.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "按 [ 1 / 2 / 3 ] 或点击卡片即时安装  ·  战斗全程不暂停"
	sub_lbl.position = Vector2(0.0, 38.0)
	sub_lbl.size = Vector2(POD_W, 20.0)
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	CyberUiTheme.style_label(sub_lbl, 12, Color(0.74, 0.84, 0.96, 0.96), false, 2)
	_pod_frame.add_child(sub_lbl)

	_cards_hbox = HBoxContainer.new()
	_cards_hbox.position = Vector2(22.0, 66.0)
	_cards_hbox.size = Vector2(POD_W - 44.0, CARD_H)
	_cards_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cards_hbox.add_theme_constant_override("separation", 16)
	_pod_frame.add_child(_cards_hbox)

func open_three_choices() -> void:
	for ch in _cards_hbox.get_children():
		ch.queue_free()

	_current_options = SaveManager.roll_three_chips()
	for i in range(_current_options.size()):
		var theme_cfg: Dictionary = SLOT_THEMES[i % SLOT_THEMES.size()]
		var card := CyberChipCard.new()
		card.setup_card(_current_options[i], i, theme_cfg)
		var pick_idx: int = i
		card.card_clicked.connect(func() -> void: _select_option(pick_idx))
		_cards_hbox.add_child(card)

	visible = true
	_pod_frame.offset_top = 42.0
	_pod_frame.offset_bottom = 42.0 + POD_H
	_pod_frame.modulate.a = 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_pod_frame, "offset_top", 68.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_pod_frame, "offset_bottom", 68.0 + POD_H, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_pod_frame, "modulate:a", 1.0, 0.16)
	AudioSynth.play_sfx("powerup", 0.95, 1.05, -3.5)

func _select_option(idx: int) -> void:
	if idx < 0 or idx >= _current_options.size():
		return
	var cid: String = str(_current_options[idx]["id"])
	_current_options.clear()
	SaveManager.grant_run_chip(cid)
	AudioSynth.play_sfx("powerup", 1.08, 1.18, -2.0)
	visible = false
	chip_chosen.emit(cid)


# =========================================================================
# 外层科幻切角机甲外框 (凸起顶冠 + 青蓝双层霓虹光边 + 左右品红斜纹警示条 + 光点电路线)
# =========================================================================
class CyberPodFrame extends Control:
	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var c: float = 18.0
		var tab_b0: float = w * 0.5 - 146.0
		var tab_t0: float = w * 0.5 - 128.0
		var tab_t1: float = w * 0.5 + 128.0
		var tab_b1: float = w * 0.5 + 146.0
		var sh_y: float = 15.0

		var poly := PackedVector2Array([
			Vector2(0.0, sh_y + c),
			Vector2(c, sh_y),
			Vector2(tab_b0, sh_y),
			Vector2(tab_t0, 0.0),
			Vector2(tab_t1, 0.0),
			Vector2(tab_b1, sh_y),
			Vector2(w - c, sh_y),
			Vector2(w, sh_y + c),
			Vector2(w, h - c),
			Vector2(w - c, h),
			Vector2(c, h),
			Vector2(0.0, h - c),
		])
		var closed := poly.duplicate()
		closed.append(poly[0])

		# 深邃半透明赛博暗蓝底板
		draw_colored_polygon(poly, Color(0.032, 0.048, 0.118, 0.94))
		CyberUiTheme.draw_scanlines(self, Rect2(14.0, 20.0, w - 28.0, h - 28.0), Color(0.35, 0.85, 1.0, 0.028), 4.0)

		# 内置微弱科技感装饰细框
		draw_rect(Rect2(14.0, 58.0, w - 28.0, h - 70.0), Color(0.02, 0.035, 0.085, 0.55), true)

		# 外发光与青色主装甲描边
		draw_polyline(closed, Color(0.0, 0.88, 1.0, 0.16), 8.0, true)
		draw_polyline(closed, Color(0.0, 0.92, 1.0, 0.34), 4.0, true)
		draw_polyline(closed, Color(0.05, 0.95, 1.0, 0.96), 2.0, true)

		# 标题两侧水平延伸青色电路线 + 发光圆点
		var dot_y: float = 22.0
		var left_dot := Vector2(w * 0.5 - 92.0, dot_y)
		var right_dot := Vector2(w * 0.5 + 92.0, dot_y)
		draw_line(Vector2(78.0, dot_y), left_dot - Vector2(6.0, 0.0), Color(0.0, 0.88, 1.0, 0.62), 1.5, true)
		draw_line(right_dot + Vector2(6.0, 0.0), Vector2(w - 78.0, dot_y), Color(0.0, 0.88, 1.0, 0.62), 1.5, true)
		for dp in [left_dot, right_dot]:
			var p: Vector2 = dp as Vector2
			draw_circle(p, 5.5, Color(0.0, 0.92, 1.0, 0.30))
			draw_circle(p, 2.8, Color(0.65, 0.99, 1.0, 0.98))

		# 左上与右上 4 道斜切品红霓虹警示条 (//// 与 \\\\)
		var stripe_col := Color(0.96, 0.20, 0.82, 0.95)
		for s_i in range(4):
			var lx: float = 24.0 + float(s_i) * 10.5
			var l_pts := PackedVector2Array([
				Vector2(lx + 5.0, 21.0),
				Vector2(lx + 11.5, 21.0),
				Vector2(lx + 6.5, 29.0),
				Vector2(lx, 29.0),
			])
			draw_colored_polygon(l_pts, stripe_col)

			var rx: float = w - 24.0 - float(s_i) * 10.5
			var r_pts := PackedVector2Array([
				Vector2(rx - 5.0, 21.0),
				Vector2(rx - 11.5, 21.0),
				Vector2(rx - 6.5, 29.0),
				Vector2(rx, 29.0),
			])
			draw_colored_polygon(r_pts, stripe_col)

		# 四角双层斜切科技角标护翼
		var tick_col := Color(0.05, 0.94, 1.0, 0.85)
		draw_polyline(PackedVector2Array([Vector2(5.0, h - 26.0), Vector2(5.0, h - 16.0), Vector2(18.0, h - 4.0), Vector2(32.0, h - 4.0)]), tick_col, 1.5, true)
		draw_polyline(PackedVector2Array([Vector2(w - 5.0, h - 26.0), Vector2(w - 5.0, h - 16.0), Vector2(w - 18.0, h - 4.0), Vector2(w - 32.0, h - 4.0)]), tick_col, 1.5, true)


# =========================================================================
# 单张切角升级芯片卡 (含斜切序号牌 + 专属发光插画 + 数值高亮说明 + 安装芯片>>按钮)
# =========================================================================
class CyberChipCard extends Control:
	signal card_clicked

	var _opt: Dictionary = {}
	var _slot_idx: int = 0
	var _accent: Color = Color(0.04, 0.94, 1.0)
	var _glow: Color = Color(0.0, 0.85, 1.0, 0.24)
	var _header_bg: Color = Color(0.03, 0.17, 0.24, 0.92)
	var _hex: String = "#18f2ff"
	var _hovered: bool = false
	var _btn_hovered: bool = false

	func setup_card(opt: Dictionary, idx: int, theme_cfg: Dictionary) -> void:
		_opt = opt
		_slot_idx = idx
		_accent = theme_cfg["accent"] as Color
		_glow = theme_cfg["glow"] as Color
		_header_bg = theme_cfg["header_bg"] as Color
		_hex = str(theme_cfg["hex"])

		custom_minimum_size = Vector2(CARD_W, CARD_H)
		size = Vector2(CARD_W, CARD_H)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

		mouse_entered.connect(func() -> void:
			_hovered = true
			AudioSynth.play_sfx("ui_hover", 0.98, 1.06, -6.0)
			queue_redraw()
		)
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw()
		)

		_build_labels_and_button()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			card_clicked.emit()

	func _build_labels_and_button() -> void:
		# 左上角类型标签 (紧随矢量分类小图标右侧)
		var tag_lbl := Label.new()
		tag_lbl.text = str(_opt.get("tag", "芯片质变"))
		tag_lbl.position = Vector2(30.0, 7.0)
		tag_lbl.size = Vector2(138.0, 18.0)
		tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_lbl.add_theme_font_override("font", CyberUiTheme.get_ui_font())
		tag_lbl.add_theme_font_size_override("font_size", 12)
		tag_lbl.add_theme_color_override("font_color", Color(0.86, 0.93, 1.0))
		add_child(tag_lbl)

		# 右上角斜切色块内的深色粗体数字 1 / 2 / 3
		var num_lbl := Label.new()
		num_lbl.text = str(_slot_idx + 1)
		num_lbl.position = Vector2(CARD_W - 41.0, 5.0)
		num_lbl.size = Vector2(30.0, 20.0)
		num_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		num_lbl.add_theme_font_override("font", CyberUiTheme.get_num_font())
		num_lbl.add_theme_font_size_override("font_size", 14)
		num_lbl.add_theme_color_override("font_color", Color(0.04, 0.06, 0.12))
		num_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.12))
		num_lbl.add_theme_constant_override("outline_size", 1)
		add_child(num_lbl)

		# 居中主题色大标题
		var title_lbl := Label.new()
		title_lbl.text = str(_opt.get("title", ""))
		title_lbl.position = Vector2(8.0, 32.0)
		title_lbl.size = Vector2(CARD_W - 16.0, 26.0)
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_lbl.clip_text = true
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_lbl.add_theme_font_override("font", CyberUiTheme.get_display_font())
		title_lbl.add_theme_font_size_override("font_size", 18)
		title_lbl.add_theme_color_override("font_color", _accent.lightened(0.08))
		title_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.11))
		title_lbl.add_theme_constant_override("outline_size", 4)
		add_child(title_lbl)

		# 中下部双行居中富文本说明 (关键数值自动着主题高亮色，绝不溢出!)
		var desc_rt := RichTextLabel.new()
		desc_rt.bbcode_enabled = true
		desc_rt.scroll_active = false
		desc_rt.fit_content = false
		desc_rt.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		desc_rt.position = Vector2(12.0, 134.0)
		desc_rt.size = Vector2(CARD_W - 24.0, 40.0)
		desc_rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		desc_rt.add_theme_font_override("normal_font", CyberUiTheme.get_body_font())
		desc_rt.add_theme_font_override("bold_font", CyberUiTheme.get_ui_font())
		desc_rt.add_theme_font_size_override("normal_font_size", 12)
		desc_rt.add_theme_font_size_override("bold_font_size", 12)
		desc_rt.add_theme_color_override("default_color", Color(0.91, 0.95, 0.99))
		desc_rt.add_theme_constant_override("line_separation", 3)
		var tpl: String = str(_opt.get("card_bbcode", str(_opt.get("desc", ""))))
		desc_rt.text = "[center]" + tpl.replace("{c}", _hex) + "[/center]"
		add_child(desc_rt)

		# 底部【安装芯片   >>】描边圆角按钮
		var btn := Button.new()
		btn.text = ""
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.position = Vector2(16.0, 179.0)
		btn.size = Vector2(CARD_W - 32.0, 31.0)
		btn.mouse_entered.connect(func() -> void:
			_btn_hovered = true
			_hovered = true
			queue_redraw()
		)
		btn.mouse_exited.connect(func() -> void:
			_btn_hovered = false
			queue_redraw()
		)
		btn.pressed.connect(func() -> void: card_clicked.emit())
		add_child(btn)

		var btn_txt := Label.new()
		btn_txt.text = "安装芯片"
		btn_txt.position = Vector2(0.0, 4.0)
		btn_txt.size = Vector2(CARD_W - 32.0, 24.0)
		btn_txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn_txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn_txt.add_theme_font_override("font", CyberUiTheme.get_ui_font())
		btn_txt.add_theme_font_size_override("font_size", 14)
		btn_txt.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
		btn.add_child(btn_txt)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var c: float = 10.0

		var card_poly := PackedVector2Array([
			Vector2(0.0, c),
			Vector2(c, 0.0),
			Vector2(w - c, 0.0),
			Vector2(w, c),
			Vector2(w, h - c),
			Vector2(w - c, h),
			Vector2(c, h),
			Vector2(0.0, h - c),
		])
		var closed := card_poly.duplicate()
		closed.append(card_poly[0])

		# 卡片深蓝底板 (悬停时微亮)
		var base_col := Color(0.068, 0.098, 0.185, 0.97) if _hovered else Color(0.048, 0.072, 0.142, 0.96)
		draw_colored_polygon(card_poly, base_col)

		# 顶部切角属性横条底衬
		var head_poly := PackedVector2Array([
			Vector2(1.5, c + 0.5),
			Vector2(c + 0.5, 1.5),
			Vector2(w - c - 0.5, 1.5),
			Vector2(w - 1.5, c + 0.5),
			Vector2(w - 1.5, 29.0),
			Vector2(1.5, 29.0),
		])
		draw_colored_polygon(head_poly, _header_bg)
		draw_line(Vector2(10.0, 29.0), Vector2(w - 10.0, 29.0), Color(_accent.r, _accent.g, _accent.b, 0.25), 1.0)

		# 外发光与切角霓虹边框
		var glow_a: float = 0.42 if _hovered else 0.22
		draw_polyline(closed, Color(_accent.r, _accent.g, _accent.b, glow_a), 5.5 if _hovered else 4.0, true)
		draw_polyline(closed, _accent.lightened(0.15) if _hovered else _accent, 2.0 if _hovered else 1.6, true)

		# 右上角平行四边形斜切序号角标 (1 / 2 / 3)
		var bx0: float = w - 42.0
		var bx1: float = w - 10.0
		var badge_poly := PackedVector2Array([
			Vector2(bx0 + 6.0, 5.0),
			Vector2(bx1, 5.0),
			Vector2(bx1 - 6.0, 24.0),
			Vector2(bx0, 24.0),
		])
		draw_colored_polygon(badge_poly, _accent)

		# 左上角分类小图标
		_draw_tag_mini_icon(str(_opt.get("id", "")), Vector2(19.0, 16.0))

		# 中央高辨识度发光芯片插画 (y: 62..130, 中心 (w*0.5, 96))
		_draw_chip_illustration(str(_opt.get("id", "")), Vector2(w * 0.5, 96.0))

		# 底部【安装芯片   >>】描边圆角框 + 双箭头
		var btn_rect := Rect2(16.0, 179.0, w - 32.0, 31.0)
		var btn_st := StyleBoxFlat.new()
		btn_st.bg_color = Color(_accent.r, _accent.g, _accent.b, 0.24 if (_btn_hovered or _hovered) else 0.08)
		btn_st.border_color = _accent.lightened(0.20) if (_btn_hovered or _hovered) else _accent
		btn_st.border_width_left = 2
		btn_st.border_width_right = 2
		btn_st.border_width_top = 2
		btn_st.border_width_bottom = 2
		btn_st.corner_radius_top_left = 6
		btn_st.corner_radius_top_right = 6
		btn_st.corner_radius_bottom_left = 6
		btn_st.corner_radius_bottom_right = 6
		draw_style_box(btn_st, btn_rect)

		# 右侧双箭头 >>
		var chev_x: float = w - 40.0
		var chev_y: float = 194.5
		for c_i in range(2):
			var ox: float = chev_x + float(c_i) * 6.5
			var c_pts := PackedVector2Array([
				Vector2(ox - 3.5, chev_y - 4.8),
				Vector2(ox + 1.5, chev_y),
				Vector2(ox - 3.5, chev_y + 4.8),
			])
			draw_polyline(c_pts, _accent.lightened(0.12), 2.0, true)

	func _draw_tag_mini_icon(chip_id: String, c: Vector2) -> void:
		match chip_id:
			"prism_split", "exec_overclock":
				# 准星图标
				draw_arc(c, 5.0, 0.0, TAU, 18, _accent, 1.5, true)
				draw_circle(c, 1.6, _accent)
				draw_line(c + Vector2(-7.5, 0.0), c + Vector2(-3.5, 0.0), _accent, 1.4, true)
				draw_line(c + Vector2(3.5, 0.0), c + Vector2(7.5, 0.0), _accent, 1.4, true)
				draw_line(c + Vector2(0.0, -7.5), c + Vector2(0.0, -3.5), _accent, 1.4, true)
				draw_line(c + Vector2(0.0, 3.5), c + Vector2(0.0, 7.5), _accent, 1.4, true)
			"phantom_echo", "grav_thruster":
				# 双折线推进剪头 >>
				for k in range(2):
					var kx: float = c.x - 3.5 + float(k) * 5.0
					draw_polyline(PackedVector2Array([Vector2(kx - 2.5, c.y - 4.2), Vector2(kx + 2.0, c.y), Vector2(kx - 2.5, c.y + 4.2)]), _accent, 1.8, true)
			"ult_dynamo":
				# 皇冠 / 觉醒星徽
				var cr := PackedVector2Array([
					c + Vector2(-6.0, 4.0),
					c + Vector2(-6.5, -3.0),
					c + Vector2(-2.5, 0.5),
					c + Vector2(0.0, -5.0),
					c + Vector2(2.5, 0.5),
					c + Vector2(6.5, -3.0),
					c + Vector2(6.0, 4.0),
				])
				draw_colored_polygon(cr, _accent)
			_:
				# 闪电 / 核心菱形徽记
				var dm := PackedVector2Array([
					c + Vector2(0.0, -6.0),
					c + Vector2(5.5, 0.0),
					c + Vector2(0.0, 6.0),
					c + Vector2(-5.5, 0.0),
				])
				draw_colored_polygon(dm, _accent)

	func _draw_tilted_ellipse(center: Vector2, rx: float, ry: float, tilt: float, a0: float, a1: float, col: Color, width: float) -> void:
		var steps: int = 36
		var pts := PackedVector2Array()
		for i in range(steps + 1):
			var a: float = lerpf(a0, a1, float(i) / float(steps))
			var local_p := Vector2(cos(a) * rx, sin(a) * ry).rotated(tilt)
			pts.append(center + local_p)
		draw_polyline(pts, col, width, true)

	func _draw_arrow_ray(p0: Vector2, p1: Vector2, col: Color, core_col: Color) -> void:
		draw_line(p0, p1, Color(col.r, col.g, col.b, 0.28), 8.0, true)
		draw_line(p0, p1, col, 3.2, true)
		draw_line(p0, p1, core_col, 1.4, true)
		var dir: Vector2 = (p1 - p0).normalized()
		var nrm := Vector2(-dir.y, dir.x)
		var tip := p1 + dir * 3.0
		var head := PackedVector2Array([
			tip,
			p1 - dir * 9.5 + nrm * 5.8,
			p1 - dir * 6.5,
			p1 - dir * 9.5 - nrm * 5.8,
		])
		draw_colored_polygon(head, core_col.lerp(col, 0.35))

	func _draw_runner_silhouette(origin: Vector2, col: Color, rim_col: Color) -> void:
		# 动感冲刺人形剪影 (头部 + 前倾躯干 + 前后摆臂 + 蹬地奔跑双腿)
		var head_p := origin + Vector2(5.0, -15.0)
		draw_circle(head_p, 4.8, col)
		var sh := origin + Vector2(2.0, -8.5)
		var hip := origin + Vector2(-4.0, 3.5)
		draw_line(sh, hip, col, 5.2, true)
		# 前后摆臂
		draw_polyline(PackedVector2Array([sh, origin + Vector2(10.0, -5.0), origin + Vector2(14.0, -9.5)]), col, 3.2, true)
		draw_polyline(PackedVector2Array([sh, origin + Vector2(-7.0, -4.5), origin + Vector2(-12.0, -1.0)]), col, 3.0, true)
		# 跨步双腿
		draw_polyline(PackedVector2Array([hip, origin + Vector2(6.5, 7.5), origin + Vector2(5.5, 16.5)]), col, 3.6, true)
		draw_polyline(PackedVector2Array([hip, origin + Vector2(-11.0, 9.5), origin + Vector2(-17.5, 15.0)]), col, 3.6, true)
		if rim_col.a > 0.05:
			draw_arc(head_p, 5.2, -1.2, 1.2, 10, rim_col, 1.4, true)

	func _draw_chip_illustration(chip_id: String, c: Vector2) -> void:
		var white := Color(1.0, 1.0, 1.0, 0.98)
		# 柔和背景光晕衬底
		draw_circle(c, 34.0, Color(_accent.r, _accent.g, _accent.b, 0.08))

		match chip_id:
			"prism_split":
				# 【棱镜分裂枪管】：左侧疾速拖尾脉冲弹核 -> 分裂为 3 道发光斜向穿透激光箭!
				for s_i in range(5):
					var sy: float = c.y - 8.0 + float(s_i) * 4.0
					var sx0: float = c.x - 62.0 + float(s_i % 2) * 10.0
					draw_line(Vector2(sx0, sy), Vector2(c.x - 22.0, sy), Color(_accent.r, _accent.g, _accent.b, 0.35), 1.5, true)
				var split_o := c + Vector2(-12.0, 0.0)
				draw_circle(split_o + Vector2(-6.0, 0.0), 11.0, Color(_accent.r, _accent.g, _accent.b, 0.32))
				draw_rect(Rect2(split_o.x - 14.0, split_o.y - 4.5, 14.0, 9.0), _accent, true)
				draw_rect(Rect2(split_o.x - 11.5, split_o.y - 2.5, 10.0, 5.0), white, true)
				_draw_arrow_ray(split_o, split_o + Vector2(54.0, -21.0), _accent, white)
				_draw_arrow_ray(split_o, split_o + Vector2(58.0, 0.0), _accent, white)
				_draw_arrow_ray(split_o, split_o + Vector2(54.0, 21.0), _accent, white)

			"phantom_echo":
				# 【残像脉冲雷阵】：3 道渐显冲刺残影小人 + 右侧立体发光脉冲地雷与扩散波纹!
				for st_i in range(4):
					var ly: float = c.y - 12.0 + float(st_i) * 7.0
					draw_line(Vector2(c.x - 76.0, ly), Vector2(c.x - 24.0, ly), Color(_accent.r, _accent.g, _accent.b, 0.22), 1.4, true)
				_draw_runner_silhouette(c + Vector2(-54.0, 1.0), Color(_accent.r, _accent.g, _accent.b, 0.24), Color(0, 0, 0, 0))
				_draw_runner_silhouette(c + Vector2(-34.0, 1.0), Color(_accent.r, _accent.g, _accent.b, 0.52), Color(0, 0, 0, 0))
				_draw_runner_silhouette(c + Vector2(-13.0, 1.0), Color(0.97, 0.88, 1.0, 0.98), _accent)

				# 右侧立体脉冲地雷盘
				var mine_c := c + Vector2(36.0, 12.0)
				_draw_tilted_ellipse(mine_c + Vector2(0.0, 3.5), 22.0, 6.8, 0.0, 0.0, TAU, Color(0.28, 0.16, 0.38, 0.95), 5.0)
				_draw_tilted_ellipse(mine_c, 20.0, 6.0, 0.0, 0.0, TAU, Color(0.75, 0.62, 0.88, 0.95), 3.5)
				draw_circle(mine_c + Vector2(0.0, -1.5), 8.5, Color(_accent.r, _accent.g, _accent.b, 0.42))
				_draw_tilted_ellipse(mine_c + Vector2(0.0, -1.5), 8.0, 2.8, 0.0, 0.0, TAU, _accent, 3.2)
				draw_circle(mine_c + Vector2(0.0, -2.0), 2.6, white)
				# 地雷上方三道扩散脉冲波纹
				for w_i in range(3):
					var wr: float = 13.0 + float(w_i) * 8.0
					draw_arc(mine_c + Vector2(0.0, -4.0), wr, -PI * 0.82, -PI * 0.18, 20, Color(_accent.r, _accent.g, _accent.b, 0.72 - float(w_i) * 0.20), 1.6, true)

			"ult_dynamo":
				# 【超必杀共鸣炉】：8 段重装甲分块共鸣环 + 刺眼四角星芒核 + 倾斜环绕能量轨道!
				_draw_tilted_ellipse(c, 54.0, 10.5, -0.10, PI, TAU, Color(_accent.r, _accent.g, _accent.b, 0.45), 2.2)
				var r_in: float = 15.5
				var r_out: float = 28.5
				for seg in range(8):
					var a_mid: float = float(seg) * (TAU / 8.0)
					var da: float = (TAU / 8.0) * 0.40
					var seg_poly := PackedVector2Array([
						c + Vector2.from_angle(a_mid - da) * r_in,
						c + Vector2.from_angle(a_mid - da) * r_out,
						c + Vector2.from_angle(a_mid + da) * r_out,
						c + Vector2.from_angle(a_mid + da) * r_in,
					])
					draw_colored_polygon(seg_poly, _accent.darkened(0.28 if seg % 2 == 1 else 0.10))
					var seg_cl := seg_poly.duplicate()
					seg_cl.append(seg_poly[0])
					draw_polyline(seg_cl, _accent.lightened(0.22), 1.4, true)
				# 中心炽亮能量球与四角钻石星芒
				draw_circle(c, 15.0, Color(_accent.r, _accent.g, _accent.b, 0.55))
				draw_circle(c, 9.5, _accent.lightened(0.25))
				var star := PackedVector2Array([
					c + Vector2(0.0, -11.5),
					c + Vector2(4.0, -4.0),
					c + Vector2(11.5, 0.0),
					c + Vector2(4.0, 4.0),
					c + Vector2(0.0, 11.5),
					c + Vector2(-4.0, 4.0),
					c + Vector2(-11.5, 0.0),
					c + Vector2(-4.0, -4.0),
				])
				draw_colored_polygon(star, white)
				# 前半圈高亮倾斜能量星环 + 星屑微粒
				_draw_tilted_ellipse(c, 54.0, 10.5, -0.10, 0.0, PI, _accent.lightened(0.25), 2.6)
				for sp_off in [Vector2(-38.0, -16.0), Vector2(40.0, -14.0), Vector2(-34.0, 18.0), Vector2(36.0, 16.0)]:
					draw_circle(c + (sp_off as Vector2), 1.8, _accent.lightened(0.30))

			"plasma_leech":
				# 【噬能等离子回路】：六边形纳米虹吸核心 + 弧形刀光 + 悬浮生命回复十字徽记
				var hex_pts := PackedVector2Array()
				for h_i in range(6):
					hex_pts.append(c + Vector2.from_angle(float(h_i) * TAU / 6.0 - PI / 6.0) * 23.0)
				var hex_cl := hex_pts.duplicate()
				hex_cl.append(hex_pts[0])
				draw_colored_polygon(hex_pts, Color(_accent.r, _accent.g, _accent.b, 0.22))
				draw_polyline(hex_cl, _accent, 2.4, true)
				# 中央发光治疗十字
				draw_rect(Rect2(c.x - 3.5, c.y - 11.0, 7.0, 22.0), white, true)
				draw_rect(Rect2(c.x - 11.0, c.y - 3.5, 22.0, 7.0), white, true)
				draw_arc(c, 32.0, -0.85, 1.15, 24, _accent.lightened(0.2), 3.4, true)
				draw_arc(c, 32.0, 2.25, 4.15, 24, _accent, 2.4, true)

			"grav_thruster":
				# 【反重力推进战靴】：流线装甲战靴 + 底部三层反重力推进光环与尾焰
				var boot := PackedVector2Array([
					c + Vector2(-8.0, -24.0),
					c + Vector2(8.0, -24.0),
					c + Vector2(10.0, -6.0),
					c + Vector2(26.0, 4.0),
					c + Vector2(24.0, 11.0),
					c + Vector2(-14.0, 11.0),
					c + Vector2(-14.0, -8.0),
				])
				var boot_cl := boot.duplicate()
				boot_cl.append(boot[0])
				draw_colored_polygon(boot, Color(_accent.r, _accent.g, _accent.b, 0.28))
				draw_polyline(boot_cl, _accent.lightened(0.15), 2.2, true)
				draw_line(c + Vector2(-10.0, -15.0), c + Vector2(-26.0, -22.0), _accent, 2.5, true)
				for r_i in range(3):
					var ry_off: float = 16.0 + float(r_i) * 6.5
					var rw: float = 22.0 - float(r_i) * 4.0
					_draw_tilted_ellipse(c + Vector2(4.0, ry_off), rw, 3.2, 0.0, 0.0, TAU, white if r_i == 0 else _accent, 2.2)

			"arc_overload":
				# 【高压感电附魔】：能量护盾裂纹 + 贯穿全盾的高压连锁闪电束
				var sh_pts := PackedVector2Array([
					c + Vector2(0.0, -25.0),
					c + Vector2(22.0, -16.0),
					c + Vector2(18.0, 10.0),
					c + Vector2(0.0, 26.0),
					c + Vector2(-18.0, 10.0),
					c + Vector2(-22.0, -16.0),
				])
				var sh_cl := sh_pts.duplicate()
				sh_cl.append(sh_pts[0])
				draw_colored_polygon(sh_pts, Color(_accent.r, _accent.g, _accent.b, 0.18))
				draw_polyline(sh_cl, _accent, 2.0, true)
				var bolt := PackedVector2Array([
					c + Vector2(14.0, -28.0),
					c + Vector2(-4.0, -4.0),
					c + Vector2(9.0, -2.0),
					c + Vector2(-14.0, 28.0),
				])
				draw_polyline(bolt, Color(_accent.r, _accent.g, _accent.b, 0.45), 7.0, true)
				draw_polyline(bolt, white, 2.8, true)
				draw_polyline(PackedVector2Array([c + Vector2(4.0, -3.0), c + Vector2(26.0, 10.0), c + Vector2(36.0, 4.0)]), _accent, 2.0, true)

			"exec_overclock":
				# 【处决超频协议】：战术锁定瞄准环 + 十字双刀暴击斩裂光束
				draw_arc(c, 22.0, 0.2, 1.35, 14, _accent, 2.4, true)
				draw_arc(c, 22.0, 1.78, 2.92, 14, _accent, 2.4, true)
				draw_arc(c, 22.0, 3.35, 4.50, 14, _accent, 2.4, true)
				draw_arc(c, 22.0, 4.92, 6.08, 14, _accent, 2.4, true)
				draw_line(c + Vector2(-32.0, -22.0), c + Vector2(32.0, 22.0), _accent, 4.2, true)
				draw_line(c + Vector2(-32.0, -22.0), c + Vector2(32.0, 22.0), white, 1.8, true)
				draw_line(c + Vector2(-32.0, 22.0), c + Vector2(32.0, -22.0), _accent, 4.2, true)
				draw_line(c + Vector2(-32.0, 22.0), c + Vector2(32.0, -22.0), white, 1.8, true)
				draw_circle(c, 5.5, white)

			_:
				# 【军火纳米合成器】：重火军火箱 + 三枚悬浮高能重火弹头
				var box_r := Rect2(c.x - 24.0, c.y - 2.0, 48.0, 24.0)
				draw_rect(box_r, Color(_accent.r, _accent.g, _accent.b, 0.24), true)
				draw_rect(box_r, _accent, false, 2.2)
				draw_line(c + Vector2(-24.0, 9.0), c + Vector2(24.0, 9.0), _accent, 1.6)
				for b_i in range(3):
					var bx: float = c.x - 14.0 + float(b_i) * 14.0
					var by: float = c.y - 16.0 - (4.0 if b_i == 1 else 0.0)
					draw_rect(Rect2(bx - 3.5, by, 7.0, 12.0), _accent, true)
					draw_colored_polygon(PackedVector2Array([Vector2(bx - 3.5, by), Vector2(bx, by - 6.5), Vector2(bx + 3.5, by)]), white)
