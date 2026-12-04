extends Node3D
## 02 低多边形 · 黄昏山谷

const Lab = preload("res://scripts/lab.gd")
const FLAT := "res://shaders/flat.gdshader"
const SIZE := 150.0
const N := 110

var cam := {"target": Vector3(0, 1.5, 0), "dist": 16.0, "elev": 0.32, "yaw": 2.6}
var noise := FastNoiseLite.new()
var hero: Node3D
var trees: Array = []      # [Vector2 位置, 碰撞半径]
var moving := false


func height(x: float, z: float) -> float:
	var r := Vector2(x, z * 0.65).length()
	var n := noise.get_noise_2d(x, z) * 0.5 + 0.5
	var bowl := pow(clamp(r / 40.0, 0.0, 1.4), 2.2) * 16.0
	return n * 4.5 + bowl - 2.4


func _ready() -> void:
	noise.seed = 21
	noise.frequency = 0.035
	noise.fractal_octaves = 4

	var env := Lab.sky_env(Color("2b2f6b"), Color("ff9a5a"), Color("3b2a4a"))
	var sky_mat: ProceduralSkyMaterial = env.sky.sky_material
	sky_mat.sun_angle_max = 12.0
	sky_mat.sky_curve = 0.12
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("6c74b8")
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = Color("e0826a")
	env.fog_density = 0.0035
	env.fog_sun_scatter = 0.25
	env.fog_aerial_perspective = 0.2
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.2
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.08
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.1
	Lab.world_env(self, env)
	Lab.sun(self, Vector3(-9, -150, 0), Color("ffc48a"), 1.3)

	_terrain()
	var water := PlaneMesh.new()
	water.size = Vector2(SIZE, SIZE)
	water.subdivide_width = 70
	water.subdivide_depth = 70
	Lab.mi(self, water, Lab.shader_mat("res://shaders/flat_water.gdshader",
			{"deep": Color("1e4a7a"), "shallow": Color("ffc59a")}), Vector3(0, -0.2, 0))

	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var placed := 0
	var tries := 0
	while placed < 140 and tries < 4000:
		tries += 1
		var x := rng.randf_range(-40, 40)
		var z := rng.randf_range(-40, 40)
		var h := height(x, z)
		if h < 0.6 or h > 7.0:
			continue
		var ts := rng.randf_range(0.7, 1.5)
		_tree(Vector3(x, h - 0.1, z), ts, rng)
		trees.append([Vector2(x, z), 0.35 * ts + 0.25])
		placed += 1
	for i in 40:
		var x := rng.randf_range(-35, 35)
		var z := rng.randf_range(-35, 35)
		var s := rng.randf_range(0.4, 1.6)
		Lab.mi(self, Lab.sphere(1.0, 6, 3), Lab.shader_mat(FLAT, {"albedo": Color("a59a8c")}),
				Vector3(x, height(x, z), z), Vector3(rng.randf(), rng.randf() * TAU, 0), Vector3(s * 1.3, s * 0.8, s))


	hero = preload("res://scripts/styles/valley_hero.gd").new()
	add_child(hero)
	var start := _find_start()
	hero.position = Vector3(start.x, height(start.x, start.y), start.y)
	hero.rotation.y = 2.6 + PI   # 背对初始镜头，朝落日方向
	cam.target = hero.position + Vector3(0, 1.0, 0)


## 湖边附近一块平缓、没有树的草地
func _find_start() -> Vector2:
	var best := Vector2.ZERO
	var best_score := -INF
	for iz in range(-20, 21, 2):
		for ix in range(-20, 21, 2):
			var p := Vector2(ix, iz)
			var h := height(p.x, p.y)
			if h < 0.5 or h > 2.5 or _blocked(p):
				continue
			var score := -absf(h - 0.9) * 3.0 - p.length() * 0.05
			if score > best_score:
				best_score = score
				best = p
	return best


func _blocked(p: Vector2) -> bool:
	for t in trees:
		if p.distance_to(t[0]) < t[1]:
			return true
	return false


func follow_target() -> Vector3:
	return hero.global_position + Vector3(0, 1.0, 0)


func is_busy() -> bool:
	return moving


func _process(delta: float) -> void:
	var input := Vector2(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	if "--walk" in OS.get_cmdline_user_args() or "--run" in OS.get_cmdline_user_args():
		input = Vector2(0.4, -1.0)
	var dir := Vector3.ZERO
	var cam3d := get_viewport().get_camera_3d()
	if input.length() > 0.0 and cam3d:
		var fwd := -cam3d.global_basis.z
		fwd.y = 0
		fwd = fwd.normalized()
		var right := Vector3(-fwd.z, 0, fwd.x)
		dir = (right * input.x - fwd * input.y).normalized()
	moving = dir != Vector3.ZERO
	var speed := 7.0 if Input.is_key_pressed(KEY_SHIFT) or "--run" in OS.get_cmdline_user_args() else 3.2
	if moving:
		var p := Vector2(hero.position.x, hero.position.z)
		var np := p + Vector2(dir.x, dir.z) * speed * delta
		# 绕开树干：推出碰撞圆
		for t in trees:
			var d: Vector2 = np - t[0]
			if d.length() < t[1]:
				np = t[0] + d.normalized() * t[1]
		var nh := height(np.x, np.y)
		# 不下水、不爬陡坡、不出山谷
		var slope := (nh - height(p.x, p.y)) / maxf(p.distance_to(np), 0.001)
		if nh > 0.05 and slope < 1.6 and np.length() < 55.0:
			hero.position = Vector3(np.x, nh, np.y)
	else:
		hero.position.y = height(hero.position.x, hero.position.z)
	hero.animate(dir, speed, delta)


func _tree(p: Vector3, s: float, rng: RandomNumberGenerator) -> void:
	var trunk := Lab.shader_mat(FLAT, {"albedo": Color("5a3a2e")})
	var leaf_c := Color("3f8a55").lerp(Color("e0b04a"), rng.randf() * 0.6)
	var leaf := Lab.shader_mat(FLAT, {"albedo": leaf_c})
	Lab.mi(self, Lab.cyl(0.08 * s, 0.14 * s, 0.8 * s, 5), trunk, p + Vector3(0, 0.4 * s, 0))
	Lab.mi(self, Lab.cyl(0.0, 0.75 * s, 1.5 * s, 6), leaf, p + Vector3(0, 1.4 * s, 0), Vector3(0, rng.randf() * TAU, 0))
	Lab.mi(self, Lab.cyl(0.0, 0.55 * s, 1.1 * s, 6), leaf, p + Vector3(0, 2.1 * s, 0), Vector3(0, rng.randf() * TAU, 0))


func _terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var step := SIZE / N
	var o := -SIZE * 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for iz in N:
		for ix in N:
			var x0 := o + ix * step
			var z0 := o + iz * step
			var a := Vector3(x0, 0, z0)
			var b := Vector3(x0 + step, 0, z0)
			var c := Vector3(x0, 0, z0 + step)
			var d := Vector3(x0 + step, 0, z0 + step)
			a.y = height(a.x, a.z)
			b.y = height(b.x, b.z)
			c.y = height(c.x, c.z)
			d.y = height(d.x, d.z)
			var tris := [[a, b, c], [b, d, c]] if (ix + iz) % 2 == 0 else [[a, d, c], [a, b, d]]
			for t in tris:
				var col := _tri_color(t, rng)
				for v in t:
					st.set_color(col)
					st.add_vertex(v)
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var inst := MeshInstance3D.new()
	inst.mesh = st.commit()
	inst.material_override = m
	add_child(inst)


func _tri_color(t: Array, rng: RandomNumberGenerator) -> Color:
	var h: float = (t[0].y + t[1].y + t[2].y) / 3.0
	var n: Vector3 = (t[1] - t[0]).cross(t[2] - t[0]).normalized()
	var slope := 1.0 - absf(n.y)
	var c: Color
	if h < 0.25:
		c = Color("e6c79a")
	elif h < 5.5:
		c = Color("6fae55").lerp(Color("d2bd5c"), clamp((h - 0.25) / 5.0, 0.0, 1.0))
	elif h < 10.0:
		c = Color("8d7a86")
	else:
		c = Color("f2ece8")
	if slope > 0.45 and h >= 0.25:
		c = c.lerp(Color("6e5e66"), 0.7)
	var j := rng.randf_range(-0.04, 0.04)
	return Color(c.r + j, c.g + j, c.b + j)
