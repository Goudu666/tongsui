extends "res://scripts/town3d/town3d.gd"
## 画好的街（docs/TOWN3D.md）接进试走：整片照 town3d 搭，这里只添走路要用、那边没有的几样：
## 能上去走的两片房顶做成平的，翻墙的口子、梯子、天桥、栏杆那一处、胡同和河南边的零碎。
## 这些东西多大、在哪听 city.gd 的（city.kept），碰撞也在那边，两边不会一个有一个没有。

const Map := preload("res://scripts/walk/map.gd")

const Crowd := preload("res://scripts/town3d/town_folk.gd")
const TRUNKS := [Vector2(-9.9, 27.9), Vector2(-11.2, 18.6), Vector2(8.6, 19.1), Vector2(-30.9, 27.2)]      ## 门前街那几棵树，那边没给挡人的盒子

const CLOSER := 0.78          ## 小东西多远以外不画：照那边的打个折

var kept: Array = []          ## [正中, 多大, 颜色, 转多少, 料]：city.gd 记下来的


## 在一座搭好的 city 上铺街：摆着的、站着的都告诉它，寻路才算得对
static func lay(city: Node3D) -> Node3D:
	var s: Node3D = new()
	s.kept = city.kept
	s.area = Map.area
	city.add_sibling(s)
	s.build_town("summer")
	var posts := [] if Map.area != "hepan" else Crowd.WHO.map(func(w: Array) -> Array: return [Map.to3(Vector2(w[3][0], w[3][1])), Vector2(0.35, 0.35), 0.0, 1.6])
	city.settle(s.solids + posts)
	return s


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
	for q: Array in Map.TREES:
		if not Map.dressed(Map.beside(q)) and Map.near(Map.beside(q)):
			var p := Map.beside(q)
			tree(Map.to3(p), 2.6, 7.0, 2.7, "huai", 0.7)
	for q: Array in Map.LAMPS:
		var p := Map.beside(q)
		if not Map.dressed(p) and Map.near(p):
			var a: Vector2 = Map.P[q[0]]
			var c := Geometry2D.get_closest_point_to_segment_uncapped(p, a, Map.P[q[1]]) - p      # 灯头朝路当中
			street_light(Map.to3(p), atan2(c.x, -c.y), 4.6, false)
