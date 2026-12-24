extends SceneTree
## 拍照的镜头（photo_rig3d.gd）和借来的钟点天气（stage3d.borrow_air）：不出范围、底片来回一样、还得干净。
##   godot --headless --path client -s res://tests/unit_photo_rig.gd
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const Rig := preload("res://scripts/world3d/photo_rig3d.gd")
var bad := 0


func ok(yes: bool, what: String) -> void:
	if not yes:
		bad += 1
		printerr("✗ " + what)


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var st := Stage3D.new()
	root.add_child(st)
	st.scene_id = "park"
	st.set_time(600.0, 0.0)
	st.set_season("spring", "")
	var rig := Rig.new(st)
	st.add_child(rig)
	st.lens = rig

	# 转不出、拉不出这张图许的范围
	rig.load_frame({"y": 170.0, "p": 80.0, "d": 90.0, "l": 500.0, "r": 60.0, "b": 3.0})
	var l := Rig.limits("park")
	ok(rig.yaw <= l.yaw and rig.pitch <= l.down and rig.mm <= Rig.LENS[-1] and absf(rig.roll) <= 20.0 and rig.blur <= 1.0, "镜头没收进范围里")
	rig.mark = Vector3(5, 0.3, 0)
	rig.pitch = -40.0
	st._sync_camera()
	ok(st.cam.global_position.y > 0.2 and st.cam.global_position.z >= Rig.Z_MIN - 0.001, "镜头钻到地底下、铺子里去了")

	# 底片来回一样
	rig.load_frame({"a": [3.21, 1.1, -0.2], "y": 12.5, "p": 3.0, "d": 6.2, "l": 50.0, "r": -4.0, "b": 0.6, "f": 0.0})
	var f := rig.frame()
	rig.load_frame({"a": [0, 1, 0], "y": 0, "p": 0, "d": 3, "l": 28})
	rig.load_frame(JSON.parse_string(JSON.stringify(f)))
	ok(rig.frame() == f, "底片存一遍再读回来不一样")

	# 虚化越大越虚，对焦面上不虚
	rig.blur = 0.2
	var soft := rig.power_at(4.0)
	rig.blur = 0.9
	ok(rig.power_at(4.0) > soft * 3.0, "光圈开大了没更虚")

	# 天的罩子认得现在这份天的代码
	var code := Rig.dome_shader(st.sky.shader).code
	ok(code.begins_with("shader_type spatial") and not code.contains("EYEDIR") and code.contains("ALBEDO ="), "天的罩子没改对")

	# 公园里下雪就飘雪；公交车里镜头也在车上，一片都不落
	st.weather = "snow"
	rig.aim(st.cam)
	var out: String = rig.air.kind
	st.scene_id = "bus"
	rig.aim(st.cam)
	ok(out == "snow" and rig.air.kind == "", "车厢里下起雪来了，或者公园里没下")
	st.scene_id = "park"
	st.weather = ""

	# 借来的钟点天气：借着的时候游戏里的钟走它的，还的时候放回最新的
	st.borrow_air({"minute": 1230.0, "night": Stage3D.night_at(1230.0), "weather": "rain"})
	ok(st.minute == 1230.0 and st.night == 1.0 and st.weather == "rain", "没借上")
	st.set_time(640.0, 0.0)
	st.set_season("spring", "snow", "snow")
	ok(st.minute == 1230.0 and st.weather == "rain", "借着的时候让游戏里的钟改掉了")
	st.borrow_air({})
	ok(st.minute == 640.0 and st.night == 0.0 and st.weather == "snow", "还回去的不是最新的")
	ok(Stage3D.night_at(290.0) == 1.0 and Stage3D.night_at(720.0) == 0.0 and Stage3D.night_at(1250.0) == 1.0, "天黑几成不对")

	rig.close()
	ok(st.lens == null and not st.vp.transparent_bg and st.post.get_shader_parameter("sharp") == st.vp.get_texture(), "收起相机没收干净")
	if bad == 0:
		print("✓ unit_photo_rig")
	quit(1 if bad else 0)
