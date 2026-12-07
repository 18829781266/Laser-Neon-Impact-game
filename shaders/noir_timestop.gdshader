shader_type canvas_item;
// 大招全场时停：瞬间抽色黑白高反差滤镜 + 轻微暗角

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float strength : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 src = texture(screen_texture, SCREEN_UV);
	float lum = dot(src.rgb, vec3(0.299, 0.587, 0.114));
	// 增强黑白对比度，营造硬派动漫时停张力
	float bw = clamp((lum - 0.42) * 1.65 + 0.38, 0.0, 1.0);
	vec2 uv_centered = SCREEN_UV - vec2(0.5);
	float vig = 1.0 - dot(uv_centered, uv_centered) * 0.75;
	vec3 noir = vec3(bw * vig) * vec3(0.95, 0.92, 1.02);
	COLOR = vec4(mix(src.rgb, noir, strength), 1.0);
}
