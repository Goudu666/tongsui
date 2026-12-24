extends "res://scripts/world3d/place3d.gd"
## 捎一程那几秒（ui/lift_ui.gd 排，docs/BIRTH.md 第十节）：从镜头跟前过去的一样东西，正好把人遮住，换图就在遮住的那一下。
##   car   富贵人家的黑色小汽车：从左边开过来停在人跟前，人上了车，开出右边；到了那头先是车，车开走了人站在那儿
##   lane  穷人家孩子认得的近路：一段灰砖墙从镜头前头闪过去，墙头上蹲着一只猫
## 挂在 stage3d 的 root3d 底下，哪张图都用同一辆。坐标是米；车跑在路沿外头那条柏油路上。

const ROAD_Z := 2.3
const ROAD_Y := -0.16
const FAR := 13.0         ## 从多远开过来（镜头框外）
const PULL := 0.8         ## 开过来停下
const LEAVE := 0.75       ## 开走
const WALL := 0.42        ## 墙闪过去的一半
const LACQUER := Color("#1b1b22")

var car: Node3D
var riders: Node3D
var wall_seg: Node3D
var back := 0.0:          ## 镜头往后让了多少（0 到 1，stage3d.gd 的 stand_back）
	set(v):
		back = v
		if stage != null:
			stage.stand_back = v
var _tw: Tween


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 88
	look = p_look
	_base_mats()
	extra_mats["wallb"] = [1, "#7d7880", "#565260", Vector2(0.27, 0.07), 0.9, 1.0, 0.7, 0.16, 0.0]
	extra_mats["glass"] = [0, "#ffffff", "#000000", Vector2.ONE, 0.3, 0.0, 0.0, 0.0, 0.0]
	extra_glow["glass"] = [0.42, "#ffd9a0"]
	_begin()
	_car()
	car = part("car")
	_begin()
	_seats()
	riders = part("riders")
	riders.reparent(car, false)
	_begin()
	_lane_wall()
	wall_seg = part("wall")
	car.visible = false
	wall_seg.visible = false
	set_look(look)
	set_season(season)


## 比街上那种（place3d.sedan）讲究：直瀑格栅、镀铬的边、白窗帘、车里亮着一盏小灯，看得见前头的司机
func _car() -> void:
	sedan(Vector3.ZERO, LACQUER)
	var z := 0.735
	for w in [[[-1.33, 1.03], [-0.97, 1.44], [-0.4, 1.48], [-0.4, 1.03]], [[-0.28, 1.03], [-0.28, 1.48], [0.2, 1.48], [0.38, 1.42], [0.88, 1.03]]]:
		var pts: Array = []
		for p in w:
			pts.append(Vector2(p[0], p[1]))
		prism(pts, z, z + 0.004, Color("#c9a469"), Transform3D.IDENTITY, "glass")
	# 前座司机（戴大檐帽）：贴在玻璃上的剪影
	var ink := Color("#2b2230")
	ell(Vector3(0.24, 1.21, z + 0.006), Vector3(0.095, 0.115, 0.006), ink, 14, 8, "flat")
	prism(arc(0.24, 1.03, 0.16, 0.09, 10, PI, 0.0), z + 0.004, z + 0.01, ink, Transform3D.IDENTITY, "flat")
	prism([Vector2(0.12, 1.27), Vector2(0.1, 1.35), Vector2(0.37, 1.37), Vector2(0.35, 1.28), Vector2(0.42, 1.255)], z + 0.004, z + 0.012, ink, Transform3D.IDENTITY, "flat")
	# 白纱帘：后窗两头各挽一把
	for x in [-1.12, -0.44]:
		prism([Vector2(x - 0.04, 1.47), Vector2(x + 0.04, 1.47), Vector2(x + 0.02, 1.03), Vector2(x - 0.02, 1.03)], z + 0.012, z + 0.016, Color("#efe6d2"), Transform3D.IDENTITY, "flat")
	# 腰线和车门底下各一道亮边，前后轮眉
	for y in [0.985, 0.4]:
		prism([Vector2(-2.2, y), Vector2(-2.2, y + 0.022), Vector2(2.2, y + 0.022), Vector2(2.2, y)], 0.83, 0.845, TIN, Transform3D.IDENTITY, "flat")
	for wx in [-1.45, 1.4]:
		prism(arc(wx, 0.34, 0.45, 0.45, 18, PI, 0.0), 0.828, 0.842, TIN, Transform3D.IDENTITY, "flat")
	# 车头立标、大灯：灯亮着
	rod([Vector3(2.2, 0.9, 0), Vector3(2.2, 1.04, 0)], 0.012, BRASS, 6)
	ell(Vector3(2.2, 1.07, 0), Vector3.ONE * 0.035, BRASS, 8, 6)
	ell(Vector3(2.36, 0.7, 0.66), Vector3(0.05, 0.11, 0.11), Color("#fff3d0"), 12, 8, "glow")
	ell(Vector3(-2.4, 0.71, 0.68), Vector3(0.03, 0.08, 0.1), Color("#ff5a4a"), 10, 6, "ember")


## 后座两个人头：上了车才有，下了车就空
func _seats() -> void:
	var z := 0.735
	var ink := Color("#2b2230")
	for h in [[-0.98, 1.2, 0.1], [-0.62, 1.22, 0.105]]:
		ell(Vector3(h[0], h[1], z + 0.006), Vector3(h[2], h[2] * 1.18, 0.006), ink, 14, 8, "flat")
		prism(arc(h[0], 1.03, 0.17, 0.1, 10, PI, 0.0), z + 0.004, z + 0.01, ink, Transform3D.IDENTITY, "flat")


func _lane_wall() -> void:
	bx("wallb", -3.9, 3.9, -0.2, 2.6, -0.2, 0.2)
	bx("wallb", -4.0, 4.0, 2.6, 2.72, -0.28, 0.28)
	for i in 27:
		rod([Vector3(-3.95 + i * 0.3, 2.76, 0.3), Vector3(-3.95 + i * 0.3, 2.92, 0.0), Vector3(-3.95 + i * 0.3, 2.76, -0.3)], 0.07, Color("#4d4a55"), 6)
	# 粉笔画的房子、跳房子的格子：这条道是孩子们的
	var chalk := Color("#e9e2d4")
	for s in [[[-2.6, 0.7], [-2.6, 1.3], [-2.2, 1.7], [-1.8, 1.3], [-1.8, 0.7], [-2.6, 0.7]], [[1.2, 0.8], [1.5, 1.4], [1.8, 0.8], [1.05, 1.2], [1.95, 1.2], [1.2, 0.8]]]:
		var pts: Array = []
		for p in s:
			pts.append(Vector3(p[0], p[1], 0.21))
		rod(pts, 0.014, chalk, 4)
	# 墙头那只猫
	var fur := Color("#2b2230")
	ell(Vector3(0.6, 3.10, 0.05), Vector3(0.26, 0.17, 0.13), fur, 14, 8)
	ell(Vector3(0.88, 3.28, 0.08), Vector3(0.12, 0.11, 0.1), fur, 12, 8)
	for dx in [-0.06, 0.06]:
		cyl("c", Vector3(0.88 + dx, 3.35, 0.08), 0.035, 0.004, 0.08, 5, fur)
		ell(Vector3(0.88 + dx * 0.7, 3.29, 0.17), Vector3(0.018, 0.022, 0.01), Color("#ffd23f"), 8, 5, "glow")
	rod([Vector3(0.36, 3.06, 0.05), Vector3(0.2, 2.90, 0.2), Vector3(0.22, 2.62, 0.32), Vector3(0.12, 2.46, 0.33)], 0.03, fur, 6)


func _what(by: String) -> Node3D:
	return car if by == "car" else wall_seg


func _fresh(by: String) -> Node3D:
	if _tw != null:
		_tw.kill()
	car.visible = false
	wall_seg.visible = false
	var n := _what(by)
	n.visible = true
	_tw = create_tween()
	return n


## 来接人：到人跟前停住（墙是遮到人跟前），遮住了叫一声 covered
func fetch(by: String, x: float, covered: Callable) -> void:
	var n := _fresh(by)
	riders.visible = false
	n.position = Vector3(x - FAR, ROAD_Y, ROAD_Z)
	_tw.tween_property(self, "back", 1.0, PULL if by == "car" else WALL).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tw.parallel()
	_tw.tween_property(n, "position:x", x, PULL if by == "car" else WALL).set_trans(Tween.TRANS_CUBIC if by == "car" else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tw.tween_callback(func() -> void: riders.visible = true)
	_tw.tween_callback(covered)
	if by == "car":  # 停下时车身往前一点头
		_tw.tween_property(n, "rotation:z", -0.012, 0.08)
		_tw.tween_property(n, "rotation:z", 0.0, 0.16)


## 到了：先遮着，out 秒以后让开（让开的那一下叫 seen，人就露出来）
func drop(by: String, x: float, seen: Callable, stay := 0.35) -> void:
	var n := _fresh(by)
	riders.visible = true
	back = 1.0
	if by == "car":
		n.position = Vector3(x - 1.6, ROAD_Y, ROAD_Z)
		_tw.tween_property(n, "position:x", x, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tw.tween_interval(stay)
	else:
		n.position = Vector3(x, ROAD_Y, ROAD_Z)
	_tw.tween_callback(func() -> void: riders.visible = false)
	_tw.tween_callback(seen)
	_tw.tween_property(n, "position:x", x + FAR, LEAVE if by == "car" else WALL).set_trans(Tween.TRANS_CUBIC if by == "car" else Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tw.tween_callback(func() -> void: n.visible = false)
	_tw.parallel().tween_property(self, "back", 0.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func clear() -> void:
	if _tw != null:
		_tw.kill()
		_tw = null
	back = 0.0
	car.visible = false
	wall_seg.visible = false
