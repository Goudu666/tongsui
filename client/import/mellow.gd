@tool
extends RefCounted
## 主角衣服近看的那一份，把上半身的棱角磨圆：领口、高领、帽子、肩膀、包带。
## 近景里剪影是一段段直线，毛病在收进游戏时减面减狠了：法线是圆的，三角是平的。照两头的法线把边拱起来
## （PN 三角的边，Vlachos 2001「Curved PN Triangles」），只劈拱得出 BOW 以上的边，平的地方一个面不加。
## 新点全接在数组末尾，老点的号不动：引擎算好的几级减面照旧能用，台上那份（far）一个点不多，手机走路逛街不多花一分。
## 导入时做，模型文件不用另存一份大的。

const BOW := 0.0005       ## 拱起来不到半毫米的边不劈
const SHARP := 0.35       ## 两头法线差得比这还多（余弦）是真的折角，不磨
const PASSES := 2


## 改 arrays（点、法线、颜色、两套坐标、骨头、权重、三角）。low 以下不管：近景只拍头和肩
static func round_off(arrays: Array, low: float) -> void:
	for i in PASSES:
		if not _split(arrays, low):
			return


static func _split(arrays: Array, low: float) -> bool:
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var col: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var many := v.size()
	# 贴图接缝两边是同一个地方的两个点，焊成一个号
	var at := {}
	var weld := PackedInt32Array()
	weld.resize(many)
	for i in many:
		if not at.has(v[i]):
			at[v[i]] = at.size()
		weld[i] = at[v[i]]
	# 每条边一个号；同一个地方的边（接缝两边各一条）拱多高取平均，要劈都劈，不然裂开
	var edge := {}            # 点的号对 -> 第几条边
	var ends := PackedInt32Array()
	var place := PackedInt32Array()
	var spots := {}
	var sum := PackedVector3Array()
	var count := PackedInt32Array()
	var ok := PackedByteArray()
	var of := PackedInt32Array()
	of.resize(idx.size())
	for k in idx.size():
		var a := idx[k]
		var b := idx[k - 2 if k % 3 == 2 else k + 1]
		var key := mini(a, b) * many + maxi(a, b)
		if edge.has(key):
			of[k] = edge[key]
			continue
		of[k] = edge.size()
		edge[key] = of[k]
		a = mini(idx[k], b)
		b = maxi(idx[k], b)
		ends.append(a)
		ends.append(b)
		var spot := mini(weld[a], weld[b]) * many + maxi(weld[a], weld[b])
		if not spots.has(spot):
			spots[spot] = spots.size()
			sum.append(Vector3.ZERO)
			count.append(0)
			ok.append(1)
		var p: int = spots[spot]
		place.append(p)
		var d := v[b] - v[a]
		sum[p] += (n[b] * d.dot(n[b]) - n[a] * d.dot(n[a])) / 8.0
		count[p] += 1
		if minf(v[a].y, v[b].y) <= low or n[a].dot(n[b]) <= SHARP or roundi(col[a].r * 255.0) != roundi(col[b].r * 255.0):
			ok[p] = 0
	var fresh := PackedInt32Array()      # 每条边中间那个新点的号，-1 是不劈
	fresh.resize(place.size())
	fresh.fill(-1)
	var from := PackedInt32Array()
	for e in place.size():
		var p := place[e]
		var off := sum[p] / count[p]
		var high := off.length()
		if ok[p] == 1 and high > BOW and high < 0.16 * v[ends[e * 2]].distance_to(v[ends[e * 2 + 1]]):
			fresh[e] = many + from.size()
			from.append(e)
	if from.is_empty():
		return false
	_middle(arrays, from, ends, place, sum, count)
	var out := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var c := [idx[t], idx[t + 1], idx[t + 2]]
		var m := [fresh[of[t]], fresh[of[t + 1]], fresh[of[t + 2]]]
		var cut := int(m[0] >= 0) + int(m[1] >= 0) + int(m[2] >= 0)
		if cut == 0:
			out.append_array(c)
		elif cut == 3:
			out.append_array([c[0], m[0], m[2], m[0], c[1], m[1], m[2], m[1], c[2], m[0], m[1], m[2]])
		else:
			var s := 0            # 转到劈开的边打头：一条在第一位，两条在第一、二位
			while m[s] < 0 or (cut == 2 and m[(s + 1) % 3] < 0):
				s += 1
			var a: int = c[s]
			var b: int = c[(s + 1) % 3]
			var d: int = c[(s + 2) % 3]
			if cut == 1:
				out.append_array([a, m[s], d, m[s], b, d])
			else:
				var q: int = m[(s + 1) % 3]
				out.append_array([m[s], b, q, a, m[s], q, a, q, d])
	arrays[Mesh.ARRAY_INDEX] = out
	return true


## 在末尾接上每条边中间的点：位置按两头法线拱起来，别的取一半；骨头两边合起来留最重的几根
static func _middle(arrays: Array, from: PackedInt32Array, ends: PackedInt32Array, place: PackedInt32Array, sum: PackedVector3Array, count: PackedInt32Array) -> void:
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var col: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / v.size()
	for e in from:
		var a := ends[e * 2]
		var b := ends[e * 2 + 1]
		v.append((v[a] + v[b]) / 2.0 + sum[place[e]] / count[place[e]])
		n.append((n[a] + n[b]).normalized())
		col.append((col[a] + col[b]) / 2.0)
		uv.append((uv[a] + uv[b]) / 2.0)
		uv2.append((uv2[a] + uv2[b]) / 2.0)
		var pull := {}
		for q: int in [a, b]:
			for i in per:
				var w := weights[q * per + i]
				if w > 0.0:
					pull[bones[q * per + i]] = float(pull.get(bones[q * per + i], 0.0)) + w
		var best := pull.keys()
		best.sort_custom(func(x: int, y: int) -> bool: return pull[x] > pull[y] or (pull[x] == pull[y] and x < y))
		best.resize(mini(best.size(), per))
		var whole := 0.0
		for k: int in best:
			whole += pull[k]
		for i in per:
			bones.append(best[i] if i < best.size() else 0)
			weights.append(pull[best[i]] / whole if i < best.size() else 0.0)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = col
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
