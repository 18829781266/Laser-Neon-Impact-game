extends CharacterBody2D
class_name PlayerController
## 《霓虹冲击：Neon Breaker》街机 Mini 比例双角色控制器 (sprite-gen + agent-sprite-forge 动作精修版)
## - 精致街机 Mini 体型 (~92-94px 高，紧凑灵巧，视野更开阔)
## - 星野开火严格水平枪口后坐力 (0° 水平线性后坐，绝不朝天翘枪口!)
## - 8 帧丝滑步态奔跑 (生物力学交叉步序 + 近/远腿交替 + sprite-gen 围巾/马尾物理摆动 + 无滑步高帧率驱动)

signal ultimate_requested(char_id: String, world_pos: Vector2, facing_dir: float)
signal player_died

const GRAVITY: float = 1450.0
# build_mini_heroes.py 统一锚点 anchor_px = [96, 160] (192x176 画布)
const FORGE_SPRITE_OFFSET := Vector2(-96.0, -160.0)
const RYAN_FRAMES_PATH := "res://assets/sprites/ryan_forge/godot/ryan_forge.tres"
const HOSHINO_FRAMES_PATH := "res://assets/sprites/hoshino_forge/godot/hoshino_forge.tres"

var char_id: String = "ryan"
var max_hp: float = 100.0
var hp: float = 100.0
var max_shield: float = 50.0
var shield: float = 50.0
var shield_regen_delay: float = 0.0

var max_energy: float = 100.0
var energy: float = 50.0

var max_ammo: int = 30
var ammo: int = 30
var reload_timer: float = 0.0

var overdrive_mode: String = ""
var overdrive_charges: int = 0
var overdrive_max_charges: int = 1

var conveyor_speed_x: float = 0.0
var ult_buff_timer: float = 0.0

var facing: float = 1.0
var anim_time: float = 0.0
var _run_phase: float = 0.0
var _was_running: bool = false
var _gun_anim_timer: float = 0.0
var _gun_anim_duration: float = 0.12
var _leech_vfx_cd: float = 0.0

var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var jumps_left: int = 2

var is_dashing: bool = false
var dash_timer: float = 0.0
var dash_cooldown: float = 0.0
var dash_ghost_accum: float = 0.0
var invuln_timer: float = 0.0

var skill_cooldown: float = 0.0
var skill_max_cd: float = 4.5
var rising_dragon_timer: float = 0.0
var backflip_spin_timer: float = 0.0
var siege_cannon_timer: float = 0.0
var siege_recoil_jitter: float = 0.0
var abyss_ult_timer: float = 0.0

var melee_state: int = 0
var melee_timer: float = 0.0
var _melee_phase_total: float = 0.15
var combo_step: int = 0
var combo_reset_timer: float = 0.0
var is_super_armor: bool = false

var fire_cooldown: float = 0.0
var recoil_offset: float = 0.0
var hurt_flash_timer: float = 0.0

var visual_root: Node2D
var anim_sprite: AnimatedSprite2D
var muzzle_anchor: Marker2D
var _arc_aura_node: Node2D = null

var _sprite_frames_bank: Dictionary = {}

func _ready() -> void:
	collision_layer = 1
	collision_mask = 8
	_load_forge_sprite_frames()
	_build_forge_sprite_rig()
	energy = clampf(45.0 + SaveManager.get_bonus_start_energy(), 0.0, max_energy)
	apply_character(GameManager.selected_char, true)
	GameManager.enemy_killed.connect(_on_enemy_killed)

func _load_forge_sprite_frames() -> void:
	var ryan_sf := load(RYAN_FRAMES_PATH) as SpriteFrames
	var hoshino_sf := load(HOSHINO_FRAMES_PATH) as SpriteFrames
	if ryan_sf != null:
		_sprite_frames_bank["ryan"] = ryan_sf
	if hoshino_sf != null:
		_sprite_frames_bank["hoshino"] = hoshino_sf
	print("PlayerController: loaded mini SpriteFrames ryan=%s hoshino=%s" % [str(ryan_sf != null), str(hoshino_sf != null)])

func _build_forge_sprite_rig() -> void:
	var col := CollisionShape2D.new()
	var cap := CapsuleShape2D.new()
	cap.radius = 14.0
	cap.height = 88.0
	col.shape = cap
	col.position = Vector2(0.0, -44.0)
	add_child(col)

	_arc_aura_node = ArcOverloadAuraNode.new()
	_arc_aura_node.host_player = self
	add_child(_arc_aura_node)

	visual_root = Node2D.new()
	visual_root.name = "VisualRoot"
	add_child(visual_root)

	anim_sprite = AnimatedSprite2D.new()
	anim_sprite.name = "ForgeAnimatedSprite"
	anim_sprite.centered = false
	anim_sprite.offset = FORGE_SPRITE_OFFSET
	anim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visual_root.add_child(anim_sprite)

	muzzle_anchor = Marker2D.new()
	muzzle_anchor.name = "MuzzleAnchor"
	muzzle_anchor.position = Vector2(48.0, -65.5)
	visual_root.add_child(muzzle_anchor)

func apply_character(new_char_id: String, reset_vitals: bool = false) -> void:
	var hp_pct: float = hp / maxf(1.0, max_hp)
	var sh_pct: float = shield / maxf(1.0, max_shield)

	char_id = new_char_id
	GameManager.selected_char = char_id
	melee_state = 0
	is_super_armor = false
	recoil_offset = 0.0
	_gun_anim_timer = 0.0
	skill_max_cd = 4.5 if char_id == "ryan" else 5.0

	if _sprite_frames_bank.has(char_id):
		anim_sprite.sprite_frames = _sprite_frames_bank[char_id] as SpriteFrames
		anim_sprite.play(&"idle")

	var bonus_hp := SaveManager.get_bonus_hp()
	var bonus_sh := SaveManager.get_bonus_shield()

	if char_id == "ryan":
		max_hp = 140.0 + bonus_hp
		max_shield = 60.0 + bonus_sh
	else:
		muzzle_anchor.position = Vector2(48.0, -65.5)
		max_hp = 105.0 + bonus_hp
		max_shield = 50.0 + bonus_sh

	max_ammo = 42 if SaveManager.has_chip("prism_split") else 30

	if reset_vitals:
		hp = max_hp
		shield = max_shield
		ammo = max_ammo
	else:
		hp = clampf(max_hp * hp_pct, 1.0, max_hp)
		shield = clampf(max_shield * sh_pct, 0.0, max_shield)
		ammo = mini(ammo, max_ammo)

	GameManager.character_switched.emit(char_id)
	GameManager.hp_changed.emit(hp, max_hp, shield, max_shield)
	GameManager.energy_changed.emit(energy, max_energy)
	GameManager.overdrive_changed.emit(overdrive_mode, overdrive_charges, overdrive_max_charges)

func refresh_chip_bonuses() -> void:
	max_ammo = 42 if SaveManager.has_chip("prism_split") else 30
	ammo = max_ammo
	if SaveManager.has_chip("ult_dynamo") and siege_cannon_timer <= 0.0 and abyss_ult_timer <= 0.0:
		add_energy(35.0)
	if SaveManager.has_chip("nano_munitions") and overdrive_charges <= 0:
		grant_overdrive("E", 24)

func grant_overdrive(mode: String, base_charges: int) -> void:
	var mult: float = 1.6 if SaveManager.has_chip("nano_munitions") else 1.0
	overdrive_mode = mode
	overdrive_max_charges = int(roundf(float(base_charges) * mult))
	overdrive_charges = overdrive_max_charges
	AudioSynth.play_sfx("powerup", 0.98, 1.06, -2.0)
	VfxManager.spawn_pixelfx("cyber_warp", global_position, 1.85)
	GameManager.overdrive_changed.emit(overdrive_mode, overdrive_charges, overdrive_max_charges)

func _consume_overdrive(cost: int) -> void:
	if overdrive_charges <= 0:
		return
	overdrive_charges = maxi(0, overdrive_charges - cost)
	if overdrive_charges == 0:
		overdrive_mode = ""
	GameManager.overdrive_changed.emit(overdrive_mode, overdrive_charges, overdrive_max_charges)

func apply_leech_heal(amount: float) -> void:
	if hp < max_hp:
		hp = minf(max_hp, hp + amount)
	else:
		shield = minf(max_shield, shield + amount)
	if _leech_vfx_cd <= 0.0:
		_leech_vfx_cd = 0.22
		VfxManager.spawn_pixelfx("fx_leech_heal", global_position, 1.65)
	GameManager.hp_changed.emit(hp, max_hp, shield, max_shield)

func start_siege_cannon_stance(duration: float = 9.0) -> void:
	siege_cannon_timer = duration
	siege_recoil_jitter = 0.0
	invuln_timer = maxf(invuln_timer, duration + 0.35)
	is_dashing = false
	melee_state = 0
	velocity.x = 0.0

func start_abyss_summon_stance(duration: float = 4.35) -> void:
	abyss_ult_timer = maxf(abyss_ult_timer, duration)
	invuln_timer = maxf(invuln_timer, 2.4)
	is_super_armor = true
	melee_state = 2
	combo_step = 3
	melee_timer = 0.48
	_melee_phase_total = 0.48
	velocity.x = 0.0

func _physics_process(delta: float) -> void:
	anim_time += delta
	_update_timers(delta)

	# 星野架设超重型远古粒子炮期间：全程霸体无敌驻定操炮，禁止移动/切人/普攻
	if siege_cannon_timer > 0.0:
		siege_cannon_timer -= delta
		velocity.x = 0.0
		if not is_on_floor():
			velocity.y = minf(velocity.y + GRAVITY * delta, 960.0)
		else:
			velocity.y = 0.0
		move_and_slide()
		_update_forge_sprite_animation(delta)
		_update_visual_shaders_and_tint(delta)
		return

	if Input.is_action_just_pressed("switch_char") and not is_dashing:
		VfxManager.spawn_afterimage(_get_rig_sprites(), Color(0.0, 0.95, 1.0, 0.72))
		var next_id := "hoshino" if char_id == "ryan" else "ryan"
		apply_character(next_id, false)
		AudioSynth.play_sfx("dash", 1.1, 1.25, -4.0)
		VfxManager.spawn_pixelfx("cyber_warp", global_position, 1.95)
		VfxManager.spawn_sparks(global_position + Vector2(0, -48), VfxManager.COLOR_TECH_CYAN, 10, 1.0)

	if Input.is_action_just_pressed("ultimate") and energy >= max_energy:
		energy = 0.0
		GameManager.is_ult_active = true
		if char_id == "ryan":
			abyss_ult_timer = 5.0
		if SaveManager.has_chip("ult_dynamo"):
			ult_buff_timer = 6.5
		GameManager.energy_changed.emit(energy, max_energy)
		invuln_timer = 1.8
		ultimate_requested.emit(char_id, global_position, facing)
		return

	if Input.is_action_just_pressed("skill") and skill_cooldown <= 0.0 and not is_dashing:
		_activate_signature_skill()

	if Input.is_action_just_pressed("dash") and dash_cooldown <= 0.0 and not is_dashing:
		_start_dash()

	if is_dashing:
		_process_dash(delta)
	elif rising_dragon_timer > 0.0:
		rising_dragon_timer -= delta
		velocity.y += GRAVITY * 0.65 * delta
		if fmod(rising_dragon_timer, 0.04) < delta:
			VfxManager.spawn_afterimage(_get_rig_sprites(), Color(1.0, 0.25, 0.72, 0.65))
		if rising_dragon_timer <= 0.0:
			is_super_armor = false
	else:
		_process_movement(delta)
		_process_combat(delta)

	var saved_vx := velocity.x
	if is_on_floor() and absf(conveyor_speed_x) > 1.0 and not is_dashing:
		velocity.x += conveyor_speed_x
	move_and_slide()
	if is_on_floor() and absf(conveyor_speed_x) > 1.0 and not is_dashing:
		velocity.x = saved_vx
	conveyor_speed_x = 0.0

	_update_forge_sprite_animation(delta)
	_update_visual_shaders_and_tint(delta)

func _update_timers(delta: float) -> void:
	if dash_cooldown > 0.0:
		dash_cooldown -= delta
	if skill_cooldown > 0.0:
		skill_cooldown -= delta
	if backflip_spin_timer > 0.0:
		backflip_spin_timer -= delta
	if abyss_ult_timer > 0.0:
		abyss_ult_timer -= delta
	if _gun_anim_timer > 0.0:
		_gun_anim_timer -= delta
	if _leech_vfx_cd > 0.0:
		_leech_vfx_cd -= delta
	if ult_buff_timer > 0.0:
		ult_buff_timer -= delta
	if invuln_timer > 0.0:
		invuln_timer -= delta
	if fire_cooldown > 0.0:
		fire_cooldown -= delta
	if combo_reset_timer > 0.0:
		combo_reset_timer -= delta
		if combo_reset_timer <= 0.0:
			combo_step = 0
	if reload_timer > 0.0:
		reload_timer -= delta
		if reload_timer <= 0.0:
			ammo = max_ammo
	if shield_regen_delay > 0.0:
		shield_regen_delay -= delta
	elif shield < max_shield and hp > 0.0:
		shield = minf(max_shield, shield + 10.0 * delta)
		GameManager.hp_changed.emit(hp, max_hp, shield, max_shield)

func _get_total_dmg_mult() -> float:
	var m := SaveManager.get_damage_multiplier()
	if ult_buff_timer > 0.0:
		m *= 1.30
	return m

func _roll_crit(base_chance: float) -> bool:
	return randf() < (base_chance + SaveManager.get_bonus_crit_rate())

func _activate_signature_skill() -> void:
	skill_cooldown = skill_max_cd
	melee_state = 0
	var canvas := VfxManager.get_canvas()

	if char_id == "ryan":
		is_super_armor = true
		rising_dragon_timer = 0.30
		velocity = Vector2(facing * 420.0, -565.0)
		AudioSynth.play_sfx("sword_swing", 0.80, 0.92, -1.0)
		AudioSynth.play_sfx("emp_blast", 1.15, 1.28, -4.0)

		var slash := PlasmaSlashVfx.new()
		slash.facing = facing
		slash.combo_stage = 2
		slash.radius = 155.0
		slash.global_position = global_position + Vector2(facing * 24.0, -58.0)
		if canvas:
			canvas.add_child(slash)
		VfxManager.spawn_pixelfx("skill_ground_slam", global_position, 1.95, facing < 0.0)
		VfxManager.spawn_pixelfx("skill_rising_pillar", global_position + Vector2(facing * 36.0, 4.0), 2.15, facing < 0.0)
		VfxManager.spawn_pixelfx("ryan_uppercut", global_position, 2.5, facing < 0.0)

		var box := Rect2(
			global_position.x + (-30.0 if facing > 0.0 else -205.0),
			global_position.y - 195.0,
			235.0,
			210.0
		)
		var dmg := int(92.0 * _get_total_dmg_mult())
		var hit_any := false
		var hit_enemy := false
		for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
			if is_instance_valid(node) and node is Node2D and node.has_method("take_damage"):
				var p := (node as Node2D).global_position + Vector2(0, -45)
				if box.has_point(p):
					node.take_damage(dmg, Vector2(facing * 180.0, -500.0), true, 0.42, 140.0, true, global_position.x)
					hit_any = true
					if not node.is_in_group("destructibles"):
						hit_enemy = true
					if SaveManager.has_chip("plasma_leech") and not node.is_in_group("destructibles"):
						apply_leech_heal(5.0)
		if hit_enemy:
			add_energy(15.0)
		if hit_any:
			GameManager.trigger_hitstop(0.12, 0.02)
			GameManager.request_shake(13.0, 0.22)
	else:
		invuln_timer = 0.38
		backflip_spin_timer = 0.36
		velocity = Vector2(-facing * 330.0, -445.0)
		AudioSynth.play_sfx("dash", 1.15, 1.3, -3.0)
		VfxManager.spawn_pixelfx("fx_air_jump", global_position, 1.65)
		VfxManager.spawn_forge_fx("dash_burst", global_position + Vector2(facing * 12.0, -44.0), Vector2(-1.85 * facing, 1.85))
		VfxManager.spawn_afterimage(_get_rig_sprites(), Color(0.0, 0.95, 1.0, 0.72))
		if canvas:
			var dmg := int(78.0 * _get_total_dmg_mult())
			TacticalProjectiles.spawn_emp_grenade(
				canvas,
				global_position + Vector2(facing * 18.0, -56.0),
				Vector2(facing * 490.0, -220.0),
				dmg,
				620.0,
				self
			)

func _start_dash() -> void:
	if SaveManager.has_chip("phantom_echo"):
		var canvas := VfxManager.get_canvas()
		if canvas:
			TacticalProjectiles.spawn_phantom_echo_mine(canvas, global_position + Vector2(0, -36), int(46.0 * _get_total_dmg_mult()), self)

	is_dashing = true
	dash_timer = 0.17
	var base_cd := 0.48 if char_id == "hoshino" else 0.62
	if SaveManager.has_chip("grav_thruster"):
		base_cd *= 0.65
	dash_cooldown = base_cd
	invuln_timer = 0.25
	melee_state = 0
	is_super_armor = false
	var input_x := Input.get_axis("move_left", "move_right")
	if absf(input_x) > 0.1:
		facing = signf(input_x)
	velocity = Vector2(facing * (740.0 if char_id == "hoshino" else 640.0), 0.0)
	AudioSynth.play_sfx("dash", 0.95, 1.1, -4.0)
	VfxManager.spawn_forge_fx("dash_burst", global_position + Vector2(-facing * 14.0, -44.0), Vector2(1.9 * facing, 1.9))
	VfxManager.spawn_sparks(global_position + Vector2(0, -32), VfxManager.COLOR_TECH_CYAN, 8, 0.85)

func _process_dash(delta: float) -> void:
	dash_timer -= delta
	dash_ghost_accum += delta
	if dash_ghost_accum >= 0.032:
		dash_ghost_accum = 0.0
		var tint := Color(0.0, 0.94, 1.0, 0.58) if char_id == "hoshino" else Color(1.0, 0.18, 0.58, 0.58)
		VfxManager.spawn_afterimage(_get_rig_sprites(), tint)
	if dash_timer <= 0.0:
		is_dashing = false
		velocity.x *= 0.45

func _process_movement(delta: float) -> void:
	var max_jumps: int = 3 if SaveManager.has_chip("grav_thruster") else 2
	if is_on_floor():
		coyote_timer = 0.11
		jumps_left = max_jumps
	else:
		coyote_timer -= delta
		velocity.y = minf(velocity.y + GRAVITY * delta, 960.0)

	if Input.is_action_just_pressed("jump"):
		jump_buffer_timer = 0.12
	else:
		jump_buffer_timer -= delta

	if jump_buffer_timer > 0.0:
		if coyote_timer > 0.0:
			velocity.y = -605.0
			coyote_timer = 0.0
			jump_buffer_timer = 0.0
			jumps_left = max_jumps - 1
			VfxManager.spawn_pixelfx("fx_air_jump", global_position, 1.3)
		elif jumps_left > 0:
			velocity.y = -545.0
			jumps_left -= 1
			jump_buffer_timer = 0.0
			VfxManager.spawn_pixelfx("fx_air_jump", global_position, 1.75)
			VfxManager.spawn_sparks(global_position, VfxManager.COLOR_TECH_CYAN, 8, 0.65)
			AudioSynth.play_sfx("dash", 1.25, 1.4, -7.0)

	var input_x := Input.get_axis("move_left", "move_right")
	var move_spd: float = 360.0 if char_id == "hoshino" else 300.0

	if char_id == "ryan" and melee_state != 0:
		velocity.x = move_toward(velocity.x, input_x * 120.0, 1200.0 * delta)
	else:
		if absf(input_x) > 0.05:
			velocity.x = move_toward(velocity.x, input_x * move_spd, 2500.0 * delta)
			if not (char_id == "hoshino" and Input.is_action_pressed("attack") and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
				facing = signf(input_x)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 2700.0 * delta)

	if char_id == "hoshino" and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var mouse_dx := get_global_mouse_position().x - global_position.x
		if absf(mouse_dx) > 12.0:
			facing = signf(mouse_dx)

func _process_combat(delta: float) -> void:
	if char_id == "ryan":
		_process_ryan_melee(delta)
	else:
		_process_hoshino_gun(delta)

func _process_ryan_melee(delta: float) -> void:
	if melee_state == 0:
		if Input.is_action_just_pressed("attack") or Input.is_action_pressed("attack"):
			combo_step = (combo_step % 3) + 1
			combo_reset_timer = 1.1
			melee_state = 1
			is_super_armor = true
			melee_timer = 0.11 if combo_step < 3 else 0.16
			_melee_phase_total = melee_timer
			var slash_sfx: String = "sword_slash_%d" % combo_step
			AudioSynth.play_sfx(slash_sfx, 0.97, 1.04, -2.0 if combo_step < 3 else -0.8)
	elif melee_state == 1:
		melee_timer -= delta
		if melee_timer <= 0.0:
			_execute_ryan_slash()
			melee_state = 2
			melee_timer = 0.15 if combo_step < 3 else 0.24
			_melee_phase_total = melee_timer
	elif melee_state == 2:
		melee_timer -= delta
		if melee_timer <= 0.0:
			melee_state = 0
			is_super_armor = false

func _execute_ryan_slash() -> void:
	velocity.x = facing * (270.0 if combo_step < 3 else 400.0)
	VfxManager.spawn_afterimage(_get_rig_sprites(), Color(1.0, 0.15, 0.55, 0.65))

	var canvas := VfxManager.get_canvas()
	var slash := PlasmaSlashVfx.new()
	slash.facing = facing
	slash.combo_stage = combo_step
	slash.radius = 110.0 if combo_step < 3 else 148.0
	slash.global_position = global_position + Vector2(facing * 18.0, -52.0)
	if canvas:
		canvas.add_child(slash)

	if combo_step == 1:
		VfxManager.spawn_pixelfx("ryan_slash_1", global_position, 2.35, facing < 0.0)
	elif combo_step == 2:
		VfxManager.spawn_pixelfx("ryan_slash_2", global_position, 2.45, facing < 0.0)
	else:
		VfxManager.spawn_pixelfx("ryan_cleave", global_position, 2.35, facing < 0.0)
		VfxManager.spawn_pixelfx("skill_ground_slam", global_position + Vector2(facing * 72.0, 4.0), 1.85, facing < 0.0)
		VfxManager.spawn_pixelfx("neon_custom", global_position + Vector2(facing * 82.0, -52.0), 1.9, facing < 0.0)

	if overdrive_charges > 0 and canvas:
		_fire_ryan_overdrive_wave(canvas)
		_consume_overdrive(2)

	var reach_x: float = 158.0 if combo_step < 3 else 215.0
	var hit_box := Rect2(
		global_position.x + (-22.0 if facing > 0.0 else -reach_x),
		global_position.y - 148.0,
		reach_x + 22.0,
		164.0
	)

	var base_dmg: float = (44.0 if combo_step == 1 else (56.0 if combo_step == 2 else 94.0)) * _get_total_dmg_mult()
	var stance_dmg: float = (38.0 if combo_step < 3 else 72.0) * (1.5 if SaveManager.has_chip("arc_overload") else 1.0)
	var hit_any: bool = false
	var any_crit: bool = false

	for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		var epos: Vector2 = (node as Node2D).global_position + Vector2(0.0, -44.0)
		if hit_box.has_point(epos) and node.has_method("take_damage"):
			var crit := _roll_crit(0.32 if combo_step == 3 else 0.20)
			if crit:
				any_crit = true
			var final_dmg := int(base_dmg * (1.65 if crit else 1.0))
			var knock := Vector2(facing * (340.0 if combo_step < 3 else 560.0), -190.0 if combo_step >= 2 else -95.0)
			node.take_damage(final_dmg, knock, crit, 0.24, stance_dmg, true, global_position.x)
			hit_any = true
			if not node.is_in_group("destructibles"):
				add_energy(9.0)
				if SaveManager.has_chip("plasma_leech"):
					apply_leech_heal(4.0)

	if hit_any:
		var stop_dur: float = 0.105 if combo_step < 3 else 0.145
		GameManager.trigger_hitstop(stop_dur, 0.02)
		GameManager.request_shake(9.0 if combo_step < 3 else 15.0, 0.20)
		var hit_sfx: String = "sword_hit_heavy" if (combo_step == 3 or any_crit) else "sword_hit"
		AudioSynth.play_sfx(hit_sfx, 0.94, 1.06, -1.8)
	else:
		GameManager.request_shake(2.5, 0.07)

func _fire_ryan_overdrive_wave(canvas: Node2D) -> void:
	var dmg_mult := _get_total_dmg_mult()
	var leech := SaveManager.has_chip("plasma_leech")
	var spawn_origin := global_position + Vector2(facing * 34.0, -54.0)
	match overdrive_mode:
		"S":
			for ang_deg in [-14.0, 0.0, 14.0]:
				var b := PulseBullet.new()
				b.global_position = spawn_origin
				b.direction = Vector2(facing, 0.0).rotated(deg_to_rad(ang_deg))
				b.speed = 920.0
				b.weapon_mode = "SWORD_BEAM"
				b.pierce_left = 3
				b.bypass_shield = true
				b.stance_damage = 24.0
				b.damage = int(34.0 * dmg_mult)
				b.trigger_leech = leech
				b.owner_player = self
				canvas.add_child(b)
		"E":
			# 电弧过载 [E]：绝不发射子弹！直接在刀锋斩击处迸发狂暴高压连锁闪电，自动跳跃锁定前方敌群!
			_trigger_arc_overload_discharge(canvas, global_position + Vector2(facing * 66.0, -54.0), 390.0, int(46.0 * dmg_mult), 48.0, leech, true)
		"R":
			var b := PulseBullet.new()
			b.global_position = spawn_origin
			b.direction = Vector2(facing, 0.0)
			b.speed = 860.0
			b.weapon_mode = "R"
			b.bypass_shield = true
			b.damage = int(76.0 * dmg_mult)
			b.owner_player = self
			canvas.add_child(b)

func _process_hoshino_gun(_delta: float) -> void:
	if reload_timer > 0.0 and overdrive_charges <= 0:
		return
	# 若鼠标正悬停在芯片选择按钮等UI控件上并点击，不误触开枪浪费弹药
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and get_viewport().gui_get_hovered_control() != null:
		return
	if Input.is_action_pressed("attack") and fire_cooldown <= 0.0:
		var canvas := VfxManager.get_canvas()
		var is_running_floor := is_on_floor() and absf(velocity.x) > 16.0
		var is_crouch_heavy := is_on_floor() and not is_running_floor and overdrive_charges > 0 and (overdrive_mode == "R" or overdrive_mode == "E")
		# 逐像素实测对齐 Mini 星野三种姿态枪口前端：(站立 +48,-65.5 | 奔跑走A +37,-52.5 | 单膝跪射 +44,-46.0)
		if is_running_floor:
			muzzle_anchor.position = Vector2(37.0, -52.5)
		elif is_crouch_heavy:
			muzzle_anchor.position = Vector2(44.0, -46.0)
		else:
			muzzle_anchor.position = Vector2(48.0, -65.5)
		var muzzle_world: Vector2 = muzzle_anchor.global_position
		var dmg_mult := _get_total_dmg_mult()

		if overdrive_charges > 0 and canvas:
			match overdrive_mode:
				"S":
					fire_cooldown = 0.13
					for ang in [-10.0, 0.0, 10.0]:
						_spawn_hoshino_bullet(canvas, muzzle_world, ang, "S", int(22.0 * dmg_mult), 1, true, 16.0)
				"E":
					fire_cooldown = 0.14
					# 电弧过载 [E]：绝不发射子弹！从枪口瞬发特斯拉高压连锁电弧束直接电击前方敌群!
					_trigger_arc_overload_discharge(canvas, muzzle_world, 540.0, int(32.0 * dmg_mult), 36.0, SaveManager.has_chip("plasma_leech"), false)
				"R":
					fire_cooldown = 0.26
					_spawn_hoshino_bullet(canvas, muzzle_world, 0.0, "R", int(68.0 * dmg_mult), 0, true, 55.0)
			_consume_overdrive(1)
		else:
			fire_cooldown = 0.095
			ammo -= 1
			if ammo <= 0:
				reload_timer = 0.62
			if canvas:
				_spawn_hoshino_bullet(canvas, muzzle_world, randf_range(-1.5, 1.5), "", int(18.0 * dmg_mult), 0, false, 8.0)
				if SaveManager.has_chip("prism_split"):
					var split_ang := 8.0 if (ammo % 2 == 0) else -8.0
					_spawn_hoshino_bullet(canvas, muzzle_world, split_ang, "S", int(13.0 * dmg_mult), 1, false, 8.0)

		recoil_offset = 3.0 if overdrive_mode == "R" else 2.0
		_gun_anim_duration = maxf(0.11, fire_cooldown)
		_gun_anim_timer = _gun_anim_duration
		# 枪口焰 pivot 已校准至火焰喷口原点 [50, 40]，配以电光青白枪口闪光
		VfxManager.spawn_pixelfx("muzzle_pulse", muzzle_world, 0.92, facing < 0.0, 0.0, Color(0.55, 1.25, 1.45, 1.0), 44, 0.09)
		GameManager.request_shake(3.0 if overdrive_mode == "R" else 2.0, 0.05)
		AudioSynth.play_sfx("emp_blast" if overdrive_mode == "E" else "rifle_shot", 0.95, 1.08, -6.5)
		if overdrive_charges <= 0 or overdrive_mode != "E":
			var eject_pos := muzzle_world + Vector2(-facing * 18.0, 2.0)
			VfxManager.spawn_shell_casing(eject_pos, -facing, global_position.y)
		# 空枪射击绝不回复大招能量！仅在 PulseBullet 实际命中敌人时回复能量!

func _spawn_hoshino_bullet(canvas: Node2D, pos: Vector2, deg_off: float, mode: String, base_dmg: int, pierce: int, bypass: bool, s_dmg: float) -> void:
	var bullet := PulseBullet.new()
	bullet.global_position = pos
	bullet.direction = Vector2(facing, 0.0).rotated(deg_to_rad(deg_off))
	bullet.weapon_mode = mode
	bullet.pierce_left = pierce
	bullet.bypass_shield = bypass
	bullet.stance_damage = s_dmg * (1.5 if SaveManager.has_chip("arc_overload") else 1.0)
	var crit := _roll_crit(0.24)
	bullet.is_crit = crit
	bullet.damage = int(float(base_dmg) * (1.65 if crit else 1.0))
	bullet.owner_player = self
	canvas.add_child(bullet)

# --- 丝滑逐帧像素动画状态机 ---
func _update_forge_sprite_animation(delta: float) -> void:
	recoil_offset = move_toward(recoil_offset, 0.0, 32.0 * delta)
	visual_root.scale = Vector2(facing, 1.0)
	visual_root.rotation = 0.0 # 严格保持0°水平，绝不倾斜翘枪!
	var active_recoil: float = siege_recoil_jitter if siege_cannon_timer > 0.0 else recoil_offset
	visual_root.position = Vector2(snappedf(-facing * active_recoil, 1.0), 0.0)

	if anim_sprite.sprite_frames == null:
		return

	if siege_cannon_timer > 0.0 and char_id == "hoshino":
		anim_sprite.animation = &"attack_3"
		anim_sprite.pause()
		anim_sprite.frame = 0 if absf(siege_recoil_jitter) > 2.5 else 2
		return

	if char_id == "ryan" and rising_dragon_timer > 0.0:
		anim_sprite.animation = &"skill_e"
		anim_sprite.pause()
		anim_sprite.frame = 0 if rising_dragon_timer > 0.22 else 1
		return

	if char_id == "hoshino" and backflip_spin_timer > 0.0:
		anim_sprite.animation = &"skill_e"
		anim_sprite.pause()
		var p: float = 1.0 - (backflip_spin_timer / 0.36)
		anim_sprite.frame = 0 if p < 0.22 else (1 if p < 0.74 else 2)
		return

	if is_dashing:
		anim_sprite.animation = &"dash"
		anim_sprite.pause()
		anim_sprite.frame = 0
		return

	if char_id == "ryan" and melee_state != 0:
		var phase_u: float = 1.0 - clampf(melee_timer / maxf(0.01, _melee_phase_total), 0.0, 1.0)
		if combo_step == 1:
			anim_sprite.animation = &"attack_1"
			anim_sprite.pause()
			anim_sprite.frame = 0 if melee_state == 1 else (1 if phase_u < 0.45 else 2)
		elif combo_step == 2:
			anim_sprite.animation = &"attack_2"
			anim_sprite.pause()
			anim_sprite.frame = 0 if melee_state == 1 else 1
		else:
			anim_sprite.animation = &"attack_3"
			anim_sprite.pause()
			anim_sprite.frame = (0 if phase_u < 0.55 else 1) if melee_state == 1 else 2
		return

	if not is_on_floor():
		_was_running = false
		anim_sprite.animation = &"jump"
		anim_sprite.pause()
		anim_sprite.frame = 0 if velocity.y < -60.0 else 1
		return

	# 地面丝滑8帧冲刺：起步自动切入交叉推进帧(frame 1)，雷恩步幅稳重清晰无高频重影!
	var speed_x: float = absf(velocity.x)
	if speed_x > 16.0:
		if not _was_running:
			_was_running = true
			_run_phase = 1.0 # 起步瞬间立刻迈腿而非停在帧0
		var stride_px: float = 21.5 if char_id == "ryan" else 17.5
		var smooth_spd: float = lerpf(185.0, speed_x, 0.85)
		_run_phase = fmod(_run_phase + (smooth_spd / stride_px) * delta, 8.0)
		anim_sprite.animation = &"run"
		anim_sprite.pause()
		anim_sprite.frame = int(_run_phase) % 8
		return

	_was_running = false

	# 星野地面站立开火：3帧纯水平枪管后坐力回弹 (绝不朝天翘枪口!)
	if char_id == "hoshino" and _gun_anim_timer > 0.0:
		var shot_u: float = 1.0 - clampf(_gun_anim_timer / maxf(0.01, _gun_anim_duration), 0.0, 1.0)
		var f_idx: int = 0 if shot_u < 0.36 else (1 if shot_u < 0.72 else 2)
		if overdrive_charges > 0 and (overdrive_mode == "R" or overdrive_mode == "E"):
			anim_sprite.animation = &"attack_3"
		else:
			anim_sprite.animation = &"attack_1"
		anim_sprite.pause()
		anim_sprite.frame = f_idx
		return

	if anim_sprite.animation != &"idle" or not anim_sprite.is_playing():
		anim_sprite.play(&"idle")

func _update_visual_shaders_and_tint(delta: float) -> void:
	if hurt_flash_timer > 0.0:
		hurt_flash_timer -= delta
		visual_root.modulate = Color(2.5, 0.45, 0.95, 1.0)
	elif is_super_armor or siege_cannon_timer > 0.0:
		var p := 1.0 + 0.30 * sin(anim_time * 26.0)
		visual_root.modulate = Color(1.15, 1.18 * p, 1.32 * p, 1.0) if siege_cannon_timer > 0.0 else Color(1.25 * p, 0.95, 1.2 * p, 1.0)
	elif invuln_timer > 0.0 and not is_dashing:
		visual_root.modulate.a = 0.55 if fmod(anim_time * 20.0, 1.0) < 0.5 else 1.0
	else:
		visual_root.modulate = Color.WHITE

func take_damage(amount: float, knockback: Vector2 = Vector2.ZERO) -> void:
	if invuln_timer > 0.0 or hp <= 0.0 or GameManager.is_ult_active:
		return
	shield_regen_delay = 3.5

	var actual := amount * (0.65 if is_super_armor else 1.0)
	if shield > 0.0:
		var absorbed := minf(shield, actual)
		shield -= absorbed
		actual -= absorbed
	hp = maxf(0.0, hp - actual)

	hurt_flash_timer = 0.12
	invuln_timer = 0.45 if not is_super_armor else 0.22
	add_energy(9.0)

	if not is_super_armor:
		velocity = knockback

	GameManager.hp_changed.emit(hp, max_hp, shield, max_shield)
	GameManager.request_shake(8.0, 0.18)
	AudioSynth.play_sfx("bullet_hit", 0.65, 0.8, -2.0)
	get_tree().call_group("hud", "on_player_damaged")

	if hp <= 0.0:
		player_died.emit()

func add_energy(amount: float, allow_during_ult: bool = false) -> void:
	if (siege_cannon_timer > 0.0 or abyss_ult_timer > 0.0 or GameManager.is_ult_active) and not allow_during_ult:
		return
	var gain_mult: float = 1.5 if SaveManager.has_chip("ult_dynamo") else 1.0
	var prev := energy
	energy = clampf(energy + amount * gain_mult, 0.0, max_energy)
	if energy != prev:
		GameManager.energy_changed.emit(energy, max_energy)

func _on_enemy_killed(is_elite: bool) -> void:
	add_energy(24.0 if is_elite else 11.0)
	if SaveManager.has_chip("exec_overclock"):
		skill_cooldown = maxf(0.0, skill_cooldown - 2.0)

func _get_rig_sprites() -> Array:
	return [anim_sprite]


## 电弧过载 [E] 高颜值瞬发电磁脉冲轨炮/弧波打击 (不发射飞行子弹、无人物后方杂乱闪电，带立体音爆光环与电磁折射链!)
func _trigger_arc_overload_discharge(
	canvas: Node2D,
	origin_world: Vector2,
	max_range: float,
	base_dmg: int,
	s_dmg: float,
	do_leech: bool,
	is_melee_blade: bool
) -> void:
	if is_melee_blade:
		AudioSynth.play_sfx("emp_blast", 1.12, 1.26, -5.0)

	var candidates: Array[Dictionary] = []
	for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
		if not is_instance_valid(node) or not (node is Node2D) or not node.has_method("take_damage"):
			continue
		var t_pos: Vector2 = (node as Node2D).global_position + Vector2(0.0, -46.0)
		var dx: float = (t_pos.x - global_position.x) * facing
		var dy: float = absf(t_pos.y - origin_world.y)
		if dx >= -24.0 and dx <= max_range and dy <= 185.0:
			candidates.append({"node": node, "pos": t_pos, "dist": origin_world.distance_to(t_pos)})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["dist"]) < float(b["dist"]))

	var final_stance: float = s_dmg * (1.5 if SaveManager.has_chip("arc_overload") else 1.0)
	var hit_enemy_count: int = 0
	var max_targets: int = mini(3, candidates.size())
	var hit_positions := PackedVector2Array()

	for i in range(max_targets):
		var target_node: Node = candidates[i]["node"] as Node
		var target_pos: Vector2 = candidates[i]["pos"] as Vector2
		if not is_instance_valid(target_node):
			continue
		hit_positions.append(target_pos)
		var crit := _roll_crit(0.26)
		var dmg_val := int(float(base_dmg) * (1.65 if crit else 1.0) * (1.0 if i == 0 else 0.78))
		target_node.take_damage(dmg_val, Vector2(facing * 180.0, -85.0), crit, 0.12, final_stance, true, origin_world.x)
		VfxManager.spawn_pixelfx("skill_emp_dome", target_pos + Vector2(0.0, 16.0), 1.18, facing < 0.0, 0.0, Color(0.55, 1.25, 1.45, 0.95))
		VfxManager.spawn_sparks(target_pos, VfxManager.COLOR_TECH_CYAN, 8, 0.95)
		if not target_node.is_in_group("destructibles"):
			hit_enemy_count += 1

	if hit_enemy_count > 0:
		if not is_melee_blade:
			add_energy(3.2 * float(hit_enemy_count))
		if do_leech:
			apply_leech_heal(4.0)

	if canvas:
		var pulse_fx := ArcOverloadPulseVfx.new()
		pulse_fx.origin_world = origin_world
		pulse_fx.hit_points = hit_positions
		pulse_fx.facing_dir = facing
		pulse_fx.is_blade_arc = is_melee_blade
		canvas.add_child(pulse_fx)


# =========================================================================
# ★ 电弧过载 [E] 角色持握态全息电磁光环 (脚下双色反应堆阵列环 + 升腾青金能量微粒)
# =========================================================================
class ArcOverloadAuraNode extends Node2D:
	var host_player: CharacterBody2D = null
	var _t: float = 0.0
	var _motes: Array[Dictionary] = []

	func _ready() -> void:
		for i in range(10):
			_motes.append({
				"ang": float(i) * (TAU / 10.0),
				"y": randf_range(-56.0, -4.0),
				"spd": randf_range(34.0, 58.0),
				"gold": i % 3 == 0,
			})

	func _process(delta: float) -> void:
		if not is_instance_valid(host_player):
			return
		var active: bool = str(host_player.get("overdrive_mode")) == "E" and int(host_player.get("overdrive_charges")) > 0
		if visible != active:
			visible = active
		if not active:
			return
		_t += delta
		for m in _motes:
			m["y"] = float(m["y"]) - float(m["spd"]) * delta
			m["ang"] = float(m["ang"]) + 2.4 * delta
			if float(m["y"]) < -66.0:
				m["y"] = -2.0
		queue_redraw()

	func _draw() -> void:
		var cyan := Color(0.08, 0.95, 1.0, 0.88)
		var gold := Color(1.0, 0.86, 0.28, 0.86)
		var pulse := 0.82 + 0.18 * sin(_t * 7.5)

		# 1. 脚下 3D 透视双层全息电磁反应环 (位于靴底，清爽科技感绝不遮挡人物!)
		draw_set_transform(Vector2(0.0, -1.5), 0.0, Vector2(1.0, 0.25))
		draw_circle(Vector2.ZERO, 40.0, Color(0.04, 0.75, 1.0, 0.12 * pulse))
		for seg in range(4):
			var a0: float = _t * 2.2 + float(seg) * (TAU * 0.25)
			draw_arc(Vector2.ZERO, 37.0, a0, a0 + 1.05, 14, Color(cyan.r, cyan.g, cyan.b, 0.78 * pulse), 2.8, true)
		for seg2 in range(3):
			var b0: float = -_t * 3.1 + float(seg2) * (TAU / 3.0)
			draw_arc(Vector2.ZERO, 24.0, b0, b0 + 1.25, 12, Color(gold.r, gold.g, gold.b, 0.72 * pulse), 2.0, true)
		for orb_i in range(3):
			var oa: float = _t * 3.4 + float(orb_i) * (TAU / 3.0)
			var op := Vector2.from_angle(oa) * 37.0
			draw_circle(op, 4.2, Color(0.2, 0.96, 1.0, 0.52))
			draw_circle(op, 2.2, Color(1.25, 1.30, 1.40, 0.98))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 2. 环绕身侧轻盈升腾的青金菱形等离子微粒
		for m in _motes:
			var my: float = float(m["y"])
			var fade: float = sin(PI * clampf((-my) / 66.0, 0.0, 1.0))
			var mx: float = cos(float(m["ang"])) * lerpf(30.0, 18.0, (-my) / 66.0)
			var mc := Color(1.15, 0.92, 0.36, 0.85 * fade) if bool(m["gold"]) else Color(0.32, 0.98, 1.35, 0.88 * fade)
			var r_sz: float = 2.4 * fade + 0.8
			var diamond := PackedVector2Array([
				Vector2(mx, my - r_sz * 1.4),
				Vector2(mx + r_sz, my),
				Vector2(mx, my + r_sz * 1.4),
				Vector2(mx - r_sz, my),
			])
			draw_colored_polygon(diamond, mc)


# =========================================================================
# ★ 电弧过载 [E] 瞬发电磁脉冲轨炮 / 新月电磁震波特效 (纯前方干净科技光束+3D同心音爆环!)
# =========================================================================
class ArcOverloadPulseVfx extends Node2D:
	var origin_world: Vector2 = Vector2.ZERO
	var hit_points := PackedVector2Array()
	var facing_dir: float = 1.0
	var is_blade_arc: bool = false
	var _age: float = 0.0
	const DURATION: float = 0.22

	func _ready() -> void:
		z_index = 48
		global_position = origin_world

	func _process(delta: float) -> void:
		_age += delta
		if _age >= DURATION:
			queue_free()
			return
		queue_redraw()

	func _draw_tilted_ring(center: Vector2, ry: float, aspect_x: float, col: Color, width: float) -> void:
		draw_set_transform(center, 0.0, Vector2(aspect_x, 1.0))
		draw_arc(Vector2.ZERO, ry, 0.0, TAU, 32, col, width / maxf(0.35, sqrt(aspect_x)), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw_refraction_curve(p0: Vector2, p1: Vector2, alpha: float) -> void:
		var mid := (p0 + p1) * 0.5 + Vector2(0.0, -22.0)
		var pts := PackedVector2Array()
		for i in range(13):
			var t: float = float(i) / 12.0
			var q0 := p0.lerp(mid, t)
			var q1 := mid.lerp(p1, t)
			pts.append(q0.lerp(q1, t))
		draw_polyline(pts, Color(0.06, 0.88, 1.35, 0.52 * alpha), 7.5, true)
		draw_polyline(pts, Color(0.45, 0.98, 1.42, 0.88 * alpha), 3.4, true)
		draw_polyline(pts, Color(1.30, 1.36, 1.45, 0.98 * alpha), 1.5, true)

	func _draw() -> void:
		var u: float = clampf(_age / DURATION, 0.0, 1.0)
		var a: float = pow(1.0 - u, 1.35)
		var ease_out: float = 1.0 - pow(1.0 - u, 2.6)

		if is_blade_arc:
			# 剑士：严格朝向前方的双层新月电磁冲击波 + 同心音爆脉冲!
			var base_ang: float = 0.0 if facing_dir > 0.0 else PI
			var r_main: float = lerpf(62.0, 210.0, ease_out)
			var r_sub: float = lerpf(42.0, 152.0, ease_out)
			draw_arc(Vector2.ZERO, r_main, base_ang - 0.78, base_ang + 0.78, 28, Color(0.06, 0.88, 1.35, 0.45 * a), 18.0 * a + 2.0, true)
			draw_arc(Vector2.ZERO, r_main, base_ang - 0.72, base_ang + 0.72, 28, Color(1.30, 1.36, 1.45, 0.96 * a), 5.0 * a + 1.2, true)
			draw_arc(Vector2.ZERO, r_sub, base_ang - 0.62, base_ang + 0.62, 24, Color(1.0, 0.86, 0.30, 0.78 * a), 3.6 * a + 1.0, true)
		else:
			# 女枪：严格朝向枪口前方的瞬发电磁脉冲轨炮光矛 + 3D透视同心音爆环 (零子弹、零人物后方杂光!)
			var end_local := Vector2(facing_dir * 370.0, 0.0)
			if hit_points.size() > 0:
				end_local = to_local(hit_points[0])
				if end_local.x * facing_dir < 28.0:
					end_local.x = facing_dir * 28.0

			# 1) 枪口双层 3D 透视青白音爆椭圆环 + 十字耀斑
			var muz_ry1: float = lerpf(11.0, 34.0, ease_out)
			var muz_ry2: float = lerpf(6.0, 21.0, ease_out)
			_draw_tilted_ring(Vector2(facing_dir * 6.0, 0.0), muz_ry1, 0.36, Color(0.12, 0.92, 1.35, 0.85 * a), 3.0)
			_draw_tilted_ring(Vector2(facing_dir * 16.0, 0.0), muz_ry2, 0.36, Color(1.25, 1.35, 1.45, 0.92 * a), 2.0)
			draw_circle(Vector2(facing_dir * 4.0, 0.0), 9.5 * a, Color(1.35, 1.38, 1.45, 0.95 * a))

			# 2) 瞬发锥形收束电磁脉冲光矛 (非飞行投射物，瞬时贯穿并收束消散!)
			var dir_v := end_local.normalized()
			var nrm := Vector2(-dir_v.y, dir_v.x)
			var half_w: float = (13.5 if hit_points.size() > 0 else 11.0) * a
			var tip_w: float = (6.5 if hit_points.size() > 0 else 0.8) * a
			var outer_poly := PackedVector2Array([
				nrm * (half_w * 1.85),
				end_local + nrm * (tip_w * 1.85),
				end_local - nrm * (tip_w * 1.85),
				-nrm * (half_w * 1.85),
			])
			var core_poly := PackedVector2Array([
				nrm * (half_w * 0.52),
				end_local + nrm * (tip_w * 0.45),
				end_local - nrm * (tip_w * 0.45),
				-nrm * (half_w * 0.52),
			])
			draw_colored_polygon(outer_poly, Color(0.06, 0.86, 1.35, 0.46 * a))
			draw_line(Vector2.ZERO, end_local, Color(0.32, 0.96, 1.40, 0.86 * a), half_w * 1.15)
			draw_colored_polygon(core_poly, Color(1.35, 1.38, 1.45, 0.98 * a))

			# 3) 沿光束轴线向前涟漪扩散的 3 道 3D 透视电磁脉冲环
			for r_i in range(3):
				var frac: float = clampf(0.22 + float(r_i) * 0.27 + ease_out * 0.14, 0.08, 0.95)
				var rc := end_local * frac
				var r_rad: float = lerpf(24.0, 12.0, frac) * (0.65 + 0.45 * ease_out)
				var r_col := Color(1.0, 0.88, 0.34, 0.80 * a) if r_i == 1 else Color(0.42, 0.98, 1.40, 0.85 * a)
				_draw_tilted_ring(rc, r_rad, 0.36, r_col, 2.2)

		# 命中多目标时的光滑电磁折射弧 + 目标身上的双色 EMP 扩散冲击圈!
		for h_i in range(hit_points.size()):
			var hp_local := to_local(hit_points[h_i])
			if is_blade_arc and h_i == 0:
				_draw_refraction_curve(Vector2(facing_dir * 24.0, 0.0), hp_local, a)
			elif h_i > 0:
				_draw_refraction_curve(to_local(hit_points[h_i - 1]), hp_local, a)
			var imp_r: float = lerpf(12.0, 54.0, ease_out)
			draw_arc(hp_local, imp_r, 0.0, TAU, 28, Color(0.12, 0.95, 1.40, 0.85 * a), 3.2 * a + 1.0, true)
			draw_arc(hp_local, imp_r * 0.65, 0.0, TAU, 24, Color(1.0, 0.88, 0.32, 0.82 * a), 2.0 * a + 0.8, true)
			draw_circle(hp_local, 11.0 * a, Color(1.35, 1.38, 1.45, 0.92 * a))
