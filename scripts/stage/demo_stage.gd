extends Node2D
## 《霓虹冲击：Neon Breaker》一镜到底 4 战区立体双岔路长卷轴关卡 (6400px)
## Zone 1: 街头前哨 (0..1600) -> 芯片三选一 #1 -> GO >>
## Zone 2: 立体双岔路 (1600..3400: 上层传送带高架连廊 vs 下层爆破管网+技师救援) -> 芯片三选一 #2 -> GO >>
## Zone 3: 精英重装防线 (3400..5000: 赛博忍者+持盾兵混编) -> 芯片三选一 #3 -> GO >>
## Zone 4: 关底巨型机甲决战 (5000..6400: TITAN-09 霓虹粉碎者 双部件破坏+P2核心体势打断)

const TEX_BG := preload("res://assets/env/bg_cyber_city.png")
const TEX_GIRDER := preload("res://assets/env/tile_girder.png")
const TEX_PLATFORM := preload("res://assets/env/platform_slab.png")
const TEX_PILLAR := preload("res://assets/env/prop_pillar.png")
const TEX_GANTRY := preload("res://assets/env/fg_gantry.png")

const STAGE_WIDTH: float = 6400.0
const FLOOR_Y: float = 620.0
const ZONE_RIGHTS: Array[float] = [1600.0, 3400.0, 5000.0, 6400.0]
const ZONE_TRIGGERS: Array[float] = [100.0, 1730.0, 3540.0, 5240.0]

var player: PlayerController
var camera: Camera2D
var hud: GameHud
var cutin_layer: UltimateCutIn
var chip_modal: ChipSelectModal
var vfx_layer: Node2D
var props_root: Node2D
var enemies_root: Node2D

var _gate_nodes: Array[StaticBody2D] = []
var _left_lock_wall: StaticBody2D

var _current_zone: int = 0 # 0..3
var _zone_combat_active: bool = false
var _waiting_chip_choice: bool = false
var _stage_finished: bool = false

var _target_cam_left: float = 0.0
var _target_cam_right: float = 1600.0

var _shake_strength: float = 0.0
var _shake_decay: float = 10.0
var _shake_phase: float = 0.0
var _pending_ult_pos: Vector2 = Vector2.ZERO
var _pending_ult_facing: float = 1.0

func _ready() -> void:
	GameManager.reset_stage_stats()
	GameManager.in_combat_stage = true
	AudioSynth.set_boss_bgm(false, 1.0)
	GameManager.shake_requested.connect(_on_shake_requested)

	_setup_neon_glow_environment()
	_build_parallax_and_stage_geometry()
	_spawn_player_and_camera()
	_populate_stage_interactables()
	_setup_ui_layers()

	# 进入 Zone 1 街头前哨战!
	_activate_zone(0)

func _process(delta: float) -> void:
	# 平滑过渡 Camera2D 左右锁屏边界
	if is_instance_valid(camera):
		camera.limit_left = int(move_toward(float(camera.limit_left), _target_cam_left, 1800.0 * delta))
		camera.limit_right = int(move_toward(float(camera.limit_right), _target_cam_right, 1800.0 * delta))

		if _shake_strength > 0.08:
			# 反相交替阻尼微震：确保轻微震度(5~6px)每一帧都有清晰可感知的弹性位移，不发虚也不眩晕!
			_shake_phase += PI + randf_range(-0.75, 0.75)
			camera.offset = Vector2.from_angle(_shake_phase) * _shake_strength
			_shake_strength = move_toward(_shake_strength, 0.0, _shake_decay * delta)
		else:
			camera.offset = Vector2.ZERO

	if _stage_finished:
		return

	if _zone_combat_active:
		# 检测当前锁屏战区敌军是否全灭
		if get_tree().get_nodes_in_group("enemies").size() == 0:
			_on_zone_cleared(_current_zone)
	else:
		# 玩家跟随 GO >> 箭头向右推进进入下一战区触发线 (芯片选择悬浮窗不暂停也不阻断推进!)
		if _current_zone + 1 < ZONE_TRIGGERS.size():
			if player.global_position.x >= ZONE_TRIGGERS[_current_zone + 1]:
				hud.hide_go_prompt()
				_activate_zone(_current_zone + 1)

func _unhandled_input(_event: InputEvent) -> void:
	# 暂停菜单与 BGM 快捷键统一由 GameHud (PROCESS_MODE_ALWAYS) 接管，确保暂停状态下按 ESC 可丝滑恢复!
	pass

func _setup_neon_glow_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_intensity = 0.72
	env.glow_bloom = 0.14
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 0.96
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.07
	we.environment = env
	add_child(we)

func _build_parallax_and_stage_geometry() -> void:
	var para := ParallaxBackground.new()
	var layer_sky := ParallaxLayer.new()
	layer_sky.motion_scale = Vector2(0.32, 0.0)
	layer_sky.motion_mirroring = Vector2(1536.0, 0.0)
	var sky_sp := Sprite2D.new()
	sky_sp.texture = TEX_BG
	sky_sp.centered = false
	sky_sp.position = Vector2(0.0, 0.0)
	# 将 1536x768 全景赛博工业夜空与 C-14 工厂完美映射至 y=0..628 地面线上方!
	sky_sp.scale = Vector2(1.0, 628.0 / 768.0)
	sky_sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	layer_sky.add_child(sky_sp)
	para.add_child(layer_sky)
	add_child(para)

	# 地面漂浮工业蒸汽雾与赛博霓虹微尘层 (营造原画深邃景深氛围!)
	var atmos := CyberStageAtmosphere.new()
	atmos.stage_w = STAGE_WIDTH
	atmos.floor_y = FLOOR_Y
	atmos.z_index = -4
	add_child(atmos)

	# 沿途重工 X 型钢梁警示立柱 (带发光青蓝能量槽)
	for px in [430, 960, 1500, 2120, 2740, 3300, 3980, 4560, 5220, 5920]:
		var prop := Sprite2D.new()
		prop.texture = TEX_PILLAR
		prop.centered = false
		prop.position = Vector2(float(px), FLOOR_Y - 266.0)
		prop.z_index = -3
		prop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(prop)

		# 立柱中央青色能量灯槽柔光晕
		var slot_glow := ColorRect.new()
		slot_glow.position = Vector2(float(px) + 52.0, FLOOR_Y - 165.0)
		slot_glow.size = Vector2(32.0, 56.0)
		slot_glow.color = Color(0.0, 0.94, 1.0, 0.14)
		slot_glow.z_index = -2
		add_child(slot_glow)

	# 主钢铁地面与最左/最右边界墙
	var world_body := StaticBody2D.new()
	world_body.collision_layer = 8
	world_body.collision_mask = 0
	add_child(world_body)

	var floor_col := CollisionShape2D.new()
	var floor_rect := RectangleShape2D.new()
	floor_rect.size = Vector2(STAGE_WIDTH + 600.0, 120.0)
	floor_col.shape = floor_rect
	floor_col.position = Vector2(STAGE_WIDTH * 0.5, FLOOR_Y + 60.0)
	world_body.add_child(floor_col)

	for x in range(-256, int(STAGE_WIDTH) + 512, 512):
		var fx: float = float(x)
		# 地面上方青色导轨环境漫射微光 (置于角色与道具后方，绝不遮挡人物脚部)
		var surf_glow := ColorRect.new()
		surf_glow.position = Vector2(fx, FLOOR_Y - 12.0)
		surf_glow.size = Vector2(512.0, 12.0)
		surf_glow.color = Color(0.04, 0.96, 0.98, 0.13)
		surf_glow.z_index = -1
		add_child(surf_glow)

		var g := Sprite2D.new()
		g.texture = TEX_GIRDER
		g.centered = false
		g.position = Vector2(fx, FLOOR_Y - 3.0)
		g.z_index = 3
		g.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(g)

		# 顶部超亮青蓝激光导轨高光边 (触发 HDR Bloom!)
		var neon_strip := ColorRect.new()
		neon_strip.position = Vector2(fx, FLOOR_Y - 2.0)
		neon_strip.size = Vector2(512.0, 2.5)
		neon_strip.color = Color(0.32, 1.32, 1.36, 0.92)
		neon_strip.z_index = 4
		add_child(neon_strip)

	# 高耸重工龙门钢架与垂挂线缆灯组：严格置于远中景层 (z_index = -5)，绝不遮挡人物、敌人、跳台与道具!
	for gx in [-18.0, 1625.0, 3425.0, 5025.0, 6240.0]:
		var gan := Sprite2D.new()
		gan.texture = TEX_GANTRY
		gan.centered = false
		gan.position = Vector2(gx, -2.0)
		gan.modulate = Color(0.84, 0.86, 0.96, 0.92)
		gan.z_index = -5
		gan.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(gan)

	for wall_x in [24.0, STAGE_WIDTH - 24.0]:
		var wcol := CollisionShape2D.new()
		var wrect := RectangleShape2D.new()
		wrect.size = Vector2(48.0, 900.0)
		wcol.shape = wrect
		wcol.position = Vector2(wall_x, 320.0)
		world_body.add_child(wcol)

	# 动态左锁屏防退激光墙
	_left_lock_wall = _create_laser_gate(16.0, Color(0.0, 0.95, 1.0, 0.35))
	add_child(_left_lock_wall)

	# 战区右端电磁封锁门 (清完该战区自动降下!)
	for gx in [1584.0, 3384.0, 4984.0]:
		var gate := _create_laser_gate(gx, Color(1.0, 0.16, 0.54, 0.65))
		_gate_nodes.append(gate)
		add_child(gate)

	# --- 各战区固定跳台布局 ---
	# Zone 1 跳台
	_create_jump_platform(Vector2(540, 465), 270.0)
	_create_jump_platform(Vector2(1080, 390), 290.0)

	# Zone 2 分岔路引导路牌 + 踏板跳台 (上层传送带在 _populate_stage_interactables 中绑定 player!)
	_build_branch_signpost(Vector2(1665, FLOOR_Y - 175))
	_create_jump_platform(Vector2(1790, 455), 220.0)
	_create_jump_platform(Vector2(3210, 445), 220.0)

	# Zone 3 重装防线高低战术平台
	_create_jump_platform(Vector2(3820, 460), 280.0)
	_create_jump_platform(Vector2(4240, 360), 320.0)
	_create_jump_platform(Vector2(4660, 460), 280.0)

	# Zone 4 关底泰坦机甲决战双层规避跳台 (用于跃过横扫激光与地面毁灭冲击波!)
	_create_jump_platform(Vector2(5410, 455), 260.0)
	_create_jump_platform(Vector2(5740, 360), 260.0)

	props_root = Node2D.new()
	props_root.name = "PropsRoot"
	props_root.z_index = 6
	add_child(props_root)

	enemies_root = Node2D.new()
	enemies_root.name = "EnemiesRoot"
	enemies_root.z_index = 10
	add_child(enemies_root)

	vfx_layer = Node2D.new()
	vfx_layer.name = "VfxLayer"
	add_child(vfx_layer)
	VfxManager.vfx_root = vfx_layer

func _create_laser_gate(x_pos: float, col: Color) -> StaticBody2D:
	var sb := StaticBody2D.new()
	sb.position = Vector2(x_pos, 0.0)
	sb.collision_layer = 8
	sb.collision_mask = 0
	var cs := CollisionShape2D.new()
	cs.name = "Col"
	var r := RectangleShape2D.new()
	r.size = Vector2(32.0, 800.0)
	cs.shape = r
	cs.position = Vector2(0.0, 320.0)
	sb.add_child(cs)

	var beam := ColorRect.new()
	beam.name = "Beam"
	beam.position = Vector2(-4.0, 0.0)
	beam.size = Vector2(8.0, FLOOR_Y)
	beam.color = col
	sb.add_child(beam)
	return sb

func _set_gate_enabled(gate: StaticBody2D, active: bool) -> void:
	if not is_instance_valid(gate):
		return
	var cs := gate.get_node("Col") as CollisionShape2D
	var bm := gate.get_node("Beam") as ColorRect
	cs.set_deferred("disabled", not active)
	bm.visible = active

func _build_branch_signpost(pos: Vector2) -> void:
	var sign_panel := Panel.new()
	sign_panel.position = pos
	sign_panel.size = Vector2(238, 92)
	sign_panel.z_index = -2
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.032, 0.052, 0.132, 0.90)
	st.border_width_left = 4
	st.border_width_top = 1
	st.border_width_right = 1
	st.border_width_bottom = 1
	st.border_color = Color(0.06, 0.95, 1.0, 0.85)
	st.corner_radius_top_right = 8
	st.corner_radius_bottom_right = 8
	sign_panel.add_theme_stylebox_override("panel", st)
	add_child(sign_panel)

	var header := Label.new()
	header.position = Vector2(12, 6)
	header.text = "// TACTICAL ROUTE 分岔路标"
	CyberUiTheme.style_num_label(header, 11, CyberUiTheme.COL_CYAN, 2)
	sign_panel.add_child(header)

	var lbl := Label.new()
	lbl.position = Vector2(12, 27)
	lbl.size = Vector2(216, 58)
	CyberUiTheme.style_label(lbl, 13, Color(0.95, 0.96, 1.0), false, 2)
	lbl.text = "▲ 上层：高架传送带 + 重火箱\n▼ 下层：高压爆破管网 + 救技师"
	sign_panel.add_child(lbl)

func _create_jump_platform(center_top: Vector2, width: float) -> void:
	var sb := StaticBody2D.new()
	sb.collision_layer = 8
	sb.collision_mask = 0
	sb.position = center_top
	sb.z_index = 2
	add_child(sb)

	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(width, 28.0)
	cs.shape = rect
	cs.position = Vector2(0.0, 14.0)
	cs.one_way_collision = true
	sb.add_child(cs)

	# 低层跳台附带工业重钢 T 型支撑立柱连接地面 (还原原画左侧低台钢柱支撑结构!)
	if center_top.y >= 445.0:
		var leg_h: float = FLOOR_Y - center_top.y - 28.0
		if leg_h > 20.0:
			var stanchion := Node2D.new()
			stanchion.z_index = -5
			sb.add_child(stanchion)
			var col_bg := ColorRect.new()
			col_bg.position = Vector2(-width * 0.22 - 14.0, 30.0)
			col_bg.size = Vector2(28.0, leg_h)
			col_bg.color = Color(0.11, 0.13, 0.21, 0.96)
			stanchion.add_child(col_bg)
			var col_rib := ColorRect.new()
			col_rib.position = Vector2(-width * 0.22 - 4.0, 30.0)
			col_rib.size = Vector2(8.0, leg_h)
			col_rib.color = Color(0.19, 0.22, 0.34, 0.96)
			stanchion.add_child(col_rib)
			var col_led := ColorRect.new()
			col_led.position = Vector2(-width * 0.22 - 1.5, 48.0)
			col_led.size = Vector2(3.0, minf(36.0, leg_h * 0.35))
			col_led.color = Color(1.0, 0.22, 0.62, 0.85)
			stanchion.add_child(col_led)

	# 顶部青色能量漫射微光
	var top_glow := ColorRect.new()
	top_glow.position = Vector2(-width * 0.5 + 4.0, -9.0)
	top_glow.size = Vector2(width - 8.0, 9.0)
	top_glow.color = Color(0.05, 0.96, 1.0, 0.15)
	sb.add_child(top_glow)

	var plat_sp := TextureRect.new()
	plat_sp.texture = TEX_PLATFORM
	plat_sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plat_sp.stretch_mode = TextureRect.STRETCH_SCALE
	plat_sp.position = Vector2(-width * 0.5, -2.0)
	plat_sp.size = Vector2(width, 44.0)
	plat_sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sb.add_child(plat_sp)

	var edge := ColorRect.new()
	edge.position = Vector2(-width * 0.5 + 2.0, -2.0)
	edge.size = Vector2(width - 4.0, 2.5)
	edge.color = Color(0.32, 1.32, 1.36, 0.95)
	sb.add_child(edge)

func _spawn_player_and_camera() -> void:
	player = PlayerController.new()
	player.name = "Player"
	player.global_position = Vector2(260.0, FLOOR_Y)
	player.z_index = 15
	player.ultimate_requested.connect(_on_player_ultimate_requested)
	player.player_died.connect(_on_player_died)
	add_child(player)

	camera = Camera2D.new()
	camera.position = Vector2(0.0, -110.0)
	camera.limit_left = 0
	camera.limit_right = 1600
	camera.limit_top = 0
	camera.limit_bottom = 720
	# 严格同步在物理帧更新相机平滑，彻底消除 Godot 4 物理角色移动与渲染帧相机不同步导致的奔跑重影/虚影!
	camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 10.5
	player.add_child(camera)

func _populate_stage_interactables() -> void:
	# --- Zone 1 补给箱与油桶 ---
	_add_crate(Vector2(540, 465), "S")
	_add_barrel(Vector2(1180, FLOOR_Y), false)

	# --- Zone 2 上层高架：3段连续工业加速传送带 + 双高能补给箱! ---
	for bx in [2120.0, 2520.0, 2920.0]:
		var belt := StageInteractables.ConveyorPlatform.new()
		belt.position = Vector2(bx, 295.0)
		belt.width = 330.0
		belt.belt_speed = 165.0
		belt.player_ref = player
		add_child(belt)
	_add_crate(Vector2(2520, 295), "R")
	_add_crate(Vector2(2920, 295), "S")

	# --- Zone 2 下层管网：密集连环等离子桶 + 高压EMP箱 + 被困赛博技师POW! ---
	_add_barrel(Vector2(2150, FLOOR_Y), true)  # EMP 高压配电箱
	_add_barrel(Vector2(2460, FLOOR_Y), false) # 等离子爆破桶
	_add_barrel(Vector2(2580, FLOOR_Y), false) # 相邻连环爆破桶!
	_add_captive_pow(Vector2(2820, FLOOR_Y), "E")

	# --- Zone 3 重装防线：人质 + EMP箱 + 油桶 ---
	_add_captive_pow(Vector2(4240, 360), "R")
	_add_barrel(Vector2(4050, FLOOR_Y), true)
	_add_barrel(Vector2(4560, FLOOR_Y), false)

	# --- Zone 4 Boss战区：战术空投重火箱助攻拆解机甲部件! ---
	_add_crate(Vector2(5410, 455), "E")
	_add_crate(Vector2(5740, 360), "R")

func _add_crate(pos: Vector2, mode: String) -> void:
	var c := StageInteractables.SupplyCrate.new()
	c.global_position = pos
	c.drop_mode = mode
	props_root.add_child(c)

func _add_barrel(pos: Vector2, is_emp: bool) -> void:
	var b := StageInteractables.HazardProp.new()
	b.global_position = pos
	b.is_emp = is_emp
	props_root.add_child(b)

func _add_captive_pow(pos: Vector2, mode: String) -> void:
	var p := StageInteractables.CaptiveTech.new()
	p.global_position = pos
	p.drop_mode = mode
	props_root.add_child(p)

func _setup_ui_layers() -> void:
	hud = GameHud.new()
	add_child(hud)
	hud.bind_player(player)
	hud.retry_requested.connect(func() -> void: get_tree().reload_current_scene())
	hud.menu_requested.connect(func() -> void:
		AudioSynth.set_boss_bgm(false, 1.0)
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	)

	chip_modal = ChipSelectModal.new()
	chip_modal.chip_chosen.connect(_on_chip_chosen)
	add_child(chip_modal)

	cutin_layer = UltimateCutIn.new()
	cutin_layer.cutin_finished.connect(_on_cutin_finished)
	add_child(cutin_layer)

# =========================================================================
# 4 战区锁屏刷怪与推进调度
# =========================================================================
func _activate_zone(z_idx: int) -> void:
	_current_zone = z_idx
	_zone_combat_active = true

	var left_bound: float = 0.0 if z_idx == 0 else (ZONE_RIGHTS[z_idx - 1] - 80.0)
	if z_idx == 3:
		left_bound = 5120.0
	_target_cam_left = left_bound
	_target_cam_right = ZONE_RIGHTS[z_idx]
	_left_lock_wall.position.x = maxf(16.0, left_bound + 12.0)

	match z_idx:
		0:
			hud.set_wave_info("ZONE 1 / 4  —  街头前哨（击碎补给箱拾取重火，[E]战技破除盾兵）")
			_spawn_drone(880, 320)
			_spawn_drone(1120, 270)
			_spawn_drone(1380, 340)
			_spawn_shield_mech(1260)
		1:
			hud.set_wave_info("ZONE 2 / 4  —  立体双岔路（上层高架传送带 / 下层EMP爆破管网）")
			# 上层无人机巡逻
			_spawn_drone(2260, 190)
			_spawn_drone(2680, 175)
			_spawn_drone(3050, 200)
			# 下层双持盾机械兵驻守油桶与人质
			_spawn_shield_mech(2360)
			_spawn_shield_mech(2960)
		2:
			hud.set_wave_info("ZONE 3 / 4  —  核心重装防线（精英赛博忍者 + 重装盾兵混编！）")
			_spawn_cyber_ninja(4120)
			_spawn_cyber_ninja(4680)
			_spawn_shield_mech(4380)
			_spawn_drone(3950, 240)
			_spawn_drone(4520, 220)
			_spawn_drone(4820, 260)
		3:
			hud.set_wave_info("FINAL ZONE 4 / 4  —  ⚠ BOSS: TITAN-09 霓虹粉碎者（优先拆解肩炮与激光臂！）")
			AudioSynth.set_boss_bgm(true, 1.0)
			var boss := BossTitanMech.new()
			boss.global_position = Vector2(6140.0, FLOOR_Y)
			boss.target_player = player
			boss.boss_defeated.connect(_complete_stage)
			enemies_root.add_child(boss)

func _on_zone_cleared(z_idx: int) -> void:
	_zone_combat_active = false
	if z_idx < 3:
		# 肃清瞬间立即解除激光门并亮起 GO >>，同时在上方弹出不暂停芯片三选一悬浮窗，边跑边选丝滑衔接!
		if z_idx < _gate_nodes.size():
			_set_gate_enabled(_gate_nodes[z_idx], false)
		_target_cam_right = ZONE_RIGHTS[z_idx + 1]
		var hints := ["可选上下双岔路!", "冲向重装防线!", "⚠ 前方巨型机甲!"]
		var h_txt: String = hints[mini(z_idx, hints.size() - 1)]
		GameManager.go_prompt_requested.emit(h_txt)
		hud.set_wave_info("区域肃清！边推进边按 [1/2/3] 安装上方空投芯片，跟随 [GO >>] 前进！")

		_waiting_chip_choice = true
		var tw := create_tween()
		tw.tween_interval(0.25)
		tw.tween_callback(func() -> void:
			chip_modal.open_three_choices()
		)

func _on_chip_chosen(_chip_id: String) -> void:
	_waiting_chip_choice = false
	player.refresh_chip_bonuses()
	if hud:
		hud.refresh_active_chips()

func _spawn_drone(x: float, y: float) -> void:
	var d := SuicideDrone.new()
	d.global_position = Vector2(x, y)
	d.target_player = player
	enemies_root.add_child(d)
	VfxManager.spawn_sparks(Vector2(x, y - 40.0), VfxManager.COLOR_NEON_PINK, 10, 0.8)

func _spawn_shield_mech(x: float) -> void:
	var m := HeavyShieldMech.new()
	m.global_position = Vector2(x, FLOOR_Y)
	m.target_player = player
	enemies_root.add_child(m)
	VfxManager.spawn_sparks(Vector2(x, FLOOR_Y - 75.0), Color(1.0, 0.82, 0.2), 14, 1.0)

func _spawn_cyber_ninja(x: float) -> void:
	var n := CyberNinja.new()
	n.global_position = Vector2(x, FLOOR_Y)
	n.target_player = player
	enemies_root.add_child(n)
	VfxManager.spawn_sparks(Vector2(x, FLOOR_Y - 75.0), VfxManager.COLOR_TECH_CYAN, 20, 1.2)
	AudioSynth.play_sfx("dash", 0.75, 0.9, -2.0)

func _on_player_ultimate_requested(cid: String, wpos: Vector2, fdir: float) -> void:
	_pending_ult_pos = wpos
	_pending_ult_facing = fdir
	cutin_layer.play_cutin(cid)

func _on_cutin_finished(cid: String) -> void:
	if cid == "ryan":
		UltimateAttacks.spawn_ryan_abyssal_leviathan(vfx_layer, player, _pending_ult_pos, _pending_ult_facing)
	else:
		UltimateAttacks.spawn_hoshino_ancient_cannon(vfx_layer, player, _pending_ult_facing)

func _on_player_died() -> void:
	if _stage_finished:
		return
	_stage_finished = true
	GameManager.in_combat_stage = false
	GameManager.boss_status_updated.emit(false, "", 0, 1, 0, 1, false)
	AudioSynth.set_boss_bgm(false, 1.0)
	hud.show_defeat_panel()

func _complete_stage() -> void:
	if _stage_finished:
		return
	_stage_finished = true
	GameManager.in_combat_stage = false
	AudioSynth.set_boss_bgm(false, 1.0)
	hud.set_wave_info("TITAN-09 DESTROYED // 关底统帅机甲已彻底粉碎！")
	Engine.time_scale = 0.32
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_callback(func() -> void:
		Engine.time_scale = 1.0
		GameManager.stage_cleared.emit({
			"kills": GameManager.kill_count,
			"max_combo": GameManager.max_combo,
			"time": GameManager.stage_time
		})
	)

func _on_shake_requested(intensity: float, duration: float) -> void:
	_shake_strength = maxf(_shake_strength, intensity)
	_shake_decay = maxf(intensity / maxf(0.04, duration), 12.0)


# =========================================================================
# 赛博工业场景地面流动蒸汽薄雾 + 空气霓虹微尘层
# =========================================================================
class CyberStageAtmosphere extends Node2D:
	var stage_w: float = 6400.0
	var floor_y: float = 620.0
	var _t: float = 0.0
	var _mist_puffs: Array[Dictionary] = []
	var _motes: Array[Dictionary] = []

	func _ready() -> void:
		for i in range(44):
			_mist_puffs.append({
				"x": float(i) * (stage_w / 44.0) + randf_range(-40.0, 40.0),
				"y": floor_y - randf_range(16.0, 48.0),
				"rx": randf_range(75.0, 145.0),
				"ry": randf_range(16.0, 32.0),
				"spd": randf_range(10.0, 24.0),
				"a": randf_range(0.045, 0.095),
			})
		for j in range(68):
			_motes.append({
				"x": randf_range(40.0, stage_w - 40.0),
				"y": randf_range(90.0, floor_y - 30.0),
				"vy": randf_range(-14.0, -5.0),
				"ph": randf_range(0.0, TAU),
				"cyan": j % 3 != 0,
			})

	func _process(delta: float) -> void:
		_t += delta
		for m in _mist_puffs:
			m["x"] = fmod(float(m["x"]) + float(m["spd"]) * delta, stage_w)
		for d in _motes:
			var ny: float = float(d["y"]) + float(d["vy"]) * delta
			if ny < 70.0:
				ny = floor_y - 24.0
			d["y"] = ny
		queue_redraw()

	func _draw() -> void:
		# 地面冷蓝紫工业蒸汽层
		for m in _mist_puffs:
			var cx: float = float(m["x"])
			var cy: float = float(m["y"]) + sin(_t * 1.2 + cx * 0.01) * 4.0
			var rx: float = float(m["rx"])
			var ry: float = float(m["ry"])
			var alpha: float = float(m["a"])
			draw_set_transform(Vector2(cx, cy), 0.0, Vector2(1.0, ry / maxf(1.0, rx)))
			draw_circle(Vector2.ZERO, rx, Color(0.58, 0.72, 0.96, alpha))
			draw_circle(Vector2(rx * 0.22, -4.0), rx * 0.68, Color(0.68, 0.82, 1.0, alpha * 0.75))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 悬浮霓虹微尘星点
		for d in _motes:
			var dx: float = float(d["x"]) + sin(_t * 1.8 + float(d["ph"])) * 10.0
			var dy: float = float(d["y"])
			var twk: float = 0.35 + 0.45 * (0.5 + 0.5 * sin(_t * 3.4 + float(d["ph"])))
			var col := Color(0.15, 0.95, 1.0, twk * 0.55) if bool(d["cyan"]) else Color(1.0, 0.28, 0.72, twk * 0.50)
			draw_circle(Vector2(dx, dy), 1.7, col)
