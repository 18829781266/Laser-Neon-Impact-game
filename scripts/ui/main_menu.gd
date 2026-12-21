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
var _stage_select_overlay: Control
var _boss_select_overlay: Control

func _ready() -> void:
	GameManager.in_combat_stage = false
	Engine.time_scale = 1.0
	GameManager.clear_pause_reasons()
	AudioSynth.set_boss_bgm(false, 1.0)
	_build_menu()
	_refresh_selection_visuals(false)
	_refresh_chips_display(SaveManager.cyber_chips)
	SaveManager.chips_changed.connect(_refresh_chips_display)
	SaveManager.upgrades_changed.connect(_refresh_workshop_rows)

func _is_any_modal_open() -> bool:
	return (_workshop_overlay != null and _workshop_overlay.visible) \
		or (_help_overlay != null and _help_overlay.visible) \
		or (_stage_select_overlay != null and _stage_select_overlay.visible) \
		or (_boss_select_overlay != null and _boss_select_overlay.visible)

func _close_all_modals() -> void:
	if _workshop_overlay:
		_workshop_overlay.visible = false
	if _help_overlay:
		_help_overlay.visible = false
	if _stage_select_overlay:
		_stage_select_overlay.visible = false
	if _boss_select_overlay:
		_boss_select_overlay.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if _is_any_modal_open():
		if event.is_action_pressed("pause_menu"):
			_close_all_modals()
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
	if _is_any_modal_open():
		return
	if GameManager.selected_char == cid:
		_launch_mission()
	else:
		_select_character(cid)

func _launch_mission() -> void:
	GameManager.boss_direct_mode = false
	AudioSynth.play_sfx("powerup", 1.0, 1.08, -2.0)
	get_tree().change_scene_to_file("res://scenes/demo_stage.tscn")

func _launch_stage_by_id(sid: String, direct_boss: bool = false) -> void:
	GameManager.current_stage_id = sid
	GameManager.boss_direct_mode = direct_boss
	AudioSynth.play_sfx("powerup", 1.05, 1.15, -1.5)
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

	# 4. 左上双色斜体霓虹标志 NEON BREAKER + 顶部中央机甲翼「选择角色」+ 正中「点击立即出击」浮空按钮
	var logo_holder := Node2D.new()
	logo_holder.position = Vector2(24.0, 10.0)
	logo_holder.skew = -0.20
	add_child(logo_holder)

	var logo_hbox := HBoxContainer.new()
	logo_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo_hbox.add_theme_constant_override("separation", 8)
	logo_holder.add_child(logo_hbox)

	var logo_neon := Label.new()
	logo_neon.text = "NEON"
	logo_neon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo_neon.add_theme_font_override("font", CyberUiTheme.get_display_font())
	logo_neon.add_theme_font_size_override("font_size", 28)
	logo_neon.add_theme_color_override("font_color", Color(0.95, 1.0, 1.0))
	logo_neon.add_theme_color_override("font_outline_color", Color(0.04, 0.88, 1.0))
	logo_neon.add_theme_constant_override("outline_size", 6)
	logo_hbox.add_child(logo_neon)

	var logo_brk := Label.new()
	logo_brk.text = "BREAKER"
	logo_brk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo_brk.add_theme_font_override("font", CyberUiTheme.get_display_font())
	logo_brk.add_theme_font_size_override("font_size", 28)
	logo_brk.add_theme_color_override("font_color", Color(1.0, 0.94, 0.99))
	logo_brk.add_theme_color_override("font_outline_color", Color(0.98, 0.16, 0.56))
	logo_brk.add_theme_constant_override("outline_size", 6)
	logo_hbox.add_child(logo_brk)

	var logo_sub := Label.new()
	logo_sub.text = "霓虹冲击 · CYBER ACTION"
	logo_sub.position = Vector2(18.0, 50.0)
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
	center_title.offset_bottom = 50.0
	center_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_title.add_theme_font_override("font", CyberUiTheme.get_display_font())
	center_title.add_theme_font_size_override("font_size", 33)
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
	center_sub.offset_top = 50.0
	center_sub.offset_bottom = 68.0
	center_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	CyberUiTheme.style_label(center_sub, 11, CyberUiTheme.COL_TEXT_MUTED, false, 2)
	add_child(center_sub)

	# 中央只展示特工，不设置重复出击按钮；唯一主行动按钮置于底部。
	var deployment_tag := Label.new()
	deployment_tag.text = "01  /  选择首发特工     02  /  确认战术部署"
	deployment_tag.anchor_left = 0.5
	deployment_tag.anchor_right = 0.5
	deployment_tag.offset_left = -210.0
	deployment_tag.offset_right = 210.0
	deployment_tag.offset_top = 79.0
	deployment_tag.offset_bottom = 99.0
	deployment_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	deployment_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	CyberUiTheme.style_num_label(deployment_tag, 10, CyberUiTheme.COL_CYAN_SOFT, 2)
	add_child(deployment_tag)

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

	# 6. 左右并列开放式全息投影角色展示台 (参考图1:1无闭环框遮挡 + 底部三维激光底座!)
	var cards_holder := Control.new()
	cards_holder.anchor_left = 0.5
	cards_holder.anchor_right = 0.5
	cards_holder.anchor_top = 0.5
	cards_holder.anchor_bottom = 0.5
	cards_holder.offset_left = -548.0
	cards_holder.offset_right = 548.0
	cards_holder.offset_top = -268.0
	cards_holder.offset_bottom = 278.0
	cards_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cards_holder)

	_card_hoshino = CharacterSelectCard.new()
	_card_hoshino.position = Vector2(0.0, 0.0)
	_card_hoshino.setup_character(
		"hoshino",
		0,
		TEX_HOSHINO,
		"星野 HOSHINO",
		"AGENT 01 //",
		"机动脉冲射手",
		"远程压制 · 灵活走位 · 弹幕牵制",
		"[E] 后空翻EMP雷",
		"[U] 远古粒子炮",
		[0.85, 0.96, 0.62],
		CyberUiTheme.COL_CYAN,
		0.0
	)
	_card_hoshino.card_activated.connect(_on_card_activated)
	cards_holder.add_child(_card_hoshino)

	_card_ryan = CharacterSelectCard.new()
	_card_ryan.position = Vector2(580.0, 0.0)
	_card_ryan.setup_character(
		"ryan",
		1,
		TEX_RYAN,
		"雷恩 RYAN",
		"AGENT 02 //",
		"重装近战战士",
		"巨剑破盾 · 霸体硬刚 · 近身爆发",
		"[E] 裂地升龙斩",
		"[U] 深渊奥秘吞噬",
		[0.88, 0.58, 0.95],
		Color(1.0, 0.22, 0.54),
		1.85
	)
	_card_ryan.card_activated.connect(_on_card_activated)
	cards_holder.add_child(_card_ryan)

	# 7. 底部对称三联战术部署终端：[🗺 战役选关(25关)] + [▶ 确认部署出击] + [⚔ 领主直通(8 BOSS)]
	var btn_campaign := CyberUiTheme.CyberActionButton.new("🗺  战役选关 (25关)", CyberUiTheme.COL_CYAN, false, 15)
	btn_campaign.anchor_left = 0.5
	btn_campaign.anchor_right = 0.5
	btn_campaign.anchor_top = 1.0
	btn_campaign.anchor_bottom = 1.0
	btn_campaign.offset_left = -480.0
	btn_campaign.offset_right = -254.0
	btn_campaign.offset_top = -86.0
	btn_campaign.offset_bottom = -30.0
	btn_campaign.pressed.connect(func() -> void:
		AudioSynth.play_sfx("ui_click")
		_close_all_modals()
		_stage_select_overlay.visible = true
	)
	add_child(btn_campaign)

	_start_btn = CyberUiTheme.CyberActionButton.new("▶  确认部署 · 立即出击", CyberUiTheme.COL_CYAN, true, 17)
	_start_btn.key_hint = "SPACE"
	_start_btn.anchor_left = 0.5
	_start_btn.anchor_right = 0.5
	_start_btn.anchor_top = 1.0
	_start_btn.anchor_bottom = 1.0
	_start_btn.offset_left = -242.0
	_start_btn.offset_right = 242.0
	_start_btn.offset_top = -90.0
	_start_btn.offset_bottom = -30.0
	_start_btn.pressed.connect(_launch_mission)
	add_child(_start_btn)

	var btn_boss_rush := CyberUiTheme.CyberActionButton.new("⚔  领主直通 (8 BOSS)", CyberUiTheme.COL_GOLD, false, 15)
	btn_boss_rush.anchor_left = 0.5
	btn_boss_rush.anchor_right = 0.5
	btn_boss_rush.anchor_top = 1.0
	btn_boss_rush.anchor_bottom = 1.0
	btn_boss_rush.offset_left = 254.0
	btn_boss_rush.offset_right = 480.0
	btn_boss_rush.offset_top = -86.0
	btn_boss_rush.offset_bottom = -30.0
	btn_boss_rush.pressed.connect(func() -> void:
		AudioSynth.play_sfx("ui_click")
		_close_all_modals()
		_boss_select_overlay.visible = true
	)
	add_child(btn_boss_rush)

	var footer_hint := Label.new()
	footer_hint.text = "A / D 切换首发特工  ·  支持 25 关完整战役选关或 8 大领主一键直通试玩"
	footer_hint.anchor_left = 0.5
	footer_hint.anchor_right = 0.5
	footer_hint.anchor_top = 1.0
	footer_hint.anchor_bottom = 1.0
	footer_hint.offset_left = -360.0
	footer_hint.offset_right = 360.0
	footer_hint.offset_top = -22.0
	footer_hint.offset_bottom = -4.0
	footer_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	CyberUiTheme.style_label(footer_hint, 11, CyberUiTheme.COL_TEXT_MUTED, false, 2)
	add_child(footer_hint)

	_build_workshop_modal()
	_build_help_modal()
	_build_stage_select_modal()
	_build_boss_select_modal()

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
		var sid := GameManager.current_stage_id if CampaignData.STAGES.has(GameManager.current_stage_id) else "S01"
		if is_hoshino:
			_start_btn.text = "▶  以【星野 HOSHINO】出击 [%s]" % sid
			_start_btn.accent = CyberUiTheme.COL_CYAN
		else:
			_start_btn.text = "▶  以【雷恩 RYAN】出击 [%s]" % sid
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
# 天台工业护栏、两侧全息投射柱、中央斜切双色激光分界线与顶部标题机甲翼纹饰层
# =========================================================================
class RooftopAndHeaderDecor extends Control:
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var deck_y := h * 0.678
		var cx := w * 0.5
		var cyan := CyberUiTheme.COL_CYAN
		var pink := Color(1.0, 0.22, 0.54)

		# 1. 顶部深蓝夜幕渐变压暗带 + 中央「选择角色」梯形全息天顶舱
		draw_rect(Rect2(0.0, 0.0, w, 74.0), Color(0.015, 0.030, 0.088, 0.76), true)
		var cap_poly := PackedVector2Array([
			Vector2(cx - 280.0, 0.0),
			Vector2(cx + 280.0, 0.0),
			Vector2(cx + 230.0, 74.0),
			Vector2(cx - 230.0, 74.0),
		])
		draw_colored_polygon(cap_poly, Color(0.032, 0.072, 0.165, 0.88))
		draw_polyline(PackedVector2Array([
			Vector2(0.0, 56.0), Vector2(cx - 246.0, 56.0), Vector2(cx - 226.0, 74.0),
			Vector2(cx + 226.0, 74.0), Vector2(cx + 246.0, 56.0), Vector2(w, 56.0),
		]), Color(0.08, 0.88, 1.0, 0.68), 2.0, true)
		draw_polyline(PackedVector2Array([Vector2(cx - 262.0, 28.0), Vector2(cx - 122.0, 28.0), Vector2(cx - 104.0, 44.0)]), cyan, 2.2, true)
		draw_polyline(PackedVector2Array([Vector2(cx + 262.0, 28.0), Vector2(cx + 122.0, 28.0), Vector2(cx + 104.0, 44.0)]), cyan, 2.2, true)

		# 2. 左上 NEON BREAKER 下方青色折线托翼 + 4 道斜杠 ////
		draw_polyline(PackedVector2Array([Vector2(22.0, 12.0), Vector2(10.0, 46.0), Vector2(256.0, 46.0)]), cyan, 2.4, true)
		draw_polyline(PackedVector2Array([Vector2(10.0, 46.0), Vector2(256.0, 46.0)]), Color(0.0, 0.88, 1.0, 0.28), 6.0, true)
		CyberUiTheme.draw_hazard_stripes(self, 212.0, 50.0, 4, 4.0, 4.0, 9.0, 3.0, cyan)

		# 3. 角色下方深色天台工业护栏 + 全息投射箱 + 甲板底衬
		var rail_col := Color(0.08, 0.11, 0.21, 0.94)
		var rail_hi := Color(0.24, 0.34, 0.54, 0.78)
		draw_line(Vector2(0.0, deck_y - 38.0), Vector2(w, deck_y - 38.0), rail_col, 4.5)
		draw_line(Vector2(0.0, deck_y - 39.5), Vector2(w, deck_y - 39.5), rail_hi, 1.4)
		draw_line(Vector2(0.0, deck_y - 16.0), Vector2(w, deck_y - 16.0), rail_col, 3.6)
		var rx := 24.0
		while rx < w:
			draw_rect(Rect2(rx - 3.0, deck_y - 38.0, 5.5, 40.0), rail_col, true)
			rx += 84.0

		draw_rect(Rect2(0.0, deck_y, w, h - deck_y), Color(0.028, 0.042, 0.098, 0.92), true)
		draw_line(Vector2(0.0, deck_y), Vector2(w, deck_y), Color(0.24, 0.35, 0.55, 0.82), 2.5)
		draw_rect(Rect2(0.0, deck_y + 12.0, w, h - deck_y - 12.0), Color(0.020, 0.030, 0.072, 0.86), true)

		# 左右全息灯柱投射器 (左青蓝 / 右绯红)
		_draw_projector_box(Vector2(56.0, deck_y - 16.0), cyan, false)
		_draw_projector_box(Vector2(w - 56.0, deck_y - 16.0), pink, true)

		# 4. 正中斜切双色激光分界线 (青蓝左晕 + 纯白锋刃 + 绯红右晕)
		var beam_top := Vector2(cx + 22.0, 178.0)
		var beam_bot := Vector2(cx - 28.0, deck_y - 4.0)
		var b_pulse := 0.86 + 0.14 * sin(_t * 5.2)
		draw_line(beam_top + Vector2(-4.0, 0.0), beam_bot + Vector2(-4.0, 0.0), Color(cyan.r, cyan.g, cyan.b, 0.22 * b_pulse), 16.0, true)
		draw_line(beam_top + Vector2(4.0, 0.0), beam_bot + Vector2(4.0, 0.0), Color(pink.r, pink.g, pink.b, 0.22 * b_pulse), 16.0, true)
		draw_line(beam_top + Vector2(-2.0, 0.0), beam_bot + Vector2(-2.0, 0.0), Color(cyan.r, cyan.g, cyan.b, 0.55 * b_pulse), 5.0, true)
		draw_line(beam_top + Vector2(2.0, 0.0), beam_bot + Vector2(2.0, 0.0), Color(pink.r, pink.g, pink.b, 0.55 * b_pulse), 5.0, true)
		draw_line(beam_top, beam_bot, Color(1.0, 1.0, 1.0, 0.94 * b_pulse), 2.4, true)

	func _draw_projector_box(pos: Vector2, col: Color, flip_dir: bool) -> void:
		var s := -1.0 if flip_dir else 1.0
		var body := PackedVector2Array([
			pos + Vector2(-22.0, -34.0),
			pos + Vector2(22.0, -34.0),
			pos + Vector2(28.0, 12.0),
			pos + Vector2(-28.0, 12.0),
		])
		draw_colored_polygon(body, Color(0.11, 0.14, 0.24, 0.96))
		draw_polyline(CyberUiTheme.close_poly(body), Color(0.28, 0.36, 0.54, 0.90), 1.8, true)
		var top_glow := PackedVector2Array([
			pos + Vector2(-16.0, -34.0),
			pos + Vector2(16.0, -34.0),
			pos + Vector2(16.0 + s * 36.0, -90.0),
			pos + Vector2(-16.0 + s * 18.0, -90.0),
		])
		draw_colored_polygon(top_glow, Color(col.r, col.g, col.b, 0.13))
		draw_rect(Rect2(pos.x - 14.0, pos.y - 36.0, 28.0, 5.0), col, true)
		draw_rect(Rect2(pos.x - 10.0, pos.y - 20.0, 20.0, 4.0), Color(col.r, col.g, col.b, 0.72), true)


# =========================================================================
# 开放式全息双人展示舱 (顶空无框阻挡 + 立体发光六角/圆环底座 + 悬浮已选中角标 + 7格战力微条)
# =========================================================================
class CharacterSelectCard extends Control:
	signal card_activated(char_id: String)

	const CARD_W: float = 516.0
	const CARD_H: float = 546.0
	const DECK_LOCAL_Y: float = 368.0

	var char_id: String = "hoshino"
	var _accent: Color = CyberUiTheme.COL_CYAN
	var _agent_tag: String = "AGENT 01 //"
	var _role_str: String = ""
	var _trait_str: String = ""
	var _skill_e_txt: String = ""
	var _skill_u_txt: String = ""
	var _stats: Array = [0.85, 0.96, 0.62]
	var _selected: bool = false
	var _hovered: bool = false
	var _focus_cur: float = 1.0
	var _select_impulse: float = 0.0
	var _t: float = 0.0

	var _portrait_sp: Sprite2D
	var _shader_mat: ShaderMaterial
	var _selected_badge_lbl: Label
	var _status_pill_lbl: Label
	var _action_hint_lbl: Label

	func setup_character(
		cid: String,
		c_type: int,
		tex: Texture2D,
		name_str: String,
		agent_tag: String,
		role_str: String,
		trait_str: String,
		skill_e_str: String,
		skill_u_str: String,
		stats_arr: Array,
		accent_col: Color,
		phase_off: float
	) -> void:
		char_id = cid
		_accent = accent_col
		_agent_tag = agent_tag
		_role_str = role_str
		_trait_str = trait_str
		_skill_e_txt = skill_e_str
		_skill_u_txt = skill_u_str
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
		_portrait_sp.position = Vector2(CARD_W * 0.5, DECK_LOCAL_Y - 2.0)
		_portrait_sp.scale = Vector2(0.432, 0.432)
		_portrait_sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_portrait_sp.material = _shader_mat
		add_child(_portrait_sp)

		# 外侧全息「已选中」大角标 (星野在左翼，雷恩在右翼)
		var is_left := char_id == "hoshino"
		_selected_badge_lbl = Label.new()
		_selected_badge_lbl.text = "已选中"
		_selected_badge_lbl.position = Vector2(22.0 if is_left else CARD_W - 134.0, 172.0)
		_selected_badge_lbl.size = Vector2(112.0, 32.0)
		_selected_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_selected_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		CyberUiTheme.style_label(_selected_badge_lbl, 24, Color(0.95, 0.99, 1.0), true, 4)
		add_child(_selected_badge_lbl)

		# 悬停快捷提示
		_action_hint_lbl = Label.new()
		_action_hint_lbl.position = Vector2(CARD_W * 0.5 - 70.0, 34.0)
		_action_hint_lbl.size = Vector2(140.0, 22.0)
		_action_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_action_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		CyberUiTheme.style_label(_action_hint_lbl, 12, _accent.lightened(0.28), true, 3)
		_action_hint_lbl.visible = false
		add_child(_action_hint_lbl)

		# 底座正下方 Row 1：/ 角色主名 + AGENT 0X // SELECTED 状态胶囊
		var name_row := HBoxContainer.new()
		name_row.position = Vector2(0.0, 384.0)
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
		name_lbl.add_theme_font_size_override("font_size", 26)
		name_lbl.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
		name_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.10))
		name_lbl.add_theme_constant_override("outline_size", 5)
		name_row.add_child(name_lbl)

		_status_pill_lbl = Label.new()
		_status_pill_lbl.text = _agent_tag + " SELECTED"
		_status_pill_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		CyberUiTheme.style_num_label(_status_pill_lbl, 11, _accent.lightened(0.24), 2)
		name_row.add_child(_status_pill_lbl)

		# Row 2：职业定位副标题
		var role_lbl := Label.new()
		role_lbl.text = _role_str + " · " + _trait_str
		role_lbl.position = Vector2(12.0, 420.0)
		role_lbl.size = Vector2(CARD_W - 24.0, 22.0)
		role_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		role_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		CyberUiTheme.style_label(role_lbl, 13, Color(0.88, 0.94, 1.0), false, 3)
		add_child(role_lbl)

		# Row 3：双独立发光描边战技/大招胶囊标签
		var skills_row := HBoxContainer.new()
		skills_row.position = Vector2(0.0, 448.0)
		skills_row.size = Vector2(CARD_W, 26.0)
		skills_row.alignment = BoxContainer.ALIGNMENT_CENTER
		skills_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		skills_row.add_theme_constant_override("separation", 12)
		add_child(skills_row)

		for sk_txt in [_skill_e_txt, _skill_u_txt]:
			var pill := PanelContainer.new()
			pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var pst := StyleBoxFlat.new()
			pst.bg_color = Color(0.035, 0.062, 0.145, 0.88)
			pst.border_width_left = 1
			pst.border_width_right = 1
			pst.border_width_top = 1
			pst.border_width_bottom = 1
			pst.border_color = Color(_accent.r, _accent.g, _accent.b, 0.65)
			pst.corner_radius_top_left = 4
			pst.corner_radius_top_right = 4
			pst.corner_radius_bottom_left = 4
			pst.corner_radius_bottom_right = 4
			pst.content_margin_left = 10
			pst.content_margin_right = 10
			pst.content_margin_top = 2
			pst.content_margin_bottom = 2
			pill.add_theme_stylebox_override("panel", pst)
			var plbl := Label.new()
			plbl.text = str(sk_txt)
			plbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			CyberUiTheme.style_label(plbl, 12, Color(0.92, 0.96, 1.0), false, 2)
			pill.add_child(plbl)
			skills_row.add_child(pill)

	func set_selected_state(sel: bool, bounce: bool) -> void:
		_selected = sel
		if _selected_badge_lbl:
			_selected_badge_lbl.visible = sel
		if _status_pill_lbl:
			_status_pill_lbl.text = _agent_tag + (" SELECTED" if sel else " READY")
			_status_pill_lbl.add_theme_color_override("font_color", _accent.lightened(0.28) if sel else Color(0.66, 0.76, 0.90))
		if bounce:
			_select_impulse = 1.0
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			card_activated.emit(char_id)

	func _process(delta: float) -> void:
		_t += delta
		var target_focus: float = 1.0 if _selected else (0.82 if _hovered else 0.56)
		_focus_cur = move_toward(_focus_cur, target_focus, 4.5 * delta)
		_select_impulse = move_toward(_select_impulse, 0.0, 3.8 * delta)

		if _shader_mat:
			_shader_mat.set_shader_parameter("focus_amount", _focus_cur)
			_shader_mat.set_shader_parameter("select_impulse", sin(_select_impulse * PI) * 0.85)

		if _portrait_sp:
			var target_sc: float = 0.446 if _selected else (0.432 if _hovered else 0.420)
			var cur_s: float = lerpf(_portrait_sp.scale.x, target_sc, minf(1.0, 10.0 * delta))
			_portrait_sp.scale = Vector2(cur_s, cur_s)

		if _action_hint_lbl:
			_action_hint_lbl.visible = _hovered
			_action_hint_lbl.text = "▶ 点击立即出击" if _selected else "点击切换出战"

		if _selected or _hovered or _select_impulse > 0.001:
			queue_redraw()

	func _draw() -> void:
		var w: float = CARD_W
		var cx: float = w * 0.5
		var pulse: float = 0.85 + 0.15 * sin(_t * 4.2)
		var b_alpha: float = (0.95 * pulse) if _selected else (0.78 if _hovered else 0.48)

		# 1. 上半部无顶盖全息左右括弧支架 ([   ]) —— 头部与武器自然穿出夜空!
		var l_x0: float = 34.0
		var l_x1: float = 96.0
		var r_x0: float = w - 34.0
		var r_x1: float = w - 96.0
		var y_top: float = 68.0
		var y_bot: float = 316.0
		var l_bracket := PackedVector2Array([
			Vector2(l_x1, y_top), Vector2(l_x0 + 18.0, y_top), Vector2(l_x0, y_top + 18.0),
			Vector2(l_x0, y_bot - 18.0), Vector2(l_x0 + 18.0, y_bot), Vector2(l_x1, y_bot),
		])
		var r_bracket := PackedVector2Array([
			Vector2(r_x1, y_top), Vector2(r_x0 - 18.0, y_top), Vector2(r_x0, y_top + 18.0),
			Vector2(r_x0, y_bot - 18.0), Vector2(r_x0 - 18.0, y_bot), Vector2(r_x1, y_bot),
		])
		draw_polyline(l_bracket, Color(_accent.r, _accent.g, _accent.b, 0.20 * b_alpha), 8.0, true)
		draw_polyline(l_bracket, Color(_accent.r, _accent.g, _accent.b, b_alpha), 2.4, true)
		draw_polyline(r_bracket, Color(_accent.r, _accent.g, _accent.b, 0.20 * b_alpha), 8.0, true)
		draw_polyline(r_bracket, Color(_accent.r, _accent.g, _accent.b, b_alpha), 2.4, true)
		# 外翼小装饰折线
		draw_polyline(PackedVector2Array([Vector2(l_x0 + 14.0, y_top + 16.0), Vector2(l_x0 - 10.0, y_top + 16.0), Vector2(l_x0 - 10.0, y_top + 78.0)]), Color(_accent.r, _accent.g, _accent.b, 0.55 * b_alpha), 1.6, true)
		draw_polyline(PackedVector2Array([Vector2(r_x0 - 14.0, y_top + 16.0), Vector2(r_x0 + 10.0, y_top + 16.0), Vector2(r_x0 + 10.0, y_top + 78.0)]), Color(_accent.r, _accent.g, _accent.b, 0.55 * b_alpha), 1.6, true)

		# 2. 选中态角色背后柔和全息光柱
		if _selected or _hovered:
			var cone_a: float = 0.14 * pulse if _selected else 0.08
			var cone := PackedVector2Array([
				Vector2(cx - 104.0, DECK_LOCAL_Y - 12.0),
				Vector2(cx + 104.0, DECK_LOCAL_Y - 12.0),
				Vector2(cx + 150.0, 128.0),
				Vector2(cx - 150.0, 128.0),
			])
			draw_colored_polygon(cone, Color(_accent.r, _accent.g, _accent.b, cone_a))
			draw_circle(Vector2(cx, 224.0), 134.0, Color(_accent.r, _accent.g, _accent.b, cone_a * 0.72))

		# 3. 脚下立体双层发光机甲全息底座 (3D 椭圆金属台 + 双层发光圆环)
		var ped_c := Vector2(cx, DECK_LOCAL_Y - 4.0)
		draw_set_transform(ped_c + Vector2(0.0, 9.0), 0.0, Vector2(1.0, 0.24))
		draw_circle(Vector2.ZERO, 166.0, Color(0.02, 0.04, 0.09, 0.92))
		draw_circle(Vector2.ZERO, 154.0, Color(_accent.r * 0.14, _accent.g * 0.18, _accent.b * 0.26, 0.96))
		draw_set_transform(ped_c, 0.0, Vector2(1.0, 0.22))
		draw_circle(Vector2.ZERO, 162.0, Color(0.04, 0.07, 0.16, 0.96))
		draw_arc(Vector2.ZERO, 158.0, 0.0, TAU, 48, Color(_accent.r, _accent.g, _accent.b, 0.28 * b_alpha), 18.0, true)
		draw_arc(Vector2.ZERO, 152.0, 0.0, TAU, 48, Color(_accent.r, _accent.g, _accent.b, 0.94 * b_alpha), 6.0, true)
		draw_arc(Vector2.ZERO, 126.0, 0.0, TAU, 44, Color(0.95, 0.99, 1.0, 0.78 * b_alpha), 3.0, true)
		draw_circle(Vector2.ZERO, 98.0, Color(_accent.r, _accent.g, _accent.b, 0.18 * b_alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 4. 选中态外侧「已选中 + >>>>>>」悬浮铭牌槽
		if _selected:
			var is_left := char_id == "hoshino"
			var bx := 18.0 if is_left else (w - 138.0)
			var by := 168.0
			var box_r := Rect2(bx, by, 120.0, 42.0)
			var box_p := CyberUiTheme.make_chamfer_rect(box_r, 8.0, 4.0, 8.0, 4.0)
			CyberUiTheme.draw_cyber_poly(self, box_p, Color(0.03, 0.07, 0.16, 0.86), _accent.lightened(0.15), 0.26, 2.0)
			for c_i in range(5):
				var ax := bx + 20.0 + float(c_i) * 16.0
				var ay := by + 56.0
				var dir_x := 1.0 if is_left else -1.0
				draw_polyline(PackedVector2Array([
					Vector2(ax - 4.0 * dir_x, ay - 5.0),
					Vector2(ax + 3.0 * dir_x, ay),
					Vector2(ax - 4.0 * dir_x, ay + 5.0),
				]), _accent.lightened(0.18), 2.4, true)

		# 5. 底座下方 3×7段发光战力微条 + 百分比数值 (火力 / 机动 / 破盾)
		var stat_names := ["火力", "机动", "破盾"]
		var col_w := 148.0
		var start_x := (w - (col_w * 3.0 + 18.0)) * 0.5
		var f_body := CyberUiTheme.get_body_font()
		var f_num := CyberUiTheme.get_num_font()
		for i in range(3):
			var sx := start_x + float(i) * (col_w + 9.0)
			var val := float(_stats[i]) if i < _stats.size() else 0.8
			draw_string(f_body, Vector2(sx, 502.0), stat_names[i], HORIZONTAL_ALIGNMENT_LEFT, 32.0, 12, Color(0.76, 0.86, 0.96))
			var lit_segs := int(roundf(val * 7.0))
			for seg in range(7):
				var gx := sx + 32.0 + float(seg) * 10.5
				var is_lit := seg < lit_segs
				var scol := _accent.lightened(0.12) if is_lit else Color(0.14, 0.22, 0.36, 0.72)
				CyberUiTheme.draw_slanted_bar(self, gx, 493.0, 8.2, 10.0, 3.0, 1.0, scol)
			CyberUiTheme.draw_outlined_string(self, f_num, Vector2(sx + 109.0, 503.0), "%d%%" % int(roundf(val * 100.0)), HORIZONTAL_ALIGNMENT_LEFT, 42.0, 12, _accent.lightened(0.24), CyberUiTheme.COL_OUTLINE, 2)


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


# =========================================================================
# 25 关战役矩阵选关终端 (5 大阶梯 Tier 1 ~ Tier 5 × 5 关 = 25 关一键切入!)
# =========================================================================
func _build_stage_select_modal() -> void:
	_stage_select_overlay = Control.new()
	_stage_select_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage_select_overlay.visible = false
	add_child(_stage_select_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.025, 0.068, 0.84)
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_stage_select_overlay.visible = false
			AudioSynth.play_sfx("ui_click", 0.92, 1.0, -5.0)
	)
	_stage_select_overlay.add_child(dim)

	var frame := MenuModalFrame.new()
	frame.anchor_left = 0.5
	frame.anchor_right = 0.5
	frame.anchor_top = 0.5
	frame.anchor_bottom = 0.5
	frame.offset_left = -560.0
	frame.offset_right = 560.0
	frame.offset_top = -316.0
	frame.offset_bottom = 316.0
	frame.accent_primary = CyberUiTheme.COL_CYAN
	frame.accent_secondary = CyberUiTheme.COL_PINK
	_stage_select_overlay.add_child(frame)

	var title := Label.new()
	title.text = "战役矩阵选关终端  //  25 STAGES (TIER 1 ~ TIER 5)"
	title.position = Vector2(36.0, 18.0)
	title.size = Vector2(900.0, 32.0)
	CyberUiTheme.style_label(title, 23, CyberUiTheme.COL_CYAN, true, 4)
	frame.add_child(title)

	var sub := Label.new()
	sub.text = "点击任意关卡立即以当前所选角色出击 · 带 👑 标记为关底领主决战关 (S03/S06/S10/S15/S18/S20/S23/S25)"
	sub.position = Vector2(38.0, 50.0)
	sub.size = Vector2(960.0, 18.0)
	CyberUiTheme.style_label(sub, 12, CyberUiTheme.COL_TEXT_MUTED, false, 2)
	frame.add_child(sub)

	var close_btn := _create_top_pill("✕ 关闭", 88.0, CyberUiTheme.COL_PINK)
	close_btn.position = Vector2(1002.0, 18.0)
	close_btn.pressed.connect(func() -> void:
		AudioSynth.play_sfx("ui_click")
		_stage_select_overlay.visible = false
	)
	frame.add_child(close_btn)

	var tier_colors := [
		Color(0.18, 0.92, 1.0),
		Color(1.0, 0.84, 0.18),
		Color(0.16, 0.96, 0.56),
		Color(0.84, 0.32, 1.0),
		Color(1.0, 0.32, 0.24),
	]
	var tier_names := [
		"TIER 1\n下城破盾",
		"TIER 2\n黄光弹反",
		"TIER 3\n绿链断源",
		"TIER 4\n见切星盘",
		"TIER 5\n神明多拍",
	]

	for t_i in range(5):
		var ry := 84.0 + float(t_i) * 104.0
		var t_col: Color = tier_colors[t_i]

		var t_badge := Panel.new()
		t_badge.position = Vector2(28.0, ry)
		t_badge.size = Vector2(98.0, 92.0)
		var tst := StyleBoxFlat.new()
		tst.bg_color = Color(t_col.r * 0.16, t_col.g * 0.16, t_col.b * 0.22, 0.92)
		tst.border_width_left = 4
		tst.border_color = t_col
		t_badge.add_theme_stylebox_override("panel", tst)
		frame.add_child(t_badge)

		var t_lbl := Label.new()
		t_lbl.text = tier_names[t_i]
		t_lbl.position = Vector2(6.0, 18.0)
		t_lbl.size = Vector2(88.0, 56.0)
		t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		CyberUiTheme.style_label(t_lbl, 14, t_col.lightened(0.18), true, 2)
		t_badge.add_child(t_lbl)

		for c_i in range(5):
			var s_num := t_i * 5 + c_i + 1
			var sid := "S%02d" % s_num
			var cfg := CampaignData.get_stage_config(sid)
			var boss_id := str(cfg.get("boss_id", ""))
			var is_boss_st := boss_id != ""
			var card_col := CyberUiTheme.COL_GOLD if is_boss_st else t_col
			var rank_str := SaveManager.get_stage_rank(sid)
			var head_txt := ("👑 %s [%s]" % [sid, boss_id]) if is_boss_st else sid
			if rank_str != "":
				head_txt += " ★" + rank_str
			var clean_name := str(cfg.get("title", sid)).trim_prefix(sid + " · ")

			var btn := CyberUiTheme.CyberActionButton.new("%s\n%s" % [head_txt, clean_name], card_col, is_boss_st, 13)
			btn.position = Vector2(140.0 + float(c_i) * 192.0, ry)
			btn.size = Vector2(180.0, 92.0)
			btn.tooltip_text = str(cfg.get("teach", ""))
			var target_sid := sid
			btn.pressed.connect(func() -> void: _launch_stage_by_id(target_sid, false))
			frame.add_child(btn)


# =========================================================================
# 8 大领主直通试玩大厅 (B01 ~ B08 2x4 视觉名片卡，开局自动赠送2枚随机芯片!)
# =========================================================================
func _build_boss_select_modal() -> void:
	_boss_select_overlay = Control.new()
	_boss_select_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_select_overlay.visible = false
	add_child(_boss_select_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.025, 0.068, 0.86)
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_boss_select_overlay.visible = false
			AudioSynth.play_sfx("ui_click", 0.92, 1.0, -5.0)
	)
	_boss_select_overlay.add_child(dim)

	var frame := MenuModalFrame.new()
	frame.anchor_left = 0.5
	frame.anchor_right = 0.5
	frame.anchor_top = 0.5
	frame.anchor_bottom = 0.5
	frame.offset_left = -560.0
	frame.offset_right = 560.0
	frame.offset_top = -304.0
	frame.offset_bottom = 304.0
	frame.accent_primary = CyberUiTheme.COL_GOLD
	frame.accent_secondary = CyberUiTheme.COL_PINK
	_boss_select_overlay.add_child(frame)

	var title := Label.new()
	title.text = "领主直通试玩终端  //  BOSS RUSH DIRECT DEPLOY (B01 ~ B08)"
	title.position = Vector2(36.0, 18.0)
	title.size = Vector2(920.0, 32.0)
	CyberUiTheme.style_label(title, 23, CyberUiTheme.COL_GOLD, true, 4)
	frame.add_child(title)

	var sub := Label.new()
	sub.text = "一键传送至对应领主决战房 · 自动预装 2 枚随机质变芯片与空投重火箱，畅快体验全 8 位精修 Boss 机制!"
	sub.position = Vector2(38.0, 50.0)
	sub.size = Vector2(960.0, 18.0)
	CyberUiTheme.style_label(sub, 12, CyberUiTheme.COL_TEXT_MUTED, false, 2)
	frame.add_child(sub)

	var close_btn := _create_top_pill("✕ 关闭", 88.0, CyberUiTheme.COL_PINK)
	close_btn.position = Vector2(1002.0, 18.0)
	close_btn.pressed.connect(func() -> void:
		AudioSynth.play_sfx("ui_click")
		_boss_select_overlay.visible = false
	)
	frame.add_child(close_btn)

	for i in range(CampaignData.BOSS_ROSTER.size()):
		var b: Dictionary = CampaignData.BOSS_ROSTER[i]
		var col_i := i % 4
		var row_i := i / 4
		var b_col: Color = b["color"]
		var bx := 32.0 + float(col_i) * 268.0
		var by := 86.0 + float(row_i) * 246.0

		var card := Panel.new()
		card.position = Vector2(bx, by)
		card.size = Vector2(252.0, 228.0)
		var cst := StyleBoxFlat.new()
		cst.bg_color = Color(0.035, 0.052, 0.125, 0.95)
		cst.border_width_top = 4
		cst.border_width_left = 2
		cst.border_width_right = 2
		cst.border_width_bottom = 2
		cst.border_color = b_col
		cst.corner_radius_bottom_left = 8
		cst.corner_radius_bottom_right = 8
		card.add_theme_stylebox_override("panel", cst)
		frame.add_child(card)

		var badge_lbl := Label.new()
		badge_lbl.text = "%s  ·  %s  (TIER %d)" % [str(b["boss_id"]), str(b["stage_id"]), int(b["tier"])]
		badge_lbl.position = Vector2(14.0, 12.0)
		badge_lbl.size = Vector2(224.0, 20.0)
		CyberUiTheme.style_num_label(badge_lbl, 13, b_col.lightened(0.18), 2)
		card.add_child(badge_lbl)

		var name_lbl := Label.new()
		name_lbl.text = str(b["name"])
		name_lbl.position = Vector2(14.0, 38.0)
		name_lbl.size = Vector2(224.0, 48.0)
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		CyberUiTheme.style_label(name_lbl, 16, Color.WHITE, true, 3)
		card.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(b["sub"])
		desc_lbl.position = Vector2(14.0, 92.0)
		desc_lbl.size = Vector2(224.0, 72.0)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		CyberUiTheme.style_label(desc_lbl, 12, Color(0.80, 0.88, 0.98), false, 2)
		card.add_child(desc_lbl)

		var fight_btn := CyberUiTheme.CyberActionButton.new("⚔  立即讨伐  >>", b_col, true, 14)
		fight_btn.position = Vector2(16.0, 174.0)
		fight_btn.size = Vector2(220.0, 40.0)
		var target_sid := str(b["stage_id"])
		fight_btn.pressed.connect(func() -> void: _launch_stage_by_id(target_sid, true))
		card.add_child(fight_btn)
