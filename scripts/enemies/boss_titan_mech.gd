extends EnemyBase
class_name BossTitanMech
## 关底巨型赛博机甲 Boss —— 「TITAN-09 霓虹粉碎者」
## 融合《合金弹头》部件独立破坏 ×《超合金冲击》P2红光狂暴核心体势打断机制!
## - 左肩6联导弹巢 (340 HP)：独立受击，击毁后永久废除红圈导弹轰炸并重创Boss与体势!
## - 右臂热熔激光炮 (360 HP)：独立受击，击毁后永久废除横扫高热激光!
## - P2狂暴阶段 (半血以下)：蓄力全屏高危湮灭炮4.5秒，集中火力打崩体势条可触发 4 秒瘫痪必暴击处决!

signal boss_defeated

const TITAN_FRAMES_PATH := "res://assets/sprites/enemies_forge/titan_forge/godot/titan_forge.tres"
const TEX_POD := preload("res://assets/sprites/boss/titan_pod.png")
const TEX_CANNON := preload("res://assets/sprites/boss/titan_cannon.png")

enum BossPhase { IDLE_COOL, MISSILE_SALVO, LASER_CHARGE, LASER_SWEEP, P2_DOOM_CHARGE }

var phase: BossPhase = BossPhase.IDLE_COOL
var phase_timer: float = 1.4
var is_phase2_berserk: bool = false
var _cycle_idx: int = 0
var _anim_t: float = 0.0

var pod_part: BossWeaponPart = null
var cannon_part: BossWeaponPart = null
var pod_alive: bool = true
var cannon_alive: bool = true

var _laser_angle: float = 0.0
var _doom_max_time: float = 4.5

func _ready() -> void:
	super._ready()
	max_hp = 1750
	hp = max_hp
	is_elite = true
	is_boss = true
	uses_gravity = true
	has_stance_bar = true
	max_stance = 260.0
	stance = max_stance
	facing = -1.0

	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(138.0, 256.0)
	col.shape = rect
	col.position = Vector2(0.0, -128.0)
	add_child(col)

	var body_anim := AnimatedSprite2D.new()
	body_anim.centered = false
	body_anim.offset = Vector2(-150.0, -286.0)
	body_anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tsf := load(TITAN_FRAMES_PATH) as SpriteFrames
	if tsf != null:
		body_anim.sprite_frames = tsf
		body_anim.play(&"idle")
	add_child(body_anim)
	sprite_node = body_anim

	# 挂载两个可独立锁定的重制版16-bit像素武装破坏部件!
	pod_part = BossWeaponPart.new()
	pod_part.setup("左肩导弹巢", TEX_POD, 340, Vector2(52.0, -226.0))
	pod_part.part_destroyed.connect(_on_pod_destroyed)
	add_child(pod_part)

	cannon_part = BossWeaponPart.new()
	cannon_part.setup("右臂激光炮", TEX_CANNON, 360, Vector2(-92.0, -146.0))
	cannon_part.part_destroyed.connect(_on_cannon_destroyed)
	add_child(cannon_part)

	_emit_boss_hud(true)

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if hp > 0:
		_emit_boss_hud(true)
	# 如果在蓄力全屏湮灭炮期间被玩家打崩体势条 -> 立即打断秒杀蓄力并延长瘫痪窗口至 4.0 秒!
	if phase == BossPhase.P2_DOOM_CHARGE and stance_broken_timer > 0.0:
		phase = BossPhase.IDLE_COOL
		phase_timer = 1.2
		stance_broken_timer = 4.0
		stun_timer = 4.0
		VfxManager.spawn_sparks(global_position + Vector2(0, -185), VfxManager.COLOR_TECH_CYAN, 36, 1.6, true)

func _ai_tick(delta: float) -> void:
	_anim_t += delta
	if not is_on_floor():
		velocity.y = minf(velocity.y + 1400.0 * delta, 900.0)

	# 检测进入半血 P2 狂暴阶段
	if not is_phase2_berserk and hp <= int(max_hp * 0.52):
		_enter_phase2_berserk()

	sprite_node.position.y = sin(_anim_t * (6.0 if is_phase2_berserk else 3.2)) * 4.0
	if is_phase2_berserk and flash_timer <= 0.0 and stance_broken_timer <= 0.0:
		sprite_node.modulate = Color(1.35, 0.72, 0.92, 1.0)

	match phase:
		BossPhase.IDLE_COOL:
			# 缓慢调整站位压迫玩家
			if is_instance_valid(target_player):
				var target_x := clampf(target_player.global_position.x + 420.0, 5450.0, 6240.0)
				velocity.x = move_toward(velocity.x, signf(target_x - global_position.x) * (115.0 if is_phase2_berserk else 75.0), 600.0 * delta)
			phase_timer -= delta
			if phase_timer <= 0.0:
				_pick_next_attack()

		BossPhase.MISSILE_SALVO:
			velocity.x = 0.0
			phase_timer -= delta
			if phase_timer <= 0.0:
				_fire_carpet_missiles()
				phase = BossPhase.IDLE_COOL
				phase_timer = 1.1 if is_phase2_berserk else 1.6

		BossPhase.LASER_CHARGE:
			velocity.x = 0.0
			phase_timer -= delta
			if phase_timer <= 0.0:
				phase = BossPhase.LASER_SWEEP
				phase_timer = 1.05
				_laser_angle = -0.28
				AudioSynth.play_sfx("ult_boom", 1.1, 1.2, -2.0)
				GameManager.request_shake(9.0, 0.25)

		BossPhase.LASER_SWEEP:
			phase_timer -= delta
			_laser_angle = lerpf(0.22, -0.32, phase_timer / 1.05)
			if fmod(phase_timer, 0.08) < delta:
				var beam_orig := global_position + Vector2(-165.0, -185.0)
				var beam_dir := Vector2(-1.0, 0.0).rotated(_laser_angle)
				VfxManager.spawn_pixelfx("ult_ryan_beam", beam_orig + beam_dir * 380.0, 2.8, false, beam_dir.angle(), Color(1.3, 1.35, 1.5, 0.95), 43, 0.10)
			_check_laser_beam_hit()
			if phase_timer <= 0.0:
				phase = BossPhase.IDLE_COOL
				phase_timer = 1.2 if is_phase2_berserk else 1.7

		BossPhase.P2_DOOM_CHARGE:
			velocity.x = 0.0
			phase_timer -= delta
			if fmod(phase_timer, 0.25) < delta:
				GameManager.request_shake(4.5, 0.08)
			if phase_timer <= 0.0:
				_unleash_doom_shockwave()
				phase = BossPhase.IDLE_COOL
				phase_timer = 1.6

func _enter_phase2_berserk() -> void:
	is_phase2_berserk = true
	AudioSynth.set_boss_bgm(true, 1.10)
	AudioSynth.play_sfx("ult_trigger", 0.85, 0.95, 0.0)
	GameManager.request_shake(18.0, 0.45)
	VfxManager.spawn_sparks(global_position + Vector2(0, -180), VfxManager.COLOR_NEON_PINK, 36, 1.6)
	# 立即开启一次 P2 核心过载高危蓄力，引导玩家体验打断体势!
	stance = minf(stance, 155.0)
	phase = BossPhase.P2_DOOM_CHARGE
	phase_timer = _doom_max_time

func _pick_next_attack() -> void:
	_cycle_idx += 1
	if is_phase2_berserk and (_cycle_idx % 3 == 0):
		stance = minf(max_stance, 150.0)
		phase = BossPhase.P2_DOOM_CHARGE
		phase_timer = _doom_max_time
		AudioSynth.play_sfx("ult_trigger", 1.1, 1.2, -3.0)
		return

	if pod_alive and (_cycle_idx % 2 == 1 or not cannon_alive):
		phase = BossPhase.MISSILE_SALVO
		phase_timer = 0.55
		AudioSynth.play_sfx("ui_hover", 0.75, 0.85, -3.0)
	elif cannon_alive:
		phase = BossPhase.LASER_CHARGE
		phase_timer = 0.78
		AudioSynth.play_sfx("dash", 0.7, 0.8, -3.0)
	else:
		# 双部件均已被玩家拆毁! 机甲只能发射应急核心散弹或进入蓄力暴露核心
		_fire_core_emergency_burst()
		phase = BossPhase.IDLE_COOL
		phase_timer = 1.35

func _fire_carpet_missiles() -> void:
	if not is_instance_valid(target_player):
		return
	var canvas := VfxManager.get_canvas()
	if canvas == null:
		return
	var count := 6 if is_phase2_berserk else 4
	var base_x := target_player.global_position.x
	for i in range(count):
		var strike := BossArtilleryStrike.new()
		var tx := clampf(base_x + float(i - count / 2) * 145.0 + randf_range(-30, 30), 5180.0, 6320.0)
		strike.global_position = Vector2(tx, 620.0)
		strike.player_ref = target_player
		canvas.add_child(strike)
	AudioSynth.play_sfx("rifle_shot", 0.65, 0.78, -2.0)

func _fire_core_emergency_burst() -> void:
	var canvas := VfxManager.get_canvas()
	if canvas == null or not is_instance_valid(target_player):
		return
	AudioSynth.play_sfx("emp_blast", 0.85, 0.95, -2.0)
	for i in range(3):
		var strike := BossArtilleryStrike.new()
		strike.global_position = Vector2(clampf(target_player.global_position.x + float(i - 1) * 160.0, 5180.0, 6320.0), 620.0)
		strike.player_ref = target_player
		canvas.add_child(strike)

func _check_laser_beam_hit() -> void:
	if not is_instance_valid(target_player):
		return
	var origin := global_position + Vector2(-156.0, -146.0)
	var dir := Vector2(-1.0, 0.0).rotated(_laser_angle)
	var to_p := (target_player.global_position + Vector2(0, -46.0)) - origin
	var proj := to_p.dot(dir)
	if proj > 0.0 and proj < 1150.0:
		var perp := absf(to_p.cross(dir))
		if perp < 32.0:
			target_player.take_damage(26.0, Vector2(-360.0, -180.0))

func _unleash_doom_shockwave() -> void:
	AudioSynth.play_sfx("ult_boom", 0.82, 0.90, 1.0)
	GameManager.request_shake(24.0, 0.45)
	VfxManager.spawn_pixelfx("skill_emp_dome", global_position + Vector2(0, -90), 3.6)
	VfxManager.spawn_pixelfx("emp_nova", global_position + Vector2(0, -140), 3.6)
	VfxManager.spawn_pixelfx("skill_ground_slam", global_position, 3.2)
	for x_off in [-280.0, -520.0, -760.0]:
		VfxManager.spawn_pixelfx("ult_lightning", Vector2(global_position.x + x_off, 620.0), 2.15)
	VfxManager.spawn_sparks(global_position + Vector2(0, -120), VfxManager.COLOR_NEON_PINK, 36, 1.8)
	# 地面毁灭冲击波 (跳上高台或无敌闪避可躲!)
	if is_instance_valid(target_player) and target_player.global_position.y > 495.0:
		target_player.take_damage(42.0, Vector2(-520.0, -320.0))

func _on_pod_destroyed() -> void:
	pod_alive = false
	VfxManager.spawn_pixelfx("barrel_boom", global_position + Vector2(56, -240), 2.5)
	VfxManager.spawn_sparks(global_position + Vector2(56, -295), Color(1.0, 0.45, 0.15), 26, 1.5, true)
	AudioSynth.play_sfx("explode", 0.78, 0.88, 0.0)
	GameManager.request_shake(16.0, 0.30)
	take_damage(220, Vector2.ZERO, true, 0.2, 135.0, true, global_position.x)

func _on_cannon_destroyed() -> void:
	cannon_alive = false
	if phase == BossPhase.LASER_CHARGE or phase == BossPhase.LASER_SWEEP:
		phase = BossPhase.IDLE_COOL
		phase_timer = 1.0
	VfxManager.spawn_pixelfx("plasma_boom", global_position + Vector2(-108, -185), 2.8)
	VfxManager.spawn_sparks(global_position + Vector2(-108, -185), VfxManager.COLOR_TECH_CYAN, 26, 1.5, true)
	AudioSynth.play_sfx("explode", 0.78, 0.88, 0.0)
	GameManager.request_shake(16.0, 0.30)
	take_damage(240, Vector2.ZERO, true, 0.2, 135.0, true, global_position.x)

func _on_boss_defeated() -> void:
	remove_from_group("enemies")
	collision_layer = 0
	if is_instance_valid(pod_part):
		pod_part.queue_free()
	if is_instance_valid(cannon_part):
		cannon_part.queue_free()
	_emit_boss_hud(false)
	GameManager.register_kill(true)
	GameManager.award_run_chips(60)
	VfxManager.spawn_pixelfx("barrel_boom", global_position, 3.8)
	VfxManager.spawn_pixelfx("plasma_boom", global_position + Vector2(-45, -190), 3.6)
	VfxManager.spawn_pixelfx("neon_custom", global_position + Vector2(30, -160), 3.4)
	for i in range(4):
		VfxManager.spawn_sparks(global_position + Vector2(randf_range(-110, 110), randf_range(-300, -60)), VfxManager.COLOR_NEON_PINK, 26, 1.6, true)
	AudioSynth.play_sfx("ult_boom", 0.75, 0.85, 1.0)
	GameManager.request_shake(26.0, 0.65)
	boss_defeated.emit()
	queue_free()

func _emit_boss_hud(vis: bool) -> void:
	var bname := "TITAN-09 霓虹粉碎者 [P2 过载狂暴]" if is_phase2_berserk else "TITAN-09 霓虹粉碎者 // 重装机甲统帅"
	GameManager.boss_status_updated.emit(vis, bname, maxi(0, hp), max_hp, stance, max_stance, stance_broken_timer > 0.0)

func _draw() -> void:
	if hp <= 0:
		return
	var font := ThemeDB.fallback_font
	if stance_broken_timer > 0.0:
		draw_string(font, Vector2(-110, -372), "★★ CORE SHATTERED! 核心瘫痪必暴击 ★★", HORIZONTAL_ALIGNMENT_CENTER, 220, 16, Color(1.0, 0.92, 0.22))

	if phase == BossPhase.LASER_CHARGE:
		var orig := Vector2(-156.0, -146.0)
		draw_line(orig, orig + Vector2(-1100.0, 0.0), Color(1.0, 0.16, 0.54, 0.65), 3.0)
		draw_string(font, Vector2(-110, -310), "⚠ 高热激光蓄力！跃上跳台规避！", HORIZONTAL_ALIGNMENT_CENTER, 220, 15, Color(0.0, 0.96, 1.0))
	elif phase == BossPhase.LASER_SWEEP:
		var orig := Vector2(-156.0, -146.0)
		var end_pt := orig + Vector2(-1150.0, 0.0).rotated(_laser_angle)
		draw_line(orig, end_pt, Color(1.0, 0.15, 0.55, 0.55), 36.0)
		draw_line(orig, end_pt, Color(0.0, 0.96, 1.0, 0.95), 18.0)
		draw_line(orig, end_pt, Color.WHITE, 7.0)
	elif phase == BossPhase.P2_DOOM_CHARGE:
		var r := 42.0 + (1.0 - phase_timer / _doom_max_time) * 68.0
		draw_circle(Vector2(0, -165), r, Color(1.0, 0.12, 0.48, 0.38))
		draw_arc(Vector2(0, -165), r, 0.0, TAU, 36, Color(1.0, 0.9, 0.25, 0.95), 4.0)
		draw_string(font, Vector2(-150, -314), "⚠ 湮灭炮充能 %.1fs！速打崩体势条打断！" % phase_timer, HORIZONTAL_ALIGNMENT_CENTER, 300, 16, Color(1.0, 0.3, 0.35))


# =========================================================================
# 机甲可独立锁定击毁的武装子部件
# =========================================================================
class BossWeaponPart extends Area2D:
	signal part_destroyed

	var part_name: String = ""
	var max_hp: int = 350
	var hp: int = 350
	var _sp: Sprite2D
	var _flash: float = 0.0

	func setup(pname: String, tex: Texture2D, max_h: int, local_pos: Vector2) -> void:
		part_name = pname
		max_hp = max_h
		hp = max_h
		position = local_pos

		collision_layer = 2
		collision_mask = 0
		add_to_group("enemies")

		var cs := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(108, 92)
		cs.shape = r
		add_child(cs)

		_sp = Sprite2D.new()
		_sp.texture = tex
		_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_sp)

	func _process(delta: float) -> void:
		if _flash > 0.0:
			_flash -= delta
			_sp.modulate = Color(4.0, 4.0, 4.0, 1.0) if _flash > 0.0 else Color.WHITE
		queue_redraw()

	func take_damage(amount: int, _k: Vector2 = Vector2.ZERO, is_crit: bool = false, _s: float = 0.0, _sd: float = 0.0, _b: bool = false, _sx: float = 0.0) -> void:
		if hp <= 0:
			return
		hp -= amount
		_flash = 0.065
		GameManager.register_hit(1)
		VfxManager.spawn_damage_number(global_position + Vector2(0, -45), amount, is_crit, Color(0.0, 0.95, 1.0))
		if hp <= 0:
			collision_layer = 0
			remove_from_group("enemies")
			part_destroyed.emit()
			queue_free()

	func _draw() -> void:
		var ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
		draw_rect(Rect2(-46, -64, 92, 7), Color(0.05, 0.02, 0.12, 0.9))
		draw_rect(Rect2(-45, -63, 90 * ratio, 5), Color(1.0, 0.65, 0.18))
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(-54, -70), part_name, HORIZONTAL_ALIGNMENT_CENTER, 108, 11, Color(1.0, 0.9, 0.5))


# =========================================================================
# 左肩导弹巢红圈预警落弹
# =========================================================================
class BossArtilleryStrike extends Node2D:
	var player_ref: PlayerController = null
	var _timer: float = 0.85
	var _rocket_vis: Node2D = null

	func _ready() -> void:
		z_index = 22
		VfxManager.attach_looping_pixelfx(self, "ult_lock_ring", 1.15, Color(1.4, 0.85, 1.25, 0.9), Vector2(0, -4))
		_rocket_vis = VfxManager.attach_looping_pixelfx(self, "proj_rocket", 1.2, Color(1.35, 1.15, 1.25, 1.0), Vector2(0, -540))
		if _rocket_vis != null:
			_rocket_vis.rotation = PI * 0.5

	func _process(delta: float) -> void:
		_timer -= delta
		if _timer <= 0.0:
			VfxManager.spawn_pixelfx("plasma_boom", global_position + Vector2(0, -35), 2.2)
			VfxManager.spawn_pixelfx("skill_ground_slam", global_position, 1.65)
			VfxManager.spawn_sparks(global_position + Vector2(0, -24), VfxManager.COLOR_NEON_PINK, 16, 1.25)
			AudioSynth.play_sfx("explode", 1.05, 1.2, -6.0)
			if is_instance_valid(player_ref) and global_position.distance_to(player_ref.global_position) < 78.0:
				player_ref.take_damage(20.0, Vector2(-240.0, -220.0))
			queue_free()
			return
		var p := 1.0 - (_timer / 0.85)
		if _rocket_vis != null:
			_rocket_vis.position = Vector2(0.0, lerpf(-540.0, -18.0, p))
