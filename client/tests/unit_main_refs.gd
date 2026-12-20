extends SceneTree
## 帮手脚本里写的 m.xxx / main.xxx，main.gd 上真有（不需要服务器）：
##   godot --headless --path client -s res://tests/unit_main_refs.gd
## main.gd 的页面一块块搬进了 ui/ 下的帮手（LegacyUI.new(self)、LobbyPages.new(self)……），帮手拿着 `var m: Node`，
## 碰 main 的东西全是 m.xxx。m 是 Node，编译器不查 xxx 在不在：main.gd 里改个名、搬走一个函数，
## 帮手照样读得进来，要等真机上点到那一页才报「Invalid call」。这里把每个 m.xxx 对一遍 main.gd 的函数、变量、常量、信号。
## 只认顶层写着 `var m` 或 `var main` 的脚本；字符串和注释里的不算。
## m.get("xxx") / m.call("xxx") / m.has_method("xxx") 这种拿名字去问的也查：对不上时它们不报错，只是悄悄拿到 null。
## m.dock.time_left() 这样两截的，第二截对着那个帮手的脚本查。

const MAIN := "res://scripts/main.gd"

var fails := 0


func _walk(dir: String, out: PackedStringArray) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_walk(dir.path_join(d), out)


## main.gd 自己的成员，加上 Node 一路继承下来的
func _members() -> Dictionary:
	var script: GDScript = load(MAIN)
	var have := {}
	for it in script.get_script_method_list():
		have[it.name] = true
	for it in script.get_script_property_list():
		have[it.name] = true
	for it in script.get_script_signal_list():
		have[it.name] = true
	for k in script.get_script_constant_map():
		have[k] = true
	for it in ClassDB.class_get_method_list("Node"):
		have[it.name] = true
	for it in ClassDB.class_get_property_list("Node"):
		have[it.name] = true
	for it in ClassDB.class_get_signal_list("Node"):
		have[it.name] = true
	return have


## main.gd 手里的帮手（`var dock: ActionDock` 配 `const ActionDock := preload(...)`）：成员名 → 那个脚本上有的东西。
## 页面搬出去以后，别处写的是 m.dock.time_left() 这样两截的，第二截也要对
func _helpers() -> Dictionary:
	var text := FileAccess.get_file_as_string(MAIN)
	var paths := {}
	for hit in RegEx.create_from_string("(?m)^const (\\w+) := preload\\(\"(res://[^\"]+\\.gd)\"\\)").search_all(text):
		paths[hit.get_string(1)] = hit.get_string(2)
	var out := {}
	for hit in RegEx.create_from_string("(?m)^var (\\w+): (\\w+)\\b").search_all(text):
		if not paths.has(hit.get_string(2)):
			continue
		var script: GDScript = load(paths[hit.get_string(2)])
		var have := {}
		for it in script.get_script_method_list():
			have[it.name] = true
		for it in script.get_script_property_list():
			have[it.name] = true
		for it in script.get_script_signal_list():
			have[it.name] = true
		for k in script.get_script_constant_map():
			have[k] = true
		var base := script.get_instance_base_type()
		for it in ClassDB.class_get_method_list(base):
			have[it.name] = true
		for it in ClassDB.class_get_property_list(base):
			have[it.name] = true
		for it in ClassDB.class_get_signal_list(base):
			have[it.name] = true
		out[hit.get_string(1)] = have
	return out


## 去掉一行里的字符串和注释，剩下的才是代码
func _code(line: String) -> String:
	var out := ""
	var i := 0
	while i < line.length():
		var c := line[i]
		if c == "#":
			break
		if c == "\"" or c == "'":
			var j := i + 1
			while j < line.length() and line[j] != c:
				j += 2 if line[j] == "\\" else 1
			out += "\"\""
			i = j + 1
			continue
		out += c
		i += 1
	return out


func _init() -> void:
	var have := _members()
	var helpers_of := _helpers()
	var deep := 0
	var files := PackedStringArray()
	_walk("res://scripts", files)
	files.sort()
	var decl := RegEx.create_from_string("(?m)^var (m|main)\\b")
	var helpers := 0
	var refs := 0
	for path in files:
		if path == MAIN:
			continue
		var text := FileAccess.get_file_as_string(path)
		var d := decl.search(text)
		if d == null:
			continue
		helpers += 1
		var use := RegEx.create_from_string("(?<![\\w.])%s\\.([A-Za-z_]\\w*)(?:\\.([A-Za-z_]\\w*))?" % d.get_string(1))
		var ask := RegEx.create_from_string("(?<![\\w.])%s\\.(?:get|set|call|call_deferred|has_method)\\(\\s*&?\"([A-Za-z_]\\w*)\"" % d.get_string(1))
		var n := 0
		for line in text.split("\n"):
			n += 1
			for hit in use.search_all(_code(line)):
				refs += 1
				var name := hit.get_string(1)
				if not have.has(name):
					fails += 1
					print("✗ %s:%d 用了 %s.%s，main.gd 上没有这个成员" % [path, n, d.get_string(1), name])
				elif helpers_of.has(name) and hit.get_string(2) != "":
					deep += 1
					if not helpers_of[name].has(hit.get_string(2)):
						fails += 1
						print("✗ %s:%d 用了 %s.%s.%s，%s 那个脚本上没有这个成员" % [path, n, d.get_string(1), name, hit.get_string(2), name])
			for hit in ask.search_all(line.get_slice("#", 0)):
				refs += 1
				var asked := hit.get_string(1)
				if not have.has(asked):
					fails += 1
					print("✗ %s:%d 拿名字 \"%s\" 去问 %s，main.gd 上没有这个成员" % [path, n, asked, d.get_string(1)])
	if helpers_of.size() < 6:
		fails += 1
		print("✗ main.gd 手里只认出 %d 个帮手，是不是写法变了（`var x: Xxx` 配 `const Xxx := preload(...)`）" % helpers_of.size())
	if helpers < 8 or refs < 300:
		fails += 1
		print("✗ 只找到 %d 个帮手、%d 处引用，是不是写法变了（顶层 `var m: Node`）" % [helpers, refs])
	print("✓ %d 个帮手脚本里 %d 处 m.xxx，main.gd 上都有（其中 %d 处是 m.帮手.xxx，帮手上也有）" % [helpers, refs, deep] if fails == 0 else "✗ %d 处对不上" % fails)
	quit(1 if fails > 0 else 0)
