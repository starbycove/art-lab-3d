extends Node3D
## 美术实验室：每个"展厅"是一个独立的风格实验，用数字键切换。
## 运行参数：-- --shots=DIR   依次截图每个风格后退出（窗口模式）

const STYLES := [
	{"script": "res://scripts/styles/toon_island.gd", "name": "01  卡通渲染 · 浮空小岛",
		"desc": "自定义光照：两段色阶 + 冷色阴影 + 边缘光 + 高光点；屏幕空间深度/法线描边"},
	{"script": "res://scripts/styles/lowpoly_valley.gd", "name": "02  低多边形 · 黄昏山谷",
		"desc": "逐三角形顶点色的平直着色地形、程序化山谷、导数法线水面、雾与太阳散射\nWASD 走动 · Shift 奔跑 · 提灯旅人"},
	{"script": "res://scripts/styles/wind_meadow.gd", "name": "03  风吹草地",
		"desc": "MultiMesh 数万根草叶；顶点着色器阵风波 + 草尖亮色 + 背光透射\nWASD 走动 · Shift 奔跑 · 旅人走过会把草踩倒，几秒后慢慢立起"},
	{"script": "res://scripts/styles/neon_grid.gd", "name": "04  霓虹 · 合成波",
		"desc": "HDR 自发光 + 辉光 + 体积雾 + 屏幕空间反射地面 + 程序化落日"},
]

var cam: Camera3D
var yaw := 0.0
var elev := 0.3
var dist := 14.0
var target := Vector3.ZERO
var auto_orbit := true
var dragging := false
var stage: Node3D
var idx := 0
var title_lbl: Label
var desc_lbl: Label
var shots_dir := ""
var only_style := -1
var shot_dist := 0.0
var shot_yaw := INF
var shot_elev := INF


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots_dir = a.substr(8)
		elif a.begins_with("--style="):
			only_style = int(a.substr(8)) - 1
		elif a.begins_with("--dist="):
			shot_dist = float(a.substr(7))
		elif a.begins_with("--elev="):
			shot_elev = float(a.substr(7))
		elif a.begins_with("--yaw="):
			shot_yaw = float(a.substr(6))
	cam = Camera3D.new()
	cam.fov = 50.0
	cam.far = 1500.0
	add_child(cam)
	_build_ui()
	switch_style(0)
	if shots_dir != "":
		_run_shots()


func switch_style(i: int) -> void:
	idx = posmod(i, STYLES.size())
	if stage:
		stage.free()
	stage = load(STYLES[idx].script).new()
	add_child(stage)
	var c: Dictionary = stage.cam
	target = c.target
	dist = c.dist
	elev = c.elev
	yaw = c.yaw
	title_lbl.text = STYLES[idx].name
	desc_lbl.text = STYLES[idx].desc
	_update_cam()


func _process(delta: float) -> void:
	var busy: bool = stage.has_method("is_busy") and stage.is_busy()
	if auto_orbit and not dragging and not busy:
		yaw += delta * 0.1
	if stage.has_method("follow_target"):
		target = target.lerp(stage.follow_target(), 1.0 - exp(-6.0 * delta))
	_update_cam()


func _update_cam() -> void:
	var dir := Vector3(cos(elev) * sin(yaw), sin(elev), cos(elev) * cos(yaw))
	cam.look_at_from_position(target + dir * dist, target)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			dragging = e.pressed
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist = max(dist * 0.92, 3.0)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = min(dist * 1.08, 120.0)
	elif e is InputEventMouseMotion and dragging:
		yaw -= e.relative.x * 0.006
		elev = clamp(elev + e.relative.y * 0.006, -0.15, 1.45)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
				if e.keycode - KEY_1 < STYLES.size():
					switch_style(e.keycode - KEY_1)
			KEY_RIGHT:
				switch_style(idx + 1)
			KEY_LEFT:
				switch_style(idx - 1)
			KEY_SPACE:
				auto_orbit = not auto_orbit
			KEY_H:
				$UI.visible = not $UI.visible
			KEY_F12:
				var p := "user://shot_%d.png" % Time.get_unix_time_from_system()
				get_viewport().get_texture().get_image().save_png(p)
				print("saved ", ProjectSettings.globalize_path(p))


func _run_shots() -> void:
	DirAccess.make_dir_recursive_absolute(shots_dir)
	auto_orbit = false
	for i in STYLES.size():
		if only_style >= 0 and i != only_style:
			continue
		switch_style(i)
		if shot_dist > 0.0:
			dist = shot_dist
		if shot_yaw != INF:
			yaw = shot_yaw
		if shot_elev != INF:
			elev = shot_elev
		await get_tree().create_timer(3.0).timeout
		await RenderingServer.frame_post_draw
		var p := shots_dir.path_join("%02d.png" % (i + 1))
		get_viewport().get_texture().get_image().save_png(p)
		print("SHOT ", p)
	get_tree().quit()


# ───────────────────────── UI ─────────────────────────

func _build_ui() -> void:
	var ui := CanvasLayer.new()
	ui.name = "UI"
	add_child(ui)
	var font := _load_font()
	var box := VBoxContainer.new()
	box.position = Vector2(28, 22)
	ui.add_child(box)
	title_lbl = _label(font, 30, Color(1, 1, 1, 0.95))
	desc_lbl = _label(font, 16, Color(1, 1, 1, 0.75))
	box.add_child(title_lbl)
	box.add_child(desc_lbl)
	var hint := _label(font, 14, Color(1, 1, 1, 0.6))
	hint.text = "1-4 / ← → 切换风格   ·   拖拽旋转   ·   滚轮缩放   ·   空格 自动环绕   ·   H 隐藏文字   ·   F12 截图"
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = 28
	hint.offset_top = -40
	ui.add_child(hint)


func _label(font: Font, size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


func _load_font() -> Font:
	for path in ["/System/Library/Fonts/Hiragino Sans GB.ttc", "/System/Library/Fonts/STHeiti Medium.ttc",
			"C:/Windows/Fonts/msyh.ttc", "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"]:
		if FileAccess.file_exists(path):
			var ff := FontFile.new()
			if ff.load_dynamic_font(path) == OK:
				return ff
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Hiragino Sans GB", "PingFang SC", "Microsoft YaHei", "Noto Sans CJK SC"])
	return f
