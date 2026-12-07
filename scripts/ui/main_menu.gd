extends Control
## 《霓虹冲击：Neon Breaker》赛博霓虹双卡角色选择主界面 & 义体工坊 / 战术操作终端
## - 顶部：斜体发光 NEON BREAKER 标志 + 机甲翼「选择角色」标题 + 右上斜切赛博快捷按钮栏
## - 中央：星野(青蓝) 与 雷恩(品红) 双立绘展示舱，含 Live 呼吸立绘、技能徽章与三维属性条
## - 底部：动态响应所选特工主题色的高光扫光出击主按钮 + 极简键位提示条
## - 弹窗：全新切角装甲「赛博义体强化工坊」与双栏立体键帽「战术操作手册」（点击空白处或按 ESC 关闭）

const TEX_BG := preload("res://assets/env/bg_cyber_city.png")
const TEX_RYAN := preload("res://assets/sprites/ryan/ryan_full.png")
const TEX_HOSHINO := preload("res://assets/sprites/hoshino/hoshino_full.png")
const LIVE_PORTRAIT_SHADER := preload("res://assets/shaders/live_portrait.gdshader")

var _card_hoshino: CharacterSelectCard
var _card_ryan: CharacterSelectCard
var _btn_workshop: CyberUiTheme.CyberActionButton
var _btn_bgm: CyberUiTheme.CyberActionButton
var _start_btn: CyberUiTheme.CyberActionButton

var _workshop_overlay: Control
var _workshop_chip_lbl: Label
var _workshop_rows_box: VBoxContainer
var _help_overlay: Control

func _ready() -> void:
	GameManager.in_combat_stage = false
	Engine.time_scale = 1.0
	get_tree().paused = false
	AudioSynth.set_boss_bgm(false, 1.0)
	_build_menu()
	_refresh_selection_visuals(false)
	_refresh_chips_display(SaveManager.cyber_chips)
	SaveManager.chips_changed.connect(_refresh_chips_display)
	SaveManager.upgrades_changed.connect(_refresh_workshop_rows)

func _unhandled_input(event: InputEvent) -> void:
	if (_workshop_overlay and _workshop_overlay.visible) or (_help_overlay and _help_overlay.visible):
		if event.is_action_pressed("pause_menu"):
			_workshop_overlay.visible = false
			_help_overlay.visible = false
			AudioSynth.play_sfx("ui_click", 0.92, 1.0, -5.0)
			get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var k: Key = (event as InputEventKey).physical_keycode
		if k == KEY_LEFT or k == KEY_A:
			if GameManager.selected_char != "hoshino":
				_select_character("hoshino")
			get_viewport().set_input_as_handled()
		elif k == KEY_RIGHT or k == KEY_D:
			if GameManager.selected_char != "ryan":
				_select_character("ryan")
			get_viewport().set_input_as_handled()
		elif k == KEY_TAB:
			_select_character("ryan" if GameManager.selected_char == "hoshino" else "hoshino")
			get_viewport().set_input_as_handled()
		elif k == KEY_M:
			AudioSynth.toggle_bgm()
			if _btn_bgm:
				_btn_bgm.text = "♪ 音乐:" + ("开" if AudioSynth.bgm_enabled else "关")
			get_viewport().set_input_as_handled()
		elif k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE:
			_launch_mission()
			get_viewport().set_input_as_handled()

func _select_character(cid: String) -> void:
	GameManager.selected_char = cid
	AudioSynth.play_sfx("ui_click", 0.98, 1.06, -2.5)
	_refresh_selection_visuals(true)

func _on_card_activated(cid: String) -> void:
	if (_workshop_overlay and _workshop_overlay.visible) or (_help_overlay and _help_overlay.visible):
		return
	if GameManager.selected_char == cid:
		_launch_mission()
	else:
		_select_character(cid)

func _launch_mission() -> void:
	AudioSynth.play_sfx("powerup", 1.0, 1.08, -2.0)
	get_tree().change_scene_to_file("res://scenes/demo_stage.tscn")

func _build_menu() -> void:
	# 1. 全屏赛博工业夜景底图
	var bg := TextureRect.new()
	bg.texture = TEX_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(bg)

	# 2. 天台工业护栏、粉红地灯甲板与顶部标题机甲翼纹饰层
	var stage_backdrop := RooftopAndHeaderDecor.new()
	stage_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage_backdrop)

	# 3. 悬浮霓虹微尘粒子
	var dust := MenuNeonParticles.new()
	add_child(dust)

	# 4. 左上斜体霓虹标志 NEON BREAKER + 居中大标题「选择角色」
	var logo_holder := Node2D.new()
	logo_holder.position = Vector2(28.0, 11.0)
	logo_holder.skew = -0.20
	add_child(logo_holder)

	var logo_lbl := Label.new()
	logo_lbl.text = "NEON BREAKER"
	logo_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo_lbl.add_theme_font_override("font", CyberUiTheme.get_display_font())
	logo_lbl.add_theme_font_size_override("font_size", 26)
	logo_lbl.add_theme_color_override("font_color", Color(0.99, 0.97, 1.0))
	logo_lbl.add_theme_color_override("font_outline_color", Color(0.96, 0.16, 0.56))
	logo_lbl.add_theme_constant_override("outline_size", 6)
	logo_holder.add_child(logo_lbl)

	var logo_sub := Label.new()
	logo_sub.text = "霓虹冲击 · CYBER ACTION"
	logo_sub.position = Vector2(22.0, 52.0)
	logo_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	CyberUiTheme.style_num_label(logo_sub, 10, CyberUiTheme.COL_CYAN_SOFT, 2)
	add_child(logo_sub)

	var center_title := Label.new()
	center_title.text = "选择角色"
	center_title.anchor_left = 0.5
	center_title.anchor_right = 0.5
	center_title.offset_left = -160.0
	center_title.offset_right = 160.0
	center_title.offset_top = 8.0
	center_title.offset_bottom = 52.0
	center_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_title.add_theme_font_override("font", CyberUiTheme.get_display_font())
	center_title.add_theme_font_size_override("font_size", 34)
	center_title.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	center_title.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.14))
	center_title.add_theme_constant_override("outline_size", 6)
	add_child(center_title)

	var center_sub := Label.new()
	center_sub.text = "AGENT DEPLOYMENT // 战斗中按 [TAB] 随时双人热切换"
	center_sub.anchor_left = 0.5
	center_sub.anchor_right = 0.5
	center_sub.offset_left = -220.0
	center_sub.offset_right = 220.0
	center_sub.offset_top = 52.0
	center_sub.offset_bottom = 70.0
	center_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	CyberUiTheme.style_label(center_sub, 11, CyberUiTheme.COL_TEXT_MUTED, false, 2)
	add_child(center_sub)

	# 5. 右上角精致斜切功能按钮栏
	var util_bar := HBoxContainer.new()
	util_bar.anchor_left = 1.0
	util_bar.anchor_right = 1.0
	util_bar.offset_left = -462.0
	util_bar.offset_right = -18.0
	util_bar.offset_top = 14.0
	util_bar.offset_bottom = 48.0
	util_bar.alignment = BoxContainer.ALIGNMENT_END
	util_bar.add_theme_constant_override("separation", 8)
	add_child(util_bar)

	_btn_workshop = _create_top_pill("⚡ 义体工坊 ◆120", 162.0, CyberUiTheme.COL_GOLD)
	_btn_workshop.pressed.connect(func() -> void:
		AudioSynth.play_sfx("ui_click")
		_help_overlay.visible = false
		_workshop_overlay.visible = not _workshop_overlay.visible
		_refresh_workshop_rows()
	)
	util_bar.add_child(_btn_workshop)

	var btn_help := _create_top_pill("? 操作指南", 104.0, CyberUiTheme.COL_CYAN)
	btn_help.pressed.connect(func() -> void:
		AudioSynth.play_sfx("ui_click")
		_workshop_overlay.visible = false
		_help_overlay.visible = not _help_overlay.visible
	)
	util_bar.add_child(btn_help)

	_btn_bgm = _create_top_pill("♪ 音乐:开", 98.0, CyberUiTheme.COL_PURPLE)
	_btn_bgm.pressed.connect(func() -> void:
		AudioSynth.play_sfx("ui_click")
		AudioSynth.toggle_bgm()
		_btn_bgm.text = "♪ 音乐:" + ("开" if AudioSynth.bgm_enabled else "关")
	)
	util_bar.add_child(_btn_bgm)

	var btn_quit := _create_top_pill("✕", 46.0, CyberUiTheme.COL_PINK)
	btn_quit.tooltip_text = "退出游戏"
	btn_quit.pressed.connect(func() -> void: get_tree().quit())
	util_bar.add_child(btn_quit)

	# 6. 左右并列巨幅切角角色立绘卡 (居中锚点，适配任意宽高比!)
	var cards_holder := Control.new()
	cards_holder.anchor_left = 0.5
	cards_holder.anchor_right = 0.5
	cards_holder.anchor_top = 0.5
	cards_holder.anchor_bottom = 0.5
	cards_holder.offset_left = -492.0
	cards_holder.offset_right = 492.0
	cards_holder.offset_top = -284.0
	cards_holder.offset_bottom = 272.0
	cards_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cards_holder)

	_card_hoshino = CharacterSelectCard.new()
	_card_hoshino.position = Vector2(0.0, 0.0)
	_card_hoshino.setup_character(
		"hoshino",
		0,
		TEX_HOSHINO,
		"星野 HOSHINO",
		"机动脉冲射手",
		"远程压制 · 灵活走位 · 弹幕牵制",
		"E 后空翻EMP雷  |  U 远古粒子炮",
		[0.85, 0.96, 0.70],
		CyberUiTheme.COL_CYAN,
		0.0
	)
	_card_hoshino.card_activated.connect(_on_card_activated)
	cards_holder.add_child(_card_hoshino)

	_card_ryan = CharacterSelectCard.new()
	_card_ryan.position = Vector2(516.0, 0.0)
	_card_ryan.setup_character(
		"ryan",
		1,
		TEX_RYAN,
		"雷恩 RYAN",
		"重装近战战士",
		"巨剑破盾 · 霸体硬刚 · 近身爆发",
		"E 裂地升龙斩  |  U 深渊冥鲸吞噬",
		[0.95, 0.72, 0.98],
		CyberUiTheme.COL_PINK,
		1.85
	)
	_card_ryan.card_activated.connect(_on_card_activated)
	cards_holder.add_child(_card_ryan)

	# 7. 底部高光扫光出击主按钮 (高度 46px，居中充足呼吸感!)
	_start_btn = CyberUiTheme.CyberActionButton.new("▶  确认部署 · 立即出击", CyberUiTheme.COL_CYAN, true, 17)
	_start_btn.key_hint = "SPACE"
	_start_btn.anchor_left = 0.5
	_start_btn.anchor_right = 0.5
	_start_btn.anchor_top = 1.0
	_start_btn.anchor_bottom = 1.0
	_start_btn.offset_left = -224.0
	_start_btn.offset_right = 224.0
	_start_btn.offset_top = -74.0
	_start_btn.offset_bottom = -28.0
	_start_btn.pressed.connect(_launch_mission)
	add_child(_start_btn)

	var footer_hint := Label.new()
	footer_hint.text = "A / D 切换首发特工  ·  再次点击已选角色卡或按 SPACE / ENTER 立即进入战区"
	footer_hint.anchor_left = 0.5
	footer_hint.anchor_right = 0.5
	footer_hint.anchor_top = 1.0
	footer_hint.anchor_bottom = 1.0
	footer_hint.offset_left = -300.0
	footer_hint.offset_right = 300.0
	footer_hint.offset_top = -22.0
	footer_hint.offset_bottom = -4.0
	footer_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	CyberUiTheme.style_label(footer_hint, 11, CyberUiTheme.COL_TEXT_MUTED, false, 2)
	add_child(footer_hint)

	_build_workshop_modal()
	_build_help_modal()

func _create_top_pill(txt: String, min_w: float, col: Color) -> CyberUiTheme.CyberActionButton:
	var b := CyberUiTheme.CyberActionButton.new(txt, col, false, 13)
	b.custom_minimum_size = Vector2(min_w, 34.0)
	b.slanted = true
	b.show_accent_bar = false
	return b

func _refresh_selection_visuals(trigger_bounce: bool) -> void:
	var is_hoshino: bool = GameManager.selected_char == "hoshino"
	if _card_hoshino:
		_card_hoshino.set_selected_state(is_hoshino, trigger_bounce and is_hoshino)
	if _card_ryan:
		_card_ryan.set_selected_state(not is_hoshino, trigger_bounce and (not is_hoshino))
	if _start_btn:
		if is_hoshino:
			_start_btn.text = "▶  以【星野 HOSHINO】出击"
			_start_btn.accent = CyberUiTheme.COL_CYAN
		else:
			_start_btn.text = "▶  以【雷恩 RYAN】出击"
			_start_btn.accent = CyberUiTheme.COL_PINK

func _refresh_chips_display(total: int) -> void:
	if _btn_workshop:
		_btn_workshop.text = "⚡ 义体工坊 ◆%d" % total
	if _workshop_chip_lbl:
		_workshop_chip_lbl.text = "当前可用芯片：◆ %d" % total

# =========================================================================
# 赛博义体强化工坊弹窗 (切角装甲外框 + 进度条 + 自定义发光强化按钮)
# =========================================================================
func _build_workshop_modal() -> void:
	_workshop_overlay = Control.new()
	_workshop_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_workshop_overlay.visible = false
	add_child(_workshop_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.025, 0.068, 0.80)
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_workshop_overlay.visible = false
			AudioSynth.play_sfx("ui_click", 0.92, 1.0, -5.0)
	)
	_workshop_overlay.add_child(dim)

	var frame := MenuModalFrame.new()
	frame.anchor_left = 0.5
	frame.anchor_right = 0.5
	frame.anchor_top = 0.5
	frame.anchor_bottom = 0.5
	frame.offset_left = -468.0
	frame.offset_right = 468.0
	frame.offset_top = -278.0
	frame.offset_bottom = 278.0
	frame.accent_primary = CyberUiTheme.COL_CYAN
	frame.accent_secondary = CyberUiTheme.COL_GOLD
	_workshop_overlay.add_child(frame)

	var title := Label.new()
	title.text = "⚡ 赛博义体强化工坊"
	title.position = Vector2(36.0, 20.0)
	title.size = Vector2(420.0, 36.0)
	CyberUiTheme.style_label(title, 26, CyberUiTheme.COL_CYAN, true, 5)
	frame.add_child(title)

	var sub := Label.new()
	sub.text = "CYBER CHIP WORKSHOP // 局外永久强化 · 自动本地存档"
	sub.position = Vector2(38.0, 56.0)
	sub.size = Vector2(480.0, 18.0)
	CyberUiTheme.style_num_label(sub, 12, CyberUiTheme.COL_TEXT_MUTED, 2)
	frame.add_child(sub)

	# 右上芯片余额高亮胶囊
	var bal_panel := Panel.new()
	bal_panel.position = Vector2(648.0, 24.0)
	bal_panel.size = Vector2(252.0, 42.0)
	var bst := StyleBoxFlat.new()
	bst.bg_color = Color(0.10, 0.08, 0.03, 0.92)
	bst.border_color = CyberUiTheme.COL_GOLD
	bst.border_width_left = 3
	bst.border_width_top = 1
	bst.border_width_right = 2
	bst.border_width_bottom = 1
	bst.corner_radius_top_left = 6
	bst.corner_radius_bottom_right = 6
	bal_panel.add_theme_stylebox_override("panel", bst)
	frame.add_child(bal_panel)

	_workshop_chip_lbl = Label.new()
	_workshop_chip_lbl.text = "当前可用芯片：◆ %d" % SaveManager.cyber_chips
	_workshop_chip_lbl.position = Vector2(0.0, 9.0)
	_workshop_chip_lbl.size = Vector2(252.0, 24.0)
	_workshop_chip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	CyberUiTheme.style_label(_workshop_chip_lbl, 16, CyberUiTheme.COL_GOLD, true, 3)
	bal_panel.add_child(_workshop_chip_lbl)

	_workshop_rows_box = VBoxContainer.new()
	_workshop_rows_box.position = Vector2(36.0, 92.0)
	_workshop_rows_box.size = Vector2(864.0, 382.0)
	_workshop_rows_box.add_theme_constant_override("separation", 12)
	frame.add_child(_workshop_rows_box)

	var close_btn := CyberUiTheme.CyberActionButton.new("完成改装  CLOSE", CyberUiTheme.COL_CYAN, true, 16)
	close_btn.key_hint = "ESC"
	close_btn.position = Vector2(308.0, 490.0)
	close_btn.size = Vector2(320.0, 46.0)
	close_btn.pressed.connect(func() -> void:
		AudioSynth.play_sfx("ui_click")
		_workshop_overlay.visible = false
	)
	frame.add_child(close_btn)

func _refresh_workshop_rows() -> void:
	if _workshop_rows_box == null:
		return
	_refresh_chips_display(SaveManager.cyber_chips)
	for ch in _workshop_rows_box.get_children():
		ch.queue_free()

	var row_accents := {
		"atk_boost": CyberUiTheme.COL_PINK,
		"crit_boost": CyberUiTheme.COL_GOLD,
		"start_energy": CyberUiTheme.COL_CYAN,
		"max_vital": CyberUiTheme.COL_GREEN,
	}

	for key in ["atk_boost", "crit_boost", "start_energy", "max_vital"]:
		var cfg: Dictionary = SaveManager.UPGRADE_CONFIG[key]
		var lv: int = SaveManager.get_upgrade_level(key)
		var max_lv: int = int(cfg["max_lv"])
		var cost: int = SaveManager.get_upgrade_cost(key)
		var accent: Color = row_accents.get(key, CyberUiTheme.COL_CYAN)
		var is_max := lv >= max_lv
		var can_buy := (not is_max) and SaveManager.cyber_chips >= cost

		var row := WorkshopUpgradeRow.new()
		row.custom_minimum_size = Vector2(864.0, 84.0)
		row.setup_row(str(cfg["name"]), str(cfg["desc"]), lv, max_lv, cost, CyberUiTheme.COL_GOLD if is_max else accent, is_max, can_buy)
		var k_copy: String = key
		row.upgrade_clicked.connect(func() -> void:
			if SaveManager.try_buy_upgrade(k_copy):
				AudioSynth.play_sfx("powerup", 0.98, 1.08, -2.5)
		)
		_workshop_rows_box.add_child(row)

# =========================================================================
# 战术操作指南弹窗 (左栏立体键帽矩阵 + 右栏三大核心战术机制卡)
# =========================================================================
func _build_help_modal() -> void:
	_help_overlay = Control.new()
	_help_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_help_overlay.visible = false
	add_child(_help_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.025, 0.068, 0.80)
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_help_overlay.visible = false
			AudioSynth.play_sfx("ui_click", 0.92, 1.0, -5.0)
	)
	_help_overlay.add_child(dim)

	var frame := MenuModalFrame.new()
	frame.anchor_left = 0.5
	frame.anchor_right = 0.5
	frame.anchor_top = 0.5
	frame.anchor_bottom = 0.5
	frame.offset_left = -468.0
	frame.offset_right = 468.0
	frame.offset_top = -278.0
	frame.offset_bottom = 278.0
	frame.accent_primary = CyberUiTheme.COL_CYAN
	frame.accent_secondary = CyberUiTheme.COL_PINK
	_help_overlay.add_child(frame)

	var title := Label.new()
	title.text = "战术操作手册 & 核心机制"
	title.position = Vector2(36.0, 20.0)
	title.size = Vector2(520.0, 36.0)
	CyberUiTheme.style_label(title, 26, CyberUiTheme.COL_CYAN, true, 5)
	frame.add_child(title)

	var sub := Label.new()
	sub.text = "TACTICAL CONTROLS & COMBAT MANUAL // 合金弹头 × 超合金冲击"
	sub.position = Vector2(38.0, 56.0)
	sub.size = Vector2(560.0, 18.0)
	CyberUiTheme.style_num_label(sub, 12, CyberUiTheme.COL_TEXT_MUTED, 2)
	frame.add_child(sub)

	# 左栏：可视化 3D 立体键帽操作矩阵
	var key_matrix := ControlsKeycapMatrix.new()
	key_matrix.position = Vector2(36.0, 92.0)
	key_matrix.size = Vector2(424.0, 382.0)
	frame.add_child(key_matrix)

	# 右栏：三大核心战术机制卡片
	var mech_cards := [
		{
			"title": "自适应过载武装  [E] [R] [S]",
			"col": CyberUiTheme.COL_GOLD,
			"body": "击碎军火补给箱或解救被困赛博技师，获得 [color=#18f2ff][b]电弧[E][/b][/color]、[color=#ff7a3d][b]热熔火箭[R][/b][/color]、[color=#ff4d9e][b]散射激光[S][/b][/color] 重火力；双角色实时热切换共享过载弹药并自适应形态！"
		},
		{
			"title": "体势破盾处决  STANCE BREAK!!",
			"col": CyberUiTheme.COL_PINK,
			"body": "重装盾兵与关底泰坦 Boss 拥有黄色 [color=#ffd23f][b]【体势条】[/b][/color]。利用 [color=#ff4d9e][b][E] 专属战技[/b][/color]、EMP 电箱、爆破或背击清空体势，触发 2.5 秒全攻击必暴击瘫痪窗口！"
		},
		{
			"title": "立体双岔路 & 机甲部位拆解",
			"col": CyberUiTheme.COL_CYAN,
			"body": "Zone 2 支持上层 [color=#18f2ff][b]高架传送带[/b][/color] 与下层 [color=#ff7a3d][b]爆破管网[/b][/color] 自由抉择；Zone 4 泰坦机甲左肩导弹巢与右臂激光炮均可独立击毁，彻底废除对应招式！"
		},
	]
	for i in range(mech_cards.size()):
		var mc: Dictionary = mech_cards[i]
		var col: Color = mc["col"]
		var card := Panel.new()
		card.position = Vector2(480.0, 92.0 + float(i) * 130.0)
		card.size = Vector2(420.0, 118.0)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.032, 0.052, 0.122, 0.92)
		st.border_width_left = 4
		st.border_width_top = 1
		st.border_width_right = 1
		st.border_width_bottom = 1
		st.border_color = Color(col.r, col.g, col.b, 0.72)
		st.corner_radius_top_right = 8
		st.corner_radius_bottom_right = 8
		card.add_theme_stylebox_override("panel", st)
		frame.add_child(card)

		var h_lbl := Label.new()
		h_lbl.text = str(mc["title"])
		h_lbl.position = Vector2(16.0, 10.0)
		h_lbl.size = Vector2(390.0, 24.0)
		CyberUiTheme.style_label(h_lbl, 16, col.lightened(0.14), true, 3)
		card.add_child(h_lbl)

		var b_rt := RichTextLabel.new()
		b_rt.bbcode_enabled = true
		b_rt.scroll_active = false
		b_rt.fit_content = false
		b_rt.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		b_rt.position = Vector2(16.0, 38.0)
		b_rt.size = Vector2(388.0, 72.0)
		b_rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b_rt.add_theme_font_override("normal_font", CyberUiTheme.get_body_font())
		b_rt.add_theme_font_override("bold_font", CyberUiTheme.get_ui_font())
		b_rt.add_theme_font_size_override("normal_font_size", 13)
		b_rt.add_theme_font_size_override("bold_font_size", 13)
		b_rt.add_theme_color_override("default_color", CyberUiTheme.COL_TEXT_SEC)
		b_rt.add_theme_constant_override("line_separation", 4)
		b_rt.text = str(mc["body"])
		card.add_child(b_rt)

	var close_btn := CyberUiTheme.CyberActionButton.new("明白 · 关闭手册  CLOSE", CyberUiTheme.COL_CYAN, true, 16)
	close_btn.key_hint = "ESC"
	close_btn.position = Vector2(308.0, 490.0)
	close_btn.size = Vector2(320.0, 46.0)
	close_btn.pressed.connect(func() -> void:
		AudioSynth.play_sfx("ui_click")
		_help_overlay.visible = false
	)
	frame.add_child(close_btn)


# =========================================================================
# 弹窗共用切角装甲框 / 工坊升级行 / 立体键帽操作矩阵
# =========================================================================
class MenuModalFrame extends Control:
	var accent_primary: Color = CyberUiTheme.COL_CYAN
	var accent_secondary: Color = CyberUiTheme.COL_PINK

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var poly := CyberUiTheme.make_chamfer_rect(Rect2(0.0, 0.0, w, h), 22.0, 12.0, 22.0, 12.0)
		CyberUiTheme.draw_cyber_poly(self, poly, Color(0.030, 0.048, 0.118, 0.97), accent_primary, 0.28, 2.2)
		CyberUiTheme.draw_scanlines(self, Rect2(10.0, 10.0, w - 20.0, h - 20.0), Color(0.35, 0.85, 1.0, 0.028), 4.0)
		draw_line(Vector2(36.0, 80.0), Vector2(w - 36.0, 80.0), Color(accent_primary.r, accent_primary.g, accent_primary.b, 0.42), 1.6)
		draw_rect(Rect2(36.0, 78.0, 128.0, 3.5), accent_secondary, true)
		CyberUiTheme.draw_corner_brackets(self, Rect2(10.0, 10.0, w - 20.0, h - 20.0), 16.0, Color(accent_primary.r, accent_primary.g, accent_primary.b, 0.50), 1.5)


class WorkshopUpgradeRow extends Control:
	signal upgrade_clicked

	var _title: String = ""
	var _desc: String = ""
	var _lv: int = 0
	var _max_lv: int = 5
	var _accent: Color = CyberUiTheme.COL_CYAN
	var _is_max: bool = false
	var _buy_btn: CyberUiTheme.CyberActionButton

	func setup_row(t: String, d: String, lv: int, max_lv: int, cost: int, accent: Color, is_max: bool, can_buy: bool) -> void:
		_title = t
		_desc = d
		_lv = lv
		_max_lv = max_lv
		_accent = accent
		_is_max = is_max

		_buy_btn = CyberUiTheme.CyberActionButton.new(
			"★ 已满级 MAX" if is_max else ("强化  ◆ %d" % cost),
			CyberUiTheme.COL_GOLD if is_max else (accent if can_buy else Color(0.45, 0.50, 0.62)),
			can_buy,
			15
		)
		_buy_btn.disabled = is_max or (not can_buy)
		_buy_btn.position = Vector2(648.0, 19.0)
		_buy_btn.size = Vector2(196.0, 46.0)
		_buy_btn.pressed.connect(func() -> void: upgrade_clicked.emit())
		add_child(_buy_btn)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var poly := CyberUiTheme.make_chamfer_rect(Rect2(0.0, 0.0, w, h), 10.0, 6.0, 10.0, 6.0)
		CyberUiTheme.draw_cyber_poly(self, poly, Color(0.044, 0.068, 0.152, 0.94), Color(_accent.r, _accent.g, _accent.b, 0.62), 0.14, 1.5)
		draw_rect(Rect2(0.0, 12.0, 4.5, h - 24.0), _accent, true)

		var f_ui := CyberUiTheme.get_ui_font()
		var f_body := CyberUiTheme.get_body_font()
		var f_num := CyberUiTheme.get_num_font()
		CyberUiTheme.draw_outlined_string(self, f_ui, Vector2(22.0, 29.0), _title, HORIZONTAL_ALIGNMENT_LEFT, 260.0, 18, CyberUiTheme.COL_TEXT_PRI, CyberUiTheme.COL_OUTLINE, 3)
		CyberUiTheme.draw_outlined_string(self, f_num, Vector2(220.0, 28.0), "LV %d / %d" % [_lv, _max_lv], HORIZONTAL_ALIGNMENT_LEFT, 100.0, 13, _accent.lightened(0.20), CyberUiTheme.COL_OUTLINE, 2)
		draw_string(f_body, Vector2(22.0, 52.0), _desc, HORIZONTAL_ALIGNMENT_LEFT, 580.0, 13, CyberUiTheme.COL_TEXT_SEC)

		# 分段霓虹等级进度条
		var seg_w := 44.0
		var gap := 6.0
		for i in range(_max_lv):
			var sx := 22.0 + float(i) * (seg_w + gap)
			var lit := i < _lv
			var col := _accent if lit else Color(0.14, 0.20, 0.34, 0.85)
			CyberUiTheme.draw_slanted_bar(self, sx, 62.0, seg_w, 9.0, 4.0, 1.0, col)
			if lit:
				CyberUiTheme.draw_slanted_bar(self, sx + 1.0, 63.0, seg_w, 2.5, 1.0, 1.0, Color(1.0, 1.0, 1.0, 0.45))


class ControlsKeycapMatrix extends Control:
	const ROWS := [
		{"keys": ["A", "D"], "title": "左右移动", "desc": "高速横向推进 / 空中微调", "col": Color(0.85, 0.94, 1.0)},
		{"keys": ["SPACE"], "title": "多段跳跃", "desc": "二段跳（装反重力靴解锁三段跳）", "col": Color(0.06, 0.95, 1.0)},
		{"keys": ["J", "左键"], "title": "主武器攻击", "desc": "雷恩三连斩 / 星野脉冲连射", "col": Color(1.0, 0.84, 0.24)},
		{"keys": ["E"], "title": "专属破盾战技", "desc": "雷恩裂地升龙斩 / 星野EMP雷", "col": Color(1.0, 0.22, 0.58)},
		{"keys": ["SHIFT", "右键"], "title": "战术闪避", "desc": "无敌帧突进，瞬间取消攻击后摇", "col": Color(0.06, 0.95, 1.0)},
		{"keys": ["U"], "title": "全屏觉醒大招", "desc": "左下反应堆满 100% 时释放", "col": Color(1.0, 0.84, 0.24)},
		{"keys": ["TAB"], "title": "双特工热切换", "desc": "随时无缝切换雷恩与星野", "col": Color(0.76, 0.38, 1.0)},
		{"keys": ["ESC"], "title": "战术暂停菜单", "desc": "暂停战局 / 音乐开关 / 重开", "col": Color(0.65, 0.78, 0.92)},
	]

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var poly := CyberUiTheme.make_chamfer_rect(Rect2(0.0, 0.0, w, h), 10.0, 10.0, 10.0, 10.0)
		CyberUiTheme.draw_cyber_poly(self, poly, Color(0.025, 0.042, 0.102, 0.92), Color(0.06, 0.92, 1.0, 0.48), 0.12, 1.4)

		var f_ui := CyberUiTheme.get_ui_font()
		var f_body := CyberUiTheme.get_body_font()
		var row_h := (h - 20.0) / float(ROWS.size())

		for i in range(ROWS.size()):
			var r_data: Dictionary = ROWS[i]
			var y_top := 10.0 + float(i) * row_h
			var cy := y_top + row_h * 0.5
			if i % 2 == 1:
				draw_rect(Rect2(6.0, y_top, w - 12.0, row_h), Color(0.06, 0.10, 0.22, 0.36), true)

			var col: Color = r_data["col"]
			var keys: Array = r_data["keys"]
			var kx := 16.0
			for k_str in keys:
				var ks := str(k_str)
				var kw := maxf(26.0, float(ks.length()) * 9.5 + 14.0)
				CyberUiTheme.draw_keycap(self, Vector2(kx + kw * 0.5, cy), Vector2(kw, 22.0), ks, col, true, 10)
				kx += kw + 6.0

			CyberUiTheme.draw_outlined_string(self, f_ui, Vector2(138.0, cy - 2.0), str(r_data["title"]), HORIZONTAL_ALIGNMENT_LEFT, 120.0, 14, CyberUiTheme.COL_TEXT_PRI, CyberUiTheme.COL_OUTLINE, 2)
			draw_string(f_body, Vector2(138.0, cy + 14.5), str(r_data["desc"]), HORIZONTAL_ALIGNMENT_LEFT, w - 150.0, 11, CyberUiTheme.COL_TEXT_MUTED)


# =========================================================================
# 天台工业护栏、粉红地灯甲板与顶部「NEON BREAKER / 选择角色」几何装饰层
# =========================================================================
class RooftopAndHeaderDecor extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var deck_y := h * 0.716

		# 顶部深蓝夜幕渐变压暗条
		draw_rect(Rect2(0.0, 0.0, w, 78.0), Color(0.018, 0.036, 0.098, 0.72), true)

		# 角色脚下贯穿全屏的赛博工业天台护栏与粉红灯带甲板
		var rail_col := Color(0.09, 0.12, 0.22, 0.92)
		var rail_hi := Color(0.24, 0.32, 0.50, 0.75)
		draw_line(Vector2(0.0, deck_y - 44.0), Vector2(w, deck_y - 44.0), rail_col, 5.0)
		draw_line(Vector2(0.0, deck_y - 45.5), Vector2(w, deck_y - 45.5), rail_hi, 1.5)
		draw_line(Vector2(0.0, deck_y - 20.0), Vector2(w, deck_y - 20.0), rail_col, 4.0)
		var rx := 28.0
		while rx < w:
			draw_rect(Rect2(rx - 3.0, deck_y - 44.0, 6.0, 46.0), rail_col, true)
			rx += 88.0

		draw_rect(Rect2(0.0, deck_y, w, h - deck_y), Color(0.032, 0.048, 0.108, 0.95), true)
		draw_line(Vector2(0.0, deck_y), Vector2(w, deck_y), Color(0.25, 0.34, 0.52, 0.85), 3.0)
		draw_line(Vector2(0.0, deck_y + 18.0), Vector2(w, deck_y + 18.0), Color(0.14, 0.20, 0.34, 0.80), 2.0)

		var pink_glow := Color(1.0, 0.18, 0.62, 0.22)
		var pink_core := Color(1.0, 0.32, 0.72, 0.95)
		var lx := 52.0
		while lx < w - 40.0:
			draw_rect(Rect2(lx - 8.0, deck_y - 3.0, 44.0, 10.0), pink_glow, true)
			draw_rect(Rect2(lx, deck_y, 28.0, 3.5), pink_core, true)
			lx += 142.0

		# 左上 NEON BREAKER 标志下方青色斜切承托线
		var cyan := CyberUiTheme.COL_CYAN
		draw_polyline(PackedVector2Array([Vector2(20.0, 12.0), Vector2(8.0, 48.0), Vector2(252.0, 48.0)]), cyan, 2.4, true)
		draw_polyline(PackedVector2Array([Vector2(8.0, 48.0), Vector2(252.0, 48.0)]), Color(0.0, 0.88, 1.0, 0.26), 6.0, true)

		# 顶部居中「选择角色」左右对称青色机甲翼装饰线
		var cx := w * 0.5
		var wing_l := PackedVector2Array([Vector2(cx - 244.0, 32.0), Vector2(cx - 128.0, 32.0), Vector2(cx - 108.0, 50.0), Vector2(cx - 88.0, 50.0)])
		var wing_r := PackedVector2Array([Vector2(cx + 244.0, 32.0), Vector2(cx + 128.0, 32.0), Vector2(cx + 108.0, 50.0), Vector2(cx + 88.0, 50.0)])
		draw_polyline(wing_l, cyan, 2.0, true)
		draw_polyline(wing_r, cyan, 2.0, true)
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - 122.0, 31.0),
			Vector2(cx - 110.0, 31.0),
			Vector2(cx - 94.0, 50.0),
			Vector2(cx - 106.0, 50.0),
		]), cyan)
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx + 122.0, 31.0),
			Vector2(cx + 110.0, 31.0),
			Vector2(cx + 94.0, 50.0),
			Vector2(cx + 106.0, 50.0),
		]), cyan)


# =========================================================================
# 单张大型切角角色立绘展示卡 (动态呼吸立绘 + 技能铭牌 + 三维战力微条)
# =========================================================================
class CharacterSelectCard extends Control:
	signal card_activated(char_id: String)

	const CARD_W: float = 468.0
	const CARD_H: float = 556.0
	const CHAMFER: float = 22.0
	const DECK_LOCAL_Y: float = 398.0

	var char_id: String = "hoshino"
	var _accent: Color = CyberUiTheme.COL_CYAN
	var _stats: Array = [0.85, 0.90, 0.75]
	var _selected: bool = false
	var _hovered: bool = false
	var _focus_cur: float = 1.0
	var _select_impulse: float = 0.0
	var _t: float = 0.0

	var _portrait_sp: Sprite2D
	var _shader_mat: ShaderMaterial
	var _selected_lbl: Label
	var _action_hint_lbl: Label

	func setup_character(
		cid: String,
		c_type: int,
		tex: Texture2D,
		name_str: String,
		role_str: String,
		trait_str: String,
		skill_str: String,
		stats_arr: Array,
		accent_col: Color,
		phase_off: float
	) -> void:
		char_id = cid
		_accent = accent_col
		_stats = stats_arr
		size = Vector2(CARD_W, CARD_H)
		custom_minimum_size = size
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

		mouse_entered.connect(func() -> void:
			_hovered = true
			AudioSynth.play_sfx("ui_hover", 0.96, 1.06, -6.5)
			queue_redraw()
		)
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw()
		)

		_shader_mat = ShaderMaterial.new()
		_shader_mat.shader = LIVE_PORTRAIT_SHADER
		_shader_mat.set_shader_parameter("char_type", c_type)
		_shader_mat.set_shader_parameter("phase_offset", phase_off)
		_shader_mat.set_shader_parameter("focus_amount", 1.0)
		_shader_mat.set_shader_parameter("select_impulse", 0.0)

		_portrait_sp = Sprite2D.new()
		_portrait_sp.texture = tex
		_portrait_sp.centered = false
		_portrait_sp.offset = Vector2(-384.0, -941.0)
		_portrait_sp.position = Vector2(CARD_W * 0.5, DECK_LOCAL_Y)
		_portrait_sp.scale = Vector2(0.412, 0.412)
		_portrait_sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_portrait_sp.material = _shader_mat
		add_child(_portrait_sp)

		# 左上角「已选中」斜切角标文字
		_selected_lbl = Label.new()
		_selected_lbl.text = "已选中"
		_selected_lbl.position = Vector2(18.0, 5.0)
		_selected_lbl.size = Vector2(96.0, 26.0)
		_selected_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_selected_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_selected_lbl.add_theme_font_override("font", CyberUiTheme.get_ui_font())
		_selected_lbl.add_theme_font_size_override("font_size", 15)
		_selected_lbl.add_theme_color_override("font_color", Color(0.02, 0.05, 0.11))
		add_child(_selected_lbl)

		# 右上角悬停轻提示
		_action_hint_lbl = Label.new()
		_action_hint_lbl.position = Vector2(CARD_W - 156.0, 10.0)
		_action_hint_lbl.size = Vector2(138.0, 22.0)
		_action_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_action_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		CyberUiTheme.style_label(_action_hint_lbl, 12, _accent.lightened(0.25), true, 2)
		_action_hint_lbl.visible = false
		add_child(_action_hint_lbl)

		# 底部斜杠 + 角色主名称居中组合
		var name_row := HBoxContainer.new()
		name_row.position = Vector2(0.0, 410.0)
		name_row.size = Vector2(CARD_W, 34.0)
		name_row.alignment = BoxContainer.ALIGNMENT_CENTER
		name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_row.add_theme_constant_override("separation", 10)
		add_child(name_row)

		var slash_icon := SlashAccentMark.new()
		slash_icon.mark_color = _accent
		slash_icon.custom_minimum_size = Vector2(12.0, 26.0)
		slash_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_row.add_child(slash_icon)

		var name_lbl := Label.new()
		name_lbl.text = name_str
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.add_theme_font_override("font", CyberUiTheme.get_display_font())
		name_lbl.add_theme_font_size_override("font_size", 24)
		name_lbl.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
		name_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.10))
		name_lbl.add_theme_constant_override("outline_size", 4)
		name_row.add_child(name_lbl)

		# 职业定位副标题
		var role_lbl := Label.new()
		role_lbl.text = role_str + "  ·  " + trait_str
		role_lbl.position = Vector2(12.0, 446.0)
		role_lbl.size = Vector2(CARD_W - 24.0, 22.0)
		role_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		role_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		CyberUiTheme.style_label(role_lbl, 13, _accent.lightened(0.18), true, 2)
		add_child(role_lbl)

		# 专属战技与大招速览行
		var skill_lbl := Label.new()
		skill_lbl.text = skill_str
		skill_lbl.position = Vector2(16.0, 474.0)
		skill_lbl.size = Vector2(CARD_W - 32.0, 20.0)
		skill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		skill_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		CyberUiTheme.style_label(skill_lbl, 12, CyberUiTheme.COL_TEXT_SEC, false, 2)
		add_child(skill_lbl)

	func set_selected_state(sel: bool, bounce: bool) -> void:
		_selected = sel
		if _selected_lbl:
			_selected_lbl.visible = sel
		if bounce:
			_select_impulse = 1.0
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			card_activated.emit(char_id)

	func _process(delta: float) -> void:
		_t += delta
		var target_focus: float = 1.0 if _selected else (0.74 if _hovered else 0.38)
		_focus_cur = move_toward(_focus_cur, target_focus, 4.5 * delta)
		_select_impulse = move_toward(_select_impulse, 0.0, 3.8 * delta)

		if _shader_mat:
			_shader_mat.set_shader_parameter("focus_amount", _focus_cur)
			_shader_mat.set_shader_parameter("select_impulse", sin(_select_impulse * PI) * 0.85)

		if _portrait_sp:
			var target_sc: float = 0.422 if _selected else (0.414 if _hovered else 0.402)
			var cur_s: float = lerpf(_portrait_sp.scale.x, target_sc, minf(1.0, 10.0 * delta))
			_portrait_sp.scale = Vector2(cur_s, cur_s)

		if _action_hint_lbl:
			_action_hint_lbl.visible = _hovered
			_action_hint_lbl.text = "▶ 点击立即出击" if _selected else "点击切换特工"

		if _selected or _hovered or _select_impulse > 0.001:
			queue_redraw()

	func _draw() -> void:
		var w: float = CARD_W
		var h: float = CARD_H
		var c: float = CHAMFER

		var oct := CyberUiTheme.make_chamfer_rect(Rect2(0.0, 0.0, w, h), c, c, c, c)
		var closed := CyberUiTheme.close_poly(oct)

		# 1. 上半部通透深蓝玻璃舱衬底
		draw_colored_polygon(oct, Color(0.025, 0.048, 0.115, 0.44 if _selected else 0.56))
		CyberUiTheme.draw_scanlines(self, Rect2(14.0, 34.0, w - 28.0, 360.0), Color(_accent.r, _accent.g, _accent.b, 0.024), 6.0)

		# 2. 选中态角色背后聚光氛围光晕
		if _focus_cur > 0.42:
			var glow_a: float = (_focus_cur - 0.35) * 0.24
			draw_circle(Vector2(w * 0.5, 224.0), 152.0, Color(_accent.r, _accent.g, _accent.b, glow_a * 0.65))
			draw_circle(Vector2(w * 0.5, DECK_LOCAL_Y - 6.0), 112.0, Color(_accent.r, _accent.g, _accent.b, glow_a * 0.55))

		# 3. 角色双靴接地投影椭圆
		draw_set_transform(Vector2(w * 0.5, DECK_LOCAL_Y + 2.0), 0.0, Vector2(1.0, 0.16))
		draw_circle(Vector2.ZERO, 106.0, Color(0.01, 0.02, 0.05, 0.72))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 4. 下半部切角深色铭牌底座 (y = 402..h)
		var base_poly := PackedVector2Array([
			Vector2(1.5, 402.0),
			Vector2(w - 1.5, 402.0),
			Vector2(w - 1.5, h - c),
			Vector2(w - c, h - 1.5),
			Vector2(c, h - 1.5),
			Vector2(1.5, h - c),
		])
		draw_colored_polygon(base_poly, Color(0.030, 0.048, 0.114, 0.92))
		draw_line(Vector2(2.0, 402.0), Vector2(w - 2.0, 402.0), Color(_accent.r, _accent.g, _accent.b, 0.50 if _selected else 0.22), 1.6)
		draw_line(Vector2(56.0, 502.0), Vector2(w - 56.0, 502.0), Color(0.50, 0.66, 0.86, 0.32), 1.0)

		# 底部三维战力属性微条 (火力 / 机动 / 破盾)
		var stat_names := ["火力", "机动", "破盾"]
		var col_w := 124.0
		var start_x := (w - (col_w * 3.0 + 24.0)) * 0.5
		var f_body := CyberUiTheme.get_body_font()
		for i in range(3):
			var sx := start_x + float(i) * (col_w + 12.0)
			var val := float(_stats[i]) if i < _stats.size() else 0.8
			draw_string(f_body, Vector2(sx, 526.0), stat_names[i], HORIZONTAL_ALIGNMENT_LEFT, 34.0, 12, CyberUiTheme.COL_TEXT_MUTED)
			CyberUiTheme.draw_slanted_bar(self, sx + 34.0, 517.0, col_w - 38.0, 9.0, 3.5, 1.0, Color(0.10, 0.15, 0.26, 0.90))
			CyberUiTheme.draw_slanted_bar(self, sx + 34.0, 517.0, col_w - 38.0, 9.0, 3.5, val, _accent if _selected else Color(_accent.r, _accent.g, _accent.b, 0.70))

		# 5. 切角八边形发光边框 + 角落扫描线装饰
		if _selected:
			var pulse: float = 0.88 + 0.12 * sin(_t * 4.2)
			draw_polyline(closed, Color(_accent.r, _accent.g, _accent.b, 0.15 * pulse), 14.0, true)
			draw_polyline(closed, Color(_accent.r, _accent.g, _accent.b, 0.36 * pulse), 6.5, true)
			draw_polyline(closed, _accent.lightened(0.18), 3.2, true)

			var ribbon := PackedVector2Array([
				Vector2(c, 0.0),
				Vector2(138.0, 0.0),
				Vector2(116.0, 34.0),
				Vector2(0.0, 34.0),
				Vector2(0.0, c),
			])
			draw_colored_polygon(ribbon, _accent.lightened(0.08))
		else:
			var idle_a: float = 0.94 if _hovered else 0.72
			if _hovered:
				draw_polyline(closed, Color(_accent.r, _accent.g, _accent.b, 0.24), 6.0, true)
			draw_polyline(closed, Color(_accent.r, _accent.g, _accent.b, idle_a), 2.0, true)


class SlashAccentMark extends Control:
	var mark_color: Color = CyberUiTheme.COL_CYAN

	func _draw() -> void:
		var pts := PackedVector2Array([
			Vector2(6.0, 3.0),
			Vector2(11.5, 3.0),
			Vector2(5.5, 24.0),
			Vector2(0.0, 24.0),
		])
		draw_colored_polygon(pts, mark_color)


class MenuNeonParticles extends Node2D:
	var _pts: Array[Dictionary] = []

	func _ready() -> void:
		for i in range(44):
			_pts.append({
				"pos": Vector2(randf_range(0, 1280), randf_range(60, 620)),
				"vel": Vector2(randf_range(-18, 12), randf_range(-28, -9)),
				"r": randf_range(1.4, 3.0),
				"cyan": i % 2 == 0
			})

	func _process(delta: float) -> void:
		for p in _pts:
			var np: Vector2 = (p["pos"] as Vector2) + (p["vel"] as Vector2) * delta
			if np.x < -10.0:
				np.x = 1290.0
			elif np.x > 1290.0:
				np.x = -10.0
			if np.y < 55.0:
				np.y = 620.0
			p["pos"] = np
		queue_redraw()

	func _draw() -> void:
		for p in _pts:
			var c := Color(0.08, 0.95, 1.0, 0.36) if bool(p["cyan"]) else Color(1.0, 0.22, 0.62, 0.34)
			draw_circle(p["pos"] as Vector2, float(p["r"]), c)
