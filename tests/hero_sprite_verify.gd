extends Node2D
## 双主角新精灵验证：动画名/帧数与旧 forge 一致、PlayerController 实际加载新资源、
## 星野枪口偏移对齐；截图 idle/run/jump/dash/attack/skill 阵容。
## 运行：godot --path . --resolution 1280x720 res://tests/hero_sprite_verify.tscn

const EXPECTED := {
	"ryan": {"idle": 8, "run": 8, "jump": 2, "dash": 1, "attack_1": 3, "attack_2": 2, "attack_3": 3, "skill_e": 2},
	"hoshino": {"idle": 8, "run": 8, "jump": 2, "dash": 1, "attack_1": 3, "attack_2": 2, "attack_3": 3, "skill_e": 3},
}
const SHOTS := [
	["idle", 0], ["run", 0], ["run", 4], ["jump", 0],
	["dash", 0], ["attack_1", 1], ["attack_3", 1], ["skill_e", 1],
]

var failures: Array[String] = []

func _check(cond: bool, label: String) -> void:
	if cond:
		print("OK ", label)
	else:
		failures.append(label)
		print("FAIL ", label)

func _ready() -> void:
	SaveManager.save_path = SaveManager.TEST_SAVE_PATH # 隔离存档，不污染真实存档
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.11)
	bg.size = Vector2(1280, 720)
	bg.z_index = -10
	add_child(bg)
	_run()

func _run() -> void:
	# 1) PlayerController 真实路径：两人均加载 heroes_new，帧数齐全
	var player := PlayerController.new()
	add_child(player)
	await get_tree().create_timer(0.3).timeout
	for cid in ["ryan", "hoshino"]:
		player.apply_character(cid, true)
		await get_tree().create_timer(0.1).timeout
		var sf := player.anim_sprite.sprite_frames
		_check(sf != null and sf.resource_path.contains("heroes_new"), cid + " new sprites active: " + (sf.resource_path if sf else "null"))
		for anim in EXPECTED[cid]:
			_check(sf.has_animation(anim) and sf.get_frame_count(anim) == EXPECTED[cid][anim],
				"%s %s frames=%d" % [cid, anim, sf.get_frame_count(anim) if sf.has_animation(anim) else -1])
	# 星野枪口：idle 应在 (40,-65) 附近
	player.apply_character("hoshino", true)
	player.anim_sprite.animation = &"idle"
	player.anim_sprite.frame = 0
	var muz := player.get_muzzle_world_position() - player.global_position
	_check(absf(muz.x - 40.0) < 3.0 and absf(muz.y + 65.0) < 3.0, "hoshino muzzle idle=" + str(muz))
	player.queue_free()

	# 2) 阵容截图
	var labels := ["idle", "run_a", "run_b", "jump", "dash", "attack_1", "attack_3", "skill_e"]
	for row in 2:
		var cid := "ryan" if row == 0 else "hoshino"
		var sf := load("res://assets/sprites/heroes_new/%s_frames.tres" % cid) as SpriteFrames
		for col in SHOTS.size():
			var sp := AnimatedSprite2D.new()
			sp.sprite_frames = sf
			sp.centered = false
			sp.offset = Vector2(-256, -496)
			sp.scale = Vector2(0.30, 0.30)
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.position = Vector2(90.0 + col * 155.0, 300.0 + row * 330.0)
			add_child(sp)
			sp.animation = StringName(SHOTS[col][0])
			sp.pause()
			sp.frame = mini(int(SHOTS[col][1]), sf.get_frame_count(sp.animation) - 1)
			var l := Label.new()
			l.text = cid + " " + labels[col]
			l.position = sp.position + Vector2(-55, 8)
			l.add_theme_font_size_override("font_size", 15)
			add_child(l)
	# 地面线
	for row in 2:
		var line := ColorRect.new()
		line.color = Color(0.2, 0.5, 0.7, 0.6)
		line.size = Vector2(1280, 2)
		line.position = Vector2(0, 300.0 + row * 330.0)
		add_child(line)
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://tests/hero_sprite_verify_output")
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/heroes_new_lineup.png")
	print("SHOT heroes_new_lineup")
	print("HERO_VERIFY ", "PASS" if failures.is_empty() else "FAIL " + str(failures))
	get_tree().quit(0 if failures.is_empty() else 1)
