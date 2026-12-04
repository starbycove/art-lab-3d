// 低多边形水面：顶点波动 + 导数法线 + 菲涅尔
shader_type spatial;
render_mode cull_back;

uniform vec4 deep : source_color = vec4(0.05, 0.22, 0.35, 1.0);
uniform vec4 shallow : source_color = vec4(0.55, 0.75, 0.8, 1.0);
uniform float amp = 0.18;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(w.x * 0.55 + TIME * 1.1) * amp + cos(w.z * 0.47 + TIME * 0.83) * amp * 0.8
		+ sin((w.x + w.z) * 1.3 + TIME * 1.7) * amp * 0.3;
}

void fragment() {
	NORMAL = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep.rgb, shallow.rgb, f);
	ROUGHNESS = 0.12;
	SPECULAR = 0.7;
	ALPHA = mix(0.78, 0.95, f);
}
