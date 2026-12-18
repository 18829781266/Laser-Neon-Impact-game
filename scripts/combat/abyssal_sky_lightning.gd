class_name AbyssalSkyLightning
extends Node2D
## 鲸鱼空中雷暴：pixelfx 官方渲染的五级分叉像素雷、青紫变色和电离火花。
## 跟随宿主统一时间常量：1.50s 冒泡内不启动，破水后的扑咬间隔和伤害不变。

var _host: Node2D = null
var _facing: float = 1.0
var _active: bool = false
var _spawn_clock: float = 0.0
var _flash: float = 0.0
var _strike_count: int = 0
var _last_target: Vector2 = Vector2.ZERO
var _bolts: Array[Node2D] = []
var _sparks: Array[Dictionary] = []

func _ready() -> void:
	# 闪电与鲸鱼保持同一局部坐标系，跟随跃起、俯咬并随宿主销毁。
	z_index = -1

func begin(host: Node2D, facing: float) -> void:
	if _active or _strike_count > 0:
		return
	_host = host
	_facing = facing
	_active = true
	for i in range(6):
		_spawn_bolt()

func _process(delta: float) -> void:
	_flash = move_toward(_flash, 0.0, delta * 3.3)
	if _active and is_instance_valid(_host):
		var host_time := float(_host.get("_t"))
		var bite_time := UltimateAttacks.AbyssalLeviathanDevour.BITE_MOMENT
		var storm_end := UltimateAttacks.AbyssalLeviathanDevour.SUBMERGE_DONE - 0.20
		if host_time >= storm_end:
			_active = false
		else:
			_spawn_clock += delta
			var interval := 0.115 if host_time < bite_time else 0.16
			if _spawn_clock >= interval:
				_spawn_clock = 0.0
				_spawn_bolt()
				if host_time >= bite_time and _strike_count % 3 == 0:
					_spawn_bolt()
	for i in range(_bolts.size() - 1, -1, -1):
		# 生命周期由真实 PixelFxSpritePlayer 控制，不伪造矢量路径或额外计时。
		if not is_instance_valid(_bolts[i]):
			_bolts.remove_at(i)
	var kept_sparks: Array[Dictionary] = []
	for spark in _sparks:
		spark["age"] = float(spark["age"]) + delta
		if float(spark["age"]) < float(spark["duration"]):
			var velocity := (spark["velocity"] as Vector2) + Vector2(0.0, 150.0 * delta)
			spark["velocity"] = velocity
			spark["position"] = (spark["position"] as Vector2) + velocity * delta
			kept_sparks.append(spark)
	_sparks = kept_sparks
	queue_redraw()

func _spawn_bolt() -> void:
	if not is_instance_valid(_host):
		return
	var jaw := _host.get("_jaw_local") as Vector2
	var end := jaw + Vector2(_facing * randf_range(-230.0, 160.0), randf_range(-220.0, -25.0))
	end.y = clampf(end.y, -500.0, -75.0)
	var violet := _strike_count % 3 == 1
	var tint := Color(1.18, 0.76, 1.52, 1.0) if violet else Color(0.88, 1.16, 1.34, 1.0)
	var flip := (_strike_count + int(_facing < 0.0)) % 2 == 0
	var tilt := randf_range(-0.26, 0.26) * _facing
	# 先在战斗画布创建真实图集播放器，再转为鲸鱼局部子节点；局部位置不随换父级漂移。
	var player := VfxManager.spawn_pixelfx(
		"ult_lightning", _host.to_global(end), randf_range(1.30, 1.72), flip, tilt, tint, -2, 0.51
	)
	if player != null:
		player.reparent(self, false)
		player.position = end
		player.z_index = -2
		player.set_meta("storm_branch_count", 5)
		_bolts.append(player)
	_strike_count += 1
	_last_target = end
	_flash = minf(1.0, _flash + 0.24)
	for i in range(6):
		var angle := randf_range(-PI * 0.94, -PI * 0.06)
		_sparks.append({
			"position": end,
			"velocity": Vector2.from_angle(angle) * randf_range(70.0, 220.0),
			"age": 0.0,
			"duration": randf_range(0.26, 0.48),
			"violet": i % 3 == 0,
		})

func _draw() -> void:
	# 只保留低强度环境反照，不再叠加旧版矢量闪电。
	if _flash > 0.01 and is_instance_valid(_host):
		var jaw := _host.get("_jaw_local") as Vector2
		var halo_center := jaw + Vector2(-_facing * 65.0, -190.0)
		draw_circle(halo_center, 240.0, Color(0.12, 0.30, 1.0, 0.045 * _flash))
	for spark in _sparks:
		var u := float(spark["age"]) / float(spark["duration"])
		var point := spark["position"] as Vector2
		var velocity := spark["velocity"] as Vector2
		var tail := point - velocity * 0.028
		var color := Color(0.75, 0.43, 1.35, (1.0 - u) * 0.82) if bool(spark["violet"]) else Color(0.44, 0.91, 1.45, (1.0 - u) * 0.90)
		draw_line(tail, point, color, 1.5, false)
		draw_rect(Rect2(point - Vector2.ONE, Vector2(2.5, 2.5)), Color(0.94, 0.98, 1.40, 1.0 - u))
