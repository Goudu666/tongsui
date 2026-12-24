extends SceneTree
## 歇着（world3d/rest3d.gd）：没人碰就画慢挡，手一碰、自己一走、牌一弹马上醒；整页的纸盖住街景时 3D 停下（stage3d.gd 的 nap）。
## 跑：godot --headless --path client -s res://tests/unit_rest.gd
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const Rest3D := preload("res://scripts/world3d/rest3d.gd")
var fails := 0
var main: Node
var rest: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _initialize() -> void:
	_run()


## 过这么久（不等真的时间）
func _pass(secs: float) -> void:
	for i in ceili(secs / 0.05):
		rest._process(0.05)


func _run() -> void:
	Stage3D.set_mode("on", false)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 3:
		await process_frame
	main = current_scene
	main._start_preview()
	for i in 3:
		await process_frame
	main.fx.set_process(false)
	for i in 200:
		if not main.fx.is_busy():
			break
		main.fx.dismiss()
		await process_frame
	rest = main.get_children().filter(func(n: Node) -> bool: return n.get_script() == Rest3D)[0]
	rest.set_process(false)
	var s3: Node = main.world.stage3d

	_pass(3.0)
	check(Stage3D._idle, "站着没人碰，该歇着")
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	rest._input(tap)
	_pass(0.05)
	check(not Stage3D._idle, "手一碰该马上醒")
	_pass(1.0)
	check(not Stage3D._idle, "刚松手一秒还不该歇：列表还在滑")
	_pass(1.0)
	check(Stage3D._idle, "松手两秒该歇了")

	var a: Node2D = main.world.me()
	a.set_process(false)
	a.walking = true
	_pass(5.0)
	check(not Stage3D._idle, "自己点着走，一路都不该歇")
	main.world.led = true
	_pass(3.0)
	check(Stage3D._idle, "日子自己过、人自己走，看着就行，该歇着")
	main.world.led = false
	a.walking = false
	_pass(3.0)

	main.modal.visible = true
	_pass(0.1)
	check(not Stage3D._idle, "牌刚弹出来那几下该顺")
	_pass(3.0)
	check(Stage3D._idle, "读着牌该歇着")
	main.modal.visible = false

	Stage3D.smooth = true
	_pass(5.0)
	check(not Stage3D._idle, "要更顺的不歇")
	Stage3D.smooth = false

	check(s3.vp.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "街景该画着")
	s3.nap("album", true)
	s3.nap("duo", true)
	check(s3.vp.render_target_update_mode == SubViewport.UPDATE_DISABLED and s3.glow_vp.render_target_update_mode == SubViewport.UPDATE_DISABLED, "整页盖着，3D 该停")
	check(s3.root3d.process_mode == Node.PROCESS_MODE_DISABLED, "整页盖着，人偶该停")
	s3.nap("album", false)
	check(s3.vp.render_target_update_mode == SubViewport.UPDATE_DISABLED, "还有一层盖着，不该醒")
	s3.show_scene(main.world.scene)
	check(s3.vp.render_target_update_mode == SubViewport.UPDATE_DISABLED, "盖着的时候换了图，也不该画")
	s3.nap("duo", false)
	check(s3.vp.render_target_update_mode == SubViewport.UPDATE_ALWAYS and s3.root3d.process_mode == Node.PROCESS_MODE_INHERIT, "都掀开了该接着画")
	main.sysmenu.open_album()
	check(s3.vp.render_target_update_mode == SubViewport.UPDATE_DISABLED, "翻相册的时候街景该停")
	main.sysmenu.album.close()
	check(s3.vp.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "合上相册街景该回来")
	if fails == 0:
		print("✓ unit_rest：歇着、醒来、盖住就停")
	quit(1 if fails > 0 else 0)
