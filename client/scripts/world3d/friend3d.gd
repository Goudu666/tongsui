extends RefCounted
## 有名有姓的街坊朋友（docs/FOLK.md）的头：一人四个岁数，各有各的脸和头发，身子、衣服还是街坊那几副（figure3d.gd）。
## 模型名写成「folk_man@wei_young」：@ 前头是借谁的身子，后头是谁的头。谁几岁用哪一颗见 who()。
## 头由 tools/art/anime/friends.py 捏、tools/art/pack_friends.gd 压成 art3d/humans/friends/<谁>_<岁数>.res。
const Pack := preload("res://scripts/world3d/person_pack.gd")
const HOME := "res://art3d/humans/friends/"
const AGES := ["childhood", "young", "middle", "old"]
const UNTIL := [13, 45, 60, 999]      ## 自己的岁数到这儿为止（同 ui/folk_book.gd 的 BANDS）
const LEAST := {"ding": 3, "he": 1, "yuan": 1, "duan": 1, "bai": 1, "ma": 1}      ## 认识他们的时候已经这么大了，再小的没捏
const MOST := {"dong": 1}      ## 等不到他们变老
const HEADS := ["head", "iris", "white", "line", "lash", "brow", "mouth"]


## 街坊 id 这个岁数用的模型名；没有自己那颗头的回空的
static func who(id: String, age: int) -> String:
	var i := 0
	while age >= int(UNTIL[i]):
		i += 1
	i = clampi(i, int(LEAST.get(id, 0)), int(MOST.get(id, 3)))
	var path := "%s%s_%s.res" % [HOME, id, AGES[i]]
	if not ResourceLoader.exists(path):
		return ""
	return "%s@%s_%s" % [KIN[id][i], id, AGES[i]]


## 各岁数借谁的身子（和 friends.py 的 kin 一样，头是照着那副脖子捏的）
const KIN := {
	"tian": ["folk_boy", "folk_worker", "folk_uncle", "folk_uncle"], "wei": ["folk_boy", "folk_man", "folk_man", "folk_man"],
	"duan": ["", "folk_worker", "folk_worker", "folk_worker"], "ding": ["", "", "", "folk_grandpa"], "he": ["", "folk_man", "folk_man", "folk_grandpa"],
	"fang": ["folk_girl", "folk_woman", "folk_aunt", "folk_granny"], "qin": ["folk_girl", "folk_woman", "folk_aunt", "folk_granny"],
	"yuan": ["", "folk_woman", "folk_aunt", "folk_granny"], "miao": ["folk_girl", "folk_woman", "folk_aunt", "folk_granny"],
	"bai": ["", "folk_man", "folk_man", "folk_grandpa"], "ma": ["", "folk_woman", "folk_aunt", "folk_granny"], "dong": ["folk_boy", "folk_man", "folk_man", "folk_man"],
}


static func body(id: String) -> String:
	return id.get_slice("@", 0)


static func face(id: String) -> String:
	return id.get_slice("@", 1) if "@" in id else ""


## 把读好的身子（figure3d 的 _read 出来的 m）换上这一颗头。可能在后台线程上跑，只动 m。lean 手机上从许挪多少米的那一级摊起
static func put(m: Dictionary, name: String, lean: Dictionary) -> void:
	var kit: Dictionary = (load(HOME + name + ".res") as Resource).get_meta("friend")
	var parts := []
	for q: Array in m.parts:
		if not q[0] in HEADS:
			parts.append(q)
	for k: String in HEADS:
		var from: float = lean.get(k, 0.0) if kit.packs[k].has("steps") else 0.0
		m[k] = Pack.open(kit.packs[k], "far", from)
		m.packs = m.get("packs", {})
		m.packs.erase(k)
		if from > 0.0:
			m.packs[k] = kit.packs[k].duplicate()
		parts.append([k, m[k], kit.skins[k].duplicate()])
	m.parts = parts
	m.meta = kit.meta
	for k: String in ["skin", "mask", "ink", "iris"]:
		var file := "%s%s_%s.webp" % [HOME, name, k]
		m["tex_" + k] = load(file) if ResourceLoader.exists(file) else load("%s%s_%s.webp" % [HOME, name.get_slice("_", 0), k])
	m.friend = {"bare": not (kit.drop as Array).is_empty(), "girth": float(kit.girth), "hips": float(kit.meta.spec.hip_y), "chest": float(kit.meta.spec.shoulder_y)}
	m.own_hair = {"mesh": Pack.open(kit.packs.hair, "far"), "tones": kit.hair}
	m.extra = {} if not kit.has("extra") else {"mesh": kit.extra, "pal": kit.pal}


## 借来的衣服改一改：帽子、眼镜、头花摘掉（全挂在头骨上的那几块），腰身放宽、收窄几厘米
static func alter(mesh: ArrayMesh, skin: Skin, how: Dictionary) -> ArrayMesh:
	if not bool(how.bare) and is_zero_approx(float(how.girth)):
		return mesh
	var a := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var joints: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := joints.size() / v.size()
	var kind := PackedByteArray()          # 每根骨头：1 头，2 躯干
	for i in skin.get_bind_count():
		var n := str(skin.get_bind_name(i))
		kind.append(1 if n == "head" else (2 if n in ["hips", "spine", "chest"] else 0))
	var gone := PackedByteArray()
	gone.resize(v.size())
	var low := float(how.hips) - 0.02
	var high := float(how.chest)
	for i in v.size():
		var on := 0.0
		var trunk := 0.0
		for k in per:
			var w := weights[i * per + k]
			if w > 0.0:
				var b := kind[joints[i * per + k]]
				if b == 1:
					on += w
				elif b == 2:
					trunk += w
		if on > 0.98 and bool(how.bare):
			gone[i] = 1
		elif trunk > 0.0:
			# 肚子那一圈最宽，往胸口、往胯收回去；前头多出一点，后腰少
			var u := (v[i].y - low) / (high - low)
			var ring := exp(-pow((u - 0.28) / 0.34, 2.0)) * trunk * float(how.girth)
			var out := Vector2(v[i].x, v[i].z)
			if out.length() > 0.02:
				out = out.normalized() * ring * (0.75 + 0.45 * maxf(out.normalized().y, 0.0))
				v[i] += Vector3(out.x, 0.0, out.y)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_INDEX] = _less(a[Mesh.ARRAY_INDEX], gone)
	var lods := {}
	var raw: Dictionary = (mesh.get("_surfaces") as Array)[0]
	var list: Array = raw.get("lods", [])
	for i in range(0, list.size(), 2):
		var bytes: PackedByteArray = list[i + 1]
		var idx := PackedInt32Array()
		if v.size() <= 65536:
			idx.resize(bytes.size() / 2)
			for t in idx.size():
				idx[t] = bytes.decode_u16(t * 2)
		else:
			idx = bytes.to_int32_array()
		idx = _less(idx, gone)
		if not idx.is_empty():
			lods[float(list[i])] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods, mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	return m


static func _less(idx: PackedInt32Array, gone: PackedByteArray) -> PackedInt32Array:
	var out := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		if gone[idx[t]] + gone[idx[t + 1]] + gone[idx[t + 2]] < 3:
			out.append_array([idx[t], idx[t + 1], idx[t + 2]])
	return out
