extends SceneTree
## 街坊朋友那十二位的画像：一位一行、四个年纪一列，拍成 client/art/folks/friends.png（client/scripts/ui/folk_book.gd 的 FACES）。
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path client --rendering-driver opengl3 --script "$PWD/tools/shots/folk_faces.gd" [-- --out=路径]
## 改了 content/folk.yaml 里谁的 top（衣裳颜色）、先后，或者人物模子换了，重拍一回。

const Book := preload("res://scripts/ui/folk_book.gd")
const Friend := preload("res://scripts/world3d/friend3d.gd")
const Portrait := preload("res://scripts/world3d/portrait_stage.gd")
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const N := 2  ## 拍两倍大再缩，边上不毛


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "res://art/folks/friends.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	var defs := Book.defs(content)
	var c := Book.CELL
	RenderingServer.render_loop_enabled = false  # 只画要拍的那几帧（没显卡的机器上一帧一秒）
	var sheet := Image.create(c * Book.BANDS.size(), c * defs.size(), false, Image.FORMAT_RGBA8)
	for i in defs.size():
		var d: Dictionary = defs[i]
		for b in Book.BANDS.size():
			var years := [9, 26, 50, 72][b] as int
			var age := years - int(d.born)
			var kind := Book.kind(d, age)
			var row: Array = Stage3D.FOLK_LOOK[kind]
			var top := Color(str(d.top))
			var pal := {"top": "#" + top.to_html(false), "trim": "#" + top.darkened(0.26).to_html(false), "bottom": row[3][i % row[3].size()]}
			if kind == "granny":
				pal.erase("trim")
			elif kind == "woman":
				pal.inner = pal.top
			elif kind == "girl":
				pal.top = pal.bottom
			var st := Portrait.new()
			st.size = Vector2(c, c) * N
			var own := Friend.who(str(d.id), Book.years(d, age))
			st.dress = {"model": own if own != "" else "folk_" + kind, "season": "", "girl": str(d.sex) == "f", "old": row[0] == "old", "height": row[1], "pal": pal, "stance": ""}
			root.add_child(st)
			st.show_model("folk", str(row[0]), "idle", true)
			var who: Node3D = st._person
			# 挑这个人歇着手、睁着眼的一刻：手上的小动作一圈一圈来（motion3d.gd 的 HABIT），取两回中间
			var habit: Dictionary = who.HABIT
			if habit.has("folk_" + kind):
				var lap := float(habit["folk_" + kind][0]) * (0.88 + 0.24 * fmod(who._seed * 7.3, 1.0))
				who._t = (ceilf(who._seed * 5.3 / lap) + 0.97) * lap - who._seed * 5.3 - 1.5
			for f in 30:
				who._blink_t = 99.0
				who._blink_at = -1.0
				who._fix_t = 99.0
				who._fix = Vector2.ZERO
				who.animate(0.05)
			st.set_process(false)
			st.rotate_by(deg_to_rad(14.0 if i % 2 == 0 else -14.0) - st._angle)  # 稍微侧着点，挨着的两位朝着两边
			await process_frame
			# 头摆到格子正当中
			var head: Vector2 = st._camera.unproject_position(st._person.j.head.global_position) / Vector2(st._view.size)
			st._camera.h_offset += (head.x - 0.5) * 2.0 * tan(deg_to_rad(st._camera.fov * 0.5)) * st._camera.position.distance_to(st._person.j.head.global_position)
			RenderingServer.render_loop_enabled = true
			for f in 3:
				await process_frame
			RenderingServer.render_loop_enabled = false
			var img := st.picture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.resize(c, c, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(img, Rect2i(0, 0, c, c), Vector2i(b * c, i * c))
			st.free()
	sheet.save_png(out)
	print("✓ ", out)
	quit()
