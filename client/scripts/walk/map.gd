extends RefCounted
## 能自由走的那一小块城（灰盒子）：哪儿是路、哪儿是河、哪儿是房子，全从一张总平面图来，不摆场景文件。
## 图是 data/walk/plan.json，六个年代共用那一份（设计线程出的「样板总平面」，原样抄过来，别在这儿改）：
## 点、路和路宽、37 栋楼的外框和檐口高、墙、栏杆、远远看得见的六样。这里只添图上没有的：哪儿能翻、摆着什么、哪儿补一截墙。
## 图上 x 往东、y 往北，单位米；进了 3D 是 (x, 高, -y)。

const FILE := "res://data/walk/plan.json"

## 图上几处拐角没封口，走得出去：补上 [从, 到, 多高]
const EXTRA := [
	[Vector2(-30.6, 23.6), Vector2(-30.6, 18.0), 2.8], [Vector2(-30.6, 18.0), Vector2(-29.1, 18.0), 2.8], [Vector2(18.54, 15.64), Vector2(21.4, 14.5), 2.8],
	[Vector2(20.76, 22.09), Vector2(21.4, 21.9), 2.8], [Vector2(-65.58, -22.47), Vector2(-67.6, -22.2), 2.8], [Vector2(-69.7, -33.0), Vector2(-69.7, -40.6), 2.8],
	[Vector2(-65.9, -58.7), Vector2(-62.0, -58.7), 2.8], [Vector2(-46.65, -42.4), Vector2(-46.65, -47.0), 1.0], [Vector2(-43.35, -42.4), Vector2(-43.35, -47.0), 1.0],
	[Vector2(-58.55, 47.2), Vector2(-58.55, 46.2), 2.8], [Vector2(-55.45, 47.2), Vector2(-55.45, 46.2), 2.0]]
const EXTRA_RAILS := [[Vector2(-65.2, -17.19), Vector2(-67.6, -17.0)], [Vector2(0.5, 8.6), Vector2(0.5, -16.7)], [Vector2(5.5, 8.6), Vector2(5.5, -16.7)]]
## 路以外走得到的地方
const OPEN := {"院子": Rect2(-63.0, 51.0, 12.0, 13.0), "花园": Rect2(-61.8, -61.8, 30.2, 14.6)}
const RIVER := Rect2(-200.0, -16.6, 420.0, 25.0)
const BOUNDS := Rect2(-72.0, -76.0, 98.0, 148.0)
const BRIDGE := Rect2(0.5, -17.0, 5.0, 26.0)
const WATER_Y := -2.3

## 房顶：[哪一片, 多高]。天桥搭在头两片当中，底下净高三米
const ROOFS := {"平房顶": [Rect2(-40.0, 43.0, 9.1, 7.2), 3.1], "天桥": [Rect2(-30.9, 43.9, 6.6, 2.2), 3.1], "小楼顶": [Rect2(-24.3, 39.6, 14.8, 9.4), 6.2], "楼顶": [Rect2(-11.0, 28.6, 18.4, 11.0), 9.3]}

## 只在这几处翻、钻、爬。a、b 是两头站的地方（x, 高, y）；h 墙头多高；need 2 要旁边有人搭把手；ages 哪几个岁数过得去；back 能不能倒着走
const YOUNG := ["childhood", "young"]
const CLIMBS := [
	{"id": "河边矮墙", "kind": "low", "a": Vector3(-48.3, 0, -22.5), "b": Vector3(-48.3, 0, -24.9), "h": 1.2, "need": 1, "ages": YOUNG, "back": true, "say": "翻过去", "cant": "翻不动了"},
	{"id": "路边矮墙", "kind": "low", "a": Vector3(-48.2, 0, -33.8), "b": Vector3(-48.2, 0, -36.3), "h": 1.6, "need": 1, "ages": YOUNG, "back": true, "say": "翻过去", "cant": "翻不动了"},
	{"id": "墙洞", "kind": "hole", "a": Vector3(-60.8, 0, -56.85), "b": Vector3(-63.2, 0, -56.85), "h": 0.95, "need": 1, "ages": ["childhood"], "back": true, "say": "钻过去", "cant": "大人钻不过"},
	{"id": "高墙", "kind": "high", "a": Vector3(-41.3, 0, 47.3), "b": Vector3(-39.2, 3.1, 47.3), "h": 3.1, "need": 2, "ages": YOUNG, "back": true, "say": "搭人梯上去", "cant": "翻不动了"},
	{"id": "铁梯", "kind": "ladder", "a": Vector3(-24.9, 3.1, 45.0), "b": Vector3(-23.4, 6.2, 45.0), "h": 6.2, "need": 1, "ages": YOUNG, "back": true, "say": "爬梯子", "cant": "腿脚不行了"},
	{"id": "楼顶铁梯", "kind": "ladder", "a": Vector3(-10.2, 6.2, 40.3), "b": Vector3(-10.2, 9.3, 38.6), "h": 9.3, "need": 1, "ages": YOUNG, "back": true, "say": "爬梯子", "cant": "腿脚不行了"},
	{"id": "楼梯间", "kind": "stairs", "a": Vector3(3.3, 9.3, 36.0), "b": Vector3(3.0, 0, 27.4), "h": 9.3, "need": 1, "ages": ["childhood", "young", "old"], "back": true, "say": "走楼梯", "cant": ""},
]

## 栏杆那一处：河沿上隔出来的一条窄道，人从竖条后头走。镜头从街这边看过去
const FENCE := {"from": Vector2(-24.0, 9.95), "to": Vector2(-4.0, 9.95), "walk_from": Vector2(-23.0, 9.25), "walk_to": Vector2(-5.0, 9.25), "eye": Vector3(-14.0, 1.7, 12.9),
	"eye_a": Vector2(-16.6, 9.25), "eye_b": Vector2(-11.4, 9.25)}

const HOME := {"mei": Vector2(-57.0, 56.0), "qing": Vector2(-45.0, -54.0)}
## 摆着的东西：[在哪, 多大（宽 高 深）, 颜色, 多高的地面上]
const THINGS := [
	[Vector2(-55.0, 61.6), Vector3(1.2, 1.0, 1.2), "#7d8a86", 0.0],            # 水缸
	[Vector2(-28.0, 54.2), Vector3(0.45, 2.6, 0.45), "#c06a62", 0.0],          # 转筒
	[Vector2(-25.0, 23.7), Vector3(1.5, 1.2, 0.8), "#6e5a50", 0.0],            # 早点铺的锅台
	[Vector2(-14.6, 26.9), Vector3(1.9, 1.15, 0.9), "#8fb0b5", 0.0],           # 冰柜
	[Vector2(-1.6, 27.2), Vector3(1.0, 0.8, 1.0), "#a5825f", 0.0],             # 下棋的石桌
	[Vector2(20.3, 19.4), Vector3(0.6, 1.0, 1.8), "#5f7f8a", 0.0],             # 自行车
	[Vector2(-28.2, 9.4), Vector3(0.5, 0.45, 0.5), "#8a7a5a", 0.0],            # 钓鱼的桶
	[Vector2(-23.0, -21.0), Vector3(0.9, 1.8, 0.5), "#cbb48a", 0.0],           # 画架
	[Vector2(-41.5, -59.3), Vector3(3.2, 0.6, 3.2), "#b9b2a6", 0.0], [Vector2(-41.5, -59.3), Vector3(0.7, 2.2, 0.7), "#b9b2a6", 0.0],   # 喷泉
	[Vector2(-42.0, 50.6), Vector3(1.4, 0.7, 0.8), "#a5825f", 0.0],            # 死胡同底的木箱
	[Vector2(3.3, 37.9), Vector3(4.2, 2.6, 2.6), "#c6a596", 9.3],              # 楼梯间
	[Vector2(-2.4, 38.3), Vector3(3.0, 2.2, 1.9), "#8fa79a", 9.3],             # 水箱
	[Vector2(4.4, 32.2), Vector3(3.4, 0.9, 1.1), "#7c5a46", 9.3],              # 旧沙发
	[Vector2(-9.2, 30.4), Vector3(2.6, 1.7, 2.0), "#a5825f", 9.3]]             # 鸽棚
const SHEETS := [[-5.2, 34.7], [-2.9, 34.7], [-0.6, 34.7], [-5.2, 33.0], [-2.9, 33.0], [-0.6, 33.0], [-5.2, 31.3], [-2.9, 31.3], [-0.6, 31.3]]
## 沿路种的：[从, 到, 走多远, 偏多少（正的在左手）]。梧桐让开两家对望的那条缝
const TREES := [["梧桐路口", "梧桐路", 5.0, 2.9], ["梧桐路口", "梧桐路", 11.0, -2.9], ["梧桐路口", "梧桐路", 16.0, 2.9], ["背街", "梧桐路", 5.0, -2.9], ["背街", "梧桐路", 11.0, 2.9], ["桥南头", "南河沿", 15.0, -1.9], ["南河沿", "小码头", 14.0, -1.9]]
const LAMPS := [["早点铺", "小卖部", 6.0, -2.8], ["小卖部", "三号楼门口", 6.0, 2.8], ["楼东口", "自行车铺", 3.0, -2.8], ["胡同东口", "老街理发馆", 7.0, -1.6], ["胡同口", "胡同中", 7.0, 1.1], ["老街理发馆", "老街拐弯", 8.0, -2.1],
	["老街拐弯", "老楼后身", 9.0, -2.1], ["老楼后身", "楼东口", 14.0, 1.9], ["三号楼门口", "桥北头", 7.0, 2.1], ["桥南头", "南河沿", 7.0, 2.1], ["南河沿", "小码头", 26.0, 2.1], ["梧桐路口", "梧桐路", 8.0, 2.9], ["背街", "梧桐路", 8.0, 2.9], ["背街", "小码头", 9.0, 1.1], ["墙洞", "背街", 9.0, -1.1]]

static var plan := {}
static var P := {}
static var ROADS: Array = []      ## [从, 到, 多宽]


static func _static_init() -> void:
	plan = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	for k: String in plan["点"]:
		P[k] = _v(plan["点"][k])
	for r: Dictionary in plan["路"]:
		ROADS.append([r["从"], r["到"], float(r["宽"])])


static func _v(a: Array) -> Vector2:
	return Vector2(a[0], a[1])


static func to3(p: Vector2, h := 0.0) -> Vector3:
	return Vector3(p.x, h, -p.y)


static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x, -p.z)


static func length() -> float:
	var out := 0.0
	for r: Array in ROADS:
		out += (P[r[0]] as Vector2).distance_to(P[r[1]])
	return out


static func off_road(p: Vector2, r: Array) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, P[r[0]], P[r[1]])) - float(r[2]) * 0.5


static func on_ground(p: Vector2) -> bool:
	for r: Array in ROADS:
		if off_road(p, r) < 0.0:
			return true
	return OPEN.values().any(func(q: Rect2) -> bool: return q.has_point(p))


## 楼：[{at 中心, size 宽深, yaw 转多少, h 檐口, roof 平洋楼, name}]
static func houses() -> Array:
	var out := []
	for b: Dictionary in plan["楼"]:
		var q: Array = (b["外框"] as Array).map(_v)
		var u: Vector2 = q[1] - q[0]
		out.append({"at": (q[0] + q[2]) * 0.5, "size": Vector2(u.length(), (q[2] - q[1]).length()), "yaw": u.angle(), "h": float(b["檐口高"]), "roof": b["屋顶"], "name": b["名"]})
	return out


## 墙：[从, 到, 多高]
static func walls() -> Array:
	return (plan["墙"] as Array).map(func(w: Dictionary) -> Array: return [_v(w["从"]), _v(w["到"]), float(w["高"])]) + EXTRA


static func rails() -> Array:
	return (plan["栏杆"] as Array).map(func(w: Dictionary) -> Array: return [_v(w["从"]), _v(w["到"])]) + EXTRA_RAILS


## 远远看得见的：[名字, 在哪, 顶多高]
static func tall() -> Array:
	var out := []
	for k: String in plan["高地标"]:
		var q: Dictionary = plan["高地标"][k]
		out.append([k, Vector2(q.x, q.y), float(q["顶高"])])
	return out


## 沿路量出来的一个点
static func beside(q: Array) -> Vector2:
	var a: Vector2 = P[q[0]]
	var u := ((P[q[1]] as Vector2) - a).normalized()
	return a + u * float(q[2]) + Vector2(-u.y, u.x) * float(q[3])
