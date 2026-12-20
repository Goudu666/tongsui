extends SceneTree
## 「显影」管线的单测（不需要服务器，也不需要显卡）：godot --headless --path client -s res://tests/unit_develop.gd
## 查的是算出来的东西：色阶怎么定、照片的 EXIF 方向怎么摆、横竖卡片多大、没有显卡时老实返回空。
## 印出来好不好看靠 tools/shots/develop.gd 出图。

const Develop := preload("res://scripts/ui/develop.gd")

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _ramp(from: float, to: float, n := 200) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in n:
		out.append(lerpf(from, to, float(i) / float(n - 1)))
	return out


func _initialize() -> void:
	# 色阶
	var even := Develop.levels_of(_ramp(0.0, 1.0))
	check(even.x < 0.05 and even.y > 0.95 and absf(even.z - 1.0) < 0.12, "明暗匀的照片不动它：%s" % even)
	var dark := Develop.levels_of(_ramp(0.02, 0.3))
	check(dark.y < 0.32 and dark.x < 0.05, "暗的照片把白点拉下来：%s" % dark)
	var dim := PackedFloat32Array()
	for i in 200:
		dim.append(0.1 if i < 150 else 0.9)  # 逆光：大半是暗的
	var back := Develop.levels_of(dim)
	check(back.z < 1.0 and back.z >= 0.55, "大半是暗的：提亮中间调（gamma < 1），但有底：%s" % back)
	var flat := Develop.levels_of(_ramp(0.5, 0.52))
	check(flat.y - flat.x >= 0.079, "一片灰不硬拉：%s" % flat)
	check(Develop.levels_of(PackedFloat32Array([0.5])) == Vector3(0.0, 1.0, 1.0), "量不到几个点就用默认的")

	# EXIF 方向
	check(Develop.orientation_turn(1) == {"quarter": 0, "mirror": false}, "方向 1：不动")
	check(Develop.orientation_turn(6) == {"quarter": 1, "mirror": false}, "方向 6（手机竖着拍）：顺时针转一下")
	check(Develop.orientation_turn(8) == {"quarter": 3, "mirror": false}, "方向 8：转三下")
	check(Develop.orientation_turn(3) == {"quarter": 2, "mirror": false}, "方向 3：倒过来")
	check(bool(Develop.orientation_turn(2).mirror) and int(Develop.orientation_turn(99).quarter) == 0, "镜像的、认不得的")

	# 横竖
	var dev: Node = Develop.new()
	root.add_child(dev)
	dev.set_photo(Image.create(1200, 900, false, Image.FORMAT_RGB8))
	check(dev.card_size() == Vector2i(800, 600) and not dev.portrait, "横着的照片出横卡")
	dev.set_photo(Image.create(900, 1200, false, Image.FORMAT_RGB8))
	check(dev.card_size() == Vector2i(600, 800) and dev.portrait, "竖着的照片出竖卡")
	dev.set_photo(Image.create(1200, 900, false, Image.FORMAT_RGB8), 6)
	check(dev.portrait and dev.quarter == 1, "存成横的、EXIF 说是竖着拍的：转过来，出竖卡")
	dev.turn()
	check(not dev.portrait and dev.quarter == 2, "手动再转一下：又横过来了")
	dev.set_photo(Image.create(4000, 3000, false, Image.FORMAT_RGB8))
	check(dev.texture() != null, "大照片先缩小，卡片那张贴图一直在")
	dev.set_camera(ImageTexture.create_from_image(Image.create(64, 48, false, Image.FORMAT_R8)), Vector2(1280, 720), true, 5, true)
	check(dev.live and dev.quarter == 1 and dev.mirror and dev.card_size() == Vector2i(800, 600), "取景：卡片永远横着")
	dev.set_split(2.0, true)
	check(is_equal_approx(dev.split, 0.9) and dev.swap, "交界线不出卡片")
	# 没有显卡（--headless）时烤不出图：返回空，不卡住
	await process_frame
	var card: Image = await dev.bake()
	check(card == null or card.get_size() == dev.card_size(), "烤出来的图就是卡片那么大（没有显卡时是空）")

	print("✓ unit_develop" if fails == 0 else "✗ unit_develop：%d 处" % fails)
	quit(1 if fails > 0 else 0)
