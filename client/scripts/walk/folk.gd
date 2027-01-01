extends Node3D
## 街坊：有一位永远在栏杆后头来回走（查马赛克用），剩下的在路上从一处逛到另一处。
## 迎面来了人，早早往旁边偏半步，走着就错过去了，不停下来也不从人身上穿；看你一眼、点个头归 aware3d.gd。

const Map := preload("res://scripts/walk/map.gd")
const Walker := preload("res://scripts/walk/walker.gd")
const Pilot := preload("res://scripts/walk/pilot.gd")
const ROOM := 1.1              ## 擦身过去，两个人当中隔这么多（世界里的米，和 aware3d.gd 的 ROOM 差不多）
const SOON := 2.2              ## 几秒以后要碰上的，这会儿就开始偏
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
var _all: Array = []           ## [walker, pilot, 两头, 下一站是哪头, 歇到几时, 往哪边让（1 右手、-1 左手、0 没在让）, 让完几秒了]
var _was := [Vector3.INF, Vector3.INF]      ## 两位主角上一帧在哪、走多快
var _vel := [Vector2.ZERO, Vector2.ZERO]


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
		_all.append([w, Pilot.new(_city), ends, 0, 0.5 * _all.size(), 0, 0.0])


func figs() -> Array:
	return _all.map(func(q: Array) -> Node: return q[0].fig)


## still 是站着不动的那些人在哪（街上各忙各的）：绕着走
func tick(me: Vector3, ta: Vector3, delta: float, still := []) -> void:
	var out: Array = []           # [在哪, 走多快]
	for i in 2:
		var at: Vector3 = [me, ta][i]
		var v := Vector2(at.x - _was[i].x, at.z - _was[i].z) / maxf(delta, 0.001) if _was[i].is_finite() else Vector2.ZERO
		_vel[i] = (_vel[i] as Vector2).lerp(v if v.length() < 9.0 else Vector2.ZERO, 1.0 - exp(-delta * 10.0))
		_was[i] = at
		out.append([at, _vel[i]])
	for at: Vector3 in still:
		out.append([at, Vector2.ZERO])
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
			want = _give_way(q, want, out + _all.filter(func(o: Array) -> bool: return o[0] != w).map(func(o: Array) -> Array: return [o[0].position, Vector2(o[0].velocity.x, o[0].velocity.z)]), delta)
		w.go(want, delta)


## 照这么走下去几秒以后要碰上谁，就往一边偏：哪边偏得少走哪边，差不多就靠右；定了一边不来回换。两人牵着手来的，绕外头，不从当中钻
func _give_way(q: Array, want: Vector2, others: Array, delta: float) -> Vector2:
	var w: CharacterBody3D = q[0]
	var me := Vector2(w.position.x, w.position.z)
	var mine := want.normalized() * maxf(w.pace, 1.0) if want != Vector2.ZERO else Vector2.ZERO
	var hit: Array = []            # [多远, 那时他在我的哪边, 两人相对往哪走]
	var bump := false
	for o: Array in others:
		var to := Vector2(o[0].x, o[0].z) - me
		if to.length() > 7.0 or absf(float(o[0].y) - w.position.y) > 1.5:
			continue
		var v: Vector2 = o[1] - mine
		var miss := to + v * clampf(-to.dot(v) / maxf(v.length_squared(), 0.01), 0.0, SOON)
		hit.append([to.length(), miss, v if v.length() > 0.3 else -to])
		bump = bump or miss.length() < ROOM - 0.08
	q[6] = 0.0 if bump else float(q[6]) + delta
	if not bump:
		if float(q[6]) > 1.0:
			q[5] = 0
		return want
	hit.sort_custom(func(a: Array, b: Array) -> bool: return (a[1] as Vector2).length() < (b[1] as Vector2).length())
	var ahead: Vector2 = -(hit[0][2] as Vector2).normalized()
	var right := Vector2(-ahead.y, ahead.x)
	var far := {1: 0.0, -1: 0.0}       # 往右、往左各要偏多少才都错得开
	for h: Array in hit:
		var x := (h[1] as Vector2).dot(right)
		if absf(x) < ROOM * 1.8 and absf((h[1] as Vector2).dot(ahead)) < ROOM:
			far[1] = maxf(far[1], ROOM + x)
			far[-1] = maxf(far[-1], ROOM - x)
	if int(q[5]) == 0:
		var first: int = 1 if far[1] < far[-1] + 0.35 else -1
		q[5] = first if _clear(w.position, right * first) or not _clear(w.position, -right * first) else -first
	var out := right * int(q[5])
	if _clear(w.position, out * 0.4):
		var push := out * clampf(far[int(q[5])], 0.3, 1.2)
		return push.limit_length(0.45) if want == Vector2.ZERO else (want.normalized() + push).normalized() * want.length()
	return want - out * minf(want.dot(out), 0.0)      # 已经贴着墙根了：顺着墙走，别往当中回


func _clear(at: Vector3, way: Vector2) -> bool:
	return _city.clear(Map.flat(at), Map.flat(at + Vector3(way.x, 0.0, way.y) * 0.8))
