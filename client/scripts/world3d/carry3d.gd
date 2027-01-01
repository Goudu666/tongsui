extends RefCounted
## 随身带的东西：少年小满的书包、中年小满的公文包、中年阿蘅臂弯里的挎包、老年阿蘅拎的布兜；
## 另外六个人挎在身上、背在背后的（"worn"）样子和带子在 bags3d.gd：书包、水壶、画筒、吉他、帆布包、马扎。
## 涂黑了也认得出谁是谁，一半靠站姿，一半靠它们（docs/MOTION.md「涂黑了也认得出」，用 tools/shots/silhouette.gd 量）。
## 在外头站着、走着才带；进了屋、手上有活、撑着伞就不带。做表情、演对手戏的时候搁在脚边，完了再拎起来。
## 手里的东西跟着演员的左右镜像走：转个身，包就从身前倒到另一只手上。
const Kit := preload("res://scripts/world3d/kit3d.gd")
const Bags := preload("res://scripts/world3d/bags3d.gd")
const Ware := preload("res://scripts/world3d/ware3d.gd")
const Friend := preload("res://scripts/world3d/friend3d.gd")

## 谁带什么。arm 是演员的哪只手（按脸朝右写，和 acting3d.gd 一样）；at 拎在手里还是挎在臂弯；stands 是带着它的时候会换的站法
const OF := {
	"qing_teen": {"kind": "pack"},
	"qing_middle": {"kind": "case", "arm": "r", "at": "hand", "stands": ["wide", "lapel", "prop"]},
	"mei_middle": {"kind": "tote", "arm": "r", "at": "elbow", "stands": ["ease_l", "prop"]},
	"mei_old": {"kind": "sack", "arm": "l", "at": "hand", "stands": ["stoop", "rest"]},
	"qing_childhood": {"kind": "worn"},
	"mei_childhood": {"kind": "worn"},
	"mei_teen": {"kind": "worn"},
	"qing_young": {"kind": "worn"},
	"mei_young": {"kind": "worn"},
	"qing_old": {"kind": "worn"},
}
## 街坊朋友手里的（friend3d.gd）：一眼看得出是干什么的。望着街景也拎着，两只手都有活才不带
const FRIEND := {
	"duan": {"kind": "kit", "arm": "r", "at": "hand", "friend": true},
	"ding": {"kind": "angler", "arm": "r", "at": "hand", "friend": true},
	"he": {"kind": "clipper", "arm": "r", "at": "hand", "friend": true},
	"bai": {"kind": "paint", "arm": "r", "at": "hand", "friend": true},
}
## 富贵、清贫各是什么颜色：[包身, 提手和扣子]
const PAINT := {
	"pack": {"": ["#77804F", "#434A30"], "rich": ["#33353F", "#C99A4B"], "poor": ["#6B7257", "#4C5140"]},
	"case": {"": ["#6B4229", "#C99A4B"], "rich": ["#2E2429", "#D8B25A"], "poor": ["#4E5964", "#30363D"]},
	"tote": {"": ["#8E3340", "#5C2029"], "rich": ["#2E2A35", "#D8B25A"], "poor": ["#B98C58", "#7D5730"]},
	"kit": {"": ["#C4483C", "#3A3A42"]},
	"angler": {"": ["#A9763F", "#3E6B62"]},
	"clipper": {"": ["#C9CDD4", "#2B2A33"]},
	"paint": {"": ["#D8D3C6", "#8A8D94"]},
	"sack": {"": ["#3F6078", "#2C4456"], "rich": ["#5A3A48", "#C99A4B"], "poor": ["#5F7480", "#43545E"]},
}
## 书包带让手拽着的那一点（胸口坐标，按身高算，x 往外）。acting_teen3d.gd 的 _strap 把手放在这儿
const GRIP := Vector3(0.080, 0.046, 0.131)
const DOWN_T := 0.32      ## 搁下、拎起要多久
const SWAP_T := 0.42      ## 倒手要多久

var f: Node3D
var kind := ""
var node: Node3D
var _own: Dictionary
var _side := 0.0          ## 在哪只手上：+1 左手，-1 右手，半道上是倒手
var _down := 0.0          ## 搁在地上几分
var _hang := Vector2.ZERO ## 包荡着：往前后、往左右各歪多少
var _hang_v := Vector2.ZERO
var _straps: Array = []   ## 书包带：一边两根 [贴着的, 拽起来的]
var _was := Vector3.INF
var _worn: RefCounted     ## 挎着、背着的那件（bags3d.gd）


## 这个人有没有随身的东西，没有就是 null
static func of(figure: Node3D) -> RefCounted:
	var own := _own_of(figure)
	return new(figure) if not own.is_empty() and (own.kind != "worn" or Bags.fits(figure)) else null


static func _own_of(figure: Node3D) -> Dictionary:
	var who := Friend.face(str(figure.look.get("model", ""))).get_slice("_", 0)
	return OF.get("%s_%s" % [figure.role, figure.stage], {}) if who == "" else FRIEND.get(who, {})


func _init(figure: Node3D) -> void:
	f = figure
	_own = _own_of(f)
	kind = _own.kind


## 这会儿带不带着
func out() -> bool:
	return not f.asleep and (f.loop == "" or f.loop == "gaze" and _own.has("friend") or f.resting and kind != "pack") and not f.umbrella and f.umbrella_side == 0 and not f.posed and not bool(f.air.get("inside", false))


## 手里真拎着（书包背在背上，不占手）
func holding() -> bool:
	return _own.has("arm") and out() and f.emote == "" and not aside()


## 该搁在脚边了：演对手戏，坐下歇着，或者背着琴蹲下去（琴比人还高，背着蹲会横着杵出来）
func aside() -> bool:
	return f.duet != "" or f.resting and not f.walking or _long() and not f.walking and float(f._pose.get("squat", 0.0)) > 0.25


func _long() -> bool:
	return _own.kind == "worn" and Bags.OF.get("%s_%s" % [f.role, f.stage], "") == "guitar"


## 占着的是演员的哪只手
func arm() -> String:
	return _own.get("arm", "")


## 背着大件的时候演不了的：抱后脑勺，左手正撞在琴头上
func clashes(what: String) -> bool:
	return what == "nape" and out() and _long()


func stands() -> Array:
	return _own.get("stands", [])


## 走着、跑着的时候，拎包的那只手不大甩，挎包的那只小臂端着
func pose(p: Dictionary, dir: int) -> void:
	if not holding() or not f.walking and not _own.has("friend"):
		return
	var sg := _want(dir)
	var n := "l" if sg > 0.0 else "r"
	f._free_arm(p, sg)
	var sw: float = (p["sh_" + n] as Vector3).x if f.walking else 0.0
	if _own.get("at", "") == "elbow":
		p["sh_" + n] = Vector3(-0.10 + 0.10 * clampf(sw, -1.0, 1.0), 0.0, sg * 0.20)
		p["el_" + n] = Vector3(-2.05, 0.0, 0.0)
		p["hand_" + n] = Vector3(0.25, -sg * 0.9, 0.0)
		p["grip_" + n] = "hold"
	else:
		p["sh_" + n] = Vector3(0.02 + 0.22 * clampf(sw, -1.0, 1.0), 0.0, sg * 0.19)
		p["el_" + n] = Vector3(-0.12, 0.0, 0.0)
		p["hand_" + n] = Vector3(0.0, -sg * 0.25, 0.0)
		p["grip_" + n] = "hold"


## 人摆好了再放东西
func place(delta: float, dir: int) -> void:
	var on := out()
	if kind == "worn":
		if _worn == null and on:
			_worn = Bags.wear(f, f._line_mat(false, 0.7))
			node = _worn.body
			_down = 1.0 if aside() else 0.0
		if _worn != null:
			_worn.shown = on
			# 演对手戏（抱一下、拉手转圈）的时候搁在脚边，不然对方的胳膊穿进琴包里
			_down = move_toward(_down, 1.0 if aside() else 0.0, delta / DOWN_T)
			_worn.step(delta, smoothstep(0.0, 1.0, _down))
			_worn.body.visible = on and not (f.tidy and _down > 0.0)
		return
	if node == null:
		if not on:
			return
		_build()
	node.visible = on and not (f.tidy and f.duet != "")
	if not on:
		_was = Vector3.INF
		return
	if kind == "pack":
		_tug()
		return
	var want := _want(dir)
	if _was == Vector3.INF:
		_side = want
		_down = 0.0 if holding() else 1.0
	_side = move_toward(_side, want, 2.0 * delta / SWAP_T)
	_down = move_toward(_down, 0.0 if holding() else 1.0, delta / DOWN_T)
	var u := smoothstep(-1.0, 1.0, _side)
	var at: Vector3 = _hold(-1.0).lerp(_hold(1.0), u)
	at.z += 4.0 * u * (1.0 - u) * 0.10 * f.height          # 倒手从身前过
	var lay := smoothstep(0.0, 1.0, _down)
	var spot := Vector3(want * (float(f._spec.hip_half) * 2.4 + 0.05 * f.height), float(node.get_meta("tall")), (0.25 if f.resting else 0.03) * f.height)
	at = at.lerp(spot, lay)
	# 荡：手往哪边走，包就往后拖着
	if _was != Vector3.INF and delta > 0.0:
		var v := (at - _was) / delta
		var push := Vector2(-v.z, v.x) * 0.10
		if f.walking:
			push.x += 0.10 * sin(f.phase * TAU)
		push = push.limit_length(0.35) * (1.0 - lay)
		_hang_v += ((push - _hang) * 60.0 - _hang_v * 7.0) * minf(delta, 0.05)
		_hang += _hang_v * minf(delta, 0.05)
	_was = at
	node.position = at
	node.rotation = Vector3(_hang.x, 0.0, _hang.y)


## 东西在哪一边：+1 左手。脸朝左的时候整个镜像
func _want(dir: int) -> float:
	return (1.0 if _own.arm == "l" else -1.0) * dir


## 这一边攥着（挎着）的那一点，root 坐标
func _hold(sg: float) -> Vector3:
	var n := "l" if sg > 0.0 else "r"
	if _own.get("at", "") == "elbow":
		var el: Vector3 = f._rel(f.j["el_" + n]).origin
		var wr: Vector3 = f._rel(f.j["hand_" + n]).origin
		return el.lerp(wr, 0.30) + Vector3(0.0, float(f._spec.arm_r) * 0.9, 0.0)
	var of: Vector3 = f.hand_at("grip")
	return f._rel(f.j["hand_" + n]) * (Vector3(of.x * -sg, of.y, of.z) * float(f._spec.hand)) + Vector3(sg * float(node.get_meta("out", 0.0)), 0.0, 0.0)


# ======================================================================
# 搭东西。原点是手攥着的地方，单位是身高
# ======================================================================

func _build() -> void:
	var means := str(f.look.get("season", "")).get_slice("_", 0)
	var paint: Array = PAINT[kind].get(means, PAINT[kind][""])
	var body: ShaderMaterial = f._toon(Color(paint[0]))
	var trim: ShaderMaterial = f._toon(Color(paint[1]))
	node = Node3D.new()
	node.name = "carry"
	(f.j.chest if kind == "pack" else f.j.root).add_child(node)
	call("_build_" + kind, body, trim, f.height, means)
	if _own.has("friend"):
		Ware._fuse(f, node)      # 五六个零件焊成一张，少画几遍
	f._layers(node)


func _rings(list: Array, H: float) -> Array:
	return list.map(func(q: Array) -> Array: return [q[0] * H, q[1] * H, q[2] * H])


func _pts(list: Array, H: float) -> PackedVector3Array:
	var out_ := PackedVector3Array()
	for v: Vector3 in list:
		out_.append(v * H)
	return out_


## 双肩包：贴着后背，两根扁带子翻过肩头、顺着胸口下来，从胳肢窝底下绕回包底。
## 带子的走法是照少年小满几身衣服的面量出来的（胸口坐标，按身高算）
func _build_pack(body: Material, trim: Material, H: float, _means: String) -> void:
	var at := Vector3(0, 0.050, -0.092)
	var big := Vector3(0.094, 0.112, 0.050)
	f._mesh(node, _pouch(big * H, 0.46), body, at * H)
	f._mesh(node, _pouch(Vector3(0.076, 0.046, 0.017) * H, 0.40), body, (at + Vector3(0, -0.052, -0.052)) * H)
	for sg: float in [-1.0, 1.0]:      # 两边的水壶兜，敞着口
		f._mesh(node, _pouch(Vector3(0.011, 0.043, 0.030) * H, 0.55, 12, 6), body, (at + Vector3(sg * 0.094, -0.050, -0.002)) * H)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 包底一圈厚料子，前片和侧片接缝上压一道滚边
	_skin_into(st, big * 1.045, 0.46, -PI / 2.0, -0.62, 5, at, H)
	for sg: float in [-1.0, 1.0]:
		var seam := PackedVector3Array()
		for i in 15:
			seam.append((_shell(big * 1.004, 0.46, lerpf(-0.62, 1.38, i / 14.0), PI + sg * 0.66) + at) * H)
		Kit.tube_into(st, seam, 0.0017 * H, 4)
	# 拉链顺着包口拱过去，前兜一道横的，顶上一个提手
	Kit.tube_into(st, _curve([Vector3(-0.0965, -0.010, -0.016), Vector3(-0.0905, 0.062, -0.018), Vector3(-0.0700, 0.101, -0.018), Vector3(0, 0.1125, -0.018), Vector3(0.0700, 0.101, -0.018), Vector3(0.0905, 0.062, -0.018), Vector3(0.0965, -0.010, -0.016)], at, H, 28), 0.0032 * H, 5)
	Kit.tube_into(st, _curve([Vector3(-0.074, -0.026, -0.060), Vector3(-0.040, -0.022, -0.070), Vector3(0.040, -0.022, -0.070), Vector3(0.074, -0.026, -0.060)], at, H, 12), 0.0030 * H, 5)
	Kit.tube_into(st, _curve([Vector3(-0.020, 0.106, 0.026), Vector3(-0.016, 0.130, 0.026), Vector3(0.016, 0.130, 0.026), Vector3(0.020, 0.106, 0.026)], at, H, 12), 0.0042 * H, 5)
	for sg: float in [-1.0, 1.0]:
		# 水壶兜的松紧口；勒住包身两侧的织带；肩带底下缝在包角上的三角片
		Kit.tube_into(st, _curve([Vector3(0.094 * sg, -0.014, 0.024), Vector3(0.1035 * sg, -0.016, 0.0), Vector3(0.094 * sg, -0.014, -0.028)], at, H, 6), 0.0026 * H, 4)
		_strip_into(st, _curve([Vector3(0.094 * sg, 0.040, 0.030), Vector3(0.0975 * sg, 0.038, 0.0), Vector3(0.090 * sg, 0.036, -0.036), Vector3(0.064 * sg, 0.034, -0.0505)], at, H, 8), 0.0052 * H, at * H)
		_strip_into(st, _curve([Vector3(0.100 * sg, -0.102, 0.040), Vector3(0.076 * sg, -0.101, 0.036), Vector3(0.050 * sg, -0.098, 0.030)], at, H, 3), 0.0100 * H, (at + Vector3(0, 0, 0.030)) * H)
	f._mesh(node, st.commit(), trim)
	# 前片上一排织带，一格一格缝住；拉链坠和两侧织带的扣是铁的
	var web: Vector3 = (trim as ShaderMaterial).get_shader_parameter("pal")[0]
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.box_into(st, Vector3(0.100, 0.0095, 0.0030) * H, Transform3D(Basis.IDENTITY, (at + Vector3(0, 0.034, -0.0530)) * H))
	for x: float in [-0.036, -0.012, 0.012, 0.036]:
		Kit.box_into(st, Vector3(0.0045, 0.0125, 0.0046) * H, Transform3D(Basis.IDENTITY, (at + Vector3(x, 0.034, -0.0530)) * H))
	f._mesh(node, st.commit(), f._toon(Color(web.x, web.y, web.z).lerp(Color("#CFC7A6"), 0.38)))
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in [[Vector3(-0.060, -0.0345, -0.0700), 0.0], [Vector3(0.0985, -0.018, -0.017), 0.0], [Vector3(-0.0985, -0.018, -0.017), 0.0], [Vector3(0.064, 0.034, -0.0520), 1.0], [Vector3(-0.064, 0.034, -0.0520), 1.0]]:
		Kit.box_into(st, (Vector3(0.0052, 0.0150, 0.0036) if q[1] == 0.0 else Vector3(0.0100, 0.0155, 0.0050)) * H, Transform3D(Basis.IDENTITY, (at + q[0]) * H))
	f._mesh(node, st.commit(), f._toon(Color("#A9ADB2")))
	f._mesh(node, Kit.box(Vector3(0.050, 0.013, 0.006) * H), f._toon(Color("#3E9486")), (at + Vector3(0, -0.058, -0.068)) * H)      # 小满身上那一点青
	Ware._fuse(f, node)      # 十来个零件焊成一张，比原先四块分着画还省
	# 带子一边两根：贴着胸口的，和被手拽起来的。手到了才换成拽起来的那根（_tug）
	for sg: float in [1.0, -1.0]:
		var top := [Vector3(0.052, 0.140, -0.052), Vector3(0.066, 0.184, -0.026), Vector3(0.070, 0.195, 0.008), Vector3(0.068, 0.176, 0.044)]
		var low := [Vector3(0.094, -0.046, 0.044), Vector3(0.098, -0.056, 0.002), Vector3(0.076, -0.052, -0.054)]
		var tight: Array = top + [Vector3(0.066, 0.130, 0.080), Vector3(0.065, 0.080, 0.092), Vector3(0.068, 0.030, 0.090), Vector3(0.078, -0.014, 0.074)] + low
		var pulled: Array = top + [Vector3(0.068, 0.134, 0.084), Vector3(0.073, 0.090, 0.112), GRIP, Vector3(0.085, 0.002, 0.106), Vector3(0.090, -0.028, 0.072)] + low
		_straps.append([f._mesh(node, _band(tight, sg, H), trim), f._mesh(node, _band(pulled, sg, H), trim)])


## 装了东西的软包：四角圆，上下收口。r 是半宽、半高、半厚，pw 越小越方
static func _pouch(r: Vector3, pw: float, around := 24, rows := 12) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rows + 1:
		for k in around:
			st.set_smooth_group(0)
			st.add_vertex(_shell(r, pw, lerpf(-PI / 2.0, PI / 2.0, float(i) / rows), TAU * k / around))
	for i in rows:
		for k in around:
			var a := i * around + k
			var b := i * around + (k + 1) % around
			for q: int in [a, a + around, b, b, a + around, b + around]:
				st.add_index(q)
	st.generate_normals()
	return st.commit()


## 软包面上的一点：a 从底（-PI/2）到顶，t 绕一圈，0 是贴着后背那面
static func _shell(r: Vector3, pw: float, a: float, t: float) -> Vector3:
	var wide := pow(maxf(cos(a), 0.0), 0.42) * (1.0 + 0.05 * (0.5 - a / PI))      # 底下坠一点
	return Vector3(signf(sin(t)) * pow(absf(sin(t)), pw) * r.x * wide, signf(sin(a)) * pow(absf(sin(a)), 0.80) * r.y, signf(cos(t)) * pow(absf(cos(t)), pw) * r.z * wide)


## 软包外头再贴一层：从 a0 到 a1 这一截，比包身大一点点
static func _skin_into(st: SurfaceTool, r: Vector3, pw: float, a0: float, a1: float, rows: int, at: Vector3, H: float) -> void:
	const N := 24
	for i in rows:
		for k in N:
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1)]:
				var p := _shell(r, pw, lerpf(a0, a1, float(i + q.x) / rows), TAU * (k + q.y) / N)
				st.set_color(Color.WHITE)
				st.set_normal((p / (r * r)).normalized())
				st.set_uv(Vector2.ZERO)
				st.add_vertex((p + at) * H)


## 贴在包上的一条织带：只有朝外的一面和两条边。mid 是包的当中，宽面背着它
static func _strip_into(st: SurfaceTool, way: PackedVector3Array, half: float, mid: Vector3) -> void:
	for i in way.size() - 1:
		var p := [way[i], way[i + 1]]
		var side := []
		var out_ := []
		for k in 2:
			var go := (way[mini(i + k + 1, way.size() - 1)] - way[maxi(i + k - 1, 0)]).normalized()
			var o: Vector3 = (p[k] - mid) * Vector3(1, 0, 1)
			o = (o - go * o.dot(go)).normalized()
			out_.append(o)
			side.append(go.cross(o))
		for q: Array in [[-1.0, 1.0, 1.0, 1.0], [1.0, 1.0, 1.0, -0.6], [-1.0, -0.6, -1.0, 1.0]]:
			var v := []
			for k in 2:
				v.append(p[k] + side[k] * half * q[0] + out_[k] * half * 0.35 * q[1])
				v.append(p[k] + side[k] * half * q[2] + out_[k] * half * 0.35 * q[3])
			var up: Vector3 = ((v[1] as Vector3) - v[0]).cross((v[2] as Vector3) - v[0]).normalized()
			var flat: Vector3 = out_[0] if q[0] != q[2] else side[0] * q[0]
			for n: int in ([0, 1, 2, 1, 3, 2] if up.dot(flat) < 0.0 else [0, 2, 1, 1, 2, 3]):
				st.set_color(Color.WHITE)
				st.set_normal(flat)
				st.set_uv(Vector2.ZERO)
				st.add_vertex(v[n])


## 过这几个点的一条顺滑的弯，匀成 n 截
static func _curve(list: Array, off: Vector3, H: float, n: int) -> PackedVector3Array:
	var c := Curve3D.new()
	for i in list.size():
		var t: Vector3 = ((list[mini(i + 1, list.size() - 1)] as Vector3) - (list[maxi(i - 1, 0)] as Vector3)) / 6.0
		c.add_point(((list[i] as Vector3) + off) * H, -t * H, t * H)
	var out_ := PackedVector3Array()
	for i in n + 1:
		out_.append(c.sample_baked(c.get_baked_length() * i / n, true))
	return out_


## 扁织带：宽面贴着身子。sg 是哪一边（点都按左边写）
static func _band(list: Array, sg: float, H: float) -> ArrayMesh:
	const N := 34
	const EDGE := 8
	var way := _curve(list, Vector3.ZERO, H, N)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in N + 1:
		var p := way[i]
		var go := (way[mini(i + 1, N)] - way[maxi(i - 1, 0)]).normalized()
		var out_ := (p - Vector3(0, minf(p.y, 0.125 * H), 0.020 * H)) * Vector3(0.45, 1, 1)      # 从身子当中往外
		out_ = (out_ - go * out_.dot(go)).normalized()
		var across := go.cross(out_)
		var half := (0.0135 - 0.0045 * smoothstep(0.62, 0.72, float(i) / N)) * H               # 肩上那截宽，底下是细带子
		for k in EDGE:
			var t := TAU * k / EDGE
			var q := p + across * signf(cos(t)) * pow(absf(cos(t)), 0.5) * half + out_ * sin(t) * 0.0034 * H
			st.set_smooth_group(0)
			st.add_vertex(q * Vector3(sg, 1, 1))
	for i in N:
		for k in EDGE:
			var a := i * EDGE + k
			var b := i * EDGE + (k + 1) % EDGE
			for q: int in ([a, b, a + EDGE, b, b + EDGE, a + EDGE] if sg > 0.0 else [a, a + EDGE, b, b, a + EDGE, b + EDGE]):
				st.add_index(q)
	st.generate_normals()
	return st.commit()


## 哪只手拽着带子，那一边的带子就跟着手绷起来
func _tug() -> void:
	var inv: Transform3D = (f._rel(f.j.chest) as Transform3D).affine_inverse()
	for i in 2:
		var sg := 1.0 if i == 0 else -1.0
		var at: Vector3 = inv * _hold(sg)
		var on: bool = at.distance_to(Vector3(sg * GRIP.x, GRIP.y, GRIP.z) * float(f.height)) < 0.030 * f.height
		_straps[i][0].visible = not on
		_straps[i][1].visible = on


## 公文包
func _build_case(body: Material, trim: Material, H: float, _means: String) -> void:
	f._mesh(node, Kit.box(Vector3(0.042, 0.130, 0.205) * H), body, Vector3(0, -0.092, 0) * H)
	f._mesh(node, Kit.box(Vector3(0.046, 0.048, 0.207) * H), body, Vector3(0, -0.048, 0) * H)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.tube_into(st, _pts([Vector3(0, -0.030, -0.038), Vector3(0, -0.004, -0.028), Vector3(0, 0.0, 0.0), Vector3(0, -0.004, 0.028), Vector3(0, -0.030, 0.038)], H), 0.0060 * H, 6)
	for z: float in [-0.058, 0.058]:
		Kit.box_into(st, Vector3(0.050, 0.022, 0.014) * H, Transform3D(Basis.IDENTITY, Vector3(0, -0.072, z) * H))
	f._mesh(node, st.commit(), trim)
	node.set_meta("tall", 0.158 * H)


## 臂弯里的挎包；清贫的是个菜篮子
func _build_tote(body: Material, trim: Material, H: float, means: String) -> void:
	var basket := means == "poor"
	f._mesh(node, Kit.loft(_rings([[-0.245, 0.036, 0.070], [-0.235, 0.046, 0.082], [-0.130, 0.050 if not basket else 0.066, 0.090 if not basket else 0.100], [-0.118, 0.030 if not basket else 0.058, 0.080 if not basket else 0.094]], H), 14, true, true), body)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: float in ([-0.020, 0.020] if not basket else [0.0]):
		Kit.tube_into(st, _pts([Vector3(x, -0.125, -0.062), Vector3(x, -0.045, -0.050), Vector3(x * 0.4, 0.0, 0.0), Vector3(x, -0.045, 0.050), Vector3(x, -0.125, 0.062)], H), 0.0055 * H, 6)
	Kit.box_into(st, Vector3(0.106, 0.020, 0.022) * H if not basket else Vector3(0.136, 0.012, 0.012) * H, Transform3D(Basis.IDENTITY, Vector3(0, -0.150, 0) * H))
	f._mesh(node, st.commit(), trim)
	if basket:
		f._mesh(node, Kit.ellipsoid(Vector3(0.044, 0.026, 0.066) * H, 10, 6), f._toon(Color("#5E8A4A")), Vector3(0, -0.112, 0.008) * H)
	node.set_meta("tall", 0.245 * H)


## 布兜，里头插着两棵大葱
func _build_sack(body: Material, trim: Material, H: float, _means: String) -> void:
	f._mesh(node, Kit.loft(_rings([[-0.225, 0.034, 0.044], [-0.216, 0.050, 0.064], [-0.195, 0.062, 0.079], [-0.160, 0.067, 0.085], [-0.125, 0.061, 0.079], [-0.095, 0.049, 0.069], [-0.075, 0.040, 0.063]], H), 18, true, true), body)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: float in [-0.016, 0.016]:
		Kit.tube_into(st, _pts([Vector3(x * 2.0, -0.085, -0.050), Vector3(x, -0.030, -0.022), Vector3(0, 0.0, 0.0), Vector3(x, -0.030, 0.022), Vector3(x * 2.0, -0.085, 0.050)], H), 0.0050 * H, 6)
	f._mesh(node, st.commit(), trim)
	for q: Array in [[0.010, 0.060, 0.0], [-0.012, 0.078, 0.012]]:
		f._mesh(node, Kit.tube(_pts([Vector3(q[0], -0.110, 0.030), Vector3(q[0] * 1.5, -0.020, q[1] + 0.020), Vector3(q[0] * 2.0, 0.050 + q[2], q[1] + 0.062)], H), 0.0075 * H, 6, 0.0050 * H), f._toon(Color("#6F9A58")))
	node.set_meta("tall", 0.225 * H)
	node.set_meta("out", 0.018 * H)      # 兜子肚子大，往外让一点，不蹭进腿里


# ---------------------------------------------------------------- 街坊朋友

## 段飞的工具箱：铁皮的，盖子收着肩，两个扣，提手上缠着胶布
func _build_kit(body: Material, trim: Material, H: float, _means: String) -> void:
	f._mesh(node, Kit.box(Vector3(0.088, 0.078, 0.210) * H), body, Vector3(0, -0.092, 0) * H)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.box_into(st, Vector3(0.080, 0.014, 0.202) * H, Transform3D(Basis.IDENTITY, Vector3(0, -0.047, 0) * H))
	Kit.box_into(st, Vector3(0.056, 0.012, 0.190) * H, Transform3D(Basis.IDENTITY, Vector3(0, -0.036, 0) * H))
	f._mesh(node, st.commit(), body)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.tube_into(st, _pts([Vector3(0, -0.032, -0.050), Vector3(0, -0.004, -0.044), Vector3(0, 0, -0.030), Vector3(0, 0, 0.030), Vector3(0, -0.004, 0.044), Vector3(0, -0.032, 0.050)], H), 0.0065 * H, 6)
	Kit.box_into(st, Vector3(0.090, 0.005, 0.212) * H, Transform3D(Basis.IDENTITY, Vector3(0, -0.055, 0) * H))
	f._mesh(node, st.commit(), trim)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z: float in [-0.066, 0.066]:
		Kit.box_into(st, Vector3(0.094, 0.026, 0.016) * H, Transform3D(Basis.IDENTITY, Vector3(0, -0.058, z) * H))
	f._mesh(node, st.commit(), f._toon(Color("#D9C08E")))
	node.set_meta("tall", 0.131 * H)
	node.set_meta("out", 0.012 * H)


## 丁大爷的马扎和鱼竿：马扎合起来拎着，两节竿子并在一块儿，梢朝后上
func _build_angler(body: Material, trim: Material, H: float, _means: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in [[-0.010, 1.0], [0.010, -1.0]]:
		for z: float in [-0.072, 0.072]:
			Kit.tube_into(st, _pts([Vector3(q[0], -0.012, z), Vector3(q[0] + 0.012 * q[1], -0.215, z * 1.02)], H), 0.0062 * H, 6)
		for y: float in [-0.012, -0.212]:
			Kit.tube_into(st, _pts([Vector3(q[0] + (0.012 * q[1] if y < -0.1 else 0.0), y, -0.080), Vector3(q[0] + (0.012 * q[1] if y < -0.1 else 0.0), y, 0.080)], H), 0.0070 * H, 6)
	f._mesh(node, st.commit(), body)
	f._mesh(node, Kit.loft(_rings([[-0.082, 0.004, 0.058], [-0.060, 0.013, 0.062], [-0.020, 0.011, 0.062], [-0.010, 0.015, 0.062], [-0.004, 0.012, 0.060]], H), 14, true, true), trim)
	for q: Array in [[0.022, 0.62, "#7A5230"], [0.030, 0.56, "#8E6238"]]:
		f._mesh(node, Kit.tube(_pts([Vector3(q[0], -0.120, 0.210), Vector3(q[0], -0.010, 0.010), Vector3(q[0], q[1] * 0.42, -q[1] * 0.78)], H), 0.0052 * H, 6, 0.0018 * H), f._toon(Color(q[2])))
	f._mesh(node, Kit.box(Vector3(0.026, 0.012, 0.012) * H), f._toon(Color("#D9485F")), Vector3(0.024, 0.020, -0.045) * H)
	node.set_meta("tall", 0.222 * H)
	node.set_meta("out", 0.010 * H)


## 贺师傅的手推子：两根弯把，攥在手里，齿朝下；手腕上搭一条白毛巾
func _build_clipper(body: Material, trim: Material, H: float, _means: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sg: float in [-1.0, 1.0]:
		Kit.tube_into(st, _pts([Vector3(0, 0.034, 0.026 * sg), Vector3(0, 0.010, 0.017 * sg), Vector3(0, -0.018, 0.013 * sg), Vector3(0, -0.044, 0.005 * sg)], H), 0.0050 * H, 6)
	Kit.box_into(st, Vector3(0.012, 0.024, 0.024) * H, Transform3D(Basis.IDENTITY, Vector3(0, -0.052, 0) * H))
	Kit.box_into(st, Vector3(0.009, 0.007, 0.042) * H, Transform3D(Basis.IDENTITY, Vector3(0, -0.066, 0) * H))
	f._mesh(node, st.commit(), body)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		Kit.box_into(st, Vector3(0.007, 0.010, 0.0032) * H, Transform3D(Basis.IDENTITY, Vector3(0, -0.073, (i - 2.5) * 0.0068) * H))
	f._mesh(node, st.commit(), trim)
	node.set_meta("tall", 0.078 * H)


## 白叔的颜料桶：旧铁皮桶，边上淌着几道颜色，插着三支刷子
func _build_paint(body: Material, trim: Material, H: float, _means: String) -> void:
	f._mesh(node, Kit.loft(_rings([[-0.235, 0.044, 0.044], [-0.110, 0.054, 0.054], [-0.104, 0.057, 0.057], [-0.100, 0.053, 0.053], [-0.118, 0.050, 0.050]], H), 18, true, false), body)
	f._mesh(node, Kit.loft(_rings([[-0.122, 0.050, 0.050], [-0.121, 0.0, 0.0]], H), 14, false, false), f._toon(Color("#2F7F8C")))
	f._mesh(node, Kit.tube(_pts([Vector3(0, -0.108, -0.054), Vector3(0, -0.040, -0.046), Vector3(0, -0.006, -0.018), Vector3(0, 0, 0), Vector3(0, -0.006, 0.018), Vector3(0, -0.040, 0.046), Vector3(0, -0.108, 0.054)], H), 0.0026 * H, 5), trim)
	for q: Array in [[0.9, 0.050, "#D9485F"], [1.5, 0.075, "#2F7F8C"], [2.2, 0.036, "#E8B23C"], [4.4, 0.062, "#D9485F"], [5.2, 0.030, "#E8B23C"]]:
		var out_ := Vector3(sin(q[0]), 0, cos(q[0]))
		f._mesh(node, Kit.tube(_pts([out_ * 0.056 + Vector3(0, -0.101, 0), out_ * 0.0535 + Vector3(0, -0.120, 0), out_ * (0.0535 - q[1] * 0.08) + Vector3(0, -0.110 - q[1], 0)], H), 0.0068 * H, 5, 0.0048 * H), f._toon(Color(q[2])))
	for q: Array in [[0.030, 0.012, 0.010, "#8E6238"], [0.026, -0.016, -0.012, "#C9973F"], [0.034, -0.004, 0.030, "#6B4A2B"]]:
		f._mesh(node, Kit.tube(_pts([Vector3(0.010, -0.150, q[2] * 0.4), Vector3(q[0] * 1.35, -0.020 + q[1], q[2] * 1.4)], H), 0.0046 * H, 5), f._toon(Color(q[3])))
	node.set_meta("tall", 0.236 * H)
	node.set_meta("out", 0.014 * H)
