extends "res://scripts/duet/duo_set.gd"
## 「拼一片天」背后的实景：夏天夜里的楼顶，两个人头挨着头躺在凉席上，头顶正对着两块屏中间的那道缝。
##
## 两台手机画的是同一个镜头：眼睛只有一只，在缝的正前方；每块屏是这只眼睛前头一块玻璃的一角（偏轴的视锥）。
## 所以地、楼、人、天在缝上都接得上，和窗框把一片景隔成两扇一个道理。这块玻璃上的位置用「桌面」的格子说（side_table.gd）。

const P := preload("res://scripts/ui/palette.gd")
const SKY_SIDE := preload("res://shaders/3d/side_sky.gdshader")
const REACH := 265.0          ## 眼睛离玻璃多少格
const HORIZON := 22.0         ## 地平线在第几格高
const FLOOR := 1.45           ## 躺着的台子多高（楼梯间边上的水泥台，比女儿墙高，墙挡不着天）
const MID := Vector3(1.4, FLOOR, 1.75)   ## 两个人头顶碰头顶的地方
const EYE := Vector3(0.0, 0.31, 4.5)     ## 眼睛在它前头多远、多高
const NEAR := 0.2

var window := Rect2(-153.0, 0.0, 150.0, 66.0)   ## 这块屏是玻璃上的哪一块（格子，y 朝上）
var clock := 0.0
var open_at := Vector2(0.0, 33.0)
var open_r := -20.0
var party := 0.0
var point_at := {}            ## 名字 -> 手指着玻璃上的哪一点（Vector2），没有就枕着胳膊
var alone := false             ## 还没碰上：TA 不在画面里
var me := "qing"
var _star: OmniLight3D
var _point := {}
var _aim := {}


func _init(p_left := "qing", p_right := "mei") -> void:
	shot = {
		"set": "res://scripts/world3d/roof3d.gd", "look": "childhood", "season": "summer", "minute": 1290.0, "night": 1.0,
		"figs": [
			{"name": "left", "role": p_left, "stage": "childhood", "season": "summer", "at": MID + Vector3(-1.5, 0.0, 0.0)},
			{"name": "right", "role": p_right, "stage": "childhood", "season": "summer", "at": MID + Vector3(1.5, 0.0, 0.0)},
		],
		"cam_from": [MID + EYE, MID], "cam_to": [MID + EYE, MID],
		"fov": 45.0, "period": 40.0, "sun": Vector3(0.5, 0.4, -0.8), "key": Vector3(0.35, -0.75, -0.55), "lift": 0.10,
		"extra": _platform, "figs_left": p_left,
	}


## 水泥台、两张对着铺的凉席、一盘蚊香、半个西瓜
func _platform(s: Node3D) -> void:
	var f := FLOOR
	s.bx("concrete", MID.x - 9.0, MID.x + 9.0, 0.0, f - 0.05, MID.z - 0.75, MID.z + 3.4)
	s.bx("tar", MID.x - 9.05, MID.x + 9.05, f - 0.05, f, MID.z - 0.8, MID.z + 3.4)
	s.bx("bamboo", MID.x - 2.15, MID.x + 2.15, f, f + 0.012, MID.z - 0.42, MID.z + 0.46)


func _build_set() -> void:
	super._build_set()
	for f: Person in figs:
		var bed := Node3D.new()
		root3d.add_child(bed)
		f.reparent(bed, false)
		f.position = Vector3.ZERO
		f.turn_speed = 100.0
		if f.bag != null and f.bag.node != null:
			f.bag.node.visible = false     # 躺下了，水壶搁一边（小满的书包缝在衣服上，挎着）
		f.bag = null
		f.posed = true
		f._shadow.visible = false      # 脚底下那团影子是站着的人用的
	_star = OmniLight3D.new()
	_star.light_color = Color("#FFF0C8")
	_star.omni_range = 3.2
	_star.omni_attenuation = 0.9
	_star.light_energy = 0.0
	root3d.add_child(_star)
	arrange(str(shot.figs_left))
	for b: Array in set3d.birds:   # 半夜的鸽子回窝了
		(b[0] as Node3D).visible = false
	if set3d.kite != null:      # 河边那只风筝收了：天上这只要两个人自己连
		set3d.kite.visible = false
		set3d._kite_line.visible = false


func _build_world(mobile: bool) -> void:
	super._build_world(mobile)
	sky.shader = SKY_SIDE


## 谁躺左边。碰指尖那一下才知道：谁按的是右边那条边，谁就在左边
func arrange(left_role: String) -> void:
	for n: String in ["left", "right"]:
		var role := left_role if n == "left" else ("mei" if left_role == "qing" else "qing")
		var f: Person = null
		for g: Person in figs:
			if g.role == role:
				f = g
		who[n] = f
		var bed: Node3D = f.get_parent()
		var up := Vector3.RIGHT if n == "left" else Vector3.LEFT   # 头朝着缝
		bed.basis = Basis(up.cross(Vector3.UP), up, Vector3.UP)
		bed.position = MID - up * (f.height * f.scale.y + 0.06) + Vector3(0.0, 0.17, 0.0)
		f.pose_fn = _lie.bind(n)
	sky.set_shader_parameter("left_col", P.role_color(left_role))
	sky.set_shader_parameter("right_col", P.role_color("mei" if left_role == "qing" else "qing"))


## 流星从头上过：光跟着它走，落在两个人脸上。at 是玻璃上的位置，z 是多亮；空着就暗下去
func shine(at: Variant) -> void:
	if _star == null:
		return
	if at is Vector3:
		_star.position = through(Vector2(at.x, at.y), EYE.z - 0.5)
		_star.light_energy = lerpf(_star.light_energy, at.z * 1.5, 0.3)
	else:
		_star.light_energy = lerpf(_star.light_energy, 0.0, 0.12)
	_star.visible = _star.light_energy > 0.02


## 举着的那只手在玻璃上哪儿（风筝线牵在这儿）
func hand_on_glass(n: String) -> Vector2:
	var f: Person = who.get(n)
	if f == null:
		return Vector2.ZERO
	var hand: Node3D = f.j.hand_r if n == "left" else f.j.hand_l
	return on_glass(hand.to_global(Vector3.DOWN * float(f._spec.hand) * 0.9))


func _place_camera(_u: float) -> void:
	for f: Person in figs:
		f.visible = not alone or f.role == me
	cam.position = MID + EYE
	cam.basis = Basis()
	var k := NEAR / REACH
	var mid := window.get_center() - Vector2(0.0, HORIZON)
	cam.set_frustum(window.size.y * k, mid * k, NEAR, 900.0)
	for kv: Array in [["reach", REACH], ["horizon_y", HORIZON], ["clock", clock], ["open_at", open_at], ["open_r", open_r], ["party", party], ["px_u", window.size.y / maxf(vp.size.y, 1.0)]]:
		sky.set_shader_parameter(kv[0], kv[1])


## 玻璃上的一点，往里走到离眼睛 depth 米的那一层
func through(u: Vector2, depth: float) -> Vector3:
	return MID + EYE + Vector3(u.x, u.y - HORIZON, -REACH) / REACH * depth


## 世界里的一点落在玻璃上哪儿
func on_glass(at: Vector3) -> Vector2:
	var d := at - (MID + EYE)
	return Vector2(d.x, d.y) / maxf(-d.z, 0.01) * REACH + Vector2(0.0, HORIZON)


## 躺着：两条腿一条支着、一条搭在上头，靠外的胳膊枕在脑袋底下，靠里的那只手指着天
func _lie(f: Person, p: Dictionary, n: String) -> void:
	for k: String in ["hips", "spine", "chest", "neck", "head", "sh_l", "sh_r", "el_l", "el_r", "th_l", "th_r", "kn_l", "kn_r", "an_l", "an_r", "hand_l", "hand_r", "cl_l", "cl_r", "ft_l", "ft_r"]:
		p[k] = Vector3.ZERO
	p.x = 0.0
	p.y = 0.0
	p.z = 0.0
	p.yaw = 0.0
	var a := clock + (0.0 if n == "left" else 2.1)
	var near := 1.0 if n == "left" else -1.0        # 靠镜头的是哪一边的手脚：1 左
	var nk := "l" if near > 0.0 else "r"
	var fr := "r" if near > 0.0 else "l"
	p.chest = Vector3(0.06 + 0.02 * sin(a * 1.5), 0.0, 0.0)
	p.neck = Vector3(0.16, -near * 0.10, 0.0)
	if f.role == "qing":        # 一条腿支着，一条搭在膝盖上，脚一翘一翘
		p["th_" + fr] = Vector3(-0.98, 0.0, 0.0)
		p["kn_" + fr] = Vector3(1.98, 0.0, 0.0)
		p["an_" + fr] = Vector3(0.55, 0.0, 0.0)
		p["th_" + nk] = Vector3(-1.46, near * 0.10, -near * 0.20)
		p["kn_" + nk] = Vector3(1.50, 0.0, 0.0)
		p["an_" + nk] = Vector3(-0.15 + 0.22 * sin(a * 2.3), 0.0, 0.0)
	else:                       # 两只脚搭着，脚尖一点一点
		p["th_" + fr] = Vector3(-0.10, 0.0, 0.0)
		p["kn_" + fr] = Vector3(0.16, 0.0, 0.0)
		p["th_" + nk] = Vector3(-0.26, 0.0, -near * 0.15)
		p["kn_" + nk] = Vector3(0.24, 0.0, 0.0)
		p["an_" + nk] = Vector3(0.10 + 0.16 * sin(a * 1.9), 0.0, 0.0)
	var h := f.height
	# 靠镜头的那只手搁在肚子上
	f._hand(p, near, Vector3(near * 0.02, h * 0.60, h * 0.115), Vector3(-near * 0.9, -0.35, 0.05), Vector3(0.0, 0.0, -1.0), Vector3(near * 1.0, -0.5, 0.1), "palm", "drape")
	var to: Variant = point_at.get(n)
	var k: float = _point.get(n, 0.0)
	k = move_toward(k, 1.0 if to is Vector2 else 0.0, f.get_process_delta_time() * 3.5)
	_point[n] = k
	if to is Vector2:
		_aim[n] = to
	# 靠里的那只：指着天，不指的时候枕在脑袋底下
	var sh := Vector3(-near * h * 0.10, h * 0.76, 0.0)
	var rest := Vector3(-near * h * 0.17, h * 0.87, -h * 0.035)
	var at := rest
	var fd := Vector3(near * 0.8, 0.5, 0.2)
	if k > 0.0:
		var far: Vector3 = (f.j.root as Node3D).global_transform.affine_inverse() * through(_aim.get(n, Vector2.ZERO), EYE.z + 0.15)
		var dir := (far - sh).normalized()
		var e := smoothstep(0.0, 1.0, k)
		at = rest.lerp(sh + dir * h * 0.36, e) + Vector3(-near * 0.12, 0.0, 0.10) * sin(e * PI)
		fd = fd.slerp(dir, e)
	f._hand(p, -near, at, fd, Vector3(0.0, 0.5, 1.0).slerp(Vector3(0.0, -0.4, -1.0), k), Vector3(-near, -0.3, 0.2), "palm", "point" if k > 0.6 else "drape")
	p.smile = 0.55
	p.open = 0.10
	p.brow_up = 0.35
	p.happy = 0.0
	p.look = Vector2(0.0, 0.15)
