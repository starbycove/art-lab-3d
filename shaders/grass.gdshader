// 风吹草：阵风波在世界空间推进，草尖受力按高度平方
shader_type spatial;
render_mode cull_disabled;

uniform vec4 base_color : source_color = vec4(0.06, 0.2, 0.05, 1.0);
uniform vec4 tip_color : source_color = vec4(0.5, 0.74, 0.22, 1.0);
uniform vec4 dry_color : source_color = vec4(0.85, 0.75, 0.38, 1.0);
uniform vec4 gust_color : source_color = vec4(0.85, 0.95, 0.55, 1.0);
uniform float wind_strength = 0.45;
uniform vec2 wind_dir = vec2(1.0, 0.35);

// 踩踏：xyz 位置，w 强度（0 号是旅人当前位置）
uniform vec4 trail[48];
uniform float trample_radius = 0.75;

varying float vh;
varying float vflat;
varying float vvar;
varying float vgust;

void vertex() {
	vh = UV.y;
	vvar = INSTANCE_CUSTOM.r;
	vec3 root = MODEL_MATRIX[3].xyz;
	vec2 d = normalize(wind_dir);
	float phase = dot(root.xz, d);
	float g = sin(phase * 0.28 - TIME * 1.5 + sin(dot(root.xz, vec2(-d.y, d.x)) * 0.15) * 1.5) * 0.5 + 0.5;
	g = g * g * g;
	vgust = g;
	float flutter = sin(TIME * 3.3 + root.x * 1.7 + root.z * 1.3) * 0.07;
	float bend = (g * wind_strength + flutter + 0.1) * vh * vh;
	vec3 off = vec3(d.x * bend, -bend * bend * 0.6, d.y * bend);

	// 被踩：朝远离踩点的方向倒下，越近倒得越平
	vec2 push = vec2(0.0);
	float flat_k = 0.0;
	for (int i = 0; i < 48; i++) {
		vec4 t = trail[i];
		if (t.w <= 0.001) continue;
		vec2 dd = root.xz - t.xz;
		float dist = length(dd);
		float r = trample_radius * (i == 0 ? 1.25 : 1.0);
		if (dist < r) {
			float k = smoothstep(r, r * 0.25, dist) * t.w;
			push += dd / max(dist, 0.001) * k;
			flat_k = max(flat_k, k);
		}
	}
	float pl = length(push);
	if (pl > 1.0) push /= pl;
	vflat = flat_k;
	off = mix(off, vec3(0.0), flat_k * 0.8);
	off += vec3(push.x, 0.0, push.y) * vh * 0.75;
	off.y -= flat_k * vh * 0.8;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * off;
	NORMAL = normalize(transpose(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0));
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 c = mix(base_color.rgb, tip_color.rgb, smoothstep(0.0, 1.0, vh));
	c = mix(c, dry_color.rgb, vvar * vh * 0.7);
	c = mix(c, gust_color.rgb, vgust * vh * vh * (0.45 * (1.0 - vflat)));
	c = mix(c, c * vec3(0.8, 0.85, 0.6), vflat * 0.6);   // 倒伏的草稍暗、偏黄
	ALBEDO = c;
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	BACKLIGHT = vec3(0.35, 0.5, 0.12) * vh;
	AO = mix(0.35, 1.0, vh);
	AO_LIGHT_AFFECT = 0.6;
}
