shader_type canvas_item;

// 满腔高压青蓝能量流体 + 玻璃圆柱高光 + 内部高速涌动微粒着色器 (100% 充满整个炮管透明玻璃腔体!)
uniform float time_sec = 0.0;
uniform float charge_level : hint_range(0.0, 1.6) = 1.0;
uniform float flow_speed = 2.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.04 + vec2(7.1, -4.3);
		a *= 0.5;
	}
	return v;
}

// 腔体内高速向右涌动+上浮的细碎发光气泡/能量微尘层
float micro_particles(vec2 uv, float scale_x, float scale_y, float spd_x, float spd_y, float seed_off) {
	vec2 gv = vec2(uv.x * scale_x - time_sec * spd_x, uv.y * scale_y + time_sec * spd_y);
	vec2 id = floor(gv);
	vec2 f = fract(gv) - 0.5;
	float rnd = hash21(id + vec2(seed_off, seed_off * 1.7));
	if (rnd < 0.48) {
		return 0.0;
	}
	vec2 jitter = vec2(hash21(id + 3.1) - 0.5, hash21(id + 9.7) - 0.5) * 0.52;
	float d = length(f - jitter);
	float rad = mix(0.07, 0.20, fract(rnd * 13.7));
	float twk = 0.65 + 0.35 * sin(time_sec * 12.0 + rnd * 40.0);
	return smoothstep(rad, rad * 0.2, d) * twk;
}

void fragment() {
	vec2 uv = UV;

	// 1. 满腔高压青蓝液体基底 (从底部 1.0 一直 100% 充满至顶部 0.0，无顶部空腔!)
	float t_flow = time_sec * flow_speed;
	vec2 warp = vec2(
		fbm(vec2(uv.x * 4.2 - t_flow * 0.65, uv.y * 3.0 + sin(time_sec * 1.8) * 0.25)),
		fbm(vec2(uv.x * 3.8 - t_flow * 0.50 + 5.2, uv.y * 3.4 - time_sec * 0.55))
	);

	// 2. 双层翻涌流体焦散波纹 (Caustic Plasma Waves) —— 全腔高速向右推涌!
	float fluid_a = fbm(vec2(uv.x * 6.5 - t_flow * 1.25, uv.y * 4.2) + (warp - 0.5) * 1.35);
	float fluid_b = fbm(vec2(uv.x * 11.5 - t_flow * 1.95 + 3.7, uv.y * 6.5 - time_sec * 0.9) + (warp - 0.5) * 0.9);
	float caustic = pow(clamp(1.0 - abs(fluid_a - 0.52) * 3.2, 0.0, 1.0), 2.2);
	float foam_ridge = smoothstep(0.56, 0.84, fluid_b);

	// 横向流体涡旋流带 (呈现高压液体被疯狂抽吸涌入右侧炮口的动势!)
	float stream_wave = sin(uv.y * 13.0 + uv.x * 7.0 - t_flow * 3.8 + warp.x * 4.5) * 0.5 + 0.5;
	stream_wave = pow(stream_wave, 2.4);

	// 3. 饱满青蓝液体体积色泽 + 靠右侧炮口处高压增亮
	vec3 deep_teal  = vec3(0.01, 0.44, 0.72);
	vec3 rich_cyan  = vec3(0.05, 0.86, 1.00);
	vec3 bright_ice = vec3(0.76, 1.00, 1.05);

	float muzzle_surge = smoothstep(0.45, 1.0, uv.x) * (0.35 + 0.35 * charge_level);
	vec3 col = mix(deep_teal, rich_cyan, clamp(0.42 + fluid_a * 0.55 + stream_wave * 0.25, 0.0, 1.0));
	col = mix(col, bright_ice, clamp(caustic * 0.62 + foam_ridge * 0.36 + muzzle_surge * 0.42, 0.0, 1.0));

	// 4. 腔体内部两层视差发光气泡与等离子星尘微粒 (全高度 0..1 密集奔涌!)
	float p1 = micro_particles(uv, 16.0, 7.0, flow_speed * 2.1, 0.75, 1.3);
	float p2 = micro_particles(uv, 26.0, 11.0, flow_speed * 3.4, 1.15, 7.9);
	col += vec3(0.85, 1.25, 1.38) * (p1 * 0.75 + p2 * 0.55);

	// 5. 圆柱厚玻璃管壁物理光影：上下边缘微暗弧度 + 上部经典白色玻璃反光条 + 左右金箍边微光
	float cyl_shade = 0.82 + 0.18 * sin(uv.y * 3.1415926);
	col *= cyl_shade;
	float glass_spec = exp(-pow((uv.y - 0.16) / 0.065, 2.0)) * smoothstep(0.02, 0.10, uv.x) * smoothstep(0.98, 0.90, uv.x);
	col += vec3(0.78, 0.96, 1.0) * glass_spec * 0.44;
	// 底部微微反射金属托板冷蓝光
	float bot_rim = smoothstep(0.86, 1.0, uv.y) * 0.22;
	col += vec3(0.18, 0.82, 1.0) * bot_rim;

	// 按蓄能/发射阶段调节亮度 (上升期 0.55 -> 预热期 1.0 -> 齐射过载期 1.32 HDR 辉光!)
	col *= mix(0.55, 1.28, clamp(charge_level, 0.0, 1.35) / 1.35);

	// 极窄 1.5px 内边缘柔化，与原图深墨框严丝合缝
	float edge_a = smoothstep(0.0, 0.015, uv.x) * smoothstep(1.0, 0.985, uv.x)
		* smoothstep(0.0, 0.028, uv.y) * smoothstep(1.0, 0.972, uv.y);

	COLOR = vec4(col, 0.96 * edge_a);
}
