extends RefCounted
## 街坊手上的买卖：理发的、搓衣裳的、倒大碗茶的。活儿在哪（客人的头、搓板、茶碗）由 place.mark 告诉他：从他脚下算，世界里的米，他自己的前后左右。
## 摆在街上哪一位身上，看 town_folk.gd 的 DOES。数都是「身高的几分之几」，和 motion3d.gd 一个规矩；手够得着够不着 unit_street_folk.gd 量。

const Kit := preload("res://scripts/world3d/kit3d.gd")
const Ware := preload("res://scripts/world3d/ware3d.gd")
const ALL := ["cut", "scrub", "pour"]
const TURN := 14.0        ## 剪一轮几秒：三处各剪一会儿，退半步端详端详
const WIPE := 11.0        ## 搓多久抬胳膊抹一回汗
const ROUND := 17.0       ## 倒一圈茶几秒


static func play(f: Node3D, p: Dictionary, what: String, t: float, home: float) -> void:
	match what:
		"cut":
			_cut(f, p, t, home)
		"scrub":
			_scrub(f, p, t)
		"pour":
			_pour(f, p, t, home)


static func _mark(f: Node3D, p: Dictionary, i := 0) -> Vector3:
	var all: Array = f.place.mark
	return f._here(p, all[i])


static func _span(u: float, a: float, b: float, soft: float) -> float:
	return smoothstep(a - soft, a + soft, u) * (1.0 - smoothstep(b - soft, b + soft, u))


## 理发：左手拿梳子把头发挑起来，右手剪子跟着，剪几下挪一处；剪完一轮直起腰，偏着头看看两边齐不齐
static func _cut(f: Node3D, p: Dictionary, t: float, home: float) -> void:
	var H: float = f.height
	var m: Vector3 = f.place.mark[0]
	p.yaw = atan2(m.x, m.z)
	var c := _mark(f, p)
	var u := fposmod(t, TURN)
	var look := _span(u, 10.6, 13.2, 0.5)
	var spot := Vector3(-0.62, 0.15, -0.76).lerp(Vector3(-0.15, 0.72, -0.66), smoothstep(3.1, 3.9, u)).lerp(Vector3(0.55, 0.22, -0.80), smoothstep(6.6, 7.4, u))
	spot = spot.lerp(Vector3(-0.62, 0.15, -0.76), smoothstep(13.4, TURN, u)).normalized()
	f._stand(p, home * 0.5 + 0.35 * sin(t * TAU / TURN), home, 1.1)
	f._bend(p, 0.20 - 0.17 * look, 0.10 * spot.x, 0.05 * spot.x, 0.7)
	var R := 0.082 * H
	var creep := 0.012 * H * fposmod(t, 1.9) / 1.9                     # 剪一下往上挪一点，挪到头落回来
	var at := c + spot * R * 1.15 + Vector3(0, creep, 0)
	var off: Vector3 = f._on_chest(Vector3(-0.115, -0.045, 0.185) * H)
	var hand := (at + Vector3(-0.060, 0.020, -0.066) * H).lerp(off, look)
	f._hand(p, -1.0, hand, Vector3(0.45, -0.05, 0.90), Vector3(0.75, -0.55, -0.10), Vector3(-1.0, -0.7, -0.2), "grip", "hold")
	p.tool = "snips"
	p.stick_at = hand
	p.stick_tip = hand + (at - (at + Vector3(-0.060, 0.020, -0.066) * H)).normalized().lerp(Vector3(0.5, 0.3, 0.8), look) * 0.1 * H
	p.snip = absf(sin(t * 10.0)) * _span(fposmod(t, 1.9), 0.35, 1.35, 0.12) * (1.0 - look)
	var comb := c + (spot + Vector3(0.55, 0.10, 0.0)).normalized() * R * 1.18 + Vector3(0, creep * 1.6, 0)
	var rest: Vector3 = f._on_chest(Vector3(0.120, -0.060, 0.180) * H)
	f._hand(p, 1.0, comb.lerp(rest, look), Vector3(-0.50, 0.10, 0.85), Vector3(-0.55, -0.60, 0.55), Vector3(1.0, -0.6, -0.2), "pinch", "pinch")
	p.pen_kind = "comb"
	p.pen_at = p.ik_at_l
	p.pen_way = Basis.from_euler(Vector3(0.2, -0.5, 0.2))
	f._add(p, "neck", Vector3(0.06, 0.0, 0.16 * look * sin((u - 10.6) * 2.4)))
	p.look = Vector2(0.0, -0.25)
	p.squint = 0.25 + 0.25 * look
	p.smile = 0.12 + 0.35 * look


## 坐着搓衣裳：两腿分在盆两边，身子压着手往搓板上一推一收；搓一阵直起腰，拿手背抹一下脑门
static func _scrub(f: Node3D, p: Dictionary, t: float) -> void:
	var H: float = f.height
	var s: Dictionary = f._spec
	f._pose_sit(p, false)
	for sg: float in [1.0, -1.0]:
		f._leg_ik(p, "l" if sg > 0.0 else "r", sg, Vector3(sg * 0.158 * H, s.ankle, 0.150 * H), 0.0, 0.60)
	var u := fposmod(t, WIPE)
	var up := _span(u, 8.6, 10.5, 0.35)
	var beat := sin(t * 6.4)
	var go := beat * (1.0 - up)
	f._bend(p, lerpf(0.86 + 0.045 * go, 0.22, up), 0.02 * go, 0.0, lerpf(0.10, 0.0, up))
	var c := _mark(f, p)
	var along := Vector3(-0.68, 0.73, 0.0)                # 搓板斜靠在盆里，顶朝他右手边歪
	var out := Vector3(0.73, 0.68, 0.0)
	for sg: float in [1.0, -1.0]:
		var at := c + along * (-sg * 0.026 + 0.030 * go) * H + out * 0.022 * H + Vector3(0, 0, -sg * 0.010 * H)
		f._hand(p, sg, at, Vector3(-sg * 0.30, -0.35, 0.90), -out, Vector3(sg * 1.0, 0.15, -0.4), "palm", "drape")
	p.prop = "washing"
	p.prop_at = c + along * 0.030 * go * H + out * 0.010 * H
	p.prop_rot = Vector3(0.10 * go, 0.0, 0.75)
	if up > 0.003:
		f._hand_over(p, -1.0, f._on_head(Vector3(-0.28 + 0.10 * sin(t * 4.0), 0.48, 1.16)), Vector3(0.80, 0.55, 0.05), Vector3(0.1, 0.1, 1.0), Vector3(-1.0, -0.4, 0.2), "palm", "relax", up)
		f._hand_over(p, 1.0, f._on_hips(Vector3(float(s.hip_half) * 1.1, 0.045 * H, 0.085 * H)), Vector3(-0.45, -0.35, 0.80), Vector3(-0.2, -1.0, 0.0), Vector3(1.0, 0.0, -0.5), "palm", "drape", up)
	p.look = Vector2(0.0, -0.45 * (1.0 - up))
	p.brow_knit = 0.20 * (1.0 - up)
	p.smile = 0.15 + 0.30 * up
	p.open = 0.18 * up


## 大碗茶：右手提壶挨着个儿往碗里续，左手按着壶盖；续完一圈把壶提在身前，左手朝过路的一让，吆喝一声
static func _pour(f: Node3D, p: Dictionary, t: float, home: float) -> void:
	var H: float = f.height
	var n: int = f.place.mark.size()
	var u := fposmod(t, ROUND)
	var each := 11.4 / n
	var i := mini(int(u / each), n - 1)
	var q := u - i * each
	var call_out := _span(u, 11.7, 16.4, 0.45)
	var c := _mark(f, p, i).lerp(_mark(f, p, (i + 1) % n), smoothstep(each - 0.8, each, q) if u < 11.4 else 1.0)
	f._stand(p, clampf(c.x / (0.10 * H), -1.0, 1.0) * 0.5 * (1.0 - call_out) + home * 0.5 * call_out, home, 1.1)
	var tip := _span(q, 0.75, each - 1.15, 0.28) * (1.0 - call_out)
	f._bend(p, 0.20 * (1.0 - call_out) + 0.03 * tip, c.x * 0.5, 0.0, 0.7)
	var spout := Vector3(0.098, -0.066, 0.0) * H               # 壶嘴离提梁，斜下去以后
	var over := c + Vector3(0, (0.085 + 0.020 * (1.0 - tip)) * H, 0.0) - spout
	var held: Vector3 = f._on_hips(Vector3(-0.115, 0.085, 0.150) * H)
	var hand := over.lerp(held, call_out)
	f._hand(p, -1.0, hand, Vector3(0.20, -0.55, 0.80), Vector3(0.85, 0.15, 0.10), Vector3(-1.0, -0.1, -0.5), "grip", "hold")
	p.prop = "kettle"
	p.prop_at = hand
	p.prop_rot = Vector3(0.0, 0.0, -0.66 * tip)
	if tip > 0.6:
		p.pen_kind = "tea"
		var top := hand + Basis(Vector3.BACK, -0.66 * tip) * Vector3(0.120, -0.033, 0.0) * H
		p.pen_at = Vector3(c.x, top.y, c.z)
		p.pen_way = Basis.from_scale(Vector3(1.0, maxf(top.y - c.y, 0.01), 1.0))
	var near := hand + Basis(Vector3.BACK, -0.66 * tip) * Vector3(0.012, -0.034, 0.012) * H      # 按着壶盖，倒的时候才掉不下来
	var open: Vector3 = f._on_chest(Vector3(0.190 + 0.020 * sin(t * 3.1), -0.040, 0.200) * H)
	f._hand(p, 1.0, near.lerp(open, call_out), Vector3(-0.80, -0.20, 0.45).lerp(Vector3(0.45, 0.10, 0.88), call_out), Vector3(-0.10, -1.0, 0.0).slerp(Vector3(-0.25, 0.95, 0.10), call_out), Vector3(1.0, -0.5, -0.3), "tips" if call_out < 0.5 else "palm", "drape" if call_out < 0.5 else "cup")
	p.look = Vector2(0.0, -0.55 * (1.0 - call_out))
	p.smile = 0.35 + 0.35 * call_out
	var say := _span(u, 12.4, 15.2, 0.2)
	p.open = (0.20 + 0.35 * absf(sin(t * 5.2))) * say
	p.round = 0.5 * say * maxf(0.0, sin(t * 2.6))
	p.brow_up = 0.45 * call_out


## 手里的东西。返回 false 就是不归这儿管
static func build(f: Node3D, kind: String, n: Node3D) -> bool:
	var H: float = f.height
	match kind:
		"comb":
			f._mesh(n, Kit.box(Vector3(0.100, 0.008, 0.0032) * H), f._toon(Color("#2F2A33")), Vector3(-0.030, 0.006, 0.0) * H)
			f._mesh(n, Kit.box(Vector3(0.094, 0.011, 0.0018) * H), f._toon(Color("#4A4452")), Vector3(-0.030, -0.002, 0.0) * H)
		"washing":
			for q: Array in [[0.0, 0.0, 0.0, 0.056, 0.013, 0.044, "#E7E1D2"], [-0.030, -0.004, 0.026, 0.034, 0.012, 0.030, "#D9D2C2"], [0.034, -0.005, 0.020, 0.030, 0.011, 0.034, "#EFEADD"], [0.010, -0.012, 0.046, 0.030, 0.010, 0.022, "#DAD3C3"]]:
				f._mesh(n, Kit.ellipsoid(Vector3(q[3], q[4], q[5]) * H, 10, 6), f._toon(Color(str(q[6]))), Vector3(q[0], q[1], q[2]) * H)
		"kettle":
			# 提梁壶：手攥着提梁正中，壶嘴朝 +X
			var tin := Color("#B9BEC2")
			f._mesh(n, Kit.loft([[-0.118, 0.050, 0.050], [-0.108, 0.059, 0.059], [-0.072, 0.056, 0.056], [-0.050, 0.030, 0.030], [-0.046, 0.0, 0.0]].map(func(q: Array) -> Array: return [q[0] * H, q[1] * H, q[2] * H]), 16, true, false), f._toon(tin))
			f._mesh(n, Kit.ellipsoid(Vector3(0.008, 0.008, 0.008) * H, 8, 6), f._toon(Color("#3A2A28")), Vector3(0, -0.042, 0) * H)
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(0.050, -0.092, 0) * H, Vector3(0.082, -0.074, 0) * H, Vector3(0.100, -0.044, 0) * H, Vector3(0.120, -0.033, 0) * H]), 0.0100 * H, 7, 0.0066 * H), f._toon(tin))
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(-0.046, -0.060, 0) * H, Vector3(-0.044, -0.014, 0) * H, Vector3(-0.022, 0.0, 0) * H, Vector3(0.022, 0.0, 0) * H, Vector3(0.044, -0.014, 0) * H, Vector3(0.046, -0.060, 0) * H]), 0.0048 * H, 6), f._toon(Color("#5A3A2A")))
		"tea":
			var m: MeshInstance3D = f._mesh(n, Kit.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, -1.0, 0)]), 0.0042 * H, 5, 0.0030 * H), Ware._glow(Color("#A8632E")))
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_:
			return false
	if kind != "tea":
		Ware._fuse(f, n)      # 一件一个网格，少画几次
	return true
