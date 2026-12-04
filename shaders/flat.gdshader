// 平直着色：用屏幕导数重建每个三角面的法线，任何网格都变成低多边形质感
shader_type spatial;

uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness = 0.9;
uniform bool use_vertex_color = false;

void fragment() {
	NORMAL = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	ALBEDO = use_vertex_color ? COLOR.rgb * albedo.rgb : albedo.rgb;
	ROUGHNESS = roughness;
}
