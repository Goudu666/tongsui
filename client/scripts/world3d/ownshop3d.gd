extends "res://scripts/world3d/place3d.gd"
## 自己的店（content/maps/ownshop.yaml，宽 30 米）：老街后头的窄巷，两间门脸隔着巷子对着。左边一间归青，右边一间归梅。
##   0..13 左店、13..17 巷子（一棵树、一条长凳）、17..30 右店。没开店的那间空着，挂「吉房招租」。
## 开的是哪一种（九种，content/shops.yaml）、招牌货添到第几样、做大了几步，都从 WORLD.part_work 来（keep_shop）：
##   招牌货出一样，店里就多一样东西；做大第一步添一件大的，第二步右头那扇门通到隔壁或者楼上，第三步墙上挂出分店的照片。
## 每种店一个小函数（_<店 id>），照一间店自己的坐标写（x 0..13），两间共用。换了才重搭。

const W := 30.0
const WIDE := 13.0
const ZB := -2.7
const ZF := 1.0
const TOP := 3.0          ## 梁和檐口的高
const HIGH := 3.8         ## 后墙和山墙到顶的高：从檐口底下望进去看不见墙头
const CREAM := Color("#f1e8d5")
const PAPER := Color("#efe2c4")
const AT := {"qing": 0.0, "mei": 17.0}
const GOODS := ["#c46a52", "#d9a05a", "#7f9a6a", "#6c8ca0", "#e6d3a8", "#a2607a"]
const BOOKS := ["#8a4a3c", "#3f6f7a", "#c79a48", "#5b6b52", "#7a5470", "#d9c9a5"]
## 一种店一身颜色：上半截墙、墙裙、地（材质, 颜色）、招牌底、招牌字、点的那一样
const SKIN := {
	"grocer": ["#efe2c6", "#6f9a86", "boards", "#a63c2c", "#f7ead0", "#c4564a"],
	"noodle": ["#f0dfc0", "#b0563c", "tile_red", "#2f2a2c", "#f2c25c", "#c8452e"],
	"books": ["#dcd3b8", "#4f6b5c", "boards", "#2f4a42", "#f0dfb0", "#c79a48"],
	"music": ["#e8d2b4", "#5a4a63", "boards", "#46344f", "#f4d58a", "#c4743c"],
	"studio": ["#ece8dd", "#a9b4b0", "cement", "#e9dcc0", "#a63c4c", "#3f8d9d"],
	"repair": ["#cfc8b4", "#4c6a78", "cement", "#34505c", "#f2e4c0", "#d98a3c"],
	"sports": ["#eee9da", "#3f7f9a", "court", "#1f6a8a", "#fff3d6", "#e07a34"],
	"tutor": ["#efe6cf", "#7a9a62", "boards", "#4a6b46", "#fbeec8", "#d9a441"],
	"clinic": ["#eef1ea", "#8fc0b4", "tile_mint", "#f4f1e6", "#2f8a7a", "#c8453c"],
	"": ["#cdc4b2", "#a59b8a", "cement", "#8d8474", "#efe6d2", "#8d8474"],
}

var _rooms := {}          ## 哪一边 → 搭好的那间
var _now := {}            ## 哪一边 → 照什么搭的
var _root: Node3D         ## 正在搭的那间
var _ago := 1.0


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 97
	look = p_look
	_base_mats()
	extra_mats.merge({
		"white": [6, "#ffffff", "#000000", Vector2.ONE, 0.92, 0.35, 0.28, 0.06, 0.0],
		"paint_wall": [6, "#ffffff", "#000000", Vector2.ONE, 0.94, 0.30, 0.25, 0.05, 0.0],
		"boards": [10, "#b08252", "#84603c", Vector2(0.14, 1.0), 0.66, 0.8, 0.2, 0.14, 0.0],
		"tile_red": [2, "#9c6250", "#7a4232", Vector2(0.4, 0.4), 0.7, 1.0, 0.35, 0.10, 0.0],
		"tile_mint": [2, "#d5e2d8", "#a9c0b6", Vector2(0.4, 0.4), 0.5, 1.0, 0.2, 0.06, 0.0],
		"cement": [6, "#a8a094", "#000000", Vector2.ONE, 0.85, 0.5, 0.35, 0.08, 0.0],
		"court": [10, "#c98f58", "#a87244", Vector2(0.09, 1.0), 0.5, 0.8, 0.1, 0.08, 0.0],
		"lanebrick": [2, "#a08f7e", "#6f6257", Vector2(0.24, 0.12), 0.9, 1.0, 0.5, 0.16, 0.0],
		"rooftile": [11, "#66605f", "#000000", Vector2(0.2, 0.26), 0.8, 1.2, 0.3, 0.12, 0.0],
	})
	(_mat("paint_wall") as ShaderMaterial).set_shader_parameter("keep", 0.55)   # 刷过的墙本来多亮就多亮，人站在前头才显
	for x: float in AT.values():
		open_dry.append(_dry_lo.size())
		_dry(Vector3(x, -0.05, ZB - 0.3), Vector3(x + WIDE, TOP + 0.05, ZF + 0.2))
	_begin()
	bx("lanebrick", WIDE, W - WIDE, -0.06, 0.0, -9.0, ZF)
	kerb_road(0.0, W, ZF)
	_lane()
	part("lane")
	_tree(Vector3(15.0, 0.0, -4.3), 1.25, "huai")
	_begin()
	_far()
	part("far", false)
	for role: String in AT:
		_open(role, {})
	_lights()
	set_look(look)
	set_season(season)


# ---------------------------------------------------------------- 照 WORLD 换店

## part 是 WORLD.part_work。两个人一起守一间的，搭在店主那边，另一间空着
func keep_shop(part: Dictionary) -> void:
	for role: String in AT:
		var v: Variant = part.get(role)
		var s: Variant = (v as Dictionary).get("shop") if v is Dictionary else null
		_open(role, s if s is Dictionary and not bool((s as Dictionary).get("ta", false)) else {})


func tick(delta: float, cam_x: float) -> void:
	super.tick(delta, cam_x)
	_ago += delta
	if _ago < 0.2 or stage == null or not ("world" in stage) or stage.world == null:
		return
	_ago = 0.0
	var main: Node = stage.world.get_parent()
	if main != null and "life" in main and main.life is Dictionary:
		var part: Variant = main.life.get("part_work")
		if part is Dictionary:
			keep_shop(part)


func _open(role: String, s: Dictionary) -> void:
	var kind := str(s.get("k", ""))
	if not SKIN.has(kind):
		kind = ""
	var goods := int(s.get("goods", 0))
	var grow := int(s.get("grow", 0))
	var key := "%s|%s|%d|%d" % [kind, s.get("sign", ""), goods, grow]
	if _now.get(role, "-") == key:
		return
	_now[role] = key
	if _rooms.has(role):
		remove_child(_rooms[role])
		(_rooms[role] as Node).queue_free()
	_root = Node3D.new()
	_root.name = "shop_" + role
	_root.position.x = AT[role]
	add_child(_root)
	_rooms[role] = _root
	_begin()
	_shell(kind, str(s.get("sign", "")))
	_table()
	_next(kind, grow)
	if kind == "":
		_empty()
	else:
		call("_" + kind, goods, grow)
		if grow > 2:
			_branch()
	part_in(_root, "room")


## 字挂到这间店底下
func _say(text: String, at: Vector3, px: float, col: Color) -> void:
	var l := _label(text, at, px, col)
	remove_child(l)
	_root.add_child(l)


# ---------------------------------------------------------------- 一间店的壳

func _shell(kind: String, sign: String) -> void:
	var c: Array = SKIN[kind]
	var up := Color(str(c[0]))
	var low := Color(str(c[1]))
	wall("white", 0.0, WIDE, 0.0, HIGH, ZB, 0.22, [Rect2(4.2, 0.98, 2.4, 1.45), Rect2(11.1, 0.0, 1.4, 2.25)])
	# 上半截刷的颜色、墙裙、压一道线
	for w: Array in [[0.0, 4.2, 0.0, HIGH], [6.6, 11.1, 0.0, HIGH], [12.5, WIDE, 0.0, HIGH], [4.2, 6.6, 0.0, 0.98], [4.2, 6.6, 2.43, HIGH], [11.1, 12.5, 2.25, HIGH]]:
		bx("paint_wall", w[0], w[1], w[2], w[3], ZB, ZB + 0.012, up)
	b(0.0, WIDE, 2.96, 3.03, ZB, ZB + 0.06, low)
	for w: Array in [[0.0, 11.1], [12.5, WIDE]]:
		b(w[0], w[1], 0.0, 0.95, ZB, ZB + 0.024, low)
		b(w[0], w[1], 0.95, 0.99, ZB, ZB + 0.04, CREAM)
		b(w[0], w[1], 0.0, 0.10, ZB, ZB + 0.04, low.darkened(0.35))
	for s: Array in [[-0.22, 0.0], [WIDE, WIDE + 0.22]]:
		bx("paint_wall", s[0], s[1], 0.0, HIGH, ZB - 0.2, -1.1, up.darkened(0.08))
		b(float(s[0]) - 0.01, float(s[1]) + 0.01, 0.0, 0.95, ZB, -1.09, low.darkened(0.1))
	bx(str(c[2]), 0.0, WIDE, -0.05, 0.0, ZB, ZF)
	# 顶：几根梁，檐口一条长匾，匾上头两盏弯脖子灯照着字
	for i in 5:
		b(1.4 + i * 2.5, 1.54 + i * 2.5, TOP - 0.15, TOP, ZB, ZF - 0.08, WOOD)
	bc("rooftile", Vector3(WIDE / 2.0, TOP + 0.66, -0.35), Vector3(WIDE + 0.6, 0.1, 2.9), 0.0, 0.40)
	b(-0.3, WIDE + 0.3, TOP, TOP + 0.10, ZF - 0.06, ZF + 0.08, WOOD)
	if kind == "":
		b(4.6, 8.4, 2.32, 2.72, 0.72, 0.76, PAPER)
		_say("吉房招租", Vector3(6.5, 2.52, 0.775), 0.0050, Color("#a63c2c"))
		for x: float in [5.0, 8.0]:
			rod([Vector3(x, 2.72, 0.74), Vector3(x, TOP, 0.8)], 0.008, IRON, 4)
	else:
		b(3.4, 9.6, TOP + 0.02, TOP + 0.60, ZF + 0.02, ZF + 0.12, Color(str(c[3])))
		for y: float in [TOP + 0.02, TOP + 0.57]:
			b(3.36, 9.64, y - 0.02, y + 0.03, ZF + 0.0, ZF + 0.14, BRASS)
		_say(sign, Vector3(6.5, TOP + 0.31, ZF + 0.135), 0.0086, Color(str(c[4])))
		(_root.get_child(-1) as Label3D).shaded = false       # 匾上的字夜里也认得出
		# 门口：台阶边上一头一盆花
		prop("snake_plant", Vector3(0.45, 0.0, 0.62), 0.9, 0.5)
		prop("snake_plant", Vector3(12.6, 0.0, 0.60), 0.2, 0.55)
		for x: float in [4.4, 8.6]:
			rod([Vector3(x, TOP + 0.60, ZF + 0.05), Vector3(x, TOP + 0.80, ZF + 0.16), Vector3(x, TOP + 0.76, ZF + 0.34)], 0.014, IRON, 5)
			lathe(Vector3(x, TOP + 0.64, ZF + 0.34), [[0.11, 0.0], [0.04, 0.10]], Color(str(c[5])), 12)
	# 窗：木格子，窗台上一盆花
	b(4.1, 6.7, 0.92, 0.99, ZB - 0.05, ZB + 0.20, CREAM)
	for x: float in [4.2, 4.98, 5.77, 6.55]:
		b(x, x + 0.05, 0.98, 2.43, ZB - 0.09, ZB - 0.02, WOOD_L)
	for y: float in [0.98, 1.95, 2.38]:
		b(4.2, 6.6, y, y + 0.05, ZB - 0.09, ZB - 0.02, WOOD_L)
	if kind != "":
		prop("pothos", Vector3(6.35, 0.99, ZB + 0.09), 0.4, 0.5)
		bulb(5.4, 2.05, TOP - 0.05, -1.3, Color(str(c[5])))
		bulb(8.7, 2.05, TOP - 0.05, -1.0, Color(str(c[5])))


## 当中一张桌子两只凳子，哪种店都有，空屋里也剩着一套（contacts3d.gd 的坐面认它）
func _table() -> void:
	b(4.86, 5.94, 0.70, 0.74, -1.92, -1.28, WOOD_L)
	legs(4.90, 5.90, -1.88, -1.32, 0.70, 0.032, WOOD)
	for x: float in [4.50, 6.30]:
		stool(Vector3(x, 0.0, -1.60), 0.45, 0.17, WOOD_L)


## 右头那扇门。做大两步以前关着；以后通隔壁那间，或者一道上楼的梯子
func _next(kind: String, grow: int) -> void:
	for x: float in [11.02, 12.48]:
		b(x, x + 0.10, 0.0, 2.32, ZB - 0.06, ZB + 0.07, WOOD)
	b(11.02, 12.58, 2.25, 2.35, ZB - 0.06, ZB + 0.07, WOOD)
	if grow < 2 or kind == "":
		b(11.12, 12.48, 0.0, 2.25, ZB - 0.12, ZB - 0.05, Color("#7d6a56"))
		for y: float in [0.25, 1.25]:
			b(11.26, 12.34, y, y + 0.82, ZB - 0.05, ZB - 0.03, Color("#8d7a64"))
		cyl("c", Vector3(12.32, 1.08, ZB - 0.02), 0.03, 0.03, 0.05, 8, BRASS)
		return
	var c: Array = SKIN[kind]
	var up := Color(str(c[0]))
	bx("flat", 10.2, 13.0, 0.0, 2.8, -5.6, -5.5, up)
	b(10.2, 13.0, 0.0, 0.95, -5.5, -5.47, Color(str(c[1])))
	bx("flat", 10.1, 10.2, 0.0, 2.8, -5.5, ZB - 0.2, up.darkened(0.12))
	bx("flat", 13.0, 13.1, 0.0, 2.8, -5.5, ZB - 0.2, up.darkened(0.12))
	bx(str(c[2]), 10.2, 13.0, -0.05, 0.0, -5.5, ZB)
	bulb(11.8, 2.12, 2.8, -4.0, Color(str(c[5])))
	ell(Vector3(11.8, 2.10, -4.0), Vector3(0.09, 0.10, 0.09), Color("#ffe9b8"), 8, 6, "glow")
	if kind in ["noodle", "books", "music", "sports"]:
		for i in 9:
			b(11.15 + i * 0.17, 11.36 + i * 0.17, i * 0.24, 0.24 + i * 0.24, -5.0, -4.0, WOOD_L.darkened(0.04 * (i % 2)))
		rod([Vector3(11.2, 0.95, -3.98), Vector3(12.7, 3.0, -3.98)], 0.035, WOOD, 6)
		for i in 5:
			rod([Vector3(11.3 + i * 0.32, 0.2 + i * 0.45, -3.98), Vector3(11.3 + i * 0.32, 1.1 + i * 0.43, -3.98)], 0.018, WOOD, 5)
		b(11.42, 12.18, 2.42, 2.68, ZB + 0.01, ZB + 0.05, Color(str(c[3])))
		_say("楼上请", Vector3(11.8, 2.55, ZB + 0.055), 0.0038, Color(str(c[4])))
	elif kind == "repair":
		for i in 3:
			prop("bicycle", Vector3(11.5 + i * 0.4, 0.0, -4.9 + i * 0.45), 0.5, 0.95)
	elif kind == "clinic":
		b(11.3, 12.5, 0.0, 1.9, -5.4, -4.7, Color("#d7dfe0"))
		b(11.5, 12.3, 0.9, 1.6, -4.7, -4.66, Color("#26343c"))
		prop("med_cart", Vector3(12.55, 0, -3.9), -0.4)
	elif kind == "studio":
		for i in 3:
			_easel(Vector3(11.1 + i * 0.75, 0.0, -4.7 + 0.5 * (i % 2)), 0.2 - i * 0.2, i)
	elif kind == "tutor":
		for i in 3:
			b(10.6 + i * 0.85, 11.2 + i * 0.85, 0.68, 0.72, -4.9, -4.5, WOOD_L)
			legs(10.62 + i * 0.85, 11.18 + i * 0.85, -4.88, -4.52, 0.68, 0.02, WOOD)
			lathe(Vector3(10.9 + i * 0.85, 0.94, -4.7), [[0.10, 0.0], [0.04, 0.09]], Color("#4f8f6a"), 10)
	else:
		_rack(10.5, 12.7, [0.35, 0.85, 1.35, 1.85], -5.45, 0.36, WOOD_L)
		for y: float in [0.37, 0.87, 1.37]:
			_packs(10.55, 12.65, y, -5.40, 0.30)


## 分店：一张照片，边上一朵绸子花
func _branch() -> void:
	picture(3.76, 2.08, 0.52, 0.42, ZB + 0.012, BRASS, ["#e9d9b4", "#c98f58", "#6f8f8a"])
	ell(Vector3(3.76, 2.34, ZB + 0.06), Vector3(0.10, 0.08, 0.04), RED, 10, 6)
	for s: float in [-1.0, 1.0]:
		rod([Vector3(3.76 + s * 0.05, 2.33, ZB + 0.05), Vector3(3.76 + s * 0.20, 2.20, ZB + 0.05)], 0.018, RED, 5)
	_say("分店", Vector3(3.76, 1.77, ZB + 0.03), 0.0024, Color("#7a3f30"))


func _empty() -> void:
	prop("boxes", Vector3(2.1, 0, -2.0), 0.3)
	prop("crates", Vector3(9.2, 0, -1.9), -0.2)
	for i in 3:
		rod([Vector3(7.6 + i * 0.07, 0.0, -2.1), Vector3(7.5 + i * 0.05, 1.9, ZB + 0.06)], 0.022, WOOD_L, 5)
	prop("bucket_mop", Vector3(3.3, 0, -2.2), 0.0)
	f(8.6, 9.5, 1.35, 1.95, ZB + 0.02, Color("#b9ae9a"))      # 从前挂东西的印子


# ---------------------------------------------------------------- 店里常用的几样

## 靠墙的架子：几层板，两边立板
func _rack(x0: float, x1: float, ys: Array, z: float, deep: float, col: Color) -> void:
	var hi := float(ys[-1]) + 0.36
	bx("flat", x0, x1, float(ys[0]), hi, z, z + 0.015, col.darkened(0.28))
	for x: float in [x0, x1 - 0.04]:
		b(x, x + 0.04, 0.0, hi, z, z + deep, col)
	for y: float in ys:
		b(x0, x1, y - 0.03, y, z, z + deep, col)
	b(x0, x1, hi, hi + 0.04, z, z + deep + 0.02, col)


## 一排货：盒子、罐子一段一段的，一段一个颜色
func _packs(x0: float, x1: float, y: float, z: float, h: float, cols: Array = GOODS) -> void:
	var x := x0 + 0.04
	var i := int(x0 * 3.0 + y * 7.0)
	while x < x1 - 0.12:
		var w := minf(0.20 + 0.06 * (i % 3), x1 - 0.04 - x)
		var col := Color(str(cols[(i * 5) % cols.size()])).lerp(Color("#b89a78"), 0.35)
		if i % 4 == 1:
			for k in 2:
				cyl("c", Vector3(x + w * (0.27 + 0.46 * k), y, z + 0.15), w * 0.21, w * 0.21, h * 0.62, 9, col)
		else:
			bx("c", x, x + w, y, y + h * (0.62 + 0.12 * (i % 3)), z + 0.05, z + 0.24, col)
		x += w + 0.025
		i += 1


## 柜台：木头台面，前脸刷店里的颜色
func _counter(col: Color, x0 := 7.4, x1 := 10.1) -> void:
	b(x0, x1, 0.0, 0.86, -1.62, -1.10, col)
	b(x0 - 0.05, x1 + 0.05, 0.86, 0.91, -1.68, -1.04, WOOD_L)
	b(x0, x1, 0.0, 0.09, -1.10, -1.08, col.darkened(0.4))
	var n := int((x1 - x0) / 0.66)
	for i in n:
		var w := (x1 - x0) / n
		b(x0 + w * i + 0.06, x0 + w * (i + 1) - 0.06, 0.17, 0.76, -1.10, -1.085, col.lightened(0.10))


func _jar(at: Vector3, col: Color, s := 1.0) -> void:
	lathe(at, [[0.075 * s, 0.0], [0.085 * s, 0.03 * s], [0.085 * s, 0.17 * s], [0.055 * s, 0.21 * s]], col, 12)
	cyl("c", at + Vector3(0, 0.21 * s, 0), 0.062 * s, 0.062 * s, 0.03 * s, 12, RED)


func _easel(at: Vector3, yaw: float, k: int) -> void:
	var xf := Basis(Vector3.UP, yaw)
	for s: float in [-0.24, 0.24]:
		rod([at + xf * Vector3(s, 0, 0.16), at + xf * Vector3(s * 0.25, 1.45, -0.06)], 0.018, WOOD_L, 5)
	rod([at + xf * Vector3(0, 0, -0.38), at + xf * Vector3(0, 1.35, -0.06)], 0.018, WOOD_L, 5)
	r(at + xf * Vector3(0, 0.98, 0.10), Vector3(0.62, 0.50, 0.025), yaw, -0.14, 0.0, CREAM)
	for i in 3:
		r(at + xf * Vector3(0, 1.10 - i * 0.13, 0.115 + i * 0.018), Vector3(0.52, 0.12, 0.012), yaw, -0.14, 0.0, Color(["#9fc0cc", "#d9a868", "#6f8f62", "#e2b8a4", "#c4705a", "#54708a"][(k * 2 + i) % 6]), "flat")


func _guitar(at: Vector3, col: Color, s := 1.0) -> void:
	ell(at, Vector3(0.17, 0.19, 0.045) * s, col, 14, 6)
	ell(at + Vector3(0, 0.23, 0) * s, Vector3(0.13, 0.14, 0.045) * s, col, 14, 6)
	cyl("flat", at + Vector3(0, 0.09, 0.046) * s, 0.045 * s, 0.045 * s, 0.004, 10, Color("#2e201a"))
	b(at.x - 0.02 * s, at.x + 0.02 * s, at.y + 0.28 * s, at.y + 0.78 * s, at.z, at.z + 0.03, Color("#4a3024"))
	b(at.x - 0.035 * s, at.x + 0.035 * s, at.y + 0.78 * s, at.y + 0.92 * s, at.z, at.z + 0.03, Color("#33221c"))


func _clock(x: float, y: float, rad: float, col: Color, k: int) -> void:
	var c := Vector3(x, y, ZB + 0.03)
	r(c, Vector3(rad * 2.1, rad * 2.1, 0.05), 0.0, 0.0, PI / 4.0 * (k % 2), col)
	r(c + Vector3(0, 0, 0.03), Vector3(rad * 1.5, rad * 1.5, 0.012), 0.0, 0.0, PI / 4.0 * (k % 2), CREAM, "flat")
	for a: Array in [[1.9 + k, 0.55], [0.4 + k * 2.3, 0.40]]:
		var e: Vector3 = c + Vector3(cos(a[0]), sin(a[0]), 0) * rad * float(a[1])
		rod([c + Vector3(0, 0, 0.045), e + Vector3(0, 0, 0.045)], 0.008, INK_D, 4)


const INK_D := Color("#2b2a33")


## 黑板 / 小牌子，几行字
func _board(x: float, y: float, w: float, h: float, text: String, col := Color("#33483f"), ink := Color("#f0e8d2"), px := 0.0030) -> void:
	b(x - w / 2.0 - 0.04, x + w / 2.0 + 0.04, y - h / 2.0 - 0.04, y + h / 2.0 + 0.04, ZB + 0.01, ZB + 0.035, WOOD)
	f(x - w / 2.0, x + w / 2.0, y - h / 2.0, y + h / 2.0, ZB + 0.037, col)
	_say(text, Vector3(x, y, ZB + 0.045), px, ink)


func _bust(at: Vector3, s := 1.0) -> void:
	var white := Color("#f3efe6")
	b(at.x - 0.10 * s, at.x + 0.10 * s, at.y, at.y + 0.06 * s, at.z - 0.08 * s, at.z + 0.08 * s, white.darkened(0.06))
	loft([[at + Vector3(0, 0.06, 0) * s, Vector3(0.13, 0, 0) * s, Vector3(0, 0, 0.08) * s], [at + Vector3(0, 0.15, 0) * s, Vector3(0.12, 0, 0) * s, Vector3(0, 0, 0.075) * s], [at + Vector3(0, 0.20, 0) * s, Vector3(0.05, 0, 0) * s, Vector3(0, 0, 0.05) * s], [at + Vector3(0, 0.26, 0.01) * s, Vector3(0.05, 0, 0) * s, Vector3(0, 0, 0.05) * s]], white, Transform3D.IDENTITY, 10)
	ell(at + Vector3(0, 0.35, 0.01) * s, Vector3(0.078, 0.105, 0.09) * s, white, 10, 7)
	ell(at + Vector3(0, 0.40, -0.02) * s, Vector3(0.088, 0.075, 0.095) * s, white.darkened(0.05), 10, 6)
	rod([at + Vector3(0, 0.37, 0.095) * s, at + Vector3(0, 0.325, 0.118) * s], 0.013 * s, white, 5)


func _cabinet(x0: float, x1: float, y1: float, z0: float, z1: float, col: Color, rows: int, cols: int) -> void:
	b(x0, x1, 0.0, y1, z0, z1, col)
	for i in cols:
		for j in rows:
			var w := (x1 - x0) / cols
			var h := (y1 - 0.08) / rows
			b(x0 + w * i + 0.03, x0 + w * (i + 1) - 0.03, 0.08 + h * j + 0.02, 0.08 + h * (j + 1) - 0.02, z1, z1 + 0.012, col.lightened(0.10))
			cyl("c", Vector3(x0 + w * (i + 0.5), 0.08 + h * (j + 0.5), z1 + 0.012), 0.014, 0.014, 0.012, 6, BRASS)


# ---------------------------------------------------------------- 九种店。g 出到第几样招牌货，n 做大了几步

func _grocer(g: int, n: int) -> void:
	_rack(0.5, 3.3, [0.35, 0.82, 1.29, 1.76], ZB, 0.34, WOOD_L)
	for y: float in [0.35, 0.82, 1.29, 1.76]:
		_packs(0.56, 3.24, y, ZB + 0.04, 0.32)
	_rack(7.1, 10.7, [1.20, 1.62, 2.04], ZB, 0.30, WOOD_L)
	for y: float in [1.20, 1.62, 2.04]:
		_packs(7.16, 10.64, y, ZB + 0.02, 0.30)
	_counter(Color("#6f9a86"))
	prop("cash_register", Vector3(9.75, 0.91, -1.36), 0.0, 0.8)
	b(5.0, 5.42, 0.74, 0.765, -1.72, -1.46, PAPER)
	if g > 0:     # 瓜子：报纸卷成的筒
		prop("basket_flat", Vector3(2.0, 0.0, -1.7), 0.2, 1.5)
		for i in 9:
			var a := TAU * i / 9.0
			lathe(Vector3(2.0 + cos(a) * 0.19, 0.16, -1.7 + sin(a) * 0.16), [[0.015, 0.0], [0.065, 0.26], [0.05, 0.25]], PAPER.darkened(0.05 * (i % 3)), 8)
	if g > 1:
		for i in 6:
			_jar(Vector3(7.62 + i * 0.23, 0.91, -1.26), Color(["#d9604c", "#e8a83c", "#7fae5a", "#5f9ac0", "#c98ab8", "#f0d9a0"][i]))
	if g > 2:     # 公用电话搁在窗台上
		b(5.0, 5.36, 0.99, 1.06, ZB + 0.0, ZB + 0.20, RED)
		rod([Vector3(4.98, 1.11, ZB + 0.12), Vector3(5.02, 1.15, ZB + 0.12), Vector3(5.34, 1.15, ZB + 0.12), Vector3(5.38, 1.11, ZB + 0.12)], 0.028, RED.darkened(0.2), 6)
		_say("公用电话", Vector3(5.4, 2.56, ZB + 0.03), 0.0034, Color("#a63c2c"))
	if g > 3:     # 赊账的小本，拿绳拴着
		b(8.98, 9.26, 0.915, 0.945, -1.42, -1.22, Color("#3f5f7a"))
		rod([Vector3(9.12, 0.94, -1.24), Vector3(9.2, 0.80, -1.07), Vector3(9.24, 0.5, -1.06)], 0.006, CREAM, 4)
	if g > 4:
		_night_window()
	if n > 0:     # 冰柜
		b(1.1, 2.9, 0.06, 0.84, -1.25, -0.62, Color("#e6ebea"))
		b(1.06, 2.94, 0.84, 0.90, -1.29, -0.58, Color("#9cc4d4"))
		bx("flat", 1.3, 2.7, 0.35, 0.62, -0.62, -0.612, Color("#4f8fb0"))
		_say("冰棍", Vector3(2.0, 0.485, -0.60), 0.0040, CREAM)


## 门上巴掌大的一扇小窗，亮着
func _night_window() -> void:
	b(10.78, 11.0, 1.32, 1.66, ZB + 0.01, ZB + 0.05, WOOD)
	bx("glow", 10.81, 10.97, 1.35, 1.63, ZB + 0.05, ZB + 0.055, Color("#ffd27a"))


func _noodle(g: int, n: int) -> void:
	# 右边半间是敞着的灶：砖灶台、大锅，烟罩上贴着菜牌
	_counter(Color("#b0563c"))
	for i in 9:
		for j in 3:
			f(7.0 + i * 0.44, 7.41 + i * 0.44, 1.02 + j * 0.24, 1.24 + j * 0.24, ZB + 0.026, Color("#e9e2d0") if (i + j) % 2 else Color("#d9cdb4"))
	b(7.0, 10.9, 0.0, 0.82, -2.66, -2.12, Color("#c9b698"))
	b(6.95, 10.95, 0.82, 0.87, -2.68, -2.08, Color("#7d776e"))
	prop("stockpot", Vector3(7.7, 0.87, -2.38), 0.0, 1.0)
	lathe(Vector3(8.75, 0.87, -2.38), [[0.12, 0.0], [0.26, 0.10], [0.30, 0.17], [0.27, 0.15]], Color("#33343a"), 16)
	b(7.2, 9.3, 2.05, 2.5, ZB + 0.02, -2.0, Color("#8f8b84"))
	prop("noodle_boxes", Vector3(0.95, 0.0, -2.1), 0.2, 1.0)
	b(0.7, 3.1, 1.42, 1.46, ZB, ZB + 0.24, WOOD_L)
	for i in 6:
		bowl(Vector3(0.92 + i * 0.38, 1.46, ZB + 0.13), 0.10, 0.08 + 0.05 * (i % 2), [CREAM, Color("#8fb0bd")][i % 2])
	for s: float in [-1.0, 1.0]:
		bowl(Vector3(5.4 + s * 0.27, 0.74, -1.6), 0.105, 0.075, CREAM, Color("#e0a860"))
	lathe(Vector3(5.4, 0.74, -1.80), [[0.035, 0.0], [0.045, 0.10], [0.02, 0.15], [0.026, 0.18]], Color("#6a3a24"), 10)
	if g > 0:     # 头一锅汤：锅上冒着白汽
		lathe(Vector3(9.95, 0.87, -2.38), [[0.27, 0.0], [0.29, 0.03], [0.29, 0.40], [0.27, 0.42], [0.25, 0.38]], Color("#b9bfc0"), 18)
		cyl("c", Vector3(9.95, 1.24, -2.38), 0.25, 0.25, 0.01, 18, Color("#f4ead2"))
		_root.add_child(_steam(Vector3(9.95, 1.30, -2.34)))
	if g > 1:     # 手擀面：案板上一把一把的
		b(7.55, 8.65, 0.91, 0.94, -1.58, -1.16, WOOD_L.lightened(0.15))
		for i in 4:
			ell(Vector3(7.72 + i * 0.25, 0.965, -1.36), Vector3(0.10, 0.035, 0.12), Color("#f2dfae"), 10, 5)
		rod([Vector3(7.6, 0.965, -1.20), Vector3(8.35, 0.965, -1.19)], 0.024, WOOD_L, 7)
	if g > 2:     # 白送的小菜
		for i in 4:
			bowl(Vector3(9.05 + i * 0.25, 0.91, -1.30), 0.085, 0.045, Color("#8fb0bd"), Color(["#7f9a4e", "#c9693e", "#e8d9a0", "#a2446a"][i]))
	if g > 3:
		_board(8.8, 2.27, 1.7, 0.36, "加蛋不加价", Color("#a63c2c"), Color("#f7dc9a"), 0.0040)
	if g > 4:
		_board(1.95, 2.12, 1.5, 0.56, "今日一百碗\n卖完关门", Color("#33483f"), Color("#f0e8d2"), 0.0036)
	if n > 0:     # 新桌子
		for x: float in [1.35, 2.75]:
			b(x - 0.36, x + 0.36, 0.70, 0.74, -1.55, -0.95, Color("#c98f58"))
			legs(x - 0.33, x + 0.33, -1.52, -0.98, 0.70, 0.025, WOOD)
			for s: float in [-0.48, 0.48]:
				stool(Vector3(x + s, 0.0, -1.25), 0.42, 0.13, Color("#c98f58"))
			lathe(Vector3(x, 0.74, -1.25), [[0.045, 0.0], [0.05, 0.12], [0.045, 0.12]], WOOD, 9)


func _steam(at: Vector3) -> Node3D:
	var v := vapor(at, 0.55, 1.0)
	if v.get_parent() != null:
		v.get_parent().remove_child(v)
	return v


func _books(g: int, n: int) -> void:
	for x: Array in [[7.0, 8.85], [8.95, 10.8]]:
		_rack(x[0], x[1], [0.12, 0.55, 0.98, 1.41, 1.84], ZB, 0.30, Color("#7d5a3c"))
		for y: float in [0.12, 0.55, 0.98, 1.41, 1.84]:
			book_row(float(x[0]) + 0.05, float(x[1]) - 0.05, y, ZB + 0.03, 0.34, BOOKS, 0.2)
	_counter(Color("#4f6b5c"), 7.8, 9.9)
	book_pile(Vector3(8.2, 0.91, -1.34), ["#8a4a3c", "#d9c9a5", "#3f6f7a", "#c79a48"], 0.26)
	lathe(Vector3(9.5, 1.12, -1.38), [[0.15, 0.0], [0.07, 0.12]], Color("#3f7a5c"), 14)
	pole(Vector3(9.5, 0.91, -1.38), 0.015, 0.24, BRASS, 0.015, 6)
	b(5.1, 5.6, 0.74, 0.76, -1.75, -1.42, CREAM)
	if g > 0:     # 一架旧书
		_rack(0.5, 3.3, [0.12, 0.55, 0.98, 1.41, 1.84], ZB, 0.30, Color("#8a6644"))
		for y: float in [0.12, 0.55, 0.98, 1.41, 1.84]:
			book_row(0.55, 3.25, y, ZB + 0.03, 0.34, ["#a88a62", "#8a4a3c", "#6b6a52", "#c7b48a", "#5f6f7a"], 0.2)
	else:
		prop("boxes", Vector3(1.9, 0, -2.1), 0.1)
	if g > 1:     # 靠窗的椅子边上一盏落地灯
		prop("floor_lamp", Vector3(6.95, 0.0, -1.95), 0.0, 0.95)
		b(4.28, 4.72, 0.45, 0.51, -1.80, -1.42, Color("#a2574a"))
		b(6.08, 6.52, 0.45, 0.51, -1.80, -1.42, Color("#3f6f7a"))
	if g > 2:
		for s: float in [-0.26, 0.26]:
			rod([Vector3(3.55 + s, 0.0, -0.98), Vector3(3.55 + s * 0.8, 1.12, -1.15)], 0.02, WOOD, 5)
		r(Vector3(3.55, 0.76, -1.07), Vector3(0.58, 0.66, 0.025), 0.0, -0.15, 0.0, Color("#33483f"))
		_say("这礼拜\n就看这本", Vector3(3.55, 0.78, -1.03), 0.0030, Color("#f0e8d2"))
	if g > 3:     # 十一封信
		for i in 11:
			r(Vector3(8.62 + 0.03 * sin(i * 1.7), 0.92 + i * 0.011, -1.32), Vector3(0.24, 0.010, 0.15), 0.12 * sin(i * 2.1), 0.0, 0.0, [PAPER, CREAM, Color("#c9d6d4")][i % 3])
	if g > 4:
		_board(5.4, 2.70, 1.5, 0.26, "夜里不关灯", Color("#2f4a42"), Color("#f4d58a"), 0.0032)
	if n > 0:     # 带轮的梯子
		for s: float in [-0.2, 0.2]:
			rod([Vector3(10.2 + s, 0.04, -1.95), Vector3(10.2 + s, 2.35, ZB + 0.36)], 0.025, WOOD_L, 6)
			ell(Vector3(10.2 + s, 0.05, -1.95), Vector3(0.03, 0.05, 0.05), IRON, 8, 5)
		for i in 6:
			var t := 0.12 + i * 0.15
			rod([Vector3(10.0, lerpf(0.04, 2.35, t), lerpf(-1.95, ZB + 0.36, t)), Vector3(10.4, lerpf(0.04, 2.35, t), lerpf(-1.95, ZB + 0.36, t))], 0.018, WOOD_L, 5)
		rod([Vector3(7.0, 2.30, ZB + 0.36), Vector3(10.8, 2.30, ZB + 0.36)], 0.016, BRASS, 6)


func _music(g: int, n: int) -> void:
	_counter(Color("#5a4a63"), 8.0, 10.0)
	_rack(7.1, 7.8, [0.12, 0.55, 0.98], ZB, 0.32, WOOD)
	for y: float in [0.12, 0.55, 0.98]:
		book_row(7.15, 7.75, y, ZB + 0.03, 0.30, ["#d9c9a5", "#7a5470", "#3f6f7a"], 0.2)
	prop("boombox", Vector3(9.55, 0.91, -1.36), -0.2, 0.9)
	prop("guitar", Vector3(3.55, 0.0, -2.35), 0.2)
	b(5.05, 5.55, 0.74, 0.75, -1.78, -1.44, CREAM)
	if g > 0:     # 一墙吉他
		var tone := ["#c98a44", "#8a4a2c", "#d9b070", "#5a2f2a", "#b0603a"]
		for i in 5:
			_guitar(Vector3(8.15 + i * 0.56, 1.42 + 0.06 * (i % 2), ZB + 0.08), Color(str(tone[i])), 0.92)
		b(7.9, 10.7, 2.24, 2.29, ZB, ZB + 0.06, WOOD)
	if g > 1:     # 修好的旧钢琴
		b(0.6, 2.2, 0.0, 1.22, -2.62, -2.20, Color("#4a2c22"))
		b(0.6, 2.2, 0.60, 0.70, -2.20, -1.92, Color("#4a2c22"))
		bx("flat", 0.68, 2.12, 0.70, 0.725, -2.18, -1.95, CREAM)
		for i in 18:
			if i % 7 not in [2, 6]:
				b(0.73 + i * 0.077, 0.765 + i * 0.077, 0.725, 0.74, -2.18, -2.05, INK_D)
		b(0.98, 1.82, 0.95, 1.18, -2.20, -2.185, Color("#6a4232"))
		b(1.05, 1.75, 0.44, 0.50, -1.62, -1.30, Color("#4a2c22"))
		legs(1.08, 1.72, -1.60, -1.32, 0.44, 0.025, Color("#33201a"))
	if g > 2:     # 礼拜天的课：谱架一排
		for x: float in [2.75, 3.35]:
			rod([Vector3(x, 0.0, -1.75), Vector3(x, 1.05, -1.75)], 0.014, IRON, 5)
			r(Vector3(x, 1.12, -1.74), Vector3(0.40, 0.28, 0.015), 0.0, -0.35, 0.0, IRON)
			r(Vector3(x, 1.13, -1.725), Vector3(0.34, 0.23, 0.008), 0.0, -0.35, 0.0, CREAM, "flat")
	if g > 3:
		_board(5.4, 2.70, 1.7, 0.26, "今晚门口有歌", Color("#46344f"), Color("#f4d58a"), 0.0030)
		light_string(Vector3(0.3, 2.86, -0.9), Vector3(12.7, 2.86, -0.9), 0.16, 22, [Color("#ffd98a"), Color("#ff9f7a"), Color("#9fd8d0")])
	if g > 4:     # 租琴的本子
		b(8.32, 8.66, 0.915, 0.95, -1.46, -1.22, Color("#a63c2c"))
	if n > 0:     # 架子鼓摆在隔音的角上，墙上贴着鸡蛋托
		for i in 6:
			for j in 4:
				b(0.35 + i * 0.36, 0.67 + i * 0.36, 1.38 + j * 0.33, 1.67 + j * 0.33, ZB + 0.012, ZB + 0.05, Color("#a99a88") if (i + j) % 2 else Color("#98897a"))
		prop("drum_set", Vector3(2.4, 0.0, -1.15), 0.3, 0.85)


func _studio(g: int, n: int) -> void:
	_easel(Vector3(3.1, 0.0, -1.75), 0.35, 0)
	_easel(Vector3(7.5, 0.0, -1.85), -0.3, 1)
	_cabinet(8.4, 10.6, 0.86, -2.66, -2.24, Color("#c9b89a"), 3, 4)
	for i in 5:
		lathe(Vector3(8.6 + i * 0.22, 0.86, -2.45), [[0.045, 0.0], [0.055, 0.12], [0.045, 0.12]], Color(["#8fb0bd", "#c4705a", "#d9a441", "#7f9a6a", "#e6d9c0"][i]), 10)
		for k in 3:
			rod([Vector3(8.6 + i * 0.22, 0.95, -2.45), Vector3(8.56 + i * 0.22 + k * 0.04, 1.22 + 0.03 * k, -2.47)], 0.007, WOOD_L, 4)
	b(5.06, 5.62, 0.74, 0.755, -1.80, -1.38, Color("#c9a06a"))
	for i in 5:
		ell(Vector3(5.16 + i * 0.09, 0.765, -1.68 + 0.05 * (i % 2)), Vector3(0.032, 0.012, 0.03), Color(["#c4453c", "#e0a83c", "#4f8a6a", "#4a78a8", "#f0e6d2"][i]), 8, 4)
	if g > 0:     # 石膏像
		for y: float in [1.30, 1.92]:
			b(0.5, 3.0, y - 0.04, y, ZB, ZB + 0.30, WOOD_L)
		for i in 5:
			_bust(Vector3(0.78 + i * 0.48, 1.30, ZB + 0.16), 0.95 + 0.12 * (i % 2))
		for i in 4:
			_bust(Vector3(0.98 + i * 0.52, 1.92, ZB + 0.16), 0.90)
	if g > 1:     # 十分钟的像
		for i in 6:
			picture(8.55 + (i % 3) * 0.44, 2.28 - (i / 3) * 0.50, 0.36, 0.44, ZB + 0.012, WOOD_L, [["#efe0c4", "#c98f78", "#54606a"], ["#e6dcc8", "#8f7466", "#b0563c"]][i % 2])
	if g > 2:     # 一排手印
		for i in 9:
			var hx := 7.0 + i * 0.44
			var hc := Color(["#c4705a", "#4f8a9a", "#d9a441", "#7f9a6a"][i % 4])
			f(hx, hx + 0.09, 0.62, 0.72, ZB + 0.028, hc)
			for k in 4:
				f(hx + k * 0.024, hx + 0.016 + k * 0.024, 0.72, 0.79 + 0.012 * (k % 2), ZB + 0.028, hc)
	if g > 3:     # 巷口那面墙的稿子
		b(9.95, 10.95, 1.42, 2.42, ZB + 0.012, ZB + 0.035, CREAM)
		for i in 4:
			f(10.0, 10.9, 1.47 + i * 0.22, 1.66 + i * 0.22, ZB + 0.04, Color(["#6f9a6a", "#d9a868", "#e0806a", "#8fc0d0"][i]))
		ell(Vector3(10.65, 2.22, ZB + 0.045), Vector3(0.10, 0.10, 0.008), Color("#f4d58a"), 12, 5)
	if g > 4:     # 拿晾衣绳挂的小画展
		_wire(Vector3(0.4, 2.80, -1.0), Vector3(12.6, 2.80, -1.0), 0.14)
		for i in 9:
			var t := (i + 0.7) / 9.4
			var px := lerpf(0.4, 12.6, t)
			var py := 2.80 - 0.56 * t * (1.0 - t)
			r(Vector3(px, py - 0.18, -1.0), Vector3(0.40, 0.30, 0.012), 0.08 * sin(i * 1.9), 0.0, 0.04 * sin(i * 2.7), CREAM, "flat")
			r(Vector3(px, py - 0.18, -0.99), Vector3(0.33, 0.23, 0.012), 0.08 * sin(i * 1.9), 0.0, 0.04 * sin(i * 2.7), Color(["#9fc0cc", "#d9a868", "#7f9f72", "#e2b8a4", "#c4705a"][i % 5]), "flat")
	if n > 0:     # 朝北的大窗：窗上头再开一格天光
		bx("glow", 4.25, 6.55, 2.50, 2.86, ZB + 0.005, ZB + 0.012, Color("#dcecf0"))
		for x: float in [4.2, 5.0, 5.77, 6.55]:
			b(x, x + 0.05, 2.46, 2.90, ZB, ZB + 0.03, WOOD_L)
		_easel(Vector3(1.4, 0.0, -1.35), 0.2, 2)


func _repair(g: int, n: int) -> void:
	# 工具墙：洞洞板上一排扳手钳子
	b(7.1, 9.6, 1.12, 2.22, ZB + 0.012, ZB + 0.04, Color("#5a7f8c"))
	for i in 11:
		var x := 7.28 + i * 0.22
		rod([Vector3(x, 2.05, ZB + 0.07), Vector3(x, 1.75 - 0.05 * (i % 3), ZB + 0.07)], 0.018, [IRON, TIN, BRASS][i % 3], 5)
		rod([Vector3(x, 1.75 - 0.05 * (i % 3), ZB + 0.07), Vector3(x, 1.58 - 0.05 * (i % 3), ZB + 0.07)], 0.026, [RED, Color("#d98a3c"), Color("#34505c")][i % 3], 6)
	for i in 4:
		_ring("rubber", Vector3(7.5 + i * 0.52, 1.30, ZB + 0.08), 0.15, 0.025)
	b(7.2, 10.4, 0.76, 0.84, -1.86, -1.16, WOOD_L.darkened(0.12))
	legs(7.24, 10.36, -1.82, -1.20, 0.76, 0.05, WOOD)
	b(8.0, 8.26, 0.84, 0.98, -1.50, -1.26, Color("#3f6a7a"))
	b(7.94, 8.32, 0.98, 1.03, -1.42, -1.34, IRON)
	prop("fan_stand", Vector3(3.6, 0.0, -2.1), 0.3, 0.9)
	prop("bicycle", Vector3(2.0, 0.0, -1.35), 0.08)
	prop("tv_old", Vector3(5.4, 0.74, -1.62), 0.1, 0.62)
	if g > 0:
		_board(10.3, 1.92, 0.95, 0.56, "上午送来\n下午取", Color("#d98a3c"), Color("#3a2a20"), 0.0034)
	if g > 1:     # 一抽屉一抽屉的零件
		_cabinet(0.45, 1.75, 1.15, -2.66, -2.30, Color("#8a7458"), 6, 6)
	if g > 2:     # 修不好的那三样，搁在架子上
		b(8.6, 10.3, 0.30, 0.34, -1.80, -1.22, WOOD)
		prop("boombox", Vector3(8.95, 0.34, -1.5), 0.2, 0.8)
		b(9.4, 9.72, 0.34, 0.60, -1.62, -1.38, Color("#8c5a3c"))
		lathe(Vector3(10.05, 0.34, -1.5), [[0.10, 0.0], [0.12, 0.10], [0.07, 0.24], [0.03, 0.26]], Color("#8fb0bd"), 12)
	if g > 3:     # 一墙的钟
		for i in 8:
			_clock(0.62 + (i % 4) * 0.72, 2.55 - (i / 4) * 0.58 - 0.08 * (i % 2), 0.17 + 0.05 * ((i * 3) % 3) / 2.0, [WOOD, RED, Color("#3f6a7a"), BRASS][(i * 3) % 4], i)
	if g > 4:     # 配钥匙
		b(9.35, 9.75, 0.84, 1.06, -1.60, -1.30, Color("#a63c2c"))
		cyl("c", Vector3(9.55, 1.06, -1.45), 0.07, 0.07, 0.05, 12, TIN)
		for i in 8:
			rod([Vector3(9.90 + i * 0.13, 1.42, ZB + 0.05), Vector3(9.90 + i * 0.13, 1.28, ZB + 0.05)], 0.012, BRASS, 4)
			ell(Vector3(9.90 + i * 0.13, 1.44, ZB + 0.05), Vector3(0.032, 0.032, 0.008), BRASS, 8, 4)
	if n > 0:     # 旧车床
		b(0.6, 2.9, 0.0, 0.62, -0.95, -0.55, Color("#4a6b5c"))
		b(0.55, 2.95, 0.62, 0.70, -1.0, -0.50, IRON)
		b(0.6, 1.25, 0.70, 1.12, -0.98, -0.55, Color("#4a6b5c"))
		rod([Vector3(1.25, 0.92, -0.76), Vector3(2.5, 0.92, -0.76)], 0.035, TIN, 8)
		b(2.45, 2.80, 0.70, 1.02, -0.90, -0.62, Color("#4a6b5c"))
		_ring("metal", Vector3(1.75, 0.80, -0.48), 0.11, 0.014)


func _racket(at: Vector3, col: Color, roll: float) -> void:
	var up := Vector3(-sin(roll), cos(roll), 0.0)
	r(at, Vector3(0.17, 0.18, 0.015), 0.0, 0.0, roll + PI / 4.0, col)
	rod([at - up * 0.09, at - up * 0.24], 0.016, WOOD_L, 5)


func _sports(g: int, n: int) -> void:
	_counter(Color("#3f7f9a"), 8.2, 10.2)
	b(0.5, 3.4, 0.30, 0.34, ZB, ZB + 0.34, WOOD_L)
	b(0.5, 3.4, 0.68, 0.72, ZB, ZB + 0.34, WOOD_L)
	for i in 7:
		for y: float in [0.34, 0.72]:
			var sc := Color(["#e9e6dc", "#c8453c", "#2f6f8f", "#e0a83c"][(i + int(y * 3.0)) % 4])
			ell(Vector3(0.75 + i * 0.40, y + 0.06, ZB + 0.18), Vector3(0.10, 0.06, 0.055), sc, 9, 5)
			b(0.65 + i * 0.40, 0.86 + i * 0.40, y, y + 0.025, ZB + 0.12, ZB + 0.24, CREAM)
	prop("football_old", Vector3(6.9, 0.0, -2.2), 0.0, 1.0)
	for i in 3:
		ell(Vector3(7.35 + i * 0.27, 0.13, -2.3), Vector3(0.125, 0.125, 0.125), [Color("#d0763c"), Color("#efe9da"), Color("#d0763c")][i], 12, 8)
	b(5.16, 5.52, 0.74, 0.80, -1.75, -1.48, Color("#e07a34"))
	if g > 0:     # 一墙球拍
		b(7.0, 10.7, 1.20, 2.34, ZB + 0.012, ZB + 0.03, Color("#2f6f8f"))
		for i in 14:
			_racket(Vector3(7.28 + (i % 7) * 0.52, 2.10 - (i / 7) * 0.54, ZB + 0.06), Color(["#c8453c", "#2b2a33", "#c8453c", "#e0a83c"][(i * 3) % 4]), 0.25 * sin(i * 1.3))
	if g > 1:     # 穿线机
		pole(Vector3(9.7, 0.91, -1.36), 0.03, 0.26, IRON, 0.03, 8)
		b(9.42, 9.98, 1.15, 1.18, -1.44, -1.28, IRON)
		_ring("chrome", Vector3(9.7, 1.36, -1.36), 0.16, 0.014)
	if g > 2:     # 球台
		b(1.0, 3.3, 0.68, 0.72, -1.55, -0.70, Color("#2f7a62"))
		legs(1.10, 3.20, -1.48, -0.78, 0.68, 0.035, IRON)
		f(1.0, 3.3, 0.68, 0.70, -0.695, CREAM)
		b(2.13, 2.16, 0.72, 0.86, -1.58, -0.67, CREAM)
	if g > 3:     # 队服挂一排
		rod([Vector3(7.0, 2.62, -2.2), Vector3(10.7, 2.62, -2.2)], 0.016, TIN, 6)
		for i in 6:
			var hx := 7.35 + i * 0.60
			var tc := Color("#e07a34") if i % 2 else Color("#2f7f9a")
			b(hx - 0.17, hx + 0.17, 2.06, 2.52, -2.23, -2.17, tc)
			for s: float in [-1.0, 1.0]:
				r(Vector3(hx + s * 0.22, 2.42, -2.2), Vector3(0.16, 0.17, 0.05), 0.0, 0.0, s * 0.5, tc)
			_say(str(i * 3 + 2), Vector3(hx, 2.30, -2.16), 0.0044, CREAM)
	if g > 4:     # 街坊杯：搪瓷缸子刷的金漆
		b(3.62, 4.02, 1.42, 1.46, ZB, ZB + 0.24, WOOD)
		lathe(Vector3(3.82, 1.46, ZB + 0.13), [[0.06, 0.0], [0.03, 0.04], [0.09, 0.10], [0.10, 0.24], [0.09, 0.24]], Color("#e2b04a"), 14)
		_ring("chrome", Vector3(3.94, 1.63, ZB + 0.13), 0.045, 0.010)
	if n > 0:     # 试鞋的小跑道
		bx("flat", 0.2, 12.8, 0.0, 0.008, -0.62, 0.72, Color("#b8543c"))
		for z: float in [-0.60, 0.05, 0.70]:
			bx("flat", 0.2, 12.8, 0.008, 0.011, z - 0.02, z + 0.02, CREAM)


func _tutor(g: int, n: int) -> void:
	# 黑板占了左边半面墙，一排小课桌
	b(0.45, 3.45, 1.08, 2.30, ZB + 0.01, ZB + 0.04, WOOD)
	f(0.52, 3.38, 1.15, 2.23, ZB + 0.042, Color("#2f4f42"))
	_say("鸡兔同笼\n先数头，再数脚", Vector3(1.95, 1.72, ZB + 0.05), 0.0044, Color("#f0ead8"))
	b(0.52, 3.38, 1.04, 1.08, ZB + 0.02, ZB + 0.12, WOOD_L)
	_rack(7.0, 8.7, [0.12, 0.52, 0.92], ZB, 0.30, WOOD_L)
	for y: float in [0.12, 0.52, 0.92]:
		book_row(7.05, 8.65, y, ZB + 0.03, 0.30, BOOKS, 0.2)
	b(8.9, 10.7, 0.70, 0.75, -1.9, -1.2, WOOD_L)
	legs(8.94, 10.66, -1.86, -1.24, 0.70, 0.035, WOOD)
	book_pile(Vector3(10.3, 0.75, -1.6), ["#c4705a", "#d9c9a5", "#3f6f7a"], 0.28)
	b(5.02, 5.32, 0.74, 0.75, -1.72, -1.46, CREAM)
	b(5.46, 5.76, 0.74, 0.75, -1.72, -1.46, CREAM)
	if g > 0:     # 一盏大灯
		rod([Vector3(5.4, TOP - 0.05, -1.6), Vector3(5.4, 2.36, -1.6)], 0.012, IRON, 5)
		lathe(Vector3(5.4, 2.12, -1.6), [[0.46, 0.0], [0.20, 0.17], [0.05, 0.24]], Color("#4f8f6a"), 18)
		ell(Vector3(5.4, 2.12, -1.6), Vector3(0.13, 0.08, 0.13), Color("#fff0c4"), 10, 6, "glow")
	if g > 1:     # 错题集
		b(9.2, 9.58, 0.75, 0.83, -1.66, -1.38, Color("#a63c2c"))
		f(9.24, 9.54, 0.77, 0.81, -1.378, CREAM)
	if g > 2:     # 先吃饭：一锅粥
		b(8.95, 10.6, 0.0, 0.78, -2.66, -2.20, Color("#d9cdb4"))
		lathe(Vector3(9.35, 0.78, -2.42), [[0.20, 0.0], [0.23, 0.20], [0.24, 0.21], [0.12, 0.27], [0.03, 0.30]], TIN, 16)
		for i in 5:
			bowl(Vector3(9.78 + i * 0.17, 0.78, -2.42), 0.075, 0.06, CREAM, Color("#f6efe0"))
	if g > 3:     # 录取信贴了半面墙
		for i in 14:
			r(Vector3(8.98 + (i % 7) * 0.29, 2.34 - (i / 7) * 0.42, ZB + 0.03), Vector3(0.24, 0.33, 0.005), 0.0, 0.0, 0.05 * sin(i * 2.3), [CREAM, PAPER, Color("#e9c9b8")][i % 3], "flat")
			r(Vector3(8.98 + (i % 7) * 0.29, 2.44 - (i / 7) * 0.42, ZB + 0.035), Vector3(0.16, 0.045, 0.004), 0.0, 0.0, 0.05 * sin(i * 2.3), RED, "flat")
	if g > 4:     # 锁着的抽屉
		b(8.98, 9.5, 0.50, 0.68, -1.86, -1.19, WOOD_L.darkened(0.12))
		b(9.20, 9.28, 0.55, 0.63, -1.19, -1.17, BRASS)
	if n > 0:     # 新桌子
		for x: float in [1.15, 2.45, 3.75]:
			b(x - 0.42, x + 0.42, 0.66, 0.70, -1.45, -0.98, Color("#d9b070"))
			legs(x - 0.38, x + 0.38, -1.42, -1.01, 0.66, 0.022, Color("#6f8f8a"))
			stool(Vector3(x, 0.0, -1.68), 0.40, 0.13, Color("#d9b070"))


func _clinic(g: int, n: int) -> void:
	prop("health_posters", Vector3(8.0, 0.0, ZB + 0.02), 0.0)
	_counter(Color("#8fc0b4"), 8.6, 10.4)
	for i in 5:
		lathe(Vector3(8.85 + i * 0.20, 0.91, -1.42), [[0.05, 0.0], [0.05, 0.12], [0.025, 0.15], [0.03, 0.18]], Color(["#8a4a2c", "#e6ebea", "#8a4a2c", "#5f8f9a", "#e6ebea"][i]), 10)
	b(8.2, 10.7, 1.44, 1.48, ZB, ZB + 0.26, CREAM)
	b(8.2, 10.7, 1.86, 1.90, ZB, ZB + 0.26, CREAM)
	for i in 11:
		for y: float in [1.48, 1.90]:
			lathe(Vector3(8.34 + i * 0.225, y, ZB + 0.13), [[0.05, 0.0], [0.055, 0.02], [0.055, 0.14], [0.03, 0.18], [0.035, 0.21]], Color(["#8a4a2c", "#dfe8e2", "#6f9aa8", "#a2673c"][(i * 3 + int(y)) % 4]), 8)
	prop("med_cart", Vector3(7.5, 0.0, -2.1), 0.2)
	b(5.05, 5.35, 0.74, 0.755, -1.74, -1.48, CREAM)
	rod([Vector3(5.5, 0.76, -1.5), Vector3(5.62, 0.76, -1.66), Vector3(5.74, 0.76, -1.50), Vector3(5.62, 0.76, -1.40)], 0.012, INK_D, 5)
	b(6.86, 7.0, 0.99, 1.0, ZB, ZB + 0.1, CREAM)
	# 一架帘子隔出看病的一角
	rod([Vector3(0.4, 2.36, -1.25), Vector3(3.5, 2.36, -1.25)], 0.014, TIN, 6)
	drape(2.85, 3.45, 0.32, 2.34, -1.25, Color("#bfe0d6"), 6, 0.95, 0.0, 0.05)
	prop("hospital_bed", Vector3(1.75, 0.0, -2.0), PI / 2.0, 0.9)
	if g > 0:     # 热水袋
		ell(Vector3(5.42, 0.80, -1.78), Vector3(0.11, 0.05, 0.14), RED, 10, 6)
	if g > 1:     # 出诊的药箱
		b(3.62, 4.08, 0.0, 0.34, -1.18, -0.86, Color("#8a5a3c"))
		b(3.60, 4.10, 0.30, 0.36, -1.20, -0.84, Color("#6a4230"))
		f(3.79, 3.91, 0.10, 0.24, -0.855, CREAM)
		f(3.835, 3.865, 0.11, 0.23, -0.850, RED)
		f(3.80, 3.90, 0.155, 0.185, -0.850, RED)
		rod([Vector3(3.70, 0.36, -1.02), Vector3(3.74, 0.46, -1.02), Vector3(3.96, 0.46, -1.02), Vector3(4.0, 0.36, -1.02)], 0.014, Color("#6a4230"), 5)
	if g > 2:     # 水果糖
		_jar(Vector3(10.05, 0.91, -1.28), Color("#e8a05a"), 1.3)
	if g > 3:     # 夜里的门铃
		rod([Vector3(10.92, 2.30, ZB + 0.03), Vector3(10.92, 2.12, ZB + 0.08)], 0.010, IRON, 4)
		lathe(Vector3(10.92, 1.98, ZB + 0.08), [[0.08, 0.0], [0.06, 0.05], [0.03, 0.12], [0.0, 0.14]], BRASS, 12)
		_night_window()
	if g > 4:     # 一柜子病历
		_cabinet(6.9, 8.1, 1.28, -2.66, -2.34, Color("#b9cfc6"), 5, 4)
	if n > 0:     # 木匠打的推拿床
		b(0.7, 2.7, 0.50, 0.58, -1.05, -0.55, Color("#a63c4c"))
		b(0.7, 2.7, 0.44, 0.50, -1.03, -0.57, WOOD_L)
		legs(0.75, 2.65, -1.0, -0.60, 0.44, 0.04, WOOD_L)
		ell(Vector3(0.92, 0.62, -0.80), Vector3(0.14, 0.05, 0.18), CREAM, 10, 5)


# ---------------------------------------------------------------- 巷子、远处、灯

func _lane() -> void:
	for x: Array in [[WIDE + 0.22, 14.0], [16.0, W - WIDE - 0.22]]:
		bx("brick_grey", x[0], x[1], 0.0, 2.1, -3.2, -2.96)
		b(float(x[0]), x[1], 2.1, 2.2, -3.3, -2.88, Color("#565150"))
	bench(14.2, 15.8, -1.9, 0.45, WOOD_L, 0.4)
	for p: Array in [[13.55, -2.6, "bloom_pink", 0.8], [16.4, -2.6, "bloom_gold", 0.75], [16.1, -2.75, "snake_plant", 0.6]]:
		prop(str(p[2]), Vector3(p[0], 0.0, p[1]), 0.4 * float(p[0]), p[3])
	prop("cat_sit", Vector3(15.5, 0.45, -1.9), -0.2)
	prop("bicycle", Vector3(15.0, 0.0, -5.6), 0.05)
	_wire(Vector3(WIDE, 3.35, -1.6), Vector3(W - WIDE, 3.35, -1.6), 0.18)
	for i in 5:
		var t := (i + 0.5) / 5.0
		var px := lerpf(WIDE, W - WIDE, t)
		var py := 3.35 - 0.72 * t * (1.0 - t)
		prism([Vector2(px - 0.16, py), Vector2(px + 0.16, py), Vector2(px, py - 0.30)], -1.61, -1.59, Color(["#c4564a", "#e0a83c", "#3f8d7d", "#efe2c4", "#c4566c"][i]))


func _far() -> void:
	bx("asphalt", -8.0, W + 8.0, -0.4, -0.08, -60.0, -9.0)
	bx("brick_grey", -8.0, 13.9, 0.0, 1.5, -7.2, -7.0)
	bx("brick_grey", 16.1, W + 8.0, 0.0, 1.5, -7.2, -7.0)
	for p: Array in [[-4.0, 7.5, 6.4, "plaster_far"], [4.2, 5.6, 8.2, "brick_grey"], [11.0, 3.4, 6.0, "plaster_far"], [16.4, 5.8, 7.6, "brick"], [23.2, 4.6, 5.8, "plaster_far"], [28.6, 7.0, 8.6, "brick_grey"]]:
		var x0: float = p[0]
		bx(str(p[3]), x0, x0 + float(p[1]), 0.0, p[2], -20.0, -13.0)
		bx("c", x0 - 0.1, x0 + float(p[1]) + 0.1, p[2], float(p[2]) + 0.25, -20.0, -12.9, Color("#6d6660"))
		for i in int(float(p[1]) / 1.5):
			for j in int(float(p[2]) / 2.6):
				bx("glass_far", x0 + 0.45 + i * 1.5, x0 + 1.25 + i * 1.5, 1.0 + j * 2.6, 2.1 + j * 2.6, -13.0, -12.95, Color(_rng.randf(), _rng.randf(), _rng.randf()))


func _lights() -> void:
	for x: float in AT.values():
		_flood(Vector3(x + 5.4, 2.0, -0.2), Color(1.0, 0.82, 0.56), 5.2, 1.35)
		_flood(Vector3(x + 8.9, 2.0, 0.0), Color(1.0, 0.80, 0.52), 5.0, 1.30)
		_flood(Vector3(x + 1.9, 2.1, 0.0), Color(1.0, 0.82, 0.58), 4.6, 1.0)
		_add_lamp(Vector3(x + 11.8, 1.9, -3.9), Color(1.0, 0.78, 0.48), 3.0, 1.0)
		_flood(Vector3(x + 6.5, TOP + 0.9, ZF + 1.3), Color(1.0, 0.86, 0.62), 4.2, 1.2)     # 照匾的那两盏
	_flood(Vector3(15.0, 2.6, -0.2), Color(1.0, 0.78, 0.5), 5.4, 1.0)
	(_mat("glass_far") as ShaderMaterial).set_shader_parameter("lit_chance", 0.7)
