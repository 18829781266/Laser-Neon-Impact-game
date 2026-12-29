extends RefCounted
class_name CampaignData
## 《霓虹冲击：Neon Breaker》25 关完整战役矩阵 (S01~S25, Tier1~Tier5) & 8 大领主 (B01~B08) 注册表
## 严格对齐 design/level_matrix.csv 与 12 关机制保鲜窗口铁律：
## - 同屏存活敌人数严格 <= 4 (demo_stage 刷怪封顶：子波可编 5 只，超出个体排队补位、
##   下一子波场上 <= 1 时增援；总人数与编成不变，绝不堆怪淹没小屏!)
## - 完整覆盖 6 大主题战场 (A01 霓虹下城 ~ A06 衔尾蛇创世反应堆) 与全部教学敌人 E01~E08

const ARENA_THEMES: Dictionary = {
	"A01": {
		"name": "A01 · 霓虹下城街区",
		"sky_tint": Color(0.95, 0.96, 1.05, 1.0),
		"rail_col": Color(0.28, 1.28, 1.35, 0.92),
		"pillar_mode": "",
	},
	"A02": {
		"name": "A02 · 重工熔铸装配厂",
		"sky_tint": Color(1.08, 0.88, 0.92, 1.0),
		"rail_col": Color(1.32, 0.62, 0.25, 0.92),
		"pillar_mode": "",
	},
	"A03": {
		"name": "A03 · 疾风磁浮列车顶",
		"sky_tint": Color(0.82, 1.04, 1.16, 1.0),
		"rail_col": Color(0.35, 1.35, 1.15, 0.95),
		"pillar_mode": "",
	},
	"A04": {
		"name": "A04 · 翡翠蜂巢升降井",
		"sky_tint": Color(0.84, 1.08, 0.96, 1.0),
		"rail_col": Color(0.24, 1.36, 0.72, 0.94),
		"pillar_mode": "EMP",
	},
	"A05": {
		"name": "A05 · 暴雨天台钟楼顶",
		"sky_tint": Color(0.82, 0.82, 1.14, 1.0),
		"rail_col": Color(0.88, 0.45, 1.38, 0.94),
		"pillar_mode": "EMP",
	},
	"A06": {
		"name": "A06 · 创世核心反应堆",
		"sky_tint": Color(1.12, 0.84, 0.98, 1.0),
		"rail_col": Color(1.36, 0.95, 0.32, 0.95),
		"pillar_mode": "POLARITY",
	},
}

const BOSS_ROSTER: Array[Dictionary] = [
	{
		"boss_id": "B01", "stage_id": "S03", "tier": 1, "arena_id": "A01",
		"name": "ARES-01 重盾破城者", "sub": "正面蜂巢巨盾 · 沸腾电容背罐 · 蛮牛撞墙硬直",
		"color": Color(0.18, 0.92, 1.0)
	},
	{
		"boss_id": "B02", "stage_id": "S06", "tier": 2, "arena_id": "A02",
		"name": "TITAN-09 霓虹粉碎者", "sub": "双武装拆解 · 破防跪姿下沉 · P2湮灭炉打断",
		"color": Color(1.0, 0.24, 0.62)
	},
	{
		"boss_id": "B03", "stage_id": "S10", "tier": 2, "arena_id": "A03",
		"name": "VALKYRIE-07 苍穹裂风使", "sub": "六翼等离子光羽 · 天坠断罪枪黄●迎面弹反坠机",
		"color": Color(1.0, 0.86, 0.18)
	},
	{
		"boss_id": "B04", "stage_id": "S15", "tier": 3, "arena_id": "A04",
		"name": "ARCADIA-X 神圣蜂巢母舰", "sub": "绿✚三角矩阵断链反噬 · 子机黄球折返 · V字剪刀激光",
		"color": Color(0.16, 0.96, 0.56)
	},
	{
		"boss_id": "B05", "stage_id": "S18", "tier": 4, "arena_id": "A05",
		"name": "KAGERO-ZERO 影流剑圣·零式", "sub": "银白镜面见切架势[绕] · 紫◆锁喉破霸 · 黑白时停拔刀",
		"color": Color(0.84, 0.32, 1.0)
	},
	{
		"boss_id": "B06", "stage_id": "S20", "tier": 4, "arena_id": "A05",
		"name": "CHRONOS-IV 时空裁决官", "sub": "十二刻度黄金星盘 · 天顶重力反转锚罩 · 停滞钟摆黄轮",
		"color": Color(1.0, 0.78, 0.24)
	},
	{
		"boss_id": "B07", "stage_id": "S23", "tier": 5, "arena_id": "A06",
		"name": "SURTR-08 炼狱熔炉巨神", "sub": "四臂炎魔 · 液氮散热阀热冲击冰封 · 双拍[蓝➔红]读招",
		"color": Color(1.0, 0.44, 0.14)
	},
	{
		"boss_id": "B08", "stage_id": "S25", "tier": 5, "arena_id": "A06",
		"name": "OUROBOROS-Ω 衔尾蛇神明核心", "sub": "双十节游动机械巨蛇 · 自适应双相位 · 终焉三拍[蓝➔紫➔黄]",
		"color": Color(0.28, 0.98, 1.0)
	},
]

const STAGES: Dictionary = {
	# ================= TIER 1 (S01 ~ S05): 全战区双波次高密度爽快刷怪 (单关 30~42 敌!) =================
	"S01": {
		"tier": 1, "arena_id": "A01", "title": "S01 · 霓虹前哨突入", "teach": "基础射击挥刀 · 肃清无人机与前哨盾兵",
		"hp_mult": 0.95, "boss_id": "",
		"waves": [
			[["E01", "E01", "E02", "E01", "E01"], ["E01", "E02", "E01", "E01"]],
			[["E01", "E02", "E01", "E02", "E01"], ["E02", "E01", "E01", "E02"]],
			[["E02", "E01", "E03", "E01", "E02"], ["E01", "E02", "E01", "E01"]],
			[["E02", "E03", "E02", "E01", "E01"], ["E03", "E02", "E01", "E02", "E01"]],
		]
	},
	"S02": {
		"tier": 1, "arena_id": "A01", "title": "S02 · 暗巷防暴封锁线", "teach": "正面盾牌减伤 · 滑铲绕后双倍破韧",
		"hp_mult": 1.0, "boss_id": "",
		"waves": [
			[["E01", "E02", "E01", "E02", "E01"], ["E02", "E01", "E02", "E01"]],
			[["E02", "E02", "E01", "E01", "E02"], ["E03", "E01", "E02", "E01"]],
			[["E02", "E03", "E01", "E02", "E01"], ["E03", "E02", "E01", "E02"]],
			[["E03", "E02", "E02", "E01", "E01"], ["E03", "E02", "E03", "E01", "E01"]],
		]
	},
	"S03": {
		"tier": 1, "arena_id": "A01", "title": "S03 · 破城重盾守门战", "teach": "BOSS B01 · 引诱冲锋撞墙拆背罐",
		"hp_mult": 1.0, "boss_id": "B01",
		"waves": [
			[["E01", "E01", "E02", "E01", "E02"], ["E01", "E02", "E01", "E01"]],
			[["E02", "E01", "E02", "E01", "E02"], ["E03", "E01", "E02", "E01"]],
			[["E03", "E02", "E01", "E02", "E01"], ["E03", "E02", "E01", "E01"]],
			[],
		]
	},
	"S04": {
		"tier": 1, "arena_id": "A02", "title": "S04 · 熔铸高架传送带", "teach": "传送带立体机动 · 瞬步忍者与迫击炮群",
		"hp_mult": 1.05, "boss_id": "",
		"waves": [
			[["E01", "E03", "E01", "E02", "E01"], ["E03", "E01", "E02", "E01"]],
			[["E02", "E01", "E05", "E01", "E02"], ["E05", "E02", "E01", "E01"]],
			[["E03", "E05", "E01", "E02", "E01"], ["E03", "E05", "E02", "E01"]],
			[["E03", "E03", "E02", "E05", "E01"], ["E05", "E03", "E02", "E01", "E01"]],
		]
	},
	"S05": {
		"tier": 1, "arena_id": "A02", "title": "S05 · 等离子爆破管网", "teach": "迫击炮火力封锁 · 连环油桶引爆",
		"hp_mult": 1.08, "boss_id": "",
		"waves": [
			[["E05", "E01", "E02", "E01", "E05"], ["E02", "E01", "E05", "E01"]],
			[["E05", "E02", "E01", "E03", "E01"], ["E05", "E02", "E01", "E02"]],
			[["E03", "E05", "E02", "E01", "E05"], ["E03", "E02", "E05", "E01"]],
			[["E03", "E05", "E05", "E02", "E01"], ["E02", "E03", "E05", "E03", "E01"]],
		]
	},

	# ================= TIER 2 (S06 ~ S10): 部件拆解、体势打断与高密度交叉火力 =================
	"S06": {
		"tier": 2, "arena_id": "A02", "title": "S06 · 泰坦重工总装车间", "teach": "BOSS B02 · 双武装拆解与湮灭炮打断",
		"hp_mult": 1.10, "boss_id": "B02",
		"waves": [
			[["E01", "E02", "E05", "E01", "E02"], ["E01", "E05", "E02", "E01"]],
			[["E03", "E02", "E05", "E01", "E01"], ["E02", "E05", "E03", "E01"]],
			[["E03", "E02", "E05", "E01", "E03"], ["E03", "E02", "E01", "E05"]],
			[],
		]
	},
	"S07": {
		"tier": 2, "arena_id": "A03", "title": "S07 · 磁浮导轨黄光试炼", "teach": "磁轨铳兵小队 · 光矛弹反与近身突击",
		"hp_mult": 1.12, "boss_id": "",
		"waves": [
			[["E04", "E01", "E02", "E01", "E04"], ["E04", "E01", "E02", "E01"]],
			[["E02", "E04", "E01", "E04", "E01"], ["E03", "E04", "E01", "E02"]],
			[["E02", "E04", "E04", "E05", "E01"], ["E03", "E04", "E02", "E01"]],
			[["E03", "E04", "E02", "E05", "E01"], ["E04", "E03", "E04", "E02", "E01"]],
		]
	},
	"S08": {
		"tier": 2, "arena_id": "A03", "title": "S08 · 疾风车顶交叉火力", "teach": "弹反后排黄矛轰碎前排重盾防线",
		"hp_mult": 1.15, "boss_id": "",
		"waves": [
			[["E02", "E04", "E05", "E01", "E02"], ["E04", "E05", "E01", "E02"]],
			[["E03", "E04", "E01", "E02", "E04"], ["E03", "E05", "E04", "E01"]],
			[["E02", "E02", "E04", "E05", "E01"], ["E03", "E04", "E02", "E05"]],
			[["E03", "E04", "E05", "E02", "E01"], ["E03", "E04", "E05", "E03", "E01"]],
		]
	},
	"S09": {
		"tier": 2, "arena_id": "A03", "title": "S09 · 苍穹护航突击群", "teach": "空地协同高密火力压迫",
		"hp_mult": 1.18, "boss_id": "",
		"waves": [
			[["E01", "E01", "E04", "E03", "E02"], ["E01", "E04", "E05", "E01"]],
			[["E05", "E04", "E02", "E03", "E01"], ["E04", "E02", "E05", "E01"]],
			[["E03", "E04", "E04", "E01", "E02"], ["E03", "E05", "E04", "E01"]],
			[["E03", "E03", "E04", "E05", "E01"], ["E05", "E04", "E03", "E02", "E01"]],
		]
	},
	"S10": {
		"tier": 2, "arena_id": "A03", "title": "S10 · 裂风女武神降临", "teach": "BOSS B03 · 天坠螺旋枪交锋坠机",
		"hp_mult": 1.18, "boss_id": "B03",
		"waves": [
			[["E04", "E01", "E02", "E01", "E04"], ["E02", "E04", "E01", "E05"]],
			[["E05", "E04", "E03", "E01", "E02"], ["E03", "E04", "E05", "E01"]],
			[["E02", "E04", "E03", "E05", "E01"], ["E03", "E04", "E02", "E01"]],
			[],
		]
	},

	# ================= TIER 3 (S11 ~ S15): 护盾供能无人机、重装军团与猎犬混编 =================
	"S11": {
		"tier": 3, "arena_id": "A04", "title": "S11 · 翡翠信标共生网", "teach": "优先击落护盾信标无人机引爆EMP反噬",
		"hp_mult": 1.22, "boss_id": "",
		"waves": [
			[["E02", "E06", "E01", "E02", "E01"], ["E02", "E06", "E04", "E01"]],
			[["E03", "E06", "E04", "E01", "E02"], ["E05", "E06", "E02", "E01"]],
			[["E02", "E02", "E06", "E04", "E01"], ["E03", "E06", "E05", "E01"]],
			[["E03", "E02", "E06", "E05", "E01"], ["E04", "E06", "E03", "E02", "E01"]],
		]
	},
	"S12": {
		"tier": 3, "arena_id": "A04", "title": "S12 · 蜂巢升降井阻击", "teach": "击发场地 EMP断链桩 震碎护盾编队",
		"hp_mult": 1.25, "boss_id": "",
		"waves": [
			[["E05", "E02", "E06", "E01", "E04"], ["E02", "E06", "E05", "E01"]],
			[["E04", "E03", "E06", "E02", "E01"], ["E03", "E05", "E04", "E01"]],
			[["E05", "E04", "E02", "E06", "E01"], ["E03", "E06", "E04", "E02"]],
			[["E03", "E03", "E06", "E05", "E04"], ["E05", "E04", "E06", "E03", "E02"]],
		]
	},
	"S13": {
		"tier": 3, "arena_id": "A04", "title": "S13 · 紫电猎犬突袭战", "teach": "磁链猎犬群袭 · 闪避飞扑反打硬直",
		"hp_mult": 1.26, "boss_id": "",
		"waves": [
			[["E07", "E01", "E02", "E01", "E04"], ["E07", "E02", "E01", "E01"]],
			[["E07", "E04", "E02", "E01", "E05"], ["E07", "E03", "E01", "E04"]],
			[["E07", "E06", "E05", "E02", "E01"], ["E07", "E04", "E06", "E01"]],
			[["E07", "E03", "E04", "E02", "E01"], ["E07", "E07", "E05", "E04", "E01"]],
		]
	},
	"S14": {
		"tier": 3, "arena_id": "A04", "title": "S14 · 神圣内环卫戍队", "teach": "信标断链 + 光矛弹反 + 猎犬闪避综合实战",
		"hp_mult": 1.28, "boss_id": "",
		"waves": [
			[["E02", "E06", "E04", "E01", "E05"], ["E07", "E02", "E04", "E01"]],
			[["E07", "E05", "E04", "E02", "E01"], ["E03", "E06", "E05", "E04"]],
			[["E03", "E06", "E07", "E04", "E01"], ["E07", "E02", "E06", "E05"]],
			[["E07", "E06", "E04", "E03", "E02"], ["E07", "E03", "E05", "E04", "E06"]],
		]
	},
	"S15": {
		"tier": 3, "arena_id": "A04", "title": "S15 · 神圣蜂巢母舰决战", "teach": "BOSS B04 · 断链反噬与子机黄球折返",
		"hp_mult": 1.30, "boss_id": "B04",
		"waves": [
			[["E02", "E06", "E04", "E01", "E02"], ["E05", "E04", "E01", "E02"]],
			[["E07", "E05", "E01", "E04", "E06"], ["E03", "E07", "E04", "E01"]],
			[["E03", "E06", "E04", "E07", "E01"], ["E07", "E05", "E06", "E04"]],
			[],
		]
	},

	# ================= TIER 4 (S16 ~ S20): 远距折射狙击群、高机动猎犬与剑圣星盘 =================
	"S16": {
		"tier": 4, "arena_id": "A05", "title": "S16 · 暴雨天台折射狙杀", "teach": "相位折射狙击编队 · 突进近身破盾",
		"hp_mult": 1.34, "boss_id": "",
		"waves": [
			[["E08", "E01", "E02", "E04", "E01"], ["E08", "E03", "E02", "E01"]],
			[["E08", "E07", "E01", "E05", "E02"], ["E08", "E04", "E07", "E01"]],
			[["E08", "E06", "E04", "E02", "E01"], ["E08", "E07", "E05", "E04"]],
			[["E08", "E07", "E03", "E06", "E04"], ["E08", "E07", "E04", "E03", "E05"]],
		]
	},
	"S17": {
		"tier": 4, "arena_id": "A05", "title": "S17 · 影流暗杀演武场", "teach": "高频忍者与猎犬围猎 · 剑圣战前热身",
		"hp_mult": 1.36, "boss_id": "",
		"waves": [
			[["E03", "E07", "E04", "E01", "E03"], ["E07", "E04", "E02", "E01"]],
			[["E08", "E03", "E05", "E07", "E01"], ["E03", "E08", "E04", "E05"]],
			[["E07", "E07", "E06", "E04", "E01"], ["E08", "E03", "E07", "E02"]],
			[["E08", "E07", "E03", "E04", "E05"], ["E08", "E07", "E03", "E06", "E04"]],
		]
	},
	"S18": {
		"tier": 4, "arena_id": "A05", "title": "S18 · 雨夜影流剑圣对决", "teach": "BOSS B05 · 银白见切架势绕背/E雷破招",
		"hp_mult": 1.38, "boss_id": "B05",
		"waves": [
			[["E03", "E04", "E01", "E02", "E03"], ["E07", "E04", "E01", "E02"]],
			[["E07", "E08", "E01", "E05", "E04"], ["E03", "E08", "E02", "E01"]],
			[["E03", "E07", "E06", "E08", "E04"], ["E07", "E03", "E05", "E04"]],
			[],
		]
	},
	"S19": {
		"tier": 4, "arena_id": "A05", "title": "S19 · 星盘钟楼外围回廊", "teach": "双折射狙击交叉封锁 · 中近距游走压制",
		"hp_mult": 1.40, "boss_id": "",
		"waves": [
			[["E08", "E04", "E02", "E05", "E01"], ["E08", "E03", "E04", "E02"]],
			[["E08", "E06", "E07", "E04", "E01"], ["E08", "E05", "E07", "E02"]],
			[["E08", "E08", "E05", "E02", "E01"], ["E07", "E06", "E04", "E03"]],
			[["E07", "E08", "E06", "E05", "E04"], ["E08", "E08", "E07", "E04", "E03"]],
		]
	},
	"S20": {
		"tier": 4, "arena_id": "A05", "title": "S20 · 时空星盘裁决圣殿", "teach": "BOSS B06 · 重力反转青色锚罩 & 悬停钟摆",
		"hp_mult": 1.42, "boss_id": "B06",
		"waves": [
			[["E08", "E04", "E01", "E02", "E05"], ["E07", "E04", "E02", "E01"]],
			[["E07", "E06", "E05", "E08", "E01"], ["E03", "E07", "E04", "E05"]],
			[["E08", "E07", "E04", "E06", "E03"], ["E08", "E05", "E07", "E04"]],
			[],
		]
	},

	# ================= TIER 5 (S21 ~ S25): 终局重装精英潮与创世双王 =================
	"S21": {
		"tier": 5, "arena_id": "A06", "title": "S21 · 核心熔炉双拍前奏", "teach": "进化双拍折射狙击群 · 高强度突围",
		"hp_mult": 1.46, "boss_id": "", "dual_beat_snipers": true,
		"waves": [
			[["E08", "E02", "E04", "E05", "E01"], ["E08", "E07", "E02", "E01"]],
			[["E08", "E07", "E05", "E04", "E02"], ["E08", "E03", "E06", "E04"]],
			[["E08", "E06", "E04", "E07", "E05"], ["E08", "E07", "E03", "E04"]],
			[["E08", "E08", "E07", "E06", "E05"], ["E07", "E08", "E06", "E04", "E03"]],
		]
	},
	"S22": {
		"tier": 5, "arena_id": "A06", "title": "S22 · 极性液冷高压走廊", "teach": "极性液冷柱实战 · 冰封减速破除精英护盾链",
		"hp_mult": 1.48, "boss_id": "", "dual_beat_snipers": true, "pillar_override": "CRYO",
		"waves": [
			[["E07", "E06", "E05", "E02", "E04"], ["E08", "E07", "E05", "E01"]],
			[["E08", "E04", "E02", "E07", "E05"], ["E08", "E06", "E03", "E04"]],
			[["E07", "E08", "E06", "E05", "E04"], ["E07", "E03", "E08", "E02"]],
			[["E07", "E07", "E08", "E06", "E05"], ["E08", "E07", "E06", "E05", "E04"]],
		]
	},
	"S23": {
		"tier": 5, "arena_id": "A06", "title": "S23 · 炼狱炎魔锻造炉心", "teach": "BOSS B07 · 液冷柱/散热阀热冲击冰封 & 双拍重斩",
		"hp_mult": 1.50, "boss_id": "B07", "dual_beat_snipers": true, "pillar_override": "CRYO",
		"waves": [
			[["E05", "E04", "E02", "E07", "E01"], ["E08", "E05", "E02", "E04"]],
			[["E07", "E06", "E05", "E04", "E03"], ["E08", "E07", "E05", "E02"]],
			[["E08", "E07", "E04", "E06", "E05"], ["E08", "E07", "E03", "E04"]],
			[],
		]
	},
	"S24": {
		"tier": 5, "arena_id": "A06", "title": "S24 · 衔尾蛇禁卫审判庭", "teach": "全精英军团终极混编 · 终战前最后的试炼",
		"hp_mult": 1.52, "boss_id": "", "dual_beat_snipers": true,
		"waves": [
			[["E08", "E06", "E07", "E04", "E05"], ["E08", "E07", "E03", "E02"]],
			[["E08", "E05", "E04", "E03", "E07"], ["E08", "E06", "E05", "E04"]],
			[["E07", "E06", "E08", "E05", "E03"], ["E08", "E07", "E06", "E04"]],
			[["E08", "E07", "E06", "E05", "E04"], ["E08", "E07", "E08", "E06", "E03"]],
		]
	},
	"S25": {
		"tier": 5, "arena_id": "A06", "title": "S25 · 创世终章：衔尾蛇神明", "teach": "FINAL BOSS B08 · 双蛇破相 & 终焉三拍审判",
		"hp_mult": 1.55, "boss_id": "B08", "dual_beat_snipers": true,
		"waves": [
			[["E08", "E04", "E02", "E07", "E05"], ["E08", "E03", "E04", "E02"]],
			[["E07", "E06", "E05", "E08", "E04"], ["E07", "E08", "E05", "E03"]],
			[["E08", "E07", "E06", "E05", "E04"], ["E08", "E07", "E06", "E03"]],
			[],
		]
	},
}

static func get_ordered_stage_ids() -> Array[String]:
	var out: Array[String] = []
	for i in range(1, 26):
		out.append("S%02d" % i)
	return out

static func get_stage_config(stage_id: String) -> Dictionary:
	if STAGES.has(stage_id):
		return STAGES[stage_id]
	return STAGES["S01"]

static func get_next_stage_id(stage_id: String) -> String:
	var num := int(stage_id.trim_prefix("S"))
	if num >= 1 and num < 25:
		return "S%02d" % (num + 1)
	return ""

static func get_boss_info(boss_id: String) -> Dictionary:
	for b in BOSS_ROSTER:
		if str(b["boss_id"]) == boss_id:
			return b
	return BOSS_ROSTER[0]

static func instantiate_enemy(code: String, hp_mult: float = 1.0, dual_beat_snipers: bool = false) -> EnemyBase:
	var e: EnemyBase = null
	match code:
		"E01":
			e = SuicideDrone.new()
		"E02":
			e = HeavyShieldMech.new()
		"E03":
			e = CyberNinja.new()
		"E04":
			e = TacticalEnemies.RailgunTrooper.new()
		"E05":
			e = TacticalEnemies.PlasmaMortarTech.new()
		"E06":
			e = TacticalEnemies.AegisRelayDrone.new()
		"E07":
			e = TacticalEnemies.MagChainHound.new()
		"E08":
			var sn := TacticalEnemies.PhaseRefractSniper.new()
			sn.dual_beat_mode = dual_beat_snipers
			e = sn
		_:
			e = SuicideDrone.new()
	if e != null:
		e.set_meta("hp_scale_mult", hp_mult)
		e.set_meta("art_code", code)
		NeonArtUpgrade.attach_enemy(e, code)
	return e

static func apply_post_ready_scaling(e: EnemyBase) -> void:
	if not is_instance_valid(e) or e.is_boss:
		return
	var mult := float(e.get_meta("hp_scale_mult", 1.0))
	e.atk_mult = 1.12 * maxf(1.0, 1.0 + (mult - 1.0) * 0.90)
	if absf(mult - 1.0) > 0.01:
		e.max_hp = maxi(20, int(roundf(float(e.max_hp) * mult)))
		e.hp = e.max_hp

static func instantiate_boss(boss_id: String) -> EnemyBase:
	var boss: EnemyBase = null
	match boss_id:
		"B01":
			boss = BossesTier1To3.BossAresBastion.new()
		"B02":
			boss = BossTitanMech.new()
		"B03":
			boss = BossesTier1To3.BossTempestValkyrie.new()
		"B04":
			boss = BossesTier1To3.BossArcadiaCarrier.new()
		"B05":
			boss = BossesTier4.BossKageroZero.new()
		"B06":
			boss = BossesTier4.BossChronosArbiter.new()
		"B07":
			boss = BossesTier5.BossSurtrColossus.new()
		"B08":
			boss = BossesTier5.BossOuroborosPrime.new()
		_:
			boss = BossTitanMech.new()
	boss.set_meta("art_code", boss_id)
	boss.preapply_boss_scale(boss_id)
	NeonArtUpgrade.attach_boss(boss, boss_id)
	return boss
