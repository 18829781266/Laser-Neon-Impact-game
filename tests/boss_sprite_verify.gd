extends Node2D
## Boss 三帧像素精灵接入验证：逐个 Boss 实例化（走 CampaignData.instantiate_boss 真实路径，
## 含 BossArmor 精修层），依次切 idle / attack（签名招式 Phase）/ break（体势破防），
## 断言 AnimatedSprite2D 当前动画并截图到 tests/boss_sprite_verify_output/。
## 运行：godot --path . --resolution 1280x720 res://tests/boss_sprite_verify.tscn

const IDS := ["B01", "B02", "B03", "B04", "B05", "B06", "B07", "B08"]
const NAMES := ["S03 ARES-01", "S06 TITAN-09", "S10 VALKYRIE-07", "S15 ARCADIA-X",
	"S18 KAGERO-ZERO", "S20 CHRONOS-IV", "S23 SURTR-08", "S25 OUROBOROS"]
# 各 Boss 一个签名/主要攻击 Phase 的枚举值（见各脚本 Phase 枚举顺序）
const ATTACK_PHASE := [1, 1, 2, 1, 4, 1, 1, 1]

var bosses: Array = []
var failures: Array[String] = []

func _ready() -> void:
	SaveManager.save_path = SaveManager.TEST_SAVE_PATH # 隔离存档，不污染真实存档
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
		else:
			print("OK ", NAMES[i], " ", stage, " -> ", sp.animation)

func _shot(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://tests/boss_sprite_verify_output")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir + "/" + file_name)
	print("SHOT ", file_name, " ", img.get_size())

func _run() -> void:
	await get_tree().create_timer(0.5).timeout
	_check("idle", &"idle")
	await _shot("boss_sprites_1_idle.png")

	for i in bosses.size():
		bosses[i].set("phase", ATTACK_PHASE[i])
		bosses[i].set("phase_timer", 10.0)
		bosses[i].call("_ai_tick", 0.0)
	await get_tree().create_timer(0.3).timeout
	_check("attack", &"attack")
	await _shot("boss_sprites_2_attack.png")

	for boss in bosses:
		boss.stance_broken_timer = 2.0
		boss.call("_hold_paralyzed_sprite", true)
	await get_tree().create_timer(0.3).timeout
	_check("break", &"break")
	await _shot("boss_sprites_3_break.png")

	if failures.is_empty():
		print("BOSS_SPRITE_VERIFY_RESULT PASS 8/8 idle/attack/break")
	else:
		for f in failures:
			push_error(f)
		print("BOSS_SPRITE_VERIFY_RESULT FAIL ", failures.size())
	get_tree().quit(0 if failures.is_empty() else 1)
