extends CharacterBody2D
class_name EnemyBase
## 敌人通用基类 (二、三阶段升级版)
## 支持：正面防暴能量盾格挡、黄色体势条(Stance/Poise)、破盾 2.5 秒必暴击瘫痪、抛物线击飞撞墙机械破碎

var max_hp: int = 60
var hp: int = 60
var atk_mult: float = 1.0
var ai_speed_mult: float = 1.0
var is_elite: bool = false
var is_boss: bool = false
var uses_gravity: bool = true
var target_player: PlayerController = null

# 体势条与正面盾牌机制 (《超合金冲击》体势破防 ×《合金弹头》重甲博弈)
var has_stance_bar: bool = false
var max_stance: float = 100.0
var stance: float = 100.0
var stance_broken_timer: float = 0.0
var has_frontal_shield: bool = false

var facing: float = -1.0
var stun_timer: float = 0.0
var flash_timer: float = 0.0
var slow_mult: float = 1.0
var slow_timer: float = 0.0
var acid_stacks: int = 0
var acid_timer: float = 0.0
var frost_stacks: int = 0
var frost_timer: float = 0.0

var is_dead_ragdoll: bool = false
var _shattered: bool = false
var ragdoll_timer: float = 0.0
var sprite_node: Node2D = null

static var _sprite_frames_cache: Dictionary = {}

# Boss 体型放大 + 多段血条集中配置表
# 注：CampaignData.apply_post_ready_scaling 跳过 is_boss，难度/关卡 hp_mult 不缩放 Boss 血量，
# 因此每条血量 bar_hp = round(原总血量 * bar_mult) 即为最终值；若实测偏肉，优先降 bar_mult，不减 bars。
const BOSS_BIG_CONFIG := {
	"B01": {"stage": "S03", "scale": 1.55, "bars": 4,  "bar_mult": 1.00, "atk_mult": 1.28, "freq_mult": 1.54}, # ARES-01 重盾破城者: 1250×4 = 5000
	"B02": {"stage": "S06", "scale": 1.65, "bars": 6,  "bar_mult": 1.00, "atk_mult": 1.30, "freq_mult": 1.58}, # TITAN-09 霓虹粉碎者: 1750×6 = 10500
	"B03": {"stage": "S10", "scale": 1.60, "bars": 6,  "bar_mult": 1.00, "atk_mult": 1.30, "freq_mult": 1.60}, # VALKYRIE-07 苍穹裂风使: 2150×6 = 12900
	"B04": {"stage": "S15", "scale": 1.70, "bars": 8,  "bar_mult": 1.10, "atk_mult": 1.32, "freq_mult": 1.62}, # ARCADIA-X 神圣蜂巢母舰: 2860×8 = 22880
	"B05": {"stage": "S18", "scale": 1.60, "bars": 10, "bar_mult": 1.10, "atk_mult": 1.34, "freq_mult": 1.65}, # KAGERO-ZERO 影流剑圣·零式: 3025×10 = 30250
	"B06": {"stage": "S20", "scale": 1.70, "bars": 10, "bar_mult": 1.10, "atk_mult": 1.35, "freq_mult": 1.65}, # CHRONOS-IV 时空裁决官: 3410×10 = 34100
	"B07": {"stage": "S23", "scale": 1.80, "bars": 12, "bar_mult": 1.20, "atk_mult": 1.38, "freq_mult": 1.70}, # SURTR-08 炼狱熔炉巨神: 4380×12 = 52560
	"B08": {"stage": "S25", "scale": 1.90, "bars": 16, "bar_mult": 1.20, "atk_mult": 1.40, "freq_mult": 1.74}, # OUROBOROS-Ω 衔尾蛇神明核心: 5400×16 = 86400
}

const MEDKIT_DROP_CHANCE: float = 0.24
const MEDKIT_ELITE_DROP_CHANCE: float = 0.45
var force_medkit_drop: bool = false

var boss_code: String = ""
var boss_base_hp: int = 0
var boss_body_scale: float = 1.0
var boss_hp_bars: int = 1
var boss_bar_hp: int = 0
var boss_bar_invuln_timer: float = 0.0
var boss_freq_mult: float = 1.0

# Boss 三帧像素精灵（idle/attack/break）接入开关：关掉即恢复各 Boss 原代码 _draw() 本体绘制。
const USE_BOSS_SPRITES := true
var _boss_sprite: AnimatedSprite2D = null
var _hud_was_drawn: bool = true

static func _load_cached_frames(path: String) -> SpriteFrames:
	if _sprite_frames_cache.has(path):
		return _sprite_frames_cache[path] as SpriteFrames
	if not ResourceLoader.exists(path):
		return null
	var sf := load(path) as SpriteFrames
	if sf != null:
		_sprite_frames_cache[path] = sf
	return sf
# Tier 3 绿✚ 纳米护盾信标机共生供能链接源 (连接生效期间承受伤害减免 75% 且每秒回复体势!)
var shield_link_source: Node2D = null
# Boss 竞技场边界（生成时由 demo_stage 经 set_arena_bounds 注入；未注入时各 Boss 在 _ready 按出生点兜底）
var arena_min_x: float = 5180.0
var arena_max_x: float = 6320.0
var _bounds_init: bool = false

func _ready() -> void:
	collision_layer = 2
	collision_mask = 8
	add_to_group("enemies")

## Boss 精灵是否已成功接入（本体 _draw 据此跳过，预警/部件绘制不受影响）。
func boss_sprite_active() -> bool:
	return USE_BOSS_SPRITES and is_instance_valid(_boss_sprite)

## 创建 Boss 三帧 AnimatedSprite2D。精灵默认朝左、脚底对齐原点（offset_y 来自 atlas.json）。
## z_index=-1 使父节点 _draw 的预警框/光束与部件子节点绘制在精灵之上。
func setup_boss_sprite(frames_path: String, offset_y: float) -> bool:
	if not USE_BOSS_SPRITES:
		return false
	var frames := _load_cached_frames(frames_path)
	if frames == null:
		push_warning("Boss sprite frames missing: " + frames_path)
		return false
	var anim := AnimatedSprite2D.new()
	anim.name = "BossSprite"
	anim.sprite_frames = frames
	anim.centered = true
	anim.offset = Vector2(0.0, offset_y)
	anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	anim.z_index = -1
	add_child(anim)
	_boss_sprite = anim
	sprite_node = anim
	update_boss_sprite(false)
	return true

## 按状态切帧：破防 > 攻击 > 待机。facing 向右时水平翻转（原图朝左）。
func update_boss_sprite(attacking: bool, broken: bool = false) -> void:
	play_boss_clip(&"attack" if attacking else &"idle", broken)

## 通用多动画驱动器（防非循环单次动画播完末帧闪回第 0 帧）。
func play_boss_clip(clip: StringName, broken: bool = false, speed_sc: float = 1.0, backwards: bool = false) -> void:
	if not boss_sprite_active():
		return
	_boss_sprite.visible = hp > 0
	_boss_sprite.flip_h = facing > 0.0
	var want: StringName = &"break" if (broken or stance_broken_timer > 0.0) else clip
	var sf := _boss_sprite.sprite_frames
	if sf == null:
		return
	if not sf.has_animation(want):
		want = &"attack" if (want != &"idle" and sf.has_animation(&"attack")) else &"idle"
	var is_loop := sf.get_animation_loop(want)
	if _boss_sprite.animation != want:
		if backwards:
			_boss_sprite.play_backwards(want)
		else:
			_boss_sprite.play(want)
	elif is_loop:
		if backwards and _boss_sprite.speed_scale >= 0.0:
			_boss_sprite.play_backwards(want)
		elif not backwards and (not _boss_sprite.is_playing() or _boss_sprite.speed_scale < 0.0):
			_boss_sprite.play(want)
	_boss_sprite.speed_scale = -absf(speed_sc) if backwards else absf(speed_sc)

# 小怪新像素精灵（E01~E08 三帧：移动 A/B + 攻击）接入开关：关掉即恢复旧 forge 外观。
const USE_NEW_ENEMY_SPRITES := true
const NEW_ENEMY_FRAMES := {
	"E01": "res://assets/sprites/enemies_new/e01_suicide_drone_frames.tres",
	"E02": "res://assets/sprites/enemies_new/e02_heavy_shield_frames.tres",
	"E03": "res://assets/sprites/enemies_new/e03_cyber_ninja_frames.tres",
	"E04": "res://assets/sprites/enemies_new/e04_railgun_frames.tres",
	"E05": "res://assets/sprites/enemies_new/e05_mortar_frames.tres",
	"E06": "res://assets/sprites/enemies_new/e06_aegis_relay_frames.tres",
	"E07": "res://assets/sprites/enemies_new/e07_mag_hound_frames.tres",
	"E08": "res://assets/sprites/enemies_new/e08_refract_sniper_frames.tres",
}
# 飞行单位精灵内容居中对齐碰撞中心；地面单位脚底对齐原点。
const NEW_ENEMY_AIRBORNE := ["E01", "E06"]
var new_enemy_sprite_active: bool = false

## 给小怪 AnimatedSprite2D 装配精灵：优先新三帧图集（nearest、按帧高对齐脚底/中心），
## 开关关闭或资源缺失时回退旧 forge 图集并保留调用方原 offset/scale。返回是否用了新精灵。
## 新精灵默认朝右，flip_h 逻辑与旧精灵一致（facing<0 时翻转），调用方无需改动。
func apply_enemy_sprite(anim: AnimatedSprite2D, code: String, fallback_path: String, initial_anim: StringName) -> bool:
	new_enemy_sprite_active = false
	if USE_NEW_ENEMY_SPRITES and NEW_ENEMY_FRAMES.has(code):
		var path := str(NEW_ENEMY_FRAMES[code])
		var frames := _load_cached_frames(path)
		if frames != null and frames.has_animation(initial_anim):
			anim.sprite_frames = frames
			anim.centered = true
			anim.scale = Vector2.ONE
			anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			anim.modulate = Color.WHITE
			var frame_h := 0.0
			var tex := frames.get_frame_texture(initial_anim, 0)
			if tex != null:
				frame_h = float(tex.get_height())
			anim.offset = Vector2.ZERO if code in NEW_ENEMY_AIRBORNE else Vector2(0.0, -frame_h * 0.5)
			anim.play(initial_anim)
			new_enemy_sprite_active = true
			return true
		push_warning("New enemy sprite missing, fallback to forge: " + path)
	var old := _load_cached_frames(fallback_path)
	if old != null:
		anim.sprite_frames = old
		if old.has_animation(initial_anim):
			anim.play(initial_anim)
	return false

## Boss 竞技场边界注入（8 个 Boss 共用，原各复制一份）。
func set_arena_bounds(min_x: float, max_x: float) -> void:
	arena_min_x = min_x
	arena_max_x = max_x
	_bounds_init = true

## 在 add_child 之前预置 Boss 体型倍率，避免覆盖测试（如 boss_sprite_verify）在 instantiate_boss 后的自定义缩放。
func preapply_boss_scale(code: String) -> void:
	if not BOSS_BIG_CONFIG.has(code):
		return
	var cfg: Dictionary = BOSS_BIG_CONFIG[code]
	boss_code = code
	boss_body_scale = float(cfg["scale"])
	scale = Vector2.ONE * boss_body_scale

## 应用集中配置的 Boss 体型与多段血条（必须在各 Boss _ready 设置原 max_hp 之后调用）。
func apply_boss_big_config(code: String) -> void:
	if not BOSS_BIG_CONFIG.has(code):
		return
	var cfg: Dictionary = BOSS_BIG_CONFIG[code]
	boss_code = code
	boss_base_hp = max_hp
	boss_bar_hp = maxi(1, int(roundf(float(boss_base_hp) * float(cfg["bar_mult"]))))
	boss_hp_bars = maxi(1, int(cfg["bars"]))
	max_hp = boss_bar_hp * boss_hp_bars
	hp = max_hp
	boss_body_scale = float(cfg["scale"])
	atk_mult = float(cfg.get("atk_mult", 1.30))
	boss_freq_mult = float(cfg.get("freq_mult", 1.38))
	sync_boss_hud_meta()
	if is_equal_approx(scale.x, 1.0):
		scale = Vector2.ONE * boss_body_scale

func is_boss_punish_window() -> bool:
	return false

func is_boss_downtime_phase() -> bool:
	return int(get("phase")) == 0

func get_boss_cadence_scale() -> float:
	if not is_boss or boss_freq_mult <= 1.0:
		return 1.0
	if is_boss_downtime_phase():
		return 1.0 + (boss_freq_mult - 1.0) * 2.05
	return 1.0 + (boss_freq_mult - 1.0) * 0.46

func sync_boss_hud_meta() -> void:
	GameManager.active_boss_bars = boss_hp_bars
	GameManager.active_boss_bar_hp = boss_bar_hp

func get_boss_current_bar_index() -> int:
	if hp <= 0:
		return 0
	if boss_hp_bars <= 1 or boss_bar_hp <= 0:
		return 1
	return clampi(int(ceilf(float(hp) / float(boss_bar_hp))), 1, boss_hp_bars)

## 回血仅限当前血条上限内，防止把已击破的血段重新奶回来。
func heal_boss_in_current_bar(amount: int) -> void:
	if amount <= 0 or hp <= 0:
		return
	if boss_hp_bars > 1 and boss_bar_hp > 0:
		var cap_hp := get_boss_current_bar_index() * boss_bar_hp
		hp = mini(cap_hp, hp + amount)
	else:
		hp = mini(max_hp, hp + amount)

## 供 Boss 非致死机制扣血（弹反坠机、矩阵反噬、见切破招、热冲击等）复用破段门控。
func apply_boss_self_damage(loss: int) -> int:
	if loss <= 0 or hp <= 0 or (is_boss and boss_bar_invuln_timer > 0.0):
		return 0
	if is_boss and boss_hp_bars > 1 and boss_bar_hp > 0:
		var cur_bar := get_boss_current_bar_index()
		if cur_bar > 1:
			var floor_hp := (cur_bar - 1) * boss_bar_hp
			if hp - loss <= floor_hp:
				var actual := hp - floor_hp
				hp = floor_hp
				_on_boss_hp_bar_broken(cur_bar - 1)
				return actual
			hp -= loss
			return loss
	var new_hp := maxi(1, hp - loss)
	var applied := hp - new_hp
	hp = new_hp
	return applied

func begin_world_draw() -> void:
	var inv_s := Vector2(1.0 / maxf(0.01, absf(scale.x)), 1.0 / maxf(0.01, absf(scale.y)))
	draw_set_transform(-global_position * inv_s, 0.0, inv_s)

func end_world_draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _get_boss_arena_margin() -> float:
	match boss_code:
		"B04":
			return 230.0
		"B08":
			return 185.0
		"B06":
			return 135.0
		"B02", "B07":
			return 112.0
		_:
			return 88.0

## 供具备本体俯冲/近身黄●弹反窗口的 Boss 重写 (如 B03 天坠螺旋断罪枪)
func try_parry_melee(_by_player: Node2D) -> bool:
	return false

func _physics_process(delta: float) -> void:
	if boss_sprite_active():
		_boss_sprite.visible = hp > 0
	if slow_timer > 0.0:
		slow_timer -= delta
		if slow_timer <= 0.0:
			slow_mult = 1.0
	if acid_timer > 0.0:
		acid_timer -= delta
		if acid_timer <= 0.0:
			acid_stacks = 0
	if frost_timer > 0.0:
		frost_timer -= delta
		if frost_timer <= 0.0:
			frost_stacks = 0

	var eff_delta := delta * slow_mult * ai_speed_mult * get_boss_cadence_scale()

	if is_dead_ragdoll:
		_process_ragdoll_flight(delta)
		return

	if flash_timer > 0.0:
		flash_timer -= delta
		if is_instance_valid(sprite_node):
			sprite_node.modulate = Color(4.2, 4.2, 4.5, 1.0) if flash_timer > 0.0 else _get_status_tint()
	elif boss_bar_invuln_timer > 0.0:
		boss_bar_invuln_timer = maxf(0.0, boss_bar_invuln_timer - delta)
		if is_instance_valid(sprite_node):
			var p_glow := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.028)
			sprite_node.modulate = Color(1.30 + 0.35 * p_glow, 1.24 + 0.32 * p_glow, 1.40 + 0.35 * p_glow, 1.0) if boss_bar_invuln_timer > 0.0 else _get_status_tint()
	elif is_instance_valid(sprite_node) and stance_broken_timer <= 0.0:
		sprite_node.modulate = _get_status_tint()
	if flash_timer > 0.0 and boss_bar_invuln_timer > 0.0:
		boss_bar_invuln_timer = maxf(0.0, boss_bar_invuln_timer - delta)

	# 全 Boss 霸体免疫受击僵直与破防瘫痪（保留离线 _hold_paralyzed_sprite 供图集检查）
	if is_boss:
		stance_broken_timer = 0.0
		stun_timer = 0.0

	# 破防瘫痪倒计时 (2.5秒全攻击必暴击!)
	if stance_broken_timer > 0.0:
		stance_broken_timer -= delta
		_hold_paralyzed_sprite(true)
		if is_instance_valid(sprite_node) and flash_timer <= 0.0 and not boss_sprite_active():
			sprite_node.modulate = Color(1.4, 1.25, 0.45, 1.0)
		if uses_gravity:
			if not is_on_floor():
				velocity.y += 1350.0 * delta
		else:
			velocity.y = move_toward(velocity.y, 0.0, 950.0 * delta)
		velocity.x = move_toward(velocity.x, 0.0, 1100.0 * delta)
		if stance_broken_timer <= 0.0:
			stance = max_stance
			if is_instance_valid(sprite_node):
				sprite_node.modulate = Color.WHITE
				if sprite_node is AnimatedSprite2D:
					(sprite_node as AnimatedSprite2D).speed_scale = 1.0
		move_and_slide()
		_request_redraw_if_needed()
		return

	if stun_timer > 0.0:
		stun_timer -= delta
		if stun_timer > 0.08:
			_hold_paralyzed_sprite(false)
		if uses_gravity:
			if not is_on_floor():
				velocity.y += 1350.0 * delta
		else:
			velocity.y = move_toward(velocity.y, 0.0, 950.0 * delta)
		velocity.x = move_toward(velocity.x, 0.0, 950.0 * delta)
		move_and_slide()
		_request_redraw_if_needed()
		return

	if sprite_node is AnimatedSprite2D:
		(sprite_node as AnimatedSprite2D).speed_scale = 1.0
	_ai_tick(eff_delta)
	move_and_slide()
	if is_boss and _bounds_init and arena_max_x - arena_min_x > 400.0:
		var m_x := _get_boss_arena_margin()
		global_position.x = clampf(global_position.x, arena_min_x + m_x, arena_max_x - m_x)
	_request_redraw_if_needed()

func _needs_hud_or_custom_redraw() -> bool:
	return is_boss or is_elite or has_stance_bar or hp < max_hp or stance_broken_timer > 0.0 or is_instance_valid(shield_link_source)

func _request_redraw_if_needed() -> void:
	var need := _needs_hud_or_custom_redraw()
	if need or _hud_was_drawn:
		_hud_was_drawn = need
		queue_redraw()

## 敌人被破防瘫痪或受击硬直期间切换为低速待机或暂停冻结动画帧
func _hold_paralyzed_sprite(slow_idle: bool) -> void:
	if boss_sprite_active():
		# 体势破防瘫痪期直接切 break 帧（专属坠机/卡墙等由各 Boss 在 _ai_tick 传入 broken）。
		if slow_idle:
			update_boss_sprite(false, true)
		else:
			_boss_sprite.pause()
		return
	if not (sprite_node is AnimatedSprite2D):
		return
	var anim_sp := sprite_node as AnimatedSprite2D
	if slow_idle and anim_sp.sprite_frames != null and anim_sp.sprite_frames.has_animation(&"idle"):
		if anim_sp.animation != &"idle" or not anim_sp.is_playing():
			anim_sp.play(&"idle")
		anim_sp.speed_scale = 0.35
	else:
		anim_sp.pause()

func _ai_tick(_delta: float) -> void:
	pass

func apply_slow(mult: float, duration: float) -> void:
	if is_boss:
		mult = maxf(mult, 0.88)
	slow_mult = minf(slow_mult, mult)
	slow_timer = maxf(slow_timer, duration)

func apply_acid(add_stacks: int = 1) -> void:
	acid_stacks = mini(10, acid_stacks + add_stacks)
	acid_timer = 5.5

func apply_frost_stack() -> bool:
	frost_stacks += 1
	frost_timer = 4.0
	apply_slow(0.62, 2.2)
	if frost_stacks >= 2:
		frost_stacks = 0
		if not is_boss:
			stun_timer = maxf(stun_timer, 1.1)
		else:
			apply_slow(0.50, 1.8)
		return true
	return false

func _get_status_tint() -> Color:
	if frost_stacks > 0:
		return Color(0.68, 0.96, 1.35, 1.0)
	if acid_stacks > 0:
		var k := float(acid_stacks) / 10.0
		return Color(lerpf(1.0, 0.62, k), lerpf(1.0, 1.28, k), lerpf(1.0, 0.56, k), 1.0)
	return Color.WHITE

func take_damage(
	amount: int,
	knockback: Vector2,
	is_crit: bool = false,
	hit_stun: float = 0.05,
	stance_dmg: float = 14.0,
	bypass_frontal_shield: bool = false,
	source_x: float = -99999.0
) -> void:
	if is_dead_ragdoll or hp <= 0:
		return
	if is_boss and boss_bar_invuln_timer > 0.0:
		AudioSynth.play_sfx("shield_clang", 1.35, 1.48, -6.0)
		VfxManager.spawn_sparks(global_position + Vector2(0.0, -90.0), Color(1.0, 0.92, 0.55), 5, 0.65)
		return

	var final_dmg: int = amount
	var final_crit: bool = is_crit
	var final_stance_dmg: float = stance_dmg
	var blocked_frontal_shield: bool = false

	# 0. Tier 3 绿✚ 共生护盾链路保护判定 (提示玩家先断绿链信标!)
	if is_instance_valid(shield_link_source) and stance_broken_timer <= 0.0:
		final_dmg = maxi(1, int(float(final_dmg) * 0.25))
		final_stance_dmg *= 0.25
		final_crit = false
		AudioSynth.play_sfx("shield_clang", 1.25, 1.35, -5.5)

	# 1. 破防瘫痪期间：全伤害强制必暴击 + 雷恩断头台处决印额外倍率!
	if stance_broken_timer > 0.0:
		final_crit = true
		var is_guillotine: bool = SaveManager.has_chip("ryan_execution_guillotine") and GameManager.selected_char == "ryan"
		var break_mult: float = 2.35 if is_guillotine else 1.75
		final_dmg = int(float(amount) * (break_mult / (1.65 if is_crit else 1.0)))

	# 2. 正面防暴护盾判定 (普通正面子弹减伤85%，背击双倍削韧!)
	elif has_frontal_shield and not bypass_frontal_shield and source_x > -90000.0:
		var hit_from_front: bool = signf(source_x - global_position.x) == facing
		if hit_from_front:
			blocked_frontal_shield = true
			final_dmg = maxi(1, int(float(amount) * 0.15))
			final_crit = false
			final_stance_dmg = stance_dmg * 0.55
			AudioSynth.play_sfx("shield_clang", 0.92, 1.12, -5.0)
			VfxManager.spawn_pixelfx("shield_ricochet", global_position + Vector2(facing * 42.0, -32.0), 2.3, facing < 0.0)
			VfxManager.spawn_sparks(global_position + Vector2(facing * 42.0, -68.0), VfxManager.COLOR_TECH_CYAN, 6, 0.7)
		else:
			# 绕后背击奖励!
			final_stance_dmg = stance_dmg * 2.2
			final_crit = true
			final_dmg = int(float(amount) * 1.35)

	if acid_stacks > 0:
		final_dmg = int(roundf(float(final_dmg) * (1.0 + 0.03 * float(acid_stacks))))

	var gated_break := false
	var broken_remaining_bars := 0
	if is_boss and boss_hp_bars > 1 and boss_bar_hp > 0:
		var cur_bar := get_boss_current_bar_index()
		if cur_bar > 1:
			var bar_floor_hp := (cur_bar - 1) * boss_bar_hp
			if hp - final_dmg <= bar_floor_hp:
				hp = bar_floor_hp
				gated_break = true
				broken_remaining_bars = cur_bar - 1
			else:
				hp -= final_dmg
		else:
			hp -= final_dmg
	else:
		hp -= final_dmg

	flash_timer = 0.065
	if is_instance_valid(sprite_node):
		sprite_node.modulate = Color(4.2, 4.2, 4.5, 1.0)

	GameManager.register_hit(1)
	VfxManager.spawn_damage_number(global_position + Vector2(0, -95), final_dmg, final_crit)

	if gated_break:
		_on_boss_hp_bar_broken(broken_remaining_bars)
		return

	# 3. 削减体势条并检测 BREAK!! 破防瘫痪
	if has_stance_bar and stance_broken_timer <= 0.0 and hp > 0:
		stance = maxf(0.0, stance - final_stance_dmg)
		if stance <= 0.0:
			_on_stance_broken()

	var eff_knock := knockback
	if uses_gravity and is_on_floor() and stance_broken_timer <= 0.0 and hp > 0 and eff_knock.y > -120.0:
		eff_knock.y = 0.0

	if not is_elite and not is_boss and not has_frontal_shield:
		stun_timer = maxf(stun_timer, hit_stun)
		velocity = eff_knock
	elif stance_broken_timer > 0.0 and not is_boss:
		velocity = eff_knock * 0.55
	elif not is_boss and not blocked_frontal_shield:
		stun_timer = maxf(stun_timer, hit_stun * 0.30)
		velocity = eff_knock * 0.25

	if hp <= 0:
		if is_boss:
			# queue_free 帧末才生效，先关物理更新防 0 血再跑一帧 AI（与小怪死亡路径一致）。
			set_physics_process(false)
			_on_boss_defeated()
		else:
			_enter_parabolic_ragdoll_death(knockback)

func _on_stance_broken() -> void:
	if is_boss:
		stance = max_stance
		stance_broken_timer = 0.0
		stun_timer = 0.0
		AudioSynth.play_sfx("stance_break", 0.98, 1.08, -1.5)
		GameManager.request_shake(8.5, 0.14)
		VfxManager.spawn_pixelfx("crit_burst", global_position + Vector2(0, -55), 2.5)
		VfxManager.spawn_sparks(global_position + Vector2(0, -70), VfxManager.COLOR_CRIT_GOLD, 16, 1.25)
		return
	stance_broken_timer = 2.5
	stun_timer = 2.5
	AudioSynth.play_sfx("stance_break", 0.95, 1.05, -1.0)
	GameManager.trigger_hitstop(0.09, 0.03)
	GameManager.request_shake(10.0, 0.18)
	VfxManager.spawn_pixelfx("crit_burst", global_position + Vector2(0, -35), 2.8)
	VfxManager.spawn_pixelfx("chain_zap", global_position + Vector2(0, -70), 2.5)
	VfxManager.spawn_sparks(global_position + Vector2(0, -70), VfxManager.COLOR_CRIT_GOLD, 18, 1.3)

func _on_boss_hp_bar_broken(remaining_bars: int) -> void:
	boss_bar_invuln_timer = 0.8
	stance = max_stance
	if stance_broken_timer > 0.0:
		stance_broken_timer = 0.0
		stun_timer = 0.0
		if is_instance_valid(sprite_node):
			sprite_node.modulate = Color.WHITE
			if sprite_node is AnimatedSprite2D:
				(sprite_node as AnimatedSprite2D).speed_scale = 1.0
	_clear_unparried_enemy_projectiles()
	AudioSynth.play_sfx("stance_break", 0.88, 0.96, 0.5)
	AudioSynth.play_sfx("ult_boom", 1.12, 1.22, -2.0)
	GameManager.request_shake(16.0, 0.28)
	VfxManager.spawn_pixelfx("emp_nova", global_position + Vector2(0.0, -90.0), 3.0)
	VfxManager.spawn_pixelfx("crit_burst", global_position + Vector2(0.0, -90.0), 2.8)
	VfxManager.spawn_sparks(global_position + Vector2(0.0, -90.0), Color(1.0, 0.86, 0.32), 26, 1.5, true)
	GameManager.boss_bar_shattered.emit(remaining_bars, boss_hp_bars)

func _clear_unparried_enemy_projectiles() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for n in tree.get_nodes_in_group("enemy_projectiles"):
		if not is_instance_valid(n) or n.is_queued_for_deletion():
			continue
		if n.get("is_parried") == true:
			continue
		if n is Node2D:
			VfxManager.spawn_sparks((n as Node2D).global_position, Color(1.0, 0.88, 0.42), 5, 0.65)
		n.queue_free()

func _on_boss_defeated() -> void:
	pass

func _enter_parabolic_ragdoll_death(knockback: Vector2) -> void:
	is_dead_ragdoll = true
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 0
	if not is_boss:
		# 小怪原地爆甲：不移位、不翻转整具尸体；碎片只属于短寿命视觉实体。
		velocity = Vector2.ZERO
		set_physics_process(false)
		var burst := preload("res://scripts/art/enemy_armor_burst.gd").new()
		burst.global_position = global_position + Vector2(0.0, -48.0)
		burst.accent = VfxManager.COLOR_TECH_CYAN if is_elite else VfxManager.COLOR_NEON_PINK
		var canvas := VfxManager.get_canvas()
		if canvas != null:
			canvas.add_child(burst)
		GameManager.register_kill(is_elite)
		_try_drop_medkit()
		_shatter_explode()
		return
	ragdoll_timer = 0.52
	var launch_x := signf(knockback.x) * maxf(absf(knockback.x), 360.0)
	if absf(launch_x) < 10.0:
		launch_x = -facing * 360.0
	velocity = Vector2(launch_x, minf(knockback.y, -260.0))
	GameManager.register_kill(is_elite)

func _try_drop_medkit() -> void:
	var parent_node := get_parent()
	if parent_node == null:
		return
	var chance := MEDKIT_ELITE_DROP_CHANCE if is_elite else MEDKIT_DROP_CHANCE
	if force_medkit_drop or randf() < chance:
		var med := StageInteractables.HealthPackPickup.new()
		med.global_position = global_position + Vector2(0.0, -32.0)
		parent_node.call_deferred("add_child", med)

func _process_ragdoll_flight(delta: float) -> void:
	ragdoll_timer -= delta
	velocity.y += 1280.0 * delta
	if is_instance_valid(sprite_node):
		sprite_node.rotation += 16.0 * signf(velocity.x) * delta
		sprite_node.modulate = Color(2.2, 0.5, 1.2, 1.0)
	move_and_slide()

	if is_on_wall() or (is_on_floor() and ragdoll_timer < 0.38) or ragdoll_timer <= 0.0:
		_shatter_explode()

func _shatter_explode() -> void:
	if _shattered:
		return
	_shattered = true
	set_physics_process(false)
	var col := VfxManager.COLOR_TECH_CYAN if is_elite else VfxManager.COLOR_NEON_PINK
	VfxManager.spawn_pixelfx("shatter_debris", global_position, 2.1 if is_elite else 1.6)
	if is_elite:
		VfxManager.spawn_pixelfx("plasma_boom", global_position + Vector2(0, -50), 2.4)
	VfxManager.spawn_sparks(global_position + Vector2(0, -40), col, 22 if is_elite else 14, 1.25, true)
	AudioSynth.play_sfx("explode", 0.85 if is_elite else 1.0, 1.18, -4.0)
	GameManager.request_shake(11.0 if is_elite else 5.5, 0.16)
	queue_free()

func _draw() -> void:
	if is_dead_ragdoll:
		return
	# 绘制护盾供能气泡光环 (科技青蓝，不与治疗绿混淆)
	if is_instance_valid(shield_link_source):
		draw_circle(Vector2(0, -56), 54.0, Color(0.18, 0.92, 1.0, 0.14))
		draw_arc(Vector2(0, -56), 54.0, 0.0, TAU, 28, Color(0.18, 0.92, 1.0, 0.85), 2.5, true)
	if is_boss:
		return
	if hp >= max_hp and not is_elite and not has_stance_bar:
		return

	var bar_w: float = 84.0 if (is_elite or has_stance_bar) else 48.0
	var bar_h: float = 6.0 if (is_elite or has_stance_bar) else 5.0
	var y_off: float = -124.0 if (is_elite or has_stance_bar) else -74.0
	var ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
	draw_rect(Rect2(-bar_w * 0.5 - 1, y_off - 1, bar_w + 2, bar_h + 2), Color(0.05, 0.02, 0.12, 0.92))
	var fill_col := Color(0.0, 0.95, 1.0) if is_elite else Color(1.0, 0.2, 0.62)
	draw_rect(Rect2(-bar_w * 0.5, y_off, bar_w * ratio, bar_h), fill_col)

	# 绘制黄色体势条
	if has_stance_bar:
		var sy := y_off + bar_h + 3.0
		draw_rect(Rect2(-bar_w * 0.5 - 1, sy - 1, bar_w + 2, 6.0), Color(0.05, 0.02, 0.12, 0.92))
		if stance_broken_timer <= 0.0:
			var s_ratio := clampf(stance / maxf(1.0, max_stance), 0.0, 1.0)
			draw_rect(Rect2(-bar_w * 0.5, sy, bar_w * s_ratio, 4.5), Color(1.0, 0.82, 0.18))
