extends "res://scripts/duet/duo_set.gd"
## 「共一把伞」背后的那条街（street3d.gd，傍晚下着大雨）：镜头在两个人前头倒着走，水坑从脚底下迎上来，汽车从后头超过去。
## 小满走马路那边（画面左），阿蘅走铺子那边（画面右），两台机器上一个样。走到茶社檐下，镜头凑近了看谁湿成什么样。

const Umbrella := preload("res://scripts/world3d/shared_umbrella.gd")

const X0 := 3.0                ## 从哪儿走起；走完正好到茶社檐下
const LANES := [0.28, 0.72, 1.14]   ## 三条道，两个人的正当中（铺子跟前、当中、马路边）
const GAP := 0.62              ## 两个人隔多远
const DOOR_X := 2.4              ## 到了檐下那一下是切过去的：再往里让两步，站在茶社灯底下
const DOOR_Z := -0.35
const ROAD_Z := 3.3
const CANOPY := 0.74           ## 伞面缩一点，偏一偏就遮不住另一个
const HEAD := 2.70             ## 伞顶多高

var me := "qing"
var holder := "qing"
var pos := 0.0
var pace := 0.82
var lane := 1
var lean := 0.0                ## 伞偏到哪儿：-1 马路那边，1 铺子那边
var phase := "walk"
var wet := {"qing": 0.0, "mei": 0.0}
var pushed := 0.0              ## 刚推了一把伞
var hop := 0.0                 ## 踩着水坑了
var blink := 0.0
var door_t := 0.0

var _z := LANES[1] as float
var _lean := 0.0
var _um: Node3D
var _spin := 0.0               ## 转伞：还差多少转到位
var _car: Node3D
var _car_t := -1.0
var _lamp: OmniLight3D
var _puddles: Array = []
var _hop_side := 1.0


func _init(p_me := "qing", p_season := "") -> void:
	me = p_me
	var here := Vector3(X0, 1.2, 0.2)
	shot = {
		"set": "res://scripts/world3d/street3d.gd", "look": "young", "season": p_season if p_season != "" else "autumn", "minute": 1140.0, "night": 0.7, "weather": "rain",
		"figs": [
			{"name": "qing", "role": "qing", "stage": "middle", "season": p_season, "at": here, "yaw": PI / 2.0},
			{"name": "mei", "role": "mei", "stage": "middle", "season": p_season, "at": here, "yaw": PI / 2.0},
		],
		"cam_from": [here + Vector3(6, 1, 0), here], "cam_to": [here + Vector3(6, 1, 0), here],
		"extra": _far_side, "fov": 36.0, "sun": Vector3(-0.6, 0.2, -0.6), "key": Vector3(-0.6, -0.5, -0.3), "lift": 0.0,
	}


func _build_set() -> void:
	super._build_set()
	for kv: Array in set3d._season_nodes:   # 当街停着的货车挡道：收了
		var box := _bounds(kv[0])
		if box.get_center().z > 0.1:
			(kv[0] as Node3D).visible = false
	_um = Umbrella.new()
	root3d.add_child(_um)
	_um.crown.scale = Vector3(CANOPY, 0.9, CANOPY)
	_lamp = OmniLight3D.new()    # 路灯照不匀的地方，跟着走的一盏暖光（店里漏出来的）
	_lamp.light_color = Color("#FFCF96")
	_lamp.omni_range = 6.0
	_lamp.omni_attenuation = 0.8
	_lamp.light_energy = 1.5
	root3d.add_child(_lamp)
	_car = Node3D.new()
	root3d.add_child(_car)
	set3d._begin()
	_build_car()
	set3d._commit(_car)
	for k in 8:   # 灯头亮着，倒影在湿马路上拖一长条
		var lx := -8.0 + k * 6.5
		var bulb := _disc(0.22, 0.16, Color("#FFE2A0"), 0.0, Vector3(lx, 4.12, 6.1))
		root3d.add_child(bulb)
		for j in 5:
			root3d.add_child(_disc(0.10 + 0.05 * (j % 2), 0.20 - 0.025 * j, Color("#D9975A").lerp(Color("#3A3A5C"), j / 5.0), 0.0, Vector3(lx + 0.05 * sin(j * 2.4), -0.145, 5.6 - j * 0.62)))
	for z: float in [-0.62, 0.62]:
		var l := OmniLight3D.new()
		l.light_color = Color("#FFF0C8")
		l.omni_range = 5.0
		l.light_energy = 1.6
		l.position = Vector3(2.9, 0.7, z)
		_car.add_child(l)
	_car.visible = false
	for r: String in ["qing", "mei"]:
		var f: Person = who[r]
		f.pose_fn = _pose
		f.phase = 0.0 if r == "qing" else 0.5


## 一辆老夏利，头朝 +X
func _build_car() -> void:
	var red := Color("#A83A32")
	set3d.bx("goods", -1.9, 1.95, 0.22, 0.78, -0.78, 0.78, red)
	set3d.bx("goods", -1.2, 0.95, 0.78, 1.30, -0.68, 0.68, red.darkened(0.12))
	set3d.bx("rubber", -1.12, 0.87, 0.84, 1.22, -0.70, 0.70)
	set3d.bx("rubber", 0.955, 0.965, 0.84, 1.22, -0.60, 0.60)
	for x: float in [-1.2, 1.2]:
		for z: float in [-0.74, 0.74]:
			set3d.tube("rubber", PackedVector3Array([Vector3(x, 0.30, z - 0.06), Vector3(x, 0.30, z + 0.06)]), 0.30, 16)
	for z: float in [-0.55, 0.55]:
		set3d.bx("paper", 1.95, 1.97, 0.48, 0.64, z - 0.14, z + 0.14, Color("#FFF4CC"))


## 马路对面：本来那张图上是空的（平时镜头不往那边看）。一排灰楼，亮着几格窗
func _far_side(s3: Node3D) -> void:
	s3.bx("pavers", -14.0, 44.0, -0.2, 0.0, 6.6, 8.0)
	var x := -14.0
	var i := 0
	while x < 44.0:
		var w := 5.0 + fmod(i * 2.3, 3.0)
		var h := 5.6 + fmod(i * 3.7, 4.0)
		s3.bx("brick_grey" if i % 3 else "brick", x, x + w - 0.3, 0.0, h, 8.0, 12.0)
		var y := 1.0
		while y < h - 1.2:
			var wx := x + 0.6
			while wx < x + w - 1.4:
				var lit := sin(wx * 7.1 + y * 13.7) > 0.05
				s3.bx("goods", wx, wx + 0.8, y, y + 1.1, 7.94, 8.0, Color("#FFC77E") if lit else Color("#39415F"))
				s3.bx("goods", wx + 0.37, wx + 0.43, y, y + 1.1, 7.92, 7.94, Color("#2B2A33"))
				wx += 1.5
			y += 2.0
		x += w
		i += 1
	for k in 20:   # 茶社戏台的幕本来是发亮的一整片，贴这么近看太扎眼：蒙一层打褶的红布
		var red := Color("#8E3128") if k % 2 else Color("#6E2422")
		var fold := 0.03 * (k % 2)
		var cz := -4.88 + k * 0.152
		s3.bx("goods", 32.60, 32.64 + fold, 0.32, 2.62, cz, cz + 0.152, red)
		s3.bx("goods", 34.05, 34.08 + fold, 0.32, 2.62, cz, cz + 0.152, red)
		var cx := 32.62 + k * 0.071
		s3.bx("goods", cx, cx + 0.071, 0.32, 2.62, -4.88, -4.85 + fold, red)
	for k in 8:   # 对面一溜路灯
		var lx := -8.0 + k * 6.5
		s3.bx("metal", lx - 0.05, lx + 0.05, 0.0, 4.2, 6.8, 6.9)
		s3.bx("metal", lx - 0.04, lx + 0.04, 4.15, 4.22, 6.1, 6.9)


func _bounds(n: Node) -> AABB:
	var out := AABB()
	for mi: Node in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		out = b if out.size == Vector3.ZERO else out.merge(b)
	return out


## 路上的水坑：服务器说在哪儿就摆在哪儿
func lay(way: Array) -> void:
	for p: Dictionary in _puddles:
		(p.node as Node3D).queue_free()
	_puddles.clear()
	for w: Dictionary in way:
		if w.get("car") == true:
			continue
		for l: Variant in w.get("at", []):
			_puddles.append(_puddle(float(w.x) / 100.0, LANES[int(l)]))


func _puddle(x: float, z: float) -> Dictionary:
	var n := Node3D.new()
	n.position = Vector3(X0 + x, 0.012, z)
	root3d.add_child(n)
	var seedy := sin(x * 12.9 + z * 78.2) * 0.5 + 0.5
	for k in 3:   # 三个椭圆叠成一摊，边上一圈天光
		var a := seedy * 6.0 + k * 2.1
		var o := Vector3(cos(a) * 0.17, 0.0, sin(a) * 0.05)
		var rx := 0.30 - 0.05 * k
		n.add_child(_disc(rx + 0.022, rx * 0.62 + 0.022, Color("#7C8CC0"), 0.0, o))
		n.add_child(_disc(rx, rx * 0.62, Color("#232B4C"), 0.006, o))
	n.add_child(_disc(0.15, 0.03, Color("#E9A862"), 0.012, Vector3(0.05, 0, -0.05)))
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.105
	tm.outer_radius = 0.12
	tm.rings = 20
	tm.ring_segments = 4
	ring.mesh = tm
	ring.material_override = _flat(Color("#8FA0CF"))
	ring.position.y = 0.012
	n.add_child(ring)
	return {"node": n, "ring": ring, "off": seedy}


func _disc(rx: float, rz: float, c: Color, y: float, at := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.004
	cm.radial_segments = 28
	mi.mesh = cm
	mi.scale = Vector3(rx, 1.0, rz)
	mi.position = at + Vector3(0, y, 0)
	mi.material_override = _flat(c)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m


## 一辆车从后头开过来，secs 秒以后到跟前
func drive(secs: float) -> void:
	_car_t = -secs
	_car.visible = true


func _side(r: String) -> float:   # 离路近的那边是 +Z
	return 1.0 if r == "qing" else -1.0


## 两个人正当中，走到哪儿了
func middle() -> Vector3:
	return Vector3(X0 + pos + (DOOR_X if phase == "door" else 0.0), 0.0, _z)


## 举伞的把伞转了半圈
func spin(to: float) -> void:
	_spin += PI * to


func _process(delta: float) -> void:
	_spin = lerpf(_spin, 0.0, 1.0 - exp(-7.0 * delta))
	blink = maxf(0.0, blink - delta * 3.0)
	pushed = maxf(0.0, pushed - delta * 2.2)
	hop = maxf(0.0, hop - delta * 2.4)
	_lean = lerpf(_lean, lean, 1.0 - exp(-9.0 * delta))
	var going := phase == "walk" or phase == "run"
	var v := 0.0 if not going else (3.0 if phase == "run" else pace)
	var to: float = DOOR_Z if phase == "door" else (LANES[1] if phase == "run" else LANES[lane])
	_z = lerpf(_z, to, 1.0 - exp(-(5.0 if phase != "door" else 20.0) * delta))
	if not going:   # 站久了会看表、伸懒腰：檐下这几秒里别冒出来
		for f: Person in figs:
			f._since = minf(f._since, 1.2)
	if phase == "door":
		door_t += delta
	for r: String in ["qing", "mei"]:
		var f: Person = who[r]
		f.walking = going
		f.heading = 0.0
		f.speed = v / f.scale.x
		if going:
			f.phase = fmod(f.phase + v * delta / (f._stride_len() * f.scale.x), 1.0)
		f.position = middle() + Vector3(0.0, 0.0, _side(r) * GAP / 2.0)
		f.aim = PI / 2.0 if phase != "door" else PI / 2.0 + _side(r) * 0.62
	_faces()
	_lamp.position = middle() + Vector3(1.6, 2.5, -0.5)
	for p: Dictionary in _puddles:
		var u := fmod(t * 0.9 + float(p.off) * 3.0, 1.0)
		(p.ring as Node3D).scale = Vector3(1.0 + 1.9 * u, 1.0, 0.8 + 1.2 * u)
		(p.ring as Node3D).visible = u < 0.85
	if _car.visible:
		_car_t += delta
		_car.position = Vector3(X0 + pos + _car_t * 10.0 - 0.6, -0.16, ROAD_Z)
		if _car_t > 1.6:
			_car.visible = false
	_place_umbrella()
	super._process(delta)


func _grip() -> Vector3:
	return middle() + Vector3(0.26, 1.52, _side(holder) * 0.13 - _lean * 0.06)


func _place_umbrella() -> void:
	_um.visible = phase == "walk" or phase == "swap"
	if not _um.visible:
		return
	var sway := 0.02 * sin(t * 3.1)
	var top := middle() + Vector3(0.10, HEAD - 0.05 * absf(_lean), -_lean * 0.50 + sway)
	_um.crown.position = top
	_um.crown.basis = (Basis.from_euler(Vector3(-_lean * 0.30 + sway, 0.0, -0.10)) * Basis(Vector3.UP, _spin)).scaled_local(Vector3(CANOPY, 0.9, CANOPY))
	var palm := _grip()
	var axis := top - palm
	_um.shaft.transform = Transform3D(Basis(Quaternion(Vector3.UP, axis.normalized())).scaled_local(Vector3(1, axis.length(), 1)), palm)


func _faces() -> void:
	for r: String in ["qing", "mei"]:
		var f: Person = who[r]
		var inward := -_side(r)      # 往对方那边：小满往左（+），阿蘅往右（-）……人朝 +X，左手边是 -Z
		var to := 1.0 if inward < 0.0 else -1.0
		if phase == "run":
			f.feel = {"smile": 1.0, "happy": 0.8, "open": 0.8}
			f.head_to = Vector3(-0.1, to * 0.25, 0.0)
		elif phase == "door":
			var wetter: bool = float(wet[r]) > float(wet["mei" if r == "qing" else "qing"]) + 0.12
			var late := door_t > 1.4
			f.head_to = Vector3(0.12 if late and not wetter else 0.0, to * (0.45 if late else 0.1), to * 0.05)
			f.feel = {"smile": 0.9, "happy": 0.6} if wetter else ({"smile": 0.15, "brow_up": 1.0, "brow_knit": 0.4, "flush": 0.8} if late else {"smile": 0.4})
		elif hop > 0.0:
			f.feel = {"open": 0.8, "brow_up": 1.0, "wide": 0.7, "smile": 0.2}
			f.head_to = Vector3(0.35, 0.0, 0.0)
		elif pushed > 0.0:
			f.feel = {"smile": 0.6, "brow_knit": 0.4, "open": 0.3} if r != holder else {"smile": 0.8, "brow_up": 0.6}
			f.head_to = Vector3(0.0, to * 0.5, 0.0)
		else:
			f.feel = {"smile": 0.5}
			f.head_to = Vector3(0.10, to * 0.12, 0.0) if r == holder else Vector3(0.24, to * 0.05, 0.0)


## 举伞的里手攥着伞把；另一个推伞的时候也伸手；跑起来各抬一只手挡在头上
func _pose(f: Person, p: Dictionary) -> void:
	var r := "qing" if f == who.qing else "mei"
	var sg := 1.0 if r == "qing" else -1.0   # 靠里的那只手
	var inv := (f.j.root as Node3D).global_transform.affine_inverse()
	if phase == "run":   # 里手牵着，外手横在额头前头挡雨
		var up := Vector3(0.0, 0.05 * sin(t * 9.0), 0.0)
		f._hand(p, sg, inv * (middle() + Vector3(0.06, 1.12, _side(r) * 0.02) + up), Vector3(sg * 0.35, -0.75, 0.5), Vector3(sg, 0.1, 0.0), Vector3(-sg * 0.3, -0.3, -1.0), "palm", "hold", 1.0)
		f._hand(p, -sg, Vector3(-sg * 0.02, 1.62, 0.20), Vector3(sg, 0.12, 0.05), Vector3(0, -1, 0.15), Vector3(-sg, -0.7, 0.5), "palm", "flat", 1.0)
		return
	if phase == "door":
		f._hand(p, -sg, Vector3(-sg * 0.21, 0.79, 0.03), Vector3(0, -1, 0.15), Vector3(sg, 0, 0.1), Vector3(-sg * 0.1, 0.0, -1), "palm", "relax", 1.0)
		if float(wet[r]) + 0.12 < float(wet["mei" if r == "qing" else "qing"]) and door_t > 1.4:   # 干的那个伸手去摸湿的肩膀
			var o: Person = who["mei" if r == "qing" else "qing"]
			f._hand(p, sg, inv * (o.position + Vector3(0.02, 1.62, _side(r) * 0.20)), Vector3(sg * 0.7, 0.1, 0.7), Vector3(0, -1, 0), Vector3(-sg * 0.2, -1, -0.2), "palm", "flat", clampf((door_t - 1.4) * 2.0, 0.0, 1.0))
		return
	if r == holder:
		f._hand(p, sg, inv * _grip(), Vector3(sg * 0.75, 0.15, 0.65), Vector3(sg * 0.6, 0.0, -0.5), Vector3(-sg * 0.35, -1.0, -0.1), "palm", "hold", 1.0)
	elif pushed > 0.0:
		f._hand(p, sg, inv * (_grip() + Vector3(0.0, 0.14, 0.0)), Vector3(sg * 0.6, 0.5, 0.6), Vector3(sg, 0.0, 0.2), Vector3(-sg * 0.3, -1.0, -0.1), "palm", "flat", clampf(pushed * 2.5, 0.0, 1.0))


func _place_camera(_u: float) -> void:
	var m := Vector3(X0 + pos, 0.0, lerpf(0.18, _z, 0.35))
	var from: Vector3
	var look: Vector3
	cam.fov = 37.0
	if phase == "door":
		var k := smoothstep(0.0, 2.4, door_t)
		m = middle()
		from = m + Vector3(3.3 - 0.7 * k, 1.75, 0.75)
		look = m + Vector3(0.0, 1.42 + 0.06 * k, 0.0)
	elif phase == "run":
		from = m + Vector3(4.6, 1.2, 0.9)
		look = m + Vector3(0.0, 1.15, 0.0)
		from += Vector3(0, sin(t * 21.0), cos(t * 17.0)) * 0.02
	else:
		from = m + Vector3(4.7, 1.95, 0.62)
		look = m + Vector3(0.0, 1.22, -0.10)
	from += Vector3(0.0, sin(t * 1.8) * 0.012, sin(t * 0.9) * 0.012)
	cam.look_at_from_position(from, look, Vector3.UP)
