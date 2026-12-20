extends SceneTree
## 把一张照片显影成卡片，存成 PNG：看「显影」的管线（scripts/ui/develop.gd）印出来好不好看。
##   godot --path client --rendering-driver opengl3 --script ../tools/shots/develop.gd -- --in=<照片> --out=<卡片.png>
##     --split=0.5   青和梅在哪儿交界    --swap   左梅右青    --turn=1   顺时针转几个 90 度
##     --plates=1,0.5,0   三块版（青、梅、墨）各印到哪儿：出「印到一半」的图
## 没有显示器的机器套一层 xvfb-run。

const Develop := preload("res://scripts/ui/develop.gd")


func _initialize() -> void:
	var src := ""
	var out := "card.png"
	var split := 0.5
	var swap := false
	var turns := 0
	var plates := [1.0, 1.0, 1.0]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--in="):
			src = a.substr(5)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--split="):
			split = float(a.substr(8))
		elif a == "--swap":
			swap = true
		elif a.begins_with("--turn="):
			turns = int(a.substr(7))
		elif a.begins_with("--plates="):
			var parts := a.substr(9).split(",")
			for i in mini(3, parts.size()):
				plates[i] = float(parts[i])
	var img := Image.load_from_file(src)
	if img == null or img.is_empty():
		printerr("读不到照片：", src)
		quit(1)
		return
	var dev: Node = Develop.new()
	root.add_child(dev)
	dev.set_photo(img)
	for i in turns:
		dev.turn()
	dev.set_split(split, swap)
	dev.set_plates(plates[0], plates[1], plates[2])
	for i in 4:
		await process_frame
	var card: Image = await dev.bake()
	var err := card.save_png(out) if card != null else ERR_CANT_CREATE
	print("✓ " if err == OK else "✗ ", out)
	quit(0 if err == OK else 1)
