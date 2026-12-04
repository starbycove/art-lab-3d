// 霓虹网格地面：抗锯齿网格线自发光 + 光滑金属面给 SSR 反射
shader_type spatial;

uniform vec4 base : source_color = vec4(0.015, 0.01, 0.035, 1.0);
uniform vec4 line_a : source_color = vec4(0.15, 0.55, 1.0, 1.0);
uniform vec4 line_b : source_color = vec4(1.0, 0.2, 0.75, 1.0);
uniform float cell = 2.0;
uniform float energy = 3.5;

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = wp.xz / cell;
	vec2 g = abs(fract(p - 0.5) - 0.5) / fwidth(p);
	float l = 1.0 - min(min(g.x, g.y), 1.0);
	float r = length(wp.xz);
	float fade = exp(-r * 0.025);
	vec3 col = mix(line_a.rgb, line_b.rgb, smoothstep(5.0, 45.0, r));
	float pulse = 0.5 + 0.5 * sin(r * 0.35 - TIME * 2.0);
	ALBEDO = base.rgb;
	METALLIC = 0.5;
	ROUGHNESS = 0.2;
	SPECULAR = 0.25;
	EMISSION = col * l * energy * fade * (0.55 + 0.45 * pulse);
}
