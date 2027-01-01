extends RefCounted
## 街坊就九个模子，一条街上七位老爷子是一张脸。各人给一身零碎：草帽、前进帽、老花镜、脖子上搭的毛巾、套袖、红袖箍、手里的蒲扇，头发也有白有灰，
## 离几步远就分得出谁是谁。名单不用动：同一个模子的第几位，照 KITS 轮着来（town_folk.gd、metro_folk.gd 摆人的时候喊 dress）。
## 一样东西焊成一个网格，多一两次绘制；离远了不画。

const Kit := preload("res://scripts/world3d/kit3d.gd")
const Ware := preload("res://scripts/world3d/ware3d.gd")
## 模子 → 第几位戴什么、头发什么色（空着就是原样）
const KITS := {
	"grandpa": [[[], ""], [[], "#8E8A8A"], [["fan"], ""], [["cap"], ""], [["cap"], "#9A9694"], [["straw"], ""], [["towel"], "#A8A4A2"]],      # 老爷子本来就戴着老花镜
	"uncle": [[["towel"], ""], [["specs"], "#6A6664"], [["straw"], ""]],
	"granny": [[["armband"], ""], [["fan"], "#8C8683"], [["specs"], ""]],
	"aunt": [[["cuffs"], ""], [[], "#5A3A30"], [["towel", "cuffs"], ""]],
	"worker": [[["towel"], ""], [["cuffs"], ""]],
	"man": [[[], ""], [["specs"], ""], [[], "#3A302C"]],
}
## 「现在」（2010 年以后）的：草帽、毛巾、套袖收起来，换成耳机；老爷子的棒球帽缝在衣服那一份里
const KITS_NOW := {
	"uncle": [[["specs"], ""], [[], "#6A6664"]],
	"granny": [[["armband"], ""], [[], "#8C8683"], [["specs"], ""], [["fan"], ""]],
	"aunt": [[[], ""], [[], "#5A3A30"]],
	"man": [[["cans"], ""], [["specs"], ""], [[], ""], [["collar"], ""]],
	"woman": [[["collar"], ""], [[], ""], [["cans"], ""]],
	"grandpa": [[[], ""], [["fan"], ""], [[], "#8E8A8A"]],
}
const WARM := ["straw", "fan", "towel"]      ## 天冷了不戴的
const SEEN := {"specs": 9.0, "straw": 22.0, "cap": 22.0}      ## 多远以外不画，没写的 16 米


## n：街上同一个模子的第几位
static func dress(f: Node3D, kind: String, n: int, season: String, now := false) -> void:
	f.look["street"] = true
	var rows: Array = (KITS_NOW if now else KITS).get(kind, [])
	if rows.is_empty() or f.muscles == null:
		return
	var row: Array = rows[n % rows.size()]
	if str(row[1]) != "" and f._worn.has("locks"):
		_rinse(f, Color(str(row[1])))
	for what: String in row[0]:
		if what in WARM and season in ["winter", "autumn"]:
			continue
		if what == "fan":
			f.look["fan"] = true      # 坐着的时候手里摇着（motion3d.gd 的 sit）
			continue
		_wear(f, what)


static func _rinse(f: Node3D, c: Color) -> void:
	var m: ShaderMaterial = (f._worn.locks[0] as MeshInstance3D).material_override
	m.set_shader_parameter("base", Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("dark", Vector3(c.r, c.g, c.b) * 0.58)
	m.set_shader_parameter("shine", Vector3(c.r, c.g, c.b).lerp(Vector3.ONE, 0.35))


## 圈：[多高, 横里多宽, 前后多深]，都是头半径的几倍
static func _rings(rows: Array, k: float) -> Array:
	return rows.map(func(q: Array) -> Array: return [q[0] * k, q[1] * k, q[2] * k])


static func _wear(f: Node3D, what: String) -> void:
	var n := Node3D.new()
	n.name = "kit_" + what
	var H: float = f.height
	var r: float = f._spec.hr
	var hc: Array = f._spec.head_c
	var k: float = f._skel.scale.x if f._skel != null else 1.0
	match what:
		"straw":
			(f.j.head as Node3D).add_child(n)
			n.position = Vector3(hc[0], hc[1], hc[2]) * k + Vector3(0, 0.50, -0.16) * r
			n.rotation.x = -0.10
			f._mesh(n, Kit.loft(_rings([[-0.16, 2.30, 2.36], [-0.10, 2.28, 2.34], [0.02, 1.34, 1.52], [0.34, 1.26, 1.44], [0.66, 1.12, 1.28], [0.84, 0.72, 0.84], [0.88, 0.0, 0.0]], r), 14, false, false), f._toon(Color("#D9BE82")))
			f._mesh(n, Kit.loft(_rings([[-0.17, 2.29, 2.35], [-0.03, 1.33, 1.51], [0.0, 1.28, 1.46]], r), 14, false, false), f._toon(Color("#A98A54")))
			f._mesh(n, Kit.loft(_rings([[0.05, 1.37, 1.55], [0.22, 1.33, 1.51]], r), 14, false, false), f._toon(Color("#8A3A34")))
		"cap":
			# 前进帽：帽墙矮，帽顶往前塌，压在短帽舌上
			(f.j.head as Node3D).add_child(n)
			n.position = Vector3(hc[0], hc[1], hc[2]) * k + Vector3(0, 0.56, -0.10) * r
			n.rotation.x = -0.06
			var felt := Color("#5B5F6B")
			f._mesh(n, Kit.loft(_rings([[-0.12, 1.20, 1.40], [0.10, 1.24, 1.44], [0.28, 1.25, 1.45], [0.47, 1.04, 1.22], [0.58, 0.56, 0.70], [0.60, 0.0, 0.0]], r), 12, false, false), f._toon(felt))
			f._mesh(n, Kit.ellipsoid(Vector3(0.86, 0.08, 0.52) * r, 12, 4), f._toon(felt.darkened(0.18)), Vector3(0, -0.08, 1.30) * r, Vector3(0.34, 0, 0))
			f._mesh(n, Kit.ellipsoid(Vector3(0.10, 0.06, 0.10) * r, 6, 3), f._toon(felt.darkened(0.25)), Vector3(0, 0.61, 0) * r)
		"specs":
			(f.j.head as Node3D).add_child(n)
			var eye: Vector3 = (f.j.head as Node3D).global_transform.affine_inverse() * (f.j.eye_l as Node3D).global_position
			n.position = Vector3(0.0, eye.y - 0.10 * r, eye.z)
			var ahead: float = float(f._spec.get("eye_r", 0.33 * r)) + 0.16 * r
			for sg: float in [1.0, -1.0]:
				var ring := PackedVector3Array()
				for i in 15:
					ring.append(Vector3(absf(eye.x) * sg * 1.12 + cos(TAU * i / 14.0) * 0.29 * r, sin(TAU * i / 14.0) * 0.23 * r, ahead))
				f._mesh(n, Kit.tube(ring, 0.022 * r, 5), f._toon(Color("#3A2C28")))
				f._mesh(n, Kit.tube(PackedVector3Array([Vector3(absf(eye.x) * sg * 1.12 + sg * 0.29 * r, 0.06 * r, ahead), Vector3(sg * 1.02 * r, 0.10 * r, 0.30 * r), Vector3(sg * 1.06 * r, 0.04 * r, -0.45 * r)]), 0.018 * r, 4), f._toon(Color("#3A2C28")))
			f._mesh(n, Kit.tube(PackedVector3Array([Vector3(-0.12 * r, 0.03 * r, ahead), Vector3(0, 0.07 * r, ahead + 0.03 * r), Vector3(0.12 * r, 0.03 * r, ahead)]), 0.020 * r, 4), f._toon(Color("#3A2C28")))
		"towel":
			# 搭在脖子上的白毛巾，两头垂在胸前
			(f.j.chest as Node3D).add_child(n)
			var top: Vector3 = (f.j.neck as Node3D).position
			var pts: Array = []
			for q: Array in [[0.058, -0.118, 0.112], [0.056, -0.066, 0.106], [0.054, -0.020, 0.084], [0.053, 0.014, 0.040], [0.040, 0.026, -0.016], [0.0, 0.028, -0.040], [-0.040, 0.026, -0.016], [-0.053, 0.014, 0.040], [-0.054, -0.020, 0.084], [-0.056, -0.066, 0.106], [-0.059, -0.136, 0.113]]:
				pts.append(top + Vector3(q[0], q[1], q[2]) * H)
			var mid := top + Vector3(0, -0.06, 0.02) * H
			f._mesh(n, _ribbon(pts, mid, 0.021 * H, 0.0060 * H), f._toon(Color("#F1EEE4")))
			for e: Array in [[pts[0], pts[1]], [pts[10], pts[9]]]:
				var hem: Vector3 = e[0]
				var way := ((e[1] as Vector3) - hem).normalized()
				f._mesh(n, _ribbon([hem + way * 0.006 * H, hem + way * 0.015 * H], mid, 0.0215 * H, 0.0072 * H), f._toon(Color("#C9505A")))
		"cuffs":
			# 套袖：手腕上头一圈松紧，鼓起来，到胳膊肘再收住
			for side: String in ["l", "r"]:
				var arm: Node3D = f.j["el_" + side]
				var c := Node3D.new()
				c.name = "kit_cuff"
				arm.add_child(c)
				var down: Vector3 = (f.j["hand_" + side] as Node3D).position
				c.basis = Basis(Quaternion(Vector3.DOWN, down.normalized()))
				var L := down.length()
				var a: float = f._spec.arm_r
				f._mesh(c, Kit.loft([[-L * 0.96, a * 0.66, a * 0.66], [-L * 0.90, a * 0.92, a * 0.92], [-L * 0.60, a * 1.02, a * 1.02], [-L * 0.28, a * 1.12, a * 1.12], [-L * 0.16, a * 0.96, a * 0.96]], 8, false, false), f._toon(Color("#6F8BA8")))
				_far(c, 16.0)
			n.free()
			return
		"cans":
			# 头戴的耳机：一道梁从头顶绕过去，两个圆罩子扣在耳朵上，罩在头发外头
			(f.j.head as Node3D).add_child(n)
			n.position = Vector3(hc[0], hc[1], hc[2]) * k
			var skin: Color = CANS[int(float(f._seed) * 7.0) % CANS.size()]
			var half: float = 1.15 * r
			var arc := PackedVector3Array()
			for i in 13:
				var a := PI * i / 12.0
				arc.append(Vector3(cos(a) * half, sin(a) * 1.30 * r - 0.10 * r, -0.06 * r))
			f._mesh(n, Kit.tube(arc, 0.062 * r, 6), f._toon(skin))
			for sg: float in [1.0, -1.0]:
				f._mesh(n, Kit.ellipsoid(Vector3(0.15, 0.36, 0.30) * r, 12, 8), f._toon(skin), Vector3(sg * (half + 0.02 * r), -0.16 * r, 0.0))
				f._mesh(n, Kit.ellipsoid(Vector3(0.13, 0.30, 0.25) * r, 10, 6), f._toon(skin.darkened(0.45)), Vector3(sg * (half - 0.09 * r), -0.16 * r, 0.0))
		"collar":
			# 摘下来挂在脖子上的耳机，两个罩子搁在锁骨跟前
			(f.j.chest as Node3D).add_child(n)
			var nape: Vector3 = (f.j.neck as Node3D).position
			var tint: Color = CANS[int(float(f._seed) * 7.0 + 1.0) % CANS.size()]
			var loop := PackedVector3Array()
			for i in 11:
				var a := lerpf(-0.30, PI + 0.30, i / 10.0)
				loop.append(nape + Vector3(cos(a) * 0.056, 0.016 - 0.020 * (1.0 - sin(a)), 0.012 - sin(a) * 0.058) * H)
			f._mesh(n, Kit.tube(loop, 0.0042 * H, 6), f._toon(tint))
			for sg: float in [1.0, -1.0]:
				f._mesh(n, Kit.ellipsoid(Vector3(0.016, 0.019, 0.010) * H, 12, 8), f._toon(tint), nape + Vector3(sg * 0.050, -0.018, 0.052) * H, Vector3(-0.5, sg * 0.5, 0))
		"armband":
			(f.j.sh_l as Node3D).add_child(n)
			var down: Vector3 = (f.j.el_l as Node3D).position
			n.basis = Basis(Quaternion(Vector3.DOWN, down.normalized()))
			var L := down.length()
			var a: float = f._spec.arm_r
			f._mesh(n, Kit.loft([[-L * 0.64, a * 1.36, a * 1.40], [-L * 0.36, a * 1.42, a * 1.46]], 14, false, false), f._toon(Color("#C8202F")))
			f._mesh(n, Kit.box(Vector3(0.003, L * 0.10, a * 1.3)), f._toon(Color("#F2C84E")), Vector3(a * 1.40, -L * 0.50, 0))
	Ware._fuse(f, n)
	f._layers(n)
	_far(n, float(SEEN.get(what, 16.0)))


const CANS := [Color("#8C93A0"), Color("#E9E6DE"), Color("#C98A6A"), Color("#6E86A8")]

## 一条扁的布：沿着 pts 走，宽面朝外（背着 mid），half 半宽，thick 半厚
static func _ribbon(pts: Array, mid: Vector3, half: float, thick: float) -> ArrayMesh:
	var st := Ware._st()
	var rows: Array = []
	for i in pts.size():
		var go: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		var out := ((pts[i] as Vector3) - mid)
		out = (out - go * out.dot(go)).normalized()
		var side := go.cross(out)
		rows.append([0, 1, 2, 3].map(func(k: int) -> Vector3: return (pts[i] as Vector3) + side * half * [-1.0, 1.0, 1.0, -1.0][k] + out * thick * [1.0, 1.0, -1.0, -1.0][k]))
	for i in rows.size() - 1:
		for k in 4:
			var a: Vector3 = rows[i][k]
			var b: Vector3 = rows[i][(k + 1) % 4]
			var c: Vector3 = rows[i + 1][(k + 1) % 4]
			var d: Vector3 = rows[i + 1][k]
			var up := (b - a).cross(d - a).normalized()
			var heart: Vector3 = (rows[i][0] + rows[i][2] + rows[i + 1][0] + rows[i + 1][2]) * 0.25
			var flip := up.dot((a + c) * 0.5 - heart) < 0.0
			st.set_normal(-up if flip else up)
			for v: Vector3 in ([a, b, c, a, c, d] if flip else [a, c, b, a, d, c]):      # 引擎的正面是顺时针
				st.add_vertex(v)
	st.index()
	return st.commit()


static func _far(n: Node3D, far: float) -> void:
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		m.visibility_range_end = far
		if far < 20.0:      # 帽子才有影子
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
