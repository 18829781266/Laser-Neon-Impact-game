extends Node2D
## 星野黑曜石品红跟踪导弹精灵图 + 紧致锥形喷口尾焰自动化验证与实机截图
## 1) 校验 hoshino_homing_missile.png 尺寸 (256x60)、显示宽度 (58px)、弹体长度 (~41.5px)、中部锚定与 pixelfx_key；
## 2) 校验曲线追踪转弯 rotation 对齐速度方向、无长拖尾光带残余与纹理缺失降级绘制；
## 3) 输出特写飞行图 player_missiles_closeup.png 和真实战斗齐射图 player_missiles_ingame.png。

const OUT_DIR := "res://tests/hoshino_missile_verify_output"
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

func _ready() -> void:
	SaveManager.save_path = SaveManager.TEST_SAVE_PATH
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_run()

func _run() -> void:
	# 1. 资源与锚点断言
	var tex_path := TacticalProjectiles.HoshinoMicroMissile.MISSILE_TEX_PATH
	_check(ResourceLoader.exists(tex_path), "missile texture exists")
	var tex := load(tex_path) as Texture2D
	_check(tex != null and tex.get_width() == 256 and tex.get_height() == 60, "missile texture 256x60")

	var bg := ColorRect.new()
	bg.color = Color(0.055, 0.058, 0.115, 1.0)
	bg.size = Vector2(1280, 720)
	bg.z_index = -20
	add_child(bg)

	var test_host := Node2D.new()
	add_child(test_host)

	var dummy := EnemyBase.new()
	dummy.uses_gravity = false
	dummy.global_position = Vector2(960.0, 220.0)
	dummy.max_hp = 9999
	dummy.hp = 9999
	test_host.add_child(dummy)

	var m := TacticalProjectiles.HoshinoMicroMissile.new()
	m.global_position = Vector2(260.0, 500.0)
	m.facing_dir = 1.0
	m.belly_launch = true
	m.launch_angle = -0.35
	test_host.add_child(m)
	m.set_process(false)

	var sp := m.get("_sp") as Sprite2D
	_check(sp != null and str(sp.get_meta("pixelfx_key", "")) == "fx_micro_missile", "sprite attached with pixelfx_key")
	if sp != null and sp.texture != null:
		var disp_w := float(sp.texture.get_width()) * sp.scale.x
		var body_len := disp_w * (1403.0 / 1959.0)
		_check(is_equal_approx(disp_w, 58.0) and disp_w <= 64.0, "display width == 58px (got %.2f)" % disp_w)
		_check(body_len >= 38.0 and body_len <= 46.0, "body length ~41.5px (got %.2f)" % body_len)
		_check(sp.offset.x < -150.0 and sp.offset.y < -25.0, "body midpoint anchored at origin (off=%s)" % str(sp.offset))

	# 2. 追踪转弯 + 无长拖尾残余断言
	for _i in range(30):
		m._process(0.015)
	_check(is_equal_approx(m.rotation, m._vel.angle()), "rotation aligns with velocity after homing turn")
	_check(not ("_trail_pts" in m), "long world-space ribbon trail removed")

	# 降级绘制断言
	m.force_fallback_draw = true
	m._process(0.015)
	_check(sp == null or not sp.visible, "fallback hides sprite cleanly")
	m.queue_free()
	dummy.queue_free()

	# 3. 6 枚多角度弧线飞行特写截图 (player_missiles_closeup.png)
	var showcase_target := EnemyBase.new()
	showcase_target.uses_gravity = false
	showcase_target.global_position = Vector2(1140.0, 355.0)
	showcase_target.max_hp = 99999
	showcase_target.hp = 99999
	test_host.add_child(showcase_target)

	var fan_configs := [
		{"pos": Vector2(210, 180), "ang": -0.45, "belly": false, "steps": 24},
		{"pos": Vector2(220, 270), "ang": -0.25, "belly": true,  "steps": 22},
		{"pos": Vector2(240, 360), "ang": -0.10, "belly": true,  "steps": 26},
		{"pos": Vector2(230, 445), "ang":  0.08, "belly": true,  "steps": 23},
		{"pos": Vector2(205, 535), "ang":  0.25, "belly": true,  "steps": 25},
		{"pos": Vector2(250, 610), "ang": -0.30, "belly": false, "steps": 21},
	]
	for cfg in fan_configs:
		var fm := TacticalProjectiles.HoshinoMicroMissile.new()
		fm.global_position = cfg["pos"]
		fm.facing_dir = 1.0
		fm.belly_launch = bool(cfg["belly"])
		fm.launch_angle = float(cfg["ang"])
		fm._target = showcase_target
		test_host.add_child(fm)
		fm.set_process(false)
		for _s in range(int(cfg["steps"])):
			fm._process(0.014)
		fm.queue_redraw()

	await get_tree().create_timer(0.10).timeout
	await RenderingServer.frame_post_draw
	var img_close := get_viewport().get_texture().get_image()
	var out_abs := ProjectSettings.globalize_path(OUT_DIR)
	img_close.save_png(out_abs + "/player_missiles_closeup.png")
	print("SHOT player_missiles_closeup.png ", img_close.get_size())

	test_host.queue_free()
	bg.queue_free()
	await _wait_phys(2)

	# 4. 真实 DemoStage 战斗实机图 (星野 + 进化僚机腹下3连射 + 蜂巢微导弹多枚齐飞)
	GameManager.reset_stage_stats()
	GameManager.selected_char = "hoshino"
	GameManager.current_stage_id = "S03"
	GameManager.boss_direct_mode = false
	SaveManager.grant_run_chip("hoshino_orbit_drone")
	SaveManager.grant_run_chip("hoshino_drone_swarm")
	SaveManager.grant_run_chip("hoshino_mothership_swarm")
	SaveManager.grant_run_chip("hoshino_micro_missiles")

	var stage := (load("res://scenes/demo_stage.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(stage)
	var prev_scene := get_tree().current_scene
	get_tree().current_scene = stage
	await _wait_phys(5)

	var p := stage.get("player") as PlayerController
	var vfx := VfxManager.get_canvas()
	if is_instance_valid(p):
		p.invuln_timer = 9999.0
		p.global_position = Vector2(360.0, 620.0)
		p.facing = 1.0
		p.refresh_chip_bonuses()
		var cam := stage.get("camera") as Camera2D
		if is_instance_valid(cam):
			cam.position_smoothing_enabled = false
			cam.global_position = Vector2(680.0, 360.0)
		var target_enemy: Node2D = null
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and e is Node2D:
				target_enemy = e as Node2D
				target_enemy.global_position = Vector2(960.0, 520.0)
				break
		if vfx != null:
			# 触发星野肩部蜂巢弹 + 进化僚机腹下齐射3发 (共5枚齐飞!)
			var drone_muz := p.global_position + Vector2(-24.0, -96.0)
			for child in p.get_children():
				if child is TacticalProjectiles.HoshinoOrbitDroneNode:
					child.set("_salvo_pose_t", 0.35)
					child.set("_muzzle_flash_t", 0.22)
					drone_muz = (child as TacticalProjectiles.HoshinoOrbitDroneNode).get_belly_muzzle_world(1.0)
			for ang in [-0.28, 0.0, 0.28]:
				var sm := TacticalProjectiles.HoshinoMicroMissile.new()
				sm.global_position = drone_muz
				sm.facing_dir = 1.0
				sm.belly_launch = true
				sm.launch_angle = ang
				sm._target = target_enemy
				vfx.add_child(sm)
			for ang2 in [-0.55, -0.18]:
				var mm := TacticalProjectiles.HoshinoMicroMissile.new()
				mm.global_position = p.global_position + Vector2(16.0, -76.0)
				mm.facing_dir = 1.0
				mm.belly_launch = false
				mm.launch_angle = ang2
				mm._target = target_enemy
				vfx.add_child(mm)
		await _wait_phys(20)
		await RenderingServer.frame_post_draw
		var img_game := get_viewport().get_texture().get_image()
		img_game.save_png(out_abs + "/player_missiles_ingame.png")
		print("SHOT player_missiles_ingame.png ", img_game.get_size())

	stage.queue_free()
	get_tree().current_scene = prev_scene
	await _wait_phys(2)

	if failures.is_empty():
		print("HOSHINO_MISSILE_VERIFY PASS")
	else:
		print("HOSHINO_MISSILE_VERIFY FAIL ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)
