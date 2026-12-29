extends Node2D
## 综合 7 项需求实机验证与性能压测场景：
## 1) 枪口闪光距离 + 所有枪械子弹大小形状完全一致
## 2) E01/E06 连续喷焰无断帧 & 无错位底部蓝焰
## 3) 导弹连续尾流与击中分层冲击波爆轰
## 4) 地面小怪 E02~E08 流畅多帧行走 & 渐进蓄力/攻击动作帧
## 5) 24 同屏敌人 + 弹幕压测（共享 ShaderMaterial & 帧耗时基准）
## 6) 雷恩发魂斩新月魂刃重新设计（无火箭）
## 7) 8 Boss 三帧总览在 boss_sprite_verify.tscn 验证

var failures: Array[String] = []
var _out_dir := "res://tests/upgrade_7items_output"

func _ready() -> void:
	SaveManager.save_path = SaveManager.TEST_SAVE_PATH
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	call_deferred("_run")

func _check(cond: bool, label: String) -> void:
	if cond:
		print("OK ", label)
	else:
		failures.append(label)
		push_error("FAIL " + label)

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(_out_dir.path_join(name)))
	print("SHOT ", name, " ", img.get_size())

func _run() -> void:
	var stage_scene := load("res://scenes/demo_stage.tscn") as PackedScene
	var stage := stage_scene.instantiate() as Node2D
	get_tree().root.add_child(stage)
	get_tree().current_scene = stage
	await get_tree().create_timer(0.35).timeout

	stage.set("_zone_combat_active", false)
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	var player := stage.get("player") as PlayerController
	player.invuln_timer = 9999.0
	var canvas := VfxManager.vfx_root

	# === 1. Muzzle flash & unified bullet size/shape (with hoshino_prism_split!) ===
	SaveManager.grant_run_chip("hoshino_prism_split")
	player.apply_character("hoshino", false)
	player.global_position = Vector2(260, 620)
	player.facing = 1.0
	player.set_physics_process(false)
	player._execute_hoshino_gun_shot(0.095)
	for _i in range(4):
		await get_tree().process_frame
	player._execute_hoshino_gun_shot(0.095)
	await get_tree().create_timer(0.05).timeout
	var bullet_scales: Array[Vector2] = []
	var bullet_tex_ok := true
	var lance_tex := load("res://assets/sprites/vfx/hoshino_pulse_lance.png") as Texture2D
	var b_count := 0
	for child in canvas.get_children():
		if child is PulseBullet and child.weapon_mode in ["", "S", "E", "DRONE"]:
			b_count += 1
			var vis := child.get_node_or_null("HoshinoPulseLance") as HoshinoPulseLanceVisual
			if vis == null or vis._sprite == null or vis._sprite.texture != lance_tex:
				bullet_tex_ok = false
			else:
				bullet_scales.append(Vector2(vis.scale.x, vis.scale.y))
	_check(b_count >= 3 and bullet_tex_ok, "1) prism split and base bullets all share HoshinoPulseLance texture")
	var uniform_scale := true
	if bullet_scales.size() >= 2:
		for s in bullet_scales:
			if absf(s.y - HoshinoPulseLanceVisual.BASE_SCALE) > 0.01:
				uniform_scale = false
	_check(uniform_scale, "1) all fired bullets have identical height/BASE_SCALE=0.66")
	await _shot("item1_muzzle_and_uniform_bullets.png")

	# Clear bullets
	for child in canvas.get_children():
		child.queue_free()
	await get_tree().process_frame

	# === 2. E01 continuous flame across ALL 10 frames (pixel verification + screenshot) ===
	var e01_sf := load("res://assets/sprites/enemies_new/e01_suicide_drone_frames.tres") as SpriteFrames
	_check(e01_sf != null and e01_sf.get_frame_count(&"hover") == 6 and e01_sf.get_frame_count(&"arming") == 4, "2) E01 has 6 hover + 4 arming frames")
	var all_flame_ok := true
	if e01_sf != null:
		for anim_pair in [[&"hover", 6], [&"arming", 4]]:
			var an: StringName = anim_pair[0]
			var fc: int = anim_pair[1]
			for fi in range(fc):
				var tex := e01_sf.get_frame_texture(an, fi)
				var im := tex.get_image()
				# Left rear exhaust region x=0..24 should ALWAYS contain bright flame pixels (r>200, g>70)
				var flame_px := 0
				for py in range(im.get_height()):
					for px in range(0, 26):
						var col := im.get_pixel(px, py)
						if col.a > 0.5 and col.r > 0.78 and col.g > 0.25 and col.b < 0.5:
							flame_px += 1
				if flame_px < 10:
					all_flame_ok = false
					print("  E01 flame missing in ", an, " frame ", fi, " px=", flame_px)
	_check(all_flame_ok, "2) E01 rear flame is continuous on ALL hover and arming frames")
	var d_e01 := CampaignData.instantiate_enemy("E01")
	d_e01.global_position = Vector2(560, 440)
	d_e01.set_physics_process(false)
	stage.enemies_root.add_child(d_e01)
	var d_e06 := CampaignData.instantiate_enemy("E06")
	d_e06.global_position = Vector2(780, 440)
	d_e06.set_physics_process(false)
	stage.enemies_root.add_child(d_e06)
	await get_tree().create_timer(0.18).timeout
	await _shot("item2_flying_e01_e06.png")
	d_e01.queue_free()
	d_e06.queue_free()
	await get_tree().process_frame

	# === 3. Missile ribbon trail & impact blast VFX ===
	var rkt := PulseBullet.new()
	rkt.weapon_mode = "R"
	rkt.global_position = Vector2(260, 320)
	rkt.direction = Vector2.RIGHT
	canvas.add_child(rkt)
	var rkt_trail := rkt.get("_rocket_trail") as Node2D
	_check(rkt_trail != null and rkt_trail.get("_puffs") == null, "3) rocket trail uses continuous ribbon with no puff circles")
	await get_tree().create_timer(0.26).timeout
	await _shot("item3a_missile_flight_ribbon.png")
	if is_instance_valid(rkt):
		rkt._explode_rocket()
		rkt.queue_free()
	await get_tree().create_timer(0.08).timeout
	await _shot("item3b_missile_impact_blast.png")

	for child in canvas.get_children():
		child.queue_free()
	await get_tree().process_frame

	# === 4. Ground enemy smooth frames ===
	var ground_codes := ["E02", "E03", "E04", "E05", "E07", "E08"]
	var ground_ok := true
	for i in range(ground_codes.size()):
		var ge := CampaignData.instantiate_enemy(ground_codes[i])
		ge.global_position = Vector2(320 + i * 165, 620)
		ge.set_physics_process(false)
		stage.enemies_root.add_child(ge)
		var sp := ge.sprite_node as AnimatedSprite2D
		var move_a: StringName = &"run" if ground_codes[i] == "E03" else (&"prowl" if ground_codes[i] == "E07" else &"walk")
		var exp_fc: int = 16 if ground_codes[i] in ["E02", "E03", "E05"] else 6
		if sp == null or sp.sprite_frames.get_frame_count(move_a) != exp_fc:
			ground_ok = false
			print("  bad frame count on ", ground_codes[i], " expected=", exp_fc)
	_check(ground_ok, "4) ground enemies match expected walk/run/prowl frame counts (E02/E03/E05=16f, others=6f)")
	await get_tree().create_timer(0.22).timeout
	await _shot("item4_ground_enemies_lineup.png")
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	await get_tree().process_frame

	# === 6. Ryan Soul Slash (NO ROCKET!) ===
	player.apply_character("ryan", false)
	player.global_position = Vector2(340, 620)
	player.facing = 1.0
	player.grant_overdrive("R", 6)
	player.set_physics_process(false)
	var slash := PlasmaSlashVfx.new()
	slash.facing = 1.0
	slash.combo_stage = 1
	slash.global_position = player.global_position + Vector2(18, -52)
	canvas.add_child(slash)
	player._fire_ryan_overdrive_wave(canvas)
	await get_tree().create_timer(0.14).timeout
	var saw_soul := false
	var saw_rocket := false
	for child in canvas.get_children():
		if child is PulseBullet and child.weapon_mode == "FLAME_BLADE":
			for sub in child.get_children():
				var k := str(sub.get_meta("pixelfx_key", ""))
				if k == "proj_sword_beam":
					saw_soul = true
				if k == "proj_rocket" or k == "fx_micro_missile":
					saw_rocket = true
	_check(saw_soul and not saw_rocket, "6) Ryan FLAME_BLADE uses redesigned soul slash with zero rockets")
	await _shot("item6_ryan_soul_slash.png")
	for child in canvas.get_children():
		child.queue_free()
	await get_tree().process_frame

	# === 5. Crowd performance stress benchmark (24 active enemies + gunfire + VFX) ===
	var codes := ["E01", "E02", "E03", "E04", "E05", "E06", "E07", "E08"]
	var spawned: Array[EnemyBase] = []
	for k in range(24):
		var c: String = codes[k % codes.size()]
		var en := CampaignData.instantiate_enemy(c)
		en.global_position = Vector2(220.0 + float((k * 43) % 920), 360.0 if c in ["E01", "E06"] else 620.0)
		en.target_player = player
		stage.enemies_root.add_child(en)
		spawned.append(en)
	await get_tree().process_frame
	await get_tree().process_frame

	var mat_ids: Dictionary = {}
	for en in spawned:
		if is_instance_valid(en) and en.sprite_node is AnimatedSprite2D:
			var m := (en.sprite_node as AnimatedSprite2D).material
			if m != null:
				mat_ids[m.get_instance_id()] = true
	print("PERF unique ShaderMaterials across 24 enemies: ", mat_ids.size())
	_check(mat_ids.size() <= 8, "5) shared ShaderMaterial batching <= 8 unique materials for 24 enemies")

	var t_samples: Array[float] = []
	var prev_us := Time.get_ticks_usec()
	for frame_i in range(120):
		if frame_i % 6 == 0:
			player._execute_hoshino_gun_shot(0.095)
			VfxManager.spawn_sparks(Vector2(640, 520), VfxManager.COLOR_NEON_PINK, 10, 1.0)
		await get_tree().process_frame
		var now_us := Time.get_ticks_usec()
		t_samples.append(float(now_us - prev_us) / 1000.0)
		prev_us = now_us
	t_samples.sort()
	var sum := 0.0
	for v in t_samples:
		sum += v
	var avg_ms := sum / float(t_samples.size())
	var p95_ms := t_samples[int(float(t_samples.size()) * 0.95)]
	print("PERF 24-enemy crowd avg_ms=%.2f p95_ms=%.2f live_sparks=%d live_shells=%d live_popups=%d" % [
		avg_ms, p95_ms, VfxManager._live_sparks, VfxManager._live_shells, VfxManager._live_popups
	])
	_check(VfxManager._live_sparks <= VfxManager.MAX_LIVE_SPARKS and VfxManager._live_shells <= VfxManager.MAX_LIVE_SHELLS, "5) live VFX counts stay strictly capped during crowd stress")

	if failures.is_empty():
		print("UPGRADE_7ITEMS_VERIFY PASS")
	else:
		print("UPGRADE_7ITEMS_VERIFY FAIL ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)
