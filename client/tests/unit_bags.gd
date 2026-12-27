extends SceneTree
## 身上挎的东西（bags3d.gd、tools/art/bags.gd）：每身衣服都烘过带子；带子贴着布、不陷进身子；走一段包跟得上、荡得不过头。
const Figure := preload("res://scripts/world3d/figure3d.gd")
const Bags := preload("res://scripts/world3d/bags3d.gd")
var bad := 0


func _need(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		printerr("✗ ", what)


func _initialize() -> void:
	Figure.humans = true
	for who: String in Bags.OF:
		var seasons := [""]
		for n in DirAccess.get_files_at("res://art3d/humans"):
			if n.begins_with(who + "_") and n.ends_with("_wear.glb.import"):
				seasons.append(n.trim_prefix(who + "_").trim_suffix("_wear.glb.import"))
		for season: String in seasons:
			var f: Node3D = Figure.new()
			root.add_child(f)
			f.build(who.get_slice("_", 0), who.get_slice("_", 1), {"season": season})
			f.set_process(false)
			if season == "swim":        # 下水不背包
				_need(f.bag == null, "%s 背着包就下水了" % f.wearing)
				f.free()
				continue
			var b: RefCounted = Bags.wear(f)
			if f.wearing in Bags.OWN:
				_need(b == null, "%s 自己就带着包，不该再挂一只" % f.wearing)
			elif b == null:
				_need(false, "%s 没烘过带子：跑 godot --headless --path client -s ../tools/art/bags.gd" % f.wearing)
			else:
				_strap(f, b)
				if season == "":
					_walk(f, b)
			f.free()
	print("✓ 身上挎的东西" if bad == 0 else "✗ 身上挎的东西：%d 处" % bad)
	quit(1 if bad else 0)


## 带子每一点的权重加起来是一；离布不超过一拃（悬空的那截归包）
func _strap(f: Node3D, b: RefCounted) -> void:
	var a: Array = (b.strap as MeshInstance3D).mesh.surface_get_arrays(0)
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var off := 0
	for i in range(0, w.size(), 4):
		off += int(absf(w[i] + w[i + 1] + w[i + 2] + w[i + 3] - 1.0) > 0.02)
	_need(off == 0, "%s 的带子有 %d 个点权重不满" % [f.wearing, off])
	var box: AABB = (b.strap as MeshInstance3D).mesh.get_aabb()
	_need(box.end.y > float(f._spec.shoulder_y) - 0.04, "%s 的带子没搭到肩上" % f.wearing)
	_need(box.size.length() < f.height * 0.75, "%s 的带子飞出去了：%.2f 米" % [f.wearing, box.size.length()])


## 走两秒：包离挂它的骨头不越走越远，也不翻过来
func _walk(f: Node3D, b: RefCounted) -> void:
	f.walking = true
	var bone: int = f._skel.find_bone(str(Bags.WAY[b.kind].bone))
	var least := 1.0
	var far := [9.0, 0.0]
	for i in 60:
		f.phase += 0.03
		f.animate(1.0 / 30.0)
		b.step(1.0 / 30.0)
		var t: Transform3D = (b.body as Node3D).transform
		least = minf(least, t.basis.y.normalized().dot((f._skel.get_bone_global_pose(bone) * (b._rest as Transform3D)).basis.y.normalized()))
		var d := t.origin.distance_to(f._skel.get_bone_global_pose(bone).origin)
		far = [minf(far[0], d), maxf(far[1], d)]
	_need(least > 0.90, "%s 走路时包荡得太开：%.2f" % [f.wearing, least])
	_need(far[1] - far[0] < 0.08, "%s 走路时包离身子忽近忽远 %.0f 毫米" % [f.wearing, (far[1] - far[0]) * 1000.0])
	f.walking = false
