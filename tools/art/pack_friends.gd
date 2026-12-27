extends SceneTree
## 把 friends.py 捏好的头压成 client/art3d/humans/friends/<谁>_<岁数>.res，贴图转 webp。分两步，中间让引擎导入一遍（减面、压包和别的人物走同一道）：
##   godot --headless --path client -s ../tools/art/pack_friends.gd -- lay /tmp/friends
##   godot --headless --path client --import
##   godot --headless --path client -s ../tools/art/pack_friends.gd -- pack /tmp/friends
## 中间那些 glb 放在 client/art3d/humans/friends/raw/，第二步完了自己删掉，不进仓库。

const Pack := preload("res://scripts/world3d/person_pack.gd")
const Friend := preload("res://scripts/world3d/friend3d.gd")
const Figure := preload("res://scripts/world3d/figure3d.gd")
const RAW := "res://art3d/humans/friends/raw/"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var from := args[1]
	var names := []
	for f in DirAccess.get_files_at(from):
		if f.ends_with("_friend.json"):
			names.append(f.trim_suffix("_friend.json"))
	DirAccess.make_dir_recursive_absolute(RAW)
	if args[0] == "lay":
		var note := FileAccess.get_file_as_string("res://art3d/humans/folk_man.glb.import")
		var cut := note.substr(note.find("[params]"))
		for n: String in names:
			for tail: String in ["", "_wear", "_more"]:
				var src := from.path_join(("wear/" if tail == "_wear" else "") + n + tail + ".glb")
				if FileAccess.file_exists(src):
					var to := RAW + "folk_" + n + tail + ".glb"
					DirAccess.copy_absolute(src, ProjectSettings.globalize_path(to))
					var out := FileAccess.open(to + ".import", FileAccess.WRITE)
					out.store_string("[remap]\n\nimporter=\"scene\"\nimporter_version=1\ntype=\"PackedScene\"\n\n[deps]\n\nsource_file=\"%s\"\n\n%s" % [to, cut])
		print("摆好 %d 颗头，去导入" % names.size())
		quit()
		return
	var total := 0
	for n: String in names:
		var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from.path_join(n + "_friend.json")))
		var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from.path_join(n + ".json")))
		var kit := {"meta": meta, "hair": info.hair, "drop": info.drop, "girth": info.girth, "kin": info.kin, "packs": {}, "skins": {}}
		var scene := (load(RAW + "folk_" + n + ".glb") as PackedScene).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			var key := Figure._own_name(str(mi.name), [])
			if key in Friend.HEADS:
				kit.packs[key] = mi.get_meta(Pack.KEY)
				kit.skins[key] = Figure._plain_skin(mi.skin, meta.joints)
		scene.free()
		scene = (load(RAW + "folk_" + n + "_wear.glb") as PackedScene).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			kit.packs.hair = mi.get_meta(Pack.KEY)
		scene.free()
		if ResourceLoader.exists(RAW + "folk_" + n + "_more.glb"):
			scene = (load(RAW + "folk_" + n + "_more.glb") as PackedScene).instantiate()
			for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
				kit.extra = Pack.open(mi.get_meta(Pack.KEY), "far")
			scene.free()
			var pal := PackedVector3Array()
			for c: String in info.extra:
				var q := Color(c)
				pal.append(Vector3(q.r, q.g, q.b))
			pal.resize(16)
			kit.pal = pal
		var res := Resource.new()
		res.set_meta("friend", kit)
		var path := Friend.HOME + n + ".res"
		var e := ResourceSaver.save(res, path, ResourceSaver.FLAG_COMPRESS)
		for k: String in ["skin", "mask", "ink", "iris"]:
			var im := Image.load_from_file(from.path_join("%s_%s.png" % [n, k]))
			if k == "iris":                         # 一辈子一双眼睛，四个岁数用同一张
				if FileAccess.file_exists(Friend.HOME + n.get_slice("_", 0) + "_iris.webp") and not n.ends_with("_old"):
					continue
				im.resize(512, 512, Image.INTERPOLATE_LANCZOS)
			elif k == "skin" or k == "mask":
				im.resize(512, 512, Image.INTERPOLATE_LANCZOS)
			var to: String = Friend.HOME + ("%s_iris" % n.get_slice("_", 0) if k == "iris" else "%s_%s" % [n, k]) + ".webp"
			im.save_webp(to, k == "skin" or k == "iris", 0.93)
			# 压法、缩小图照街坊那张（不带缩小图的话，双眼皮那条细线远看成了虚线）
			var how := FileAccess.get_file_as_string("res://art3d/humans/folk_woman_%s.webp.import" % k)
			if k == "skin" or k == "iris":      # 颜色是一大片一大片的，按照片压：包里小四分之三，同时在场的就一两位，显存多占不了多少
				how = how.replace("compress/mode=4", "compress/mode=1").replace("compress/mode=0", "compress/mode=1").replace("lossy_quality=0.7", "lossy_quality=0.88")
				how = how.replace("size_limit=512", "size_limit=256")
			FileAccess.open(to + ".import", FileAccess.WRITE).store_string("[remap]\n\nimporter=\"texture\"\ntype=\"CompressedTexture2D\"\n\n[deps]\n\nsource_file=\"%s\"\n\n%s" % [to, how.substr(how.find("[params]"))])
		var size := FileAccess.get_file_as_bytes(path).size()
		total += size
		print("%s %s %d KB" % [n, error_string(e), size / 1024])
	for f in DirAccess.get_files_at(RAW):
		DirAccess.remove_absolute(RAW + f)
	DirAccess.remove_absolute(RAW)
	print("一共 %d 颗，%d KB" % [names.size(), total / 1024])
	quit()
