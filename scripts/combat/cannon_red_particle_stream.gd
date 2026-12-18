class_name CannonRedParticleStream
extends Node2D
## 图1中央红粉能量流：保留青白主光束，仅在轴线内部加入高速流动的红色粒子。

const BEAM_LENGTH: float = 1480.0
const PHASE2_END: float = 3.0
const TOTAL_DURATION: float = 7.0

var host: Node2D = null
var _motes: Array[Dictionary] = []
var _t: float = 0.0

func _ready() -> void:
	name = "RedParticleStream"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for i in range(68):
		_motes.append({
			"u": (float(i) + randf()) / 68.0,
			"y": randf_range(-12.0, 12.0),
			"speed": randf_range(0.23, 0.48),
			"size": randf_range(1.25, 2.75),
			"tail": randf_range(8.0, 24.0),
			"phase": randf_range(0.0, TAU),
			"rose": i % 4 == 0,
		})

func _process(delta: float) -> void:
	if not is_instance_valid(host):
		return
	_t = float(host.get("_t"))
	if _t >= PHASE2_END and _t < TOTAL_DURATION:
		for mote in _motes:
			mote["u"] = fposmod(float(mote["u"]) + float(mote["speed"]) * delta, 1.0)
		queue_redraw()

func _draw() -> void:
	if not is_instance_valid(host) or _t < PHASE2_END or _t >= TOTAL_DURATION:
		return
	var facing := float(host.get("facing"))
	var muz := host.call("_get_muzzle_local") as Vector2
	var open_u := clampf((_t - PHASE2_END) / 0.09, 0.0, 1.0)
	var close_u := clampf((TOTAL_DURATION - _t) / 0.30, 0.0, 1.0)
	var envelope := open_u * close_u

	# 中央细窄的红粉等离子流，宽度明显小于青白光束，不改变原光束轮廓。
	var stream := PackedVector2Array()
	for i in range(65):
		var u := float(i) / 64.0
		var wave_y := sin(u * 44.0 - _t * 13.0) * 2.7 * envelope
		stream.append(muz + Vector2(facing * (18.0 + u * (BEAM_LENGTH - 18.0)), wave_y))
	draw_polyline(stream, Color(1.42, 0.025, 0.22, 0.26 * envelope), 7.0 * envelope, true)
	draw_polyline(stream, Color(1.52, 0.14, 0.42, 0.68 * envelope), 1.65 * envelope, true)

	for mote in _motes:
		var u := float(mote["u"])
		var x := 24.0 + u * (BEAM_LENGTH - 24.0)
		var y := (float(mote["y"]) + sin(_t * 17.0 + float(mote["phase"])) * 3.1) * envelope
		var pos := muz + Vector2(facing * x, y)
		var size := float(mote["size"])
		var tail := Vector2(-facing * float(mote["tail"]), 0.0)
		var rose := bool(mote["rose"])
		var glow := Color(1.50, 0.10, 0.47, 0.45 * envelope) if rose else Color(1.48, 0.025, 0.17, 0.42 * envelope)
		var core := Color(1.60, 0.57, 0.70, 0.95 * envelope) if rose else Color(1.55, 0.30, 0.30, 0.92 * envelope)
		draw_line(pos + tail, pos, glow, size * 2.4 * envelope, true)
		draw_line(pos + tail * 0.48, pos, core, maxf(0.65, size * 0.62 * envelope), true)
		draw_circle(pos, size * 1.7 * envelope, Color(glow.r, glow.g, glow.b, glow.a * 0.46))
		draw_circle(pos, size * 0.66 * envelope, core)
