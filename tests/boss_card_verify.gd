extends Node2D
## Boss 登场卡演出验证：8 张卡逐个播放并等待 card_finished（含暂停树时仍能播完）、
## 任意键跳过、未知 boss_id 回退返回 false；截一张演出图到 tests/boss_card_verify_output/。
## 运行：godot --path . --resolution 1280x720 res://tests/boss_card_verify.tscn

const IDS := ["B01", "B02", "B03", "B04", "B05", "B06", "B07", "B08"]

var failures: Array[String] = []
var _finished_count: int = 0

func _ready() -> void:
	SaveManager.save_path = SaveManager.TEST_SAVE_PATH # 隔离存档，不污染真实存档
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.11)
	bg.size = Vector2(1280, 720)
	bg.z_index = -10
	add_child(bg)
	_run()

func _check(cond: bool, label: String) -> void:
	if cond:
		print("OK ", label)
	else:
		failures.append(label)
		print("FAIL ", label)

func _shot(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://tests/boss_card_verify_output")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir + "/" + file_name)
	print("SHOT ", file_name, " ", img.get_size())

func _run() -> void:
	var layer := BossEntranceCard.new()
	layer.card_finished.connect(func() -> void: _finished_count += 1)
	add_child(layer)
	await get_tree().create_timer(0.2).timeout

	_check(not layer.play_card("B99", 1.0), "unknown boss_id returns false")

	for i in IDS.size():
		var id: String = IDS[i]
		_check(BossEntranceCard.has_card(id), id + " has_card")
		var before := _finished_count
		# 最后一张在暂停树下播放，模拟游戏内演出冻结战场
		if i == IDS.size() - 1:
			get_tree().paused = true
		_check(layer.play_card(id, 1.1), id + " play_card")
		if i == IDS.size() - 1:
			await get_tree().create_timer(0.65).timeout
			await _shot("boss_card_b08_ingame.png")
		var waited := 0.0
		while _finished_count == before and waited < 3.0:
			await get_tree().create_timer(0.1).timeout
			waited += 0.1
		_check(_finished_count == before + 1, id + " card_finished")
		get_tree().paused = false

	# 跳过：播 5 秒卡，0.6 秒后按任意键，应在 1.5 秒内结束
	var before_skip := _finished_count
	_check(layer.play_card("B01", 5.0), "skip play_card")
	await get_tree().create_timer(0.6).timeout
	var ev := InputEventKey.new()
	ev.keycode = KEY_SPACE
	ev.pressed = true
	Input.parse_input_event(ev)
	var waited_skip := 0.0
	while _finished_count == before_skip and waited_skip < 1.5:
		await get_tree().create_timer(0.1).timeout
		waited_skip += 0.1
	_check(_finished_count == before_skip + 1, "any-key skip finishes early")

	if failures.is_empty():
		print("BOSS_CARD_VERIFY PASS")
	else:
		print("BOSS_CARD_VERIFY FAIL ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)
