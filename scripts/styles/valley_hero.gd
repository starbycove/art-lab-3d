extends Node3D
## 低多边形旅人：尖兜帽、斗篷、长围巾、提灯木杖。全部用 flat 着色器，和山谷同一套语言。
## 面朝 -Z。场景每帧调用 drive()（读 WASD、移动、碰撞）；它内部再调 animate()。
## 场景可在 add_child 前设置 footprints / dust_color。
## 每次落脚：在地形上投一个脚印贴花（Decal，自动贴合坡面），并扬起几团低多边形尘土。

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

var footprints := true                 # 草地里脚印会被草挡住，那边改用"踩倒草"
var dust_color := Color("d8b68a")
const WALK_SPEED := 2.6
const RUN_SPEED := 7.0

const PRINT_LIFE := 9.0      # 脚印存在秒数（最后 3 秒淡出）
const MAX_PRINTS := 90
const HERO_LAYER := 2        # 主角与尘土所在渲染层；脚印贴花只投到第 1 层（地形）
var _fx: Node3D              # 特效挂在山谷里（世界空间），不跟着主角走
var _puffs: Array = []       # [mesh, 速度, 年龄, 寿命, 起始大小, 结束大小]
var _prints: Array = []      # [decal, 年龄]
var _last_step := 0.0
var _puff_mesh: SphereMesh
var _dust_mat: ShaderMaterial
var _foot_tex: ImageTexture
var _rng := RandomNumberGenerator.new()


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
		c.layers = 1 << (HERO_LAYER - 1)

	_fx = Node3D.new()
	get_parent().add_child.call_deferred(_fx)
	_puff_mesh = Lab.sphere(1.0, 6, 3)
	_dust_mat = Lab.shader_mat("res://shaders/flat_fade.gdshader", {"albedo": dust_color})
	_foot_tex = _make_foot_texture()


## 靴印：前掌六边形 + 后跟，硬边无抗锯齿，配合低多边形
func _make_foot_texture() -> ImageTexture:
	var w := 32
	var hgt := 64
	var img := Image.create(w, hgt, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var sole := PackedVector2Array([Vector2(16, 2), Vector2(27, 9), Vector2(28, 30), Vector2(22, 40),
			Vector2(10, 40), Vector2(4, 30), Vector2(5, 9)])
	var heel := PackedVector2Array([Vector2(9, 45), Vector2(23, 45), Vector2(25, 54), Vector2(20, 62),
			Vector2(12, 62), Vector2(7, 54)])
	for y in hgt:
		for x in w:
			var p := Vector2(x + 0.5, y + 0.5)
			if Geometry2D.is_point_in_polygon(p, sole) or Geometry2D.is_point_in_polygon(p, heel):
				img.set_pixel(x, y, Color(1, 1, 1, 1))
	return ImageTexture.create_from_image(img)


func _step(hip: Node3D, moving: float) -> void:
	if not _fx.is_inside_tree():
		return
	var foot := hip.global_transform * Vector3(0, -0.34, -0.03)
	if footprints:
		_footprint(foot)
	_dust(foot, moving)


func _footprint(foot: Vector3) -> void:
	var d := Decal.new()
	d.texture_albedo = _foot_tex
	d.size = Vector3(0.17, 0.8, 0.3) * scale.x
	d.modulate = Color(0.16, 0.11, 0.08, 0.75)
	d.albedo_mix = 1.0
	d.upper_fade = 0.2
	d.lower_fade = 0.2
	d.cull_mask = 1
	d.position = foot + Vector3(0, 0.15, 0)
	d.rotation.y = rotation.y
	_fx.add_child(d)
	_prints.append([d, 0.0])
	if _prints.size() > MAX_PRINTS:
		_prints.pop_front()[0].queue_free()


## 扬尘：走路两三团，跑起来更多更大、向后甩
func _dust(foot: Vector3, moving: float) -> void:
	var back := global_basis.z.normalized()
	for i in 3 + int(moving * 6.0):
		var m := MeshInstance3D.new()
		m.mesh = _puff_mesh
		m.material_override = _dust_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.layers = 1 << (HERO_LAYER - 1)
		m.rotation = Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0)
		m.position = foot + Vector3(_rng.randf_range(-0.08, 0.08), 0.03, _rng.randf_range(-0.08, 0.08))
		m.scale = Vector3.ONE * 0.04
		var spread := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)) * 0.7
		var vel := spread + back * moving * _rng.randf_range(0.6, 1.6) + Vector3.UP * _rng.randf_range(0.3, 0.8)
		_fx.add_child(m)
		_puffs.append([m, vel, 0.0, _rng.randf_range(0.35, 0.6 + moving * 0.25), 0.025,
				_rng.randf_range(0.05, 0.09) + moving * 0.05])


func _update_fx(delta: float) -> void:
	for i in range(_puffs.size() - 1, -1, -1):
		var p: Array = _puffs[i]
		p[2] += delta
		var t: float = p[2] / p[3]
		if t >= 1.0:
			p[0].queue_free()
			_puffs.remove_at(i)
			continue
		p[1] *= exp(-3.5 * delta)
		p[0].position += p[1] * delta
		p[0].scale = Vector3.ONE * lerpf(p[4], p[5], 1.0 - pow(1.0 - t, 3.0))
		p[0].set_instance_shader_parameter("fade", (1.0 - t) * (1.0 - t) * 0.85)
	for i in range(_prints.size() - 1, -1, -1):
		var f: Array = _prints[i]
		f[1] += delta
		if f[1] >= PRINT_LIFE:
			f[0].queue_free()
			_prints.remove_at(i)
			continue
		f[0].modulate.a = 0.75 * clampf((PRINT_LIFE - f[1]) / 3.0, 0.0, 1.0)


func _exit_tree() -> void:
	if is_instance_valid(_fx):
		_fx.queue_free()


## 读 WASD（相对镜头），移动并处理碰撞，返回这一帧是否在走。
## ground(x, z) -> 地面高度；can_stand(Vector2, h) -> 能否站上去；obstacles: [[Vector2 圆心, 半径], ...]
func drive(delta: float, ground: Callable, can_stand: Callable, obstacles: Array) -> bool:
	var args := OS.get_cmdline_user_args()
	var input := Vector2(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	if "--walk" in args or "--run" in args:
		input = Vector2(0.4, -1.0)
	var dir := Vector3.ZERO
	var cam3d := get_viewport().get_camera_3d()
	if input.length() > 0.0 and cam3d:
		var fwd := -cam3d.global_basis.z
		fwd.y = 0
		fwd = fwd.normalized()
		var right := Vector3(-fwd.z, 0, fwd.x)
		dir = (right * input.x - fwd * input.y).normalized()
	var speed := RUN_SPEED if Input.is_key_pressed(KEY_SHIFT) or "--run" in args else WALK_SPEED
	var p := Vector2(position.x, position.z)
	if dir != Vector3.ZERO:
		var np := p + Vector2(dir.x, dir.z) * speed * delta
		for o in obstacles:           # 推出碰撞圆
			var d: Vector2 = np - o[0]
			if d.length() < o[1]:
				np = o[0] + d.normalized() * o[1]
		var nh: float = ground.call(np.x, np.y)
		var slope := (nh - float(ground.call(p.x, p.y))) / maxf(p.distance_to(np), 0.001)
		if slope < 1.6 and can_stand.call(np, nh):
			position = Vector3(np.x, nh, np.y)
	else:
		position.y = ground.call(p.x, p.y)
	animate(dir, speed, delta)
	return dir != Vector3.ZERO


## dir: 世界空间水平方向（可为零）；speed: 目标速度
func animate(dir: Vector3, speed: float, delta: float) -> void:
	_t += delta
	speed_now = lerpf(speed_now, speed if dir.length() > 0.01 else 0.0, 1.0 - exp(-10.0 * delta))
	if dir.length() > 0.01:
		var yaw := atan2(dir.x, dir.z) + PI
		rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-12.0 * delta))
	var moving := speed_now / 7.0            # 0 静止 … 1 全速跑
	# 步伐按走过的距离推进：一个周期（两步）= 两倍步幅，脚印间距就和腿长匹配
	var stride := lerpf(0.45, 0.85, clampf(moving, 0.0, 1.0))
	phase += delta * speed_now * PI / stride
	var swing := sin(phase) * clampf(moving * 1.6, 0.0, 0.9)
	# 落脚 = 摆腿到最前（sin 取极值，即 cos 过零）；sin>0 时左腿在前
	var c := signf(cos(phase))
	if c != _last_step:
		_last_step = c
		if moving > 0.12:
			_step(leg_l if sin(phase) > 0.0 else leg_r, moving)
	_update_fx(delta)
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
