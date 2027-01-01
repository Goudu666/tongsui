extends Node3D
## 街坊：有一位永远在栏杆后头来回走（查马赛克用），剩下的在路上从一处逛到另一处。不撞人，离你近了站住让一让。

const Map := preload("res://scripts/walk/map.gd")
const Walker := preload("res://scripts/walk/walker.gd")
const Pilot := preload("res://scripts/walk/pilot.gd")
## [身段, 岁数, 多高, 上衣, 裤子, 从哪儿到哪儿]
const WHO := [
	["man", "middle", 1.70, "#a8b4c4", "#56504E", []],
	["aunt", "middle", 1.58, "#c4b0cc", "#3E3B48", ["早点铺", "三号楼门口"]],
	["grandpa", "old", 1.60, "#d4bfa0", "#494A5A", ["胡同口", "胡同东口"]],
	["man", "middle", 1.72, "#a9bba8", "#34405A", ["桥北头", "南河沿"]],
	["aunt", "middle", 1.56, "#a9bccb", "#3A3A3E", ["小卖部", "自行车铺"]],
	["grandpa", "old", 1.62, "#aab6c0", "#43403C", ["梧桐路口", "背街"]],
	["man", "middle", 1.68, "#c0a992", "#4A4440", ["老街理发馆", "老楼后身"]],
	["aunt", "middle", 1.60, "#b9c6a4", "#3E3B48", ["南河沿", "小码头"]],
]

class One extends Walker:
	func grow(p_stage: String, sun_skin := []) -> void:
		stage = "old" if p_stage == "old" else "young"
		fig = Figure.new()
		add_child(fig)
		fig.top_level = true
		fig.scale = Vector3.ONE * FIG_SCALE
		var q: Array = get_meta("who")
		fig.build("folk", q[1], {"model": "folk_" + str(q[0]), "season": "summer", "stage": q[1], "girl": q[0] == "aunt", "old": q[1] == "old", "height": q[2],
			"pal": {"top": q[3], "trim": "#" + Color(str(q[3])).darkened(0.08).to_html(false), "bottom": q[4]}, "stance": "", "thrift": true})
		if not sun_skin.is_empty():
			fig.sunlit(sun_skin)
		_settle()

var _city: Node3D
var _who: Array = []
var _all: Array = []           ## [walker, pilot, 下一站是哪头, 歇到几时]


## 换一块就重新来一批：那一块里有路走的才来
func build(city: Node3D) -> void:
	_city = city
	var n := _all.size()
	count(0)
	_who = WHO.filter(func(q: Array) -> bool: return Map.area == "hepan" if q[5].is_empty() else q[5].all(func(k: String) -> bool: return k in Map.points()))
	var at := Map.points()
	for q: Array in WHO:          # 不够就从别处借几位，在这一块里随便挑两头走
		if _who.size() < 5 and not q in _who and not q[5].is_empty():
			var i := _who.size() * 3
			_who.append(q.slice(0, 5) + [[at[i % at.size()], at[(i + 2) % at.size()]]])
	count(n)


func count(n: int, skin := []) -> void:
	n = mini(n, _who.size())
	while _all.size() > n:
		(_all.pop_back()[0] as Node).queue_free()
	while _all.size() < n:
		var q: Array = _who[_all.size()]
		var w := One.new()
		w.set_meta("who", q)
		add_child(w)
		var ends: Array = [Map.FENCE.walk_from, Map.FENCE.walk_to] if q[5].is_empty() else [Map.P[q[5][0]], Map.P[q[5][1]]]
		w.setup("folk", q[1], Map.to3(ends[0]), skin)
		w.collision_layer = 0
		_all.append([w, Pilot.new(_city), ends, 0, 0.5 * _all.size()])


func figs() -> Array:
	return _all.map(func(q: Array) -> Node: return q[0].fig)


func tick(me: Vector3, ta: Vector3, delta: float) -> void:
	for q: Array in _all:
		var w: CharacterBody3D = q[0]
		var p: RefCounted = q[1]
		var fence: bool = q[2][0] == Map.FENCE.walk_from
		q[4] = float(q[4]) - delta
		var want := Vector2.ZERO
		if p.busy():
			want = p.steer(w, delta, false)
			if not p.busy():
				q[4] = 0.4 if fence else 2.5
		elif float(q[4]) < 0.0:
			q[3] = 1 - int(q[3])
			if fence:
				p.way = PackedVector2Array([q[2][q[3]]])
			else:
				p.set_off(w.position, q[2][q[3]])
		if not fence:
			for at: Vector3 in [me, ta]:       # 离近了站住；真走到身上来了，往旁边让半步，不从人身上穿过去
				var off := Vector2(w.position.x - at.x, w.position.z - at.z)
				if off.length() < 0.8:
					want = off.normalized() * 0.7
				elif off.length() < 1.4:
					want = Vector2.ZERO
		w.go(want, delta)
