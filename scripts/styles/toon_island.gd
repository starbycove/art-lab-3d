extends Node3D
## 01 卡通渲染 · 浮空小岛

const Lab = preload("res://scripts/lab.gd")
const TOON := "res://shaders/toon.gdshader"

var cam := {"target": Vector3(0, 1.2, 0), "dist": 22.0, "elev": 0.32, "yaw": 0.7}
var _floaters: Array = []
var _t := 0.0


func toon(c: Color, spec := 0.0) -> ShaderMaterial:
	return Lab.shader_mat(TOON, {"albedo": c, "spec_strength": spec})


func _ready() -> void:
	var env := Lab.sky_env(Color("5aa9e6"), Color("ffe3c4"), Color("8fb8de"))
	env.ambient_light_energy = 0.3
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	Lab.world_env(self, env)
	var s := Lab.sun(self, Vector3(-48, 35, 0), Color("fff4e0"), 0.95)
	s.shadow_blur = 0.4

	# 屏幕空间描边：一块永远铺满屏幕的四边形
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var ol := Lab.mi(self, q, Lab.shader_mat("res://shaders/outline_post.gdshader"))
	ol.extra_cull_margin = 16384.0
	ol.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var rng := RandomNumberGenerator.new()
	rng.seed = 7

	_island(self, Vector3.ZERO, 6.0, rng, true)
	for p in [Vector3(-11, 3.5, -6), Vector3(10, -2.5, -8), Vector3(8, 5, 7)]:
		var n := Node3D.new()
		n.position = p
		add_child(n)
		_island(n, Vector3.ZERO, rng.randf_range(1.6, 2.4), rng, false)
		_floaters.append([n, p, rng.randf() * TAU])

	for i in 6:
		var c := Node3D.new()
		var a := rng.randf() * TAU
		c.position = Vector3(cos(a) * rng.randf_range(14, 22), rng.randf_range(-4, 8), sin(a) * rng.randf_range(14, 22))
		add_child(c)
		_cloud(c, rng)
		_floaters.append([c, c.position, rng.randf() * TAU])


func _island(parent: Node3D, at: Vector3, r: float, rng: RandomNumberGenerator, big: bool) -> void:
	var grass := toon(Color("5fb35a"))
	var dirt := toon(Color("b07a4f"))
	var rock := toon(Color("8d8aa3"))
	Lab.mi(parent, Lab.cyl(r, r * 1.02, 0.5, 48), grass, at + Vector3(0, 0.25, 0))
	Lab.mi(parent, Lab.cyl(r * 1.02, r * 0.95, 0.5, 48), dirt, at + Vector3(0, -0.25, 0))
	Lab.mi(parent, Lab.cyl(r * 0.95, r * 0.15, r * 0.9, 9), rock, at + Vector3(0, -0.5 - r * 0.45, 0))

	var trees := 9 if big else rng.randi_range(1, 2)
	for i in trees:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.3, 0.8) * r
		var p := at + Vector3(cos(a) * d, 0.5, sin(a) * d)
		if big and p.length() < 2.6:
			continue
		_tree(parent, p, rng.randf_range(0.8, 1.25), rng)
	for i in (6 if big else 2):
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.5, 0.9) * r
		var sc := rng.randf_range(0.25, 0.55)
		Lab.mi(parent, Lab.sphere(1.0, 16, 8), rock, at + Vector3(cos(a) * d, 0.5, sin(a) * d),
				Vector3(0, a, 0), Vector3(sc * 1.3, sc * 0.8, sc))
	if big:
		_house(parent, at + Vector3(0.3, 0.5, 0.2))


func _tree(parent: Node3D, p: Vector3, s: float, rng: RandomNumberGenerator) -> void:
	Lab.mi(parent, Lab.cyl(0.12 * s, 0.2 * s, 1.2 * s, 10), toon(Color("8a5a3c")), p + Vector3(0, 0.6 * s, 0))
	var leaf := toon(Color("4fae5a").lerp(Color("a9d65a"), rng.randf() * 0.6), 0.25)
	Lab.mi(parent, Lab.sphere(0.85 * s), leaf, p + Vector3(0, 1.75 * s, 0))
	Lab.mi(parent, Lab.sphere(0.6 * s), leaf, p + Vector3(0.5 * s, 1.35 * s, 0.2 * s))
	Lab.mi(parent, Lab.sphere(0.55 * s), leaf, p + Vector3(-0.4 * s, 1.4 * s, -0.3 * s))


func _house(parent: Node3D, p: Vector3) -> void:
	Lab.mi(parent, Lab.box(Vector3(2.0, 1.5, 1.6)), toon(Color("f4e6cf")), p + Vector3(0, 0.75, 0))
	var roof := PrismMesh.new()
	roof.size = Vector3(2.5, 1.1, 1.9)
	Lab.mi(parent, roof, toon(Color("e2665a"), 0.3), p + Vector3(0, 2.05, 0))
	Lab.mi(parent, Lab.box(Vector3(0.5, 0.85, 0.05)), toon(Color("7a4b33")), p + Vector3(0.35, 0.43, 0.81))
	Lab.mi(parent, Lab.box(Vector3(0.42, 0.42, 0.05)), toon(Color("ffd36b")), p + Vector3(-0.5, 0.85, 0.81))
	Lab.mi(parent, Lab.box(Vector3(0.3, 0.7, 0.3)), toon(Color("b5a99a")), p + Vector3(-0.6, 2.4, -0.3))


func _cloud(c: Node3D, rng: RandomNumberGenerator) -> void:
	var m := Lab.shader_mat(TOON, {"albedo": Color(1, 1, 1), "shade_tint": Color("c3c9ee"), "rim_strength": 0.6})
	var n := rng.randi_range(3, 5)
	for i in n:
		var r := rng.randf_range(0.9, 1.6)
		var inst := Lab.mi(c, Lab.sphere(r, 24, 12), m, Vector3((i - n * 0.5) * 1.1, rng.randf_range(-0.2, 0.4), rng.randf_range(-0.4, 0.4)))
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_t += delta
	for f in _floaters:
		f[0].position = f[1] + Vector3(0, sin(_t * 0.8 + f[2]) * 0.35, 0)
