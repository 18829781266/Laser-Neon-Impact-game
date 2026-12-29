extends Node
class_name UltimateAttacks
## 双角色全屏终极觉醒技演出系统
## - 雷恩(Ryan)：超压迫召唤觉醒技「深渊巨鱼破土吞噬」，现总时长 5.35 秒：
##   * 第一阶段 (0.0 ~ 1.5s)：冥界沼泽展开，用户冒泡音与密集水泡同步持续 1.5 秒
##   * 第二阶段 (1.5 ~ 4.68s)：破水、跃起、扑咬和雷暴保持原动作速度；咆哮 PCM 原样保留
##   * 第三阶段 (4.68 ~ 5.35s)：巨鱼潜入沼泽，水泡余波与水纹收尾。
## - 星野(Hoshino)：超重型架设式「远古粒子炮」(Ancient Trigger，总时长 9.0 秒三阶段史诗演出)

const TEX_ABYSSAL_WHALE_HORIZ := preload("res://assets/sprites/ryan_forge/abyssal_whale_horizontal.png")
const TEX_ANCIENT_CANNON := preload("res://assets/sprites/hoshino_forge/ancient_cannon.png")
const SHADER_REALISTIC_LASER := preload("res://assets/shaders/realistic_laser_beam.gdshader")
const SHADER_CANNON_LIQUID := preload("res://assets/shaders/cannon_liquid_chamber.gdshader")

## 释放雷恩召唤类终极爆发技「深渊巨鱼破土吞噬」(Abyssal Leviathan Devour)
static func spawn_ryan_abyssal_leviathan(parent: Node2D, player: Node2D, start_pos: Vector2, facing: float = 1.0) -> AbyssalLeviathanDevour:
	var summon := AbyssalLeviathanDevour.new()
	summon.facing = facing if absf(facing) > 0.1 else 1.0
	summon.player_ref = player
	if is_instance_valid(player) and player.has_method("start_abyss_summon_stance"):
		player.call("start_abyss_summon_stance", AbyssalLeviathanDevour.TOTAL_DURATION)
	# 超宽冥界沼泽始终铺展于主战场地面 (y=620)，避免在窄跳台释放时沼泽悬空，同时纵向判定覆盖全场高低空敌军!
	summon.global_position = Vector2(start_pos.x, 620.0)
	# 前1.50秒冒泡严格对应破水前阶段，随后完整播放原3秒咆哮音，保持原速与单次触发。
	AudioSynth.play_sfx("leviathan_whale_user", 1.0, 1.0, -3.5)
	parent.add_child(summon)
	return summon

## 释放星野 9.0 秒三阶段超重型架设式「远古粒子炮」(Ancient Trigger)：向脚下发射射线寻找实体地面/平台原地锚定部署，星野可自由走动、跳跃并协同射击
static func spawn_hoshino_ancient_cannon(parent: Node2D, player: Node2D, facing: float = 1.0) -> AncientParticleCannon:
	var cannon := AncientParticleCannon.new()
	cannon.player_ref = player
	cannon.facing = facing if absf(facing) > 0.1 else 1.0
	var p_pos: Vector2 = player.global_position if is_instance_valid(player) else Vector2(200.0, 620.0)
	var deploy_pos := Vector2(p_pos.x, minf(p_pos.y, 620.0))
	if is_instance_valid(parent):
		var space := parent.get_world_2d().direct_space_state
		if space != null:
			# 向下探测物理层 8（地面与平台）以固定炮台着陆标高，避免空中开大时炮台悬空
			var q := PhysicsRayQueryParameters2D.create(p_pos + Vector2(0.0, -16.0), Vector2(p_pos.x, 636.0), 8)
			q.collide_with_bodies = true
			q.collide_with_areas = false
			var hit := space.intersect_ray(q)
			if not hit.is_empty() and (hit["normal"] as Vector2).y < -0.5:
				deploy_pos = Vector2(p_pos.x, (hit["position"] as Vector2).y)
			elif p_pos.y <= 624.0:
				deploy_pos = Vector2(p_pos.x, 620.0)
	cannon.global_position = deploy_pos
	if is_instance_valid(player) and player.has_method("start_siege_cannon_stance"):
		player.call("start_siege_cannon_stance", AncientParticleCannon.TOTAL_DURATION)
	parent.add_child(cannon)
	return cannon


# =========================================================================
# 雷恩终极召唤实体：「深渊冥鲸破浪吞噬」(1:1 复刻《DNF》鬼泣怖拉修视频节奏与弯弓潜水轨迹!)
# - 28段脊椎弯曲网格 (Polygon2D)：巨鲸沿抛物线拱桥真实弯曲脊背——鱼头已俯冲扎入前方沼泽时，鱼尾仍在后方沼泽下，绝不整条悬空!
# =========================================================================
class AbyssalLeviathanDevour extends Node2D:
	const PRELUDE_EXTRA: float = 1.00   # 用户指定：冒泡前奏由 0.50s 延长到 1.50s；破水后节奏不变
	const PHASE1_END: float = 0.50 + PRELUDE_EXTRA
	const APEX_MOMENT: float = 0.94 + PRELUDE_EXTRA     # 破水上升仍为 0.44s
	const BITE_MOMENT: float = 1.08 + PRELUDE_EXTRA     # 顶点至扑咬仍为 0.14s，伤害数值不变
	const SUBMERGE_DONE: float = 3.68 + PRELUDE_EXTRA   # 顺序下沉仍为 2.74s
	const TOTAL_DURATION: float = 4.35 + PRELUDE_EXTRA  # 收尾仍为 0.67s，总长 5.35s

	const SLICE_COUNT: int = 40
	const WHALE_TEX_W: float = 960.0
	const WHALE_TEX_H: float = 560.0
	const ARCH_XC: float = 420.0
	const ARCH_YC: float = 440.0
	const ARCH_R: float = 565.0
	const ARCH_MAX_ANG: float = 1.15    # 顶部圆弧段平滑衔接 66° 深渊潜地切线隧道
	const WHALE_TOP_TAIL: float = 440.0
	const WHALE_TOP_HEAD: float = 655.0 # 超巨型鱼头与紫晶躯干高度(较原版放大逾一倍，极具压迫感!)
	const WHALE_BOT_H: float = 385.0    # 恒定小于圆弧半径(565px)，内圈半径180px>0，100%零自交不丢面!
	const WHALE_S_LEN: float = 3.44     # 严格保证鱼头已潜入前方地面后，躯干与鱼尾才依次滑过地面，绝不同时悬空!
	const SUBMERGE_CRUSH_OFFSETS := [0.47, 0.97, 1.47]

	var facing: float = 1.0
	var player_ref: Node2D = null
	var _t: float = 0.0
	var _extra_plunge_done: bool = false
	var _submerge_crush_idx: int = 0
	var _abyss_hit_count: int = 0

	var _water_clip: Control = null
	var _ghost_poly: Polygon2D = null
	var _whale_poly: Polygon2D = null
	var _jaw_local: Vector2 = Vector2.ZERO
	var _fish_visible_above: bool = false
	var _sky_lightning: AbyssalSkyLightning = null

	var _phase2_breached: bool = false
	var _bite_triggered: bool = false
	var _submerge_splash_done: bool = false

	var _boil_accum: float = 0.0
	var _bubble_accum: float = 0.0
	var _arc_seed: float = 0.0
	var _mist_wisps: Array[Dictionary] = []
	var _bubbles: Array[Dictionary] = []
	var _droplets: Array[Dictionary] = []
	var _embers: Array[Dictionary] = []
	var _water_rings: Array[Dictionary] = []

	func _ready() -> void:
		z_index = 46
		_sky_lightning = AbyssalSkyLightning.new()
		add_child(_sky_lightning)
		# 超宽幅对称水面裁剪层 (-3600..+3600, 高1500px)，仅在底边 y = +4 处裁剪沼泽水面以下部分!
		_water_clip = Control.new()
		_water_clip.position = Vector2(-3600.0, -1496.0)
		_water_clip.size = Vector2(7200.0, 1500.0)
		_water_clip.clip_contents = true
		_water_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_water_clip)

		_ghost_poly = _create_whale_ribbon_mesh(Color(0.38, 0.20, 0.95, 0.34))
		_water_clip.add_child(_ghost_poly)

		_whale_poly = _create_whale_ribbon_mesh(Color(1.06, 1.05, 1.18, 0.96))
		_water_clip.add_child(_whale_poly)

		# 预生成冥界沼泽升腾幽暗雾气团
		for i in range(26):
			_mist_wisps.append({
				"x_u": randf_range(0.04, 0.96),
				"y": randf_range(-8.0, 4.0),
				"vy": randf_range(-56.0, -26.0),
				"rx": randf_range(30.0, 72.0),
				"ry": randf_range(12.0, 26.0),
				"ph": randf_range(0.0, TAU),
				"violet": i % 2 == 0,
			})

		# 初始立即冒出一批沸腾冥界水泡
		_spawn_swamp_bubbles(facing * 260.0, 340.0, 18)

		GameManager.request_shake(8.5, 0.35)
		VfxManager.spawn_pixelfx("skill_ground_slam", global_position + Vector2(facing * 120.0, 2.0), 2.5, facing < 0.0, 0.0, Color(0.45, 0.35, 1.45, 0.95))

	func _create_whale_ribbon_mesh(tint: Color) -> Polygon2D:
		var poly := Polygon2D.new()
		poly.texture = TEX_ABYSSAL_WHALE_HORIZ
		poly.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		poly.color = tint
		poly.visible = false

		var uvs := PackedVector2Array()
		var dummy_pts := PackedVector2Array()
		for i in range(SLICE_COUNT + 1):
			var u_px: float = (float(i) / float(SLICE_COUNT)) * WHALE_TEX_W
			uvs.append(Vector2(u_px, 0.0))
			uvs.append(Vector2(u_px, WHALE_TEX_H))
			dummy_pts.append(Vector2.ZERO)
			dummy_pts.append(Vector2.ZERO)

		# 80个显式三顶点三角形网格，100%杜绝弯曲变形丢面!
		var tris: Array = []
		for i in range(SLICE_COUNT):
			var b_idx: int = i * 2
			tris.append(PackedInt32Array([b_idx, b_idx + 2, b_idx + 3]))
			tris.append(PackedInt32Array([b_idx, b_idx + 3, b_idx + 1]))

		poly.polygon = dummy_pts
		poly.uv = uvs
		poly.polygons = tris
		return poly

	# C1 连续同心圆拱 + 深渊陡潜切线轨迹：
	# 破水点约 x=+66px，最高拱顶外脊直达 y=-495px，入水吞噬点约 x=+774px (全程处于玩家镜头视野内!)
	func _arch_point(s: float) -> Vector2:
		if absf(s) <= ARCH_MAX_ANG:
			var nx: float = sin(s)
			var ny: float = -cos(s)
			return Vector2(facing * (ARCH_XC + ARCH_R * nx), ARCH_YC + ARCH_R * ny)
		var sg: float = 1.0 if s > 0.0 else -1.0
		var a: float = sg * ARCH_MAX_ANG
		var nx2: float = sin(a)
		var ny2: float = -cos(a)
		var tx: float = cos(a)
		var ty: float = sin(a)
		var extra: float = (s - a) * ARCH_R
		return Vector2(facing * (ARCH_XC + ARCH_R * nx2 + tx * extra), ARCH_YC + ARCH_R * ny2 + ty * extra)

	func _arch_up_normal(s: float) -> Vector2:
		var clamped_s: float = clampf(s, -ARCH_MAX_ANG, ARCH_MAX_ANG)
		return Vector2(facing * sin(clamped_s), -cos(clamped_s))

	func _update_whale_mesh(poly: Polygon2D, s_head: float, height_scale: float) -> void:
		var s_tail: float = s_head - WHALE_S_LEN
		var clip_off := _water_clip.position
		var pts := PackedVector2Array()
		pts.resize((SLICE_COUNT + 1) * 2)
		var h_bot: float = WHALE_BOT_H * height_scale
		for i in range(SLICE_COUNT + 1):
			var u_frac: float = float(i) / float(SLICE_COUNT)
			var s_i: float = lerpf(s_tail, s_head, u_frac)
			var center_p: Vector2 = _arch_point(s_i) - clip_off
			var up_n: Vector2 = _arch_up_normal(s_i)
			var boost_t: float = clampf((u_frac - 0.26) / 0.52, 0.0, 1.0)
			var smooth_b: float = boost_t * boost_t * (3.0 - 2.0 * boost_t)
			var h_top: float = lerpf(WHALE_TOP_TAIL, WHALE_TOP_HEAD, smooth_b) * height_scale
			pts[i * 2] = center_p + up_n * h_top
			pts[i * 2 + 1] = center_p - up_n * h_bot
		poly.polygon = pts

	func _get_swamp_span() -> Vector2:
		var expand_u: float = clampf(_t / 0.30, 0.0, 1.0)
		var ease_open: float = 1.0 - pow(1.0 - expand_u, 3.0)
		var shrink_u: float = 1.0
		if _t > SUBMERGE_DONE + 0.02:
			shrink_u = clampf((TOTAL_DURATION - _t) / (TOTAL_DURATION - SUBMERGE_DONE - 0.02), 0.0, 1.0)
			shrink_u = pow(shrink_u, 1.45)
		var span_scale: float = ease_open * shrink_u
		var center_x: float = facing * 435.0
		var half_w: float = 610.0 * span_scale
		return Vector2(center_x - half_w, center_x + half_w)

	func _get_head_s(time_sec: float) -> float:
		# 双段式非对称速度曲线 —— 【快出破水 · 顺序慢沉】：
		# 1) 快速跃出段保持 0.44s：PHASE1_END -> APEX_MOMENT，破水曲线不变
		# 2) 顺序慢沉段保持 2.74s：APEX_MOMENT -> SUBMERGE_DONE，轨迹与伤害不变
		if time_sec <= APEX_MOMENT:
			var u_up: float = clampf((time_sec - PHASE1_END) / (APEX_MOMENT - PHASE1_END), 0.0, 1.0)
			var fast_ease: float = 1.0 - pow(1.0 - u_up, 2.05)
			return lerpf(-0.78, 0.80, fast_ease)
		else:
			var u_down: float = clampf((time_sec - APEX_MOMENT) / (SUBMERGE_DONE - APEX_MOMENT), 0.0, 1.0)
			var slow_heavy: float = pow(u_down, 1.05)
			return lerpf(0.80, 4.12, slow_heavy)

	func _process(delta: float) -> void:
		_t += delta
		if _t >= TOTAL_DURATION:
			queue_free()
			return

		_arc_seed += delta * 34.0
		_update_particles(delta)

		# 1.50 秒前奏持续密集冒泡，破水后的泡群与收尾同步顺延。
		if _t < SUBMERGE_DONE - 0.33:
			_bubble_accum += delta
			var b_interval: float = 0.042 if _t < PHASE1_END else 0.075
			if _bubble_accum >= b_interval:
				_bubble_accum = 0.0
				_spawn_swamp_bubbles(facing * 315.0, 380.0, 5 if _t < PHASE1_END else 3)

		if _t < PHASE1_END:
			_process_phase1_swamp_boil(delta)
		elif _t < SUBMERGE_DONE:
			_process_phase2_and_dive(delta)
		else:
			_whale_poly.visible = false
			_ghost_poly.visible = false
			_fish_visible_above = false

		queue_redraw()

	# --- 第一阶段 (0.0 ~ 1.50s)：冥界黑蓝沼泽展开 + 密集水泡翻涌沸腾 ---
	func _process_phase1_swamp_boil(delta: float) -> void:
		_boil_accum += delta
		if _t >= 0.14 and _boil_accum >= 0.075:
			_boil_accum = 0.0
			var breach_x: float = facing * randf_range(95.0, 480.0)
			_spawn_abyss_droplets(Vector2(breach_x, 0.0), 6, 0.95)
			GameManager.request_shake(4.5 + _t * 5.5, 0.09)
			_pull_enemies_lightly(delta * 12.0)

	# --- 第二阶段 (1.50 ~ 4.68s)：保持原破水、扑咬与顺序下沉速度 ---
	func _process_phase2_and_dive(delta: float) -> void:
		if not _phase2_breached:
			_phase2_breached = true
			GameManager.request_shake(15.0, 0.32)
			var br_pos := Vector2(facing * 105.0, 0.0)
			_spawn_abyss_droplets(br_pos, 26, 1.55)
			_spawn_swamp_bubbles(br_pos.x, 120.0, 14)
			_water_rings.append({"x": br_pos.x, "r": 24.0, "max_r": 290.0, "age": 0.0, "dur": 0.75})
			_deal_abyssal_damage(false)

		var s_head: float = _get_head_s(_t)
		var s_vis: float = clampf(s_head - 0.55, -0.58, 0.62)
		_jaw_local = _arch_point(s_vis)
		_fish_visible_above = true

		var slam_boost: float = 1.0
		if _t >= BITE_MOMENT and _t < BITE_MOMENT + 0.26:
			var bu: float = (_t - BITE_MOMENT) / 0.26
			slam_boost = 1.05 - 0.05 * bu
			_whale_poly.color = Color(1.32 - 0.26 * bu, 1.24 - 0.19 * bu, 1.48 - 0.30 * bu, 0.98)
		else:
			_whale_poly.color = Color(1.06, 1.05, 1.18, 0.96)

		_whale_poly.visible = true
		_update_whale_mesh(_whale_poly, s_head, slam_boost)

		var s_lag: float = _get_head_s(maxf(PHASE1_END, _t - 0.075))
		_ghost_poly.visible = true
		_update_whale_mesh(_ghost_poly, s_lag, 0.96)
		# 鲸鱼实际破水后才启动高空雷暴，让闪电与跃出动作严格同步。
		_sky_lightning.begin(self, facing)

		# 巨鲸头冠率先轰然扎入前方沼泽水面 (x ≈ 774) —— 激起沸腾水泡群、深蓝水波与毁天灭地大爆发!
		if not _bite_triggered and _t >= BITE_MOMENT:
			_bite_triggered = true
			GameManager.request_shake(28.0, 0.48)
			GameManager.trigger_hitstop(0.085, 0.05)

			var plunge_local := Vector2(facing * 774.0, 0.0)
			var plunge_world := global_position + plunge_local
			VfxManager.spawn_pixelfx("emp_nova", plunge_world + Vector2(0.0, -55.0), 3.6, false, 0.0, Color(0.42, 0.56, 1.65, 1.0), 50)
			VfxManager.spawn_pixelfx("ult_lightning", plunge_world + Vector2(-95.0, 0.0), 2.8, false, 0.0, Color(0.65, 0.85, 1.6, 1.0), 50)
			VfxManager.spawn_pixelfx("ult_lightning", plunge_world + Vector2(85.0, 0.0), 3.0, true, 0.0, Color(0.75, 0.45, 1.6, 1.0), 50)
			VfxManager.spawn_sparks(plunge_world + Vector2(0.0, -45.0), Color(0.42, 0.78, 1.0), 38, 2.0, true)
			_spawn_abyss_droplets(plunge_local, 42, 1.95)
			_spawn_swamp_bubbles(plunge_local.x, 195.0, 24)
			_spawn_shadow_embers(plunge_local + Vector2(0.0, -35.0), 34)
			for r_i in range(3):
				_water_rings.append({
					"x": plunge_local.x,
					"r": 28.0 + float(r_i) * 28.0,
					"max_r": 450.0 + float(r_i) * 65.0,
					"age": 0.0,
					"dur": 1.02 + float(r_i) * 0.15,
				})

			_deal_abyssal_damage(true)

		# 巨鲸潜行与雷暴余震：扑咬后追加 3 段压制伤害，穿过多段血条破段无敌窗
		while _bite_triggered and _submerge_crush_idx < SUBMERGE_CRUSH_OFFSETS.size() and _t >= BITE_MOMENT + float(SUBMERGE_CRUSH_OFFSETS[_submerge_crush_idx]):
			_submerge_crush_idx += 1
			_deal_abyssal_damage(false, true)

		# 深渊冥鲸·破浪：额外俯冲扑咬一次全屏横扫!
		if _bite_triggered and not _extra_plunge_done and SaveManager.has_chip("ryan_abyss_wave_breach") and _t >= BITE_MOMENT + 0.65:
			_extra_plunge_done = true
			AudioSynth.play_sfx("leviathan_bite_crunch", 1.04, 1.12, 0.8)
			GameManager.request_shake(24.0, 0.42)
			var plunge2_local := Vector2(facing * 420.0, 0.0)
			_spawn_abyss_droplets(plunge2_local, 36, 1.8)
			_spawn_swamp_bubbles(plunge2_local.x, 220.0, 20)
			VfxManager.spawn_pixelfx("emp_nova", global_position + plunge2_local + Vector2(0.0, -55.0), 3.2, false, 0.0, Color(0.32, 0.72, 1.75, 1.0), 50)
			_deal_abyssal_damage(true)

		# 鲸尾最后缓缓没入前方沼泽，冒出收尾水泡串与浪花
		if not _submerge_splash_done and _t >= SUBMERGE_DONE - 0.14:
			_submerge_splash_done = true
			var tail_plunge := Vector2(facing * 774.0, 0.0)
			_spawn_abyss_droplets(tail_plunge, 24, 1.35)
			_spawn_swamp_bubbles(tail_plunge.x, 155.0, 18)
			_spawn_shadow_embers(tail_plunge + Vector2(0.0, -20.0), 22)

		_boil_accum += delta
		if _boil_accum >= 0.07:
			_boil_accum = 0.0
			var mid_arc := _arch_point(clampf(s_head - 0.85, -0.55, 0.60))
			_spawn_abyss_droplets(Vector2(mid_arc.x, 0.0), 4, 0.9)

	func _pull_enemies_lightly(pull_step: float) -> void:
		var target_x: float = global_position.x + facing * 380.0
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and e is Node2D and e.get("is_boss") != true:
				var ex: float = (e as Node2D).global_position.x
				if absf(ex - target_x) < 420.0:
					(e as Node2D).global_position.x = move_toward(ex, target_x, pull_step * 95.0)

	func _deal_abyssal_damage(is_main_bite: bool, is_aftershock: bool = false) -> void:
		var span := _get_swamp_span()
		var min_x: float = global_position.x + minf(span.x, span.y) - 65.0
		var max_x: float = global_position.x + maxf(span.x, span.y) + 95.0
		var ult_mult: float = (1.30 if SaveManager.has_chip("ryan_abyss_resonance") else 1.0) * SaveManager.get_damage_multiplier()
		var wave_breach_on: bool = SaveManager.has_chip("ryan_abyss_wave_breach")

		for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
			if not is_instance_valid(node) or not (node is Node2D) or not node.has_method("take_damage"):
				continue
			var npos: Vector2 = (node as Node2D).global_position
			if npos.x >= min_x and npos.x <= max_x and npos.y >= global_position.y - 480.0 and npos.y <= global_position.y + 90.0:
				var is_boss_e: bool = node.get("is_boss") == true
				var is_elite: bool = node.get("is_elite") == true
				if is_aftershock:
					var crush_raw: float = 220.0 if is_boss_e else (260.0 if is_elite else 420.0)
					node.take_damage(int(roundf(crush_raw * ult_mult)), Vector2(facing * 180.0, -180.0), true, 0.16, 45.0, true, global_position.x)
				elif not is_main_bite:
					# 破水先导冲击：挑空/震慑敌群
					var pre_dmg: int = int(roundf((240.0 if is_boss_e else 280.0) * ult_mult))
					node.take_damage(pre_dmg, Vector2(facing * 120.0, -280.0), false, 0.22, 45.0, true, global_position.x)
				else:
					# 巨口吞噬主爆发：毁天灭地斩杀伤害 + 165 点巨额破盾体势削减!
					var raw_dmg: float = 980.0 if is_boss_e else (720.0 if is_elite else 1600.0)
					var main_dmg: int = int(roundf(raw_dmg * ult_mult))
					node.take_damage(main_dmg, Vector2(facing * 420.0, -360.0), true, 0.48, 165.0, true, global_position.x + _jaw_local.x)
					VfxManager.spawn_pixelfx("crit_burst", npos + Vector2(0.0, -48.0), 2.35, facing < 0.0, 0.0, Color(0.55, 0.78, 1.55, 1.0))
				if wave_breach_on and not node.is_in_group("destructibles"):
					_abyss_hit_count += 1
					if is_instance_valid(player_ref) and player_ref.has_method("add_energy"):
						player_ref.call("add_energy", 9.8, true)

	func _spawn_abyss_droplets(origin_local: Vector2, cnt: int, spd_mult: float) -> void:
		for i in range(cnt):
			var ang: float = randf_range(-PI * 0.88, -PI * 0.12)
			var spd: float = randf_range(190.0, 520.0) * spd_mult
			_droplets.append({
				"pos": origin_local + Vector2(randf_range(-28.0, 28.0), 0.0),
				"vel": Vector2.from_angle(ang) * spd,
				"r": randf_range(2.4, 5.8),
				"age": 0.0,
				"max": randf_range(0.32, 0.62),
				"cyan": i % 3 == 0,
			})

	func _spawn_swamp_bubbles(center_x: float, spread_x: float, cnt: int) -> void:
		for i in range(cnt):
			_bubbles.append({
				"x": center_x + randf_range(-spread_x, spread_x),
				"y": randf_range(-3.0, 3.0),
				"vy": randf_range(-42.0, -12.0),
				"max_r": randf_range(5.5, 19.5),
				"age": 0.0,
				"dur": randf_range(0.32, 0.68),
				"ph": randf_range(0.0, TAU),
				"violet": i % 2 == 0,
			})

	func _spawn_shadow_embers(origin_local: Vector2, cnt: int) -> void:
		for i in range(cnt):
			_embers.append({
				"pos": origin_local + Vector2(randf_range(-130.0, 130.0), randf_range(-40.0, 10.0)),
				"vel": Vector2(randf_range(-45.0, 45.0), randf_range(-145.0, -55.0)),
				"r": randf_range(2.2, 4.8),
				"age": 0.0,
				"max": randf_range(0.65, 1.25),
				"cyan": i % 2 == 0,
			})

	func _update_particles(delta: float) -> void:
		for m in _mist_wisps:
			m["y"] = float(m["y"]) + float(m["vy"]) * delta
			if float(m["y"]) < -78.0:
				m["y"] = 2.0
				m["x_u"] = randf_range(0.04, 0.96)

		var kept_b: Array[Dictionary] = []
		for b in _bubbles:
			b["age"] = float(b["age"]) + delta
			if float(b["age"]) < float(b["dur"]):
				b["y"] = float(b["y"]) + float(b["vy"]) * delta
				kept_b.append(b)
		_bubbles = kept_b

		var kept_d: Array[Dictionary] = []
		for d in _droplets:
			d["age"] = float(d["age"]) + delta
			if float(d["age"]) < float(d["max"]):
				var v: Vector2 = (d["vel"] as Vector2) + Vector2(0.0, 980.0 * delta)
				var p: Vector2 = (d["pos"] as Vector2) + v * delta
				d["vel"] = v
				d["pos"] = p
				if p.y <= 8.0:
					kept_d.append(d)
		_droplets = kept_d

		var kept_e: Array[Dictionary] = []
		for em in _embers:
			em["age"] = float(em["age"]) + delta
			if float(em["age"]) < float(em["max"]):
				em["pos"] = (em["pos"] as Vector2) + (em["vel"] as Vector2) * delta
				kept_e.append(em)
		_embers = kept_e

		var kept_r: Array[Dictionary] = []
		for wr in _water_rings:
			wr["age"] = float(wr["age"]) + delta
			if float(wr["age"]) < float(wr["dur"]):
				var u: float = float(wr["age"]) / float(wr["dur"])
				wr["r"] = lerpf(24.0, float(wr["max_r"]), 1.0 - pow(1.0 - u, 2.2))
				kept_r.append(wr)
		_water_rings = kept_r

	func _draw_jagged_arc(p0: Vector2, p1: Vector2, segments: int, jitter: float, col_glow: Color, col_core: Color) -> void:
		var pts := PackedVector2Array([p0])
		var dir: Vector2 = p1 - p0
		var nrm := Vector2(-dir.y, dir.x).normalized()
		for i in range(1, segments):
			var u: float = float(i) / float(segments)
			var off: float = sin(_arc_seed * 1.7 + float(i) * 4.3 + p0.x * 0.05) * jitter * sin(PI * u)
			pts.append(p0 + dir * u + nrm * off)
		pts.append(p1)
		draw_polyline(pts, col_glow, 6.0, true)
		draw_polyline(pts, col_core, 2.2, true)

	func _draw() -> void:
		var span := _get_swamp_span()
		var sx0: float = minf(span.x, span.y)
		var sx1: float = maxf(span.x, span.y)
		var sw_w: float = sx1 - sx0
		var sw_cx: float = (sx0 + sx1) * 0.5
		var swamp_alpha: float = clampf((TOTAL_DURATION - _t) / 0.45, 0.0, 1.0)

		# =================================================================
		# 1. 冥界深渊暗影沼泽水面 (漆黑深渊内核 + 深蓝紫翻涌波纹 + 升腾幽冥雾气)
		# =================================================================
		if sw_w > 12.0:
			var rx: float = sw_w * 0.5
			# 外层幽蓝紫冥界光晕椭圆
			draw_set_transform(Vector2(sw_cx, 2.0), 0.0, Vector2(1.0, 0.085))
			draw_circle(Vector2.ZERO, rx * 1.06, Color(0.16, 0.28, 0.85, 0.34 * swamp_alpha))
			draw_circle(Vector2.ZERO, rx * 0.98, Color(0.06, 0.10, 0.32, 0.88 * swamp_alpha))
			draw_circle(Vector2.ZERO, rx * 0.84, Color(0.02, 0.01, 0.07, 0.96 * swamp_alpha))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

			# 沼泽表面翻涌的蓝紫色能量涡流弦线
			for w_i in range(5):
				var phase_u: float = fmod(_t * 1.6 + float(w_i) * 0.2, 1.0)
				var rr: float = rx * lerpf(0.95, 0.18, phase_u)
				draw_set_transform(Vector2(sw_cx, 2.0), 0.0, Vector2(1.0, 0.065))
				var w_col := Color(0.24, 0.58, 1.0, (1.0 - phase_u) * 0.55 * swamp_alpha) if w_i % 2 == 0 else Color(0.52, 0.22, 0.96, (1.0 - phase_u) * 0.52 * swamp_alpha)
				draw_arc(Vector2.ZERO, rr, 0.0, TAU, 36, w_col, 14.0)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

			# 升腾幽暗雾气团
			for m in _mist_wisps:
				var mx: float = lerpf(sx0 + 25.0, sx1 - 25.0, float(m["x_u"])) + sin(_t * 2.5 + float(m["ph"])) * 14.0
				var my: float = float(m["y"])
				var fade_h: float = clampf(1.0 - absf(my) / 78.0, 0.0, 1.0) * swamp_alpha
				var m_rx: float = float(m["rx"])
				var m_ry: float = float(m["ry"])
				var mc := Color(0.22, 0.10, 0.48, 0.22 * fade_h) if bool(m["violet"]) else Color(0.06, 0.22, 0.52, 0.24 * fade_h)
				draw_set_transform(Vector2(mx, my), 0.0, Vector2(1.0, m_ry / maxf(1.0, m_rx)))
				draw_circle(Vector2.ZERO, m_rx, mc)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

			# 沼泽表面翻涌升腾并啪啪破裂的深蓝/紫晶冥界水泡群 (替代原暗影水柱!)
			for b in _bubbles:
				var bu: float = float(b["age"]) / float(b["dur"])
				var bx: float = clampf(float(b["x"]) + sin(_t * 9.0 + float(b["ph"])) * 4.5, sx0 + 18.0, sx1 - 18.0)
				var by: float = float(b["y"])
				var max_r: float = float(b["max_r"])
				var rim_col := Color(0.66, 0.36, 1.38, swamp_alpha) if bool(b["violet"]) else Color(0.28, 0.76, 1.38, swamp_alpha)
				if bu < 0.78:
					# 水泡鼓起与上浮阶段：半透明深渊泡体 + 荧光边缘 + 左上晶亮高光点
					var grow: float = sin((bu / 0.78) * PI * 0.5)
					var br: float = max_r * (0.25 + 0.75 * grow)
					draw_circle(Vector2(bx, by), br, Color(0.05, 0.09, 0.28, 0.62 * swamp_alpha))
					draw_arc(Vector2(bx, by), br, 0.0, TAU, 20, Color(rim_col.r, rim_col.g, rim_col.b, 0.90 * swamp_alpha), 1.8, true)
					draw_circle(Vector2(bx - br * 0.34, by - br * 0.34), maxf(1.4, br * 0.24), Color(0.94, 0.98, 1.42, 0.88 * swamp_alpha))
				else:
					# 水泡破裂瞬间：向外扩散的小水纹圈与飞溅微珠
					var pop_u: float = (bu - 0.78) / 0.22
					var pop_r: float = max_r * lerpf(1.0, 1.85, pop_u)
					var pop_a: float = (1.0 - pop_u) * swamp_alpha
					draw_arc(Vector2(bx, by), pop_r, 0.0, TAU, 18, Color(rim_col.r, rim_col.g, rim_col.b, 0.82 * pop_a), 1.6, true)
					for k in range(3):
						var ang: float = float(b["ph"]) + float(k) * (TAU / 3.0)
						var dp := Vector2(bx, by) + Vector2.from_angle(ang) * (pop_r * 1.15)
						draw_circle(dp, 1.8 * (1.0 - pop_u), Color(0.78, 0.94, 1.4, 0.85 * pop_a))

		# =================================================================
		# 2. 第三阶段激起的深蓝色扩散能量水波环
		# =================================================================
		for wr in _water_rings:
			var wu: float = float(wr["age"]) / float(wr["dur"])
			var wa: float = (1.0 - wu) * 0.88
			var wr_r: float = float(wr["r"])
			var wr_x: float = float(wr["x"])
			draw_set_transform(Vector2(wr_x, 2.0), 0.0, Vector2(1.0, 0.09))
			draw_arc(Vector2.ZERO, wr_r, 0.0, TAU, 40, Color(0.12, 0.52, 1.15, wa), 22.0)
			draw_arc(Vector2.ZERO, wr_r * 0.88, 0.0, TAU, 36, Color(0.58, 0.88, 1.35, wa * 0.85), 10.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# =================================================================
		# 3. 巨鲸吃水线翻涌白浪光带 + 周身狂暴蓝白电弧与紫晶气流 (0.60 ~ 2.38s)
		# =================================================================
		if _fish_visible_above and _t >= PHASE1_END and _t < SUBMERGE_DONE:
			var clip_jaw := Vector2(_jaw_local.x, minf(_jaw_local.y, -10.0))
			# 巨鲸躯体与沼泽交界处的破水荧光浪花带 (强化“半身浮出冥海”的真实浸没感!)
			var surf_u: float = sin(PI * clampf((_t - PHASE1_END) / (SUBMERGE_DONE - PHASE1_END), 0.0, 1.0))
			var wake_cx: float = _jaw_local.x - facing * 135.0
			var wake_hw: float = 250.0 * surf_u
			if wake_hw > 16.0:
				draw_line(Vector2(wake_cx - wake_hw, 2.0), Vector2(wake_cx + wake_hw, 2.0), Color(0.28, 0.62, 1.35, 0.65 * surf_u), 9.0, true)
				draw_line(Vector2(wake_cx - wake_hw * 0.82, 1.5), Vector2(wake_cx + wake_hw * 0.82, 1.5), Color(0.82, 0.94, 1.45, 0.88 * surf_u), 3.2, true)
				for f_i in range(7):
					var fx: float = lerpf(wake_cx - wake_hw * 0.85, wake_cx + wake_hw * 0.85, float(f_i) / 6.0) + sin(_t * 22.0 + float(f_i)) * 12.0
					var fh: float = (10.0 + 18.0 * absf(sin(_t * 24.0 + float(f_i) * 1.7))) * surf_u
					draw_circle(Vector2(fx, -fh * 0.35), fh * 0.45, Color(0.45, 0.78, 1.38, 0.48 * surf_u))
			# 暗影气流弧带
			for s_i in range(4):
				var s_off := Vector2(-facing * (65.0 + float(s_i) * 48.0), -85.0 - float(s_i) * 34.0)
				var p_start := clip_jaw + Vector2(facing * 45.0, -25.0 + float(s_i) * 18.0)
				var p_end := clip_jaw + s_off + Vector2(0.0, sin(_t * 16.0 + float(s_i)) * 22.0)
				if p_start.y < 0.0 and p_end.y < 0.0:
					draw_line(p_start, p_end, Color(0.18, 0.06, 0.42, 0.52), 14.0, true)
					draw_line(p_start, p_end, Color(0.45, 0.22, 0.95, 0.45), 5.0, true)

			# 周身狂暴跳动的蓝白色等离子雷电弧!
			for a_i in range(4):
				var a0 := clip_jaw + Vector2(facing * randf_range(-190.0, 110.0), randf_range(-210.0, 20.0))
				var a1 := clip_jaw + Vector2(facing * randf_range(-80.0, 165.0), randf_range(-140.0, 55.0))
				a0.y = minf(a0.y, -4.0)
				a1.y = minf(a1.y, -4.0)
				_draw_jagged_arc(a0, a1, 6, 18.0, Color(0.18, 0.62, 1.35, 0.55), Color(0.92, 0.98, 1.42, 0.95))

			# 1.46s 扑咬瞬间的深渊紫白咬合冲击光环!
			if _t >= BITE_MOMENT and _t < BITE_MOMENT + 0.28:
				var bu: float = (_t - BITE_MOMENT) / 0.28
				var br: float = lerpf(32.0, 295.0, 1.0 - pow(1.0 - bu, 2.4))
				var ba: float = 1.0 - bu
				draw_arc(clip_jaw, br, 0.0, TAU, 44, Color(0.32, 0.68, 1.45, 0.78 * ba), 12.0 * ba + 2.0, true)
				draw_circle(clip_jaw, 68.0 * ba, Color(0.88, 0.95, 1.45, 0.65 * ba))

		# =================================================================
		# 4. 飞溅深蓝水花液滴 & 升腾暗影余烬微粒
		# =================================================================
		for d in _droplets:
			var du: float = float(d["age"]) / float(d["max"])
			var dc := Color(0.48, 0.88, 1.35, 1.0 - du) if bool(d["cyan"]) else Color(0.16, 0.34, 0.88, 0.92 * (1.0 - du))
			draw_circle(d["pos"] as Vector2, float(d["r"]) * (1.0 - 0.35 * du), dc)

		for em in _embers:
			var eu: float = float(em["age"]) / float(em["max"])
			var ea: float = sin(PI * eu)
			var ec := Color(0.35, 0.78, 1.35, 0.88 * ea) if bool(em["cyan"]) else Color(0.58, 0.24, 1.15, 0.85 * ea)
			draw_circle(em["pos"] as Vector2, float(em["r"]) * (1.0 - 0.4 * eu), ec)


# =========================================================================
# 星野终极觉醒实体：超重型架设式「远古粒子炮」(Ancient Trigger — 7.0 秒三阶段演出 + 终局过载自爆!)
# =========================================================================
class AncientParticleCannon extends Node2D:
	const PHASE1_END: float = 1.50
	const PHASE2_END: float = 3.00
	const TOTAL_DURATION: float = 7.00  # 激光持续轰击时长缩短 2 秒 (3.0s ~ 7.0s 共 4.0 秒高能轰击!)
	const BEAM_LENGTH: float = 1480.0

	var player_ref: Node2D = null
	var facing: float = 1.0

	var _t: float = 0.0
	var _ground_clip: Control = null
	var _cannon_sp: Sprite2D = null
	var _tank_liquid_rect: ColorRect = null
	var _tank_liquid_mat: ShaderMaterial = null
	var _tank_particles: CannonChamberParticles = null
	var _beam_rect: ColorRect = null
	var _beam_mat: ShaderMaterial = null
	var _front_fx: CannonFrontOverlay = null
	var _landed_impact_done: bool = false
	var _phase2_started: bool = false
	var _phase3_started: bool = false
	var _powerdown_played: bool = false

	var _preheat_hit_accum: float = 0.0
	var _beam_hit_accum: float = 0.0
	var _rise_spark_accum: float = 0.0
	var _shake_accum: float = 0.0
	var _spark_accum: float = 0.0
	var _steam_accum: float = 0.0
	var _recoil_x: float = 0.0

	# 吸聚粒子 (Phase 2)、锅炉双烟囱浓密白蒸汽团、炮管外逸散高能星尘 与 物理抛物线炽热金橙焊花 (Phase 3)
	var _suck_motes: Array[Dictionary] = []
	var _splash_sparks: Array[Dictionary] = []
	var _steam_puffs: Array[Dictionary] = []
	var _chamber_outer_motes: Array[Dictionary] = []

	func _ready() -> void:
		z_index = 44
		# 地面裁剪舱门容器：底边严格对齐地面 y = +1，使正侧面蒸汽机械重炮从地下装甲裂缝中破土升起!
		_ground_clip = Control.new()
		_ground_clip.position = Vector2(-390.0, -230.0)
		_ground_clip.size = Vector2(780.0, 231.0)
		_ground_clip.clip_contents = true
		_ground_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_ground_clip)

		_cannon_sp = Sprite2D.new()
		_cannon_sp.texture = TEX_ANCIENT_CANNON
		_cannon_sp.hframes = 3
		_cannon_sp.vframes = 1
		_cannon_sp.frame = 0
		_cannon_sp.centered = false
		_cannon_sp.offset = Vector2(-52.0, -193.0)
		_cannon_sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_cannon_sp.scale = Vector2(facing * 0.96, 0.96)
		_cannon_sp.position = Vector2(390.0 + facing * 22.0, 230.0 + 175.0)
		_ground_clip.add_child(_cannon_sp)

		# 精确贴合炮管透明玻璃内壁 (x=199..310, y=66..114 -> 本地 Rect2(147, -127, 112, 49)) 的满腔高压流体 Shader 层!
		_tank_liquid_mat = ShaderMaterial.new()
		_tank_liquid_mat.shader = SHADER_CANNON_LIQUID
		_tank_liquid_rect = ColorRect.new()
		_tank_liquid_rect.position = Vector2(147.0, -127.0)
		_tank_liquid_rect.size = Vector2(112.0, 49.0)
		_tank_liquid_rect.color = Color.WHITE
		_tank_liquid_rect.material = _tank_liquid_mat
		_tank_liquid_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cannon_sp.add_child(_tank_liquid_rect)

		# 炮管透明玻璃腔体内部全高度气泡 + 高速冲向炮口的青白/鎏金等离子粒子层 (严格裁切于玻璃腔内!)
		_tank_particles = CannonChamberParticles.new()
		_tank_particles.position = Vector2(147.0, -127.0)
		_tank_particles.size = Vector2(112.0, 49.0)
		_tank_particles.clip_contents = true
		_tank_particles.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cannon_sp.add_child(_tank_particles)

		# GPU 超音速体积等离子激光层 (位于背侧半光环之后、前侧半光环之前，实现真实 3D 穿环景深!)
		_beam_mat = ShaderMaterial.new()
		_beam_mat.shader = SHADER_REALISTIC_LASER
		_beam_rect = ColorRect.new()
		_beam_rect.size = Vector2(BEAM_LENGTH, 188.0)
		_beam_rect.color = Color.WHITE
		_beam_rect.material = _beam_mat
		_beam_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_beam_rect.visible = false
		add_child(_beam_rect)

		# 恢复上一版纯光束：不再在青白主光束内部生成红粉粒子流。

		# 前景光学叠加层 (Additive 混合：绘制前侧 3D 穿环半弧、分叉高压电弧、光学星芒与物理飞溅金橙火星!)
		_front_fx = CannonFrontOverlay.new()
		_front_fx.host = self
		var add_mat := CanvasItemMaterial.new()
		add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_front_fx.material = add_mat
		add_child(_front_fx)

		AudioSynth.play_sfx("cannon_underground_rise", 0.98, 1.02, 0.0)
		VfxManager.spawn_sparks(global_position + Vector2(facing * 95.0, -4.0), VfxManager.COLOR_TECH_CYAN, 16, 1.1, true)
		GameManager.request_shake(7.5, 0.25)

		for i in range(28):
			_suck_motes.append({
				"ang": randf_range(0.0, TAU),
				"dist": randf_range(35.0, 145.0),
				"spd": randf_range(160.0, 310.0),
				"gold": i % 2 == 0,
			})

		for m_i in range(18):
			_chamber_outer_motes.append({
				"u_x": randf_range(0.04, 0.96),
				"y_off": randf_range(-34.0, 26.0),
				"vy": randf_range(-42.0, -16.0),
				"vx": randf_range(12.0, 38.0),
				"r": randf_range(1.4, 3.0),
				"gold": m_i % 4 == 0,
				"ph": randf_range(0.0, TAU),
			})

	func _exit_tree() -> void:
		AudioSynth.stop_beam_loop()

	func _get_muzzle_local() -> Vector2:
		return Vector2(facing * 289.0 + _recoil_x, -94.0)

	func _get_breech_local() -> Vector2:
		return Vector2(facing * 20.0 + _recoil_x, -142.0)

	func _process(delta: float) -> void:
		_t += delta
		# 重炮部署于释放点独立自主运转，不再跟随角色位移拖行!

		if _t < PHASE1_END:
			_beam_rect.visible = false
			_process_phase1_deploy(delta)
		elif _t < PHASE2_END:
			_beam_rect.visible = false
			_process_phase2_preheat(delta)
		elif _t < TOTAL_DURATION:
			_process_phase3_mega_beam(delta)
		else:
			_finish_and_dematerialize()
			return

		# 后部蒸汽锅炉双竖直烟囱喷吐饱满立体白蒸汽云 (还原参考图左上双烟囱蒸汽!)
		if _t >= 0.70:
			_steam_accum += delta
			var st_iv: float = 0.048 if _t >= PHASE2_END else 0.085
			if _steam_accum >= st_iv:
				_steam_accum = 0.0
				var ch_base := _get_breech_local()
				for p_idx in range(2):
					var pipe_off := Vector2(facing * float(p_idx) * 17.5, 0.0)
					_steam_puffs.append({
						"pos": ch_base + pipe_off + Vector2(randf_range(-2.5, 2.5), -2.0),
						"vel": Vector2(-facing * randf_range(18.0, 46.0), randf_range(-82.0, -46.0)),
						"r": randf_range(8.0, 14.5),
						"age": 0.0,
						"max": randf_range(0.55, 0.95),
					})

		# 实时驱动满腔高压液体 Shader + 玻璃腔体内部粒子流 + 腔外溢散能量微粒!
		var charge_lv: float = 0.65 if _t < 0.85 else (1.02 if _t < PHASE2_END else 1.38)
		var spd_lv: float = 1.1 if _t < 0.85 else (2.4 if _t < PHASE2_END else 4.8)
		if _tank_liquid_mat:
			_tank_liquid_mat.set_shader_parameter("time_sec", _t)
			_tank_liquid_mat.set_shader_parameter("charge_level", charge_lv)
			_tank_liquid_mat.set_shader_parameter("flow_speed", spd_lv)
		if _tank_particles:
			_tank_particles.step_particles(delta, spd_lv, charge_lv)

		if _t >= 0.82:
			for om in _chamber_outer_motes:
				om["y_off"] = float(om["y_off"]) + float(om["vy"]) * delta * (1.5 if _t >= PHASE2_END else 1.0)
				om["u_x"] = float(om["u_x"]) + (float(om["vx"]) / 110.0) * delta
				if float(om["y_off"]) < -52.0 or float(om["u_x"]) > 1.08:
					om["u_x"] = randf_range(0.02, 0.92)
					om["y_off"] = randf_range(-16.0, 24.0)

		_update_splash_sparks(delta)
		queue_redraw()
		if _front_fx:
			_front_fx.queue_redraw()

	# --- 第一阶段 (0 ~ 1.5s)：地底装甲舱门裂开 -> 正侧面蒸汽玻璃液罐粒子炮升起 -> 液压支腿锁死 ---
	func _process_phase1_deploy(delta: float) -> void:
		_recoil_x = 0.0
		var clip_ox: float = 390.0 + facing * 22.0
		var clip_oy: float = 230.0
		if _t < 0.68:
			var rise_u := clampf(_t / 0.68, 0.0, 1.0)
			var ease_u := 1.0 - pow(1.0 - rise_u, 2.4)
			var drill_jit := sin(_t * 75.0) * 1.8 * (1.0 - rise_u)
			_cannon_sp.position = Vector2(clip_ox + drill_jit, clip_oy + lerpf(175.0, 0.0, ease_u))
			_cannon_sp.rotation = lerpf(-0.10 * facing, 0.0, ease_u)
			_cannon_sp.frame = 0
			_rise_spark_accum += delta
			if _rise_spark_accum >= 0.085:
				_rise_spark_accum = 0.0
				VfxManager.spawn_sparks(global_position + Vector2(facing * randf_range(20.0, 215.0), -2.0), Color(1.0, 0.85, 0.32), 5, 0.75)
				GameManager.request_shake(3.8, 0.08)
		else:
			_cannon_sp.rotation = 0.0
			if not _landed_impact_done:
				_landed_impact_done = true
				_cannon_sp.position = Vector2(clip_ox, clip_oy)
				VfxManager.spawn_pixelfx("skill_ground_slam", global_position + Vector2(facing * 120.0, 2.0), 2.35, facing < 0.0)
				VfxManager.spawn_sparks(global_position + Vector2(facing * 120.0, -8.0), VfxManager.COLOR_TECH_CYAN, 16, 1.15, true)
				GameManager.request_shake(13.5, 0.24)

			var settle := exp(-(_t - 0.68) * 16.0) * sin((_t - 0.68) * 40.0) * 4.0
			_cannon_sp.position = Vector2(clip_ox, clip_oy + settle)
			_cannon_sp.frame = 1 if _t >= 0.86 else 0

		if is_instance_valid(player_ref):
			player_ref.set("siege_recoil_jitter", 0.0)

	# --- 第二阶段 (1.5 ~ 3.0s)：光学准直导引束 + 三道磁约束环预充能 ---
	func _process_phase2_preheat(delta: float) -> void:
		if not _phase2_started:
			_phase2_started = true
			_cannon_sp.frame = 1
			_cannon_sp.rotation = 0.0
			AudioSynth.play_sfx("cannon_core_converge", 0.99, 1.01, -1.0)

		_recoil_x = sin(_t * 55.0) * 1.4 * facing
		_cannon_sp.position = Vector2(390.0 + facing * 22.0 + _recoil_x, 230.0)
		if is_instance_valid(player_ref):
			player_ref.set("siege_recoil_jitter", 1.0)

		for m in _suck_motes:
			m["dist"] = float(m["dist"]) - float(m["spd"]) * delta
			m["ang"] = float(m["ang"]) + 4.5 * delta
			if float(m["dist"]) <= 6.0:
				m["dist"] = randf_range(110.0, 155.0)
				m["ang"] = randf_range(0.0, TAU)

		_preheat_hit_accum += delta
		if _preheat_hit_accum >= 0.11:
			_preheat_hit_accum = 0.0
			AudioSynth.play_sfx("cannon_preheat_laser", 0.95, 1.12, -7.0)
			GameManager.request_shake(2.6, 0.07)
			_deal_corridor_damage(26, 14.0, false, true)

	# --- 第三阶段 (3.0 ~ 7.0s)：GPU 超音速体积等离子激光穿过多层 3D 青蓝磁约束环轰击全场! ---
	func _process_phase3_mega_beam(delta: float) -> void:
		if not _phase3_started:
			_phase3_started = true
			_cannon_sp.frame = 2
			AudioSynth.play_sfx("cannon_mega_blast", 0.98, 1.02, 0.5)
			AudioSynth.start_beam_loop()
			GameManager.request_shake(22.0, 0.36)
			var muz_world := to_global(_get_muzzle_local())
			VfxManager.spawn_pixelfx("emp_nova", muz_world, 2.8)
			VfxManager.spawn_pixelfx("neon_custom", muz_world, 2.4, facing < 0.0)

		if not _powerdown_played and _t >= TOTAL_DURATION - 0.28:
			_powerdown_played = true
			AudioSynth.stop_beam_loop()
			AudioSynth.play_sfx("cannon_power_down", 0.98, 1.02, -1.5)

		var jitter_mag := 4.6 + 2.6 * sin(_t * 62.0) + randf_range(-1.3, 1.3)
		var end_fade := clampf((TOTAL_DURATION - _t) / 0.30, 0.0, 1.0)
		var open_u := clampf((_t - PHASE2_END) / 0.09, 0.0, 1.0)
		var beam_scale := open_u * end_fade

		_recoil_x = -facing * jitter_mag * end_fade
		_cannon_sp.position = Vector2(390.0 + facing * 22.0 + _recoil_x, 230.0 + randf_range(-0.9, 0.9) * end_fade)
		_cannon_sp.frame = 2 if fmod(_t * 18.0, 1.0) < 0.84 else 1
		if _t >= TOTAL_DURATION - 0.28:
			var flash_on := fmod(_t * 36.0, 1.0) < 0.5
			_cannon_sp.modulate = Color(2.6, 1.35, 0.75, 1.0) if flash_on else Color(1.4, 0.85, 1.1, 1.0)
		else:
			_cannon_sp.modulate = Color.WHITE
		if is_instance_valid(player_ref):
			player_ref.set("siege_recoil_jitter", jitter_mag * 0.72 * end_fade)

		# 实时驱动 GPU 超音速体积等离子激光 Shader!
		var muz := _get_muzzle_local()
		_beam_rect.visible = beam_scale > 0.01
		_beam_rect.scale = Vector2(facing, 1.0)
		_beam_rect.position = Vector2(muz.x, muz.y - 94.0)
		var micro_flick := 1.0 + 0.06 * sin(_t * 78.0) + 0.03 * cos(_t * 131.0)
		_beam_mat.set_shader_parameter("time_sec", _t)
		_beam_mat.set_shader_parameter("beam_intensity", beam_scale * micro_flick)
		_beam_mat.set_shader_parameter("core_ratio", 0.165)
		_beam_mat.set_shader_parameter("sheath_ratio", 0.41)

		_shake_accum += delta
		if _shake_accum >= 0.085:
			_shake_accum = 0.0
			GameManager.request_shake(9.2 * end_fade, 0.13)

		# 炮口 3 道磁约束环外围喷溅的真实物理抛物线炽热金橙焊花 (带重力下坠与冷却渐变!)
		_spark_accum += delta
		if _spark_accum >= 0.022 and end_fade > 0.18:
			_spark_accum = 0.0
			for side_val in [-1.0, 1.0]:
				var side_sign: float = float(side_val)
				var sang: float = side_sign * randf_range(0.32, 1.18)
				if facing < 0.0:
					sang = PI - sang
				var spd: float = randf_range(320.0, 740.0)
				_splash_sparks.append({
					"pos": muz + Vector2(facing * randf_range(8.0, 58.0), side_sign * randf_range(8.0, 42.0)),
					"vel": Vector2.from_angle(sang) * spd,
					"age": 0.0,
					"max": randf_range(0.18, 0.38),
					"cyan": randf() < 0.25,
				})

		_beam_hit_accum += delta
		if _beam_hit_accum >= 0.095 and _t < TOTAL_DURATION - 0.18:
			_beam_hit_accum = 0.0
			var is_crit_tick := (int(_t * 12.0) % 2 == 0)
			_deal_corridor_damage(52, 28.0, is_crit_tick, false)

	func _deal_corridor_damage(base_dmg: int, stance_dmg: float, is_crit: bool, is_preheat: bool) -> void:
		var muz_world := to_global(_get_muzzle_local())
		var min_x: float = muz_world.x - 24.0 if facing > 0.0 else muz_world.x - BEAM_LENGTH
		var max_x: float = muz_world.x + BEAM_LENGTH if facing > 0.0 else muz_world.x + 24.0
		var half_h: float = 68.0 if is_preheat else 108.0

		var hit_any := false
		var cannon_mult: float = (1.30 if SaveManager.has_chip("hoshino_cannon_overclock") else 1.0) * SaveManager.get_damage_multiplier()
		for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
			if not is_instance_valid(node) or not (node is Node2D) or not node.has_method("take_damage"):
				continue
			var npos := (node as Node2D).global_position + Vector2(0.0, -48.0)
			if npos.x >= min_x and npos.x <= max_x and absf(npos.y - muz_world.y) <= half_h:
				var push := Vector2(facing * (55.0 if is_preheat else 135.0), -25.0)
				node.take_damage(int(roundf(float(base_dmg) * cannon_mult)), push, is_crit, 0.06, stance_dmg, true, muz_world.x)
				hit_any = true
				if randf() < (0.35 if is_preheat else 0.55):
					var fx_name := "hit_spark" if is_preheat else ("crit_burst" if is_crit else "neon_custom")
					VfxManager.spawn_pixelfx(fx_name, Vector2(npos.x, muz_world.y + randf_range(-24.0, 24.0)), 1.45 if is_preheat else 1.75, facing < 0.0)

		if hit_any and not is_preheat:
			AudioSynth.play_sfx("bullet_crit" if is_crit else "bullet_hit", 0.92, 1.18, -5.5)

	func _update_splash_sparks(delta: float) -> void:
		var kept: Array[Dictionary] = []
		for sp in _splash_sparks:
			sp["age"] = float(sp["age"]) + delta
			if float(sp["age"]) < float(sp["max"]):
				var sv: Vector2 = (sp["vel"] as Vector2) * (1.0 - 2.4 * delta) + Vector2(0.0, 580.0 * delta)
				sp["vel"] = sv
				sp["pos"] = (sp["pos"] as Vector2) + sv * delta
				kept.append(sp)
		_splash_sparks = kept

		var kept_st: Array[Dictionary] = []
		for st in _steam_puffs:
			st["age"] = float(st["age"]) + delta
			if float(st["age"]) < float(st["max"]):
				var v: Vector2 = (st["vel"] as Vector2) * (1.0 - 1.5 * delta)
				st["vel"] = v
				st["pos"] = (st["pos"] as Vector2) + v * delta
				kept_st.append(st)
		_steam_puffs = kept_st

	func _finish_and_dematerialize() -> void:
		AudioSynth.stop_beam_loop()
		if is_instance_valid(player_ref):
			player_ref.set("siege_recoil_jitter", 0.0)
			if SaveManager.has_chip("hoshino_cannon_overclock"):
				if player_ref.get("char_id") == "hoshino" and player_ref.has_method("grant_overdrive"):
					player_ref.call("grant_overdrive", "S", 28)
				elif player_ref.has_method("_grant_overdrive_for"):
					player_ref.call("_grant_overdrive_for", "hoshino", "S", 28)

		var boom_center := global_position + Vector2(facing * 140.0, -76.0)
		var boom_ground := global_position + Vector2(facing * 140.0, -4.0)
		VfxManager.spawn_pixelfx("barrel_boom", boom_ground, 3.2, facing < 0.0)
		VfxManager.spawn_pixelfx("plasma_boom", boom_center, 3.1)
		VfxManager.spawn_pixelfx("emp_nova", boom_center, 2.5)
		VfxManager.spawn_sparks(boom_center, Color(1.0, 0.56, 0.18), 32, 1.65, true)
		VfxManager.spawn_sparks(boom_center, VfxManager.COLOR_TECH_CYAN, 20, 1.35)
		AudioSynth.play_sfx("explode", 0.84, 0.94, 1.2)
		AudioSynth.play_sfx("missile_hit", 0.78, 0.88, -1.0)
		GameManager.request_shake(18.5, 0.32)

		var boom_mult: float = (1.30 if SaveManager.has_chip("hoshino_cannon_overclock") else 1.0) * SaveManager.get_damage_multiplier()
		for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("destructibles"):
			if is_instance_valid(node) and node is Node2D and node.has_method("take_damage"):
				var npos: Vector2 = (node as Node2D).global_position + Vector2(0.0, -48.0)
				if npos.distance_to(boom_center) <= 255.0:
					node.take_damage(int(roundf(340.0 * boom_mult)), Vector2(facing * 380.0, -220.0), true, 0.25, 75.0, true, boom_center.x)

		queue_free()

	func _draw_half_ring(center: Vector2, radius_y: float, aspect_x: float, start_a: float, end_a: float, col: Color, width: float) -> void:
		draw_set_transform(center, 0.0, Vector2(aspect_x, 1.0))
		draw_arc(Vector2.ZERO, radius_y, start_a, end_a, 28, col, width / maxf(0.30, sqrt(aspect_x)), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw() -> void:
		var muz := _get_muzzle_local()

		# 1. 第一阶段地底装甲升降舱口激光裂缝 (0.0 ~ 1.15s)
		if _t < 1.15:
			var hatch_a := clampf(1.0 - maxf(0.0, _t - 0.75) / 0.40, 0.0, 1.0)
			var open_w := lerpf(32.0, 310.0, clampf(_t / 0.16, 0.0, 1.0))
			var hx0 := -24.0 if facing > 0.0 else -open_w + 24.0
			draw_rect(Rect2(hx0, -18.0 * hatch_a, open_w, 18.0 * hatch_a), Color(0.0, 0.86, 1.0, 0.18 * hatch_a))
			draw_line(Vector2(hx0, 0.0), Vector2(hx0 + open_w, 0.0), Color(0.0, 0.96, 1.0, 0.95 * hatch_a), 5.0)
			draw_line(Vector2(hx0 + 10.0, 0.0), Vector2(hx0 + open_w - 10.0, 0.0), Color(1.0, 0.96, 0.65, 0.98 * hatch_a), 2.5)
			draw_rect(Rect2(hx0 - 10.0, -8.0, 12.0, 9.0), Color(0.95, 0.74, 0.18, hatch_a))
			draw_rect(Rect2(hx0 + open_w - 2.0, -8.0, 12.0, 9.0), Color(0.95, 0.74, 0.18, hatch_a))

		# 2. 双竖直烟囱升腾的多层体积白蒸汽云 (还原参考图左上双烟囱蒸汽!)
		for st in _steam_puffs:
			var su: float = float(st["age"]) / float(st["max"])
			var sa: float = sin(PI * clampf(su, 0.0, 1.0)) * 0.50
			var sr: float = float(st["r"]) * lerpf(0.72, 2.40, su)
			var sp_pos: Vector2 = st["pos"] as Vector2
			draw_circle(sp_pos + Vector2(0.0, 2.0), sr * 1.22, Color(0.68, 0.76, 0.88, sa * 0.45))
			draw_circle(sp_pos + Vector2(-facing * 3.0, -2.5), sr * 0.92, Color(0.92, 0.96, 1.0, sa * 0.72))
			draw_circle(sp_pos + Vector2(facing * 2.5, -4.5), sr * 0.62, Color(1.0, 1.0, 1.0, sa * 0.65))

		# 3. 第二阶段 (1.5 ~ 3.0s)：光学准直导引细激光 + 3 道竖直青蓝磁环预充能
		if _t >= PHASE1_END and _t < PHASE2_END:
			var p2_u := clampf((_t - PHASE1_END) / (PHASE2_END - PHASE1_END), 0.0, 1.0)
			var r_end := muz + Vector2(facing * BEAM_LENGTH, 0.0)
			var flick := 0.72 + 0.28 * sin(_t * 48.0)
			draw_line(muz, r_end, Color(0.04, 0.82, 1.0, 0.32 * flick * p2_u), 10.0)
			draw_line(muz, r_end, Color(0.92, 0.99, 1.0, 0.92 * flick * p2_u), 2.2)

			var pre_rings := [18.0, 42.0, 66.0]
			var pre_radii := [72.0, 58.0, 44.0]
			for ri in range(3):
				var rc := muz + Vector2(facing * pre_rings[ri], 0.0)
				var rr: float = pre_radii[ri] * lerpf(0.35, 1.0, pow(p2_u, 0.65))
				_draw_half_ring(rc, rr, 0.22, 0.0, TAU, Color(0.12, 0.94, 1.0, 0.78 * p2_u), 3.2)

			for m in _suck_motes:
				var md := float(m["dist"])
				var ma := float(m["ang"])
				var mp := muz + Vector2(cos(ma) * md * 0.38, sin(ma) * md)
				var m_tail := muz + Vector2(cos(ma) * (md + 15.0) * 0.38, sin(ma) * (md + 15.0))
				var mc := Color(1.0, 0.86, 0.42, 0.90) if bool(m["gold"]) else Color(0.52, 0.98, 1.0, 0.92)
				draw_line(m_tail, mp, mc, 2.2)

			var core_r := lerpf(8.0, 34.0, pow(p2_u, 0.75)) * (1.0 + 0.18 * sin(_t * 44.0))
			draw_circle(muz, core_r * 1.45, Color(0.06, 0.86, 1.0, 0.36 * p2_u))
			draw_circle(muz, core_r * 0.68, Color(1.25, 1.32, 1.38, 0.96))

		# 5. 第三阶段背侧层：钢铁地面实时激光镜面漫反射光带 + 炮口 3 道竖直青光环的【远端后半弧】(营造真实穿环景深!)
		if _t >= PHASE2_END:
			var open_u := clampf((_t - PHASE2_END) / 0.09, 0.0, 1.0)
			var close_u := clampf((TOTAL_DURATION - _t) / 0.30, 0.0, 1.0)
			var b_scale := open_u * close_u

			# 钢铁地面上的实时青白高光反射带 (增强激光照亮环境的物理真实感!)
			var g_start := Vector2(muz.x, -1.5)
			var g_end := Vector2(muz.x + facing * BEAM_LENGTH, -1.5)
			var g_shimmer := 0.82 + 0.18 * sin(_t * 54.0)
			draw_line(g_start, g_end, Color(0.04, 0.78, 1.0, 0.24 * close_u * g_shimmer), 18.0)
			draw_line(g_start, g_end, Color(0.75, 0.99, 1.0, 0.55 * close_u * g_shimmer), 3.2)

			# 3 道等距竖直青色磁约束环的远端半弧 (位于体积激光后方!)
			var ring_xs := [18.0, 42.0, 68.0]
			var ring_rys := [78.0, 63.0, 48.0]
			var back_a0: float = -PI * 0.5 if facing > 0.0 else PI * 0.5
			var back_a1: float = PI * 0.5 if facing > 0.0 else PI * 1.5
			for r_idx in range(3):
				var rx_off: float = ring_xs[r_idx] + sin(_t * 28.0 + float(r_idx)) * 1.6
				var ry_v: float = (ring_rys[r_idx] + 2.5 * sin(_t * 34.0 + float(r_idx) * 1.3)) * b_scale
				var rc := muz + Vector2(facing * rx_off, 0.0)
				_draw_half_ring(rc, ry_v, 0.22, back_a0, back_a1, Color(0.04, 0.82, 1.0, 0.42 * close_u), 9.0)
				_draw_half_ring(rc, ry_v, 0.22, back_a0, back_a1, Color(0.65, 0.99, 1.0, 0.82 * close_u), 3.4)


# =========================================================================
# 前景光学加色层 (BLEND_MODE_ADD)：绘制穿过体积激光前方的 3D 近端半环、分叉真电弧、变形宽银幕镜头眩光与抛物线金橙火星!
# =========================================================================
class CannonFrontOverlay extends Node2D:
	var host: AncientParticleCannon = null

	func _draw_half_ring_add(center: Vector2, radius_y: float, aspect_x: float, start_a: float, end_a: float, col: Color, width: float) -> void:
		draw_set_transform(center, 0.0, Vector2(aspect_x, 1.0))
		draw_arc(Vector2.ZERO, radius_y, start_a, end_a, 28, col, width / maxf(0.30, sqrt(aspect_x)), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw() -> void:
		if not is_instance_valid(host):
			return
		var t: float = host._t
		var facing: float = host.facing
		var muz := host._get_muzzle_local()

		if t >= AncientParticleCannon.PHASE2_END and t < AncientParticleCannon.TOTAL_DURATION:
			var open_u := clampf((t - AncientParticleCannon.PHASE2_END) / 0.09, 0.0, 1.0)
			var close_u := clampf((AncientParticleCannon.TOTAL_DURATION - t) / 0.30, 0.0, 1.0)
			var b_scale := open_u * close_u

			# 1) 炮口 3 道竖直青色磁约束环的【近端前半弧】—— 叠在体积激光前方，完美呈现激光从三道青环正中心穿膛而过的立体真实感!
			var ring_xs := [18.0, 42.0, 68.0]
			var ring_rys := [78.0, 63.0, 48.0]
			var front_a0: float = PI * 0.5 if facing > 0.0 else -PI * 0.5
			var front_a1: float = PI * 1.5 if facing > 0.0 else PI * 0.5
			for r_idx in range(3):
				var rx_off: float = ring_xs[r_idx] + sin(t * 28.0 + float(r_idx)) * 1.6
				var ry_v: float = (ring_rys[r_idx] + 2.5 * sin(t * 34.0 + float(r_idx) * 1.3)) * b_scale
				var rc := muz + Vector2(facing * rx_off, 0.0)
				_draw_half_ring_add(rc, ry_v, 0.22, front_a0, front_a1, Color(0.06, 0.86, 1.0, 0.52 * close_u), 10.5)
				_draw_half_ring_add(rc, ry_v, 0.22, front_a0, front_a1, Color(0.88, 1.0, 1.0, 0.96 * close_u), 3.6)

			# 2) 还原参考图炮口近端带细微分叉的高压青白电弧丝 (穿梭于三道磁环与主光束外缘之间!)
			var step_seed := int(t * 30.0)
			for strand in range(3):
				var side: float = -1.0 if strand == 0 else (1.0 if strand == 1 else (1.0 if step_seed % 2 == 0 else -1.0))
				var prev_pt := muz + Vector2(facing * 6.0, side * 14.0 * b_scale)
				var segs := 10
				for s_i in range(1, segs + 1):
					var su := float(s_i) / float(segs)
					var env := sin(PI * su)
					var h_val := sin(float(step_seed * 23 + strand * 59 + s_i * 37) * 12.9898)
					var cur_y := muz.y + side * (18.0 + 22.0 * su) * b_scale + h_val * 16.0 * env * b_scale
					var cur_pt := Vector2(muz.x + facing * (6.0 + su * 320.0), cur_y)
					var fade_a := (1.0 - su * 0.72) * close_u
					draw_line(prev_pt, cur_pt, Color(0.12, 0.88, 1.0, 0.65 * fade_a), 3.6, true)
					draw_line(prev_pt, cur_pt, Color(1.0, 1.0, 1.0, 0.95 * fade_a), 1.3, true)
					# 真实高压电弧细微二级毛刺分叉!
					if s_i % 3 == 1 and su < 0.75:
						var fork_end := cur_pt + Vector2(facing * 26.0, side * (14.0 + 8.0 * absf(h_val)))
						draw_line(cur_pt, fork_end, Color(0.55, 0.98, 1.0, 0.62 * fade_a), 1.1, true)
					prev_pt = cur_pt

			# 3) 真实相机光学变形宽银幕眩光 (Anamorphic Lens Flare) + 炮膛炽白过曝核
			var flare_r := (34.0 + 6.0 * sin(t * 62.0)) * b_scale
			draw_circle(muz + Vector2(facing * 4.0, 0.0), flare_r * 1.35, Color(0.08, 0.82, 1.0, 0.42 * close_u))
			draw_circle(muz + Vector2(facing * 4.0, 0.0), flare_r * 0.58, Color(1.2, 1.25, 1.3, 0.95 * close_u))
			# 水平宽银幕拉丝眩光与垂直光学星芒
			draw_line(muz + Vector2(-58.0, 0.0), muz + Vector2(58.0, 0.0), Color(0.55, 0.96, 1.0, 0.55 * close_u), 2.8, true)
			draw_line(muz + Vector2(0.0, -76.0 * b_scale), muz + Vector2(0.0, 76.0 * b_scale), Color(0.75, 0.99, 1.0, 0.52 * close_u), 2.2, true)

		# 4) 炮管外围逸散的过载青白/鎏金能量星尘微粒 (强化满腔流体增压感!)
		if t >= 0.82:
			var tank_x0: float = facing * 162.0 + host._recoil_x
			var tank_x1: float = facing * 270.0 + host._recoil_x
			var mot_alpha: float = 0.92 if t >= AncientParticleCannon.PHASE2_END else 0.55
			for om in host._chamber_outer_motes:
				var ox: float = lerpf(tank_x0, tank_x1, float(om["u_x"]))
				var oy: float = -98.0 + float(om["y_off"])
				var fade_y: float = sin(PI * clampf((oy - (-150.0)) / 78.0, 0.0, 1.0))
				var twk: float = 0.65 + 0.35 * sin(t * 14.0 + float(om["ph"]))
				var rr: float = float(om["r"]) * (0.75 + 0.35 * twk)
				var mc := Color(1.0, 0.90, 0.44, mot_alpha * fade_y) if bool(om["gold"]) else Color(0.32, 0.98, 1.35, mot_alpha * fade_y)
				draw_circle(Vector2(ox, oy), rr * 1.65, Color(mc.r, mc.g, mc.b, mc.a * 0.35))
				draw_circle(Vector2(ox, oy), rr * 0.78, Color(1.0, 1.0, 1.0, mc.a * 0.92))

		# 5) 飞溅的真实炽热焊花微粒 (白炽核心头 + 金橙冷却拖尾，还原参考图三道青环外飞溅的金橙火星!)
		for sp in host._splash_sparks:
			var su: float = 1.0 - float(sp["age"]) / float(sp["max"])
			var sp_p: Vector2 = sp["pos"] as Vector2
			var vel_v: Vector2 = sp["vel"] as Vector2
			var tail_len: float = clampf(vel_v.length() * 0.032 * su, 5.0, 22.0)
			var sp_tail: Vector2 = sp_p - vel_v.normalized() * tail_len
			if bool(sp["cyan"]):
				draw_line(sp_tail, sp_p, Color(0.18, 0.92, 1.0, 0.85 * su), 2.4 * su + 0.8, true)
				draw_circle(sp_p, 1.6 * su + 0.5, Color(1.0, 1.0, 1.0, su))
			else:
				draw_line(sp_tail, sp_p, Color(1.0, 0.52, 0.10, 0.82 * su), 2.8 * su + 0.8, true)
				draw_line(sp_p.lerp(sp_tail, 0.45), sp_p, Color(1.0, 0.94, 0.62, 0.96 * su), 1.6 * su + 0.5, true)


# =========================================================================
# 炮管透明玻璃腔体内部全高度气泡 + 高速冲流等离子粒子系统 (clip_contents 严密封装于玻璃管内!)
# =========================================================================
class CannonChamberParticles extends Control:
	var _bubbles: Array[Dictionary] = []
	var _streaks: Array[Dictionary] = []
	var _t: float = 0.0
	var _charge: float = 0.65

	func _ready() -> void:
		for i in range(34):
			_bubbles.append({
				"x": randf_range(4.0, 108.0),
				"y": randf_range(3.0, 46.0),
				"vx": randf_range(16.0, 42.0),
				"vy": randf_range(-26.0, -10.0),
				"r": randf_range(1.3, 3.8),
				"ph": randf_range(0.0, TAU),
			})
		for j in range(30):
			_streaks.append({
				"x": randf_range(2.0, 108.0),
				"y": randf_range(4.0, 45.0),
				"spd": randf_range(68.0, 155.0),
				"len": randf_range(6.0, 17.0),
				"gold": j % 5 == 0,
				"ph": randf_range(0.0, TAU),
			})

	func step_particles(delta: float, flow_spd: float, charge_lv: float) -> void:
		_t += delta
		_charge = charge_lv
		var w: float = maxf(10.0, size.x)
		var h: float = maxf(10.0, size.y)
		for b in _bubbles:
			var nx: float = float(b["x"]) + float(b["vx"]) * flow_spd * 0.48 * delta
			var ny: float = float(b["y"]) + float(b["vy"]) * delta + sin(_t * 7.5 + float(b["ph"])) * 9.0 * delta
			if nx > w + 4.0:
				nx = randf_range(-4.0, 6.0)
				ny = randf_range(4.0, h - 4.0)
			if ny < 2.0:
				ny = h - 3.0
				nx = randf_range(2.0, w - 6.0)
			b["x"] = nx
			b["y"] = ny

		for s in _streaks:
			var sx: float = float(s["x"]) + float(s["spd"]) * flow_spd * 0.62 * delta
			var sy: float = float(s["y"]) + sin(_t * 10.0 + float(s["ph"])) * 14.0 * delta
			if sx > w + 18.0:
				sx = randf_range(-16.0, 4.0)
				sy = randf_range(4.0, h - 4.0)
			s["x"] = sx
			s["y"] = clampf(sy, 3.0, h - 3.0)
		queue_redraw()

	func _draw() -> void:
		var glow_a: float = clampf(_charge / 1.25, 0.45, 1.0)
		# 1. 全高度密集气泡 (透明青边 + 晶亮左上高光点，随高压流体翻滚冲向炮口!)
		for b in _bubbles:
			var p := Vector2(float(b["x"]), float(b["y"]))
			var r: float = float(b["r"])
			draw_circle(p, r, Color(0.28, 0.96, 1.0, 0.24 * glow_a))
			draw_arc(p, r, 0.0, TAU, 14, Color(0.84, 1.0, 1.0, 0.82 * glow_a), 1.05, true)
			draw_circle(p + Vector2(-r * 0.34, -r * 0.34), maxf(0.65, r * 0.32), Color(1.0, 1.0, 1.0, 0.95 * glow_a))

		# 2. 高速奔涌的青白/鎏金等离子流线粒子束 (从左向右涌入炮口!)
		for s in _streaks:
			var head := Vector2(float(s["x"]), float(s["y"]))
			var slen: float = float(s["len"]) * (0.7 + 0.45 * _charge)
			var tail := head - Vector2(slen, 0.0)
			var twk: float = 0.72 + 0.28 * sin(_t * 18.0 + float(s["ph"]))
			var col := Color(1.0, 0.92, 0.48, 0.85 * glow_a * twk) if bool(s["gold"]) else Color(0.75, 1.0, 1.0, 0.90 * glow_a * twk)
			draw_line(tail, head, Color(col.r, col.g, col.b, col.a * 0.35), 3.4, true)
			draw_line(tail.lerp(head, 0.25), head, col, 1.4, true)
			draw_circle(head, 1.45, Color(1.0, 1.0, 1.0, 0.95 * glow_a))
