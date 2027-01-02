extends SceneTree
## 站稳了，鞋底得在地面上：从前地是一只几百米长的大盒子，算出来的脚底低几公分到二十公分，斑马线上看不见鞋。
## 快的慢的帧各站四十下，这一块街上每个叫得出名字的点都试。
##   godot --headless --path client -s res://tests/unit_feet.gd
const Map := preload("res://scripts/walk/map.gd")


func _initialize() -> void:
	var w: Node3D = load("res://scenes/walk.tscn").instantiate()
	w.quiet = true
	w.scouting = false
	root.add_child(w)
	while not w.on:
		await process_frame
	w.set_process(false)
	await physics_frame
	await physics_frame
	var n := 0
	var low := 1.0
	var bad: Array[String] = []
	for p: String in Map.AREAS[Map.area]["点"]:
		for hz: float in [60.0, 30.0, 5.0]:
			w.me.position = Map.to3(Map.P[p], 0.0)
			w.me.velocity = Vector3.ZERO
			for i in 40:
				w.me.go(Vector2.ZERO, 1.0 / hz)
			n += 1
			low = minf(low, w.me.position.y)
			if w.me.position.y < 0.0 or w.me.position.y > 0.03 or not w.me.is_on_floor():
				bad.append("%s（一秒 %d 帧）：脚底 %.3f 米" % [p, int(hz), w.me.position.y])
	for s in bad:
		print("✗ " + s)
	print("%s 站着鞋在地面上：试了 %d 回，最低 %.3f 米" % ["✓" if bad.is_empty() and n > 20 else "✗", n, low])
	quit(0 if bad.is_empty() and n > 20 else 1)
