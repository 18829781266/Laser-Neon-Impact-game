extends RefCounted
class_name TelegraphBus
## 读招语义色与预警音效、重击前摇并发槽、Boss 雷电落点框（通用徽标已关闭；draw_aoe_box/draw_fan_cone/draw_corridor 为空桩，调用方仍在）

const SEM_RED := "RED"       # 红+正三角 ▲[危]：重击/不可格挡 -> 闪避或跳台
const SEM_YEL := "YEL"       # 黄+同心圆 ◎->●[反]：可弹反/交锋破招 -> 挥刀/E雷/点射黄核
const SEM_BLU := "BLU"       # 蓝+方形 ■[退]：范围延迟/持续AOE -> 离开蓝框或登跳台
const SEM_PUR := "PUR"       # 紫+双菱形 ◆[破]：破霸体抓取 -> 无视霸体与护盾，横闪/起跳赚扑空大硬直
const SEM_GRN := "GRN"       # 绿+正十字 ✚[断]：护盾链路/恢复/熔甲 -> 优先转火源头或极性柱断链
const SEM_MIRROR := "MIRROR" # 银白镜面六边形盾纹 [停/绕]：B05 见切正面反击架势（严禁与琥珀黄混淆!）

const COL_BG_INK := Color(0.02, 0.035, 0.09, 0.95)
const COL_RED := Color(1.00, 0.18, 0.12, 1.0)
const COL_YEL := Color(1.00, 0.86, 0.12, 1.0)
const COL_BLU := Color(0.16, 0.56, 1.00, 1.0)
const COL_PUR := Color(0.76, 0.22, 1.00, 1.0)
const COL_GRN := Color(0.14, 0.96, 0.52, 1.0)
const COL_MIRROR := Color(0.88, 0.95, 1.00, 1.0)

const MAX_CONCURRENT_HEAVY_TELEGRAPHS: int = 2
# owner_id -> Vector2(到期时刻, 原始时长)，时刻为游戏时钟（见 try_acquire_heavy_slot）
static var _active_heavy_owners: Dictionary = {}

static func reset_concurrency() -> void:
	_active_heavy_owners.clear()

static func try_acquire_heavy_slot(owner_id: int, duration_sec: float = 1.2) -> bool:
	# 游戏时钟 stage_time：暂停/Boss 登场演出时不走、顿帧时按 time_scale 变慢，与前摇计时一致；
	# 真实时间会在暂停期间把槽过期掉，恢复后突破并发上限 2。
	var now_sec := GameManager.stage_time
	var expired: Array = []
	for k in _active_heavy_owners.keys():
		var slot: Vector2 = _active_heavy_owners[k]
		var owner := instance_from_id(k)
		var hp_v: Variant = owner.get("hp") if owner != null else null
		if owner == null or owner.get("is_dead_ragdoll") == true or (hp_v != null and int(hp_v) <= 0):
			expired.append(k) # 读招中死亡/已释放：立即腾槽，不等过期
			continue
		var stance_v: Variant = owner.get("stance_broken_timer")
		var stun_v: Variant = owner.get("stun_timer")
		var frozen_sec := maxf(float(stance_v) if stance_v != null else 0.0, float(stun_v) if stun_v != null else 0.0)
		if frozen_sec > 0.0:
			# 破防/硬直冻结前摇（_ai_tick 不跑）：到期顺延到冻结结束 + 完整前摇时长；
			# 正常出招仍走 release_heavy_slot 提前释放，顺延只作兜底。
			_active_heavy_owners[k] = Vector2(maxf(slot.x, now_sec + frozen_sec + slot.y), slot.y)
		elif slot.x <= now_sec:
			expired.append(k)
	for ek in expired:
		_active_heavy_owners.erase(ek)
	if _active_heavy_owners.has(owner_id):
		_active_heavy_owners[owner_id] = Vector2(now_sec + duration_sec, duration_sec)
		return true
	if _active_heavy_owners.size() >= MAX_CONCURRENT_HEAVY_TELEGRAPHS:
		return false
	_active_heavy_owners[owner_id] = Vector2(now_sec + duration_sec, duration_sec)
	return true

static func release_heavy_slot(owner_id: int) -> void:
	_active_heavy_owners.erase(owner_id)

static func play_warn_sfx(sem: String, pitch_scale: float = 1.0, vol_db: float = -1.5) -> void:
	var sfx_id := "sfx_warn_red_heavy"
	match sem:
		SEM_RED:
			sfx_id = "sfx_warn_red_heavy"
		SEM_YEL:
			sfx_id = "sfx_warn_yel_parry"
		SEM_BLU:
			sfx_id = "sfx_warn_blu_aoe"
		SEM_PUR:
			sfx_id = "sfx_warn_pur_grab"
		SEM_GRN:
			sfx_id = "sfx_warn_grn_buff"
		SEM_MIRROR:
			sfx_id = "shield_clang"
	AudioSynth.play_sfx(sfx_id, pitch_scale * 0.97, pitch_scale * 1.03, vol_db)

static func draw_aoe_box(_ci: CanvasItem, _rect: Rect2, _progress: float, _sem: String = SEM_BLU, _scroll_t: float = 0.0) -> void:
	return

static func draw_fan_cone(
	_ci: CanvasItem,
	_origin: Vector2,
	_base_dir: Vector2,
	_angle_from: float,
	_angle_to: float,
	_length: float,
	_progress: float,
	_sem: String = SEM_RED
) -> void:
	return

static func draw_corridor(
	_ci: CanvasItem,
	_origin: Vector2,
	_dir: Vector2,
	_length: float,
	_half_width: float,
	_progress: float,
	_sem: String = SEM_RED
) -> void:
	return

## 仅用于本轮指定的 Boss 雷电/轰炸落点，不开启全局徽标和通用预警框。
## rect 必须与攻击真实判定一致；落点在起手时锁定，不追踪玩家。
static func draw_boss_lightning_zone(ci: CanvasItem, rect: Rect2, progress: float, caption: String, remaining: float) -> void:
	var p := clampf(progress, 0.0, 1.0)
	var blue := COL_BLU.lerp(Color.WHITE, 0.12 + 0.18 * p)
	ci.draw_rect(rect, Color(0.06, 0.28, 0.80, 0.12 + p * 0.10), true)
	ci.draw_rect(rect, Color(0.03, 0.07, 0.18, 0.82), false, 5.0)
	ci.draw_rect(rect, blue, false, 2.0)
	# 顶部蓄能条及两侧收拢刻度清楚显示落雷拍点，地面文字不遮挡角色。
	ci.draw_rect(Rect2(rect.position, Vector2(rect.size.x * p, 3.0)), Color(0.74, 0.94, 1.0, 0.95), true)
	for i in range(5):
		var x := rect.position.x + rect.size.x * float(i) / 4.0
		ci.draw_line(Vector2(x, rect.end.y - 7.0), Vector2(x, rect.end.y), blue, 2.0)
	var font := CyberUiTheme.get_ui_font()
	var text := caption if remaining < 0.0 else "%s  %.1fs" % [caption, maxf(0.0, remaining)]
	CyberUiTheme.draw_outlined_string(ci, font, rect.position + Vector2(0.0, -10.0), text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 16, Color(0.82, 0.95, 1.0), COL_BG_INK, 3)
