shader_type canvas_item;
render_mode blend_add;

// 高真实感超音速体积等离子激光着色器 (物理高斯光学衰减 + 马赫激波节 + 多倍频高速等离子湍流丝)
uniform float beam_intensity : hint_range(0.0, 2.0) = 1.0;
uniform float core_ratio : hint_range(0.05, 0.50) = 0.17;
uniform float sheath_ratio : hint_range(0.15, 0.80) = 0.42;
uniform float time_sec = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm_plasma(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * value_noise(p);
		p = p * 2.07 + vec2(13.7, -7.3);
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	// UV.x: 0.0 (炮口) -> 1.0 (远端), UV.y: 0.0 (上边缘) -> 1.0 (下边缘)
	float x = UV.x;
	float r = abs(UV.y - 0.5) * 2.0; // 0.0 为光束正中心轴线, 1.0 为光束最外缘

	// 1. 炮口高压喷射束腰 (Nozzle Pinch & Expansion)：刚出膛微微收束再舒展，极具真实流体压迫感
	float nozzle_pinch = mix(0.76, 1.0, smoothstep(0.0, 0.045, x));
	// 炮口前段周期性超音速马赫激波节 (Mach Shock Diamonds，前 28% 显著，向远端平滑衰减)
	float mach_wave = sin(x * 165.0 - time_sec * 38.0) * 0.5 + 0.5;
	float mach_env = exp(-x * 6.5);
	float shock_diamond = pow(mach_wave, 2.2) * mach_env;

	// 2. 多层超高速轴向等离子湍流纤维 (高速向右喷涌!)
	float flow_fast = fbm_plasma(vec2(x * 26.0 - time_sec * 32.0, UV.y * 9.5 + sin(time_sec * 8.0) * 0.4));
	float flow_fine = fbm_plasma(vec2(x * 68.0 - time_sec * 54.0, UV.y * 22.0));
	float plasma_tex = mix(flow_fast, flow_fine, 0.42);

	// 束流边界高频微幅热扰动 (让光束外缘呈现真实沸腾电离气浪，告别生硬直线!)
	float edge_ripple = (plasma_tex - 0.5) * 0.13 * smoothstep(0.05, 0.45, r);
	float r_eff = max(0.0, (r + edge_ripple) / max(0.25, nozzle_pinch + shock_diamond * 0.09));

	// 3. 物理光学三段连续径向能量分布：
	// (a) 炽白过曝等离子核心 (Gaussian Incandescent Core)
	float c_w = max(0.04, core_ratio * beam_intensity);
	float core = exp(-pow(r_eff / c_w, 2.35));

	// (b) 内部高压青白湍流等离子鞘层 (含高速流丝明暗纹理!)
	float s_w = max(0.08, sheath_ratio * beam_intensity);
	float sheath_base = exp(-pow(r_eff / s_w, 1.75));
	float filament_boost = 0.76 + 0.48 * plasma_tex + 0.35 * shock_diamond;
	float sheath = sheath_base * filament_boost;

	// (c) 外围大气瑞利电离辉光晕 (Lorentzian Soft Corona，严格在 r->1.0 处归零防硬切边)
	float window = smoothstep(1.0, 0.58, r);
	float corona = (1.0 / (1.0 + pow(r_eff / max(0.12, 0.46 * beam_intensity), 2.6))) * window;

	// 炮口起点柔和过渡 (避免方形硬切头)
	float muz_cap = smoothstep(0.0, 0.006, x);

	// 4. 真实光谱合成 (HDR > 1.0 配合 WorldEnvironment Glow 呈现刺眼真实光学眩光!)
	vec3 col_corona = vec3(0.02, 0.56, 0.98) * corona * 0.62;
	vec3 col_sheath = mix(vec3(0.06, 0.88, 1.0), vec3(0.58, 0.99, 1.0), sheath_base) * sheath * 1.15;
	vec3 col_core   = vec3(1.55, 1.62, 1.72) * core * (1.0 + 0.22 * shock_diamond);

	// 交界处细微高能等离子亮丝 (轴向拉丝质感)
	float streak_band = exp(-pow((r_eff - c_w * 1.15) / max(0.03, c_w * 0.55), 2.0));
	float hot_streaks = smoothstep(0.54, 0.86, flow_fine) * streak_band;
	vec3 col_streaks = vec3(0.85, 1.35, 1.55) * hot_streaks * 0.85;

	vec3 final_rgb = (col_corona + col_sheath + col_core + col_streaks) * muz_cap * beam_intensity;
	float alpha = clamp((corona * 0.55 + sheath + core) * muz_cap * window, 0.0, 1.0);

	COLOR = vec4(final_rgb, alpha);
}
