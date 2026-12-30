extends Node2D
## H5 移动端触屏 HUD 多分辨率自适应（16:9 / 19.5:9 / 20.5:9）+ 纯图标按键 + 云存档合并自检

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

func _verify_layout_at(sz: Vector2i, hud: GameHud, tc: MobileTouchControls, tag: String) -> void:
	get_window().size = sz
	await _wait_frames(10)
	var vp := hud._root.size
	var lay := tc.get_layout()
	var buttons: Array = lay["buttons"]
	var by_id: Dictionary = {}
	for b in buttons:
		by_id[str(b["id"])] = b

	var atk: Dictionary = by_id["attack"]
	var atk_pos: Vector2 = atk["pos"]
	_check(atk_pos.x >= vp.x - 145.0, "%s attack anchored right (x=%.1f w=%.1f)" % [tag, atk_pos.x, vp.x])
	_check(atk_pos.y >= vp.y - 115.0, "%s attack anchored bottom (y=%.1f h=%.1f)" % [tag, atk_pos.y, vp.y])

	# 任意两按钮不重叠，保持 >= 16px 净空
	for i in range(buttons.size()):
		for j in range(i + 1, buttons.size()):
			var b1: Dictionary = buttons[i]
			var b2: Dictionary = buttons[j]
			var d := (b1["pos"] as Vector2).distance_to(b2["pos"] as Vector2)
			var min_d := float(b1["r"]) + float(b2["r"]) + 16.0
			_check(d >= min_d, "%s no overlap %s-%s (d=%.1f >= %.1f)" % [tag, b1["id"], b2["id"], d, min_d])

	# 底部居中仪表不撞左摇杆与右技能簇
	var joy_right := (lay["joy_base"] as Vector2).x + float(lay["joy_r"])
	var ult_left := hud._ult_ring.position.x
	var wp_right := hud._weapon_panel.position.x + hud._weapon_panel.size.x * hud._weapon_panel.scale.x
	var min_btn_left := vp.x
	for b in buttons:
		min_btn_left = minf(min_btn_left, (b["pos"] as Vector2).x - float(b["r"]))
	_check(joy_right < ult_left - 16.0, "%s joy clear of ult ring (joy_r=%.1f ult_l=%.1f)" % [tag, joy_right, ult_left])
	_check(wp_right < min_btn_left - 16.0, "%s weapon panel clear of buttons (wp_r=%.1f btn_l=%.1f)" % [tag, wp_right, min_btn_left])

	# 右上工具栏避让 TapTap 悬浮胶囊
	var tr_right := hud._top_right_bar.position.x + hud._top_right_bar.size.x
	_check(tr_right <= vp.x - 108.0, "%s top right bar clears TapTap capsule (end=%.1f w=%.1f)" % [tag, tr_right, vp.x])

func _run() -> void:
	# 1. TapService 非 Tap 环境静默降级
	_check(not TapService.has_cloud_save(), "non-web has_cloud_save is false")
	_check(not TapService.has_leaderboard(), "non-web has_leaderboard is false")
	_check(not TapService.has_achievements(), "non-web has_achievements is false")
	_check(not TapService.open_leaderboard(), "open_leaderboard safe no-op")
	_check(not TapService.show_achievements(), "show_achievements safe no-op")

	# 2. SaveManager.merge_cloud_data 只升不降合并
	SaveManager.cyber_chips = 500
	SaveManager.upgrades["atk_boost"] = 3
	SaveManager.upgrades["crit_boost"] = 1
	SaveManager.cleared_stages = {"S01": "A", "S02": "B"}
	SaveManager.preferred_chips = {"hoshino": "hoshino_drone_swarm", "ryan": ""}
	var changed := SaveManager.merge_cloud_data({
		"cyber_chips": 200,
		"upgrades": {"atk_boost": 1, "crit_boost": 4},
		"cleared_stages": {"S01": "C", "S02": "S", "S03": "A"},
		"preferred_chips": {"hoshino": "hoshino_cryo_rounds", "ryan": "ryan_iaido_flash"},
	})
	_check(changed and SaveManager.cyber_chips == 500 and int(SaveManager.upgrades["crit_boost"]) == 4 and str(SaveManager.cleared_stages["S02"]) == "S", "merge_cloud_data upward merge")

	# 3. 手机触屏 HUD 多分辨率验证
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
	var tc := hud._touch_controls if hud != null else null
	var player := stage.get("player") as PlayerController
	if player == null:
		player = stage.find_child("Player*", true, false) as PlayerController

	_check(hud != null and tc != null and tc.visible, "MobileTouchControls mounted & visible")
	_check(hud != null and not hud._bottom_dock.visible, "keyboard dock hidden in mobile mode")
	_check(player != null, "player spawned in demo_stage")

	if player != null and hud != null and tc != null:
		# 16:9 雷恩截图与断言
		player.switch_character("ryan") if player.has_method("switch_character") else null
		await _verify_layout_at(Vector2i(1280, 720), hud, tc, "16x9")
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("C:/Users/admin/.gemini/antigravity/brain/b8b49936-d29d-422f-84b9-97acf342ad4c/mobile_hud_16x9_ryan.png")

		# 19.5:9 iPhone 全面屏断言
		await _verify_layout_at(Vector2i(1560, 720), hud, tc, "19.5x9")

		# 20.5:9 安卓修长全面屏断言 + 星野截图
		if player.char_id != "hoshino":
			tc.simulate_touch_action("switch_char", true)
			await _wait_frames(4)
			tc.simulate_touch_action("switch_char", false)
			await _wait_frames(8)
		player.facing = 1.0
		tc.simulate_touch_action("move_right", true)
		tc.simulate_touch_action("attack", true)
		await _verify_layout_at(Vector2i(1640, 720), hud, tc, "20.5x9")
		_check(player.facing > 0.0, "hoshino keeps facing right under dual touch move_right + attack")
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("C:/Users/admin/.gemini/antigravity/brain/b8b49936-d29d-422f-84b9-97acf342ad4c/mobile_hud_20x9_hoshino.png")

		tc.release_all()
		_check(not Input.is_action_pressed("move_right") and not Input.is_action_pressed("attack"), "release_all clears stuck actions")

		# 4. Mobile performance guards self-check
		await _wait_frames(4)
		var rc_before: int = tc._redraw_count
		await _wait_frames(15)
		var rc_after: int = tc._redraw_count
		_check(rc_after == rc_before, "idle MobileTouchControls suppresses redundant redraws (%d == %d)" % [rc_after, rc_before])

		AudioSynth._sfx_last_msec.erase("bullet_hit")
		AudioSynth.play_sfx("bullet_hit")
		var t_first := int(AudioSynth._sfx_last_msec.get("bullet_hit", -1))
		AudioSynth.play_sfx("bullet_hit")
		var t_second := int(AudioSynth._sfx_last_msec.get("bullet_hit", -2))
		_check(t_first >= 0 and t_first == t_second, "AudioSynth deduplicates back-to-back same-frame SFX")

		var swarm := TacticalProjectiles.RyanMagmaPiranhaSwarm.new()
		swarm.global_position = player.global_position
		stage.add_child(swarm)
		await _wait_frames(20)
		_check(is_instance_valid(swarm) and swarm.get_fish_count() == 32, "RyanMagmaPiranhaSwarm runs 20 frames with 32 fish")
		swarm.queue_free()

	GameManager.force_mobile_touch = false
	if failures.is_empty():
		print("ALL H5 MOBILE CHECKS PASSED!")
		get_tree().quit(0)
	else:
		printerr("FAILED: ", failures)
		get_tree().quit(1)
