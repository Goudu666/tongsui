extends SceneTree
## 高通显卡上人不能成格地破（tiles3d.gd）：godot --headless --path client -s res://tests/unit_tiles.gd
## 真显卡这里没有，看得住的是写法：人身上每一份着色器都自己报深度，都在名单里，换上去还编得过（编没编过由 client_unit.sh 找 SHADER ERROR）。
const Tiles := preload("res://scripts/world3d/tiles3d.gd")
const Figure := preload("res://scripts/world3d/figure3d.gd")
var fails := 0


func _no(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


## 连 #include 一起看：fragment 第一行是不是 OWN_DEPTH
func _own(path: String) -> bool:
	var code := FileAccess.get_file_as_string(path)
	if "void fragment() {" in code:
		return code.get_slice("void fragment() {", 1).strip_edges().begins_with("OWN_DEPTH") and "own_depth.gdshaderinc" in code
	for line in code.split("\n"):
		if line.begins_with("#include"):
			var inc := line.get_slice("\"", 1)
			if _own(inc if inc.begins_with("res://") else path.get_base_dir().path_join(inc)):
				return true
	return false


func _init() -> void:
	for gpu in ["Adreno (TM) 830", "ANGLE (Qualcomm, Adreno (TM) 740, OpenGL ES 3.2)"]:
		_no(Tiles.fussy(gpu), "没认出高通的显卡：" + gpu)
	for gpu in ["Mali-G715", "Apple GPU", "Xclipse 940", "llvmpipe (LLVM 15.0.7, 256 bits)", ""]:
		_no(not Tiles.fussy(gpu), "把别家的显卡认成高通的了：" + gpu)
	for file: String in Tiles.WORN:
		var path: String = Tiles.DIR % file
		_no(_own(path), "%s 的 fragment 第一行不是 OWN_DEPTH，高通的手机上会成格地破" % file)
		_no(Tiles.HEAD in FileAccess.get_file_as_string(path), "%s 头一行不是 %s，换不上去" % [file, Tiles.HEAD])
	Tiles.guard(true)
	var line: Shader = Figure.LINE   # 直接写 Figure.LINE.code，脚本编译的时候就把旧的字算死了
	_no("#define TILE_GPU" in line.code and not "define LATE" in line.code, "描边没退回实的那份")
	for who in ["qing", "mei"]:
		for age in ["childhood", "teen", "young", "middle", "old"]:
			var f: Node3D = Figure.new()
			root.add_child(f)
			f.build(who, age)
			for mi: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
				var m: Material = mi.material_override
				while m != null:
					if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
						var s := (m as ShaderMaterial).shader
						_no(s.resource_path.get_file().get_basename() in Tiles.WORN or s.resource_path.get_file() in ["contact.gdshader", "blob.gdshader"], "%s %s 身上的 %s 用了 %s，不在 tiles3d.gd 的名单里" % [who, age, mi.name, s.resource_path])
						_no("#define TILE_GPU" in s.code or not s.resource_path.get_file().get_basename() in Tiles.WORN, "%s 没换上" % s.resource_path)
					m = m.next_pass
			f.free()
	print("✓ 人身上 %d 份着色器在高通的显卡上都自己报深度" % Tiles.WORN.size() if fails == 0 else "✗ %d 处不对" % fails)
	quit(1 if fails > 0 else 0)
