shader_type canvas_item;
render_mode blend_add;

// 电弧过载 [E] 全屏水平直线高能等离子电弧激光着色器
// 还原参考图：炽白金高热细核 + 电光青湍流等离子鞘层 + 霓虹紫品红能量波纹 + 无硬边大气辉光晕
uniform float beam_intensity : hint_range(0.0, 2.5) = 1.15; // 光束整体 HDR 亮度倍率
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0; // 生命周期衰减透明度 (1.0 -> 0.0)
uniform float time_sec = 0.0; // 驱动等离子湍流与品红波纹高速轴向流动的时间戳

// 2D 伪随机哈希，供片元噪声湍流采样使用
float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// 双线性平滑 Value Noise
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

// 4 层分形布朗运动 (FBM)，生成光束鞘层高速电离湍流纹理
float fbm_plasma(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * value_noise(p);
		p = p * 2.09 + vec2(11.3, -8.7);
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	// UV.x: 0.0 (枪口起点) -> 1.0 (全屏远端), UV.y: 0.0..1.0 (0.5 为严格水平轴线)
	float x = UV.x;
	float signed_y = (UV.y - 0.5) * 2.0;
	float r = abs(signed_y);

	// 1. 高速轴向等离子湍流与周期激波脉动 (绝不弯曲中心轴线，严格保持水平直线!)
	float flow_main = fbm_plasma(vec2(x * 34.0 - time_sec * 42.0, UV.y * 10.0));
	float flow_fine = fbm_plasma(vec2(x * 86.0 - time_sec * 68.0, UV.y * 24.0));
	float turb = mix(flow_main, flow_fine, 0.46);

	float pulse_node = pow(0.5 + 0.5 * sin(x * 46.0 - time_sec * 34.0), 2.0);
	float muz_boost = 1.0 + 0.32 * exp(-x * 8.5);

	// 鞘层外缘微幅电离沸腾扰动 (中心核心保持笔直锋利!)
	float edge_jit = (turb - 0.5) * 0.11 * smoothstep(0.06, 0.42, r);
	float r_eff = max(0.0, r + edge_jit);

	// 2. 四层径向光学能量分布 (总画布高度 ~96px -> core ~11px, gold_rim ~17px, cyan_sheath ~30px, corona ~88px)
	float w_scale = mix(0.45, 1.0, fade_alpha) * muz_boost;
	float core = exp(-pow(r / max(0.032, 0.095 * w_scale), 2.6));
	float gold_rim = exp(-pow(r_eff / max(0.055, 0.155 * w_scale), 2.1));
	float cyan_sheath = exp(-pow(r_eff / max(0.095, 0.285 * w_scale), 1.72)) * (0.78 + 0.46 * turb + 0.22 * pulse_node);

	// 外层柔和青蓝+霓虹紫电离光晕 (在 r -> 1.0 处严格平滑归零，杜绝任何矩形硬边)
	float outer_win = smoothstep(1.0, 0.48, r);
	float corona = (1.0 / (1.0 + pow(r_eff / max(0.14, 0.38 * w_scale), 2.45))) * outer_win;

	// 鞘层内侧电光亮丝与品红弧形激波涟漪 (复刻参考图2右侧紫色等离子波纹与青色电丝)
	float mag_wave = pow(0.5 + 0.5 * sin(x * 62.0 - r * 5.5 - time_sec * 44.0), 3.2);
	float mag_band = exp(-pow((r_eff - 0.26 * w_scale) / 0.16, 2.0)) * outer_win;

	// 左端 muz_cap 收紧至 0.0014（约 2px 过渡）确保激光炽白主核紧咬枪口端面、不留暗隙；右端 0.965~1.0 平滑收束
	float muz_cap = smoothstep(0.0, 0.0014, x) * smoothstep(1.0, 0.965, x);

	// 3. HDR 霓虹色彩合成
	vec3 col_corona = mix(vec3(0.02, 0.54, 1.0), vec3(0.68, 0.10, 0.98), 0.34 + 0.36 * sin(x * 19.0 - time_sec * 22.0)) * corona * 0.68;
	vec3 col_mag_ripples = vec3(1.15, 0.18, 1.05) * mag_wave * mag_band * 0.72;
	vec3 col_cyan = mix(vec3(0.04, 0.84, 1.05), vec3(0.46, 0.98, 1.15), cyan_sheath) * cyan_sheath * 1.24;
	vec3 col_gold = vec3(1.42, 1.26, 0.72) * max(0.0, gold_rim - core * 0.55) * (0.65 + 0.45 * pulse_node);
	vec3 col_core = vec3(1.78, 1.84, 1.94) * core * (1.05 + 0.18 * pulse_node);

	vec3 final_rgb = (col_corona + col_mag_ripples + col_cyan + col_gold + col_core) * muz_cap * beam_intensity * fade_alpha;
	float alpha = clamp((corona * 0.62 + cyan_sheath + gold_rim + core) * muz_cap * outer_win * fade_alpha, 0.0, 1.0);

	COLOR = vec4(final_rgb, alpha);
}
