extends Node2D
## 小怪新三帧精灵验证：实例化 E01~E08（走 CampaignData.instantiate_enemy 真实路径），
## 断言新精灵已启用、脚本调用的全部动画名存在，逐个播放移动/攻击动画并截图阵容图。
## 运行：godot --path . --resolution 1280x720 res://tests/enemy_sprite_verify.tscn

const CODES := ["E01", "E02", "E03", "E04", "E05", "E06", "E07", "E08"]
const NAMES := ["E01 自爆无人机", "E02 重装盾兵", "E03 赛博忍者", "E04 磁轨铳兵",
	"E05 迫击炮兵", "E06 护盾信标机", "E07 磁链猎犬", "E08 折射狙击手"]
# 各敌人脚本实际 play()/animation= 调用的动画名
const EXPECTED := {
	"E01": [&"idle", &"hover", &"arming"],
	"E02": [&"idle", &"walk", &"bash_windup", &"bash_charge"],
	"E03": [&"idle", &"run", &"telegraph", &"iaido_dash"],
	"E04": [&"idle", &"walk", &"aim_rail"],
	"E05": [&"idle", &"walk", &"fire_mortar"],
	"E06": [&"idle", &"hover", &"relay_hover"],
	"E07": [&"idle", &"prowl", &"lunge"],
	"E08": [&"idle", &"walk", &"aim"],
}
const MOVE_ANIM := [&"hover", &"walk", &"run", &"walk", &"walk", &"relay_hover", &"prowl", &"walk"]
const ATTACK_ANIM := [&"arming", &"bash_charge", &"iaido_dash", &"aim_rail",
	&"fire_mortar", &"relay_hover", &"lunge", &"aim"]

var enemies: Array = []
var failures: Array[String] = []

func _ready() -> void:
	SaveManager.save_path = SaveManager.TEST_SAVE_PATH # 隔离存档，不污染真实存档
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.11)
	bg.size = Vector2(1280, 720)
	bg.z_index = -10
	add_child(bg)
	# 地面线，核对脚底对齐
	for row in range(2):
		var line := ColorRect.new()
		line.color = Color(0.2, 0.5, 0.7, 0.6)
		line.position = Vector2(0, 330.0 + 330.0 * row)
		line.size = Vector2(1280, 2)
		line.z_index = -9
		add_child(line)
	for i in CODES.size():
		var e: EnemyBase = CampaignData.instantiate_enemy(CODES[i], 1.0, false)
		e.position = Vector2(170.0 + 320.0 * (i % 4), 330.0 + 330.0 * (i / 4))
		e.facing = -1.0
		add_child(e)
		e.set_physics_process(false)
		enemies.append(e)
		var label := Label.new()
		label.text = NAMES[i]
		label.position = e.position + Vector2(-80, 14)
		label.add_theme_font_size_override("font_size", 20)
		add_child(label)
	_run()

func _check(cond: bool, label: String) -> void:
	if cond:
		print("OK ", label)
	else:
		failures.append(label)
		print("FAIL ", label)

func _shot(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://tests/enemy_sprite_verify_output")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir + "/" + file_name)
	print("SHOT ", file_name, " ", img.get_size())

func _play_all(anims: Array) -> void:
	for i in enemies.size():
		var sp := enemies[i].sprite_node as AnimatedSprite2D
		if sp != null:
			sp.flip_h = true # facing=-1 朝左，与游戏内一致
			sp.play(anims[i])

func _run() -> void:
	await get_tree().create_timer(0.4).timeout
	for i in CODES.size():
		var e: EnemyBase = enemies[i]
		var sp := e.sprite_node as AnimatedSprite2D
		_check(e.new_enemy_sprite_active, CODES[i] + " new sprite active")
		_check(sp != null and sp.sprite_frames != null, CODES[i] + " sprite_frames set")
		if sp == null or sp.sprite_frames == null:
			continue
		for anim_name in EXPECTED[CODES[i]]:
			_check(sp.sprite_frames.has_animation(anim_name),
				"%s has animation %s" % [CODES[i], anim_name])
		var tex_path := ""
		var tex := sp.sprite_frames.get_frame_texture(MOVE_ANIM[i], 0)
		if tex is AtlasTexture:
			tex_path = (tex as AtlasTexture).atlas.resource_path
		_check(tex_path.begins_with("res://assets/sprites/enemies_new/"),
			CODES[i] + " texture from enemies_new: " + tex_path)
	_play_all(MOVE_ANIM)
	await get_tree().create_timer(0.35).timeout
	await _shot("enemies_new_move.png")
	_play_all(ATTACK_ANIM)
	await get_tree().create_timer(0.35).timeout
	await _shot("enemies_new_attack.png")
	if failures.is_empty():
		print("ENEMY_SPRITE_VERIFY PASS")
	else:
		print("ENEMY_SPRITE_VERIFY FAIL ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)
