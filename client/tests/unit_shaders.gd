extends SceneTree
## 每个着色器都编得过（不需要服务器）：godot --headless --path client -s res://tests/unit_shaders.gd
## 着色器写错了 Godot 只往日志里打一句 SHADER ERROR，脚本照常跑，用它的东西变成白模：单测全绿，真机上整条街是白的。
## （2026-12-20：surface.gdshader 的 light() 里读了 SPECULAR，main 上所有墙和地白了一天，CI 没拦住。）
## 这里把 res://shaders 下的 .gdshader 挨个读进来、各挂到一个材质上，逼它们编译；
## 编没编过脚本里问不出来，由 tools/ci/client_unit.sh 在日志里找 SHADER ERROR，找到就算这个单测没过。

func _walk(dir: String, out: PackedStringArray) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gdshader"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_walk(dir.path_join(d), out)


## 实的材质里只要有一个写模板，GL Compatibility 就强开一遍深度预画：全场的顶点多算三分之一，render_info 还不报
## （12-24：眉眼透刘海的记号写在头发、皮肤、眼白、衣服里，每一帧都白画一遍，没人看出来）
func _forces_prepass(code: String) -> bool:
	if not ("stencil_mode" in code and "write" in code.get_slice("stencil_mode", 1).get_slice(";", 0)):
		return false
	var soft := "blend_" in code or "depth_draw_never" in code or "depth_test_disabled" in code
	return not soft


func _init() -> void:
	var files := PackedStringArray()
	_walk("res://shaders", files)
	files.sort()
	var fails := 0
	var keep: Array = []
	for path in files:
		var s: Variant = load(path)
		if not (s is Shader):
			fails += 1
			print("✗ 读不进来：", path)
			continue
		var m := ShaderMaterial.new()
		m.shader = s
		keep.append(m)
		if _forces_prepass((s as Shader).code):
			fails += 1
			print("✗ %s 是实的，又写模板：引擎见了就把全场实的东西多画一遍（docs/STAGE3D.md「手机上」）。挪到半透明的那一遍去写" % path)
	if files.size() < 20:
		fails += 1
		print("✗ 只找到 %d 个着色器，是不是目录挪了" % files.size())
	print("✓ %d 个着色器都读得进来、编得过" % files.size() if fails == 0 else "✗ %d 个着色器有问题" % fails)
	quit(1 if fails > 0 else 0)
