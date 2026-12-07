extends Node
## 局外赛博芯片存档与主菜单强化工坊 + 局内三选一规则质变芯片数据中心
## 自动持久化至 user://neon_breaker_save.json

signal chips_changed(new_total: int)
signal upgrades_changed

const SAVE_PATH: String = "user://neon_breaker_save.json"

var cyber_chips: int = 120 # 初始赠送120枚芯片方便玩家立即体验工坊强化!

# 局外永久强化等级 (0 ~ 5级)
var upgrades: Dictionary = {
	"atk_boost": 0,     # 纳米出力增幅：每级 +10% 全伤害
	"crit_boost": 0,    # 鹰眼暴击回路：每级 +5% 暴击率
	"start_energy": 0,  # 超载预充电池：每级 +12 初始大招能量
	"max_vital": 0,     # 复合义体装甲：每级 +20 最大生命与 +10 护盾
}

const UPGRADE_CONFIG: Dictionary = {
	"atk_boost": {"name": "纳米出力增幅", "desc": "全武器与战技伤害 +10%/级", "base_cost": 50, "step_cost": 35, "max_lv": 5},
	"crit_boost": {"name": "鹰眼暴击回路", "desc": "基础暴击率 +5%/级", "base_cost": 60, "step_cost": 40, "max_lv": 5},
	"start_energy": {"name": "超载预充电池", "desc": "开局初始大招能量 +12%/级", "base_cost": 45, "step_cost": 30, "max_lv": 5},
	"max_vital": {"name": "复合义体装甲", "desc": "最大生命 +20 / 最大护盾 +10", "base_cost": 50, "step_cost": 35, "max_lv": 5},
}

# 局内三选一“规则质变型”赛博芯片池 (借鉴《超合金冲击》底层规则改写)
const RUN_CHIP_POOL: Array[Dictionary] = [
	{
		"id": "plasma_leech",
		"title": "噬能等离子回路",
		"tag": "续航质变",
		"desc": "雷恩剑气与双角色战技命中回复 4 点生命（满血转化为护盾），近战压制力大幅提升。",
		"card_bbcode": "近战剑气与双角色战技命中\n回复 [color={c}][b]4[/b][/color] 点生命（满血转护盾）"
	},
	{
		"id": "prism_split",
		"title": "棱镜分裂枪管",
		"tag": "弹道质变",
		"desc": "星野每次射击额外分裂 1 发斜向穿透脉冲弹，且步枪弹匣容量 +12！",
		"card_bbcode": "每次射击额外分裂 [color={c}][b]1[/b][/color] 发\n斜向穿透脉冲（弹匣 [color={c}][b]+12[/b][/color]）"
	},
	{
		"id": "grav_thruster",
		"title": "反重力推进战靴",
		"tag": "机动质变",
		"desc": "解锁【三段跳】，且战术冲刺冷却时间缩短 35%，空中机动如履平地！",
		"card_bbcode": "解锁空中 [color={c}][b]三段跳[/b][/color] 机动权限\n战术冲刺冷却缩短 [color={c}][b]35%[/b][/color]"
	},
	{
		"id": "phantom_echo",
		"title": "残像脉冲雷阵",
		"tag": "闪避质变",
		"desc": "战术闪避在起点留下一枚延迟爆裂的电弧残影，对追击敌人造成感电与 45 点破盾伤害！",
		"card_bbcode": "战术闪避后留下一枚\n延迟爆裂的脉冲雷"
	},
	{
		"id": "arc_overload",
		"title": "高压感电附魔",
		"tag": "破盾特化",
		"desc": "所有普攻 30% 概率触发连锁电弧，且对机械单位护盾/体势条削减效率 +50%！",
		"card_bbcode": "普攻 [color={c}][b]30%[/b][/color] 概率触发连锁电弧\n护盾与体势削减效率 [color={c}][b]+50%[/b][/color]"
	},
	{
		"id": "exec_overclock",
		"title": "处决超频协议",
		"tag": "爆发特化",
		"desc": "对【破防瘫痪】敌人暴击伤害提升至 2.25 倍，且每次击杀敌人立即缩短 E 键战技 2 秒冷却！",
		"card_bbcode": "对破防敌人暴击伤害 [color={c}][b]2.25×[/b][/color]\n每次击杀缩短战技 [color={c}][b]2 秒[/b][/color] 冷却"
	},
	{
		"id": "nano_munitions",
		"title": "军火纳米合成器",
		"tag": "过载军火",
		"desc": "拾取补给箱获得的过载重火力弹药量 +60%，且选取瞬间立即获赠【电弧过载 [E]】武装！",
		"card_bbcode": "补给箱重火力弹药量 [color={c}][b]+60%[/b][/color]\n立即装载 [color={c}][b]电弧过载[/b][/color] 武装"
	},
	{
		"id": "ult_dynamo",
		"title": "超必杀共鸣炉",
		"tag": "大招特化",
		"desc": "大招能量积攒速度 +50%，立即回复 35% 大招能量，大招伤害额外提升 25%！",
		"card_bbcode": "大招能量积攒速度 [color={c}][b]+50%[/b][/color]\n立即回复 [color={c}][b]35[/b][/color] 点能量"
	}
]

# 当前单局已激活的质变芯片集合
var active_run_chips: Dictionary = {}

func _ready() -> void:
	load_game()

func reset_run_chips() -> void:
	active_run_chips.clear()

func has_chip(chip_id: String) -> bool:
	return active_run_chips.has(chip_id)

func grant_run_chip(chip_id: String) -> void:
	active_run_chips[chip_id] = true

func roll_three_chips() -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for c in RUN_CHIP_POOL:
		if not active_run_chips.has(c["id"]):
			candidates.append(c)
	if candidates.size() < 3:
		candidates = RUN_CHIP_POOL.duplicate()
	candidates.shuffle()
	var res: Array[Dictionary] = []
	for i in range(mini(3, candidates.size())):
		res.append(candidates[i])
	return res

func add_chips(amount: int) -> void:
	if amount <= 0:
		return
	cyber_chips += amount
	chips_changed.emit(cyber_chips)
	save_game()

func get_upgrade_level(key: String) -> int:
	return int(upgrades.get(key, 0))

func get_upgrade_cost(key: String) -> int:
	var cfg: Dictionary = UPGRADE_CONFIG[key]
	var lv: int = get_upgrade_level(key)
	return int(cfg["base_cost"]) + lv * int(cfg["step_cost"])

func try_buy_upgrade(key: String) -> bool:
	if not UPGRADE_CONFIG.has(key):
		return false
	var cfg: Dictionary = UPGRADE_CONFIG[key]
	var lv: int = get_upgrade_level(key)
	if lv >= int(cfg["max_lv"]):
		return false
	var cost: int = get_upgrade_cost(key)
	if cyber_chips < cost:
		return false
	cyber_chips -= cost
	upgrades[key] = lv + 1
	chips_changed.emit(cyber_chips)
	upgrades_changed.emit()
	save_game()
	return true

# --- 属性加成便捷查询 ---
func get_damage_multiplier() -> float:
	return 1.0 + float(get_upgrade_level("atk_boost")) * 0.10

func get_bonus_crit_rate() -> float:
	return float(get_upgrade_level("crit_boost")) * 0.05

func get_bonus_start_energy() -> float:
	return float(get_upgrade_level("start_energy")) * 12.0

func get_bonus_hp() -> float:
	return float(get_upgrade_level("max_vital")) * 20.0

func get_bonus_shield() -> float:
	return float(get_upgrade_level("max_vital")) * 10.0

func save_game() -> void:
	var data := {
		"cyber_chips": cyber_chips,
		"upgrades": upgrades,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		var d: Dictionary = parsed
		cyber_chips = int(d.get("cyber_chips", 120))
		var upg: Variant = d.get("upgrades", {})
		if upg is Dictionary:
			for k in upgrades.keys():
				if (upg as Dictionary).has(k):
					upgrades[k] = clampi(int((upg as Dictionary)[k]), 0, 5)
