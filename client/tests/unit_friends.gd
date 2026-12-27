extends SceneTree
## 有名有姓的街坊朋友（不需要服务器）：godot --headless --path client -s res://tests/unit_friends.gd
## 每位每个岁数都有自己的头，换得上、四季的衣服都穿得上，手里该有的东西在手里，长高了头发跟着长。

const Figure := preload("res://scripts/world3d/figure3d.gd")
const Friend := preload("res://scripts/world3d/friend3d.gd")
const Book := preload("res://scripts/ui/folk_book.gd")
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const AGE := [9, 26, 50, 72]

var fails := 0
var count := 0


func check(ok: bool, what: String) -> void:
	count += 1
	if not ok:
		fails += 1
		print("✗ ", what)


func _build(id: String, band: int, more := {}) -> Node3D:
	var row: Array = Stage3D.FOLK_LOOK[Friend.body(id).trim_prefix("folk_")]
	var f := Figure.new()
	root.add_child(f)
	f.build("folk", row[0], {"model": id, "height": row[1], "old": band == 3, "pal": {"top": "#6A7C92", "trim": "#445566", "bottom": row[3][0]}}.merged(more, true))
	return f


func _mesh(f: Node3D, key: String) -> MeshInstance3D:
	for m: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
		if str(m.name) == key:
			return m
	return null


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	for d: Dictionary in Book.defs(content):
		if not Friend.KIN.has(str(d.id)):      # 不算错：新添的先用路人的脸
			print("　%s 还没有自己的头，tools/art/anime/friends.py 里添一位" % d.name)
	check(Friend.who("nobody", 30) == "", "不认识的人该回空的")
	var seen := {}
	for id: String in Friend.KIN:
		var faces := 0
		for b in 4:
			var name := Friend.who(id, AGE[b])
			check(name != "", "%s %d 岁没有头" % [id, AGE[b]])
			var key := name.get_slice("@", 1)
			if name == "" or seen.has(key):
				continue
			seen[key] = true
			faces += 1
			var f := _build(name, b)
			var head := _mesh(f, "head")
			var plain := _build(Friend.body(name), b)
			check(head != null and head.mesh != _mesh(plain, "head").mesh, key + " 用的还是路人的脸")
			var hair := _mesh(f, "hair")
			check(hair != null and hair.mesh != _mesh(plain, "hair").mesh, key + " 用的还是路人的头发")
			for k: String in ["iris", "white", "line", "lash", "brow", "mouth", "cloth"]:
				check(_mesh(f, k) != null, "%s 少了 %s" % [key, k])
			# 帽子、眼镜摘干净：布里不该再有全挂在头骨上的面
			if bool(f._model(name).friend.bare):
				check(_on_head(_mesh(f, "cloth")) < 120, key + " 借来的帽子、眼镜还在头上")      # 立领尖上有二三十个点本来就跟着头
			for season: String in ["summer", "winter"]:
				var g := _build(name, b, {"season": season})
				check(_mesh(g, "cloth") != null, "%s 穿不上 %s 的衣服" % [key, season])
				g.free()
			f.free()
			plain.free()
		check(faces == int(Friend.MOST.get(id, 3)) - int(Friend.LEAST.get(id, 0)) + 1, id + " 几个岁数的头数目不对")
	# 小孩一年年长高：头发要跟着头一起长（以前过了一米二就露出光头）
	for tall: float in [0.95, 1.13, 1.43]:
		var f := _build("folk_girl@fang_childhood", 0, {"height": tall})
		var skull: Transform3D = f._skel.global_transform * f._skel.get_bone_global_pose(f._skel.find_bone("head"))
		var big := skull.basis.get_scale().y
		check(absf(_mesh(f, "hair").global_transform.basis.get_scale().y / big - 1.0) < 0.01, "%.2f 米高的时候头发和头不是一个尺寸" % tall)
		check(absf(_mesh(f, "extra").global_transform.basis.get_scale().y / big - 1.0) < 0.01, "%.2f 米高的时候眼镜和头不是一个尺寸" % tall)
		f.free()
	# 手里的东西：站着、望着街景拎着，手上有活就收起来
	for id: String in ["duan", "ding", "he", "bai"]:
		var f := _build(Friend.who(id, 70 if id == "ding" else 50), 3 if id == "ding" else 2)
		f.posed = false
		f.air = {}
		for loop: String in ["", "gaze", "sweep"]:
			f.loop = loop
			for i in 12:
				f.animate(0.05)
			check(f.bag != null and (f.bag.node != null and f.bag.node.visible) == (loop != "sweep"), "%s 在「%s」的时候手里的东西不对" % [id, loop])
		if f.bag != null and f.bag.node != null:
			check(f.bag.node.find_children("*", "MeshInstance3D", true, false).size() <= 1, id + " 手里的东西没焊成一张")
		f.free()
	print("%s unit_friends：%d 项，%d 项不对" % ["✓" if fails == 0 else "✗", count, fails])
	quit(1 if fails > 0 else 0)


func _on_head(mi: MeshInstance3D) -> int:
	var a := mi.mesh.surface_get_arrays(0)
	var joints: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := joints.size() / (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var head := -1
	for i in mi.skin.get_bind_count():
		if str(mi.skin.get_bind_name(i)) == "head":
			head = i
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var n := 0
	for i in idx:
		for k in per:
			if joints[i * per + k] == head and weights[i * per + k] > 0.99:
				n += 1
	return n
