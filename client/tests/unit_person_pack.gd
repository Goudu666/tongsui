extends SceneTree
## 人物网格的包（import/pack_person.gd）：近看、台上两份，每一级减面都不许拉出长片。
## 出过一回：台上那份改号时连原来的一起改了，近看那份退远一点，手和脖子之间就扯出一大片皮（拍照、相册里看得见）。
const Pack := preload("res://scripts/world3d/person_pack.gd")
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


func _initialize() -> void:
	var bad := 0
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
		print("✓ 人物网格的包：%d 张皮每一级减面都没扯坏" % seen)
	quit(1 if bad else 0)
