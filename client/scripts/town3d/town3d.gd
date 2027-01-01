extends "res://scripts/town3d/town_dike.gd"
## 能四面走的城（docs/TOWN3D.md）：一次搭一块，搭哪块由 area 定。底子在 town_base.gd，每块细搭的写在各自的脚本里，这里只管挑。
##   var town := Town.new(); town.area = "hepan"; 父节点.add_child(town); town.build_town("spring")
##   每帧 town.walk_to(delta, 主角脚下)；镜头能退多远 town.room_for(…)；走不过去的东西在 town.solids。天和光归 town_air3d.gd

## 每块自己细搭的楼。没写的先是大块
const MINE := {
	"hepan": ["正房", "西屋", "东屋", "倒座", "早点铺", "小卖部", "三号楼", "粮店", "裁缝铺", "修鞋铺", "自行车铺", "茶社", "理发馆", "杂货", "照相馆", "澡堂"],
	"yangfang": ["洋房", "河沿铺子", "船工房", "书店", "汽车房", "小洋楼"],
	"xuexiao": ["小学教学楼", "文具店", "小人书铺", "冷饮店", "家属楼", "小院正房", "租书铺", "烤红薯的", "自己的店（左）", "自己的店（右）", "游戏厅", "网吧", "小饭馆", "理发店", "琴行", "旧货店", "中学教学楼", "车棚"],
	"zhongxin": ["电影院", "图书馆", "百货大楼", "商场", "河口饭店", "拐角洋行", "洋房"],
	"laochang": ["老厂车间", "老厂办公楼", "筒子楼", "火车站"],
	"dayuan": ["写字楼", "医院", "邮局", "夜市排档", "大院一号楼", "大院二号楼", "大院车库"],
	"zaoshi": ["戏台", "酱菜铺", "鸡蛋铺", "小吃铺", "豆腐坊", "批发大棚"],
	"gongyuan": [],      # 没有楼，湖、堤、门都自己搭
}
## 里头掏空了、看得进去的铺面朝哪
const HOLLOW := {
	"hepan": {"早点铺": 1, "小卖部": 1, "粮店": -1, "裁缝铺": -1, "修鞋铺": -1, "自行车铺": 1, "理发馆": 1, "杂货": 1, "照相馆": 1, "澡堂": 1},
	"yangfang": {"河沿铺子": 1, "船工房": 1, "汽车房": 1, "书店": -1},
	"xuexiao": {"文具店": 1, "小人书铺": 1, "冷饮店": 1, "租书铺": 1, "烤红薯的": 1, "自己的店（左）": -1, "自己的店（右）": -1, "游戏厅": -1, "网吧": -1, "小饭馆": -1, "理发店": -1, "琴行": -1, "旧货店": -1, "小学教学楼": -1},
	"zhongxin": {"电影院": -1, "图书馆": -1, "百货大楼": -1, "商场": 1, "拐角洋行": 1, "河口饭店": -1},
	"laochang": {"老厂车间": 1, "筒子楼": -1, "火车站": -2},
	"dayuan": {"写字楼": 1, "医院": -1, "邮局": 1, "夜市排档": 1, "大院一号楼": -1, "大院车库": 2},
	"zaoshi": {"戏台": 1, "酱菜铺": -1, "鸡蛋铺": -1, "小吃铺": -1, "豆腐坊": -1},
}


func mine() -> Array:
	return MINE.get(area, [])

func hollow() -> Dictionary:
	return HOLLOW.get(area, {})

func own_wall(w: Dictionary) -> bool:
	match area:
		"hepan": return absf(float(w["从"][0]) - 8.66) <= 0.01 or absf(float(w["从"][0]) - 10.08) < 0.01 or in_lane(w) or in_old(w) or in_bank(w)
		"zaoshi": return absf(float(w["从"][0]) + 89.43) < 0.01 and float(w["从"][1]) > 57.0 or absf(float(w["从"][0]) + 45.73) < 0.01      # 收废品那面墙，贴着字；北河沿画着画的那面
		"xuexiao": return in_school(w) or in_avenue(w)
		"zhongxin": return in_square(w) or in_store(w) or in_hotel(w)
		"laochang": return in_works(w) or in_station(w) or absf(float(w["从"][0]) - 106.35) < 0.01
		"dayuan": return in_compound(w) or in_cross(w)
	return false

func wall_gap(w: Dictionary) -> Array:
	if area == "laochang" and in_station(w):      # 站前广场的铁栏杆、站台的木栅栏都自己搭
		return [0.0, 99.0]
	if area == "dayuan":      # 医院的矮花墙自己搭；邮局的柜台嵌在街墙里
		if float(w["高"]) < 1.5:
			return [0.0, 99.0]
		if absf(float(w["从"][0]) - 50.96) < 0.01 and absf(float(w["到"][0]) - 62.92) < 0.01:
			return [1.95, 11.6]
	return [4.35, 9.45] if area == "xuexiao" and absf(float(w["从"][0]) - 89.79) < 0.01 and absf(float(w["到"][0]) - 106.84) < 0.01 else []

## 修鞋铺东边那间小平房在门前街里一起搭了
func skip(one: Dictionary) -> bool:
	if area == "xuexiao":      # 茶社隔着口子，这头也细搭
		return str(one["名"]) == "茶社"
	return area == "hepan" and (lot(one).at as Vector3).distance_to(pt([9.2, 15.7])) < 0.5

func hub() -> Vector3:
	return Vector3(-20.0, 0.0, 6.0) if area == "hepan" else super.hub()


func dress() -> void:
	match area:
		"hepan":
			as_was(yard)
			street()
			as_was(lane)
			old_street()
			bank()
		"yangfang":
			yangfang()
		"zaoshi":
			fair()
			market()
		"gongyuan":
			lake()
			park()
			dike()
		"xuexiao":
			at(Vector3.ZERO, 0.0, school)
			at(Vector3.ZERO, 0.0, avenue)
		"zhongxin":
			at(Vector3.ZERO, 0.0, square)
			at(Vector3.ZERO, 0.0, store)
			at(Vector3.ZERO, 0.0, hotel)
		"laochang":
			at(Vector3.ZERO, 0.0, works)
			at(Vector3.ZERO, 0.0, tongzi)
			at(Vector3.ZERO, 0.0, station)
		"dayuan":
			at(Vector3.ZERO, 0.0, compound)
			at(Vector3.ZERO, 0.0, cross)
	_mouths()
	_mural()


## 街东头那堵长墙：小学生画的一面画，两个小孩牵着手，一个青一个梅
func _mural() -> void:
	if area != "hepan":
		return
	var a := pt([8.66, 19.87])
	var c := pt([18.54, 15.64])
	at((a + c) * 0.5, atan2(-(c - a).z, (c - a).x) + PI, func() -> void:
		var z := 0.13
		var sky := Color("#a9d2dc")
		bx("lime", -3.6, 3.6, 0.55, 2.35, z - 0.02, z)
		bx("flat", -3.5, 3.5, 0.65, 2.25, z, z + 0.004, sky)
		var hill := func(x0: float, x1: float, h: float, col: Color, lift: float) -> void:
			var poly: Array = [Vector2(x0, 0.65)]
			for k in 13:
				var u := k / 12.0
				poly.append(Vector2(lerpf(x0, x1, u), 0.65 + h * sin(PI * u)))
			poly.append(Vector2(x1, 0.65))
			prism(poly, z + lift, z + lift + 0.003, col, Transform3D.IDENTITY, "flat")
		hill.call(-3.5, 0.9, 0.75, Color("#8fbf8a"), 0.004)
		hill.call(-0.9, 3.5, 0.58, Color("#6fae8c"), 0.007)
		var dot := func(x: float, y: float, rad: float, col: Color, lift: float) -> void:
			prism(arc(x, y, rad, rad, 18, 0.0, TAU - 0.35), z + lift, z + lift + 0.003, col, Transform3D.IDENTITY, "flat")
		dot.call(2.5, 1.80, 0.27, Color("#f2b13e"), 0.006)
		for k in 10:
			var g := TAU * k / 10.0
			r(Vector3(2.5 + cos(g) * 0.40, 1.80 + sin(g) * 0.40, z + 0.008), Vector3(0.15, 0.045, 0.003), 0.0, 0.0, g, Color("#f2b13e"), "flat")
		for q: Array in [[-2.5, 1.95], [-0.4, 2.02], [1.2, 1.88]]:
			for k in 3:
				dot.call(float(q[0]) + (k - 1) * 0.17, float(q[1]) + (0.05 if k == 1 else 0.0), 0.13, Color("#f6f2e6"), 0.006 + 0.001 * k)
		# 房子、树
		bx("flat", -2.95, -2.15, 1.05, 1.50, z + 0.010, z + 0.013, Color("#e8c07a"))
		prism([Vector2(-3.05, 1.50), Vector2(-2.05, 1.50), Vector2(-2.55, 1.88)], z + 0.010, z + 0.013, Color("#c9473c"), Transform3D.IDENTITY, "flat")
		bx("flat", -2.66, -2.44, 1.05, 1.36, z + 0.013, z + 0.016, Color("#7a4a34"))
		bx("flat", 1.52, 1.62, 0.95, 1.35, z + 0.010, z + 0.013, Color("#7a4a34"))
		dot.call(1.57, 1.55, 0.30, Color("#3f8573"), 0.012)
		# 两个小孩
		for s: float in [-1.0, 1.0]:
			var x := -0.15 + s * 0.27
			var col := Color("#2E8B7A") if s < 0.0 else Color("#D9485F")
			prism([Vector2(x - 0.10, 1.38), Vector2(x + 0.10, 1.38), Vector2(x + 0.19, 0.98), Vector2(x - 0.19, 0.98)], z + 0.014, z + 0.017, col, Transform3D.IDENTITY, "flat")
			dot.call(x, 1.49, 0.125, Color("#f0c9a4"), 0.016)
			prism(arc(x, 1.51, 0.135, 0.125, 12, 0.0, PI), z + 0.019, z + 0.022, Color("#3a2a28"), Transform3D.IDENTITY, "flat")
			for e: float in [-0.07, 0.07]:
				bx("flat", x + e - 0.022, x + e + 0.022, 0.76, 0.98, z + 0.014, z + 0.017, Color("#f0c9a4"))
				bx("flat", x + e * 0.6 - 0.010, x + e * 0.6 + 0.010, 1.46, 1.49, z + 0.022, z + 0.024, Color("#2b2a33"))
			r(Vector3(x - s * 0.17, 1.20, z + 0.018), Vector3(0.24, 0.045, 0.003), 0.0, 0.0, s * 0.5, Color("#f0c9a4"), "flat")
			r(Vector3(x + s * 0.20, 1.28, z + 0.018), Vector3(0.22, 0.045, 0.003), 0.0, 0.0, s * 0.6, Color("#f0c9a4"), "flat")
		for k in 11:      # 底下一溜小花
			dot.call(-3.2 + k * 0.62, 0.78 + 0.05 * (k % 3), 0.055, [Color("#d9626f"), Color("#f2c84e"), Color("#f6f2e6")][k % 3], 0.012)
		prop("pots_row", Vector3(3.0, 0, 0.42), 0.0, 1.0)
		prop("stool", Vector3(-2.9, 0, 0.6), 0.3))
