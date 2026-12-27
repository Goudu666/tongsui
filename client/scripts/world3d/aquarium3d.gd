extends "res://scripts/world3d/place3d.gd"
## 水族馆（content/maps/aquarium.yaml，宽 32 米）：整张图在屋里，不管外头几点、什么天，亮的只有水。
##   0..8 大厅（检票的台子、企鹅的冰池）、8..21.4 大水槽（十二米宽的一面玻璃，沙丁鱼、鳐鱼、海龟、鲸鲨）、21.4..32 水母屋。
## 玻璃后头是真搭的一池子（aqua.gdshader）：鱼一群画一次，在显卡里自己绕圈。水母、地上的水光叠加在画面上（aqua_glow.gdshader）。
## 光在 air() 里另定：太阳换成从大水槽那边来的蓝光，灯是水的颜色，只有检票台一盏暖的。

const AQUA := preload("res://shaders/3d/aqua.gdshader")
const SHIMMER := preload("res://shaders/3d/aqua_glow.gdshader")
const W := 32.0
const ZB := -3.6          ## 玻璃这一面
const ZF := 1.0
const HIGH := 6.4
const TALL := 9.0           ## 墙真砌到这么高：烘 2D 底图是平着看的，矮了会露出后头的池子
const NAVY := Color("#4a5f7c")
const NAVY_D := Color("#34465f")
const RIM := Color("#1d2a44")
const SAND := Color("#e6d8ae")
const POOL := Rect2(2.7, 0.62, 4.1, 2.7)       ## 企鹅那面玻璃
const TANK := Rect2(8.7, 0.42, 12.2, 5.1)      ## 大水槽
const JELLY := Rect2(22.6, 0.70, 8.4, 3.1)     ## 水母墙

var _inside := false        ## 正在搭玻璃后头的：不描边


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 520
	look = p_look
	_base_mats()
	extra_mats.merge({
		"floor_dark": [6, "#5d6f92", "#000000", Vector2.ONE, 0.45, 0.4, 0.1, 0.06, 0.0],
		"floor_hall": [2, "#8fa3b8", "#7288a2", Vector2(0.8, 0.8), 0.5, 1.0, 0.2, 0.05, 0.0],
		"wall_navy": [0, "#ffffff", "#000000", Vector2.ONE, 0.9, 0.3, 0.2, 0.05, 0.0],
	})
	_dry(Vector3(-3.0, -0.05, ZB - 0.4), Vector3(W + 3.0, HIGH, ZF + 0.2))
	open_dry.append(0)
	_begin()
	_shell()
	_desk()
	_bench()
	_touch_pool()
	part("rooms", false)      # 吊梁、隔墙的影子落在地上一道一道的，像窗格；地上只留水光和人影
	_penguins()
	_big_tank()
	_jelly_wall()
	_shine()
	_lights()
	set_look(look)
	set_season(season)


func _hull_ok(key: String, z_front: float, size: Vector3) -> bool:
	return not _inside and super._hull_ok(key, z_front, size)


# ---------------------------------------------------------------- 屋子

func _shell() -> void:
	bx("floor_hall", -3.0, 8.0, -0.06, 0.0, ZB, ZF)
	bx("floor_dark", 8.0, W + 3.0, -0.06, 0.0, ZB, ZF)
	b(-3.0, W + 3.0, -1.8, -0.06, ZF - 0.1, ZF, NAVY_D)
	wall("wall_navy", -3.0, W + 3.0, 0.0, TALL, ZB, 0.3, [POOL, TANK, JELLY])
	for r: Rect2 in [POOL, TANK, JELLY]:
		bx("wall_navy", r.position.x - 0.14, r.end.x + 0.14, r.end.y, TALL, ZB, ZB + 0.01, NAVY)
		bx("wall_navy", r.position.x - 0.14, r.end.x + 0.14, 0.0, r.position.y, ZB, ZB + 0.01, NAVY_D)
		# 一圈收边：上下厚、两边薄，里口一道亮线
		b(r.position.x - 0.14, r.end.x + 0.14, r.position.y - 0.16, r.position.y, ZB - 0.05, ZB + 0.16, RIM)
		b(r.position.x - 0.14, r.end.x + 0.14, r.end.y, r.end.y + 0.16, ZB - 0.05, ZB + 0.10, RIM)
		for x: float in [r.position.x - 0.14, r.end.x]:
			b(x, x + 0.14, r.position.y, r.end.y, ZB - 0.05, ZB + 0.10, RIM)
	for w: Array in [[-3.0, 2.56], [6.94, 8.56], [21.04, 22.46], [31.14, W + 3.0]]:
		bx("wall_navy", w[0], w[1], 0.0, TALL, ZB, ZB + 0.01, NAVY)
		b(w[0], w[1], 0.0, 0.14, ZB, ZB + 0.05, RIM)
	# 两道分屋子的墙：人走的那一截留门洞
	for x: float in [7.9, 21.6]:
		b(x, x + 0.24, 0.0, TALL, ZB, -2.0, NAVY_D)
		b(x - 0.05, x + 0.29, 0.0, TALL, -2.06, -1.94, RIM)
	# 顶上一道道吊梁，底下一溜小灯
	for i in 8:
		var x := 1.5 + i * 4.2
		b(x, x + 0.16, HIGH - 1.0, HIGH - 0.8, ZB, 0.4, RIM)
	# 检票那面墙：一幅浪和鱼的剪影
	for k in 3:
		var pts: Array = [Vector2(-0.2, 0.0)]
		for i in 13:
			var u := i / 12.0
			pts.append(Vector2(-0.2 + u * 2.7, 1.05 - k * 0.28 + 0.13 * sin(u * 11.0 + k * 1.9)))
		pts.append(Vector2(2.5, 0.0))
		prism(pts, 0.02 + k * 0.014, 0.03 + k * 0.014, [Color("#3f79a8"), Color("#3aa0b8"), Color("#7fd0cc")][k], Transform3D(Basis.IDENTITY, Vector3(0.0, 0.14, ZB)), "flat")
	_label("水  族  馆", Vector3(1.15, 2.62, ZB + 0.05), 0.0080, Color("#dff6ff")).shaded = false
	_label("请不要敲玻璃，它们听得见", Vector3(14.8, 0.18, ZB + 0.03), 0.0030, Color("#9fc4e0")).shaded = false
	_label("水 母", Vector3(26.8, 4.28, ZB + 0.05), 0.0056, Color("#dcd0ff")).shaded = false


## 检票的台子：弧形的，上头一盏暖灯，一摞小册子，一只毛绒企鹅
func _desk() -> void:
	b(0.55, 2.35, 0.0, 0.92, -2.75, -2.15, Color("#4b86a8"))
	b(0.45, 2.45, 0.92, 0.98, -2.82, -2.05, Color("#efe6d2"))
	for i in 5:
		b(0.62 + i * 0.36, 0.86 + i * 0.36, 0.12, 0.80, -2.15, -2.13, Color("#67a8c0"))
	for i in 4:
		b(0.62, 0.92, 0.98 + i * 0.02, 0.995 + i * 0.02, -2.55, -2.33, [Color("#d9485f"), Color("#f4eee1")][i % 2])
	_penguin(Vector3(2.12, 0.98, -2.42), 0.36, -0.3)
	rod([Vector3(1.45, 3.9, -2.4), Vector3(1.45, 2.30, -2.4)], 0.012, RIM, 4)
	lathe(Vector3(1.45, 2.08, -2.4), [[0.26, 0.0], [0.10, 0.17], [0.03, 0.24]], Color("#e8a04a"), 14)
	ell(Vector3(1.45, 2.09, -2.4), Vector3(0.10, 0.05, 0.10), Color.WHITE, 10, 6, "glow")


## 大水槽跟前的台阶：两级，铺着毯子，坐着看
func _bench() -> void:
	b(9.6, 20.0, 0.0, 0.24, ZB + 0.42, ZB + 1.30, Color("#3d5a86"))
	b(9.6, 20.0, 0.24, 0.45, ZB + 0.20, ZB + 0.86, Color("#4a6a98"))
	b(9.55, 20.05, 0.235, 0.262, ZB + 1.24, ZB + 1.32, Color("#7fc4d8"))


## 触摸池：矮矮的一圈，水里三颗海星、两块石头
func _touch_pool() -> void:
	var c := Vector3(23.9, 0.0, -2.35)
	lathe(c, [[0.92, 0.0], [0.86, 0.10], [0.74, 0.52], [0.90, 0.62], [0.90, 0.70], [0.78, 0.70], [0.78, 0.60]], Color("#5f7fa8"), 20)
	ell(c + Vector3(0, 0.61, 0), Vector3(0.78, 0.012, 0.78), Color("#58bfd4"), 20, 5, "flat")
	for s: Array in [[-0.32, 0.12, "#f08a4a"], [0.18, 0.30, "#d9485f"], [0.34, -0.18, "#f0c04a"]]:
		var pts: Array = []
		for i in 10:
			var a := TAU * i / 10.0 + float(s[0]) * 3.0
			var r := 0.15 if i % 2 == 0 else 0.065
			pts.append(Vector2(cos(a) * r, sin(a) * r))
		prism(pts, 0.0, 0.03, Color(str(s[2])), Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), c + Vector3(s[0], 0.62, s[1])), "flat")
	ell(c + Vector3(0.05, 0.60, -0.36), Vector3(0.20, 0.10, 0.14), Color("#7d8a96"), 9, 6)


# ---------------------------------------------------------------- 玻璃后头

func _aqua(of := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = AQUA
	m.set_shader_parameter("glass_z", ZB)
	for k: String in of:
		m.set_shader_parameter(k, of[k])
	return m


## 这一批搭好的全换成水里的料
func _wet(nm: String, m: ShaderMaterial) -> void:
	for c in part(nm, false).get_children():
		(c as MeshInstance3D).material_override = m


## 一群：样子一张网格，spots 是 [从哪儿起步, 圈多大, 多高, 快慢]
func _school(nm: String, mesh: Mesh, m: ShaderMaterial, spots: Array, box: AABB) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		var s: Array = spots[i]
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, Color(s[0], s[1], s[2], s[3]))
	var mi := MultiMeshInstance3D.new()
	mi.name = nm
	mi.multimesh = mm
	mi.material_override = m
	mi.custom_aabb = box
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## 鱼、鲸鲨的身子：prof = [[x, 半高, 半宽, 中心多高], …] 从尾到头（头朝 +X），背一个颜色、肚子一个颜色；fins 是一片片三角 [a, b, c, 颜色]
func _fish(prof: Array, back: Color, belly: Color, fins: Array, seg := 6) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := func(i: int, k: int) -> Array:
		var p: Array = prof[i]
		var a := TAU * (k % seg) / seg + PI / seg
		return [Vector3(p[0], float(p[3]) + sin(a) * float(p[1]), cos(a) * float(p[2])), Vector3(0, sin(a), cos(a)).normalized(), belly if sin(a) < -0.15 else back]
	for i in prof.size() - 1:
		for k in seg:
			for q: Array in [at.call(i, k), at.call(i + 1, k), at.call(i, k + 1), at.call(i, k + 1), at.call(i + 1, k), at.call(i + 1, k + 1)]:
				st.set_normal(q[1])
				st.set_color(q[2])
				st.add_vertex(q[0])
	for f: Array in fins:
		for v: Vector3 in [f[0], f[1], f[2]]:
			st.set_normal(Vector3(0, 0.6, 0.8))
			st.set_color(f[3])
			st.add_vertex(v)
	st.index()
	return st.commit()


func _small(back: Color, belly: Color, ln: float, tall: float) -> ArrayMesh:
	var h := ln * tall
	return _fish([[-ln * 0.40, h * 0.10, h * 0.05, 0.0], [-ln * 0.05, h * 0.46, h * 0.20, 0.0], [ln * 0.28, h * 0.40, h * 0.20, 0.0], [ln * 0.5, 0.0, 0.0, 0.0]], back, belly,
		[[Vector3(-ln * 0.36, 0, 0), Vector3(-ln * 0.62, h * 0.42, 0), Vector3(-ln * 0.52, 0, 0), back], [Vector3(-ln * 0.36, 0, 0), Vector3(-ln * 0.52, 0, 0), Vector3(-ln * 0.62, -h * 0.42, 0), back],
		[Vector3(ln * 0.12, h * 0.40, 0), Vector3(-ln * 0.10, h * 0.74, 0), Vector3(-ln * 0.18, h * 0.34, 0), back]], 5)


## 珊瑚：一丛分叉的、一朵脑袋一样的、一把扇子
func _coral(at: Vector3, kind: int, s: float, col: Color) -> void:
	match kind:
		0:
			for i in 7:
				var a := TAU * i / 7.0 + _rng.randf()
				var top := at + Vector3(cos(a) * 0.34, _rng.randf_range(0.5, 0.9), sin(a) * 0.24) * s
				rod([at, at.lerp(top, 0.5) + Vector3(cos(a), 0, 0) * 0.06 * s, top], 0.045 * s, col, 5)
				ell(top, Vector3.ONE * 0.075 * s, col.lightened(0.35), 6, 4)
		1:
			ell(at + Vector3(0, 0.22 * s, 0), Vector3(0.46, 0.36, 0.40) * s, col, 11, 7)
			ell(at + Vector3(0.38 * s, 0.10 * s, 0.10), Vector3(0.26, 0.22, 0.24) * s, col.darkened(0.12), 9, 6)
		2:
			for i in 9:
				var a := lerpf(0.55, PI - 0.55, i / 8.0)
				rod([at, at + Vector3(cos(a) * 0.35, sin(a) * 0.62, 0) * s, at + Vector3(cos(a) * 0.52, sin(a) * 1.05, 0.04) * s], 0.026 * s, col, 4)


func _seabed(r: Rect2, back: float, bumps: int) -> void:
	var y := r.position.y
	b(r.position.x - 1.2, r.end.x + 1.1, y - 0.6, y + 0.04, back, ZB - 0.06, SAND)
	for i in bumps:
		var x := _rng.randf_range(r.position.x - 1.0, r.end.x + 1.0)
		var z := _rng.randf_range(back + 1.0, ZB - 1.0)
		ell(Vector3(clampf(x, r.position.x + 0.8, r.end.x - 1.0), y + 0.02, z), Vector3(_rng.randf_range(0.9, 2.0), _rng.randf_range(0.08, 0.2), _rng.randf_range(0.5, 1.0)), SAND.darkened(_rng.randf() * 0.08), 12, 5)


## 最后头那面水，两边各一堵也画成水的墙：斜着看不见隔壁那一池
func _backwater(nm: String, x0: float, x1: float, r: Rect2, back: float, m: ShaderMaterial) -> void:
	for x: float in [x0, x1]:
		var s := MeshInstance3D.new()
		var w := QuadMesh.new()
		w.size = Vector2(ZB - 0.3 - back, r.size.y + 9.0)
		s.name = nm + "_side"
		s.mesh = w
		s.material_override = m
		s.position = Vector3(x, r.position.y + w.size.y * 0.5 - 4.6, (ZB - 0.3 + back) * 0.5)
		s.rotation.y = PI * 0.5
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(s)
	var q := QuadMesh.new()
	q.size = Vector2(x1 - x0, r.size.y + 9.0)
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = q
	mi.material_override = m
	mi.position = Vector3((x0 + x1) * 0.5, r.position.y + q.size.y * 0.5 - 4.6, back)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _big_tank() -> void:
	var back := -13.0
	var mid := TANK.get_center().x
	var y := TANK.position.y
	_backwater("tank_water", 7.1, 22.1, TANK, back, _aqua({"water": 1.0, "span": Vector2(y, 6.6)}))
	_inside = true
	_begin()
	_seabed(TANK, back, 16)
	# 两边堆起来的礁，当中空着给鱼
	for k: Array in [[9.0, -6.0, 1.5, 1.5], [10.2, -8.0, 1.8, 2.5], [8.9, -9.5, 1.9, 3.7], [20.6, -5.6, 1.4, 1.2], [19.4, -8.4, 1.7, 2.0], [20.8, -9.0, 1.9, 3.3], [15.6, -11.8, 2.4, 1.1]]:
		for j in 4:
			var u := j / 3.0
			ell(Vector3(k[0] + _rng.randf_range(-0.4, 0.4), y + float(k[3]) * u * 0.85, k[1] + _rng.randf_range(-0.3, 0.3)), Vector3(float(k[2]) * lerpf(1.0, 0.45, u), float(k[3]) * 0.30 + 0.12, float(k[2]) * lerpf(0.7, 0.35, u)), Color("#7a6f8c").darkened(u * 0.12), 10, 6)
	var tint := ["#ff7f6e", "#ffb14a", "#e85a9a", "#9f7ae0", "#5fd0a0", "#ffd86a"]
	for i in 26:
		var left := i % 2 == 0
		var x := _rng.randf_range(8.9, 11.4) if left else _rng.randf_range(18.6, 20.9)
		if i > 20:
			x = _rng.randf_range(11.8, 18.2)
		_coral(Vector3(x, y + (0.02 if i > 20 else _rng.randf_range(0.0, 0.5)), _rng.randf_range(-7.2, -4.4)), i % 3, _rng.randf_range(0.6, 1.15), Color(tint[i % tint.size()]))
	_wet("reef", _aqua({"span": Vector2(y, 6.6), "thick": 0.095}))
	_inside = false
	var box := AABB(Vector3(4, 0, -16), Vector3(23, 7, 13))
	var water := {"span": Vector2(y, 6.6), "swim": 1.0, "thick": 0.085}
	# 沙丁鱼：一大团，绕成一只扁扁的圈
	var ball: Array = []
	for i in 300:
		var a := _rng.randf()
		var tube_a := _rng.randf() * TAU
		var tube_r := sqrt(_rng.randf())
		ball.append([a, 1.0 + cos(tube_a) * tube_r * 0.42, sin(tube_a) * tube_r * 1.05 * (0.8 + 0.4 * sin(a * TAU * 2.0)), _rng.randf_range(0.94, 1.06)])
	_school("sardines", _small(Color("#6fa0c8"), Color("#f2fbff"), 0.30, 0.34), _aqua(water.merged({"ring": Vector3(mid + 0.4, 3.45, -7.6), "oval": Vector2(2.3, 1.5), "pace": 0.42, "wag": 0.035, "body": 0.15})), ball, box)
	# 礁石边上的小鱼，三群
	for g: Array in [["#ff9a3c", "#ffe0a0", 10.2, 1.6, -5.4], ["#f2d13c", "#fff2b0", 19.6, 2.0, -5.6], ["#3f7bf0", "#8fd0ff", 12.6, 1.3, -6.2]]:
		var few: Array = []
		for i in 14:
			few.append([_rng.randf(), _rng.randf_range(0.6, 1.3), _rng.randf_range(-0.5, 0.6), _rng.randf_range(0.7, 1.3)])
		_school("reef_fish", _small(Color(g[0]), Color(g[1]), 0.26, 0.62), _aqua(water.merged({"ring": Vector3(g[2], g[3], g[4]), "oval": Vector2(1.3, 0.6), "pace": 0.34, "wag": 0.05, "body": 0.13})), few, box)
	# 鳐鱼：一张会扇的毯子
	var ray := _fish([[-0.42, 0.02, 0.04, 0.0], [-0.1, 0.09, 0.22, 0.0], [0.25, 0.10, 0.20, 0.0], [0.48, 0.02, 0.06, 0.0]], Color("#46608c"), Color("#eef6fa"), [
		[Vector3(0.40, 0.0, 0.10), Vector3(-0.02, 0.0, 0.95), Vector3(-0.30, 0.0, 0.10), Color("#4e6a98")], [Vector3(0.40, 0.0, -0.10), Vector3(-0.30, 0.0, -0.10), Vector3(-0.02, 0.0, -0.95), Color("#4e6a98")],
		[Vector3(-0.40, 0.01, 0.012), Vector3(-1.30, 0.0, 0.0), Vector3(-0.40, 0.01, -0.012), Color("#3a5078")]], 6)
	_school("rays", ray, _aqua(water.merged({"ring": Vector3(mid - 0.8, 2.3, -7.0), "oval": Vector2(4.6, 1.7), "pace": 0.16, "wag": 0.02, "flap": 0.42, "body": 0.6})), [[0.05, 1.0, 1.7, 1.0], [0.42, 0.85, -0.7, 1.15], [0.74, 1.1, 0.7, 0.9]], box)
	# 海龟
	var turtle := _fish([[-0.40, 0.04, 0.10, 0.0], [-0.15, 0.20, 0.36, 0.02], [0.18, 0.19, 0.34, 0.02], [0.38, 0.08, 0.12, 0.0], [0.56, 0.08, 0.08, 0.02], [0.66, 0.02, 0.03, 0.02]], Color("#7d9a52"), Color("#f0e2a8"), [
		[Vector3(0.28, 0.0, 0.26), Vector3(-0.16, -0.05, 0.95), Vector3(0.02, 0.0, 0.26), Color("#93ab5c")], [Vector3(0.28, 0.0, -0.26), Vector3(0.02, 0.0, -0.26), Vector3(-0.16, -0.05, -0.95), Color("#93ab5c")],
		[Vector3(-0.24, 0.0, 0.22), Vector3(-0.62, 0.0, 0.46), Vector3(-0.38, 0.0, 0.10), Color("#93ab5c")], [Vector3(-0.24, 0.0, -0.22), Vector3(-0.38, 0.0, -0.10), Vector3(-0.62, 0.0, -0.46), Color("#93ab5c")]], 8)
	_school("turtle", turtle, _aqua(water.merged({"ring": Vector3(mid - 2.0, 3.2, -6.0), "oval": Vector2(3.4, 1.0), "pace": 0.11, "wag": 0.0, "flap": 0.5, "body": 0.6})), [[0.62, 1.0, 0.0, 1.0]], box)
	# 鲸鲨：从左头慢慢过到右头，绕到后头再回来
	var grey := Color("#4f6f94")
	var whale := _fish([[-2.55, 0.10, 0.05, 0.10], [-1.9, 0.20, 0.16, 0.06], [-0.9, 0.46, 0.44, 0.02], [0.3, 0.60, 0.62, 0.0], [1.4, 0.56, 0.62, 0.02], [2.1, 0.40, 0.56, 0.06], [2.5, 0.22, 0.46, 0.08], [2.62, 0.0, 0.0, 0.08]], grey, Color("#eaf4f8"), [
		[Vector3(-2.40, 0.12, 0), Vector3(-3.15, 1.05, 0), Vector3(-2.72, 0.10, 0), grey], [Vector3(-2.40, 0.08, 0), Vector3(-2.72, 0.10, 0), Vector3(-3.0, -0.55, 0), grey],
		[Vector3(-0.35, 0.50, 0), Vector3(-1.05, 1.10, 0), Vector3(-1.05, 0.42, 0), grey],
		[Vector3(1.25, -0.25, 0.50), Vector3(0.35, -0.55, 1.65), Vector3(0.55, -0.25, 0.50), grey], [Vector3(1.25, -0.25, -0.50), Vector3(0.55, -0.25, -0.50), Vector3(0.35, -0.55, -1.65), grey]], 12)
	_school("whale", whale, _aqua(water.merged({"ring": Vector3(mid, 4.1, -10.2), "oval": Vector2(6.4, 1.7), "pace": 0.075, "wag": 0.30, "body": 2.8, "dots": 1.0})), [[0.17, 1.0, 0.0, 1.0]], box)


func _penguin(at: Vector3, s: float, yaw: float) -> void:
	var t := Basis(Vector3.UP, yaw)
	ell(at + Vector3(0, 0.46, 0) * s, Vector3(0.27, 0.46, 0.25) * s, Color("#26324a"), 12, 9)
	ell(at + t * Vector3(0, 0.42, 0.07) * s, Vector3(0.21, 0.38, 0.20) * s, Color("#f6f8f4"), 12, 8, "flat")
	ell(at + Vector3(0, 0.98, 0.02) * s, Vector3(0.18, 0.17, 0.18) * s, Color("#26324a"), 12, 8)
	for e: float in [-1.0, 1.0]:
		ell(at + t * Vector3(e * 0.11, 0.99, 0.11) * s, Vector3(0.05, 0.08, 0.08) * s, Color("#f6f8f4"), 8, 6, "flat")
		ell(at + t * Vector3(e * 0.10, 1.01, 0.178) * s, Vector3(0.018, 0.022, 0.014) * s, Color("#141820"), 6, 4, "flat")
		ell(at + t * Vector3(e * 0.28, 0.52, 0.0) * s, Vector3(0.05, 0.28, 0.11) * s, Color("#2f3d58"), 8, 6)
		ell(at + t * Vector3(e * 0.11, 0.02, 0.12) * s, Vector3(0.09, 0.03, 0.14) * s, Color("#f0983c"), 7, 4)
	ell(at + t * Vector3(0, 0.95, 0.21) * s, Vector3(0.035, 0.03, 0.09) * s, Color("#f0983c"), 7, 5)


## 企鹅：后头一堵冰墙，一块块冰台子，前头是水
func _penguins() -> void:
	var back := -8.4
	var y := POOL.position.y
	var ice := {"top_col": Color("#f2fbff"), "mid_col": Color("#b5dff0"), "deep_col": Color("#2f8fc0"), "span": Vector2(y, 3.6), "thick": 0.05}
	_backwater("ice_wall", 1.2, 7.0, POOL, back, _aqua(ice.merged({"water": 1.0})))
	_inside = true
	_begin()
	b(1.3, 6.95, y - 0.5, y + 0.02, back, ZB - 0.06, Color("#8fcbe4"))
	for k: Array in [[1.8, 4.0, 0.95, -6.9], [3.6, 5.8, 0.70, -6.3], [5.2, 6.9, 1.15, -7.2], [2.6, 3.6, 1.75, -7.8], [5.6, 6.8, 1.95, -8.0]]:
		var c := Vector3((k[0] + k[1]) * 0.5, 0, k[3])
		var pts: Array = []
		for i in 9:
			var a := TAU * i / 9.0
			pts.append(Vector2(cos(a) * (k[1] - k[0]) * 0.5 * _rng.randf_range(0.86, 1.06), sin(a) * 0.75 * _rng.randf_range(0.86, 1.06)))
		prism(pts, y - 0.2, y + k[2], Color("#eef8fc"), Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), c))
	for q: Array in [[2.4, 0.95, -6.6, 0.3, 0.92], [3.3, 0.95, -6.7, -0.2, 0.84], [4.3, 0.70, -6.0, 0.1, 1.0], [5.05, 0.70, -6.1, -0.5, 0.62], [5.75, 1.15, -7.0, -0.3, 0.95], [6.5, 1.15, -7.0, 0.2, 0.88], [3.0, 1.75, -7.7, 0.4, 0.8]]:
		_penguin(Vector3(q[0], y + q[1], q[2]), q[4], q[3])
	_wet("ice", _aqua(ice))
	_inside = false
	# 水里两只，游起来像小鱼雷
	var swimmer := _fish([[-0.36, 0.03, 0.04, 0.0], [-0.12, 0.15, 0.15, 0.0], [0.16, 0.14, 0.14, 0.0], [0.34, 0.09, 0.09, 0.02], [0.46, 0.015, 0.015, 0.0]], Color("#26324a"), Color("#f6f8f4"), [
		[Vector3(0.14, 0, 0.12), Vector3(-0.10, -0.04, 0.42), Vector3(-0.02, 0, 0.12), Color("#2f3d58")], [Vector3(0.14, 0, -0.12), Vector3(-0.02, 0, -0.12), Vector3(-0.10, -0.04, -0.42), Color("#2f3d58")]], 8)
	_school("divers", swimmer, _aqua(ice.merged({"swim": 1.0, "ring": Vector3(4.5, y + 0.36, -4.7), "oval": Vector2(1.9, 0.5), "pace": 0.6, "wag": 0.03, "flap": 0.5, "body": 0.4})), [[0.1, 1.0, 0.0, 1.0], [0.55, 0.8, 0.12, 1.2]], AABB(Vector3(1, 0, -9), Vector3(9, 4, 6)))


## 一只水母：半圆的伞，底下八条须子。伞高 1、半径 1，顶点往下是负的
func _jelly() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 12
	var rings := 4
	var at := func(j: int, i: int) -> Vector3:
		var a := PI * 0.5 * j / rings
		var t := TAU * i / seg
		return Vector3(cos(t) * sin(a), cos(a) * 0.95, sin(t) * sin(a))
	for j in rings:
		for i in seg:
			for v: Vector3 in [at.call(j, i), at.call(j + 1, i), at.call(j, i + 1), at.call(j, i + 1), at.call(j + 1, i), at.call(j + 1, i + 1)]:
				st.set_normal(v.normalized())
				st.add_vertex(v)
	for i in 7:
		var t := TAU * i / 7.0
		var r := 0.30 if i % 2 == 0 else 0.62
		var w := 0.13 if i % 2 == 0 else 0.05
		var ln := 1.9 if i % 2 == 0 else 1.5
		for j in 5:
			var u0 := j / 5.0
			var u1 := (j + 1) / 5.0
			var a := Vector3(cos(t) * r, -0.06 - ln * u0, sin(t) * r)
			var c := Vector3(cos(t) * r, -0.06 - ln * u1, sin(t) * r)
			var s0 := Vector3(w * (1.0 - u0 * 0.8), 0, 0)
			var s1 := Vector3(w * (1.0 - u1 * 0.8), 0, 0)
			for v: Vector3 in [a - s0, a + s0, c - s1, c - s1, a + s0, c + s1]:
				st.set_normal(Vector3(0, 0, 1))
				st.add_vertex(v)
	st.index()
	return st.commit()


func _jelly_wall() -> void:
	var back := -7.6
	var y := JELLY.position.y
	_backwater("jelly_water", 22.2, 32.6, JELLY, back, _aqua({"water": 1.0, "span": Vector2(y - 0.4, 4.6), "top_col": Color("#4a5fd8"), "mid_col": Color("#2a2a86"), "deep_col": Color("#150f42")}))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _jelly()
	mm.instance_count = 44
	for i in mm.instance_count:
		var z := lerpf(ZB - 0.5, back + 0.6, pow((i + 0.5) / mm.instance_count, 0.8))
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.BACK, _rng.randf_range(-0.35, 0.35)), Vector3(JELLY.position.x + 0.1 + fposmod(i * 3.17, JELLY.size.x + 0.6), 0.0, z)))
		mm.set_instance_custom_data(i, Color(fposmod(i * 0.618, 1.0), _rng.randf_range(0.15, 0.32) * (1.3 if i % 9 == 0 else 1.0), 0, 0))
	var m := ShaderMaterial.new()
	m.shader = SHIMMER
	m.set_shader_parameter("rise", Vector2(y + 0.5, 3.7))
	m.set_shader_parameter("turn", 26.0)
	m.set_shader_parameter("col_a", Color("#58b8ff"))
	m.set_shader_parameter("col_b", Color("#ff6fc0"))
	m.set_shader_parameter("power", 1.25)
	var mi := MultiMeshInstance3D.new()
	mi.name = "jellies"
	mi.multimesh = mm
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3(21, 0, -9), Vector3(12, 5, 6))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## 三面玻璃投在地上的水光
func _shine() -> void:
	for k: Array in [[TANK, Color("#4fc4f0"), 1.1, 4.9], [POOL, Color("#9fdcf0"), 0.75, 4.0], [JELLY, Color("#7a7cff"), 0.85, 4.4]]:
		var r: Rect2 = k[0]
		var pm := PlaneMesh.new()
		pm.size = Vector2(r.size.x + 1.0, k[3])
		var m := ShaderMaterial.new()
		m.shader = SHIMMER
		m.set_shader_parameter("kind", 1)
		m.set_shader_parameter("col_a", k[1])
		m.set_shader_parameter("power", k[2])
		var mi := MeshInstance3D.new()
		mi.name = "shine"
		mi.mesh = pm
		mi.material_override = m
		mi.position = Vector3(r.get_center().x, 0.012, ZB + 0.1 + float(k[3]) * 0.5)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## 灯都是水的颜色，白天黑夜一样亮（末一个参数 1）
func _lights() -> void:
	_flood(Vector3(1.6, 2.1, -0.6), Color(1.0, 0.80, 0.56), 4.4, 0.95, 1.0)
	_flood(Vector3(5.2, 1.9, -1.2), Color(0.70, 0.90, 1.0), 5.0, 0.80, 1.0)
	for x: float in [10.6, 14.8, 19.0]:
		_flood(Vector3(x, 2.2, -0.6), Color(0.36, 0.70, 1.0), 5.6, 0.95, 1.0)
	_flood(Vector3(24.2, 2.0, -1.2), Color(0.62, 0.52, 1.0), 4.8, 0.80, 1.0)
	_flood(Vector3(29.0, 2.0, -1.2), Color(0.86, 0.48, 0.92), 4.8, 0.72, 1.0)


# ---------------------------------------------------------------- 天光：外头几点都一样

## 调色：青蓝的底，不跟着外头的早晚走
func develop(post: ShaderMaterial) -> void:
	for k: Array in [["glow", 0.42], ["glow_col", Color("#8fe0ff")], ["wash", 0.0], ["cool", Color(0.47, 0.51, 0.53)], ["warm", Color(0.51, 0.505, 0.49)],
			["punch", 0.10], ["vivid", 1.0], ["gain", 1.04], ["clean", 0.0], ["ripe", 0.0], ["corner_soft", 0.30], ["pool", 0.18]]:
		post.set_shader_parameter(k[0], k[1])


func air(st: Node) -> void:
	st.env.ambient_light_color = Color("#3b4f74")
	st.sun.light_color = Color("#6f9fd8")
	st.sun.light_energy = 0.55
	# 几乎从头顶照下来：斜一点，屋里那层「前墙的窗格」（set_shade 的 gobo）就会一格格落在地上，这儿没有窗
	st.sun.look_at_from_position(Vector3.ZERO, Vector3(0.18, -0.95, -0.055).normalized(), Vector3.FORWARD)
	st.fill.visible = true
	st.fill.light_color = Color(1.0, 0.88, 0.80)
	st.fill.light_energy = 0.34
	st.rim.light_color = Color("#74d4ff")
	st.rim.light_energy = 0.95
	st.rim.look_at_from_position(Vector3.ZERO, Vector3(-0.35, -0.42, 0.84).normalized(), Vector3.UP)
