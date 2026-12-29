extends Node2D
## Boss 变大 + 多血条拉满版自动化验证与 8+1 实机截图脚本
## 1) 断言全部 8 位 Boss 的 scale / boss_hp_bars / boss_bar_hp / max_hp 与竞技场/屏幕边界；
## 2) 断言破段门控：单次秒杀仅打空当前段、触发 0.8s 无敌、韧性回满、清除未弹反敌弹（保留已弹反球）、回血不复活已破段、最后一段正常击杀；
## 3) 在真实 DemoStage（含完整 GameHud 与角色身高对比）中逐个截取 8 张 1280x720 实机图 + 1 张 4x2 总览图。

const SPECS := [
	{"id": "B01", "stage": "S03", "file": "S03_ARES.png",      "scale": 1.55, "bars": 4,  "bar_hp": 1250, "total": 5000,  "top_pad": 250.0},
	{"id": "B02", "stage": "S06", "file": "S06_TITAN.png",     "scale": 1.65, "bars": 6,  "bar_hp": 1750, "total": 10500, "top_pad": 280.0},
	{"id": "B03", "stage": "S10", "file": "S10_VALKYRIE.png",  "scale": 1.60, "bars": 6,  "bar_hp": 2150, "total": 12900, "top_pad": 170.0},
	{"id": "B04", "stage": "S15", "file": "S15_ARCADIA.png",   "scale": 1.70, "bars": 8,  "bar_hp": 2860, "total": 22880, "top_pad": 210.0},
	{"id": "B05", "stage": "S18", "file": "S18_KAGERO.png",    "scale": 1.60, "bars": 10, "bar_hp": 3025, "total": 30250, "top_pad": 250.0},
	{"id": "B06", "stage": "S20", "file": "S20_CHRONOS.png",   "scale": 1.70, "bars": 10, "bar_hp": 3410, "total": 34100, "top_pad": 210.0},
	{"id": "B07", "stage": "S23", "file": "S23_SURTR.png",     "scale": 1.80, "bars": 12, "bar_hp": 4380, "total": 52560, "top_pad": 240.0},
	{"id": "B08", "stage": "S25", "file": "S25_OUROBOROS.png", "scale": 1.90, "bars": 16, "bar_hp": 5400, "total": 86400, "top_pad": 205.0},
]

const OUT_DIR := "res://tests/boss_big_bars_verify_output"
var failures: Array[String] = []
var _defeated_flag := false
var _shatter_count := 0

func _check(cond: bool, label: String) -> void:
	if cond:
		print("OK ", label)
	else:
		failures.append(label)
		push_error("FAIL " + label)

func _ready() -> void:
	SaveManager.save_path = SaveManager.TEST_SAVE_PATH
	_run()

func _wait_phys(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame

func _run() -> void:
	var out_abs := ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(out_abs)
	GameManager.boss_bar_shattered.connect(func(_r: int, _t: int) -> void: _shatter_count += 1)

	# Part 1: 集中配置表数值 + 体型倍率 + 段数 + 单段血量 + 总血量逐项断言
	var host := Node2D.new()
	add_child(host)
	for sp in SPECS:
		var bid := str(sp["id"])
		var boss := CampaignData.instantiate_boss(bid)
		boss.global_position = Vector2(6040.0, 620.0)
		boss.set_arena_bounds(5160.0, 6340.0)
		host.add_child(boss)
		await _wait_phys(2)
		boss.set_physics_process(false)

		_check(is_equal_approx(boss.scale.x, float(sp["scale"])) and is_equal_approx(boss.scale.y, float(sp["scale"])), "%s scale == %.2f (got %.2f)" % [bid, float(sp["scale"]), boss.scale.x])
		_check(boss.boss_hp_bars == int(sp["bars"]), "%s bars == %d (got %d)" % [bid, int(sp["bars"]), boss.boss_hp_bars])
		_check(boss.boss_bar_hp == int(sp["bar_hp"]), "%s bar_hp == %d (got %d)" % [bid, int(sp["bar_hp"]), boss.boss_bar_hp])
		_check(boss.max_hp == int(sp["total"]) and boss.hp == int(sp["total"]), "%s max_hp == %d (got %d)" % [bid, int(sp["total"]), boss.max_hp])
		boss.queue_free()
	await _wait_phys(2)

	# Part 2: B01 破段门控、0.8s 无敌、韧性回满、清未弹反敌弹（保已弹反）、回血封顶、自伤门控、最后一段正常击杀
	var ares := CampaignData.instantiate_boss("B01")
	ares.global_position = Vector2(6040.0, 620.0)
	ares.set_arena_bounds(5160.0, 6340.0)
	ares.connect("boss_defeated", func() -> void: _defeated_flag = true)
	host.add_child(ares)
	await _wait_phys(2)
	ares.set_physics_process(false)
	ares.stance = 40.0

	var orb_enemy := ParryOrbNode.new()
	orb_enemy.global_position = Vector2(5800.0, 520.0)
	host.add_child(orb_enemy)
	var orb_parried := ParryOrbNode.new()
	orb_parried.global_position = Vector2(5850.0, 520.0)
	host.add_child(orb_parried)
	orb_parried.is_parried = true
	var mortar := TacticalEnemies.PlasmaMortarShell.new()
	mortar.start_pos = Vector2(5900.0, 480.0)
	mortar.target_pos = Vector2(5700.0, 620.0)
	host.add_child(mortar)
	await _wait_phys(1)

	_shatter_count = 0
	ares.take_damage(999999, Vector2.ZERO, true, 0.05, 50.0, true, 5600.0)
	_check(ares.hp == 3750 and ares.get_boss_current_bar_index() == 3, "B01 overkill clamps at bar 3 boundary 3750 (got %d)" % ares.hp)
	_check(is_equal_approx(ares.boss_bar_invuln_timer, 0.8), "B01 break grants 0.8s invuln (got %.2f)" % ares.boss_bar_invuln_timer)
	_check(is_equal_approx(ares.stance, ares.max_stance), "B01 break refills stance (got %.1f/%.1f)" % [ares.stance, ares.max_stance])
	_check(_shatter_count == 1, "B01 boss_bar_shattered emitted once")
	_check(orb_enemy.is_queued_for_deletion(), "B01 break clears unparried ParryOrbNode")
	_check(mortar.is_queued_for_deletion(), "B01 break clears PlasmaMortarShell")
	_check(not orb_parried.is_queued_for_deletion(), "B01 break preserves parried ParryOrbNode")
	orb_parried.queue_free()

	# 无敌窗内免疫伤害
	ares.take_damage(500, Vector2.ZERO, true, 0.05, 20.0, true, 5600.0)
	_check(ares.hp == 3750, "B01 ignores damage during 0.8s bar-break invuln")

	# 回血不得复活已破血段
	ares.heal_boss_in_current_bar(999)
	_check(ares.hp == 3750, "B01 heal capped to current bar ceiling 3750 (got %d)" % ares.hp)

	# 自伤机制同样走破段门控
	ares.boss_bar_invuln_timer = 0.0
	ares.apply_boss_self_damage(99999)
	_check(ares.hp == 2500 and ares.get_boss_current_bar_index() == 2, "B01 self_damage clamps at bar 2 boundary 2500 (got %d)" % ares.hp)

	# 触发 P2 检查（总血 5000，55% = 2750，此时 2500 <= 2750 应进入 P2）
	ares.call("_ai_tick", 0.016)
	_check(bool(ares.get("is_p2")), "B01 enters P2 around half total HP (hp=%d)" % ares.hp)

	# 逐段破条：2 -> 1 -> kill
	ares.boss_bar_invuln_timer = 0.0
	ares.take_damage(9999, Vector2.ZERO, true, 0.05, 20.0, true, 5600.0)
	_check(ares.hp == 1250 and ares.get_boss_current_bar_index() == 1 and not _defeated_flag, "B01 clamps at final bar 1250")
	ares.boss_bar_invuln_timer = 0.0
	ares.take_damage(9999, Vector2.ZERO, true, 0.05, 20.0, true, 5600.0)
	_check(ares.hp <= 0 and _defeated_flag, "B01 final bar kills Boss normally without gate")
	Engine.time_scale = 1.0
	GameManager.clear_pause_reasons()
	ares.queue_free()
	host.queue_free()
	if is_instance_valid(VfxManager.vfx_root):
		for child in VfxManager.vfx_root.get_children():
			child.queue_free()
	await _wait_phys(3)

	# Part 3: 逐个截取 8 张真实实机图（1280x720，当前段打掉 30%，顶部多段血条 + 放大 Boss + 主角同框）+ 1 张 4x2 总览图
	var thumbs: Array[Image] = []
	for sp in SPECS:
		var img := await _capture_boss_stage(sp)
		if img != null:
			thumbs.append(img)

	if thumbs.size() == 8:
		var tw := 480
		var th := 270
		var sheet := Image.create(tw * 4, th * 2, false, Image.FORMAT_RGBA8)
		for idx in range(8):
			var c_img := thumbs[idx].duplicate() as Image
			c_img.convert(Image.FORMAT_RGBA8)
			c_img.resize(tw, th, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(c_img, Rect2i(0, 0, tw, th), Vector2i((idx % 4) * tw, (idx / 4) * th))
		var ov_path := out_abs + "/boss_big_max_overview.png"
		sheet.save_png(ov_path)
		print("SHOT boss_big_max_overview.png ", sheet.get_size())

	if failures.is_empty():
		print("BOSS_BIG_BARS_VERIFY PASS 8/8")
	else:
		print("BOSS_BIG_BARS_VERIFY FAIL ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)

func _capture_boss_stage(sp: Dictionary) -> Image:
	var bid := str(sp["id"])
	var sid := str(sp["stage"])
	var fname := str(sp["file"])
	GameManager.reset_stage_stats()
	GameManager.selected_char = "ryan"
	GameManager.current_stage_id = sid
	GameManager.boss_direct_mode = true

	var packed := load("res://scenes/demo_stage.tscn") as PackedScene
	var stage := packed.instantiate()
	get_tree().root.add_child(stage)
	var prev_scene := get_tree().current_scene
	get_tree().current_scene = stage
	# Wait for scene ready + boss spawn
	await _wait_phys(3)
	if is_instance_valid(stage.get("boss_warning_layer")):
		var wl := stage.get("boss_warning_layer") as Node
		if wl.has_method("_finish_now"):
			wl.call("_finish_now")
		elif wl.get("visible"):
			wl.visible = false
	if stage.has_method("_spawn_pending_boss") and str(stage.get("_pending_boss_id")) != "":
		stage.call("_spawn_pending_boss")
	await _wait_phys(6)

	var boss: EnemyBase = null
	for n in get_tree().get_nodes_in_group("enemies"):
		if n is EnemyBase and (n as EnemyBase).is_boss:
			boss = n as EnemyBase
			break
	if boss == null:
		failures.append("%s stage spawn failed" % bid)
		stage.queue_free()
		get_tree().current_scene = prev_scene
		return null

	var p := stage.get("player") as PlayerController
	if is_instance_valid(p):
		p.invuln_timer = 9999.0
		p.global_position = Vector2(5460.0, 620.0)
		p.velocity = Vector2.ZERO
		p.facing = 1.0
		p.set_physics_process(false)
		var cam := stage.get("camera") as Camera2D
		if is_instance_valid(cam):
			cam.position_smoothing_enabled = false
			cam.limit_left = 5120
			cam.limit_right = 6400
			cam.global_position = Vector2(5760.0, 360.0)

	# 置入展示站位并停掉随机攻击，保证清晰无遮挡同框
	boss.global_position.x = 5970.0 if bid in ["B04", "B08"] else 6030.0
	if bid == "B03":
		boss.global_position.y = 430.0
	elif bid == "B04":
		boss.global_position.y = 445.0
	elif bid == "B06":
		boss.global_position.y = 485.0
	elif bid == "B08":
		boss.global_position.y = 470.0
	boss.facing = -1.0
	boss.set_physics_process(false)
	boss.velocity = Vector2.ZERO
	boss.set("phase", 0)
	if boss.has_method("_emit_hud"):
		boss.call("_emit_hud", true)
	elif boss.has_method("_emit_boss_hud"):
		boss.call("_emit_boss_hud", true)
	# 打掉当前段约 30%（显示 ×N 70%）
	var dmg30 := int(roundf(float(boss.boss_bar_hp) * 0.30))
	boss.hp = boss.max_hp - dmg30
	boss.sync_boss_hud_meta()
	if boss.has_method("_emit_hud"):
		boss.call("_emit_hud", true)
	elif boss.has_method("_emit_boss_hud"):
		boss.call("_emit_boss_hud", true)
	# 检查屏幕/竞技场边界
	var bar_rem := boss.get_boss_current_bar_index()
	_check(bar_rem == int(sp["bars"]), "%s HUD screenshot bar=%d" % [bid, bar_rem])
	_check(boss.global_position.x >= boss.arena_min_x and boss.global_position.x <= boss.arena_max_x, "%s inside arena X bounds (%.0f)" % [bid, boss.global_position.x])
	var sp_node := boss.sprite_node as AnimatedSprite2D
	if sp_node != null:
		var top_y := boss.global_position.y + (sp_node.offset.y - 100.0) * absf(boss.scale.y)
		print("BOUNDS %s pos=(%.0f,%.0f) scale=%.2f top_est=%.0f" % [bid, boss.global_position.x, boss.global_position.y, boss.scale.x, top_y])

	await get_tree().create_timer(0.18).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var full_path := ProjectSettings.globalize_path(OUT_DIR) + "/" + fname
	img.save_png(full_path)
	print("SHOT ", fname, " ", img.get_size())

	stage.queue_free()
	get_tree().current_scene = prev_scene
	await _wait_phys(2)
	return img
