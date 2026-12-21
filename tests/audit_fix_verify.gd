extends Node2D
## ponytail-audit 必须修 1-6 回归验证：顿帧中暂停、暂停所有权、存档原子写/备份回退、
## 极性柱破防中不重复触发、TITAN 破防取消攻击、无敌时弹反球不被吞。
## 存档走隔离路径 user://audit_fix_test_save.json，不碰真实存档。
## 运行：godot --headless --path . res://tests/audit_fix_verify.tscn

var failures: Array[String] = []

func _check(cond: bool, label: String) -> void:
	if cond:
		print("OK ", label)
	else:
		failures.append(label)
		print("FAIL ", label)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run()

func _run() -> void:
	# 1) 顿帧中暂停：到期后 time_scale 必须恢复 1（哪怕还暂停着）
	GameManager.trigger_hitstop(0.05, 0.04)
	_check(Engine.time_scale < 0.1, "1 hitstop engaged")
	GameManager.set_pause_reason("hud_pause", true)
	await get_tree().create_timer(0.2).timeout
	_check(get_tree().paused and Engine.time_scale == 1.0, "1 hitstop expires while paused -> time_scale 1")
	GameManager.clear_pause_reasons()

	# 2) 暂停所有权：各主人只解自己的冻
	GameManager.set_pause_reason("hud_pause", true)
	GameManager.set_pause_reason("boss_card", true)
	GameManager.set_pause_reason("boss_card", false)
	_check(get_tree().paused, "2 card finish keeps hud pause")
	GameManager.set_pause_reason("settlement", true)
	GameManager.set_pause_reason("hud_pause", false)
	_check(get_tree().paused, "2 settlement keeps pause after hud closes")
	GameManager.set_pause_reason("settlement", false)
	_check(not get_tree().paused, "2 all reasons cleared -> unpaused")

	# 3) 存档原子写 + .bak 回退（隔离路径）
	var orig_chips := SaveManager.cyber_chips
	var orig_upgrades := SaveManager.upgrades.duplicate()
	var orig_cleared := SaveManager.cleared_stages.duplicate()
	SaveManager.save_path = "user://audit_fix_test_save.json"
	SaveManager.cyber_chips = 777
	SaveManager.upgrades["atk_boost"] = 3
	SaveManager.cleared_stages = {"S01": "A"}
	SaveManager.save_game()
	_check(FileAccess.file_exists(SaveManager.save_path), "3 save file written")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.save_path))
	_check(parsed is Dictionary and int(parsed.get("version", 0)) == 1 and int(parsed.get("cyber_chips", 0)) == 777, "3 save has version+chips")
	SaveManager.cyber_chips = 888
	SaveManager.save_game()
	_check(FileAccess.file_exists(SaveManager.save_path + ".bak"), "3 backup exists")
	_check(not FileAccess.file_exists(SaveManager.save_path + ".tmp"), "3 no tmp left")
	var f := FileAccess.open(SaveManager.save_path, FileAccess.WRITE)
	f.store_string("{corrupt")
	f.close()
	SaveManager.cyber_chips = 1
	SaveManager.load_game()
	_check(SaveManager.cyber_chips == 777, "3 corrupt main falls back to bak (777)")
	SaveManager.cyber_chips = orig_chips
	SaveManager.upgrades = orig_upgrades
	SaveManager.cleared_stages = orig_cleared
	SaveManager.save_path = SaveManager.SAVE_PATH

	# 4) 极性柱：破防中不重复触发；未破防正常触发
	var surtr := CampaignData.instantiate_boss("B07")
	surtr.global_position = Vector2(600, 600)
	add_child(surtr)
	await get_tree().process_frame
	surtr.set_physics_process(false)
	var hp0 := surtr.hp
	surtr.stance_broken_timer = 3.0
	surtr.on_polarity_pillar_triggered("CRYO")
	_check(surtr.hp == hp0 and surtr.stance_broken_timer == 3.0, "4 surtr pillar during break is no-op")
	surtr.stance_broken_timer = 0.0
	surtr.on_polarity_pillar_triggered("CRYO")
	_check(surtr.hp == hp0 - 300 and surtr.stance_broken_timer > 0.0, "4 surtr pillar triggers thermal shock")
	surtr.queue_free()

	var ouro := CampaignData.instantiate_boss("B08")
	ouro.global_position = Vector2(600, 600)
	add_child(ouro)
	await get_tree().process_frame
	ouro.set_physics_process(false)
	ouro.stance = 100.0
	ouro.stance_broken_timer = 3.0
	ouro.on_polarity_pillar_triggered("POLARITY")
	_check(ouro.stance == 100.0 and ouro.stance_broken_timer == 3.0, "4 ouro pillar during break is no-op")
	ouro.stance_broken_timer = 0.0
	ouro.set("adaptive_phase", 1)
	ouro.on_polarity_pillar_triggered("POLARITY")
	_check(int(ouro.get("adaptive_phase")) == 0 and ouro.stance < 100.0, "4 ouro pillar shatters phase")
	ouro.queue_free()

	# 5) TITAN 破防取消攻击；大招蓄力破防保留 4.0s
	var titan := CampaignData.instantiate_boss("B02")
	titan.global_position = Vector2(600, 600)
	add_child(titan)
	await get_tree().process_frame
	titan.set_physics_process(false)
	titan.set("phase", 3) # LASER_SWEEP
	titan._on_stance_broken()
	_check(int(titan.get("phase")) == 0 and titan.stance_broken_timer == 2.5, "5 titan break cancels laser sweep")
	titan.set("phase", 5) # P2_DOOM_CHARGE
	titan.stance_broken_timer = 0.0
	titan._on_stance_broken()
	_check(int(titan.get("phase")) == 0 and titan.stance_broken_timer == 4.0, "5 titan doom break keeps 4s reward")
	titan.queue_free()

	# 6) 无敌时弹反球穿过不被吞；无敌结束正常命中消费
	var player := PlayerController.new()
	player.global_position = Vector2(600, 600)
	add_child(player)
	await get_tree().process_frame
	player.set_physics_process(false)
	player.invuln_timer = 1.0
	var hp_before := player.hp
	var orb := ParryOrbNode.new()
	orb.target_player = player
	orb.global_position = player.global_position + Vector2(0, -45)
	add_child(orb)
	orb.set_physics_process(false)
	orb._physics_process(0.016)
	_check(not orb.is_queued_for_deletion() and player.hp == hp_before, "6 orb passes through invuln player")
	player.invuln_timer = 0.0
	orb._physics_process(0.016)
	_check(orb.is_queued_for_deletion() and player.hp < hp_before, "6 orb hits vulnerable player")
	player.queue_free()

	GameManager.clear_pause_reasons()
	Engine.time_scale = 1.0
	if failures.is_empty():
		print("AUDIT_FIX_VERIFY PASS")
	else:
		print("AUDIT_FIX_VERIFY FAIL ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)
