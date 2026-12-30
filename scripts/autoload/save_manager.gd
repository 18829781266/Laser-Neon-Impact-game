extends Node
## 局外赛博芯片存档与主菜单强化工坊 + 局内三选一规则质变芯片数据中心
## 自动持久化至 user://neon_breaker_save.json

signal chips_changed(new_total: int)
signal upgrades_changed

const SAVE_PATH: String = "user://neon_breaker_save.json"
const TEST_SAVE_PATH: String = "user://neon_breaker_test_save.json"
var save_path: String = SAVE_PATH # 测试可指向隔离路径，避免污染真实存档

var cyber_chips: int = 120 # 初始赠送120枚芯片方便玩家立即体验工坊强化!
var preferred_chips: Dictionary = {"hoshino": "", "ryan": ""} # 图鉴锁定的首发倾向卡

# 局外永久强化等级 (0 ~ 5级)
var upgrades: Dictionary = {
	"atk_boost": 0,     # 纳米出力增幅：每级 +10% 全伤害
	"crit_boost": 0,    # 鹰眼暴击回路：每级 +5% 暴击率
	"start_energy": 0,  # 超载预充电池：每级 +12 初始大招能量
	"max_vital": 0,     # 复合义体装甲：每级 +14 最大生命与 +7 护盾
}

const UPGRADE_CONFIG: Dictionary = {
	"atk_boost": {"name": "纳米出力增幅", "desc": "全武器与战技伤害 +10%/级", "base_cost": 50, "step_cost": 35, "max_lv": 5},
	"crit_boost": {"name": "鹰眼暴击回路", "desc": "基础暴击率 +5%/级", "base_cost": 60, "step_cost": 40, "max_lv": 5},
	"start_energy": {"name": "超载预充电池", "desc": "开局初始大招能量 +12%/级", "base_cost": 45, "step_cost": 30, "max_lv": 5},
	"max_vital": {"name": "复合义体装甲", "desc": "最大生命 +14 / 最大护盾 +7", "base_cost": 50, "step_cost": 35, "max_lv": 5},
}

# 雷恩(剑士)专属 20 张近战剑术与霸体爆发卡片 (绝不含电弧过载等枪械机制!)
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
		"card_bbcode": "[color={c}][b]E[/b][/color] 裂地斩震出 [color={c}][b]3[/b][/color] 座熔岩火柱\n附带 [color={c}][b]3.5s[/b][/color] 地面灼烧与减速"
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
	},
	{
		"id": "ryan_twin_crimson_vortex",
		"char_id": "ryan",
		"title": "双生绯红旋涡",
		"tag": "连招派生",
		"desc": "第3段重劈改为双刀回旋，释放两道交叉剑气旋涡向前推进2.5秒，旋涡内敌人持续受创并被拖向中心。",
		"card_bbcode": "第3段释放 [color={c}][b]双生剑气旋涡[/b][/color]\n推进 [color={c}][b]2.5s[/b][/color] 持续牵引并切割敌群"
	},
	{
		"id": "ryan_abyss_wave_breach",
		"char_id": "ryan",
		"title": "深渊冥鲸·破浪",
		"tag": "觉醒质变",
		"desc": "大招冥鲸跃出后额外俯冲扑咬一次，全屏横扫；冥鲸命中数每+1，大招冷却-0.3秒。",
		"card_bbcode": "冥鲸跃出后额外 [color={c}][b]俯冲扑咬[/b][/color] 横扫\n每次命中返还大招能量（约 [color={c}][b]-0.3s[/b][/color]）"
	},
	{
		"id": "ryan_soul_judgment_pillar",
		"char_id": "ryan",
		"title": "天罚镇魂柱",
		"tag": "战技质变",
		"desc": "E裂地斩改为召唤金色光柱镇压前方区域2秒，柱内敌人定身且受持续破韧，Boss定身转额外破韧。",
		"card_bbcode": "[color={c}][b]E[/b][/color] 召唤 [color={c}][b]2s[/b][/color] 金色镇魂光柱\n定身并持续破韧，Boss转额外破韧"
	},
	{
		"id": "ryan_triple_afterimage",
		"char_id": "ryan",
		"title": "三重残影步",
		"tag": "位移质变",
		"desc": "SHIFT冲刺留下3个残影，0.4秒后残影依次向最近敌人居合斩；冲刺穿过敌人时重置普攻连段。",
		"card_bbcode": "冲刺留 [color={c}][b]3[/b][/color] 个残影 [color={c}][b]0.4s[/b][/color] 后居合斩\n穿敌瞬间重置普攻连段"
	},
	{
		"id": "ryan_thorn_blood_pact",
		"char_id": "ryan",
		"title": "荆棘血契",
		"tag": "风险收益",
		"desc": "生命上限-20%，攻击+35%；击杀回血翻倍，低于30%血时攻速+40%且刀锋带血色拖尾范围+30%。",
		"card_bbcode": "血量上限 [color={c}][b]-20%[/b][/color]，攻击 [color={c}][b]+35%[/b][/color]\n低血(<30%)攻速 [color={c}][b]+40%[/b][/color] 范围 [color={c}][b]+30%[/b][/color]"
	},
	{
		"id": "ryan_gravity_collapse",
		"char_id": "ryan",
		"title": "引力剑域·塌缩",
		"tag": "聚怪控制",
		"desc": "长按普攻蓄力释放引力塌缩，将全屏小怪拉向雷恩身前并眩晕0.8秒，蓄力期间霸体。",
		"card_bbcode": "长按普攻蓄力 [color={c}][b]引力塌缩[/b][/color]（霸体）\n全屏拉怪聚拢并眩晕 [color={c}][b]0.8s[/b][/color]"
	},
	{
		"id": "ryan_thunder_counter_flash",
		"char_id": "ryan",
		"title": "雷霆断空闪",
		"tag": "弹反特化",
		"desc": "成功弹反后下一次普攻变为瞬移雷斩，直接闪现到弹反目标身后暴击；连锁最多3次。",
		"card_bbcode": "弹反后普攻变 [color={c}][b]瞬移雷斩[/b][/color]\n闪现身后必暴击，连锁至多 [color={c}][b]3[/b][/color] 次"
	},
	{
		"id": "ryan_frostfire_blades",
		"char_id": "ryan",
		"title": "冰火双极刃",
		"tag": "元素轮转",
		"desc": "普攻在冰/火间轮转：冰斩减速叠层冻结，火斩引爆冻结目标造成范围爆炸，鼓励打满连段。",
		"card_bbcode": "普攻 [color={c}][b]冰/火[/b][/color] 轮转挥斩\n冰斩叠层冻结，火斩引爆范围爆破"
	}
]

# 星野(女枪)专属 20 张枪械弹道、无人机与重火力卡片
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
		"desc": "召唤一架悬浮战术僚机跟随星野，从机腹自动发射追踪微导弹轰击敌机并协助拦截黄球！",
		"card_bbcode": "部署 [color={c}][b]浮游脉冲僚机[/b][/color] 自动索敌\n机腹发射 [color={c}][b]追踪微导弹[/b][/color] 并拦截弹反光球"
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
	},
	{
		"id": "hoshino_drone_swarm",
		"char_id": "hoshino",
		"title": "僚机·蜂群协议",
		"tag": "召唤协战",
		"desc": "僚机升级：每4秒从腹下齐射3枚跟踪导弹；僚机可被击毁，12秒后重新部署。",
		"card_bbcode": "僚机每 [color={c}][b]4s[/b][/color] 腹下齐射 [color={c}][b]3[/b][/color] 枚导弹\n可被击毁，[color={c}][b]12s[/b][/color] 后自动重部署"
	},
	{
		"id": "hoshino_scatter_shotgun",
		"char_id": "hoshino",
		"title": "扇形霰射模组",
		"tag": "弹道质变",
		"desc": "普攻改为5发扇形霰弹，近距离伤害翻倍、远距离衰减；弹匣-40%，换弹击退身前敌人。",
		"card_bbcode": "普攻变 [color={c}][b]5[/b][/color] 发霰弹，近距伤 [color={c}][b]2×[/b][/color]\n弹匣 [color={c}][b]-40%[/b][/color]，换弹击退身前敌"
	},
	{
		"id": "hoshino_weakpoint_scope",
		"char_id": "hoshino",
		"title": "弱点猎手瞄具",
		"tag": "狙击特化",
		"desc": "持续命中同一目标叠加标记，满5层下一发必暴且无视护盾并引爆标记；切目标清层。",
		"card_bbcode": "连击同目标叠 [color={c}][b]5[/b][/color] 层弱点标记\n满层必暴穿盾引爆，切目标清层"
	},
	{
		"id": "hoshino_charge_railgun",
		"char_id": "hoshino",
		"title": "磁轨蓄力炮芯",
		"tag": "蓄力玩法",
		"desc": "长按普攻蓄力发射贯穿磁轨炮，蓄力越久伤害/穿透越高，满蓄力带电弧爆炸；蓄力时移速-50%。",
		"card_bbcode": "长按蓄力发射 [color={c}][b]贯穿磁轨炮[/b][/color]\n满蓄力电弧爆炸，蓄力移速 [color={c}][b]-50%[/b][/color]"
	},
	{
		"id": "hoshino_mothership_swarm",
		"char_id": "hoshino",
		"title": "蜂群母机协议",
		"tag": "召唤协战",
		"desc": "部署母机周期性放出自爆小无人机扑向最近敌人，母机存活期间星野射速+15%。",
		"card_bbcode": "部署 [color={c}][b]蜂群母机[/b][/color] 放自爆小机\n母机存活期间射速 [color={c}][b]+15%[/b][/color]"
	},
	{
		"id": "hoshino_acid_rounds",
		"char_id": "hoshino",
		"title": "腐蚀酸雾弹",
		"tag": "持续伤害",
		"desc": "子弹附带腐蚀：敌人护甲逐层剥离（受伤+3%/层，上限10层），死亡时酸雾扩散传染周围。",
		"card_bbcode": "子弹腐蚀增伤 [color={c}][b]+3%/层[/b][/color](上限10)\n击杀引发酸雾扩散传染周围"
	},
	{
		"id": "hoshino_chrono_circuit",
		"char_id": "hoshino",
		"title": "时滞弹道回路",
		"tag": "控场",
		"desc": "子弹命中使敌人动作变慢（攻速/移速-30%）；闪避时短暂子弹时间，期间射速+60%。",
		"card_bbcode": "命中减速敌军 [color={c}][b]-30%[/b][/color]\n闪避触发子弹时间，射速 [color={c}][b]+60%[/b][/color]"
	},
	{
		"id": "hoshino_orbital_beacon",
		"char_id": "hoshino",
		"title": "轨道炮坐标信标",
		"tag": "大招联动",
		"desc": "E战技改为标记坐标，2秒后卫星轨道炮光柱轰击标记区域；标记Boss时光柱追踪其位置。",
		"card_bbcode": "[color={c}][b]E[/b][/color] 标记坐标 [color={c}][b]2s[/b][/color] 后轨道炮轰击\n标记 Boss 时光柱追踪目标"
	}
]

# 8 大流派共鸣元数据（每人 4 个流派 × 5 张卡 = 20 张/人；同流派集齐 2 张激活共鸣）
const ARCHETYPE_META: Dictionary = {
	"绯红连斩": {"char_id": "ryan", "bonus": "近战与旋涡暴击伤害 +25%", "color": Color(1.0, 0.24, 0.44)},
	"残影居合": {"char_id": "ryan", "bonus": "冲刺冷却 -15%，居合/飞剑伤害 +22%", "color": Color(0.84, 0.34, 1.0)},
	"天罚弹反": {"char_id": "ryan", "bonus": "全招式破韧效率 +25%", "color": Color(1.0, 0.82, 0.24)},
	"深渊血契": {"char_id": "ryan", "bonus": "全伤害 +15%，最大护盾 +25", "color": Color(0.42, 0.72, 1.0)},
	"蜂群召唤": {"char_id": "hoshino", "bonus": "僚机/母机与追踪导弹伤害 +30%", "color": Color(1.0, 0.32, 0.76)},
	"磁轨狙杀": {"char_id": "hoshino", "bonus": "暴击与磁轨弱点伤害 +25%", "color": Color(0.10, 0.94, 1.0)},
	"弹幕爆破": {"char_id": "hoshino", "bonus": "弹匣容量 +25%，爆炸/酸雾伤害 +20%", "color": Color(1.0, 0.56, 0.22)},
	"时空轨道": {"char_id": "hoshino", "bonus": "E冷却-20%·射击集气+25%", "color": Color(0.56, 0.96, 0.48)},
}

const CHIP_ARCHETYPE_MAP: Dictionary = {
	# 雷恩 20 张
	"ryan_crimson_wave": "绯红连斩",
	"ryan_whirlwind_slash": "绯红连斩",
	"ryan_twin_crimson_vortex": "绯红连斩",
	"ryan_frostfire_blades": "绯红连斩",
	"ryan_execution_guillotine": "绯红连斩",
	"ryan_iaido_flash": "残影居合",
	"ryan_phantom_clone": "残影居合",
	"ryan_triple_afterimage": "残影居合",
	"ryan_floating_blades": "残影居合",
	"ryan_gravity_vortex": "残影居合",
	"ryan_parry_judgment": "天罚弹反",
	"ryan_thunder_counter_flash": "天罚弹反",
	"ryan_soul_judgment_pillar": "天罚弹反",
	"ryan_magma_fissure": "天罚弹反",
	"ryan_aegis_thorns": "天罚弹反",
	"ryan_blood_thirst": "深渊血契",
	"ryan_thorn_blood_pact": "深渊血契",
	"ryan_gravity_collapse": "深渊血契",
	"ryan_abyss_resonance": "深渊血契",
	"ryan_abyss_wave_breach": "深渊血契",
	# 星野 20 张
	"hoshino_orbit_drone": "蜂群召唤",
	"hoshino_drone_swarm": "蜂群召唤",
	"hoshino_mothership_swarm": "蜂群召唤",
	"hoshino_micro_missiles": "蜂群召唤",
	"hoshino_nano_barrier": "蜂群召唤",
	"hoshino_rail_piercer": "磁轨狙杀",
	"hoshino_weakpoint_scope": "磁轨狙杀",
	"hoshino_charge_railgun": "磁轨狙杀",
	"hoshino_arc_conductor": "磁轨狙杀",
	"hoshino_quick_magazine": "磁轨狙杀",
	"hoshino_prism_split": "弹幕爆破",
	"hoshino_scatter_shotgun": "弹幕爆破",
	"hoshino_heavy_arsenal": "弹幕爆破",
	"hoshino_acid_rounds": "弹幕爆破",
	"hoshino_dash_mines": "弹幕爆破",
	"hoshino_cryo_rounds": "时空轨道",
	"hoshino_chrono_circuit": "时空轨道",
	"hoshino_emp_cluster": "时空轨道",
	"hoshino_cannon_overclock": "时空轨道",
	"hoshino_orbital_beacon": "时空轨道",
}

const NEW_CHIP_IDS: PackedStringArray = [
	"ryan_twin_crimson_vortex", "ryan_abyss_wave_breach", "ryan_soul_judgment_pillar", "ryan_triple_afterimage",
	"ryan_thorn_blood_pact", "ryan_gravity_collapse", "ryan_thunder_counter_flash", "ryan_frostfire_blades",
	"hoshino_drone_swarm", "hoshino_scatter_shotgun", "hoshino_weakpoint_scope", "hoshino_charge_railgun",
	"hoshino_mothership_swarm", "hoshino_acid_rounds", "hoshino_chrono_circuit", "hoshino_orbital_beacon",
]

# 二进化卡前置解锁映射：需先获得左侧基础卡后才会进入常规三选一池（图鉴钉选的首发卡例外）
const EVOLUTION_PREREQ_MAP: Dictionary = {
	"ryan_twin_crimson_vortex": "ryan_whirlwind_slash",
	"ryan_abyss_wave_breach": "ryan_abyss_resonance",
	"ryan_soul_judgment_pillar": "ryan_magma_fissure",
	"ryan_triple_afterimage": "ryan_phantom_clone",
	"ryan_thorn_blood_pact": "ryan_blood_thirst",
	"ryan_gravity_collapse": "ryan_gravity_vortex",
	"ryan_thunder_counter_flash": "ryan_parry_judgment",
	"hoshino_drone_swarm": "hoshino_orbit_drone",
	"hoshino_charge_railgun": "hoshino_rail_piercer",
	"hoshino_chrono_circuit": "hoshino_cryo_rounds",
	"hoshino_orbital_beacon": "hoshino_emp_cluster",
}

var RUN_CHIP_POOL: Array[Dictionary] = []
var _chip_by_id: Dictionary = {}

# 当前单局已激活的质变芯片集合
var active_run_chips: Dictionary = {}
# 已通关关卡记录 (S01..S25 最高评级)
var cleared_stages: Dictionary = {}

func _init() -> void:
	RUN_CHIP_POOL.clear()
	_chip_by_id.clear()
	for base_c in RYAN_CHIP_POOL + HOSHINO_CHIP_POOL:
		var c: Dictionary = base_c.duplicate()
		var cid := str(c["id"])
		c["archetype"] = str(CHIP_ARCHETYPE_MAP.get(cid, ""))
		c["is_new"] = NEW_CHIP_IDS.has(cid)
		RUN_CHIP_POOL.append(c)
		_chip_by_id[cid] = c

func get_chips_for_char(char_id: String) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for c in RUN_CHIP_POOL:
		if str(c.get("char_id", "")) == char_id:
			pool.append(c)
	return pool

func get_chip_by_id(chip_id: String) -> Dictionary:
	return _chip_by_id.get(chip_id, {})

func get_archetypes_for_char(char_id: String) -> Array[String]:
	var out: Array[String] = []
	for k in ARCHETYPE_META.keys():
		if str(ARCHETYPE_META[k]["char_id"]) == char_id:
			out.append(str(k))
	return out

func get_archetype_count(archetype: String) -> int:
	if archetype == "":
		return 0
	var cnt := 0
	for cid in active_run_chips.keys():
		if str(CHIP_ARCHETYPE_MAP.get(str(cid), "")) == archetype:
			cnt += 1
	return cnt

func has_archetype_synergy(archetype: String) -> bool:
	return get_archetype_count(archetype) >= 2

func get_active_synergies(char_id: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for arch in ARCHETYPE_META.keys():
		var meta: Dictionary = ARCHETYPE_META[arch]
		if char_id != "" and str(meta["char_id"]) != char_id:
			continue
		var cnt := get_archetype_count(str(arch))
		if cnt >= 2:
			out.append({
				"archetype": str(arch),
				"count": cnt,
				"bonus": str(meta["bonus"]),
				"color": meta["color"] as Color,
			})
	return out

func preview_card_synergy(card: Dictionary) -> Dictionary:
	var arch := str(card.get("archetype", CHIP_ARCHETYPE_MAP.get(str(card.get("id", "")), "")))
	if arch == "" or not ARCHETYPE_META.has(arch):
		return {"archetype": "", "after_count": 0, "will_activate": false, "bonus": "", "color": Color.WHITE}
	var cur := get_archetype_count(arch)
	var after := cur + (0 if has_chip(str(card.get("id", ""))) else 1)
	var meta: Dictionary = ARCHETYPE_META[arch]
	return {
		"archetype": arch,
		"after_count": after,
		"will_activate": after >= 2,
		"bonus": str(meta["bonus"]),
		"color": meta["color"] as Color,
	}

func set_preferred_chip(char_id: String, chip_id: String) -> void:
	if char_id != "ryan" and char_id != "hoshino":
		return
	preferred_chips[char_id] = chip_id
	save_game()

func get_preferred_chip(char_id: String) -> String:
	return str(preferred_chips.get(char_id, ""))

func mark_stage_cleared(stage_id: String, rank_str: String = "A") -> void:
	var order := {"S": 4, "A": 3, "B": 2, "C": 1}
	var old_r := str(cleared_stages.get(stage_id, ""))
	if int(order.get(rank_str, 1)) >= int(order.get(old_r, 0)):
		cleared_stages[stage_id] = rank_str
		save_game()
	if has_node("/root/TapService"):
		get_node("/root/TapService").call("on_stage_cleared", stage_id, rank_str)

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

func is_chip_unlocked_for_draft(chip_id: String) -> bool:
	return not EVOLUTION_PREREQ_MAP.has(chip_id) or active_run_chips.has(str(EVOLUTION_PREREQ_MAP[chip_id]))

func grant_run_chip(chip_id: String) -> void:
	active_run_chips[chip_id] = true
	if not get_active_synergies().is_empty() and has_node("/root/TapService"):
		get_node("/root/TapService").call("on_synergy_activated")

func roll_three_chips(char_id: String = "", exclude_ids: Array = []) -> Array[Dictionary]:
	var cid: String = char_id if char_id != "" else GameManager.selected_char
	var char_pool: Array[Dictionary] = get_chips_for_char(cid)
	var pref_id := get_preferred_chip(cid)
	var candidates: Array[Dictionary] = []
	for c in char_pool:
		var id_s := str(c["id"])
		if not active_run_chips.has(id_s) and not exclude_ids.has(id_s) and (is_chip_unlocked_for_draft(id_s) or id_s == pref_id):
			candidates.append(c)
	if candidates.size() < 3:
		candidates.clear()
		for c in char_pool:
			var id_s2 := str(c["id"])
			if not active_run_chips.has(id_s2) and (is_chip_unlocked_for_draft(id_s2) or id_s2 == pref_id):
				candidates.append(c)
	if candidates.size() < 3:
		candidates = char_pool.duplicate()
	candidates.shuffle()

	var res: Array[Dictionary] = []
	var used_tags: Dictionary = {}

	# 1. 若玩家在图鉴锁定了该角色的首发倾向卡且尚未装备，优先放入第 1 槽
	if pref_id != "" and not active_run_chips.has(pref_id) and not exclude_ids.has(pref_id):
		for c in candidates:
			if str(c["id"]) == pref_id:
				res.append(c)
				used_tags[str(c.get("tag", ""))] = true
				break

	for c in candidates:
		if res.has(c):
			continue
		var t := str(c.get("tag", ""))
		if not used_tags.has(t):
			used_tags[t] = true
			res.append(c)
			if res.size() >= 3:
				break
	if res.size() < 3:
		for c in candidates:
			if not res.has(c):
				res.append(c)
				if res.size() >= 3:
					break

	# 2. 若本局已装备 >=1 张卡且抽到的 3 张均无同流派共鸣，尝试替换末槽为共鸣候选卡
	if not active_run_chips.is_empty() and res.size() >= 3:
		var has_syn := false
		for c in res:
			if get_archetype_count(str(c.get("archetype", ""))) >= 1:
				has_syn = true
				break
		if not has_syn:
			for c in candidates:
				if not res.has(c) and get_archetype_count(str(c.get("archetype", ""))) >= 1:
					res[2] = c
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
	return float(get_upgrade_level("max_vital")) * 14.0

func get_bonus_shield() -> float:
	return float(get_upgrade_level("max_vital")) * 7.0

func save_game() -> void:
	var data := {
		"version": 1,
		"cyber_chips": cyber_chips,
		"upgrades": upgrades,
		"cleared_stages": cleared_stages,
		"preferred_chips": preferred_chips,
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
	if save_path != TEST_SAVE_PATH and has_node("/root/TapService"):
		get_node("/root/TapService").call("sync_save_to_cloud", data)

## 云存档单向只升不降合并：绝不覆盖本地更高进度
func merge_cloud_data(d: Dictionary) -> bool:
	var changed := false
	var chips_v: Variant = d.get("cyber_chips", 0)
	if chips_v is int or chips_v is float:
		var remote_chips := maxi(0, int(chips_v))
		if remote_chips > cyber_chips:
			cyber_chips = remote_chips
			changed = true
	var upg: Variant = d.get("upgrades", {})
	if upg is Dictionary:
		for k in upgrades.keys():
			var lv_v: Variant = (upg as Dictionary).get(k, 0)
			if lv_v is int or lv_v is float:
				var remote_lv := clampi(int(lv_v), 0, 5)
				if remote_lv > int(upgrades[k]):
					upgrades[k] = remote_lv
					changed = true
	var order := {"S": 4, "A": 3, "B": 2, "C": 1}
	var cs: Variant = d.get("cleared_stages", {})
	if cs is Dictionary:
		for sid in (cs as Dictionary).keys():
			var rr := str((cs as Dictionary)[sid])
			var lr := str(cleared_stages.get(sid, ""))
			if int(order.get(rr, 0)) > int(order.get(lr, 0)):
				cleared_stages[sid] = rr
				changed = true
	var pref: Variant = d.get("preferred_chips", {})
	if pref is Dictionary:
		for k in ["hoshino", "ryan"]:
			if str(preferred_chips.get(k, "")) == "" and str((pref as Dictionary).get(k, "")) != "":
				preferred_chips[k] = str((pref as Dictionary)[k])
				changed = true
	if changed:
		chips_changed.emit(cyber_chips)
		upgrades_changed.emit()
		save_game()
	return changed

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
	var pref: Variant = d.get("preferred_chips", {})
	if pref is Dictionary:
		for k in ["hoshino", "ryan"]:
			preferred_chips[k] = str((pref as Dictionary).get(k, ""))
	var upg: Variant = d.get("upgrades", {})
	if upg is Dictionary:
		for k in upgrades.keys():
			var lv: Variant = (upg as Dictionary).get(k, 0)
			if lv is int or lv is float:
				upgrades[k] = clampi(int(lv), 0, 5)
	return true
