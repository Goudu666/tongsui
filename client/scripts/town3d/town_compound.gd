extends "res://scripts/town3d/town_station.gd"
## 第 7 块的西南头（docs/TOWN3D.md）：单位大院。大门、传达室、水塔、防空洞、沙坑里的单杠双杠、两栋家属楼、车库里盖着半截布的老轿车。

const DA_GREEN := Color("#4f7f63")
const DA_RED := Color("#b5483c")
const DA_CREAM := Color("#f0e6cc")

static func in_compound(w: Dictionary) -> bool:
	return Rect2(28.5, -108.5, 42.0, 40.9).has_point(_mid(w))


func compound() -> void:
	_da_gate()
	_da_lodge()
	_da_tower()
	_da_gym()
	_da_garage()
	_da_shelter()
	_da_block1()
	_da_block2()
	_da_yard()
	_da_walls()


# ---------------------------------------------------------------- 大门、传达室

## 大门：两座方垛，顶上各一只玻璃灯，铁皮大门敞着，门里一道横杆抬起来
func _da_gate() -> void:
	at(pt([36.0, -68.6]), PI, func() -> void:      # 正脸朝北，冲着街
		for s: float in [-1.0, 1.0]:
			var x := s * 3.5
			bx("ivory", x - 0.55, x + 0.55, 0.0, 3.5, -0.55, 0.55)
			bx("stone", x - 0.64, x + 0.64, 0.0, 0.42, -0.64, 0.64)
			bx("stone", x - 0.59, x + 0.59, 0.42, 0.54, -0.59, 0.59)
			for q: Array in [[3.18, 3.28, 0.59], [3.40, 3.52, 0.60], [3.52, 3.64, 0.67], [3.64, 3.76, 0.74]]:      # 垛头一道道挑出来
				bx("ivory" if float(q[2]) < 0.7 else "stone", x - float(q[2]), x + float(q[2]), q[0], q[1], -float(q[2]), float(q[2]))
			for k in 4:      # 四面各一块起线脚的长板
				at(Vector3(x, 0, 0), PI * 0.5 * k, func() -> void:
					raised("ivory", -0.42, 0.42, 0.68, 3.04, 0.551, 0.035, 0.06))
			bx("enamel", x - 0.22, x + 0.22, 3.72, 4.25, -0.22, 0.22, DA_GREEN)
			bx("lamp", x - 0.18, x + 0.18, 3.80, 4.18, -0.24, 0.24, Color("#fff0cc"))
			bx("lamp", x - 0.24, x + 0.24, 3.80, 4.18, -0.18, 0.18, Color("#fff0cc"))
			bx("enamel", x - 0.30, x + 0.30, 4.25, 4.34, -0.30, 0.30, DA_GREEN)
			halo(Vector3(x, 4.0, 0.3), 1.0, Color(1.0, 0.78, 0.48), 0.7)
			solid(x - 0.55, x + 0.55, -0.55, 0.55, 3.6)
			prism([Vector2(x, 3.30), Vector2(x + 0.07, 3.12), Vector2(x + 0.26, 3.12), Vector2(x + 0.10, 3.0), Vector2(x + 0.16, 2.82), Vector2(x, 2.93), Vector2(x - 0.16, 2.82), Vector2(x - 0.10, 3.0), Vector2(x - 0.26, 3.12), Vector2(x - 0.07, 3.12)], 0.55, 0.60, Color("#d8352c"), Transform3D.IDENTITY, "enamel")
		_add_lamp(Vector3(0, 4.0, 0.9), Color(1.0, 0.80, 0.50), 9.0, 1.5)
		for y: float in [0.5, 1.3, 2.1]:
			bx("iron", 2.86, 2.96, y, y + 0.14, -0.38, -0.24)
		# 两块竖牌：左边单位，右边宿舍
		for q: Array in [[-3.5, "河口铁路局", Color("#23202a")], [3.5, "职工家属院", DA_RED]]:
			bx("flat", float(q[0]) - 0.24, float(q[0]) + 0.24, 0.75, 2.72, 0.55, 0.60, Color("#f8f4e8"))
			for k in 5:
				words(str(q[1])[k], Vector3(q[0], 2.50 - k * 0.38, 0.61), 0.0070, q[2], 46.0)
		for s: float in [-1.0]:      # 东边那扇铁皮门敞着。西边那扇早卸了，留着门轴：不然不是挡传达室的窗，就是挡街上看牌子
			at(Vector3(-2.9, 0, -0.3), PI * 0.5 - 0.16, func() -> void:
				bx("enamel", 0.0, 2.7, 0.12, 2.5, -0.03, 0.03, DA_GREEN)
				for side_ in 2:      # 两面都是铆起来的铁皮：六块鼓面，一圈铆钉，当中一颗星
					at(Vector3(1.35, 0, 0), PI * side_, func() -> void:
						for i in 3:
							for j in 2:
								var x0 := -1.22 + i * 0.825
								var y0 := 0.25 if j == 0 else 1.36
								raised("enamel", x0, x0 + 0.79, y0, y0 + 0.97 if j == 0 else 2.37, 0.031, 0.022, 0.09, DA_GREEN.lightened(0.05 if (i + j) % 2 else 0.0))
						for i in 2:
							bit("enamel", -0.435 + i * 0.825, -0.395 + i * 0.825, 0.22, 2.40, 0.0, 0.062, FF | RR | LL, DA_GREEN.darkened(0.12))
						for i in 15:
							for y: float in [0.17, 1.29, 2.45]:
								raised("shiny", -1.29 + i * 0.18, -1.25 + i * 0.18, y - 0.02, y + 0.02, 0.061, 0.014, 0.012, DA_GREEN.lightened(0.18))
						prism(_star5(Vector2(0, 1.87), 0.30), 0.05, 0.075, Color("#d8352c"), Transform3D.IDENTITY, "enamel"))
				for e: Array in [[0.0, 2.7, 0.12, 0.22], [0.0, 2.7, 2.4, 2.5], [0.0, 2.7, 1.25, 1.33], [0.0, 0.10, 0.12, 2.5], [2.6, 2.7, 0.12, 2.5]]:
					bx("enamel", e[0], e[1], e[2], e[3], -0.06, 0.06, DA_GREEN.darkened(0.15))
				for k in 9:
					var u := 0.15 + k * 0.30
					prism([Vector2(u - 0.05, 2.5), Vector2(u + 0.05, 2.5), Vector2(u, 2.74)], -0.02, 0.02, DA_GREEN.darkened(0.15))
				solid(0.0, 2.7, -0.08, 0.08, 2.4)))
	# 抬起来的横杆
	at(pt([38.6, -70.6]), PI, func() -> void:
		bx("enamel", -0.18, 0.18, 0.0, 1.05, -0.18, 0.18, Color("#c9473c"))
		for k in 9:
			var a := Vector3(0.0, 1.0, 0).lerp(Vector3(1.6, 4.9, 0), k / 9.0)
			var c := Vector3(0.0, 1.0, 0).lerp(Vector3(1.6, 4.9, 0), (k + 1) / 9.0)
			rod([a, c], 0.05, Color("#c9473c") if k % 2 else Color("#f4eee1"), 6)
		solid(-0.2, 0.2, -0.2, 0.2, 1.1))


## 五角星的十个点
static func _star5(c: Vector2, r_: float) -> Array:
	var out: Array = []
	for k in 10:
		var a := PI * 0.5 + PI * k / 5.0
		out.append(c + Vector2(cos(a), sin(a)) * (r_ if k % 2 == 0 else r_ * 0.42))
	return out


## 传达室：一间带小瓦檐的平房，窗口朝着进门的路。窗里是大爷、挂钟、一部黑电话，窗外一格一格的信
func _da_lodge() -> void:
	at(pt([30.3, -71.4]), PI * 0.5, func() -> void:      # 朝东
		var F := 1.15
		bx("ochre", -1.9, 1.9, 0.0, 2.9, -F, F - 0.4)
		wall("ochre", -1.9, 1.9, 0.0, 2.9, F, 0.28, [Rect2(-1.55, -0.1, 0.9, 2.2), Rect2(-0.25, 1.0, 1.7, 1.25)])
		for s: float in [-1.9, 1.62]:
			bx("ochre", s, s + 0.28, 0.0, 2.9, F - 0.45, F - 0.02)
		bx("dado", -0.6, 1.9, 0.0, 0.85, F, F + 0.04)
		quad(along("rooftile"), Vector3(-2.3, 2.82, F + 0.75), Vector3(2.3, 2.82, F + 0.75), Vector3(2.3, 3.75, 0.0), Vector3(-2.3, 3.75, 0.0), Vector3(0, 0.9, 0.44))
		quad(along("rooftile"), Vector3(2.3, 2.82, -F - 0.3), Vector3(-2.3, 2.82, -F - 0.3), Vector3(-2.3, 3.75, 0.0), Vector3(2.3, 3.75, 0.0), Vector3(0, 0.9, -0.44))
		for s: float in [-1.9, 1.9]:
			tri("ochre", Vector3(s, 2.9, F), Vector3(s, 2.9, -F), Vector3(s, 3.68, 0), Vector3(signf(s), 0, 0))
		bx("wood", -2.3, 2.3, 2.72, 2.84, F + 0.68, F + 0.76)
		# 门虚掩着
		bx("enamel", -1.53, -0.67, 0.05, 2.08, F - 0.18, F - 0.12, DA_GREEN)
		bx("glass", -1.35, -0.85, 1.2, 1.9, F - 0.12, F - 0.115, Color(0.3, 0.6, 0.95))
		bx("enamel", -1.55, -0.65, 2.28, 2.62, F, F + 0.05, Color("#f8f4e8"))
		words("传达室", Vector3(-1.1, 2.45, F + 0.06), 0.0056, DA_RED, 36.0)
		# 窗里
		bx("lamp", -0.25, 1.45, 1.0, 2.25, F - 0.39, F - 0.37, Color("#ffe6b4"))
		_head(0.45, 1.52, F - 0.36, 0.19, "cap", Color("#4a5a78"))
		_clock_face(Vector3(1.12, 1.98, F - 0.35), 0.15, 8.0, 20.0)
		bx("enamel", -0.14, 0.06, 1.35, 2.1, F - 0.36, F - 0.35, Color("#c9473c"))
		words("五好", Vector3(-0.04, 1.75, F - 0.34), 0.0026, Color("#ffe9a8"), 12.0)
		for e: Array in [[-0.25, 1.45, 1.0, 1.06], [-0.25, 1.45, 2.19, 2.25], [-0.25, -0.19, 1.0, 2.25], [1.39, 1.45, 1.0, 2.25], [0.86, 0.92, 1.0, 2.25]]:
			bx("enamel", e[0], e[1], e[2], e[3], F - 0.16, F - 0.06, DA_GREEN)
		bx("stone", -0.35, 1.55, 0.90, 1.0, F - 0.1, F + 0.34)
		small(func() -> void:      # 窗台：公用电话、登记本、一缸子茶
			bx("c", 0.10, 0.34, 1.0, 1.07, F + 0.08, F + 0.28, Color("#23202a"))
			rod([Vector3(0.06, 1.12, F + 0.18), Vector3(0.38, 1.12, F + 0.18)], 0.026, Color("#23202a"), 6)
			bx("flat", 0.55, 0.85, 1.0, 1.015, F + 0.06, F + 0.28, Color("#f4eee1"))
			lathe(Vector3(1.15, 1.0, F + 0.16), [[0.05, 0.0], [0.055, 0.11], [0.06, 0.115]], Color("#f4eee1"), 10, "enamel"))
		_lamp_shade(Vector3(-0.45, 2.55, F), 0.0)
		# 信格子：钉在南头墙上，一格一户
		solid(-1.95, 1.95, -1.2, 1.2, 2.9)
		solid(-0.35, 1.55, 1.15, 1.5, 1.0))
	at(pt([30.6, -73.35]), 0.0, func() -> void:
		bx("wood", -0.85, 0.85, 0.95, 2.10, 0.0, 0.16)
		for i in 6:
			for j in 4:
				var x := -0.72 + i * 0.285
				var y := 1.03 + j * 0.26
				bx("flat", x - 0.11, x + 0.11, y, y + 0.20, 0.16, 0.162, Color("#3a2f2c"))
				if (i * 3 + j) % 4 != 0:
					r(Vector3(x, y + 0.09, 0.17), Vector3(0.13, 0.15, 0.01), 0.0, 0.0, 0.1 * ((i + j) % 3 - 1), [Color("#f4eee1"), Color("#e8c07a"), Color("#a9d2dc"), Color("#f0b0b0")][(i + j) % 4], "flat")
		solid(-0.9, 0.9, 0.0, 0.2, 2.1))


# ---------------------------------------------------------------- 水塔、器械、车库、防空洞

## 水塔脚下：一圈红砖围裙、带护圈的铁梯、一扇铁门，塔身上刷着字
func _da_tower() -> void:
	at(pt([45.0, -72.0]), 0.0, func() -> void:
		cyl("redbrick", Vector3.ZERO, 2.62, 2.5, 1.1, 18)
		cyl("stone", Vector3(0, 1.1, 0), 2.74, 2.66, 0.14, 18)
		for k in 12:      # 塔身一圈竖棱，从砖座一直收上去；太素的一根大水泥筒子，近看就是一面空墙
			var a := TAU * (k + 0.5) / 12.0
			at(Vector3(sin(a) * 2.44, 1.2, cos(a) * 2.44), a, func() -> void:
				bc("concrete", Vector3(0, 8.2, -0.33), Vector3(0.26, 16.6, 0.12), 0.0, -0.041))
		cyl("concrete", Vector3(0, 3.3, 0), 2.47, 2.46, 0.20, 18)
		for y: float in [6.0, 11.0, 16.0]:
			cyl("enamel", Vector3(0, y, 0), 2.44 - y * 0.041, 2.44 - y * 0.041, 0.14, 16, IRON)
		for k in 4:
			at(Vector3.ZERO, PI * 0.5 * k + 0.5, func() -> void:
				for y: float in [5.0, 9.0, 13.0]:
					bx("glass", -0.24, 0.24, y, y + 0.8, 2.36 - y * 0.041, 2.42 - y * 0.041, Color(0.4, 0.4, 0.3 * k))
					bx("stone", -0.34, 0.34, y - 0.1, y, 2.30 - y * 0.041, 2.52 - y * 0.041))
		# 铁梯
		for s: float in [-0.24, 0.24]:
			rod([Vector3(s, 0.45, 2.72), Vector3(s, 17.4, 2.05), Vector3(s, 19.4, 4.68)], 0.026, IRON, 5)
		for k in 42:
			var y := 0.7 + k * 0.40
			rod([Vector3(-0.24, y, 2.71 - (y - 0.45) * 0.0395), Vector3(0.24, y, 2.71 - (y - 0.45) * 0.0395)], 0.016, IRON, 3)
		for k in 10:      # 护圈
			var y := 3.2 + k * 1.5
			var z := 2.71 - (y - 0.45) * 0.0395
			var ring: Array = []
			for q in 8:
				var a := PI * q / 7.0
				ring.append(Vector3(cos(a) * 0.36, y, z + sin(a) * 0.52))
			rod(ring, 0.016, IRON, 4)
		for q: float in [0.35, 1.57, 2.79]:
			rod([Vector3(cos(q) * 0.36, 3.2, 2.60 + sin(q) * 0.52), Vector3(cos(q) * 0.36, 16.7, 2.07 + sin(q) * 0.52)], 0.012, IRON, 3)
		bx("enamel", -0.42, 0.42, 2.35, 2.75, 3.12, 3.15, Color("#f4eee1"))
		words("严禁攀爬", Vector3(0, 2.55, 3.16), 0.0046, DA_RED, 26.0)
		at(Vector3.ZERO, -0.9, func() -> void:
			bx("redbrick", -0.68, 0.68, 0.0, 2.25, 2.1, 2.72)
			bx("enamel", -0.45, 0.45, 0.10, 2.0, 2.72, 2.77, DA_GREEN)
			bx("shiny", 0.22, 0.34, 0.98, 1.12, 2.77, 2.80, BRASS))
		at(Vector3.ZERO, 0.62, func() -> void:
			for k in 4:
				words("饮水思源"[k], Vector3(0, 14.2 - k * 1.75, 2.44 - (14.2 - k * 1.75) * 0.041 + 0.06), 0.0290, Color("#c9473c"), 130.0))
		at(Vector3.ZERO, 2.3, func() -> void: _climb(Vector3(0, 2.4, 2.5), 1.5, 1.9, 150))
		solid(-2.1, 2.1, -2.1, 2.1, 17.0)
		solid(-0.4, 0.4, 2.0, 2.8, 3.0)
		solid(-2.6, 2.6, -1.1, 1.1, 3.0)
		_add_lamp(Vector3(0.0, 3.0, 3.9), Color(1.0, 0.80, 0.52), 6.5, 1.2))
	street_light(pt([48.6, -74.6]), 0.0, 4.8)


## 沙坑：一副单杠、一副双杠，旁边吊着一条轮胎秋千
func _da_gym() -> void:
	at(pt([41.75, -79.1]), 0.0, func() -> void:
		for e: Array in [[-2.9, 2.9, -1.95, -1.75], [-2.9, 2.9, 1.75, 1.95], [-2.9, -2.7, -1.95, 1.95], [2.7, 2.9, -1.95, 1.95]]:
			bx("redbrick", e[0], e[1], 0.0, 0.12, e[2], e[3])
		bx("sand", -2.7, 2.7, 0.0, 0.05, -1.75, 1.75)
		small(func() -> void:
			for k in 14:
				ell(Vector3(-2.3 + (k * 1.7 - floorf(k * 1.7 / 4.6) * 4.6), 0.05, -1.3 + 0.21 * k - floorf(k / 7.0) * 1.4), Vector3(0.22, 0.03, 0.14), Color("#d9c08c"), 6, 3))
		# 单杠，一高一低
		for q: Array in [[-2.1, 2.25], [-0.5, 1.55]]:
			for x: float in [float(q[0]) - 0.0, float(q[0]) + 1.45]:
				pole(Vector3(x, 0, -0.9), 0.045, maxf(q[1], 2.25 if x > -0.7 and float(q[0]) < -1.0 else 0.0), Color("#5f8f86"), 0.045, 7)
			rod([Vector3(q[0], q[1], -0.9), Vector3(float(q[0]) + 1.45, q[1], -0.9)], 0.022, Color("#c9ced0"), 7)
		# 双杠
		for z: float in [0.35, 0.90]:
			for x: float in [0.1, 2.0]:
				pole(Vector3(x, 0, z), 0.040, 1.45, Color("#c9753c"), 0.040, 7)
			rod([Vector3(-0.25, 1.47, z), Vector3(2.35, 1.47, z)], 0.032, WOOD_L, 7)
		solid(-2.2, 1.0, -1.0, -0.8, 2.2)
		solid(-0.3, 2.4, 0.3, 0.95, 1.5))


## 车库：三间平顶大开间，当中那间卷帘门推上去，一辆老轿车横在里头，布掀开了一半
func _da_garage() -> void:
	var h := 3.1
	at(pt([32.75, -85.0]), PI * 0.5, func() -> void:      # 朝东，16 米长
		var F := 1.75
		var l := 16.0
		wall("redbrick", -l * 0.5, l * 0.5, 0.0, h + 0.5, F, 0.30, [Rect2(-7.3, -0.1, 4.2, 2.7), Rect2(-2.6, -0.1, 5.2, 2.7), Rect2(3.1, -0.1, 4.2, 2.7)])
		bx("redbrick", -l * 0.5, l * 0.5, 0.0, h, -F, -F + 0.25)
		for s: float in [-l * 0.5, l * 0.5 - 0.28, -2.9, 2.6]:
			bx("redbrick", s, s + 0.28, 0.0, h, -F, F - 0.02)
		bx("felt", -l * 0.5, l * 0.5, h, h + 0.10, -F, F - 0.3)
		bx("concrete", -l * 0.5 - 0.1, l * 0.5 + 0.1, 2.62, 2.92, F, F + 0.16)
		bx("stone", -l * 0.5 - 0.06, l * 0.5 + 0.06, h + 0.5, h + 0.6, F - 0.34, F + 0.08)
		for q: Array in [[-5.2, "1"], [0.0, "2"], [5.2, "3"]]:
			_disc("enamel", Vector3(q[0], 3.25, F + 0.03), 0.24, Color("#f4eee1"), 18)
			words(q[1], Vector3(q[0], 3.25, F + 0.05), 0.0100, DA_RED, 46.0)
		for x: float in [-5.2, 5.2]:      # 两边关着的木门
			for s: float in [-1.0, 1.0]:
				var c := x + s * 1.05
				bx("enamel", c - 1.02, c + 1.02, 0.06, 2.58, F - 0.22, F - 0.14, DA_GREEN)
				for e: Array in [[-1.02, 1.02, 0.06, 0.24], [-1.02, 1.02, 2.40, 2.58], [-1.02, 1.02, 1.25, 1.38]]:
					bx("enamel", c + e[0], c + e[1], e[2], e[3], F - 0.14, F - 0.09, DA_GREEN.darkened(0.12))
				rod([Vector3(c - 0.95, 0.24, F - 0.11), Vector3(c + 0.95, 1.25, F - 0.11)], 0.045, DA_GREEN.darkened(0.12), 4)
				rod([Vector3(c - 0.95, 1.38, F - 0.11), Vector3(c + 0.95, 2.40, F - 0.11)], 0.045, DA_GREEN.darkened(0.12), 4)
		# 当中这间
		bx("hall_up", -2.62, 2.62, 1.3, h, -F + 0.25, -F + 0.28)
		bx("hall_low", -2.62, 2.62, 0.0, 1.3, -F + 0.25, -F + 0.30)
		for s: float in [-2.62, 2.60]:
			bx("hall_up", s, s + 0.02, 0.0, h, -F + 0.28, F - 0.3)
		bx("concrete", -2.6, 2.6, 0.0, 0.03, -F + 0.28, F + 0.5)
		bx("iron", -2.55, 2.55, 2.40, 2.66, F - 0.26, F - 0.06)
		at(Vector3(0, 0.03, -0.25), 0.0, _old_sedan)
		small(func() -> void:      # 后墙上：工具、轮胎、一张年画
			for k in 6:
				rod([Vector3(-2.2 + k * 0.18, 1.5, -F + 0.34), Vector3(-2.2 + k * 0.18, 1.85 + 0.06 * (k % 3), -F + 0.34)], 0.018, [STEEL, RUST][k % 2], 4)
			bx("flat", 1.2, 1.9, 1.5, 2.3, -F + 0.28, -F + 0.29, Color("#e9a0a8"))
			_disc("flat", Vector3(1.55, 1.95, -F + 0.30), 0.22, Color("#f6e6b8"), 14)
			prop("tyre", Vector3(2.3, 0.30, F - 0.6), 0.4, 1.0))
		_add_lamp(Vector3(0, 2.3, 0.9), Color(1.0, 0.82, 0.54), 5.5, 1.5, 0.4)
		ell(Vector3(0, 2.62, 0.2), Vector3(0.12, 0.08, 0.12), Color("#ffe6b0"), 8, 5, "lamp")
		solid(-l * 0.5, l * 0.5, -F, F, h + 0.5))


## 老上海牌那样的轿车：圆头圆脑，黑漆发亮，一排立着的水箱栅栏，镀铬的保险杠。长 4.6 米，头朝 +X
func _old_sedan() -> void:
	var body := Color("#26303a")
	var ring := func(x: float, w: float, lo: float, hi: float, n := 10) -> Array:
		var out: Array = []
		for k in n:
			var a := TAU * k / n + TAU / (2.0 * n)
			var c := cos(a)
			var s := sin(a)
			out.append(Vector3(x, (lo + hi) * 0.5 + signf(s) * pow(absf(s), 0.55) * (hi - lo) * 0.5, signf(c) * pow(absf(c), 0.45) * w))
		return out
	var skin := func(key: String, rows: Array, col: Color) -> void:
		for i in rows.size() - 1:
			var a: Array = rows[i]
			var c: Array = rows[i + 1]
			var ma := Vector3.ZERO
			for v: Vector3 in a:
				ma += v / a.size()
			for k in a.size():
				var j := (k + 1) % a.size()
				var n: Vector3 = ((a[k] + a[j] + c[k] + c[j]) * 0.25 - ma) * Vector3(0.3, 1, 1)
				quad(key, a[k], a[j], c[j], c[k], n.normalized(), col)
	var low: Array = []
	for q: Array in [[-2.28, 0.55, 0.48, 0.72], [-2.18, 0.72, 0.36, 0.86], [-1.5, 0.80, 0.30, 0.98], [-0.7, 0.83, 0.28, 1.00], [0.6, 0.83, 0.28, 1.00], [1.3, 0.79, 0.30, 0.98], [2.05, 0.70, 0.36, 0.92], [2.24, 0.52, 0.46, 0.80]]:
		low.append(ring.call(q[0], q[1], q[2], q[3]))
	skin.call("enamel", low, body)
	var top: Array = []
	for q: Array in [[-1.55, 0.50, 0.92, 1.00], [-1.10, 0.66, 0.92, 1.42], [-0.5, 0.70, 0.92, 1.56], [0.15, 0.70, 0.92, 1.56], [0.62, 0.64, 0.92, 1.38], [0.98, 0.50, 0.92, 0.99]]:
		top.append(ring.call(q[0], q[1], q[2], q[3]))
	skin.call("enamel", top, body)
	for s: float in [-1.0, 1.0]:      # 车窗、镀铬腰线
		for w: Array in [[-1.02, -0.42], [-0.34, 0.44]]:
			bx("glass", w[0], w[1], 1.08, 1.40, minf(s * 0.66, s * 0.705), maxf(s * 0.66, s * 0.705), Color(0.3, 0.5, 0.2))
		bx("shiny", -2.0, 1.95, 0.90, 0.925, minf(s * 0.80, s * 0.845), maxf(s * 0.80, s * 0.845), Color("#d9dde0"))
		for x: float in [-1.42, 1.42]:
			at(Vector3(x, 0.33, s * 0.74), 0.0 if s > 0.0 else PI, func() -> void:
				prism(arc(0, 0, 0.33, 0.33, 16, 0.0, TAU - 0.35), -0.06, 0.09, Color("#1e1d22"))
				prism(arc(0, 0, 0.19, 0.19, 14, 0.0, TAU - 0.35), 0.09, 0.11, Color("#d9dde0"), Transform3D.IDENTITY, "shiny"))
		ell(Vector3(2.16, 0.74, s * 0.50), Vector3(0.10, 0.12, 0.12), Color("#fff2cf"), 10, 7, "shiny")
	for k in 9:
		bx("shiny", 2.20, 2.27, 0.50, 0.80, -0.30 + k * 0.072, -0.27 + k * 0.072, Color("#d9dde0"))
	for x: float in [2.30, -2.36]:
		rod([Vector3(x, 0.42, -0.78), Vector3(x + signf(x) * 0.03, 0.42, 0), Vector3(x, 0.42, 0.78)], 0.045, Color("#d9dde0"), 6)
	ell(Vector3(2.05, 0.98, 0), Vector3(0.10, 0.035, 0.03), Color("#c9352c"), 7, 5)
	# 帆布盖着后半截
	var tarp: Array = []
	for q: Array in [[-2.44, 0.70, 0.12, 0.84], [-2.2, 0.82, 0.10, 0.96], [-1.55, 0.90, 0.10, 1.08], [-1.10, 0.90, 0.12, 1.49], [-0.5, 0.90, 0.16, 1.62], [-0.22, 0.91, 0.22, 1.63]]:
		tarp.append(ring.call(q[0], q[1], q[2], q[3]))
	skin.call("c", tarp, Color("#9a9470"))


## 防空洞：一个长满草的土包，当中嵌着水泥门框，两扇厚铁门拴着；顶上冒出来两根通气的蘑菇
func _da_shelter() -> void:
	at(pt([60.0, -75.0]), 0.0, func() -> void:
		# 土包：一圈圈往上收
		var rows: Array = []
		var n := 20
		for j in 6:
			var t := float(j) / 5.0
			var row: Array = []
			for k in n + 1:
				var a := PI * k / n
				row.append(Vector3(-cos(a) * lerpf(4.6, 0.4, t), sin(t * PI * 0.5) * 2.9 + 0.10 * sin(k * 2.3 + j), -0.15 - sin(a) * lerpf(5.0, 1.2, t)))
			rows.append(row)
		for j in 5:
			for k in n:
				var c: Vector3 = (rows[j][k] + rows[j + 1][k + 1]) * 0.5
				quad("bank_grass", rows[j][k], rows[j][k + 1], rows[j + 1][k + 1], rows[j + 1][k], Vector3(c.x * 0.5, 1.7, (c.z + 2.0) * 0.5).normalized())
		# 正脸：石头挡墙，两边往下斜
		prism([Vector2(-4.5, 0.0), Vector2(4.5, 0.0), Vector2(4.3, 0.55), Vector2(1.9, 3.1), Vector2(-1.9, 3.1), Vector2(-4.3, 0.55)], -0.35, 0.0, Color.WHITE, Transform3D.IDENTITY, "stone")
		for q: Array in [[Vector3(-4.28, 0.68, -0.17), Vector3(-1.9, 3.18, -0.17)], [Vector3(-1.95, 3.18, -0.17), Vector3(1.95, 3.18, -0.17)], [Vector3(1.9, 3.18, -0.17), Vector3(4.28, 0.68, -0.17)]]:
			var d: Vector3 = q[1] - q[0]
			r((q[0] + q[1]) * 0.5, Vector3(d.length() + 0.02, 0.14, 0.5), 0.0, 0.0, atan2(d.y, d.x), Color.WHITE, "concrete")
		bx("concrete", -1.35, 1.35, 0.0, 2.65, 0.0, 0.30)
		bx("c", -1.05, 1.05, 0.0, 2.25, 0.30, 0.305, Color("#23202a"))
		for s: float in [-1.0, 1.0]:
			var c := s * 0.52
			bx("enamel", c - 0.50, c + 0.50, 0.08, 2.20, 0.30, 0.42, Color("#5f7a68"))
			for y: float in [0.30, 1.10, 1.90]:
				bx("enamel", c - 0.50, c + 0.50, y, y + 0.10, 0.42, 0.47, Color("#4a6254"))
			for i in 3:
				for j in 4:
					ell(Vector3(c - 0.36 + i * 0.36, 0.52 + j * 0.42, 0.42), Vector3(0.022, 0.022, 0.015), Color("#8f9698"), 5, 3)
			var ring: Array = []
			for k in 13:
				ring.append(Vector3(s * 0.24 + cos(TAU * k / 12.0) * 0.15, 1.28 + sin(TAU * k / 12.0) * 0.15, 0.53))
			rod(ring, 0.022, Color("#c9473c"), 5)
			rod([Vector3(s * 0.24, 1.28, 0.42), Vector3(s * 0.24, 1.28, 0.55)], 0.03, IRON, 5)
		bx("flat", -0.95, 0.95, 2.32, 2.60, 0.30, 0.31, Color("#f4eee1"))
		words("人 防 工 程", Vector3(0, 2.46, 0.32), 0.0056, DA_RED, 30.0)
		for s: float in [-1.0, 1.0]:      # 两侧的字、垂下来的藤
			_climb(Vector3(s * 2.6, 2.0, 0.06), 1.0, 0.7, 90)
		words("1971", Vector3(2.55, 0.5, 0.01), 0.0080, Color("#6b6658"), 26.0)
		for q: Array in [[-1.6, -2.6], [2.1, -2.2]]:
			cyl("concrete", Vector3(q[0], 2.0, q[1]), 0.26, 0.26, 1.35, 10)
			lathe(Vector3(q[0], 3.35, q[1]), [[0.55, 0.0], [0.50, 0.14], [0.2, 0.28], [0.0, 0.31]], Color("#a9a596"), 12)
		_lamp_shade(Vector3(-1.15, 2.9, 0.05), 0.0)
		# 踩出来的一条滑道：孩子坐着纸壳子往下出溜
		quad("earth", Vector3(3.15, 2.02, -2.6), Vector3(2.55, 2.42, -3.1), Vector3(4.35, 0.14, -3.1), Vector3(4.75, 0.10, -2.5), Vector3(0.7, 0.7, 0))
		solid(-4.3, 4.3, -5.0, 0.05, 2.9)
		solid(-1.35, 1.35, 0.0, 0.5, 2.6))


# ---------------------------------------------------------------- 两栋楼

## 一号楼：五十年代的苏式楼，奶黄的墙、红砖的角，坡顶挑着大檐，当中三间往前凸，门廊有两根柱子
func _da_block1() -> void:
	var o := lot_of("大院一号楼")
	var l: float = o.long
	var d: float = o.deep
	var h: float = o.h
	var F := d * 0.5
	at(o.at, PI, func() -> void:      # 这里头 +Z 朝北，冲着院子；X 反着：本地 x = 48.5 - 平面图 x
		var n := 11
		side(l, d, 0, func(w: float) -> void:
			var it: Array = [["pipe", -6.3], ["pipe", 7.1], ["ivy", -14.6, 2.8, 1.7, 2.8, 210], ["ivy", 15.2, 2.2, 1.2, 2.2, 130]]
			it.append(["gap", 0.5 - 1.2, 0.0, 2.4, 2.9])
			for x: float in [4.5, -3.5]:
				it.append(["double", x, 1.5, 2.5, DA_GREEN])
			for f in 3:
				for k in n:
					var x := (k - 5) * 3.0 + 0.5
					if f == 0 and (absf(x - 0.5) < 0.1 or absf(x - 3.5) < 0.1 or absf(x + 2.5) < 0.1):
						continue
					it.append(["gap", x - 0.72, 1.0 + f * 3.0, 1.44, 1.65])
			face(w, h, "ochre", it, true, false)
			for f in 3:
				for k in n:
					var x := (k - 5) * 3.0 + 0.5
					if f == 0 and (absf(x - 0.5) < 0.1 or absf(x - 3.5) < 0.1 or absf(x + 2.5) < 0.1):
						continue
					_da_window(x, 1.0 + f * 3.0, k * 3 + f * 5)
			_da_trim(w, h)
			# 当中高起来的山花
			bx("redbrick", -5.3, -4.9, 0.0, h, 0.0, 0.14)
			bx("redbrick", 5.9, 6.3, 0.0, h, 0.0, 0.14)
			prism([Vector2(-5.3, h), Vector2(6.3, h), Vector2(6.3, h + 0.5), Vector2(0.5, h + 2.5), Vector2(-5.3, h + 0.5)], -0.3, 0.06, Color.WHITE, Transform3D.IDENTITY, "ochre")
			for q: Array in [[Vector3(-5.6, h + 0.5, 0), Vector3(0.5, h + 2.6, 0)], [Vector3(0.5, h + 2.6, 0), Vector3(6.6, h + 0.5, 0)]]:
				var v: Vector3 = q[1] - q[0]
				r((q[0] + q[1]) * 0.5, Vector3(v.length() + 0.1, 0.18, 0.7), 0.0, 0.0, atan2(v.y, v.x), Color.WHITE, "ivory")
			_disc("ivory", Vector3(0.5, h + 1.15, 0.08), 0.72, Color.WHITE, 24)
			var star: Array = []
			for k in 10:
				var a := PI * 0.5 + TAU * k / 10.0
				var q := 0.56 if k % 2 == 0 else 0.23
				star.append(Vector2(0.5 + cos(a) * q, h + 1.15 + sin(a) * q))
			prism(star, 0.10, 0.16, Color("#d8352c"), Transform3D.IDENTITY, "enamel"))
		at(Vector3(0.5, 0, F), 0.0, _da_porch)
		for i: int in [1, 2, 3]:
			side(l, d, i, func(w: float) -> void:
				var m := int(w / 3.0)
				var it: Array = [["ivy", w * 0.5 - 1.8, 2.6, 1.3, 2.6, 130]]
				for f in 3:
					it += _sash_holes(-w * 0.5, w * 0.5, m, 1.0 + f * 3.0, 1.3, 1.6)
				face(w, h, "ochre", it, true, false)
				for f in 3:
					_sash_row(-w * 0.5, w * 0.5, m, 1.0 + f * 3.0, 1.3, 1.6, DA_GREEN)
				_da_trim(w, h))
		var b0 := -l * 0.5 + 0.3
		var b1 := l * 0.5 - 0.3
		bx("cellar", b0, -0.9, 0.0, h, -F + 0.3, F - 0.31)
		bx("cellar", 1.9, b1, 0.0, h, -F + 0.3, F - 0.31)
		bx("cellar", -0.9, 1.9, 0.0, h, -F + 0.3, F - 3.2)
		bx("cellar", -0.9, 1.9, 3.05, h, F - 3.2, F - 0.31)
		hipped(l, d, h, 2.9)
		for x: float in [-11.0, -4.0, 7.0, 13.5]:      # 屋脊上的烟囱
			bx("redbrick", x - 0.45, x + 0.45, h + 1.2, h + 3.7, -0.35, 0.35)
			bx("stone", x - 0.52, x + 0.52, h + 3.7, h + 3.85, -0.42, 0.42)
		for x: float in [-9.0, 10.0]:      # 老虎窗
			at(Vector3(x, h + 0.55, F - 1.4), 0.0, func() -> void:
				bx("ochre", -0.75, 0.75, 0.0, 1.0, -1.4, 0.0)
				bx("glass", -0.5, 0.5, 0.2, 0.85, 0.0, 0.01, Color(0.4, 0.5, 0.95))
				bx("enamel", -0.03, 0.03, 0.2, 0.85, 0.01, 0.03, DA_GREEN)
				for s: float in [-1.0, 1.0]:
					quad(along("redroof"), Vector3(s * 0.95, 0.92, 0.25), Vector3(s * 0.95, 0.92, -1.9), Vector3(0, 1.55, -1.9), Vector3(0, 1.55, 0.25), Vector3(s * 0.5, 0.85, 0))
				tri("ochre", Vector3(-0.75, 1.0, 0.0), Vector3(0.75, 1.0, 0.0), Vector3(0, 1.5, 0.0), Vector3.BACK)))
	# 楼门口两边：花池、车、晾的衣裳
	at(o.at, PI, func() -> void:
		at(Vector3(0, 0, F), 0.0, func() -> void:
			for q: Array in [[-10.5, 5.0], [10.2, 4.4]]:
				var x: float = q[0]
				var w: float = q[1]
				for e: Array in [[-w * 0.5, w * 0.5, 0.95, 1.07], [-w * 0.5, -w * 0.5 + 0.12, 0.1, 1.07], [w * 0.5 - 0.12, w * 0.5, 0.1, 1.07]]:
					bx("redbrick", x + e[0], x + e[1], 0.0, 0.34, e[2], e[3])
				bx("earth", x - w * 0.5 + 0.1, x + w * 0.5 - 0.1, 0.0, 0.24, 0.1, 0.96)
				_da_flowers(Vector3(x, 0.24, 0.55), w - 0.5, 0.6, 15)
				solid(x - w * 0.5, x + w * 0.5, 0.0, 1.1, 0.4)
			for s: float in [5.7, 8.6]:
				pole(Vector3(-s, 0, 2.2), 0.04, 2.3, DA_GREEN, 0.04, 6)
			clothesline(Vector3(-8.6, 2.2, 2.2), Vector3(-5.7, 2.2, 2.2), [[0.55, 0.8, 1.1, Color("#f0e2c4"), 1], [1.5, 0.6, 0.8, Color("#4f8f80"), 0, "shirt"], [2.3, 0.6, 0.95, Color("#51617c"), 0, "pants"]], 0.05)
			for k in 3:
				_bike_plain(Vector3(6.1 + k * 0.72, 0, 0.75), PI * 0.5 - 0.2, [Color("#2b2f38"), Color("#c9473c"), Color("#4c7391")][k], k == 1)
			solid(5.8, 8.0, 0.1, 1.4, 1.0)))


## 大院楼上的窗：绿框，一户一样。有的探出来一排花，有的挂着鸟笼，有的晾着毛巾
func _da_window(x: float, y: float, k: int) -> void:
	_zx_sash(x, y, 1.44, 1.65, DA_GREEN, 2 if k % 5 == 2 else 0)
	weathered("ivory", x - 0.88, x + 0.88, y, -0.17, 0.16, 0.03, 0.10)
	bx("ivory", x - 0.84, x + 0.84, y + 1.65, y + 1.82, -0.02, 0.07)
	for s: float in [-0.84, 0.72]:
		bx("ivory", x + s, x + s + 0.12, y, y + 1.65, -0.02, 0.04)
	match k % 7:
		1:
			bx("wood", x - 0.66, x + 0.66, y, y + 0.16, 0.02, 0.20)
			_da_flowers(Vector3(x, y + 0.10, 0.12), 1.1, 0.10, 6)
		3:
			rod([Vector3(x + 0.45, y + 1.55, 0.0), Vector3(x + 0.45, y + 1.58, 0.5)], 0.014, IRON, 4)
			prop("bird_cage", Vector3(x + 0.45, y + 0.85, 0.45), 0.0, 0.9)
		5:
			rod([Vector3(x - 0.75, y + 0.3, 0.38), Vector3(x + 0.75, y + 0.3, 0.38)], 0.014, IRON, 4)
			for s: float in [-0.75, 0.75]:
				rod([Vector3(x + s, y + 0.1, 0.0), Vector3(x + s, y + 0.3, 0.38)], 0.014, IRON, 4)
			for q in 3:
				cloth(Vector3(x - 0.45 + q * 0.45, y + 0.3, 0.38), 0.34, 0.50, [Color("#e9a0a8"), Color("#f4eee1"), Color("#9fc3cc")][(q + k) % 3], q % 3, "towel")


## 一丛丛的花：绿团子上点着花头
func _da_flowers(p: Vector3, w: float, d: float, n: int) -> void:
	small(func() -> void:
		for k in n:
			var q := p + Vector3((float(k) + 0.5) / n * w - w * 0.5, 0.0, d * 0.5 * sin(k * 2.4))
			ell(q + Vector3(0, 0.10, 0), Vector3(0.17, 0.16, 0.15), Color("#4f8f5c") if k % 2 else Color("#3f7a5c"), 6, 4)
			for s in 2:
				ell(q + Vector3(cos(s * 2.6 + k) * 0.10, 0.25 + 0.05 * s, sin(s * 2.6 + k) * 0.08), Vector3.ONE * 0.05, [Color("#d9485f"), Color("#f0c24a"), Color("#f6f2e6"), Color("#b58ad0")][k % 4], 5, 4))


func _da_trim(w: float, h: float) -> void:
	bx("dado", -w * 0.5, w * 0.5, 0.34, 0.80, 0.0, 0.045)
	for x: float in [-w * 0.5, w * 0.5 - 0.5]:      # 红砖的墙角
		for k in int(h / 0.62):
			bx("redbrick", x if k % 2 else (x if x < 0.0 else x + 0.14), (x + 0.36 if x < 0.0 and k % 2 else x + 0.5), 0.34 + k * 0.62, 0.34 + k * 0.62 + 0.42, 0.0, 0.07)
	bx("ivory", -w * 0.5, w * 0.5, 3.35, 3.55, 0.0, 0.10)
	bx("ivory", -w * 0.5 - 0.3, w * 0.5 + 0.3, h - 0.22, h + 0.04, 0.0, 0.55)
	bit("ivory", -w * 0.5 - 0.1, w * 0.5 + 0.1, h - 0.60, h - 0.22, 0.0, 0.24, FF | RR | LL | DD)
	Trim.strip(self, "cornice", Vector3(-w * 0.5 - 0.1, h - 0.60, 0.246), Vector3(w * 0.5 + 0.1, h - 0.60, 0.246), 0.38, PLASTER)


## 一号楼正门：两根圆柱、一片平顶小阳台；门里是水磨石的厅，楼梯往两边分
func _da_porch() -> void:
	bx("stone", -2.3, 2.3, 0.0, 0.14, 0.0, 2.1)
	bx("stone", -2.6, 2.6, 0.0, 0.07, 0.0, 2.45)
	for x: float in [-1.85, 1.85]:
		lathe(Vector3(x, 0.14, 1.70), [[0.28, 0.0], [0.28, 0.16], [0.20, 0.24], [0.17, 2.60], [0.27, 2.78], [0.27, 2.92]], Color("#efe3c6"), 16)
		solid(x - 0.25, x + 0.25, 1.45, 1.95, 3.0)
	bx("ivory", -2.3, 2.3, 3.06, 3.40, 0.0, 2.05)
	for k in 12:
		lathe(Vector3(-2.1 + k * 0.382, 3.40, 1.92), [[0.05, 0.0], [0.08, 0.14], [0.045, 0.32], [0.06, 0.46]], Color("#efe3c6"), 7)
	bx("ivory", -2.3, 2.3, 3.86, 3.98, 1.80, 2.05)
	small(func() -> void:
		prop("pots_row", Vector3(-0.9, 3.98, 1.9), 0.0, 0.8))
	bx("enamel", -0.75, 0.75, 2.62, 2.96, 0.05, 0.09, Color("#2f5f9e"))
	words("一 号 楼", Vector3(0, 2.79, 0.10), 0.0064, Color("#f4f1e6"), 40.0)
	# 门厅
	var bk := -2.9
	bx("hall_low", -1.35, 1.35, 0.0, 1.3, bk - 0.1, bk)
	bx("hall_up", -1.35, 1.35, 1.3, 3.0, bk - 0.1, bk - 0.01)
	for s: float in [-1.0, 1.0]:
		bx("hall_low", minf(s * 1.33, s * 1.40), maxf(s * 1.33, s * 1.40), 0.0, 1.3, bk, -0.28)
		bx("hall_up", minf(s * 1.34, s * 1.40), maxf(s * 1.34, s * 1.40), 1.3, 3.0, bk, -0.28)
		bx("enamel", minf(s * 1.12, s * 1.20), maxf(s * 1.12, s * 1.20), 0.14, 2.85, -1.25, -0.26, DA_GREEN)
		bx("glass", minf(s * 1.10, s * 1.12), maxf(s * 1.10, s * 1.12), 1.3, 2.6, -1.1, -0.40, Color(0.8, 0.3, 0.95))
	bx("hall_up", -1.35, 1.35, 2.98, 3.05, bk, -0.28)
	bx("concrete", -1.35, 1.35, 0.0, 0.14, bk, 0.0)
	for k in 7:
		bx("concrete", -0.75, 0.75, 0.14, 0.14 + 0.16 * (k + 1), bk + 0.24 * (6 - k), bk + 0.24 * (7 - k))
	bx("lamp", -0.55, 0.55, 1.7, 2.7, bk, bk + 0.02, Color("#e6f0e2"))
	for k in 3:
		bx("enamel", -0.57 + k * 0.55, -0.53 + k * 0.55, 1.7, 2.7, bk + 0.02, bk + 0.04, DA_GREEN)
	_add_lamp(Vector3(0, 2.5, 0.7), Color(1.0, 0.80, 0.50), 7.0, 1.7, 0.25)
	ell(Vector3(0, 2.98, 1.0), Vector3(0.18, 0.12, 0.18), Color("#ffe6b0"), 10, 6, "lamp")


## 二号楼：晚盖二十年的红砖楼，一家一个小阳台，朝西那头冲着院子刷了字
func _da_block2() -> void:
	var o := lot_of("大院二号楼")
	var l: float = o.long
	var d: float = o.deep
	var h: float = o.h
	var F := d * 0.5
	var skin: String = pick({"old": "redbrick", "now": "repaint"})
	at(o.at, 0.0, func() -> void:
		side(l, d, 0, func(w: float) -> void:      # 朝南，对着一号楼
			var it: Array = [["pipe", 0.0]]
			for x: float in [-6.2, -2.2, 2.2, 6.2]:
				for f in 3:
					it.append(["win", x, 1.05 + f * 3.0, 1.6, 1.5, FRAMES[(int(absf(x)) + f) % 4]])
			face(w, h, skin, it, true, false)
			for x: float in [-6.2, -2.2, 2.2, 6.2]:
				for f in 2:
					_balcony(x, 3.05 + f * 3.0, 2.5, ["wash", "green", "glass", "stuff"][(int(absf(x)) + f * 3) % 4]))
		side(l, d, 2, func(w: float) -> void:      # 朝北，对着防空洞：两个单元门
			var it: Array = [["pipe", -0.2], ["ivy", 7.3, 2.4, 1.0, 2.4, 110]]
			for x: float in [-4.2, 4.2]:
				it.append(["double", x, 1.5, 2.4, DA_GREEN])
				for f in 2:
					it.append(["gap", x - 0.6, 3.6 + f * 2.7, 1.2, 1.5])
				for s: float in [-2.2, 2.2]:
					for f in 3:
						it.append(["win", x + s, 1.05 + f * 3.0, 1.2, 1.4, FRAMES[(f + int(x + s + 9.0)) % 4]])
						if f > 0 and s > 0.0:
							it.append(["flue", x + s + 0.9, 2.1 + f * 3.0])
			face(w, h, skin, it, true, false)
			era_only(["now"], func() -> void:
				for x: float in [-7.9, -0.4, 0.5]:
					for f in 3:
						_ac_unit(x - 0.42, 0.75 + f * 3.0))
			for x: float in [-4.2, 4.2]:
				_hood(x, 2.0, 2.95, Color("#6d7a78"), 0.9)
				for f in 2:
					_zx_sash(x, 3.6 + f * 2.7, 1.2, 1.5, DA_GREEN, 2)
				ell(Vector3(x, 2.7, 0.35), Vector3.ONE * 0.08, Color("#ffe6b0"), 7, 5, "lamp")
				_add_lamp(Vector3(x, 2.5, 0.9), Color(1.0, 0.76, 0.46), 6.0, 1.3))
		for i: int in [1, 3]:
			side(l, d, i, func(w: float) -> void:
				face(w, h, skin, [["win", -3.4, 1.05, 1.0, 1.4, GREEN], ["win", -3.4, 4.05, 1.0, 1.4, GREEN], ["win", -3.4, 7.05, 1.0, 1.4, GREEN], ["ivy", 3.6, 2.6, 1.3, 2.6, 160], ["pipe", 4.7]], true, false)
				if i == 3:
					bx("lime", -2.3, 2.5, 3.5, 5.7, 0.0, 0.012)
					words("远亲不如\n近邻", Vector3(0.1, 4.6, 0.02), 0.0160, DA_RED, 90.0))
		for i in 4:
			side(l, d, i, func(w: float) -> void:
				for y: float in [3.0, 6.0]:
					bx("stone", -w * 0.5, w * 0.5, y, y + 0.12, 0.0, 0.05)
				bx(skin, -w * 0.5, w * 0.5, h, h + 0.6, -0.24, 0.0)
				bx("stone", -w * 0.5 - 0.05, w * 0.5 + 0.05, h + 0.6, h + 0.68, -0.28, 0.05)
				bx("concrete", -w * 0.5 - 0.1, w * 0.5 + 0.1, h - 0.22, h, 0.0, 0.26))
		bx("cellar", -l * 0.5 + 0.28, l * 0.5 - 0.28, 0.0, h - 0.04, -F + 0.28, F - 0.28)
		bx("felt", -l * 0.5 + 0.2, l * 0.5 - 0.2, h - 0.03, h + 0.05, -F + 0.2, F - 0.2)
		bx("concrete", -5.4, -3.0, h, h + 2.1, -3.0, 0.4)
		for q: Array in [[2.0, 1.0, 3.2], [6.2, -2.0, 2.8]]:
			var p := Vector3(q[0], h, q[1])
			rod([p, p + Vector3(0, q[2], 0)], 0.025, IRON, 4)
			for k in 5:
				rod([p + Vector3(-0.5 + k * 0.25, float(q[2]) - 0.1, -0.3), p + Vector3(-0.5 + k * 0.25, float(q[2]) - 0.1, 0.3)], 0.011, IRON, 3))


# ---------------------------------------------------------------- 院子

func _da_yard() -> void:
	slab("concrete", PackedVector2Array([Vector2(29.2, 68.8), Vector2(69.8, 68.8), Vector2(69.8, 96.0), Vector2(29.2, 96.0)]), 0.006)
	# 水泥球台，铁皮网；旁边一摞书包
	at(pt([46.7, -84.0]), 0.0, func() -> void:
		for s: float in [-0.9, 0.9]:
			bx("concrete", s - 0.14, s + 0.14, 0.0, 0.66, -0.5, 0.5)
		bx("concrete", -1.37, 1.37, 0.66, 0.76, -0.76, 0.76)
		bx("enamel", -1.34, 1.34, 0.76, 0.764, -0.73, 0.73, Color("#3f7d6a"))
		for e: Array in [[-1.36, 1.36, -0.75, -0.71], [-1.36, 1.36, 0.71, 0.75], [-1.36, -1.32, -0.75, 0.75], [1.32, 1.36, -0.75, 0.75], [-1.34, 1.34, -0.012, 0.012]]:
			bx("flat", e[0], e[1], 0.764, 0.767, e[2], e[3], Color("#f0ead8"))
		bx("enamel", -0.02, 0.02, 0.76, 0.92, -0.80, 0.80, Color("#8f9698"))
		solid(-1.4, 1.4, -0.8, 0.8, 0.95)
		small(func() -> void:
			for k in 3:
				bc("c", Vector3(1.75 + 0.1 * k, 0.16 + 0.05 * k, -0.5 + k * 0.42), Vector3(0.34, 0.32, 0.16), 0.5 * k, 0.15, [Color("#4f7a5c"), Color("#c9473c"), Color("#4c7391")][k])))
	# 花坛：圆的，当中一棵雪松；朝东的长椅在西边
	at(pt([40.4, -89.2]), 0.0, func() -> void:
		cyl("redbrick", Vector3.ZERO, 2.2, 2.2, 0.36, 26)
		cyl("stone", Vector3(0, 0.36, 0), 2.28, 2.28, 0.08, 26)
		cyl("earth", Vector3(0, 0.40, 0), 1.98, 1.98, 0.06, 22)
		for k in 3:
			at(Vector3.ZERO, k * 2.1, func() -> void: _da_flowers(Vector3(0, 0.44, 1.45), 2.2, 0.5, 9))
		_cedar(Vector3(0, 0.42, 0), 6.4)
		solid(-2.1, 2.1, -1.4, 1.4, 0.45)
		solid(-1.4, 1.4, -2.1, 2.1, 0.45)
		solid(-1.6, 1.6, -1.6, 1.6, 6.0))      # 树裙宽，镜头别钻进去
	at(pt([35.5, -88.0]), PI * 0.5, func() -> void:
		_bench_long(Vector3.ZERO, 2.0)
		bx("wood", -1.0, 1.0, 0.62, 0.92, -0.22, -0.17)
		for s: float in [-0.75, 0.75]:
			rod([Vector3(s, 0.4, -0.16), Vector3(s, 0.95, -0.21)], 0.022, IRON, 4))
	# 进门的路两边一排杨树
	for q: Array in [[33.3, -74.9, 9.0, 1.9], [41.8, -74.2, 8.4, 1.8], [49.4, -79.2, 8.6, 2.3], [52.6, -71.0, 8.2, 2.1], [66.9, -93.6, 8.0, 1.9], [31.6, -94.6, 7.6, 1.6], [51.7, -90.9, 7.8, 2.0], [68.2, -77.6, 8.4, 1.9]]:
		tree(pt([q[0], q[1]]), 3.8, q[2], q[3], "huai", 0.8)
		cyl("lime", pt([q[0], q[1]]), 0.24, 0.20, 1.1, 9)
	# 旗杆
	at(pt([52.6, -93.4]), 0.0, func() -> void:
		cyl("stone", Vector3.ZERO, 0.8, 0.8, 0.28, 16)
		_flag(Vector3(0, 0.28, 0), 8.6)
		solid(-0.7, 0.7, -0.7, 0.7, 0.3))
	for q: Array in [[42.6, -93.2, 0.0], [57.0, -78.6, PI]]:
		street_light(pt([q[0], q[1]]), q[2], 4.8)
	# 防空洞跟前：跳房子、纸壳子
	small(func() -> void:
		for k in 7:
			var x := 56.4 + (0.0 if k % 3 != 2 else 0.0)
			for e: Array in [[x, x + 0.6, 0.0, 0.04], [x, x + 0.6, 0.56, 0.60], [x, x + 0.04, 0.0, 0.6], [x + 0.56, x + 0.6, 0.0, 0.6]]:
				bx("chalk", e[0], e[1], 0.012, 0.016, 77.2 + k * 0.6 + e[2], 77.2 + k * 0.6 + e[3], [CHALK, Color("#f0b0b8"), Color("#a9d8cc")][k % 3])
		bc("c", pt([65.6, -74.0], 0.02), Vector3(0.8, 0.02, 0.5), 0.4, 0.0, Color("#b5895a")))


## 雪松：一层层往下压的枝子，底下大上头尖
func _cedar(p: Vector3, h: float) -> void:
	at(p, 0.0, func() -> void:
		pole(Vector3.ZERO, 0.17, h * 0.9, Color("#6b4f3a"), 0.05, 8)
		var n := 9
		for j in n:      # 一层一层往下垂的枝子，里头一圈深的衬着，不透亮
			var t := float(j) / (n - 1)
			var y := lerpf(0.95, h - 0.75, t)
			var q := lerpf(1.75, 0.40, pow(t, 0.85))
			cyl("c", Vector3(0, y + 0.04 * q, 0), q * 0.36, q * 0.10, 0.62 * lerpf(1.0, 0.7, t), 7, Color("#2f5a50"))
			var m := 12 - j / 2
			for k in m:
				var a := TAU * (k + 0.5 * (j % 2)) / m + 0.25 * sin(k * 5.1 + j)
				var out := Vector3(cos(a), 0, sin(a))
				var far := q * (1.0 + 0.16 * sin(k * 3.7 + j * 2.0))
				var tip := out * far + Vector3(0, y - 0.30 * far, 0)
				var col := [Color("#3f7a66"), Color("#4b8a6e"), Color("#447f62")][(k + j) % 3] as Color
				blade_leaf(out * q * 0.14 + Vector3(0, y + 0.22 * q, 0), tip, 0.30 * q * 0.8, col)
				if t < 0.75:      # 枝子两边再垂两根小的
					for s: float in [-1.0, 1.0]:
						var e := out.rotated(Vector3.UP, s * 0.24)
						blade_leaf(e * q * 0.45 + Vector3(0, y + 0.02, 0), e * far * 0.90 + Vector3(0, y - 0.46 * far, 0), 0.13 * q * 0.8, col.darkened(0.10))
		blade_leaf(Vector3(0, h - 1.0, 0), Vector3(0.02, h + 0.05, 0), 0.10, Color("#5a9a78")))


# ---------------------------------------------------------------- 墙

func _da_walls() -> void:
	# 北墙里头：黑板报、报栏
	var na := [39.25, -68.6]
	var nb := [69.5, -68.6]
	by(na, nb, 2.55, [44, -76], func() -> void: _board_big(3.4))
	by(na, nb, 13.4, [52, -76], func() -> void:
		_climb(Vector3(0.0, 1.8, 0.08), 1.8, 0.8, 120)
		_climb(Vector3(0.1, 2.55, -0.02), 2.0, 0.22, 70))
	# 北墙外头（冲着街）：标语
	by([39.32, -68.29], [64.25, -67.87], 5.0, [50, -66], func() -> void: _say(0.0, "建 设 文 明 大 院", DA_RED, 5.0))
	by([39.32, -68.29], [64.25, -67.87], 12.0, [50, -66], func() -> void:
		_climb(Vector3(0.0, 1.9, 0.08), 2.6, 0.8, 170)
		_climb(Vector3(0.1, 2.75, -0.02), 2.8, 0.24, 100))
	by([39.32, -68.29], [64.25, -67.87], 18.6, [57, -66], func() -> void: _kids_wall(4.4, 0))
	# 东墙、西墙、南墙
	by([70.0, -108.0], [70.0, -72.34], 31.0, [66, -78], func() -> void:
		_climb(Vector3(0.0, 1.8, 0.08), 2.2, 0.8, 140)
		_climb(Vector3(0.1, 2.55, -0.02), 2.4, 0.22, 80))
	by([70.0, -108.0], [70.0, -72.34], 21.0, [66, -86], func() -> void: _say(0.0, "锻炼身体", Color("#3f7463"), 3.0))
	by([29.0, -68.6], [29.0, -108.0], 6.6, [33, -76], func() -> void: _climb(Vector3(0.0, 1.8, 0.08), 1.5, 0.8, 100))


## 大院的黑板报：一长溜，花边、报头，两栏字，当中画着大院的楼和两个人
func _board_big(w: float) -> void:
	bx("wood", -w * 0.5, w * 0.5, 0.72, 2.28, 0.0, 0.07)
	bx("chalkboard", -w * 0.5 + 0.08, w * 0.5 - 0.08, 0.80, 2.20, 0.07, 0.075)
	quad(along("rooftile"), Vector3(-w * 0.5 - 0.1, 2.28, 0.42), Vector3(w * 0.5 + 0.1, 2.28, 0.42), Vector3(w * 0.5 + 0.1, 2.48, 0.0), Vector3(-w * 0.5 - 0.1, 2.48, 0.0), Vector3(0, 0.9, 0.4))
	words("大 院 新 风", Vector3(0, 2.02, 0.08), 0.0070, Color("#f6e6a6"), 36.0)
	small(func() -> void:
		for s: float in [-1.0, 1.0]:
			for line in 7:
				var x := s * (w * 0.5 - 0.55)
				bx("chalk", x - 0.38, x + 0.38 - 0.09 * float((line * 5) % 3), 1.72 - line * 0.11, 1.74 - line * 0.11, 0.075, 0.078, CHALK)
		for k in int(w / 0.18):      # 花边
			_disc("flat", Vector3(-w * 0.5 + 0.17 + k * 0.18, 0.88, 0.078), 0.035, [Color("#f0b0b8"), Color("#a9d8cc"), Color("#f0c65a")][k % 3], 7)
		prism([Vector2(-0.42, 1.0), Vector2(0.42, 1.0), Vector2(0.42, 1.42), Vector2(0.0, 1.66), Vector2(-0.42, 1.42)], 0.076, 0.079, Color("#e8c07a"), Transform3D.IDENTITY, "flat")
		for i in 3:
			bx("flat", -0.30 + i * 0.24, -0.16 + i * 0.24, 1.18, 1.34, 0.079, 0.081, Color("#3f7d6a")))
	for s: float in [-1.0, 1.0]:
		var x := s * 0.13
		_disc("flat", Vector3(x, 1.18, 0.084), 0.05, Color("#f0c9a4"), 10)
		prism([Vector2(x - 0.035, 1.14), Vector2(x + 0.035, 1.14), Vector2(x + 0.07, 0.99), Vector2(x - 0.07, 0.99)], 0.083, 0.085, Color("#2E8B7A") if s < 0.0 else Color("#D9485F"), Transform3D.IDENTITY, "flat")
