extends Node
## 自由走的灰盒子在真安卓系统上走一圈（.github/workflows/walk.yml 换成主场景打进包里，tools/ci/device_tour.sh 看着日志拍屏）。
## 打 [tour] SHOT <名字> 就拍一张，打 [tour] DONE 算走完。模拟器里没有真显卡，帧率不作数，看的是起得来、画得对、不闪退。
const Walk := preload("res://scenes/walk.tscn")
var w: Node3D


func _ready() -> void:
	w = Walk.instantiate()
	add_child(w)
	while not w.on:
		await get_tree().process_frame
	await _wait(3.0)
	w.me.jump(w.Map.to3(w.Map.HOME.mei))
	w.me.face = PI
	w.cam.snap(w.me)
	await _shot("yard")
	w._look_rail()
	await _shot("rail")
	w.auto = Vector2(0, -1)
	await _wait(0.5)
	w.auto = Vector2.INF
	w.me.jump(w.Map.to3(Vector2(-20.0, 22.0)))
	w.ta.jump(w.Map.to3(Vector2(-18.8, 22.4)))
	w.grab(true)
	w.walk_to(w.Map.P["桥心"])
	await _wait(4.0)
	await _shot("street")          # 这一站 device_tour.sh 会切到后台二十秒再回来
	w._let_go()
	w._pick("stage", 1)
	w._pick("light", 1)
	await _wait(2.0)
	await _shot("market")          # 这一站换系统主题色、大字号
	var gate: Dictionary = w.Map.MOUTHS.filter(func(m: Dictionary) -> bool: return m.to == "yangfang")[0]      # 走过口子，换到河南边那一块
	w.me.jump(w.Map.to3(gate.back))
	w.walk_to(gate.mid + gate.out * 1.5)
	await w.arrived
	await _wait(1.0)
	print("[tour] 换到 ", w.Map.area)
	await _shot("over")
	w._pick("stage", 2)
	w._pick("light", 2)
	await _wait(2.0)
	w._press("menu")
	await _shot("menu")
	print("[tour] ", w.meter.report(w._state_line()).replace("\n", " / "))
	print("[tour] DONE")


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED: print("[tour] PAUSED")
		NOTIFICATION_APPLICATION_RESUMED: print("[tour] RESUMED")


func _wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout


func _shot(id: String) -> void:
	await _wait(2.0)
	print("[tour] SHOT ", id)
	await _wait(32.0 if id == "street" else (16.0 if id == "market" else 6.0))
