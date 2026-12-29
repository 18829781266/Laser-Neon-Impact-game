extends Node2D
## Boss 三帧像素精灵接入验证：
## 1) 逐个 Boss 实例化（走 CampaignData.instantiate_boss 真实路径），依次切 idle / attack / break；
## 2) 断言 AnimatedSprite2D 当前动画 + position/offset 0.0px 零跳位（换帧不跳位）；
## 3) 输出 1_idle / 2_attack / 3_break 三张阵容截图 + 0_overview_8x3.png 总览图（行=Boss，列=三帧，带脚底对齐线）。

const IDS := ["B01", "B02", "B03", "B04", "B05", "B06", "B07", "B08"]
const NAMES := ["S03 ARES-01", "S06 TITAN-09", "S10 VALKYRIE-07", "S15 ARCADIA-X",
	"S18 KAGERO-ZERO", "S20 CHRONOS-IV", "S23 SURTR-08", "S25 OUROBOROS"]
const EXPECTED_OFFSET_Y := [-120.6, -147.3, -85.6, -104.8, -137.4, -103.4, -124.4, -103.3]
const ATTACK_PHASE := [1, 1, 2, 1, 4, 1, 1, 1]

var bosses: Array = []
var failures: Array[String] = []
var _overview_node: Node2D = null

func _ready() -> void:
	SaveManager.save_path = SaveManager.TEST_SAVE_PATH # 隔离存档
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.11)
	bg.size = Vector2(1280, 720)
	bg.z_index = -10
	add_child(bg)
	for i in IDS.size():
		var boss: EnemyBase = CampaignData.instantiate_boss(IDS[i])
		boss.position = Vector2(160.0 + 320.0 * (i % 4), 320.0 + 330.0 * (i / 4))
		boss.scale = Vector2.ONE * 0.5
		add_child(boss)
		boss.set_physics_process(false)
		bosses.append(boss)
		var label := Label.new()
		label.text = NAMES[i]
		label.position = boss.position + Vector2(-90, 8)
		label.add_theme_font_size_override("font_size", 20)
		add_child(label)
	_run()

func _check(stage: String, expected: StringName) -> void:
	for i in bosses.size():
		var boss: EnemyBase = bosses[i]
		var sp := boss.sprite_node as AnimatedSprite2D
		if sp == null or not boss.boss_sprite_active():
			failures.append("%s %s: boss sprite not active" % [NAMES[i], stage])
		elif sp.animation != expected:
			failures.append("%s %s: animation=%s expected=%s" % [NAMES[i], stage, sp.animation, expected])
		elif sp.position.length() > 0.01 or absf(sp.offset.y - EXPECTED_OFFSET_Y[i]) > 0.05:
			failures.append("%s %s: position/offset jumped pos=%s off=%s exp_y=%.1f" % [NAMES[i], stage, str(sp.position), str(sp.offset), EXPECTED_OFFSET_Y[i]])
		else:
			print("OK ", NAMES[i], " ", stage, " -> ", sp.animation, " pos=", sp.position, " off_y=", sp.offset.y)

func _shot(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://tests/boss_sprite_verify_output")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir + "/" + file_name)
	print("SHOT ", file_name, " ", img.get_size())

func _build_overview_8x3() -> void:
	# 隐藏单帧阵容，渲染 8 行 x 3 列 (idle | attack | break) 同画布脚底对齐总览
	for child in get_children():
		if child is ColorRect:
			continue
		child.visible = false
	_overview_node = Node2D.new()
	add_child(_overview_node)

	var cols := [&"idle", &"attack", &"break"]
	var col_titles := ["idle 待机", "attack 攻击", "break 破防"]
	for c in range(3):
		var lbl := Label.new()
		lbl.text = col_titles[c]
		lbl.position = Vector2(360.0 + float(c) * 280.0, 12.0)
		lbl.add_theme_font_size_override("font_size", 22)
		lbl.modulate = Color(0.25, 0.96, 1.0)
		_overview_node.add_child(lbl)

	for r in range(IDS.size()):
		var y_base := 112.0 + float(r) * 82.0
		var name_lbl := Label.new()
		name_lbl.text = NAMES[r]
		name_lbl.position = Vector2(28.0, y_base - 38.0)
		name_lbl.add_theme_font_size_override("font_size", 18)
		_overview_node.add_child(name_lbl)

		var line := ColorRect.new()
		line.color = Color(0.2, 0.72, 0.92, 0.45)
		line.position = Vector2(260.0, y_base)
		line.size = Vector2(960.0, 1.5)
		_overview_node.add_child(line)

		var src_sp := bosses[r].sprite_node as AnimatedSprite2D
		if src_sp == null or src_sp.sprite_frames == null:
			continue
		for c in range(3):
			var sp := AnimatedSprite2D.new()
			sp.sprite_frames = src_sp.sprite_frames
			sp.centered = true
			sp.offset = Vector2(0.0, EXPECTED_OFFSET_Y[r])
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.scale = Vector2.ONE * 0.30
			sp.position = Vector2(410.0 + float(c) * 280.0, y_base)
			sp.play(cols[c])
			_overview_node.add_child(sp)

func _run() -> void:
	await get_tree().create_timer(0.45).timeout
	_check("idle", &"idle")
	await _shot("boss_sprites_1_idle.png")

	for i in bosses.size():
		bosses[i].set("phase", ATTACK_PHASE[i])
		bosses[i].set("phase_timer", 10.0)
		bosses[i].call("_ai_tick", 0.0)
	await get_tree().create_timer(0.25).timeout
	_check("attack", &"attack")
	await _shot("boss_sprites_2_attack.png")

	for boss in bosses:
		boss.stance_broken_timer = 2.0
		boss.call("_hold_paralyzed_sprite", true)
	await get_tree().create_timer(0.25).timeout
	_check("break", &"break")
	await _shot("boss_sprites_3_break.png")

	_build_overview_8x3()
	await get_tree().create_timer(0.20).timeout
	await _shot("boss_sprites_0_overview_8x3.png")

	if failures.is_empty():
		print("BOSS_SPRITE_VERIFY_RESULT PASS 8/8 idle/attack/break zero-jump")
	else:
		for f in failures:
			push_error(f)
		print("BOSS_SPRITE_VERIFY_RESULT FAIL ", failures.size())
	get_tree().quit(0 if failures.is_empty() else 1)
