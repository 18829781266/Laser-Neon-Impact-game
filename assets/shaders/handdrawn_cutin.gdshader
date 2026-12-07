shader_type canvas_item;

// 手绘漫画墨线双层描边 + 钢笔速写网点质感着色器 (用于左下角大招觉醒特写立绘)
uniform vec4 paper_outline_col : source_color = vec4(1.0, 0.99, 0.95, 1.0);
uniform vec4 ink_outline_col : source_color = vec4(0.06, 0.04, 0.11, 1.0);
uniform vec4 accent_rim_col : source_color = vec4(0.20, 0.78, 1.0, 1.0);
uniform float inner_outline_px = 5.2;
uniform float outer_ink_px = 8.6;

float get_luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 uv = UV;
	vec4 base = texture(TEXTURE, uv);

	// 手绘笔触微幅粗细起伏，模拟真实蘸水钢笔/马克笔不规则手绘边缘!
	float sketch_wobble = 1.0 + 0.18 * sin(uv.y * 46.0 + uv.x * 31.0) + 0.11 * cos(uv.y * 93.0 - uv.x * 57.0);
	float r_in = inner_outline_px * sketch_wobble;
	float r_out = outer_ink_px * sketch_wobble;

	float max_a_inner = base.a;
	float max_a_outer = base.a;

	// 12 方向圆周采样构建手绘白卡纸内描边 + 浓墨外描边双层剪影轮廓
	for (int i = 0; i < 12; i++) {
		float ang = float(i) * (6.2831853 / 12.0);
		vec2 dir = vec2(cos(ang), sin(ang));
		max_a_inner = max(max_a_inner, texture(TEXTURE, clamp(uv + dir * px * r_in, vec2(0.0), vec2(1.0))).a);
		max_a_outer = max(max_a_outer, texture(TEXTURE, clamp(uv + dir * px * r_out, vec2(0.0), vec2(1.0))).a);
	}

	if (base.a > 0.35) {
		// 内部手绘墨线强化 (Sobel 边缘梯度提炼原画线条，赋予强烈手绘钢笔线稿感!)
		float l_l = get_luma(texture(TEXTURE, uv + vec2(-px.x * 1.4, 0.0)).rgb);
		float l_r = get_luma(texture(TEXTURE, uv + vec2(px.x * 1.4, 0.0)).rgb);
		float l_u = get_luma(texture(TEXTURE, uv + vec2(0.0, -px.y * 1.4)).rgb);
		float l_d = get_luma(texture(TEXTURE, uv + vec2(0.0, px.y * 1.4)).rgb);
		float edge = clamp(sqrt((l_r - l_l) * (l_r - l_l) + (l_d - l_u) * (l_d - l_u)) * 2.5, 0.0, 1.0);

		// 轻微赛璐璐色阶收拢与暗部手绘斜排线纹理 (Cross-hatch Manga Grain)
		float luma = get_luma(base.rgb);
		vec3 cel_col = floor(base.rgb * 9.5 + 0.35) / 9.5;
		cel_col = mix(base.rgb, cel_col, 0.38);

		float hatch_line = sin((uv.x * 380.0 + uv.y * 380.0)) * 0.5 + 0.5;
		float shadow_hatch = smoothstep(0.38, 0.14, luma) * step(0.68, hatch_line) * 0.16;

		vec3 sketched = mix(cel_col, ink_outline_col.rgb, edge * 0.62 + shadow_hatch);
		// 暖白手绘纸感高光提亮
		sketched += vec3(0.04, 0.035, 0.02) * smoothstep(0.68, 0.95, luma);
		COLOR = vec4(sketched, base.a);
	} else if (max_a_inner > 0.38) {
		// 第一层手绘贴纸米白粗描边 (带细微纸张颗粒感)
		float grain = 0.96 + 0.04 * sin(uv.x * 520.0) * cos(uv.y * 520.0);
		COLOR = vec4(paper_outline_col.rgb * grain, smoothstep(0.32, 0.65, max_a_inner));
	} else if (max_a_outer > 0.32) {
		// 最外层浓墨手绘外轮廓 + 局部角色霓虹彩墨点缀
		float rim_mix = smoothstep(-0.2, 0.8, sin(uv.y * 14.0 - uv.x * 9.0)) * 0.35;
		vec3 out_rgb = mix(ink_outline_col.rgb, accent_rim_col.rgb, rim_mix);
		COLOR = vec4(out_rgb, smoothstep(0.28, 0.62, max_a_outer));
	} else {
		COLOR = vec4(0.0);
	}
}
