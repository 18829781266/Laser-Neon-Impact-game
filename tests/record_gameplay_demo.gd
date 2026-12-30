extends Node2D
## 自动化录制 18.7 秒（560 帧 @ 30 FPS）TapTap 商店实机录屏（1280×720 横屏，直接进入 S03 核心战斗）
## - 0~5.3s：星野 HOSHINO 远程压制、追踪导弹、母舰黄球弹幕、跳跃、EMP 雷
## - 5.4~12.2s：热切换雷恩 RYAN 巨剑三连斩、裂地斩熔岩食人鱼爆发、冲刺追击
## - 12.3~18.7s：终极奥义深渊巨鲸吞噬与收尾战斗

const TOTAL_FRAMES := 560

var _stage: Node2D = null
var _hud: GameHud = null
var _player: PlayerController = null
var _frame: int = 0
var _chips_ready: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SaveManager.save_path = SaveManager.TEST_SAVE_PATH
	SaveManager.reset_run_chips()
	GameManager.force_mobile_touch = true
	GameManager.selected_char = "hoshino"
	GameManager.current_stage_id = "S03"
	GameManager.boss_direct_mode = false

	var scn := load("res://scenes/demo_stage.tscn") as PackedScene
	_stage = scn.instantiate() as Node2D
	add_child(_stage)

func _resolve_refs() -> void:
	if _hud == null and is_instance_valid(_stage):
		_hud = _stage.get_node_or_null("GameHud") as GameHud
		if _hud == null:
			_hud = get_tree().get_first_node_in_group("hud") as GameHud
	if _player == null and is_instance_valid(_stage):
		_player = _stage.get("player") as PlayerController
		if _player == null:
			_player = _stage.find_child("Player*", true, false) as PlayerController

func _process(_delta: float) -> void:
	_frame += 1
	_resolve_refs()

	# 自动关掉可能弹出的芯片选择框，防止录屏卡在弹窗
	if is_instance_valid(_stage):
		var modal: Variant = _stage.get("chip_modal")
		if modal is Control and (modal as Control).visible:
			if modal.has_method("_on_card_chosen"):
				modal.call("_on_card_chosen", 0)

	if is_instance_valid(_player):
		_player.hp = _player.max_hp
		if not _chips_ready and _frame >= 4:
			_chips_ready = true
			SaveManager.grant_run_chip("hoshino_micro_missiles")
			SaveManager.grant_run_chip("hoshino_mothership_swarm")
			SaveManager.grant_run_chip("ryan_crimson_wave")
			SaveManager.grant_run_chip("ryan_whirlwind_slash")
			_player.refresh_chip_bonuses()
			if _hud:
				_hud.refresh_active_chips()

	var tc: MobileTouchControls = _hud._touch_controls if _hud != null else null
	if tc != null:
		match _frame:
			1:
				tc.simulate_touch_action("move_right", true)
				tc.simulate_touch_action("attack", true)
			45:
				tc.simulate_touch_action("jump", true)
			51:
				tc.simulate_touch_action("jump", false)
			75:
				tc.simulate_touch_action("skill", true)
			81:
				tc.simulate_touch_action("skill", false)
			110:
				tc.simulate_touch_action("jump", true)
			116:
				tc.simulate_touch_action("jump", false)
			158:
				tc.simulate_touch_action("attack", false)
				tc.simulate_touch_action("move_right", false)
			162:
				tc.simulate_touch_action("switch_char", true)
			166:
				tc.simulate_touch_action("switch_char", false)
			170:
				tc.simulate_touch_action("move_right", true)
				tc.simulate_touch_action("attack", true)
			195:
				if is_instance_valid(_player):
					_player.skill_cooldown = 0.0
				tc.simulate_touch_action("skill", true)
			201:
				tc.simulate_touch_action("skill", false)
			295:
				tc.simulate_touch_action("move_right", false)
			305:
				if is_instance_valid(_player):
					_player.dash_cooldown = 0.0
				tc.simulate_touch_action("dash", true)
			311:
				tc.simulate_touch_action("dash", false)
			320:
				tc.simulate_touch_action("move_right", true)
			360:
				tc.simulate_touch_action("attack", false)
				tc.simulate_touch_action("move_right", false)
			368:
				if is_instance_valid(_player):
					_player.energy = _player.max_energy
				tc.simulate_touch_action("ultimate", true)
			374:
				tc.simulate_touch_action("ultimate", false)
			495:
				tc.simulate_touch_action("move_right", true)
				tc.simulate_touch_action("attack", true)
			556:
				tc.release_all()

	if _frame >= TOTAL_FRAMES:
		if tc != null:
			tc.release_all()
		GameManager.force_mobile_touch = false
		print("RECORD_GAMEPLAY_DEMO DONE frames=", _frame)
		get_tree().quit(0)
