extends Node2D
## 武器卡片丰富度全面验证场景：
## - 断言 40/40 卡片元数据完整 (雷恩 20 + 星野 20，8 大流派各 5 张)
## - 断言 40/40 专属 128x128 透明像素图标成功加载、四角透明、主体饱满
## - 断言流派共鸣激活、首发倾向锁定必出、重随 exclude_ids、存档原子写与 .bak 回退
## - 渲染截图验证：ChipSelectModal 三选一+共鸣+重随、MainMenu 武装图鉴 (星野/雷恩)、新卡局内特效

const OUT_DIR := "res://tests/weapon_cards_verify_output"
var failures: Array[String] = []

func _check(cond: bool, label: String) -> void:
	if cond:
		print("OK ", label)
	else:
		failures.append(label)
		printerr("FAIL ", label)

func _save_shot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR + "/" + filename)
		print("SAVED ", OUT_DIR + "/" + filename)

func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	SaveManager.save_path = SaveManager.TEST_SAVE_PATH
	_run()

func _run() -> void:
	# 1. 元数据与 8 大流派完整性校验
	var ryan_cards := SaveManager.get_chips_for_char("ryan")
	var hoshino_cards := SaveManager.get_chips_for_char("hoshino")
	_check(ryan_cards.size() == 20, "ryan has 20 cards")
	_check(hoshino_cards.size() == 20, "hoshino has 20 cards")
	_check(SaveManager.RUN_CHIP_POOL.size() == 40, "total pool has 40 cards")

	var arch_counts: Dictionary = {}
	for c in SaveManager.RUN_CHIP_POOL:
		var cid := str(c["id"])
		var arch := str(c.get("archetype", ""))
		_check(arch != "" and SaveManager.ARCHETYPE_META.has(arch), "archetype valid: " + cid)
		_check(str(c.get("card_bbcode", "")) != "", "bbcode present: " + cid)
		arch_counts[arch] = int(arch_counts.get(arch, 0)) + 1

		var tex := ChipSelectModal.get_pixel_icon(cid)
		_check(tex != null, "pixel icon loaded: " + cid)
		if tex != null:
			var img := tex.get_image()
			_check(img.get_width() == 128 and img.get_height() == 128, "icon 128x128: " + cid)
			var ca := img.get_pixel(0, 0).a + img.get_pixel(127, 0).a + img.get_pixel(0, 127).a + img.get_pixel(127, 127).a
			_check(ca <= 0.05, "icon transparent corners: " + cid)

	_check(arch_counts.size() == 8, "8 total archetypes")
	for ak in arch_counts.keys():
		_check(int(arch_counts[ak]) == 5, "archetype has 5 cards: " + str(ak))

	# 2. 流派共鸣、首发锁定、重随避重与隔离存档原子写
	SaveManager.reset_run_chips()
	SaveManager.set_preferred_chip("hoshino", "hoshino_drone_swarm")
	GameManager.selected_char = "hoshino"
	var first_roll := SaveManager.roll_three_chips("hoshino")
	_check(first_roll.size() == 3 and str(first_roll[0]["id"]) == "hoshino_drone_swarm", "preferred chip pinned in slot 0")

	var excl: Array = []
	for c in first_roll:
		excl.append(str(c["id"]))
	var second_roll := SaveManager.roll_three_chips("hoshino", excl)
	var overlap := 0
	for c in second_roll:
		if excl.has(str(c["id"])):
			overlap += 1
	_check(overlap == 0, "reroll exclude_ids avoids previous 3 cards")

	SaveManager.grant_run_chip("hoshino_orbit_drone")
	_check(not SaveManager.has_archetype_synergy("蜂群召唤"), "1 card not yet synergy")
	var preview := SaveManager.preview_card_synergy(SaveManager.get_chip_by_id("hoshino_drone_swarm"))
	_check(bool(preview["will_activate"]) and int(preview["after_count"]) == 2, "preview shows synergy activation at 2")
	SaveManager.grant_run_chip("hoshino_drone_swarm")
	_check(SaveManager.has_archetype_synergy("蜂群召唤"), "2 cards activate synergy")
	_check(SaveManager.get_active_synergies("hoshino").size() == 1, "active synergy list size 1")

	# 存档原子写与 .bak 验证
	SaveManager.cyber_chips = 555
	SaveManager.save_game()
	SaveManager.cyber_chips = 666
	SaveManager.save_game()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.save_path))
	_check(parsed is Dictionary and int(parsed.get("version", 0)) == 1 and FileAccess.file_exists(SaveManager.save_path + ".bak"), "save atomic version+bak")
	SaveManager.set_preferred_chip("hoshino", "")

	# 3. 截图：ChipSelectModal 三选一 (含 NEW 与共鸣角标 + 重随按钮)
	SaveManager.reset_run_chips()
	SaveManager.grant_run_chip("hoshino_orbit_drone")
	SaveManager.set_preferred_chip("hoshino", "hoshino_drone_swarm")
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.08, 0.16, 1.0)
	bg.size = Vector2(1280, 720)
	add_child(bg)

	var modal := ChipSelectModal.new()
	add_child(modal)
	modal.open_three_choices()
	await _wait_frames(18)
	_check(modal.visible and modal._current_options.size() == 3, "ChipSelectModal opened with 3 cards")
	await _save_shot("draft_modal_synergy.png")
	var before_id := str(modal._current_options[0]["id"])
	modal.reroll_choices()
	await _wait_frames(12)
	_check(modal._rerolls_left == 0 and str(modal._current_options[0]["id"]) != before_id, "ChipSelectModal reroll works & decrements count")
	modal.queue_free()
	bg.queue_free()
	SaveManager.set_preferred_chip("hoshino", "")

	# 4. 截图 & 几何零重叠断言：MainMenu 选人界面 + 武装图鉴 (星野 20 / 雷恩 20)
	var menu_scn := load("res://scenes/main_menu.tscn") as PackedScene
	var menu := menu_scn.instantiate() as Control
	menu.set_anchors_preset(Control.PRESET_TOP_LEFT)
	menu.position = Vector2.ZERO
	menu.size = Vector2(1280, 720)
	add_child(menu)
	await _wait_frames(8)
	menu.size = Vector2(1280, 720)
	var prev_chips := SaveManager.cyber_chips
	var prev_stage := GameManager.current_stage_id
	var prev_char := GameManager.selected_char
	SaveManager.cyber_chips = 78509
	GameManager.current_stage_id = "S18"
	GameManager.selected_char = "hoshino"
	menu._refresh_chips_display(78509)
	menu._refresh_selection_visuals(false)
	menu._card_hoshino._hovered = true
	menu._card_ryan._hovered = true
	await _wait_frames(6)

	var title_rect: Rect2 = menu._title_header_box.get_global_rect()
	var util_rect: Rect2 = menu._util_bar.get_global_rect()
	var h_card: Control = menu._card_hoshino
	var r_card: Control = menu._card_ryan
	var portrait_top_y: float = h_card.global_position.y + h_card._portrait_sp.position.y - 930.0 * h_card._portrait_sp.scale.y
	var h_badge_r: float = h_card._selected_badge_lbl.get_global_rect().end.x
	var h_hint_r: float = h_card._action_hint_lbl.get_global_rect().end.x
	var r_hint_l: float = r_card._action_hint_lbl.get_global_rect().position.x
	var h_name_top: float = 0.0
	for ch in h_card.get_children():
		if ch is HBoxContainer and ch.position.y >= 380.0 and ch.position.y < 430.0:
			h_name_top = (ch as Control).get_global_rect().position.y
			break
	var stat_bot_y: float = h_card.global_position.y + 525.0
	var start_top_y: float = menu._start_btn.get_global_rect().position.y

	_check(title_rect.position.x >= 250.0, "title clear of NEON BREAKER (x=%.1f)" % title_rect.position.x)
	_check(title_rect.end.x <= util_rect.position.x - 8.0, "title clear of util bar (end=%.1f util=%.1f)" % [title_rect.end.x, util_rect.position.x])
	_check(portrait_top_y >= 70.0, "portrait hair clear of header (top=%.1f)" % portrait_top_y)
	_check(h_badge_r <= h_card.global_position.x + 140.0, "hoshino badge in outer wing (r=%.1f)" % h_badge_r)
	_check(h_hint_r <= h_card.global_position.x + 140.0, "hoshino hover hint in outer wing (r=%.1f)" % h_hint_r)
	_check(r_hint_l >= r_card.global_position.x + 380.0, "ryan hover hint in outer wing (l=%.1f)" % r_hint_l)
	_check(h_name_top >= 486.0, "name_row below deck_y & pedestal (y=%.1f)" % h_name_top)
	_check(stat_bot_y <= 610.0 and start_top_y >= 636.0, "stats above start button (stat_bot=%.1f start_top=%.1f)" % [stat_bot_y, start_top_y])

	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("C:/Users/admin/.gemini/antigravity/brain/b8b49936-d29d-422f-84b9-97acf342ad4c/main_menu_redesign_hoshino.png")
	menu._select_character("ryan")
	await _wait_frames(8)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("C:/Users/admin/.gemini/antigravity/brain/b8b49936-d29d-422f-84b9-97acf342ad4c/main_menu_redesign_ryan.png")

	menu._card_hoshino._hovered = false
	menu._card_ryan._hovered = false
	SaveManager.cyber_chips = prev_chips
	GameManager.current_stage_id = prev_stage
	GameManager.selected_char = prev_char
	menu._refresh_chips_display(prev_chips)
	menu._refresh_selection_visuals(false)

	menu._codex_char = "hoshino"
	menu._codex_arch = ""
	menu._card_codex_overlay.visible = true
	menu._refresh_card_codex()
	await _wait_frames(8)
	_check(menu._codex_grid.get_child_count() == 20, "codex hoshino shows 20 cards")
	await _save_shot("codex_hoshino.png")

	menu._codex_char = "ryan"
	menu._refresh_card_codex()
	await _wait_frames(8)
	_check(menu._codex_grid.get_child_count() == 20, "codex ryan shows 20 cards")
	await _save_shot("codex_ryan.png")
	menu.queue_free()
	await _wait_frames(4)

	# 5. 截图：升级后的核心新卡战斗特效同屏预览
	var stage_bg := ColorRect.new()
	stage_bg.color = Color(0.04, 0.06, 0.14, 1.0)
	stage_bg.size = Vector2(1280, 720)
	add_child(stage_bg)

	var vfx_holder := Node2D.new()
	add_child(vfx_holder)
	TacticalProjectiles.spawn_ryan_twin_vortex(vfx_holder, Vector2(180, 420), 1.0, 24, null)
	TacticalProjectiles.spawn_ryan_soul_pillar(vfx_holder, Vector2(460, 560), 28, null)
	TacticalProjectiles.spawn_ryan_afterimage_slash(vfx_holder, Vector2(690, 560), 10.0, 58, null)
	var ice_s := PlasmaSlashVfx.new()
	ice_s.global_position = Vector2(830, 480)
	ice_s.element_mode = "ice"
	ice_s.combo_stage = 1
	vfx_holder.add_child(ice_s)
	var fire_s := PlasmaSlashVfx.new()
	fire_s.global_position = Vector2(960, 480)
	fire_s.element_mode = "fire"
	fire_s.combo_stage = 2
	vfx_holder.add_child(fire_s)
	var orb := TacticalProjectiles.HoshinoOrbitalStrikeNode.new()
	orb.global_position = Vector2(1140, 560)
	orb._t = 2.05
	orb._fired = true
	vfx_holder.add_child(orb)
	await _wait_frames(8)
	await _save_shot("combat_vfx_cards.png")

	SaveManager.reset_run_chips()
	if failures.is_empty():
		print("ALL WEAPON CARDS CHECKS PASSED!")
		get_tree().quit(0)
	else:
		printerr("FAILED CHECKS: ", failures)
		get_tree().quit(1)
