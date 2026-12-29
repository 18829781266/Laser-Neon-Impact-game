extends CanvasLayer
class_name ChipSelectModal
## 赛博霓虹机甲风“选择升级芯片”三选一实时悬浮面板
## - 1:1 还原切角机甲外框 + 凸起顶冠标题栏 + 品红斜纹警示条 + 青/粉紫/金三色切角卡片
## - 每枚芯片均配备专属发光矢量徽章插画、斜切数字角标 [1][2][3]、数值高亮双行说明与【安装芯片 >>】按钮
## - 游戏全程不暂停、战斗继续进行，支持按 1 / 2 / 3 或鼠标点击卡片即时安装!

signal chip_chosen(chip_id: String)

const POD_W: float = 764.0
const POD_H: float = 442.0
const CARD_W: float = 224.0
const CARD_H: float = 336.0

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
var _title_lbl: Label
var _cards_hbox: HBoxContainer
var _reroll_btn: CyberUiTheme.CyberActionButton
var _current_options: Array[Dictionary] = []
var _rerolls_left: int = 1

static var _shared_icon_cache: Dictionary = {}

static func get_pixel_icon(chip_id: String) -> Texture2D:
	if chip_id == "":
		return null
	if _shared_icon_cache.has(chip_id):
		return _shared_icon_cache[chip_id] as Texture2D
	var path := "res://assets/ui/chip_icons/%s.png" % chip_id
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_shared_icon_cache[chip_id] = tex
	return tex

func _ready() -> void:
	layer = 26
	visible = false
	_build_ui()
	GameManager.character_switched.connect(func(_cid: String) -> void:
		if visible:
			open_three_choices()
	)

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
		elif k == KEY_R and _rerolls_left > 0:
			reroll_choices()
			get_viewport().set_input_as_handled()

func _build_ui() -> void:
	# 顶部居中自适应锚点 (避开 y=12..56 的战区灯牌，完整露出下方战场与角色!)
	_pod_frame = CyberPodFrame.new()
	_pod_frame.anchor_left = 0.5
	_pod_frame.anchor_right = 0.5
	_pod_frame.anchor_top = 0.0
	_pod_frame.anchor_bottom = 0.0
	_pod_frame.offset_left = -POD_W * 0.5
	_pod_frame.offset_right = POD_W * 0.5
	_pod_frame.offset_top = 56.0
	_pod_frame.offset_bottom = 56.0 + POD_H
	_pod_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pod_frame)

	_title_lbl = Label.new()
	_title_lbl.text = "选择升级芯片"
	_title_lbl.position = Vector2(0.0, 5.0)
	_title_lbl.size = Vector2(POD_W, 30.0)
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_lbl.add_theme_font_override("font", CyberUiTheme.get_display_font())
	_title_lbl.add_theme_font_size_override("font_size", 21)
	_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	_title_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.12))
	_title_lbl.add_theme_constant_override("outline_size", 5)
	_pod_frame.add_child(_title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "按 [ 1 / 2 / 3 ] 点击卡片安装  ·  集齐 2 张同流派激活共鸣  ·  战斗不暂停"
	sub_lbl.position = Vector2(22.0, 41.0)
	sub_lbl.size = Vector2(POD_W - 186.0, 22.0)
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	CyberUiTheme.style_label(sub_lbl, 12, Color(0.76, 0.86, 0.98, 0.96), false, 2)
	_pod_frame.add_child(sub_lbl)

	_reroll_btn = CyberUiTheme.CyberActionButton.new("↻ 重随 [R] (1)", CyberUiTheme.COL_GOLD, false, 12)
	_reroll_btn.position = Vector2(POD_W - 158.0, 36.0)
	_reroll_btn.size = Vector2(134.0, 28.0)
	_reroll_btn.slanted = true
	_reroll_btn.show_accent_bar = false
	_reroll_btn.pressed.connect(reroll_choices)
	_pod_frame.add_child(_reroll_btn)

	_cards_hbox = HBoxContainer.new()
	_cards_hbox.position = Vector2(24.0, 74.0)
	_cards_hbox.size = Vector2(POD_W - 48.0, CARD_H)
	_cards_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cards_hbox.add_theme_constant_override("separation", 20)
	_pod_frame.add_child(_cards_hbox)

func _update_reroll_button() -> void:
	if _reroll_btn == null:
		return
	_reroll_btn.text = "↻ 重随 [R] (%d)" % _rerolls_left
	_reroll_btn.disabled = _rerolls_left <= 0
	_reroll_btn.modulate = Color(1.0, 1.0, 1.0, 1.0) if _rerolls_left > 0 else Color(0.65, 0.70, 0.78, 0.55)

func _populate_choices(exclude_ids: Array = []) -> void:
	for ch in _cards_hbox.get_children():
		ch.queue_free()

	var is_ryan: bool = GameManager.selected_char == "ryan"
	if _title_lbl != null:
		_title_lbl.text = "雷恩专属 · 选择剑术卡片" if is_ryan else "星野专属 · 选择武装卡片"

	_current_options = SaveManager.roll_three_chips(GameManager.selected_char, exclude_ids)
	for i in range(_current_options.size()):
		var theme_cfg: Dictionary = SLOT_THEMES[i % SLOT_THEMES.size()]
		var card := CyberChipCard.new()
		card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		card.setup_card(_current_options[i], i, theme_cfg)
		var pick_idx: int = i
		card.card_clicked.connect(func() -> void: _select_option(pick_idx))
		_cards_hbox.add_child(card)
	_update_reroll_button()

func open_three_choices() -> void:
	_rerolls_left = 1
	_populate_choices([])
	visible = true
	_pod_frame.offset_top = 34.0
	_pod_frame.offset_bottom = 34.0 + POD_H
	_pod_frame.modulate.a = 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_pod_frame, "offset_top", 56.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_pod_frame, "offset_bottom", 56.0 + POD_H, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_pod_frame, "modulate:a", 1.0, 0.16)
	AudioSynth.play_sfx("powerup", 0.95, 1.05, -3.5)

func close() -> void:
	visible = false
	_current_options.clear()

func reroll_choices() -> void:
	if not visible or _rerolls_left <= 0:
		return
	var prev_ids: Array = []
	for opt in _current_options:
		prev_ids.append(str(opt.get("id", "")))
	_rerolls_left -= 1
	_populate_choices(prev_ids)
	_cards_hbox.modulate.a = 0.25
	var tw := create_tween()
	tw.tween_property(_cards_hbox, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	AudioSynth.play_sfx("ui_click", 1.12, 1.22, -2.5)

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
	var _syn_info: Dictionary = {}

	func setup_card(opt: Dictionary, idx: int, theme_cfg: Dictionary) -> void:
		_opt = opt
		_slot_idx = idx
		_accent = theme_cfg["accent"] as Color
		_glow = theme_cfg["glow"] as Color
		_header_bg = theme_cfg["header_bg"] as Color
		_hex = str(theme_cfg["hex"])
		_syn_info = SaveManager.preview_card_synergy(_opt)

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
		# 左上角类型 + 流派标签 (紧随矢量分类小图标右侧)
		var arch_s := str(_syn_info.get("archetype", ""))
		var tag_txt := str(_opt.get("tag", "芯片质变"))
		var tag_lbl := Label.new()
		tag_lbl.text = (tag_txt + " · " + arch_s) if arch_s != "" else tag_txt
		tag_lbl.position = Vector2(30.0, 7.0)
		tag_lbl.size = Vector2(CARD_W - 76.0, 18.0)
		tag_lbl.clip_text = true
		tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_lbl.add_theme_font_override("font", CyberUiTheme.get_ui_font())
		tag_lbl.add_theme_font_size_override("font_size", 11)
		tag_lbl.add_theme_color_override("font_color", Color(0.88, 0.94, 1.0))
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
		title_lbl.position = Vector2(8.0, 36.0)
		title_lbl.size = Vector2(CARD_W - 16.0, 28.0)
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_lbl.clip_text = true
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_lbl.add_theme_font_override("font", CyberUiTheme.get_display_font())
		title_lbl.add_theme_font_size_override("font_size", 18)
		title_lbl.add_theme_color_override("font_color", _accent.lightened(0.08))
		title_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.11))
		title_lbl.add_theme_constant_override("outline_size", 4)
		add_child(title_lbl)

		# 插画视窗左上角 NEW 角标 (新增 16 张玩法卡)
		if bool(_opt.get("is_new", false)):
			var new_lbl := Label.new()
			new_lbl.text = "NEW"
			new_lbl.position = Vector2(21.0, 74.0)
			new_lbl.size = Vector2(36.0, 16.0)
			new_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			new_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			CyberUiTheme.style_num_label(new_lbl, 9, Color(1.0, 0.96, 0.72), 2)
			add_child(new_lbl)

		# 插画视窗右上角 共鸣激活/强化 角标
		var after_cnt := int(_syn_info.get("after_count", 0))
		if after_cnt >= 2:
			var syn_lbl := Label.new()
			syn_lbl.text = ("✦共鸣×%d" % after_cnt)
			syn_lbl.position = Vector2(CARD_W - 88.0, 74.0)
			syn_lbl.size = Vector2(68.0, 16.0)
			syn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			syn_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			CyberUiTheme.style_label(syn_lbl, 10, Color(1.0, 0.92, 0.42), true, 2)
			add_child(syn_lbl)

		# 中下部双行居中富文本说明 (关键数值自动着主题高亮色，绝不溢出!)
		var desc_rt := RichTextLabel.new()
		desc_rt.bbcode_enabled = true
		desc_rt.scroll_active = false
		desc_rt.fit_content = false
		desc_rt.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		desc_rt.position = Vector2(12.0, 206.0)
		desc_rt.size = Vector2(CARD_W - 24.0, 48.0)
		desc_rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		desc_rt.add_theme_font_override("normal_font", CyberUiTheme.get_body_font())
		desc_rt.add_theme_font_override("bold_font", CyberUiTheme.get_ui_font())
		desc_rt.add_theme_font_size_override("normal_font_size", 12)
		desc_rt.add_theme_font_size_override("bold_font_size", 12)
		desc_rt.add_theme_color_override("default_color", Color(0.91, 0.95, 0.99))
		desc_rt.add_theme_constant_override("line_separation", 5)
		var tpl: String = str(_opt.get("card_bbcode", str(_opt.get("desc", ""))))
		desc_rt.text = "[center]" + tpl.replace("{c}", _hex) + "[/center]"
		add_child(desc_rt)

		# 流派共鸣加成提示条
		var syn_hint := Label.new()
		var syn_bonus := str(_syn_info.get("bonus", ""))
		if after_cnt >= 2:
			syn_hint.text = "✦ " + syn_bonus
			CyberUiTheme.style_label(syn_hint, 9, Color(1.0, 0.86, 0.34), false, 1)
		elif syn_bonus != "":
			syn_hint.text = "共鸣：" + syn_bonus
			CyberUiTheme.style_label(syn_hint, 9, Color(0.68, 0.78, 0.92), false, 1)
		syn_hint.position = Vector2(8.0, 254.0)
		syn_hint.size = Vector2(CARD_W - 16.0, 28.0)
		syn_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		syn_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		syn_hint.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		syn_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(syn_hint)

		# 底部【安装芯片   >>】描边圆角按钮
		var btn := Button.new()
		btn.text = ""
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.position = Vector2(16.0, 286.0)
		btn.size = Vector2(CARD_W - 32.0, 34.0)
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
		btn_txt.position = Vector2(0.0, 5.0)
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

		# 中央高辨识度赛博暗宙插画内舱框 + 120x120 清晰像素图标 (y: 70..198, 中心 (w*0.5, 134))
		var art_box := Rect2(16.0, 70.0, w - 32.0, 128.0)
		draw_rect(art_box, Color(0.018, 0.030, 0.078, 0.92), true)
		var syn_col: Color = _syn_info.get("color", _accent) as Color
		var is_syn_act: bool = int(_syn_info.get("after_count", 0)) >= 2
		draw_rect(art_box, Color(_accent.r, _accent.g, _accent.b, 0.34 if _hovered else 0.22), false, 1.2)
		CyberUiTheme.draw_corner_brackets(self, art_box, 10.0, Color(1.0, 0.84, 0.24, 0.92) if is_syn_act else Color(_accent.r, _accent.g, _accent.b, 0.78), 1.8)
		_draw_chip_illustration(str(_opt.get("id", "")), Vector2(w * 0.5, 134.0))

		# NEW & 共鸣胶囊底衬
		if bool(_opt.get("is_new", false)):
			draw_rect(Rect2(20.0, 74.0, 38.0, 16.0), Color(0.96, 0.22, 0.62, 0.92), true)
		if is_syn_act:
			draw_rect(Rect2(w - 89.0, 74.0, 69.0, 16.0), Color(syn_col.r * 0.28, syn_col.g * 0.22, syn_col.b * 0.14, 0.94), true)
			draw_rect(Rect2(w - 89.0, 74.0, 69.0, 16.0), Color(1.0, 0.84, 0.26, 0.92), false, 1.2)

		# 底部【安装芯片   >>】描边圆角框 + 双箭头
		var btn_rect := Rect2(16.0, 286.0, w - 32.0, 34.0)
		var btn_st := StyleBoxFlat.new()
		btn_st.bg_color = Color(_accent.r, _accent.g, _accent.b, 0.26 if (_btn_hovered or _hovered) else 0.10)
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
		var chev_x: float = w - 38.0
		var chev_y: float = 303.0
		for c_i in range(2):
			var ox: float = chev_x + float(c_i) * 6.5
			var c_pts := PackedVector2Array([
				Vector2(ox - 3.5, chev_y - 4.8),
				Vector2(ox + 1.5, chev_y),
				Vector2(ox - 3.5, chev_y + 4.8),
			])
			draw_polyline(c_pts, _accent.lightened(0.12), 2.0, true)

	static func _get_pixel_icon(chip_id: String) -> Texture2D:
		return ChipSelectModal.get_pixel_icon(chip_id)

	func _draw_tag_mini_icon(chip_id: String, c: Vector2) -> void:
		match chip_id:
			"hoshino_prism_split", "hoshino_rail_piercer", "hoshino_weakpoint_scope", "hoshino_scatter_shotgun", "hoshino_charge_railgun", "ryan_execution_guillotine", "ryan_parry_judgment", "ryan_thunder_counter_flash":
				# 准星 / 处决锁定图标
				draw_arc(c, 5.0, 0.0, TAU, 18, _accent, 1.5, true)
				draw_circle(c, 1.6, _accent)
				draw_line(c + Vector2(-7.5, 0.0), c + Vector2(-3.5, 0.0), _accent, 1.4, true)
				draw_line(c + Vector2(3.5, 0.0), c + Vector2(7.5, 0.0), _accent, 1.4, true)
				draw_line(c + Vector2(0.0, -7.5), c + Vector2(0.0, -3.5), _accent, 1.4, true)
				draw_line(c + Vector2(0.0, 3.5), c + Vector2(0.0, 7.5), _accent, 1.4, true)
			"ryan_iaido_flash", "ryan_whirlwind_slash", "ryan_triple_afterimage", "ryan_twin_crimson_vortex", "hoshino_dash_mines", "hoshino_quick_magazine", "hoshino_chrono_circuit":
				# 双折线推进箭头 >>
				for k in range(2):
					var kx: float = c.x - 3.5 + float(k) * 5.0
					draw_polyline(PackedVector2Array([Vector2(kx - 2.5, c.y - 4.2), Vector2(kx + 2.0, c.y), Vector2(kx - 2.5, c.y + 4.2)]), _accent, 1.8, true)
			"ryan_abyss_resonance", "ryan_abyss_wave_breach", "ryan_soul_judgment_pillar", "hoshino_cannon_overclock", "hoshino_orbital_beacon":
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
			"ryan_blood_thirst", "ryan_thorn_blood_pact", "hoshino_nano_barrier":
				# 护盾 / 治疗十字徽
				draw_rect(Rect2(c.x - 1.8, c.y - 5.5, 3.6, 11.0), _accent, true)
				draw_rect(Rect2(c.x - 5.5, c.y - 1.8, 11.0, 3.6), _accent, true)
			_:
				# 核心菱形徽记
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
		var px_tex: Texture2D = _get_pixel_icon(chip_id)
		if px_tex != null:
			draw_circle(c, 54.0, Color(_accent.r, _accent.g, _accent.b, 0.16 if _hovered else 0.09))
			draw_circle(c, 36.0, Color(_accent.r, _accent.g, _accent.b, 0.14))
			draw_texture_rect(px_tex, Rect2(c.x - 60.0, c.y - 60.0, 120.0, 120.0), false)
			return
		# 通用菱形兜底（40 张卡均已配备专属 128x128 像素图标）
		draw_circle(c, 36.0, Color(_accent.r, _accent.g, _accent.b, 0.14))
		var dm := PackedVector2Array([
			c + Vector2(0.0, -24.0), c + Vector2(22.0, 0.0),
			c + Vector2(0.0, 24.0), c + Vector2(-22.0, 0.0),
		])
		draw_colored_polygon(dm, _accent)
