// 卡通光照：亮/暗两段色阶，暗部偏冷色；边缘光与硬高光点
shader_type spatial;

uniform vec4 albedo : source_color = vec4(1.0);
uniform vec4 shade_tint : source_color = vec4(0.42, 0.45, 0.72, 1.0);
uniform float softness = 0.05;
uniform float rim_strength = 0.35;
uniform float spec_strength = 0.0;

void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(0.0, softness, ndl) * smoothstep(0.3, 0.7, ATTENUATION);
	vec3 tone = mix(shade_tint.rgb, vec3(1.0), lit);
	DIFFUSE_LIGHT += tone * LIGHT_COLOR / PI;

	float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = smoothstep(0.6, 0.64, fres) * lit;
	vec3 H = normalize(LIGHT + VIEW);
	float spec = smoothstep(0.955, 0.965, dot(NORMAL, H)) * lit;
	SPECULAR_LIGHT += (rim * rim_strength + spec * spec_strength) * LIGHT_COLOR / PI;
}
