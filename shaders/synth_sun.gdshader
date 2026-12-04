// 合成波落日：渐变圆盘 + 下半部横向切缝
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 top : source_color = vec4(1.0, 0.85, 0.3, 1.0);
uniform vec4 bottom : source_color = vec4(1.0, 0.12, 0.55, 1.0);
uniform float energy = 0.95;

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float disc = 1.0 - smoothstep(0.97, 1.0, r);
	float y = 1.0 - UV.y;   // 0 底 1 顶
	float t = clamp(y, 0.0, 1.0);
	// 越往下切缝越宽，缝向下滚动
	float stripes = 1.0;
	if (y < 0.55) {
		float k = fract(y * 14.0 + TIME * 0.25);
		float w = mix(0.55, 0.06, y / 0.55);
		stripes = step(w, k);
	}
	ALBEDO = mix(bottom.rgb, top.rgb, t) * energy;
	ALPHA = disc * stripes;
}
