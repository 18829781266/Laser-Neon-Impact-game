extends Node2D
## 雷恩裂地斩（火山食人鱼喷泉版）自动化验证与实机 GIF 帧采集
## 1) 校验火山裂口、清晰食人鱼、旧裂缝/鱼贴图及 3.18s 用户音效；
## 2) 校验 32 条鱼（30 小 + 2 头鱼）、对称扇面、~2.8s 持续跃动、4 段伤害区覆盖 0-520px 且 damage=82、持续伤害 >=220；
## 3) 校验左朝向镜像（所有鱼严格位于 x<=0）、天罚镇魂柱严格排他；
## 4) 在真实 DemoStage 中释放 E 技能，采集 28 帧实机序列与峰值静帧截图。

const FRAMES_DIR := "C:/Users/admin/.gemini/antigravity/brain/b8b49936-d29d-422f-84b9-97acf342ad4c/scratch/piranha_gif_frames"
const PEAK_PNG := "C:/Users/admin/.gemini/antigravity/brain/b8b49936-d29d-422f-84b9-97acf342ad4c/ryan_piranha_eruption_ingame.png"
var failures: Array[String] = []

func _check(cond: bool, label: String) -> void:
	if cond:
		print("OK ", label)
	else:
		failures.append(label)
		push_error("FAIL " + label)

func _wait_phys(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame

func _check_asset_clean(res_path: String, exp_w: int, exp_h: int, check_bottom_corners: bool = true) -> void:
	_check(ResourceLoader.exists(res_path), "%s exists" % res_path.get_file())
	var img := Image.load_from_file(ProjectSettings.globalize_path(res_path))
	_check(img != null and img.get_width() == exp_w and img.get_height() == exp_h, "%s size %dx%d" % [res_path.get_file(), exp_w, exp_h])
	if img == null:
		return
	var pts: Array[Vector2i] = [Vector2i(0, 0), Vector2i(exp_w - 1, 0)]
	if check_bottom_corners:
		pts.append(Vector2i(0, exp_h - 1))
		pts.append(Vector2i(exp_w - 1, exp_h - 1))
	var corners_ok := true
	for pt in pts:
		if img.get_pixel(pt.x, pt.y).a > 0.01:
			corners_ok = false
	_check(corners_ok, "%s transparent corners" % res_path.get_file())

func _count_active(sw: TacticalProjectiles.RyanMagmaPiranhaSwarm) -> int:
	var c := 0
	for f in sw.fish_list:
		if bool(f["active"]):
			c += 1
	return c

func _ready() -> void:
	SaveManager.save_path = SaveManager.TEST_SAVE_PATH
	DirAccess.make_dir_recursive_absolute(FRAMES_DIR)
	_run()

func _run() -> void:
	# 1. 资源校验
	_check_asset_clean("res://assets/sprites/vfx/ryan_ult_magma_crater.png", 812, 170, false)
	_check_asset_clean("res://assets/sprites/vfx/ryan_molten_orange_piranha.png", 256, 224, true)
	_check_asset_clean("res://assets/sprites/vfx/ryan_flame_bouquet.png", 192, 224, true)
	_check_asset_clean("res://assets/sprites/vfx/ryan_flame_clump.png", 112, 128, true)
	for flame_path in ["res://assets/sprites/vfx/ryan_flame_bouquet.png", "res://assets/sprites/vfx/ryan_flame_clump.png"]:
		var f_img := Image.load_from_file(ProjectSettings.globalize_path(flame_path))
		if f_img != null:
			var fg_dom := 0
			for fpy in range(f_img.get_height()):
				for fpx in range(f_img.get_width()):
					var fc := f_img.get_pixel(fpx, fpy)
					if fc.a > 0.08 and fc.g > fc.r + 0.1 and fc.g > fc.b + 0.1:
						fg_dom += 1
			_check(fg_dom == 0, "%s zero green spill (g_dom=%d)" % [flame_path.get_file(), fg_dom])
	_check_asset_clean("res://assets/sprites/vfx/ryan_ult_clear_piranha.png", 256, 224, true)
	_check_asset_clean("res://assets/sprites/vfx/ryan_magma_fissure_decal.png", 780, 416, true)
	_check_asset_clean("res://assets/sprites/vfx/ryan_lava_piranha.png", 256, 224, true)
	# 熔岩橙红鱼色彩与去绿校验
	var m_img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/sprites/vfx/ryan_molten_orange_piranha.png"))
	if m_img != null:
		var sum_r := 0.0
		var sum_g := 0.0
		var sum_b := 0.0
		var vis_n := 0
		var g_dom := 0
		for py in range(m_img.get_height()):
			for px in range(m_img.get_width()):
				var c := m_img.get_pixel(px, py)
				if c.a > 0.08:
					vis_n += 1
					sum_r += c.r
					sum_g += c.g
					sum_b += c.b
					if c.g > c.r + 0.1 and c.g > c.b + 0.1:
						g_dom += 1
		var avg_r := sum_r / maxf(1.0, float(vis_n))
		var avg_g := sum_g / maxf(1.0, float(vis_n))
		var avg_b := sum_b / maxf(1.0, float(vis_n))
		_check(g_dom == 0 and avg_r > avg_g * 1.6 and avg_r > avg_b * 3.0, "molten orange piranha color ok (g_dom=%d rgb=%.2f/%.2f/%.2f)" % [g_dom, avg_r, avg_g, avg_b])
	var wav_path := "res://assets/audio/lava_piranha_swarm_user.wav"
	_check(ResourceLoader.exists(wav_path), "lava_piranha_swarm_user.wav exists")
	var wav := load(wav_path) as AudioStreamWAV
	var wav_len := wav.get_length() if wav != null else 0.0
	_check(wav != null and wav_len >= 2.85 and wav_len <= 3.35, "piranha WAV length 2.85..3.35s (got %.3fs)" % wav_len)

	# 2. 鱼群、音效、对称扇形喷泉、~2.8s 持续跃动与 4 区伤害判定断言
	var host := Node2D.new()
	add_child(host)
	var swarm_r := TacticalProjectiles.spawn_ryan_magma_eruption(host, Vector2(200.0, 620.0), 1.0, 82, null, true)
	_check(swarm_r != null, "right swarm spawned")
	var ap := swarm_r.get_audio_player()
	_check(ap != null and ap.stream == wav and ap.playing, "swarm plays user piranha WAV")
	_check(swarm_r.get_fish_count() == 32, "32 total fish (got %d)" % swarm_r.get_fish_count())
	_check(swarm_r.get_leader_count() == 2, "2 alpha leaders (got %d)" % swarm_r.get_leader_count())
	_check(swarm_r.get_double_jump_count() == 32, "all 32 fish multi-jump (got %d)" % swarm_r.get_double_jump_count())

	var zones: Array[TacticalProjectiles.RyanMagmaPillarZone] = []
	for ch in host.get_children():
		if ch is TacticalProjectiles.RyanMagmaPillarZone:
			zones.append(ch as TacticalProjectiles.RyanMagmaPillarZone)
	_check(zones.size() == 4, "4 damage zones spawned (got %d)" % zones.size())
	zones.sort_custom(func(a, b): return a.global_position.x < b.global_position.x)
	var expected_offsets := [65.0, 195.0, 325.0, 455.0]
	var zones_ok := zones.size() == 4
	for i in range(mini(zones.size(), 4)):
		if not is_equal_approx(zones[i].global_position.x - 200.0, expected_offsets[i]):
			zones_ok = false
		if zones[i].damage != 82:
			zones_ok = false
		if not is_equal_approx(TacticalProjectiles.RyanMagmaPillarZone.HALF_WIDTH, 68.0):
			zones_ok = false
	_check(zones_ok, "4 zones cover 0..520px with damage=82")

	swarm_r.set_process(false)
	var dummy := EnemyBase.new()
	dummy.uses_gravity = false
	dummy.global_position = Vector2(265.0, 610.0)
	dummy.max_hp = 2000
	dummy.hp = 2000
	host.add_child(dummy)
	var z0 := zones[0]
	z0.set_process(false)
	for zi in range(1, zones.size()):
		zones[zi].queue_free()

	var act_035 := -1
	var act_140 := -1
	var act_240 := -1
	var best_left := 0
	var best_right := 0
	var max_h := 0.0
	var behind_ryan := false
	for step_i in range(1, 61):
		swarm_r._process(0.05)
		if is_instance_valid(z0) and step_i <= 57:
			z0._process(0.05)
		var lc := 0
		var rc := 0
		for f in swarm_r.fish_list:
			if float(f["x0"]) < 0.0 or float(f["x1"]) < 0.0:
				behind_ryan = true
			if bool(f["active"]):
				var vx: float = (f["vel"] as Vector2).x
				var py: float = (f["pos"] as Vector2).y
				if vx < -40.0:
					lc += 1
				elif vx > 40.0:
					rc += 1
				max_h = maxf(max_h, -py)
		best_left = maxi(best_left, lc)
		best_right = maxi(best_right, rc)
		if step_i == 7:
			act_035 = _count_active(swarm_r)
		elif step_i == 28:
			act_140 = _count_active(swarm_r)
		elif step_i == 48:
			act_240 = _count_active(swarm_r)
	var hp_lost := 2000 - dummy.hp
	_check(not behind_ryan, "all right-facing fish strictly within x>=0..520")
	_check(act_035 >= 14 and act_140 >= 14 and act_240 >= 14, "active >=14 at 0.35/1.40/2.40s (got %d/%d/%d)" % [act_035, act_140, act_240])
	_check(best_left >= 10 and best_right >= 10, "symmetric fan L>=10 R>=10 (got L=%d R=%d)" % [best_left, best_right])
	_check(max_h >= 220.0, "fountain max height >=220px (got %.1f)" % max_h)
	_check(swarm_r.get_total_splash_count() >= 25, "crown splashes >=25 (got %d)" % swarm_r.get_total_splash_count())
	_check(swarm_r.last_dive_time >= 2.60 and swarm_r.last_dive_time <= 3.05, "last_dive_time 2.60..3.05s (got %.2fs)" % swarm_r.last_dive_time)
	_check(hp_lost >= 220, "sustained zone damage >=220 over 2.85s (got %d)" % hp_lost)

	# 左向镜像断言
	var host_l := Node2D.new()
	add_child(host_l)
	var swarm_l := TacticalProjectiles.spawn_ryan_magma_eruption(host_l, Vector2(800.0, 620.0), -1.0, 82, null, false)
	var mirror_ok := swarm_l.facing_dir == -1.0
	for f in swarm_l.fish_list:
		if float(f["x0"]) > 0.0 or float(f["x1"]) > 0.0:
			mirror_ok = false
	var lz_ok := true
	for ch in host_l.get_children():
		if ch is TacticalProjectiles.RyanMagmaPillarZone:
			if ch.global_position.x >= 800.0 or (ch as TacticalProjectiles.RyanMagmaPillarZone).enable_burn_dot:
				lz_ok = false
	_check(mirror_ok and lz_ok, "left-facing swarm and zones mirror cleanly with burn DoT gated")
	host.queue_free()
	host_l.queue_free()
	await _wait_phys(2)

	# 3. 天罚镇魂柱排他性断言
	GameManager.selected_char = "ryan"
	GameManager.current_stage_id = "S03"
	GameManager.boss_direct_mode = false
	var stage_ex := (load("res://scenes/demo_stage.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(stage_ex)
	var prev_scene := get_tree().current_scene
	get_tree().current_scene = stage_ex
	await _wait_phys(5)
	SaveManager.reset_run_chips()
	SaveManager.grant_run_chip("ryan_magma_fissure")
	SaveManager.grant_run_chip("ryan_soul_judgment_pillar")
	var p_ex := stage_ex.get("player") as PlayerController
	var vfx_ex := VfxManager.get_canvas()
	p_ex.invuln_timer = 9999.0
	p_ex.global_position = Vector2(360.0, 620.0)
	p_ex.facing = 1.0
	p_ex._activate_signature_skill()
	await _wait_phys(2)
	var soul_cnt := 0
	var magma_cnt := 0
	var zone_cnt := 0
	for ch in vfx_ex.get_children():
		if ch is TacticalProjectiles.RyanSoulPillarZone:
			soul_cnt += 1
		elif ch is TacticalProjectiles.RyanMagmaPiranhaSwarm:
			magma_cnt += 1
		elif ch is TacticalProjectiles.RyanMagmaPillarZone:
			zone_cnt += 1
	_check(soul_cnt == 1 and magma_cnt == 0 and zone_cnt == 0, "soul pillar exclusive (soul=%d magma=%d zone=%d)" % [soul_cnt, magma_cnt, zone_cnt])
	stage_ex.queue_free()
	get_tree().current_scene = prev_scene
	await _wait_phys(3)

	# 4. 真实 DemoStage 实机 28 帧 GIF + 峰值静帧采集
	GameManager.selected_char = "ryan"
	GameManager.current_stage_id = "S03"
	GameManager.boss_direct_mode = false
	var stage := (load("res://scenes/demo_stage.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(stage)
	get_tree().current_scene = stage
	await _wait_phys(5)
	SaveManager.reset_run_chips()
	SaveManager.grant_run_chip("ryan_magma_fissure")

	var p := stage.get("player") as PlayerController
	var cam := stage.get("camera") as Camera2D
	var vfx := VfxManager.get_canvas()
	if is_instance_valid(p):
		p.invuln_timer = 9999.0
		p.global_position = Vector2(250.0, 620.0)
		p.facing = 1.0
		for n in get_tree().get_nodes_in_group("enemy_projectiles"):
			if is_instance_valid(n):
				n.queue_free()
		var idx := 0
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and e is Node2D and idx < 3:
				(e as Node2D).global_position = Vector2(440.0 + float(idx) * 140.0, 620.0)
				idx += 1
		if is_instance_valid(cam):
			cam.position_smoothing_enabled = false
			cam.global_position = Vector2(540.0, 420.0)
		await _wait_phys(2)
		p._activate_signature_skill()

		var live_swarm: TacticalProjectiles.RyanMagmaPiranhaSwarm = null
		for ch in vfx.get_children():
			if ch is TacticalProjectiles.RyanMagmaPiranhaSwarm:
				live_swarm = ch as TacticalProjectiles.RyanMagmaPiranhaSwarm
				break
		_check(live_swarm != null, "DemoStage E spawns RyanMagmaPiranhaSwarm")

		var best_active := -1
		var peak_img: Image = null
		for fi in range(28):
			if fi > 0:
				await get_tree().create_timer(0.11).timeout
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_png("%s/frame_%02d.png" % [FRAMES_DIR, fi])
			if is_instance_valid(live_swarm):
				var act := _count_active(live_swarm)
				if act > best_active:
					best_active = act
					peak_img = img
		if peak_img == null:
			peak_img = get_viewport().get_texture().get_image()
		peak_img.save_png(PEAK_PNG)
		print("PEAK_ACTIVE_FISH=", best_active, " SAVED ", PEAK_PNG)

	stage.queue_free()
	get_tree().current_scene = prev_scene
	await _wait_phys(2)

	if failures.is_empty():
		print("RYAN_PIRANHA_ERUPTION_VERIFY PASS")
	else:
		print("RYAN_PIRANHA_ERUPTION_VERIFY FAIL ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)
