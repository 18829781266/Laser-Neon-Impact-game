extends Node
## 局外赛博芯片存档与主菜单强化工坊 + 局内三选一规则质变芯片数据中心
## 自动持久化至 user://neon_breaker_save.json

signal chips_changed(new_total: int)
signal upgrades_changed

const SAVE_PATH: String = "user://neon_breaker_save.json"
const TEST_SAVE_PATH: String = "user://neon_breaker_test_save.json"
var save_path: String = SAVE_PATH # 测试可指向隔离路径，避免污染真实存档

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

# 雷恩(剑士)专属 12 张近战剑术与霸体爆发卡片 (绝不含电弧过载等枪械机制!)
const RYAN_CHIP_POOL: Array[Dictionary] = [
	{
		"id": "ryan_crimson_wave",
		"char_id": "ryan",
		"title": "绯红裂空剑气",
		"tag": "剑气质变",
		"desc": "每次挥刀额外斩出一道穿透敌群的绯红弯月剑气波，兼具远程清线与破韧能力。",
		"card_bbcode": "每次挥刀额外斩出 [color={c}][b]绯红剑气波[/b][/color]\n穿透前方敌群并附带 [color={c}][b]22[/b][/color] 点破韧"
	},
	{
		"id": "ryan_whirlwind_slash",
		"char_id": "ryan",
		"title": "疾风回天剑舞",
		"tag": "连斩质变",
		"desc": "雷恩挥刀攻速提升 30%，第 3 段重劈额外释放 360° 旋风斩切割周身并弹反黄球。",
		"card_bbcode": "太刀连斩攻速 [color={c}][b]+30%[/b][/color]\n第 3 段释放 [color={c}][b]360° 旋风斩[/b][/color]"
	},
	{
		"id": "ryan_iaido_flash",
		"char_id": "ryan",
		"title": "雷影居合闪斩",
		"tag": "闪避剑技",
		"desc": "SHIFT 冲刺冷却缩短 25%，化作无敌居合穿梭并在终点瞬间暴击斩裂沿途全部敌机。",
		"card_bbcode": "冲刺化作 [color={c}][b]居合贯穿斩[/b][/color]\n沿途必暴击斩击，冷却 [color={c}][b]-25%[/b][/color]"
	},
	{
		"id": "ryan_magma_fissure",
		"char_id": "ryan",
		"title": "焦土熔岩裂地",
		"tag": "战技质变",
		"desc": "E 键裂地斩在前方地面震出 3 座喷发熔岩火柱，并留下 3.5 秒灼烧减速裂隙。",
		"card_bbcode": "[color={c}][b]E[/color] 裂地斩震出 [color={c}][b]3[/b][/color] 座熔岩火柱\n附带 [color={c}][b]3.5s[/b][/color] 地面灼烧与减速"
	},
	{
		"id": "ryan_phantom_clone",
		"char_id": "ryan",
		"title": "残影双生剑魂",
		"tag": "幻影协战",
		"desc": "第 3 段重劈与 E 战技在原地召唤绯红剑魂残影，延迟 0.22 秒追加一次高额重斩。",
		"card_bbcode": "重劈与战技召唤 [color={c}][b]剑魂残影[/b][/color]\n延迟 [color={c}][b]0.22s[/b][/color] 追加高额重斩"
	},
	{
		"id": "ryan_floating_blades",
		"char_id": "ryan",
		"title": "御剑浮游飞刃",
		"tag": "飞剑护体",
		"desc": "周身环绕 3 柄纳米光剑，每 0.85 秒自动飞刺最近敌机并触发穿甲破盾伤害。",
		"card_bbcode": "周身环绕 [color={c}][b]3[/b][/color] 柄自动浮游飞剑\n定期飞刺最近敌机并无视护盾"
	},
	{
		"id": "ryan_blood_thirst",
		"char_id": "ryan",
		"title": "嗜血修罗战刃",
		"tag": "狂战续航",
		"desc": "近战刀锋与战技命中回复 5 点生命（满血转盾）；生命低于 60% 时斩击伤害 +25%。",
		"card_bbcode": "刀锋与战技命中回 [color={c}][b]5[/b][/color] 血（满转盾）\n生命低于 [color={c}][b]60%[/b][/color] 斩击伤 [color={c}][b]+25%[/b][/color]"
	},
	{
		"id": "ryan_aegis_thorns",
		"char_id": "ryan",
		"title": "金刚霸体反震",
		"tag": "重甲反击",
		"desc": "雷恩出招霸体减伤提升至 55%，且霸体受击瞬间爆发血色剑罡震波击退周围敌军。",
		"card_bbcode": "霸体减伤升至 [color={c}][b]55%[/b][/color]\n霸体受击震爆击退周身 [color={c}][b]170px[/b][/color] 敌军"
	},
	{
		"id": "ryan_parry_judgment",
		"char_id": "ryan",
		"title": "见切天罚剑罡",
		"tag": "弹反特化",
		"desc": "挥刀与升龙斩弹反判定范围 +45%，成功弹反立即重置 E 冷却并落下金色天罚剑柱！",
		"card_bbcode": "弹反范围 [color={c}][b]+45%[/b][/color] 并重置 [color={c}][b]E[/b][/color] 冷却\n成功弹反落下 [color={c}][b]天罚剑柱[/b][/color]"
	},
	{
		"id": "ryan_gravity_vortex",
		"char_id": "ryan",
		"title": "引力断空剑域",
		"tag": "聚怪控制",
		"desc": "前两段挥砍掀起剑压引力将前方小怪牵引聚拢至刀锋前，且对受牵引目标暴击率 +25%。",
		"card_bbcode": "前两段斩击产生 [color={c}][b]剑压聚怪引力[/b][/color]\n近身挥刀暴击率额外 [color={c}][b]+25%[/b][/color]"
	},
	{
		"id": "ryan_execution_guillotine",
		"char_id": "ryan",
		"title": "断头台处决印",
		"tag": "斩杀爆发",
		"desc": "对破防或生命低于 30% 的敌人斩击伤害提升至 2.35 倍；击杀敌军引发血爆并减 E 冷却 2.5 秒。",
		"card_bbcode": "对破防/残血敌伤害 [color={c}][b]2.35×[/b][/color]\n击杀爆裂并缩减战技 [color={c}][b]2.5s[/b][/color] 冷却"
	},
	{
		"id": "ryan_abyss_resonance",
		"char_id": "ryan",
		"title": "深渊冥鲸共鸣",
		"tag": "终极觉醒",
		"desc": "近战集气速度 +55% 并立回 35 点能量；释放深渊冥鲸后获得 7 秒狂暴攻速与破水剑气。",
		"card_bbcode": "近战集气 [color={c}][b]+55%[/b][/color] 并立回 [color={c}][b]35[/b][/color] 能量\n大招伤害 [color={c}][b]+30%[/b][/color] 且付与 [color={c}][b]7s[/b][/color] 狂暴"
	}
]

# 星野(女枪)专属 12 张枪械弹道、无人机与重火力卡片
const HOSHINO_CHIP_POOL: Array[Dictionary] = [
	{
		"id": "hoshino_prism_split",
		"char_id": "hoshino",
		"title": "棱镜三叉分裂铳",
		"tag": "弹道分裂",
		"desc": "每次射击额外分裂 2 发上下斜向穿透脉冲弹，且战术步枪弹匣容量提升至 46 发！",
		"card_bbcode": "每次射击额外分裂 [color={c}][b]2[/b][/color] 发斜向穿透弹\n脉冲步枪弹匣容量升至 [color={c}][b]46[/b][/color] 发"
	},
	{
		"id": "hoshino_micro_missiles",
		"char_id": "hoshino",
		"title": "蜂巢微型追踪弹",
		"tag": "自动导弹",
		"desc": "星野每射击 5 发子弹，肩部微型蜂巢发射 2 枚弧线自动索敌小导弹追踪爆破！",
		"card_bbcode": "每射 [color={c}][b]5[/b][/color] 发自动齐射 [color={c}][b]2[/b][/color] 枚\n弧线制导微型追踪导弹"
	},
	{
		"id": "hoshino_arc_conductor",
		"char_id": "hoshino",
		"title": "电弧过载增幅器",
		"tag": "电弧专精",
		"desc": "立即装载 30 次【电弧过载】，所有脉冲弹 35% 概率触发高压连锁闪电且破盾 +50%！",
		"card_bbcode": "立即装载 [color={c}][b]30[/b][/color] 次电弧过载\n子弹 [color={c}][b]35%[/b][/color] 触发连锁闪电，破盾 [color={c}][b]+50%[/b][/color]"
	},
	{
		"id": "hoshino_rail_piercer",
		"char_id": "hoshino",
		"title": "超导磁轨穿甲芯",
		"tag": "贯穿狙击",
		"desc": "普攻脉冲弹获得 +2 次穿透且直接无视正面防暴盾，飞行距离越远伤害越高（至多 +45%）！",
		"card_bbcode": "普攻穿透 [color={c}][b]+2[/b][/color] 且无视正面护盾\n超远狙击距离增伤至高 [color={c}][b]+45%[/b][/color]"
	},
	{
		"id": "hoshino_orbit_drone",
		"char_id": "hoshino",
		"title": "浮游脉冲僚机",
		"tag": "自律火力",
		"desc": "召唤一架悬浮战术僚机跟随星野，每 0.62 秒自动点射最近敌机并协助点破黄球！",
		"card_bbcode": "部署 [color={c}][b]浮游脉冲僚机[/b][/color] 自动索敌点射\n每 [color={c}][b]0.62s[/b][/color] 开火并拦截弹反光球"
	},
	{
		"id": "hoshino_cryo_rounds",
		"char_id": "hoshino",
		"title": "绝对零度冰爆弹",
		"tag": "冰霜控场",
		"desc": "步枪弹附带 40% 寒霜减速，同一目标累计命中 6 发触发大范围冰晶爆裂与巨额削韧！",
		"card_bbcode": "子弹附带 [color={c}][b]40%[/b][/color] 减速控场\n叠满 [color={c}][b]6[/b][/color] 层引爆范围冰晶碎裂"
	},
	{
		"id": "hoshino_emp_cluster",
		"char_id": "hoshino",
		"title": "子母磁暴集束雷",
		"tag": "战技质变",
		"desc": "E 键后空翻抛射升级为 3 枚扇形集束磁暴雷，并在爆心留下 2.5 秒持续感电瘫痪力场！",
		"card_bbcode": "[color={c}][b]E[/b][/color] 战技齐射 [color={c}][b]3[/b][/color] 枚集束 EMP 雷\n留下 [color={c}][b]2.5s[/b][/color] 持续感电破盾力场"
	},
	{
		"id": "hoshino_dash_mines",
		"char_id": "hoshino",
		"title": "光学迷彩诡雷阵",
		"tag": "闪避诡雷",
		"desc": "SHIFT 滑铲冷却缩短 30%，解锁三段跳，并在起点布下 2 枚延时爆裂感应脉冲诡雷！",
		"card_bbcode": "解锁 [color={c}][b]三段跳[/b][/color]，闪避冷却 [color={c}][b]-30%[/b][/color]\n原地布下 [color={c}][b]2[/b][/color] 枚高伤脉冲诡雷"
	},
	{
		"id": "hoshino_quick_magazine",
		"char_id": "hoshino",
		"title": "量子瞬装弹鼓",
		"tag": "极速换弹",
		"desc": "换弹耗时缩短 60% 且战术滑铲瞬间立刻补满弹匣；每次换弹后前 6 发必然暴击破韧！",
		"card_bbcode": "换弹时间 [color={c}][b]-60%[/b][/color]，闪避即刻满弹\n换弹后首 [color={c}][b]6[/b][/color] 发 [color={c}][b]100%[/b][/color] 暴击"
	},
	{
		"id": "hoshino_heavy_arsenal",
		"char_id": "hoshino",
		"title": "重火军火空投舱",
		"tag": "重火特化",
		"desc": "立即装载 20 发【热熔火箭】，所有重火补给弹药量 +65% 且热熔火箭爆炸伤害 +30%！",
		"card_bbcode": "立即装载 [color={c}][b]20[/b][/color] 发高爆热熔火箭\n补给弹量 [color={c}][b]+65%[/b][/color]，火箭爆伤 [color={c}][b]+30%[/b][/color]"
	},
	{
		"id": "hoshino_nano_barrier",
		"char_id": "hoshino",
		"title": "纳米光学护盾仪",
		"tag": "护盾续航",
		"desc": "星野最大护盾 +40，每命中敌人 4 发恢复 6 点护盾（不满血优先回 4 血），有盾射速 +20%！",
		"card_bbcode": "最大护盾 [color={c}][b]+40[/b][/color]，每 [color={c}][b]4[/b][/color] 命中回 [color={c}][b]6[/b][/color] 护盾\n护盾存续期间射速提升 [color={c}][b]20%[/b][/color]"
	},
	{
		"id": "hoshino_cannon_overclock",
		"char_id": "hoshino",
		"title": "远古粒子超载炉",
		"tag": "终极超载",
		"desc": "远程集气速度 +55% 并立回 35 点能量；远古粒子炮伤害 +30% 且结束赠 28 发散射激光！",
		"card_bbcode": "远程集气 [color={c}][b]+55%[/b][/color]，立回 [color={c}][b]35[/b][/color] 能量\n粒子炮伤 [color={c}][b]+30%[/b][/color]，结束赠散射激光"
	}
]

var RUN_CHIP_POOL: Array[Dictionary] = []

# 当前单局已激活的质变芯片集合
var active_run_chips: Dictionary = {}
# 已通关关卡记录 (S01..S25 最高评级)
var cleared_stages: Dictionary = {}

func _init() -> void:
	RUN_CHIP_POOL.clear()
	RUN_CHIP_POOL.append_array(RYAN_CHIP_POOL)
	RUN_CHIP_POOL.append_array(HOSHINO_CHIP_POOL)

func get_chips_for_char(char_id: String) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for c in (RYAN_CHIP_POOL if char_id == "ryan" else HOSHINO_CHIP_POOL):
		pool.append(c)
	return pool

func mark_stage_cleared(stage_id: String, rank_str: String = "A") -> void:
	var order := {"S": 4, "A": 3, "B": 2, "C": 1}
	var old_r := str(cleared_stages.get(stage_id, ""))
	if int(order.get(rank_str, 1)) >= int(order.get(old_r, 0)):
		cleared_stages[stage_id] = rank_str
		save_game()

func is_stage_cleared(stage_id: String) -> bool:
	return cleared_stages.has(stage_id)

func get_stage_rank(stage_id: String) -> String:
	return str(cleared_stages.get(stage_id, ""))

func _ready() -> void:
	# tests/ 场景 (含未来新增入口) 或 --test-save 时默认走隔离存档，加载前切换不碰真实档
	for arg in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if arg.contains("res://tests/") or arg == "--test-save":
			save_path = TEST_SAVE_PATH
			break
	load_game()

func reset_run_chips() -> void:
	active_run_chips.clear()

func has_chip(chip_id: String) -> bool:
	return active_run_chips.has(chip_id)

func grant_run_chip(chip_id: String) -> void:
	active_run_chips[chip_id] = true

func roll_three_chips(char_id: String = "") -> Array[Dictionary]:
	var cid: String = char_id if char_id != "" else GameManager.selected_char
	var char_pool: Array[Dictionary] = get_chips_for_char(cid)
	var candidates: Array[Dictionary] = []
	for c in char_pool:
		if not active_run_chips.has(c["id"]):
			candidates.append(c)
	if candidates.size() < 3:
		candidates = char_pool.duplicate()
	candidates.shuffle()
	var res: Array[Dictionary] = []
	var used_tags: Dictionary = {}
	for c in candidates:
		var t := str(c.get("tag", ""))
		if not used_tags.has(t):
			used_tags[t] = true
			res.append(c)
			if res.size() >= 3:
				return res
	for c in candidates:
		if not res.has(c):
			res.append(c)
			if res.size() >= 3:
				break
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
		"version": 1,
		"cyber_chips": cyber_chips,
		"upgrades": upgrades,
		"cleared_stages": cleared_stages,
	}
	# 原子写：先写临时文件，旧档备份为 .bak，再改名替换；写一半崩溃不伤原档
	var tmp_path := save_path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	if FileAccess.file_exists(save_path):
		DirAccess.copy_absolute(save_path, save_path + ".bak")
	if DirAccess.rename_absolute(tmp_path, save_path) != OK:
		DirAccess.remove_absolute(save_path)
		DirAccess.rename_absolute(tmp_path, save_path)

func load_game() -> void:
	if _try_load(save_path):
		return
	_try_load(save_path + ".bak") # 主档损坏/缺失时回退备份

func _try_load(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		return false
	var d: Dictionary = parsed
	var chips_v: Variant = d.get("cyber_chips", 120)
	cyber_chips = maxi(0, int(chips_v)) if chips_v is int or chips_v is float else 120
	var cs: Variant = d.get("cleared_stages", {})
	if cs is Dictionary:
		cleared_stages = (cs as Dictionary).duplicate()
	var upg: Variant = d.get("upgrades", {})
	if upg is Dictionary:
		for k in upgrades.keys():
			var lv: Variant = (upg as Dictionary).get(k, 0)
			if lv is int or lv is float:
				upgrades[k] = clampi(int(lv), 0, 5)
	return true
