extends Node2D
## S06 TITAN-09 霓虹粉碎者 行走 + 四段招牌连招实机验证与截图：
## 1) 行走动画 (walk, 速度耦合, 零跳位)
## 2) 肩上导弹巢齐射 (MISSILE_SALVO -> attack, 升空导弹+落弹)
## 3) 无缝直切 X 核心蓄力 (LASER_CHARGE -> core_charge, 抬臂+聚能环)
## 4) 炮臂激光束 + 后坐震屏 (LASER_SWEEP -> laser_fire, 粉紫炽白光束)
## 5) 收势待机 (LASER_RECOVER -> recover, 冒烟垂臂 -> IDLE_COOL)

var failures: Array[String] = []
var titan: BossTitanMech = null
var dummy_player: PlayerController = null

func _check(cond: bool, label: String) -> void:
	if cond:
		print("OK ", label)
	else:
		failures.append(label)
		push_error("FAIL " + label)

func _shot(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://tests/titan09_combo_verify_output")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir + "/" + file_name)
	print("SHOT ", file_name, " ", img.get_size())

func _ready() -> void:
	SaveManager.save_path = SaveManager.TEST_SAVE_PATH

	# Dark cyber factory backdrop + glowing neon floor line
	var bg := ColorRect.new()
	bg.color = Color(0.055, 0.06, 0.105)
	bg.size = Vector2(1280, 720)
	bg.z_index = -20
	add_child(bg)

	var floor_body := StaticBody2D.new()
	floor_body.collision_layer = 8
	floor_body.collision_mask = 0
	var fcol := CollisionShape2D.new()
	var frect := RectangleShape2D.new()
	frect.size = Vector2(1600, 60)
	fcol.shape = frect
	fcol.position = Vector2(640, 610)
	floor_body.add_child(fcol)
	add_child(floor_body)

	var floor_vis := ColorRect.new()
	floor_vis.color = Color(0.11, 0.13, 0.19)
	floor_vis.position = Vector2(0, 580)
	floor_vis.size = Vector2(1280, 140)
	floor_vis.z_index = -10
	add_child(floor_vis)

	var neon_line := ColorRect.new()
	neon_line.color = Color(0.22, 0.92, 1.0, 0.85)
	neon_line.position = Vector2(0, 578)
	neon_line.size = Vector2(1280, 3)
	neon_line.z_index = -9
	add_child(neon_line)

	# Register VFX layer so missiles / sparks render cleanly on screen
	var vfx_layer := Node2D.new()
	vfx_layer.z_index = 20
	add_child(vfx_layer)
	if VfxManager.has_method("set_canvas"):
		VfxManager.set_canvas(vfx_layer)

	dummy_player = PlayerController.new()
	dummy_player.global_position = Vector2(220, 576)
	add_child(dummy_player)
	dummy_player.set_physics_process(false)
	dummy_player.invuln_timer = 999.0

	titan = CampaignData.instantiate_boss("B02") as BossTitanMech
	titan.global_position = Vector2(960, 578)
	titan.arena_min_x = 120.0
	titan.arena_max_x = 1180.0
	titan._bounds_init = true
	titan.target_player = dummy_player
	titan.phase = BossTitanMech.BossPhase.IDLE_COOL
	titan.phase_timer = 5.0
	add_child(titan)

	_run()

func _wait_frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func _run() -> void:
	await _wait_frames(4)
	var sp := titan.sprite_node as AnimatedSprite2D
	_check(sp != null and titan.boss_sprite_active(), "titan boss sprite active")
	_check(absf(sp.offset.y - (-147.3)) < 0.05 and sp.position.length() < 0.01, "zero-jump baseline locked")

	# 1. Walk animation (velocity driven toward player on left)
	titan.global_position = Vector2(960, 578)
	await _wait_frames(18)
	_check(sp.animation == &"walk", "1 walk animation active during IDLE_COOL motion (got %s)" % sp.animation)
	var f_a := sp.frame
	await _wait_frames(10)
	var f_b := sp.frame
	_check(f_a != f_b, "1 walk frames advance smoothly (%d -> %d)" % [f_a, f_b])
	await _shot("1_walk.png")

	# 2. Trigger signature combo Stage 1: MISSILE_SALVO -> attack
	titan.global_position = Vector2(920, 578)
	titan.velocity = Vector2.ZERO
	titan._cycle_idx = 0 # next attack is odd (1) -> MISSILE_SALVO with _combo_into_laser=true
	titan.phase_timer = 0.01
	await _wait_frames(2)
	_check(titan.phase == BossTitanMech.BossPhase.MISSILE_SALVO, "2 entered MISSILE_SALVO")
	_check(sp.animation == &"attack", "2 attack salvo animation active (got %s)" % sp.animation)
	await _wait_frames(16) # ~0.27s into salvo: peak hand-drawn missiles + rising launch missiles!
	await _shot("2_missile_salvo.png")

	# 3. Verify seamless direct transition into Stage 2: LASER_CHARGE -> core_charge
	var saw_idle_between := false
	for _i in range(70):
		await get_tree().physics_frame
		if titan.phase == BossTitanMech.BossPhase.IDLE_COOL:
			saw_idle_between = true
			break
		if titan.phase == BossTitanMech.BossPhase.LASER_CHARGE:
			break
	_check(not saw_idle_between and titan.phase == BossTitanMech.BossPhase.LASER_CHARGE, "3 salvo chained directly into LASER_CHARGE")
	_check(sp.animation == &"core_charge", "3 core_charge anim active (got %s)" % sp.animation)
	await _wait_frames(34) # ~0.56s into charge: arm lifted near horizontal + glowing rings!
	_check(titan._cannon_aim_lift > 0.65, "3 cannon arm lifting (lift=%.2f)" % titan._cannon_aim_lift)
	await _shot("3_x_core_charge.png")

	# 4. Verify transition into Stage 3: LASER_SWEEP -> laser_fire
	for _i in range(50):
		await get_tree().physics_frame
		if titan.phase == BossTitanMech.BossPhase.LASER_SWEEP:
			break
	_check(titan.phase == BossTitanMech.BossPhase.LASER_SWEEP, "4 entered LASER_SWEEP")
	_check(sp.animation == &"laser_fire", "4 laser_fire anim active (got %s)" % sp.animation)
	await _wait_frames(16)
	_check(titan._laser_recoil_px > 1.0, "4 cannon recoil active (%.2f)" % titan._laser_recoil_px)
	await _shot("4_cannon_laser.png")

	# 5. Verify transition into Stage 4: LASER_RECOVER -> recover
	for _i in range(95):
		await get_tree().physics_frame
		if titan.phase == BossTitanMech.BossPhase.LASER_RECOVER:
			break
	_check(titan.phase == BossTitanMech.BossPhase.LASER_RECOVER, "5 entered LASER_RECOVER")
	_check(sp.animation == &"recover", "5 recover anim active (got %s)" % sp.animation)
	await _wait_frames(14) # barrel lowering + smoke rising!
	await _shot("5_recover_idle.png")

	# 6. Verify clean return to IDLE_COOL
	for _i in range(60):
		await get_tree().physics_frame
		if titan.phase == BossTitanMech.BossPhase.IDLE_COOL:
			break
	_check(titan.phase == BossTitanMech.BossPhase.IDLE_COOL, "6 returned cleanly to IDLE_COOL")
	_check(sp.position.length() < 0.01 and absf(sp.offset.y - (-147.3)) < 0.05, "6 zero-jump baseline preserved after full combo")

	# 7. Verify TITAN-09 is unstaggerable (never enters break clip or stun) and P2_DOOM_CHARGE aborts cleanly
	titan.phase = BossTitanMech.BossPhase.LASER_RECOVER
	titan.take_damage(50, Vector2.ZERO, true, 0.8, 9999.0, true, 200.0)
	titan._on_stance_broken()
	await _wait_frames(2)
	_check(titan.stance_broken_timer == 0.0 and titan.stun_timer == 0.0 and sp.animation != &"break", "7 active phase never staggers or plays break (anim=%s)" % sp.animation)
	titan.phase = BossTitanMech.BossPhase.P2_DOOM_CHARGE
	titan._on_stance_broken()
	await _wait_frames(2)
	_check(titan.phase == BossTitanMech.BossPhase.IDLE_COOL and titan.stance_broken_timer == 0.0 and titan.stun_timer == 0.0, "7 P2 doom charge aborts cleanly with zero stagger")

	if failures.is_empty():
		print("TITAN09_COMBO_VERIFY PASS")
	else:
		print("TITAN09_COMBO_VERIFY FAIL ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)
