extends Node3D
## 低多边形旅人：尖兜帽、斗篷、长围巾、提灯木杖。全部用 flat 着色器，和山谷同一套语言。
## 面朝 -Z。由 lowpoly_valley.gd 驱动：move(dir, speed, delta)。

const Lab = preload("res://scripts/lab.gd")
const FLAT := "res://shaders/flat.gdshader"

var body: Node3D          # 随步伐上下起伏的上半身
var leg_l: Node3D
var leg_r: Node3D
var scarf: Array = []     # 围巾分段（链式摆动）
var staff: Node3D
var cloak: MeshInstance3D
var phase := 0.0
var speed_now := 0.0
var _t := 0.0


func flat(c: Color) -> ShaderMaterial:
	return Lab.shader_mat(FLAT, {"albedo": c, "roughness": 0.85})


func _ready() -> void:
	scale = Vector3.ONE * 1.2
	var cloth := flat(Color("2f6070"))
	var cloth_dark := flat(Color("234856"))
	var hood := flat(Color("efe2c4"))
	var skin := flat(Color("f4c79c"))
	var boot := flat(Color("4a3029"))
	var red := flat(Color("e8553a"))
	var wood := flat(Color("7a5236"))

	# 腿：髋部为轴心
	for side in [-1, 1]:
		var hip := Node3D.new()
		hip.position = Vector3(0.09 * side, 0.36, 0)
		add_child(hip)
		Lab.mi(hip, Lab.cyl(0.055, 0.065, 0.3, 5), cloth_dark, Vector3(0, -0.15, 0))
		Lab.mi(hip, Lab.box(Vector3(0.12, 0.08, 0.18)), boot, Vector3(0, -0.32, -0.03))
		if side < 0:
			leg_l = hip
		else:
			leg_r = hip

	body = Node3D.new()
	body.position = Vector3(0, 0.36, 0)
	add_child(body)
	# 斗篷：六棱台
	cloak = Lab.mi(body, Lab.cyl(0.13, 0.3, 0.62, 6), cloth, Vector3(0, 0.25, 0))
	Lab.mi(body, Lab.cyl(0.0, 0.07, 0.02, 6), flat(Color("d9a441")), Vector3(0, 0.45, -0.14), Vector3(PI / 2, 0, 0))
	# 头 + 尖兜帽
	Lab.mi(body, Lab.sphere(0.15, 7, 4), skin, Vector3(0, 0.7, -0.035))
	Lab.mi(body, Lab.cyl(0.0, 0.19, 0.48, 6), hood, Vector3(0, 0.98, 0.06), Vector3(0.4, 0, 0))
	# 兜帽后片：只盖后脑，脸露出来
	Lab.mi(body, Lab.sphere(0.165, 7, 4), hood, Vector3(0, 0.74, 0.045), Vector3.ZERO, Vector3(1.0, 1.0, 0.85))
	# 眼睛：两个小黑块，读得出朝向
	for side in [-1, 1]:
		Lab.mi(body, Lab.box(Vector3(0.03, 0.05, 0.02)), flat(Color("2a1f24")), Vector3(0.055 * side, 0.7, -0.165))

	# 围巾：围脖 + 6 节飘带
	Lab.mi(body, Lab.cyl(0.15, 0.17, 0.08, 6), red, Vector3(0, 0.56, 0))
	var parent: Node3D = body
	var anchor := Vector3(0.08, 0.56, 0.14)
	for i in 6:
		var seg := Node3D.new()
		seg.position = anchor
		parent.add_child(seg)
		var w := 0.09 - i * 0.008
		Lab.mi(seg, Lab.box(Vector3(w, 0.02, 0.14)), red, Vector3(0, 0, 0.07))
		scarf.append(seg)
		parent = seg
		anchor = Vector3(0, 0, 0.14)

	# 木杖 + 提灯
	staff = Node3D.new()
	staff.position = Vector3(0.27, 0.22, -0.08)
	body.add_child(staff)
	Lab.mi(staff, Lab.cyl(0.018, 0.022, 1.05, 5), wood, Vector3(0, 0.15, 0))
	Lab.mi(staff, Lab.cyl(0.0, 0.07, 0.05, 6), wood, Vector3(0, 0.7, 0))
	var lamp := Lab.mi(staff, Lab.sphere(0.055, 6, 3), Lab.emissive(Color("ffc46b"), 6.0), Vector3(0, 0.63, 0))
	var omni := OmniLight3D.new()
	omni.light_color = Color("ff9c4a")
	omni.light_energy = 0.8
	omni.omni_range = 3.2
	lamp.add_child(omni)

	for c in find_children("*", "MeshInstance3D", true, false):
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## dir: 世界空间水平方向（可为零）；speed: 目标速度
func animate(dir: Vector3, speed: float, delta: float) -> void:
	_t += delta
	speed_now = lerpf(speed_now, speed if dir.length() > 0.01 else 0.0, 1.0 - exp(-10.0 * delta))
	if dir.length() > 0.01:
		var yaw := atan2(dir.x, dir.z) + PI
		rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-12.0 * delta))
	var moving := speed_now / 7.0            # 0 静止 … 1 全速跑
	phase += delta * (2.0 + speed_now * 2.4)
	var swing := sin(phase) * clampf(moving * 1.6, 0.0, 0.9)
	leg_l.rotation.x = swing
	leg_r.rotation.x = -swing
	var breathe := sin(_t * 2.0) * 0.012
	body.position.y = 0.36 + absf(cos(phase)) * 0.06 * clampf(moving * 2.0, 0.0, 1.0) + breathe
	body.rotation.x = -0.22 * moving         # 跑起来前倾
	body.rotation.z = sin(phase) * 0.05 * moving
	cloak.scale = Vector3(1.0, 1.0, 1.0) + Vector3(0.04, 0, 0.04) * sin(_t * 2.0)
	staff.rotation.x = -swing * 0.5 - 0.1
	# 围巾：越往末端越飘，速度越快越水平
	for i in scarf.size():
		var k := float(i + 1) / scarf.size()
		var lift := lerpf(0.55, 0.05, clampf(moving * 1.4, 0.0, 1.0))
		scarf[i].rotation.x = lift * (1.0 if i == 0 else 0.25) \
				+ sin(_t * (4.0 + moving * 8.0) - i * 0.9) * (0.12 + 0.25 * moving) * k
		scarf[i].rotation.y = sin(_t * 2.3 - i * 0.7) * 0.15 * k
