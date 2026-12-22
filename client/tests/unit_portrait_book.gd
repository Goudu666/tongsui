extends SceneTree
## 从首页翻阅人物册，切年龄、动作和镜头，不另开一局或改动地图的画面模式。
const Book := preload("res://scripts/ui/portrait_book.gd")
const World := preload("res://scripts/world3d/stage3d.gd")
var errors := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("✗ ", label)
		errors += 1


func _initialize() -> void:
	process_frame.connect(_test, CONNECT_ONE_SHOT)


func _test() -> void:
	World.enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main._show_portraits()
	await process_frame
	var book: Book = main.screen.get_child(0)
	var stage := book._turntable
	check(main._page_id == "portraits" and not main.sysmenu.button.visible, "人物册单独翻开")
	check(stage._person.role == "qing" and stage._person.stage == "teen" and stage._close, "默认看少年")
	for size in [Vector2(2400, 1080), Vector2(1500, 1080)]:
		book.size = size
		var page := book._page
		check(page.position.x >= -0.1 and page.position.y >= -0.1, "窄屏和宽屏左上不出界")
		check((page.position + page.size * page.scale).x <= size.x + 0.1, "纸张右边不越界")
		for b in book._buttons:
			check(b.get_rect().end.x < Book.PAGE.x and b.get_rect().end.y < Book.PAGE.y, "按钮留在纸上")
			for other in book._buttons:
				check(b == other or not b.get_rect().intersects(other.get_rect()), "按钮不重叠")
	for role in ["qing", "mei"]:
		book._buttons[int(role == "mei")].pressed.emit()
		for i in Book.STAGES.size():
			book._buttons[2 + i].pressed.emit()
			check(stage._person.stage == Book.STAGES[i] and stage._person.role == role, "两个人各有五个年龄")
			# 衣服和身子是同一张蒙皮网格：有皮、绑着骨架、骨架里有上身这根骨头，上身一弯衣服就跟着
			var skel: Skeleton3D = stage._person.get_node("skeleton")
			var cloth: MeshInstance3D = skel.get_node("body")
			var at := skel.find_bone("spine")
			var before := skel.get_bone_global_pose(at)
			stage._person.j.spine.rotation.x += 0.3
			stage._person._pose_bones()
			check(cloth.skin != null and cloth.mesh != null and not before.is_equal_approx(skel.get_bone_global_pose(at)), "衣片跟着上身")
	var figure := stage._person
	for i in Book.POSES.size():
		book._select(2, i)
		stage._process(0.05)
		check(stage._person == figure and stage._pose == Book.POSES[i], "切动作不换人")
		check(stage._props.visible == (Book.POSES[i] in ["read", "kite"]), "书和风筝只在对应动作出现")
	var angle := stage._angle
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	book._drag(down)
	var move := InputEventMouseMotion.new()
	move.relative = Vector2(80, 2)
	book._drag(move)
	check(not is_equal_approx(angle, stage._angle), "拖动人物转身")
	angle = stage._angle
	down.pressed = false
	book._drag(down)
	book._drag(move)
	check(is_equal_approx(angle, stage._angle), "松手后转到的位置不变")
	down.pressed = true
	down.button_index = MOUSE_BUTTON_WHEEL_DOWN
	book._drag(down)
	check(not stage._close and is_equal_approx(angle, stage._angle), "拉远镜头保留朝向")
	book.closed.emit()
	await process_frame
	await process_frame
	check(not is_instance_valid(stage) and main._page_id == "title", "合上书回标题并释放人物舞台")
	check(not World.enabled, "独立看人物不会开启地图的 3D 模式")
	main.queue_free()
	await process_frame
	if not errors:
		print("✓ 人物册：十套造型、六种动作、翻页、拖动、缩放和释放")
	quit(1 if errors else 0)
