extends Node3D
## 04 霓虹 · 合成波

const Lab = preload("res://scripts/lab.gd")

var cam := {"target": Vector3(0, 3.0, 0), "dist": 15.0, "elev": 0.18, "yaw": 0.0}
var _t := 0.0
var _ring: Node3D
var _ring2: Node3D
var _cubes: Array = []
var _sun: MeshInstance3D


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("07041a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("2a1550")
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 1.0
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.set_glow_level(3, 1.0)
	env.set_glow_level(5, 1.0)
	env.ssr_enabled = true
	env.ssr_max_steps = 96
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.025
	env.volumetric_fog_albedo = Color("6a4aa8")
	env.volumetric_fog_emission = Color("0d0620")
	env.volumetric_fog_length = 90.0
	Lab.world_env(self, env)
	Lab.sun(self, Vector3(-30, 30, 0), Color("6b5cff"), 0.25, false)

	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(300, 300)
	Lab.mi(self, floor_mesh, Lab.shader_mat("res://shaders/neon_floor.gdshader"))

	# 落日：一张始终面向相机、放在远处的四边形
	var q := QuadMesh.new()
	q.size = Vector2(46, 46)
	var sm := Lab.shader_mat("res://shaders/synth_sun.gdshader")
	sm.render_priority = -1
	_sun = Lab.mi(self, q, sm)
	_sun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 主体：两个交错旋转的霓虹圆环 + 中间铬球
	_ring = Node3D.new()
	_ring.position = Vector3(0, 4.2, 0)
	add_child(_ring)
	var torus := TorusMesh.new()
	torus.inner_radius = 2.9
	torus.outer_radius = 3.15
	torus.rings = 96
	Lab.mi(_ring, torus, Lab.emissive(Color("ff2fb4"), 6.0), Vector3.ZERO, Vector3(PI / 2, 0, 0))
	_ring2 = Node3D.new()
	_ring2.position = _ring.position
	add_child(_ring2)
	var torus2 := TorusMesh.new()
	torus2.inner_radius = 2.2
	torus2.outer_radius = 2.36
	torus2.rings = 96
	Lab.mi(_ring2, torus2, Lab.emissive(Color("2fd6ff"), 6.0), Vector3.ZERO, Vector3(PI / 2, 0, 0))
	Lab.mi(self, Lab.sphere(1.3, 48, 24), Lab.std_mat(Color(0.9, 0.9, 1.0), 0.05, 1.0), _ring.position)

	_light(Vector3(1.0, 4.2, 0.0), Color("ff3fc0"), 6.0)
	_light(Vector3(-1.0, 4.2, 0.0), Color("3fd0ff"), 6.0)

	# 立柱环
	var dark := Lab.std_mat(Color("14102a"), 0.3, 0.6)
	for i in 10:
		var a := TAU * i / 10.0
		var p := Vector3(cos(a), 0, sin(a)) * 19.0
		Lab.mi(self, Lab.box(Vector3(0.6, 9.0, 0.6)), dark, p + Vector3(0, 4.5, 0), Vector3(0, -a, 0))
		var col := Color("2fd6ff") if i % 2 == 0 else Color("ff2fb4")
		Lab.mi(self, Lab.box(Vector3(0.08, 8.0, 0.64)), Lab.emissive(col, 5.0), p + Vector3(0, 4.5, 0), Vector3(0, -a, 0))

	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	for i in 18:
		var a := rng.randf() * TAU
		var d := rng.randf_range(6, 11)
		var s := rng.randf_range(0.25, 0.6)
		var col := Color("ffe14a") if rng.randf() < 0.3 else Color("9d6bff")
		var c := Lab.mi(self, Lab.box(Vector3.ONE * s), Lab.emissive(col, 3.5),
				Vector3(cos(a) * d, rng.randf_range(1.0, 7.0), sin(a) * d))
		_cubes.append([c, c.position, rng.randf() * TAU, rng.randf_range(0.5, 1.5)])


func _light(p: Vector3, c: Color, e: float) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = c
	l.light_energy = e
	l.omni_range = 16.0
	l.light_volumetric_fog_energy = 2.0
	l.light_specular = 0.15
	add_child(l)


func _process(delta: float) -> void:
	_t += delta
	_ring.rotation = Vector3(_t * 0.5, _t * 0.3, 0)
	_ring2.rotation = Vector3(-_t * 0.4, 0, _t * 0.6)
	for c in _cubes:
		c[0].position = c[1] + Vector3(0, sin(_t * c[3] + c[2]) * 0.5, 0)
		c[0].rotation = Vector3(_t * c[3], _t * 0.7, 0)
	var cam := get_viewport().get_camera_3d()
	if cam:
		var f := -cam.global_basis.z
		f.y = 0
		f = f.normalized()
		_sun.global_position = cam.global_position * Vector3(1, 0, 1) + f * 110.0 + Vector3(0, 10, 0)
		_sun.look_at(_sun.global_position - f, Vector3.UP)
