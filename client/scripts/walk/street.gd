extends "res://scripts/town3d/town3d.gd"
## 画好的街（docs/TOWN3D.md）接进试走：整片照 town3d 搭，这里只添走路要用、那边没有的几样：
## 能上去走的两片房顶做成平的，翻墙的口子、梯子、天桥、栏杆那一处、胡同和河南边的零碎。
## 这些东西多大、在哪听 city.gd 的（city.kept），碰撞也在那边，两边不会一个有一个没有。

const Map := preload("res://scripts/walk/map.gd")

const Crowd := preload("res://scripts/town3d/town_folk.gd")
const TRUNKS := [Vector2(-9.9, 27.9), Vector2(-11.2, 18.6), Vector2(8.6, 19.1), Vector2(-30.9, 27.2)]      ## 门前街那几棵树，那边没给挡人的盒子

const CLOSER := 0.78          ## 小东西多远以外不画：照那边的打个折

var roads: Array = []         ## 这一块的路、框：搭的时候可能在后台，那会儿 Map 说的还是人站着的那一块，先抄一份
var reach := Rect2()
var dated := "old"             ## 哪个年代的样子（Map.look_of）
var kept: Array = []          ## [正中, 多大, 颜色, 转多少, 料]：city.gd 记下来的


## 在一座搭好的 city 上铺街
static func lay(city: Node3D, as_of := "old") -> Node3D:
	var s := plan_for(city, as_of)
	city.add_sibling(s)
	s.build_town("summer")
	s.tell(city)
	return s


## 还没搭的一条街，要问 Map 的都先抄好。这时 Map.area 得是它那一块
static func plan_for(city: Node3D, as_of := "old") -> Node3D:
	var s: Node3D = new()
	s.dated = as_of
	s.era = as_of           # 画街那边（town_kit.gd）照它挑字、灯、料
	s.kept = city.kept
	s.area = Map.area
	s.roads = Map.ROADS.duplicate(true)
	s.reach = Map.BOUNDS.grow(Map.SEEN)
	return s


## 摆着的、站着的都告诉 city，寻路才算得对
func tell(city: Node3D) -> void:
	var folk := Crowd.who(area).map(func(w: Array) -> Array: return [Map.to3(Vector2(w[3][0], w[3][1])), Vector2(0.35, 0.35), 0.0, 1.6])
	city.settle(solids + folk)
	city.eaves(roofs + cloths)
	posts = trunks.map(func(q: Array) -> Array: return [q[0].origin, q[1]])
	for s: Array in solids:        # 灯杆、电线杆也是细高的一根；树自己带的那个盒子比树干胖，不重记
		if maxf(s[1].x, s[1].y) < 0.3 and s[3] > 1.9 and not posts.any(func(q: Array) -> bool: return Vector2(q[0].x - s[0].x, q[0].z - s[0].z).length() < 0.6):
			posts.append([s[0], maxf(s[1].x, s[1].y)])


## 树干也记一笔：[立在哪, 多粗]。人站在树后头，镜头得知道往哪边让（follow_cam.gd）
var trunks: Array = []
var posts: Array = []         ## 树干和灯杆，铺完街才有

func tree(at_: Vector3, trunk_h: float, top: float, wide: float, kind := "huai", rich := 1.0) -> void:
	super(at_, trunk_h, top, wide, kind, rich)
	trunks.append([frame * Transform3D(Basis(), at_), 0.10 + wide * 0.055])


func willow(at_: Vector3, s := 1.0, to := Vector3.ZERO, clear := 2.3) -> void:
	super(at_, s, to, clear)
	trunks.append([frame * Transform3D(Basis(), at_), 0.17 * s])


func plane_tree(p: Vector3, fork_h: float, top: float, wide: float, lean := Vector3.ZERO, rich := 1.0) -> void:
	super(p, fork_h, top, wide, lean, rich)
	trunks.append([frame * Transform3D(Basis(), p), 0.16 + wide * 0.042])


## 画街那边搭的每一面坡顶都记一笔：[摆在哪, 脊两头和两道檐的六个角]。只给镜头挡路用
var roofs: Array = []
var cloths: Array = []

func pitched(length: float, depth: float, h: float, rise: float, key := "oldbrick", o := 0.42, tile := "rooftile", ribs := true) -> void:
	super(length, depth, h, rise, key, o, tile, ribs)
	var x := length * 0.5 + 0.10
	var low := h - 0.06 - o * rise / (depth * 0.5)
	var z := depth * 0.5 + o
	roofs.append([frame, [Vector3(-x, h + rise, 0), Vector3(x, h + rise, 0), Vector3(-x, low, z), Vector3(x, low, z), Vector3(-x, low, -z), Vector3(x, low, -z)]])


## 摊子上的大伞也一样，不然镜头绕到伞后头，一块布糊满屏。太低的不算：人站在跟前，头顶着它，镜头哪儿也退不出去
func _umbrella(p: Vector3, h: float, rad: float, cols: Array) -> void:
	super(p, h, rad, cols)
	_cloth(p, h, h - 0.56, range(8).map(func(i: int) -> Vector3: return Vector3(cos(TAU * i / 8.0), 0.0, sin(TAU * i / 8.0)) * rad))


func big_umbrella(p: Vector3, half: float, h: float, cols: Array, yaw := 0.0, drop := 0.52) -> void:
	super(p, half, h, cols, yaw, drop)
	_cloth(p, h, h - drop - 0.16, range(4).map(func(i: int) -> Vector3: return Basis(Vector3.UP, yaw + PI * 0.5 * i) * Vector3(half, 0.0, half)))


func _cloth(p: Vector3, top: float, low: float, rim: Array) -> void:
	if (frame * (p + Vector3.UP * low)).y > 2.0:
		cloths.append([frame, [p + Vector3.UP * top] + rim.map(func(v: Vector3) -> Vector3: return p + v + Vector3.UP * low)])


func build_town(season := "summer") -> void:
	super.build_town(season)
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mi.visibility_range_end > 0.0:          # 那边的远近是给一个人站着看的；这边两个人、镜头又高，收近一点，描边到 22 米本来就淡没了
			mi.visibility_range_end *= CLOSER


func _blocks() -> void:
	var all: Array = P0["楼"]
	var flat := all.filter(func(one: Dictionary) -> bool: return "能走" in str(one["名"]))
	P0["楼"] = all.filter(func(one: Dictionary) -> bool: return not one in flat)
	super._blocks()
	P0["楼"] = all
	for i in flat.size():
		var s := lot(flat[i])
		at(s.at, s.yaw, func() -> void:
			for k in 4:
				side(s.long, s.deep, k, func(w: float) -> void:
					if float(s.h) < 4.0:
						face(w, s.h, "oldbrick", plain(s.long, s.deep, i + 3)[k], true, false)
						return
					var it: Array = []
					var n := maxi(1, int(w / 2.5))
					for f in 2:
						for j in n:
							if k == 3 and f == 1 and absi(j * 2 - n + 1) < 2:
								continue           # 西头当中那根铁梯贴着墙上去，后头不开窗
							it.append(["win", (float(j) + 0.5 - n * 0.5) * w / n, 1.05 + f * 3.1, 1.15, 1.45, FRAMES[f % 4]])
					face(w, s.h, "lime", it, true, false)
					bx("stone", -w * 0.5, w * 0.5, 3.0, 3.12, 0.0, 0.07))
			bx("cellar", -s.long * 0.5 + 0.26, s.long * 0.5 - 0.26, 0.0, s.h - 0.03, -s.deep * 0.5 + 0.26, s.deep * 0.5 - 0.26))


func _mural() -> void:
	super._mural()
	at(Vector3.ZERO, 0.0, func() -> void:
		for q: Array in kept:
			bc(q[4], q[0], q[1], q[3], 0.0, q[2] if q[4] == "c" else Color.WHITE))
	for q: Vector2 in (TRUNKS if area == "hepan" else []):
		solid(q.x - 0.24, q.x + 0.24, -q.y - 0.24, -q.y + 0.24, 3.0)
	for q: Dictionary in Map.plan["车站"]:
		if q["块"] == area and q["方式"] != "地铁" and not (q["id"] in posted):      # 画好的块自己立了牌子、搭了地铁口，这儿不再立；站还在，照样坐得了车
			_stop(q)
	for q: Array in Map.TREES:
		if not Map.dressed(Map.beside(q)) and reach.has_point(Map.beside(q)):
			var p := Map.beside(q)
			tree(Map.to3(p), 2.6, 7.0, 2.7, "huai", 0.7)
	for q: Array in Map.LAMPS:
		var p := Map.beside(q)
		if not Map.dressed(p) and reach.has_point(p):
			var a: Vector2 = Map.P[q[0]]
			var c := Geometry2D.get_closest_point_to_segment_uncapped(p, a, Map.P[q[1]]) - p      # 灯头朝路当中
			street_light(Map.to3(p), atan2(c.x, -c.y), 4.6, false)


## 站牌、码头的牌子：走到跟前能坐车。牌子朝着最近的路
func _stop(q: Dictionary) -> void:
	var here := Vector2(q.x, q.y)
	var road := here
	var d := INF
	for r: Array in roads:
		var c := Geometry2D.get_closest_point_to_segment(here, Map.P[r[0]], Map.P[r[1]])
		if c.distance_to(here) < d:
			d = c.distance_to(here)
			road = c
	var to := road - here if d > 0.1 else Vector2(0, -1)
	var way: String = q["方式"]
	var col := {"公交": Color("#0f8f80"), "渡船": Color("#2d6ea8")}.get(way, Color("#4b4854")) as Color
	at(Map.to3(here), atan2(to.x, -to.y), func() -> void:
		bx("c", -0.04, 0.04, 0.0, 2.75, -0.04, 0.04, Color("#3c4247"))
		bx("c", -0.16, 0.16, 0.0, 0.10, -0.16, 0.16, Color("#3c4247"))
		bx("c", -0.52, 0.52, 2.06, 2.72, 0.05, 0.10, col)
		bx("c", -0.52, 0.52, 1.52, 2.02, 0.05, 0.09, Color("#f4eee1"))
		words(way, Vector3(0.0, 2.39, 0.115), 0.0042, Color("#fffdf8"), 46.0)
		words(str(q["名"]), Vector3(0.0, 1.77, 0.105), 0.0030, Color("#2b2a33"), 26.0))
	solid(here.x - 0.18, here.x + 0.18, -here.y - 0.18, -here.y + 0.18, 2.6)
