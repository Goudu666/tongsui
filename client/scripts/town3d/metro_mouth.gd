extends RefCounted
## 街边的地铁口（docs/METRO3D.md「街上那一头」）：搭在哪片街上都行，给它一个 town_kit 的搭手。
##   Mouth.build(town, 在哪, 朝哪, {"名": "东大街", "字": "A", "色": "#D9364F"})      放在 town.flush() 之前
## +Z 是门脸。占地 WIDE × DEEP，后头地方不够就在那张表里写「深」（米）。走进门口过了 LINE 那条线就该下站了（entered）；里头走不下去，有个矮盒子挡着。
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
	_mats(kit)
	var col := Color(str(spec.get("色", "#2E8B7A")))
	var deep := float(spec.get("深", DEEP))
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
			for k in 5:
				var z := -0.06 - k * (deep - 0.3) / 4.0
				kit.bx("c", s * (w - 0.05), s * (w - 0.17), 0.20 if k == 0 else 1.15, 3.05 + k * 0.10, z - 0.06, z + 0.06, INK_P)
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
		# 门口立着的牌子：远远就认得出
		kit.bx("c", w + 0.75, w + 1.15, 0.0, 4.5, 0.25, 0.43, INK_P)
		kit.bx("metro_lit", w + 0.73, w + 1.17, 2.2, 2.28, 0.23, 0.45, col)
		for f: int in 2:
			kit.at(Vector3(w + 0.95, 0, 0.34), PI * f, func() -> void:
				_badge(kit, Vector3(0, 4.12, 0.095), 0.17, col)
				_say(kit, "地\n铁", Vector3(0, 3.28, 0.105), 0.0040, Color("#f6f1e6"), 50.0))
		# 墙上的首末班车牌、盲道
		kit.at(Vector3(-w - 0.005, 0, -1.6), -PI * 0.5, func() -> void:
			kit.bx("c", -0.55, 0.55, 0.42, 0.95, 0.0, 0.03, PALE)
			kit.bx("flat", -0.55, 0.55, 0.87, 0.95, 0.03, 0.035, col)
			_say(kit, "首班 6:00   末班 22:30", Vector3(0, 0.64, 0.045), 0.0016, INK_P, 12.0))
		for k in 5:
			kit.bx("flat", -0.18, 0.18, 0.0 if k > 0 else 0.10, 0.012 if k > 0 else 0.112, 0.32 + k * 0.42, 0.68 + k * 0.42, Color("#e0ab38"))
		# 往下去的楼梯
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
		kit._add_lamp(Vector3(0, 2.5, -1.4), Color(1.0, 0.86, 0.62), 5.0, 1.0)
		kit.solid(-w - 0.1, -w + 0.3, -deep, 0.05, 3.3)
		kit.solid(w - 0.3, w + 0.1, -deep, 0.05, 3.3)
		kit.solid(-w, w, -deep, -LINE - 0.6, 1.2)
		kit.solid(w + 0.72, w + 1.18, 0.22, 0.46, 4.5))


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
static func entered(p: Vector3, pos: Vector3, yaw: float) -> bool:
	var l := Basis(Vector3.UP, -yaw) * (p - pos)
	return absf(l.x) < WIDE * 0.5 and l.z < -LINE + 0.75 and l.z > -DEEP


## 从站里出来站在哪、脸朝哪：[脚下, yaw（0 朝北，往东为正）]
static func door(pos: Vector3, yaw: float) -> Array:
	return [pos + Basis(Vector3.UP, yaw) * Vector3(0, 0, 1.5), wrapf(PI - yaw, -PI, PI)]
