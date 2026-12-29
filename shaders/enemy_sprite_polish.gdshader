shader_type canvas_item;
render_mode unshaded;

uniform vec4 accent : source_color = vec4(1.0, 0.25, 0.58, 1.0);
uniform float accent_strength = 0.4;
uniform float phase = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec4 state_tint = COLOR;
	float max_c = max(tex.r, max(tex.g, tex.b));
	float min_c = min(tex.r, min(tex.g, tex.b));
	float chroma = max_c - min_c;
	float luminance = dot(tex.rgb, vec3(0.2126, 0.7152, 0.0722));
	float energy_mask = smoothstep(0.09, 0.36, chroma) * smoothstep(0.17, 0.60, luminance);
	vec3 metal = (tex.rgb - vec3(0.13)) * 1.10 + vec3(0.145);
	metal = mix(vec3(luminance), metal, 1.12) * 1.08;
	vec3 energy = accent.rgb * (0.45 + luminance * 0.95);
	vec3 polished = mix(metal, energy, energy_mask * accent_strength);
	polished += accent.rgb * energy_mask * (0.07 + 0.025 * sin(TIME * 3.0 + phase));
	// 实体机甲的深色外轮廓只扩展少量源像素，不再以空心线框取代原机体。
	float px = TEXTURE_PIXEL_SIZE.x * 2.2;
	float py = TEXTURE_PIXEL_SIZE.y * 2.2;
	float around = max(
		max(texture(TEXTURE, UV + vec2(px, 0.0)).a, texture(TEXTURE, UV - vec2(px, 0.0)).a),
		max(texture(TEXTURE, UV + vec2(0.0, py)).a, texture(TEXTURE, UV - vec2(0.0, py)).a)
	);
	float outline = clamp(around - tex.a, 0.0, 1.0);
	polished = mix(polished, vec3(0.018, 0.029, 0.050), outline * 0.92);
	COLOR = vec4(polished * state_tint.rgb, max(tex.a, outline * 0.96) * state_tint.a);
}
