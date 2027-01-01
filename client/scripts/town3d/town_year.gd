extends "res://scripts/town3d/town_base.gd"
## 街按年代换（docs/TOWN3D.md「按年代换」）：全城通用的几样，千禧和现在各长什么样。
## 店招、杆子和线、墙、没点名的自行车、天边、灯。搭的人照旧喊 board / pylon / wires / street_light / _bike_plain，换不换由那几个函数自己看 era，用不着每处都写。

## 现在的店招一条街一个底色（各家的字还是各家的颜色），哪块用哪样
const STRIP := {"hepan": "#27504c", "yangfang": "#2f4a44", "zaoshi": "#7d3a34", "xuexiao": "#2c4668", "zhongxin": "#3a2f42", "laochang": "#5c3a36", "dayuan": "#2b4f63"}
const SHARED := Color("#f2b21e")          ## 共享单车一个颜色


var stays := false          ## 眼下搭的这一片一直是老样子（大杂院、胡同）：只撤电线，墙和牌子不换


## 大杂院、胡同：哪一年都是这样
func as_was(build_it: Callable) -> void:
	var was := stays
	stays = true
	build_it.call()
	stays = was


func now() -> bool:
	return era == "now" and not stays


# ---------------------------------------------------------------- 盖住底子里的几个

## 商场是千禧以后盖的，九十年代那块地还是木板围着的荒地（town_store.gd 的 _mall_lot）
func gone(one: Dictionary) -> bool:
	return era == "old" and str(one["名"]) == "商场"


## 整样料换掉的：站房和大院楼的黄墙、河南边的疙瘩墙，现在都重刷过，没有掉皮的印子
func _house_mats() -> void:
	super._house_mats()
	if era == "now":
		extra_mats["ochre"] = extra_mats["fresh_ochre"]
		extra_mats["yang"] = extra_mats["fresh_grey"]


func pylon(p: Vector3, h := 7.4, yaw := 0.0) -> void:
	if era != "now":
		super.pylon(p, h, yaw)
	else:      # 线进了地，水泥杆也撤了；挂在上头的灯自己立一根细的，还在老地方（street_light）
		_pylons.append(frame * p)


func street_light(p: Vector3, yaw: float, h := 4.6, on_pole := true) -> void:
	if era == "now":
		_led_light(p, yaw, h)
		if on_pole and not hung(p):
			at(p, yaw, func() -> void: solid(-0.09, 0.09, -0.09, 0.09, 4.0))
	else:
		super.street_light(p, yaw, h, on_pole)


func wires(a: Vector3, b2: Vector3, n := 3, sag := 0.5) -> void:
	if era != "now":
		super.wires(a, b2, n, sag)


## 进户的一根线。晾衣绳、灯串、铁路上的线不走这儿
func drop_wire(a: Vector3, b2: Vector3, sag: float) -> void:
	if era != "now":
		_wire(a, b2, sag)


## 一面墙：现在没有刷的标语、堵上的老窗、补丁、炉子的烟筒，掉皮的白灰重刷过
func face(w: float, h: float, key: String, items: Array, plinth := true, eave := true) -> void:
	if now():
		items = items.filter(func(it: Array) -> bool: return not str(it[0]) in ["say", "blind", "patch", "flue"])
		key = "fresh" if key == "lime" else key
	super.face(w, h, key, items, plinth, eave)


func _wall_life(run: float, h: float, k: int) -> void:
	if now():
		if run >= 3.0 and h >= 1.9:
			_wall_now(run, h, k)
		return
	super._wall_life(run, h, k)
	if era == "mil" and not stays and run >= 3.0 and h >= 1.9:
		_wall_ads(run, h, k)


func fence(a: Array, b2: Array, h: float, key := "oldbrick", cap := "tile", extra := Callable()) -> void:
	super.fence(a, b2, h, "fresh" if now() and key in ["lime", "oldbrick"] and h > 1.9 else key, cap, extra)


## 天边最远那一圈：现在一多半换成高楼，千禧添几架塔吊
func _far_one(far: float, i: int, w: float, d: float, rng: RandomNumberGenerator) -> bool:
	if far < 130.0:
		return false
	if era == "now" and i % 5 != 2:
		_year_tower(minf(w, 17.0), d + 3.0, rng.randi_range(15, 30), rng)
		return true
	if era == "mil" and i % 6 == 1:
		_year_crane(rng.randf_range(34.0, 46.0))
		return true
	return false


# ---------------------------------------------------------------- 会走的字

var _marquees: Array = []      ## [Label3D, 整句, 一次露几个字]
var _marquee_t := 0.0

## 电子屏：黑底橙字，一格一格往左走。p 是屏的正中，朝 +Z
func _led(p: Vector3, w: float, h: float, text: String, px: float, col := Color("#ff9a3c")) -> void:
	_lit_mats()
	bx("c", p.x - w * 0.5 - 0.05, p.x + w * 0.5 + 0.05, p.y - h * 0.5 - 0.05, p.y + h * 0.5 + 0.05, p.z - 0.10, p.z, Color("#2f343a"))
	bx("metro_lit", p.x - w * 0.5, p.x + w * 0.5, p.y - h * 0.5, p.y + h * 0.5, p.z, p.z + 0.01, Color("#1a0f12"))
	var n := int(w / (px * 86.0))
	var line := text + "　　　"
	var l := words(line.left(n), p + Vector3(0, 0, 0.025), px, col, 60.0)
	l.shaded = false
	_marquees.append([l, line, n])


func walk_to(delta: float, me: Vector3) -> void:
	super.walk_to(delta, me)
	if _marquees.is_empty():
		return
	var was := int(_marquee_t / 0.32)
	_marquee_t += delta
	var k := int(_marquee_t / 0.32)
	if k == was:
		return
	for q: Array in _marquees:
		if (q[0] as Label3D).global_position.distance_to(me) < 45.0:
			var line: String = q[1]
			var from := k % line.length()
			(q[0] as Label3D).text = (line.substr(from) + line).left(q[2])


# ---------------------------------------------------------------- 店招、灯

## 现在的店招：一样高、一样厚的深色长条，字一个个自己亮。原来的牌子多宽，它就比那宽一点
func _fascia(text: String, x: float, y: float, w: float, h: float, z: float, col: Color, ink: Color, px: float) -> void:
	var base := Color(str(STRIP.get(area, "#33383f")))
	var hh := clampf(h, 0.56, 0.72)
	var ww := w + 0.3
	bx("enamel", x - ww * 0.5, x + ww * 0.5, y - hh * 0.5, y + hh * 0.5, z - 0.06, z + 0.08, base)
	bx("shiny", x - ww * 0.5, x + ww * 0.5, y - hh * 0.5 - 0.03, y - hh * 0.5, z - 0.06, z + 0.10, Color("#a9aeb2"))
	# 字的颜色从老牌子上来：底子深的用它的字色，底子浅的用它的底色往亮里提，认得出还是那家
	var own := ink if ink.get_luminance() > col.get_luminance() else ink.lerp(Color.WHITE, 0.55)
	var lit := own.lerp(Color("#fffaf0"), 0.45)
	words(text, Vector3(x, y, z + 0.10), px * 0.94, lit, 70.0).shaded = false
	bx("lamp", x - ww * 0.5, x + ww * 0.5, y - hh * 0.5 + 0.015, y - hh * 0.5 + 0.045, z + 0.08, z + 0.09, lit)
	# 左边一小块自家颜色
	bx("flat", x - ww * 0.5 + 0.06, x - ww * 0.5 + 0.12, y - hh * 0.32, y + hh * 0.32, z + 0.08, z + 0.086, lit)


## 千禧的店招：一只灯箱，满满一块颜色，字粗，四边一圈铝框，底下印着一排电话
func _light_box(text: String, x: float, y: float, w: float, h: float, z: float, col: Color, ink: Color, px: float) -> void:
	_lit_mats()
	var paper := col if col.s > 0.35 else ink
	var said := ink if col.s > 0.35 else col
	paper = Color.from_hsv(paper.h, clampf(paper.s * 1.25, 0.55, 0.85), clampf(paper.v * 1.15, 0.62, 0.86))
	bx("shiny", x - w * 0.5 - 0.06, x + w * 0.5 + 0.06, y - h * 0.5 - 0.06, y + h * 0.5 + 0.06, z - 0.06, z + 0.12, Color("#b9bec1"))
	bx("metro_lit", x - w * 0.5, x + w * 0.5, y - h * 0.5, y + h * 0.5, z + 0.12, z + 0.125, paper)
	bx("metro_lit", x - w * 0.5, x + w * 0.5, y - h * 0.5, y - h * 0.5 + 0.09, z + 0.125, z + 0.128, said.lerp(Color("#fff6df"), 0.7))
	var ink2 := said.lerp(Color("#fffaf0"), 0.6) if paper.get_luminance() < 0.5 else Color("#a8242c")
	words(text, Vector3(x, y + 0.03, z + 0.14), px, ink2, 70.0).shaded = false


func _lit_mats() -> void:
	preload("res://scripts/town3d/metro_mouth.gd")._mats(self)


## 现在的路灯：一根细灰杆，顶上一片薄的白灯
func _led_light(p: Vector3, yaw: float, h: float) -> void:
	at(p, yaw, func() -> void:
		var steel := Color("#5d666d")
		cyl("enamel", Vector3.ZERO, 0.085, 0.055, h + 0.5, 8, steel)
		cyl("enamel", Vector3.ZERO, 0.15, 0.13, 0.28, 8, steel.darkened(0.15))
		rod([Vector3(0, h + 0.35, 0), Vector3(0, h + 0.48, 0.55), Vector3(0, h + 0.5, 0.95)], 0.032, steel, 6)
		bx("enamel", -0.13, 0.13, h + 0.47, h + 0.53, 0.75, 1.40, steel)
		bx("lamp", -0.10, 0.10, h + 0.455, h + 0.47, 0.82, 1.36)
		_add_lamp(Vector3(0, h - 0.1, 1.25), Color(0.90, 0.95, 1.0), 10.0, 1.6, 0.0, HIGH_LAMP)
		halo(Vector3(0, h + 0.44, 1.1), 0.7, Color(0.86, 0.93, 1.0), 0.6))


## 刷在墙上的那几个字，现在印在一块齐整的宣传板上
func _say_now(x: float, text: String, col: Color, w: float) -> void:
	bx("shiny", x - w * 0.5, x + w * 0.5, 0.95, 1.85, 0.0, 0.05, Color("#b4babd"))
	bx("flat", x - w * 0.5 + 0.05, x + w * 0.5 - 0.05, 1.0, 1.80, 0.05, 0.054, col.lerp(Color("#3f8fa0"), 0.25))
	bx("flat", x - w * 0.5 + 0.05, x + w * 0.5 - 0.05, 1.0, 1.10, 0.054, 0.057, Color("#f5f3ec"))
	prism(arc(x - w * 0.5 + 0.30, 1.47, 0.13, 0.13, 14, 0.0, TAU - 0.4), 0.054, 0.057, Color("#f5f3ec"), Transform3D.IDENTITY, "flat")
	words(text, Vector3(x + 0.16, 1.46, 0.07), 0.0084 * minf(1.0, (w - 0.7) / (text.length() * 0.52)), Color("#fffaf0"), 45.0)


## 空调外机，挂在墙上。x、y 是左下角
func _ac_unit(x: float, y: float) -> void:
	b(x, x + 0.84, y, y + 0.60, 0.06, 0.40, Color("#e6e8e4"))
	prism(arc(x + 0.34, y + 0.30, 0.23, 0.23, 12, 0.0, TAU - 0.45), 0.40, 0.415, Color("#8a9096"))
	bx("metal", x + 0.05, x + 0.79, y - 0.05, y, 0.0, 0.40)


## 墙：现在刷得齐整，隔一段一只玻璃宣传栏；千禧是小广告一片摞一片
func _wall_now(run: float, h: float, k: int) -> void:
	for i in 2:
		at(Vector3.ZERO, PI * i, func() -> void:
			bx("stone", -run * 0.5, run * 0.5, 0.0, 0.34, 0.12, 0.15)
			if run > 6.0:
				_notice_case(0.0 if run < 12.0 else -run * 0.22, minf(h - 0.35, 2.15), k + i))


## 一只宣传栏：不锈钢框、玻璃面、顶上一片檐，里头三张印得齐整的画
func _notice_case(x: float, top: float, k: int) -> void:
	var w := 2.5
	bx("shiny", x - w * 0.5, x + w * 0.5, top - 1.2, top, 0.14, 0.22, Color("#b4babd"))
	bx("enamel", x - w * 0.5 - 0.06, x + w * 0.5 + 0.06, top, top + 0.06, 0.12, 0.42, Color("#8d3038"))
	for j in 3:
		var c: Color = [Color("#d8503f"), Color("#3f8fb0"), Color("#5f9f68"), Color("#e0a53a")][(j + k) % 4]
		var x0 := x - w * 0.5 + 0.06 + j * 0.80
		bx("flat", x0, x0 + 0.76, top - 1.13, top - 0.07, 0.22, 0.224, Color("#f5f3ec"))
		bx("flat", x0, x0 + 0.76, top - 0.30, top - 0.07, 0.224, 0.228, c)
		bx("flat", x0 + 0.06, x0 + 0.70, top - 0.72, top - 0.36, 0.224, 0.228, c.lerp(Color("#f5f3ec"), 0.55))
		for q in 3:
			bx("flat", x0 + 0.06, x0 + 0.66 - 0.12 * (q % 2), top - 0.84 - q * 0.1, top - 0.81 - q * 0.1, 0.224, 0.228, Color("#8a8f94"))


## 千禧墙上的小广告：办证、搬家、通下水，一张压一张，撕了一半的白印子
func _wall_ads(run: float, h: float, k: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 400 + k
	for i in 2:
		at(Vector3.ZERO, PI * i, func() -> void:
			var x := -run * 0.5 + 0.8
			while x < run * 0.5 - 0.6:
				for q in rng.randi_range(3, 6):
					var px := x + rng.randf_range(0.0, 1.1)
					var py := rng.randf_range(0.9, minf(h - 0.3, 1.9))
					var s := rng.randf_range(0.10, 0.17)
					r(Vector3(px, py, 0.128 + q * 0.002), Vector3(s, s * 1.35, 0.002), 0.0, 0.0, rng.randf_range(-0.16, 0.16), [Color("#f4f1e8"), Color("#f2e07a"), Color("#f0b0ba"), Color("#bcdcec"), Color("#e9e5da")][rng.randi() % 5], "flat")
				x += rng.randf_range(2.2, 4.5))


## 天边的高楼。一栋：竖着几条玻璃带，一层一道缝；顶上一圈灯、一只红的航空灯。只搭看得见的三面
func _year_tower(w: float, d: float, fl: int, rng: RandomNumberGenerator) -> void:
	var h := fl * 3.0
	var skin: Color = [Color("#cfd3d2"), Color("#b9c3c8"), Color("#d8cdbb"), Color("#a9b4bd")][rng.randi() % 4]
	bx("c", -w * 0.5, w * 0.5, 0.0, h, -d * 0.5, d * 0.5, skin)
	for s in [1, 2, 3]:      # +Z 朝城外，背过去那面没人看见
		side(w, d, s, func(ww: float) -> void:
			var n := maxi(2, int(ww / 4.2))
			for f in range(2, fl, 2):      # 两层并成一格，远了正好是一扇窗
				for j in n:
					var x := (float(j) + 0.5 - n * 0.5) * ww / n
					var half := ww / n * 0.36
					quad("glass_far", Vector3(x - half, f * 3.0 + 0.5, 0.04), Vector3(x + half, f * 3.0 + 0.5, 0.04), Vector3(x + half, f * 3.0 + 5.3, 0.04), Vector3(x - half, f * 3.0 + 5.3, 0.04), Vector3.BACK, Color(rng.randf() * 0.99, rng.randf(), rng.randf())))
	bx("c", -w * 0.3, w * 0.3, h, h + 3.0, -d * 0.3, d * 0.3, skin.darkened(0.12))
	if rng.randi() % 3 > 0:      # 顶上那圈灯三栋里一栋有：一栋一次绘制，不便宜
		return
	_lit_mats()
	bx("metro_lit", -w * 0.5 - 0.1, w * 0.5 + 0.1, h - 0.5, h - 0.1, -d * 0.5 - 0.12, d * 0.5, [Color("#f2dcb0"), Color("#9fd4e8"), Color("#e8a8b4")][rng.randi() % 3])
	pole(Vector3(0, h + 3.0, 0), 0.12, 4.0, Color("#8a8f94"), 0.06, 4)
	ell(Vector3(0, h + 7.1, 0), Vector3.ONE * 0.35, Color("#ff5040"), 6, 4, "metro_lit")


## 塔吊：千禧那几年天边总有几架
func _year_crane(h: float) -> void:
	var c := Color("#d9a032")
	bx("c", -0.7, 0.7, 0.0, h, -0.7, 0.7, c)
	bx("c", -9.0, 26.0, h, h + 1.1, -0.45, 0.45, c)
	bx("c", -9.0, -6.0, h - 2.2, h, -0.8, 0.8, Color("#8a8580"))
	rod([Vector3(0, h + 5.5, 0), Vector3(24.0, h + 1.0, 0)], 0.09, c, 4)
	rod([Vector3(0, h + 5.5, 0), Vector3(-8.0, h + 1.0, 0)], 0.09, c, 4)
	bx("c", -0.35, 0.35, h, h + 5.6, -0.35, 0.35, c)
	rod([Vector3(17.0, h, 0), Vector3(17.0, h - 9.0, 0)], 0.05, Color("#4a464e"), 3)
