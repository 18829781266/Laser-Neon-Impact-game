extends Node
## 全局高帧率粒子、伤害跳字、弹壳物理抛射、AnimatedSprite2D残影、pixelfx 特效池

const COLOR_NEON_PINK := Color(1.0, 0.165, 0.52, 1.0)
const COLOR_TECH_CYAN := Color(0.0, 0.94, 1.0, 1.0)
const COLOR_CRIT_GOLD := Color(1.0, 0.92, 0.25, 1.0)
const PIXELFX_MANIFEST_PATH := "res://assets/vfx/pixelfx/manifest.json"

var vfx_root: Node2D = null
var _pxfx_bank: Dictionary = {}
var _live_sparks: int = 0
var _live_shells: int = 0
var _live_ghosts: int = 0
var _live_popups: int = 0
var _live_pixelfx: int = 0
var _is_mobile_web: bool = false
var _cached_enemies_frame: int = -1
var _cached_enemies: Array[Node] = []
var _cached_targets_frame: int = -1
var _cached_targets: Array[Node] = []

const MAX_LIVE_SPARKS: int = 26
const MAX_LIVE_SHELLS: int = 18
const MAX_LIVE_GHOSTS: int = 16
const MAX_LIVE_POPUPS: int = 24
const MAX_LIVE_PIXELFX_MOBILE: int = 18

func _ready() -> void:
	_is_mobile_web = OS.has_feature("web") or OS.has_feature("mobile")
	_load_pixelfx_bank()

## 同帧共享敌人列表，避免多枚投射物/技能每帧重复分配与拼接数组。
func get_cached_enemies() -> Array[Node]:
	var f := Engine.get_physics_frames() * 2 + (Engine.get_process_frames() & 1)
	if _cached_enemies_frame != f:
		_cached_enemies_frame = f
		_cached_enemies.clear()
		for n in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(n):
				_cached_enemies.append(n)
	return _cached_enemies

func get_cached_combat_targets() -> Array[Node]:
	var f := Engine.get_physics_frames() * 2 + (Engine.get_process_frames() & 1)
	if _cached_targets_frame != f:
		_cached_targets_frame = f
		_cached_targets.clear()
		for n in get_cached_enemies():
			if is_instance_valid(n):
				_cached_targets.append(n)
		for d in get_tree().get_nodes_in_group("destructibles"):
			if is_instance_valid(d):
				_cached_targets.append(d)
	return _cached_targets

func _load_pixelfx_bank() -> void:
	if not FileAccess.file_exists(PIXELFX_MANIFEST_PATH):
		# 资源包不可用时由本地语义特效层承接，不留空白，也不阻断开局。
		print("VfxManager: using local semantic effects for unavailable pixelfx assets.")
		return
	var raw_text: String = FileAccess.get_file_as_string(PIXELFX_MANIFEST_PATH)
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		push_warning("VfxManager: invalid pixelfx manifest JSON")
		return
	var manifest: Dictionary = parsed
	for key_var in manifest.keys():
		var fx_key: String = str(key_var)
		var entry: Dictionary = manifest[key_var]
		var tex_path: String = "res://assets/vfx/pixelfx/%s.png" % fx_key
		var tex: Texture2D = load(tex_path) as Texture2D
		if tex == null:
			push_warning("VfxManager: failed to load %s" % tex_path)
			continue
		var pivot_arr: Array = entry.get("pivot", [0, 0])
		var frame_size: Array = entry.get("frame_size", [1, 1])
		_pxfx_bank[fx_key] = {
			"tex": tex,
			"fps": float(entry.get("fps", 30)),
			"frames": int(entry.get("frames", 1)),
			"cols": int(entry.get("cols", 1)),
			"rows": int(entry.get("rows", 1)),
			"pivot": Vector2(float(pivot_arr[0]), float(pivot_arr[1])),
			"loop": bool(entry.get("loop", false)),
			"content_scale": maxf(0.01, float(entry.get("content_scale", 1.0))),
			"rest_length": maxf(1.0, float(entry.get("rest_length", float(frame_size[0]) - float(pivot_arr[0])))),
		}
	print("VfxManager: loaded %d pixelfx sprite sheets." % _pxfx_bank.size())

func get_canvas() -> Node2D:
	if is_instance_valid(vfx_root):
		return vfx_root
	var scene := get_tree().current_scene
	if scene is Node2D:
		return scene
	return null

## 播放 pixelfx 导出像素特效精灵表 (Nearest像素对齐 + HDR霓虹辉光增幅)
func spawn_pixelfx(
	fx_key: String,
	world_pos: Vector2,
	scale_val: float = 2.6,
	flip_x: bool = false,
	rot_rad: float = 0.0,
	hdr_boost: Color = Color(1.22, 1.18, 1.25, 1.0),
	z_idx: int = 44,
	max_duration: float = -1.0
) -> Node2D:
	if not _pxfx_bank.has(fx_key):
		var parent := get_canvas()
		if parent == null:
			return null
		var fallback := SemanticFxFallback.new()
		fallback.effect_key = fx_key
		fallback.global_position = world_pos
		fallback.rotation = rot_rad
		fallback.scale = Vector2((-1.0 if flip_x else 1.0) * scale_val, scale_val)
		fallback.tint = Color(minf(hdr_boost.r, 1.3), minf(hdr_boost.g, 1.3), minf(hdr_boost.b, 1.3))
		fallback.z_index = z_idx
		fallback.life = max_duration if max_duration > 0.0 else 0.58
		parent.add_child(fallback)
		return fallback
	var parent := get_canvas()
	if parent == null:
		return null
	if _is_mobile_web and _live_pixelfx >= MAX_LIVE_PIXELFX_MOBILE:
		return null

	var meta: Dictionary = _pxfx_bank[fx_key]
	var player := PixelFxSpritePlayer.new()
	player.global_position = world_pos
	player.rotation = rot_rad
	var final_scale: float = scale_val * float(meta.get("content_scale", 1.0))
	player.scale = Vector2((-1.0 if flip_x else 1.0) * final_scale, final_scale)
	player.z_index = z_idx
	player.set_meta("pixelfx_key", fx_key)
	if max_duration < 0.0:
		max_duration = float(meta.get("max_duration", -1.0))
	var should_loop: bool = bool(meta["loop"]) and max_duration < 0.0
	player.setup(
		meta["tex"] as Texture2D,
		float(meta["fps"]),
		int(meta["frames"]),
		int(meta["cols"]),
		int(meta["rows"]),
		meta["pivot"] as Vector2,
		should_loop,
		hdr_boost,
		max_duration
	)
	_live_pixelfx += 1
	player.tree_exited.connect(func() -> void: _live_pixelfx = maxi(0, _live_pixelfx - 1))
	parent.add_child(player)
	return player

## 将循环/长驻型 pixelfx 像素精灵直接挂载在投射物或技能实体上随宿主移动与销毁
func attach_looping_pixelfx(
	host_node: Node2D,
	fx_key: String,
	scale_val: float = 1.4,
	hdr_boost: Color = Color(1.28, 1.2, 1.32, 1.0),
	local_offset: Vector2 = Vector2.ZERO
) -> Node2D:
	if host_node == null or not is_instance_valid(host_node):
		return null
	if not _pxfx_bank.has(fx_key):
		var fallback := SemanticFxFallback.new()
		fallback.effect_key = fx_key
		fallback.position = local_offset
		fallback.scale = Vector2(scale_val, scale_val)
		fallback.tint = Color(minf(hdr_boost.r, 1.3), minf(hdr_boost.g, 1.3), minf(hdr_boost.b, 1.3))
		fallback.persistent = true
		host_node.add_child(fallback)
		return fallback
	var meta: Dictionary = _pxfx_bank[fx_key]
	var player := PixelFxSpritePlayer.new()
	player.position = local_offset
	var final_scale: float = scale_val * float(meta.get("content_scale", 1.0))
	player.scale = Vector2(final_scale, final_scale)
	player.set_meta("pixelfx_key", fx_key)
	player.setup(
		meta["tex"] as Texture2D,
		float(meta["fps"]),
		int(meta["frames"]),
		int(meta["cols"]),
		int(meta["rows"]),
		meta["pivot"] as Vector2,
		true,
		hdr_boost,
		-1.0
	)
	host_node.add_child(player)
	return player

func has_pixelfx(fx_key: String) -> bool:
	return _pxfx_bank.has(fx_key)

## 用横向电弧连接两个真实世界坐标；素材枢轴固定在起点，横向缩放到目标端点。
func spawn_beam_pixelfx(
	fx_key: String,
	start_pos: Vector2,
	end_pos: Vector2,
	thickness_scale: float = 0.90,
	tint: Color = Color(1.18, 1.32, 1.45, 1.0)
) -> Node2D:
	var delta_pos := end_pos - start_pos
	if not _pxfx_bank.has(fx_key):
		return spawn_pixelfx(fx_key, (start_pos + end_pos) * 0.5, 1.0, false, delta_pos.angle(), tint, 48, 0.24)
	var meta: Dictionary = _pxfx_bank[fx_key]
	var content_scale := float(meta["content_scale"])
	var scale_x := maxf(1.0, delta_pos.length()) / (float(meta["rest_length"]) * content_scale)
	var beam := spawn_pixelfx(fx_key, start_pos, scale_x, false, delta_pos.angle(), tint, 48, float(meta.get("max_duration", 0.36)))
	if beam != null:
		# 一次性设置非均匀缩放，避免逐分量写入导致 X 被重新归一化。
		beam.scale = Vector2(scale_x * content_scale, content_scale * thickness_scale)
	return beam

## 弹出伤害数字 (纯数字街头霓虹描边 + 抛物线弹跳 + 暴击钻石脉冲角标)
func spawn_damage_number(world_pos: Vector2, amount: int, is_crit: bool = false, custom_color: Color = Color.WHITE) -> void:
	var max_pop := 10 if _is_mobile_web else MAX_LIVE_POPUPS
	if amount <= 0 or _live_popups >= max_pop:
		return
	var parent := get_canvas()
	if parent == null:
		return
	var pop := CyberDamagePopupNode.new()
	pop.global_position = world_pos + Vector2(randf_range(-16.0, 16.0), -20.0)
	pop.amount = amount
	pop.is_crit = is_crit
	pop.custom_color = custom_color
	pop.z_index = 62 if is_crit else 60
	pop.lightweight = _is_mobile_web or _live_popups > 14
	_live_popups += 1
	pop.tree_exited.connect(func() -> void: _live_popups = maxi(0, _live_popups - 1))
	parent.add_child(pop)

## 星野开火弹壳物理抛射 + 落地清脆叮当彩蛋 (PRD 3.1)
func spawn_shell_casing(world_pos: Vector2, eject_dir: float, floor_y: float = 560.0) -> void:
	var max_sh := 5 if _is_mobile_web else MAX_LIVE_SHELLS
	if _live_shells >= max_sh:
		return
	var parent := get_canvas()
	if parent == null:
		return
	var shell := ShellParticle.new()
	shell.global_position = world_pos
	shell.vel = Vector2(eject_dir * randf_range(95.0, 175.0), randf_range(-240.0, -165.0))
	shell.floor_y = floor_y
	shell.z_index = 18
	_live_shells += 1
	shell.tree_exited.connect(func() -> void: _live_shells = maxi(0, _live_shells - 1))
	parent.add_child(shell)

## 霓虹火花 / 受击飞溅 / 机械零件破碎特效 (PRD 3.2)
func spawn_sparks(world_pos: Vector2, color: Color = COLOR_NEON_PINK, count: int = 12, speed_scale: float = 1.0, mechanical_debris: bool = false) -> void:
	var max_sp := 10 if _is_mobile_web else MAX_LIVE_SPARKS
	if _live_sparks >= max_sp:
		return
	var parent := get_canvas()
	if parent == null:
		return
	var burst := SparkBurst.new()
	burst.global_position = world_pos
	burst.base_color = color
	burst.particle_count = maxi(3, count / 2) if (_is_mobile_web or _live_sparks > 12) else count
	burst.speed_mult = speed_scale
	burst.has_debris = mechanical_debris
	burst.z_index = 45
	_live_sparks += 1
	burst.tree_exited.connect(func() -> void: _live_sparks = maxi(0, _live_sparks - 1))
	parent.add_child(burst)

## 角色冲刺/挥砍高帧率霓虹残影 (同时兼容 AnimatedSprite2D 与 Sprite2D!)
func spawn_afterimage(source_sprites: Array, tint: Color = Color(1.0, 0.18, 0.62, 0.55)) -> void:
	var max_gh := 5 if _is_mobile_web else MAX_LIVE_GHOSTS
	if _live_ghosts >= max_gh:
		return
	var parent := get_canvas()
	if parent == null:
		return
	var ghost_root := Node2D.new()
	ghost_root.z_index = 8
	_live_ghosts += 1
	ghost_root.tree_exited.connect(func() -> void: _live_ghosts = maxi(0, _live_ghosts - 1))
	parent.add_child(ghost_root)

	for item in source_sprites:
		if item is AnimatedSprite2D:
			var anim_sp := item as AnimatedSprite2D
			if not is_instance_valid(anim_sp) or anim_sp.sprite_frames == null or not anim_sp.visible:
				continue
			var anim_name: StringName = anim_sp.animation
			if not anim_sp.sprite_frames.has_animation(anim_name):
				continue
			var tex: Texture2D = anim_sp.sprite_frames.get_frame_texture(anim_name, anim_sp.frame)
			if tex == null:
				continue
			var copy_anim := Sprite2D.new()
			copy_anim.texture = tex
			copy_anim.texture_filter = anim_sp.texture_filter
			copy_anim.centered = anim_sp.centered
			copy_anim.offset = anim_sp.offset
			copy_anim.flip_h = anim_sp.flip_h
			copy_anim.global_transform = anim_sp.global_transform
			copy_anim.modulate = tint
			ghost_root.add_child(copy_anim)
		elif item is Sprite2D:
			var sp := item as Sprite2D
			if not is_instance_valid(sp) or sp.texture == null or not sp.visible:
				continue
			var copy := Sprite2D.new()
			copy.texture = sp.texture
			copy.texture_filter = sp.texture_filter
			copy.centered = sp.centered
			copy.offset = sp.offset
			copy.flip_h = sp.flip_h
			copy.global_transform = sp.global_transform
			copy.modulate = tint
			ghost_root.add_child(copy)

	var tw := ghost_root.create_tween()
	tw.tween_property(ghost_root, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(ghost_root.queue_free)


# --- pixelfx 精灵表帧动画播放节点 ---
class PixelFxSpritePlayer extends Node2D:
	var _sprite: Sprite2D
	var _fps: float = 30.0
	var _total_frames: int = 1
	var _loop: bool = false
	var _elapsed: float = 0.0
	var _max_duration: float = -1.0

	func setup(
		tex: Texture2D,
		fps_val: float,
		total_f: int,
		cols_val: int,
		rows_val: int,
		pivot_val: Vector2,
		loop_flag: bool,
		hdr_boost: Color,
		max_dur: float = -1.0
	) -> void:
		_fps = fps_val
		_total_frames = maxi(1, total_f)
		_loop = loop_flag
		_max_duration = max_dur

		_sprite = Sprite2D.new()
		_sprite.texture = tex
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.hframes = maxi(1, cols_val)
		_sprite.vframes = maxi(1, rows_val)
		_sprite.centered = false
		_sprite.offset = -pivot_val
		_sprite.modulate = hdr_boost
		_sprite.frame = 0
		add_child(_sprite)

	func _process(delta: float) -> void:
		_elapsed += delta
		if _max_duration > 0.0 and _elapsed >= _max_duration:
			queue_free()
			return
		var idx: int = int(_elapsed * _fps)
		if idx >= _total_frames:
			if _loop:
				_sprite.frame = idx % _total_frames
			else:
				queue_free()
				return
		else:
			_sprite.frame = idx


# --- 内部轻量高帧率弹壳节点 ---
class ShellParticle extends Node2D:
	var vel: Vector2 = Vector2.ZERO
	var rot_speed: float = 18.0
	var floor_y: float = 560.0
	var bounced: int = 0
	var life: float = 1.35

	func _ready() -> void:
		rot_speed = randf_range(-24.0, 24.0)

	func _process(delta: float) -> void:
		life -= delta
		if life <= 0.0:
			queue_free()
			return
		vel.y += 920.0 * delta
		global_position += vel * delta
		rotation += rot_speed * delta
		if global_position.y >= floor_y and vel.y > 0.0:
			global_position.y = floor_y
			vel.y = -vel.y * 0.42
			vel.x *= 0.62
			rot_speed *= 0.5
			if bounced == 0:
				AudioSynth.play_sfx("shell_clink", 0.92, 1.14, -13.0)
			bounced += 1
		if life < 0.35:
			modulate.a = life / 0.35
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(-4.0, -1.5, 8.0, 3.0), Color(1.0, 0.72, 0.25, 1.0))
		draw_rect(Rect2(-2.0, -1.5, 3.0, 3.0), Color(1.0, 0.25, 0.68, 1.0))


# --- 内部轻量高帧率火花与机械碎片节点 ---
class SparkBurst extends Node2D:
	var base_color: Color = Color(1.0, 0.2, 0.6)
	var particle_count: int = 12
	var speed_mult: float = 1.0
	var has_debris: bool = false
	var _pos := PackedVector2Array()
	var _vel := PackedVector2Array()
	var _sz := PackedFloat32Array()
	var _gear: Array[bool] = []
	var _col := PackedColorArray()
	var _age: float = 0.0
	var _max_life: float = 0.48

	func _ready() -> void:
		if has_debris:
			_max_life = 0.75
		_pos.resize(particle_count)
		_vel.resize(particle_count)
		_sz.resize(particle_count)
		_gear.resize(particle_count)
		_col.resize(particle_count)
		for i in range(particle_count):
			var ang := randf_range(0.0, TAU)
			var spd := randf_range(110.0, 380.0) * speed_mult
			var is_gear := has_debris and (i % 2 == 0)
			_pos[i] = Vector2.ZERO
			_vel[i] = Vector2(cos(ang), sin(ang)) * spd + (Vector2(0, -120.0) if is_gear else Vector2.ZERO)
			_sz[i] = randf_range(4.0, 8.5) if is_gear else randf_range(2.5, 5.5)
			_gear[i] = is_gear
			_col[i] = Color(0.55, 0.52, 0.72) if (is_gear and i % 4 == 0) else (Color(0.0, 0.94, 1.0) if i % 5 == 0 else base_color)

	func _process(delta: float) -> void:
		_age += delta
		if _age >= _max_life:
			queue_free()
			return
		var drag := 1.0 - 4.5 * delta
		for i in range(_pos.size()):
			var v := _vel[i]
			if _gear[i]:
				v.y += 780.0 * delta
			else:
				v *= drag
			_vel[i] = v
			_pos[i] += v * delta
		queue_redraw()

	func _draw() -> void:
		var t: float = 1.0 - (_age / _max_life)
		var alpha := clampf(t * 1.25, 0.0, 1.0)
		for i in range(_pos.size()):
			var c := _col[i]
			c.a = alpha
			var pos := _pos[i]
			var sz := _sz[i]
			if _gear[i]:
				draw_rect(Rect2(pos - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), c)
			else:
				var tail := pos - _vel[i].normalized() * (sz * 2.8 * t)
				draw_line(tail, pos, c, sz * 0.75)


# --- 街机斜切双层霓虹纯数字伤害跳字 (零文字前缀，高辨识度粗描边+硬阴影+暴击星芒) ---
class CyberDamagePopupNode extends Node2D:
	var amount: int = 0
	var is_crit: bool = false
	var custom_color: Color = Color.WHITE
	var lightweight: bool = false

	const LIFETIME: float = 0.58
	var _age: float = 0.0
	var _vel: Vector2 = Vector2.ZERO
	var _font_sz: int = 23
	var _txt: String = ""
	var _font: Font = null

	func _ready() -> void:
		_txt = str(amount)
		_font = CyberUiTheme.get_num_font()
		if _font == null:
			_font = ThemeDB.fallback_font
		_font_sz = (40 if amount >= 150 else 36) if is_crit else 23
		var vx: float = randf_range(-46.0, 46.0)
		var vy: float = -205.0 if is_crit else -160.0
		_vel = Vector2(vx, vy)
		var start_s: float = 1.85 if is_crit else 1.28
		scale = Vector2(start_s, start_s)

	func _process(delta: float) -> void:
		_age += delta
		if _age >= LIFETIME:
			queue_free()
			return
		_vel.y += 440.0 * delta
		position += _vel * delta

		var pop_dur: float = 0.13 if is_crit else 0.10
		if _age < pop_dur:
			var u: float = _age / pop_dur
			var start_s: float = 1.85 if is_crit else 1.28
			var s_val: float = lerpf(start_s, 1.0, 1.0 - pow(1.0 - u, 3.0))
			scale = Vector2(s_val, s_val)
		else:
			scale = Vector2.ONE
		queue_redraw()

	func _draw() -> void:
		var remain: float = LIFETIME - _age
		var a: float = clampf(remain / 0.20, 0.0, 1.0)
		if a <= 0.01:
			return

		var shear_xform := Transform2D(Vector2(1.0, 0.0), Vector2(-0.16, 1.0), Vector2.ZERO)
		draw_set_transform_matrix(shear_xform)

		var box_w: float = 160.0
		var pos_base := Vector2(-box_w * 0.5, float(_font_sz) * 0.35)

		if is_crit and _age < 0.16:
			var bu: float = _age / 0.16
			var ba: float = (1.0 - bu) * 0.90
			var br: float = lerpf(18.0, 44.0, bu)
			var spark_c := Color(1.0, 0.88, 0.25, ba)
			for i in range(4):
				var ang: float = float(i) * (PI * 0.5) + 0.35
				var p0 := Vector2.from_angle(ang) * (br * 0.45)
				var p1 := Vector2.from_angle(ang) * br
				draw_line(p0, p1, spark_c, 2.2 * (1.0 - bu * 0.5), true)

		if not lightweight:
			var glow_col := Color(1.0, 0.52, 0.08, 0.26 * a) if is_crit else Color(0.08, 0.85, 1.0, 0.18 * a)
			draw_circle(Vector2(0.0, -4.0), float(_font_sz) * (0.68 if is_crit else 0.52), glow_col)

		var shadow_off := Vector2(2.6, 3.6) if is_crit else Vector2(1.8, 2.5)
		draw_string(_font, pos_base + shadow_off, _txt, HORIZONTAL_ALIGNMENT_CENTER, box_w, _font_sz, Color(0.03, 0.01, 0.09, 0.94 * a))

		var outline_w: int = 4 if lightweight else (9 if is_crit else 6)
		draw_string_outline(_font, pos_base, _txt, HORIZONTAL_ALIGNMENT_CENTER, box_w, _font_sz, outline_w, Color(0.05, 0.02, 0.12, 0.98 * a))

		var fill_col: Color
		if custom_color != Color.WHITE:
			fill_col = Color(custom_color.r, custom_color.g, custom_color.b, a)
		elif is_crit:
			fill_col = Color(1.0, 0.80, 0.16, a)
		else:
			fill_col = Color(0.94, 0.99, 1.0, a)
		draw_string(_font, pos_base, _txt, HORIZONTAL_ALIGNMENT_CENTER, box_w, _font_sz, fill_col)

		if not lightweight:
			var hi_col := Color(1.0, 0.97, 0.72, 0.92 * a) if is_crit else Color(1.0, 1.0, 1.0, 0.85 * a)
			var hi_off := Vector2(0.0, -1.5) if is_crit else Vector2(0.0, -1.0)
			draw_string(_font, pos_base + hi_off, _txt, HORIZONTAL_ALIGNMENT_CENTER, box_w, _font_sz, hi_col)

		draw_set_transform_matrix(Transform2D.IDENTITY)
