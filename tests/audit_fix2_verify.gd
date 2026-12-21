extends Node2D
## ponytail-audit 应该修 7-19 回归验证（可断言部分）。
## 存档走隔离测试路径（save_manager 自动检测 tests/ 场景），不碰真实存档。
## 运行：godot --headless --path . res://tests/audit_fix2_verify.tscn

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

func _spawn_enemy(code: String, pos: Vector2) -> EnemyBase:
	var e := CampaignData.instantiate_enemy(code)
	e.global_position = pos
	add_child(e)
	e.set_physics_process(false)
	return e

func _run() -> void:
	await get_tree().process_frame

	# 18) 测试存档隔离 + 临时脚本已删
	_check(SaveManager.save_path == SaveManager.TEST_SAVE_PATH, "18 tests use isolated save path")
	_check(not FileAccess.file_exists("res://tests/_tmp_enemies.gd"), "18 _tmp_enemies deleted")

	# 16) 两音效已定义，未知键只警告一次
	_check(AudioSynth._sfx_cache.has("enemy_dash") and AudioSynth._sfx_cache.has("heavy_laser"), "16 enemy_dash/heavy_laser defined")
	AudioSynth.play_sfx("__no_such_sfx__")
	_check(AudioSynth._warned_unknown_sfx.has("__no_such_sfx__"), "16 unknown sfx warned once")

	# 17) 背景可见区间剔除判断
	var bg := StageIdentity.new()
	bg.set("_vis_l", 1000.0)
	bg.set("_vis_r", 2400.0)
	_check(bg._offscreen(0.0, 500.0) and bg._offscreen(3000.0, 3400.0) and not bg._offscreen(900.0, 1200.0), "17 offscreen culling range")
	bg.free()

	# 15) 同屏上限常量与排队机制存在（实机峰值在 S01 冒烟核对）
	var stage_script: GDScript = load("res://scripts/stage/demo_stage.gd")
	_check(int(stage_script.get_script_constant_map().get("MAX_ALIVE_ENEMIES", 0)) == 4, "15 MAX_ALIVE_ENEMIES == 4")

	# 玩家（7/8/13 共用）
	var player := PlayerController.new()
	player.global_position = Vector2(600, 600)
	add_child(player)
	await get_tree().process_frame
	player.set_physics_process(false)

	# 7) 冲刺不砍短长无敌；无无敌时冲刺给 0.25
	player.invuln_timer = 1.8
	player._start_dash()
	_check(player.invuln_timer == 1.8, "7 dash keeps long invuln")
	player.invuln_timer = 0.0
	player._start_dash()
	_check(player.invuln_timer == 0.25, "7 dash grants 0.25 invuln")

	# 8) 土狼过期钳跳数（空中、无地面）
	player.coyote_timer = 0.05
	player.jumps_left = 2
	player._process_movement(0.1)
	_check(player.jumps_left == 1, "8 coyote expiry clamps jumps to max-1")

	# 14) 信标机超距断链（先做，避免其它敌人进组干扰）
	var relay := _spawn_enemy("E06", Vector2(2000, 300))
	var ally := _spawn_enemy("E04", Vector2(2100, 300))
	await get_tree().process_frame
	relay.set_physics_process(false)
	ally.set_physics_process(false)
	relay._refresh_shield_links(0.016)
	_check(ally.shield_link_source == relay, "14 link established within 640")
	ally.global_position = Vector2(3100, 300)
	relay._refresh_shield_links(0.016)
	_check(ally.shield_link_source == null and relay._linked_allies.is_empty(), "14 link breaks beyond 720")
	relay.queue_free()
	ally.queue_free()
	await get_tree().process_frame

	# 13) 居合/盾冲每帧重申速度（模拟击退清零后）
	var ninja := _spawn_enemy("E03", Vector2(600, 600))
	ninja.target_player = player
	ninja.set("state", 3) # IAIDO_DASH
	ninja.set("state_timer", 0.18)
	ninja.set("_slash_dir", 1.0)
	ninja.velocity = Vector2.ZERO
	ninja._ai_tick(0.016)
	_check(ninja.velocity.x == 860.0, "13 iaido dash reasserts velocity")
	ninja.queue_free()
	var mech := _spawn_enemy("E02", Vector2(600, 600))
	mech.target_player = player
	player.global_position = Vector2(1600, 600)
	mech.set("state", 3) # BASH_CHARGE
	mech.set("state_timer", 0.26)
	mech.facing = 1.0
	mech.velocity = Vector2.ZERO
	mech._ai_tick(0.016)
	_check(mech.velocity.x == 520.0, "13 bash charge reasserts velocity")
	mech.queue_free()
	player.global_position = Vector2(600, 600)
	await get_tree().process_frame

	# 19) 精修层挂载（新图集存在即挂 EnemySpriteRefinement）
	var drone := _spawn_enemy("E01", Vector2(600, 300))
	await get_tree().process_frame
	var layer := drone.get_node_or_null("ArmorDetail_E01")
	_check(layer != null and layer is EnemySpriteRefinement, "19 refinement layer attached via new atlas")
	drone.queue_free()
	await get_tree().process_frame

	# 11) 重击槽：游戏时钟不过期、死亡立即腾槽
	TelegraphBus.reset_concurrency()
	GameManager.in_combat_stage = false
	GameManager.stage_time = 0.0
	var e1 := _spawn_enemy("E04", Vector2(400, 600))
	var e2 := _spawn_enemy("E05", Vector2(500, 600))
	var e3 := _spawn_enemy("E07", Vector2(700, 600))
	await get_tree().process_frame
	for e in [e1, e2, e3]:
		e.set_physics_process(false)
	_check(TelegraphBus.try_acquire_heavy_slot(e1.get_instance_id(), 1.2), "11 slot1 acquired")
	_check(TelegraphBus.try_acquire_heavy_slot(e2.get_instance_id(), 1.2), "11 slot2 acquired")
	_check(not TelegraphBus.try_acquire_heavy_slot(e3.get_instance_id(), 1.2), "11 slot3 blocked at cap 2")
	# 暂停模拟：stage_time 不走，槽不过期
	_check(not TelegraphBus.try_acquire_heavy_slot(e3.get_instance_id(), 1.2), "11 slot not expired while game clock frozen")
	e1.hp = 0 # 读招中死亡
	_check(TelegraphBus.try_acquire_heavy_slot(e3.get_instance_id(), 1.2), "11 dead owner frees slot immediately")
	TelegraphBus.reset_concurrency()
	GameManager.stage_time = 100.0
	_check(TelegraphBus.try_acquire_heavy_slot(e2.get_instance_id(), 1.2), "11 reacquire after reset")
	GameManager.stage_time = 102.0
	_check(TelegraphBus.try_acquire_heavy_slot(e3.get_instance_id(), 1.2), "11 slot expires on game clock")
	TelegraphBus.reset_concurrency()
	for e in [e1, e2, e3]:
		e.queue_free()
	await get_tree().process_frame

	# 9) 步枪两发计数超窗清零
	var valk := CampaignData.instantiate_boss("B03")
	valk.global_position = Vector2(900, 600)
	add_child(valk)
	await get_tree().process_frame
	valk.set_physics_process(false)
	GameManager.stage_time = 200.0
	valk.set_meta("parry_rifle_hits", 1)
	valk.set_meta("parry_rifle_hit_time", 0.0) # 很久以前的一发
	var b1 := PulseBullet.new()
	b1.owner_player = player
	b1.damage = 1
	add_child(b1)
	b1.set_physics_process(false)
	b1._on_target_hit(valk)
	_check(int(valk.get_meta("parry_rifle_hits", -1)) == 1, "9 stale rifle hit expired, count restarts at 1")
	GameManager.stage_time = 200.5
	var b2 := PulseBullet.new()
	b2.owner_player = player
	b2.damage = 1
	add_child(b2)
	b2.set_physics_process(false)
	b2._on_target_hit(valk)
	_check(int(valk.get_meta("parry_rifle_hits", -1)) == 2, "9 second hit in window counts to 2")
	valk.queue_free()
	await get_tree().process_frame

	# 12) Boss 死亡当帧关物理更新
	var boss := CampaignData.instantiate_boss("B01")
	boss.global_position = Vector2(900, 600)
	add_child(boss)
	await get_tree().process_frame
	boss.hp = 1
	boss.take_damage(99999, Vector2.ZERO)
	_check(not boss.is_physics_processing(), "12 boss death disables physics same frame")
	await get_tree().process_frame

	# 10) 攻击强化倍率本身（大招乘法为代码核对：ultimate_attacks cannon_mult/收尾同式）
	var orig_atk := int(SaveManager.upgrades.get("atk_boost", 0))
	SaveManager.upgrades["atk_boost"] = 5
	_check(is_equal_approx(SaveManager.get_damage_multiplier(), 1.5), "10 atk_boost lv5 multiplier 1.5")
	SaveManager.upgrades["atk_boost"] = orig_atk

	player.queue_free()
	GameManager.stage_time = 0.0
	if failures.is_empty():
		print("AUDIT_FIX2_VERIFY PASS")
	else:
		print("AUDIT_FIX2_VERIFY FAIL ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)
