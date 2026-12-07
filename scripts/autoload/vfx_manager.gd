extends Node
## 全局高帧率粒子、伤害跳字、弹壳物理抛射、AnimatedSprite2D残影、pixelfx 与 agent-sprite-forge 特效池

const COLOR_NEON_PINK := Color(1.0, 0.165, 0.52, 1.0)
const COLOR_TECH_CYAN := Color(0.0, 0.94, 1.0, 1.0)
const COLOR_CRIT_GOLD := Color(1.0, 0.92, 0.25, 1.0)
const PIXELFX_MANIFEST_PATH := "res://assets/vfx/pixelfx/manifest.json"
const FORGE_FX_FRAMES_PATH := "res://assets/vfx/forge_fx/godot_export/godot/godot_export.tres"

var vfx_root: Node2D = null
var _pxfx_bank: Dictionary = {}
var _forge_fx_frames: SpriteFrames = null

func _ready() -> void:
	if ResourceLoader.exists(FORGE_FX_FRAMES_PATH):
		_forge_fx_frames = load(FORGE_FX_FRAMES_PATH) as SpriteFrames
	_load_pixelfx_bank()

func _load_pixelfx_bank() -> void:
	if not FileAccess.file_exists(PIXELFX_MANIFEST_PATH):
		push_warning("VfxManager: missing pixelfx manifest at %s" % PIXELFX_MANIFEST_PATH)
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
		_pxfx_bank[fx_key] = {
			"tex": tex,
			"fps": float(entry.get("fps", 30)),
			"frames": int(entry.get("frames", 1)),
			"cols": int(entry.get("cols", 1)),
			"rows": int(entry.get("rows", 1)),
			"pivot": Vector2(float(pivot_arr[0]), float(pivot_arr[1])),
			"loop": bool(entry.get("loop", false)),
		}
	print("VfxManager: loaded %d pixelfx sprite sheets + forge_fx=%s." % [_pxfx_bank.size(), str(_forge_fx_frames != null)])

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
		return null
	var parent := get_canvas()
	if parent == null:
		return null

	var meta: Dictionary = _pxfx_bank[fx_key]
	var player := PixelFxSpritePlayer.new()
	player.global_position = world_pos
	player.rotation = rot_rad
	player.scale = Vector2((-1.0 if flip_x else 1.0) * scale_val, scale_val)
	player.z_index = z_idx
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
	if host_node == null or not is_instance_valid(host_node) or not _pxfx_bank.has(fx_key):
		return null
	var meta: Dictionary = _pxfx_bank[fx_key]
	var player := PixelFxSpritePlayer.new()
	player.position = local_offset
	player.scale = Vector2(scale_val, scale_val)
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

## 播放 agent-sprite-forge (codeart2d -> export_engine.py) 导出的 Godot SpriteFrames 像素特效
func spawn_forge_fx(
	clip_name: String,
	world_pos: Vector2,
	scale_vec: Vector2 = Vector2(2.4, 2.4),
	rot_rad: float = 0.0,
	hdr_boost: Color = Color(1.3, 1.2, 1.35, 1.0),
	z_idx: int = 44
) -> AnimatedSprite2D:
	if _forge_fx_frames == null or not _forge_fx_frames.has_animation(clip_name):
		return null
	var parent := get_canvas()
	if parent == null:
		return null
	var anim := AnimatedSprite2D.new()
	anim.sprite_frames = _forge_fx_frames
	anim.centered = false
	anim.offset = Vector2(-48.0, -52.0) # neon_codeart.fx.json origin [48, 52]
	anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	anim.global_position = world_pos
	anim.scale = scale_vec
	anim.rotation = rot_rad
	anim.modulate = hdr_boost
	anim.z_index = z_idx
	parent.add_child(anim)
	anim.play(clip_name)
	anim.animation_finished.connect(anim.queue_free)
	return anim

## 弹出伤害数字 (暴击放大弹出 + 霓虹描边)
func spawn_damage_number(world_pos: Vector2, amount: int, is_crit: bool = false, custom_color: Color = Color.WHITE) -> void:
	var parent := get_canvas()
	if parent == null:
		return
	var holder := Node2D.new()
	holder.global_position = world_pos + Vector2(randf_range(-14.0, 14.0), -20.0)
	holder.z_index = 60
	parent.add_child(holder)

	var lbl := Label.new()
	lbl.text = ("CRIT! %d" % amount) if is_crit else str(amount)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var font_sz: int = 30 if is_crit else 20
	lbl.add_theme_font_size_override("font_size", font_sz)
	var col: Color = COLOR_CRIT_GOLD if is_crit else custom_color
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.02, 0.14, 1.0))
	lbl.add_theme_constant_override("outline_size", 6)
	lbl.position = Vector2(-60.0, -20.0)
	lbl.custom_minimum_size = Vector2(120.0, 40.0)
	holder.add_child(lbl)

	holder.scale = Vector2(1.75, 1.75) if is_crit else Vector2(1.15, 1.15)

	var tw := holder.create_tween()
	tw.set_parallel(true)
	tw.tween_property(holder, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "position:y", holder.position.y - (68.0 if is_crit else 44.0), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "modulate:a", 0.0, 0.25).set_delay(0.32)
	tw.chain().tween_callback(holder.queue_free)

## 星野开火弹壳物理抛射 + 落地清脆叮当彩蛋 (PRD 3.1)
func spawn_shell_casing(world_pos: Vector2, eject_dir: float, floor_y: float = 560.0) -> void:
	var parent := get_canvas()
	if parent == null:
		return
	var shell := ShellParticle.new()
	shell.global_position = world_pos
	shell.vel = Vector2(eject_dir * randf_range(95.0, 175.0), randf_range(-240.0, -165.0))
	shell.floor_y = floor_y
	shell.z_index = 18
	parent.add_child(shell)

## 霓虹火花 / 受击飞溅 / 机械零件破碎特效 (PRD 3.2)
func spawn_sparks(world_pos: Vector2, color: Color = COLOR_NEON_PINK, count: int = 12, speed_scale: float = 1.0, mechanical_debris: bool = false) -> void:
	var parent := get_canvas()
	if parent == null:
		return
	var burst := SparkBurst.new()
	burst.global_position = world_pos
	burst.base_color = color
	burst.particle_count = count
	burst.speed_mult = speed_scale
	burst.has_debris = mechanical_debris
	burst.z_index = 45
	parent.add_child(burst)

## 角色冲刺/挥砍高帧率霓虹残影 (同时兼容 AnimatedSprite2D 与 Sprite2D!)
func spawn_afterimage(source_sprites: Array, tint: Color = Color(1.0, 0.18, 0.62, 0.55)) -> void:
	var parent := get_canvas()
	if parent == null:
		return
	var ghost_root := Node2D.new()
	ghost_root.z_index = 8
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
			copy_anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
			copy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	var _pts: Array[Dictionary] = []
	var _age: float = 0.0
	var _max_life: float = 0.48

	func _ready() -> void:
		if has_debris:
			_max_life = 0.75
		for i in range(particle_count):
			var ang := randf_range(0.0, TAU)
			var spd := randf_range(110.0, 380.0) * speed_mult
			var is_gear := has_debris and (i % 2 == 0)
			_pts.append({
				"pos": Vector2.ZERO,
				"vel": Vector2(cos(ang), sin(ang)) * spd + (Vector2(0, -120.0) if is_gear else Vector2.ZERO),
				"size": randf_range(4.0, 8.5) if is_gear else randf_range(2.5, 5.5),
				"gear": is_gear,
				"col": Color(0.55, 0.52, 0.72) if (is_gear and i % 4 == 0) else (Color(0.0, 0.94, 1.0) if i % 5 == 0 else base_color)
			})

	func _process(delta: float) -> void:
		_age += delta
		if _age >= _max_life:
			queue_free()
			return
		for p in _pts:
			if p["gear"]:
				p["vel"].y += 780.0 * delta
			else:
				p["vel"] *= (1.0 - 4.5 * delta)
			p["pos"] += p["vel"] * delta
		queue_redraw()

	func _draw() -> void:
		var t: float = 1.0 - (_age / _max_life)
		for p in _pts:
			var c: Color = p["col"]
			c.a = clampf(t * 1.25, 0.0, 1.0)
			var pos: Vector2 = p["pos"]
			var sz: float = p["size"]
			if p["gear"]:
				draw_rect(Rect2(pos - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), c)
			else:
				var tail: Vector2 = pos - p["vel"].normalized() * (sz * 2.8 * t)
				draw_line(tail, pos, c, sz * 0.75)
