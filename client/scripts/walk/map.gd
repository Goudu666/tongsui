extends RefCounted
## 能自由走的城：哪儿是路、哪儿是河、哪儿是房子，全从一张总平面图来，不摆场景文件。
## 图是 data/walk/plan.json，六个年代共用那一份（设计线程出的「全城总平面」，原样抄过来，别在这儿改）：
## 点、路和路宽、楼的外框和檐口高、墙、栏杆、河、空场、145 处地点、远远看得见的八样，还有城切成的十二块、块和块当中的口子、车站。这里只添图上没有的：哪儿能翻、摆着什么。
## 一次只装一块（area）：块里处处走得到，走过口子上那条线就换到隔壁那块（walk.gd 的 travel）。坐标全城一套，换块不换算。
## 铺好了的块写在 LAID 里，没铺的那头口子上砌一道墙（gates()）。whole 开着就不砌，没铺的块也进得去：给机器人、测试和菜单「街景」里的「没铺的也开着」用。
## area、whole 要在 city.build() 以前定。图上 x 往东、y 往北，单位米；进了 3D 是 (x, 高, -y)。

const FILE := "res://data/walk/plan.json"

## 铺好了的块。Pt.2 每铺完一块，把它的 id（plan.json 的「场景」）添进来，通那儿的口子自己就开了
const LAID := ["hepan", "xuexiao", "yangfang", "zhongxin", "zaoshi", "laochang", "dayuan", "gongyuan"]
const FIRST := "hepan"
## 路以外走得到的地方：哪一块的
const OPEN := {"hepan": [Rect2(-63.0, 51.0, 12.0, 13.0)], "yangfang": [Rect2(-61.8, -61.8, 30.2, 14.6)]}
const SEEN := 26.0                ## 块外头这么远以内的楼和墙也搭出来：口子外头得有街
const PAST := 2.5                 ## 口子外头还走得出去几步，再往外是一道看不见的墙
const BRIDGE := Rect2(0.5, -17.0, 5.0, 26.0)
const WATER_Y := -2.3

## 房顶：[哪一片, 多高]。天桥搭在头两片当中，底下净高三米
const ROOFS := {"平房顶": [Rect2(-40.0, 43.0, 9.1, 7.2), 3.1], "天桥": [Rect2(-30.9, 43.9, 6.6, 2.2), 3.1], "小楼顶": [Rect2(-24.3, 39.6, 14.8, 9.4), 6.2], "楼顶": [Rect2(-11.0, 28.6, 18.4, 11.0), 9.3]}

## 只在这几处翻、钻、爬。a、b 是两头站的地方（x, 高, y）；h 墙头多高；need 2 要旁边有人搭把手；ages 哪几个岁数过得去；back 能不能倒着走
const YOUNG := ["childhood", "teen", "young", "middle"]
const CLIMBS := [
	{"id": "河边矮墙", "kind": "low", "a": Vector3(-48.3, 0, -22.5), "b": Vector3(-48.3, 0, -24.9), "h": 1.2, "need": 1, "ages": YOUNG, "back": true, "say": "翻过去", "cant": "翻不动了"},
	{"id": "路边矮墙", "kind": "low", "a": Vector3(-48.2, 0, -33.8), "b": Vector3(-48.2, 0, -36.3), "h": 1.6, "need": 1, "ages": YOUNG, "back": true, "say": "翻过去", "cant": "翻不动了"},
	{"id": "墙洞", "kind": "hole", "a": Vector3(-60.8, 0, -56.85), "b": Vector3(-63.2, 0, -56.85), "h": 0.95, "need": 1, "ages": ["childhood"], "back": true, "say": "钻过去", "cant": "大人钻不过"},
	{"id": "高墙", "kind": "high", "a": Vector3(-41.3, 0, 47.3), "b": Vector3(-39.2, 3.1, 47.3), "h": 3.1, "need": 2, "ages": YOUNG, "back": true, "say": "搭人梯上去", "cant": "翻不动了"},
	{"id": "铁梯", "kind": "ladder", "a": Vector3(-24.9, 3.1, 45.0), "b": Vector3(-23.4, 6.2, 45.0), "h": 6.2, "need": 1, "ages": YOUNG, "back": true, "say": "爬梯子", "cant": "腿脚不行了"},
	{"id": "楼顶铁梯", "kind": "ladder", "a": Vector3(-10.2, 6.2, 40.3), "b": Vector3(-10.2, 9.3, 38.6), "h": 9.3, "need": 1, "ages": YOUNG, "back": true, "say": "爬梯子", "cant": "腿脚不行了"},
	{"id": "楼梯间", "kind": "stairs", "a": Vector3(3.3, 9.3, 36.0), "b": Vector3(3.0, 0, 27.4), "h": 9.3, "need": 1, "ages": ["childhood", "teen", "young", "middle", "old"], "back": true, "say": "走楼梯", "cant": ""},
]

## 栏杆那一处：河沿上隔出来的一条窄道，人从竖条后头走。镜头从街这边看过去
const FENCE := {"from": Vector2(-24.0, 9.95), "to": Vector2(-4.0, 9.95), "walk_from": Vector2(-23.0, 9.25), "walk_to": Vector2(-5.0, 9.25), "eye": Vector3(-14.0, 1.7, 12.9),
	"eye_a": Vector2(-16.6, 9.25), "eye_b": Vector2(-11.4, 9.25)}

const HOME := {"mei": Vector2(-57.0, 56.0), "qing": Vector2(3.0, 25.0)}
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
static var AREAS := {}            ## 十二块：id → 图上那一条
static var ROADS: Array = []      ## 这一块里走得过去的路：[从, 到, 多宽]
static var MOUTHS: Array = []     ## 这一块的口子：{id, to 通哪块, name, mid 线当中, half 半宽, out 往外, land 那头的落脚, face 落了脚脸朝哪, back 这头的落脚, shut 砌着没有}
static var BOUNDS := Rect2()      ## 走得到的地方都在里头
static var area := FIRST:
	set(v):
		area = v
		_open()
static var whole := false:
	set(v):
		whole = v
		_open()


static func _static_init() -> void:
	plan = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	for k: String in plan["点"]:
		P[k] = _v(plan["点"][k])
	for q: Dictionary in plan["场景"]:
		AREAS[q.id] = q
	_open()


static func _open() -> void:
	var f: Array = AREAS[area]["框"]
	BOUNDS = Rect2(f[0], f[1], f[2] - f[0], f[3] - f[1])
	ROADS = []
	MOUTHS = []
	for q: Dictionary in plan["出口"]:
		var two: Dictionary = q["两头"]
		if not two.has(area):
			continue
		var to: String = two.keys().filter(func(k: String) -> bool: return k != area)[0]
		var line: Array = (q["线"] as Array).map(_v)
		var out := Vector2.from_angle(deg_to_rad(float(two[area]["往外"])))
		var far: float = deg_to_rad(float(two[to]["往外"])) + PI        # 接着往里走
		MOUTHS.append({"id": q.id, "to": to, "name": AREAS[to]["名"], "mid": (line[0] + line[1]) * 0.5, "half": (line[0] as Vector2).distance_to(line[1]) * 0.5, "out": out,
			"land": _v(two[to]["落脚"]), "back": _v(two[area]["落脚"]), "face": PI * 0.5 + far, "shut": not (whole or to in LAID)})
	for r: Dictionary in plan["路"]:
		if r["块"] is String:
			if r["块"] == area:
				ROADS.append([r["从"], r["到"], float(r["宽"])])
			continue
		var m: Dictionary = MOUTHS.filter(func(q: Dictionary) -> bool: return _on(q, r)).front() if MOUTHS.any(func(q: Dictionary) -> bool: return _on(q, r)) else {}
		if not m.is_empty():           # 伸到口子上的那一截：开着的伸出线外两步，砌着的到落脚那儿为止
			P["口:" + str(m.id)] = m.back if m.shut else m.mid + m.out * (PAST - 0.5)
			ROADS.append([r["从"] if point_area(r["从"]) == area else r["到"], "口:" + str(m.id), float(r["宽"])])
	for r: Array in ROADS:
		BOUNDS = BOUNDS.expand(P[r[0]]).expand(P[r[1]])
	BOUNDS = BOUNDS.grow(8.0)


## 这条过界的路走的是不是这个口子：路从线当中穿过去
static func _on(m: Dictionary, r: Dictionary) -> bool:
	return area in r["块"] and m.to in r["块"] and (m.mid as Vector2).distance_to(Geometry2D.get_closest_point_to_segment(m.mid, P[r["从"]], P[r["到"]])) < 1.5


static func point_area(k: String) -> String:
	for id: String in AREAS:
		if k in AREAS[id]["点"]:
			return id
	return ""


## 图上这一点归哪一块：站在哪处「地点」跟前，就是它写着的那一块（学校的广播室离老厂的路更近，还是学校的）；
## 别处离谁的路最近算谁的，挨着口子的看在线的哪一边
static func area_at(p: Vector2) -> String:
	for q: Dictionary in plan["地点"]:
		if absf(float(q.x) - p.x) < 1.5 and absf(float(q.y) - p.y) < 1.5:
			return q["块"]
	var best := area
	var d := INF
	for r: Dictionary in plan["路"]:
		var far := p.distance_to(Geometry2D.get_closest_point_to_segment(p, P[r["从"]], P[r["到"]])) - float(r["宽"]) * 0.5
		if far < d:
			d = far
			if r["块"] is String:
				best = r["块"]
			else:
				var q: Dictionary = (plan["出口"] as Array).filter(func(e: Dictionary) -> bool: return r["块"].all(func(b: String) -> bool: return e["两头"].has(b))).reduce(func(a: Dictionary, b: Dictionary) -> Dictionary:
					return a if p.distance_to(_v(a["线"][0])) < p.distance_to(_v(b["线"][0])) else b)
				var ends: Array = q["两头"].keys()
				best = ends[0] if p.distance_to(_v(q["两头"][ends[0]]["落脚"])) < p.distance_to(_v(q["两头"][ends[1]]["落脚"])) else ends[1]
	return best


## 过了哪个口子的线没有：过了就是那个口子，没有是空的
static func crossed(p: Vector2) -> Dictionary:
	for m: Dictionary in MOUTHS:
		var d: Vector2 = p - m.mid
		if not m.shut and d.dot(m.out) > 0.0 and d.dot(m.out) < PAST + 2.0 and absf(d.cross(m.out)) < float(m.half) + 1.0:
			return m
	return {}


## 从这一块去那一块，先走哪个口子；走着去不了是空的（坐车去）
## from、goal 人在哪、要去哪（城图上）：两块之间有两个口子的，挑顺路的那个
static func toward(to: String, from_at := Vector2.INF, goal := Vector2.INF) -> Dictionary:
	var from := {area: {}}
	var todo := [area]
	while not todo.is_empty():
		var at: String = todo.pop_front()
		if at == to:
			break
		for q: Dictionary in plan["出口"]:
			if not q["两头"].has(at):
				continue
			for next: String in q["两头"]:
				if not from.has(next) and (whole or next in LAID):
					from[next] = MOUTHS.filter(func(m: Dictionary) -> bool: return m.id == q.id)[0] if at == area else from[at]
					todo.append(next)
	var first: Dictionary = from.get(to, {})
	if first.is_empty() or not from_at.is_finite() or not goal.is_finite():
		return first
	var far := func(m: Dictionary) -> float: return from_at.distance_to(m.mid) + goal.distance_to(m.mid)
	return MOUTHS.filter(func(m: Dictionary) -> bool: return m.to == first.to and not m.shut).reduce(func(a: Dictionary, b: Dictionary) -> Dictionary: return a if far.call(a) <= far.call(b) else b)


## 路以外走得到的地方：院子、花园、这一块的空场
static func grounds() -> Array:
	var out: Array = OPEN.get(area, []).duplicate()
	for q: Dictionary in plan["空场"]:
		if q["块"] == area:
			var f: Array = q["框"]
			out.append(Rect2(f[0], f[1], f[2] - f[0], f[3] - f[1]))
	return out


## 这一年街上是哪一套样子（plan.json「街景」）：old 九十年代，mil 千禧，now 现在。一辈子最多换两回
static func look_of(in_year: int) -> String:
	var id := "old"
	for q: Dictionary in plan["街景"]:
		if in_year >= int(q["从"]):
			id = q["id"]
	return id


## 这一套街景里，这个车站（地铁口）是开着的 open、铁皮围着的 shut，还是压根没有的空串
static func stop_in(s: Dictionary, look: String) -> String:
	var tens: Array = (plan["街景"] as Array).filter(func(q: Dictionary) -> bool: return q["id"] == look)[0]["年代"]
	if tens.any(func(t: float) -> bool: return t in s["年代"]):
		return "open"
	return "shut" if tens.any(func(t: float) -> bool: return t in s.get("围着", [])) else ""


## 从地铁口出来站在哪、脸朝哪：[城图上, 朝哪]。没写朝向的不是口子
static func out_of(s: Dictionary) -> Array:
	var a := PI - deg_to_rad(float(s["朝"]))
	return [Vector2(s.x, s.y) + Vector2(sin(a), -cos(a)) * 1.5, a]


## 人走进哪个开着的地铁口了：门脸往里三十厘米就算（和 metro_mouth.gd 的 entered 一个数），没有是空的
static func into(p: Vector2, look: String) -> Dictionary:
	for s: Dictionary in plan["车站"]:
		if s["块"] != area or not s.has("朝") or stop_in(s, look) != "open":
			continue
		var out := Vector2.from_angle(PI * 0.5 - deg_to_rad(float(s["朝"])))
		var d := p - Vector2(s.x, s.y)
		if -d.dot(out) > 0.3 and -d.dot(out) < float(s["深"]) and absf(d.cross(out)) < 2.15:
			return s
	return {}


## 这一块里的点名
static func points() -> Array:
	return AREAS[area]["点"]


## 河中线在这一段上离得多近
static func off_river(p: Vector2) -> float:
	var mid: Array = plan["河"]["中线"]
	var d := INF
	for i in range(1, mid.size()):
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, _v(mid[i - 1]), _v(mid[i]))))
	return d - float(plan["河"]["半宽"])


## 口子上的墙：[从, 到, 看得见吗]。砌着的横在线上；开着的让出两步，两边和尽头拦着，看不见
static func gates() -> Array:
	var out := []
	for m: Dictionary in MOUTHS:
		var side := Vector2(-(m.out as Vector2).y, (m.out as Vector2).x) * (float(m.half) + 0.1)
		var a: Vector2 = m.mid - side
		var b: Vector2 = m.mid + side
		if m.shut:
			out.append([a, b, true])
			continue
		var far: Vector2 = m.out * PAST
		out.append_array([[a, a + far, false], [b, b + far, false], [a + far, b + far, false]])
	return out


## 这栋楼底下有没有开着的门洞：[南边到哪, 北边到哪, 多高]
static func arch(h: Dictionary) -> Array:
	var q: Dictionary = plan["茶社门洞"]
	if h.name != "茶社" or MOUTHS.all(func(m: Dictionary) -> bool: return m.id != "hepan_xuexiao_2" or m.shut):
		return []
	return [q["从"][1] - q["净宽"] * 0.5, q["从"][1] + q["净宽"] * 0.5, q["净高"]]


## 在这一块里，或者站在这一块里看得见
static func near(p: Vector2) -> bool:
	return BOUNDS.grow(SEEN).has_point(p)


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
const DRESSED := [Rect2(-68.5, 46.0, 23.0, 24.0), Rect2(-31.0, 11.0, 58.0, 24.0), Rect2(-60.0, 23.0, 36.0, 28.5),
	Rect2(-31.0, 35.0, 46.0, 26.0),     # 老街和楼东夹道
	Rect2(-31.0, 8.0, 37.0, 6.0),       # 北河沿
	Rect2(0.0, -23.0, 9.0, 32.0),       # 铁桥
	Rect2(-67.5, -73.0, 66.5, 56.5),    # 小洋楼
	Rect2(-119.5, 8.0, 88.5, 12.0), Rect2(-119.5, 20.0, 41.0, 43.0),    # 早市和戏台：北河沿西半截；早市、批发棚、后胡同、戏台空地
	Rect2(-121.0, -66.5, 45.5, 53.0),      # 公园和花堤
	Rect2(19.4, 12.5, 86.6, 60.1),      # 学校街，整块
	Rect2(-30.0, -85.0, 89.0, 65.0),    # 市中心，整块
	Rect2(99.0, 3.0, 48.6, 94.0),       # 老厂和火车站，整块
	Rect2(29.0, -108.0, 69.0, 78.4)]    # 单位大院和医院，整块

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
		if not near((q[0] + q[2]) * 0.5):
			continue
		var u: Vector2 = q[1] - q[0]
		out.append({"at": (q[0] + q[2]) * 0.5, "size": Vector2(u.length(), (q[2] - q[1]).length()), "yaw": u.angle(), "h": float(b["檐口高"]), "roof": b["屋顶"], "name": b["名"]})
	return out


## 墙：[从, 到, 多高]
static func walls() -> Array:
	return (plan["墙"] as Array).map(func(w: Dictionary) -> Array: return [_v(w["从"]), _v(w["到"]), float(w["高"])]).filter(func(w: Array) -> bool: return near(w[0]) or near(w[1]))


static func rails() -> Array:
	return (plan["栏杆"] as Array).map(func(w: Dictionary) -> Array: return [_v(w["从"]), _v(w["到"])]).filter(func(w: Array) -> bool: return near(w[0]) or near(w[1]))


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
