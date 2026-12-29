extends Node
## 原生 Godot 验收：真实场景、真实 AI/物理、Input 映射与交互信号。
## --quick：菜单与开局；--smoke：输入/小怪/无人机；--maps：六地区；--bosses：八 Boss；默认：全部。

var _out_dir: String = "res://../verification"
var _failures: Array[String] = []
var _checks: int = 0

func _ready() -> void:
	SaveManager.save_path = SaveManager.TEST_SAVE_PATH # 隔离存档，不污染真实存档
	# 自动回归期间忽略外部窗口关闭请求，避免误关窗口产生不完整的通过记录。
	get_tree().auto_accept_quit = false
	# 发行版只读 PCK，截图和验证音频写入用户数据目录而非安装目录。
	if not OS.has_feature("editor") or "--portable-verify" in OS.get_cmdline_user_args():
		_out_dir = "user://verification"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
		print("VISUAL_OUTPUT_DIR ", ProjectSettings.globalize_path(_out_dir))
	elif "--source-verify" in OS.get_cmdline_user_args():
		_out_dir = "res://../verification/v10-boss-rhythm/source"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
		print("VISUAL_OUTPUT_DIR ", ProjectSettings.globalize_path(_out_dir))
	# 正常场景启动会先加载全部 Autoload，避免 --script 独立入口丢失全局类。
	call_deferred("_run")

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true).timeout
	await get_tree().process_frame
	await get_tree().process_frame

func _capture(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_tree().root.get_texture().get_image()
	var path := _out_dir.path_join(file_name)
	var err := image.save_png(path)
	print("VISUAL_CAPTURE ", file_name, " ", image.get_size(), " error=", err)

func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("TEST_PASS ", label)
	else:
		_failures.append(label)
		push_error("TEST_FAIL " + label)

func _tap_key(code: Key) -> void:
	var down := InputEventKey.new()
	down.physical_keycode = code
	down.pressed = true
	Input.parse_input_event(down)
	await _wait(0.035)
	var up := InputEventKey.new()
	up.physical_keycode = code
	up.pressed = false
	Input.parse_input_event(up)
	await _wait(0.045)

func _switch_scene(scene_path: String) -> void:
	var tree := get_tree()
	var previous := tree.current_scene
	if previous != null and previous != self:
		previous.queue_free()
	tree.current_scene = null
	var next_scene := (load(scene_path) as PackedScene).instantiate()
	tree.root.add_child(next_scene)
	tree.current_scene = next_scene
	await get_tree().process_frame

func _load_stage(sid: String, direct_boss: bool = false) -> Node2D:
	GameManager.current_stage_id = sid
	GameManager.boss_direct_mode = direct_boss
	Engine.time_scale = 1.0
	get_tree().paused = false
	await _switch_scene("res://scenes/demo_stage.tscn")
	await _wait(0.48)
	var stage := get_tree().current_scene as Node2D
	if stage != null and stage.get("player") != null:
		stage.player.invuln_timer = 9999.0
	return stage

func _clear_enemies(stage: Node2D) -> void:
	stage.set("_zone_combat_active", false)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		enemy.queue_free()
	await _wait(0.09)

func _spawn_enemy(stage: Node2D, code: String, pos: Vector2, dual: bool = false) -> EnemyBase:
	var enemy := CampaignData.instantiate_enemy(code, 1.0, dual)
	enemy.global_position = pos
	enemy.target_player = stage.get("player") as PlayerController
	stage.enemies_root.add_child(enemy)
	CampaignData.apply_post_ready_scaling(enemy)
	return enemy

func _drone_bullet_count() -> int:
	var count := 0
	if not is_instance_valid(VfxManager.vfx_root):
		return 0
	for child in VfxManager.vfx_root.get_children():
		if child is PulseBullet and child.weapon_mode == "DRONE":
			count += 1
	return count

func _menu_suite() -> void:
	await _switch_scene("res://scenes/main_menu.tscn")
	await _wait(0.7)
	await _capture("menu-hoshino.png")
	await _tap_key(KEY_RIGHT)
	_check(GameManager.selected_char == "ryan", "选人界面右键切换雷恩")
	await _capture("menu-ryan.png")
	await _tap_key(KEY_LEFT)
	_check(GameManager.selected_char == "hoshino", "选人界面左键切回星野")

func _atlas_opaque_pixel_sha256(path: String) -> String:
	var texture := load(path) as Texture2D
	if texture == null:
		return ""
	var image := texture.get_image()
	if image == null or image.is_empty():
		return ""
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	var pixels := image.get_data()
	# 导入器会整理半透明边缘的颜色；独立核对所有 alpha=255 的实际 RGBA。
	for index in range(3, pixels.size(), 4):
		if pixels[index] < 255:
			pixels[index - 3] = 0
			pixels[index - 2] = 0
			pixels[index - 1] = 0
			pixels[index] = 0
	var context := HashingContext.new()
	if context.start(HashingContext.HASH_SHA256) != OK:
		return ""
	context.update(("%d:%d:" % [image.get_width(), image.get_height()]).to_utf8_buffer())
	context.update(pixels)
	return context.finish().hex_encode()

func _character_animation_suite() -> void:
	var stage := await _load_stage("S07")
	await _clear_enemies(stage)
	var player := stage.player as PlayerController
	var clips: Array[StringName] = [&"idle", &"run", &"jump", &"dash", &"attack_1", &"attack_2", &"attack_3", &"skill_e"]
	var expected_counts := {"ryan": 33, "hoshino": 28}
	var expected_atlases := {"ryan": "852333edc48a48f7883c3059817569ecf621cbaa54d3e0697b701f6b075e1249", "hoshino": "1b7103e9c59a0f0388de467e4e23ec5978e3db5d42fd23164e834e530772e50e"}
	# PCK 原 PNG 路径会 remap；发行版核对不透明像素，源码版同时要求原 PNG 字节不变。
	var expected_pixels := {"ryan": "183f61c447f14b0b1d378e00accbef7c5734da44820e0981ba9ef97f2654326c", "hoshino": "67f33fcf06694e02115486e8a758790afb3ef424ee4c1a938c3c05399c9306a7"}
	for char_id in ["ryan", "hoshino"]:
		var frames := load("res://assets/sprites/%s_forge/godot/%s_forge.tres" % [char_id, char_id]) as SpriteFrames
		_check(frames != null, char_id + " 上一版 SpriteFrames 可加载")
		var atlas_path := "res://assets/sprites/%s_forge/godot/%s_forge-atlas-00.png" % [char_id, char_id]
		var file_matches := FileAccess.get_sha256(atlas_path) == str(expected_atlases[char_id])
		var pixel_matches := _atlas_opaque_pixel_sha256(atlas_path) == str(expected_pixels[char_id])
		# 本项目使用编辑器可执行文件作自定义发行模板，须以显式验收参数区分源码与 PCK。
		var source_runtime := OS.has_feature("editor") and "--source-verify" in OS.get_cmdline_user_args()
		_check(pixel_matches and (file_matches if source_runtime else true), char_id + " 人物源图集及导出不透明像素哈希保持上一版")
		if frames == null:
			continue
		var unique_textures: Dictionary = {}
		var valid := true
		for clip in clips:
			valid = valid and frames.has_animation(clip) and frames.get_frame_count(clip) > 0
			if not frames.has_animation(clip):
				continue
			for frame_idx in range(frames.get_frame_count(clip)):
				var texture := frames.get_frame_texture(clip, frame_idx) as AtlasTexture
				if texture == null or texture.atlas == null:
					valid = false
					continue
				var image := texture.get_image()
				valid = valid and image != null and not image.is_empty() and image.get_used_rect().has_area()
				unique_textures[texture.get_instance_id()] = true
		_check(valid, char_id + " 八组动作全部引用有效非透明帧")
		_check(unique_textures.size() == int(expected_counts[char_id]), char_id + " 图集唯一帧数量完整")
		player.apply_character(char_id, true)
		await _wait(0.08)
		_check(player.anim_sprite.sprite_frames == frames and not player.anim_sprite.centered and player.anim_sprite.offset == Vector2(-288, -480) and player.anim_sprite.scale.is_equal_approx(Vector2.ONE / 3.0), char_id + " 游戏内锚点缩放无偏移")

	var muzzle_frames := load("res://assets/sprites/hoshino_forge/godot/hoshino_forge.tres") as SpriteFrames
	var loaded_table: Dictionary = player.get("_hoshino_muzzle_frames") as Dictionary
	_check(muzzle_frames != null and loaded_table.is_empty() and not FileAccess.file_exists("res://assets/sprites/hoshino_forge/muzzle_offsets.json"), "女枪手已恢复上一版内置枪口表而非新版偏移文件")
	var old_muzzles := {
		# 上一版 idle 八帧共用同一枪口；这不是新版逐帧偏移表。
		&"idle": [Vector2(34.50, -68.00), Vector2(34.50, -68.00), Vector2(34.50, -68.00), Vector2(34.50, -68.00), Vector2(34.50, -68.00), Vector2(34.50, -68.00), Vector2(34.50, -68.00), Vector2(34.50, -68.00)],
		&"run": [Vector2(37.83, -62.33), Vector2(36.50, -61.67), Vector2(36.83, -62.83), Vector2(36.50, -65.83), Vector2(37.50, -62.17), Vector2(36.50, -61.67), Vector2(36.83, -62.83), Vector2(36.50, -65.83)],
		&"jump": [Vector2(33.83, -73.33), Vector2(34.83, -62.67)],
		&"dash": [Vector2(38.83, -49.50)],
		&"attack_1": [Vector2(34.50, -68.33), Vector2(36.17, -68.33), Vector2(37.50, -68.33)],
		&"attack_2": [Vector2(34.50, -68.33), Vector2(37.50, -68.33)],
		&"attack_3": [Vector2(36.83, -50.00), Vector2(38.50, -50.00), Vector2(40.17, -50.00)],
		&"skill_e": [Vector2(41.83, -69.67), Vector2(25.17, -63.17), Vector2(39.50, -49.50)],
	}
	var muzzle_valid := muzzle_frames != null
	var horizontal_recoil := true
	for clip in clips:
		var points: Array = old_muzzles[clip]
		var expected_count := muzzle_frames.get_frame_count(clip)
		if points.size() != expected_count:
			print("MUZZLE_COUNT_DIFF ", clip, " expected=", points.size(), " actual=", expected_count)
		muzzle_valid = muzzle_valid and points.size() == expected_count
		var base_y := (points[0] as Vector2).y
		for frame_idx in range(points.size()):
			var actual := player._get_hoshino_frame_muzzle_local(clip, frame_idx)
			if actual.distance_to(points[frame_idx]) >= 0.001:
				print("MUZZLE_POINT_DIFF ", clip, " frame=", frame_idx, " expected=", points[frame_idx], " actual=", actual)
			muzzle_valid = muzzle_valid and actual.distance_to(points[frame_idx]) < 0.001
			if str(clip).begins_with("attack_"):
				horizontal_recoil = horizontal_recoil and absf(actual.y - base_y) <= 1.5
	_check(muzzle_valid, "女枪手八组旧版枪口坐标与动作帧一一对应")
	_check(horizontal_recoil, "女枪手开枪后坐保持水平不误用跳跃枪口")

	for char_id in ["ryan", "hoshino"]:
		player.apply_character(char_id, true)
		player.global_position = Vector2(280, 620)
		player.velocity = Vector2.ZERO
		player.facing = 1.0
		await _wait(0.15)
		Input.action_press("move_right")
		var run_frames: Dictionary = {}
		for tick in range(28):
			await get_tree().physics_frame
			run_frames[player.anim_sprite.frame] = true
		Input.action_release("move_right")
		_check(player.anim_sprite.animation == &"run" and run_frames.size() >= 3 and player.visual_root.scale.x > 0.0, char_id + " 实机奔跑连续换帧")
		await _capture(char_id + "-v08-run-right.png")
		Input.action_press("move_left")
		await _wait(0.14)
		Input.action_release("move_left")
		_check(player.facing < 0.0 and player.visual_root.scale.x < 0.0, char_id + " 实机左移正确镜像")
		await _wait(0.16)
		player.facing = 1.0
		Input.action_press("jump")
		await _wait(0.07)
		Input.action_release("jump")
		_check(player.anim_sprite.animation == &"jump" and player.anim_sprite.frame == 0 and player.velocity.y < -60.0, char_id + " 实机起跳使用收腿帧")
		await _capture(char_id + "-v08-jump-rise.png")
		await _wait(0.45)
		_check(player.anim_sprite.animation == &"jump" and player.anim_sprite.frame == 1 and player.velocity.y >= -60.0, char_id + " 实机下落帧有效非空")
		await _capture(char_id + "-v08-jump-fall.png")
		await _wait(0.62)
		Input.action_press("dash")
		await _wait(0.06)
		Input.action_release("dash")
		_check(player.is_dashing and player.anim_sprite.animation == &"dash" and player.anim_sprite.frame == 0, char_id + " 实机冲刺姿态正确")
		await _capture(char_id + "-v08-dash.png")
		await _wait(0.43)
		if char_id == "ryan":
			for combo in range(1, 4):
				var enemy := await _spawn_enemy(stage, "E01", player.global_position + Vector2(105, 0))
				enemy.max_hp = 100000.0
				enemy.hp = 100000.0
				enemy.set_physics_process(false)
				var old_hp := float(enemy.hp)
				Input.action_press("attack")
				await _wait(0.06)
				_check(player.combo_step == combo and player.anim_sprite.animation == StringName("attack_%d" % combo), "雷恩第 %d 段剑击动作正确" % combo)
				await _wait(0.13 if combo < 3 else 0.18)
				Input.action_release("attack")
				_check(float(enemy.hp) < old_hp, "雷恩第 %d 段剑击真实命中一次" % combo)
				await _capture("ryan-v08-attack-%d.png" % combo)
				enemy.queue_free()
				await _wait(0.19 if combo < 3 else 0.29)
			player.skill_cooldown = 0.0
			Input.action_press("skill")
			await _wait(0.07)
			Input.action_release("skill")
			_check(player.rising_dragon_timer > 0.0 and player.anim_sprite.animation == &"skill_e", "雷恩技能使用独立蓄力动作")
			await _capture("ryan-v08-skill-e.png")
			await _wait(0.48)
		else:
			Input.action_press("attack")
			await _wait(0.06)
			_check(player.anim_sprite.animation == &"attack_1", "女枪手实际开火调用新版后坐帧")
			Input.action_release("attack")
			await _wait(0.20)
			player.emp_charges = 4
			player.emp_state = PlayerController.EmpState.IDLE
			player.skill_cooldown = 0.0
			Input.action_press("skill")
			await _wait(0.08)
			Input.action_release("skill")
			_check(player.anim_sprite.animation == &"skill_e", "女枪手投雷使用独立技能动作")
			await _capture("hoshino-v08-skill-e.png")
			await _wait(0.30)

func _gunner_suite() -> void:
	var stage := await _load_stage("S07")
	await _clear_enemies(stage)
	var player := stage.player as PlayerController
	GameManager.selected_char = "hoshino"
	player.apply_character("hoshino", false)
	player.global_position = Vector2(300, 620)
	player.velocity = Vector2.ZERO
	await _wait(0.10)
	var lance_texture := load("res://assets/sprites/vfx/hoshino_pulse_lance.png") as Texture2D
	_check(lance_texture != null and lance_texture.get_size() == Vector2(128, 40), "图2尖梭弹体透明素材完整载入")

	Input.action_press("attack")
	var muzzle_fx: Node2D = null
	var bullet: PulseBullet = null
	var shot_muzzle := Vector2.ZERO
	for i in range(45):
		await get_tree().process_frame
		var candidate := player.get("_active_muzzle_pulse") as Node2D
		if not is_instance_valid(candidate):
			continue
		for child in VfxManager.vfx_root.get_children():
			if child is PulseBullet and child.owner_player == player and child.weapon_mode == "":
				bullet = child
				muzzle_fx = candidate
				shot_muzzle = candidate.global_position
				break
		if bullet != null:
			break
	Input.action_release("attack")
	_check(muzzle_fx != null and bullet != null, "星野实际开火生成枪口焰和新激光弹")
	if muzzle_fx != null and bullet != null:
		var shot_origin: Variant = muzzle_fx.get_meta("shot_muzzle_world", null)
		_check(shot_origin is Vector2 and (bullet.get("_spawn_pos") as Vector2).distance_to(shot_origin) < 0.01, "子弹与开火同帧的枪管端点重合")
		_check(muzzle_fx.global_position.distance_to(player.get_muzzle_world_position()) < 0.01, "枪口焰逐帧跟随枪管")
		var flash_sprite := muzzle_fx.get("_sprite") as Sprite2D
		_check(flash_sprite != null and is_equal_approx(flash_sprite.offset.y, -26.0), "枪口焰使用枪管高度而非脚底枢轴")
		var bullet_visual := bullet.get_node_or_null("HoshinoPulseLance") as HoshinoPulseLanceVisual
		var bullet_sprite := bullet_visual.get("_sprite") as Sprite2D if bullet_visual != null else null
		_check(bullet_visual != null and bullet_sprite != null and bullet_sprite.texture == lance_texture and is_equal_approx(bullet_visual.scale.y, HoshinoPulseLanceVisual.BASE_SCALE), "图2尖梭弹体统一规格且使用独立模型")
		_check(bullet_sprite != null and bullet_sprite.offset == HoshinoPulseLanceVisual.SPRITE_OFFSET, "弹体居中对齐碰撞箱不向后穿入枪口")
		var collision := bullet.get_child(0) as CollisionShape2D
		var rect := collision.shape as RectangleShape2D
		_check(rect != null and rect.size == Vector2(30.0, 14.0), "弹体放大不改变原碰撞范围")
		await _capture("hoshino-gun-aligned-right.png")

	await _wait(0.13)
	for effect in VfxManager.vfx_root.get_children():
		effect.queue_free()
	await _wait(0.05)
	player.facing = -1.0
	Input.action_press("attack")
	var left_bullet: PulseBullet = null
	var left_flash: Node2D = null
	for i in range(45):
		await get_tree().process_frame
		for child in VfxManager.vfx_root.get_children():
			if child is PulseBullet and child.owner_player == player and child.direction.x < 0.0:
				left_bullet = child
				left_flash = player.get("_active_muzzle_pulse") as Node2D
				break
		if left_bullet != null:
			break
	Input.action_release("attack")
	_check(left_bullet != null and is_instance_valid(left_flash) and left_flash.scale.x < 0.0, "朝左射击时枪口焰与弹体同步翻转")
	if left_bullet != null and is_instance_valid(left_flash):
		var left_origin: Variant = left_flash.get_meta("shot_muzzle_world", null)
		_check(left_origin is Vector2 and (left_bullet.get("_spawn_pos") as Vector2).distance_to(left_origin) < 0.01, "朝左射击仍共用开火同帧的枪口坐标")
		await _capture("hoshino-gun-aligned-left.png")
	await _moving_gunner_alignment(player)

func _moving_gunner_alignment(player: PlayerController) -> void:
	var loaded_table: Dictionary = player.get("_hoshino_muzzle_frames") as Dictionary
	_check(loaded_table.is_empty() and player.anim_sprite.sprite_frames.get_frame_count(&"run") == 8, "女枪手运行时使用上一版八帧跑步与内置枪口表")
	var old_run := [Vector2(37.83, -62.33), Vector2(36.50, -61.67), Vector2(36.83, -62.83), Vector2(36.50, -65.83), Vector2(37.50, -62.17), Vector2(36.50, -61.67), Vector2(36.83, -62.83), Vector2(36.50, -65.83)]
	var exact := true
	for frame_idx in range(old_run.size()):
		exact = exact and player._get_hoshino_frame_muzzle_local(&"run", frame_idx).distance_to(old_run[frame_idx]) < 0.001
	exact = exact and player._get_hoshino_frame_muzzle_local(&"jump", 0) == Vector2(33.83, -73.33) and player._get_hoshino_frame_muzzle_local(&"jump", 1) == Vector2(34.83, -62.67)
	_check(exact, "逐帧枪口返回值与上一版图集坐标完全一致")
	for mode in [&"run", &"jump"]:
		for effect in VfxManager.vfx_root.get_children():
			effect.queue_free()
		await _wait(0.18)
		player.facing = 1.0
		if mode == &"run":
			Input.action_press("move_right")
		else:
			Input.action_press("jump")
			await _wait(0.07)
			Input.action_release("jump")
		Input.action_press("attack")
		var shot: PulseBullet = null
		for tick in range(40):
			await get_tree().process_frame
			for child in VfxManager.vfx_root.get_children():
				if child is PulseBullet and child.owner_player == player and child.weapon_mode == "":
					shot = child
					break
			if shot != null:
				break
		Input.action_release("attack")
		Input.action_release("move_right")
		_check(shot != null and player.anim_sprite.animation == mode, "女枪手%s时仍真实射击" % ("奔跑" if mode == &"run" else "跳跃"))
		if shot != null:
			var flash := player.get("_active_muzzle_pulse") as Node2D
			var expected_world := player.visual_root.to_global(player._get_hoshino_frame_muzzle_local(player.anim_sprite.animation, player.anim_sprite.frame))
			var shot_origin: Variant = flash.get_meta("shot_muzzle_world", null) if flash != null else null
			_check(shot_origin is Vector2 and (shot.get("_spawn_pos") as Vector2).distance_to(shot_origin) < 0.01 and (shot_origin as Vector2).distance_to(expected_world) < 0.01, "女枪手%s时子弹枪口焰当前帧三点同轴" % ("奔跑" if mode == &"run" else "跳跃"))
			await _capture("hoshino-v08-fire-%s.png" % str(mode))
	await _wait(0.55)

func _input_suite() -> void:
	var stage := await _load_stage("S07")
	await _clear_enemies(stage)
	var player := stage.player as PlayerController
	player.global_position = Vector2(260, 620)
	player.velocity = Vector2.ZERO
	await _wait(0.10)
	var start_x := player.global_position.x
	Input.action_press("move_right")
	await _wait(0.24)
	Input.action_release("move_right")
	_check(player.global_position.x > start_x + 20.0, "D 移动")
	var floor_y := player.global_position.y
	Input.action_press("jump")
	await _wait(0.13)
	Input.action_release("jump")
	_check(player.global_position.y < floor_y - 25.0, "SPACE 跳跃")
	await _wait(0.50)
	Input.action_press("attack")
	await _wait(0.12)
	Input.action_release("attack")
	var has_shot := false
	if is_instance_valid(VfxManager.vfx_root):
		for child in VfxManager.vfx_root.get_children():
			if child is PulseBullet:
				has_shot = true
	_check(has_shot, "J 主武器发射")
	var charges := int(player.get("emp_charges"))
	Input.action_press("skill")
	await _wait(0.12)
	Input.action_release("skill")
	_check(int(player.get("emp_charges")) < charges or float(player.get("skill_cooldown")) > 0.0, "E 专属技能")
	await _wait(0.95)
	# action_press 在渲染帧与物理帧交界处可能错过 just_pressed；发行版也走真实 Shift 映射，不能只测虚拟动作。
	var shift_down := InputEventKey.new()
	shift_down.physical_keycode = KEY_SHIFT
	shift_down.pressed = true
	Input.parse_input_event(shift_down)
	# physics_frame 在节点物理处理前发出，因此再等 process_frame，确保玩家至少完成一个物理帧。
	await get_tree().physics_frame
	await get_tree().process_frame
	print("SHIFT_TRACE pressed=", Input.is_action_pressed("dash"), " dashing=", player.is_dashing, " timer=", player.dash_timer, " cooldown=", player.dash_cooldown, " animation=", player.anim_sprite.animation, " velocity=", player.velocity)
	_check(player.is_dashing, "SHIFT 战术闪避")
	_check(player.anim_sprite.animation == &"dash" and player.anim_sprite.frame == 0 and absf(player.velocity.x) >= 500.0, "SHIFT 闪避姿态与初速度")
	var dash_start_x := player.global_position.x
	await _wait(0.055)
	_check(absf(player.global_position.x - dash_start_x) > 25.0, "SHIFT 闪避产生实际位移")
	var shift_up := InputEventKey.new()
	shift_up.physical_keycode = KEY_SHIFT
	shift_up.pressed = false
	Input.parse_input_event(shift_up)
	await _wait(0.40)
	await _tap_key(KEY_TAB)
	_check(player.char_id == "ryan", "TAB 切换角色")
	await _tap_key(KEY_ESCAPE)
	_check(get_tree().paused and stage.hud.get("_is_paused_by_hud"), "ESC 打开暂停")
	await _capture("pause-menu.png")
	await _tap_key(KEY_ESCAPE)
	_check(not get_tree().paused, "ESC 恢复战斗")
	var old_id := stage.get_instance_id()
	stage.hud.retry_requested.emit()
	await _wait(0.48)
	_check(get_tree().current_scene is Node2D and get_tree().current_scene.get_instance_id() != old_id, "暂停菜单重开本关")
	Input.action_release("attack")
	Input.action_release("jump")
	Input.action_release("move_right")
	await _drone_suite()

func _drone_suite() -> void:
	var stage := get_tree().current_scene as Node2D
	await _clear_enemies(stage)
	GameManager.selected_char = "hoshino"
	stage.player.apply_character("hoshino", false)
	stage.player.global_position = Vector2(260, 620)
	SaveManager.grant_run_chip("hoshino_orbit_drone")
	stage.player.refresh_chip_bonuses()
	await _spawn_enemy(stage, "E02", Vector2(760, 620))
	await _wait(0.48)
	var has_drone := false
	for child in stage.player.get_children():
		if child is TacticalProjectiles.HoshinoOrbitDroneNode and child.visible:
			has_drone = true
			_check(bool(child.get("_has_lock")), "护航无人机锁敌")
	_check(has_drone, "护航无人机激活并跟随")
	_check(_drone_bullet_count() > 0, "护航无人机真实枪口弹道")
	await _capture("drone-lock-fire.png")

func _roster_suite() -> void:
	var stage := await _load_stage("S07")
	for group_index in range(2):
		await _clear_enemies(stage)
		var roster: Array[EnemyBase] = []
		for i in range(4):
			var code := "E%02d" % (group_index * 4 + i + 1)
			var y := 285.0 if code in ["E01", "E06"] else 620.0
			var enemy := await _spawn_enemy(stage, code, Vector2(510 + i * 225, y), code == "E08")
			roster.append(enemy)
			_check(enemy.get_node_or_null("ArmorDetail_" + code) != null, code + " 独立精修装甲")
		await _wait(0.34 if group_index == 0 else 0.62)
		for i in range(roster.size()):
			var code := "E%02d" % (group_index * 4 + i + 1)
			var sprite := roster[i].sprite_node as AnimatedSprite2D
			_check(sprite != null and sprite.visible and sprite.sprite_frames != null and sprite.material is ShaderMaterial, code + " 实体像素动画正常显示")
		await _capture("enemies-%02d-%02d.png" % [group_index * 4 + 1, group_index * 4 + 4])
	# 让 AI 自行进入蓄力和攻击，不直接绘制一张静态假图。
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.get("_fire_cd") != null:
			enemy.set("_fire_cd", 0.01)
		if enemy.get("_grab_cd") != null:
			enemy.set("_grab_cd", 0.01)
	await _wait(0.85)
	await _capture("enemy-attacks.png")
	# 八类逐一结算真实致命伤，包含飞行、地面、护盾与双拍敌人。
	for i in range(8):
		await _clear_enemies(stage)
		var code := "E%02d" % (i + 1)
		var y := 420.0 if code in ["E01", "E06"] else 620.0
		var enemy := await _spawn_enemy(stage, code, Vector2(680, y), code == "E08")
		var pos := enemy.global_position
		var initial_rotation := enemy.sprite_node.rotation if enemy.sprite_node != null else 0.0
		enemy.take_damage(enemy.hp + 1000, Vector2(900, -350), true)
		_check(enemy.is_dead_ragdoll and enemy.global_position.distance_to(pos) < 0.01 and not enemy.is_physics_processing(), code + " 原地击败不位移")
		_check(enemy.sprite_node == null or is_equal_approx(enemy.sprite_node.rotation, initial_rotation), code + " 尸体不旋转")
		await _wait(0.11)
		var bursts := 0
		if is_instance_valid(VfxManager.vfx_root):
			for effect in VfxManager.vfx_root.get_children():
				if effect is EnemyArmorBurst:
					bursts += 1
		_check(bursts > 0, code + " 爆甲火花已生成")
		if code == "E02":
			await _capture("enemy-local-burst.png")
		await _wait(0.69)
		_check(not is_instance_valid(enemy), code + " 原地爆甲后清理")

func _map_suite() -> void:
	for sid in CampaignData.get_ordered_stage_ids():
		var stage := await _load_stage(sid)
		_check(stage.arena_id == str(CampaignData.STAGES[sid]["arena_id"]), sid + " 地区配置")
		var identity_ok := false
		for child in stage.get_children():
			if child is StageIdentity and child.stage_id == sid:
				identity_ok = true
		_check(identity_ok, sid + " 独立地标变体")
		await _wait(0.28)
		if sid in ["S01", "S04", "S07", "S12", "S17", "S23"]:
			await _capture("map-" + sid + ".png")

func _audio_suite() -> void:
	var source_stream := load("res://assets/audio/boss_warning_user.mp3") as AudioStreamMP3
	var warning := AudioSynth.get("_boss_intro_bgm") as AudioStream
	_check(source_stream != null and warning == source_stream and warning.resource_path == "res://assets/audio/boss_warning_user.mp3", "Boss 使用用户指定的 MP3 警告音")
	_check(source_stream != null and source_stream.get_length() > 0.25 and not source_stream.loop, "用户警告音完整载入且不循环")
	var player := AudioSynth.get("_bgm_player") as AudioStreamPlayer
	# 暂停连测中的战斗并清理残留音效，只录当前警告音，避免多轨叠加削波。
	get_tree().paused = true
	player.stop()
	for sfx_player in AudioSynth.get("_players"):
		(sfx_player as AudioStreamPlayer).stop()
	AudioSynth.stop_beam_loop()
	await _wait(0.08)
	# 从真实音频总线录制游戏内播放，验证发行版实际发声而非只检查文件。
	var bus_idx := AudioServer.get_bus_index("Master")
	var effect_idx := AudioServer.get_bus_effect_count(bus_idx)
	var recorder := AudioEffectRecord.new()
	AudioServer.add_bus_effect(bus_idx, recorder, effect_idx)
	recorder.set_recording_active(true)
	AudioSynth.play_boss_entrance_bgm()
	player.stream_paused = false
	_check(player.stream == source_stream and player.playing, "Boss 出场实际播放指定警告音")
	await _wait(source_stream.get_length() + 0.18)
	recorder.set_recording_active(false)
	var wav := recorder.get_recording()
	AudioServer.remove_bus_effect(bus_idx, effect_idx)
	if wav != null:
		var save_err := wav.save_to_wav(ProjectSettings.globalize_path(_out_dir.path_join("boss-warning-user.wav")))
		_check(save_err == OK, "用户警告音实机录音可写入")
	_check(wav != null and wav.data.size() > 1024, "用户警告音总线录音包含有效采样")
	print("USER_WARNING_DURATION ", source_stream.get_length(), " CAPTURE_BYTES ", wav.data.size() if wav != null else 0)

func _sword_audio_suite() -> void:
	var stage := await _load_stage("S07")
	await _clear_enemies(stage)
	var player := stage.player as PlayerController
	player.apply_character("ryan", true)
	player.global_position = Vector2(300, 620)
	player.velocity = Vector2.ZERO
	var slash := load("res://assets/audio/sword_swing_user.mp3") as AudioStreamMP3
	var cache: Dictionary = AudioSynth.get("_sfx_cache")
	_check(slash != null and slash.get_length() > 0.01 and not slash.loop, "用户挥剑音完整载入且不循环")
	var all_user := slash != null
	for key in ["sword_slash_1", "sword_slash_2", "sword_slash_3", "player_sword_swing"]:
		all_user = all_user and cache.get(key) == slash
	_check(all_user, "三段普攻与战技挥剑均使用指定音频")
	_check(cache.get("sword_hit") != slash and cache.get("sword_hit_heavy") != slash and cache.get("sword_swing") != slash, "保留命中与敌方原有音效")

	# 清空上一场景的音频，只通过真实攻击输入触发并录制挥剑声。
	(AudioSynth.get("_bgm_player") as AudioStreamPlayer).stop()
	for channel in AudioSynth.get("_players"):
		(channel as AudioStreamPlayer).stop()
	AudioSynth.stop_beam_loop()
	await _wait(0.08)
	var bus_idx := AudioServer.get_bus_index("Master")
	var effect_idx := AudioServer.get_bus_effect_count(bus_idx)
	var recorder := AudioEffectRecord.new()
	AudioServer.add_bus_effect(bus_idx, recorder, effect_idx)
	recorder.set_recording_active(true)
	Input.action_press("attack")
	var sword_voice: AudioStreamPlayer = null
	for i in range(45):
		await get_tree().process_frame
		for channel in AudioSynth.get("_players"):
			var voice := channel as AudioStreamPlayer
			if voice.playing and voice.stream == slash:
				sword_voice = voice
				break
		if sword_voice != null:
			break
	Input.action_release("attack")
	_check(sword_voice != null, "剑士真实挥剑触发指定音频")
	if sword_voice != null:
		_check(sword_voice.stream.resource_path == "res://assets/audio/sword_swing_user.mp3", "实际挥剑音轨来自用户附件")
	get_tree().paused = true
	await _wait(maxf(0.3, slash.get_length() + 0.12) if slash != null else 0.3)
	recorder.set_recording_active(false)
	var wav := recorder.get_recording()
	AudioServer.remove_bus_effect(bus_idx, effect_idx)
	if wav != null:
		var save_err := wav.save_to_wav(ProjectSettings.globalize_path(_out_dir.path_join("sword-swing-user.wav")))
		_check(save_err == OK, "用户挥剑音实机录音可写入")
	_check(wav != null and wav.data.size() > 1024, "用户挥剑音总线录音包含有效采样")
	print("USER_SWORD_DURATION ", slash.get_length() if slash != null else 0.0, " CAPTURE_BYTES ", wav.data.size() if wav != null else 0)

func _boss_suite() -> void:
	var requested_boss := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--boss="):
			requested_boss = arg.trim_prefix("--boss=")
	for boss_info in CampaignData.BOSS_ROSTER:
		var boss_id := str(boss_info["boss_id"])
		if not requested_boss.is_empty() and boss_id != requested_boss:
			continue
		var stage := await _load_stage(str(boss_info["stage_id"]), true)
		stage.player.invuln_timer = 9999.0
		await _wait(1.16)
		_check(stage.boss_warning_layer.visible, boss_id + " 出场警告")
		if boss_id == "B01":
			await _capture("boss-warning-lock.png")
		await _wait(1.35)
		var seen := false
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if enemy is EnemyBase and enemy.is_boss:
				seen = true
				_check(enemy.get_node_or_null("BossArmorDetail_" + boss_id) != null, boss_id + " 独立领主装甲")
		_check(seen, boss_id + " 真实场景生成")
		await _wait(0.75)
		await _capture("boss-" + boss_id + ".png")
	await _audio_suite()

func _pixel_children(host: Node, fx_key: String) -> Array[Node2D]:
	var result: Array[Node2D] = []
	if not is_instance_valid(host):
		return result
	for child in host.get_children():
		if child is Node2D and str(child.get_meta("pixelfx_key", "")) == fx_key:
			result.append(child as Node2D)
	return result

func _gear_suite() -> void:
	var stage := await _load_stage("S07")
	await _clear_enemies(stage)
	var player := stage.player as PlayerController
	player.apply_character("ryan", true)
	player.global_position = Vector2(340, 620)
	player.velocity = Vector2.ZERO
	player.grant_overdrive("B", 6)
	await _wait(0.08)
	var gear_bullets: Array[PulseBullet] = []
	Input.action_press("attack")
	for i in range(45):
		await get_tree().process_frame
		gear_bullets.clear()
		for child in VfxManager.vfx_root.get_children():
			if child is PulseBullet and child.owner_player == player and child.weapon_mode == "SWORD_BEAM":
				gear_bullets.append(child)
		if gear_bullets.size() == 3:
			break
	Input.action_release("attack")
	player.set_physics_process(false)
	_check(gear_bullets.size() == 3, "雷恩实际挥剑恰好发射三枚齿轮")
	var visuals_ok := not gear_bullets.is_empty()
	var mechanics_ok := not gear_bullets.is_empty()
	var angles: Array[float] = []
	var initial_frames: Dictionary = {}
	var first_sprite: Sprite2D = null
	for bullet in gear_bullets:
		var visuals := _pixel_children(bullet, "proj_sword_gear")
		visuals_ok = visuals_ok and visuals.size() == 1 and visuals[0] is SwordGearVisual
		visuals_ok = visuals_ok and _pixel_children(bullet, "proj_sword_beam").is_empty() and _pixel_children(bullet, "proj_rocket").is_empty() and not bool(bullet.get("_use_sleek_lance"))
		var collision := bullet.get_child(0) as CollisionShape2D
		var rect := collision.shape as RectangleShape2D if collision != null else null
		mechanics_ok = mechanics_ok and bullet.speed == 940.0 and bullet.pierce_left == 3 and bullet.bypass_shield and bullet.stance_damage == 28.0
		mechanics_ok = mechanics_ok and rect != null and rect.size == Vector2(46, 38)
		angles.append(rad_to_deg(bullet.direction.angle()))
		if not visuals.is_empty():
			var sprite := visuals[0].get("_sprite") as Sprite2D
			if first_sprite == null:
				first_sprite = sprite
			if sprite != null:
				initial_frames[bullet.get_instance_id()] = sprite.frame
	_check(visuals_ok, "三枚弹体全部使用火焰齿轮而非旧剑气或火箭")
	angles.sort()
	_check(angles.size() == 3 and is_equal_approx(angles[0], -13.0) and is_equal_approx(angles[1], 0.0) and is_equal_approx(angles[2], 13.0), "三向弹道仍为负十三度零度正十三度")
	_check(mechanics_ok, "齿轮替换保留速度穿透破盾与碰撞参数")
	_check(first_sprite != null and first_sprite.texture.get_width() == 336 and first_sprite.texture.get_height() == 512 and first_sprite.hframes == 3 and first_sprite.vframes == 8 and not first_sprite.centered and first_sprite.offset == Vector2(-86, -32) and first_sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "齿轮图集二十四帧尺寸枢轴及像素采样正确")
	await _wait(0.08)
	var animation_ok := not initial_frames.is_empty()
	for bullet in gear_bullets:
		var visuals := _pixel_children(bullet, "proj_sword_gear")
		if visuals.size() != 1:
			animation_ok = false
			continue
		var sprite := visuals[0].get("_sprite") as Sprite2D
		animation_ok = animation_ok and sprite != null and sprite.frame != int(initial_frames.get(bullet.get_instance_id(), -1))
	_check(animation_ok, "三枚齿轮在飞行中旋转并播放尾焰动画")
	await _capture("sword-gear-triple.png")
	# 单发烈焰斩仍使用原来的剑气素材，不被三连齿轮替换。
	var flame := PulseBullet.new()
	flame.weapon_mode = "FLAME_BLADE"
	flame.speed = 0.0
	flame.global_position = Vector2(-2000, -2000)
	VfxManager.vfx_root.add_child(flame)
	_check(_pixel_children(flame, "proj_sword_beam").size() == 1 and _pixel_children(flame, "proj_sword_gear").is_empty(), "单发烈焰斩视觉保持不变")
	flame.queue_free()

func _vfx_suite() -> void:
	var stage := await _load_stage("S07")
	await _clear_enemies(stage)
	var player := stage.player as PlayerController
	player.global_position = Vector2(240, 620)
	player.set_physics_process(false)
	var canvas := VfxManager.vfx_root
	_check(is_instance_valid(canvas), "像素特效使用真实战斗画布")
	var bank: Dictionary = VfxManager.get("_pxfx_bank")
	_check(bank.size() == 37, "pixelfx 37 组官方渲染图集完整载入")
	# 每一组素材都真正实例化为 Godot 精灵，不只检查磁盘文件。
	for key_var in bank.keys():
		var key := str(key_var)
		var meta: Dictionary = bank[key]
		var effect := VfxManager.spawn_pixelfx(key, Vector2(-5000, -3000), 1.0)
		var sprite := effect.get("_sprite") as Sprite2D if effect is VfxManager.PixelFxSpritePlayer else null
		var valid: bool = sprite != null and sprite.texture == meta["tex"]
		if valid:
			valid = sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and sprite.hframes == int(meta["cols"]) and sprite.vframes == int(meta["rows"])
		_check(valid, key + " 原生像素帧动画")
		if is_instance_valid(effect):
			effect.queue_free()
	await _wait(0.06)

	var gun_modes := ["", "S", "E", "DRONE"]
	var bullets: Array[PulseBullet] = []
	var index := 0
	for mode in ["", "S", "E", "DRONE", "R"]:
		var bullet := PulseBullet.new()
		bullet.weapon_mode = mode
		bullet.speed = 0.0
		bullet.global_position = Vector2(280 + index * 175, 430)
		bullet.direction = Vector2.RIGHT
		canvas.add_child(bullet)
		bullet.set_physics_process(false)
		var model_ok := false
		if mode in gun_modes:
			var lance := bullet.get_node_or_null("HoshinoPulseLance") as HoshinoPulseLanceVisual
			model_ok = lance != null and is_equal_approx(lance.scale.y, HoshinoPulseLanceVisual.BASE_SCALE)
		else:
			var attached := _pixel_children(bullet, "proj_rocket")
			model_ok = attached.size() == 1 and attached[0] is VfxManager.PixelFxSpritePlayer
		_check(model_ok, (mode if not mode.is_empty() else "普通弹") + " 使用对应统一弹体模型")
		_check(not bullet.get("_use_sleek_lance") and not (mode == "R" and is_instance_valid(bullet.get("_plume_rect"))), mode + " 无重复旧矢量弹体或喷焰")
		bullets.append(bullet)
		index += 1
	await _wait(0.17)
	await _capture("vfx-projectiles.png")
	for bullet in bullets:
		bullet.queue_free()
	await _wait(0.06)

	var beam_start := Vector2(330, 460)
	var beam_end := Vector2(670, 460)
	var beam := VfxManager.spawn_beam_pixelfx("fx_chain_arc_beam", beam_start, beam_end)
	_check(beam is VfxManager.PixelFxSpritePlayer, "连锁闪电为真实像素图集")
	if beam is VfxManager.PixelFxSpritePlayer:
		var meta: Dictionary = bank["fx_chain_arc_beam"]
		var beam_sprite := beam.get("_sprite") as Sprite2D
		# spawn_beam_pixelfx 接收不含内容缩放的输入长度，最终 X 已乘回 content_scale。
		var expected_scale := beam_start.distance_to(beam_end) / float(meta["rest_length"])
		_check(beam.global_position.distance_to(beam_start) < 0.01 and is_equal_approx(beam.rotation, 0.0), "闪电起点与朝向正确")
		_check(is_equal_approx(beam.scale.x, expected_scale) and is_equal_approx(beam.scale.y, float(meta["content_scale"]) * 0.90), "闪电按端点拉伸且保持像素厚度")
		var pivot: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/vfx/pixelfx/manifest.json"))["fx_chain_arc_beam"]["pivot"]
		var pivot_vec := Vector2(float(pivot[0]), float(pivot[1]))
		_check(beam_sprite != null and (beam_sprite.offset as Vector2).is_equal_approx(-pivot_vec) and beam.to_global(Vector2(float(meta["rest_length"]), 0)).distance_to(beam_end) < 0.01, "闪电真实中轴枢轴和终点与目标对齐")
		var sources: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/vfx/pixelfx/sources.json"))["effects"]
		_check(sources["fx_chain_arc_beam"]["effect"] == "lightning/neon-chain-beam" and sources["chain_zap"]["effect"] == "lightning/zap-hit" and sources["ult_lightning"]["effect"] == "lightning/neon-storm-fork", "连锁雷花与落雷均来自本轮 pixelfx 实际渲染素材")
	await _wait(0.08)
	await _capture("vfx-chain-beam.png")
	await _wait(0.36)
	_check(not is_instance_valid(beam), "连锁闪电结束后销毁")

	# 通过真实 PulseBullet 连锁逻辑攻击第二个敌人，而不只是摆放光束。
	var first_target := await _spawn_enemy(stage, "E02", Vector2(550, 480))
	var chain_target := await _spawn_enemy(stage, "E02", Vector2(760, 480))
	for target in [first_target, chain_target]:
		target.max_hp = 100000.0
		target.hp = 100000.0
		target.set_physics_process(false)
	var chain_bullet := PulseBullet.new()
	chain_bullet.weapon_mode = "E"
	chain_bullet.damage = 24
	chain_bullet.set_physics_process(false)
	chain_bullet.global_position = chain_target.global_position + Vector2(0, -50)
	canvas.add_child(chain_bullet)
	# _ready() 会启用正式弹体碰撞；加入场景后再隔离，只调用真实连锁逻辑。
	chain_bullet.collision_layer = 0
	chain_bullet.collision_mask = 0
	chain_bullet.monitoring = false
	chain_bullet.set_deferred("monitoring", false)
	(chain_bullet.get_child(0) as CollisionShape2D).set_deferred("disabled", true)
	var chain_origin := chain_bullet.global_position
	chain_bullet._trigger_chain_lightning(chain_target)
	await _wait(0.08)
	var real_zaps := _pixel_children(canvas, "chain_zap")
	var real_links := _pixel_children(canvas, "fx_chain_arc_beam")
	print("CHAIN_TRACE zaps=", real_zaps.size(), " links=", real_links.size(), " origin=", chain_origin, " other=", first_target.global_position)
	if real_zaps.size() == 1 and real_links.size() == 1:
		print("CHAIN_DIRECTION zap_scale=", real_zaps[0].scale, " beam_rotation=", real_links[0].rotation)
	_check(real_zaps.size() == 1 and real_links.size() == 1 and real_zaps[0].scale.x < 0.0 and real_links[0].rotation > 2.0, "真实敌人向左连锁时光束与雷花同向")
	await _capture("vfx-chain-real-hit.png")
	if is_instance_valid(chain_bullet):
		chain_bullet.queue_free()
	await _wait(0.35)

	var emp := TacticalProjectiles.EmpLayeredExplosionVfx.new()
	emp.global_position = Vector2(650, 568)
	emp.surface_y = 620.0
	canvas.add_child(emp)
	_check(_pixel_children(canvas, "emp_nova").size() > 0 and _pixel_children(canvas, "barrel_boom").size() > 0, "EMP 电磁穹顶与爆轰分层")
	await _wait(0.22)
	await _capture("vfx-emp.png")
	await _wait(0.41)
	_check(not is_instance_valid(emp), "EMP 原伤害时序不变且宿主清理")

	var cryo := TacticalProjectiles.HoshinoCryoShatterVfx.new()
	cryo.global_position = Vector2(650, 545)
	canvas.add_child(cryo)
	_check(bool(cryo.get("_has_pixels")) and _pixel_children(canvas, "fx_cryo_shatter").size() > 0, "冰爆使用冰晶而非 EMP")
	await _wait(0.24)
	await _capture("vfx-cryo.png")
	await _wait(1.16)

	var judgment := TacticalProjectiles.RyanJudgmentPillarVfx.new()
	judgment.global_position = Vector2(650, 620)
	canvas.add_child(judgment)
	_check(bool(judgment.get("_has_pixels")) and _pixel_children(canvas, "fx_holy_judgment").size() > 0, "天罚使用金色圣裁光柱")
	await _wait(0.85)
	await _capture("vfx-judgment.png")
	await _wait(0.64)

	var whirlwind := TacticalProjectiles.RyanWhirlwindRingVfx.new()
	whirlwind.global_position = Vector2(650, 548)
	canvas.add_child(whirlwind)
	_check(bool(whirlwind.get("_has_pixels")) and _pixel_children(canvas, "fx_whirlwind").size() > 0, "旋风斩使用环形像素刀光")
	await _wait(0.15)
	await _capture("vfx-whirlwind.png")
	await _wait(0.38)

	var slash := PlasmaSlashVfx.new()
	slash.combo_stage = 1
	slash.facing = 1.0
	slash.global_position = Vector2(450, 568)
	canvas.add_child(slash)
	_check(_pixel_children(canvas, "ryan_slash_1").size() > 0, "近战一段使用对应挥砍轨迹")
	await _wait(0.08)
	await _capture("vfx-slash.png")
	await _wait(0.50)

	var missile := TacticalProjectiles.HoshinoMicroMissile.new()
	missile.global_position = Vector2(570, 410)
	canvas.add_child(missile)
	missile.set_process(false)
	_check(_pixel_children(missile, "fx_micro_missile").size() == 1, "微型追踪飞弹有实体像素模型与喷焰")
	await _capture("vfx-micro-missile.png")
	missile.queue_free()
	var one_shot := VfxManager.spawn_pixelfx("skill_emp_dome", Vector2(650, 620), 1.95)
	_check(one_shot is VfxManager.PixelFxSpritePlayer, "一次性 EMP 力场使用像素动画")
	await _wait(1.25)
	_check(not is_instance_valid(one_shot), "一次性像素动画自然结束并销毁")

	# 使用正式芯片入口生成无人机，验证自动索敌、实弹和像素机身。
	player.set_physics_process(true)
	await _drone_suite()
	var drone_sprite_ok := false
	for child in player.get_children():
		if child is TacticalProjectiles.HoshinoOrbitDroneNode and child.visible:
			var drone_sprite := child.get("_drone_sprite") as AnimatedSprite2D
			drone_sprite_ok = drone_sprite != null and drone_sprite.sprite_frames != null and drone_sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
	_check(drone_sprite_ok, "护航无人机像素机身与最近邻采样")
	await _feedback_suite(stage)
	await _character_skill_suite()

func _feedback_suite(stage: Node2D) -> void:
	# game-feel：同一真实时间截止点处理重叠命中，较弱的后续反馈不能加速恢复。
	stage = await _load_stage("S07")
	await _clear_enemies(stage)
	stage.player.set_physics_process(false)
	# 清理上一组实弹，避免后续命中改变本组的停顿与震屏测量环境。
	for effect in VfxManager.vfx_root.get_children():
		effect.queue_free()
	await _wait(0.10)
	GameManager.trigger_hitstop(0.06, 0.08)
	var first_deadline := int(GameManager.get("_hitstop_end_usec"))
	await _wait(0.03)
	GameManager.trigger_hitstop(0.11, 0.04)
	var second_deadline := int(GameManager.get("_hitstop_end_usec"))
	_check(second_deadline > first_deadline and is_equal_approx(Engine.time_scale, 0.04), "重叠命中保持较慢速度且延长真实截止点")
	# 在同一帧叠加更短、更轻的反馈，避免低帧率下定时采样越过截止点。
	GameManager.trigger_hitstop(0.012, 0.08)
	_check(int(GameManager.get("_hitstop_end_usec")) == second_deadline and is_equal_approx(Engine.time_scale, 0.04) and bool(GameManager.get("_in_hitstop")), "较短停顿不覆盖较长停顿")
	# 等待实际恢复状态，而非假定下一渲染帧一定已越过真实时间截止点。
	var recovery_timeout := second_deadline + 1_000_000
	while bool(GameManager.get("_in_hitstop")) and Time.get_ticks_usec() < recovery_timeout:
		await get_tree().process_frame
	_check(is_equal_approx(Engine.time_scale, 1.0) and not bool(GameManager.get("_in_hitstop")), "较长停顿结束后按真实时间恢复")
	GameManager.request_shake(10.0, 0.20)
	GameManager.trigger_hitstop(0.12, 0.02)
	await _wait(0.31)
	_check(is_equal_approx(Engine.time_scale, 1.0) and float(stage.get("_shake_strength")) <= 0.08 and stage.camera.offset.length() < 0.01, "顿帧中震屏仍衰减并归零")

func _character_skill_suite() -> void:
	# 不直接摆特效：由真实角色场景与输入映射触发普攻、战技和大招。
	var stage := await _load_stage("S07")
	await _clear_enemies(stage)
	var player := stage.player as PlayerController
	player.apply_character("ryan", false)
	player.global_position = Vector2(420, 620)
	player.velocity = Vector2.ZERO
	var canvas := VfxManager.vfx_root
	Input.action_press("attack")
	await _wait(0.16)
	Input.action_release("attack")
	_check(player.combo_step > 0 and _pixel_children(canvas, "ryan_slash_1").size() > 0, "雷恩 J 实际挥刀生成对应像素刀光")
	await _capture("skill-ryan-melee.png")
	await _wait(0.46)
	await _tap_key(KEY_E)
	_check(player.skill_cooldown > 0.0 and _pixel_children(canvas, "ryan_uppercut").size() > 0, "雷恩 E 实际升龙战技与像素爆发")
	await _capture("skill-ryan-uppercut.png")
	player.energy = player.max_energy
	await _tap_key(KEY_U)
	_check(player.energy == 0.0 and stage.cutin_layer.visible, "雷恩 U 实际消耗能量并进入大招过场")
	await _wait(0.92)
	await _capture("skill-ryan-ultimate.png")

	GameManager.selected_char = "hoshino"
	stage = await _load_stage("S07")
	await _clear_enemies(stage)
	player = stage.player as PlayerController
	player.apply_character("hoshino", false)
	player.global_position = Vector2(330, 620)
	canvas = VfxManager.vfx_root
	await _tap_key(KEY_E)
	_check(player.char_id == "hoshino" and player.emp_charges == player.EMP_MAX_CHARGES - 1, "星野 E 实际消耗 EMP 并进入投掷状态")
	await _capture("skill-hoshino-emp-throw.png")
	await _wait(1.12)
	_check(_pixel_children(canvas, "emp_nova").size() > 0 and _pixel_children(canvas, "barrel_boom").size() > 0, "星野 EMP 实际飞行引爆像素爆轰")
	await _capture("skill-hoshino-emp-blast.png")
	player.energy = player.max_energy
	await _tap_key(KEY_U)
	_check(player.energy == 0.0 and stage.cutin_layer.visible, "星野 U 实际消耗能量并进入大招过场")
	await _wait(0.92)
	await _capture("skill-hoshino-ultimate.png")
	var cannon: UltimateAttacks.AncientParticleCannon = null
	for child in stage.vfx_layer.get_children():
		if child is UltimateAttacks.AncientParticleCannon:
			cannon = child
			break
	await _wait(2.65)
	_check(cannon != null and cannon.get("_t") >= UltimateAttacks.AncientParticleCannon.PHASE2_END and cannon.get("_beam_rect").visible and cannon.get_node_or_null("RedParticleStream") == null, "激光主光束恢复无红色粒子的上一版外观")
	await _capture("skill-hoshino-ultimate-clean-beam.png")

func _boss_rhythm_suite() -> void:
	# 使用真实 Boss 场景和真实伤害函数；冻结无关 AI，逐项推进指定招式。
	var stage := await _load_stage("S20", true)
	await _wait(2.65)
	var chronos: BossesTier4.BossChronosArbiter = null
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is BossesTier4.BossChronosArbiter:
			chronos = enemy
			break
	_check(chronos != null, "时空裁决官真实战斗场景就绪")
	if chronos == null:
		return
	var player := stage.player as PlayerController
	player.apply_character("hoshino", true)
	player.set_physics_process(false)
	chronos.set_physics_process(false)
	player.hp = player.max_hp
	player.shield = 0.0
	player.invuln_timer = 0.0
	player.global_position = Vector2(chronos.arena_min_x + 70.0, chronos.floor_y)
	chronos._tick_anti_corner_coil(2.40)
	var locked_x := float(chronos.get("_corner_strike_x"))
	var warning := float(chronos.get("_corner_strike_t"))
	_check(is_equal_approx(warning, BossesTier4.BossChronosArbiter.CORNER_WARNING_DURATION) and is_equal_approx(locked_x, player.global_position.x), "墙角磁暴锁定一点且预警为一点零五秒")
	chronos._tick_anti_corner_coil(0.80)
	_check(is_equal_approx(player.hp, player.max_hp) and float(chronos.get("_corner_strike_t")) > 0.0, "墙角磁暴预警期内不扣血")
	chronos.queue_redraw()
	await _capture("boss-lightning-warning.png")
	player.global_position.x = locked_x + 160.0
	chronos._tick_anti_corner_coil(0.16)
	chronos._tick_anti_corner_coil(0.04)
	_check(is_equal_approx(player.hp, player.max_hp) and float(chronos.get("_corner_strike_t")) > 0.0, "超出旧版预警窗口仍不会提前落雷")
	chronos._tick_anti_corner_coil(0.08)
	_check(is_equal_approx(player.hp, player.max_hp) and _pixel_children(VfxManager.vfx_root, "ult_lightning").size() > 0, "离开蓝框后固定落点雷不追踪且安全")
	player.hp = player.max_hp
	player.invuln_timer = 0.0
	player.global_position.x = locked_x
	chronos._corner_strike_t = BossesTier4.BossChronosArbiter.CORNER_WARNING_DURATION
	chronos._tick_anti_corner_coil(0.40)
	_check(is_equal_approx(player.hp, player.max_hp), "固定落点再次确认前摇无伤害")
	chronos._tick_anti_corner_coil(0.70)
	_check(is_equal_approx(player.hp, maxf(0.0, player.max_hp - 42.0 * chronos.atk_mult * PlayerController.INCOMING_DMG_MULT)), "停留危险区仅在预警结束后受到强化后落雷伤害")

	stage = await _load_stage("S25", true)
	await _wait(2.65)
	var serpent: BossesTier5.BossOuroborosPrime = null
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is BossesTier5.BossOuroborosPrime:
			serpent = enemy
			break
	_check(serpent != null, "双蛇真实战斗场景就绪")
	if serpent == null:
		return
	player = stage.player as PlayerController
	player.apply_character("hoshino", true)
	player.max_hp = 200.0 # 测试裸血承受强化后落雷伤害，避免零护盾提前结算暂停
	player.set_physics_process(false)
	serpent.set_physics_process(false)
	for pr in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(pr):
			pr.queue_free()
	player.hp = player.max_hp
	player.shield = 0.0
	player.invuln_timer = 0.0
	player.global_position = Vector2(serpent.global_position.x + 360.0, serpent.floor_y)
	serpent.phase = BossesTier5.BossOuroborosPrime.Phase.RING_OUTER_RED
	serpent.phase_timer = BossesTier5.BossOuroborosPrime.RING_OUTER_WARNING
	serpent._ai_tick(0.70)
	_check(is_equal_approx(player.hp, player.max_hp) and serpent.phase == BossesTier5.BossOuroborosPrime.Phase.RING_OUTER_RED, "外环雷零点八八秒预警期间不提前命中")
	serpent.queue_redraw()
	await _capture("boss-lightning-outer-warning.png")
	serpent._ai_tick(0.20)
	_check(is_equal_approx(player.hp, maxf(0.0, player.max_hp - 52.0 * serpent.atk_mult * PlayerController.INCOMING_DMG_MULT)), "外环雷到时造成强化后全额伤害")
	player.hp = player.max_hp
	player.shield = 0.0
	player.invuln_timer = 0.0
	GameManager.hp_changed.emit(player.hp, player.max_hp, player.shield, player.max_shield)
	player.global_position.x = serpent.global_position.x + 150.0
	serpent.phase = BossesTier5.BossOuroborosPrime.Phase.RING_OUTER_RED
	serpent.phase_timer = BossesTier5.BossOuroborosPrime.RING_OUTER_WARNING
	serpent._ai_tick(0.90)
	_check(is_equal_approx(player.hp, player.max_hp), "外环雷贴近内环可实际无伤躲避")

	# 交错轰炸保留原五列、导弹模型和四十六伤害，仅增加预警可读性和换位时间。
	player.hp = player.max_hp
	player.invuln_timer = 0.0
	serpent.phase = BossesTier5.BossOuroborosPrime.Phase.CHECKER_LIGHTNING
	serpent.phase_timer = BossesTier5.BossOuroborosPrime.CHECKER_LEAD_TIME
	serpent.queue_redraw()
	await _capture("boss-checker-five-column-warning.png")
	serpent._ai_tick(BossesTier5.BossOuroborosPrime.CHECKER_LEAD_TIME)
	var strikes: Array[BossTitanMech.BossArtilleryStrike] = []
	for child in VfxManager.vfx_root.get_children():
		if child is BossTitanMech.BossArtilleryStrike:
			strikes.append(child)
	_check(strikes.size() == 5, "棋盘交错轰炸仍恰好生成五列")
	var timing_ok := strikes.size() == 5
	var safe_gap := 0.0
	for i in range(strikes.size()):
		var strike := strikes[i]
		var expected_delay := 0.0 if i % 2 == 0 else BossesTier5.BossOuroborosPrime.CHECKER_SECOND_WAVE_DELAY
		timing_ok = timing_ok and is_equal_approx(strike.damage, 46.0 * serpent.atk_mult) and is_equal_approx(float(strike.get("_wave_delay")), expected_delay)
		timing_ok = timing_ok and is_equal_approx(strike.global_position.x, serpent._get_checker_strike_x(i)) and bool(strike.get("_checker_telegraph"))
	if strikes.size() == 5:
		safe_gap = strikes[1].global_position.x - strikes[0].global_position.x - 148.0
		player.global_position = Vector2((strikes[0].global_position.x + strikes[1].global_position.x) * 0.5, serpent.floor_y)
	_check(timing_ok and safe_gap >= 100.0, "两波间隔零点六二秒且列间保留至少一百像素安全带")
	await _capture("boss-lightning-safe-gap.png")
	await _wait(0.80)
	_check(is_equal_approx(player.hp, player.max_hp), "五列落下前真实战斗不扣血")
	await _wait(0.20)
	_check(is_equal_approx(player.hp, player.max_hp), "第一波落下时站在列间安全带无伤")
	await _wait(0.40)
	_check(is_equal_approx(player.hp, player.max_hp), "第二波延迟期间可继续换位")
	await _wait(0.32)
	_check(is_equal_approx(player.hp, player.max_hp), "两波交错轰炸结束后安全带仍无伤")
	player.global_position.x = serpent._get_checker_strike_x(0)
	player.invuln_timer = 0.0
	serpent._spawn_checker_lightning()
	await _wait(0.78)
	_check(is_equal_approx(player.hp, player.max_hp), "第一波轰炸落点倒计时期间不扣血")
	await _wait(0.18)
	_check(is_equal_approx(player.hp, maxf(0.0, player.max_hp - 46.0 * serpent.atk_mult * PlayerController.INCOMING_DMG_MULT)), "第一波落点到时造成强化后全额伤害")
	await _wait(0.80)

func _whale_suite() -> void:
	var stage := await _load_stage("S07")
	await _clear_enemies(stage)
	# 独立录音仅验证用户鲸鱼音轨，避免场景中的爆炸桶等被大招误伤后混入爆炸声。
	for destructible in get_tree().get_nodes_in_group("destructibles"):
		destructible.queue_free()
	await _wait(0.08)
	var player := stage.player as PlayerController
	player.apply_character("ryan", true)
	player.global_position = Vector2(330, 620)
	player.velocity = Vector2.ZERO
	player.energy = player.max_energy
	var source := load("res://assets/audio/leviathan_whale_bubbles_user.wav") as AudioStreamWAV
	var roar := load("res://assets/audio/leviathan_whale_user.wav") as AudioStreamWAV
	var bubbles := load("res://assets/audio/leviathan_bubbles_user.wav") as AudioStreamWAV
	var cache: Dictionary = AudioSynth.get("_sfx_cache")
	_check(source != null and source.get_length() > 4.45 and source.get_length() < 4.55 and source.mix_rate == 44100 and source.stereo and source.loop_mode == AudioStreamWAV.LOOP_DISABLED, "鲸鱼大招为四点五秒冒泡与咆哮拼接音轨")
	var splice_ok := source != null and roar != null and bubbles != null
	if splice_ok:
		var prefix_bytes := int(roundf(UltimateAttacks.AbyssalLeviathanDevour.PHASE1_END * source.mix_rate)) * 4
		splice_ok = prefix_bytes == 264600 and source.data.slice(0, prefix_bytes) == bubbles.data.slice(0, prefix_bytes) and source.data.slice(prefix_bytes) == roar.data
	_check(splice_ok, "冒泡严格对齐破水前一点五秒且原咆哮音逐字节不变")
	var old_keys_absent := true
	for old_key in ["leviathan_swamp_boil", "leviathan_breach_roar", "leviathan_bite_crunch", "leviathan_submerge_wave"]:
		old_keys_absent = old_keys_absent and not cache.has(old_key)
	_check(old_keys_absent and cache.get("leviathan_whale_user") == source, "用户音轨完整替换旧四段合成音")
	(AudioSynth.get("_bgm_player") as AudioStreamPlayer).stop()
	for channel in AudioSynth.get("_players"):
		(channel as AudioStreamPlayer).stop()
	AudioSynth.stop_beam_loop()
	await _wait(0.08)
	var bus_idx := AudioServer.get_bus_index("Master")
	var effect_idx := AudioServer.get_bus_effect_count(bus_idx)
	var recorder := AudioEffectRecord.new()
	AudioServer.add_bus_effect(bus_idx, recorder, effect_idx)
	recorder.set_recording_active(true)
	await _tap_key(KEY_U)
	var whale: UltimateAttacks.AbyssalLeviathanDevour = null
	for i in range(60):
		await get_tree().process_frame
		for child in stage.vfx_layer.get_children():
			if child is UltimateAttacks.AbyssalLeviathanDevour:
				whale = child
				break
		if whale != null:
			break
	var sky := whale.get("_sky_lightning") as AbyssalSkyLightning if whale != null else null
	_check(whale != null and sky != null, "雷恩实际大招生成鲸鱼与空中雷暴层")
	var user_voices := 0
	var other_playing := 0
	var pitch_ok := true
	for channel in AudioSynth.get("_players"):
		var voice := channel as AudioStreamPlayer
		if not voice.playing:
			continue
		if voice.stream == source:
			user_voices += 1
			pitch_ok = pitch_ok and voice.pitch_scale == 1.0
		else:
			other_playing += 1
	_check(user_voices == 1 and other_playing == 0 and pitch_ok, "鲸鱼全过程只播放一次原调用户音频")
	await _wait(1.24)
	_check(whale != null and float(whale.get("_t")) < 1.50 and not bool(whale.get("_phase2_breached")) and not bool(whale.get("_fish_visible_above")), "一点五秒前奏内鲸鱼不会提前破水")
	_check(sky != null and int(sky.get("_strike_count")) == 0 and not bool(sky.get("_active")) and (whale.get("_bubbles") as Array).size() > 0, "一点五秒前奏内持续冒泡且空中雷暴不会提前出现")
	await _capture("skill-ryan-whale-bubbles-1.5s.png")
	await _wait(0.44)
	var first_count := int(sky.get("_strike_count")) if sky != null else 0
	var first_bolts: Array = sky.get("_bolts") if sky != null else []
	var branched := not first_bolts.is_empty()
	for bolt in first_bolts:
		branched = branched and bolt is VfxManager.PixelFxSpritePlayer and bolt.get_meta("pixelfx_key", "") == "ult_lightning" and int(bolt.get_meta("storm_branch_count", 0)) >= 5
		branched = branched and bolt.get_parent() == sky and bolt.get("_sprite") != null and bolt.position.y <= -70.0
	_check(sky != null and first_bolts.size() >= 3 and branched and float(whale.get("_t")) >= 1.50, "冒泡结束后鲸鱼跃出并出现真实五级分叉像素雷束")
	await _capture("skill-ryan-whale-airborne.png")
	if not first_bolts.is_empty():
		var tracked := first_bolts[0] as Node2D
		var local_before := tracked.position
		await _wait(0.08)
		_check(not is_instance_valid(tracked) or (tracked.get_parent() == sky and tracked.position.distance_to(local_before) < 0.01), "像素雷暴使用鲸鱼局部坐标不与世界原点漂移")
	await _wait(0.52)
	_check(sky != null and int(sky.get("_strike_count")) >= first_count + 5 and bool(whale.get("_bite_triggered")) and (sky.get("_sparks") as Array).size() > 0 and not (sky.get("_bolts") as Array).is_empty(), "扑咬后雷暴持续并伴随机电离火花")
	await _capture("skill-ryan-whale-thunderstorm.png")
	_check(is_equal_approx(UltimateAttacks.AbyssalLeviathanDevour.TOTAL_DURATION, 5.35) and is_equal_approx(UltimateAttacks.AbyssalLeviathanDevour.BITE_MOMENT, 2.08), "冒泡延长后总时长五点三五秒扑咬二点零八秒")
	_check(is_equal_approx(UltimateAttacks.AbyssalLeviathanDevour.APEX_MOMENT - UltimateAttacks.AbyssalLeviathanDevour.PHASE1_END, 0.44) and is_equal_approx(UltimateAttacks.AbyssalLeviathanDevour.BITE_MOMENT - UltimateAttacks.AbyssalLeviathanDevour.APEX_MOMENT, 0.14) and is_equal_approx(UltimateAttacks.AbyssalLeviathanDevour.SUBMERGE_DONE - UltimateAttacks.AbyssalLeviathanDevour.APEX_MOMENT, 2.74), "破水后跃起扑咬和下沉阶段时长保持原值")
	if whale != null and source != null:
		await _wait(maxf(0.1, source.get_length() - float(whale.get("_t")) + 0.20))
	recorder.set_recording_active(false)
	var wav := recorder.get_recording()
	AudioServer.remove_bus_effect(bus_idx, effect_idx)
	var saved := false
	if wav != null:
		saved = wav.save_to_wav(ProjectSettings.globalize_path(_out_dir.path_join("whale-ultimate-user.wav"))) == OK
	_check(saved and wav != null and wav.data.size() > 1024, "鲸鱼大招用户音轨实机录音有效")
	print("USER_WHALE_DURATION ", source.get_length() if source != null else 0.0, " CAPTURE_BYTES ", wav.data.size() if wav != null else 0)

func _run() -> void:
	get_tree().root.size = Vector2i(1280, 720)
	var args := OS.get_cmdline_user_args()
	await _menu_suite()
	if "--quick" in args:
		await _load_stage("S01")
		await _wait(0.8)
		await _capture("combat-start.png")
	elif "--maps" in args:
		await _map_suite()
	elif "--bosses" in args:
		await _boss_suite()
	elif "--vfx" in args:
		await _vfx_suite()
	elif "--gear" in args:
		await _gear_suite()
	elif "--boss-rhythm" in args:
		await _boss_rhythm_suite()
	elif "--whale" in args:
		await _whale_suite()
	elif "--gunner" in args:
		await _gunner_suite()
	elif "--characters" in args:
		await _character_animation_suite()
	elif "--audio" in args:
		await _audio_suite()
		get_tree().paused = false
		await _sword_audio_suite()
	elif "--feedback" in args:
		await _feedback_suite(null)
	else:
		await _input_suite()
		await _roster_suite()
		if "--smoke" not in args:
			await _character_animation_suite()
			await _gunner_suite()
			await _gear_suite()
			await _vfx_suite()
			await _boss_rhythm_suite()
			await _whale_suite()
			await _map_suite()
			await _boss_suite()
			await _sword_audio_suite()
	Engine.time_scale = 1.0
	get_tree().paused = false
	print("VISUAL_SUITE_RESULT checks=", _checks, " failures=", _failures.size())
	for failure in _failures:
		print("FAILED_CHECK ", failure)
	if get_tree().current_scene != null:
		get_tree().current_scene.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("VISUAL_SUITE_DONE")
	get_tree().quit(0 if _failures.is_empty() else 1)
