// 全屏后处理描边：线性深度差 + 法线差
shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;
uniform vec4 line_color : source_color = vec4(0.13, 0.1, 0.2, 1.0);
uniform float thickness = 1.6;
uniform float depth_threshold = 0.08;
uniform float normal_threshold = 0.7;
uniform float fade_far = 90.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float lin_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

vec3 nrm(vec2 uv) {
	return texture(normal_tex, uv).xyz * 2.0 - 1.0;
}

void fragment() {
	vec2 px = thickness / VIEWPORT_SIZE;
	vec2 uv = SCREEN_UV;
	float dc = lin_depth(uv, INV_PROJECTION_MATRIX);
	float dsum = abs(lin_depth(uv + vec2(px.x, 0.0), INV_PROJECTION_MATRIX) - dc)
		+ abs(lin_depth(uv - vec2(px.x, 0.0), INV_PROJECTION_MATRIX) - dc)
		+ abs(lin_depth(uv + vec2(0.0, px.y), INV_PROJECTION_MATRIX) - dc)
		+ abs(lin_depth(uv - vec2(0.0, px.y), INV_PROJECTION_MATRIX) - dc);
	float de = step(depth_threshold * dc, dsum);
	vec3 nc = nrm(uv);
	float nsum = distance(nc, nrm(uv + vec2(px.x, 0.0))) + distance(nc, nrm(uv - vec2(px.x, 0.0)))
		+ distance(nc, nrm(uv + vec2(0.0, px.y))) + distance(nc, nrm(uv - vec2(0.0, px.y)));
	float ne = step(normal_threshold, nsum);
	float e = max(de, ne) * (1.0 - smoothstep(fade_far * 0.6, fade_far, min(dc, fade_far * 2.0)));
	ALBEDO = line_color.rgb;
	ALPHA = e * line_color.a;
}
