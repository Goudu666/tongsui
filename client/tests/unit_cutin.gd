extends SceneTree
## 卡片、年代页旁边站着的人（ui/cutin.gd、world3d/portrait_stage.gd 的 spread）：框外头多画一圈，人不许跟着挪、跟着变大。
##   godot --headless --path client -s res://tests/unit_cutin.gd

const Cutin := preload("res://scripts/ui/cutin.gd")

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _initialize() -> void:
	_run()


## 人身上这一点落在屏幕哪儿：贴图在控件里的位置加上镜头里的位置
func _at(st: Control, p: Vector3) -> Vector2:
	var image: TextureRect = st._image
	return st.position + image.position + (st._camera as Camera3D).unproject_position(p) / Vector2(st._view.size) * image.size


func _run() -> void:
	await process_frame
	root.size = Vector2i(1920, 1080)
	var cut := Cutin.new()
	root.add_child(cut)
	await process_frame
	cut.play([{"role": "qing", "stage": "middle", "side": -1, "at": 0.13}, {"role": "mei", "stage": "middle", "side": 1, "at": 0.87}], false)
	await process_frame
	for r in ["qing", "mei"]:
		var st: Control = cut._stages[r]
		var h: float = st._person.height
		var dots := [Vector3(0, h, 0), Vector3(0.3, h * 0.7, 0.1), Vector3(-0.3, h * 0.6, -0.1)]
		var wide := dots.map(func(p: Vector3) -> Vector2: return _at(st, p))
		check(st._spill.x > 0.0 or st._spill.y > 0.0, "%s 朝屏幕中间那边该多画一截" % r)
		var box := Rect2(st.position + st._image.position, st._image.size)
		check(cut.get_rect().grow(1.0).encloses(Rect2(box.position.max(Vector2.ZERO), Vector2.ONE)) and box.size.x > st.size.x, "%s 多画的那圈没贴出去" % r)
		check(st.picture() is AtlasTexture and absf(st.picture().get_size().aspect() - st.size.aspect()) < 0.01, "%s 拿去合影的还该是框里头那一块" % r)
		st.spread(0, 0, 0)
		await process_frame
		for i in dots.size():
			var off: float = (wide[i] as Vector2).distance_to(_at(st, dots[i]))
			check(off < 2.0, "%s 多画一圈以后人挪了 %.1f 点" % [r, off])
	print("✓ unit_cutin" if fails == 0 else "✗ unit_cutin 错 %d 处" % fails)
	quit(1 if fails else 0)
