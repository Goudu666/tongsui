extends SceneTree
## 看写出来的字：内容里进作品单子的每一样，手生、手熟各写一张，拼成一张大图。不用服务器，几秒钟。
##   godot --path client --rendering-driver opengl3 --script ../tools/shots/ink.gd -- --out=/tmp/ink [--only=door,half]
## --wall 是挂到家里墙上什么样：上一排这台手机上写过的，下一排没写过、拿字体顶上的

const Nest := preload("res://scripts/world3d/nest3d.gd")
const Set3D := preload("res://scripts/world3d/set3d.gd")
const Art := preload("res://scripts/ui/ink_art.gd")


func _initialize() -> void:
	var out := "/tmp/ink"
	var only: Array = []
	if "--wall" in OS.get_cmdline_user_args():
		await _wall()
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			only = Array(a.trim_prefix("--only=").split(","))
	DirAccess.make_dir_recursive_absolute(out)
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	var host := Node.new()
	root.add_child(host)
	await process_frame
	var shots: Array = []
	var n := 0
	for d: Dictionary in content.pursuits.list:
		if d.id != "ink":
			continue
		for w: Dictionary in d.ways:
			for m: Dictionary in w.makes:
				if not m.has("ink") or (not only.is_empty() and not m.id in only):
					continue
				n += 1
				for q: float in ([0.12, 0.92] if only.is_empty() else [0.05, 0.35, 0.65, 0.95]):
					var work := {"id": n, "p": "ink", "m": m.id, "tag": m.tag, "by": "qing" if n % 2 else "mei"}
					var got: Image = await Art.make(host, content, work, q, {"qing": "阿蘅", "mei": "小满"})
					got.save_jpg("%s/%s_%02d.jpg" % [out, m.id, int(q * 100)], 0.92)
					shots.append(got)
	var cols := 8
	var cell := Vector2i(300, 300)
	var sheet := Image.create(cols * cell.x, ceili(float(shots.size()) / cols) * cell.y, false, Image.FORMAT_RGB8)
	for i in shots.size():
		var im: Image = shots[i]
		var k := minf(float(cell.x - 8) / im.get_width(), float(cell.y - 8) / im.get_height())
		im.resize(int(im.get_width() * k), int(im.get_height() * k), Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(i % cols, i / cols) * cell + (cell - im.get_size()) / 2)
	sheet.save_jpg(out + "/sheet.jpg", 0.92)
	print("✓ %d 张 → %s" % [shots.size(), out])
	quit()


class Main extends Node:
	var content := {}


func _wall() -> void:
	var main := Main.new()
	main.content = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	root.add_child(main)
	await process_frame
	var list := [["rain", "scroll", 0.95], ["bigone", "scroll", 0.8], ["fu", "fu", 0.7], ["again2", "couplet", 0.8], ["signs", "board", 0.8], ["cool", "fan", 0.8], ["first", "trace", 0.05]]
	var tex := {}
	for i in list.size():
		var w := {"id": 20 + i, "p": "ink", "m": list[i][0], "tag": list[i][1], "by": "qing"}
		tex[w.id] = ImageTexture.create_from_image(await Art.make(main, main.content, w, list[i][2], {"qing": "阿蘅"}))
	var set3d := Set3D.new()
	root.add_child(set3d)
	set3d._begin()
	set3d.bc("goods", Vector3(5.2, 1.6, -0.05), Vector3(12, 4.6, 0.1), 0.0, 0.0, Color("#e6dcc6"))
	for row in 2:
		Nest.picture = (func(w: Dictionary) -> Texture2D: return tex[w.id]) if row == 0 else Callable()
		for i in list.size():
			var one := Nest.new()
			one.s = set3d
			one.root = set3d
			one.o = Vector3(0.8 + i * 1.45, 2.5 - row * 1.75, 0.0)
			one.k = 1.0
			one._work({"id": 20 + i, "p": "ink", "m": list[i][0], "tag": list[i][1], "title": "字"}, main)
	set3d._commit(set3d, true)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.75, 0.73, 0.74)
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 0.6
	sun.look_at_from_position(Vector3(-3, 5, 5), Vector3.ZERO)
	root.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 3.9
	cam.position = Vector3(5.15, 1.72, 6)
	root.add_child(cam)
	cam.current = true
	root.size = Vector2i(1600, 600)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/ink/wall.png")
	quit()
