extends CanvasLayer
class_name GameHud
## 《霓虹冲击：Neon Breaker》高精赛博霓虹局内 HUD & 战术暂停/结算终端
## - 全锚点自适应布局：支持任意窗口尺寸与宽屏比例，1280x720 下严丝合缝
## - 左上：斜切装甲角色状态舱 + 刻度光泽血盾条 + 待命搭档 [TAB] 迷你切换徽章
## - 顶中：战区战术灯牌 + 动态扫光 GO >>> 引导 + 4 战区一体进度轨
## - 右上：实时芯片/耗时/击杀遥测胶囊 + 音乐/暂停快捷按钮 + 已装芯片托盘 + 动感连击条
## - 左下：24 刻度霓虹反应堆大招表 + 集成 [U] 立体键帽
## - 底中：深色玻璃立体键帽提示坞（彻底告别与地砖斜纹重叠，Boss 战自动让位）
## - 右下：武器过载能量条终端 + 扇形倒计时 [E] 战技 / [SHIFT] 冲刺双圆环
## - 弹层：赛博战术暂停终端（ESC/右上按钮）+ 战机仪表盘结算大屏

signal retry_requested
signal next_stage_requested
signal menu_requested

const AVATAR_RYAN := preload("res://assets/ui/ryan_avatar.png")
const AVATAR_HOSHINO := preload("res://assets/ui/hoshino_avatar.png")
const TEX_EMP_ICON := preload("res://assets/sprites/vfx/emp_grenade_icon.png")
const TEX_AMMO_PICKUPS := preload("res://assets/sprites/vfx/ammo_pickups_strip.png")

var player_ref: PlayerController = null

var _root: Control
var _hurt_overlay: HurtAndStaticOverlay
var _status_pod: TopLeftStatusPod
var _top_banner: TopCenterZoneBar
var _top_right_bar: TopRightUtilityBar
var _chips_tray: ActiveChipsTray
var _combo_meter: ComboMeterWidget
var _ult_ring: UltEnergyRing
var _bottom_dock: BottomKeycapDock
var _weapon_panel: WeaponHudDial
var _boss_bar: BossStatusHudBar
var _touch_controls: MobileTouchControls

var _pause_panel: Control
var _pause_stats_lbl: Label
var _pause_chips_lbl: Label
var _pause_bgm_btn: CyberUiTheme.CyberActionButton

var _settlement_panel: Control
var _settlement_frame: SettlementBoardFrame
var _settlement_title_lbl: Label
var _settlement_sub_lbl: Label
var _rank_badge: RankMedallionWidget
var _stat_value_lbls: Dictionary = {}
var _btn_next_stage: CyberUiTheme.CyberActionButton = null

const AUTO_NEXT_STAGE_SEC: float = 2.6

var _hp_ratio: float = 1.0
var _hp_lag_ratio: float = 1.0
var _shield_ratio: float = 1.0
var _energy_ratio: float = 0.50
var _current_zone_idx: int = 0
var _current_zone_cleared: bool = false
var _is_paused_by_hud: bool = false
var _is_settlement_open: bool = false
var _auto_next_stage_id: String = ""
var _auto_next_timer: float = 0.0
var _auto_next_bonus_str: String = ""
var _last_wp_sig: Array = []

func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("hud")
	_build_hud()

	GameManager.character_switched.connect(_on_char_switched)
	GameManager.hp_changed.connect(_on_hp_changed)
	GameManager.energy_changed.connect(_on_energy_changed)
	GameManager.overdrive_changed.connect(_on_overdrive_changed)
	GameManager.combo_updated.connect(_on_combo_updated)
	GameManager.go_prompt_requested.connect(_on_go_prompt)
	GameManager.boss_status_updated.connect(_on_boss_status_updated)
	GameManager.boss_mechanic_updated.connect(_on_boss_mechanic_updated)
	GameManager.boss_bar_shattered.connect(_on_boss_bar_shattered)
	GameManager.stage_cleared.connect(_on_stage_cleared)
	SaveManager.chips_changed.connect(_on_chips_changed)

func _unhandled_input(event: InputEvent) -> void:
	if _is_settlement_open:
		if _auto_next_stage_id != "" and event is InputEventKey:
			var kev := event as InputEventKey
			if kev.pressed and not kev.echo and kev.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				_trigger_next_stage()
				get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause_menu"):
		toggle_pause_menu()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_bgm"):
		AudioSynth.toggle_bgm()
		if _pause_bgm_btn:
			_pause_bgm_btn.text = "♪  背景音乐 BGM：" + ("开启" if AudioSynth.bgm_enabled else "静音")
		get_viewport().set_input_as_handled()

func bind_player(p: PlayerController) -> void:
	player_ref = p
	if _touch_controls:
		_touch_controls.player_ref = p
	_on_char_switched(p.char_id)
	_on_hp_changed(p.hp, p.max_hp, p.shield, p.max_shield)
	_on_energy_changed(p.energy, p.max_energy)
	_on_overdrive_changed(p.overdrive_mode, p.overdrive_charges, p.overdrive_max_charges)
	refresh_active_chips()

func _process(delta: float) -> void:
	if _is_settlement_open and _auto_next_stage_id != "":
		_auto_next_timer -= delta
		if _auto_next_timer <= 0.0:
			_trigger_next_stage()
			return
		_refresh_auto_next_labels()
	if _touch_controls:
		_touch_controls.suppress_overlay = _is_settlement_open or _is_paused_by_hud
	if GameManager.is_touch_mobile_mode():
		_update_mobile_top_right_avoidance()

	if not get_tree().paused:
		_hp_lag_ratio = move_toward(_hp_lag_ratio, _hp_ratio, 0.55 * delta)
		if _status_pod and absf(_status_pod.hp_lag_ratio - _hp_lag_ratio) > 0.001:
			_status_pod.hp_lag_ratio = _hp_lag_ratio
			_status_pod.queue_redraw()

		if is_instance_valid(player_ref):
			var reloading := player_ref.reload_timer > 0.0
			var reload_p := clampf(1.0 - player_ref.reload_timer / 1.05, 0.0, 1.0) if reloading else 1.0
			var max_dash_cd := 0.48 if player_ref.char_id == "hoshino" else 0.62
			var dash_r := clampf(player_ref.dash_cooldown / max_dash_cd, 0.0, 1.0)
			var skill_r := clampf(player_ref.skill_cooldown / maxf(0.1, player_ref.skill_max_cd), 0.0, 1.0)
			var emp_b := (player_ref.char_id == "hoshino" and player_ref.has_method("is_emp_busy") and bool(player_ref.call("is_emp_busy")))
			var wp_sig := [
				player_ref.char_id,
				player_ref.ammo,
				player_ref.max_ammo,
				reloading,
				int(reload_p * 60.0),
				int(dash_r * 60.0),
				int(skill_r * 60.0),
				player_ref.emp_charges,
				emp_b,
			]
			if wp_sig != _last_wp_sig:
				_last_wp_sig = wp_sig
				_weapon_panel.char_id = player_ref.char_id
				_weapon_panel.ammo = player_ref.ammo
				_weapon_panel.max_ammo = player_ref.max_ammo
				_weapon_panel.reloading = reloading
				_weapon_panel.reload_progress = reload_p
				_weapon_panel.dash_cd_ratio = dash_r
				_weapon_panel.dash_cd_sec = maxf(0.0, player_ref.dash_cooldown)
				_weapon_panel.skill_cd_ratio = skill_r
				_weapon_panel.skill_cd_sec = maxf(0.0, player_ref.skill_cooldown)
				_weapon_panel.emp_charges = player_ref.emp_charges
				_weapon_panel.emp_max_charges = PlayerController.EMP_MAX_CHARGES
				_weapon_panel.emp_busy = emp_b
				_weapon_panel.queue_redraw()
			_hurt_overlay.low_hp = _hp_ratio > 0.0 and _hp_ratio <= 0.25

		if _combo_meter and _combo_meter.visible:
			_combo_meter.timer_ratio = clampf(GameManager.combo_timer / GameManager.COMBO_TIMEOUT, 0.0, 1.0)
			_combo_meter.queue_redraw()

	if _top_right_bar:
		_top_right_bar.update_telemetry(SaveManager.cyber_chips, GameManager.stage_time, GameManager.kill_count, AudioSynth.bgm_enabled)

func set_custom_zone_banner(badge_txt: String, sub_txt: String, z_idx: int, is_cleared: bool = false) -> void:
	_current_zone_idx = z_idx
	_current_zone_cleared = is_cleared
	if _top_banner == null:
		return
	if is_cleared:
		_top_banner.set_cleared_mode(badge_txt, sub_txt, z_idx)
	else:
		_top_banner.set_combat_mode(badge_txt, sub_txt, z_idx)

func set_wave_info(text_str: String) -> void:
	if _top_banner == null:
		return
	if text_str.begins_with("区域肃清"):
		_current_zone_cleared = true
		_top_banner.set_cleared_mode("区域肃清", "选择芯片后继续前进", _current_zone_idx)
	elif text_str.begins_with("FINAL"):
		_current_zone_idx = 3
		_current_zone_cleared = false
		_top_banner.set_combat_mode("ZONE 4/4", "决战 TITAN-09 霓虹粉碎者", 3)
	elif text_str.begins_with("ZONE 1"):
		_current_zone_idx = 0
		_current_zone_cleared = false
		_top_banner.set_combat_mode("ZONE 1/4", "街头前哨 · 肃清敌群", 0)
	elif text_str.begins_with("ZONE 2"):
		_current_zone_idx = 1
		_current_zone_cleared = false
		_top_banner.set_combat_mode("ZONE 2/4", "立体双岔路 · 机动突进", 1)
	elif text_str.begins_with("ZONE 3"):
		_current_zone_idx = 2
		_current_zone_cleared = false
		_top_banner.set_combat_mode("ZONE 3/4", "重装防线 · 赛博忍者来袭", 2)
	elif text_str.begins_with("TITAN-09"):
		_current_zone_idx = 3
		_current_zone_cleared = true
		_top_banner.set_cleared_mode("BOSS 击破", "TITAN-09 统帅机甲已粉碎", 3)
	else:
		_top_banner.set_combat_mode("MISSION", text_str, _current_zone_idx)

func hide_go_prompt() -> void:
	if _top_banner:
		_top_banner.go_active = false
		_top_banner.queue_redraw()

func refresh_active_chips() -> void:
	if _chips_tray:
		_chips_tray.refresh_from_save()

func on_player_damaged() -> void:
	if _hurt_overlay:
		_hurt_overlay.trigger_hit_flash()
	if _status_pod:
		_status_pod.trigger_damage_pulse()

func toggle_pause_menu() -> void:
	if _is_settlement_open:
		return
	if _is_paused_by_hud:
		_close_pause_menu()
	else:
		_open_pause_menu()

func _open_pause_menu() -> void:
	_is_paused_by_hud = true
	get_tree().paused = true
	AudioSynth.play_sfx("ui_click", 0.92, 1.0, -3.0)
	if _pause_stats_lbl:
		var mins := int(GameManager.stage_time) / 60
		var secs := int(GameManager.stage_time) % 60
		_pause_stats_lbl.text = "战区 ZONE %d/4   ·   耗时 %02d:%02d   ·   歼敌 %d   ·   芯片 ◆%d" % [
			_current_zone_idx + 1, mins, secs, GameManager.kill_count, SaveManager.cyber_chips
		]
	if _pause_chips_lbl:
		var names: Array[String] = []
		for cfg in SaveManager.RUN_CHIP_POOL:
			if SaveManager.has_chip(str(cfg["id"])):
				var ch_tag := "剑" if str(cfg.get("char_id", "")) == "ryan" else "枪"
				names.append("[%s·%s]" % [ch_tag, str(cfg["title"])])
		_pause_chips_lbl.text = ("已装专属芯片： " + "  ".join(names)) if not names.is_empty() else "已装专属芯片： 暂无（肃清战区后空投三选一芯片）"
	if _pause_bgm_btn:
		_pause_bgm_btn.text = "♪  背景音乐 BGM：" + ("开启" if AudioSynth.bgm_enabled else "静音")
	_pause_panel.visible = true
	_pause_panel.modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_pause_panel, "modulate:a", 1.0, 0.14)

func _close_pause_menu() -> void:
	if not _is_paused_by_hud:
		return
	_is_paused_by_hud = false
	_pause_panel.visible = false
	get_tree().paused = false
	AudioSynth.play_sfx("ui_click", 1.06, 1.14, -4.0)

func show_defeat_panel() -> void:
	_show_dashboard(false, {
		"kills": GameManager.kill_count,
		"max_combo": GameManager.max_combo,
		"time": GameManager.stage_time
	})

func _build_hud() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_hurt_overlay = HurtAndStaticOverlay.new()
	_hurt_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hurt_overlay)

	# 1. 左上角色状态舱 (含待命搭档 [TAB] 迷你徽章 + 垂挂工业线缆)
	_status_pod = TopLeftStatusPod.new()
	_status_pod.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_status_pod.offset_left = 14.0
	_status_pod.offset_top = 12.0
	_status_pod.offset_right = 382.0
	_status_pod.offset_bottom = 144.0
	_status_pod.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_status_pod)

	# 2. 顶部居中斜切战区灯牌 + 4 战区进度轨
	_top_banner = TopCenterZoneBar.new()
	_top_banner.anchor_left = 0.5
	_top_banner.anchor_right = 0.5
	_top_banner.anchor_top = 0.0
	_top_banner.anchor_bottom = 0.0
	_top_banner.offset_left = -226.0
	_top_banner.offset_right = 226.0
	_top_banner.offset_top = 12.0
	_top_banner.offset_bottom = 60.0
	_top_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_top_banner)

	# 3. 右上角遥测胶囊 + 音乐/暂停快捷按钮
	_top_right_bar = TopRightUtilityBar.new()
	_top_right_bar.anchor_left = 1.0
	_top_right_bar.anchor_right = 1.0
	_top_right_bar.anchor_top = 0.0
	_top_right_bar.anchor_bottom = 0.0
	_top_right_bar.offset_left = -352.0
	_top_right_bar.offset_right = -16.0
	_top_right_bar.offset_top = 12.0
	_top_right_bar.offset_bottom = 48.0
	_top_right_bar.pause_clicked.connect(toggle_pause_menu)
	_top_right_bar.bgm_clicked.connect(func() -> void:
		AudioSynth.play_sfx("ui_click", 1.0, 1.08, -4.0)
		AudioSynth.toggle_bgm()
	)
	_root.add_child(_top_right_bar)

	# 3.5 右上角已安装质变芯片迷你图标托盘
	_chips_tray = ActiveChipsTray.new()
	_chips_tray.anchor_left = 1.0
	_chips_tray.anchor_right = 1.0
	_chips_tray.anchor_top = 0.0
	_chips_tray.anchor_bottom = 0.0
	_chips_tray.offset_left = -336.0
	_chips_tray.offset_right = -16.0
	_chips_tray.offset_top = 54.0
	_chips_tray.offset_bottom = 86.0
	_chips_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_chips_tray)

	# 3.8 右上角动感连击计数器
	_combo_meter = ComboMeterWidget.new()
	_combo_meter.anchor_left = 1.0
	_combo_meter.anchor_right = 1.0
	_combo_meter.anchor_top = 0.0
	_combo_meter.anchor_bottom = 0.0
	_combo_meter.offset_left = -266.0
	_combo_meter.offset_right = -18.0
	_combo_meter.offset_top = 92.0
	_combo_meter.offset_bottom = 164.0
	_combo_meter.pivot_offset = Vector2(215.0, 32.0)
	_combo_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_meter.visible = false
	_root.add_child(_combo_meter)

	# 4. 左下 24 刻度双色反应堆大招表 + 集成 [U] 键帽
	_ult_ring = UltEnergyRing.new()
	_ult_ring.anchor_left = 0.0
	_ult_ring.anchor_right = 0.0
	_ult_ring.anchor_top = 1.0
	_ult_ring.anchor_bottom = 1.0
	_ult_ring.offset_left = 16.0
	_ult_ring.offset_right = 140.0
	_ult_ring.offset_top = -132.0
	_ult_ring.offset_bottom = -8.0
	_ult_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_ult_ring)

	# 5. 底部居中立体键帽提示坞
	_bottom_dock = BottomKeycapDock.new()
	_bottom_dock.anchor_left = 0.5
	_bottom_dock.anchor_right = 0.5
	_bottom_dock.anchor_top = 1.0
	_bottom_dock.anchor_bottom = 1.0
	_bottom_dock.offset_left = -236.0
	_bottom_dock.offset_right = 236.0
	_bottom_dock.offset_top = -42.0
	_bottom_dock.offset_bottom = -10.0
	_bottom_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bottom_dock)

	# 6. 右下斜切战术武器与双圆环技能终端
	_weapon_panel = WeaponHudDial.new()
	_weapon_panel.anchor_left = 1.0
	_weapon_panel.anchor_right = 1.0
	_weapon_panel.anchor_top = 1.0
	_weapon_panel.anchor_bottom = 1.0
	_weapon_panel.offset_left = -388.0
	_weapon_panel.offset_right = -14.0
	_weapon_panel.offset_top = -114.0
	_weapon_panel.offset_bottom = -10.0
	_weapon_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_weapon_panel)

	# 7. 顶部居中关底 Boss 装甲血条 + 体势条 (无冗余警告文字条，简洁利落)
	_boss_bar = BossStatusHudBar.new()
	_boss_bar.anchor_left = 0.5
	_boss_bar.anchor_right = 0.5
	_boss_bar.anchor_top = 0.0
	_boss_bar.anchor_bottom = 0.0
	_boss_bar.offset_left = -300.0
	_boss_bar.offset_right = 300.0
	_boss_bar.offset_top = 64.0
	_boss_bar.offset_bottom = 132.0
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar.visible = false
	_root.add_child(_boss_bar)

	_touch_controls = MobileTouchControls.new()
	_root.add_child(_touch_controls)
	if GameManager.is_touch_mobile_mode():
		apply_mobile_touch_layout(true)

	_build_pause_overlay()
	_build_settlement_dashboard()

func apply_mobile_touch_layout(on: bool) -> void:
	if _bottom_dock:
		_bottom_dock.visible = not on
	if _ult_ring:
		if on:
			_ult_ring.anchor_left = 0.5
			_ult_ring.anchor_right = 0.5
			_ult_ring.scale = Vector2(0.80, 0.80)
			_ult_ring.offset_left = -222.0
			_ult_ring.offset_right = -98.0
			_ult_ring.offset_top = -106.0
			_ult_ring.offset_bottom = 18.0
		else:
			_ult_ring.anchor_left = 0.0
			_ult_ring.anchor_right = 0.0
			_ult_ring.scale = Vector2.ONE
			_ult_ring.offset_left = 16.0
			_ult_ring.offset_right = 140.0
			_ult_ring.offset_top = -132.0
			_ult_ring.offset_bottom = -8.0
	if _weapon_panel:
		if on:
			_weapon_panel.anchor_left = 0.5
			_weapon_panel.anchor_right = 0.5
			_weapon_panel.scale = Vector2(0.74, 0.74)
			_weapon_panel.offset_left = -94.0
			_weapon_panel.offset_right = 280.0
			_weapon_panel.offset_top = -86.0
			_weapon_panel.offset_bottom = 18.0
		else:
			_weapon_panel.anchor_left = 1.0
			_weapon_panel.anchor_right = 1.0
			_weapon_panel.scale = Vector2.ONE
			_weapon_panel.offset_left = -388.0
			_weapon_panel.offset_right = -14.0
			_weapon_panel.offset_top = -114.0
			_weapon_panel.offset_bottom = -10.0
	if on:
		_update_mobile_top_right_avoidance()
	else:
		if _top_right_bar:
			_top_right_bar.offset_left = -352.0
			_top_right_bar.offset_right = -16.0
		if _chips_tray:
			_chips_tray.offset_left = -336.0
			_chips_tray.offset_right = -16.0
		if _combo_meter:
			_combo_meter.offset_left = -266.0
			_combo_meter.offset_right = -18.0
		if _top_banner:
			_top_banner.offset_left = -226.0
			_top_banner.offset_right = 226.0

func _update_mobile_top_right_avoidance() -> void:
	if _root == null:
		return
	var w := _root.size.x
	if w < 10.0:
		w = get_viewport().get_visible_rect().size.x
	var right_margin := 136.0 if w >= 1380.0 else 112.0
	if _top_right_bar:
		_top_right_bar.offset_right = -right_margin
		_top_right_bar.offset_left = -right_margin - 336.0
	if _chips_tray:
		_chips_tray.offset_right = -right_margin
		_chips_tray.offset_left = -right_margin - 320.0
	if _combo_meter:
		_combo_meter.offset_right = -right_margin - 2.0
		_combo_meter.offset_left = -right_margin - 250.0
	if _top_banner:
		var bw := 190.0 if w < 1380.0 else 226.0
		_top_banner.offset_left = -bw
		_top_banner.offset_right = bw

func _build_pause_overlay() -> void:
	_pause_panel = Control.new()
	_pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_panel.visible = false
	_root.add_child(_pause_panel)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.018, 0.028, 0.072, 0.76)
	_pause_panel.add_child(dim)

	var frame := CyberModalShell.new()
	frame.anchor_left = 0.5
	frame.anchor_right = 0.5
	frame.anchor_top = 0.5
	frame.anchor_bottom = 0.5
	frame.offset_left = -268.0
	frame.offset_right = 268.0
	frame.offset_top = -238.0
	frame.offset_bottom = 238.0
	frame.accent_primary = CyberUiTheme.COL_CYAN
	frame.accent_secondary = CyberUiTheme.COL_PINK
	_pause_panel.add_child(frame)

	var title := Label.new()
	title.text = "战术暂停终端"
	title.position = Vector2(28.0, 20.0)
	title.size = Vector2(480.0, 34.0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	CyberUiTheme.style_label(title, 26, CyberUiTheme.COL_TEXT_PRI, true, 5)
	frame.add_child(title)

	var sub := Label.new()
	sub.text = "SYSTEM PAUSED // NEON BREAKER TACTICAL OS"
	sub.position = Vector2(28.0, 54.0)
	sub.size = Vector2(480.0, 20.0)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	CyberUiTheme.style_num_label(sub, 12, CyberUiTheme.COL_CYAN_SOFT, 2)
	frame.add_child(sub)

	# 当前战局状态条
	var stat_box := Panel.new()
	stat_box.position = Vector2(32.0, 84.0)
	stat_box.size = Vector2(472.0, 58.0)
	var s_st := StyleBoxFlat.new()
	s_st.bg_color = Color(0.025, 0.042, 0.098, 0.90)
	s_st.border_color = Color(0.06, 0.88, 1.0, 0.35)
	s_st.border_width_left = 3
	s_st.border_width_top = 1
	s_st.border_width_right = 1
	s_st.border_width_bottom = 1
	s_st.corner_radius_top_right = 4
	s_st.corner_radius_bottom_right = 4
	stat_box.add_theme_stylebox_override("panel", s_st)
	frame.add_child(stat_box)

	_pause_stats_lbl = Label.new()
	_pause_stats_lbl.position = Vector2(14.0, 7.0)
	_pause_stats_lbl.size = Vector2(444.0, 22.0)
	CyberUiTheme.style_label(_pause_stats_lbl, 13, CyberUiTheme.COL_TEXT_PRI, true, 2)
	stat_box.add_child(_pause_stats_lbl)

	_pause_chips_lbl = Label.new()
	_pause_chips_lbl.position = Vector2(14.0, 32.0)
	_pause_chips_lbl.size = Vector2(444.0, 20.0)
	_pause_chips_lbl.clip_text = true
	CyberUiTheme.style_label(_pause_chips_lbl, 12, CyberUiTheme.COL_GOLD, false, 2)
	stat_box.add_child(_pause_chips_lbl)

	# 按钮列表
	var btn_resume := CyberUiTheme.CyberActionButton.new("▶  继续作战  RESUME", CyberUiTheme.COL_CYAN, true, 17)
	btn_resume.key_hint = "ESC"
	btn_resume.position = Vector2(56.0, 162.0)
	btn_resume.size = Vector2(424.0, 52.0)
	btn_resume.pressed.connect(_close_pause_menu)
	frame.add_child(btn_resume)

	var btn_retry := CyberUiTheme.CyberActionButton.new("◆  重新挑战本关  RESTART", CyberUiTheme.COL_GOLD, false, 16)
	btn_retry.position = Vector2(56.0, 228.0)
	btn_retry.size = Vector2(424.0, 48.0)
	btn_retry.pressed.connect(func() -> void:
		AudioSynth.play_sfx("ui_click")
		_is_paused_by_hud = false
		get_tree().paused = false
		retry_requested.emit()
	)
	frame.add_child(btn_retry)

	_pause_bgm_btn = CyberUiTheme.CyberActionButton.new("♪  背景音乐 BGM：开启", CyberUiTheme.COL_PURPLE, false, 16)
	_pause_bgm_btn.key_hint = "M"
	_pause_bgm_btn.position = Vector2(56.0, 290.0)
	_pause_bgm_btn.size = Vector2(424.0, 48.0)
	_pause_bgm_btn.pressed.connect(func() -> void:
		AudioSynth.play_sfx("ui_click")
		AudioSynth.toggle_bgm()
		_pause_bgm_btn.text = "♪  背景音乐 BGM：" + ("开启" if AudioSynth.bgm_enabled else "静音")
	)
	frame.add_child(_pause_bgm_btn)

	var btn_menu := CyberUiTheme.CyberActionButton.new("❖  返回主界面 / 强化工坊  MENU", CyberUiTheme.COL_PINK, false, 16)
	btn_menu.position = Vector2(56.0, 352.0)
	btn_menu.size = Vector2(424.0, 48.0)
	btn_menu.pressed.connect(func() -> void:
		AudioSynth.play_sfx("ui_click")
		_is_paused_by_hud = false
		get_tree().paused = false
		menu_requested.emit()
	)
	frame.add_child(btn_menu)

	var tip := Label.new()
	tip.position = Vector2(28.0, 412.0)
	tip.size = Vector2(480.0, 46.0)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.text = "A/D 移动 · Space 跳跃 · J/左键 普攻 · E 战技\nShift/右键 闪避 · Tab 换人 · U 大招 · M 静音"
	CyberUiTheme.style_label(tip, 11, CyberUiTheme.COL_TEXT_MUTED, false, 0)
	tip.add_theme_constant_override("line_spacing", 4)
	frame.add_child(tip)

func _build_settlement_dashboard() -> void:
	_settlement_panel = Control.new()
	_settlement_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settlement_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	_settlement_panel.visible = false
	_root.add_child(_settlement_panel)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.016, 0.024, 0.068, 0.85)
	_settlement_panel.add_child(dim)

	_settlement_frame = SettlementBoardFrame.new()
	_settlement_frame.anchor_left = 0.5
	_settlement_frame.anchor_right = 0.5
	_settlement_frame.anchor_top = 0.5
	_settlement_frame.anchor_bottom = 0.5
	_settlement_frame.offset_left = -426.0
	_settlement_frame.offset_right = 426.0
	_settlement_frame.offset_top = -268.0
	_settlement_frame.offset_bottom = 268.0
	_settlement_panel.add_child(_settlement_frame)

	_settlement_title_lbl = Label.new()
	_settlement_title_lbl.position = Vector2(36.0, 22.0)
	_settlement_title_lbl.size = Vector2(780.0, 36.0)
	CyberUiTheme.style_label(_settlement_title_lbl, 28, CyberUiTheme.COL_CYAN, true, 5)
	_settlement_frame.add_child(_settlement_title_lbl)

	_settlement_sub_lbl = Label.new()
	_settlement_sub_lbl.position = Vector2(38.0, 58.0)
	_settlement_sub_lbl.size = Vector2(780.0, 20.0)
	CyberUiTheme.style_num_label(_settlement_sub_lbl, 12, CyberUiTheme.COL_TEXT_MUTED, 2)
	_settlement_frame.add_child(_settlement_sub_lbl)

	# 左侧 2x3 战果遥测卡片网格
	var cards_spec := [
		{"key": "kills", "label": "歼灭敌机  KILLS", "col": CyberUiTheme.COL_PINK},
		{"key": "pow", "label": "解救技师  POW RESCUED", "col": CyberUiTheme.COL_CYAN},
		{"key": "combo", "label": "最高连击  MAX COMBO", "col": CyberUiTheme.COL_GOLD},
		{"key": "time", "label": "作战耗时  CLEAR TIME", "col": CyberUiTheme.COL_CYAN_SOFT},
		{"key": "run_chips", "label": "本局缴获  RUN CHIPS", "col": CyberUiTheme.COL_GOLD},
		{"key": "total_chips", "label": "工坊持有  TOTAL CHIPS", "col": CyberUiTheme.COL_GREEN},
	]
	for idx in range(cards_spec.size()):
		var sp: Dictionary = cards_spec[idx]
		var col_i := idx % 2
		var row_i := idx / 2
		var card := Panel.new()
		card.position = Vector2(36.0 + float(col_i) * 256.0, 102.0 + float(row_i) * 102.0)
		card.size = Vector2(242.0, 88.0)
		var c_accent: Color = sp["col"]
		var cst := StyleBoxFlat.new()
		cst.bg_color = Color(0.032, 0.052, 0.118, 0.92)
		cst.border_width_left = 4
		cst.border_width_top = 1
		cst.border_width_right = 1
		cst.border_width_bottom = 1
		cst.border_color = Color(c_accent.r, c_accent.g, c_accent.b, 0.72)
		cst.corner_radius_top_right = 6
		cst.corner_radius_bottom_right = 6
		card.add_theme_stylebox_override("panel", cst)
		_settlement_frame.add_child(card)

		var k_lbl := Label.new()
		k_lbl.text = str(sp["label"])
		k_lbl.position = Vector2(14.0, 10.0)
		k_lbl.size = Vector2(214.0, 20.0)
		CyberUiTheme.style_label(k_lbl, 12, CyberUiTheme.COL_TEXT_MUTED, true, 0)
		card.add_child(k_lbl)

		var v_lbl := Label.new()
		v_lbl.text = "0"
		v_lbl.position = Vector2(14.0, 36.0)
		v_lbl.size = Vector2(214.0, 38.0)
		CyberUiTheme.style_num_label(v_lbl, 30, c_accent.lightened(0.14), 4)
		card.add_child(v_lbl)
		_stat_value_lbls[str(sp["key"])] = v_lbl

	# 右侧全息战绩评级徽章 (S / A / B / C)
	_rank_badge = RankMedallionWidget.new()
	_rank_badge.position = Vector2(562.0, 102.0)
	_rank_badge.size = Vector2(252.0, 292.0)
	_rank_badge.pivot_offset = Vector2(126.0, 146.0)
	_settlement_frame.add_child(_rank_badge)

	_btn_next_stage = CyberUiTheme.CyberActionButton.new("▶  下一关  NEXT STAGE", CyberUiTheme.COL_GOLD, true, 17)
	_btn_next_stage.position = Vector2(36.0, 444.0)
	_btn_next_stage.size = Vector2(250.0, 56.0)
	_btn_next_stage.pressed.connect(_trigger_next_stage)
	_settlement_frame.add_child(_btn_next_stage)

	var btn_retry := CyberUiTheme.CyberActionButton.new("◆  再次出击  RETRY", CyberUiTheme.COL_CYAN, false, 17)
	btn_retry.position = Vector2(304.0, 444.0)
	btn_retry.size = Vector2(244.0, 56.0)
	btn_retry.pressed.connect(func() -> void:
		AudioSynth.play_sfx("ui_click")
		_auto_next_stage_id = ""
		_auto_next_timer = 0.0
		_is_settlement_open = false
		GameManager.clear_pause_reasons()
		retry_requested.emit()
	)
	_settlement_frame.add_child(btn_retry)

	var btn_menu := CyberUiTheme.CyberActionButton.new("❖  主菜单 / 选关工坊", CyberUiTheme.COL_PINK, false, 17)
	btn_menu.position = Vector2(566.0, 444.0)
	btn_menu.size = Vector2(250.0, 56.0)
	btn_menu.pressed.connect(func() -> void:
		AudioSynth.play_sfx("ui_click")
		_auto_next_stage_id = ""
		_auto_next_timer = 0.0
		_is_settlement_open = false
		GameManager.clear_pause_reasons()
		menu_requested.emit()
	)
	_settlement_frame.add_child(btn_menu)

func _trigger_next_stage() -> void:
	if not _is_settlement_open:
		return
	_auto_next_stage_id = ""
	_auto_next_timer = 0.0
	_is_settlement_open = false
	GameManager.clear_pause_reasons()
	Engine.time_scale = 1.0
	AudioSynth.play_sfx("powerup", 1.0, 1.08, -2.0)
	next_stage_requested.emit()

func _refresh_auto_next_labels() -> void:
	if _auto_next_stage_id == "":
		return
	var secs_left := maxi(1, int(ceilf(_auto_next_timer)))
	if _btn_next_stage:
		_btn_next_stage.text = "▶  下一关 %s (%ds)" % [_auto_next_stage_id, secs_left]
		_btn_next_stage.sub_text = "自动进入 · 按回车/空格立即前往"
	if _settlement_sub_lbl:
		_settlement_sub_lbl.text = "TACTICAL DEBRIEF · %d 秒后自动进入 %s（也可点击重玩或返回主菜单）%s" % [secs_left, _auto_next_stage_id, _auto_next_bonus_str]

func _on_char_switched(cid: String) -> void:
	if _status_pod == null:
		return
	if cid == "ryan":
		_status_pod.set_agent("ryan", AVATAR_RYAN, "雷恩 RYAN", "霸体破盾战士", AVATAR_HOSHINO, "星野", CyberUiTheme.COL_PINK)
	else:
		_status_pod.set_agent("hoshino", AVATAR_HOSHINO, "星野 HOSHINO", "机动脉冲射手", AVATAR_RYAN, "雷恩", CyberUiTheme.COL_CYAN)
	refresh_active_chips()

func _on_hp_changed(cur_hp: float, max_hp_v: float, cur_sh: float, max_sh_v: float) -> void:
	_hp_ratio = clampf(cur_hp / maxf(1.0, max_hp_v), 0.0, 1.0)
	_shield_ratio = clampf(cur_sh / maxf(1.0, max_sh_v), 0.0, 1.0)
	if _status_pod:
		_status_pod.hp_ratio = _hp_ratio
		_status_pod.shield_ratio = _shield_ratio
		_status_pod.hp_text = "%d / %d" % [int(ceilf(cur_hp)), int(max_hp_v)]
		_status_pod.shd_text = "%d / %d" % [int(roundf(cur_sh)), int(max_sh_v)]
		_status_pod.queue_redraw()

func _on_energy_changed(cur_e: float, max_e: float) -> void:
	_energy_ratio = clampf(cur_e / maxf(1.0, max_e), 0.0, 1.0)
	if _ult_ring:
		_ult_ring.ratio = _energy_ratio

func _on_overdrive_changed(mode: String, charges: int, max_c: int) -> void:
	if _weapon_panel:
		_weapon_panel.overdrive_mode = mode
		_weapon_panel.overdrive_charges = charges
		_weapon_panel.overdrive_max_charges = maxi(1, max_c)

func _on_chips_changed(_total: int) -> void:
	if _top_right_bar:
		_top_right_bar.trigger_chip_pop()

func _on_go_prompt(hint_txt: String) -> void:
	_current_zone_cleared = true
	if _top_banner:
		_top_banner.set_cleared_mode("区域肃清", "选择芯片后继续前进" if hint_txt != "" else "继续向右推进", _current_zone_idx)
	AudioSynth.play_sfx("powerup", 1.15, 1.25, -4.0)

func _on_boss_status_updated(vis: bool, bname: String, bhp: int, bmax: int, bstance: float, bsmax: float, broken: bool) -> void:
	var was_vis := _boss_bar.visible
	_boss_bar.visible = vis
	if vis:
		var bars := maxi(1, GameManager.active_boss_bars)
		var bar_hp := maxi(1, GameManager.active_boss_bar_hp if GameManager.active_boss_bar_hp > 0 else int(roundf(float(bmax) / float(bars))))
		var c_bar := 0 if bhp <= 0 else clampi(int(ceilf(float(bhp) / float(bar_hp))), 1, bars)
		var seg_ratio := 0.0 if c_bar <= 0 else clampf(float(bhp - (c_bar - 1) * bar_hp) / float(bar_hp), 0.0, 1.0)
		_boss_bar.update_multi_bar(bname, bars, c_bar, seg_ratio, clampf(bstance / maxf(1.0, bsmax), 0.0, 1.0), broken, not was_vis)
		_boss_bar.queue_redraw()

func _on_boss_bar_shattered(_rem_bars: int, _tot_bars: int) -> void:
	if _boss_bar:
		_boss_bar.trigger_shatter_flash()

func _on_boss_mechanic_updated(tag_txt: String, tag_col: Color, gauge_ratio: float) -> void:
	if _boss_bar:
		_boss_bar.mechanic_text = tag_txt
		_boss_bar.mechanic_color = tag_col
		_boss_bar.mechanic_ratio = gauge_ratio
		_boss_bar.queue_redraw()

func _on_combo_updated(cnt: int) -> void:
	if cnt <= 1:
		_combo_meter.visible = false
		return
	_combo_meter.visible = true
	_combo_meter.combo_count = cnt
	_combo_meter.timer_ratio = 1.0
	_combo_meter.queue_redraw()
	_combo_meter.scale = Vector2(1.32, 1.32)
	var tw := create_tween()
	tw.tween_property(_combo_meter, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _on_stage_cleared(stats: Dictionary) -> void:
	_show_dashboard(true, stats)

func _show_dashboard(victory: bool, stats: Dictionary) -> void:
	_is_paused_by_hud = false
	_pause_panel.visible = false
	_is_settlement_open = true
	get_tree().paused = true
	_settlement_panel.visible = true

	var kills: int = int(stats.get("kills", 0))
	var mcombo: int = int(stats.get("max_combo", 0))
	var t_sec: float = float(stats.get("time", 0.0))

	var rank := "C"
	var bonus_str := ""
	if victory:
		var score: int = kills * 90 + mcombo * 35 + GameManager.rescued_count * 200 - int(t_sec * 5.0)
		if score >= 1450:
			rank = "S"
			GameManager.award_run_chips(50)
			bonus_str = " · S级赏金 +50 ◆"
		elif score >= 950:
			rank = "A"
			GameManager.award_run_chips(25)
			bonus_str = " · A级赏金 +25 ◆"
		else:
			rank = "B"
		SaveManager.mark_stage_cleared(GameManager.current_stage_id, rank)
		var next_id := CampaignData.get_next_stage_id(GameManager.current_stage_id)
		_auto_next_stage_id = next_id
		_auto_next_timer = AUTO_NEXT_STAGE_SEC if next_id != "" else 0.0
		_auto_next_bonus_str = bonus_str
		if _btn_next_stage:
			_btn_next_stage.visible = (next_id != "")
			_btn_next_stage.key_hint = "ENTER"
		_settlement_frame.accent_primary = CyberUiTheme.COL_CYAN
		_settlement_title_lbl.text = "MISSION COMPLETE // %s 作战圆满达成" % GameManager.current_stage_id
		_settlement_title_lbl.add_theme_color_override("font_color", CyberUiTheme.COL_CYAN)
		if next_id != "":
			_refresh_auto_next_labels()
		else:
			_settlement_sub_lbl.text = "TACTICAL DEBRIEF TERMINAL · 全战役圆满通关！可再次挑战或返回主菜单" + bonus_str
	else:
		rank = "C"
		_auto_next_stage_id = ""
		_auto_next_timer = 0.0
		if _btn_next_stage:
			_btn_next_stage.visible = false
		_settlement_frame.accent_primary = CyberUiTheme.COL_PINK
		_settlement_title_lbl.text = "SYSTEM CRITICAL // 行动信号中断"
		_settlement_title_lbl.add_theme_color_override("font_color", CyberUiTheme.COL_PINK)
		_settlement_sub_lbl.text = "EMERGENCY EXTRACTION COMPLETE · 本局缴获芯片已安全同步至存档"
	_settlement_frame.queue_redraw()

	(_stat_value_lbls["kills"] as Label).text = "%d" % kills
	(_stat_value_lbls["pow"] as Label).text = "%d 名" % GameManager.rescued_count
	(_stat_value_lbls["combo"] as Label).text = "%d HIT" % mcombo
	(_stat_value_lbls["time"] as Label).text = "%.1f s" % t_sec
	(_stat_value_lbls["run_chips"] as Label).text = "+%d ◆" % GameManager.chips_earned_this_run
	(_stat_value_lbls["total_chips"] as Label).text = "%d ◆" % SaveManager.cyber_chips

	_rank_badge.set_rank(rank, victory)
	_rank_badge.scale = Vector2(2.4, 2.4)
	_rank_badge.modulate.a = 0.0

	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_rank_badge, "scale", Vector2.ONE, 0.30).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_rank_badge, "modulate:a", 1.0, 0.16)
	tw.tween_callback(func() -> void: AudioSynth.play_sfx("sword_hit_heavy", 0.88, 0.96, 0.0))


# =========================================================================
# 1. 左上角色状态舱 (切角玻璃装甲 + 刻度高光血盾条 + 待命搭档 [TAB] 迷你徽章)
# =========================================================================
class TopLeftStatusPod extends Control:
	var hp_ratio: float = 1.0
	var hp_lag_ratio: float = 1.0
	var shield_ratio: float = 1.0
	var hp_text: String = "96 / 96"
	var shd_text: String = "36 / 36"
	var agent_name: String = "雷恩 RYAN"
	var agent_role: String = "霸体破盾战士"
	var standby_name: String = "星野"
	var accent_col: Color = CyberUiTheme.COL_PINK

	var _avatar_rect: TextureRect
	var _standby_rect: TextureRect
	var _t: float = 0.0
	var _dmg_flash: float = 0.0
	var _switch_flash: float = 0.0

	func _ready() -> void:
		_avatar_rect = TextureRect.new()
		_avatar_rect.position = Vector2(18.0, 12.0)
		_avatar_rect.size = Vector2(68.0, 68.0)
		_avatar_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_avatar_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_avatar_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_avatar_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_avatar_rect)

		_standby_rect = TextureRect.new()
		_standby_rect.position = Vector2(22.0, 100.0)
		_standby_rect.size = Vector2(24.0, 24.0)
		_standby_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_standby_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_standby_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_standby_rect.modulate = Color(0.88, 0.94, 1.0, 0.92)
		_standby_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_standby_rect)

	func set_agent(_cid: String, tex: Texture2D, nm: String, rl: String, standby_tex: Texture2D, standby_nm: String, accent: Color) -> void:
		agent_name = nm
		agent_role = rl
		standby_name = standby_nm
		accent_col = accent
		_switch_flash = 1.0
		if _avatar_rect:
			_avatar_rect.texture = tex
		if _standby_rect:
			_standby_rect.texture = standby_tex
		queue_redraw()

	func trigger_damage_pulse() -> void:
		_dmg_flash = 1.0

	func _process(delta: float) -> void:
		_t += delta
		if _dmg_flash > 0.0:
			_dmg_flash = move_toward(_dmg_flash, 0.0, 4.2 * delta)
		if _switch_flash > 0.0:
			_switch_flash = move_toward(_switch_flash, 0.0, 3.6 * delta)

	func _draw() -> void:
		var f_ui := CyberUiTheme.get_ui_font()
		var f_num := CyberUiTheme.get_num_font()
		var cyan := CyberUiTheme.COL_CYAN
		var pink := CyberUiTheme.COL_PINK

		# 底部垂挂工业编织电缆
		var cable_col := Color(0.035, 0.055, 0.125, 0.94)
		var cable_hi := Color(0.05, 0.88, 1.0, 0.36)
		var c1 := PackedVector2Array([Vector2(138.0, 91.0), Vector2(168.0, 106.0), Vector2(210.0, 108.0), Vector2(250.0, 98.0), Vector2(278.0, 91.0)])
		var c2 := PackedVector2Array([Vector2(182.0, 91.0), Vector2(208.0, 102.0), Vector2(240.0, 101.0), Vector2(266.0, 91.0)])
		draw_polyline(c1, cable_col, 4.5, true)
		draw_polyline(c1, cable_hi, 1.2, true)
		draw_polyline(c2, cable_col, 3.0, true)

		# 主体装甲斜切八边形底板
		var body := PackedVector2Array([
			Vector2(14.0, 0.0),
			Vector2(320.0, 0.0),
			Vector2(306.0, 78.0),
			Vector2(292.0, 92.0),
			Vector2(0.0, 92.0),
			Vector2(4.0, 14.0),
		])
		draw_colored_polygon(body, Color(0.038, 0.058, 0.132, 0.92))
		CyberUiTheme.draw_scanlines(self, Rect2(8.0, 4.0, 296.0, 84.0), Color(0.35, 0.85, 1.0, 0.035), 4.0)

		# 顶部细亮条纹反光
		draw_line(Vector2(18.0, 2.0), Vector2(312.0, 2.0), Color(1.0, 1.0, 1.0, 0.14), 1.0)

		# 头像深色切角装甲座
		var av_rect := Rect2(14.0, 8.0, 76.0, 76.0)
		var av_poly := CyberUiTheme.make_chamfer_rect(av_rect, 8.0, 4.0, 8.0, 4.0)
		var av_border := accent_col.lerp(Color.WHITE, _switch_flash * 0.65)
		CyberUiTheme.draw_cyber_poly(self, av_poly, Color(0.065, 0.095, 0.195, 0.98), av_border, 0.25 + _switch_flash * 0.35, 1.8)
		CyberUiTheme.draw_corner_brackets(self, av_rect.grow(-2.0), 9.0, Color(1.0, 1.0, 1.0, 0.55), 1.3)

		# 双色霓虹外框 (受击时脉冲闪红)
		var left_cyan := PackedVector2Array([Vector2(184.0, 0.0), Vector2(14.0, 0.0), Vector2(4.0, 14.0), Vector2(0.0, 92.0), Vector2(292.0, 92.0)])
		var right_pink := PackedVector2Array([Vector2(184.0, 0.0), Vector2(320.0, 0.0), Vector2(306.0, 78.0), Vector2(292.0, 92.0)])
		var l_col := cyan.lerp(pink, _dmg_flash * 0.75)
		var r_col := pink.lerp(Color.WHITE, _dmg_flash * 0.45)
		draw_polyline(left_cyan, Color(l_col.r, l_col.g, l_col.b, 0.22), 5.5, true)
		draw_polyline(left_cyan, l_col, 2.0, true)
		draw_polyline(right_pink, Color(r_col.r, r_col.g, r_col.b, 0.22), 5.5, true)
		draw_polyline(right_pink, r_col, 2.0, true)
		draw_rect(Rect2(244.0, 90.0, 36.0, 4.0), r_col, true)

		# 顶部名称与职业定位
		CyberUiTheme.draw_outlined_string(self, f_ui, Vector2(102.0, 23.0), agent_name, HORIZONTAL_ALIGNMENT_LEFT, 108.0, 14, CyberUiTheme.COL_TEXT_PRI, CyberUiTheme.COL_OUTLINE, 3)
		CyberUiTheme.draw_outlined_string(self, CyberUiTheme.get_body_font(), Vector2(208.0, 22.0), "/ " + agent_role, HORIZONTAL_ALIGNMENT_LEFT, 102.0, 11, accent_col.lightened(0.28), CyberUiTheme.COL_OUTLINE, 2)

		# 血量条 HP (斜切平行四边形 + 受损延迟白条 + 4段刻度 + 顶高光 + 右对齐精准数值)
		var bar_x := 100.0
		var bar_w := 184.0
		var low_pulse := (0.5 + 0.5 * sin(_t * 10.0)) if (hp_ratio > 0.0 and hp_ratio <= 0.28) else 0.0
		CyberUiTheme.draw_slanted_bar(self, bar_x, 34.0, bar_w, 20.0, 5.0, 1.0, Color(0.14, 0.04, 0.11, 0.96))
		CyberUiTheme.draw_slanted_bar(self, bar_x, 34.0, bar_w, 20.0, 5.0, hp_lag_ratio, Color(1.0, 0.86, 0.94, 0.88))
		var hp_fill := Color(1.0, 0.20, 0.50, 1.0).lerp(Color(1.0, 0.48, 0.62, 1.0), low_pulse * 0.55)
		CyberUiTheme.draw_slanted_bar(self, bar_x, 34.0, bar_w, 20.0, 5.0, hp_ratio, hp_fill)
		CyberUiTheme.draw_slanted_bar(self, bar_x + 1.5, 35.0, bar_w, 5.0, 1.4, hp_ratio, Color(1.0, 0.72, 0.86, 0.45))
		# 血条发光前沿竖线
		if hp_ratio > 0.02 and hp_ratio < 0.995:
			var tip_x := bar_x + bar_w * hp_ratio
			draw_line(Vector2(tip_x + 5.0, 34.0), Vector2(tip_x, 54.0), Color(1.0, 0.95, 1.0, 0.92), 2.0, true)
		# 分段刻度线
		for seg in range(1, 4):
			var sx := bar_x + bar_w * (float(seg) / 4.0)
			draw_line(Vector2(sx + 5.0, 34.0), Vector2(sx, 54.0), Color(0.05, 0.02, 0.08, 0.36), 1.2, true)
		CyberUiTheme.draw_outlined_string(self, f_num, Vector2(bar_x + 9.0, 49.0), "HP", HORIZONTAL_ALIGNMENT_LEFT, 40.0, 12, Color(1.0, 0.92, 0.96), CyberUiTheme.COL_OUTLINE, 3)
		CyberUiTheme.draw_outlined_string(self, f_num, Vector2(bar_x + 72.0, 49.0), hp_text, HORIZONTAL_ALIGNMENT_RIGHT, bar_w - 80.0, 13, Color.WHITE, CyberUiTheme.COL_OUTLINE, 3)

		# 护盾条 SHD (斜切晶体青蓝条 + 顶高光 + 分段刻度)
		var sh_x := 96.0
		CyberUiTheme.draw_slanted_bar(self, sh_x, 60.0, bar_w, 18.0, 4.5, 1.0, Color(0.035, 0.12, 0.21, 0.96))
		CyberUiTheme.draw_slanted_bar(self, sh_x, 60.0, bar_w, 18.0, 4.5, shield_ratio, Color(0.04, 0.92, 1.0, 1.0))
		CyberUiTheme.draw_slanted_bar(self, sh_x + 1.5, 61.0, bar_w, 4.5, 1.2, shield_ratio, Color(0.78, 0.99, 1.0, 0.52))
		if shield_ratio > 0.02 and shield_ratio < 0.995:
			var stip_x := sh_x + bar_w * shield_ratio
			draw_line(Vector2(stip_x + 4.5, 60.0), Vector2(stip_x, 78.0), Color(0.95, 1.0, 1.0, 0.92), 2.0, true)
		for seg2 in range(1, 4):
			var sx2 := sh_x + bar_w * (float(seg2) / 4.0)
			draw_line(Vector2(sx2 + 4.5, 60.0), Vector2(sx2, 78.0), Color(0.02, 0.06, 0.12, 0.34), 1.2, true)
		CyberUiTheme.draw_outlined_string(self, f_num, Vector2(sh_x + 9.0, 73.5), "SHD", HORIZONTAL_ALIGNMENT_LEFT, 44.0, 11, Color(0.90, 0.99, 1.0), CyberUiTheme.COL_OUTLINE, 3)
		CyberUiTheme.draw_outlined_string(self, f_num, Vector2(sh_x + 72.0, 73.5), shd_text, HORIZONTAL_ALIGNMENT_RIGHT, bar_w - 80.0, 12, Color.WHITE, CyberUiTheme.COL_OUTLINE, 3)

		# 底部左侧挂载：待命搭档 [TAB] 快速换人微舱
		var tag_r := Rect2(14.0, 96.0, 152.0, 32.0)
		var tag_poly := CyberUiTheme.make_chamfer_rect(tag_r, 0.0, 6.0, 8.0, 6.0)
		var standby_col := cyan if accent_col == pink else pink
		CyberUiTheme.draw_cyber_poly(self, tag_poly, Color(0.032, 0.050, 0.118, 0.90), Color(standby_col.r, standby_col.g, standby_col.b, 0.72), 0.14, 1.4)
		draw_rect(Rect2(21.0, 99.0, 26.0, 26.0), Color(0.07, 0.10, 0.20, 0.95), true)
		draw_rect(Rect2(21.0, 99.0, 26.0, 26.0), standby_col, false, 1.2)
		CyberUiTheme.draw_outlined_string(self, f_ui, Vector2(53.0, 116.5), standby_name, HORIZONTAL_ALIGNMENT_LEFT, 54.0, 12, CyberUiTheme.COL_TEXT_SEC, CyberUiTheme.COL_OUTLINE, 2)
		CyberUiTheme.draw_keycap(self, Vector2(138.0, 112.0), Vector2(38.0, 19.0), "TAB", standby_col, true, 10)


# =========================================================================
# 2. 顶部居中战区灯牌 + 4 战区进度轨 + 动态扫光 GO >>>
# =========================================================================
class TopCenterZoneBar extends Control:
	var left_title: String = "ZONE 1/4"
	var mid_sub: String = "街头前哨 · 肃清敌群"
	var go_active: bool = false
	var active_zone: int = 0
	var _t: float = 0.0

	func set_cleared_mode(t_left: String, t_mid: String, z_idx: int) -> void:
		left_title = t_left
		mid_sub = t_mid
		active_zone = clampi(z_idx, 0, 3)
		go_active = true
		queue_redraw()

	func set_combat_mode(t_left: String, t_mid: String, z_idx: int) -> void:
		left_title = t_left
		mid_sub = t_mid
		active_zone = clampi(z_idx, 0, 3)
		go_active = false
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		if go_active or active_zone == 3:
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var sk := 12.0
		var poly := PackedVector2Array([
			Vector2(sk, 0.0),
			Vector2(w, 0.0),
			Vector2(w - sk, h - 9.0),
			Vector2(w - sk - 12.0, h),
			Vector2(12.0, h),
			Vector2(0.0, h - 9.0),
		])
		var border_col := CyberUiTheme.COL_GOLD if go_active else (CyberUiTheme.COL_PINK if active_zone == 3 else CyberUiTheme.COL_CYAN)
		CyberUiTheme.draw_cyber_poly(self, poly, Color(0.032, 0.052, 0.128, 0.90), border_col, 0.24, 1.8)
		CyberUiTheme.draw_scanlines(self, Rect2(14.0, 2.0, w - 28.0, h - 14.0), Color(0.4, 0.88, 1.0, 0.03), 4.0)

		# 左侧两道粉红斜杠 //
		CyberUiTheme.draw_hazard_stripes(self, 18.0, 8.0, 2, 4.5, 4.5, 18.0, 4.5, CyberUiTheme.COL_PINK)

		var f_ui := CyberUiTheme.get_ui_font()
		var f_body := CyberUiTheme.get_body_font()
		var f_num := CyberUiTheme.get_num_font()

		CyberUiTheme.draw_outlined_string(self, f_ui, Vector2(44.0, 23.0), left_title, HORIZONTAL_ALIGNMENT_LEFT, 108.0, 15, CyberUiTheme.COL_TEXT_PRI, CyberUiTheme.COL_OUTLINE, 3)

		# 斜切分割线
		draw_line(Vector2(142.0, 7.0), Vector2(135.0, 29.0), Color(0.42, 0.64, 0.85, 0.52), 1.4, true)

		var mid_w := (w - 256.0) if go_active else (w - 162.0)
		CyberUiTheme.draw_outlined_string(self, f_body, Vector2(146.0, 22.5), mid_sub, HORIZONTAL_ALIGNMENT_CENTER, mid_w, 13, Color(0.88, 0.94, 1.0), CyberUiTheme.COL_OUTLINE, 2)

		if go_active:
			draw_line(Vector2(w - 102.0, 7.0), Vector2(w - 109.0, 29.0), Color(0.10, 0.95, 1.0, 0.55), 1.4, true)
			var pulse := 0.72 + 0.28 * sin(_t * 8.5)
			var go_col := Color(0.18, 0.98, 1.0, pulse)
			CyberUiTheme.draw_outlined_string(self, f_num, Vector2(w - 96.0, 24.0), "GO", HORIZONTAL_ALIGNMENT_LEFT, 42.0, 17, go_col, CyberUiTheme.COL_OUTLINE, 3)
			# 三重流水发光箭头 >>>
			for c_i in range(3):
				var wave := 0.35 + 0.65 * maxf(0.0, sin(_t * 9.5 - float(c_i) * 0.95))
				var ax := w - 54.0 + float(c_i) * 10.0 + sin(_t * 7.0) * 1.6
				var ay := 17.5
				var cc := Color(0.15, 0.98, 1.0, wave)
				draw_polyline(PackedVector2Array([Vector2(ax - 4.0, ay - 5.5), Vector2(ax + 2.5, ay), Vector2(ax - 4.0, ay + 5.5)]), cc, 2.2, true)

		# 底部一体化 4 战区进度轨 (Z1 · Z2 · Z3 · BOSS)
		var seg_total_w := w - 76.0
		var gap := 8.0
		var seg_w := (seg_total_w - gap * 3.0) * 0.25
		var seg_y := h - 8.5
		for i in range(4):
			var sx := 38.0 + float(i) * (seg_w + gap)
			var seg_col := Color(0.18, 0.25, 0.38, 0.75)
			if i < active_zone:
				seg_col = CyberUiTheme.COL_CYAN
			elif i == active_zone:
				if go_active:
					seg_col = CyberUiTheme.COL_GOLD
				else:
					var bp := 0.72 + 0.28 * sin(_t * 6.0)
					seg_col = Color(1.0, 0.22, 0.60, bp) if i == 3 else Color(0.14, 0.96, 1.0, bp)
			CyberUiTheme.draw_slanted_bar(self, sx, seg_y, seg_w, 4.2, 3.0, 1.0, seg_col)


# =========================================================================
# 3. 右上角遥测胶囊 + 音乐 / 暂停快捷按钮
# =========================================================================
class TopRightUtilityBar extends Control:
	signal pause_clicked
	signal bgm_clicked

	var _chips: int = 120
	var _time_sec: float = 0.0
	var _kills: int = 0
	var _bgm_on: bool = true
	var _chip_pop: float = 0.0

	var _btn_bgm: CompactIconPill
	var _btn_pause: CompactIconPill

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

		_btn_bgm = CompactIconPill.new()
		_btn_bgm.position = Vector2(216.0, 0.0)
		_btn_bgm.size = Vector2(40.0, 34.0)
		_btn_bgm.icon_text = "♪"
		_btn_bgm.accent = CyberUiTheme.COL_CYAN
		_btn_bgm.tooltip_text = "切换背景音乐 [M]"
		_btn_bgm.pressed.connect(func() -> void: bgm_clicked.emit())
		add_child(_btn_bgm)

		_btn_pause = CompactIconPill.new()
		_btn_pause.position = Vector2(262.0, 0.0)
		_btn_pause.size = Vector2(74.0, 34.0)
		_btn_pause.icon_text = "暂停"
		_btn_pause.draw_pause_bars = true
		_btn_pause.accent = CyberUiTheme.COL_PINK
		_btn_pause.tooltip_text = "战术暂停菜单 [ESC]"
		_btn_pause.pressed.connect(func() -> void: pause_clicked.emit())
		add_child(_btn_pause)

	func trigger_chip_pop() -> void:
		_chip_pop = 1.0
		queue_redraw()

	func update_telemetry(chips_v: int, time_v: float, kills_v: int, bgm_v: bool) -> void:
		var dirty := (_chips != chips_v) or (int(_time_sec) != int(time_v)) or (_kills != kills_v) or (_bgm_on != bgm_v)
		_chips = chips_v
		_time_sec = time_v
		_kills = kills_v
		_bgm_on = bgm_v
		if _btn_bgm:
			_btn_bgm.icon_text = "♪" if _bgm_on else "×♪"
			_btn_bgm.accent = CyberUiTheme.COL_CYAN if _bgm_on else Color(0.55, 0.62, 0.74, 0.85)
		if dirty:
			queue_redraw()

	func _process(delta: float) -> void:
		if _chip_pop > 0.0:
			_chip_pop = move_toward(_chip_pop, 0.0, 3.2 * delta)
			queue_redraw()

	func _draw() -> void:
		# 左侧紧凑遥测胶囊 (芯片 + 计时 + 击杀)
		var r := Rect2(0.0, 0.0, 208.0, 34.0)
		var poly := CyberUiTheme.make_slanted_rect(r, 9.0)
		var border := CyberUiTheme.COL_CYAN.lerp(CyberUiTheme.COL_GOLD, _chip_pop * 0.85)
		CyberUiTheme.draw_cyber_poly(self, poly, Color(0.032, 0.052, 0.125, 0.86), Color(border.r, border.g, border.b, 0.68), 0.16, 1.5)

		var f_num := CyberUiTheme.get_num_font()
		var mins := int(_time_sec) / 60
		var secs := int(_time_sec) % 60
		var chip_col := CyberUiTheme.COL_GOLD.lerp(Color.WHITE, _chip_pop * 0.55)
		CyberUiTheme.draw_outlined_string(self, f_num, Vector2(14.0, 22.5), "◆ %d" % _chips, HORIZONTAL_ALIGNMENT_LEFT, 68.0, 14, chip_col, CyberUiTheme.COL_OUTLINE, 2)
		draw_line(Vector2(82.0, 8.0), Vector2(78.0, 26.0), Color(0.40, 0.60, 0.80, 0.42), 1.2, true)
		CyberUiTheme.draw_outlined_string(self, f_num, Vector2(88.0, 22.0), "%02d:%02d" % [mins, secs], HORIZONTAL_ALIGNMENT_LEFT, 54.0, 13, CyberUiTheme.COL_TEXT_SEC, CyberUiTheme.COL_OUTLINE, 2)
		draw_line(Vector2(144.0, 8.0), Vector2(140.0, 26.0), Color(0.40, 0.60, 0.80, 0.42), 1.2, true)
		CyberUiTheme.draw_outlined_string(self, f_num, Vector2(148.0, 22.0), "❖%d" % _kills, HORIZONTAL_ALIGNMENT_LEFT, 50.0, 13, CyberUiTheme.COL_PINK_SOFT, CyberUiTheme.COL_OUTLINE, 2)


class CompactIconPill extends Control:
	signal pressed

	var icon_text: String = "" :
		set(v):
			icon_text = v
			queue_redraw()
	var draw_pause_bars: bool = false
	var accent: Color = CyberUiTheme.COL_CYAN :
		set(v):
			accent = v
			queue_redraw()
	var _hovered: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void:
			_hovered = true
			AudioSynth.play_sfx("ui_hover", 0.98, 1.08, -8.0)
			queue_redraw()
		)
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw()
		)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			pressed.emit()

	func _draw() -> void:
		var poly := CyberUiTheme.make_slanted_rect(Rect2(Vector2.ZERO, size), 7.0)
		var bg := Color(accent.r * 0.28, accent.g * 0.24, accent.b * 0.34, 0.94) if _hovered else Color(0.032, 0.052, 0.125, 0.86)
		var bd := accent.lightened(0.22) if _hovered else Color(accent.r, accent.g, accent.b, 0.70)
		CyberUiTheme.draw_cyber_poly(self, poly, bg, bd, 0.28 if _hovered else 0.14, 1.6)
		if draw_pause_bars:
			draw_rect(Rect2(14.0, 11.0, 3.2, 12.0), CyberUiTheme.COL_TEXT_PRI, true)
			draw_rect(Rect2(20.0, 11.0, 3.2, 12.0), CyberUiTheme.COL_TEXT_PRI, true)
			CyberUiTheme.draw_outlined_string(self, CyberUiTheme.get_ui_font(), Vector2(24.0, 22.5), icon_text, HORIZONTAL_ALIGNMENT_CENTER, size.x - 30.0, 13, CyberUiTheme.COL_TEXT_PRI, CyberUiTheme.COL_OUTLINE, 2)
		else:
			CyberUiTheme.draw_outlined_string(self, CyberUiTheme.get_ui_font(), Vector2(0.0, 22.5), icon_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, CyberUiTheme.COL_TEXT_PRI, CyberUiTheme.COL_OUTLINE, 2)


# =========================================================================
# 3.5 右上角已安装质变芯片迷你图标托盘
# =========================================================================
class ActiveChipsTray extends Control:
	var _chips: Array[Dictionary] = []
	var _synergies: Array[Dictionary] = []

	const CHIP_SHORT_MAP := {
		"ryan_crimson_wave": {"glyph": "★", "col": Color(1.0, 0.24, 0.62)},
		"ryan_whirlwind_slash": {"glyph": "❂", "col": Color(1.0, 0.42, 0.72)},
		"ryan_iaido_flash": {"glyph": "»", "col": Color(0.95, 0.30, 0.85)},
		"ryan_magma_fissure": {"glyph": "▲", "col": Color(1.0, 0.48, 0.16)},
		"ryan_phantom_clone": {"glyph": "◈", "col": Color(0.92, 0.28, 0.78)},
		"ryan_floating_blades": {"glyph": "❖", "col": Color(1.0, 0.32, 0.68)},
		"ryan_blood_thirst": {"glyph": "+", "col": Color(1.0, 0.22, 0.48)},
		"ryan_aegis_thorns": {"glyph": "❖", "col": Color(1.0, 0.62, 0.22)},
		"ryan_parry_judgment": {"glyph": "★", "col": Color(1.0, 0.86, 0.24)},
		"ryan_gravity_vortex": {"glyph": "◎", "col": Color(0.84, 0.36, 1.0)},
		"ryan_execution_guillotine": {"glyph": "×", "col": Color(1.0, 0.18, 0.42)},
		"ryan_abyss_resonance": {"glyph": "♛", "col": Color(0.45, 0.72, 1.0)},
		"ryan_twin_crimson_vortex": {"glyph": "⊗", "col": Color(1.0, 0.24, 0.38)},
		"ryan_abyss_wave_breach": {"glyph": "≋", "col": Color(0.28, 0.76, 1.0)},
		"ryan_soul_judgment_pillar": {"glyph": "╿", "col": Color(1.0, 0.84, 0.26)},
		"ryan_triple_afterimage": {"glyph": "彡", "col": Color(0.76, 0.34, 1.0)},
		"ryan_thorn_blood_pact": {"glyph": "♥", "col": Color(1.0, 0.16, 0.34)},
		"ryan_gravity_collapse": {"glyph": "◉", "col": Color(0.70, 0.32, 1.0)},
		"ryan_thunder_counter_flash": {"glyph": "ϟ", "col": Color(0.32, 0.88, 1.0)},
		"ryan_frostfire_blades": {"glyph": "❖", "col": Color(1.0, 0.48, 0.28)},
		"hoshino_prism_split": {"glyph": "⋔", "col": Color(0.06, 0.95, 1.0)},
		"hoshino_micro_missiles": {"glyph": "»", "col": Color(1.0, 0.56, 0.22)},
		"hoshino_arc_conductor": {"glyph": "◆", "col": Color(0.12, 0.94, 1.0)},
		"hoshino_rail_piercer": {"glyph": "⌖", "col": Color(0.28, 0.98, 1.0)},
		"hoshino_orbit_drone": {"glyph": "◈", "col": Color(0.22, 0.88, 1.0)},
		"hoshino_cryo_rounds": {"glyph": "❄", "col": Color(0.45, 0.95, 1.0)},
		"hoshino_emp_cluster": {"glyph": "❖", "col": Color(0.18, 0.92, 1.0)},
		"hoshino_dash_mines": {"glyph": "▲", "col": Color(0.92, 0.34, 0.98)},
		"hoshino_quick_magazine": {"glyph": "↺", "col": Color(1.0, 0.84, 0.24)},
		"hoshino_heavy_arsenal": {"glyph": "▣", "col": Color(1.0, 0.62, 0.22)},
		"hoshino_nano_barrier": {"glyph": "+", "col": Color(0.18, 0.96, 0.62)},
		"hoshino_cannon_overclock": {"glyph": "★", "col": Color(1.0, 0.84, 0.24)},
		"hoshino_drone_swarm": {"glyph": "◈", "col": Color(1.0, 0.32, 0.76)},
		"hoshino_scatter_shotgun": {"glyph": "⑂", "col": Color(1.0, 0.56, 0.22)},
		"hoshino_weakpoint_scope": {"glyph": "⊕", "col": Color(1.0, 0.28, 0.42)},
		"hoshino_charge_railgun": {"glyph": "═", "col": Color(0.24, 0.92, 1.0)},
		"hoshino_mothership_swarm": {"glyph": "❖", "col": Color(0.22, 0.88, 1.0)},
		"hoshino_acid_rounds": {"glyph": "☣", "col": Color(0.46, 1.0, 0.24)},
		"hoshino_chrono_circuit": {"glyph": "⧖", "col": Color(1.0, 0.82, 0.24)},
		"hoshino_orbital_beacon": {"glyph": "▼", "col": Color(0.32, 0.84, 1.0)},
	}

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func refresh_from_save() -> void:
		_chips.clear()
		var active_cid := GameManager.selected_char
		for cfg in SaveManager.get_chips_for_char(active_cid):
			var cid := str(cfg["id"])
			if SaveManager.has_chip(cid):
				var meta: Dictionary = CHIP_SHORT_MAP.get(cid, {"glyph": "◆", "col": CyberUiTheme.COL_CYAN})
				_chips.append({"id": cid, "title": str(cfg["title"]), "glyph": str(meta["glyph"]), "col": meta["col"]})
		_synergies = SaveManager.get_active_synergies(active_cid)
		visible = not _chips.is_empty()
		queue_redraw()

	func _draw() -> void:
		if _chips.is_empty():
			return
		var f_ui := CyberUiTheme.get_ui_font()
		var cur_x := size.x
		for i in range(_chips.size() - 1, -1, -1):
			var c: Dictionary = _chips[i]
			var col: Color = c["col"]
			var title_s := str(c["title"])
			var pill_w := 32.0 + float(title_s.length()) * 11.4
			cur_x -= pill_w
			var r := Rect2(cur_x, 1.0, pill_w, 26.0)
			var poly := CyberUiTheme.make_chamfer_rect(r, 6.0, 2.0, 6.0, 2.0)
			CyberUiTheme.draw_cyber_poly(self, poly, Color(0.032, 0.052, 0.125, 0.88), Color(col.r, col.g, col.b, 0.82), 0.16, 1.3)
			var tex := ChipSelectModal.get_pixel_icon(str(c["id"]))
			if tex != null:
				draw_texture_rect(tex, Rect2(cur_x + 5.0, 4.0, 20.0, 20.0), false)
			else:
				CyberUiTheme.draw_outlined_string(self, f_ui, Vector2(cur_x + 7.0, 19.0), str(c["glyph"]), HORIZONTAL_ALIGNMENT_LEFT, 16.0, 12, col, CyberUiTheme.COL_OUTLINE, 2)
			CyberUiTheme.draw_outlined_string(self, CyberUiTheme.get_body_font(), Vector2(cur_x + 28.0, 18.5), title_s, HORIZONTAL_ALIGNMENT_LEFT, pill_w - 31.0, 11, CyberUiTheme.COL_TEXT_PRI, CyberUiTheme.COL_OUTLINE, 2)
			cur_x -= 6.0

		for syn in _synergies:
			var sc: Color = syn["color"] as Color
			var s_txt := "❖ %s×%d" % [str(syn["archetype"]), int(syn["count"])]
			var sw := 20.0 + float(s_txt.length()) * 11.2
			cur_x -= sw
			var sr := Rect2(cur_x, 1.0, sw, 26.0)
			var spoly := CyberUiTheme.make_chamfer_rect(sr, 6.0, 2.0, 6.0, 2.0)
			CyberUiTheme.draw_cyber_poly(self, spoly, Color(sc.r * 0.24, sc.g * 0.20, sc.b * 0.10, 0.94), Color(1.0, 0.84, 0.26, 0.95), 0.22, 1.6)
			CyberUiTheme.draw_outlined_string(self, f_ui, Vector2(cur_x + 2.0, 18.5), s_txt, HORIZONTAL_ALIGNMENT_CENTER, sw - 4.0, 11, Color(1.0, 0.92, 0.42), CyberUiTheme.COL_OUTLINE, 2)
			cur_x -= 6.0


# =========================================================================
# 3.8 右上角动感连击计数器 (大号霓虹数字 + 动态评级条 + 倒计时槽)
# =========================================================================
class ComboMeterWidget extends Control:
	var combo_count: int = 0
	var timer_ratio: float = 1.0

	func _draw() -> void:
		if combo_count <= 1:
			return
		var w := size.x
		var tier_txt := "NEON CHAIN"
		var accent := CyberUiTheme.COL_CYAN
		if combo_count >= 35:
			tier_txt = "CYBER GOD!!"
			accent = CyberUiTheme.COL_GOLD
		elif combo_count >= 20:
			tier_txt = "OVERDRIVE!"
			accent = CyberUiTheme.COL_PINK
		elif combo_count >= 10:
			tier_txt = "NEON RUSH"
			accent = CyberUiTheme.COL_PURPLE

		# 斜切背衬光带
		var bg_poly := CyberUiTheme.make_slanted_rect(Rect2(58.0, 6.0, w - 58.0, 56.0), 12.0)
		draw_colored_polygon(bg_poly, Color(0.028, 0.042, 0.105, 0.72))
		draw_line(Vector2(w - 4.0, 6.0), Vector2(w - 16.0, 62.0), accent, 3.0, true)

		var f_num := CyberUiTheme.get_num_font()
		var f_ui := CyberUiTheme.get_ui_font()
		CyberUiTheme.draw_outlined_string(self, f_num, Vector2(0.0, 42.0), "%d" % combo_count, HORIZONTAL_ALIGNMENT_RIGHT, w - 92.0, 38, Color(1.0, 0.94, 0.34), CyberUiTheme.COL_PINK, 6)
		CyberUiTheme.draw_outlined_string(self, f_ui, Vector2(w - 86.0, 27.0), "HITS", HORIZONTAL_ALIGNMENT_LEFT, 72.0, 14, Color.WHITE, CyberUiTheme.COL_OUTLINE, 3)
		CyberUiTheme.draw_outlined_string(self, f_num, Vector2(w - 86.0, 43.0), tier_txt, HORIZONTAL_ALIGNMENT_LEFT, 82.0, 11, accent.lightened(0.22), CyberUiTheme.COL_OUTLINE, 2)

		# 连击持续倒计时能量条
		var bar_w := 162.0
		var bx := w - 18.0 - bar_w
		CyberUiTheme.draw_slanted_bar(self, bx, 51.0, bar_w, 5.0, 3.0, 1.0, Color(0.10, 0.14, 0.24, 0.85))
		CyberUiTheme.draw_slanted_bar(self, bx, 51.0, bar_w, 5.0, 3.0, timer_ratio, accent)


# =========================================================================
# 4. 左下 24 刻度霓虹反应堆大招能量表 + 集成 [U] 立体键帽
# =========================================================================
class UltEnergyRing extends Control:
	var ratio: float = 0.50
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.5 - 6.0)
		var full := ratio >= 0.999
		var pulse := (0.5 + 0.5 * sin(_t * 8.5)) if full else 0.0

		if full:
			draw_circle(c, 56.0 + pulse * 6.5, Color(0.06, 0.95, 1.0, 0.16 + pulse * 0.16))
			draw_circle(c, 50.0 + pulse * 3.5, Color(1.0, 0.84, 0.24, 0.12 + pulse * 0.12))

		# 深色玻璃反应堆底盘
		draw_circle(c, 47.0, Color(0.030, 0.048, 0.115, 0.94))
		draw_circle(c, 34.0, Color(0.018, 0.030, 0.075, 0.88))

		# 24 段机械精密表盘外刻度
		for i in range(24):
			var ang := -PI * 0.5 + float(i) * (TAU / 24.0)
			var major := (i % 6 == 0)
			var r0 := 42.5 if major else 44.0
			var r1 := 46.5
			var lit := float(i) / 24.0 <= ratio
			var tick_col := (CyberUiTheme.COL_GOLD if full else CyberUiTheme.COL_CYAN) if lit else Color(0.30, 0.42, 0.60, 0.42)
			draw_line(c + Vector2.from_angle(ang) * r0, c + Vector2.from_angle(ang) * r1, tick_col, 1.8 if major else 1.1, true)

		# 外圈双色科技弧线 (满能量时旋转扫描!)
		var rot_off := (_t * 1.4) if full else 0.0
		draw_arc(c, 49.0, 0.35 + rot_off, PI * 1.50 + rot_off, 36, Color(0.06, 0.95, 1.0, 0.90), 2.0, true)
		draw_arc(c, 49.0, -PI * 0.42 + rot_off, 0.25 + rot_off, 20, Color(1.0, 0.22, 0.60, 0.88), 2.0, true)

		# 内圈能量槽与进度弧
		draw_arc(c, 38.0, 0.0, TAU, 44, Color(0.10, 0.15, 0.26, 0.88), 5.0, true)
		if ratio > 0.005:
			var arc_col := Color(0.08, 0.95, 1.0, 0.98) if not full else Color(1.0, 0.86, 0.28 + pulse * 0.35, 1.0)
			var end_ang := -PI * 0.5 + TAU * clampf(ratio, 0.0, 1.0)
			draw_arc(c, 38.0, -PI * 0.5, end_ang, 48, Color(arc_col.r, arc_col.g, arc_col.b, 0.26), 10.0, true)
			draw_arc(c, 38.0, -PI * 0.5, end_ang, 48, arc_col, 5.2, true)
			# 充能弧前端能量星点
			var tip_p := c + Vector2.from_angle(end_ang) * 38.0
			draw_circle(tip_p, 4.6, Color(arc_col.r, arc_col.g, arc_col.b, 0.48))
			draw_circle(tip_p, 2.5, Color.WHITE)

		# 中心数值 + 标签
		var f_num := CyberUiTheme.get_num_font()
		var pct_str := "MAX" if full else ("%d%%" % int(roundf(ratio * 100.0)))
		var pct_col := Color(1.0, 0.95, 0.36) if full else Color.WHITE
		CyberUiTheme.draw_outlined_string(self, f_num, Vector2(c.x - 34.0, c.y + 3.0), pct_str, HORIZONTAL_ALIGNMENT_CENTER, 68.0, 21 if not full else 19, pct_col, CyberUiTheme.COL_OUTLINE, 4)
		CyberUiTheme.draw_outlined_string(self, f_num, Vector2(c.x - 34.0, c.y + 18.0), "READY!" if full else "ULTIMATE", HORIZONTAL_ALIGNMENT_CENTER, 68.0, 9, CyberUiTheme.COL_GOLD if full else CyberUiTheme.COL_CYAN_SOFT, CyberUiTheme.COL_OUTLINE, 2)

		# 底部集成 [U] 立体键帽
		var key_accent := CyberUiTheme.COL_GOLD if full else CyberUiTheme.COL_CYAN
		CyberUiTheme.draw_keycap(self, Vector2(c.x, c.y + 49.0), Vector2(34.0, 19.0), "U", key_accent, true, 11)


# =========================================================================
# 5. 底部居中立体键帽提示坞 (高对比深蓝玻璃胶囊 + 3D 键帽)
# =========================================================================
class BottomKeycapDock extends Control:
	const HINTS := [
		{"k": "J", "kw": 22.0, "txt": "普攻", "col": Color(0.96, 0.98, 1.0)},
		{"k": "E", "kw": 22.0, "txt": "战技", "col": Color(1.0, 0.28, 0.64)},
		{"k": "SHIFT", "kw": 44.0, "txt": "闪避", "col": Color(0.08, 0.95, 1.0)},
		{"k": "TAB", "kw": 34.0, "txt": "换人", "col": Color(0.76, 0.42, 1.0)},
		{"k": "U", "kw": 22.0, "txt": "大招", "col": Color(1.0, 0.84, 0.24)},
	]

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var poly := CyberUiTheme.make_chamfer_rect(Rect2(0.0, 0.0, w, h), 8.0, 8.0, 4.0, 4.0)
		CyberUiTheme.draw_cyber_poly(self, poly, Color(0.025, 0.042, 0.105, 0.86), Color(0.08, 0.88, 1.0, 0.45), 0.12, 1.3)

		var f_body := CyberUiTheme.get_body_font()
		var total_w := 0.0
		for item in HINTS:
			total_w += float(item["kw"]) + 38.0
		total_w += float(HINTS.size() - 1) * 14.0

		var cur_x := (w - total_w) * 0.5
		var cy := h * 0.5
		for i in range(HINTS.size()):
			var item: Dictionary = HINTS[i]
			var kw := float(item["kw"])
			var col: Color = item["col"]
			CyberUiTheme.draw_keycap(self, Vector2(cur_x + kw * 0.5, cy - 0.5), Vector2(kw, 19.0), str(item["k"]), col, true, 10)
			CyberUiTheme.draw_outlined_string(self, f_body, Vector2(cur_x + kw + 5.0, cy + 4.5), str(item["txt"]), HORIZONTAL_ALIGNMENT_LEFT, 36.0, 12, CyberUiTheme.COL_TEXT_SEC, CyberUiTheme.COL_OUTLINE, 2)
			cur_x += kw + 38.0
			if i < HINTS.size() - 1:
				draw_line(Vector2(cur_x + 5.0, 8.0), Vector2(cur_x + 3.0, h - 8.0), Color(0.38, 0.55, 0.78, 0.35), 1.0, true)
				cur_x += 14.0


# =========================================================================
# 6. 右下斜切战术武器与双圆环技能终端 (武器能量条 + 冷却倒计时 + 立体键帽)
# =========================================================================
class WeaponHudDial extends Control:
	var char_id: String = "ryan"
	var ammo: int = 30
	var max_ammo: int = 30
	var reloading: bool = false
	var reload_progress: float = 1.0
	var overdrive_mode: String = ""
	var overdrive_charges: int = 0
	var overdrive_max_charges: int = 30
	var skill_cd_ratio: float = 0.0
	var skill_cd_sec: float = 0.0
	var emp_charges: int = 4
	var emp_max_charges: int = 4
	var emp_busy: bool = false
	var dash_cd_ratio: float = 0.0
	var dash_cd_sec: float = 0.0

	var _t: float = 0.0
	var _prev_skill_ready: bool = true
	var _prev_dash_ready: bool = true
	var _skill_flash: float = 0.0
	var _dash_flash: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		var s_ready := skill_cd_ratio <= 0.01
		var d_ready := dash_cd_ratio <= 0.01
		if s_ready and not _prev_skill_ready:
			_skill_flash = 1.0
		if d_ready and not _prev_dash_ready:
			_dash_flash = 1.0
		_prev_skill_ready = s_ready
		_prev_dash_ready = d_ready
		if _skill_flash > 0.0:
			_skill_flash = move_toward(_skill_flash, 0.0, 3.2 * delta)
		if _dash_flash > 0.0:
			_dash_flash = move_toward(_dash_flash, 0.0, 3.2 * delta)

	func _draw_bullet_icon(x: float, y: float, col: Color) -> void:
		var tip := PackedVector2Array([
			Vector2(x + 2.5, y),
			Vector2(x + 5.0, y + 6.0),
			Vector2(x, y + 6.0),
		])
		draw_colored_polygon(tip, col)
		draw_rect(Rect2(x, y + 6.5, 5.0, 10.0), col, true)
		draw_rect(Rect2(x, y + 17.5, 5.0, 2.2), col, true)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var sk := 13.0
		var poly := CyberUiTheme.make_slanted_rect(Rect2(0.0, 0.0, w, h), sk)
		var is_od := overdrive_charges > 0 and overdrive_mode != ""
		var cyan := CyberUiTheme.COL_CYAN
		var pink := CyberUiTheme.COL_PINK
		var gold := CyberUiTheme.COL_GOLD
		var frame_col := gold if is_od else cyan

		CyberUiTheme.draw_cyber_poly(self, poly, Color(0.036, 0.056, 0.130, 0.93), frame_col, 0.22, 1.8)
		CyberUiTheme.draw_scanlines(self, Rect2(14.0, 4.0, w - 28.0, h - 8.0), Color(0.35, 0.85, 1.0, 0.032), 4.0)

		# 左下与右上霓虹粉斜角护翼
		draw_polyline(PackedVector2Array([Vector2(3.5, h - 24.0), Vector2(0.0, h), Vector2(38.0, h)]), pink, 2.5, true)
		draw_polyline(PackedVector2Array([Vector2(w - 36.0, 0.0), Vector2(w, 0.0), Vector2(w - 3.5, 24.0)]), pink, 2.5, true)

		var f_ui := CyberUiTheme.get_ui_font()
		var f_num := CyberUiTheme.get_num_font()
		var bar_x := 22.0
		var bar_w := 174.0
		var bar_y := 76.0

		if is_od:
			var od_col := cyan
			var m_name := "电弧过载 · ARC"
			if char_id == "ryan":
				od_col = CyberUiTheme.COL_ORANGE if overdrive_mode == "F" else pink
				m_name = "烈焰斩魄 · FLM" if overdrive_mode == "F" else "裂空剑波 · BLD"
			else:
				od_col = cyan if overdrive_mode == "E" else (CyberUiTheme.COL_ORANGE if overdrive_mode == "R" else pink)
				m_name = "电弧过载 · ARC" if overdrive_mode == "E" else ("热熔火箭 · RKT" if overdrive_mode == "R" else "散射激光 · SPR")
			CyberUiTheme.draw_outlined_string(self, f_ui, Vector2(24.0, 27.0), "★ " + m_name, HORIZONTAL_ALIGNMENT_LEFT, 182.0, 14, gold, CyberUiTheme.COL_OUTLINE, 3)
			# 与场内掉落物共享同一套 5 模式八角全息徽章图标（R/S/E/B/F 对应 0..4 槽位）
			var od_badge_idx: int = 0
			match overdrive_mode:
				"R":
					od_badge_idx = 0
				"S":
					od_badge_idx = 1
				"E":
					od_badge_idx = 2
				"B":
					od_badge_idx = 3
				"F":
					od_badge_idx = 4
				_:
					od_badge_idx = 1
			draw_texture_rect_region(
				TEX_AMMO_PICKUPS,
				Rect2(19.0, 32.0, 36.0, 36.0),
				Rect2(float(od_badge_idx) * 128.0, 0.0, 128.0, 128.0),
				Color.WHITE
			)
			CyberUiTheme.draw_outlined_string(self, f_num, Vector2(58.0, 62.0), "%02d" % overdrive_charges, HORIZONTAL_ALIGNMENT_LEFT, 54.0, 24, Color.WHITE, CyberUiTheme.COL_OUTLINE, 4)
			var unit_lbl: String = ("发斩魄" if overdrive_mode == "F" else "发剑波") if char_id == "ryan" else ("次过载" if overdrive_mode == "E" else "发重火")
			CyberUiTheme.draw_outlined_string(self, f_ui, Vector2(96.0, 60.0), unit_lbl, HORIZONTAL_ALIGNMENT_LEFT, 90.0, 13, od_col.lightened(0.2), CyberUiTheme.COL_OUTLINE, 2)
			# 过载剩余能量进度条
			var od_ratio := clampf(float(overdrive_charges) / maxf(1.0, float(overdrive_max_charges)), 0.0, 1.0)
			CyberUiTheme.draw_slanted_bar(self, bar_x, bar_y, bar_w, 8.0, 3.0, 1.0, Color(0.16, 0.12, 0.04, 0.92))
			CyberUiTheme.draw_slanted_bar(self, bar_x, bar_y, bar_w, 8.0, 3.0, od_ratio, gold.lerp(od_col, 0.35))
			CyberUiTheme.draw_slanted_bar(self, bar_x + 1.0, bar_y + 1.0, bar_w, 2.5, 1.0, od_ratio, Color(1.0, 1.0, 0.9, 0.55))
		elif char_id == "ryan":
			CyberUiTheme.draw_outlined_string(self, f_ui, Vector2(24.0, 27.0), "高频等离子太刀", HORIZONTAL_ALIGNMENT_LEFT, 180.0, 14, pink.lightened(0.20), CyberUiTheme.COL_OUTLINE, 3)
			draw_line(Vector2(24.0, 62.0), Vector2(40.0, 42.0), cyan, 2.8, true)
			draw_line(Vector2(30.0, 62.0), Vector2(46.0, 42.0), pink, 2.4, true)
			CyberUiTheme.draw_outlined_string(self, f_num, Vector2(54.0, 61.0), "∞", HORIZONTAL_ALIGNMENT_LEFT, 28.0, 24, Color.WHITE, CyberUiTheme.COL_OUTLINE, 3)
			CyberUiTheme.draw_outlined_string(self, f_ui, Vector2(78.0, 60.0), "等离子三连斩", HORIZONTAL_ALIGNMENT_LEFT, 118.0, 14, CyberUiTheme.COL_TEXT_SEC, CyberUiTheme.COL_OUTLINE, 2)
			# 等离子刀锋共振槽
			var sheen := 0.5 + 0.5 * sin(_t * 4.0)
			CyberUiTheme.draw_slanted_bar(self, bar_x, bar_y, bar_w, 7.5, 3.0, 1.0, Color(0.14, 0.04, 0.12, 0.92))
			CyberUiTheme.draw_slanted_bar(self, bar_x, bar_y, bar_w, 7.5, 3.0, 1.0, pink.lerp(cyan, 0.25 + sheen * 0.20))
		else:
			CyberUiTheme.draw_outlined_string(self, f_ui, Vector2(24.0, 27.0), "高频脉冲战术步枪", HORIZONTAL_ALIGNMENT_LEFT, 180.0, 14, cyan, CyberUiTheme.COL_OUTLINE, 3)
			for b_i in range(3):
				_draw_bullet_icon(24.0 + float(b_i) * 7.5, 42.0, Color(0.95, 0.98, 1.0))
			var ammo_txt := "RELOADING..." if reloading else ("%02d / %02d" % [ammo, max_ammo])
			CyberUiTheme.draw_outlined_string(self, f_num, Vector2(54.0, 62.0), ammo_txt, HORIZONTAL_ALIGNMENT_LEFT, 142.0, 21 if not reloading else 16, gold if reloading else Color.WHITE, CyberUiTheme.COL_OUTLINE, 3)
			# 弹匣 / 换弹进度条
			var a_ratio := reload_progress if reloading else clampf(float(ammo) / maxf(1.0, float(max_ammo)), 0.0, 1.0)
			CyberUiTheme.draw_slanted_bar(self, bar_x, bar_y, bar_w, 8.0, 3.0, 1.0, Color(0.04, 0.10, 0.18, 0.94))
			CyberUiTheme.draw_slanted_bar(self, bar_x, bar_y, bar_w, 8.0, 3.0, a_ratio, gold if reloading else cyan)
			for s_i in range(1, 6):
				var lx := bar_x + bar_w * (float(s_i) / 6.0)
				draw_line(Vector2(lx + 3.0, bar_y), Vector2(lx, bar_y + 8.0), Color(0.02, 0.05, 0.11, 0.45), 1.2, true)

		# 中间斜切分隔线
		draw_line(Vector2(214.0, 14.0), Vector2(204.0, h - 14.0), Color(0.35, 0.56, 0.78, 0.46), 1.5, true)

		# 右侧圆环 1：[E] 专属战技 (含 4 颗装弹分段环 + 慢恢复倒计时弧 + x4 角标 + 立体键帽)
		var c_e := Vector2(252.0, 37.0)
		var e_ready := skill_cd_ratio <= 0.01 and (char_id == "ryan" or emp_charges > 0)
		var e_col := pink if e_ready else Color(0.42, 0.36, 0.50, 0.85)
		if _skill_flash > 0.01:
			draw_arc(c_e, 24.0 + (1.0 - _skill_flash) * 10.0, 0.0, TAU, 32, Color(pink.r, pink.g, pink.b, _skill_flash * 0.85), 2.5, true)
		draw_circle(c_e, 23.0, Color(0.06, 0.04, 0.12, 0.96))
		if char_id == "ryan":
			draw_arc(c_e, 23.0, 0.0, TAU, 32, Color(e_col.r, e_col.g, e_col.b, 0.32 if not e_ready else 0.94), 2.2, true)
			if not e_ready:
				draw_arc(c_e, 23.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - skill_cd_ratio), 32, pink, 3.0, true)
				CyberUiTheme.draw_outlined_string(self, f_num, Vector2(c_e.x - 18.0, c_e.y + 5.0), "%.1f" % skill_cd_sec, HORIZONTAL_ALIGNMENT_CENTER, 36.0, 13, Color(1.0, 0.88, 0.94), CyberUiTheme.COL_OUTLINE, 3)
			else:
				draw_arc(c_e + Vector2(-2.0, 2.0), 12.0, -2.3, 0.4, 20, pink.lightened(0.20), 2.6, true)
				draw_line(c_e + Vector2(-9.0, 8.0), c_e + Vector2(9.0, -9.0), Color.WHITE, 2.0, true)
				draw_circle(c_e + Vector2(8.0, -8.0), 2.5, cyan)
		else:
			# 星野 [E] EMP手雷：展示高清手雷图标 + 4段式余弹充能弧 + ×4角标，掷空后转入 8.5s 缓步回复弧
			var icon_tint := Color(1.0, 1.0, 1.0, 0.98) if e_ready else Color(0.65, 0.65, 0.78, 0.28)
			draw_texture_rect(TEX_EMP_ICON, Rect2(c_e - Vector2(15.0, 15.0), Vector2(30.0, 30.0)), false, icon_tint)
			if e_ready:
				# 4 段高能手雷装填弧：亮青/品红高亮显示当前剩余可连掷颗数
				var seg_step: float = TAU / float(maxi(1, emp_max_charges))
				var seg_arc: float = seg_step * 0.76
				var gap_half: float = (seg_step - seg_arc) * 0.5
				for seg_i in range(emp_max_charges):
					var a0: float = -PI * 0.5 + float(seg_i) * seg_step + gap_half
					var lit: bool = seg_i < emp_charges
					var s_col: Color = (cyan if (seg_i % 2 == 0) else pink) if lit else Color(0.24, 0.28, 0.40, 0.42)
					draw_arc(c_e, 23.0, a0, a0 + seg_arc, 14, s_col, 2.8 if lit else 1.8, true)
				if emp_busy:
					draw_arc(c_e, 26.5, _t * 6.0, _t * 6.0 + PI * 0.65, 18, Color(0.0, 0.96, 1.0, 0.85), 2.0, true)
				CyberUiTheme.draw_outlined_string(self, f_num, Vector2(c_e.x + 1.0, c_e.y - 10.0), "×%d" % emp_charges, HORIZONTAL_ALIGNMENT_RIGHT, 26.0, 11, Color(0.75, 0.99, 1.0), CyberUiTheme.COL_OUTLINE, 3)
			else:
				# 4颗掷空后进入较慢全额回复冷却，显示缓步回复弧与秒数
				draw_arc(c_e, 23.0, 0.0, TAU, 32, Color(0.32, 0.26, 0.42, 0.36), 2.2, true)
				draw_arc(c_e, 23.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - skill_cd_ratio), 32, pink, 3.0, true)
				if skill_cd_sec > 0.05:
					CyberUiTheme.draw_outlined_string(self, f_num, Vector2(c_e.x - 18.0, c_e.y + 5.0), "%.1f" % skill_cd_sec, HORIZONTAL_ALIGNMENT_CENTER, 36.0, 13, Color(1.0, 0.88, 0.94), CyberUiTheme.COL_OUTLINE, 3)
		CyberUiTheme.draw_keycap(self, Vector2(252.0, 72.0), Vector2(30.0, 18.0), "E", pink if e_ready else Color(0.45, 0.50, 0.62), e_ready, 10)
		draw_string(CyberUiTheme.get_body_font(), Vector2(226.0, 96.0), "裂地斩" if char_id == "ryan" else "EMP雷", HORIZONTAL_ALIGNMENT_CENTER, 52.0, 10, CyberUiTheme.COL_TEXT_MUTED)

		# 右侧圆环 2：[SHIFT] 战术闪避 (含倒计时弧 + 双折线冲刺图标 + 立体键帽)
		var c_d := Vector2(320.0, 37.0)
		var d_ready := dash_cd_ratio <= 0.01
		var d_col := cyan if d_ready else Color(0.32, 0.46, 0.58, 0.85)
		if _dash_flash > 0.01:
			draw_arc(c_d, 24.0 + (1.0 - _dash_flash) * 10.0, 0.0, TAU, 32, Color(cyan.r, cyan.g, cyan.b, _dash_flash * 0.85), 2.5, true)
		draw_circle(c_d, 23.0, Color(0.03, 0.08, 0.15, 0.96))
		draw_arc(c_d, 23.0, 0.0, TAU, 32, Color(d_col.r, d_col.g, d_col.b, 0.32 if not d_ready else 0.95), 2.2, true)
		draw_arc(c_d, 17.5, 0.0, TAU, 24, Color(d_col.r, d_col.g, d_col.b, 0.36), 1.2, true)
		if not d_ready:
			draw_arc(c_d, 23.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - dash_cd_ratio), 32, cyan, 3.0, true)
			CyberUiTheme.draw_outlined_string(self, f_num, Vector2(c_d.x - 18.0, c_d.y + 5.0), "%.1f" % dash_cd_sec, HORIZONTAL_ALIGNMENT_CENTER, 36.0, 13, Color(0.86, 0.98, 1.0), CyberUiTheme.COL_OUTLINE, 3)
		else:
			for k in range(2):
				var kx := c_d.x - 3.5 + float(k) * 7.0
				draw_polyline(PackedVector2Array([Vector2(kx - 3.2, c_d.y - 6.0), Vector2(kx + 2.8, c_d.y), Vector2(kx - 3.2, c_d.y + 6.0)]), d_col, 2.4, true)
		CyberUiTheme.draw_keycap(self, Vector2(320.0, 72.0), Vector2(48.0, 18.0), "SHIFT", cyan if d_ready else Color(0.45, 0.50, 0.62), d_ready, 10)
		draw_string(CyberUiTheme.get_body_font(), Vector2(294.0, 96.0), "战术闪避", HORIZONTAL_ALIGNMENT_CENTER, 52.0, 10, CyberUiTheme.COL_TEXT_MUTED)


# =========================================================================
# 7. 关底巨型 Boss 装甲状态栏 (斜切重装框 + 延时掉血尾迹 + 体势破防警示)
# =========================================================================
class BossStatusHudBar extends Control:
	# 魂系多段循环色板：红 → 橙 → 黄 → 绿 → 青 → 蓝 → 紫 → 品红；最后一段固定紫红决战色。
	const BAR_CYCLE_COLORS := [
		Color(1.00, 0.22, 0.36),
		Color(1.00, 0.54, 0.14),
		Color(1.00, 0.86, 0.18),
		Color(0.22, 0.94, 0.48),
		Color(0.14, 0.92, 0.98),
		Color(0.28, 0.52, 1.00),
		Color(0.68, 0.32, 1.00),
		Color(1.00, 0.26, 0.80),
	]
	const FINAL_BAR_COLOR := Color(0.96, 0.12, 0.56)

	var boss_name: String = ""
	var total_bars: int = 1
	var cur_bar: int = 1
	var cur_bar_ratio: float = 1.0
	var cur_lag_ratio: float = 1.0
	var stance_ratio: float = 1.0
	var is_broken: bool = false
	var shatter_flash: float = 0.0
	var mechanic_text: String = ""
	var mechanic_color: Color = Color(0.2, 0.95, 1.0)
	var mechanic_ratio: float = -1.0
	var _t: float = 0.0

	func get_segment_color(rem_idx: int) -> Color:
		if rem_idx <= 1:
			return FINAL_BAR_COLOR
		return BAR_CYCLE_COLORS[posmod(total_bars - rem_idx, BAR_CYCLE_COLORS.size())]

	func update_multi_bar(bname: String, bars: int, c_bar: int, seg_ratio: float, s_ratio: float, broken: bool, reset_lag: bool) -> void:
		var prev_bar := cur_bar
		boss_name = bname
		total_bars = maxi(1, bars)
		cur_bar = c_bar
		cur_bar_ratio = clampf(seg_ratio, 0.0, 1.0)
		stance_ratio = s_ratio
		is_broken = broken
		if reset_lag or prev_bar < c_bar:
			cur_lag_ratio = cur_bar_ratio
		elif prev_bar > c_bar:
			cur_lag_ratio = 1.0

	func trigger_shatter_flash() -> void:
		shatter_flash = 1.0
		cur_lag_ratio = 1.0
		queue_redraw()

	func _process(delta: float) -> void:
		if visible:
			_t += delta
			cur_lag_ratio = move_toward(cur_lag_ratio, cur_bar_ratio, 0.55 * delta)
			if shatter_flash > 0.0:
				shatter_flash = move_toward(shatter_flash, 0.0, 2.4 * delta)
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var poly := CyberUiTheme.make_chamfer_rect(Rect2(0.0, 0.0, w, h), 14.0, 14.0, 8.0, 8.0)
		var border_col := Color(1.0, 0.94, 0.72) if shatter_flash > 0.25 else (CyberUiTheme.COL_GOLD if is_broken else CyberUiTheme.COL_PINK)
		CyberUiTheme.draw_cyber_poly(self, poly, Color(0.028, 0.040, 0.106, 0.94), border_col, 0.26 + shatter_flash * 0.45, 2.2 + shatter_flash * 1.6)
		CyberUiTheme.draw_scanlines(self, Rect2(10.0, 4.0, w - 20.0, h - 8.0), Color(1.0, 0.25, 0.58, 0.03), 4.0)

		CyberUiTheme.draw_hazard_stripes(self, 16.0, 8.0, 3, 4.0, 4.0, 13.0, 4.0, border_col)
		CyberUiTheme.draw_hazard_stripes(self, w - 16.0, 8.0, 3, 4.0, 4.0, 13.0, 4.0, border_col, true)

		var f_ui := CyberUiTheme.get_ui_font()
		var f_num := CyberUiTheme.get_num_font()
		var show_name := boss_name.split(" // ")[0] if total_bars > 1 else boss_name
		var name_max_w := 240.0 if total_bars > 1 else (w - 160.0)
		CyberUiTheme.draw_outlined_string(self, f_ui, Vector2(52.0, 20.0), "⚠ " + show_name, HORIZONTAL_ALIGNMENT_LEFT, name_max_w, 13 if total_bars > 1 else 14, Color(1.0, 0.94, 0.98), CyberUiTheme.COL_OUTLINE, 3)

		if total_bars > 1:
			var gap := 2.0 if total_bars >= 12 else 3.0
			var pip_w := clampf((148.0 - gap * float(total_bars - 1)) / float(total_bars), 6.0, 10.0)
			var pip_h := 10.0
			var px := 296.0
			var py := 10.0
			for i in range(total_bars):
				var rem_i := total_bars - i
				var p_col := get_segment_color(rem_i)
				var rx := px + float(i) * (pip_w + gap)
				if rem_i <= cur_bar:
					draw_rect(Rect2(rx, py, pip_w, pip_h), p_col, true)
					draw_rect(Rect2(rx, py, pip_w, pip_h), Color(1.0, 1.0, 1.0, 0.72), false, 1.0)
				else:
					draw_rect(Rect2(rx, py, pip_w, pip_h), Color(0.08, 0.06, 0.14, 0.85), true)
					draw_rect(Rect2(rx, py, pip_w, pip_h), Color(p_col.r, p_col.g, p_col.b, 0.25), false, 1.0)
			var readout := "×%d  %d%%" % [maxi(0, cur_bar), int(ceilf(cur_bar_ratio * 100.0))]
			CyberUiTheme.draw_outlined_string(self, f_num, Vector2(w - 146.0, 20.0), readout, HORIZONTAL_ALIGNMENT_RIGHT, 94.0, 13, CyberUiTheme.COL_PINK_SOFT, CyberUiTheme.COL_OUTLINE, 3)
		else:
			CyberUiTheme.draw_outlined_string(self, f_num, Vector2(w - 120.0, 20.0), "%d%%" % int(ceilf(cur_bar_ratio * 100.0)), HORIZONTAL_ALIGNMENT_RIGHT, 68.0, 14, CyberUiTheme.COL_PINK_SOFT, CyberUiTheme.COL_OUTLINE, 3)

		var bx := 22.0
		var bw := w - 44.0
		var under_col := get_segment_color(cur_bar - 1).darkened(0.32) if cur_bar > 1 else Color(0.14, 0.03, 0.09, 0.96)
		var fg_col := get_segment_color(maxi(1, cur_bar))
		CyberUiTheme.draw_slanted_bar(self, bx, 26.0, bw, 15.0, 5.0, 1.0, under_col)
		CyberUiTheme.draw_slanted_bar(self, bx, 26.0, bw, 15.0, 5.0, maxf(cur_bar_ratio, cur_lag_ratio), Color(1.0, 0.92, 0.96, 0.85))
		CyberUiTheme.draw_slanted_bar(self, bx, 26.0, bw, 15.0, 5.0, cur_bar_ratio, fg_col)
		for s in range(1, 4):
			var sx := bx + bw * (float(s) / 4.0)
			draw_line(Vector2(sx + 5.0, 26.0), Vector2(sx, 41.0), Color(0.05, 0.02, 0.08, 0.55), 1.6, true)
		if shatter_flash > 0.01:
			CyberUiTheme.draw_slanted_bar(self, bx, 26.0, bw, 15.0, 5.0, 1.0, Color(1.0, 0.98, 0.85, shatter_flash * 0.72))
			for k in range(5):
				var fx := bx + bw * (0.14 + float(k) * 0.18)
				draw_line(Vector2(fx - 12.0, 22.0), Vector2(fx + 10.0, 45.0), Color(1.0, 1.0, 0.92, shatter_flash * 0.92), 2.2)

		var sy := 45.0
		if is_broken:
			var bp := 0.65 + 0.35 * sin(_t * 14.0)
			CyberUiTheme.draw_slanted_bar(self, bx - 2.0, sy, bw, 13.0, 4.0, 1.0, Color(1.0, 0.78, 0.12, 0.25 + bp * 0.25))
			CyberUiTheme.draw_outlined_string(self, f_ui, Vector2(bx, sy + 11.0), "★★ STANCE BROKEN // 核心瘫痪 · 全攻击必暴击 ★★", HORIZONTAL_ALIGNMENT_CENTER, bw, 12, Color(1.0, 0.96, 0.35, bp), CyberUiTheme.COL_OUTLINE, 3)
		else:
			CyberUiTheme.draw_slanted_bar(self, bx - 2.0, sy, bw, 9.5, 3.5, 1.0, Color(0.14, 0.10, 0.03, 0.95))
			CyberUiTheme.draw_slanted_bar(self, bx - 2.0, sy, bw, 9.5, 3.5, stance_ratio, CyberUiTheme.COL_GOLD)
			CyberUiTheme.draw_outlined_string(self, f_num, Vector2(bx + 6.0, sy + 8.0), "STANCE", HORIZONTAL_ALIGNMENT_LEFT, 70.0, 9, Color(0.12, 0.08, 0.02), Color(1.0, 0.92, 0.45, 0.7), 1)


# =========================================================================
# 通用切角赛博弹窗外框 (用于暂停终端等)
# =========================================================================
class CyberModalShell extends Control:
	var accent_primary: Color = CyberUiTheme.COL_CYAN
	var accent_secondary: Color = CyberUiTheme.COL_PINK

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var poly := CyberUiTheme.make_chamfer_rect(Rect2(0.0, 0.0, w, h), 20.0, 12.0, 20.0, 12.0)
		CyberUiTheme.draw_cyber_poly(self, poly, Color(0.032, 0.048, 0.118, 0.96), accent_primary, 0.26, 2.2)
		CyberUiTheme.draw_scanlines(self, Rect2(8.0, 8.0, w - 16.0, h - 16.0), Color(0.35, 0.85, 1.0, 0.03), 4.0)
		CyberUiTheme.draw_hazard_stripes(self, 26.0, 14.0, 4, 5.0, 5.0, 10.0, 4.0, accent_secondary)
		CyberUiTheme.draw_hazard_stripes(self, w - 26.0, 14.0, 4, 5.0, 5.0, 10.0, 4.0, accent_secondary, true)
		CyberUiTheme.draw_corner_brackets(self, Rect2(10.0, 10.0, w - 20.0, h - 20.0), 16.0, Color(accent_primary.r, accent_primary.g, accent_primary.b, 0.55), 1.6)


# =========================================================================
# 结算大屏装甲外框 & 全息评级徽章
# =========================================================================
class SettlementBoardFrame extends Control:
	var accent_primary: Color = CyberUiTheme.COL_CYAN

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var poly := CyberUiTheme.make_chamfer_rect(Rect2(0.0, 0.0, w, h), 22.0, 12.0, 22.0, 12.0)
		CyberUiTheme.draw_cyber_poly(self, poly, Color(0.032, 0.050, 0.122, 0.96), accent_primary, 0.28, 2.4)
		CyberUiTheme.draw_scanlines(self, Rect2(10.0, 10.0, w - 20.0, h - 20.0), Color(0.4, 0.88, 1.0, 0.028), 4.0)
		# 顶部斜切发光分割线
		draw_line(Vector2(36.0, 84.0), Vector2(w - 36.0, 84.0), Color(accent_primary.r, accent_primary.g, accent_primary.b, 0.45), 2.0)
		draw_rect(Rect2(36.0, 82.0, 136.0, 4.0), CyberUiTheme.COL_PINK, true)
		CyberUiTheme.draw_hazard_stripes(self, w - 38.0, 24.0, 5, 5.5, 5.5, 14.0, 5.0, CyberUiTheme.COL_PINK, true)


class RankMedallionWidget extends Control:
	var rank_letter: String = "S"
	var accent: Color = CyberUiTheme.COL_GOLD
	var subtitle: String = "TACTICAL RANK"
	var _t: float = 0.0

	func set_rank(r: String, victory: bool) -> void:
		rank_letter = r
		if not victory:
			accent = CyberUiTheme.COL_PINK
			subtitle = "EXTRACTION RANK"
		elif r == "S":
			accent = CyberUiTheme.COL_GOLD
			subtitle = "LEGENDARY ACE"
		elif r == "A":
			accent = CyberUiTheme.COL_CYAN
			subtitle = "ELITE BREAKER"
		else:
			accent = CyberUiTheme.COL_PURPLE
			subtitle = "FIELD OPERATIVE"
		queue_redraw()

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			_t += delta
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var c := Vector2(w * 0.5, h * 0.48)

		# 卡片深蓝容器
		var card_poly := CyberUiTheme.make_chamfer_rect(Rect2(0.0, 0.0, w, h), 14.0, 14.0, 14.0, 14.0)
		CyberUiTheme.draw_cyber_poly(self, card_poly, Color(0.026, 0.042, 0.102, 0.92), Color(accent.r, accent.g, accent.b, 0.55), 0.16, 1.6)

		# 旋转外环光圈与六边形底座
		var pulse := 0.85 + 0.15 * sin(_t * 4.5)
		draw_circle(c, 84.0 * pulse, Color(accent.r, accent.g, accent.b, 0.12))
		var hex := PackedVector2Array()
		for i in range(6):
			var a := float(i) * (TAU / 6.0) - PI / 6.0
			hex.append(c + Vector2.from_angle(a) * 82.0)
		CyberUiTheme.draw_cyber_poly(self, hex, Color(accent.r * 0.16, accent.g * 0.14, accent.b * 0.22, 0.85), accent, 0.34, 2.5)
		draw_arc(c, 96.0, _t * 0.8, _t * 0.8 + PI * 0.65, 24, Color(accent.r, accent.g, accent.b, 0.72), 2.4, true)
		draw_arc(c, 96.0, _t * 0.8 + PI, _t * 0.8 + PI * 1.65, 24, Color(CyberUiTheme.COL_CYAN.r, CyberUiTheme.COL_CYAN.g, CyberUiTheme.COL_CYAN.b, 0.65), 2.4, true)

		var f_disp := CyberUiTheme.get_display_font()
		var f_num := CyberUiTheme.get_num_font()
		CyberUiTheme.draw_outlined_string(self, f_disp, Vector2(0.0, c.y + 40.0), rank_letter, HORIZONTAL_ALIGNMENT_CENTER, w, 124, accent.lightened(0.14), CyberUiTheme.COL_OUTLINE, 12)
		CyberUiTheme.draw_outlined_string(self, f_num, Vector2(0.0, h - 22.0), subtitle, HORIZONTAL_ALIGNMENT_CENTER, w, 13, accent.lightened(0.25), CyberUiTheme.COL_OUTLINE, 3)


# =========================================================================
# 受击与低血量全屏边缘警报层 (自适应视口尺寸)
# =========================================================================
class HurtAndStaticOverlay extends Control:
	var hit_alpha: float = 0.0
	var low_hp: bool = false
	var _t: float = 0.0

	func trigger_hit_flash() -> void:
		hit_alpha = 0.72

	func _process(delta: float) -> void:
		_t += delta
		if hit_alpha > 0.0:
			hit_alpha = move_toward(hit_alpha, 0.0, 2.2 * delta)
		if hit_alpha > 0.0 or low_hp:
			queue_redraw()

	func _draw() -> void:
		var pulse := (0.28 + 0.18 * sin(_t * 9.0)) if low_hp else 0.0
		var a := maxf(hit_alpha, pulse)
		if a <= 0.005:
			return
		var vw := size.x
		var vh := size.y
		var col := Color(1.0, 0.10, 0.46, a * 0.48)
		draw_rect(Rect2(0.0, 0.0, vw, 26.0), col)
		draw_rect(Rect2(0.0, vh - 26.0, vw, 26.0), col)
		draw_rect(Rect2(0.0, 26.0, 30.0, vh - 52.0), col)
		draw_rect(Rect2(vw - 30.0, 26.0, 30.0, vh - 52.0), col)

		if low_hp:
			for i in range(32):
				var sy := fmod(float(i * 97) + _t * 530.0, maxf(10.0, vh))
				var on_left := (i % 2 == 0)
				var sx := randf_range(0.0, 74.0) if on_left else randf_range(vw - 74.0, vw)
				var sw := randf_range(16.0, 58.0)
				draw_rect(Rect2(sx, sy, sw, 2.0), Color(0.85, 0.96, 1.0, randf_range(0.18, 0.55)))
