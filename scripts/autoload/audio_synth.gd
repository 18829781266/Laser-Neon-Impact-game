extends Node
## 程序化赛博朋克高采样率合成器音效 (44.1kHz, 24路复音) + 双模式动态BGM
## 包含：破甲受击反馈音(bullet_hit / bullet_crit)、导弹蜂巢点火呼啸(missile_launch / missile_whoosh)、
## 低通滤波厚重等离子爆破音(missile_hit / explode) 等高爽感街机音效

const MIX_RATE: int = 44100
const BGM_MIX_RATE: int = 22050

var _sfx_cache: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _rr_idx: int = 0
var _beam_loop_player: AudioStreamPlayer
var _bgm_player: AudioStreamPlayer
var _normal_bgm: AudioStreamWAV
var _boss_bgm: AudioStreamWAV
var bgm_enabled: bool = true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# 24 路独立复音通道，确保高频连射 + 32枚导弹呼啸与连环命中绝不吞音断音!
	for i in range(24):
		var p := AudioStreamPlayer.new()
		p.volume_db = -5.0
		add_child(p)
		_players.append(p)

	_beam_loop_player = AudioStreamPlayer.new()
	_beam_loop_player.volume_db = -2.0
	add_child(_beam_loop_player)

	_prebuild_sfx()
	_setup_synthwave_bgm()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_bgm"):
		toggle_bgm()

func toggle_bgm() -> void:
	bgm_enabled = not bgm_enabled
	if _bgm_player:
		_bgm_player.stream_paused = not bgm_enabled

func set_boss_bgm(active: bool, berserk_pitch: float = 1.0) -> void:
	if _bgm_player == null:
		return
	var target_stream := _boss_bgm if active else _normal_bgm
	if _bgm_player.stream != target_stream:
		_bgm_player.stream = target_stream
		_bgm_player.play()
		_bgm_player.stream_paused = not bgm_enabled
	_bgm_player.pitch_scale = berserk_pitch

func play_sfx(sfx_name: String, pitch_min: float = 0.95, pitch_max: float = 1.05, vol_db: float = -4.0) -> void:
	if not _sfx_cache.has(sfx_name):
		return
	for p in _players:
		if not p.playing:
			p.stream = _sfx_cache[sfx_name]
			p.pitch_scale = randf_range(pitch_min, pitch_max)
			p.volume_db = vol_db
			p.play()
			return
	# 轮询复用最旧通道而非永远抢占0号通道
	var fallback: AudioStreamPlayer = _players[_rr_idx % _players.size()]
	_rr_idx += 1
	fallback.stream = _sfx_cache[sfx_name]
	fallback.pitch_scale = randf_range(pitch_min, pitch_max)
	fallback.volume_db = vol_db
	fallback.play()

func start_beam_loop() -> void:
	if _beam_loop_player and _sfx_cache.has("cannon_beam_sustain"):
		_beam_loop_player.stream = _sfx_cache["cannon_beam_sustain"]
		_beam_loop_player.volume_db = -1.5
		_beam_loop_player.pitch_scale = 1.0
		_beam_loop_player.play()

func stop_beam_loop() -> void:
	if _beam_loop_player and _beam_loop_player.playing:
		_beam_loop_player.stop()

static func _hash_noise(t: float, seed_mult: float = 43758.5453) -> float:
	return fmod(sin(t * 12989.8 + seed_mult) * seed_mult, 2.0) - 1.0

func _prebuild_sfx() -> void:
	# 1. 星野脉冲步枪开火音：清脆电磁击针 + 厚重低频脉冲膛压
	_sfx_cache["rifle_shot"] = _make_wav(0.105, func(t: float, dur: float) -> float:
		var env := pow(1.0 - t / dur, 2.3)
		var freq := lerpf(1520.0, 220.0, pow(t / dur, 0.52))
		var laser := sin(TAU * freq * t) * 0.50 + signf(sin(TAU * freq * 0.5 * t)) * 0.20
		var punch := sin(TAU * 105.0 * t) * exp(-t * 48.0) * 0.68
		return (laser + punch) * env
	)

	# 2. 【核心升级】普通子弹命中敌人：清脆Hitmarker破甲咔嚓瞬态 + 扎实低频闷拳 + 电火花余音!
	_sfx_cache["bullet_hit"] = _make_filtered_wav(0.115, 0.36, func(t: float, dur: float) -> float:
		var u := t / dur
		# 0..15ms 极具辨识度的赛博命中确认脆响 (Hitmarker Snap + FM 金属咬合)
		var snap := (sin(TAU * 2680.0 * t + sin(TAU * 640.0 * t) * 2.2) * 0.58 + sin(TAU * 3920.0 * t) * 0.34) * exp(-t * 88.0)
		# 拳拳到肉的低频破甲胸腔共鸣 (235Hz -> 54Hz 快速下潜)
		var thump := sin(TAU * lerpf(235.0, 54.0, pow(u, 0.45)) * t) * exp(-t * 34.0) * 0.85
		# 机械装甲电弧碎屑嘶鸣
		var spark := _hash_noise(t, 51923.1) * exp(-t * 58.0) * 0.45
		return clampf((snap + thump + spark) * 1.22, -1.0, 1.0)
	)

	# 3. 【核心升级】暴击命中敌人：在破甲重击基础上叠加清脆高能晶化穿透双泛音叮鸣!
	_sfx_cache["bullet_crit"] = _make_filtered_wav(0.165, 0.48, func(t: float, dur: float) -> float:
		var u := t / dur
		var thump := sin(TAU * lerpf(260.0, 50.0, pow(u, 0.42)) * t) * exp(-t * 30.0) * 0.82
		var chime := (sin(TAU * 1960.0 * t + sin(TAU * 980.0 * t) * 1.6) * 0.52 + sin(TAU * 2940.0 * t) * 0.40) * exp(-t * 26.0)
		var crunch := _hash_noise(t, 71821.7) * exp(-t * 65.0) * 0.42
		return clampf((thump + chime + crunch) * 1.25, -1.0, 1.0)
	)

	# 4. 【核心升级】追踪导弹蜂巢点火升空声：气动弹射噗声 + 高速喷气气流破空嘶鸣 (咻——嗤!)
	_sfx_cache["missile_launch"] = _make_filtered_wav(0.25, 0.24, func(t: float, dur: float) -> float:
		var u := t / dur
		# 发射巢气动出膛短促噗声
		var pop := sin(TAU * lerpf(860.0, 260.0, minf(t * 28.0, 1.0)) * t) * exp(-t * 46.0) * 0.55
		# 推进器点火升频呼啸气流 (平滑扫频FM谐波 + 柔和滤波尾流)
		var env_jet := sin(PI * pow(u, 0.62)) * (1.0 - 0.25 * u)
		var sweep_f := lerpf(540.0, 1760.0, pow(u, 0.68))
		var whistle := sin(TAU * sweep_f * t + sin(TAU * 180.0 * t) * 1.8) * 0.32
		var jet_air := _hash_noise(t, 37189.3) * 0.58
		return clampf(pop + (whistle + jet_air) * env_jet, -1.0, 1.0)
	)

	# 5. 【核心升级】导弹中段急转俯冲多普勒掠过音 (高速破空尖啸掠耳感)
	_sfx_cache["missile_whoosh"] = _make_filtered_wav(0.30, 0.20, func(t: float, dur: float) -> float:
		var u := t / dur
		var env := sin(PI * u)
		# 多普勒高频向中低频急速掠过 (1850Hz -> 440Hz)
		var doppler_f := lerpf(1850.0, 440.0, pow(u, 0.75))
		var tone := sin(TAU * doppler_f * t) * 0.28
		var rush := _hash_noise(t, 62917.9) * 0.52
		return (tone + rush) * env * 0.85
	)

	# 6. 【核心升级】导弹精准命中敌人：浑厚低频冲击波 + 弹头破甲金属爆裂 + 霓虹烟花晶化碎音!
	_sfx_cache["missile_hit"] = _make_filtered_wav(0.30, 0.28, func(t: float, dur: float) -> float:
		var u := t / dur
		var env := pow(1.0 - u, 1.55)
		# 深沉不刺耳的胸腔重低音爆震 (180Hz -> 36Hz)
		var sub_boom := sin(TAU * lerpf(180.0, 36.0, pow(u, 0.48)) * t) * 0.88
		# 前40ms弹头破甲脆响
		var armor_crack := sin(TAU * 1580.0 * t + sin(TAU * 510.0 * t) * 2.5) * exp(-t * 42.0) * 0.48
		# 经低通柔化的温暖火焰爆轰声 (彻底消除刺耳白噪底噪!)
		var fire_roar := _hash_noise(t, 88231.5) * exp(-t * 11.0) * 0.65
		# 尾段轻微霓虹星屑闪烁泛音
		var sparkle := sin(TAU * (2450.0 + 380.0 * sin(t * 55.0)) * t) * exp(-t * 18.0) * 0.18
		return clampf((sub_boom + armor_crack + fire_roar + sparkle) * env * 1.25, -1.0, 1.0)
	)

	# 7. 导弹未命中敌人、在空中绽放烟花时的轻盈礼花爆音 (与命中敌人的重击音形成鲜明层次!)
	_sfx_cache["missile_pop"] = _make_filtered_wav(0.20, 0.25, func(t: float, dur: float) -> float:
		var u := t / dur
		var pop := sin(TAU * lerpf(135.0, 44.0, u) * t) * exp(-t * 18.0) * 0.58
		var fizz := _hash_noise(t, 44819.2) * exp(-t * 16.0) * 0.42
		return (pop + fizz) * (1.0 - u)
	)

	# 8~12. 【全新相位积分重制版】远古粒子激光炮全套高保真科幻音效 (彻底消除变频啸叫与脉冲断续感!)
	_build_ancient_cannon_sfx()

	_sfx_cache["shell_clink"] = _make_wav(0.08, func(t: float, _dur: float) -> float:
		var env := exp(-t * 42.0)
		return (sin(TAU * 4850.0 * t) * 0.48 + sin(TAU * 7120.0 * t) * 0.38) * env
	)

	# 雷恩高频太刀三连斩与斩肉破甲全套高保真音效 (相位积分 + 动态扫频破空风声 + 清冽刀鸣泛音)
	_build_warrior_sword_sfx()
	# 雷恩终极召唤觉醒「深渊巨鱼破土吞噬」(怖拉修) 四段式冥界沼泽与巨兽咆哮扑咬音效
	_build_abyssal_leviathan_sfx()

	_sfx_cache["shield_clang"] = _make_wav(0.13, func(t: float, _dur: float) -> float:
		var env := exp(-t * 28.0)
		return (sin(TAU * 2460.0 * t) * 0.55 + sin(TAU * 3710.0 * t) * 0.45) * env
	)

	_sfx_cache["emp_blast"] = _make_wav(0.28, func(t: float, dur: float) -> float:
		var env := pow(1.0 - t / dur, 1.3)
		var zap := signf(sin(TAU * lerpf(1850.0, 320.0, fmod(t * 9.0, 1.0)) * t)) * 0.42
		var sub := sin(TAU * lerpf(160.0, 48.0, t / dur) * t) * 0.68
		return clampf((zap + sub) * env, -1.0, 1.0)
	)

	_sfx_cache["stance_break"] = _make_wav(0.36, func(t: float, dur: float) -> float:
		var env := pow(1.0 - t / dur, 1.2)
		var chime := sin(TAU * 1560.0 * t) * 0.45 + sin(TAU * 2340.0 * t) * 0.4
		var drop := sin(TAU * lerpf(260.0, 55.0, t / dur) * t) * 0.62
		return clampf((chime + drop) * env, -1.0, 1.0)
	)

	_sfx_cache["powerup"] = _make_wav(0.34, func(t: float, _dur: float) -> float:
		var step_idx := int(t / 0.08)
		var freqs := PackedFloat32Array([523.25, 659.25, 783.99, 1046.5, 1046.5])
		var f: float = freqs[mini(step_idx, 4)]
		var env := exp(-fmod(t, 0.08) * 10.0) * (1.0 - t / 0.36)
		return (sin(TAU * f * t) * 0.55 + signf(sin(TAU * f * 0.5 * t)) * 0.25) * env
	)

	_sfx_cache["dash"] = _make_wav(0.16, func(t: float, dur: float) -> float:
		var env := sin(PI * t / dur)
		var freq := lerpf(320.0, 1180.0, t / dur)
		return sin(TAU * freq * t) * env * 0.6
	)

	_sfx_cache["ult_trigger"] = _make_wav(0.55, func(t: float, dur: float) -> float:
		var env := pow(1.0 - t / dur, 1.1)
		var bass_drop := sin(TAU * lerpf(240.0, 36.0, t / dur) * t) * 0.7
		var shimmer := sin(TAU * lerpf(880.0, 2240.0, t / dur) * t) * exp(-t * 5.0) * 0.35
		return clampf((bass_drop + shimmer) * env, -1.0, 1.0)
	)

	_sfx_cache["ult_boom"] = _make_filtered_wav(0.65, 0.24, func(t: float, dur: float) -> float:
		var env := pow(1.0 - t / dur, 1.4)
		var rumble := sin(TAU * lerpf(125.0, 32.0, t / dur) * t) * 0.82
		var crack := _hash_noise(t, 91823.13) * exp(-t * 7.5) * 0.62
		return clampf((rumble + crack) * env * 1.25, -1.0, 1.0)
	)

	_sfx_cache["explode"] = _make_filtered_wav(0.34, 0.26, func(t: float, dur: float) -> float:
		var env := pow(1.0 - t / dur, 1.65)
		var boom := sin(TAU * lerpf(145.0, 34.0, pow(t / dur, 0.5)) * t) * 0.82
		var grit := _hash_noise(t, 65123.7) * exp(-t * 9.0) * 0.58
		return clampf((boom + grit) * env * 1.2, -1.0, 1.0)
	)

	_sfx_cache["ui_hover"] = _make_wav(0.05, func(t: float, _d: float) -> float:
		return signf(sin(TAU * 980.0 * t)) * exp(-t * 55.0) * 0.35
	)

	_sfx_cache["ui_click"] = _make_wav(0.11, func(t: float, _d: float) -> float:
		var f := 660.0 if t < 0.05 else 1040.0
		return sin(TAU * f * t) * exp(-t * 20.0) * 0.55
	)

func _setup_synthwave_bgm() -> void:
	_normal_bgm = _build_loop_bgm(false)
	_boss_bgm = _build_loop_bgm(true)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.stream = _normal_bgm
	_bgm_player.volume_db = -11.5
	add_child(_bgm_player)
	_bgm_player.play()

func _build_loop_bgm(is_boss_metal: bool) -> AudioStreamWAV:
	var loop_dur: float = 6.4 if is_boss_metal else 8.0
	var total_samples: int = int(BGM_MIX_RATE * loop_dur)
	var bytes := PackedByteArray()
	bytes.resize(total_samples * 2)

	var bass_roots := PackedFloat32Array([73.42, 77.78, 87.31, 65.41]) if is_boss_metal else PackedFloat32Array([73.42, 58.27, 87.31, 65.41])
	var arp_notes := PackedFloat32Array([293.66, 311.13, 440.0, 466.16, 587.33, 466.16, 440.0, 349.23]) if is_boss_metal else PackedFloat32Array([293.66, 349.23, 440.00, 523.25, 440.00, 349.23, 261.63, 349.23])
	var step_sec: float = 0.20 if is_boss_metal else 0.25
	var beat_sec: float = 0.40 if is_boss_metal else 0.50

	for i in range(total_samples):
		var t: float = float(i) / float(BGM_MIX_RATE)
		var bar_idx: int = int(t / (loop_dur * 0.25)) % 4
		var eighth_idx: int = int(t / step_sec)
		var eighth_t: float = fmod(t, step_sec)
		var beat_t: float = fmod(t, beat_sec)

		var root: float = bass_roots[bar_idx]
		var bass_env: float = exp(-eighth_t * (13.0 if is_boss_metal else 10.5))
		var saw: float = (fmod(t * root, 1.0) * 2.0 - 1.0) * 0.34 * bass_env
		if is_boss_metal:
			saw = clampf(saw * 2.4, -0.42, 0.42)
		var sub: float = sin(TAU * root * t) * 0.28 * bass_env
		var kick: float = sin(TAU * lerpf(150.0, 40.0, minf(beat_t * 11.0, 1.0)) * beat_t) * exp(-beat_t * 16.0) * 0.45
		var arp_f: float = arp_notes[eighth_idx % arp_notes.size()]
		var arp: float = sin(TAU * arp_f * t + sin(TAU * arp_f * 2.0 * t) * (1.1 if is_boss_metal else 0.6)) * exp(-eighth_t * 13.0) * 0.16

		var sample: float = clampf((saw + sub + kick + arp) * 0.65, -1.0, 1.0)
		bytes.encode_s16(i * 2, int(sample * 32760.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = BGM_MIX_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total_samples
	wav.data = bytes
	return wav

func _make_wav(duration: float, synth_fn: Callable) -> AudioStreamWAV:
	var count: int = maxi(1, int(MIX_RATE * duration))
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var t: float = float(i) / float(MIX_RATE)
		var v: float = clampf(synth_fn.call(t, duration), -1.0, 1.0)
		bytes.encode_s16(i * 2, int(v * 32760.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = bytes
	return wav

## 带一阶低通平滑滤波的合成器波形生成器 (滤除高频毛刺白噪，使导弹气流与爆炸浑厚饱满!)
func _make_filtered_wav(duration: float, lp_alpha: float, synth_fn: Callable) -> AudioStreamWAV:
	var count: int = maxi(1, int(MIX_RATE * duration))
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var state_y: float = 0.0
	var a: float = clampf(lp_alpha, 0.05, 1.0)
	for i in range(count):
		var t: float = float(i) / float(MIX_RATE)
		var raw: float = synth_fn.call(t, duration)
		state_y += a * (raw - state_y)
		var v: float = clampf(state_y * 1.18, -1.0, 1.0)
		bytes.encode_s16(i * 2, int(v * 32760.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = bytes
	return wav

## 远古粒子激光炮全套高保真相位积分音效合成 (杜绝瞬时频率折叠啸叫，提供无缝零交叉重低音激光洪流循环!)
func _build_ancient_cannon_sfx() -> void:
	# 1) 地底钻出与液压展开 (1.35s)：破地轰鸣 + 液压升降电机平稳升频 + 双重金属枪栓锁死 + 推进器喷流
	var rise_n: int = int(MIX_RATE * 1.35)
	var rise_b := PackedByteArray()
	rise_b.resize(rise_n * 2)
	var ph_motor: float = 0.0
	var ph_sub: float = 0.0
	var lp_r: float = 0.0
	for i in range(rise_n):
		var t: float = float(i) / float(MIX_RATE)
		var dt: float = 1.0 / float(MIX_RATE)
		# 0.0~0.25s 地底装甲井盖破开沉重震击
		var breach_f: float = lerpf(115.0, 38.0, minf(t * 5.0, 1.0))
		ph_sub += TAU * breach_f * dt
		var breach: float = sin(ph_sub) * exp(-t * 11.0) * 0.80
		# 0.05~0.70s 重型液压升降电机与齿轮钻地轰鸣
		var motor_env: float = clampf((t - 0.03) * 14.0, 0.0, 1.0) * clampf((0.74 - t) * 12.0, 0.0, 1.0)
		var motor_f: float = lerpf(62.0, 148.0, clampf(t / 0.70, 0.0, 1.0))
		ph_motor += TAU * motor_f * dt
		var gear_teeth: float = 0.75 + 0.25 * sin(TAU * 28.0 * t)
		var motor: float = (sin(ph_motor) * 0.52 + (fmod(ph_motor / TAU, 1.0) * 2.0 - 1.0) * 0.28) * gear_teeth * motor_env
		# 0.68s 抓地锚爪重砸 & 0.86s 炮管磁轨水平锁死清脆金属卡扣!
		var lock1: float = 0.0
		if t >= 0.68:
			var tl1 := t - 0.68
			lock1 = (sin(TAU * 185.0 * tl1) * 0.65 + sin(TAU * 1180.0 * tl1 + sin(TAU * 295.0 * tl1) * 2.0) * 0.45) * exp(-tl1 * 34.0)
		var lock2: float = 0.0
		if t >= 0.86:
			var tl2 := t - 0.86
			lock2 = (sin(TAU * 240.0 * tl2) * 0.48 + sin(TAU * 1640.0 * tl2) * 0.42) * exp(-tl2 * 40.0)
		# 0.88~1.35s 尾部稳定推进器高压喷气点火
		var jet: float = _hash_noise(t, 61923.7) * clampf((t - 0.86) * 8.0, 0.0, 1.0) * exp(-maxf(0.0, t - 0.92) * 4.5) * 0.46
		var raw: float = breach + motor + lock1 + lock2 + jet
		lp_r += 0.32 * (raw - lp_r)
		rise_b.encode_s16(i * 2, int(clampf(lp_r * 1.15, -1.0, 1.0) * 32760.0))
	var wav_rise := AudioStreamWAV.new()
	wav_rise.format = AudioStreamWAV.FORMAT_16_BITS
	wav_rise.mix_rate = MIX_RATE
	wav_rise.data = rise_b
	_sfx_cache["cannon_underground_rise"] = wav_rise

	# 2) 细长蓝白预热激光电离脉冲 (0.11s)：清脆晶莹的高能激光束共鸣，干净不嘈杂
	var pre_n: int = int(MIX_RATE * 0.11)
	var pre_b := PackedByteArray()
	pre_b.resize(pre_n * 2)
	var ph_p1: float = 0.0
	var ph_p2: float = 0.0
	for i in range(pre_n):
		var t: float = float(i) / float(MIX_RATE)
		var u: float = t / 0.11
		var f: float = lerpf(1680.0, 820.0, pow(u, 0.65))
		ph_p1 += TAU * f / float(MIX_RATE)
		ph_p2 += TAU * (f * 1.503) / float(MIX_RATE)
		var env: float = exp(-t * 28.0) * (1.0 - u * 0.5)
		var s: float = (sin(ph_p1) * 0.52 + sin(ph_p2) * 0.28) * env
		pre_b.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32760.0))
	var wav_pre := AudioStreamWAV.new()
	wav_pre.format = AudioStreamWAV.FORMAT_16_BITS
	wav_pre.mix_rate = MIX_RATE
	wav_pre.data = pre_b
	_sfx_cache["cannon_preheat_laser"] = wav_pre

	# 3) 第二阶段炮口能量球聚能涡轮 (1.50s)：真实相位累加平滑双八度磁约束升频，绝无高频破音啸叫!
	var chg_n: int = int(MIX_RATE * 1.50)
	var chg_b := PackedByteArray()
	chg_b.resize(chg_n * 2)
	var ph_c1: float = 0.0
	var ph_c2: float = 0.0
	var ph_csub: float = 0.0
	var ph_trem: float = 0.0
	for i in range(chg_n):
		var t: float = float(i) / float(MIX_RATE)
		var dt: float = 1.0 / float(MIX_RATE)
		var u: float = t / 1.50
		var f_main: float = lerpf(115.0, 620.0, pow(u, 1.45))
		var f_trem: float = lerpf(6.5, 28.0, u)
		ph_c1 += TAU * f_main * dt
		ph_c2 += TAU * (f_main * 2.0) * dt
		ph_csub += TAU * lerpf(55.0, 110.0, u) * dt
		ph_trem += TAU * f_trem * dt
		var trem: float = 0.72 + 0.28 * sin(ph_trem)
		var env: float = clampf(t * 5.0, 0.0, 1.0) * (0.65 + 0.35 * u)
		var sig: float = (sin(ph_csub) * 0.42 + sin(ph_c1) * 0.40 + sin(ph_c2) * 0.22) * trem * env
		chg_b.encode_s16(i * 2, int(clampf(sig, -1.0, 1.0) * 32760.0))
	var wav_chg := AudioStreamWAV.new()
	wav_chg.format = AudioStreamWAV.FORMAT_16_BITS
	wav_chg.mix_rate = MIX_RATE
	wav_chg.data = chg_b
	_sfx_cache["cannon_core_converge"] = wav_chg

	# 4) 第三阶段 3.0s 主炮开火雷霆轰爆瞬态 (0.68s)：厚重震撼的电磁等离子泄洪爆破!
	var bl_n: int = int(MIX_RATE * 0.68)
	var bl_b := PackedByteArray()
	bl_b.resize(bl_n * 2)
	var ph_bsub: float = 0.0
	var ph_bmid: float = 0.0
	var lp_bl: float = 0.0
	for i in range(bl_n):
		var t: float = float(i) / float(MIX_RATE)
		var dt: float = 1.0 / float(MIX_RATE)
		var u: float = t / 0.68
		ph_bsub += TAU * lerpf(165.0, 32.0, pow(u, 0.38)) * dt
		ph_bmid += TAU * lerpf(680.0, 95.0, minf(u * 2.4, 1.0)) * dt
		var sub: float = tanh(sin(ph_bsub) * 1.6) * exp(-t * 4.5) * 0.85
		var punch: float = sin(ph_bmid) * exp(-t * 14.0) * 0.48
		var plasma_roar: float = _hash_noise(t, 73911.5) * exp(-t * 3.8) * 0.58
		lp_bl += 0.26 * ((sub + punch + plasma_roar) - lp_bl)
		bl_b.encode_s16(i * 2, int(clampf(lp_bl * 1.25, -1.0, 1.0) * 32760.0))
	var wav_bl := AudioStreamWAV.new()
	wav_bl.format = AudioStreamWAV.FORMAT_16_BITS
	wav_bl.mix_rate = MIX_RATE
	wav_bl.data = bl_b
	_sfx_cache["cannon_mega_blast"] = wav_bl

	# 5) 第三阶段全屏粒子激光洪流【无缝连续循环音】(精确 55Hz 整数倍周期 0.40s = 22个完整周期，零咔哒无缝轰鸣!)
	var loop_dur: float = 22.0 / 55.0 # 0.400000s，55Hz/110Hz/165Hz/220Hz 全部在终点严格同相归零!
	var sus_n: int = int(roundf(float(MIX_RATE) * loop_dur))
	var sus_b := PackedByteArray()
	sus_b.resize(sus_n * 2)
	var lp_s1: float = 0.0
	var lp_s2: float = 0.0
	for i in range(sus_n):
		var u: float = float(i) / float(sus_n)
		# 严格周期函数确保首尾采样 100% 平滑闭合无缝!
		var sub55: float = sin(TAU * 22.0 * u) * 0.46
		var warm110: float = tanh(sin(TAU * 44.0 * u + 0.35 * sin(TAU * 22.0 * u)) * 1.5) * 0.34
		var fifth165: float = sin(TAU * 66.0 * u + 0.25 * sin(TAU * 2.0 * u)) * 0.20
		# 高能粒子流低通嘶鸣 + 周期性电弧微闪
		var cyc_noise: float = sin(TAU * 317.0 * u + sin(TAU * 73.0 * u) * 3.1) * 0.26
		var crackle: float = sin(TAU * 528.0 * u) * pow(0.5 + 0.5 * sin(TAU * 5.0 * u), 8.0) * 0.20
		var raw: float = sub55 + warm110 + fifth165 + cyc_noise + crackle
		lp_s1 += 0.30 * (raw - lp_s1)
		lp_s2 += 0.45 * (lp_s1 - lp_s2)
		sus_b.encode_s16(i * 2, int(clampf(lp_s2 * 1.15, -1.0, 1.0) * 32760.0))
	var wav_sus := AudioStreamWAV.new()
	wav_sus.format = AudioStreamWAV.FORMAT_16_BITS
	wav_sus.mix_rate = MIX_RATE
	wav_sus.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav_sus.loop_begin = 0
	wav_sus.loop_end = sus_n
	wav_sus.data = sus_b
	_sfx_cache["cannon_beam_sustain"] = wav_sus

	# 6) 轰击结束能量收束与炮管散热泄压声 (0.48s)
	var cd_n: int = int(MIX_RATE * 0.48)
	var cd_b := PackedByteArray()
	cd_b.resize(cd_n * 2)
	var ph_cd: float = 0.0
	var lp_cd: float = 0.0
	for i in range(cd_n):
		var t: float = float(i) / float(MIX_RATE)
		var dt: float = 1.0 / float(MIX_RATE)
		var u: float = t / 0.48
		ph_cd += TAU * lerpf(420.0, 52.0, pow(u, 0.55)) * dt
		var down_tone: float = sin(ph_cd) * (1.0 - u) * 0.55
		var steam: float = _hash_noise(t, 48192.4) * exp(-t * 6.5) * 0.42
		lp_cd += 0.25 * ((down_tone + steam) - lp_cd)
		cd_b.encode_s16(i * 2, int(clampf(lp_cd, -1.0, 1.0) * 32760.0))
	var wav_cd := AudioStreamWAV.new()
	wav_cd.format = AudioStreamWAV.FORMAT_16_BITS
	wav_cd.mix_rate = MIX_RATE
	wav_cd.data = cd_b
	_sfx_cache["cannon_power_down"] = wav_cd

## 男战士（雷恩）等离子太刀普攻三连斩与命中反馈高保真音效合成
func _build_warrior_sword_sfx() -> void:
	# 通用动态带通扫频太刀挥砍构造器：清冽刀锋金属铮鸣 + 真实扫频破空风切 + 相位积分等离子刃低鸣
	var build_katana_slash := func(dur: float, f_air0: float, f_air1: float, f_pl0: float, f_pl1: float, ring_f: float, heavy_cleave: bool) -> AudioStreamWAV:
		var n: int = int(MIX_RATE * dur)
		var b := PackedByteArray()
		b.resize(n * 2)
		var dt: float = 1.0 / float(MIX_RATE)
		var ph_pl: float = 0.0
		var bp_low: float = 0.0
		var bp_band: float = 0.0
		for i in range(n):
			var t: float = float(i) * dt
			var u: float = t / dur
			# 双通道状态变量滤波器 (SVF Bandpass) 模拟利刃高速划破空气的凌厉风切声!
			var cutoff_hz: float = lerpf(f_air0, f_air1, pow(u, 0.72))
			var svf_f: float = clampf(2.0 * sin(PI * cutoff_hz * dt), 0.03, 0.68)
			var svf_q: float = 0.36
			var wn: float = _hash_noise(t, 52913.7)
			bp_low += svf_f * bp_band
			var high: float = wn - bp_low - svf_q * bp_band
			bp_band += svf_f * high
			var whoosh_env: float = sin(PI * pow(u, 0.62)) * (1.0 - 0.25 * u)
			var whoosh: float = bp_band * whoosh_env * (0.72 if heavy_cleave else 0.62)

			# 出刀瞬间清脆悦耳的名刀金属铮鸣 (Inharmonic Katana Shing)
			var shing_env: float = exp(-t * (22.0 if heavy_cleave else 34.0)) * clampf(t * 260.0, 0.0, 1.0)
			var shing: float = (
				sin(TAU * ring_f * t) * 0.26 +
				sin(TAU * (ring_f * 1.518) * t) * 0.18 +
				sin(TAU * (ring_f * 2.31) * t) * 0.10
			) * shing_env

			# 相位积分等离子剑气低频共鸣 (绝无频率折叠异响)
			ph_pl += TAU * lerpf(f_pl0, f_pl1, pow(u, 0.65)) * dt
			var pl_env: float = sin(PI * pow(u, 0.55)) * exp(-u * 1.4)
			var plasma: float = tanh(sin(ph_pl) * (1.7 if heavy_cleave else 1.3)) * pl_env * (0.56 if heavy_cleave else 0.42)

			var extra_slam: float = 0.0
			if heavy_cleave and t >= 0.08:
				var ts: float = t - 0.08
				extra_slam = sin(TAU * 68.0 * ts) * exp(-ts * 16.0) * 0.36

			var sig: float = clampf((whoosh + shing + plasma + extra_slam) * 1.15, -1.0, 1.0)
			b.encode_s16(i * 2, int(sig * 32760.0))
		var w := AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = MIX_RATE
		w.data = b
		return w

	# 第1段：迅捷横一文字斩 (清脆干练)
	_sfx_cache["sword_slash_1"] = build_katana_slash.call(0.155, 1950.0, 580.0, 290.0, 130.0, 2760.0, false)
	# 第2段：逆风挑斩 (音色略高扬清越，与第1段形成鲜明一呼一吸节奏感)
	_sfx_cache["sword_slash_2"] = build_katana_slash.call(0.165, 1350.0, 2380.0, 240.0, 175.0, 3240.0, false)
	# 第3段：重装裂地大劈斩 (浑厚重刃轰鸣 + 清亮刀锋余韵)
	_sfx_cache["sword_slash_3"] = build_katana_slash.call(0.260, 2250.0, 380.0, 340.0, 56.0, 2320.0, true)
	# E战技升龙斩旋风刀鸣
	_sfx_cache["sword_swing"] = build_katana_slash.call(0.210, 920.0, 2450.0, 185.0, 310.0, 2950.0, false)

	# 刀刃命中敌人 (普通斩击 + 重斩/暴击斩裂)：利刃切入护甲脆响 + 饱满低频打击感!
	var build_katana_hit := func(dur: float, heavy: bool) -> AudioStreamWAV:
		var n: int = int(MIX_RATE * dur)
		var b := PackedByteArray()
		b.resize(n * 2)
		var dt: float = 1.0 / float(MIX_RATE)
		var ph_sub: float = 0.0
		var ph_cut: float = 0.0
		var lp: float = 0.0
		for i in range(n):
			var t: float = float(i) * dt
			var u: float = t / dur
			# 扎实胸腔破甲重击 (真实相位积分 245Hz -> 46Hz)
			ph_sub += TAU * lerpf(260.0 if heavy else 225.0, 44.0, pow(u, 0.42)) * dt
			var thump: float = tanh(sin(ph_sub) * 1.55) * exp(-t * (19.0 if heavy else 27.0)) * 0.80
			# 刀锋切裂装甲脆响 (快速滑落咬合瞬态 + 清亮钢音泛音，彻底告别沉闷金属敲桶感!)
			ph_cut += TAU * lerpf(2400.0, 760.0, minf(t * 28.0, 1.0)) * dt
			var slice_snap: float = sin(ph_cut) * exp(-t * 52.0) * 0.52
			var steel_chime: float = (
				sin(TAU * (3120.0 if not heavy else 2640.0) * t) * 0.28 +
				sin(TAU * (4680.0 if not heavy else 3960.0) * t) * 0.20
			) * exp(-t * (22.0 if heavy else 34.0))
			var spark_grit: float = _hash_noise(t, 64819.3) * exp(-t * 48.0) * 0.34
			var raw: float = thump + slice_snap + steel_chime + spark_grit
			lp += 0.52 * (raw - lp)
			b.encode_s16(i * 2, int(clampf(lp * 1.24, -1.0, 1.0) * 32760.0))
		var w := AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = MIX_RATE
		w.data = b
		return w

	_sfx_cache["sword_hit"] = build_katana_hit.call(0.160, false)
	_sfx_cache["sword_hit_heavy"] = build_katana_hit.call(0.225, true)

## 雷恩终极召唤大招「深渊巨鱼破土吞噬」(怖拉修) 专属高保真音效组
func _build_abyssal_leviathan_sfx() -> void:
	var dt: float = 1.0 / float(MIX_RATE)

	# 1) 第一阶段：深渊沼泽蔓延与沸腾涌动 (0.65s)
	var sw_n: int = int(MIX_RATE * 0.65)
	var sw_b := PackedByteArray()
	sw_b.resize(sw_n * 2)
	var ph_sw1: float = 0.0
	var ph_sw2: float = 0.0
	var bp_l: float = 0.0
	var bp_b: float = 0.0
	for i in range(sw_n):
		var t: float = float(i) * dt
		var u: float = t / 0.65
		ph_sw1 += TAU * lerpf(74.0, 42.0, u) * dt
		ph_sw2 += TAU * lerpf(112.0, 210.0, pow(u, 1.4)) * dt
		# 动态调制水泡沸腾滤波器
		var bub_hz: float = 340.0 + 210.0 * sin(TAU * 14.0 * t) + 120.0 * cos(TAU * 23.0 * t)
		var f_svf: float = clampf(2.0 * sin(PI * bub_hz * dt), 0.02, 0.55)
		var wn: float = _hash_noise(t, 39182.5)
		bp_l += f_svf * bp_b
		var hi: float = wn - bp_l - 0.28 * bp_b
		bp_b += f_svf * hi
		var env: float = clampf(t * 7.0, 0.0, 1.0) * (0.65 + 0.35 * u)
		var drone: float = sin(ph_sw1) * 0.52 + sin(ph_sw2) * 0.24 * u
		var boil: float = bp_b * (0.48 + 0.32 * u)
		sw_b.encode_s16(i * 2, int(clampf((drone + boil) * env * 1.15, -1.0, 1.0) * 32760.0))
	var wav_sw := AudioStreamWAV.new()
	wav_sw.format = AudioStreamWAV.FORMAT_16_BITS
	wav_sw.mix_rate = MIX_RATE
	wav_sw.data = sw_b
	_sfx_cache["leviathan_swamp_boil"] = wav_sw

	# 2) 第二阶段初：巨型幽灵怪鱼破水跃起与深海魔兽咆哮 (0.92s)
	var br_n: int = int(MIX_RATE * 0.92)
	var br_b := PackedByteArray()
	br_b.resize(br_n * 2)
	var ph_r1: float = 0.0
	var ph_r2: float = 0.0
	var ph_howl: float = 0.0
	var lp_sp: float = 0.0
	for i in range(br_n):
		var t: float = float(i) * dt
		var u: float = t / 0.92
		# 破水巨浪冲击
		var splash_raw: float = _hash_noise(t, 72819.3) * exp(-t * 5.2) * 0.62
		lp_sp += 0.22 * (splash_raw - lp_sp)
		# 深渊利维坦双八度咆哮共鸣 (先昂首怒号升频，再低沉震颤压迫)
		var roar_curve: float = sin(PI * pow(u, 0.62))
		var f_growl: float = lerpf(88.0, 156.0, sin(PI * minf(u * 1.35, 1.0))) * (1.0 + 0.05 * sin(TAU * 26.0 * t))
		ph_r1 += TAU * f_growl * dt
		ph_r2 += TAU * (f_growl * 0.502) * dt
		ph_howl += TAU * lerpf(620.0, 340.0, pow(u, 0.7)) * dt
		var growl: float = (tanh(sin(ph_r1) * 2.2) * 0.46 + sin(ph_r2) * 0.44 + sin(ph_howl) * 0.16) * roar_curve
		br_b.encode_s16(i * 2, int(clampf((lp_sp + growl) * 1.22, -1.0, 1.0) * 32760.0))
	var wav_br := AudioStreamWAV.new()
	wav_br.format = AudioStreamWAV.FORMAT_16_BITS
	wav_br.mix_rate = MIX_RATE
	wav_br.data = br_b
	_sfx_cache["leviathan_breach_roar"] = wav_br

	# 3) 第二阶段高潮：森白巨口轰然合拢吞噬扑咬 + 狂暴雷霆重低音震爆 (0.62s)
	var bt_n: int = int(MIX_RATE * 0.62)
	var bt_b := PackedByteArray()
	bt_b.resize(bt_n * 2)
	var ph_bsub: float = 0.0
	var ph_jaw: float = 0.0
	var lp_bt: float = 0.0
	for i in range(bt_n):
		var t: float = float(i) * dt
		var u: float = t / 0.62
		# 0..70ms 利齿森然咬合骨裂巨响
		ph_jaw += TAU * lerpf(1920.0, 310.0, minf(t * 20.0, 1.0)) * dt
		var jaw_snap: float = (sin(ph_jaw) * 0.58 + sin(TAU * 2680.0 * t) * 0.32) * exp(-t * 36.0)
		# 毁天灭地深渊重低音下潜冲击 (210Hz -> 28Hz)
		ph_bsub += TAU * lerpf(210.0, 28.0, pow(u, 0.36)) * dt
		var sub_crush: float = tanh(sin(ph_bsub) * 1.85) * exp(-t * 4.6) * 0.90
		# 蓝白电弧爆裂与暗水炸裂
		var zap_burst: float = _hash_noise(t, 91427.1) * exp(-t * 6.8) * 0.58
		lp_bt += 0.34 * ((jaw_snap + sub_crush + zap_burst) - lp_bt)
		bt_b.encode_s16(i * 2, int(clampf(lp_bt * 1.28, -1.0, 1.0) * 32760.0))
	var wav_bt := AudioStreamWAV.new()
	wav_bt.format = AudioStreamWAV.FORMAT_16_BITS
	wav_bt.mix_rate = MIX_RATE
	wav_bt.data = bt_b
	_sfx_cache["leviathan_bite_crunch"] = wav_bt

	# 4) 第三阶段：巨鱼扎回暗影沼泽激起深蓝水波与余波消散 (0.85s)
	var sm_n: int = int(MIX_RATE * 0.85)
	var sm_b := PackedByteArray()
	sm_b.resize(sm_n * 2)
	var ph_sm: float = 0.0
	var lp_sm: float = 0.0
	for i in range(sm_n):
		var t: float = float(i) * dt
		var u: float = t / 0.85
		ph_sm += TAU * lerpf(145.0, 36.0, pow(u, 0.52)) * dt
		var plunge_sub: float = sin(ph_sm) * exp(-t * 4.2) * 0.68
		var water_wash: float = _hash_noise(t, 54129.8) * sin(PI * pow(u, 0.45)) * exp(-t * 3.2) * 0.54
		lp_sm += lerpf(0.30, 0.08, u) * ((plunge_sub + water_wash) - lp_sm)
		sm_b.encode_s16(i * 2, int(clampf(lp_sm * 1.20, -1.0, 1.0) * 32760.0))
	var wav_sm := AudioStreamWAV.new()
	wav_sm.format = AudioStreamWAV.FORMAT_16_BITS
	wav_sm.mix_rate = MIX_RATE
	wav_sm.data = sm_b
	_sfx_cache["leviathan_submerge_wave"] = wav_sm
