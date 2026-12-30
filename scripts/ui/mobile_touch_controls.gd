extends Control
class_name MobileTouchControls
## 手机端多点触控虚拟手柄 HUD（仅 GameManager.is_touch_mobile_mode() 时显示）
## - 左半屏浮动摇杆区：水平拖拽控制 move_left / move_right
## - 右半屏街机技能簇：攻击 / 跳跃 / 闪避 / 战技 / 大招 / 换人，支持多指同时操作
## - 暂停或结算时自动隐藏并释放所有虚拟按键，杜绝卡键

const JOY_BASE_POS := Vector2(152.0, 588.0)
const JOY_ZONE := Rect2(0.0, 250.0, 460.0, 470.0)
const JOY_RADIUS := 78.0
const JOY_KNOB_MAX := 50.0
const JOY_DEADZONE := 14.0

const BUTTONS := [
	{"id": "attack", "label": "攻", "sub": "ATK", "pos": Vector2(1154.0, 602.0), "r": 48.0, "col": Color(1.0, 0.24, 0.56)},
	{"id": "jump", "label": "跳", "sub": "JMP", "pos": Vector2(1030.0, 626.0), "r": 37.0, "col": Color(0.12, 0.88, 1.0)},
	{"id": "dash", "label": "闪", "sub": "DSH", "pos": Vector2(1046.0, 512.0), "r": 36.0, "col": Color(0.28, 0.96, 0.72)},
	{"id": "skill", "label": "技", "sub": "SKL", "pos": Vector2(1156.0, 480.0), "r": 37.0, "col": Color(1.0, 0.68, 0.18)},
	{"id": "ultimate", "label": "大", "sub": "ULT", "pos": Vector2(942.0, 562.0), "r": 37.0, "col": Color(0.84, 0.34, 1.0)},
	{"id": "switch_char", "label": "换", "sub": "TAG", "pos": Vector2(1162.0, 386.0), "r": 30.0, "col": Color(0.42, 0.86, 1.0)},
]

var player_ref: PlayerController = null
var suppress_overlay: bool = false

var _joy_finger: int = -1
var _joy_origin: Vector2 = JOY_BASE_POS
var _joy_knob: Vector2 = Vector2.ZERO
var _joy_dir: int = 0 # -1 left, 0 none, +1 right

var _btn_fingers: Dictionary = {} # finger_idx -> action_id
var _pressed_counts: Dictionary = {} # action_id -> count
var _mouse_captured_kind: String = "" # "", "joy", or action_id
var _t: float = 0.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = GameManager.is_touch_mobile_mode()

func _exit_tree() -> void:
	release_all()

func release_all() -> void:
	_joy_finger = -1
	_joy_origin = JOY_BASE_POS
	_joy_knob = Vector2.ZERO
	_set_joy_dir(0)
	for act in _pressed_counts.keys():
		if int(_pressed_counts[act]) > 0:
			Input.action_release(str(act))
	_btn_fingers.clear()
	_pressed_counts.clear()
	_mouse_captured_kind = ""
	queue_redraw()

func _is_gameplay_active() -> bool:
	return GameManager.is_touch_mobile_mode() and not suppress_overlay and not get_tree().paused

func _process(delta: float) -> void:
	_t += delta
	var should_show := _is_gameplay_active()
	if visible != should_show:
		visible = should_show
		if not should_show:
			release_all()
	if visible:
		queue_redraw()

func _to_local_pt(screen_pos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * screen_pos

func _hit_button(pt: Vector2) -> String:
	for b in BUTTONS:
		var r: float = float(b["r"]) + 10.0
		if pt.distance_to(b["pos"] as Vector2) <= r:
			return str(b["id"])
	return ""

func _set_joy_dir(new_dir: int) -> void:
	if _joy_dir == new_dir:
		return
	if _joy_dir == -1:
		Input.action_release("move_left")
	elif _joy_dir == 1:
		Input.action_release("move_right")
	_joy_dir = new_dir
	if _joy_dir == -1:
		Input.action_press("move_left")
	elif _joy_dir == 1:
		Input.action_press("move_right")

func _press_action(act: String) -> void:
	var c := int(_pressed_counts.get(act, 0))
	_pressed_counts[act] = c + 1
	if c == 0:
		Input.action_press(act)

func _release_action(act: String) -> void:
	var c := maxi(0, int(_pressed_counts.get(act, 0)) - 1)
	_pressed_counts[act] = c
	if c == 0:
		Input.action_release(act)

func _update_joy(pt: Vector2) -> void:
	var dv := pt - _joy_origin
	if dv.length() > JOY_KNOB_MAX:
		dv = dv.normalized() * JOY_KNOB_MAX
	_joy_knob = dv
	if dv.x < -JOY_DEADZONE:
		_set_joy_dir(-1)
	elif dv.x > JOY_DEADZONE:
		_set_joy_dir(1)
	else:
		_set_joy_dir(0)

func simulate_touch_action(act: String, pressed: bool) -> void:
	if act == "move_left":
		_set_joy_dir(-1 if pressed else 0)
	elif act == "move_right":
		_set_joy_dir(1 if pressed else 0)
	elif pressed:
		_press_action(act)
	else:
		_release_action(act)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not _is_gameplay_active():
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		var pt := _to_local_pt(st.position)
		if st.pressed:
			var bid := _hit_button(pt)
			if bid != "":
				_btn_fingers[st.index] = bid
				_press_action(bid)
				queue_redraw()
				return
			if _joy_finger == -1 and JOY_ZONE.has_point(pt):
				_joy_finger = st.index
				_joy_origin = Vector2(clampf(pt.x, 96.0, 260.0), clampf(pt.y, 480.0, 628.0))
				_update_joy(pt)
				queue_redraw()
		else:
			if st.index == _joy_finger:
				_joy_finger = -1
				_joy_origin = JOY_BASE_POS
				_joy_knob = Vector2.ZERO
				_set_joy_dir(0)
				queue_redraw()
			elif _btn_fingers.has(st.index):
				var rel_id := str(_btn_fingers[st.index])
				_btn_fingers.erase(st.index)
				_release_action(rel_id)
				queue_redraw()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		var pt := _to_local_pt(sd.position)
		if sd.index == _joy_finger:
			_update_joy(pt)
			queue_redraw()
		elif _btn_fingers.has(sd.index):
			var cur_id := str(_btn_fingers[sd.index])
			var new_id := _hit_button(pt)
			if new_id != "" and new_id != cur_id:
				_btn_fingers[sd.index] = new_id
				_release_action(cur_id)
				_press_action(new_id)
				queue_redraw()
	# 无多点触控环境（如 PC 预览器点击 H5 按钮）下兼容单指鼠标
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		var pt := _to_local_pt(mb.position)
		if mb.pressed:
			if get_viewport().gui_get_hovered_control() != null:
				return
			var bid := _hit_button(pt)
			if bid != "":
				_mouse_captured_kind = bid
				_press_action(bid)
				queue_redraw()
			elif JOY_ZONE.has_point(pt):
				_mouse_captured_kind = "joy"
				_joy_origin = Vector2(clampf(pt.x, 96.0, 260.0), clampf(pt.y, 480.0, 628.0))
				_update_joy(pt)
				queue_redraw()
		elif _mouse_captured_kind != "":
			if _mouse_captured_kind == "joy":
				_joy_origin = JOY_BASE_POS
				_joy_knob = Vector2.ZERO
				_set_joy_dir(0)
			else:
				_release_action(_mouse_captured_kind)
			_mouse_captured_kind = ""
			queue_redraw()
	elif event is InputEventMouseMotion and _mouse_captured_kind == "joy":
		_update_joy(_to_local_pt((event as InputEventMouseMotion).position))
		queue_redraw()

func _draw() -> void:
	if not visible:
		return
	var ui_font := CyberUiTheme.get_ui_font()
	var num_font := CyberUiTheme.get_num_font()

	# 左侧虚拟摇杆
	var joy_active := _joy_finger != -1 or _mouse_captured_kind == "joy"
	var base_a := 0.38 if joy_active else 0.20
	draw_circle(_joy_origin, JOY_RADIUS, Color(0.03, 0.05, 0.14, base_a))
	draw_arc(_joy_origin, JOY_RADIUS, 0.0, TAU, 40, Color(0.10, 0.90, 1.0, 0.72 if joy_active else 0.42), 2.5)
	draw_arc(_joy_origin, JOY_RADIUS - 12.0, 0.0, TAU, 32, Color(0.10, 0.90, 1.0, 0.22), 1.4)
	# 左右方向箭头指示
	var l_col := Color(0.20, 0.98, 1.0, 0.95) if _joy_dir == -1 else Color(0.65, 0.85, 1.0, 0.42)
	var r_col := Color(0.20, 0.98, 1.0, 0.95) if _joy_dir == 1 else Color(0.65, 0.85, 1.0, 0.42)
	draw_colored_polygon(PackedVector2Array([_joy_origin + Vector2(-62, 0), _joy_origin + Vector2(-46, -12), _joy_origin + Vector2(-46, 12)]), l_col)
	draw_colored_polygon(PackedVector2Array([_joy_origin + Vector2(62, 0), _joy_origin + Vector2(46, -12), _joy_origin + Vector2(46, 12)]), r_col)
	var knob_pos := _joy_origin + _joy_knob
	draw_circle(knob_pos, 29.0, Color(0.10, 0.90, 1.0, 0.34 if joy_active else 0.22))
	draw_arc(knob_pos, 29.0, 0.0, TAU, 28, Color(0.86, 0.98, 1.0, 0.88), 2.4)

	# 右侧技能按钮簇
	var ult_ready := false
	var dash_cd := 0.0
	var skill_cd := 0.0
	var dash_ratio := 0.0
	var skill_ratio := 0.0
	if is_instance_valid(player_ref):
		ult_ready = player_ref.energy >= player_ref.max_energy
		var max_dash := 0.48 if player_ref.char_id == "hoshino" else 0.62
		dash_cd = maxf(0.0, player_ref.dash_cooldown)
		dash_ratio = clampf(dash_cd / max_dash, 0.0, 1.0)
		skill_cd = maxf(0.0, player_ref.skill_cooldown)
		skill_ratio = clampf(skill_cd / maxf(0.1, player_ref.skill_max_cd), 0.0, 1.0)

	for b in BUTTONS:
		var bid := str(b["id"])
		var pos: Vector2 = b["pos"]
		var r: float = float(b["r"])
		var col: Color = b["col"]
		var is_down := int(_pressed_counts.get(bid, 0)) > 0
		var fill_a := 0.48 if is_down else 0.24
		var bd_a := 0.98 if is_down else 0.72
		if bid == "ultimate" and ult_ready:
			var pulse := 0.5 + 0.5 * sin(_t * 8.0)
			draw_circle(pos, r + 6.0 + pulse * 4.0, Color(col.r, col.g, col.b, 0.16 + 0.14 * pulse))
			fill_a = 0.56 if is_down else (0.34 + 0.12 * pulse)
			bd_a = 1.0
		draw_circle(pos, r, Color(0.03, 0.04, 0.12, 0.62))
		draw_circle(pos, r - 2.0, Color(col.r, col.g, col.b, fill_a))
		draw_arc(pos, r, 0.0, TAU, 36, Color(col.r, col.g, col.b, bd_a), 3.0 if is_down else 2.2)

		var cd_r := 0.0
		var cd_s := 0.0
		if bid == "dash":
			cd_r = dash_ratio
			cd_s = dash_cd
		elif bid == "skill":
			cd_r = skill_ratio
			cd_s = skill_cd
		if cd_r > 0.01:
			draw_arc(pos, r - 5.0, -PI * 0.5, -PI * 0.5 + TAU * cd_r, 28, Color(0.0, 0.0, 0.0, 0.58), 6.0)
			CyberUiTheme.draw_outlined_string(self, num_font, pos + Vector2(-r, 7.0), "%.1f" % cd_s, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 17, Color.WHITE, CyberUiTheme.COL_OUTLINE, 3)
		else:
			var lsz := 26 if r >= 44.0 else 21
			CyberUiTheme.draw_outlined_string(self, ui_font, pos + Vector2(-r, float(lsz) * 0.16), str(b["label"]), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, lsz, Color(0.96, 0.98, 1.0), CyberUiTheme.COL_OUTLINE, 3)
			CyberUiTheme.draw_outlined_string(self, num_font, pos + Vector2(-r, r - 11.0), str(b["sub"]), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 9, col.lightened(0.28), CyberUiTheme.COL_OUTLINE, 2)
