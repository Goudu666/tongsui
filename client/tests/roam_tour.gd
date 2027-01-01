extends Node
## 装好的包在真安卓系统上走一圈（.github/workflows/walk.yml 换成主场景打进包里，tools/ci/device_tour.sh 看着日志拍屏）：
## 正式的主界面，规则在手机里跑，从投胎开一局，走进城，牵手，换块，看地图，开菜单。
## 打 [tour] SHOT <名字> 就拍一张，打 [tour] DONE 算走完。模拟器里没有真显卡，帧率不作数，看的是起得来、画得对、不闪退。
const Bot := preload("res://tests/two_lives.tscn")      ## 从标题到能自己走，照屏幕上的按钮点过去
const Box := preload("res://scripts/net/rules_box.gd")
var bot: Node
var m: Node
var c: Node3D          ## 走着玩的城（walk/walk.gd）


func _ready() -> void:
	if not Box.available():
		print("[tour] SCRIPT ERROR 规则机没装进来")
		return
	bot = Bot.instantiate()
	bot.given = {"solo": "qing", "city": "", "fast": "6", "think": "0.2"}
	bot._done = true
	add_child(bot)
	m = bot.m
	await _wait(3.0)
	await _shot("title")
	await _play(1)
	c = m.world.city
	print("[tour] 城开了，几岁 ", m.world.age, " 哪一块 ", c.Map.area)
	await _shot("yard")
	c.walk_to(c.Map.P["桥心"])
	await _wait(4.0)
	await _shot("street")          # 这一站 device_tour.sh 会切到后台二十秒再回来
	await _play(0)
	c.open_map()
	await _wait(1.0)
	await _shot("map")
	c.map_page.close()
	await _shot("market")          # 这一站换系统主题色、大字号
	await _play(0)
	var gate: Dictionary = c.Map.MOUTHS.filter(func(g: Dictionary) -> bool: return g.to == "yangfang")[0]      # 换到河南边那一块
	await c.travel("yangfang", gate.land, gate.face)
	await _wait(1.0)
	print("[tour] 换到 ", c.Map.area)
	await _shot("over")
	m.sysmenu.open()
	await _shot("menu")
	print("[tour] DONE")


## 机器人接着往下过，过到第 day 天、手上没事、能自己走了为止
func _play(day: int) -> void:
	bot._moved_at = bot._now()      # 拍照那阵它歇着，不算「停了多久没动」
	bot._done = false
	RenderingServer.render_loop_enabled = false      # 没有真显卡，这一路不画，省得十五分钟走不完
	var calm := 0
	while calm < 4:
		await _wait(0.25)
		calm = calm + 1 if m.world != null and bot._turn >= day and m.world.controllable and not m.modal.visible and not m.drama.on and not m.fx.is_busy() else 0
	bot._done = true
	RenderingServer.render_loop_enabled = true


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
