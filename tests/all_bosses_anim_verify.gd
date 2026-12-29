extends Node2D
## 全 8 位 Boss (B01~B08) 多帧动画完整性、帧推进、连招闭环与零跳位验证
## 同时生成 8 行 × 4 列实机展示截图（待机/移动 | 起手 | 爆发 | 收势）

const IDS := ["B01", "B02", "B03", "B04", "B05", "B06", "B07", "B08"]
const NAMES := ["S03 ARES-01", "S06 TITAN-09", "S10 VALKYRIE-07", "S15 ARCADIA-X",
	"S18 KAGERO-ZERO", "S20 CHRONOS-IV", "S23 SURTR-08", "S25 OUROBOROS"]
const EXPECTED_OFFSET_Y := [-120.6, -147.3, -85.6, -104.8, -137.4, -103.4, -124.4, -103.3]
const ATTACK_PHASE := [1, 1, 2, 1, 4, 1, 1, 1]
const MIN_TOTAL_FRAMES := [40, 50, 40, 32, 40, 28, 40, 32]

var failures: Array[String] = []

func _check(cond: bool, label: String) -> void:
	if cond:
		print("OK ", label)
	else:
		failures.append(label)
		push_error("FAIL " + label)

func _count_unique_frames(sf: SpriteFrames) -> int:
	var seen := {}
	for aname in sf.get_animation_names():
		if aname == &"preview":
			continue
		for fi in sf.get_frame_count(aname):
			var tex := sf.get_frame_texture(aname, fi)
			if tex is AtlasTexture:
				seen[str((tex as AtlasTexture).region)] = true
			elif tex != null:
				seen[tex.get_rid().get_id()] = true
	return seen.size()

func _ready() -> void:
	SaveManager.save_path = SaveManager.TEST_SAVE_PATH
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.058, 0.105)
	bg.size = Vector2(1280, 720)
	bg.z_index = -20
	add_child(bg)
	_run()

func _wait_phys(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame

func _run() -> void:
	# Stage showcase grid: 8 rows x 4 columns
	var root_grid := Node2D.new()
	add_child(root_grid)
	var col_titles := ["idle / move", "attack windup", "signature burst", "recover / cool"]
	for c in range(4):
		var lbl := Label.new()
		lbl.text = col_titles[c]
		lbl.position = Vector2(280.0 + float(c) * 240.0, 8.0)
		lbl.add_theme_font_size_override("font_size", 18)
		lbl.modulate = Color(0.28, 0.96, 1.0)
		root_grid.add_child(lbl)

	var test_host := Node2D.new()
	add_child(test_host)

	for i in IDS.size():
		var boss: EnemyBase = CampaignData.instantiate_boss(IDS[i])
		boss.position = Vector2(-2000.0, 500.0) # off-grid while asserting
		boss.arena_min_x = -2600.0
		boss.arena_max_x = -1400.0
		boss._bounds_init = true
		test_host.add_child(boss)
		await _wait_phys(3)
		boss.set_physics_process(false)

		var sp := boss.sprite_node as AnimatedSprite2D
		_check(sp != null and boss.boss_sprite_active(), "%s sprite active" % NAMES[i])
		var sf := sp.sprite_frames
		var total_f := _count_unique_frames(sf)
		_check(total_f >= MIN_TOTAL_FRAMES[i], "%s unique frames=%d >= %d" % [NAMES[i], total_f, MIN_TOTAL_FRAMES[i]])
		_check(sf.has_animation(&"idle") and sf.has_animation(&"attack") and sf.has_animation(&"recover") and sf.has_animation(&"break"), "%s core clips present" % NAMES[i])

		# Baseline zero-jump check across idle -> attack -> recover -> break
		boss.set("phase", 0)
		boss.call("_ai_tick", 0.016)
		_check(sp.position.length() < 0.01 and absf(sp.offset.y - EXPECTED_OFFSET_Y[i]) < 0.05, "%s idle baseline locked" % NAMES[i])
		var f0 := sp.frame
		await get_tree().create_timer(0.32).timeout
		_check(sp.frame != f0 or sf.get_frame_count(sp.animation) == 1, "%s idle anim advances (%d->%d)" % [NAMES[i], f0, sp.frame])

		boss.set("phase", ATTACK_PHASE[i])
		boss.set("phase_timer", 10.0)
		boss.call("_ai_tick", 0.0)
		_check(sp.animation == &"attack", "%s attack phase -> attack clip (got %s)" % [NAMES[i], sp.animation])
		_check(sp.position.length() < 0.01 and absf(sp.offset.y - EXPECTED_OFFSET_Y[i]) < 0.05, "%s attack baseline locked" % NAMES[i])

		boss.stance_broken_timer = 1.5
		boss.call("_hold_paralyzed_sprite", true)
		_check(sp.animation == &"break", "%s break -> break clip" % NAMES[i])
		boss.stance_broken_timer = 0.0

		# Populate showcase row using real SpriteFrames + exact offset_y!
		var y_base := 114.0 + float(i) * 78.0
		var name_lbl := Label.new()
		name_lbl.text = "%s (%df)" % [NAMES[i], total_f]
		name_lbl.position = Vector2(18.0, y_base - 36.0)
		name_lbl.add_theme_font_size_override("font_size", 16)
		root_grid.add_child(name_lbl)
		var base_line := ColorRect.new()
		base_line.color = Color(0.20, 0.72, 0.92, 0.42)
		base_line.position = Vector2(220.0, y_base)
		base_line.size = Vector2(1010.0, 1.5)
		root_grid.add_child(base_line)

		var pick_move: StringName = &"idle"
		for cand in [&"walk", &"glide", &"laser_matrix", &"cast_sustain", &"serpent_strike"]:
			if sf.has_animation(cand):
				pick_move = cand
				break
		var pick_peak: StringName = &"attack"
		for cand in [&"hammer_slam", &"laser_fire", &"dive_thrust", &"laser_matrix", &"dash_lunge", &"cast_sustain", &"claw_sweep", &"genesis_release"]:
			if sf.has_animation(cand):
				pick_peak = cand
				break
		var row_clips: Array[StringName] = [pick_move, &"attack", pick_peak, &"recover"]
		var row_fracs: Array[float] = [0.3, 0.35, 0.45, 0.2]
		for c in range(4):
			var d_sp := AnimatedSprite2D.new()
			d_sp.sprite_frames = sf
			d_sp.centered = true
			d_sp.offset = Vector2(0.0, EXPECTED_OFFSET_Y[i])
			d_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			d_sp.scale = Vector2.ONE * 0.27
			d_sp.position = Vector2(340.0 + float(c) * 240.0, y_base)
			var cn: StringName = row_clips[c]
			d_sp.animation = cn
			d_sp.frame = mini(sf.get_frame_count(cn) - 1, int(floor(float(sf.get_frame_count(cn)) * row_fracs[c])))
			root_grid.add_child(d_sp)

		boss.queue_free()

	await get_tree().create_timer(0.18).timeout
	await RenderingServer.frame_post_draw
	var out_dir := ProjectSettings.globalize_path("res://tests/all_bosses_anim_verify_output")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir + "/all_8bosses_ingame_showcase.png")
	print("SHOT all_8bosses_ingame_showcase.png ", img.get_size())

	if failures.is_empty():
		print("ALL_BOSSES_ANIM_VERIFY PASS 8/8")
	else:
		print("ALL_BOSSES_ANIM_VERIFY FAIL ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)
