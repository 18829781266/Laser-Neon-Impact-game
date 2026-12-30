extends Node2D
## H5 移动端触屏 HUD + TapTap 云存档合并 + 平台服务降级自检

var failures: Array[String] = []

func _check(cond: bool, label: String) -> void:
	if cond:
		print("OK ", label)
	else:
		failures.append(label)
		printerr("FAIL ", label)

func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _ready() -> void:
	SaveManager.save_path = SaveManager.TEST_SAVE_PATH
	_run()

func _run() -> void:
	# 1. TapService 非 Tap 环境静默降级
	_check(not TapService.has_cloud_save(), "non-web has_cloud_save is false")
	_check(not TapService.has_leaderboard(), "non-web has_leaderboard is false")
	_check(not TapService.has_achievements(), "non-web has_achievements is false")
	_check(not TapService.open_leaderboard(), "open_leaderboard safe no-op")
	_check(not TapService.show_achievements(), "show_achievements safe no-op")
	TapService.unlock_achievement("first_clear")
	TapService.submit_campaign_score()

	# 2. SaveManager.merge_cloud_data 只升不降合并
	SaveManager.cyber_chips = 500
	SaveManager.upgrades["atk_boost"] = 3
	SaveManager.upgrades["crit_boost"] = 1
	SaveManager.cleared_stages = {"S01": "A", "S02": "B"}
	SaveManager.preferred_chips = {"hoshino": "hoshino_drone_swarm", "ryan": ""}
	var changed := SaveManager.merge_cloud_data({
		"cyber_chips": 200, # 低于本地，必须保留 500
		"upgrades": {"atk_boost": 1, "crit_boost": 4}, # atk 保留 3，crit 升 4
		"cleared_stages": {"S01": "C", "S02": "S", "S03": "A"}, # S01 保留 A，S02 升 S，新增 S03
		"preferred_chips": {"hoshino": "hoshino_cryo_rounds", "ryan": "ryan_iaido_flash"}, # hoshino 保留本地，ryan 补空
	})
	_check(changed, "merge_cloud_data reports changed")
	_check(SaveManager.cyber_chips == 500, "cloud lower chips does not overwrite local")
	_check(int(SaveManager.upgrades["atk_boost"]) == 3, "cloud lower upgrade does not overwrite local")
	_check(int(SaveManager.upgrades["crit_boost"]) == 4, "cloud higher upgrade merges upward")
	_check(str(SaveManager.cleared_stages["S01"]) == "A", "cloud lower rank does not overwrite local")
	_check(str(SaveManager.cleared_stages["S02"]) == "S", "cloud higher rank merges upward")
	_check(str(SaveManager.cleared_stages["S03"]) == "A", "cloud new stage merged")
	_check(str(SaveManager.preferred_chips["hoshino"]) == "hoshino_drone_swarm", "local preferred chip kept")
	_check(str(SaveManager.preferred_chips["ryan"]) == "ryan_iaido_flash", "empty preferred chip filled from cloud")
	_check(TapService.compute_campaign_score() >= 30000, "campaign score formula positive")

	# 3. 手机触屏 HUD + 左摇杆向右 + 右手普攻不因模拟鼠标翻转朝向
	GameManager.force_mobile_touch = true
	GameManager.selected_char = "hoshino"
	GameManager.current_stage_id = "S01"
	GameManager.boss_direct_mode = false
	var stage_scn := load("res://scenes/demo_stage.tscn") as PackedScene
	var stage := stage_scn.instantiate() as Node2D
	add_child(stage)
	await _wait_frames(18)

	var hud := stage.get_node_or_null("GameHud") as GameHud
	if hud == null:
		hud = get_tree().get_first_node_in_group("hud") as GameHud
	_check(hud != null and hud._touch_controls != null, "GameHud mounts MobileTouchControls")
	_check(hud != null and hud._touch_controls.visible, "MobileTouchControls visible in mobile mode")
	_check(hud != null and not hud._bottom_dock.visible, "keyboard dock hidden in mobile mode")

	var player := stage.get("player") as PlayerController
	if player == null:
		player = stage.find_child("Player*", true, false) as PlayerController
	_check(player != null, "player spawned in demo_stage")
	if player != null and hud != null and hud._touch_controls != null:
		player.facing = 1.0
		var tc := hud._touch_controls
		tc.simulate_touch_action("move_right", true)
		tc.simulate_touch_action("attack", true)
		await _wait_frames(16)
		_check(player.facing > 0.0, "hoshino keeps facing right under dual touch move_right + attack")
		_check(Input.is_action_pressed("move_right") and Input.is_action_pressed("attack"), "virtual actions pressed simultaneously")

		await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		if shot != null:
			var out_p := "C:/Users/admin/.gemini/antigravity/brain/b8b49936-d29d-422f-84b9-97acf342ad4c/mobile_touch_hud_preview.png"
			shot.save_png(out_p)
			print("SAVED ", out_p)

		tc.release_all()
		_check(not Input.is_action_pressed("move_right") and not Input.is_action_pressed("attack"), "release_all clears stuck actions")

	GameManager.force_mobile_touch = false
	if failures.is_empty():
		print("ALL H5 MOBILE CHECKS PASSED!")
		get_tree().quit(0)
	else:
		printerr("FAILED: ", failures)
		get_tree().quit(1)
