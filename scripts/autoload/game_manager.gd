extends Node
## 全局游戏状态、输入映射初始化、顿帧(Hit-Stop)、震屏与关卡信号调度中心

signal character_switched(char_id: String)
signal hp_changed(current_hp: float, max_hp: float, shield: float, max_shield: float)
signal energy_changed(current_energy: float, max_energy: float)
signal overdrive_changed(mode: String, charges: int, max_charges: int)
signal combo_updated(combo_count: int)
signal shake_requested(intensity: float, duration: float)
signal enemy_killed(is_elite: bool)
signal go_prompt_requested(hint_text: String)
signal boss_status_updated(visible_flag: bool, boss_name: String, hp: int, max_hp: int, stance: float, max_stance: float, is_broken: bool)
signal boss_mechanic_updated(tag_text: String, tag_color: Color, gauge_ratio: float)
signal boss_bar_shattered(remaining_bars: int, total_bars: int)
signal stage_cleared(stats: Dictionary)

var selected_char: String = "hoshino" # 默认选中星野 HOSHINO，与首次进入角色选择界面原画一致
var current_stage_id: String = "S01"
var boss_direct_mode: bool = false # 从主菜单“领主直通”进入时跳过前哨杂兵直达 Boss 战区!
var carry_ult_energy: float = -1.0 # 下一关继承大招能量（-1 表示开新局按初始值）
var active_boss_bars: int = 1
var active_boss_bar_hp: int = 0
var current_combo: int = 0
var max_combo: int = 0
var combo_timer: float = 0.0
const COMBO_TIMEOUT: float = 3.5

var kill_count: int = 0
var rescued_count: int = 0
var chips_earned_this_run: int = 0
var stage_time: float = 0.0
var in_combat_stage: bool = false
var is_ult_active: bool = false
var force_mobile_touch: bool = false

func is_touch_mobile_mode() -> bool:
	return force_mobile_touch or OS.has_feature("web") or OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()

var _hitstop_end_usec: int = 0
var _in_hitstop: bool = false
var _pause_reasons: Dictionary = {} # 暂停原因集合：任一原因存在即暂停，各主人只开关自己的原因

func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input_map()

func _process(delta: float) -> void:
	if _in_hitstop and Time.get_ticks_usec() >= _hitstop_end_usec:
		_in_hitstop = false
		Engine.time_scale = 1.0 # 暂停中到期也必须恢复，否则恢复暂停后永久慢动作

	if get_tree().paused:
		return

	if in_combat_stage:
		stage_time += delta
		if current_combo > 0:
			combo_timer -= delta
			if combo_timer <= 0.0:
				current_combo = 0
				combo_updated.emit(0)

## 暂停所有权收口：暂停菜单/结算/Boss登场卡各自登记原因，互不解冻。
func set_pause_reason(reason: String, on: bool) -> void:
	if on:
		_pause_reasons[reason] = true
	else:
		_pause_reasons.erase(reason)
	get_tree().paused = not _pause_reasons.is_empty()

func clear_pause_reasons() -> void:
	_pause_reasons.clear()
	get_tree().paused = false

func reset_stage_stats() -> void:
	current_combo = 0
	max_combo = 0
	combo_timer = 0.0
	kill_count = 0
	rescued_count = 0
	chips_earned_this_run = 0
	stage_time = 0.0
	is_ult_active = false
	active_boss_bars = 1
	active_boss_bar_hp = 0
	_in_hitstop = false
	Engine.time_scale = 1.0
	clear_pause_reasons()
	SaveManager.reset_run_chips()

func award_run_chips(amount: int) -> void:
	chips_earned_this_run += amount
	SaveManager.add_chips(amount)

func register_hit(add_combo: int = 1) -> void:
	current_combo += add_combo
	if current_combo > max_combo:
		max_combo = current_combo
	combo_timer = COMBO_TIMEOUT
	combo_updated.emit(current_combo)

func register_kill(is_elite: bool = false) -> void:
	kill_count += 1
	award_run_chips(16 if is_elite else 5)
	enemy_killed.emit(is_elite)

func trigger_hitstop(duration_sec: float, time_scale_val: float = 0.04) -> void:
	if is_ult_active or get_tree().paused:
		return
	var target_end := Time.get_ticks_usec() + int(duration_sec * 1_000_000.0)
	if target_end > _hitstop_end_usec:
		_hitstop_end_usec = target_end
	_in_hitstop = true
	# 重叠命中共享真实时间截止点；新的较轻反馈不得把已有慢动作提前恢复。
	Engine.time_scale = minf(Engine.time_scale, clampf(time_scale_val, 0.0, 1.0))

func request_shake(intensity: float, duration: float = 0.15) -> void:
	shake_requested.emit(intensity, duration)

func _setup_input_map() -> void:
	_bind_keys("move_left", [KEY_A, KEY_LEFT])
	_bind_keys("move_right", [KEY_D, KEY_RIGHT])
	_bind_keys("move_up", [KEY_W, KEY_UP])
	_bind_keys("move_down", [KEY_S, KEY_DOWN])
	_bind_keys("jump", [KEY_SPACE, KEY_W, KEY_K])
	_bind_keys("attack", [KEY_J, KEY_Z])
	if not is_touch_mobile_mode():
		_bind_mouse("attack", MOUSE_BUTTON_LEFT)
	_bind_keys("skill", [KEY_E, KEY_F, KEY_I])
	_bind_keys("dash", [KEY_L, KEY_SHIFT, KEY_X])
	if not is_touch_mobile_mode():
		_bind_mouse("dash", MOUSE_BUTTON_RIGHT)
	_bind_keys("ultimate", [KEY_U, KEY_Q, KEY_R])
	_bind_keys("switch_char", [KEY_TAB, KEY_C])
	_bind_keys("pause_menu", [KEY_ESCAPE])
	_bind_keys("toggle_bgm", [KEY_M])

func _bind_keys(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		if not InputMap.action_has_event(action, ev):
			InputMap.action_add_event(action, ev)

func _bind_mouse(action: String, button_idx: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button_idx
	if not InputMap.action_has_event(action, ev):
		InputMap.action_add_event(action, ev)
