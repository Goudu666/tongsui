extends SceneTree
## godot --headless --path client -s res://tests/unit_photo_studio.gd
## 不用显卡，检查取景坐标、哪些人入画、进出照相馆和中途被打断。

const Studio := preload("res://scripts/ui/photo_studio.gd")
const Stage := preload("res://scripts/world3d/stage3d.gd")
const PuppetShow := preload("res://scripts/world/puppet_show.gd")
var fails := 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("✗ ", what)


func _run() -> void:
	check(Studio.frame(Vector2(2400, 1080)) == Rect2(240, 0, 1920, 1080), "宽屏裁左右")
	check(Studio.frame(Vector2(1920, 1440)) == Rect2(0, 180, 1920, 1080), "平板裁上下")
	var dev := Studio.Develop.new(true)
	check(dev.card_size() == Vector2i(Studio.Postcard.WINDOW.size), "显影和纸上照片窗一样大")
	dev.free()
	Stage.enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var menu = main.sysmenu
	await process_frame
	await process_frame
	check(not menu.camera_button.visible, "标题页不拍照")
	main._start_preview()
	for i in 3:
		await process_frame
	var world = main.world
	var zoom: Vector2 = world.camera.zoom
	var mask := root.canvas_cull_mask
	check(menu.camera_button.visible and menu.camera_button.get_rect().end.x < menu.button.position.x, "相机在菜单左边")
	menu.camera_button.pressed.emit()
	await process_frame
	await process_frame
	var st: Control = menu.studio
	check(not main.ui.visible and not world.controllable and not menu.button.visible, "取景时不点地图，界面收起")
	check((root.canvas_cull_mask & Studio.Overlay.LABEL_LAYER) == 0, "收起世界里的标签和气泡")
	check(world.camera.zoom.x > zoom.x and st._description().date == "随手留影", "逛逛不把临时年龄印上去")
	main.offline_preview = false
	var a = world.actors.qing
	var b = world.actors.mei
	check(st._description().names == a.display_name, "在同一张图的两头，只印相框内的人")
	main.offline_preview = true
	a.position = PuppetShow.AT
	a.walk_target = a.position
	b.position = a.position - Vector2(120, 0)
	b.net_target = b.position
	for i in 3:
		await process_frame
	main.offline_preview = false
	check(st._description().names == "青  ×  梅" and st._swap, "两人都入画，落款顺序固定，色版跟人调换")
	main.offline_preview = true
	var view := Studio.frame(st.size)
	check(view.has_point(world.get_canvas_transform() * (a.position - Vector2(0, 372))), "近景能看到戏台顶")
	menu._back()
	await process_frame
	await process_frame
	check(world.controllable and main.ui.visible and world.camera.zoom == zoom, "返回后可以走，镜头归位")
	check(menu.studio == null and root.canvas_cull_mask == mask, "标签重新露出来")
	menu.camera_button.pressed.emit()
	main.modal.visible = true
	await process_frame
	await process_frame
	check(menu.studio == null and main.ui.visible and not menu.camera_button.visible, "弹窗到来时照相馆让开")
	if fails == 0:
		print("✓ unit_photo_studio：画幅、同框、纸卡、镜头、返回和弹窗")
	quit(1 if fails > 0 else 0)
