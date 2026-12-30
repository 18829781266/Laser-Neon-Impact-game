extends Node2D
## 《霓虹冲击：Neon Breaker》25 关战役矩阵 × 6 大主题战场 × 8 大领主动态长卷轴舞台 (6400px)
## - 支持完整 4 战区推进模式 (S01~S25) 与「领主直通试玩模式」(boss_direct_mode = true 一键直达 Zone 4 Boss 房并预装双芯片+重火箱!)
## - 同屏存活敌人数严格 <= MAX_ALIVE_ENEMIES (4)：子波超出部分排队、有空位即补位，
##   下一子波在场上 <= 1 敌时增援；波次总人数与编成不变，只延迟超出上限的个体!
## - 根据关卡 arena_id (A01~A06) 自动切换天幕色调、导轨光效、雨雪/磁浮流光氛围与可充能战术极性立柱 (EMP / CRYO / POLARITY)

const TEX_BG := preload("res://assets/env/bg_cyber_city.png")
const TEX_GIRDER := preload("res://assets/env/tile_girder.png")
const TEX_PLATFORM := preload("res://assets/env/platform_slab.png")
const TEX_PILLAR := preload("res://assets/env/prop_pillar.png")
const TEX_GANTRY := preload("res://assets/env/fg_gantry.png")

const MAX_ALIVE_ENEMIES: int = 4
const STAGE_WIDTH: float = 6400.0
const FLOOR_Y: float = 620.0
const ZONE_RIGHTS: Array[float] = [1600.0, 3400.0, 5000.0, 6400.0]
const ZONE_TRIGGERS: Array[float] = [100.0, 1730.0, 3540.0, 5220.0]

var stage_id: String = "S01"
var stage_cfg: Dictionary = {}
var arena_id: String = "A01"
var arena_theme: Dictionary = {}

var player: PlayerController
var camera: Camera2D
var hud: GameHud
var cutin_layer: UltimateCutIn
var boss_warning_layer: BossWarningOverlay
var chip_modal: ChipSelectModal
var vfx_layer: Node2D
var props_root: Node2D
var enemies_root: Node2D

var _gate_nodes: Array[StaticBody2D] = []
var _left_lock_wall: StaticBody2D

var _current_zone: int = 0
var _zone_combat_active: bool = false
var _boss_warning_active: bool = false
var _pending_boss_id: String = ""
var _stage_finished: bool = false
var _pending_subwaves: Array = [] # 尚未开始的子波
var _queued_codes: Array = [] # 已开始子波超出同屏上限、等待空位补位的个体
var _queued_index_base: int = 0 # 排队个体在原子波中的起始序号 (补位时保留原编队位置)
var _queued_total: int = 0

var _target_cam_left: float = 0.0
var _target_cam_right: float = 1600.0

var _shake_strength: float = 0.0
var _shake_decay: float = 10.0
var _shake_phase: float = 0.0
var _shake_last_usec: int = 0
var _pending_ult_pos: Vector2 = Vector2.ZERO
var _pending_ult_facing: float = 1.0

func _ready() -> void:
	TelegraphBus.reset_concurrency()
	stage_id = GameManager.current_stage_id if CampaignData.STAGES.has(GameManager.current_stage_id) else "S01"
	GameManager.current_stage_id = stage_id
	stage_cfg = CampaignData.get_stage_config(stage_id)
	arena_id = str(stage_cfg.get("arena_id", "A01"))
	arena_theme = CampaignData.ARENA_THEMES.get(arena_id, CampaignData.ARENA_THEMES["A01"])

	GameManager.reset_stage_stats()
	GameManager.in_combat_stage = true
	GameManager.boss_status_updated.emit(false, "", 0, 1, 0, 1, false)
	GameManager.boss_mechanic_updated.emit("", Color.WHITE, -1.0)
	AudioSynth.set_boss_bgm(false, 1.0)
	GameManager.shake_requested.connect(_on_shake_requested)

	_setup_neon_glow_environment()
	_build_parallax_and_stage_geometry()
	_spawn_player_and_camera()
	_populate_stage_interactables()
	_setup_ui_layers()

	if GameManager.boss_direct_mode and str(stage_cfg.get("boss_id", "")) != "":
		# 领主直通试玩模式：直接传送至 Boss 决战区，并自动赠予 2 枚随机质变芯片以匹配中后期数值基线!
		var starter_chips := SaveManager.roll_three_chips()
		for i in range(mini(2, starter_chips.size())):
			SaveManager.grant_run_chip(str(starter_chips[i]["id"]))
		player.refresh_chip_bonuses()
		if hud:
			hud.refresh_active_chips()
		for g in _gate_nodes:
			_set_gate_enabled(g, false)
		player.global_position = Vector2(5280.0, FLOOR_Y)
		camera.limit_left = 5120
		camera.limit_right = 6400
		_activate_zone(3)
	else:
		_activate_zone(0)

func _process(delta: float) -> void:
	if is_instance_valid(camera):
		camera.limit_left = int(move_toward(float(camera.limit_left), _target_cam_left, 1800.0 * delta))
		camera.limit_right = int(move_toward(float(camera.limit_right), _target_cam_right, 1800.0 * delta))

		if _shake_strength > 0.08:
			var now_usec := Time.get_ticks_usec()
			var real_delta := float(now_usec - _shake_last_usec) / 1_000_000.0
			_shake_last_usec = now_usec
			_shake_phase += PI + randf_range(-0.75, 0.75)
			camera.offset = Vector2.from_angle(_shake_phase) * _shake_strength
			# 命中停顿只冻结战斗模拟，镜头反馈按真实时间衰减，避免镜头卡在偏移处。
			_shake_strength = move_toward(_shake_strength, 0.0, _shake_decay * maxf(0.0, real_delta))
		else:
			camera.offset = Vector2.ZERO
			_shake_last_usec = Time.get_ticks_usec()

	if _stage_finished or _boss_warning_active:
		return

	if _zone_combat_active:
		var alive_cnt := get_tree().get_nodes_in_group("enemies").size()
		if not _queued_codes.is_empty() and alive_cnt < MAX_ALIVE_ENEMIES:
			# 已开始子波的排队个体有空位即补位，保持同屏压力但不超上限
			var queued: Array = _queued_codes
			_queued_codes = []
			_spawn_wave_array(queued, _current_zone, true, _queued_index_base, _queued_total)
		elif not _pending_subwaves.is_empty() and alive_cnt <= 1:
			var next_wave: Array = _pending_subwaves.pop_front()
			_spawn_wave_array(next_wave, _current_zone, true)
		elif _pending_subwaves.is_empty() and _queued_codes.is_empty() and alive_cnt == 0:
			_on_zone_cleared(_current_zone)
	else:
		if _current_zone + 1 < ZONE_TRIGGERS.size():
			if player.global_position.x >= ZONE_TRIGGERS[_current_zone + 1]:
				hud.hide_go_prompt()
				_activate_zone(_current_zone + 1)

func _setup_neon_glow_environment() -> void:
	# Skip full-screen multi-pass HDR glow/adjustment on WebGL2/mobile; sprites & UI already carry baked glow
	if OS.has_feature("web") or OS.has_feature("mobile"):
		return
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
	var sky_tint: Color = arena_theme.get("sky_tint", Color.WHITE)
	var rail_col: Color = arena_theme.get("rail_col", Color(0.32, 1.32, 1.36, 0.92))

	var para := ParallaxBackground.new()
	# ParallaxBackground 是 CanvasLayer，用 layer 而不是 Node2D 的 z_index。
	para.layer = -100
	var layer_sky := ParallaxLayer.new()
	layer_sky.motion_scale = Vector2(0.58 if arena_id == "A03" else 0.32, 0.0)
	layer_sky.motion_mirroring = Vector2(1536.0, 0.0)
	var sky_sp := Sprite2D.new()
	sky_sp.texture = TEX_BG
	sky_sp.centered = false
	sky_sp.scale = Vector2(1.0, 628.0 / 768.0)
	sky_sp.modulate = sky_tint
	sky_sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	layer_sky.add_child(sky_sp)
	para.add_child(layer_sky)
	add_child(para)

	# 独立地标与建筑剪影层：六类场景不再只依赖换色。
	var skyline := StageIdentity.new()
	skyline.arena_id = arena_id
	skyline.stage_id = stage_id
	skyline.accent = rail_col
	skyline.z_index = -6
	add_child(skyline)

	var atmos := CyberStageAtmosphere.new()
	atmos.stage_w = STAGE_WIDTH
	atmos.floor_y = FLOOR_Y
	atmos.arena_id = arena_id
	atmos.z_index = -4
	add_child(atmos)

	for px in [430, 960, 1500, 2120, 2740, 3300, 3980, 4560, 5220, 5920]:
		var prop := Sprite2D.new()
		prop.texture = TEX_PILLAR
		prop.centered = false
		prop.position = Vector2(float(px), FLOOR_Y - 266.0)
		prop.modulate = sky_tint
		prop.z_index = -3
		prop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(prop)

		var slot_glow := ColorRect.new()
		slot_glow.position = Vector2(float(px) + 52.0, FLOOR_Y - 165.0)
		slot_glow.size = Vector2(32.0, 56.0)
		slot_glow.color = Color(rail_col.r * 0.6, rail_col.g * 0.6, rail_col.b * 0.6, 0.16)
		slot_glow.z_index = -2
		add_child(slot_glow)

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
		var surf_glow := ColorRect.new()
		surf_glow.position = Vector2(fx, FLOOR_Y - 12.0)
		surf_glow.size = Vector2(512.0, 12.0)
		surf_glow.color = Color(rail_col.r * 0.5, rail_col.g * 0.5, rail_col.b * 0.5, 0.14)
		surf_glow.z_index = -1
		add_child(surf_glow)

		var g := Sprite2D.new()
		g.texture = TEX_GIRDER
		g.centered = false
		g.position = Vector2(fx, FLOOR_Y - 3.0)
		g.z_index = 3
		g.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(g)

		var neon_strip := ColorRect.new()
		neon_strip.position = Vector2(fx, FLOOR_Y - 2.0)
		neon_strip.size = Vector2(512.0, 2.5)
		neon_strip.color = rail_col
		neon_strip.z_index = 4
		add_child(neon_strip)

	for gx in [-18.0, 1625.0, 3425.0, 5025.0, 6240.0]:
		var gan := Sprite2D.new()
		gan.texture = TEX_GANTRY
		gan.centered = false
		gan.position = Vector2(gx, -2.0)
		gan.modulate = Color(sky_tint.r * 0.85, sky_tint.g * 0.86, sky_tint.b * 0.95, 0.92)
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

	_left_lock_wall = _create_laser_gate(16.0, Color(0.0, 0.95, 1.0, 0.35))
	add_child(_left_lock_wall)

	for gx in [1584.0, 3384.0, 4984.0]:
		var gate := _create_laser_gate(gx, Color(1.0, 0.16, 0.54, 0.65))
		_gate_nodes.append(gate)
		add_child(gate)

	# --- 4 战区立体跳台布局 (Zone 4 升级为左-中-右对称三跳台，完美适配 B02/B04/B06/B07/B08 全空间机制!) ---
	_create_jump_platform(Vector2(540, 465), 270.0, rail_col)
	_create_jump_platform(Vector2(1080, 390), 290.0, rail_col)

	_build_branch_signpost(Vector2(1665, FLOOR_Y - 175))
	_create_jump_platform(Vector2(1790, 455), 220.0, rail_col)
	_create_jump_platform(Vector2(3210, 445), 220.0, rail_col)

	_create_jump_platform(Vector2(3820, 460), 280.0, rail_col)
	_create_jump_platform(Vector2(4240, 360), 320.0, rail_col)
	_create_jump_platform(Vector2(4660, 460), 280.0, rail_col)

	# Zone 4 决战区对称三跳台 (y=460 低跳台单跳即达，y=365 中央制高台)
	_create_jump_platform(Vector2(5410, 460), 240.0, rail_col)
	_create_jump_platform(Vector2(5750, 365), 260.0, rail_col)
	_create_jump_platform(Vector2(6090, 460), 240.0, rail_col)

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
	sign_panel.size = Vector2(246, 92)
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
	header.text = "// %s" % str(arena_theme.get("name", "TACTICAL ROUTE"))
	CyberUiTheme.style_num_label(header, 11, CyberUiTheme.COL_CYAN, 2)
	sign_panel.add_child(header)

	var lbl := Label.new()
	lbl.position = Vector2(12, 27)
	lbl.size = Vector2(224, 58)
	CyberUiTheme.style_label(lbl, 12, Color(0.95, 0.96, 1.0), false, 2)
	lbl.text = "▲ 上层：高架履带 + 重火空投\n▼ 下层：%s" % str(stage_cfg.get("teach", "高压爆破管网 + 救技师"))
	sign_panel.add_child(lbl)

func _create_jump_platform(center_top: Vector2, width: float, edge_col: Color) -> void:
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
	edge.color = edge_col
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
	camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 10.5
	player.add_child(camera)

func _populate_stage_interactables() -> void:
	_add_crate(Vector2(540, 465), "S")
	_add_barrel(Vector2(1180, FLOOR_Y), false)

	var belt_spd := -145.0 if arena_id == "A03" else 165.0
	for bx in [2120.0, 2520.0, 2920.0]:
		var belt := StageInteractables.ConveyorPlatform.new()
		belt.position = Vector2(bx, 295.0)
		belt.width = 330.0
		belt.belt_speed = belt_spd
		belt.player_ref = player
		add_child(belt)
	_add_crate(Vector2(2520, 295), "R")
	_add_crate(Vector2(2920, 295), "S")

	_add_barrel(Vector2(2150, FLOOR_Y), true)
	_add_barrel(Vector2(2460, FLOOR_Y), false)
	_add_barrel(Vector2(2580, FLOOR_Y), false)
	_add_captive_pow(Vector2(2820, FLOOR_Y), "E")

	_add_captive_pow(Vector2(4240, 360), "R")
	_add_barrel(Vector2(4050, FLOOR_Y), true)
	_add_barrel(Vector2(4560, FLOOR_Y), false)

	_add_crate(Vector2(5410, 460), "E")
	_add_crate(Vector2(5750, 365), "R")

	# Tier 3~5 专属可充能战术克制立柱 (EMP断链桩 / 极性液冷柱 / 极性逆转塔)
	var p_mode := str(stage_cfg.get("pillar_override", arena_theme.get("pillar_mode", "")))
	if p_mode != "":
		_add_polarity_pillar(Vector2(4380.0, FLOOR_Y), p_mode)
		_add_polarity_pillar(Vector2(5340.0, FLOOR_Y), p_mode)
		_add_polarity_pillar(Vector2(6160.0, FLOOR_Y), p_mode)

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

func _add_polarity_pillar(pos: Vector2, mode: String) -> void:
	var pil := StageInteractables.PolarityPillar.new()
	pil.global_position = pos
	pil.pillar_mode = mode
	props_root.add_child(pil)

func _setup_ui_layers() -> void:
	hud = GameHud.new()
	add_child(hud)
	hud.bind_player(player)
	hud.retry_requested.connect(func() -> void:
		GameManager.carry_ult_energy = -1.0
		GameManager.clear_pause_reasons()
		Engine.time_scale = 1.0
		get_tree().change_scene_to_file("res://scenes/demo_stage.tscn")
	)
	hud.next_stage_requested.connect(_on_next_stage_requested)
	hud.menu_requested.connect(func() -> void:
		AudioSynth.set_boss_bgm(false, 1.0)
		GameManager.boss_direct_mode = false
		GameManager.carry_ult_energy = -1.0
		GameManager.clear_pause_reasons()
		Engine.time_scale = 1.0
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	)

	chip_modal = ChipSelectModal.new()
	chip_modal.chip_chosen.connect(_on_chip_chosen)
	add_child(chip_modal)

	cutin_layer = UltimateCutIn.new()
	cutin_layer.cutin_finished.connect(_on_cutin_finished)
	add_child(cutin_layer)

	boss_warning_layer = BossWarningOverlay.new()
	boss_warning_layer.warning_finished.connect(_on_boss_warning_finished)
	add_child(boss_warning_layer)


func _on_next_stage_requested() -> void:
	var next_id := CampaignData.get_next_stage_id(stage_id)
	GameManager.clear_pause_reasons()
	Engine.time_scale = 1.0
	if next_id != "":
		GameManager.carry_ult_energy = player.energy if is_instance_valid(player) else -1.0
		GameManager.current_stage_id = next_id
		GameManager.boss_direct_mode = false
		get_tree().change_scene_to_file("res://scenes/demo_stage.tscn")
	else:
		GameManager.carry_ult_energy = -1.0
		GameManager.boss_direct_mode = false
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

# =========================================================================
# 4 战区动态矩阵刷怪与 Boss 决战调度
# =========================================================================
func _activate_zone(z_idx: int) -> void:
	_current_zone = z_idx
	_zone_combat_active = true
	_pending_subwaves.clear()
	_queued_codes.clear()
	_queued_index_base = 0
	_queued_total = 0

	var left_bound: float = 0.0 if z_idx == 0 else (ZONE_RIGHTS[z_idx - 1] - 80.0)
	if z_idx == 3:
		left_bound = 5120.0
	_target_cam_left = left_bound
	_target_cam_right = ZONE_RIGHTS[z_idx]
	_left_lock_wall.position.x = maxf(16.0, left_bound + 12.0)

	var st_title := str(stage_cfg.get("title", stage_id))
	var st_teach := str(stage_cfg.get("teach", ""))
	var boss_id := str(stage_cfg.get("boss_id", ""))

	if z_idx == 3 and boss_id != "":
		var binfo := CampaignData.get_boss_info(boss_id)
		_pending_boss_id = boss_id
		_boss_warning_active = true
		_zone_combat_active = false
		if is_instance_valid(player):
			player.invuln_timer = maxf(player.invuln_timer, 2.6) # WARNING 横幅全程
		hud.set_custom_zone_banner("⚠ WARNING", "%s · 领主高能反应接近" % str(binfo["name"]), 3)
		AudioSynth.play_boss_entrance_bgm()
		if is_instance_valid(boss_warning_layer):
			boss_warning_layer.play_warning(2.15)
		else:
			_on_boss_warning_finished()
		return

	hud.set_custom_zone_banner("%s Z%d/4" % [stage_id, z_idx + 1], st_teach if z_idx == 0 else st_title, z_idx)
	var all_zone_waves: Array = stage_cfg.get("waves", [])
	var z_subwaves: Array = all_zone_waves[z_idx] if z_idx < all_zone_waves.size() else [["E01", "E02"]]
	if z_subwaves.is_empty():
		z_subwaves = [["E03", "E02", "E01"]]

	var first_wave: Array = z_subwaves[0]
	for s_i in range(1, z_subwaves.size()):
		_pending_subwaves.append(z_subwaves[s_i])
	_spawn_wave_array(first_wave, z_idx, false)

func _on_boss_warning_finished() -> void:
	if _stage_finished or _pending_boss_id == "":
		return
	_spawn_pending_boss()

func _spawn_pending_boss() -> void:
	_boss_warning_active = false
	_zone_combat_active = true
	var boss_id := _pending_boss_id
	_pending_boss_id = ""
	var binfo := CampaignData.get_boss_info(boss_id)
	hud.set_custom_zone_banner("BOSS 决战", "%s · %s" % [stage_id, str(binfo["name"])], 3)
	AudioSynth.set_boss_bgm(true, 1.0)
	var boss := CampaignData.instantiate_boss(boss_id)
	boss.global_position = Vector2(6040.0, FLOOR_Y)
	boss.target_player = player
	if boss.has_method("set_arena_bounds"):
		boss.call("set_arena_bounds", 5160.0, 6340.0)
	if boss.has_signal("boss_defeated"):
		boss.connect("boss_defeated", _complete_stage)
	enemies_root.add_child(boss)
	GameManager.request_shake(13.5, 0.25)
	VfxManager.spawn_pixelfx("skill_ground_slam", Vector2(6040.0, FLOOR_Y), 2.7)
	AudioSynth.play_sfx("ult_boom", 0.94, 1.04, -2.0)

func _spawn_wave_array(codes: Array, z_idx: int, is_reinforcement: bool, index_base: int = 0, index_total: int = 0) -> void:
	var z_left := 420.0 if z_idx == 0 else (ZONE_RIGHTS[z_idx - 1] + 220.0)
	var z_right := ZONE_RIGHTS[z_idx] - 140.0
	if z_idx == 3:
		z_left = 5420.0
		z_right = 6260.0
	var hp_mult := float(stage_cfg.get("hp_mult", 1.0))
	var dual_beat := bool(stage_cfg.get("dual_beat_snipers", false))
	var cnt := maxi(1, index_total if index_total > 0 else codes.size())
	# 同屏封顶：只生成空位内的个体，超出部分排队补位（不删编成、不改波次数据）
	var slots := MAX_ALIVE_ENEMIES - get_tree().get_nodes_in_group("enemies").size()
	var spawn_cnt := clampi(slots, 0, codes.size())
	if spawn_cnt < codes.size():
		_queued_codes = codes.slice(spawn_cnt)
		_queued_index_base = index_base + spawn_cnt
		_queued_total = cnt
	if spawn_cnt == 0:
		return

	for i in range(spawn_cnt):
		var code := str(codes[i])
		var u := (float(index_base + i) + 0.5) / float(cnt)
		var sx := lerpf(z_left, z_right, u) + (60.0 if is_reinforcement else 0.0)
		sx = clampf(sx, z_left - 60.0, z_right + 40.0)
		var sy := FLOOR_Y
		if code == "E01":
			sy = randf_range(210.0, 340.0) if z_idx != 1 else randf_range(175.0, 260.0)
		elif code == "E06":
			sy = 360.0

		var enemy := CampaignData.instantiate_enemy(code, hp_mult, dual_beat)
		enemy.global_position = Vector2(sx, sy)
		enemy.target_player = player
		enemies_root.add_child(enemy)
		CampaignData.apply_post_ready_scaling(enemy)
		VfxManager.spawn_sparks(Vector2(sx, sy - 48.0), VfxManager.COLOR_TECH_CYAN if enemy.is_elite else VfxManager.COLOR_NEON_PINK, 14, 1.0)

	if is_reinforcement:
		AudioSynth.play_sfx("dash", 0.78, 0.92, -2.5)

func _on_zone_cleared(z_idx: int) -> void:
	_zone_combat_active = false
	if z_idx < 3:
		if z_idx < _gate_nodes.size():
			_set_gate_enabled(_gate_nodes[z_idx], false)
		_target_cam_right = ZONE_RIGHTS[z_idx + 1]
		var has_boss := str(stage_cfg.get("boss_id", "")) != ""
		var hints := ["可选上下双岔路!", "冲向核心防线!", "⚠ 前方领主决战!" if has_boss else "⚠ 最终精英防线!"]
		var h_txt: String = hints[mini(z_idx, hints.size() - 1)]
		GameManager.go_prompt_requested.emit(h_txt)
		hud.set_wave_info("区域肃清！边推进边按 [1/2/3] 安装上方空投芯片，跟随 [GO >>] 前进！")

		var tw := create_tween()
		tw.tween_interval(0.25)
		tw.tween_callback(func() -> void:
			if not _stage_finished:
				chip_modal.open_three_choices()
		)
	else:
		# 非 Boss 关清完第 4 战区精英防线即圆满通关!
		GameManager.award_run_chips(35)
		_complete_stage()

func _on_chip_chosen(_chip_id: String) -> void:
	player.refresh_chip_bonuses()
	if hud:
		hud.refresh_active_chips()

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
	GameManager.boss_mechanic_updated.emit("", Color.WHITE, -1.0)
	AudioSynth.set_boss_bgm(false, 1.0)
	chip_modal.close()
	hud.show_defeat_panel()

func _complete_stage() -> void:
	if _stage_finished:
		return
	_stage_finished = true
	GameManager.in_combat_stage = false
	GameManager.boss_status_updated.emit(false, "", 0, 1, 0, 1, false)
	GameManager.boss_mechanic_updated.emit("", Color.WHITE, -1.0)
	AudioSynth.set_boss_bgm(false, 1.0)
	chip_modal.close()
	hud.set_custom_zone_banner("STAGE CLEAR", "%s · 战区目标已彻底肃清!" % stage_id, 3, true)
	Engine.time_scale = 0.32
	# Godot 4.3 的 Tween 无 ignore_time_scale，改用 SceneTreeTimer 的 ignore_time_scale=true
	var st := get_tree().create_timer(0.75, true, false, true)
	st.timeout.connect(func() -> void:
		Engine.time_scale = 1.0
		GameManager.stage_cleared.emit({
			"kills": GameManager.kill_count,
			"max_combo": GameManager.max_combo,
			"time": GameManager.stage_time
		})
	)

func _on_shake_requested(intensity: float, duration: float) -> void:
	if _shake_strength <= 0.08:
		_shake_last_usec = Time.get_ticks_usec()
	_shake_strength = maxf(_shake_strength, intensity)
	_shake_decay = maxf(intensity / maxf(0.04, duration), 12.0)


# =========================================================================
# 6 大主题战场动态氛围层 (蒸汽雾 + 磁浮疾风流线 / 暴雨霓虹雨丝 / 熔炉火星余烬)
# =========================================================================
class CyberStageAtmosphere extends Node2D:
	var stage_w: float = 6400.0
	var floor_y: float = 620.0
	var arena_id: String = "A01"
	var _t: float = 0.0
	var _mist_puffs: Array[Dictionary] = []
	var _motes: Array[Dictionary] = []

	func _ready() -> void:
		var lite := OS.has_feature("web") or OS.has_feature("mobile")
		var mist_count := 18 if lite else 40
		var mote_count := 28 if lite else 68
		for i in range(mist_count):
			_mist_puffs.append({
				"x": float(i) * (stage_w / float(mist_count)) + randf_range(-40.0, 40.0),
				"y": floor_y - randf_range(16.0, 48.0),
				"rx": randf_range(75.0, 145.0),
				"ry": randf_range(16.0, 32.0),
				"spd": randf_range(10.0, 24.0),
				"a": randf_range(0.045, 0.095),
			})
		for j in range(mote_count):
			_motes.append({
				"x": randf_range(40.0, stage_w - 40.0),
				"y": randf_range(70.0, floor_y - 24.0),
				"vy": randf_range(-18.0, -6.0),
				"ph": randf_range(0.0, TAU),
				"alt": j % 3 == 0,
			})

	func _process(delta: float) -> void:
		_t += delta
		var wind_mult := -8.0 if arena_id == "A03" else 1.0
		for m in _mist_puffs:
			m["x"] = fposmod(float(m["x"]) + float(m["spd"]) * wind_mult * delta, stage_w)
		for d in _motes:
			if arena_id == "A05":
				# A05 暴雨天台：斜向疾风霓虹雨丝
				d["y"] = fposmod(float(d["y"]) + 460.0 * delta, floor_y)
				d["x"] = fposmod(float(d["x"]) - 120.0 * delta, stage_w)
			elif arena_id == "A03":
				# A03 磁浮列车顶：超高速水平城市流光轨
				d["x"] = fposmod(float(d["x"]) - 720.0 * delta, stage_w)
			else:
				var ny: float = float(d["y"]) + float(d["vy"]) * delta
				if ny < 60.0:
					ny = floor_y - 22.0
				d["y"] = ny
		queue_redraw()

	func _draw() -> void:
		var inv := get_canvas_transform().affine_inverse()
		var vp_w := get_viewport_rect().size.x
		var vis_l := (inv * Vector2.ZERO).x - 180.0
		var vis_r := (inv * Vector2(vp_w, 0.0)).x + 180.0

		var mist_col := Color(0.58, 0.72, 0.96, 1.0)
		if arena_id == "A04":
			mist_col = Color(0.35, 0.95, 0.68, 1.0)
		elif arena_id == "A06":
			mist_col = Color(1.0, 0.55, 0.32, 1.0)

		for m in _mist_puffs:
			var cx: float = float(m["x"])
			if cx < vis_l or cx > vis_r:
				continue
			var cy: float = float(m["y"]) + sin(_t * 1.2 + cx * 0.01) * 4.0
			var rx: float = float(m["rx"])
			var ry: float = float(m["ry"])
			var alpha: float = float(m["a"])
			draw_set_transform(Vector2(cx, cy), 0.0, Vector2(1.0, ry / maxf(1.0, rx)))
			draw_circle(Vector2.ZERO, rx, Color(mist_col.r, mist_col.g, mist_col.b, alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		for d in _motes:
			var dx: float = float(d["x"])
			if dx < vis_l or dx > vis_r:
				continue
			var dy: float = float(d["y"])
			if arena_id == "A05":
				draw_line(Vector2(dx, dy), Vector2(dx - 8.0, dy + 28.0), Color(0.65, 0.78, 1.0, 0.28), 1.4)
			elif arena_id == "A03":
				var streak_col := Color(0.15, 0.95, 1.0, 0.26) if not bool(d["alt"]) else Color(1.0, 0.82, 0.22, 0.24)
				draw_line(Vector2(dx, dy), Vector2(dx + 64.0, dy), streak_col, 1.8)
			else:
				var twk: float = 0.35 + 0.45 * (0.5 + 0.5 * sin(_t * 3.4 + float(d["ph"])))
				var col := Color(1.0, 0.65, 0.18, twk * 0.6) if arena_id == "A06" else (Color(0.2, 0.98, 0.65, twk * 0.55) if arena_id == "A04" else Color(0.15, 0.95, 1.0, twk * 0.52))
				draw_circle(Vector2(dx + sin(_t * 1.8 + float(d["ph"])) * 10.0, dy), 1.9, col)
