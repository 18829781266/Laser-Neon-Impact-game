shader_type canvas_item;

// 角色动态呼吸与局部物理微动着色器 (双脚严格钉地 + 胸腔呼吸起伏 + 马尾/围巾风吹飘动 + 武器惯性微摆 + 赛博荧光脉动)
uniform int char_type = 0; // 0 = 星野 Hoshino, 1 = 雷恩 Ryan
uniform float phase_offset = 0.0;
uniform float focus_amount = 1.0;
uniform float select_impulse = 0.0;

void fragment() {
	vec2 uv = UV;
	float foot_v = 0.919;
	float body_h = clamp((foot_v - uv.y) / 0.86, 0.0, 1.0);
	// 脚踝以下 (uv.y >= 0.89) 权重严格为 0，确保战靴稳稳踩在钢铁甲板上绝不漂移
	float torso_w = smoothstep(0.04, 0.52, body_h);

	float spd = 2.25 + 0.40 * focus_amount;
	float t = TIME * spd + phase_offset;
	// 自然吸气饱满、呼气舒缓的复合呼吸波形
	float breath = sin(t) + 0.24 * sin(t * 2.0 - 0.65);

	vec2 sample_uv = uv;

	// 1. 躯干上下呼吸起伏 + 选中瞬间蓄力微弹 (向上微升对应采样 UV.y 正向偏移)
	float lift = (0.0056 * breath + 0.012 * select_impulse) * torso_w * mix(0.65, 1.0, focus_amount);
	sample_uv.y += lift;

	// 2. 吸气时胸廓与双肩自然微张
	float chest_band = exp(-pow((uv.y - 0.30) / 0.14, 2.0));
	sample_uv.x -= (uv.x - 0.50) * (0.0052 * breath + 0.008 * select_impulse) * chest_band;

	// 3. 重心自然轻微左右呼吸摆动 (Contrapposto Poise)
	float poise_sway = sin(t * 0.5) * 0.0036 * torso_w * mix(0.6, 1.0, focus_amount);
	sample_uv.x -= poise_sway;

	if (char_type == 0) {
		// === 星野专属局部动态：高马尾长发迎风轻拂 + 兔耳挂饰摆动 + 战术步枪延迟呼吸惯性 ===
		float hair_w = smoothstep(0.43, 0.10, uv.x) * smoothstep(0.46, 0.07, uv.y);
		float hair_wave = sin(TIME * 2.85 - (0.42 - uv.x) * 10.5 + uv.y * 6.5) + 0.38 * cos(TIME * 4.35 + uv.y * 11.0);
		sample_uv.x -= hair_wave * 0.0075 * hair_w;
		sample_uv.y -= hair_wave * 0.0046 * hair_w;

		// 腰间粉色小兔挂件钟摆微晃
		float charm_w = smoothstep(0.34, 0.22, uv.x) * exp(-pow((uv.y - 0.49) / 0.055, 2.0));
		sample_uv.x -= sin(TIME * 3.5 + 0.9) * 0.0072 * charm_w;

		// 脉冲步枪枪管滞后呼吸微沉微抬
		float gun_w = smoothstep(0.48, 0.90, uv.x) * exp(-pow((uv.y - 0.28) / 0.11, 2.0));
		sample_uv.y -= sin(t - 0.70) * 0.0055 * gun_w;
	} else {
		// === 雷恩专属局部动态：右侧深红战巾迎风翻飞 + 赤红刺发微动 + 肩扛巨剑厚重惯性 ===
		float scarf_w = smoothstep(0.65, 0.88, uv.x) * smoothstep(0.24, 0.34, uv.y) * smoothstep(0.62, 0.43, uv.y);
		float scarf_wave = sin(TIME * 3.25 - (uv.x - 0.65) * 12.5 - (uv.y - 0.28) * 7.5) + 0.36 * sin(TIME * 5.15 - uv.y * 13.0);
		sample_uv.x -= scarf_wave * 0.0095 * scarf_w;
		sample_uv.y -= scarf_wave * 0.0062 * scarf_w;

		// 头顶赤红发梢微风轻颤
		float r_hair = smoothstep(0.15, 0.02, uv.y) * exp(-pow((uv.x - 0.47) / 0.14, 2.0));
		sample_uv.x -= sin(TIME * 3.1 + uv.x * 13.0) * 0.0042 * r_hair;

		// 肩扛等离子巨剑沉稳滞后微摆
		float sword_w = smoothstep(0.55, 0.94, uv.x) * exp(-pow((uv.y - 0.20) / 0.085, 2.0));
		sample_uv.y -= sin(t - 0.75) * 0.0048 * sword_w;
	}

	sample_uv = clamp(sample_uv, vec2(0.001), vec2(0.999));
	vec4 tex = texture(TEXTURE, sample_uv);

	// 4. 护目镜/能量药剂/枪械剑刃霓虹发光部件呼吸流光
	float is_cyan = clamp((min(tex.g, tex.b) - tex.r) * 2.2, 0.0, 1.0);
	float is_pink = clamp((min(tex.r, tex.b * 1.15) - tex.g * 1.35) * 2.0, 0.0, 1.0);
	float neon_pulse = 0.5 + 0.5 * sin(TIME * 3.6 + phase_offset);

	vec3 col = tex.rgb * mix(0.86, 1.06, focus_amount);
	col += vec3(0.04, 0.28, 0.34) * is_cyan * (0.35 + 0.65 * neon_pulse) * mix(0.45, 1.0, focus_amount);
	col += vec3(0.34, 0.05, 0.22) * is_pink * (0.35 + 0.65 * neon_pulse) * mix(0.45, 1.0, focus_amount);

	// 5. 全息展台边缘霓虹轮廓逆光 + 靴底反光照明 (青蓝 / 绯红)
	vec2 px = TEXTURE_PIXEL_SIZE * 2.2;
	float a_l = texture(TEXTURE, clamp(sample_uv - vec2(px.x, 0.0), vec2(0.001), vec2(0.999))).a;
	float a_r = texture(TEXTURE, clamp(sample_uv + vec2(px.x, 0.0), vec2(0.001), vec2(0.999))).a;
	float a_u = texture(TEXTURE, clamp(sample_uv - vec2(0.0, px.y), vec2(0.001), vec2(0.999))).a;
	float rim_mask = clamp((1.0 - min(a_l, min(a_r, a_u))) * tex.a * 1.35, 0.0, 1.0);
	vec3 theme_rim = (char_type == 0) ? vec3(0.10, 0.92, 1.0) : vec3(1.0, 0.20, 0.56);
	col += theme_rim * rim_mask * (0.36 + 0.26 * neon_pulse) * mix(0.35, 1.0, focus_amount);

	float boot_glow = smoothstep(0.66, 0.94, uv.y) * tex.a;
	col += theme_rim * boot_glow * 0.24 * focus_amount;

	// 周期性装甲高光掠影
	float sheen_pos = mod(TIME * 0.36 + phase_offset * 0.2, 2.4) - 0.6;
	float sheen = exp(-pow((uv.x * 0.7 + uv.y * 0.5 - sheen_pos) / 0.075, 2.0)) * focus_amount;
	col += vec3(0.07, 0.12, 0.16) * sheen * tex.a;

	COLOR = vec4(col, tex.a);
}
