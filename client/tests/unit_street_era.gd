extends SceneTree
## 街跟着年代换样子（walk.gd 的 _turn_era）：人闲着就黑一下换上，站的地方不变；收着的旧样子不再拿出来。
##   godot --headless --path client -s res://tests/unit_street_era.gd
const Map := preload("res://scripts/walk/map.gd")

var bad := 0


func _no(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("✗ ", what)


func _initialize() -> void:
	var w: Node3D = load("res://scenes/walk.tscn").instantiate()
	w.quiet = true
	root.add_child(w)
	while not w.on:
		await process_frame
	_no(w.street.dated == "old" and not w.stale(), "九十年代的街不是 old")
	var models := func() -> Array: return w.crowd.people.map(func(f: Node3D) -> String: return f.look.model)
	var then: Array = models.call()
	w.me.jump(Map.to3(w.city.near(Map.P["桥北头"])))
	w.dry_year = 2003
	var was: Vector3 = w.me.position
	var t := Time.get_ticks_msec()
	while (w.street.dated != "mil" or w._travel) and Time.get_ticks_msec() - t < 40000:
		await process_frame
	_no(w.street.dated == "mil" and w.street.era == "mil" and not w.stale(), "到了千禧，街没换：%s" % w.street.dated)
	_no(w.me.position.distance_to(was) < 0.6 and Map.area == "hepan", "换了街，人跑了：%s → %s" % [was, w.me.position])
	_no(not w._old.any(func(q: Array) -> bool: return q[1][1].dated != "mil"), "还收着上一个年代的街")
	# 隔壁那块是千禧时搭的，换了年代再回去也得是新样子
	var gate: Dictionary = Map.MOUTHS.filter(func(g: Dictionary) -> bool: return g.to == "yangfang")[0]
	await w.travel("yangfang", gate.land, gate.face)
	w.dry_year = 2016
	gate = Map.MOUTHS.filter(func(g: Dictionary) -> bool: return g.to == "hepan")[0]
	await w.travel("hepan", gate.land, gate.face)
	_no(w.street.dated == "now", "往回走，拿出来的是旧样子：%s" % w.street.dated)
	_no(models.call() != then, "到了现在，街坊还是九十年代那身")
	# 那头刚在后台搭好，年代偏在这时变了，人接着走过口子：搭好的那份不要了，不许卡在那儿
	w.scouting = true
	gate = Map.MOUTHS.filter(func(g: Dictionary) -> bool: return g.to == "xuexiao" and not g.shut)[0]
	w.me.jump(Map.to3(w.city.near(gate.mid - gate.out * 3.0)))
	t = Time.get_ticks_msec()
	while (w._next.get("area", "") != "xuexiao" or not w._ready_next()) and Time.get_ticks_msec() - t < 60000:
		await process_frame
	_no(w._next.get("area", "") == "xuexiao", "走近了口子，那头没在后台搭")
	w.dry_year = 1995
	await w.travel("xuexiao", gate.land, gate.face)
	_no(w.street.dated == "old" and Map.area == "xuexiao", "换年代那会儿过口子，出来的街不对：%s" % w.street.dated)
	print("✓ 街跟着年代换：人站着没动，旧样子不再拿出来" if bad == 0 else "✗ %d 处不对" % bad)
	quit(1 if bad else 0)
