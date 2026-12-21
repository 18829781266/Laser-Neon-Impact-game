extends CharacterBody2D
class_name EnemyBase
## 敌人通用基类 (二、三阶段升级版)
## 支持：正面防暴能量盾格挡、黄色体势条(Stance/Poise)、破盾 2.5 秒必暴击瘫痪、抛物线击飞撞墙机械破碎

var max_hp: int = 60
var hp: int = 60
var atk_mult: float = 1.0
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

var is_dead_ragdoll: bool = false
var _shattered: bool = false
var ragdoll_timer: float = 0.0
var sprite_node: Node2D = null

# Boss 三帧像素精灵（idle/attack/break）接入开关：关掉即恢复各 Boss 原代码 _draw() 本体绘制。
const USE_BOSS_SPRITES := true
var _boss_sprite: AnimatedSprite2D = null
# Tier 3 绿✚ 纳米护盾信标机共生供能链接源 (连接生效期间承受伤害减免 75% 且每秒回复体势!)
var shield_link_source: Node2D = null
var _top_telegraph_node: EnemyTelegraphOverlay = null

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
	var frames := load(frames_path) as SpriteFrames if ResourceLoader.exists(frames_path) else null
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
	if not boss_sprite_active():
		return
	_boss_sprite.visible = hp > 0
	_boss_sprite.flip_h = facing > 0.0
	var anim_name: StringName = &"break" if (broken or stance_broken_timer > 0.0) else (&"attack" if attacking else &"idle")
	if _boss_sprite.animation != anim_name or not _boss_sprite.is_playing():
		_boss_sprite.play(anim_name)
	_boss_sprite.speed_scale = 1.0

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
		var frames := load(path) as SpriteFrames if ResourceLoader.exists(path) else null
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
	var old := load(fallback_path) as SpriteFrames if ResourceLoader.exists(fallback_path) else null
	if old != null:
		anim.sprite_frames = old
		if old.has_animation(initial_anim):
			anim.play(initial_anim)
	return false

## 供子类在 z_index = 58 置顶层绘制绝不被爆炸遮挡的 108x54px 三件套主徽标与多拍时序槽!
func _draw_telegraph_overlay(_overlay: CanvasItem) -> void:
	pass

## 供具备本体俯冲/近身黄●弹反窗口的 Boss 重写 (如 B03 天坠螺旋断罪枪)
func try_parry_melee(_by_player: Node2D) -> bool:
	return false

class EnemyTelegraphOverlay extends Node2D:
	var host_enemy: EnemyBase = null
	func _ready() -> void:
		z_index = 58
		z_as_relative = false
	func _process(_delta: float) -> void:
		queue_redraw()
	func _draw() -> void:
		if is_instance_valid(host_enemy) and not host_enemy.is_dead_ragdoll and host_enemy.hp > 0:
			host_enemy._draw_telegraph_overlay(self)

func _physics_process(delta: float) -> void:
	if boss_sprite_active():
		_boss_sprite.visible = hp > 0
	if slow_timer > 0.0:
		slow_timer -= delta
		if slow_timer <= 0.0:
			slow_mult = 1.0

	var eff_delta := delta * slow_mult

	if is_dead_ragdoll:
		_process_ragdoll_flight(delta)
		return

	if flash_timer > 0.0:
		flash_timer -= delta
		if is_instance_valid(sprite_node):
			sprite_node.modulate = Color(4.2, 4.2, 4.5, 1.0) if flash_timer > 0.0 else Color.WHITE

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
		queue_redraw()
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
		queue_redraw()
		return

	if sprite_node is AnimatedSprite2D:
		(sprite_node as AnimatedSprite2D).speed_scale = 1.0
	_ai_tick(eff_delta)
	move_and_slide()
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
	slow_mult = mult
	slow_timer = maxf(slow_timer, duration)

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

	var final_dmg: int = amount
	var final_crit: bool = is_crit
	var final_stance_dmg: float = stance_dmg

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

	hp -= final_dmg
	flash_timer = 0.065
	if is_instance_valid(sprite_node):
		sprite_node.modulate = Color(4.2, 4.2, 4.5, 1.0)

	GameManager.register_hit(1)
	VfxManager.spawn_damage_number(global_position + Vector2(0, -95), final_dmg, final_crit)

	# 3. 削减体势条并检测 BREAK!! 破防瘫痪
	if has_stance_bar and stance_broken_timer <= 0.0 and hp > 0:
		stance = maxf(0.0, stance - final_stance_dmg)
		if stance <= 0.0:
			_on_stance_broken()

	if not is_elite and not is_boss and not has_frontal_shield:
		stun_timer = maxf(stun_timer, hit_stun)
		velocity = knockback
	elif stance_broken_timer > 0.0 and not is_boss:
		velocity = knockback * 0.55
	elif not is_boss:
		stun_timer = maxf(stun_timer, hit_stun * 0.30)
		velocity = knockback * 0.25

	if hp <= 0:
		if is_boss:
			# queue_free 帧末才生效，先关物理更新防 0 血再跑一帧 AI（与小怪死亡路径一致）。
			set_physics_process(false)
			_on_boss_defeated()
		else:
			_enter_parabolic_ragdoll_death(knockback)

func _on_stance_broken() -> void:
	stance_broken_timer = 2.5
	stun_timer = 2.5
	AudioSynth.play_sfx("stance_break", 0.95, 1.05, -1.0)
	GameManager.trigger_hitstop(0.09, 0.03)
	GameManager.request_shake(10.0, 0.18)
	VfxManager.spawn_pixelfx("crit_burst", global_position + Vector2(0, -35), 2.8)
	VfxManager.spawn_pixelfx("chain_zap", global_position + Vector2(0, -70), 2.5)
	VfxManager.spawn_sparks(global_position + Vector2(0, -70), VfxManager.COLOR_CRIT_GOLD, 18, 1.3)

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
		_shatter_explode()
		return
	ragdoll_timer = 0.52
	var launch_x := signf(knockback.x) * maxf(absf(knockback.x), 360.0)
	if absf(launch_x) < 10.0:
		launch_x = -facing * 360.0
	velocity = Vector2(launch_x, minf(knockback.y, -260.0))
	GameManager.register_kill(is_elite)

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
