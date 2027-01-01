extends Node
## 装好的包在真安卓系统上走一圈（.github/workflows/walk.yml 换成主场景打进包里，tools/ci/device_tour.sh 看着日志拍屏）：
## 正式的主界面，规则在手机里跑，从投胎开一局，走进城，牵手，换块，看地图，开菜单。
## 打 [tour] SHOT <名字> 就拍一张，打 [tour] DONE 算走完。模拟器里没有真显卡，帧率不作数，看的是起得来、画得对、不闪退。
const Main := preload("res://scenes/main.tscn")
const Box := preload("res://scripts/net/rules_box.gd")
var m: Node
var c: Node3D          ## 走着玩的城（walk/walk.gd）


func _ready() -> void:
	if not Box.available():
		print("[tour] SCRIPT ERROR 规则机没装进来")
		return
	m = Main.instantiate()
	add_child(m)
	await _wait(3.0)
	await _shot("title")
	m.lobby.show_solo()
	await _wait(2.0)
	m.net.create_lifeline("小满", true, "阿蘅", "qing")
	while m.world == null:
		await _wait(0.2)
	c = m.world.city
	await _free(5)
	print("[tour] 城开了，几岁 ", m.world.age, " 哪一块 ", c.Map.area)
	await _shot("yard")
	c.walk_to(c.Map.P["桥心"])
	await _wait(4.0)
	await _shot("street")          # 这一站 device_tour.sh 会切到后台二十秒再回来
	await _free(3)
	c.open_map()
	await _wait(1.0)
	await _shot("map")
	c.map_page.close()
	await _shot("market")          # 这一站换系统主题色、大字号
	await _free(3)
	var gate: Dictionary = c.Map.MOUTHS.filter(func(g: Dictionary) -> bool: return g.to == "yangfang")[0]      # 换到河南边那一块
	await c.travel("yangfang", gate.land, gate.face)
	await _wait(1.0)
	print("[tour] 换到 ", c.Map.area)
	await _shot("over")
	m.sysmenu.open()
	await _shot("menu")
	print("[tour] DONE")


## 卡片、开场戏都点过去，点到能自己走几下为止
func _free(calm: int) -> void:
	var n := 0
	var t0 := Time.get_ticks_msec()
	while n < calm and Time.get_ticks_msec() - t0 < 240000:
		await _wait(0.5)
		if m.fx.is_busy():
			for down: bool in [true, false]:
				var e := InputEventMouseButton.new()
				e.button_index = MOUSE_BUTTON_LEFT
				e.pressed = down
				e.position = Vector2(300, 500)
				e.global_position = e.position
				get_viewport().push_input(e)
			n = 0
		elif m.drama.on or m.modal.visible or not m.world.controllable:
			for b: Button in m.modal.find_children("*", "Button", true, false):
				if b.is_visible_in_tree() and not b.disabled:
					b.pressed.emit()
					break
			n = 0
		else:
			n += 1


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED: print("[tour] PAUSED")
		NOTIFICATION_APPLICATION_RESUMED: print("[tour] RESUMED")


func _wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout


func _shot(id: String) -> void:
	await _wait(2.0)
	print("[tour] SHOT ", id)
	if OS.has_feature("pc"):       # 在电脑上试这一圈：存一张就走
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("/tmp/shots3/tour_%s.jpg" % id)
		return
	await _wait(32.0 if id == "street" else (16.0 if id == "market" else 6.0))
