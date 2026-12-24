extends "res://scripts/world3d/place3d.gd"
## 双人戏「串供」的五间屋（sc.room 说搭哪间，名字和 content/duo.yaml 的 room 对得上）。一间屋两头：
##   x = 0       问话的屋：当中一张桌子，后墙开着一扇压花玻璃窗，隔壁那个人的影子在窗户后头
##   x = OUT     门外头：两个人蹲在门缝边上（ward、clinic 是坐在长椅上），先把词儿对好
## 机位、谁站哪儿、窗户那块玻璃在 alibi_set.gd。

const ROOMS := {
	"parlor": {"wall": "#E9DCC0", "dado": "#B98B5E", "wood": "#7A4A2C", "floor": "#8A6444", "next": "#A9C2D6", "hall": "#D9D2C2", "hall_dado": "#5F8F7C", "door": "#8A3029"},
	"office": {"wall": "#E6E4D6", "dado": "#5F8F7C", "wood": "#8B5E3A", "floor": "#A49A8A", "next": "#CFE0DC", "hall": "#E3E2D4", "hall_dado": "#4E8C79", "door": "#3F6C5B"},
	"kitchen": {"wall": "#F0E6D0", "dado": "#9FBFB2", "wood": "#A9875F", "floor": "#B99E7C", "next": "#FFE3AE", "hall": "#F1E4C9", "hall_dado": "#C9A67A", "door": "#C9A67A"},
	"ward": {"wall": "#E4ECE6", "dado": "#8FBBAE", "wood": "#D8DAD2", "floor": "#C3C6BE", "next": "#DCEBEE", "hall": "#E6EBE2", "hall_dado": "#8FBBAE", "door": "#D9C9A4"},
	"clinic": {"wall": "#EDEBE0", "dado": "#A9C6D2", "wood": "#C9A67A", "floor": "#C9C2B2", "next": "#E2ECEA", "hall": "#EFEDE2", "hall_dado": "#A9C6D2", "door": "#E4DCC8"},
}
const ZB := -1.75                    ## 后墙
const ZF := 3.6
const HALF := 4.6                    ## 屋子半宽
const HIGH := 3.5
const PANE := Rect2(-0.62, 0.84, 1.24, 1.78)   ## 玻璃窗：x、y、宽、高
const NEXT_Z := -4.4                 ## 隔壁屋的后墙
const OUT := 40.0                    ## 门外头那半边挪到这么远
const HALL_Z := -0.95                ## 楼道的墙
const CRACK := 0.045                 ## 门留了多宽一条缝

var room := "parlor"
var skin := {}
var seat: Node3D                    ## 我坐的那张凳子（站着对口供的时候收起来）


func build(sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 41
	look = p_look
	room = str(sc.get("room", "parlor"))
	if not ROOMS.has(room):
		room = "parlor"
	for k: String in ROOMS[room]:
		skin[k] = Color(str(ROOMS[room][k]))
	_base_mats()
	_dry(Vector3(-20, -2, -8), Vector3(60, 8, 8))
	_begin()
	_shell()
	call("_in_" + room)
	part("room")
	_begin()
	_hall()
	call("_out_" + room)
	part("hall")
	_begin()
	if room in ["ward", "clinic"]:
		stool(Vector3(-1.05, 0.0, 0.10), 0.52, 0.20, Color("#B98B5E"))
	seat = part("seat")
	set_look(look)
	set_season(season)


# ---------------------------------------------------------------- 墙

func _shell() -> void:
	b(-HALF, HALF, -0.2, 0.0, NEXT_Z, ZF, skin.floor)
	if room in ["parlor", "kitchen"]:      # 木地板、地砖的缝
		var x := -HALF
		while x < HALF:
			b(x, x + 0.012, 0.0, 0.002, ZB, ZF, (skin.floor as Color).darkened(0.25))
			x += 0.42
	else:
		for i in 12:
			b(-HALF, HALF, 0.0, 0.002, ZB + i * 0.6, ZB + i * 0.6 + 0.012, (skin.floor as Color).darkened(0.14))
		for i in 16:
			b(-HALF + i * 0.6, -HALF + i * 0.6 + 0.012, 0.0, 0.002, ZB, ZF, (skin.floor as Color).darkened(0.14))
	var x0 := PANE.position.x
	var x1 := PANE.end.x
	var y0 := PANE.position.y
	var y1 := PANE.end.y
	for seg: Array in [[-HALF, x0, 0.0, HIGH], [x1, HALF, 0.0, HIGH], [x0, x1, 0.0, y0], [x0, x1, y1, HIGH]]:
		b(seg[0], seg[1], seg[2], seg[3], ZB - 0.14, ZB, skin.wall)
	# 墙裙，上头一道线
	var top := 0.84
	for seg: Array in [[-HALF, x0 - 0.08], [x1 + 0.08, HALF]]:
		b(seg[0], seg[1], 0.0, top, ZB, ZB + 0.014, skin.dado)
		b(seg[0], seg[1], top, top + 0.03, ZB, ZB + 0.022, (skin.dado as Color).darkened(0.35))
		b(seg[0], seg[1], 0.0, 0.10, ZB, ZB + 0.03, (skin.dado as Color).darkened(0.45))
	b(x0 - 0.08, x1 + 0.08, 0.0, y0, ZB, ZB + 0.012, skin.dado)
	# 窗框：一圈，当中一道横的
	var w: Color = skin.wood
	for seg: Array in [[x0 - 0.09, x0, y0 - 0.09, y1 + 0.09], [x1, x1 + 0.09, y0 - 0.09, y1 + 0.09], [x0, x1, y0 - 0.09, y0], [x0, x1, y1, y1 + 0.09]]:
		b(seg[0], seg[1], seg[2], seg[3], ZB - 0.16, ZB + 0.05, w)
	b(x0, x1, y1 - 0.42, y1 - 0.375, ZB - 0.05, ZB + 0.03, w)
	b(x0 - 0.14, x1 + 0.14, y0 - 0.12, y0 - 0.075, ZB - 0.02, ZB + 0.12, w.lightened(0.08))
	# 隔壁屋：一面亮堂的墙，这样人影才立得起来
	bx("flat", -2.6, 2.6, 0.0, HIGH, NEXT_Z - 0.1, NEXT_Z, skin.next)
	b(-2.7, -2.6, 0.0, HIGH, NEXT_Z, ZB - 0.14, skin.wall)
	b(2.6, 2.7, 0.0, HIGH, NEXT_Z, ZB - 0.14, skin.wall)


## 门外头：一堵墙，门开着一条缝，屋里的光从缝里漏到地上
func _hall() -> void:
	var o := OUT
	b(o - 6.0, o + 6.0, -0.2, 0.0, HALL_Z - 0.2, ZF, (skin.floor as Color).darkened(0.12))
	for i in 20:
		b(o - 6.0 + i * 0.6, o - 6.0 + i * 0.6 + 0.012, 0.0, 0.002, HALL_Z, ZF, (skin.floor as Color).darkened(0.28))
	var d0 := o - 0.60
	var d1 := o + 0.60
	var top := 2.72
	for seg: Array in [[o - 6.0, d0, 0.0, HIGH], [d1, o + 6.0, 0.0, HIGH], [d0, d1, top, HIGH]]:
		b(seg[0], seg[1], seg[2], seg[3], HALL_Z - 0.16, HALL_Z, skin.hall)
	for seg: Array in [[o - 6.0, d0 - 0.10], [d1 + 0.10, o + 6.0]]:
		b(seg[0], seg[1], 0.0, 1.15, HALL_Z, HALL_Z + 0.012, skin.hall_dado)
		b(seg[0], seg[1], 1.15, 1.175, HALL_Z, HALL_Z + 0.018, Color("#B8463C"))
	var c: Color = skin.door
	for seg: Array in [[d0 - 0.10, d0, 0.0, top + 0.10], [d1, d1 + 0.10, 0.0, top + 0.10], [d0, d1, top, top + 0.10]]:
		b(seg[0], seg[1], seg[2], seg[3], HALL_Z - 0.05, HALL_Z + 0.05, c.darkened(0.25))
	# 门扇：右边留一条缝，后头是亮的
	bx("flat", d0, d1, 0.0, top, HALL_Z - 0.15, HALL_Z - 0.14, Color("#FFF0C4"))
	var e := d1 - CRACK
	b(d0, e, 0.02, 1.35, HALL_Z - 0.07, HALL_Z - 0.01, c)
	b(d0, d0 + 0.14, 1.35, 2.35, HALL_Z - 0.07, HALL_Z - 0.01, c)
	b(e - 0.14, e, 1.35, 2.35, HALL_Z - 0.07, HALL_Z - 0.01, c)
	b(d0, e, 2.35, top - 0.02, HALL_Z - 0.07, HALL_Z - 0.01, c)
	bx("flat", d0 + 0.14, e - 0.14, 1.35, 2.35, HALL_Z - 0.05, HALL_Z - 0.04, (skin.next as Color).lerp(Color("#FFF0C4"), 0.8 if room == "parlor" else 0.5).darkened(0.16 if room in ["ward", "clinic"] else 0.0))
	b((d0 + e) / 2.0 - 0.02, (d0 + e) / 2.0 + 0.02, 1.35, 2.35, HALL_Z - 0.06, HALL_Z - 0.015, c)
	for y: float in [0.24, 0.80]:       # 门心板
		b(d0 + 0.16, e - 0.16, y, y + 0.42, HALL_Z - 0.012, HALL_Z + 0.004, c.lightened(0.10))
	ell(Vector3(e - 0.08, 1.12, HALL_Z + 0.03), Vector3(0.035, 0.035, 0.035), Color("#D8B45A"), 10, 6)
	# 漏到地上的那一条光
	var pts := [Vector2(e, HALL_Z), Vector2(d1, HALL_Z), Vector2(d1 + 0.42, 1.5), Vector2(d1 - 0.10, 1.5)]
	var st := _tool("flat")
	for t: Array in [[0, 1, 2], [0, 2, 3]]:
		for i: int in t:
			st.set_color((skin.floor as Color).lerp(Color("#FFE9B0"), 0.62 - 0.4 * float(i >= 2)))
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(Vector3((pts[i] as Vector2).x, 0.005, (pts[i] as Vector2).y))


# ---------------------------------------------------------------- 桌椅

## 桌子：问话的坐在右边
func _table(x0: float, x1: float, h: float, z0: float, z1: float, col: Color, solid := false) -> void:
	b(x0, x1, h - 0.045, h, z0, z1, col)
	if solid:      # 办公桌：两头是抽屉柜
		b(x0 + 0.03, x0 + 0.40, 0.0, h - 0.045, z0 + 0.03, z1 - 0.03, col.darkened(0.12))
		b(x1 - 0.40, x1 - 0.03, 0.0, h - 0.045, z0 + 0.03, z1 - 0.03, col.darkened(0.12))
		b(x0 + 0.40, x1 - 0.40, h - 0.42, h - 0.045, z1 - 0.10, z1 - 0.06, col.darkened(0.18))
		for sx: float in [x0 + 0.06, x1 - 0.37]:
			for i in 3:
				b(sx, sx + 0.31, 0.08 + i * 0.22, 0.27 + i * 0.22, z1 - 0.03, z1 - 0.015, col.darkened(0.02))
				b(sx + 0.12, sx + 0.19, 0.17 + i * 0.22, 0.185 + i * 0.22, z1 - 0.015, z1 + 0.004, Color("#C9B48A"))
	else:
		for lx: float in [x0 + 0.05, x1 - 0.11]:
			for lz: float in [z0 + 0.05, z1 - 0.11]:
				b(lx, lx + 0.06, 0.0, h - 0.045, lz, lz + 0.06, col.darkened(0.2))
		b(x0 + 0.05, x1 - 0.05, h - 0.14, h - 0.045, z1 - 0.09, z1 - 0.07, col.darkened(0.12))


## 问话的坐的那把椅子（脸朝左前方，转 yaw）；座高见 alibi_set.gd 的 SEAT
func _chair(at: Vector3, yaw: float, h: float, col: Color, back := 0.62) -> void:
	var o := Basis(Vector3.UP, yaw)
	for sx: float in [-0.24, 0.24]:
		for sz: float in [-0.22, 0.22]:
			bc("c", at + o * Vector3(sx, h / 2.0, sz), Vector3(0.045, h, 0.045), yaw, 0.0, col.darkened(0.2))
		bc("c", at + o * Vector3(sx, h + back / 2.0, -0.23), Vector3(0.045, back, 0.045), yaw, 0.0, col)
	bc("c", at + o * Vector3(0.0, h - 0.02, 0.0), Vector3(0.54, 0.05, 0.50), yaw, 0.0, col)
	for y: float in [h + back - 0.12, h + back * 0.45]:
		bc("c", at + o * Vector3(0.0, y, -0.23), Vector3(0.46, 0.10, 0.03), yaw, 0.0, col.lightened(0.05))


func _mug(at: Vector3, col := Color("#F3EFE4"), band := Color("#B8463C")) -> void:
	lathe(at, [[0.040, 0.0], [0.046, 0.02], [0.046, 0.115], [0.040, 0.115], [0.040, 0.03]], col, 14)
	lathe(at + Vector3(0, 0.055, 0), [[0.0468, 0.0], [0.0468, 0.018]], band, 14)
	rod([at + Vector3(0.045, 0.095, 0), at + Vector3(0.078, 0.085, 0), at + Vector3(0.078, 0.045, 0), at + Vector3(0.045, 0.035, 0)], 0.007, col, 6)


func _papers(at: Vector3, n: int, cols: Array, w := 0.30, d := 0.22) -> void:
	for i in n:
		bc("c", at + Vector3(0.006 * sin(i * 2.3), 0.010 + i * 0.020, 0.005 * cos(i * 1.7)), Vector3(w, 0.018, d), 0.05 * sin(i * 3.1), 0.0, Color(str(cols[i % cols.size()])))


func _picture(x: float, y: float, w: float, h: float, frame: Color, face: Color) -> void:
	b(x - w / 2.0, x + w / 2.0, y - h / 2.0, y + h / 2.0, ZB, ZB + 0.03, frame)
	f(x - w / 2.0 + 0.03, x + w / 2.0 - 0.03, y - h / 2.0 + 0.03, y + h / 2.0 - 0.03, ZB + 0.032, face)


## 蹲着、坐着的那一侧墙根
func _hall_bench() -> void:
	var o := OUT
	var z := 0.0
	for sx: float in [-0.95, 0.95]:
		b(o + sx - 0.03, o + sx + 0.03, 0.0, 0.44, z - 0.26, z + 0.20, Color("#8E979C"))
	for i in 4:
		b(o - 1.10, o + 1.10, 0.425, 0.47, z - 0.27 + i * 0.12, z - 0.17 + i * 0.12, Color("#B98B5E"))
	for y: float in [0.66, 0.84]:
		b(o - 1.10, o + 1.10, y, y + 0.12, z - 0.33, z - 0.29, Color("#B98B5E"))
	for sx: float in [-0.95, 0.95]:
		b(o + sx - 0.03, o + sx + 0.03, 0.44, 0.98, z - 0.29, z - 0.25, Color("#8E979C"))


# ---------------------------------------------------------------- 五间屋

## 老太太家：桌上那盆君子兰摔成几瓣，旁边搁着那只球
func _in_parlor() -> void:
	_table(-0.42, 0.52, 0.80, -0.36, 0.30, skin.wood)
	_chair(Vector3(1.02, 0.0, -0.30), -0.55, 0.62, Color("#8B5E3A"), 0.80)
	for i in 6:    # 摔碎的花盆
		var a := i * 1.05
		bc("c", Vector3(-0.02 + 0.15 * cos(a), 0.835, -0.05 + 0.10 * sin(a)), Vector3(0.10, 0.012, 0.07), a, 0.5, Color("#A9583C") if i % 2 else Color("#C4714E"))
	ell(Vector3(0.0, 0.83, -0.05), Vector3(0.16, 0.05, 0.11), Color("#4A3528"), 14, 6)
	for i in 8:    # 君子兰：叶子一左一右，歪着
		var side := 1.0 if i % 2 else -1.0
		var u := 0.5 + 0.12 * (i / 2)
		var y0 := 0.86 + 0.012 * i
		rod([Vector3(0.0, y0, -0.05), Vector3(0.10 * side * u, y0 + 0.10, -0.05 + 0.02 * (i / 2)), Vector3(0.26 * side * u, y0 + 0.13 - 0.02 * (i / 2), 0.0)], 0.017, Color("#4E7F45").lightened(0.03 * i), 5)
	for i in 5:
		ell(Vector3(0.03 * cos(i * 1.25), 1.06 + 0.02 * (i % 2), -0.05 + 0.03 * sin(i * 1.25)), Vector3(0.022, 0.030, 0.022), Color("#E8743A"), 8, 6)
	rod([Vector3(0.0, 0.85, -0.05), Vector3(0.0, 1.05, -0.05)], 0.010, Color("#7FA45A"), 5)
	# 球
	ell(Vector3(0.36, 0.915, 0.12), Vector3(0.115, 0.115, 0.115), Color("#E9E1CF"), 18, 12)
	for i in 5:
		var a := i * 1.257
		ell(Vector3(0.36 + 0.085 * cos(a), 0.915 + 0.085 * sin(a), 0.175), Vector3(0.034, 0.034, 0.014), Color("#35323C"), 8, 5)
	prop("tea_cabinet", Vector3(2.35, 0.0, ZB + 0.26), 0.0, 1.05)
	prop("tv_old", Vector3(-2.55, 0.0, ZB + 0.40), 0.35, 1.1)
	prop("wall_frames", Vector3(-1.55, 2.0, ZB + 0.01))
	prop("wall_clock", Vector3(1.12, 2.55, ZB + 0.02), 0.0, 1.1)
	prop("cat_sleep", Vector3(-1.75, 0.0, -0.95), 0.4, 1.2)
	prop("rug", Vector3(0.2, 0.003, 0.2), 0.0, 1.3)


func _out_parlor() -> void:
	var o := OUT
	prop("bicycle", Vector3(o - 2.35, 0.0, HALL_Z + 0.36), 0.05, 1.12)
	prop("cabbage_pile", Vector3(o + 2.0, 0.0, HALL_Z + 0.28), 0.0, 1.1)
	prop("shoe_rack", Vector3(o + 3.4, 0.0, HALL_Z + 0.22))
	f(o - 0.22, o + 0.22, 1.60, 2.04, HALL_Z - 0.008, Color("#C8302A"))   # 门上那张福字
	_fu(Vector3(o, 1.82, HALL_Z + 0.002))


func _fu(at: Vector3) -> void:
	_label("福", at, 0.0080, Color("#F0C84A"))


## 办公室：作业本堆成山，墙上一张课程表
func _in_office() -> void:
	_table(-0.55, 1.45, 0.86, -0.42, 0.34, Color("#A9764A"), true)
	_chair(Vector3(1.02, 0.0, -0.78), -0.42, 0.66, Color("#6E4A32"), 0.72)
	_papers(Vector3(-0.34, 0.86, -0.16), 11, ["#E8DDB9", "#CFE0D2", "#E8C9B4", "#D8D2E4"])
	_papers(Vector3(1.24, 0.86, 0.10), 6, ["#CFE0D2", "#E8DDB9"])
	bc("flat", Vector3(0.52, 0.867, 0.06), Vector3(0.36, 0.010, 0.26), 0.12, 0.0, Color("#FBF7EA"))     # 问一句，记一句的那张纸
	for i in 5:
		bc("flat", Vector3(0.50, 0.873, -0.02 + i * 0.036), Vector3(0.24 - 0.05 * (i % 2), 0.002, 0.006), 0.12, 0.0, Color("#7A86A8"))
	_mug(Vector3(0.12, 0.86, -0.20))
	for i in 3:    # 笔筒
		rod([Vector3(-0.02 + i * 0.012, 0.90, 0.16), Vector3(-0.04 + i * 0.03, 1.10, 0.15)], 0.007, [Color("#B8463C"), Color("#2B2A33"), Color("#2E8B7A")][i], 5)
	lathe(Vector3(-0.01, 0.86, 0.16), [[0.042, 0.0], [0.045, 0.12], [0.038, 0.12], [0.038, 0.02]], Color("#5F8F7C"), 12)
	prop("notice_board", Vector3(-1.75, 2.02, ZB + 0.02), 0.0, 1.1)
	prop("wall_clock", Vector3(1.10, 2.62, ZB + 0.02), 0.0, 1.2)
	prop("jinqi", Vector3(1.72, 1.95, ZB + 0.02), 0.0, 1.0)
	prop("jinqi", Vector3(2.45, 1.95, ZB + 0.02), 0.0, 1.0)
	prop("bookshelf", Vector3(-3.0, 0.0, ZB + 0.24), 0.0, 1.2)
	prop("bookshelf", Vector3(3.25, 0.0, ZB + 0.24), 0.0, 1.2)
	thermos(Vector3(-1.35, 0.0, ZB + 0.35), Color("#B8463C"))
	thermos(Vector3(-1.60, 0.0, ZB + 0.35), Color("#3E7F9C"))


func _out_office() -> void:
	var o := OUT
	prop("notice_board", Vector3(o - 1.95, 1.92, HALL_Z + 0.02), 0.0, 1.15)
	prop("bucket_mop", Vector3(o + 1.35, 0.0, HALL_Z + 0.28))
	b(o + 0.78, o + 1.12, 2.02, 2.24, HALL_Z, HALL_Z + 0.02, Color("#F4EEE1"))
	_label("教导处", Vector3(o + 0.95, 2.13, HALL_Z + 0.03), 0.0023, Color("#B8463C"))
	for i in 4:
		_picture_at(o + 1.75 + i * 0.62, 2.05, 0.42, 0.56, [Color("#E8DDB9"), Color("#CFE0D2"), Color("#E8C9B4"), Color("#D8D2E4")][i])


func _picture_at(x: float, y: float, w: float, h: float, face: Color) -> void:
	b(x - w / 2.0, x + w / 2.0, y - h / 2.0, y + h / 2.0, HALL_Z, HALL_Z + 0.025, Color("#8B5E3A"))
	f(x - w / 2.0 + 0.03, x + w / 2.0 - 0.03, y - h / 2.0 + 0.03, y + h / 2.0 - 0.03, HALL_Z + 0.027, face)


## 厨房：一盖帘饺子，擀面杖，剥了一半的蒜
func _in_kitchen() -> void:
	_table(-0.62, 0.92, 0.88, -0.40, 0.34, Color("#D9C3A0"))
	_chair(Vector3(1.22, 0.0, -0.40), -0.50, 0.66, Color("#A9875F"), 0.66)
	lathe(Vector3(0.10, 0.88, -0.04), [[0.0, 0.0], [0.31, 0.0], [0.31, 0.016], [0.0, 0.016]], Color("#D2B071"), 26)
	for ring: Array in [[0.24, 13], [0.155, 8], [0.07, 4]]:
		for i in int(ring[1]):
			var a := TAU * i / float(ring[1]) + float(ring[0]) * 9.0
			var c := Vector3(0.10 + cos(a) * float(ring[0]), 0.915, -0.04 + sin(a) * float(ring[0]))
			ell(c, Vector3(0.036, 0.024, 0.024), Color("#F6EFDC"), 8, 5)
			ell(c + Vector3(0, 0.017, 0), Vector3(0.036, 0.008, 0.007), Color("#E9DEC2"), 8, 4)
	ell(Vector3(0.62, 0.93, 0.02), Vector3(0.12, 0.06, 0.10), Color("#F3EAD4"), 14, 8)     # 一团面
	rod([Vector3(0.52, 0.905, 0.22), Vector3(0.86, 0.905, 0.12)], 0.021, Color("#C79A62"), 10)
	for i in 5:
		lathe(Vector3(-0.42 + (i % 3) * 0.02, 0.88 + i * 0.005, 0.12), [[0.0, 0.0], [0.055, 0.0], [0.055, 0.004], [0.0, 0.004]], Color("#F6EFDC"), 14)
	for i in 6:    # 蒜
		ell(Vector3(-0.44 + 0.055 * (i % 3), 0.905, -0.22 + 0.05 * (i / 3)), Vector3(0.026, 0.026, 0.026), Color("#F1E9EA") if i % 2 else Color("#E3D3DC"), 8, 6)
	prop("wall_kitchen", Vector3(1.75, 2.35, ZB + 0.02), 0.0, 1.15)
	prop("fridge_old", Vector3(-2.35, 0.0, ZB + 0.42), 0.1, 1.15)
	b(1.05, 3.2, 0.0, 0.90, ZB, ZB + 0.62, Color("#E4DCC8"))
	b(1.02, 3.23, 0.90, 0.95, ZB, ZB + 0.66, Color("#8A8378"))
	prop("stockpot", Vector3(2.2, 0.95, ZB + 0.32), 0.0, 1.25)
	puff(Vector3(2.2, 1.35, ZB + 0.32), 4, 0.9, 0.30)
	prop("rack_dishes", Vector3(1.45, 0.95, ZB + 0.30))
	prop("wall_clock", Vector3(-1.10, 2.45, ZB + 0.02))
	prop("basket_scallion", Vector3(-1.55, 0.0, ZB + 0.45), 0.0, 1.1)


func _out_kitchen() -> void:
	var o := OUT
	prop("wall_frames", Vector3(o - 1.75, 2.05, HALL_Z + 0.02), 0.0, 1.2)
	prop("sofa_old", Vector3(o - 2.5, 0.0, HALL_Z + 0.52))
	prop("fridge_old", Vector3(o + 1.55, 0.0, HALL_Z + 0.40), -0.05, 1.1)
	prop("coat_hooks", Vector3(o + 2.9, 1.95, HALL_Z + 0.02))


## 病房：老师坐在床沿上
func _in_ward() -> void:
	prop("hospital_bed", Vector3(1.55, 0.0, -0.62), PI, 1.12)
	b(-0.40, 0.16, 0.0, 0.74, -1.10, -0.66, Color("#EDEBE2"))       # 床头柜
	b(-0.42, 0.18, 0.74, 0.77, -1.12, -0.64, Color("#C9C2B2"))
	b(-0.34, 0.10, 0.40, 0.68, -0.66, -0.645, Color("#DAD6C8"))
	_mug(Vector3(-0.24, 0.77, -0.84), Color("#F3EFE4"), Color("#2E8B7A"))
	for i in 4:
		ell(Vector3(0.02 + 0.07 * (i % 2), 0.82 + 0.06 * (i / 3), -0.88 + 0.06 * (i % 3)), Vector3(0.045, 0.045, 0.045), Color("#C8463C") if i % 2 else Color("#D9803C"), 10, 7)
	thermos(Vector3(-0.62, 0.0, -0.95), Color("#3E7F9C"))
	prop("iv_stand", Vector3(2.30, 0.0, -1.25), 0.0, 1.2)
	prop("flowers_table", Vector3(-2.25, 0.0, ZB + 0.35), 0.0, 1.1)
	prop("curtain_mint", Vector3(2.95, 2.75, -0.9), PI / 2.0, 1.4)
	prop("health_posters", Vector3(-1.75, 2.12, ZB + 0.02), 0.0, 1.05)
	prop("wall_clock", Vector3(1.12, 2.62, ZB + 0.02), 0.0, 1.1)
	b(1.2, 3.4, 1.55, 1.68, ZB, ZB + 0.07, Color("#D8DAD2"))    # 床头那条设备带
	for i in 4:
		f(1.4 + i * 0.4, 1.5 + i * 0.4, 1.58, 1.65, ZB + 0.075, Color("#7FA8A0"))



func _out_ward() -> void:
	var o := OUT
	_hall_bench()
	prop("med_cart", Vector3(o + 2.0, 0.0, HALL_Z + 0.40), 0.0, 1.15)
	prop("health_posters", Vector3(o - 1.9, 2.05, HALL_Z + 0.02), 0.0, 1.1)
	prop("wheelchair", Vector3(o - 2.4, 0.0, HALL_Z + 0.55), 0.3, 1.1)
	thermos(Vector3(o + 1.32, 0.0, 0.0), Color("#B8463C"))
	thermos(Vector3(o + 1.54, 0.0, 0.05), Color("#3E7F9C"))
	_number("7")


## 记性门诊：一张表，一支笔
func _in_clinic() -> void:
	_table(-0.55, 1.45, 0.86, -0.42, 0.34, Color("#D9C7A2"), true)
	_chair(Vector3(1.02, 0.0, -0.78), -0.42, 0.66, Color("#5A6A78"), 0.72)
	for sx: float in [0.50, 0.10]:    # 两张表
		bc("flat", Vector3(sx, 0.867, 0.06), Vector3(0.28, 0.010, 0.36), 0.10, 0.0, Color("#FBF7EA"))
		for i in 6:
			bc("flat", Vector3(sx, 0.873, -0.07 + i * 0.045), Vector3(0.20, 0.002, 0.006), 0.10, 0.0, Color("#7A86A8"))
	# 画着十点十分的那只钟：问记性都要画一个
	lathe(Vector3(-0.32, 0.862, 0.06), [[0.0, 0.004], [0.10, 0.004], [0.10, 0.0]], Color("#FBF7EA"), 20, "flat")
	bc("flat", Vector3(-0.35, 0.869, 0.035), Vector3(0.07, 0.003, 0.008), -0.6, 0.0, Color("#2B2A33"))
	bc("flat", Vector3(-0.29, 0.869, 0.03), Vector3(0.09, 0.003, 0.008), 0.6, 0.0, Color("#2B2A33"))
	prop("desk_stuff", Vector3(1.05, 0.86, -0.22), 0.0, 0.9)
	prop("health_posters", Vector3(-1.75, 2.10, ZB + 0.02), 0.0, 1.05)
	prop("wall_clock", Vector3(1.12, 2.62, ZB + 0.02), 0.0, 1.2)
	prop("water_cooler", Vector3(-1.45, 0.0, ZB + 0.32), 0.0, 1.15)
	prop("monstera", Vector3(-2.75, 0.0, ZB + 0.40), 0.0, 1.2)
	prop("bookshelf", Vector3(2.55, 0.0, ZB + 0.24), 0.0, 1.2)


func _out_clinic() -> void:
	var o := OUT
	_hall_bench()
	prop("health_posters", Vector3(o - 1.9, 2.05, HALL_Z + 0.02), 0.0, 1.1)
	prop("monstera", Vector3(o + 2.0, 0.0, HALL_Z + 0.40), 0.0, 1.15)
	prop("water_cooler", Vector3(o - 1.75, 0.0, HALL_Z + 0.30), 0.0, 1.1)
	_number("记忆门诊")


func _number(s: String) -> void:
	var o := OUT
	b(o + 0.74, o + 1.42, 2.02, 2.24, HALL_Z, HALL_Z + 0.02, Color("#3E8F86"))
	_label(s, Vector3(o + 1.08, 2.13, HALL_Z + 0.03), 0.0034, Color("#F4EEE1"))
