// 可淡出的平直着色（扬尘用）：每个实例单独的 fade
shader_type spatial;
render_mode cull_back, depth_draw_never, shadows_disabled;

uniform vec4 albedo : source_color = vec4(0.85, 0.72, 0.55, 1.0);
instance uniform float fade = 1.0;

void fragment() {
	NORMAL = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	ALBEDO = albedo.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = fade;
}
