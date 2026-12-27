extends SceneTree
## 画画的成品（scripts/pursuit/paint_art.gd）：几种纸、几样手艺，挨着摆成一张大图看。
##   --only=live 开着真的 3D 舞台，站到几处地方现画（走 PaintArt.of，和游戏里一样），左边是当时的画面，右边是画出来的。
##   xvfb-run -a godot --path client --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 -s ../tools/shots/paint.gd -- --out=/tmp/paint [--from=a.jpg,b.jpg] [--only=look,sit] [--tags=water,oil] [--who=1,2]
## --only=photo 看照的相：四五种手生的毛病、黑白、照人的那几样；live 里也各照一张。
## --from 是拿来画的底子（游戏里拍的图），不给就用章首画。look 画景，sit 画人。
const Art := preload("res://scripts/pursuit/paint_art.gd")
var opt := {"out": "/tmp/paint", "from": "", "only": "look,sit", "who": "", "tags": "crayon,pencil,water,oil,illustration,mural"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(opt.out)
	_run()


func _run() -> void:
	if "live" in opt.only:
		await _live()
	var host := Node.new()
	root.add_child(host)
	await process_frame
	if "look" in opt.only:
		var from: Array = Array(str(opt.from).split(",", false))
		if from.is_empty():
			from = ["res://art/keyart/ch1.jpg", "res://art/keyart/ch4.jpg", "res://art/keyart/home_compound.jpg"]
		for i in from.size():
			var img: Image = load(from[i]).get_image() if str(from[i]).begins_with("res:") else Image.load_from_file(from[i])
			var sheet: Array = []
			for q in [32, 60, 90]:
				for tag in str(opt.tags).split(","):
					sheet.append(await Art.brush(host, img, {"id": 7 + i, "tag": tag, "q": q}))
			_sheet(sheet, str(opt.tags).split(",").size(), "look_%d" % i)
	if "photo" in opt.only:
		await _photos(host)
	if "sit" in opt.only:
		var sheet: Array = []
		var at := 0
		for w: Dictionary in [
			{"m": "first", "tag": "crayon", "age": 6, "q": 22}, {"m": "ta", "tag": "portrait", "age": 11, "q": 40}, {"m": "ta", "tag": "portrait", "age": 16, "q": 60}, {"m": "ta", "tag": "portrait", "age": 24, "q": 85}, {"m": "ta_mid", "tag": "portrait", "age": 42, "q": 85}, {"m": "ta_old", "tag": "portrait", "age": 70, "q": 95},
			{"m": "pupil", "tag": "class", "age": 50, "q": 25}, {"m": "postman", "tag": "portrait", "age": 14, "q": 45}, {"m": "ma", "tag": "portrait", "age": 18, "q": 65}, {"m": "couple", "tag": "portrait", "age": 25, "q": 75}, {"m": "neighbor", "tag": "portrait", "age": 33, "q": 88}, {"m": "stallday", "tag": "portrait", "age": 30, "q": 70}]:
			at += 1
			if opt.who != "" and not str(at) in str(opt.who).split(","):
				continue
			w.id = 10 + at
			w.by = "qing"
			w.at = "river|1200|autumn|900|1"
			var src: Image = await Art._sit(host, w)
			if src == null:
				printerr("没拍着")
				quit(1)
				return
			sheet.append(await Art.brush(host, src, w))
		_sheet(sheet, mini(6, sheet.size()), "sit" + str(opt.who).replace(",", "_"))
	quit()


## 照的相：头两排是景（手生到手熟，彩色、黑白），底下是照人的那几样
func _photos(host: Node) -> void:
	var keys := ["res://art/keyart/ch1.jpg", "res://art/keyart/ch4.jpg", "res://art/keyart/home_compound.jpg", "res://art/keyart/ch7.jpg", "res://art/keyart/ch2.jpg"]
	var sheet: Array = []
	for i in 10:
		var w := {"id": 1 + i, "p": "photo", "m": "snap", "tag": "photo" if i % 5 < 3 else "bw", "q": 30 if i < 5 else 84}
		sheet.append(await Art.brush(host, load(keys[i % 5]).get_image(), w))
	_sheet(sheet, 5, "photo_look")
	sheet = []
	var at := 30
	for a: Array in [["tafirst", "studio", 11, 40], ["tasecret", "studio", 24, 66], ["tayears", "studio", 70, 92], ["portrait", "studio", 30, 70], ["hands", "bw", 30, 72], ["family", "studio", 40, 80], ["window", "studio", 35, 90], ["half", "studio", 50, 90], ["mended", "studio", 50, 90], ["heir", "photo", 60, 60]]:
		at += 1
		var w := {"id": at, "p": "photo", "m": a[0], "tag": a[1], "age": a[2], "q": a[3], "by": "qing", "at": "river|1200|autumn|900|1"}
		var src: Image = await Art._sit(host, w)
		sheet.append(await Art.brush(host, src, w))
	_sheet(sheet, 5, "photo_sit")


## 真舞台上现画：哪张图、站哪儿、几点、什么季节、TA 离多远、画材、手艺
func _live() -> void:
	const Stage3D := preload("res://scripts/world3d/stage3d.gd")
	Stage3D.set_mode("on", false)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 3:
		await process_frame
	var main: Node = current_scene
	main._start_preview()
	var w: Node = main.world
	var n := 0
	for a: Array in [["river", 900, 1080, "autumn", 170, "water", 70, "young"], ["building", 900, 960, "summer", 120, "crayon", 34, "childhood"], ["park", 900, 600, "spring", 190, "oil", 92, "middle"], ["river", 1500, 1230, "winter", 4000, "pencil", 60, "teen"]]:
		if not w.scenes.has(a[0]):
			print("没有这张图 ", a[0], w.scenes.keys())
			continue
		n += 1
		var sc: Dictionary = w.scenes[a[0]]
		var y := float(sc.floors[sc.floors.size() - 1])
		w.me().position = Vector2(a[1], y)
		w.me().walk_target = w.me().position
		var ta: Node2D = w.actors.mei
		ta.position = Vector2(float(a[1]) + float(a[4]), y)
		ta.net_target = ta.position
		ta.walk_target = ta.position
		w._enter_scene(sc)
		w.set_stage(a[7])
		w.set_season(a[3], 0)
		main._preview_minute = float(a[2])
		w._frame_camera(sc)
		w.camera.reset_smoothing()
		for i in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		var full := root.get_texture().get_image()
		var work := {"id": 100 + n, "p": "paint", "m": "x", "tag": a[5], "q": a[6], "age": 20, "by": "qing", "title": "河边", "at": "%s|%d|%s|%d|1" % [a[0], a[1], a[3], a[2]]}
		var src: Image = await Art.look(main, work)
		var done: Image = await Art.brush(main, src, work)
		var shot := work.duplicate()
		shot.merge({"p": "photo", "m": "place", "tag": "photo" if n % 2 else "bw", "q": 88}, true)
		(await Art.brush(main, await Art.look(main, shot), shot)).save_jpg("%s/live_photo_%d.jpg" % [opt.out, n], 0.9)
		full.convert(Image.FORMAT_RGB8)
		full.resize(int(done.get_height() * float(full.get_width()) / full.get_height()), done.get_height())
		var big := Image.create(full.get_width() + done.get_width(), done.get_height(), false, Image.FORMAT_RGB8)
		big.blit_rect(full, Rect2i(Vector2i.ZERO, full.get_size()), Vector2i.ZERO)
		done.convert(Image.FORMAT_RGB8)
		big.blit_rect(done, Rect2i(Vector2i.ZERO, done.get_size()), Vector2i(full.get_width(), 0))
		big.save_jpg("%s/live_%d.jpg" % [opt.out, n], 0.9)
		print("SHOT live_", n)


func _sheet(all: Array, cols: int, name: String) -> void:
	var one: Vector2i = all[0].get_size()
	var big := Image.create(one.x * cols, one.y * ceili(float(all.size()) / cols), false, Image.FORMAT_RGB8)
	for i in all.size():
		big.blit_rect(all[i], Rect2i(Vector2i.ZERO, one), Vector2i(i % cols, i / cols) * one)
	big.save_jpg("%s/%s.jpg" % [opt.out, name], 0.9)
	print("SHOT ", name)
