extends SceneTree
## 从打好的灰盒子包里真跑一遍（build_apk.sh）：两个人、三个岁数、三个时辰、街坊、重的那档、每一处翻墙、菜单都碰一下。
## 包里漏了文件会报 SCRIPT ERROR，或者下面数出来谁没搭起来；报错由 build_apk.sh 找。
func _init() -> void:
	_run()


func _run() -> void:
	var w: Node3D = load("res://scenes/walk.tscn").instantiate()
	root.add_child.call_deferred(w)
	while not w.on:
		await process_frame
	for i in 5:
		await process_frame
	w._pick("folk", 2)
	var bad := 0
	for role in 2:
		w._pick("role", role)
		for s in 3:
			w._pick("stage", s)
			w._pick("light", s)
			for i in 4:
				await process_frame
			w._sound(w.me)
			w._sound(w.ta)
			for f: Node in [w.me.fig, w.ta.fig] + w.folk.figs():
				if f.muscles == null or f.find_children("*", "MeshInstance3D", true, false).size() < 6:
					bad += 1
					print("✗ 这个人没搭全：", f.wearing)
			for c: Dictionary in w.Map.CLIMBS:
				w.me.start_climb(c, true)
				for i in 4:
					await process_frame
	w.me.jump(w.Map.to3(w.Map.P["院心"]))
	w.walk_to(w.Map.P["桥心"])
	for i in 60:
		await process_frame
	for id: String in ["yangfang", "hepan"]:        # 换一块，再换回来
		var at: Dictionary = w.Map.MOUTHS.filter(func(m: Dictionary) -> bool: return m.to == id)[0]
		await w.travel(id, at.land, at.face)
		if w.Map.area != id or w.city.route(w.Map.flat(w.me.position), w.Map.P[w.Map.points()[2]]).is_empty():
			bad += 1
			print("✗ 换到 %s 以后走不动" % id)
		if w.ears.block != id or w.ears.mouths.is_empty():
			bad += 1
			print("✗ 换到 %s 以后声音没跟过来" % id)
	w._press("menu")
	await process_frame
	var need: Array = []
	for b: Dictionary in w.ears.table.blocks.values():      # 街上响的东西、地铁的报站
		for q: Dictionary in b.spots:
			for f: String in q.get("shots", []) + ([q.loop] if q.has("loop") else []):
				need.append("res://audio/%s%s.ogg" % ["" if "/" in f else "amb/", f])
	for f: String in w.ears.table.beds:
		need.append("res://audio/amb/%s.ogg" % f)
	var metro: Node = load("res://scripts/audio/metro_sound.gd").new()
	for k: String in metro.words.words:
		need.append("res://audio/metro/say_%s.ogg" % k)
	metro.free()
	if w.ears.music.id == "":
		bad += 1
		print("✗ 街上没放歌")
	w.queue_free()
	var m: Node = load("res://scenes/main.tscn").instantiate()      # 正式的主界面也从包里起一遍
	root.add_child(m)
	for i in 10:
		await process_frame
	if not m.in_city():
		bad += 1
		print("✗ 包里认不出这是走着玩的那个")
	m._start_preview()
	for i in 30:
		await process_frame
	if m.world == null or m.world.get("city") == null:
		bad += 1
		print("✗ 进去不是城")
	for path: String in need + ["res://art3d/grain/grain.png", "res://audio/songs/old_call_mei.ogg", "res://audio/sfx/step_brick_4.ogg", "res://audio/sfx/step_concrete_4.ogg", "res://data/rules.js.gz", "res://data/walk/plan.json", "res://data/content.json", "res://audio/songs/metro_base.ogg", "res://audio/sfx/step_asphalt_4.ogg"]:
		if not ResourceLoader.exists(path) and not FileAccess.file_exists(path):
			bad += 1
			print("✗ 包里没有 ", path)
	print("✓ 灰盒子的包：东西都在，走得起来" if bad == 0 else "✗ %d 处不对" % bad)
	quit(1 if bad > 0 else 0)
