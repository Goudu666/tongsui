extends RefCounted
## 街边的地铁口（docs/METRO3D.md「街上那一头」）：搭在哪片街上都行，给它一个 town_kit 的搭手。
##   Mouth.build(town, 在哪, 朝哪, {"名": "东大街", "字": "A", "色": "#D9364F", "深": 3.3})      放在 town.flush() 之前
##   Mouth.fence(town, 在哪, 朝哪, {"名": "东大街", "深": 3.3})      没通车的那几年：一样的占地，铁皮围一圈
## +Z 是门脸；平面图上「朝」多少度，转角就是 PI - deg_to_rad(朝)。占地 WIDE（连台阶 5 米）× 深（没给就 DEEP，再浅也要 3 米）。
## 走进门口过了 LINE 那条线就该下站了（entered）；里头走不下去，有个矮盒子挡着。
## 样子跟着 town.era 走：old 是八四年那种平顶的小房子，房檐上头立着红字；别的年代是玻璃雨篷。{"样": "old"} 能点名要。
## 一站一座：同一个「名」搭过了，再叫就不搭（街上和块里各叫一回也不会叠两座）。
## 街上的地不用挖洞：往下去的楼梯是一块贴地的板算出来的（metro_hole.gdshader）。

const WIDE := 4.3
const DEEP := 6.6
const LINE := 1.05                  ## 门脸往里几米算进了站
const HOLE := preload("res://shaders/3d/metro_hole.gdshader")
const INK_P := Color("#2b2a33")
const PALE := Color("#efe9dc")
const STEEL := Color("#b9bec1")


## 一样自己亮的、一样玻璃：街上那套料里没有，头一回用的时候添进去
static func _mats(kit: Node3D) -> void:
	if not kit._mats.has("metro_lit"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		kit._mats["metro_lit"] = m
	if not kit._mats.has("metro_glass"):
		var g := StandardMaterial3D.new()
		g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		g.vertex_color_use_as_albedo = true
		g.albedo_color = Color(0.72, 0.88, 0.90, 0.26)
		g.cull_mode = BaseMaterial3D.CULL_DISABLED
		g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		kit._mats["metro_glass"] = g


static func build(kit: Node3D, pos: Vector3, yaw: float, spec: Dictionary) -> void:
	if _stood(kit, spec):
		return
	_mats(kit)
	var col := Color(str(spec.get("色", "#2E8B7A")))
	var deep := depth(spec)
	if str(spec.get("样", kit.era)) == "old":
		_lodge(kit, pos, yaw, spec, col, deep)
		return
	kit.at(pos, yaw, func() -> void:
		var w := WIDE * 0.5
		# 两级台阶：下雨水倒灌不进去
		kit.bx("stone", -w - 0.3, w + 0.3, 0.0, 0.10, -deep, 0.55)
		kit.bx("stone", -w, w, 0.10, 0.20, -deep, 0.25)
		kit.bx("flat", -w, w, 0.20, 0.205, 0.10, 0.22, Color("#e8b23a"))
		# 三面矮墙：红砖，压一道石头，上头是玻璃
		for s: float in [-1.0, 1.0]:
			kit.bx("redbrick", s * w, s * (w - 0.22), 0.20, 1.05, -deep + 0.1, 0.0)
			kit.bx("stone", s * (w + 0.04), s * (w - 0.26), 1.05, 1.15, -deep + 0.06, 0.04)
			_pane(kit, Vector3(s * (w - 0.11), 1.15, -0.1), Vector3(s * (w - 0.11), 1.15, -deep + 0.2), 3.02, 3.44)
			var n := 5 if deep > 5.0 else 3
			for k in n:
				var z := -0.06 - k * (deep - 0.3) / (n - 1.0)
				kit.bx("c", s * (w - 0.05), s * (w - 0.17), 0.20 if k == 0 else 1.15, 3.05 + k * 0.40 / (n - 1.0), z - 0.06, z + 0.06, INK_P)
		kit.bx("redbrick", -w, w, 0.20, 1.05, -deep + 0.1, -deep + 0.32)
		kit.bx("stone", -w - 0.04, w + 0.04, 1.05, 1.15, -deep + 0.06, -deep + 0.36)
		_pane(kit, Vector3(-w + 0.1, 1.15, -deep + 0.21), Vector3(w - 0.1, 1.15, -deep + 0.21), 3.44, 3.44)
		# 顶：往后翘的一片玻璃，底下几根钢梁
		var a := Vector3(0, 3.06, 0.95)
		var c := Vector3(0, 3.62, -deep - 0.1)
		kit.quad("metro_glass", a + Vector3(-w - 0.25, 0, 0), a + Vector3(w + 0.25, 0, 0), c + Vector3(w + 0.25, 0, 0), c + Vector3(-w - 0.25, 0, 0), Vector3.UP)
		for k in 6:
			var p := a.lerp(c, k / 5.0)
			kit.bx("c", -w - 0.25, w + 0.25, p.y - 0.10, p.y - 0.01, p.z - 0.05, p.z + 0.05, INK_P)
		for s: float in [-1.0, 1.0]:
			kit.rod([a + Vector3(s * (w + 0.22), -0.05, 0), c + Vector3(s * (w + 0.22), -0.05, 0)], 0.055, INK_P, 6)
		# 门头
		kit.bx("c", -w - 0.25, w + 0.25, 2.96, 3.62, 0.86, 1.02, INK_P)
		kit.bx("metro_lit", -w - 0.25, w + 0.25, 2.88, 2.96, 0.86, 1.03, col)
		_badge(kit, Vector3(-w + 0.28, 3.29, 1.025), 0.24, col)
		_say(kit, "%s站" % str(spec.get("名", "")).trim_suffix("站"), Vector3(0.05, 3.29, 1.05), 0.0052, Color("#f6f1e6"), 60.0)
		kit.bx("metro_lit", w - 0.52, w + 0.02, 3.07, 3.52, 1.02, 1.03, Color("#e8b23a"))
		_say(kit, str(spec.get("字", "A")), Vector3(w - 0.25, 3.295, 1.05), 0.0050, INK_P, 50.0)
		kit.bx("metro_lit", -1.5, 1.5, 2.84, 2.87, 0.2, 0.34, Color("#fff6e2"))
		_post(kit, w, col, bool(spec.get("立牌", false)))
		# 墙上的首末班车牌、盲道
		kit.at(Vector3(-w - 0.005, 0, -deep * 0.5 + 0.2), -PI * 0.5, func() -> void:
			kit.bx("c", -0.55, 0.55, 0.42, 0.95, 0.0, 0.03, PALE)
			kit.bx("flat", -0.55, 0.55, 0.87, 0.95, 0.03, 0.035, col)
			_say(kit, "首班 6:00   末班 22:30", Vector3(0, 0.64, 0.045), 0.0016, INK_P, 12.0))
		for k in 5:
			kit.bx("flat", -0.18, 0.18, 0.0 if k > 0 else 0.10, 0.012 if k > 0 else 0.112, 0.32 + k * 0.42, 0.68 + k * 0.42, Color("#e0ab38"))
		_stairs(kit, w, deep, col)
		kit._add_lamp(Vector3(0, 2.5, -1.4), Color(1.0, 0.86, 0.62), 5.0, 1.0)
		kit.solid(-w - 0.1, -w + 0.3, -deep, 0.05, 3.3)
		kit.solid(w - 0.3, w + 0.1, -deep, 0.05, 3.3)
		kit.solid(-w, w, -deep, -LINE - 0.6, 1.2)
		if spec.get("立牌", false):
			kit.solid(w + 0.72, w + 1.18, 0.22, 0.46, 4.5))


## 远远就认得出的牌子：地方够就在门边立一根，地方不够就竖在雨篷上头，不多占地
static func _post(kit: Node3D, w: float, col: Color, stand: bool) -> void:
	var p := Vector3(w + 0.95, 0.0, 0.34) if stand else Vector3(-w + 0.28, 1.0, 0.94)
	kit.bx("c", p.x - 0.20, p.x + 0.20, 0.0 if stand else 3.60, 4.5 + p.y, p.z - 0.09, p.z + 0.09, INK_P)
	kit.bx("metro_lit", p.x - 0.22, p.x + 0.22, 2.2 if stand else 3.62, 2.28 if stand else 3.70, p.z - 0.11, p.z + 0.11, col)
	for f: int in 2:
		kit.at(p, PI * f, func() -> void:
			_badge(kit, Vector3(0, 4.12, 0.095), 0.17, col)
			_say(kit, "地\n铁", Vector3(0, 3.28, 0.105), 0.0040, Color("#f6f1e6"), 50.0))


## 往下去的楼梯
static func _stairs(kit: Node3D, w: float, deep: float, col: Color) -> void:
	var hole := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2((w - 0.22) * 2.0, deep - 0.6)
	pm.center_offset = Vector3(0, 0, -pm.size.y * 0.5)
	hole.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = HOLE
	m.set_shader_parameter("wide", w - 0.22)
	m.set_shader_parameter("deep", pm.size.y)
	m.set_shader_parameter("line", col)
	hole.material_override = m
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hole.position = Vector3(0, 0.212, -0.28)
	kit.add_child(hole)


## 八四年那种：一间平顶的小房子，奶黄的墙，水磨石的门框，房檐上头立着红字的站名
static func _lodge(kit: Node3D, pos: Vector3, yaw: float, spec: Dictionary, col: Color, deep: float) -> void:
	kit.at(pos, yaw, func() -> void:
		var w := WIDE * 0.5
		var gate := 1.45                    # 门洞半宽
		kit.bx("stone", -w - 0.3, w + 0.3, 0.0, 0.10, -deep, 0.55)
		kit.bx("stone", -w, w, 0.10, 0.20, -deep, 0.25)
		for s: float in [-1.0, 1.0]:
			kit.bx("parkwall", s * w, s * (w - 0.22), 0.20, 3.16, -deep + 0.1, 0.0)
			kit.bx("redbrick", s * (w + 0.03), s * (w - 0.24), 0.20, 1.02, -deep + 0.07, 0.03)
			kit.bx("stone", s * (w + 0.06), s * (w - 0.24), 1.02, 1.10, -deep + 0.04, 0.06)
			kit.bx("parkwall", s * (w - 0.22), s * gate, 0.20, 3.16, -0.24, 0.0)
			kit.bx("redbrick", s * (w - 0.2), s * (gate + 0.12), 0.20, 1.02, 0.0, 0.03)
			kit.bx("stone", s * (gate + 0.14), s * (gate - 0.02), 0.20, 2.62, -0.28, 0.07)
			for k in 7:      # 推到两边的铁栅栏门
				kit.bx("c", s * (gate - 0.05 - k * 0.055), s * (gate - 0.07 - k * 0.055), 0.24, 2.42, -0.20 - 0.05 * (k % 2), -0.17 - 0.05 * (k % 2), Color("#3f5f5a"))
			var n := maxi(1, int((deep - 1.0) / 1.75))
			for k in n:      # 一排高窗，钢窗框
				var z := -0.25 - (k + 0.5) * (deep - 0.6) / n
				kit.bx("c", s * (w + 0.035), s * (w - 0.24), 1.52, 2.56, z - 0.58, z + 0.58, Color("#3f5f5a"))
				for h: int in 2:
					kit.bx("metro_lit", s * (w + 0.042), s * (w - 0.25), 1.58, 2.50, z - 0.52 + h * 0.54, z - 0.02 + h * 0.54, Color("#a9c6c4"))
				kit.bx("stone", s * (w + 0.10), s * (w - 0.1), 1.45, 1.52, z - 0.66, z + 0.66)
		kit.bx("parkwall", -w, w, 0.20, 3.16, -deep + 0.1, -deep + 0.32)
		kit.bx("parkwall", -gate - 0.1, gate + 0.1, 2.62, 3.16, -0.24, 0.0)
		kit.bx("stone", -gate - 0.14, gate + 0.14, 2.50, 2.66, -0.28, 0.07)
		# 平顶：一圈厚檐口，门前多挑出来半米多，底下一盏吸顶灯
		kit.bx("stone", -w - 0.28, w + 0.28, 3.16, 3.42, -deep - 0.1, 0.78)
		kit.bx("c", -w - 0.29, w + 0.29, 3.18, 3.25, -deep - 0.11, 0.79, col.lerp(Color("#8a4038"), 0.35))
		kit.bx("parkwall", -w, w, 3.42, 3.56, -deep + 0.1, 0.45)
		kit.bx("metro_lit", -0.42, 0.42, 3.11, 3.16, 0.22, 0.44, Color("#fff0cf"))
		kit.bx("metro_lit", -0.9, 0.9, 3.06, 3.10, -1.5, -1.3, Color("#fff0cf"))
		# 房檐上头一排红字，后头是角铁架子
		var title := "%s站" % str(spec.get("名", "")).trim_suffix("站")
		var half := 0.36 * title.length() + 0.10
		for y: float in [3.62, 4.16]:
			kit.bx("c", -half - 0.5, half, y, y + 0.03, 0.55, 0.58, Color("#565c60"))
		for s: float in [-1.0, 0.0, 1.0]:
			kit.bx("c", s * (half + 0.2) - 0.265, s * (half + 0.2) - 0.235, 3.42, 4.30, 0.55, 0.58, Color("#565c60"))
			kit.rod([Vector3(s * (half + 0.2) - 0.25, 4.1, 0.55), Vector3(s * (half + 0.2) - 0.25, 3.5, 0.05)], 0.014, Color("#565c60"), 4)
		for k in title.length():
			var x := -half + 0.46 + k * 0.72
			kit.bx("c", x - 0.32, x + 0.32, 3.60, 4.24, 0.58, 0.62, Color("#f6efdc"))
			_say(kit, title[k], Vector3(x, 3.92, 0.635), 0.0068, Color("#cf2c26"), 90.0)
		_badge(kit, Vector3(-half - 0.22, 3.92, 0.60), 0.30, Color("#d8342c"))
		_say(kit, "地 下 铁 道", Vector3(0, 2.90, 0.02), 0.0046, Color("#a83228"), 45.0)
		kit.at(Vector3(w - 0.33, 0, 0.032), 0.0, func() -> void:      # 门边的木牌子：首末班车
			kit.bx("c", -0.20, 0.20, 1.32, 2.28, 0.0, 0.03, PALE)
			_say(kit, "首\n班\n六\n点", Vector3(0, 1.81, 0.04), 0.0017, INK_P, 14.0))
		_stairs(kit, w, deep, Color("#b6604a"))
		kit._add_lamp(Vector3(0, 2.6, -1.0), Color(1.0, 0.82, 0.55), 5.0, 1.0)
		kit.solid(-w - 0.1, -w + 0.3, -deep, 0.05, 3.5)
		kit.solid(w - 0.3, w + 0.1, -deep, 0.05, 3.5)
		for s: float in [-1.0, 1.0]:
			kit.solid(minf(s * w, s * gate), maxf(s * w, s * gate), -0.26, 0.05, 3.5)
		kit.solid(-w, w, -deep, -LINE - 0.6, 1.2))


## 没通车、停着重修的那几年：铁皮围一圈，两米四高。一样的占地，人绕着走
static func fence(kit: Node3D, pos: Vector3, yaw: float, spec: Dictionary) -> void:
	if _stood(kit, spec):
		return
	_mats(kit)
	var deep := depth(spec)
	var w := WIDE * 0.5 + 0.28
	var mid := Vector3(0, 0, (0.5 - deep) * 0.5)
	var l := (deep + 0.5) * 0.5
	kit.at(pos, yaw, func() -> void:
		for q: Array in [[0.0, w, l], [PI * 0.5, l, w], [PI, w, l], [-PI * 0.5, l, w]]:
			var run: float = q[1]
			var front: bool = q[0] == 0.0
			kit.at(mid + Basis(Vector3.UP, q[0]) * Vector3(0, 0, q[2]), q[0], func() -> void:
				kit.bx("stone", -run, run, 0.0, 0.22, -0.14, 0.02)
				var n := int(roundf(run * 2.0 / 1.25))
				var step := run * 2.0 / n
				for i in n:      # 一张一张的瓦楞铁，新旧不一样
					var x := -run + i * step
					var iron: Color = [Color("#4f8a9c"), Color("#5a97a6"), Color("#487f93")][(i * 2 + int(run * 3.0)) % 3]
					kit.bx("c", x + 0.01, x + step - 0.01, 0.20, 2.34, -0.08, -0.05, iron.darkened(0.16))
					for k in 5:
						kit.bx("c", x + step * (k + 0.28) / 5.0, x + step * (k + 0.76) / 5.0, 0.20, 2.34, -0.05, -0.022, iron)
				kit.bx("c", -run, run, 2.32, 2.40, -0.10, 0.0, Color("#e9e4d6"))
				for i in int(run * 2.0 / 0.5):      # 底下一道红白的警示条
					kit.bx("c", -run + i * 0.5, minf(run, -run + i * 0.5 + 0.5), 0.30, 0.48, -0.02, -0.012, Color("#d8443c") if i % 2 else Color("#f2ece0"))
				if front:
					kit.bx("c", -1.16, 1.16, 1.02, 2.06, -0.02, 0.02, Color("#f4eee1"))
					kit.bx("c", -1.16, 1.16, 1.02, 1.12, 0.02, 0.024, Color("#d8443c"))
					_say(kit, "停 运", Vector3(0.0, 1.64, 0.03), 0.0088, Color("#c8342c"), 70.0)
				elif q[0] == PI:
					kit.bx("c", -0.62, 0.62, 0.92, 1.92, -0.02, 0.012, Color("#f4eee1"))
					kit.bx("c", -0.50, 0.50, 1.44, 1.47, 0.012, 0.016, Color("#d8443c"))
					for k in 4:
						kit.prism(kit.arc(-0.45 + k * 0.30, 1.455, 0.045, 0.045, 10, 0.0, TAU * 0.9), 0.016, 0.02, Color("#2b2a33")))
		for s: float in [-1.0, 1.0]:      # 角上两盏红灯，夜里亮着
			kit.bx("c", s * w - 0.05, s * w + 0.05, 2.40, 2.46, mid.z + l - 0.10, mid.z + l, INK_P)
			kit.bx("metro_lit", s * w - 0.04, s * w + 0.04, 2.46, 2.58, mid.z + l - 0.09, mid.z + l - 0.01, Color("#f2563e"))
		kit.solid(-w, w, mid.z - l, mid.z + l, 2.4))


static func depth(spec: Dictionary) -> float:
	return maxf(3.0, float(spec.get("深", DEEP)))


static func _stood(kit: Node3D, spec: Dictionary) -> bool:
	var tag := "metro_" + str(spec.get("名", "")).md5_text()
	if kit.has_meta(tag):
		return true
	kit.set_meta(tag, true)
	return false


## 一片玻璃，两头各多高
static func _pane(kit: Node3D, a: Vector3, c: Vector3, ya: float, yc: float) -> void:
	kit.quad("metro_glass", a, Vector3(a.x, ya, a.z), Vector3(c.x, yc, c.z), c, (c - a).cross(Vector3.UP).normalized())


## 字：街上的搭手没有 sign_text，自己亮的字在这儿写
static func _say(kit: Node3D, text: String, p: Vector3, px: float, col: Color, far: float) -> void:
	var l: Label3D = kit.words(text, p, px, col, far)
	l.shaded = false


## 站标：一个圆，当中一道拱、两条轨
static func _badge(kit: Node3D, p: Vector3, rad: float, col: Color) -> void:
	var xf := Transform3D(Basis(), p)
	var ring := func(r0: float, lift: float, c: Color) -> void:
		kit.prism(kit.arc(0.0, 0.0, r0, r0, 24, 0.0, TAU - 0.26), lift, lift + 0.003, c, xf, "metro_lit")
	ring.call(rad, 0.0, Color("#f6f1e6"))
	ring.call(rad * 0.84, 0.003, col)
	kit.prism(kit.arc(0.0, -rad * 0.10, rad * 0.52, rad * 0.52, 14, 0.0, PI), 0.006, 0.009, Color("#f6f1e6"), xf, "metro_lit")
	kit.prism(kit.arc(0.0, -rad * 0.10, rad * 0.26, rad * 0.26, 12, 0.0, PI), 0.009, 0.012, col, xf, "metro_lit")
	kit.prism([Vector2(-rad * 0.56, -rad * 0.34), Vector2(rad * 0.56, -rad * 0.34), Vector2(rad * 0.56, -rad * 0.20), Vector2(-rad * 0.56, -rad * 0.20)], 0.006, 0.009, Color("#f6f1e6"), xf, "metro_lit")


## 脚下这一点进没进站口（世界坐标）
static func entered(p: Vector3, pos: Vector3, yaw: float, deep := DEEP) -> bool:
	var l := Basis(Vector3.UP, -yaw) * (p - pos)
	return absf(l.x) < WIDE * 0.5 and l.z < -LINE + 0.75 and l.z > -deep


## 从站里出来站在哪、脸朝哪：[脚下, yaw（0 朝北，往东为正）]
static func door(pos: Vector3, yaw: float) -> Array:
	return [pos + Basis(Vector3.UP, yaw) * Vector3(0, 0, 1.5), wrapf(PI - yaw, -PI, PI)]
