extends Control
class_name MobileTouchControls
## 手机端多点触控虚拟手柄 HUD（全比例自适应 + 100% 纯图标无文字）
## - 动态依据 Control.size（兼容 16:9 / 19.5:9 / 20.5:9 / 21:9 全面屏与平板）锚定左右下角
## - 接入浏览器 env(safe-area-inset-*) 刘海/圆角/手势条避让（非 Web 环境平滑回退长宽比安全边距）
## - 全图标绘制（无中英文文字），冷却采用纯视觉扇形黑幕 + 进度环
## - 暂停或结算时自动隐藏并释放所有虚拟按键，杜绝卡键

const TEX_EMP_ICON := preload("res://assets/sprites/vfx/emp_grenade_icon.png")
const TEX_AVATAR_RYAN := preload("res://assets/ui/ryan_avatar.png")
const TEX_AVATAR_HOSHINO := preload("res://assets/ui/hoshino_avatar.png")

const COL_ATTACK := Color(1.0, 0.24, 0.56)
const COL_JUMP := Color(0.12, 0.88, 1.0)
const COL_DASH := Color(0.24, 0.96, 0.72)
const COL_SKILL := Color(1.0, 0.68, 0.18)
const COL_ULT := Color(0.86, 0.34, 1.0)
const COL_SWITCH := Color(0.38, 0.88, 1.0)

var player_ref: PlayerController = null
var suppress_overlay: bool = false

var _joy_finger: int = -1
var _joy_origin: Vector2 = Vector2(150.0, 588.0)
var _joy_knob: Vector2 = Vector2.ZERO
var _joy_dir: int = 0 # -1 left, 0 none, +1 right

var _btn_fingers: Dictionary = {} # finger_idx -> action_id
var _pressed_counts: Dictionary = {} # action_id -> count
var _mouse_captured_kind: String = "" # "", "joy", or action_id
var _t: float = 0.0
var _web_insets: Array = [0.0, 0.0, 0.0, 0.0] # [left, right, top, bottom] in canvas units
var _inset_poll_t: float = 0.0
var _cached_layout: Dictionary = {}
var _cached_size: Vector2 = Vector2.ZERO
var _cached_insets: Array = []
var _last_draw_sig: Array = []
var _redraw_count: int = 0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = GameManager.is_touch_mobile_mode()
	_poll_web_safe_insets()
	var lay := get_layout()
	_joy_origin = lay["joy_base"] as Vector2

func _exit_tree() -> void:
	release_all()

func _poll_web_safe_insets() -> void:
	if not OS.has_feature("web"):
		return
	var raw: Variant = JavaScriptBridge.eval("globalThis.NeonSafeArea ? JSON.stringify(globalThis.NeonSafeArea.getInsets()) : ''")
	var s_txt := str(raw) if raw != null else ""
	if s_txt.begins_with("["):
		var arr: Variant = JSON.parse_string(s_txt)
		if arr is Array and (arr as Array).size() >= 4:
			var vw := maxf(1.0, float(JavaScriptBridge.eval("window.innerWidth || 1")))
			var vh := maxf(1.0, float(JavaScriptBridge.eval("window.innerHeight || 1")))
			var cur := size
			if cur.x <= 1.0:
				cur = get_viewport_rect().size
			var sx := cur.x / vw
			var sy := cur.y / vh
			_web_insets = [
				float(arr[0]) * sx,
				float(arr[1]) * sx,
				float(arr[2]) * sy,
				float(arr[3]) * sy,
			]

## 依据当前实际画布尺寸实时计算左右摇杆与技能按钮几何布局
func get_layout() -> Dictionary:
	var vp := size
	if vp.x < 10.0 or vp.y < 10.0:
		vp = get_viewport_rect().size
	if vp.x < 10.0 or vp.y < 10.0:
		vp = Vector2(1280.0, 720.0)
	if not _cached_layout.is_empty() and vp == _cached_size and _web_insets == _cached_insets:
		return _cached_layout
	var w := vp.x
	var h := vp.y
	var aspect := w / maxf(1.0, h)
	var s := clampf(minf(h / 720.0, w / 1180.0), 0.78, 1.12)

	var auto_side := clampf(22.0 + maxf(0.0, aspect - 1.78) * 78.0, 22.0, 58.0) * s
	var safe_l := maxf(auto_side, float(_web_insets[0]) + 10.0 * s)
	var safe_r := maxf(auto_side, float(_web_insets[1]) + 10.0 * s)
	var safe_b := maxf(18.0 * s, float(_web_insets[3]) + 6.0 * s)

	var joy_r := 74.0 * s
	var joy_base := Vector2(safe_l + 106.0 * s, h - safe_b - 96.0 * s)
	var joy_zone := Rect2(0.0, h * 0.28, minf(w * 0.36, safe_l + 300.0 * s), h * 0.72)

	var rx := w - safe_r
	var by := h - safe_b
	var atk_pos := Vector2(rx - 72.0 * s, by - 74.0 * s)

	var buttons := [
		{"id": "attack", "pos": atk_pos, "r": 52.0 * s, "col": COL_ATTACK},
		{"id": "jump", "pos": atk_pos + Vector2(-124.0 * s, 14.0 * s), "r": 37.0 * s, "col": COL_JUMP},
		{"id": "dash", "pos": atk_pos + Vector2(-102.0 * s, -84.0 * s), "r": 36.0 * s, "col": COL_DASH},
		{"id": "skill", "pos": atk_pos + Vector2(-10.0 * s, -124.0 * s), "r": 38.0 * s, "col": COL_SKILL},
		{"id": "ultimate", "pos": atk_pos + Vector2(-204.0 * s, -58.0 * s), "r": 38.0 * s, "col": COL_ULT},
		{"id": "switch_char", "pos": atk_pos + Vector2(4.0 * s, -224.0 * s), "r": 30.0 * s, "col": COL_SWITCH},
	]
	_cached_size = vp
	_cached_insets = _web_insets.duplicate()
	_cached_layout = {
		"size": vp,
		"scale": s,
		"safe_l": safe_l,
		"safe_r": safe_r,
		"safe_b": safe_b,
		"joy_base": joy_base,
		"joy_r": joy_r,
		"joy_knob_max": 48.0 * s,
		"joy_deadzone": 13.0 * s,
		"joy_zone": joy_zone,
		"buttons": buttons,
	}
	return _cached_layout

func release_all() -> void:
	_joy_finger = -1
	_joy_origin = get_layout()["joy_base"] as Vector2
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
	if OS.has_feature("web"):
		_inset_poll_t += delta
		if _inset_poll_t >= 1.2:
			_inset_poll_t = 0.0
			_poll_web_safe_insets()
	var should_show := _is_gameplay_active()
	if visible != should_show:
		visible = should_show
		if not should_show:
			release_all()
	if visible:
		var lay := get_layout()
		if _joy_finger == -1 and _mouse_captured_kind != "joy":
			_joy_origin = lay["joy_base"] as Vector2
		var char_id := "hoshino"
		var ult_q := 0
		var dash_q := 0
		var skill_q := 0
		var emp_c := 0
		var ult_pulse_step := -1
		if is_instance_valid(player_ref):
			char_id = player_ref.char_id
			var ult_r := clampf(player_ref.energy / maxf(1.0, player_ref.max_energy), 0.0, 1.0)
			ult_q = int(ult_r * 60.0)
			var max_dash := 0.48 if char_id == "hoshino" else 0.62
			dash_q = int(clampf(maxf(0.0, player_ref.dash_cooldown) / max_dash, 0.0, 1.0) * 60.0)
			skill_q = int(clampf(maxf(0.0, player_ref.skill_cooldown) / maxf(0.1, player_ref.skill_max_cd), 0.0, 1.0) * 60.0)
			emp_c = player_ref.emp_charges
			if ult_r >= 0.999:
				ult_pulse_step = int(_t * 15.0)
		var sig := [
			lay["size"],
			_web_insets,
			char_id,
			emp_c,
			ult_q,
			dash_q,
			skill_q,
			_joy_finger,
			_joy_dir,
			_mouse_captured_kind,
			ult_pulse_step,
		]
		if sig != _last_draw_sig:
			_last_draw_sig = sig
			_redraw_count += 1
			queue_redraw()

func _to_local_pt(screen_pos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * screen_pos

func _hit_button(pt: Vector2, lay: Dictionary) -> String:
	var s := float(lay["scale"])
	var buttons: Array = lay["buttons"]
	for b in buttons:
		var r: float = float(b["r"]) + 10.0 * s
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

func _update_joy(pt: Vector2, lay: Dictionary) -> void:
	var knob_max := float(lay["joy_knob_max"])
	var dz := float(lay["joy_deadzone"])
	var dv := pt - _joy_origin
	if dv.length() > knob_max:
		dv = dv.normalized() * knob_max
	_joy_knob = dv
	if dv.x < -dz:
		_set_joy_dir(-1)
	elif dv.x > dz:
		_set_joy_dir(1)
	else:
		_set_joy_dir(0)

func _clamp_joy_origin(pt: Vector2, lay: Dictionary) -> Vector2:
	var vp: Vector2 = lay["size"]
	var s := float(lay["scale"])
	var sl := float(lay["safe_l"])
	var sb := float(lay["safe_b"])
	return Vector2(
		clampf(pt.x, sl + 74.0 * s, minf(vp.x * 0.30, sl + 220.0 * s)),
		clampf(pt.y, vp.y * 0.56, vp.y - sb - 74.0 * s)
	)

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
	var lay := get_layout()
	var joy_zone: Rect2 = lay["joy_zone"]
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		var pt := _to_local_pt(st.position)
		if st.pressed:
			var bid := _hit_button(pt, lay)
			if bid != "":
				_btn_fingers[st.index] = bid
				_press_action(bid)
				queue_redraw()
				return
			if _joy_finger == -1 and joy_zone.has_point(pt):
				_joy_finger = st.index
				_joy_origin = _clamp_joy_origin(pt, lay)
				_update_joy(pt, lay)
				queue_redraw()
		else:
			if st.index == _joy_finger:
				_joy_finger = -1
				_joy_origin = lay["joy_base"] as Vector2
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
			_update_joy(pt, lay)
			queue_redraw()
		elif _btn_fingers.has(sd.index):
			var cur_id := str(_btn_fingers[sd.index])
			var new_id := _hit_button(pt, lay)
			if new_id != "" and new_id != cur_id:
				_btn_fingers[sd.index] = new_id
				_release_action(cur_id)
				_press_action(new_id)
				queue_redraw()
	# 无多点触控环境（PC 预览器点击 H5 按钮）兼容单指鼠标
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		var pt := _to_local_pt(mb.position)
		if mb.pressed:
			if get_viewport().gui_get_hovered_control() != null:
				return
			var bid := _hit_button(pt, lay)
			if bid != "":
				_mouse_captured_kind = bid
				_press_action(bid)
				queue_redraw()
			elif joy_zone.has_point(pt):
				_mouse_captured_kind = "joy"
				_joy_origin = _clamp_joy_origin(pt, lay)
				_update_joy(pt, lay)
				queue_redraw()
		elif _mouse_captured_kind != "":
			if _mouse_captured_kind == "joy":
				_joy_origin = lay["joy_base"] as Vector2
				_joy_knob = Vector2.ZERO
				_set_joy_dir(0)
			else:
				_release_action(_mouse_captured_kind)
			_mouse_captured_kind = ""
			queue_redraw()
	elif event is InputEventMouseMotion and _mouse_captured_kind == "joy":
		_update_joy(_to_local_pt((event as InputEventMouseMotion).position), lay)
		queue_redraw()

func _draw() -> void:
	if not visible:
		return
	var lay := get_layout()
	var s := float(lay["scale"])
	var joy_r := float(lay["joy_r"])

	# 1. 左侧浮动摇杆
	var joy_active := _joy_finger != -1 or _mouse_captured_kind == "joy"
	draw_circle(_joy_origin, joy_r, Color(0.03, 0.05, 0.14, 0.42 if joy_active else 0.24))
	draw_arc(_joy_origin, joy_r, 0.0, TAU, 40, Color(0.10, 0.90, 1.0, 0.78 if joy_active else 0.46), 2.6 * s)
	draw_arc(_joy_origin, joy_r - 12.0 * s, 0.0, TAU, 32, Color(0.10, 0.90, 1.0, 0.22), 1.4 * s)
	var l_col := Color(0.20, 0.98, 1.0, 0.96) if _joy_dir == -1 else Color(0.68, 0.88, 1.0, 0.48)
	var r_col := Color(0.20, 0.98, 1.0, 0.96) if _joy_dir == 1 else Color(0.68, 0.88, 1.0, 0.48)
	draw_colored_polygon(PackedVector2Array([
		_joy_origin + Vector2(-58.0 * s, 0.0),
		_joy_origin + Vector2(-43.0 * s, -11.5 * s),
		_joy_origin + Vector2(-43.0 * s, 11.5 * s),
	]), l_col)
	draw_colored_polygon(PackedVector2Array([
		_joy_origin + Vector2(58.0 * s, 0.0),
		_joy_origin + Vector2(43.0 * s, -11.5 * s),
		_joy_origin + Vector2(43.0 * s, 11.5 * s),
	]), r_col)
	var knob_pos := _joy_origin + _joy_knob
	var knob_r := 28.0 * s
	draw_circle(knob_pos, knob_r, Color(0.10, 0.90, 1.0, 0.36 if joy_active else 0.24))
	draw_arc(knob_pos, knob_r, 0.0, TAU, 28, Color(0.88, 0.98, 1.0, 0.92), 2.4 * s)

	# 2. 右侧纯图标技能簇（动态读取角色状态，无文字）
	var char_id := "hoshino"
	var ult_ratio := 0.0
	var dash_ratio := 0.0
	var skill_ratio := 0.0
	var emp_charges := 0
	if is_instance_valid(player_ref):
		char_id = player_ref.char_id
		ult_ratio = clampf(player_ref.energy / maxf(1.0, player_ref.max_energy), 0.0, 1.0)
		var max_dash := 0.48 if char_id == "hoshino" else 0.62
		dash_ratio = clampf(maxf(0.0, player_ref.dash_cooldown) / max_dash, 0.0, 1.0)
		skill_ratio = clampf(maxf(0.0, player_ref.skill_cooldown) / maxf(0.1, player_ref.skill_max_cd), 0.0, 1.0)
		emp_charges = player_ref.emp_charges
	var ult_ready := ult_ratio >= 0.999

	var buttons: Array = lay["buttons"]
	for b in buttons:
		var bid := str(b["id"])
		var pos: Vector2 = b["pos"]
		var r: float = float(b["r"])
		var col: Color = b["col"]
		var is_down := int(_pressed_counts.get(bid, 0)) > 0

		# 按键玻璃底盘与霓虹边框
		var fill_a := 0.50 if is_down else 0.26
		var bd_a := 1.0 if is_down else 0.78
		if bid == "ultimate" and ult_ready:
			var pulse := 0.5 + 0.5 * sin(_t * 8.0)
			draw_circle(pos, r + (6.0 + 4.0 * pulse) * s, Color(col.r, col.g, col.b, 0.18 + 0.16 * pulse))
			fill_a = 0.58 if is_down else (0.36 + 0.14 * pulse)
			bd_a = 1.0
		draw_circle(pos, r, Color(0.03, 0.04, 0.12, 0.66))
		draw_circle(pos, r - 2.0 * s, Color(col.r, col.g, col.b, fill_a))
		draw_arc(pos, r, 0.0, TAU, 36, Color(col.r, col.g, col.b, bd_a), (3.2 if is_down else 2.2) * s)
		if bid == "attack":
			draw_arc(pos, r - 5.5 * s, 0.0, TAU, 36, Color(1.0, 0.78, 0.88, 0.40), 1.4 * s)

		# 绘制专属纯矢量/贴图图标
		var cd_r := 0.0
		if bid == "dash":
			cd_r = dash_ratio
		elif bid == "skill":
			cd_r = skill_ratio
		_draw_button_icon(bid, pos, r, col, char_id, ult_ratio, emp_charges, cd_r > 0.01)

		# 纯视觉冷却扇形遮罩 + 亮色扫描外环（零文字）
		if cd_r > 0.01:
			_draw_cooldown_sector(pos, r - 2.0 * s, cd_r, col)

func _draw_cooldown_sector(center: Vector2, rad: float, ratio: float, col: Color) -> void:
	var segs := maxi(3, int(round(ratio * 28.0)))
	var pts := PackedVector2Array([center])
	var a0 := -PI * 0.5
	var a_span := TAU * clampf(ratio, 0.0, 1.0)
	for i in range(segs + 1):
		var ang := a0 + a_span * (float(i) / float(segs))
		pts.append(center + Vector2(cos(ang), sin(ang)) * rad)
	draw_colored_polygon(pts, Color(0.01, 0.02, 0.06, 0.58))
	draw_arc(center, rad - 1.5, a0, a0 + a_span, segs, col.lightened(0.32), 3.6)

func _draw_button_icon(bid: String, pos: Vector2, r: float, col: Color, char_id: String, ult_ratio: float, emp_charges: int, on_cd: bool) -> void:
	var alpha := 0.48 if on_cd else 1.0
	var fg := Color(0.97, 0.99, 1.0, alpha)
	var accent := Color(col.r, col.g, col.b, alpha)
	var u := r * 0.52 # 图标基准半宽

	match bid:
		"attack":
			if char_id == "hoshino":
				# 星野：战术十字准星 + 中心四芒脉冲火光
				draw_arc(pos, u * 0.80, 0.0, TAU, 28, accent.lightened(0.35), r * 0.065)
				draw_arc(pos, u * 0.42, 0.0, TAU, 20, fg, r * 0.045)
				var lw := r * 0.075
				draw_line(pos + Vector2(0, -u * 1.15), pos + Vector2(0, -u * 0.54), fg, lw)
				draw_line(pos + Vector2(0, u * 0.54), pos + Vector2(0, u * 1.15), fg, lw)
				draw_line(pos + Vector2(-u * 1.15, 0), pos + Vector2(-u * 0.54, 0), fg, lw)
				draw_line(pos + Vector2(u * 0.54, 0), pos + Vector2(u * 1.15, 0), fg, lw)
				draw_circle(pos, u * 0.16, fg)
			else:
				# 雷恩：45° 赛博宽刃巨剑 + 弧形挥砍刀光
				draw_arc(pos, u * 0.98, -PI * 0.85, -PI * 0.12, 18, Color(1.0, 0.55, 0.78, 0.88 * alpha), r * 0.075)
				var blade := PackedVector2Array([
					pos + Vector2(-u * 0.30, u * 0.22),
					pos + Vector2(u * 0.58, -u * 0.92),
					pos + Vector2(u * 0.92, -u * 0.92),
					pos + Vector2(u * 0.92, -u * 0.56),
					pos + Vector2(-u * 0.04, u * 0.42),
				])
				draw_colored_polygon(blade, fg)
				draw_line(pos + Vector2(-u * 0.56, u * 0.04), pos + Vector2(u * 0.10, u * 0.66), accent.lightened(0.45), r * 0.11)
				draw_line(pos + Vector2(-u * 0.28, u * 0.36), pos + Vector2(-u * 0.76, u * 0.84), Color(0.95, 0.82, 0.92, alpha), r * 0.11)
				draw_circle(pos + Vector2(-u * 0.78, u * 0.86), u * 0.13, accent.lightened(0.4))

		"jump":
			# 双层向上飞翼箭头 + 底部起跳气流弧线
			var lw := r * 0.11
			draw_polyline(PackedVector2Array([
				pos + Vector2(-u * 0.78, u * 0.06),
				pos + Vector2(0.0, -u * 0.74),
				pos + Vector2(u * 0.78, u * 0.06),
			]), fg, lw, true)
			draw_polyline(PackedVector2Array([
				pos + Vector2(-u * 0.58, u * 0.58),
				pos + Vector2(0.0, u * 0.02),
				pos + Vector2(u * 0.58, u * 0.58),
			]), accent.lightened(0.45), lw * 0.85, true)
			draw_arc(pos + Vector2(0.0, u * 0.96), u * 0.72, PI * 1.15, PI * 1.85, 14, Color(fg.r, fg.g, fg.b, 0.55 * alpha), r * 0.055)

		"dash":
			# 疾风闪避：向右锐利飞梭闪电 + 残影速度线
			var lw := r * 0.08
			draw_line(pos + Vector2(-u * 1.02, -u * 0.42), pos + Vector2(-u * 0.34, -u * 0.42), Color(fg.r, fg.g, fg.b, 0.62 * alpha), lw)
			draw_line(pos + Vector2(-u * 1.12, 0.0), pos + Vector2(-u * 0.18, 0.0), fg, lw)
			draw_line(pos + Vector2(-u * 0.92, u * 0.42), pos + Vector2(-u * 0.34, u * 0.42), Color(fg.r, fg.g, fg.b, 0.62 * alpha), lw)
			var bolt := PackedVector2Array([
				pos + Vector2(-u * 0.24, -u * 0.70),
				pos + Vector2(u * 0.28, -u * 0.18),
				pos + Vector2(-u * 0.06, -u * 0.04),
				pos + Vector2(u * 0.92, u * 0.02),
				pos + Vector2(-u * 0.10, u * 0.72),
				pos + Vector2(u * 0.18, u * 0.16),
				pos + Vector2(-u * 0.24, u * 0.10),
			])
			draw_colored_polygon(bolt, fg)

		"skill":
			if char_id == "hoshino":
				# 星野：EMP 手雷像素贴图 + 底部充能圆点（纯视觉无数字）
				var sz := r * 1.08
				draw_texture_rect(TEX_EMP_ICON, Rect2(pos - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, Color(1, 1, 1, alpha))
				var dot_y := pos.y + r * 0.66
				for i in range(PlayerController.EMP_MAX_CHARGES):
					var dx := (float(i) - float(PlayerController.EMP_MAX_CHARGES - 1) * 0.5) * (r * 0.32)
					var dc := Color(0.28, 1.0, 0.96, 0.95) if i < emp_charges else Color(0.35, 0.42, 0.52, 0.50)
					draw_circle(Vector2(pos.x + dx, dot_y), r * 0.085, dc)
			else:
				# 雷恩：裂地熔岩三火柱图标
				var f_base_y := pos.y + u * 0.68
				draw_line(pos + Vector2(-u * 0.92, u * 0.68), pos + Vector2(u * 0.92, u * 0.68), accent.lightened(0.25), r * 0.09)
				var pillars := [
					{"x": -u * 0.56, "h": u * 0.95, "w": u * 0.36},
					{"x": 0.0, "h": u * 1.48, "w": u * 0.44},
					{"x": u * 0.56, "h": u * 1.05, "w": u * 0.36},
				]
				for p in pillars:
					var px := pos.x + float(p["x"])
					var ph := float(p["h"])
					var pw := float(p["w"])
					var outer := PackedVector2Array([
						Vector2(px - pw * 0.5, f_base_y),
						Vector2(px - pw * 0.28, f_base_y - ph * 0.62),
						Vector2(px, f_base_y - ph),
						Vector2(px + pw * 0.28, f_base_y - ph * 0.62),
						Vector2(px + pw * 0.5, f_base_y),
					])
					draw_colored_polygon(outer, Color(1.0, 0.38, 0.08, 0.94 * alpha))
					var inner := PackedVector2Array([
						Vector2(px - pw * 0.26, f_base_y),
						Vector2(px, f_base_y - ph * 0.72),
						Vector2(px + pw * 0.26, f_base_y),
					])
					draw_colored_polygon(inner, Color(1.0, 0.92, 0.56, alpha))

		"ultimate":
			# 外圈 360° 能量蓄满进度环 + 8 芒超新星反应堆图标
			var ring_col := Color(1.0, 0.92, 0.40, 0.98) if ult_ratio >= 0.999 else Color(col.r, col.g, col.b, 0.90)
			if ult_ratio > 0.01:
				draw_arc(pos, r - 4.0, -PI * 0.5, -PI * 0.5 + TAU * ult_ratio, 32, ring_col, r * 0.11)
			var star_pts := PackedVector2Array()
			for i in range(8):
				var ang := -PI * 0.5 + float(i) * (TAU / 8.0)
				var rr := u * (0.98 if i % 2 == 0 else 0.40)
				star_pts.append(pos + Vector2(cos(ang), sin(ang)) * rr)
			draw_colored_polygon(star_pts, Color(1.0, 0.95, 0.72, alpha) if ult_ratio >= 0.999 else fg)
			draw_circle(pos, u * 0.22, accent if ult_ratio < 0.999 else Color(1.0, 0.40, 0.88, 1.0))

		"switch_char":
			# 待命搭档像素头像 + 双弧形循环切换箭头
			var standby_tex := TEX_AVATAR_RYAN if char_id == "hoshino" else TEX_AVATAR_HOSHINO
			var av_sz := r * 1.18
			draw_texture_rect(standby_tex, Rect2(pos - Vector2(av_sz, av_sz) * 0.5, Vector2(av_sz, av_sz)), false, Color(1, 1, 1, 0.96))
			var ar := r - 3.5
			var aw := r * 0.085
			draw_arc(pos, ar, -PI * 0.82, -PI * 0.18, 14, fg, aw)
			draw_arc(pos, ar, PI * 0.18, PI * 0.82, 14, accent.lightened(0.35), aw)
			# 上右箭头尖
			var t1 := pos + Vector2(cos(-PI * 0.18), sin(-PI * 0.18)) * ar
			draw_colored_polygon(PackedVector2Array([t1 + Vector2(2, 4), t1 + Vector2(-5, -2), t1 + Vector2(4, -5)]), fg)
			# 下左箭头尖
			var t2 := pos + Vector2(cos(PI * 0.82), sin(PI * 0.82)) * ar
			draw_colored_polygon(PackedVector2Array([t2 + Vector2(-2, -4), t2 + Vector2(5, 2), t2 + Vector2(-4, 5)]), accent.lightened(0.35))
