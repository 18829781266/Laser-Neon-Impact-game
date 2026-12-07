shader_type canvas_item;
render_mode blend_add;

// 真实超音速热熔火箭尾焰着色器 (喷口白炽核 + 周期性马赫激波菱形节 + 翻滚熔橙湍流火焰)
uniform float time_sec = 0.0;
uniform float thrust : hint_range(0.0, 1.5) = 1.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.08 + vec2(9.3, -5.7);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	// UV.x: 1.0 为火箭喷口 (右端), 0.0 为尾焰尖端 (左端)
	float dist_from_nozzle = clamp(1.0 - UV.x, 0.0, 1.0);
	float r = abs(UV.y - 0.5) * 2.0;

	// 1. 尾焰随距离自然收尖 + 高速向后喷射的 FBM 湍流扰动
	float turb = fbm(vec2(dist_from_nozzle * 7.5 - time_sec * 34.0, UV.y * 5.2 + sin(time_sec * 16.0) * 0.25));
	float fine = fbm(vec2(dist_from_nozzle * 18.0 - time_sec * 52.0, UV.y * 12.0));

	float taper = mix(0.68, 0.05, pow(dist_from_nozzle, 0.85)) * clamp(thrust, 0.35, 1.35);
	float edge_wobble = (turb - 0.5) * 0.28 * smoothstep(0.04, 0.65, dist_from_nozzle);
	float r_eff = max(0.0, r + edge_wobble) / max(0.06, taper);

	// 2. 真实火箭喷管内的周期性马赫激波菱形节 (Mach Shock Diamonds)
	float mach = pow(max(0.0, sin(dist_from_nozzle * 28.0 - time_sec * 26.0)), 3.0) * exp(-dist_from_nozzle * 3.8);
	float mach_core = exp(-pow(r_eff / 0.42, 2.0)) * mach;

	// 3. 三层真实热力学黑体辐射色阶：白炽核心 -> 炽亮金黄 -> 熔岩橙红尾焰
	float axial_fade = smoothstep(1.0, 0.08, dist_from_nozzle) * smoothstep(0.0, 0.035, dist_from_nozzle);
	float core_w = mix(0.46, 0.16, dist_from_nozzle);
	float core = exp(-pow(r_eff / core_w, 2.2)) * smoothstep(0.75, 0.0, dist_from_nozzle);
	float flame = exp(-pow(r_eff / 0.88, 1.65)) * (0.72 + 0.55 * mix(turb, fine, 0.4));
	float outer_glow = exp(-pow(r_eff / 1.45, 1.5)) * smoothstep(1.0, 0.15, dist_from_nozzle);

	vec3 col_red    = vec3(1.15, 0.22, 0.03) * outer_glow * 0.72;
	vec3 col_orange = vec3(1.38, 0.58, 0.08) * flame * 1.05;
	vec3 col_white  = vec3(1.75, 1.62, 1.28) * (core * 1.15 + mach_core * 0.95);

	float window = smoothstep(1.0, 0.62, r);
	vec3 final_rgb = (col_red + col_orange + col_white) * axial_fade * window * thrust;
	float alpha = clamp((outer_glow * 0.55 + flame + core) * axial_fade * window, 0.0, 1.0);

	COLOR = vec4(final_rgb, alpha);
}
