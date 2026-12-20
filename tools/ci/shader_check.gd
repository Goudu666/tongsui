extends SceneTree
## 把 client/shaders 下所有 .gdshader 用真渲染器编一遍（tools/ci/shader_check.sh 调）。
## 无头模式（--headless）用的是空渲染器，着色器根本不编：写错了单测照样全绿，进了游戏才是一片白。
## 这里只管加载，编不过引擎自己会打 SHADER ERROR，外面的脚本数这一行。


func _initialize() -> void:
	var paths := _walk("res://shaders")
	for p in paths:
		var sh := load(p) as Shader
		if sh == null:
			printerr("SHADER ERROR: 读不进来 ", p)
			continue
		# 挂到材质上再读一遍参数表：编不过的着色器参数表是空的，也在这儿露出来
		var m := ShaderMaterial.new()
		m.shader = sh
		RenderingServer.get_shader_parameter_list(sh.get_rid())
	print("SHADERS %d" % paths.size())
	quit()


func _walk(dir: String) -> Array:
	var out: Array = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gdshader"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_walk(dir.path_join(d)))
	out.sort()
	return out
