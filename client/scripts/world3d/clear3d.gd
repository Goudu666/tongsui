extends RefCounted
## 头上别长东西（摄影里叫切线撞头，tangent）：背景的竖线、挂件、灯杆正好从头上过、贴着头边，人就像顶着它。
## 拍人像的办法是往旁边挪一小步，让线从头旁边过去。这儿也一样：站定以后，镜头横挪一点（world_view 的 _clear）。
## 搭图的时候 set3d 每放一件东西就 put 一笔；用的时候按镜头在哪、头在哪，数有几条边撞在头上。
## 坐标都折到人走的那条线上（Z = 0）再比：越靠后的东西，镜头挪同样一步，它在头后头错开得越多。

const SPAN := 5              ## 一件东西记五个数：左、右、下、上、多靠后
const BACK := -7.5           ## 比这儿还靠后的不管：远了，线淡
const FRONT := -0.3
const REACH := 1.1           ## 最多挪多少米。再多，人就不在画面该在的地方了
const STEP := 0.1
const COST := 0.45           ## 挪一米值几条边：差不多好的时候少挪
const CLOSE := 1.15          ## 离头心几个半径以内算撞上，到 FAR 就算让开了
const FAR := 1.7
const HEAD_R := 0.21         ## 头连头发多大（米，半径）

var _at := PackedFloat32Array()      ## 会撞头的东西
var _cover := PackedFloat32Array()   ## 挡得住后头东西的大片


## wide：整面的墙、大板子。它自己的边不算（一面墙是几块拼的，拼缝看不见），只拿来挡后头的
func put(x0: float, x1: float, y0: float, y1: float, z: float, wide := false) -> void:
	if z > FRONT or z < BACK or y1 < 0.9 or y0 > 3.8:
		return
	if wide or (x1 - x0 > 1.2 and y1 - y0 > 1.0):
		_cover.append_array([x0, x1, y0, y1, z])
	if not wide and y1 - y0 > 0.12:
		_at.append_array([x0, x1, y0, y1, z])


## 镜头在 eye，头在 heads（Vector3：左右、高低、半径）：有几条边撞在头上
func hits(eye: Vector3, heads: Array) -> float:
	return _count(eye, _edges(eye, heads, 0.0), heads, _covers(eye.x), 0.0)


## 镜头该横挪多少米（正是往右）。allowed(挪多少) 说这一步行不行：别把墙缝又挪回画面当中
func step_aside(eye: Vector3, heads: Array, allowed := Callable()) -> float:
	var edges := _edges(eye, heads, REACH)
	if edges.is_empty():
		return 0.0
	var covers := _covers(eye.x)
	var here := _count(eye, edges, heads, covers, 0.0)
	if here < 0.6:
		return 0.0
	var best := 0.0
	var least := here - 0.4      # 好不了多少就别动
	for n in range(1, roundi(REACH / STEP) + 1):
		for side: float in [1.0, -1.0]:
			var go := side * n * STEP
			if absf(go) * COST >= least or allowed.is_valid() and not allowed.call(go):
				continue
			var cost := _count(eye, edges, heads, covers, go) + absf(go) * COST
			if cost < least:
				least = cost
				best = go
	return best


## 镜头左右挪 reach 米以内，会碰到头的竖边。一条六个数：现在在哪、镜头挪一米它跟着挪多少、多要紧、比在多高、多靠后、第几个头。
## 一张图几千件东西，先挑一遍，挨个试的时候只剩十来条
func _edges(eye: Vector3, heads: Array, reach: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for n in heads.size():
		var h: Vector3 = heads[n]
		for i in range(0, _at.size(), SPAN):
			var k := eye.z / (eye.z - _at[i + 4])
			var a := eye.x + (_at[i] - eye.x) * k
			var b := eye.x + (_at[i + 1] - eye.x) * k
			var room := h.z * FAR + (1.0 - k) * reach
			if a - h.x > room or h.x - b > room:
				continue
			var lo := eye.y + (_at[i + 2] - eye.y) * k
			var hi := eye.y + (_at[i + 3] - eye.y) * k
			var tall := minf(hi, h.y + h.z * 2.0) - maxf(lo, h.y - h.z * 0.8)
			if tall < h.z * 0.5:
				continue
			for x: float in [a, b]:
				if absf(x - h.x) < room:
					out.append_array([x, 1.0 - k, minf(tall / (h.z * 2.0), 1.0), h.y + h.z, _at[i + 4], n])
	return out


## 镜头挪了 go 米以后，这些边有几条撞在头上。一个头最多算四条：再多也就是乱成一片
func _count(eye: Vector3, edges: PackedFloat32Array, heads: Array, covers: PackedFloat32Array, go: float) -> float:
	var one := PackedFloat32Array()
	one.resize(heads.size())
	var from := eye + Vector3(go, 0, 0)
	for i in range(0, edges.size(), 6):
		var n := int(edges[i + 5])
		var x := edges[i] + edges[i + 1] * go
		var off := absf(x - heads[n].x) / heads[n].z as float
		if off < FAR and one[n] < 4.0 and not _hidden(from, x, edges[i + 3], edges[i + 4], covers):
			one[n] += (1.0 - smoothstep(CLOSE, FAR, off)) * edges[i + 2]
	var sum := 0.0
	for v in one:
		sum += minf(v, 4.0)
	return sum


## 这条边让前头的墙、柜子挡住了没有
static func _hidden(eye: Vector3, x: float, y: float, z: float, covers: PackedFloat32Array) -> bool:
	for i in range(0, covers.size(), SPAN):
		var cz := covers[i + 4]
		if cz <= z + 0.12:
			continue
		var k := (eye.z - cz) / eye.z
		var cx := eye.x + (x - eye.x) * k
		var cy := eye.y + (y - eye.y) * k
		if cx > covers[i] and cx < covers[i + 1] and cy > covers[i + 2] and cy < covers[i + 3]:
			return true
	return false


## 镜头跟前这一段的大片
func _covers(x: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in range(0, _cover.size(), SPAN):
		if _cover[i + 1] > x - 6.0 and _cover[i] < x + 6.0:
			out.append_array(_cover.slice(i, i + SPAN))
	return out
