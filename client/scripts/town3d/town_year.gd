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
	if era != "now":
		for k: String in ["oldbrick", "lime", "yang"]:
			extra_mats[k + "_lit"] = extra_mats.get(k, MATS.get(k))
			extra_glow[k + "_lit"] = [-3.0, "#ff9d4a"]
	if era == "now":
		extra_mats["ochre"] = extra_mats["fresh_ochre"]
		extra_mats["yang"] = extra_mats["fresh_grey"]
		extra_glow["palestone"] = [-0.85, "#ffb765"]
		for k: String in ["ochre", "yang", "ivory"]:      # 大楼的墙脚也打灯：隔得开些，打得高些
			extra_mats[k] = (extra_mats[k] as Array).duplicate()
			extra_mats[k][3] = Vector2(4.4, 7.0)
			extra_glow[k] = [-0.85, "#ffb765"]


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


## 现在牌子上的浅色字都是发光字，夜里自己亮；深色的字照旧等灯照
func words(text: String, p: Vector3, px: float, col: Color, far := 60.0) -> Label3D:
	var l := super.words(text, p, px, col, far)
	if now() and px >= 0.005 and col.get_luminance() > 0.55:
		l.shaded = false
	return l


## 店招、站名的底板用什么料：现在是灯箱，从前是漆的
func panel() -> String:
	return "backlit" if now() else "enamel"


func _wall_life(run: float, h: float, k: int) -> void:
	if now():
		if run >= 3.0 and h >= 1.9:
			_wall_now(run, h, k)
		return
	super._wall_life(run, h, k)
	if era == "mil" and not stays and run >= 3.0 and h >= 1.9:
		_wall_ads(run, h, k)


func fence(a: Array, b2: Array, h: float, key := "oldbrick", cap := "tile", extra := Callable()) -> void:
	if now() and h > 1.9:
		key = {"lime": "fresh_lit", "oldbrick": "fresh_lit", "yang": "grey_lit"}.get(key, key)
	elif not stays and h > 2.1 and key in ["lime", "oldbrick", "yang"] and pt(a).distance_to(pt(b2)) > 5.0:
		key += "_lit"
		_wall_bulbs(pt(a), pt(b2))
	super.fence(a, b2, h, key, cap, extra)


## 从前的院墙：墙头隔九米一只灯泡、一顶铁皮罩。位置跟着世界坐标走，和着色器里墙上那片光对得上
func _wall_bulbs(p: Vector3, q: Vector3) -> void:
	var d := (q - p).normalized()
	var by_z := absf(d.z) > absf(d.x)      # 墙面朝东西的按 z 排
	var c0 := p.z if by_z else p.x
	var c1 := q.z if by_z else q.x
	for n in range(floori(minf(c0, c1) / 9.0), ceili(maxf(c0, c1) / 9.0)):
		var t := ((n + 0.5) * 9.0 - c0) / (c1 - c0)
		if t * p.distance_to(q) < 0.8 or (1.0 - t) * p.distance_to(q) < 0.8 or t < 0.0 or t > 1.0:
			continue
		at(p.lerp(q, t), atan2(-d.z, d.x), func() -> void:
			for s: float in [1.0, -1.0]:
				rod([Vector3(0, 2.06, s * 0.12), Vector3(0, 2.16, s * 0.22), Vector3(0, 2.10, s * 0.32)], 0.014, Color("#4a4650"), 4)
				cyl("enamel", Vector3(0, 2.02, s * 0.32), 0.13, 0.04, 0.08, 8, Color("#3f6f62"))
				ell(Vector3(0, 2.00, s * 0.32), Vector3.ONE * 0.045, Color("#ffe6b0"), 6, 4, "lamp")
				halo(Vector3(0, 2.0, s * 0.36), 0.55, Color(1.0, 0.72, 0.40), 0.6))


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


# ---------------------------------------------------------------- 会换的字

const LED_HOLD := 3.6          ## 一句停几秒
var _leds: Array = []          ## [Label3D, 几句话]
var _led_t := 0.0

## 电子屏：黑底橙字，一句一句整句地换。一格一格往左走的那种，什么时候抬头看都是半截话。
## text 里用 | 隔开几句；p 是屏的正中，朝 +Z；字有多大按屏高算，长的一句装不下就一起小一点
func _led(p: Vector3, w: float, h: float, text: String, col := Color("#ff9a3c")) -> void:
	_lit_mats()
	bx("c", p.x - w * 0.5 - 0.05, p.x + w * 0.5 + 0.05, p.y - h * 0.5 - 0.05, p.y + h * 0.5 + 0.05, p.z - 0.10, p.z, Color("#2f343a"))
	bx("metro_lit", p.x - w * 0.5, p.x + w * 0.5, p.y - h * 0.5, p.y + h * 0.5, p.z, p.z + 0.01, Color("#1a0f12"))
	var said := text.split("|")
	var l := words(said[0], p + Vector3(0, 0, 0.025), 0.01, col, 60.0)
	var wide := 1.0
	for line in said:
		wide = maxf(wide, l.font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x)
	l.pixel_size = minf(h * 0.72 / l.font_size, w * 0.92 / wide)
	l.shaded = false
	_leds.append([l, said])


func walk_to(delta: float, me: Vector3) -> void:
	super.walk_to(delta, me)
	if _leds.is_empty():
		return
	var was := int(_led_t / LED_HOLD)
	_led_t += delta
	var k := int(_led_t / LED_HOLD)
	if k == was:
		return
	for q: Array in _leds:
		(q[0] as Label3D).text = q[1][k % q[1].size()]


# ---------------------------------------------------------------- 店招、灯

## 现在的店招：一样高、一样厚的长条，三种做法按店名分：深底发光字、整面的灯箱、木格栅上打着小射灯。颜色从老牌子上来，认得出还是那家
func _fascia(text: String, x: float, y: float, w: float, h: float, z: float, col: Color, ink: Color, px: float) -> void:
	var base := Color(str(STRIP.get(area, "#33383f")))
	var hh := clampf(h, 0.56, 0.72)
	var ww := w + 0.3
	var own := col if col.s > ink.s else ink                       # 这家自己的颜色
	own = Color.from_hsv(own.h, clampf(own.s, 0.45, 0.78), 0.92) if own.s > 0.16 else Color("#e8a45c")
	var said := Color("#fff6e4")
	var glow := own
	match 2 if absf(own.h - 0.14) < 0.055 and _sign_way(text) == 1 else _sign_way(text):      # 黄底子上浅字看不清，改做木头的
		0:      # 深底，字亮着这家的颜色
			bx("enamel", x - ww * 0.5, x + ww * 0.5, y - hh * 0.5, y + hh * 0.5, z - 0.06, z + 0.08, base.darkened(0.12))
			said = own.lerp(Color("#fff3d8"), 0.42)
			bx("backlit", x - ww * 0.5, x + ww * 0.5, y + hh * 0.5 - 0.05, y + hh * 0.5, z + 0.08, z + 0.09, own)
			bx("backlit", x - ww * 0.5, x + ww * 0.5, y - hh * 0.5, y - hh * 0.5 + 0.05, z + 0.08, z + 0.09, own)
		1:      # 整面灯箱
			var paper := Color.from_hsv(own.h, clampf(own.s * 1.05, 0.5, 0.8), 0.74)
			bx("shiny", x - ww * 0.5 - 0.04, x + ww * 0.5 + 0.04, y - hh * 0.5 - 0.04, y + hh * 0.5 + 0.04, z - 0.06, z + 0.10, Color("#4a4f55"))
			bx("backlit", x - ww * 0.5, x + ww * 0.5, y - hh * 0.5, y + hh * 0.5, z + 0.10, z + 0.11, paper)
			bx("backlit", x - ww * 0.5, x + ww * 0.5, y - hh * 0.5, y - hh * 0.5 + 0.07, z + 0.11, z + 0.114, Color("#fff0d0"))
		_:      # 木格栅，底下一道暖光托着，顶上三只小射灯
			var wood := Color("#8a5f42")
			bx("enamel", x - ww * 0.5, x + ww * 0.5, y - hh * 0.5, y + hh * 0.5, z - 0.06, z + 0.05, wood.darkened(0.45))
			var n := int(ww / 0.16)
			for k in n:
				var cx := x - ww * 0.5 + (k + 0.5) * ww / n
				bx("backlit", cx - 0.055, cx + 0.055, y - hh * 0.5, y + hh * 0.5, z + 0.05, z + 0.08, wood.lightened(0.05 * (k % 3)) * Color(0.8, 0.8, 0.8))
			bx("backlit", x - ww * 0.5, x + ww * 0.5, y - hh * 0.5 - 0.04, y - hh * 0.5, z - 0.02, z + 0.10, Color("#ffdf9e"))
			for s: float in [-0.34, 0.0, 0.34]:
				rod([Vector3(x + s * ww, y + hh * 0.5 + 0.02, z), Vector3(x + s * ww, y + hh * 0.5 + 0.14, z + 0.18), Vector3(x + s * ww, y + hh * 0.5 + 0.10, z + 0.32)], 0.014, Color("#3a3f45"), 4)
				bx("backlit", x + s * ww - 0.05, x + s * ww + 0.05, y + hh * 0.5 + 0.05, y + hh * 0.5 + 0.10, z + 0.27, z + 0.37, Color("#ffe6b4"))
			glow = Color("#ffc070")
	words(text, Vector3(x, y + 0.01, z + 0.13), px * 0.94, said, 70.0).shaded = false
	var far := maxi(1, roundi(ww / 1.5))
	for k in far:      # 字后头散开的那一团
		halo(Vector3(x + (k - (far - 1) * 0.5) * ww / far, y, z + 0.25), 1.0, glow, 0.34)


## 一家店的招牌用哪种做法：看店名，一家永远是一种
func _sign_way(text: String) -> int:
	var k := 0
	for i in text.length():
		k += text.unicode_at(i)
	return k % 3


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
	bx("backlit", x - w * 0.5 + 0.05, x + w * 0.5 - 0.05, 1.0, 1.80, 0.05, 0.054, col.lerp(Color("#3f8fa0"), 0.25))
	bx("backlit", x - w * 0.5 + 0.05, x + w * 0.5 - 0.05, 1.0, 1.10, 0.054, 0.057, Color("#f5f3ec"))
	prism(arc(x - w * 0.5 + 0.30, 1.47, 0.13, 0.13, 14, 0.0, TAU - 0.4), 0.054, 0.057, Color("#f5f3ec"), Transform3D.IDENTITY, "flat")
	words(text, Vector3(x + 0.16, 1.46, 0.07), 0.0084 * minf(1.0, (w - 0.7) / (text.length() * 0.52)), Color("#fff6e4"), 45.0).shaded = false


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
		bx("backlit", x0, x0 + 0.76, top - 1.13, top - 0.07, 0.22, 0.224, Color("#f5f3ec"))
		bx("backlit", x0, x0 + 0.76, top - 0.30, top - 0.07, 0.224, 0.228, c)
		bx("backlit", x0 + 0.06, x0 + 0.70, top - 0.72, top - 0.36, 0.224, 0.228, c.lerp(Color("#f5f3ec"), 0.55))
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
