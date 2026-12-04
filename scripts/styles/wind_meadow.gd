extends Node3D
## 03 风吹草地

const Lab = preload("res://scripts/lab.gd")
const RADIUS := 36.0
const BLADES := 130000

var cam := {"target": Vector3(0, 1.6, 0), "dist": 9.0, "elev": 0.45, "yaw": 0.4}
var hero: Node3D
var obstacles: Array = []    # [Vector2 圆心, 半径]
var moving := false
var grass_mat: ShaderMaterial
const TRAIL := 48            # 踩倒草的记忆点数（与 grass.gdshader 的数组长度一致）
var trail: Array = []        # [Vector2 位置, 年龄]
var _trail_timer := 0.0
const TRAIL_LIFE := 7.0


func _ready() -> void:
	var env := Lab.sky_env(Color("3f86d6"), Color("cfe6f2"), Color("6a8a4a"))
	env.ambient_light_energy = 0.8
	env.fog_enabled = true
	env.fog_light_color = Color("c9dfe8")
	env.fog_density = 0.007
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.6
	env.ssao_enabled = true
	env.ssao_intensity = 1.5
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	Lab.world_env(self, env)
	var s := Lab.sun(self, Vector3(-28, 155, 0), Color("fff1d6"), 1.5)
	s.shadow_blur = 1.5

	var ground := PlaneMesh.new()
	ground.size = Vector2(400, 400)
	Lab.mi(self, ground, Lab.std_mat(Color("4d7428"), 1.0))

	# 远山：一圈压扁的大球，挡住地平线
	var hill_rng := RandomNumberGenerator.new()
	hill_rng.seed = 8
	for i in 22:
		var a := TAU * i / 22.0 + hill_rng.randf() * 0.2
		var d := hill_rng.randf_range(110, 150)
		var r := hill_rng.randf_range(30, 55)
		var hc := Color("5f8a45").lerp(Color("4a6e52"), hill_rng.randf())
		Lab.mi(self, Lab.sphere(1.0, 32, 16), Lab.std_mat(hc, 1.0), Vector3(cos(a) * d, -r * 0.1, sin(a) * d),
				Vector3.ZERO, Vector3(r, r * hill_rng.randf_range(0.25, 0.45), r))
	_grass()
	_flowers()
	_tree(Vector3(-3.0, 0, -2.0))
	obstacles.append([Vector2(-3.0, -2.0), 0.75])
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 7:
		var a := rng.randf() * TAU
		var d := rng.randf_range(4, 18)
		var sc := rng.randf_range(0.4, 1.1)
		Lab.mi(self, Lab.sphere(1.0, 20, 10), Lab.std_mat(Color("6f6c66"), 0.9),
				Vector3(cos(a) * d, 0.1, sin(a) * d), Vector3(0, a, 0.1), Vector3(sc * 1.4, sc * 0.7, sc))
		obstacles.append([Vector2(cos(a) * d, sin(a) * d), sc * 1.3 + 0.2])

	hero = preload("res://scripts/styles/valley_hero.gd").new()
	hero.footprints = false                 # 脚印会被草盖住，改成踩倒草
	hero.dust_color = Color("e4e8a8")       # 扬起的是花粉草屑
	hero.position = Vector3(3.5, 0, 5.0)
	hero.rotation.y = 0.4 + PI
	add_child(hero)
	cam.target = hero.position + Vector3(0, 1.0, 0)


func follow_target() -> Vector3:
	return hero.global_position + Vector3(0, 1.0, 0)


func is_busy() -> bool:
	return moving


func _ground(_x: float, _z: float) -> float:
	return 0.0


func _can_stand(np: Vector2, _h: float) -> bool:
	return np.length() < RADIUS - 2.0


func _process(delta: float) -> void:
	moving = hero.drive(delta, _ground, _can_stand, obstacles)
	var p := Vector2(hero.position.x, hero.position.z)
	# 每走一小段记一个点；草在这些点附近被压倒，随时间慢慢立回来
	_trail_timer -= delta
	if moving and _trail_timer <= 0.0:
		_trail_timer = 0.12
		trail.append([p, 0.0])
		if trail.size() > TRAIL - 1:
			trail.pop_front()
	var arr := PackedVector4Array()
	arr.resize(TRAIL)
	arr[0] = Vector4(p.x, 0.0, p.y, 1.0)     # 0 号 = 旅人当前位置，推开力最强
	for i in trail.size():
		trail[i][1] += delta
		var k := clampf(1.0 - trail[i][1] / TRAIL_LIFE, 0.0, 1.0)
		arr[i + 1] = Vector4(trail[i][0].x, 0.0, trail[i][0].y, k * k * 0.8)
	grass_mat.set_shader_parameter("trail", arr)


func _blade_mesh() -> ArrayMesh:
	var ys := [0.0, 0.35, 0.68, 1.0]
	var ws := [0.055, 0.045, 0.028, 0.0]
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in 3:
		var y: float = ys[i]
		var bend := y * y * 0.18
		verts.push_back(Vector3(-ws[i], y, bend))
		verts.push_back(Vector3(ws[i], y, bend))
		uvs.push_back(Vector2(0, y))
		uvs.push_back(Vector2(1, y))
	verts.push_back(Vector3(0, 1.0, 0.18))
	uvs.push_back(Vector2(0.5, 1.0))
	for i in 2:
		var b := i * 2
		idx.append_array([b, b + 2, b + 1, b + 1, b + 2, b + 3])
	idx.append_array([4, 6, 5])
	var normals := PackedVector3Array()
	for v in verts:
		normals.push_back(Vector3(0, 0, -1))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _grass() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _blade_mesh()
	mm.instance_count = BLADES
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in BLADES:
		var r := sqrt(rng.randf()) * RADIUS
		var a := rng.randf() * TAU
		var pos := Vector3(cos(a) * r, 0, sin(a) * r)
		var h := rng.randf_range(0.45, 0.95) * (1.0 - 0.3 * smoothstep(RADIUS * 0.7, RADIUS, r))
		var w := rng.randf_range(0.8, 1.4)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w, h, w))
		mm.set_instance_transform(i, Transform3D(basis, pos))
		mm.set_instance_custom_data(i, Color(rng.randf() * rng.randf(), 0, 0, 0))
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	grass_mat = Lab.shader_mat("res://shaders/grass.gdshader")
	inst.material_override = grass_mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)


func _flowers() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Lab.sphere(0.045, 8, 4)
	mm.instance_count = 900
	var cols := [Color("fff8f0"), Color("ffd84a"), Color("f59ac0"), Color("b9a4ff")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in mm.instance_count:
		var r := sqrt(rng.randf()) * RADIUS * 0.9
		var a := rng.randf() * TAU
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(cos(a) * r, rng.randf_range(0.4, 0.7), sin(a) * r)))
		mm.set_instance_color(i, cols[rng.randi() % cols.size()])
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.6
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = m
	add_child(inst)


func _tree(p: Vector3) -> void:
	var bark := Lab.std_mat(Color("5b4433"), 1.0)
	Lab.mi(self, Lab.cyl(0.28, 0.5, 5.0, 14), bark, p + Vector3(0, 2.5, 0))
	Lab.mi(self, Lab.cyl(0.12, 0.22, 2.4, 10), bark, p + Vector3(0.9, 4.6, 0.2), Vector3(0, 0, -0.7))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 14:
		var c := Color("3d6b2a").lerp(Color("7ea443"), rng.randf())
		var r := rng.randf_range(1.0, 1.9)
		var off := Vector3(rng.randf_range(-2.6, 2.6), rng.randf_range(5.0, 7.4), rng.randf_range(-2.2, 2.2))
		Lab.mi(self, Lab.sphere(r, 20, 10), Lab.std_mat(c, 0.95), p + off)
