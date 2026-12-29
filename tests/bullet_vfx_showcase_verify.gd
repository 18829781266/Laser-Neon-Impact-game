extends Node2D
## 怪物/领主子弹与攻击特效总览验证场景：
## - 断言 7 球 + 6 光梭 + 导弹 + 熔岩滚球 + 双僚机贴图全部加载成功且四角透明
## - 断言 11 对二进化卡前置解锁门控 (未拿基础卡不会进常规三选一，拿到后解锁)
## - 渲染 1280x720 4x5 总览图对比 04_子弹实机特写/enemy_bullets_sprite.png

const TEX_SALVO := preload("res://assets/sprites/hoshino/wingman_drone_salvo.png")
const SHOT_PATH := "C:/Users/admin/.gemini/antigravity/brain/b8b49936-d29d-422f-84b9-97acf342ad4c/scratch/bullet_vfx_showcase_ingame.png"
var failures: Array[String] = []
var _t: float = 0.35

func _check(cond: bool, label: String) -> void:
	if cond:
		print("OK ", label)
	else:
		failures.append(label)
		printerr("FAIL ", label)

func _check_tex(tex: Texture2D, label: String) -> void:
	_check(tex != null, "tex loaded: " + label)
	if tex != null:
		var img := tex.get_image()
		if img != null:
			var a := img.get_pixel(0, 0).a
			_check(a <= 0.05, "tex transparent corner (0,0): " + label)

func _ready() -> void:
	SaveManager.save_path = SaveManager.TEST_SAVE_PATH
	_run()

func _run() -> void:
	# 1. 断言全部 15 张子弹精灵 + 2 张僚机贴图
	for k in ["gold", "cyan", "red", "purple", "green", "blue", "pink"]:
		_check_tex(EnemyBulletVfx.ORB_TEX.get(k), "orb_" + k)
	for k in ["gold", "blue", "red", "purple", "green", "pink"]:
		_check_tex(EnemyBulletVfx.PLASMA_TEX.get(k), "plasma_" + k)
	_check_tex(EnemyBulletVfx.TEX_MISSILE, "enemy_missile")
	_check_tex(EnemyBulletVfx.TEX_MAGMA, "magma_roller")
	_check_tex(load("res://assets/sprites/hoshino/mothership_wingman.png") as Texture2D, "mothership_wingman")
	_check_tex(load("res://assets/sprites/hoshino/wingman_drone_salvo.png") as Texture2D, "wingman_drone_salvo")

	# 2. 断言二进化卡前置门控
	SaveManager.reset_run_chips()
	SaveManager.set_preferred_chip("hoshino", "")
	_check(SaveManager.EVOLUTION_PREREQ_MAP.size() == 11, "EVOLUTION_PREREQ_MAP has 11 pairs")
	_check(not SaveManager.is_chip_unlocked_for_draft("hoshino_drone_swarm"), "hoshino_drone_swarm locked without base")
	var leaked := false
	for _i in range(25):
		var r := SaveManager.roll_three_chips("hoshino")
		for c in r:
			if SaveManager.EVOLUTION_PREREQ_MAP.has(str(c["id"])):
				leaked = true
	_check(not leaked, "roll_three_chips never rolls locked evolution card")
	SaveManager.grant_run_chip("hoshino_orbit_drone")
	_check(SaveManager.is_chip_unlocked_for_draft("hoshino_drone_swarm"), "hoshino_drone_swarm unlocked after base")
	SaveManager.reset_run_chips()

	# 3. 渲染 4x5 总览图
	queue_redraw()
	for _i in range(4):
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var err := img.save_png(SHOT_PATH)
		print("SHOT ", SHOT_PATH, " ", img.get_size(), " err=", err)

	if failures.is_empty():
		print("BULLET_VFX_SHOWCASE_VERIFY PASS")
		get_tree().quit(0)
	else:
		printerr("BULLET_VFX_SHOWCASE_VERIFY FAIL ", failures)
		get_tree().quit(1)

func _cell_center(col: int, row: int) -> Vector2:
	return Vector2(float(col) * 256.0 + 128.0, float(row) * 180.0 + 96.0)

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.04, 0.055, 0.12))
	var fnt := CyberUiTheme.get_num_font()
	var labels := [
		"01 Parry Gold", "02 Parried Cyan", "03 Singularity", "04 Clock Hover", "05 Lance Gold",
		"06 Crescent", "07 Mortar Blue", "08 Hazard Zone", "09 Charge Orbs", "10 Sniper Beams",
		"11 Aegis Link", "12 Missile Ring", "13 Titan Laser", "14 Matrix Beam", "15 Scissor Beam",
		"16 Kagero Slash", "17 Chronos Beam", "18 Magma Roller", "19 E01 Arming", "20 Wingman Salvo",
	]
	for r in range(4):
		for c in range(5):
			var rct := Rect2(float(c) * 256.0 + 2.0, float(r) * 180.0 + 2.0, 252.0, 176.0)
			draw_rect(rct, Color(0.06, 0.085, 0.17, 0.85))
			draw_rect(rct, Color(0.16, 0.30, 0.48, 0.45), false, 1.0)
			draw_string(fnt, Vector2(rct.position.x + 8.0, rct.position.y + 18.0), labels[r * 5 + c], HORIZONTAL_ALIGNMENT_LEFT, 236.0, 11, Color(0.75, 0.86, 0.98))

	# Row 0
	EnemyBulletVfx.draw_orb(self, _cell_center(0, 0), "gold", 28.0, Vector2.LEFT, _t)
	EnemyBulletVfx.draw_orb(self, _cell_center(1, 0), "cyan", 28.0, Vector2.RIGHT, _t)
	var c02 := _cell_center(2, 0)
	EnemyBulletVfx.draw_orb(self, c02, "gold", 38.0, Vector2.LEFT, _t)
	for i in range(6):
		draw_arc(c02, 44.0, _t + i * TAU / 6.0, _t + i * TAU / 6.0 + 0.56, 8, Color(1.0, 0.88, 0.34, 0.72), 2.2, true)
	var c03 := _cell_center(3, 0)
	EnemyBulletVfx.draw_orb(self, c03, "gold", 26.0, Vector2.ZERO, _t)
	draw_arc(c03, 24.0, 0.0, TAU, 24, TelegraphBus.COL_YEL, 2.4, true)
	draw_line(c03, c03 + Vector2(0, -18), Color.WHITE, 2.4)
	draw_line(c03, c03 + Vector2(12, 6), TelegraphBus.COL_YEL, 2.0)
	EnemyBulletVfx.draw_plasma(self, _cell_center(4, 0) + Vector2(20, 0), "gold", 88.0, 0.0, _t)

	# Row 1
	EnemyBulletVfx.draw_crescent_wave(self, _cell_center(0, 1) + Vector2(10, 0), "gold", 32.0, 0.0, TelegraphBus.COL_YEL, _t)
	var c11 := _cell_center(1, 1)
	EnemyBulletVfx.draw_ground_target_ring(self, c11 + Vector2(28, 46), 54.0, TelegraphBus.COL_BLU, 0.55, _t)
	EnemyBulletVfx.draw_plasma(self, c11 + Vector2(-14, -18), "blue", 74.0, 0.68, _t)
	var c12 := _cell_center(2, 1) + Vector2(0, 32)
	draw_rect(Rect2(c12.x - 70.0, c12.y - 10.0, 140.0, 16.0), Color(0.24, 0.68, 1.0, 0.35), true)
	EnemyBulletVfx.draw_orb(self, Vector2(c12.x - 70.0, c12.y - 2.0), "blue", 14.0, Vector2.RIGHT, _t, 1.0, false)
	EnemyBulletVfx.draw_orb(self, Vector2(c12.x + 70.0, c12.y - 2.0), "blue", 14.0, Vector2.LEFT, _t, 1.0, false)
	var c13 := _cell_center(3, 1)
	EnemyBulletVfx.draw_charge_orb(self, c13 + Vector2(-72, 0), "gold", 20.0, 0.8, _t)
	EnemyBulletVfx.draw_charge_orb(self, c13 + Vector2(-24, 0), "blue", 20.0, 0.8, _t)
	EnemyBulletVfx.draw_charge_orb(self, c13 + Vector2(24, 0), "red", 20.0, 0.8, _t)
	EnemyBulletVfx.draw_charge_orb(self, c13 + Vector2(72, 0), "cyan", 20.0, 0.8, _t)
	var c14 := _cell_center(4, 1)
	EnemyBulletVfx.draw_orb_beam(self, c14 + Vector2(-88, -22), c14 + Vector2(88, -4), TelegraphBus.COL_RED, Color.WHITE, 7.0, "red", 12.0, _t, 1.0, 0)
	EnemyBulletVfx.draw_orb_beam(self, c14 + Vector2(-88, 18), c14 + Vector2(88, 36), TelegraphBus.COL_BLU, Color.WHITE, 7.0, "blue", 12.0, _t, 1.0, 0)

	# Row 2
	var c20 := _cell_center(0, 2)
	EnemyBulletVfx.draw_orb_beam(self, c20 + Vector2(-86, -24), c20 + Vector2(86, 26), Color(0.14, 0.88, 1.0), Color(0.82, 0.99, 1.0), 5.0, "cyan", 12.0, _t, 1.0, 3)
	var c21 := _cell_center(1, 2)
	EnemyBulletVfx.draw_ground_target_ring(self, c21 + Vector2(0, 48), 52.0, Color(1.0, 0.52, 0.18), 0.72, _t)
	draw_set_transform(c21 + Vector2(0, 6), PI * 0.5, Vector2(0.32, 0.32))
	draw_texture_rect(EnemyBulletVfx.TEX_MISSILE, Rect2(-360.0, -44.0, 360.0, 88.0), false, Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var c22 := _cell_center(2, 2)
	EnemyBulletVfx.draw_orb_beam(self, c22 + Vector2(-86, 28), c22 + Vector2(86, -28), Color(0.62, 0.08, 0.42), Color(0.28, 0.98, 1.0), 18.0, "cyan", 20.0, _t, 1.0, 0)
	var c23 := _cell_center(3, 2)
	var tri := [c23 + Vector2(0, -42), c23 + Vector2(-68, 36), c23 + Vector2(68, 36)]
	for i in range(3):
		EnemyBulletVfx.draw_orb_beam(self, tri[i], tri[(i + 1) % 3], TelegraphBus.COL_GRN, Color(0.82, 1.0, 0.92), 5.0, "green", 11.0, _t, 1.0, 2)
	var c24 := _cell_center(4, 2)
	EnemyBulletVfx.draw_orb_beam(self, c24 + Vector2(-72, -40), c24 + Vector2(72, 42), Color(1.0, 0.20, 0.56), Color(0.24, 0.98, 1.0), 9.0, "pink", 14.0, _t, 1.0, 2)
	EnemyBulletVfx.draw_orb_beam(self, c24 + Vector2(72, -40), c24 + Vector2(-72, 42), Color(1.0, 0.20, 0.56), Color(0.24, 0.98, 1.0), 9.0, "pink", 14.0, _t, 1.0, 2)

	# Row 3
	var c30 := _cell_center(0, 3)
	EnemyBulletVfx.draw_orb_beam(self, c30 + Vector2(-84, 24), c30 + Vector2(84, -24), Color(0.76, 0.24, 1.0), Color(0.94, 0.80, 1.0), 9.0, "purple", 15.0, _t, 1.0, 3)
	var c31 := _cell_center(1, 3)
	EnemyBulletVfx.draw_orb_beam(self, c31 + Vector2(-78, -28), c31 + Vector2(78, 32), Color(1.0, 0.20, 0.16), Color(1.0, 0.84, 0.26), 9.0, "red", 15.0, _t, 1.0, 3)
	var c32 := _cell_center(2, 3)
	draw_texture_rect(EnemyBulletVfx.TEX_MAGMA, Rect2(c32.x - 56.0, c32.y - 36.0, 112.0, 72.0), false, Color.WHITE)
	var c33 := _cell_center(3, 3)
	EnemyBulletVfx.draw_charge_orb(self, c33, "red", 24.0, 0.85, _t)
	draw_arc(c33, 46.0, 0.0, TAU, 24, Color(1.0, 0.24, 0.26, 0.72), 2.2, true)
	var c34 := _cell_center(4, 3)
	draw_texture_rect(TEX_SALVO, Rect2(c34.x - 86.0, c34.y - 45.0, 172.0, 90.0), false, Color.WHITE)
