extends RefCounted
## 能自由走的城（灰盒子）：哪儿是路、哪儿是河、哪儿是房子，全从一张总平面图来，不摆场景文件。
## 图是 data/walk/plan.json，六个年代共用那一份（设计线程出的「全城总平面」，原样抄过来，别在这儿改）：
## 点、路和路宽、94 栋楼的外框和檐口高、墙、栏杆、河、空场、145 处地点、远远看得见的八样。这里只添图上没有的：哪儿能翻、摆着什么。
## 街是一批一批铺的：铺好了的点名写在 LAID 里，没铺到的路口砌一道墙（gates()）。whole 开着就不砌，全城都走得到，
## 是给机器人、测试和菜单「街景」里的「全城方块」用的；要在 city.build() 以前定。
## 图上 x 往东、y 往北，单位米；进了 3D 是 (x, 高, -y)。

const FILE := "res://data/walk/plan.json"

## 街铺到哪儿了：一条路两头的点都在这儿，就走得过去。Pt.2 每铺完一块，把那几个点、那几处空场的名字添进来，墙自己就没了
const LAID := ["院心", "院门", "胡同口", "胡同中", "死胡同", "胡同东口", "老街理发馆", "老街拐弯", "老楼后身", "早点铺", "小卖部", "三号楼门口", "楼东口", "自行车铺", "河沿西",
	"桥北头", "桥心", "桥南头", "南河沿", "梧桐路口", "梧桐路", "小洋楼门", "花园", "墙洞", "背街", "小码头"]
## 路以外走得到的地方
const OPEN := {"院子": Rect2(-63.0, 51.0, 12.0, 13.0), "花园": Rect2(-61.8, -61.8, 30.2, 14.6)}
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
static var ROADS: Array = []      ## 走得过去的路：[从, 到, 多宽]
static var SHUT: Array = []       ## 还没铺到的，一样的写法
static var BOUNDS := Rect2()      ## 走得到的地方都在里头
static var whole := false:
	set(v):
		whole = v
		_open()


static func _static_init() -> void:
	plan = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	for k: String in plan["点"]:
		P[k] = _v(plan["点"][k])
	_open()


static func _open() -> void:
	ROADS = []
	SHUT = []
	BOUNDS = Rect2(P["院心"], Vector2.ZERO)
	for r: Dictionary in plan["路"]:
		var on: bool = whole or r["从"] in LAID and r["到"] in LAID
		(ROADS if on else SHUT).append([r["从"], r["到"], float(r["宽"])])
		if on:
			BOUNDS = BOUNDS.expand(P[r["从"]]).expand(P[r["到"]])
	for q: Rect2 in grounds():
		BOUNDS = BOUNDS.merge(q)
	BOUNDS = BOUNDS.grow(8.0)


## 路以外走得到的地方：院子、花园、铺到了的空场
static func grounds() -> Array:
	var out := OPEN.values()
	for q: Dictionary in plan["空场"]:
		if whole or q["名"] in LAID:
			var f: Array = q["框"]
			out.append(Rect2(f[0], f[1], f[2] - f[0], f[3] - f[1]))
	return out


## 这会儿走得到的点名
static func points() -> Array:
	return P.keys().filter(func(k: String) -> bool: return whole or k in LAID)


## 河中线在这一段上离得多近
static func off_river(p: Vector2) -> float:
	var mid: Array = plan["河"]["中线"]
	var d := INF
	for i in range(1, mid.size()):
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, _v(mid[i - 1]), _v(mid[i]))))
	return d - float(plan["河"]["半宽"])


## 没铺到的路口砌的墙：[从, 到]。从铺好了的那头顺着没铺的路走，走出铺好的路面就横着砌，两头顶到跟前的墙、楼、栏杆
static func gates() -> Array:
	var hard: Array = walls().map(func(w: Array) -> Array: return [w[0], w[1]]) + rails()
	for h: Dictionary in houses():
		var q := corners(h)
		for i in 4:
			hard.append([q[i], q[(i + 1) % 4]])
	var out := []
	for r: Array in SHUT:
		for ends: Array in [[r[0], r[1]], [r[1], r[0]]]:
			if not ends[0] in LAID:
				continue
			var a: Vector2 = P[ends[0]]
			var u := ((P[ends[1]] as Vector2) - a).normalized()
			var side := Vector2(-u.y, u.x)
			if houses().any(func(h: Dictionary) -> bool: return range(36).any(func(k: int) -> bool: return Geometry2D.is_point_in_polygon(a + u * 0.25 * k, PackedVector2Array(corners(h))))):
				continue            # 路从楼底下穿过去的：门洞没开，楼是实心的，不用砌
			var d := 0.5
			while d < 9.0:
				var at := a + u * d
				var run := []
				for s: float in [-1.0, 1.0]:
					var far := 14.0
					for w: Array in hard:
						var hit: Variant = Geometry2D.segment_intersects_segment(at, at + side * s * far, w[0], w[1])
						if hit != null:
							far = minf(far, at.distance_to(hit))
					run.append(at + side * s * far)
				if not range(11).any(func(k: int) -> bool: return ROADS.any(func(q: Array) -> bool: return off_road((run[0] as Vector2).lerp(run[1], k / 10.0), q) < 0.2)):
					out.append(run)
					break
				d += 0.25
	return out


## 这栋楼底下有没有开着的门洞：[南边到哪, 北边到哪, 多高]
static func arch(h: Dictionary) -> Array:
	var q: Dictionary = plan["茶社门洞"]
	if h.name != "茶社" or not (whole or "茶社门洞" in LAID):
		return []
	return [q["从"][1] - q["净宽"] * 0.5, q["从"][1] + q["净宽"] * 0.5, q["净高"]]


static func corners(h: Dictionary) -> Array:
	var u := Vector2.from_angle(h.yaw) * (h.size as Vector2).x * 0.5
	var v := Vector2.from_angle(float(h.yaw) + PI * 0.5) * (h.size as Vector2).y * 0.5
	return [h.at - u - v, h.at + u - v, h.at + u + v, h.at - u + v]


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


## 画好的那几段（大杂院、胡同、门前街）：摆着什么听那边的（town3d 的 solids），这边写的零碎不再放
const DRESSED := [Rect2(-68.5, 46.0, 23.0, 24.0), Rect2(-31.0, 11.0, 58.0, 24.0), Rect2(-60.0, 23.0, 36.0, 28.5)]

static func dressed(p: Vector2) -> bool:
	return DRESSED.any(func(r: Rect2) -> bool: return r.has_point(p))


static func on_ground(p: Vector2) -> bool:
	for r: Array in ROADS:
		if off_road(p, r) < 0.0:
			return true
	return grounds().any(func(q: Rect2) -> bool: return q.has_point(p))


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
	return (plan["墙"] as Array).map(func(w: Dictionary) -> Array: return [_v(w["从"]), _v(w["到"]), float(w["高"])])


static func rails() -> Array:
	return (plan["栏杆"] as Array).map(func(w: Dictionary) -> Array: return [_v(w["从"]), _v(w["到"])])


## 远远看得见的：[名字, 在哪, 顶多高]
static func tall() -> Array:
	var out := []
	for k: String in plan["高地标"]:
		var q: Dictionary = plan["高地标"][k]
		out.append([k, Vector2(q.x, q.y), float(q["顶高"])])
	return out


## 站得住人、有得看的地方（地点里的户外那些），走得到的才算
static func stops() -> Array:
	return (plan["地点"] as Array).filter(func(q: Dictionary) -> bool: return q["里外"] == "外").map(func(q: Dictionary) -> Vector2: return Vector2(q.x, q.y)).filter(on_ground)


## 沿路量出来的一个点
static func beside(q: Array) -> Vector2:
	var a: Vector2 = P[q[0]]
	var u := ((P[q[1]] as Vector2) - a).normalized()
	return a + u * float(q[2]) + Vector2(-u.y, u.x) * float(q[3])
