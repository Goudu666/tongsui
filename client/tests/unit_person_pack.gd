extends SceneTree
## 人物网格的包（import/pack_person.gd）：近看、台上两份，每一级减面都不许拉出长片。
## 出过一回：台上那份改号时连原来的一起改了，近看那份退远一点，手和脖子之间就扯出一大片皮（拍照、相册里看得见）。
const Pack := preload("res://scripts/world3d/person_pack.gd")
const Figure := preload("res://scripts/world3d/figure3d.gd")
const HOME := "res://art3d/humans/"
const COARSE := 0.03   ## 比这还粗的几级（轮廓挪三厘米）只在人小成一个点时才用，不看
const LONG := 0.3      ## 手到脖子有六七十厘米，正经的减面最长也就二十来厘米


func _levels(m: ArrayMesh) -> Array:
	var out := [m.surface_get_arrays(0)[Mesh.ARRAY_INDEX]]      # 第 0 级，一个面不少
	var raw: Array = ((m.get("_surfaces") as Array)[0] as Dictionary).get("lods", [])
	var wide := m.surface_get_array_len(0) > 65535
	for i in range(1, raw.size(), 2):
		if float(raw[i - 1]) > COARSE:
			continue
		var b: PackedByteArray = raw[i]
		var idx := b.to_int32_array() if wide else PackedInt32Array()
		if not wide:
			for k in b.size() / 2:
				idx.append(b.decode_u16(k * 2))
		out.append(idx)
	return out


## 压进去再摊开要一个字节都不差：一段的、挨着放的（颜色加两套坐标）、几份接着放的（形态键），带小数的、不带的
func _round_trip() -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var bad := 0
	for n: int in [1, 7, 3000]:
		var numbers := func(many: int) -> PackedByteArray:
			var f := PackedFloat32Array()
			for i in many:
				f.append(rng.randi_range(-9000, 16000) / 8192.0)
			return f.to_byte_array()
		var bytes := func(many: int) -> PackedByteArray:
			var b := PackedByteArray()
			for i in many:
				b.append(rng.randi() & 255)
			return b
		var at: PackedByteArray = numbers.call(n * 3 * 2)
		var turn: PackedByteArray = bytes.call(n * 8 * 2)
		var tint: PackedByteArray = bytes.call(n * 4)
		var uv: PackedByteArray = numbers.call(n * 2)
		var stacked := at.slice(0, n * 12) + turn.slice(0, n * 8) + at.slice(n * 12) + turn.slice(n * 8)
		var beside := PackedByteArray()
		for i in n:
			beside.append_array(tint.slice(i * 4, i * 4 + 4) + uv.slice(i * 8, i * 8 + 8))
		if Pack._unsheet(Pack._sheet([[turn, 2, 1, 0]])) != turn \
				or Pack._unsheet(Pack._sheet([[at.duplicate(), 12, 2, 3], [turn, 8, 2, 0]])) != stacked \
				or Pack._unsheet(Pack._sheet([[tint, 4, 1, 0], [uv.duplicate(), 8, 1, 2]], true)) != beside:
			bad += 1
			printerr("✗ %d 个点压进去再摊开，不一样了" % n)
	return bad


## 手机上街坊只摊开前头一截点（Pack.open 的 from）：画出来的三角得和整份里那一级一个不差，点得真少了
func _lean(who: String, key: String, pack: Dictionary) -> int:
	var from: float = Figure.LEAN.get(key, 0.0)
	if from <= 0.0 or key == "bare":     # 冬天、夏天多露的那几块皮本来就没有更粗的一级
		return 0
	if not pack.has("steps"):
		printerr("✗ %s 的 %s 是旧脚本导的，手机上街坊的点一个也没省：跑 tools/ci/import_cache.sh check，再重新导入" % [who, key])
		return 1
	var all := Pack.open(pack)
	var thin := Pack.open(pack, "far", from)
	var s: Dictionary = (all.get("_surfaces") as Array)[0]
	var less: Dictionary = (thin.get("_surfaces") as Array)[0]
	var lods: Array = s.get("lods", [])
	var at := -1
	for i in range(0, lods.size(), 2):
		if float(lods[i]) <= from:
			at = i
	var v: PackedVector3Array = all.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var w: PackedVector3Array = thin.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var good: bool = less.index_data == (s.index_data if at < 0 else lods[at + 1]) and w == v.slice(0, w.size()) \
			and thin.get_blend_shape_count() == all.get_blend_shape_count() and thin.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() == int(less.index_count)
	for i: int in thin.surface_get_arrays(0)[Mesh.ARRAY_INDEX]:
		good = good and i < w.size()
	for b in thin.get_blend_shape_count():
		var a: PackedVector3Array = thin.surface_get_blend_shape_arrays(0)[b][Mesh.ARRAY_VERTEX]
		good = good and a == (all.surface_get_blend_shape_arrays(0)[b][Mesh.ARRAY_VERTEX] as PackedVector3Array).slice(0, a.size())
	good = good and thin.surface_get_arrays(0)[Mesh.ARRAY_WEIGHTS] == all.surface_get_arrays(0)[Mesh.ARRAY_WEIGHTS].slice(0, thin.surface_get_arrays(0)[Mesh.ARRAY_WEIGHTS].size())
	if key == "cloth" and w.size() > 4000:
		good = false
	if not good:
		printerr("✗ %s 的 %s 手机上摊开的那一截和整份对不上，或者没减下来（%d 个点）；模型是旧脚本导的就重新导入" % [who, key, w.size()])
	return 0 if good else 1


func _initialize() -> void:
	var bad := _round_trip()
	for file: String in ResourceLoader.list_directory(HOME):
		if file.begins_with("folk_") and file.ends_with(".glb"):
			var folk: Node = load(HOME + file).instantiate()
			for mi: MeshInstance3D in folk.find_children("*", "MeshInstance3D", true, false):
				bad += _lean(file, Figure._own_name(str(mi.name), []), mi.get_meta(Pack.KEY))
			folk.free()
	var seen := 0
	for file: String in ResourceLoader.list_directory(HOME):
		if not file.ends_with(".glb") or file.ends_with("_wear.glb"):
			continue
		var scene: Node = load(HOME + file).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			if not str(mi.name).begins_with("skin"):
				continue
			var pack: Dictionary = mi.get_meta(Pack.KEY)
			for which: String in ["near", "far"]:
				if not pack.has(which):
					continue
				seen += 1
				var m := Pack.open(pack, which)
				var v: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				var levels := _levels(m)
				for n in levels.size():
					var idx: PackedInt32Array = levels[n]
					var worst := 0.0
					for t in range(0, idx.size(), 3):
						worst = maxf(worst, maxf(v[idx[t]].distance_to(v[idx[t + 1]]), v[idx[t]].distance_to(v[idx[t + 2]])))
					if worst > LONG:
						bad += 1
						printerr("✗ %s 的皮（%s）减到第 %d 级，扯出一片 %.2f 米长的" % [file, which, n, worst])
		scene.free()
	if seen == 0:
		bad += 1
		printerr("✗ 一张皮都没读到")
	if bad == 0:
		print("✓ 人物网格的包：%d 张皮每一级减面都没扯坏，压进去摊开一字不差" % seen)
	quit(1 if bad else 0)
