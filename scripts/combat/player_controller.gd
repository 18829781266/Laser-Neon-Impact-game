extends CharacterBody2D
class_name PlayerController
## 《霓虹冲击：Neon Breaker》街机 Mini 比例双角色控制器 (sprite-gen + agent-sprite-forge 动作精修版)
## - 精致街机 Mini 体型 (~92-94px 高，紧凑灵巧，视野更开阔)
## - 星野开火严格水平枪口后坐力 (0° 水平线性后坐，绝不朝天翘枪口!)
## - 8 帧丝滑步态奔跑 (生物力学交叉步序 + 近/远腿交替 + sprite-gen 围巾/马尾物理摆动 + 无滑步高帧率驱动)

signal ultimate_requested(char_id: String, world_pos: Vector2, facing_dir: float)
signal player_died

const GRAVITY: float = 1450.0 # 重力加速度 (px/s^2)
const EMP_MAX_CHARGES: int = 4 # 星野 [E] EMP手雷最大连续投掷装填数（4连发）
const EMP_RELOAD_COOLDOWN: float = 8.5 # 4颗掷空后进入较慢的全额充能恢复冷却时间 (s)
const EMP_CHAIN_INTERVAL: float = 0.16 # 连续投掷单颗手雷之间的最小出手间隔 (s)
const EMP_WINDUP_SEC: float = 0.04 # 抬臂蓄力前摇时长 (s)
const EMP_THROW_ANIM_SEC: float = 0.20 # 挥臂投掷动作显示总时长 (s)
const EMP_GROUND_SPEED: float = 560.0 # EMP手雷贴地高速滚行水平速度 (px/s)

enum EmpState { IDLE, WINDUP, FLYING, EXPLODING, COOLDOWN } # 手雷有限状态机：待机/前摇/滚行/引爆/冷却
# sprite-gen 3x 高清三渲二/赛璐璐画布 576x528, anchor_px = [288, 480] (按 1/3 缩放还原 ~92-94px 精密碰撞尺寸!)
const FORGE_SPRITE_SCALE := Vector2(1.0 / 3.0, 1.0 / 3.0)
const FORGE_SPRITE_OFFSET := Vector2(-288.0, -480.0)
const RYAN_FRAMES_PATH := "res://assets/sprites/ryan_forge/godot/ryan_forge.tres"
const HOSHINO_FRAMES_PATH := "res://assets/sprites/hoshino_forge/godot/hoshino_forge.tres"
const SHADER_ARC_OVERLOAD_BEAM := preload("res://assets/shaders/arc_overload_beam.gdshader")

const BASE_HP_RYAN: float = 96.0 # 原 140.0 (-31%)
const BASE_SHIELD_RYAN: float = 36.0 # 原 60.0 (-40%)
const BASE_HP_HOSHINO: float = 80.0 # 原 105.0 (-24%)
const BASE_SHIELD_HOSHINO: float = 28.0 # 原 50.0 (-44%)
const INCOMING_DMG_MULT: float = 1.25 # 全局怪物/领主伤害强化倍率 (+25%)
const SHIELD_ABSORB_RATIO: float = 0.45 # 原 0.60 -> 护盾吸收上限降至 45%，55% 穿透直扣血条

var char_id: String = "ryan"
var max_hp: float = BASE_HP_HOSHINO
var hp: float = BASE_HP_HOSHINO
var max_shield: float = BASE_SHIELD_HOSHINO
var shield: float = BASE_SHIELD_HOSHINO
var shield_regen_delay: float = 0.0

const BASE_START_ENERGY: float = 0.0
const ULT_ENERGY_GAIN_MULT: float = 0.31
var max_energy: float = 100.0
var energy: float = 50.0

var max_ammo: int = 30
var ammo: int = 30
var reload_timer: float = 0.0

var overdrive_mode: String = ""
var overdrive_charges: int = 0
var overdrive_max_charges: int = 1
var _char_od_mode: Dictionary = {"ryan": "", "hoshino": ""}
var _char_od_charges: Dictionary = {"ryan": 0, "hoshino": 0}
var _char_od_max: Dictionary = {"ryan": 1, "hoshino": 1}
var _initialized_char: bool = false
var _applied_instant_chips: Dictionary = {}

var conveyor_speed_x: float = 0.0
var external_gravity_y: float = 0.0 # B06 天顶重力反转等空间力场矢量
var under_gravity_anchor: bool = false # 是否处于磁力跳台底部青色反重力锚定罩保护下
var ult_buff_timer: float = 0.0
var _cryo_dash_buff_t: float = 0.0
var _shot_counter: int = 0
var _hit_shield_counter: int = 0
var _quick_mag_crits: int = 0
var _dash_start_pos: Vector2 = Vector2.ZERO
var _ryan_iaido_hit_ids: Dictionary = {}
var _dash_attack_buffer: float = 0.0 # 0.12s 冲刺尾段攻击/弹反预输入缓冲
var _dash_skill_buffer: float = 0.0

var facing: float = 1.0
var anim_time: float = 0.0
var _run_phase: float = 0.0
var _was_running: bool = false
var _last_run_step_half: int = -1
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
var emp_state: int = EmpState.IDLE
var emp_charges: int = EMP_MAX_CHARGES
var emp_reload_timer: float = 0.0
var emp_chain_cd: float = 0.0
var _ryan_skill_cd: float = 0.0
var emp_windup_timer: float = 0.0
var emp_throw_anim_timer: float = 0.0
var emp_explode_timer: float = 0.0
var emp_state_watchdog: float = 0.0
var active_emp_grenade: TacticalProjectiles.EmpGrenadeNode = null
var _pending_emp_dmg: int = 56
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
var _orbit_blades: TacticalProjectiles.RyanOrbitingBladesController = null
var _orbit_drone: TacticalProjectiles.HoshinoOrbitDroneNode = null
var _mothership: TacticalProjectiles.HoshinoMothershipNode = null
var _active_arc_beam_fx: ArcOverloadPulseVfx = null # 当前激活中的星野 [E] 电弧激光实例，用于零延迟跟踪枪口并在连射时无缝替换
var _active_muzzle_pulse: Node2D = null # 当前激活中的常规/散弹/火箭枪口焰，每帧随枪口位移同步
var _thunder_counter_charges: int = 0
var _thunder_counter_target: Node2D = null
var _blade_element: String = "ice"
var _gravity_charge_t: float = 0.0
var _wp_target_id: int = 0
var _wp_stacks: int = 0
var _rail_charge: float = 0.0
var _chrono_bullet_time: float = 0.0
var _dash_reset_combo_done: bool = false
var _last_parried_enemy: Node2D = null

var _sprite_frames_bank: Dictionary = {}

func _ready() -> void:
	collision_layer = 1
	collision_mask = 8
	_load_forge_sprite_frames()
	_build_forge_sprite_rig()
	if GameManager.carry_ult_energy >= 0.0:
		energy = clampf(GameManager.carry_ult_energy, 0.0, max_energy)
		GameManager.carry_ult_energy = -1.0
	else:
		energy = clampf(BASE_START_ENERGY + SaveManager.get_bonus_start_energy(), 0.0, max_energy)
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

	_orbit_blades = TacticalProjectiles.RyanOrbitingBladesController.new()
	_orbit_blades.host_player = self
	add_child(_orbit_blades)

	_orbit_drone = TacticalProjectiles.HoshinoOrbitDroneNode.new()
	_orbit_drone.host_player = self
	add_child(_orbit_drone)

	_mothership = TacticalProjectiles.HoshinoMothershipNode.new()
	_mothership.host_player = self
	add_child(_mothership)

	visual_root = Node2D.new()
	visual_root.name = "VisualRoot"
	add_child(visual_root)

	anim_sprite = AnimatedSprite2D.new()
	anim_sprite.name = "ForgeAnimatedSprite"
	anim_sprite.centered = false
	anim_sprite.offset = FORGE_SPRITE_OFFSET
	anim_sprite.scale = FORGE_SPRITE_SCALE
	anim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	visual_root.add_child(anim_sprite)

	muzzle_anchor = Marker2D.new()
	muzzle_anchor.name = "MuzzleAnchor"
	muzzle_anchor.position = Vector2(34.50, -68.00)
	visual_root.add_child(muzzle_anchor)

func apply_character(new_char_id: String, reset_vitals: bool = false) -> void:
	var hp_pct: float = hp / maxf(1.0, max_hp)
	var sh_pct: float = shield / maxf(1.0, max_shield)

	if _initialized_char:
		_char_od_mode[char_id] = overdrive_mode
		_char_od_charges[char_id] = overdrive_charges
		_char_od_max[char_id] = overdrive_max_charges
		if char_id == "ryan":
			_ryan_skill_cd = maxf(0.0, skill_cooldown)
		else:
			emp_reload_timer = maxf(0.0, skill_cooldown)
			if emp_state == EmpState.WINDUP:
				_release_pending_emp_grenade()
	_initialized_char = true

	char_id = new_char_id
	GameManager.selected_char = char_id
	melee_state = 0
	is_super_armor = false
	recoil_offset = 0.0
	_gun_anim_timer = 0.0
	if new_char_id != "hoshino" or reset_vitals:
		if is_instance_valid(_active_arc_beam_fx):
			_active_arc_beam_fx.visible = false
			_active_arc_beam_fx.queue_free()
			_active_arc_beam_fx = null
		if is_instance_valid(_active_muzzle_pulse):
			_active_muzzle_pulse.visible = false
			_active_muzzle_pulse.queue_free()
			_active_muzzle_pulse = null
	skill_max_cd = 4.5 if char_id == "ryan" else EMP_RELOAD_COOLDOWN
	if not reset_vitals:
		skill_cooldown = _ryan_skill_cd if char_id == "ryan" else emp_reload_timer

	overdrive_mode = str(_char_od_mode.get(char_id, ""))
	overdrive_charges = int(_char_od_charges.get(char_id, 0))
	overdrive_max_charges = maxi(1, int(_char_od_max.get(char_id, 1)))
	if char_id == "ryan" and overdrive_mode == "E":
		overdrive_mode = "B"
		_char_od_mode["ryan"] = "B"

	if _sprite_frames_bank.has(char_id):
		anim_sprite.sprite_frames = _sprite_frames_bank[char_id] as SpriteFrames
		anim_sprite.play(&"idle")

	var bonus_hp := SaveManager.get_bonus_hp()
	var bonus_sh := SaveManager.get_bonus_shield()

	if char_id == "ryan":
		max_hp = (BASE_HP_RYAN + bonus_hp) * (0.80 if SaveManager.has_chip("ryan_thorn_blood_pact") else 1.0)
		max_shield = BASE_SHIELD_RYAN + bonus_sh + (25.0 if SaveManager.has_archetype_synergy("深渊血契") else 0.0)
	else:
		muzzle_anchor.position = Vector2(34.50, -68.00)
		max_hp = BASE_HP_HOSHINO + bonus_hp
		max_shield = BASE_SHIELD_HOSHINO + bonus_sh + (40.0 if SaveManager.has_chip("hoshino_nano_barrier") else 0.0)

	var base_mag: int = 46 if SaveManager.has_chip("hoshino_prism_split") else 30
	if SaveManager.has_archetype_synergy("弹幕爆破"):
		base_mag = int(roundf(float(base_mag) * 1.25))
	max_ammo = maxi(6, int(roundf(float(base_mag) * 0.60))) if SaveManager.has_chip("hoshino_scatter_shotgun") else base_mag

	if reset_vitals:
		hp = max_hp
		shield = max_shield
		ammo = max_ammo
		emp_charges = EMP_MAX_CHARGES
		emp_reload_timer = 0.0
		emp_chain_cd = 0.0
		_ryan_skill_cd = 0.0
		skill_cooldown = 0.0
		emp_state = EmpState.IDLE
	else:
		hp = clampf(max_hp * hp_pct, 1.0, max_hp)
		shield = clampf(max_shield * sh_pct, 0.0, max_shield)
		ammo = mini(ammo, max_ammo)

	GameManager.character_switched.emit(char_id)
	GameManager.hp_changed.emit(hp, max_hp, shield, max_shield)
	GameManager.energy_changed.emit(energy, max_energy)
	GameManager.overdrive_changed.emit(overdrive_mode, overdrive_charges, overdrive_max_charges)

func refresh_chip_bonuses() -> void:
	var base_mag: int = 46 if SaveManager.has_chip("hoshino_prism_split") else 30
	if SaveManager.has_archetype_synergy("弹幕爆破"):
		base_mag = int(roundf(float(base_mag) * 1.25))
	max_ammo = maxi(6, int(roundf(float(base_mag) * 0.60))) if SaveManager.has_chip("hoshino_scatter_shotgun") else base_mag
	ammo = max_ammo
	if char_id == "ryan":
		max_hp = (BASE_HP_RYAN + SaveManager.get_bonus_hp()) * (0.80 if SaveManager.has_chip("ryan_thorn_blood_pact") else 1.0)
		max_shield = BASE_SHIELD_RYAN + SaveManager.get_bonus_shield() + (25.0 if SaveManager.has_archetype_synergy("深渊血契") else 0.0)
		hp = minf(hp, max_hp)
		GameManager.hp_changed.emit(hp, max_hp, shield, max_shield)
	if char_id == "hoshino":
		max_hp = BASE_HP_HOSHINO + SaveManager.get_bonus_hp()
		max_shield = BASE_SHIELD_HOSHINO + SaveManager.get_bonus_shield() + (40.0 if SaveManager.has_chip("hoshino_nano_barrier") else 0.0)
		hp = minf(hp, max_hp)
		GameManager.hp_changed.emit(hp, max_hp, shield, max_shield)

	if SaveManager.has_chip("hoshino_nano_barrier") and not _applied_instant_chips.has("hoshino_nano_barrier"):
		_applied_instant_chips["hoshino_nano_barrier"] = true
		if char_id == "hoshino":
			shield = minf(max_shield, shield + 40.0)
			GameManager.hp_changed.emit(hp, max_hp, shield, max_shield)

	if SaveManager.has_chip("ryan_abyss_resonance") and not _applied_instant_chips.has("ryan_abyss_resonance"):
		_applied_instant_chips["ryan_abyss_resonance"] = true
		if siege_cannon_timer <= 0.0 and abyss_ult_timer <= 0.0:
			add_energy(35.0, true)

	if SaveManager.has_chip("hoshino_cannon_overclock") and not _applied_instant_chips.has("hoshino_cannon_overclock"):
		_applied_instant_chips["hoshino_cannon_overclock"] = true
		if siege_cannon_timer <= 0.0 and abyss_ult_timer <= 0.0:
			add_energy(35.0, true)

	if SaveManager.has_chip("hoshino_arc_conductor") and not _applied_instant_chips.has("hoshino_arc_conductor"):
		_applied_instant_chips["hoshino_arc_conductor"] = true
		_grant_overdrive_for("hoshino", "E", 30)

	if SaveManager.has_chip("hoshino_heavy_arsenal") and not _applied_instant_chips.has("hoshino_heavy_arsenal"):
		_applied_instant_chips["hoshino_heavy_arsenal"] = true
		_grant_overdrive_for("hoshino", "R", 20)

func _grant_overdrive_for(target_cid: String, mode: String, base_charges: int) -> void:
	var final_mode: String = mode
	if target_cid == "ryan":
		# 剑士绝对禁止出现“电弧过载 [E]”，补给箱映射为剑气波 [B] / 烈焰斩魄 [F]
		final_mode = "F" if mode == "R" else "B"
	var mult: float = 1.65 if (target_cid == "hoshino" and SaveManager.has_chip("hoshino_heavy_arsenal")) else 1.0
	var max_c: int = int(roundf(float(base_charges) * mult))
	_char_od_mode[target_cid] = final_mode
	_char_od_max[target_cid] = max_c
	_char_od_charges[target_cid] = max_c
	if target_cid == char_id:
		overdrive_mode = final_mode
		overdrive_max_charges = max_c
		overdrive_charges = max_c
		GameManager.overdrive_changed.emit(overdrive_mode, overdrive_charges, overdrive_max_charges)

func grant_overdrive(mode: String, base_charges: int) -> void:
	_grant_overdrive_for(char_id, mode, base_charges)
	AudioSynth.play_sfx("powerup", 0.98, 1.06, -2.0)
	VfxManager.spawn_pixelfx("cyber_warp", global_position, 1.85)

func _consume_overdrive(cost: int) -> void:
	if overdrive_charges <= 0:
		return
	overdrive_charges = maxi(0, overdrive_charges - cost)
	if overdrive_charges == 0:
		overdrive_mode = ""
	_char_od_mode[char_id] = overdrive_mode
	_char_od_charges[char_id] = overdrive_charges
	GameManager.overdrive_changed.emit(overdrive_mode, overdrive_charges, overdrive_max_charges)

func on_hoshino_bullet_hit() -> void:
	if char_id != "hoshino" or not SaveManager.has_chip("hoshino_nano_barrier"):
		return
	_hit_shield_counter += 1
	if _hit_shield_counter >= 4:
		_hit_shield_counter = 0
		if hp < max_hp:
			apply_leech_heal(4.0)
		else:
			shield = minf(max_shield, shield + 6.0)
			GameManager.hp_changed.emit(hp, max_hp, shield, max_shield)

func consume_weakpoint_hit(target_id: int, target_pos: Vector2) -> bool:
	if target_id != _wp_target_id:
		_wp_target_id = target_id
		_wp_stacks = 1
		return false
	_wp_stacks += 1
	if _wp_stacks >= 5:
		_wp_stacks = 0
		VfxManager.spawn_pixelfx("crit_burst", target_pos + Vector2(0.0, -48.0), 2.15, facing < 0.0, 0.0, Color(1.5, 0.38, 0.52, 1.0))
		AudioSynth.play_sfx("sword_hit_heavy", 1.18, 1.28, -4.0)
		return true
	return false

func apply_leech_heal(amount: float) -> void:
	var eff_amt: float = amount * (2.0 if (char_id == "ryan" and SaveManager.has_chip("ryan_thorn_blood_pact")) else 1.0)
	if hp < max_hp:
		hp = minf(max_hp, hp + eff_amt)
	else:
		shield = minf(max_shield, shield + eff_amt)
	if _leech_vfx_cd <= 0.0:
		_leech_vfx_cd = 0.22
		VfxManager.spawn_pixelfx("fx_leech_heal", global_position, 1.65)
	GameManager.hp_changed.emit(hp, max_hp, shield, max_shield)

## 开启星野大招【远古粒子炮】部署态：炮台原地自主充能轰击，仅赋予入场 2.0s 短暂无敌，不锁定星野正常走动、跳跃与射击
func start_siege_cannon_stance(duration: float = 9.0) -> void:
	siege_cannon_timer = duration
	siege_recoil_jitter = 0.0
	# 远古粒子炮脱手自主轰击，保留入场瞬间短暂无敌保护且不锁定角色移动与射击
	invuln_timer = maxf(invuln_timer, 2.0)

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
		if (char_id == "ryan" and SaveManager.has_chip("ryan_abyss_resonance")) or (char_id == "hoshino" and SaveManager.has_chip("hoshino_cannon_overclock")):
			ult_buff_timer = 7.0
		GameManager.energy_changed.emit(energy, max_energy)
		invuln_timer = 1.8
		ultimate_requested.emit(char_id, global_position, facing)
		return

	if is_dashing:
		if Input.is_action_just_pressed("attack"):
			_dash_attack_buffer = 0.14
		if Input.is_action_just_pressed("skill"):
			var can_buf_skill: bool = can_throw_emp() if char_id == "hoshino" else (skill_cooldown <= 0.0)
			if can_buf_skill:
				_dash_skill_buffer = 0.14
	else:
		var skill_ready: bool = can_throw_emp() if char_id == "hoshino" else (skill_cooldown <= 0.0)
		if (_dash_skill_buffer > 0.0 or Input.is_action_just_pressed("skill")):
			_dash_skill_buffer = 0.0
			if skill_ready:
				_activate_signature_skill()

	if Input.is_action_just_pressed("dash") and dash_cooldown <= 0.0 and not is_dashing:
		_start_dash()

	var pending_hoshino_shot_cd: float = -1.0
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
		if char_id == "ryan":
			# 雷恩近战劈砍需先施加突进速度，故在 move_and_slide() 之前执行
			_process_ryan_melee(delta)
		elif _can_hoshino_fire_gun_now():
			if SaveManager.has_chip("hoshino_charge_railgun") and overdrive_charges <= 0:
				_rail_charge = minf(1.0, _rail_charge + delta / 0.85)
			else:
				# 星野射击先预锁本帧后坐力与开火动作计时器，待 move_and_slide() 与动画刷新后再取精确枪口坐标生成激光/弹道
				pending_hoshino_shot_cd = _compute_next_hoshino_fire_cooldown()
				recoil_offset = 3.0 if (overdrive_charges > 0 and overdrive_mode == "R") else 2.0
				_gun_anim_duration = maxf(0.11, pending_hoshino_shot_cd)
				_gun_anim_timer = _gun_anim_duration
				if emp_state != EmpState.WINDUP:
					emp_throw_anim_timer = 0.0
		elif char_id == "hoshino" and _rail_charge > 0.0:
			var rc_val := _rail_charge
			_rail_charge = 0.0
			var c_rg := VfxManager.get_canvas()
			if c_rg != null:
				_fire_hoshino_rail_or_tap(c_rg, rc_val)

	external_gravity_y = 0.0
	under_gravity_anchor = false

	var saved_vx := velocity.x
	if is_on_floor() and absf(conveyor_speed_x) > 1.0 and not is_dashing:
		velocity.x += conveyor_speed_x
	move_and_slide()
	if is_on_floor() and absf(conveyor_speed_x) > 1.0 and not is_dashing:
		velocity.x = saved_vx
	conveyor_speed_x = 0.0

	# 必须在 move_and_slide() 之后更新精灵帧并同步枪口锚点，确保星野开火坐标与本帧渲染画面零帧延迟对齐
	_update_forge_sprite_animation(delta)
	_sync_hoshino_muzzle_anchor()
	if pending_hoshino_shot_cd > 0.0:
		_execute_hoshino_gun_shot(pending_hoshino_shot_cd)
	_sync_active_gun_vfx_to_muzzle()
	_update_visual_shaders_and_tint(delta)

func _update_timers(delta: float) -> void:
	if dash_cooldown > 0.0:
		dash_cooldown -= delta
	if _dash_attack_buffer > 0.0:
		_dash_attack_buffer -= delta
	if _dash_skill_buffer > 0.0:
		_dash_skill_buffer -= delta
	if skill_cooldown > 0.0:
		skill_cooldown = maxf(0.0, skill_cooldown - delta)
	if emp_chain_cd > 0.0:
		emp_chain_cd = maxf(0.0, emp_chain_cd - delta)
	if char_id == "hoshino":
		_ryan_skill_cd = maxf(0.0, _ryan_skill_cd - delta)
		emp_reload_timer = skill_cooldown
		if emp_charges <= 0 and skill_cooldown <= 0.0:
			emp_charges = EMP_MAX_CHARGES
			emp_state = EmpState.IDLE
	else:
		_ryan_skill_cd = skill_cooldown
		if emp_reload_timer > 0.0:
			emp_reload_timer = maxf(0.0, emp_reload_timer - delta)
			if emp_reload_timer <= 0.0 and emp_charges <= 0:
				emp_charges = EMP_MAX_CHARGES
	if backflip_spin_timer > 0.0:
		backflip_spin_timer = maxf(0.0, backflip_spin_timer - delta)
	if emp_throw_anim_timer > 0.0:
		emp_throw_anim_timer = maxf(0.0, emp_throw_anim_timer - delta)
	_update_emp_state_machine(delta)
	if siege_cannon_timer > 0.0:
		siege_cannon_timer = maxf(0.0, siege_cannon_timer - delta)
	if abyss_ult_timer > 0.0:
		abyss_ult_timer -= delta
	if _gun_anim_timer > 0.0:
		_gun_anim_timer -= delta
	if _leech_vfx_cd > 0.0:
		_leech_vfx_cd -= delta
	if ult_buff_timer > 0.0:
		ult_buff_timer -= delta
	if _cryo_dash_buff_t > 0.0:
		_cryo_dash_buff_t -= delta
	if _chrono_bullet_time > 0.0:
		_chrono_bullet_time = maxf(0.0, _chrono_bullet_time - delta)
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
			if SaveManager.has_chip("hoshino_quick_magazine"):
				_quick_mag_crits = 6
			if char_id == "hoshino" and SaveManager.has_chip("hoshino_scatter_shotgun"):
				VfxManager.spawn_sparks(global_position + Vector2(facing * 48.0, -48.0), Color(1.0, 0.56, 0.22), 12, 1.0)
				for en in get_tree().get_nodes_in_group("enemies"):
					if is_instance_valid(en) and en is Node2D and en.has_method("take_damage"):
						var dx_r: float = ((en as Node2D).global_position.x - global_position.x) * facing
						if dx_r >= -20.0 and dx_r <= 210.0 and absf((en as Node2D).global_position.y - global_position.y) <= 120.0:
							en.take_damage(int(18.0 * _get_total_dmg_mult()), Vector2(facing * 420.0, -140.0), false, 0.24, 26.0, true, global_position.x)
	if shield_regen_delay > 0.0:
		shield_regen_delay -= delta
	elif shield < max_shield and hp > 0.0:
		shield = minf(max_shield, shield + 6.2 * delta)
		GameManager.hp_changed.emit(hp, max_hp, shield, max_shield)

func _get_total_dmg_mult() -> float:
	var m := SaveManager.get_damage_multiplier()
	if ult_buff_timer > 0.0:
		m *= 1.30
	if char_id == "ryan" and SaveManager.has_chip("ryan_thorn_blood_pact"):
		m *= 1.35
	if char_id == "ryan" and SaveManager.has_archetype_synergy("深渊血契"):
		m *= 1.15
	return m

func _roll_crit(base_chance: float) -> bool:
	return randf() < (base_chance + SaveManager.get_bonus_crit_rate())

func _activate_signature_skill() -> void:
	if char_id == "hoshino":
		if not can_throw_emp():
			return
	else:
		skill_cooldown = skill_max_cd
	melee_state = 0
	var canvas := VfxManager.get_canvas()

	if char_id == "ryan":
		is_super_armor = true
		rising_dragon_timer = 0.30
		velocity = Vector2(facing * 420.0, -565.0)
		AudioSynth.play_sfx("player_sword_swing", 0.80, 0.92, -1.0)
		AudioSynth.play_sfx("emp_blast", 1.15, 1.28, -4.0)

		var has_soul_pillar: bool = SaveManager.has_chip("ryan_soul_judgment_pillar")
		var has_magma_chip: bool = SaveManager.has_chip("ryan_magma_fissure")

		var slash := PlasmaSlashVfx.new()
		slash.facing = facing
		slash.combo_stage = 2
		slash.radius = 155.0
		if not has_soul_pillar:
			slash.element_mode = "fire"
		slash.global_position = global_position + Vector2(facing * 24.0, -58.0)
		if canvas:
			canvas.add_child(slash)
		if not has_soul_pillar:
			var magma_hdr := Color(1.42, 0.46, 0.14, 0.96)
			VfxManager.spawn_pixelfx("skill_ground_slam", global_position, 1.95, facing < 0.0, 0.0, magma_hdr)
			VfxManager.spawn_pixelfx("ryan_uppercut", global_position, 2.5, facing < 0.0, 0.0, magma_hdr)
			AudioSynth.play_sfx("explode", 0.68, 0.78, -4.5)
		else:
			VfxManager.spawn_pixelfx("skill_ground_slam", global_position, 1.95, facing < 0.0)
			VfxManager.spawn_pixelfx("skill_rising_pillar", global_position + Vector2(facing * 36.0, 4.0), 2.15, facing < 0.0)
			VfxManager.spawn_pixelfx("ryan_uppercut", global_position, 2.5, facing < 0.0)

		var box := Rect2(
			global_position.x + (-30.0 if facing > 0.0 else -205.0),
			global_position.y - 195.0,
			235.0,
			210.0
		)
		var parry_grow: float = 72.0 if SaveManager.has_chip("ryan_parry_judgment") else 38.0
		var did_parry: bool = _sweep_active_parry(box.grow(parry_grow))
		if did_parry and SaveManager.has_chip("ryan_thunder_counter_flash"):
			_thunder_counter_charges = 3
			_thunder_counter_target = _last_parried_enemy
		if did_parry and SaveManager.has_chip("ryan_parry_judgment"):
			skill_cooldown = 0.0
			if canvas:
				TacticalProjectiles.spawn_ryan_judgment_pillar(canvas, global_position + Vector2(facing * 105.0, 0.0), int(115.0 * _get_total_dmg_mult()), self)

		var dmg := int(145.0 * _get_total_dmg_mult())
		var hit_any := false
		var hit_enemy := false
		for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
			if is_instance_valid(node) and node is Node2D and node.has_method("take_damage"):
				var raw_p := (node as Node2D).global_position
				var p := raw_p + Vector2(0, -45)
				if box.has_point(p) or box.has_point(raw_p):
					node.take_damage(dmg, Vector2(facing * 180.0, -500.0), true, 0.42, 165.0, true, global_position.x)
					hit_any = true
					if not node.is_in_group("destructibles"):
						hit_enemy = true
					if SaveManager.has_chip("ryan_blood_thirst") and not node.is_in_group("destructibles"):
						apply_leech_heal(5.0)
		if canvas:
			if has_soul_pillar:
				TacticalProjectiles.spawn_ryan_soul_pillar(canvas, global_position + Vector2(facing * 120.0, 0.0), int(28.0 * _get_total_dmg_mult()), self)
			else:
				var zone_dmg: int = int(82.0 * _get_total_dmg_mult()) if has_magma_chip else int(48.0 * _get_total_dmg_mult())
				TacticalProjectiles.spawn_ryan_magma_eruption(canvas, global_position, facing, zone_dmg, self, has_magma_chip)
				GameManager.trigger_hitstop(0.08, 0.03)
				GameManager.request_shake(14.5, 0.25)
		if canvas and SaveManager.has_chip("ryan_phantom_clone"):
			TacticalProjectiles.spawn_ryan_phantom_clone(canvas, global_position, facing, int(74.0 * _get_total_dmg_mult()), 210.0, self)
		if hit_enemy:
			add_energy(15.0)
		if hit_any:
			GameManager.trigger_hitstop(0.12, 0.02)
			GameManager.request_shake(13.0, 0.22)
	else:
		emp_charges = maxi(0, emp_charges - 1)
		emp_chain_cd = EMP_CHAIN_INTERVAL
		if emp_charges <= 0:
			# 4颗连续扔完后进入较慢的 8.5s 恢复冷却（时空轨道 2件共鸣 -20%）
			var emp_cd: float = EMP_RELOAD_COOLDOWN * (0.80 if SaveManager.has_archetype_synergy("时空轨道") else 1.0)
			skill_cooldown = emp_cd
			emp_reload_timer = emp_cd
		else:
			skill_cooldown = 0.0
		if SaveManager.has_chip("hoshino_orbital_beacon") and canvas != null:
			var best_b: Node2D = null
			var best_e: Node2D = null
			var best_d := 900.0
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e is Node2D and e.get("is_dead_ragdoll") != true:
					if e.get("is_boss") == true:
						best_b = e as Node2D
						break
					var d := (e as Node2D).global_position.distance_to(global_position)
					if d < best_d:
						best_d = d
						best_e = e as Node2D
			var target_node: Node2D = best_b if best_b != null else best_e
			var strike_pos: Vector2 = target_node.global_position if target_node != null else (global_position + Vector2(facing * 260.0, 0.0))
			TacticalProjectiles.spawn_hoshino_orbital_beacon(canvas, strike_pos, best_b, int(195.0 * _get_total_dmg_mult()), self)
			emp_throw_anim_timer = EMP_THROW_ANIM_SEC
			return
		invuln_timer = maxf(invuln_timer, 0.22)
		emp_state = EmpState.WINDUP
		emp_windup_timer = EMP_WINDUP_SEC
		emp_throw_anim_timer = EMP_THROW_ANIM_SEC
		emp_state_watchdog = 0.45
		_pending_emp_dmg = int(56.0 * _get_total_dmg_mult())
		AudioSynth.play_sfx("dash", 1.30, 1.45, -5.0)
		var hand_glow := EmpHandChargeVfx.new()
		hand_glow.position = Vector2(-facing * 12.0, -52.0)
		add_child(hand_glow)
		VfxManager.spawn_sparks(global_position + Vector2(-facing * 12.0, -52.0), Color(0.18, 0.96, 1.0), 5, 0.60)


## 判断星野当前是否处于手雷前摇或连掷最小出手间隔内
func is_emp_busy() -> bool:
	return emp_state == EmpState.WINDUP or emp_chain_cd > 0.0


## 判断当前是否允许投掷下一颗 EMP 手雷（须仍有余弹、未在前摇/连掷间隔、且全额冷却已结束）
func can_throw_emp() -> bool:
	return emp_charges > 0 and emp_chain_cd <= 0.0 and emp_state != EmpState.WINDUP and skill_cooldown <= 0.0


## 驱动星野 EMP 手雷投掷前摇超时与冷却恢复状态机
func _update_emp_state_machine(delta: float) -> void:
	if emp_state == EmpState.WINDUP:
		emp_windup_timer -= delta
		emp_state_watchdog -= delta
		if emp_windup_timer <= 0.0 or emp_state_watchdog <= 0.0:
			_release_pending_emp_grenade()
	elif emp_state == EmpState.COOLDOWN:
		if skill_cooldown <= 0.0 and emp_charges > 0:
			emp_state = EmpState.IDLE


## 释放当前蓄力完成的贴地前滚 EMP 手雷（地面出手直接贴地前滚，空中出手向下快速落至地面再滚行；连续掷完4颗后切换为慢速充能冷却）
func _release_pending_emp_grenade() -> void:
	if emp_state != EmpState.WINDUP:
		return
	var canvas := VfxManager.get_canvas()
	var on_ground: bool = is_on_floor()
	var ground_y: float = global_position.y
	var release_pos: Vector2 = global_position + Vector2(facing * 28.0, -TacticalProjectiles.EmpGrenadeNode.GROUND_CLEARANCE if on_ground else -28.0)
	var launch_vel: Vector2 = Vector2(facing * EMP_GROUND_SPEED, 0.0 if on_ground else 220.0)
	recoil_offset = -1.5
	AudioSynth.play_sfx("dash", 1.12, 1.24, -3.5)

	if canvas != null:
		var arc := EmpThrowCrescentVfx.new()
		arc.facing_dir = facing
		arc.global_position = global_position + Vector2(facing * 22.0, -34.0)
		canvas.add_child(arc)
		VfxManager.spawn_sparks(release_pos, Color(0.16, 0.98, 1.0), 8, 0.78)

		var has_cluster := SaveManager.has_chip("hoshino_emp_cluster")
		var g := TacticalProjectiles.spawn_emp_grenade(
			canvas,
			release_pos,
			launch_vel,
			_pending_emp_dmg,
			620.0,
			self,
			has_cluster,
			has_cluster
		)
		if is_instance_valid(g) and on_ground:
			g.grounded = true
			g._current_surface_y = ground_y
		active_emp_grenade = g

	emp_state = EmpState.COOLDOWN if emp_charges <= 0 else EmpState.IDLE


func _on_emp_grenade_detonated(_world_pos: Vector2) -> void:
	pass


func _on_emp_explosion_finished() -> void:
	pass

func _start_dash() -> void:
	var canvas := VfxManager.get_canvas()
	if char_id == "hoshino":
		if SaveManager.has_chip("hoshino_dash_mines") and canvas:
			TacticalProjectiles.spawn_phantom_echo_mine(canvas, global_position + Vector2(-16.0, -36.0), int(48.0 * _get_total_dmg_mult()), self)
			TacticalProjectiles.spawn_phantom_echo_mine(canvas, global_position + Vector2(16.0, -36.0), int(48.0 * _get_total_dmg_mult()), self)
			_cryo_dash_buff_t = 1.2
		if SaveManager.has_chip("hoshino_quick_magazine"):
			ammo = max_ammo
			reload_timer = 0.0
			_quick_mag_crits = 6
		if SaveManager.has_chip("hoshino_chrono_circuit"):
			_chrono_bullet_time = 2.2
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e.has_method("apply_slow"):
					e.call("apply_slow", 0.50, 2.0)
	elif char_id == "ryan" and SaveManager.has_chip("ryan_triple_afterimage") and canvas:
		for ai_i in range(3):
			TacticalProjectiles.spawn_ryan_afterimage_slash(canvas, global_position + Vector2(facing * float(ai_i) * 34.0, 0.0), 0.40 + float(ai_i) * 0.08, int(58.0 * _get_total_dmg_mult()), self)

	is_dashing = true
	dash_timer = 0.17
	_dash_start_pos = global_position
	_dash_reset_combo_done = false
	_ryan_iaido_hit_ids.clear()
	var base_cd := 0.48 if char_id == "hoshino" else 0.62
	if char_id == "hoshino" and SaveManager.has_chip("hoshino_dash_mines"):
		base_cd *= 0.70
	elif char_id == "ryan" and SaveManager.has_chip("ryan_iaido_flash"):
		base_cd *= 0.75
	if char_id == "ryan" and SaveManager.has_archetype_synergy("残影居合"):
		base_cd *= 0.85
	dash_cooldown = base_cd
	invuln_timer = maxf(invuln_timer, 0.25) # 取较大值：冲刺不得砍短大招/登场等长无敌
	melee_state = 0
	is_super_armor = false
	var input_x := Input.get_axis("move_left", "move_right")
	if absf(input_x) > 0.1:
		facing = signf(input_x)
	velocity = Vector2(facing * (740.0 if char_id == "hoshino" else 640.0), 0.0)
	AudioSynth.play_sfx("dash", 0.95, 1.1, -4.0)
	VfxManager.spawn_pixelfx("fx_dash", global_position + Vector2(-facing * 14.0, -12.0), 1.75, facing < 0.0, 0.0, Color(0.86, 1.14, 1.26, 1.0))
	VfxManager.spawn_sparks(global_position + Vector2(0, -32), VfxManager.COLOR_TECH_CYAN, 8, 0.85)

func _process_dash(delta: float) -> void:
	dash_timer -= delta
	dash_ghost_accum += delta
	if dash_ghost_accum >= 0.032:
		dash_ghost_accum = 0.0
		var tint := Color(0.0, 0.94, 1.0, 0.58) if char_id == "hoshino" else Color(1.0, 0.18, 0.58, 0.58)
		VfxManager.spawn_afterimage(_get_rig_sprites(), tint)
	if char_id == "ryan" and SaveManager.has_chip("ryan_triple_afterimage") and not _dash_reset_combo_done:
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and e is Node2D and e.get("is_dead_ragdoll") != true:
				if (e as Node2D).global_position.distance_to(global_position) <= 84.0:
					combo_step = 0
					_dash_reset_combo_done = true
					break
	if char_id == "ryan" and SaveManager.has_chip("ryan_iaido_flash"):
		for e in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
			if is_instance_valid(e) and e is Node2D and e.has_method("take_damage"):
				var eid := e.get_instance_id()
				if not _ryan_iaido_hit_ids.has(eid):
					var ep := (e as Node2D).global_position + Vector2(0.0, -42.0)
					if ep.distance_to(global_position + Vector2(0.0, -42.0)) <= 92.0:
						_ryan_iaido_hit_ids[eid] = true
						e.take_damage(int(64.0 * _get_total_dmg_mult()), Vector2(facing * 240.0, -140.0), true, 0.18, 42.0, true, global_position.x)
						VfxManager.spawn_pixelfx("crit_burst", ep, 1.9, facing < 0.0)
	if dash_timer <= 0.0:
		is_dashing = false
		velocity.x *= 0.45
		if char_id == "ryan" and SaveManager.has_chip("ryan_iaido_flash"):
			var c_ia := VfxManager.get_canvas()
			if c_ia:
				TacticalProjectiles.spawn_ryan_iaido_trace(c_ia, _dash_start_pos + Vector2(0.0, -46.0), global_position + Vector2(0.0, -46.0))
			AudioSynth.play_sfx("sword_slash_2", 1.12, 1.25, -3.0)

func _process_movement(delta: float) -> void:
	var max_jumps: int = 3 if (char_id == "hoshino" and SaveManager.has_chip("hoshino_dash_mines")) else 2
	if is_on_floor():
		coyote_timer = 0.11
		jumps_left = max_jumps
	else:
		var coyote_was_active := coyote_timer > 0.0
		coyote_timer -= delta
		if coyote_was_active and coyote_timer <= 0.0:
			# 土狼过期未起跳（走下平台）：地面跳视为已用掉，只剩空中跳，与地面起跳扣减一致
			jumps_left = mini(jumps_left, max_jumps - 1)
		var eff_grav := GRAVITY
		if absf(external_gravity_y) > 1.0 and not under_gravity_anchor:
			eff_grav = external_gravity_y
		velocity.y = clampf(velocity.y + eff_grav * delta, -540.0, 960.0)
	if external_gravity_y < -10.0 and not under_gravity_anchor and is_on_floor():
		velocity.y = -220.0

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
	var move_spd: float = (445.0 if _cryo_dash_buff_t > 0.0 else 360.0) if char_id == "hoshino" else 300.0
	if char_id == "hoshino" and _rail_charge > 0.01:
		move_spd *= 0.50

	if char_id == "ryan" and melee_state != 0:
		if absf(input_x) > 0.05:
			if melee_state == 1:
				facing = signf(input_x)
			velocity.x = move_toward(velocity.x, input_x * move_spd, 2500.0 * delta)
		else:
			velocity.x = 0.0
	else:
		if absf(input_x) > 0.05:
			velocity.x = move_toward(velocity.x, input_x * move_spd, 2500.0 * delta)
			if not (not GameManager.is_touch_mobile_mode() and char_id == "hoshino" and Input.is_action_pressed("attack") and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
				facing = signf(input_x)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 2700.0 * delta)

	if not GameManager.is_touch_mobile_mode() and char_id == "hoshino" and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var mouse_dx := get_global_mouse_position().x - global_position.x
		if absf(mouse_dx) > 12.0:
			facing = signf(mouse_dx)

func _process_combat(delta: float) -> void:
	if char_id == "ryan":
		_process_ryan_melee(delta)
	else:
		_process_hoshino_gun(delta)

func _process_ryan_melee(delta: float) -> void:
	var low_hp_blood: bool = SaveManager.has_chip("ryan_thorn_blood_pact") and (hp / maxf(1.0, max_hp)) < 0.30
	var spd_factor: float = (0.70 if SaveManager.has_chip("ryan_whirlwind_slash") else 1.0) * (0.78 if ult_buff_timer > 0.0 else 1.0) * (0.714 if low_hp_blood else 1.0)
	if melee_state == 0 and SaveManager.has_chip("ryan_gravity_collapse"):
		if Input.is_action_pressed("attack"):
			_gravity_charge_t += delta
			if _gravity_charge_t >= 0.20:
				is_super_armor = true
			return
		elif _gravity_charge_t > 0.0:
			var held_t := _gravity_charge_t
			_gravity_charge_t = 0.0
			is_super_armor = false
			if held_t >= 0.36:
				var cg := VfxManager.get_canvas()
				if cg != null:
					TacticalProjectiles.spawn_ryan_gravity_collapse(cg, global_position + Vector2(facing * 88.0, -44.0), int(68.0 * _get_total_dmg_mult()), self)
				return
			_dash_attack_buffer = 0.08
	if melee_state == 0:
		if _dash_attack_buffer > 0.0 or Input.is_action_just_pressed("attack") or Input.is_action_pressed("attack"):
			_dash_attack_buffer = 0.0
			var melee_in_x := Input.get_axis("move_left", "move_right")
			if absf(melee_in_x) > 0.05:
				facing = signf(melee_in_x)
			else:
				velocity.x = 0.0
			combo_step = (combo_step % 3) + 1
			combo_reset_timer = 1.1
			melee_state = 1
			is_super_armor = true
			melee_timer = (0.11 if combo_step < 3 else 0.16) * spd_factor
			_melee_phase_total = melee_timer
			var slash_sfx: String = "sword_slash_%d" % combo_step
			AudioSynth.play_sfx(slash_sfx, 0.97, 1.04, -2.0 if combo_step < 3 else -0.8)
	elif melee_state == 1:
		melee_timer -= delta
		if melee_timer <= 0.0:
			_execute_ryan_slash()
			melee_state = 2
			melee_timer = (0.15 if combo_step < 3 else 0.24) * spd_factor
			_melee_phase_total = melee_timer
	elif melee_state == 2:
		melee_timer -= delta
		if melee_timer <= 0.0:
			melee_state = 0
			is_super_armor = false

func _execute_ryan_slash() -> void:
	var low_hp_blood: bool = SaveManager.has_chip("ryan_thorn_blood_pact") and (hp / maxf(1.0, max_hp)) < 0.30
	var size_mult: float = 1.30 if low_hp_blood else 1.0
	var thunder_flash_now: bool = false
	if SaveManager.has_chip("ryan_thunder_counter_flash") and _thunder_counter_charges > 0:
		var t_node: Node2D = _thunder_counter_target if (is_instance_valid(_thunder_counter_target) and _thunder_counter_target.get("is_dead_ragdoll") != true) else null
		if t_node == null:
			var bd := 640.0
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e is Node2D and e.get("is_dead_ragdoll") != true:
					var dd := (e as Node2D).global_position.distance_to(global_position)
					if dd < bd:
						bd = dd
						t_node = e as Node2D
		if t_node != null:
			_thunder_counter_charges -= 1
			thunder_flash_now = true
			invuln_timer = maxf(invuln_timer, 0.16)
			var old_pos := global_position
			var behind_dir := 1.0 if t_node.global_position.x >= old_pos.x else -1.0
			global_position = Vector2(t_node.global_position.x + behind_dir * 72.0, t_node.global_position.y)
			facing = -behind_dir
			var ct := VfxManager.get_canvas()
			if ct:
				TacticalProjectiles.spawn_ryan_iaido_trace(ct, old_pos + Vector2(0.0, -44.0), global_position + Vector2(0.0, -44.0))
			VfxManager.spawn_pixelfx("chain_zap", t_node.global_position + Vector2(0.0, -44.0), 2.1)

	if absf(Input.get_axis("move_left", "move_right")) <= 0.05:
		velocity.x = 0.0
	if absf(velocity.x) > 5.0 or thunder_flash_now:
		VfxManager.spawn_afterimage(_get_rig_sprites(), Color(1.0, 0.08, 0.24, 0.72) if low_hp_blood else Color(1.0, 0.15, 0.55, 0.65))

	var frostfire_on: bool = SaveManager.has_chip("ryan_frostfire_blades")
	var cur_elem: String = _blade_element if frostfire_on else ""
	if frostfire_on:
		_blade_element = "fire" if _blade_element == "ice" else "ice"

	var canvas := VfxManager.get_canvas()
	var slash := PlasmaSlashVfx.new()
	slash.facing = facing
	slash.combo_stage = combo_step
	slash.element_mode = cur_elem
	slash.radius = (110.0 if combo_step < 3 else 148.0) * size_mult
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

	# 1. 引力断空剑域：前两段挥刀将前方小怪牵引聚拢至刀锋!
	if combo_step < 3 and SaveManager.has_chip("ryan_gravity_vortex"):
		var gather_x := global_position.x + facing * 82.0
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and e is Node2D and e.get("is_boss") != true:
				var dx_pull: float = ((e as Node2D).global_position.x - global_position.x) * facing
				if dx_pull > -20.0 and dx_pull < 320.0 and absf((e as Node2D).global_position.y - global_position.y) < 120.0:
					(e as Node2D).global_position.x = move_toward((e as Node2D).global_position.x, gather_x, 96.0)

	# 2. 绯红裂空剑气 / 深渊大招狂暴期：普攻额外斩出穿透剑气波
	if canvas and (SaveManager.has_chip("ryan_crimson_wave") or (SaveManager.has_chip("ryan_abyss_resonance") and ult_buff_timer > 0.0)):
		var cw := PulseBullet.new()
		cw.global_position = global_position + Vector2(facing * 38.0, -54.0)
		cw.direction = Vector2(facing, 0.0)
		cw.speed = 940.0
		cw.weapon_mode = "SWORD_BEAM"
		cw.pierce_left = 3
		cw.bypass_shield = true
		cw.stance_damage = 22.0
		cw.damage = int(32.0 * _get_total_dmg_mult())
		cw.trigger_leech = SaveManager.has_chip("ryan_blood_thirst")
		cw.owner_player = self
		canvas.add_child(cw)

	# 3. 疾风回天剑舞 & 残影双生剑魂 & 双生绯红旋涡：第3段重劈附加派生特效
	if combo_step == 3 and canvas:
		if SaveManager.has_chip("ryan_twin_crimson_vortex"):
			TacticalProjectiles.spawn_ryan_twin_vortex(canvas, global_position, facing, int(24.0 * _get_total_dmg_mult()), self)
		if SaveManager.has_chip("ryan_whirlwind_slash"):
			TacticalProjectiles.spawn_ryan_whirlwind(canvas, global_position + Vector2(0.0, -48.0), int(58.0 * _get_total_dmg_mult()), self)
		if SaveManager.has_chip("ryan_phantom_clone"):
			TacticalProjectiles.spawn_ryan_phantom_clone(canvas, global_position, facing, int(68.0 * _get_total_dmg_mult()), 195.0, self)

	if overdrive_charges > 0 and canvas:
		_fire_ryan_overdrive_wave(canvas)
		_consume_overdrive(2)

	var reach_x: float = (158.0 if combo_step < 3 else 215.0) * size_mult
	var hit_box := Rect2(
		global_position.x + (-22.0 if facing > 0.0 else -reach_x),
		global_position.y - 148.0 * size_mult,
		reach_x + 22.0,
		164.0 * size_mult
	)
	var p_grow: float = 68.0 if SaveManager.has_chip("ryan_parry_judgment") else 36.0
	var parried_slash: bool = _sweep_active_parry(hit_box.grow(p_grow))
	if parried_slash and SaveManager.has_chip("ryan_thunder_counter_flash"):
		_thunder_counter_charges = 3
		_thunder_counter_target = _last_parried_enemy
	if parried_slash and SaveManager.has_chip("ryan_parry_judgment"):
		skill_cooldown = 0.0
		if canvas:
			TacticalProjectiles.spawn_ryan_judgment_pillar(canvas, global_position + Vector2(facing * 100.0, 0.0), int(115.0 * _get_total_dmg_mult()), self)

	var base_dmg: float = (44.0 if combo_step == 1 else (56.0 if combo_step == 2 else 94.0)) * _get_total_dmg_mult()
	if SaveManager.has_chip("ryan_blood_thirst") and (hp / maxf(1.0, max_hp)) < 0.60:
		base_dmg *= 1.25
	var stance_dmg: float = (38.0 if combo_step < 3 else 72.0) * (1.35 if SaveManager.has_chip("ryan_aegis_thorns") else 1.0) * (1.25 if SaveManager.has_archetype_synergy("天罚弹反") else 1.0)
	var hit_any: bool = false
	var any_crit: bool = false

	for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		var raw_epos: Vector2 = (node as Node2D).global_position
		var epos: Vector2 = raw_epos + Vector2(0.0, -44.0)
		if (hit_box.has_point(epos) or hit_box.has_point(raw_epos)) and node.has_method("take_damage"):
			var crit_bonus := 0.25 if SaveManager.has_chip("ryan_gravity_vortex") else 0.0
			var crit := true if thunder_flash_now else _roll_crit((0.32 if combo_step == 3 else 0.20) + crit_bonus)
			if crit:
				any_crit = true
			var exec_mult := 1.0
			if SaveManager.has_chip("ryan_execution_guillotine") and not node.is_in_group("destructibles"):
				var e_hp := float(node.get("hp"))
				var e_mhp := maxf(1.0, float(node.get("max_hp")))
				if e_hp / e_mhp <= 0.30:
					exec_mult = 2.35
					crit = true
					any_crit = true
			var crit_mult := 1.65 + (0.25 if SaveManager.has_archetype_synergy("绯红连斩") else 0.0)
			var final_dmg := int(base_dmg * (1.85 if thunder_flash_now else (crit_mult if crit else 1.0)) * exec_mult)
			var knock := Vector2(facing * (340.0 if combo_step < 3 else 560.0), -190.0 if combo_step >= 2 else -95.0)
			node.take_damage(final_dmg, knock, crit, 0.24, stance_dmg, true, global_position.x)
			if frostfire_on and not node.is_in_group("destructibles"):
				if cur_elem == "ice" and node.has_method("apply_frost_stack"):
					node.call("apply_frost_stack")
				elif cur_elem == "fire" and int(node.get("frost_stacks")) > 0:
					node.set("frost_stacks", 0)
					VfxManager.spawn_pixelfx("plasma_boom", epos, 2.0, false, 0.0, Color(1.5, 0.65, 0.25, 1.0))
					AudioSynth.play_sfx("missile_hit", 0.96, 1.1, -4.0)
					for fe in get_tree().get_nodes_in_group("enemies"):
						if is_instance_valid(fe) and fe is Node2D and fe.has_method("take_damage"):
							if ((fe as Node2D).global_position + Vector2(0.0, -44.0)).distance_to(epos) <= 115.0:
								fe.take_damage(int(85.0 * _get_total_dmg_mult()), Vector2(facing * 260.0, -160.0), true, 0.20, 48.0, true, epos.x)
			hit_any = true
			if not node.is_in_group("destructibles"):
				add_energy(9.0)
				if SaveManager.has_chip("ryan_blood_thirst"):
					apply_leech_heal(5.0)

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
	var leech := SaveManager.has_chip("ryan_blood_thirst")
	var spawn_origin := global_position + Vector2(facing * 36.0, -54.0)
	if overdrive_mode == "F":
		var fb := PulseBullet.new()
		fb.global_position = spawn_origin
		fb.direction = Vector2(facing, 0.0)
		fb.speed = 900.0
		fb.weapon_mode = "FLAME_BLADE"
		fb.bypass_shield = true
		fb.stance_damage = 55.0
		fb.damage = int(78.0 * dmg_mult)
		fb.trigger_leech = leech
		fb.owner_player = self
		canvas.add_child(fb)
	else:
		for ang_deg in [-13.0, 0.0, 13.0]:
			var b := PulseBullet.new()
			b.global_position = spawn_origin
			b.direction = Vector2(facing, 0.0).rotated(deg_to_rad(ang_deg))
			b.speed = 940.0
			b.weapon_mode = "SWORD_BEAM"
			b.pierce_left = 3
			b.bypass_shield = true
			b.stance_damage = 28.0
			b.damage = int(38.0 * dmg_mult)
			b.trigger_leech = leech
			b.owner_player = self
			canvas.add_child(b)

## 按 hoshino_forge 图集各帧逐像素实测偏移 (offset=[-288,-480], scale=1/3)，返回当前动画帧的精确枪口孔局部坐标
func _get_hoshino_frame_muzzle_local(anim_name: StringName, frame_idx: int) -> Vector2:
	match anim_name:
		&"idle":
			return Vector2(34.50, -68.00)
		&"run":
			const RUN_MUZZLES: Array[Vector2] = [
				Vector2(37.83, -62.33),
				Vector2(36.50, -61.67),
				Vector2(36.83, -62.83),
				Vector2(36.50, -65.83),
				Vector2(37.50, -62.17),
				Vector2(36.50, -61.67),
				Vector2(36.83, -62.83),
				Vector2(36.50, -65.83),
			]
			return RUN_MUZZLES[clampi(frame_idx, 0, RUN_MUZZLES.size() - 1)]
		&"jump":
			return Vector2(33.83, -73.33) if frame_idx <= 0 else Vector2(34.83, -62.67)
		&"dash":
			return Vector2(38.83, -49.50)
		&"attack_1":
			const ATK1_MUZZLES: Array[Vector2] = [
				Vector2(34.50, -68.33),
				Vector2(36.17, -68.33),
				Vector2(37.50, -68.33),
			]
			return ATK1_MUZZLES[clampi(frame_idx, 0, ATK1_MUZZLES.size() - 1)]
		&"attack_2":
			return Vector2(34.50, -68.33) if frame_idx <= 0 else Vector2(37.50, -68.33)
		&"attack_3":
			const ATK3_MUZZLES: Array[Vector2] = [
				Vector2(36.83, -50.00),
				Vector2(38.50, -50.00),
				Vector2(40.17, -50.00),
			]
			return ATK3_MUZZLES[clampi(frame_idx, 0, ATK3_MUZZLES.size() - 1)]
		&"skill_e":
			const SKILLE_MUZZLES: Array[Vector2] = [
				Vector2(41.83, -69.67),
				Vector2(25.17, -63.17),
				Vector2(39.50, -49.50),
			]
			return SKILLE_MUZZLES[clampi(frame_idx, 0, SKILLE_MUZZLES.size() - 1)]
	return Vector2(34.50, -68.33)


## 将 muzzle_anchor 局部坐标实时对齐到当前播放精灵帧的枪管前端中心
func _sync_hoshino_muzzle_anchor() -> void:
	if char_id != "hoshino" or not is_instance_valid(muzzle_anchor) or not is_instance_valid(anim_sprite):
		return
	muzzle_anchor.position = _get_hoshino_frame_muzzle_local(anim_sprite.animation, anim_sprite.frame)


## 强制同步朝向、后坐力位移与当前帧枪口偏移后，返回星野枪口端面的实时世界坐标
func get_muzzle_world_position() -> Vector2:
	if is_instance_valid(visual_root) and char_id == "hoshino":
		visual_root.scale = Vector2(facing, 1.0)
		visual_root.position = Vector2(snappedf(-facing * recoil_offset, 1.0), 0.0)
	_sync_hoshino_muzzle_anchor()
	if is_instance_valid(muzzle_anchor):
		return muzzle_anchor.global_position
	return global_position + Vector2(facing * 34.5, -68.33)


## 每物理帧将激活中的 [E] 电弧激光与普通枪口焰锁死至星野实时枪口坐标，消除跑动/跳跃时的视觉延迟
func _sync_active_gun_vfx_to_muzzle() -> void:
	if char_id != "hoshino":
		return
	var muz_w: Vector2 = get_muzzle_world_position()
	if is_instance_valid(_active_arc_beam_fx):
		_active_arc_beam_fx.sync_to_host_muzzle()
	if is_instance_valid(_active_muzzle_pulse):
		_active_muzzle_pulse.global_position = muz_w
		_active_muzzle_pulse.scale = Vector2((-1.0 if facing < 0.0 else 1.0) * 0.60, 0.60)


## 判定本物理帧是否满足星野开火条件（装弹中非过载、左键悬停UI时不触发、冷却已就绪）
func _can_hoshino_fire_gun_now() -> bool:
	if reload_timer > 0.0 and overdrive_charges <= 0:
		return false
	if not GameManager.is_touch_mobile_mode() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and get_viewport().gui_get_hovered_control() != null:
		return false
	return Input.is_action_pressed("attack") and fire_cooldown <= 0.0


## 计算下一次射击对应的武器冷却间隔，供帧前动作预锁与正式开火复用
func _compute_next_hoshino_fire_cooldown() -> float:
	if overdrive_charges > 0:
		match overdrive_mode:
			"S":
				return 0.13
			"E":
				return 0.155
			"R":
				return 0.26
	var cd: float = 0.095
	if SaveManager.has_chip("hoshino_nano_barrier") and shield > 0.0:
		cd *= 0.80
	if SaveManager.has_chip("hoshino_mothership_swarm"):
		cd *= 0.85
	if _chrono_bullet_time > 0.0:
		cd *= 0.625
	return cd

func _fire_hoshino_rail_or_tap(canvas: Node2D, rc: float) -> void:
	var muz := get_muzzle_world_position()
	var dmg_mult := _get_total_dmg_mult()
	if rc < 0.25:
		_spawn_hoshino_bullet(canvas, muz, randf_range(-1.5, 1.5), "", int(18.0 * dmg_mult), 0, false, 8.0)
		AudioSynth.play_sfx("rifle_shot", 0.95, 1.08, -6.5)
		return
	var b := PulseBullet.new()
	b.global_position = muz
	b.direction = Vector2(facing, 0.0)
	b.speed = 1520.0
	b.pierce_left = 2 + int(roundf(rc * 6.0))
	b.bypass_shield = true
	b.is_crit = rc >= 0.72
	var rail_syn := 1.25 if SaveManager.has_archetype_synergy("磁轨狙杀") else 1.0
	b.damage = int(roundf(lerpf(1.4, 4.2, rc) * 28.0 * dmg_mult * rail_syn))
	b.stance_damage = lerpf(24.0, 96.0, rc)
	b.rail_charge_boom = rc >= 0.92
	b.acid_bullet = SaveManager.has_chip("hoshino_acid_rounds")
	b.chrono_slow = SaveManager.has_chip("hoshino_chrono_circuit")
	b.weakpoint_scope = SaveManager.has_chip("hoshino_weakpoint_scope")
	b.owner_player = self
	canvas.add_child(b)
	VfxManager.spawn_pixelfx("muzzle_pulse", muz, 1.35 + rc * 0.65, facing < 0.0, 0.0, Color(0.28, 1.25, 1.65, 1.0), 44, 0.12)
	AudioSynth.play_sfx("emp_blast", 0.92 + rc * 0.25, 1.15, -3.5)
	GameManager.request_shake(4.5 + rc * 6.5, 0.14)


## 执行星野本次射击判定：提前锁定 shot_mode，在最新枪口世界坐标生成电弧激光或实体弹道并同步音效震屏
func _execute_hoshino_gun_shot(shot_cd: float) -> void:
	var canvas := VfxManager.get_canvas()
	var muzzle_world: Vector2 = get_muzzle_world_position()
	var dmg_mult := _get_total_dmg_mult()
	var shot_mode: String = overdrive_mode if overdrive_charges > 0 else ""

	fire_cooldown = shot_cd
	if shot_mode != "" and canvas:
		match shot_mode:
			"S":
				for ang in [-10.0, 0.0, 10.0]:
					_spawn_hoshino_bullet(canvas, muzzle_world, ang, "S", int(22.0 * dmg_mult), 1, true, 16.0)
			"E":
				# 电弧过载 [E]：全图纯水平直线贯穿等离子电弧激光，横贯整屏、绝不拐弯!
				var full_beam_len := _compute_fullscreen_beam_length(muzzle_world)
				_trigger_arc_overload_discharge(canvas, muzzle_world, full_beam_len, int(34.0 * dmg_mult), 38.0, SaveManager.has_chip("hoshino_nano_barrier"), false)
			"R":
				_spawn_hoshino_bullet(canvas, muzzle_world, 0.0, "R", int(68.0 * dmg_mult), 0, true, 55.0)
		_consume_overdrive(1)
	elif shot_mode != "":
		_consume_overdrive(1)
	else:
		ammo -= 1
		if ammo <= 0:
			reload_timer = 0.24 if SaveManager.has_chip("hoshino_quick_magazine") else 0.62
		if canvas:
			if SaveManager.has_chip("hoshino_scatter_shotgun"):
				for sg_ang in [-14.0, -7.0, 0.0, 7.0, 14.0]:
					_spawn_hoshino_bullet(canvas, muzzle_world, sg_ang, "S", int(14.0 * dmg_mult), 0, false, 9.0, true)
			else:
				_spawn_hoshino_bullet(canvas, muzzle_world, randf_range(-1.5, 1.5), "", int(18.0 * dmg_mult), 0, false, 8.0)
			if SaveManager.has_chip("hoshino_prism_split"):
				_spawn_hoshino_bullet(canvas, muzzle_world, -9.0, "S", int(14.0 * dmg_mult), 1, false, 8.0)
				_spawn_hoshino_bullet(canvas, muzzle_world, 9.0, "S", int(14.0 * dmg_mult), 1, false, 8.0)
			if SaveManager.has_chip("hoshino_micro_missiles"):
				_shot_counter += 1
				if _shot_counter >= 5:
					_shot_counter = 0
					TacticalProjectiles.spawn_hoshino_micro_missile(canvas, global_position + Vector2(facing * 12.0, -76.0), facing, int(38.0 * dmg_mult), -0.35, self)
					TacticalProjectiles.spawn_hoshino_micro_missile(canvas, global_position + Vector2(facing * 12.0, -72.0), facing, int(38.0 * dmg_mult), 0.15, self)

	# 仅非激光模式播放像素枪口焰；激光 [E] 自带严格贴合枪孔的 HDR 星耀耦合闪光，避免叠影错位
	if shot_mode != "E":
		if is_instance_valid(_active_muzzle_pulse):
			_active_muzzle_pulse.visible = false
			_active_muzzle_pulse.queue_free()
			_active_muzzle_pulse = null
		_active_muzzle_pulse = VfxManager.spawn_pixelfx("muzzle_pulse", muzzle_world, 0.60, facing < 0.0, 0.0, Color(0.55, 1.25, 1.45, 1.0), 44, 0.065)
		# 保存发射当帧坐标；后续后坐动画只跟随新枪口，不回移已出膛弹体。
		_active_muzzle_pulse.set_meta("shot_muzzle_world", muzzle_world)
	GameManager.request_shake(3.0 if shot_mode == "R" else 2.0, 0.05)
	AudioSynth.play_sfx("emp_blast" if shot_mode == "E" else "rifle_shot", 0.95, 1.08, -6.5)
	if shot_mode != "E":
		var eject_pos := muzzle_world + Vector2(-facing * 18.0, 2.0)
		VfxManager.spawn_shell_casing(eject_pos, -facing, global_position.y)
	# 空枪射击绝不回复大招能量！仅在 PulseBullet 实际命中敌人时回复能量!


## 兼容旧调用入口的星野单帧开火封装（用于非物理主循环直接触发场景）
func _process_hoshino_gun(_delta: float) -> void:
	if _can_hoshino_fire_gun_now():
		var shot_cd: float = _compute_next_hoshino_fire_cooldown()
		recoil_offset = 3.0 if (overdrive_charges > 0 and overdrive_mode == "R") else 2.0
		_gun_anim_duration = maxf(0.11, shot_cd)
		_gun_anim_timer = _gun_anim_duration
		if emp_state != EmpState.WINDUP:
			emp_throw_anim_timer = 0.0
		_update_forge_sprite_animation(0.0)
		_sync_hoshino_muzzle_anchor()
		_execute_hoshino_gun_shot(shot_cd)
		_sync_active_gun_vfx_to_muzzle()

func _spawn_hoshino_bullet(canvas: Node2D, pos: Vector2, deg_off: float, mode: String, base_dmg: int, pierce: int, bypass: bool, s_dmg: float, is_shotgun: bool = false) -> void:
	var bullet := PulseBullet.new()
	bullet.global_position = pos
	bullet.direction = Vector2(facing, 0.0).rotated(deg_to_rad(deg_off))
	bullet.weapon_mode = mode
	var rail_on := SaveManager.has_chip("hoshino_rail_piercer")
	bullet.pierce_left = pierce + (2 if (rail_on and mode == "") else 0)
	bullet.bypass_shield = bypass or rail_on
	bullet.distance_damage_boost = rail_on
	bullet.shotgun_falloff = is_shotgun
	bullet.acid_bullet = SaveManager.has_chip("hoshino_acid_rounds")
	bullet.chrono_slow = SaveManager.has_chip("hoshino_chrono_circuit")
	bullet.weakpoint_scope = SaveManager.has_chip("hoshino_weakpoint_scope")
	bullet.trigger_cryo = SaveManager.has_chip("hoshino_cryo_rounds")
	var quick_crit := _quick_mag_crits > 0
	if quick_crit:
		_quick_mag_crits -= 1
	bullet.stance_damage = s_dmg * (1.5 if SaveManager.has_chip("hoshino_arc_conductor") else 1.0) * (1.5 if quick_crit else 1.0)
	var crit := true if quick_crit else _roll_crit(0.24)
	bullet.is_crit = crit
	var h_crit_mult := 1.65 + (0.25 if SaveManager.has_archetype_synergy("磁轨狙杀") else 0.0)
	bullet.damage = int(float(base_dmg) * (h_crit_mult if crit else 1.0))
	bullet.owner_player = self
	canvas.add_child(bullet)

# --- 丝滑逐帧像素动画状态机 ---
func _update_forge_sprite_animation(delta: float) -> void:
	recoil_offset = move_toward(recoil_offset, 0.0, 32.0 * delta)
	visual_root.scale = Vector2(facing, 1.0)
	visual_root.rotation = 0.0 # 严格保持0°水平，绝不倾斜翘枪!
	visual_root.position = Vector2(snappedf(-facing * recoil_offset, 1.0), 0.0)

	if anim_sprite.sprite_frames == null:
		return

	if char_id == "ryan" and rising_dragon_timer > 0.0:
		anim_sprite.animation = &"skill_e"
		anim_sprite.pause()
		anim_sprite.frame = 0 if rising_dragon_timer > 0.22 else 1
		return

	if char_id == "hoshino" and emp_throw_anim_timer > 0.0:
		anim_sprite.animation = &"skill_e"
		anim_sprite.pause()
		if emp_state == EmpState.WINDUP:
			anim_sprite.frame = 0
		else:
			var p: float = 1.0 - (emp_throw_anim_timer / EMP_THROW_ANIM_SEC)
			anim_sprite.frame = 1 if p < 0.72 else 2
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
		_last_run_step_half = -1
		anim_sprite.animation = &"jump"
		anim_sprite.pause()
		anim_sprite.frame = 0 if velocity.y < -60.0 else 1
		return

	# 地面丝滑8帧双腿交替奔跑：参考星野奔跑视频节奏 (stride_px=25.2 -> ~13.3fps 轻盈弹跳) + 落脚触水霓虹水花涟漪
	var speed_x: float = absf(velocity.x)
	if speed_x > 16.0:
		if not _was_running:
			_was_running = true
			_run_phase = 3.0 if char_id == "ryan" else 1.0 # 雷恩起步切入交叉迈腿帧，爆发感更利落
			_last_run_step_half = -1
		var run_fc: int = maxi(1, anim_sprite.sprite_frames.get_frame_count(&"run"))
		var stride_px: float = 11.8 if char_id == "ryan" else 25.2 # 雷恩 16 帧 @ ~24fps
		var smooth_spd: float = lerpf(185.0, speed_x, 0.85)
		_run_phase = fmod(_run_phase + (smooth_spd / stride_px) * delta, float(run_fc))
		var f_run: int = int(_run_phase) % run_fc
		anim_sprite.animation = &"run"
		anim_sprite.pause()
		anim_sprite.frame = f_run
		if char_id == "hoshino" and (f_run == 0 or f_run == 4):
			var cur_half: int = 0 if f_run < 4 else 1
			if cur_half != _last_run_step_half:
				_last_run_step_half = cur_half
				var splash_canvas := VfxManager.get_canvas()
				if splash_canvas != null:
					var sp := HoshinoStepSplashVfx.new()
					sp.global_position = global_position + Vector2(facing * 10.0, -1.0)
					sp.facing_dir = facing
					splash_canvas.add_child(sp)
		return

	_was_running = false
	_last_run_step_half = -1

	# 星野地面站立开火：3帧纯水平枪管后坐力回弹 (绝不朝天翘枪口!)
	if char_id == "hoshino" and _gun_anim_timer > 0.0:
		var shot_u: float = 1.0 - clampf(_gun_anim_timer / maxf(0.01, _gun_anim_duration), 0.0, 1.0)
		var f_idx: int = 0 if shot_u < 0.36 else (1 if shot_u < 0.72 else 2)
		if overdrive_charges > 0 and overdrive_mode == "R":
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
	elif is_super_armor:
		var p := 1.0 + 0.30 * sin(anim_time * 26.0)
		visual_root.modulate = Color(1.25 * p, 0.95, 1.2 * p, 1.0)
	elif invuln_timer > 0.0 and not is_dashing:
		visual_root.modulate.a = 0.55 if fmod(anim_time * 20.0, 1.0) < 0.5 else 1.0
	else:
		visual_root.modulate = Color.WHITE

## 近战挥刀 / 升龙斩主动扫描 黄●[反] 投射物与 Boss 俯冲弹反窗口
func _sweep_active_parry(parry_box: Rect2) -> bool:
	var parried_any := false
	for orb in get_tree().get_nodes_in_group("parryables"):
		if is_instance_valid(orb) and orb is Node2D and orb.has_method("trigger_parry"):
			if parry_box.has_point((orb as Node2D).global_position):
				orb.call("trigger_parry", self)
				parried_any = true
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy) and enemy is Node2D and enemy.has_method("try_parry_melee"):
			var ep := (enemy as Node2D).global_position + Vector2(0.0, -56.0)
			if parry_box.grow(28.0).has_point(ep) or parry_box.grow(28.0).has_point((enemy as Node2D).global_position):
				if bool(enemy.call("try_parry_melee", self)):
					_last_parried_enemy = enemy as Node2D
					parried_any = true
	return parried_any

func take_damage(amount: float, knockback: Vector2 = Vector2.ZERO, ignore_armor: bool = false) -> void:
	if invuln_timer > 0.0 or hp <= 0.0 or GameManager.is_ult_active:
		return
	shield_regen_delay = 4.3

	# Tier 4+ 紫◆[破] 破霸体抓取/重控：强制击碎雷恩普攻霸体减伤并中断出招!
	var armor_active := is_super_armor and (not ignore_armor)
	if ignore_armor and is_super_armor:
		is_super_armor = false
		melee_state = 0
		rising_dragon_timer = 0.0
		VfxManager.spawn_sparks(global_position + Vector2(0, -48), TelegraphBus.COL_PUR, 16, 1.25)

	var scaled_amt: float = amount * INCOMING_DMG_MULT
	var thorns_on: bool = char_id == "ryan" and SaveManager.has_chip("ryan_aegis_thorns")
	var actual := scaled_amt * ((0.45 if thorns_on else 0.65) if armor_active else 1.0)
	if thorns_on and armor_active:
		VfxManager.spawn_pixelfx("emp_nova", global_position + Vector2(0, -48), 2.1, false, 0.0, Color(1.45, 0.35, 0.65, 1.0))
		VfxManager.spawn_sparks(global_position + Vector2(0, -48), Color(1.0, 0.25, 0.62), 14, 1.25)
		AudioSynth.play_sfx("sword_hit_heavy", 0.92, 1.06, -3.5)
		for en in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(en) and en is Node2D and en.has_method("take_damage"):
				var ep := (en as Node2D).global_position
				if ep.distance_to(global_position) <= 175.0:
					var pdir := signf(ep.x - global_position.x)
					if pdir == 0.0:
						pdir = facing
					en.take_damage(int(48.0 * _get_total_dmg_mult()), Vector2(pdir * 380.0, -200.0), true, 0.24, 48.0, true, global_position.x)
	if shield > 0.0:
		if ignore_armor:
			# 破防投技额外削减护盾
			shield = maxf(0.0, shield - minf(shield, scaled_amt * 0.5))
		# 护盾最多吸收 45% 伤害，其余 55% 穿透直扣血条
		var absorbed := minf(shield, actual * SHIELD_ABSORB_RATIO)
		shield -= absorbed
		actual -= absorbed
	hp = maxf(0.0, hp - actual)

	hurt_flash_timer = 0.12
	invuln_timer = 0.45 if not armor_active else 0.22
	add_energy(9.0)

	if not armor_active:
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
	var energy_chip: bool = SaveManager.has_chip("ryan_abyss_resonance") if char_id == "ryan" else SaveManager.has_chip("hoshino_cannon_overclock")
	var chrono_syn: float = 1.25 if (char_id == "hoshino" and SaveManager.has_archetype_synergy("时空轨道")) else 1.0
	var gain_mult: float = (1.55 if energy_chip else 1.0) * chrono_syn * ULT_ENERGY_GAIN_MULT
	var prev := energy
	energy = clampf(energy + amount * gain_mult, 0.0, max_energy)
	if energy != prev:
		GameManager.energy_changed.emit(energy, max_energy)

func _on_enemy_killed(is_elite: bool) -> void:
	add_energy(15.0 if is_elite else 6.5)
	if char_id == "ryan" and SaveManager.has_chip("ryan_thorn_blood_pact"):
		apply_leech_heal(6.0) # apply_leech_heal doubles for thorn_blood_pact -> 12.0 total kill heal
	if char_id == "ryan" and SaveManager.has_chip("ryan_execution_guillotine"):
		skill_cooldown = maxf(0.0, skill_cooldown - 2.5)

func _get_rig_sprites() -> Array:
	return [anim_sprite]


## 计算全图纯水平直线激光射程（确保无论角色站在画面何处，直线激光均完整横贯整个可见屏幕与当前锁定战区）
func _compute_fullscreen_beam_length(origin_world: Vector2) -> float:
	var vp_w: float = get_viewport_rect().size.x
	var inv_canvas := get_canvas_transform().affine_inverse()
	var vis_left: float = (inv_canvas * Vector2.ZERO).x
	var vis_right: float = (inv_canvas * Vector2(vp_w, 0.0)).x
	var dist_edge: float = (vis_right - origin_world.x + 110.0) if facing > 0.0 else (origin_world.x - vis_left + 110.0)
	var cam := get_viewport().get_camera_2d()
	if cam != null and (cam.limit_right - cam.limit_left) <= 2200:
		var zone_dist: float = (float(cam.limit_right) - origin_world.x + 64.0) if facing > 0.0 else (origin_world.x - float(cam.limit_left) + 64.0)
		dist_edge = maxf(dist_edge, zone_dist)
	return clampf(maxf(dist_edge, vp_w + 140.0), 1320.0, 1960.0)


## 电弧过载 [E] 全图纯水平直线高能等离子电弧激光贯穿射击 (严格0°水平直线横贯全屏，贯穿沿途所有目标，绝不拐弯!)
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

	var beam_len: float = maxf(max_range, 1320.0)
	var corridor_half_h: float = 42.0
	var min_x: float = origin_world.x - 16.0 if facing > 0.0 else (origin_world.x - beam_len)
	var beam_rect := Rect2(min_x, origin_world.y - corridor_half_h, beam_len + 16.0, corridor_half_h * 2.0)

	# 沿直线激光走廊主动触发黄●可弹反能量球
	for orb in get_tree().get_nodes_in_group("parryables"):
		if is_instance_valid(orb) and orb is Node2D and orb.has_method("trigger_parry"):
			if beam_rect.grow(14.0).has_point((orb as Node2D).global_position):
				orb.call("trigger_parry", self)

	var seen_ids: Dictionary = {}
	var candidates: Array[Dictionary] = []

	# 1) 物理空间精确水平矩形走廊检测 (覆盖敌人、高大Boss全身、Boss可破坏武器部件与场景补给箱/爆炸桶)
	var space_state := get_world_2d().direct_space_state
	if space_state != null:
		var query := PhysicsShapeQueryParameters2D.new()
		var rect_shape := RectangleShape2D.new()
		rect_shape.size = Vector2(beam_len + 16.0, corridor_half_h * 2.0)
		query.shape = rect_shape
		query.transform = Transform2D(0.0, origin_world + Vector2(facing * (beam_len * 0.5 - 8.0), 0.0))
		query.collision_mask = 2 | 16
		query.collide_with_bodies = true
		query.collide_with_areas = true
		var hits: Array[Dictionary] = space_state.intersect_shape(query, 48)
		for h in hits:
			var col_obj: Variant = h.get("collider")
			if col_obj is Node2D and is_instance_valid(col_obj) and (col_obj as Node).has_method("take_damage"):
				var cnode := col_obj as Node2D
				var cid: int = cnode.get_instance_id()
				if not seen_ids.has(cid):
					var dx_val: float = (cnode.global_position.x - origin_world.x) * facing
					if dx_val >= -24.0 and dx_val <= beam_len + 32.0:
						seen_ids[cid] = true
						candidates.append({
							"node": cnode,
							"dx": maxf(18.0, dx_val),
						})

	# 2) 节点组兜底校准 (防止无碰撞开关帧遗漏处于水平光束轴线上的目标)
	for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
		if not is_instance_valid(node) or not (node is Node2D) or not node.has_method("take_damage"):
			continue
		var n2d := node as Node2D
		var nid: int = n2d.get_instance_id()
		if seen_ids.has(nid):
			continue
		var center_pos: Vector2 = n2d.global_position + Vector2(0.0, -48.0)
		var dx: float = (center_pos.x - origin_world.x) * facing
		var dy: float = absf(center_pos.y - origin_world.y)
		if dx >= -20.0 and dx <= beam_len and dy <= 48.0:
			seen_ids[nid] = true
			candidates.append({
				"node": n2d,
				"dx": maxf(18.0, dx),
			})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["dx"]) < float(b["dx"]))

	var final_stance: float = s_dmg * (1.5 if SaveManager.has_chip("hoshino_arc_conductor") else 1.0)
	var hit_enemy_count: int = 0
	var hit_positions := PackedVector2Array()

	for i in range(candidates.size()):
		var target_node := candidates[i]["node"] as Node2D
		var hit_dx: float = float(candidates[i]["dx"])
		if not is_instance_valid(target_node):
			continue
		# 受击爆发点严格锁定在纯水平激光轴线上 (y == origin_world.y)，彻底杜绝任何上下偏折拐弯!
		var impact_world := Vector2(origin_world.x + facing * hit_dx, origin_world.y)
		hit_positions.append(impact_world)

		if target_node.has_method("try_parry_melee"):
			if bool(target_node.call("try_parry_melee", self)):
				continue

		var crit := _roll_crit(0.26)
		var pierce_decay: float = maxf(0.72, 1.0 - float(i) * 0.06)
		var dmg_val := int(float(base_dmg) * (1.65 if crit else 1.0) * pierce_decay)
		target_node.take_damage(dmg_val, Vector2(facing * 185.0, -75.0), crit, 0.11, final_stance, true, origin_world.x)
		VfxManager.spawn_sparks(impact_world, VfxManager.COLOR_TECH_CYAN, 7, 0.92)
		if not target_node.is_in_group("destructibles"):
			hit_enemy_count += 1

	if hit_enemy_count > 0:
		if not is_melee_blade:
			add_energy(3.0 * minf(3.0, float(hit_enemy_count)))
		if do_leech:
			apply_leech_heal(4.0)

	if canvas:
		# 星野激光连射时先销毁上一道尚未淡出的激光，防止跳跃/落地下滞留上下两条残影光束
		if not is_melee_blade and is_instance_valid(_active_arc_beam_fx):
			_active_arc_beam_fx.visible = false
			_active_arc_beam_fx.queue_free()
			_active_arc_beam_fx = null
		var pulse_fx := ArcOverloadPulseVfx.new()
		pulse_fx.host_player = self if not is_melee_blade else null
		pulse_fx.origin_world = origin_world
		pulse_fx.beam_length = beam_len
		pulse_fx.hit_points = hit_positions
		pulse_fx.facing_dir = facing
		pulse_fx.is_blade_arc = is_melee_blade
		canvas.add_child(pulse_fx)
		if not is_melee_blade:
			_active_arc_beam_fx = pulse_fx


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
		var active: bool = str(host_player.get("char_id")) == "hoshino" and str(host_player.get("overdrive_mode")) == "E" and int(host_player.get("overdrive_charges")) > 0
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
# ★ 电弧过载 [E] 全图纯水平直线等离子电弧激光特效 (参考图1~4 完整多层复刻版：零拐弯!)
#   1. GPU 加法体积光束核 (炽白金细核 + 电光青湍流鞘 + 霓虹紫能量涟漪)
#   2. 枪口双层3D透视同心青环 + 10芒炽白爆闪 + 品红裂变电弧 + 前向飞溅白青梭形火花
#   3. 缠绕直线光束的霓虹品红/电光青双色分叉高压闪电笼 (前段球状电离笼 -> 全屏螺旋紧束电弧)
#   4. 沿直线光束分布的 3D 透视琥珀金光环与双轨青色激波门 + 品红弧波
#   5. 贯穿受击点倾斜多环青紫品红冲击门 + 长斜向青白射线星芒 + 飞溅青紫能量晶簇碎片
# =========================================================================
class ArcOverloadPulseVfx extends Node2D:
	var host_player: PlayerController = null
	var origin_world: Vector2 = Vector2.ZERO
	var beam_length: float = 1480.0
	var hit_points := PackedVector2Array()
	var facing_dir: float = 1.0
	var is_blade_arc: bool = false

	const DURATION: float = 0.28
	var _age: float = 0.0
	var _seed: int = 1
	var _time_offset: float = 0.0
	var _dir_root: Node2D = null
	var _beam_rect: ColorRect = null
	var _beam_mat: ShaderMaterial = null
	var _glow_layer: ArcOverloadAdditiveLayer = null
	var _shard_layer: ArcOverloadShardLayer = null

	var hit_world_xs := PackedFloat32Array()
	var hit_dxs := PackedFloat32Array()
	var muzzle_sparks: Array[Dictionary] = []
	var beam_motes: Array[Dictionary] = []
	var impact_shards: Array[Dictionary] = []

	func _ready() -> void:
		z_index = 48
		global_position = origin_world
		_seed = int(randi() & 0x7FFFFF)
		_time_offset = randf_range(0.0, 20.0)

		for hp in hit_points:
			var dx_local: float = (hp.x - origin_world.x) * facing_dir
			if dx_local >= 8.0 and dx_local <= beam_length + 40.0:
				hit_dxs.append(dx_local)
				hit_world_xs.append(hp.x)

		# 预生成图3枪口喷射白青梭形火花簇（起点严格贴合枪口端面 x≈2.5px）
		for i in range(22):
			var is_back: bool = (i % 5 == 0)
			var ang: float = randf_range(-0.68, 0.68) if not is_back else randf_range(2.45, 3.83)
			var spd: float = randf_range(210.0, 560.0) if not is_back else randf_range(90.0, 190.0)
			var start_r: float = randf_range(1.5, 16.0)
			muzzle_sparks.append({
				"start": Vector2(2.5 + cos(ang) * start_r * 0.35, sin(ang) * start_r * 0.55),
				"vel": Vector2(cos(ang), sin(ang) * 0.82) * spd,
				"len": randf_range(7.0, 17.0),
				"w": randf_range(1.6, 3.4),
				"violet": (i % 6 == 0),
			})

		# 预生成沿全屏直线激光漂浮闪烁的青/品红电离微粒
		for m_i in range(36):
			beam_motes.append({
				"x": randf_range(10.0, beam_length - 24.0),
				"y": randf_range(-36.0, 36.0),
				"vy": randf_range(-38.0, 38.0),
				"sz": randf_range(1.4, 3.1),
				"magenta": (m_i % 3 == 0),
			})

		# 预生成图4每个贯穿命中点的飞溅青/紫棱角晶簇碎片（锁定世界坐标 origin/vel，不随玩家跳跃位移）
		for h_idx in range(hit_dxs.size()):
			var hit_w: Vector2 = Vector2(hit_world_xs[h_idx], origin_world.y)
			for s_i in range(7):
				var sang: float = randf_range(-1.18, 1.18) if (s_i % 4 != 0) else randf_range(2.1, 4.18)
				var sspd: float = randf_range(150.0, 390.0)
				var sc_sz: float = randf_range(5.5, 11.5)
				var poly := PackedVector2Array([
					Vector2(sc_sz * 1.15, 0.0),
					Vector2(sc_sz * 0.15, -sc_sz * 0.48),
					Vector2(-sc_sz * 0.85, -sc_sz * 0.22),
					Vector2(-sc_sz * 0.42, sc_sz * 0.46),
				])
				impact_shards.append({
					"world_origin": hit_w,
					"world_vel": Vector2(cos(sang) * facing_dir, sin(sang)) * sspd,
					"rot0": sang + randf_range(-0.4, 0.4),
					"vrot": randf_range(-9.0, 9.0),
					"poly": poly,
					"violet": (s_i % 3 == 0),
				})

		_dir_root = Node2D.new()
		_dir_root.scale = Vector2(facing_dir, 1.0)
		add_child(_dir_root)

		# 1. GPU 全屏纯水平体积等离子光束底核（UV.x=0 严格对准枪口局部原点 x=0, y=0）
		_beam_mat = ShaderMaterial.new()
		_beam_mat.shader = SHADER_ARC_OVERLOAD_BEAM
		_beam_mat.set_shader_parameter("beam_intensity", 1.32)
		_beam_mat.set_shader_parameter("fade_alpha", 1.0)
		_beam_mat.set_shader_parameter("time_sec", _time_offset)

		_beam_rect = ColorRect.new()
		_beam_rect.position = Vector2(0.0, -49.0)
		_beam_rect.size = Vector2(beam_length, 98.0)
		_beam_rect.color = Color.WHITE
		_beam_rect.material = _beam_mat
		_beam_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dir_root.add_child(_beam_rect)

		# 2. HDR 加法混合多层几何电弧/3D同心光环/爆闪层
		_glow_layer = ArcOverloadAdditiveLayer.new()
		_glow_layer.host_fx = self
		_glow_layer.z_index = 1
		var add_mat := CanvasItemMaterial.new()
		add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_glow_layer.material = add_mat
		_dir_root.add_child(_glow_layer)

		# 3. 标准混合棱角青紫能量晶簇碎片层 (带深色切面对比，还原图4质感)
		_shard_layer = ArcOverloadShardLayer.new()
		_shard_layer.host_fx = self
		_shard_layer.z_index = 2
		_dir_root.add_child(_shard_layer)

	## 将整条水平激光与枪口激波门实时同步到宿主枪口实时世界坐标及朝向，并动态刷新贯穿受击门相对距离
	func sync_to_host_muzzle() -> void:
		if is_blade_arc or not is_instance_valid(host_player) or host_player.char_id != "hoshino":
			return
		facing_dir = host_player.facing
		origin_world = host_player.get_muzzle_world_position()
		global_position = origin_world
		if is_instance_valid(_dir_root):
			_dir_root.scale = Vector2(facing_dir, 1.0)
		hit_dxs.clear()
		for hx in hit_world_xs:
			var dx_local: float = (hx - origin_world.x) * facing_dir
			if dx_local >= 10.0 and dx_local <= beam_length + 40.0:
				hit_dxs.append(dx_local)

	func _process(delta: float) -> void:
		_age += delta
		if _age >= DURATION:
			queue_free()
			return
		sync_to_host_muzzle()
		var u: float = clampf(_age / DURATION, 0.0, 1.0)
		var fade_a: float = pow(1.0 - u, 1.18)
		if _beam_mat != null:
			_beam_mat.set_shader_parameter("time_sec", _time_offset + _age * 1.45)
			_beam_mat.set_shader_parameter("fade_alpha", fade_a)
			_beam_mat.set_shader_parameter("beam_intensity", lerpf(0.92, 1.38, 1.0 - u))
		if is_instance_valid(_glow_layer):
			_glow_layer.queue_redraw()
		if is_instance_valid(_shard_layer):
			_shard_layer.queue_redraw()


class ArcOverloadAdditiveLayer extends Node2D:
	var host_fx: ArcOverloadPulseVfx = null

	func _hash_signed(seed_val: int) -> float:
		var n: int = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		n = ((n >> 11) ^ n) & 0x7FFFFFFF
		return (float(n % 2000) / 1000.0) - 1.0

	func _draw_tilted_ring_rot(center: Vector2, rot: float, ry: float, aspect_x: float, col: Color, width: float, a_from: float = 0.0, a_to: float = TAU) -> void:
		draw_set_transform(center, rot, Vector2(aspect_x, 1.0))
		draw_arc(Vector2.ZERO, ry, a_from, a_to, 36, col, width / maxf(0.32, sqrt(aspect_x)), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw_tilted_disc(center: Vector2, rot: float, ry: float, aspect_x: float, col: Color) -> void:
		draw_set_transform(center, rot, Vector2(aspect_x, 1.0))
		draw_circle(Vector2.ZERO, ry, col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw_starburst(center: Vector2, base_r: float, num_rays: int, rot_off: float, col_outer: Color, col_core: Color, horiz_stretch: float = 1.0) -> void:
		for i in range(num_rays):
			var ang: float = rot_off + float(i) * (TAU / float(num_rays))
			var is_major: bool = (i % 2 == 0)
			var r_len: float = base_r * (1.32 if is_major else 0.72)
			var dir := Vector2(cos(ang) * horiz_stretch, sin(ang))
			var nrm := Vector2(-sin(ang), cos(ang)) * (base_r * (0.14 if is_major else 0.08))
			var spike := PackedVector2Array([
				center + nrm,
				center + dir * r_len,
				center - nrm,
			])
			draw_colored_polygon(spike, col_outer)
			var inner_spike := PackedVector2Array([
				center + nrm * 0.42,
				center + dir * (r_len * 0.66),
				center - nrm * 0.42,
			])
			draw_colored_polygon(inner_spike, col_core)
		draw_circle(center, base_r * 0.28, col_core)

	func _draw_glow_bolt(pts: PackedVector2Array, c_outer: Color, c_mid: Color, c_core: Color, w_scale: float = 1.0) -> void:
		if pts.size() < 2:
			return
		draw_polyline(pts, c_outer, 5.6 * w_scale, true)
		draw_polyline(pts, c_mid, 2.4 * w_scale, true)
		draw_polyline(pts, c_core, 1.05 * w_scale, true)

	func _draw() -> void:
		if not is_instance_valid(host_fx):
			return
		var age: float = host_fx._age
		var u: float = clampf(age / ArcOverloadPulseVfx.DURATION, 0.0, 1.0)
		var a: float = pow(1.0 - u, 1.22)
		var ease_out: float = 1.0 - pow(1.0 - u, 2.5)
		var b_len: float = host_fx.beam_length
		var tick_seed: int = host_fx._seed + int(age * 48.0) * 131

		# -----------------------------------------------------------------
		# 1. 全屏严格水平直线炽白电光核心脊线 (0° 水平贯穿全图，起点直接咬合枪口 (0,0)!)
		# -----------------------------------------------------------------
		var w_pulse: float = (0.72 + 0.28 * sin(age * 75.0)) * a
		draw_line(Vector2(0.0, 0.0), Vector2(b_len, 0.0), Color(0.08, 0.88, 1.25, 0.55 * a), 16.0 * w_pulse + 3.0, true)
		draw_line(Vector2(0.0, 0.0), Vector2(b_len, 0.0), Color(1.35, 1.24, 0.78, 0.72 * a), 7.4 * w_pulse + 1.5, true)
		draw_line(Vector2(0.0, 0.0), Vector2(b_len, 0.0), Color(1.75, 1.82, 1.92, 0.98 * a), 3.8 * w_pulse + 1.0, true)
		draw_circle(Vector2(1.2, 0.0), 7.0 * a, Color(0.14, 0.92, 1.38, 0.72 * a))
		draw_circle(Vector2(0.8, 0.0), 3.4 * a, Color(1.78, 1.85, 1.95, 0.98 * a))

		# 剑士模式额外附加刀口前向电磁新月波
		if host_fx.is_blade_arc:
			var r_cres: float = lerpf(48.0, 138.0, ease_out)
			draw_arc(Vector2(10.0, 0.0), r_cres, -0.76, 0.76, 26, Color(0.95, 0.16, 1.15, 0.46 * a), 12.0 * a + 2.0, true)
			draw_arc(Vector2(10.0, 0.0), r_cres, -0.70, 0.70, 26, Color(0.22, 0.96, 1.38, 0.85 * a), 4.0 * a + 1.0, true)

		# -----------------------------------------------------------------
		# 2. 图3复刻：枪口紧贴式双层 3D 透视多轨青色激波门 + 炽白10芒爆闪 + 品红裂变电丝 + 飞溅白青火花
		# -----------------------------------------------------------------
		var x_ring1: float = lerpf(2.5, 6.5, ease_out)
		var x_ring2: float = lerpf(15.0, 26.0, ease_out)
		var ry_ring1: float = lerpf(24.0, 46.0, ease_out)
		var ry_ring2: float = lerpf(18.0, 36.0, ease_out)

		# 后环与前环内部深青蓝电离气盘
		_draw_tilted_disc(Vector2(x_ring1, 0.0), 0.0, ry_ring1 * 0.92, 0.40, Color(0.03, 0.46, 1.05, 0.30 * a))
		_draw_tilted_disc(Vector2(x_ring1 + 4.0, 0.0), 0.0, ry_ring1 * 0.62, 0.40, Color(0.12, 0.86, 1.18, 0.24 * a))
		_draw_tilted_disc(Vector2(x_ring2, 0.0), 0.0, ry_ring2 * 0.88, 0.37, Color(0.08, 0.72, 1.15, 0.28 * a))

		# 双门多轨纤细高光同心青白环
		_draw_tilted_ring_rot(Vector2(x_ring1, 0.0), 0.0, ry_ring1, 0.40, Color(0.10, 0.88, 1.32, 0.90 * a), 2.5)
		_draw_tilted_ring_rot(Vector2(x_ring1, 0.0), 0.0, ry_ring1 * 0.86, 0.40, Color(0.65, 1.25, 1.48, 0.82 * a), 1.4)
		_draw_tilted_ring_rot(Vector2(x_ring1, 0.0), 0.0, ry_ring1 * 0.70, 0.40, Color(0.14, 0.78, 1.25, 0.66 * a), 1.2)
		_draw_tilted_ring_rot(Vector2(x_ring1 - 2.0, 0.0), 0.0, ry_ring1 * 1.10, 0.40, Color(0.24, 0.95, 1.38, 0.62 * a), 1.3, -1.25, 1.25)

		_draw_tilted_ring_rot(Vector2(x_ring2, 0.0), 0.0, ry_ring2, 0.37, Color(0.18, 0.95, 1.40, 0.94 * a), 2.6)
		_draw_tilted_ring_rot(Vector2(x_ring2, 0.0), 0.0, ry_ring2 * 0.84, 0.37, Color(1.25, 1.48, 1.62, 0.90 * a), 1.5)
		_draw_tilted_ring_rot(Vector2(x_ring2, 0.0), 0.0, ry_ring2 * 0.66, 0.37, Color(0.20, 0.90, 1.32, 0.72 * a), 1.1)

		# 跨越双环的 4 道霓虹品红裂变电弧 (紧咬枪口，零向后遮挡枪身!)
		var muz_core := Vector2(lerpf(3.0, 7.5, ease_out), 0.0)
		for mb_i in range(4):
			var sign_y: float = -1.0 if (mb_i % 2 == 0) else 1.0
			var end_x: float = (-3.0 + float(mb_i) * 4.0) if mb_i < 2 else (x_ring2 + 14.0 + float(mb_i) * 5.0)
			var end_y: float = sign_y * (24.0 + float(mb_i % 2) * 12.0 + absf(_hash_signed(tick_seed + mb_i * 19)) * 10.0)
			var m_pts := PackedVector2Array([muz_core])
			for seg_i in range(1, 6):
				var ft: float = float(seg_i) / 5.0
				var base_p := muz_core.lerp(Vector2(end_x, end_y), ft)
				var jit_y: float = _hash_signed(tick_seed + mb_i * 37 + seg_i * 11) * 7.5 * sin(PI * ft)
				var jit_x: float = _hash_signed(tick_seed + mb_i * 53 + seg_i * 7) * 4.5 * sin(PI * ft)
				m_pts.append(base_p + Vector2(jit_x, jit_y))
			_draw_glow_bolt(
				m_pts,
				Color(0.95, 0.08, 1.10, 0.52 * a),
				Color(1.45, 0.24, 1.28, 0.92 * a),
				Color(1.68, 0.95, 1.62, 0.96 * a),
				0.82
			)

		# 枪口前向飞溅白芯青边梭形火花簇
		for sp in host_fx.muzzle_sparks:
			var s_pos: Vector2 = (sp["start"] as Vector2) + (sp["vel"] as Vector2) * (age * 0.82)
			var s_vel: Vector2 = sp["vel"] as Vector2
			var s_dir: Vector2 = s_vel.normalized()
			var s_nrm := Vector2(-s_dir.y, s_dir.x)
			var s_len: float = float(sp["len"]) * (0.55 + 0.55 * a)
			var s_w: float = float(sp["w"]) * a
			var is_vio: bool = bool(sp["violet"])
			var sp_outer := PackedVector2Array([
				s_pos + s_dir * s_len,
				s_pos + s_nrm * s_w,
				s_pos - s_dir * (s_len * 0.55),
				s_pos - s_nrm * s_w,
			])
			var rim_c := Color(0.88, 0.26, 1.35, 0.82 * a) if is_vio else Color(0.16, 0.92, 1.38, 0.85 * a)
			draw_colored_polygon(sp_outer, rim_c)
			var sp_core := PackedVector2Array([
				s_pos + s_dir * (s_len * 0.72),
				s_pos + s_nrm * (s_w * 0.48),
				s_pos - s_dir * (s_len * 0.32),
				s_pos - s_nrm * (s_w * 0.48),
			])
			draw_colored_polygon(sp_core, Color(1.65, 1.72, 1.82, 0.96 * a))

		# 枪口核心刺眼 10 芒白青星耀与水平拉丝眩光 (左端缩至 -4px 避免倒刺遮挡角色手部与枪身!)
		var anamorphic := PackedVector2Array([
			muz_core + Vector2(-4.0, 0.0),
			muz_core + Vector2(8.0, -5.5 * a),
			muz_core + Vector2(118.0, 0.0),
			muz_core + Vector2(8.0, 5.5 * a),
		])
		draw_colored_polygon(anamorphic, Color(0.22, 0.96, 1.42, 0.78 * a))
		_draw_starburst(muz_core, 22.0 * (0.72 + 0.28 * a), 10, age * 6.0, Color(0.32, 0.98, 1.45, 0.90 * a), Color(1.75, 1.82, 1.92, 0.98 * a), 1.25)

		# -----------------------------------------------------------------
		# 3. 图1 & 图2复刻：缠绕全屏水平直线主束的双色（霓虹品红 + 电光青）高压分叉闪电笼
		#    （起点直接铆接枪口端面，前段鼓起球状等离子电笼，随后紧束交织贯穿至全屏末端！）
		# -----------------------------------------------------------------
		var step_px: float = 22.0
		var seg_count: int = maxi(16, int(b_len / step_px))

		# (a) 2 股外层霓虹品红/紫电弧链 + 分叉细枝
		for mag_idx in range(2):
			var polarity: float = -1.0 if mag_idx == 0 else 1.0
			var mag_pts := PackedVector2Array()
			for s_i in range(seg_count + 1):
				var sx: float = minf(b_len, 2.0 + float(s_i) * step_px)
				# 前段球笼包络 (复刻图1枪口前方的紫色球形电弧轮廓!) + 后段全屏周期交织包络
				var cage_u: float = clampf((sx - 2.0) / 315.0, 0.0, 1.0)
				var front_bulb: float = sin(PI * cage_u) * 44.0 if sx < 317.0 else 0.0
				var tail_wave: float = 16.0 + 9.0 * sin(sx * 0.017 + float(mag_idx) * 2.1 - age * 22.0)
				var env_amp: float = maxf(front_bulb + 8.0, tail_wave) * (0.68 + 0.32 * a)
				var helix: float = cos(sx * 0.019 - age * 26.0 + float(mag_idx) * PI)
				if sx < 305.0:
					# 前段上下拱起形成图1标志性双侧品红球形电弧笼
					helix = polarity * (0.65 + 0.35 * sin(PI * cage_u))
				var jag: float = _hash_signed(tick_seed + mag_idx * 977 + s_i * 31) * (11.5 if sx < 340.0 else 8.5)
				var sy: float = helix * env_amp + jag
				if s_i == 0:
					sy = polarity * 2.5
				mag_pts.append(Vector2(sx, sy))

				# 周期分叉品红细闪电枝
				if s_i > 1 and s_i < seg_count and (s_i % 5 == (mag_idx * 2 + 1)):
					var b_dir_y: float = signf(sy) if absf(sy) > 2.0 else polarity
					var p0 := Vector2(sx, sy)
					var p1 := p0 + Vector2(14.0, b_dir_y * (10.0 + absf(jag) * 0.7))
					var p2 := p1 + Vector2(15.0, b_dir_y * 7.0 + _hash_signed(tick_seed + s_i * 71) * 6.0)
					_draw_glow_bolt(
						PackedVector2Array([p0, p1, p2]),
						Color(0.92, 0.08, 1.08, 0.34 * a),
						Color(1.38, 0.22, 1.25, 0.74 * a),
						Color(1.62, 0.86, 1.56, 0.85 * a),
						0.62
					)

			_draw_glow_bolt(
				mag_pts,
				Color(0.94, 0.08, 1.12, 0.44 * a),
				Color(1.42, 0.24, 1.28, 0.90 * a),
				Color(1.68, 0.90, 1.60, 0.95 * a),
				0.96
			)

		# (b) 3 股内层高频电光青/冰白交织闪电丝 + 分叉电火花
		for cy_idx in range(3):
			var cy_pts := PackedVector2Array()
			var phase0: float = float(cy_idx) * (TAU / 3.0)
			for s_i in range(seg_count + 1):
				var sx: float = minf(b_len, 1.0 + float(s_i) * step_px)
				var front_boost: float = 1.38 if sx < 340.0 else 1.0
				var env_c: float = (13.5 * front_boost + 5.5 * sin(sx * 0.025 + phase0)) * (0.65 + 0.35 * a)
				var wave_c: float = sin(sx * 0.031 - age * 34.0 + phase0)
				var jag_c: float = _hash_signed(tick_seed + 4100 + cy_idx * 613 + s_i * 29) * 8.2 * front_boost
				var sy: float = wave_c * env_c + jag_c
				if s_i == 0:
					sy = 0.0
				cy_pts.append(Vector2(sx, sy))

				if s_i > 1 and s_i < seg_count and (s_i % 6 == cy_idx * 2):
					var b_sign: float = 1.0 if sy >= 0.0 else -1.0
					var bp0 := Vector2(sx, sy)
					var bp1 := bp0 + Vector2(13.0, b_sign * 9.5)
					var bp2 := bp1 + Vector2(14.0, b_sign * 5.0 + _hash_signed(tick_seed + 8200 + s_i * 43) * 6.5)
					_draw_glow_bolt(
						PackedVector2Array([bp0, bp1, bp2]),
						Color(0.05, 0.68, 1.22, 0.34 * a),
						Color(0.24, 0.96, 1.38, 0.78 * a),
						Color(1.50, 1.66, 1.80, 0.88 * a),
						0.58
					)

			_draw_glow_bolt(
				cy_pts,
				Color(0.04, 0.66, 1.22, 0.46 * a),
				Color(0.20, 0.96, 1.40, 0.92 * a),
				Color(1.52, 1.68, 1.82, 0.98 * a),
				0.88
			)

		# 漂浮闪烁青/品红电离星尘微粒
		for mt in host_fx.beam_motes:
			var mx: float = float(mt["x"])
			var my: float = float(mt["y"]) + float(mt["vy"]) * age
			var msz: float = float(mt["sz"]) * a
			var m_col := Color(1.42, 0.28, 1.32, 0.82 * a) if bool(mt["magenta"]) else Color(0.32, 0.98, 1.42, 0.86 * a)
			draw_circle(Vector2(mx, my), msz * 1.45, Color(m_col.r, m_col.g, m_col.b, m_col.a * 0.42))
			draw_circle(Vector2(mx, my), msz * 0.68, Color(1.62, 1.68, 1.78, 0.94 * a))

		# -----------------------------------------------------------------
		# 4. 图1 & 图2复刻：沿水平直线光束分布的 3D 透视琥珀金光环 & 双轨青色激波门 + 品红弧波
		# -----------------------------------------------------------------
		var gold_anchors: Array[float] = [238.0, 710.0, 1190.0]
		for ga in gold_anchors:
			var gx: float = ga + ease_out * 32.0
			if gx < b_len - 50.0:
				var gry: float = lerpf(18.0, 27.0, ease_out)
				_draw_tilted_ring_rot(Vector2(gx, 0.0), 0.0, gry, 0.23, Color(1.22, 0.78, 0.14, 0.68 * a), 4.4)
				_draw_tilted_ring_rot(Vector2(gx, 0.0), 0.0, gry, 0.23, Color(1.62, 1.46, 0.86, 0.96 * a), 1.6)

		var cyan_portals: Array[float] = [356.0, 860.0, 1360.0]
		for cp in cyan_portals:
			var cx: float = cp + ease_out * 46.0
			if cx < b_len - 35.0:
				var cry: float = lerpf(28.0, 50.0, ease_out)
				# 尾随品红弧形等离子波纹 (复刻图2右侧紫色能量弧波!)
				_draw_tilted_ring_rot(Vector2(cx - 34.0, 0.0), 0.0, cry * 0.72, 0.42, Color(1.28, 0.16, 1.18, 0.62 * a), 3.0, -1.18, 1.18)
				_draw_tilted_ring_rot(Vector2(cx - 18.0, 0.0), 0.0, cry * 0.84, 0.42, Color(1.38, 0.24, 1.25, 0.72 * a), 2.4, -1.28, 1.28)
				# 双轨 3D 透视青色激波环与外围分段刻度弧 (复刻图1右侧双层青光环!)
				_draw_tilted_ring_rot(Vector2(cx, 0.0), 0.0, cry, 0.38, Color(0.14, 0.94, 1.38, 0.90 * a), 2.6)
				_draw_tilted_ring_rot(Vector2(cx + 8.0, 0.0), 0.0, cry * 0.82, 0.38, Color(1.15, 1.48, 1.62, 0.86 * a), 1.6)
				_draw_tilted_ring_rot(Vector2(cx - 4.0, 0.0), 0.0, cry * 1.14, 0.38, Color(0.22, 0.96, 1.42, 0.65 * a), 1.4, -1.05, 1.05)
				_draw_tilted_ring_rot(Vector2(cx - 4.0, 0.0), 0.0, cry * 1.14, 0.38, Color(0.22, 0.96, 1.42, 0.55 * a), 1.3, PI - 0.95, PI + 0.95)

		# -----------------------------------------------------------------
		# 5. 图4复刻：每个贯穿受击点严格位于水平光束轴线 (y = 0.0) 上的青-紫-品红倾斜冲击门 + 放射青白激光芒
		#    （彻底移除一切弯曲折射连线 _draw_refraction_curve，100% 纯水平直线贯穿！）
		# -----------------------------------------------------------------
		for h_i in range(host_fx.hit_dxs.size()):
			var hdx: float = host_fx.hit_dxs[h_i]
			var imp_c := Vector2(hdx, 0.0)
			var imp_r: float = lerpf(24.0, 62.0, ease_out)
			var tilt_rot: float = -0.22

			# 外围紫蓝光晕环 + 双道电光青冲击环 + 内核霓虹品红高能环 (1:1 对应图4色层!)
			_draw_tilted_ring_rot(imp_c, tilt_rot, imp_r * 1.06, 0.46, Color(0.52, 0.30, 1.28, 0.66 * a), 5.6)
			_draw_tilted_ring_rot(imp_c, tilt_rot, imp_r, 0.46, Color(0.16, 0.95, 1.42, 0.95 * a), 3.2)
			_draw_tilted_ring_rot(imp_c, tilt_rot, imp_r * 0.81, 0.46, Color(1.20, 1.50, 1.66, 0.92 * a), 2.1)
			_draw_tilted_ring_rot(imp_c, tilt_rot, imp_r * 0.52, 0.46, Color(1.46, 0.16, 1.08, 0.94 * a), 4.6)
			_draw_tilted_ring_rot(imp_c, tilt_rot, imp_r * 0.44, 0.46, Color(1.65, 0.85, 1.56, 0.88 * a), 1.5)

			# 环内放射裂变细电丝
			for rb_i in range(5):
				var rang: float = float(rb_i) * (TAU / 5.0) + age * 14.0
				var r_end := imp_c + Vector2(cos(rang) * imp_r * 0.55, sin(rang) * imp_r * 0.88)
				var r_mid := imp_c.lerp(r_end, 0.52) + Vector2(_hash_signed(tick_seed + h_i * 41 + rb_i * 13) * 6.0, _hash_signed(tick_seed + rb_i * 29) * 8.0)
				_draw_glow_bolt(
					PackedVector2Array([imp_c, r_mid, r_end]),
					Color(0.88, 0.12, 1.15, 0.42 * a),
					Color(0.32, 0.96, 1.42, 0.85 * a),
					Color(1.65, 1.72, 1.82, 0.94 * a),
					0.56
				)

			# 图4标志性超长斜向青白激光芒刺 + 中心8芒炽白星核
			var ray_angles: Array[float] = [-0.88, -0.42, 0.48, 0.92, 2.28, -2.35]
			for r_idx in range(ray_angles.size()):
				var ra: float = ray_angles[r_idx]
				var r_dir := Vector2.from_angle(ra)
				var r_nrm := r_dir.orthogonal()
				var r_len: float = (76.0 if (r_idx % 2 == 0) else 52.0) * (0.65 + 0.45 * ease_out)
				var r_w: float = 3.6 * a
				var outer_ray := PackedVector2Array([
					imp_c + r_nrm * r_w,
					imp_c + r_dir * r_len,
					imp_c - r_nrm * r_w,
				])
				draw_colored_polygon(outer_ray, Color(0.16, 0.94, 1.42, 0.86 * a))
				var core_ray := PackedVector2Array([
					imp_c + r_nrm * (r_w * 0.42),
					imp_c + r_dir * (r_len * 0.78),
					imp_c - r_nrm * (r_w * 0.42),
				])
				draw_colored_polygon(core_ray, Color(1.65, 1.74, 1.86, 0.96 * a))

			_draw_starburst(imp_c, 22.0 * (0.68 + 0.32 * a), 8, 0.2, Color(0.30, 0.96, 1.44, 0.92 * a), Color(1.78, 1.84, 1.94, 0.98 * a), 1.15)


class ArcOverloadShardLayer extends Node2D:
	var host_fx: ArcOverloadPulseVfx = null

	func _draw() -> void:
		if not is_instance_valid(host_fx):
			return
		var age: float = host_fx._age
		var u: float = clampf(age / ArcOverloadPulseVfx.DURATION, 0.0, 1.0)
		var a: float = clampf(1.0 - pow(u, 1.45), 0.0, 1.0)
		if a <= 0.02:
			return

		# 绘制图4飞溅的深色描边青/紫棱角能量晶体碎片 (锁死世界坐标命中点)
		for sh in host_fx.impact_shards:
			var world_p: Vector2 = (sh["world_origin"] as Vector2) + (sh["world_vel"] as Vector2) * (age * 0.78)
			var spos: Vector2 = to_local(world_p)
			var srot: float = float(sh["rot0"]) + float(sh["vrot"]) * age
			var poly: PackedVector2Array = sh["poly"] as PackedVector2Array
			var is_vio: bool = bool(sh["violet"])
			draw_set_transform(spos, srot, Vector2.ONE * (0.65 + 0.45 * a))
			var body_col := Color(0.56, 0.34, 0.96, 0.92 * a) if is_vio else Color(0.14, 0.84, 0.98, 0.94 * a)
			var dark_facet := Color(0.10, 0.08, 0.24, 0.92 * a) if is_vio else Color(0.04, 0.18, 0.28, 0.92 * a)
			draw_colored_polygon(poly, body_col)
			var half_facet := PackedVector2Array([poly[0], poly[2], poly[3]])
			draw_colored_polygon(half_facet, dark_facet)
			draw_line(poly[0], poly[1], Color(0.92, 0.99, 1.0, 0.96 * a), 1.5, true)
			var closed := PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]])
			draw_polyline(closed, Color(0.03, 0.06, 0.14, 0.94 * a), 1.2, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# =========================================================================
# ★ 星野奔跑落脚轻量霓虹水花涟漪 (复刻参考视频脚底青白水圈与向后飞溅水珠)
# =========================================================================
class HoshinoStepSplashVfx extends Node2D:
	var facing_dir: float = 1.0
	var _age: float = 0.0
	const DURATION: float = 0.22
	var _drops: Array[Dictionary] = []

	func _ready() -> void:
		z_index = 14
		var add_mat := CanvasItemMaterial.new()
		add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = add_mat
		for i in range(4):
			var back_vx: float = -facing_dir * randf_range(36.0, 92.0)
			_drops.append({
				"x0": randf_range(-6.0, 6.0),
				"vx": back_vx,
				"vy": -randf_range(58.0, 108.0),
				"sz": randf_range(1.6, 2.3),
			})

	func _process(delta: float) -> void:
		_age += delta
		if _age >= DURATION:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var u: float = clampf(_age / DURATION, 0.0, 1.0)
		var a: float = pow(1.0 - u, 1.35)
		var ease_out: float = 1.0 - pow(1.0 - u, 2.4)

		# 1. 地面扁平 3D 透视青白霓虹水波扩散椭圆环
		var rx: float = lerpf(7.0, 24.0, ease_out)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.24))
		draw_arc(Vector2.ZERO, rx, 0.0, TAU, 24, Color(0.18, 0.90, 1.35, 0.72 * a), 2.8, true)
		draw_arc(Vector2.ZERO, rx * 0.68, 0.0, TAU, 20, Color(1.35, 1.50, 1.65, 0.88 * a), 1.6, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 2. 向脚后斜上方飞溅的 4 滴轻巧青白抛物线水珠
		for d in _drops:
			var dx: float = float(d["x0"]) + float(d["vx"]) * _age
			var dy: float = float(d["vy"]) * _age + 240.0 * _age * _age
			if dy > 2.0:
				continue
			var pos := Vector2(dx, dy)
			var tail := pos - Vector2(float(d["vx"]), float(d["vy"]) + 480.0 * _age).normalized() * (float(d["sz"]) * 2.2 * a)
			draw_line(tail, pos, Color(0.28, 0.94, 1.38, 0.82 * a), float(d["sz"]), true)
			draw_circle(pos, float(d["sz"]) * 0.55, Color(1.42, 1.56, 1.72, 0.92 * a))


# =========================================================================
# ★ 星野 EMP 投掷起手掌心充能光球 + 挥臂青白新月轨迹残影 (还原参考图挥手甩雷动态)
# =========================================================================
class EmpHandChargeVfx extends Node2D:
	const DURATION: float = 0.11
	var _t: float = 0.0

	func _ready() -> void:
		z_index = 44
		var add_mat := CanvasItemMaterial.new()
		add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = add_mat

	func _process(delta: float) -> void:
		_t += delta
		if _t >= DURATION:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var u: float = clampf(_t / DURATION, 0.0, 1.0)
		var pulse: float = sin(u * PI)
		draw_circle(Vector2.ZERO, lerpf(6.0, 20.0, pulse), Color(0.0, 0.94, 1.0, 0.42 * pulse))
		draw_circle(Vector2.ZERO, lerpf(4.0, 11.0, pulse), Color(0.55, 0.98, 1.0, 0.78 * pulse))
		draw_circle(Vector2.ZERO, lerpf(2.0, 5.0, pulse), Color(1.0, 1.0, 1.0, 0.95 * pulse))
		draw_arc(Vector2.ZERO, lerpf(18.0, 7.0, u), u * 3.0, u * 3.0 + PI * 1.15, 16, Color(0.24, 0.98, 1.0, 0.9 * (1.0 - u)), 2.2, true)


class EmpThrowCrescentVfx extends Node2D:
	const DURATION: float = 0.18
	var facing_dir: float = 1.0
	var _t: float = 0.0

	func _ready() -> void:
		z_index = 45
		var add_mat := CanvasItemMaterial.new()
		add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = add_mat

	func _process(delta: float) -> void:
		_t += delta
		if _t >= DURATION:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var u: float = clampf(_t / DURATION, 0.0, 1.0)
		var ease_u: float = 1.0 - pow(1.0 - u, 3.0)
		var alpha: float = 1.0 - pow(u, 1.5)

		draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing_dir, 1.0))
		var rx: float = lerpf(26.0, 34.0, ease_u)
		var ry: float = lerpf(32.0, 42.0, ease_u)
		var segs: int = 20
		var a0: float = -2.05
		var a1: float = 0.42
		for i in range(segs):
			var f0: float = float(i) / float(segs)
			var f1: float = float(i + 1) / float(segs)
			var ang0: float = lerpf(a0, a1, f0)
			var ang1: float = lerpf(a0, a1, f1)
			var fm: float = 0.5 * (f0 + f1)
			var taper: float = sin(fm * PI)
			var p0 := Vector2(cos(ang0) * rx, sin(ang0) * ry)
			var p1 := Vector2(cos(ang1) * rx, sin(ang1) * ry)
			var c_outer := Color(0.45, 0.42, 1.0, 0.42 * alpha * taper).lerp(Color(0.0, 0.94, 1.0, 0.52 * alpha * taper), fm)
			var c_mid := Color(0.0, 0.96, 1.0, 0.94 * alpha * taper)
			var c_core := Color(0.95, 1.0, 1.0, 0.98 * alpha * taper)
			draw_line(p0, p1, c_outer, 11.0 * taper + 1.5, true)
			draw_line(p0, p1, c_mid, 5.2 * taper + 1.0, true)
			draw_line(p0, p1, c_core, 2.2 * taper + 0.6, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
