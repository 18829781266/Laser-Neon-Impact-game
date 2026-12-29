extends Node2D
## 回归验证：
## 1) 角色血条降低 & 怪物伤害提高
## 2) E02 重装盾兵正面受击高速点射零离地、零抖腿、步帧单调推进
## 3) E02 穿透/背击受击零离地、零闪烁回 idle
## 4) 通关 S01 自动倒计时进入 S02 且正确解除暂停
## 运行：godot --headless --path . res://tests/playtest_bugs_verify.tscn -- --test-save

var failures: Array[String] = []

func _check(cond: bool, label: String) -> void:
	if cond:
		print("OK ", label)
	else:
		failures.append(label)
		print("FAIL ", label)

func _ready() -> void:
	SaveManager.save_path = SaveManager.TEST_SAVE_PATH
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_promote_and_run")

func _promote_and_run() -> void:
	# 确保 current_scene 不指向本测试节点，后续 change_scene_to_file("demo_stage.tscn") 才不会释放自己
	var tree := get_tree()
	if tree.current_scene == self:
		tree.current_scene = null
	await _run()

func _load_s01() -> Node2D:
	SaveManager.upgrades["max_vital"] = 0
	SaveManager.reset_run_chips()
	GameManager.current_stage_id = "S01"
	GameManager.boss_direct_mode = false
	GameManager.clear_pause_reasons()
	Engine.time_scale = 1.0
	var tree := get_tree()
	var s := (load("res://scenes/demo_stage.tscn") as PackedScene).instantiate()
	tree.root.add_child(s)
	tree.current_scene = s
	await tree.process_frame
	await tree.process_frame
	await tree.process_frame
	return tree.current_scene as Node2D

func _run() -> void:
	var stage := await _load_s01()
	_check(stage != null and str(stage.get("stage_id")) == "S01", "setup S01 loaded")
	if stage == null:
		get_tree().quit(1)
		return

	# 1) Balance check: reduced HP/shield & boosted monster damage
	var player := stage.get("player") as PlayerController
	player.apply_character("hoshino", true)
	_check(is_equal_approx(player.max_hp, 80.0) and is_equal_approx(player.max_shield, 28.0), "1 hoshino max_hp=80 max_shield=28")
	player.apply_character("ryan", true)
	_check(is_equal_approx(player.max_hp, 96.0) and is_equal_approx(player.max_shield, 36.0), "1 ryan max_hp=96 max_shield=36")
	player.apply_character("hoshino", true)

	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	stage.set("_zone_combat_active", false)
	await get_tree().process_frame

	var mech := CampaignData.instantiate_enemy("E02", 1.0, false) as HeavyShieldMech
	mech.global_position = Vector2(760.0, 620.0)
	mech.target_player = player
	stage.enemies_root.add_child(mech)
	CampaignData.apply_post_ready_scaling(mech)
	_check(mech.atk_mult >= 1.12, "1 E02 atk_mult >= 1.12 (got %.3f)" % mech.atk_mult)

	player.hp = player.max_hp
	player.shield = 0.0
	player.invuln_timer = 0.0
	player.take_damage(38.0 * mech.atk_mult, Vector2.ZERO)
	var dealt := 80.0 - player.hp
	var expected := 38.0 * mech.atk_mult * PlayerController.INCOMING_DMG_MULT
	_check(is_equal_approx(dealt, expected) and dealt >= 53.0, "1 boosted dmg taken=%.2f expected=%.2f" % [dealt, expected])

	# Restore player far to left so E02 keeps advancing toward player without bash range
	player.hp = player.max_hp
	player.invuln_timer = 999.0
	player.global_position = Vector2(360.0, 620.0)
	player.set_physics_process(false)

	# 2) E02 frontal-shield rapid gunfire: zero floor flicker, monotonic walk frames
	mech.hp = 5000
	mech.stance = 5000.0
	mech.facing = -1.0
	mech.global_position = Vector2(760.0, 620.0)
	for _i in range(6):
		await get_tree().physics_frame

	var anim := mech.sprite_node as AnimatedSprite2D
	var all_floor_front := true
	var all_walk_front := true
	var all_mono_front := true
	var prev_f: int = anim.frame
	for f_i in range(60):
		if f_i % 5 == 0:
			mech.take_damage(28, Vector2(135.0, -35.0), false, 0.05, 2.0, false, 360.0)
		await get_tree().physics_frame
		if not mech.is_on_floor():
			all_floor_front = false
		if mech.state == HeavyShieldMech.MechState.ADVANCE:
			if anim.animation != &"walk":
				all_walk_front = false
			var cur_f := anim.frame
			var step := (cur_f - prev_f + 16) % 16
			if step > 2:
				all_mono_front = false
			prev_f = cur_f
	_check(all_floor_front, "2 E02 frontal rapid hits stay grounded 60/60 frames")
	_check(all_walk_front, "2 E02 frontal rapid hits stay in walk anim")
	_check(all_mono_front, "2 E02 frontal rapid hits advance walk frame monotonically")

	# 3) E02 piercing/back-hit rapid gunfire: zero floor flicker, never snaps to idle
	mech.hp = 5000
	mech.stance = 5000.0
	mech.global_position = Vector2(760.0, 620.0)
	mech.state = HeavyShieldMech.MechState.ADVANCE
	var all_floor_pierce := true
	var all_walk_pierce := true
	for f_i in range(45):
		if f_i % 5 == 0:
			mech.take_damage(28, Vector2(135.0, -35.0), false, 0.05, 1.0, true, 360.0)
		await get_tree().physics_frame
		if not mech.is_on_floor():
			all_floor_pierce = false
		if mech.state == HeavyShieldMech.MechState.ADVANCE and anim.animation != &"walk":
			all_walk_pierce = false
	_check(all_floor_pierce, "3 E02 piercing rapid hits stay grounded 45/45 frames")
	_check(all_walk_pierce, "3 E02 piercing rapid hits never flicker to idle")

	# 3.5) HoshinoMothershipNode uses Image 2 pixel-art sprite (facing flip + optional in-game screenshot)
	SaveManager.grant_run_chip("hoshino_mothership_swarm")
	player.facing = 1.0
	await get_tree().process_frame
	await get_tree().process_frame
	var ms := player._mothership
	var ms_sp := ms.get("_sp") as Sprite2D if ms != null else null
	_check(ms != null and ms.visible, "3.5 mothership wingman visible with chip")
	_check(ms_sp != null and ms_sp.texture != null, "3.5 mothership uses Sprite2D texture")
	_check(ms_sp != null and ms_sp.flip_h == false, "3.5 mothership flip_h=false when facing right")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var shot_path := "C:/Users/admin/.gemini/antigravity/brain/b8b49936-d29d-422f-84b9-97acf342ad4c/scratch/mothership_wingman_ingame.png"
		var err := img.save_png(shot_path)
		print("SHOT ", shot_path, " ", img.get_size(), " err=", err)
	player.facing = -1.0
	await get_tree().process_frame
	await get_tree().process_frame
	_check(ms_sp != null and ms_sp.flip_h == true, "3.5 mothership flip_h=true when facing left")
	player.facing = 1.0

	# 3.6) TITAN-09 broken cannon arm has no legacy spinning cyan arc over sprite + all 8 Bosses dmg/cadence boosted
	var titan := CampaignData.instantiate_boss("B02") as BossTitanMech
	titan.global_position = Vector2(780.0, 620.0)
	titan.cannon_alive = false
	stage.add_child(titan)
	await get_tree().process_frame
	titan.set_physics_process(false)
	_check(titan.boss_sprite_active() and not titan.cannon_alive, "3.6 TITAN-09 sprite active with broken cannon")
	if DisplayServer.get_name() != "headless":
		var cam_t := stage.get("camera") as Camera2D
		if is_instance_valid(cam_t):
			cam_t.position_smoothing_enabled = false
			cam_t.global_position = Vector2(640.0, 360.0)
		titan.queue_redraw()
		await RenderingServer.frame_post_draw
		var t_img := get_viewport().get_texture().get_image()
		t_img.save_png("C:/Users/admin/.gemini/antigravity/brain/b8b49936-d29d-422f-84b9-97acf342ad4c/titan_arm_no_spin_fix.png")
		print("SHOT titan_arm_no_spin_fix.png ", t_img.get_size())
	titan.queue_free()

	for bid in ["B01", "B02", "B03", "B04", "B05", "B06", "B07", "B08"]:
		var b := CampaignData.instantiate_boss(bid)
		stage.add_child(b)
		b.set_physics_process(false)
		_check(b.atk_mult >= 1.28 and b.boss_freq_mult >= 1.52, "3.6 %s atk_mult=%.2f freq_mult=%.2f" % [bid, b.atk_mult, b.boss_freq_mult])
		b.set("phase", 0)
		var down_s := b.get_boss_cadence_scale()
		b.set("phase", 2)
		var atk_s := b.get_boss_cadence_scale()
		_check(down_s >= 2.05 and down_s <= 2.65 and atk_s >= 1.24, "3.6 %s cadence down=%.2f atk=%.2f" % [bid, down_s, atk_s])
		b.queue_free()

	# 3.8) All 8 Bosses are completely unstaggerable under heavy stance break, hit_stun, and counter hooks
	for bid in ["B01", "B02", "B03", "B04", "B05", "B06", "B07", "B08"]:
		var b2 := CampaignData.instantiate_boss(bid)
		b2.global_position = Vector2(760.0, 620.0)
		stage.add_child(b2)
		await get_tree().process_frame
		b2.boss_bar_invuln_timer = 0.0
		b2.take_damage(80, Vector2(-300, -100), true, 0.8, 9999.0, true, 200.0)
		if b2.has_method("try_parry_melee"):
			b2.call("try_parry_melee", player)
		if b2.has_method("on_emp_grenade_hit"):
			b2.call("on_emp_grenade_hit")
		if b2.has_method("on_parry_orb_reflected_hit"):
			b2.call("on_parry_orb_reflected_hit", b2, null)
		if b2.has_method("on_polarity_pillar_triggered"):
			b2.call("on_polarity_pillar_triggered", "CRYO")
		await get_tree().physics_frame
		var bsp := b2.sprite_node as AnimatedSprite2D
		_check(b2.stance_broken_timer == 0.0 and b2.stun_timer == 0.0 and (bsp == null or bsp.animation != &"break"), "3.8 %s zero stagger after break & counters" % bid)
		b2.queue_free()

	# Capture enriched Boss attack VFX showcase (B02 stomp/laser shockwave + B08 ring/bolts)
	if DisplayServer.get_name() != "headless":
		var show_titan := CampaignData.instantiate_boss("B02") as BossTitanMech
		show_titan.global_position = Vector2(880.0, 620.0)
		show_titan.target_player = player
		show_titan.phase = BossTitanMech.BossPhase.LASER_SWEEP
		show_titan.phase_timer = 0.9
		show_titan._cannon_aim_lift = 1.0
		stage.add_child(show_titan)
		var vfx_show := VfxManager.get_canvas()
		EnemyBulletVfx.BossRadialWaveVfx.spawn(vfx_show, Vector2(720.0, 620.0), "cyan", 240.0, 0.65, true)
		EnemyBulletVfx.BossRadialWaveVfx.spawn(vfx_show, Vector2(540.0, 620.0), "pink", 200.0, 0.65, false)
		EnemyBulletVfx.BossEnergyBoltNode.spawn(vfx_show, Vector2(690.0, 440.0), Vector2(-620.0, 40.0), 34.0, "pink", null, "PLASMA", 68.0)
		EnemyBulletVfx.BossEnergyBoltNode.spawn(vfx_show, Vector2(630.0, 560.0), Vector2(-640.0, 0.0), 34.0, "red", null, "CRESCENT", 72.0)
		EnemyBulletVfx.BossEnergyBoltNode.spawn(vfx_show, Vector2(590.0, 340.0), Vector2(-560.0, 120.0), 34.0, "purple", null, "CRESCENT", 64.0)
		var cam_s := stage.get("camera") as Camera2D
		if is_instance_valid(cam_s):
			cam_s.position_smoothing_enabled = false
			cam_s.global_position = Vector2(640.0, 360.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		await get_tree().physics_frame
		await RenderingServer.frame_post_draw
		var s_img := get_viewport().get_texture().get_image()
		s_img.save_png("C:/Users/admin/.gemini/antigravity/brain/b8b49936-d29d-422f-84b9-97acf342ad4c/boss_vfx_boost_showcase.png")
		print("SHOT boss_vfx_boost_showcase.png ", s_img.get_size())
		show_titan.queue_free()

	# 3.7) Slightly faster ultimate bar gain speed (0.31x: add_energy(10.0) adds 3.10)
	_check(is_equal_approx(PlayerController.ULT_ENERGY_GAIN_MULT, 0.31), "3.7 ULT_ENERGY_GAIN_MULT == %.2f" % PlayerController.ULT_ENERGY_GAIN_MULT)
	SaveManager.reset_run_chips()
	player.energy = 0.0
	player.add_energy(10.0)
	_check(is_equal_approx(player.energy, 3.10), "3.7 energy gain tuned (got %.2f)" % player.energy)

	# 3.9) Boosted Whale & Laser Cannon ultimate damage + small enemy medkit drop & heal pickup
	var dummy_boss := CampaignData.instantiate_boss("B01")
	dummy_boss.global_position = Vector2(720.0, 620.0)
	stage.add_child(dummy_boss)
	await get_tree().process_frame
	dummy_boss.set_physics_process(false)
	dummy_boss.boss_bar_invuln_timer = 0.0
	dummy_boss.hp = dummy_boss.max_hp
	var whale := UltimateAttacks.AbyssalLeviathanDevour.new()
	whale.facing = 1.0
	whale.global_position = Vector2(520.0, 620.0)
	whale._t = UltimateAttacks.AbyssalLeviathanDevour.BITE_MOMENT
	stage.add_child(whale)
	whale.set_process(false)
	dummy_boss.boss_bar_invuln_timer = 0.0
	dummy_boss.hp = dummy_boss.max_hp
	var b_hp0 := dummy_boss.hp
	whale._deal_abyssal_damage(true)
	var whale_dmg := b_hp0 - dummy_boss.hp
	_check(whale_dmg >= 900, "3.9 whale main bite dmg >= 900 (got %d)" % whale_dmg)
	whale.queue_free()

	dummy_boss.boss_bar_invuln_timer = 0.0
	var cannon := UltimateAttacks.AncientParticleCannon.new()
	cannon.facing = 1.0
	cannon.global_position = Vector2(360.0, 620.0)
	stage.add_child(cannon)
	cannon.set_process(false)
	var c_hp0 := dummy_boss.hp
	cannon._deal_corridor_damage(52, 28.0, false, false)
	var cannon_tick := c_hp0 - dummy_boss.hp
	_check(cannon_tick >= 50, "3.9 cannon beam tick dmg >= 50 (got %d)" % cannon_tick)
	cannon.queue_free()
	dummy_boss.queue_free()

	var med_enemy := CampaignData.instantiate_enemy("E02")
	med_enemy.global_position = Vector2(620.0, 620.0)
	med_enemy.force_medkit_drop = true
	stage.add_child(med_enemy)
	await get_tree().process_frame
	med_enemy.take_damage(9999, Vector2.ZERO, true, 0.0, 0.0, true, 200.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var med_found: StageInteractables.HealthPackPickup = null
	for ch in stage.get_children():
		if ch is StageInteractables.HealthPackPickup:
			med_found = ch as StageInteractables.HealthPackPickup
			break
	_check(med_found != null, "3.9 defeated small enemy spawns HealthPackPickup")
	if med_found != null:
		med_found._landed = true
		med_found.global_position = Vector2(620.0, 594.0)
		if DisplayServer.get_name() != "headless":
			var cam_m := stage.get("camera") as Camera2D
			if is_instance_valid(cam_m):
				cam_m.position_smoothing_enabled = false
				cam_m.global_position = Vector2(640.0, 360.0)
			await RenderingServer.frame_post_draw
			var m_img := get_viewport().get_texture().get_image()
			m_img.save_png("C:/Users/admin/.gemini/antigravity/brain/b8b49936-d29d-422f-84b9-97acf342ad4c/medkit_drop_showcase.png")
			print("SHOT medkit_drop_showcase.png ", m_img.get_size())
		player.apply_character("hoshino", true)
		player.hp = 30.0
		var healed := med_found.apply_to_player(player)
		await get_tree().process_frame
		_check(is_equal_approx(player.hp, 54.0) and is_equal_approx(healed, 24.0) and not is_instance_valid(med_found), "3.9 medkit heals 30->54 and frees self (healed=%.1f)" % healed)

	# 3.10) Ryan normal attack stays stationary without direction key, moves when pressing forward key
	player.apply_character("ryan", false)
	player.set_physics_process(true)
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("attack")
	player.global_position = Vector2(360.0, 620.0)
	player.velocity = Vector2.ZERO
	player.facing = 1.0
	player.melee_state = 0
	player.combo_step = 0
	Input.action_press("attack")
	for _i in range(60):
		await get_tree().physics_frame
	Input.action_release("attack")
	_check(absf(player.global_position.x - 360.0) < 0.5 and player.combo_step >= 1, "3.10 ryan normal attack stationary without direction key (dx=%.2f combo=%d)" % [player.global_position.x - 360.0, player.combo_step])

	player.melee_state = 0
	player.combo_step = 0
	var start_x := player.global_position.x
	Input.action_press("move_right")
	Input.action_press("attack")
	for _i in range(24):
		await get_tree().physics_frame
	Input.action_release("move_right")
	Input.action_release("attack")
	player.velocity = Vector2.ZERO
	player.melee_state = 0
	player.set_physics_process(false)
	_check(player.global_position.x - start_x > 60.0, "3.10 ryan normal attack moves forward when pressing forward key (dx=%.2f)" % (player.global_position.x - start_x))

	# 4) Stage clear auto-advance S01 -> S02 AND persist bottom-left ultimate bar energy
	player.energy = 68.5
	GameManager.energy_changed.emit(player.energy, player.max_energy)
	stage.call("_complete_stage")
	await get_tree().create_timer(0.95, true).timeout
	await get_tree().process_frame
	var hud := stage.get("hud") as GameHud
	_check(hud != null and bool(hud.get("_is_settlement_open")) and str(hud.get("_auto_next_stage_id")) == "S02", "4 settlement open with auto_next=S02")
	await get_tree().create_timer(2.9, true).timeout
	await get_tree().process_frame
	await get_tree().process_frame
	var next_scene := get_tree().current_scene
	_check(GameManager.current_stage_id == "S02", "4 GameManager.current_stage_id == S02")
	_check(not get_tree().paused, "4 scene unpaused after auto-advance")
	_check(next_scene != null and str(next_scene.get("stage_id")) == "S02", "4 loaded stage scene is S02")
	var next_player := next_scene.get("player") as PlayerController if next_scene != null else null
	var next_hud := next_scene.get("hud") as GameHud if next_scene != null else null
	_check(next_player != null and is_equal_approx(next_player.energy, 68.5), "4 ultimate energy persisted to S02 (got %.2f)" % (next_player.energy if next_player != null else -1.0))
	var ring := next_hud.get("_ult_ring") as Control if next_hud != null else null
	_check(ring != null and is_equal_approx(float(ring.get("ratio")), 0.685), "4 HUD ult ring matches persisted energy")

	GameManager.clear_pause_reasons()
	Engine.time_scale = 1.0
	if failures.is_empty():
		print("PLAYTEST_BUGS_VERIFY PASS")
	else:
		print("PLAYTEST_BUGS_VERIFY FAIL ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)
