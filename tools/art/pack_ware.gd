extends SceneTree
## 把 build_ware.py 写的 out/ware.json 装成 client/art3d/props/ware.res（带 -- trade 就是 trade.json 装成 trade.res，play 同理）。
##   godot --headless --path client -s ../tools/art/pack_ware.gd
## 这些东西拿在人手里，用人身上那套料（figure.gdshader）：颜色收进调色板，UV.x 记第几格，UV2.x 是描边粗细。
## 尺寸化成「占身高几分之几」（真人一米七），用的时候乘 height。

const OUT := "res://art3d/props/%s.res"
const TALL := 1.70


func _initialize() -> void:
	var which := "ware"
	for a in OS.get_cmdline_user_args():
		if a in ["trade", "play"]:
			which = a
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../tools/art/out/%s.json" % which)))
	var book := {}
	for n: String in d:
		var v: Array = d[n].v
		var nn: Array = d[n].n
		var c: Array = d[n].c
		var pal := PackedVector3Array()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(0, v.size(), 3):
			var tone := Vector3(c[i], c[i + 1], c[i + 2])
			if not tone in pal:
				pal.append(tone)
			st.set_uv(Vector2((pal.find(tone) + 0.5) / 16.0, 0.0))
			st.set_uv2(Vector2(1.0, 0.0))
			st.set_normal(Vector3(nn[i], nn[i + 1], nn[i + 2]))
			st.add_vertex(Vector3(v[i], v[i + 1], v[i + 2]) / TALL)
		st.index()
		pal.resize(16)
		book[n] = {"mesh": st.commit(), "pal": pal}
	var out := Resource.new()
	out.set_meta("ware", book)
	var e := ResourceSaver.save(out, OUT % which, ResourceSaver.FLAG_COMPRESS)
	print("装好 %d 件：%s" % [book.size(), error_string(e)])
	quit(0 if e == OK else 1)
