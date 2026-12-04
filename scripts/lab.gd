extends RefCounted
## 小工具：建网格、材质、环境。各风格脚本用 const Lab = preload("res://scripts/lab.gd")。


static func mi(parent: Node, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO,
		scl := Vector3.ONE) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.rotation = rot
	m.scale = scl
	parent.add_child(m)
	return m


static func shader_mat(path: String, params := {}) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load(path)
	for k in params:
		sm.set_shader_parameter(k, params[k])
	return sm


static func std_mat(c: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


static func emissive(c: Color, energy := 4.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.BLACK
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m


static func sphere(r: float, radial := 32, rings := 16) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = radial
	s.rings = rings
	return s


static func cyl(top: float, bottom: float, h: float, radial := 32) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = radial
	c.rings = 1
	return c


static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func sun(parent: Node, rot_deg: Vector3, col: Color, energy: float, shadows := true) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.rotation_degrees = rot_deg
	l.light_color = col
	l.light_energy = energy
	l.shadow_enabled = shadows
	l.directional_shadow_max_distance = 120.0
	parent.add_child(l)
	return l


static func world_env(parent: Node, env: Environment) -> WorldEnvironment:
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	return we


static func sky_env(top: Color, horizon: Color, ground: Color, sun_scale := 1.0) -> Environment:
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = top
	sm.sky_horizon_color = horizon
	sm.ground_horizon_color = horizon
	sm.ground_bottom_color = ground
	sm.sun_angle_max = 30.0
	sm.sun_curve = 0.1
	sm.energy_multiplier = 1.0
	var sky := Sky.new()
	sky.sky_material = sm
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	return env
