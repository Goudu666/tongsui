extends SceneTree
## 画画的成品（scripts/pursuit/paint_art.gd）：几种纸、几样手艺，挨着摆成一张大图看。
##   xvfb-run -a godot --path client --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 -s ../tools/shots/paint.gd -- --out=/tmp/paint [--from=a.jpg,b.jpg] [--only=look,sit] [--tags=water,oil] [--who=1,2]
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


func _sheet(all: Array, cols: int, name: String) -> void:
	var one: Vector2i = all[0].get_size()
	var big := Image.create(one.x * cols, one.y * ceili(float(all.size()) / cols), false, Image.FORMAT_RGB8)
	for i in all.size():
		big.blit_rect(all[i], Rect2i(Vector2i.ZERO, one), Vector2i(i % cols, i / cols) * one)
	big.save_jpg("%s/%s.jpg" % [opt.out, name], 0.9)
	print("SHOT ", name)
