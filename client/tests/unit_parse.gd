extends SceneTree
## 每个脚本都读得进来（不需要服务器）：godot --headless --path client -s res://tests/unit_parse.gd
## 别的单测只碰得到它们用到的脚本；一个没人测到的界面脚本写错一个字，要等真机上点到那一页才炸。
## 这里把 res://scripts 和 res://tests 下的 .gd 挨个 load 一遍：解析不过、类型对不上、preload 的资源没了，都在这儿报。
## （tools/shots 下的截图脚本在 res:// 外面，不归这儿管。）

var fails := 0


func _walk(dir: String, out: PackedStringArray) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_walk(dir.path_join(d), out)


func _init() -> void:
	var files := PackedStringArray()
	_walk("res://scripts", files)
	_walk("res://tests", files)
	files.sort()
	for path in files:
		var s: Variant = load(path)
		if not (s is GDScript) or not (s as GDScript).can_instantiate():
			fails += 1
			print("✗ 读不进来：", path)
	if files.size() < 80:
		fails += 1
		print("✗ 只找到 %d 个脚本，是不是目录挪了" % files.size())
	print("✓ %d 个脚本都读得进来" % files.size() if fails == 0 else "✗ %d 个脚本有问题" % fails)
	quit(1 if fails > 0 else 0)
