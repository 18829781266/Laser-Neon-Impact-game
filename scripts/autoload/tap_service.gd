extends Node
## TapTap H5 平台服务桥接（云存档 + 排行榜 + 游戏成就）
## 仅使用 TapTap 后台真实导出的 ID；在非 Tap 容器（桌面/普通浏览器）下静默降级零报错

const LEADERBOARD_ID := "988jomra1xanvup8ze" # 战役总积分（降序，best 聚合，已发布）

const ACH_FIRST_CLEAR := "first_clear"           # 106819 初露锋芒
const ACH_ARES_BREAKER := "ares_breaker"         # 106820 粉碎阿瑞斯
const ACH_TITAN_CRUSHER := "titan_crusher"       # 106821 霓虹粉碎者
const ACH_SYNERGY_AWAKEN := "synergy_awaken"     # 106822 流派共鸣
const ACH_RANK_S := "rank_s"                     # 106823 传奇特工
const ACH_OUROBOROS_SLAYER := "ouroboros_slayer" # 106824 终焉破晓

var _poll_active: bool = false
var _poll_elapsed: float = 0.0
var _local_unlocked: Dictionary = {}

func _ready() -> void:
	if _is_web_real_save():
		pull_cloud_save()

func _is_web_real_save() -> bool:
	return OS.has_feature("web") and SaveManager.save_path != SaveManager.TEST_SAVE_PATH

func _has_bridge() -> bool:
	if not OS.has_feature("web"):
		return false
	return bool(JavaScriptBridge.eval("!!(globalThis.NeonTapBridge)"))

func has_leaderboard() -> bool:
	if not _has_bridge():
		return false
	return bool(JavaScriptBridge.eval("globalThis.NeonTapBridge.hasLeaderboard()"))

func has_achievements() -> bool:
	if not _has_bridge():
		return false
	return bool(JavaScriptBridge.eval("globalThis.NeonTapBridge.hasAchievements()"))

func has_cloud_save() -> bool:
	if not _has_bridge():
		return false
	return bool(JavaScriptBridge.eval("globalThis.NeonTapBridge.hasCloudSave()"))

func _process(delta: float) -> void:
	if not _poll_active:
		return
	_poll_elapsed += delta
	if _poll_elapsed < 0.25:
		return
	_poll_elapsed = 0.0
	var raw: Variant = JavaScriptBridge.eval("globalThis.NeonTapBridge ? globalThis.NeonTapBridge.consumePulledSave() : 'ERROR'")
	var s := str(raw) if raw != null else ""
	if s == "":
		return
	_poll_active = false
	if s.begins_with("{"):
		var parsed: Variant = JSON.parse_string(s)
		if parsed is Dictionary:
			if SaveManager.merge_cloud_data(parsed as Dictionary):
				_sync_unlocked_achievements_from_save()

func pull_cloud_save() -> void:
	if not has_cloud_save():
		return
	var started := bool(JavaScriptBridge.eval("globalThis.NeonTapBridge.pullCloudSave()"))
	if started:
		_poll_active = true
		_poll_elapsed = 0.0

func sync_save_to_cloud(data: Dictionary) -> void:
	if not _is_web_real_save() or not has_cloud_save():
		return
	var json_str := JSON.stringify(data)
	var cleared_n: int = (data.get("cleared_stages", {}) as Dictionary).size() if data.get("cleared_stages", {}) is Dictionary else 0
	var summary := "霓虹双星：破界 · 通关 %d 关 · 芯片 %d" % [cleared_n, int(data.get("cyber_chips", 0))]
	var js := "globalThis.NeonTapBridge.pushCloudSave(%s, %s)" % [JSON.stringify(json_str), JSON.stringify(summary)]
	JavaScriptBridge.eval(js)

func compute_campaign_score() -> int:
	var rank_pts := {"S": 2500, "A": 1500, "B": 800, "C": 300}
	var score := SaveManager.cleared_stages.size() * 10000 + SaveManager.cyber_chips
	for sid in SaveManager.cleared_stages.keys():
		var r := str(SaveManager.cleared_stages[sid])
		score += int(rank_pts.get(r, 300))
	return score

func submit_campaign_score() -> void:
	if not _is_web_real_save() or not has_leaderboard():
		return
	var score := compute_campaign_score()
	var js := "globalThis.NeonTapBridge.submitScore(%s, %d)" % [JSON.stringify(LEADERBOARD_ID), score]
	JavaScriptBridge.eval(js)

func open_leaderboard() -> bool:
	if not has_leaderboard():
		return false
	return bool(JavaScriptBridge.eval("globalThis.NeonTapBridge.openLeaderboard(%s)" % JSON.stringify(LEADERBOARD_ID)))

func unlock_achievement(display_id: String) -> void:
	if display_id == "" or _local_unlocked.has(display_id):
		return
	_local_unlocked[display_id] = true
	if not _is_web_real_save() or not has_achievements():
		return
	JavaScriptBridge.eval("globalThis.NeonTapBridge.unlockAchievement(%s)" % JSON.stringify(display_id))

func show_achievements() -> bool:
	if not has_achievements():
		return false
	return bool(JavaScriptBridge.eval("globalThis.NeonTapBridge.showAchievements()"))

func on_stage_cleared(stage_id: String, rank_str: String) -> void:
	unlock_achievement(ACH_FIRST_CLEAR)
	if stage_id == "S03":
		unlock_achievement(ACH_ARES_BREAKER)
	elif stage_id == "S06":
		unlock_achievement(ACH_TITAN_CRUSHER)
	elif stage_id == "S25":
		unlock_achievement(ACH_OUROBOROS_SLAYER)
	if rank_str == "S":
		unlock_achievement(ACH_RANK_S)
	submit_campaign_score()

func on_synergy_activated() -> void:
	unlock_achievement(ACH_SYNERGY_AWAKEN)

func _sync_unlocked_achievements_from_save() -> void:
	if SaveManager.cleared_stages.is_empty():
		return
	unlock_achievement(ACH_FIRST_CLEAR)
	if SaveManager.cleared_stages.has("S03"):
		unlock_achievement(ACH_ARES_BREAKER)
	if SaveManager.cleared_stages.has("S06"):
		unlock_achievement(ACH_TITAN_CRUSHER)
	if SaveManager.cleared_stages.has("S25"):
		unlock_achievement(ACH_OUROBOROS_SLAYER)
	for sid in SaveManager.cleared_stages.keys():
		if str(SaveManager.cleared_stages[sid]) == "S":
			unlock_achievement(ACH_RANK_S)
			break
