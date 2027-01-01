extends SceneTree
## 街上的地铁口：铺好的每一块，推着摇杆走得进去、走进去就下站，出来站在门前；围着铁皮的年头走不进去。
##   godot --headless --path client -s res://tests/unit_mouth.gd
const Map := preload("res://scripts/walk/map.gd")

var bad := 0
var w: Node3D


func _no(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("✗ ", what)


func _initialize() -> void:
	w = load("res://scenes/walk.tscn").instantiate()
	w.quiet = true
	root.add_child(w)
	while not w.on:
		await process_frame
	var n := 0
	for y: int in [1995, 2004, 2016]:
		w.dry_year = y
		w._year = y
		for q: Dictionary in Map.plan["车站"]:
			var how := Map.stop_in(q, Map.look_of(y))
			if q["方式"] != "地铁" or not q["块"] in Map.LAID or how == "":
				continue
			n += 1
			var o: Array = Map.out_of(q)
			var out := Vector2(sin(o[1]), -cos(o[1]))
			await w.travel(q["块"], o[0] + out * 1.5, o[1] + PI)
			w.cam.snap(w.me)
			w.auto = Vector2(0, -1)
			var t := Time.get_ticks_msec()
			while w.below == null and Time.get_ticks_msec() - t < (5000 if how == "open" else 2000):
				await process_frame
			w.auto = Vector2.INF
			while w._travel:
				await process_frame
			_no((w.below != null) == (how == "open"), "%s %d 年：口子%s，人%s" % [q["名"], y, "开着" if how == "open" else "围着", "下去了" if w.below != null else "没下去"])
			if w.below != null:
				_no(w.below.metro.era == Map.look_of(y), "%s %d 年：站里还是 %s 的样子" % [q["名"], y, w.below.metro.era])
				await w.travel(q["块"], o[0], o[1])
				for i in 30:
					await process_frame
				_no(w.below == null and Map.flat(w.me.position).distance_to(o[0]) < 0.9, "%s 出来没站在门前：%s" % [q["名"], Map.flat(w.me.position)])
	print("✓ 街上的地铁口：走进去就下站，出来站在门前（试了 %d 回）" % n if bad == 0 else "✗ %d 处不对" % bad)
	quit(1 if bad else 0)
