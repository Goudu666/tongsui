extends SceneTree
## godot --headless --path client -s res://tests/unit_photo_finder.gd
## 3D 取景框：进去出来原样还（镜头、钟点、天气、姿势、2D 那一层），姿势停在那一刻，换地方两个人都到，相片存得下翻得着。

const Stage := preload("res://scripts/world3d/stage3d.gd")
const Snap := preload("res://scripts/ui/snap_album.gd")
const Wall := preload("res://scripts/ui/photo_wall.gd")
const AlbumPage := preload("res://scripts/ui/album_page.gd")
var fails := 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("✗ ", what)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	Snap.root = "user://snaps_unit"
	Snap.forget()
	Stage.set_mode("on", false)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(2)
	main._start_preview()
	main.set_process(false)   # 逛逛的钟别走，好对数
	await _frames(3)
	var w = main.world
	var st: CanvasLayer = w.stage3d
	w.set_stage("young")
	var minute: float = st.minute
	main.sysmenu._open_studio()
	await _frames(3)
	var studio: Control = main.sysmenu.studio
	var f: Control = studio.finder
	check(f != null and st.lens == f.rig and w.modulate.a == 0.0, "3D 画面：镜头交给取景框，2D 的牌子收起")
	for i in 5:
		f.open_tab(i)
		check(f._slip.visible and f._slip.position.y > 0.0 and f._slip.position.x + f._slip.size.x < f._shutter.position.x, "第 %d 张纸摊得开、不压快门" % i)
		f.open_tab(i)
	await f.go("park")
	check(str(w.scene.id) == "park" and st.scene_id == "park", "换地方")
	check(f.Lab.who(w).size() == 2, "两个人都跟过来")
	f.minute = 1100.0
	f.weather = "cloudy"
	f._air()
	check(st.minute == 1100.0 and st.weather == "cloudy", "借钟点、借天气")
	# 姿势：牵手演到那一秒停住
	f.strike(1)
	for i in 160:
		st._sync_actors(0.05)
	var q: Node3D = st.figures.qing
	check(q.duet == "hands" and is_equal_approx(q.duet_t, 3.2), "牵手停在那一刻：%s %.2f" % [q.duet, q.duet_t])
	f.strike(9)
	for i in 60:
		st._sync_actors(0.05)
		q.emote_t += 0.05
	st._sync_actors(0.05)
	check(q.emote == "wave" and q.emote_t <= 0.9 and q.duet == "", "招手停在举高的那一刻")
	f._turn.qing = 2
	f._process(0.0)
	st._sync_actors(0.0)
	check(absf(q.rotation.y) > 2.0, "背对着镜头")
	# 手势：拖着转有个头，推得再近也不穿脸
	f.orbit(Vector2(-9000, 0))
	f.dolly(0.001)
	check(f.rig.yaw <= f.Rig.limits("park").yaw and f.rig.dist > 0.8, "转不到布景背后，推不进脸里")
	var film: Dictionary = f.film()
	check(film.map == "park" and film.who.size() == 2 and JSON.stringify(film).length() < 600, "底片就几个数：%d 字节" % JSON.stringify(film).length())
	# 存、翻、丢
	var img := Image.create(160, 90, false, Image.FORMAT_RGB8)
	var p := Snap.keep(img, {"map": "park", "season": "spring", "line": "u", "life": 1, "ch": 2, "turn": 20, "label": "9 岁 · 公园", "film": film})
	Snap.keep(img, {"map": "park", "season": "winter", "label": "随手留影"})
	Snap.forget()
	check(Snap.all().size() == 2 and Snap.of_life("u", 1).size() == 1 and Snap.of_life("u", 2).is_empty(), "存下来，分得清哪一世")
	check(Snap.texture(p) != null and Snap.latest("park", "winter").size() > 0 and Snap.latest("park", "summer").is_empty(), "按地方和季节找得着")
	check(Wall.score(main.content) == Vector2i(2, main.content.map.scenes.size() * 4), "墙上贴了两格")
	main.sysmenu.open_album(true)
	await _frames(2)
	var page: AlbumPage = main.sysmenu.album
	check(page._wall.visible and page.pages[page.at].has("rows"), "从取景框翻到照片墙")
	page.wanted.emit("river", "winter")
	page.close()
	await _frames(6)
	check(str(w.scene.id) == "river" and st.season == "winter", "点空格就去那儿的那个季节")
	Snap.drop(p)
	check(Snap.all().size() == 1 and not FileAccess.file_exists(Snap.root + "/" + p.f), "不要的那张连文件一起丢")
	# 取景点：每张图至少两个，站得住、叫得出、摆得出
	for id: String in f.Stage.BUILDERS:
		var sc: Dictionary = w.scenes[id]
		var names := {}
		for v: Dictionary in f.Vistas.of(id):
			names[v.n] = true
			check(float(v.x) > 60.0 and float(v.x) + f.Vistas.GAP < float(sc.width) - 40.0 and int(v.floor) < (sc.floors as Array).size(), "%s「%s」站到图外头去了" % [id, v.n])
			check(int(v.pose) < f.POSES.size() and int(v.k) < f.Looks.LOOKS.size() and v.s in ["", "spring", "summer", "autumn", "winter"] and v.w in ["", "cloudy", "rain", "snow"], "%s「%s」写了没有的姿势、胶卷或者天气" % [id, v.n])
			check(not (v.w == "snow" and v.s != "winter") and not (v.w == "rain" and v.s == "winter"), "%s「%s」的天气和季节对不上" % [id, v.n])
			var l: Dictionary = f.Rig.limits(id)
			check(absf(v.y) <= l.yaw and v.p <= l.down and v.p >= -l.up and v.d <= l.far, "%s「%s」的镜头摆不过去" % [id, v.n])
		check(names.size() >= 2, "%s 的取景点不够两个" % id)
	var spot: Dictionary = f.Vistas.of("river")[0]
	await f.take(spot)
	check(absf(w.me().position.x - float(spot.x)) < 1.0 and st.season == spot.s and is_equal_approx(f.minute, float(spot.m)) and is_equal_approx(f.rig.mm, float(spot.l)), "点一下取景点，人、季节、钟点、镜头都到位")
	check(f.Vistas.near("river", float(spot.x) + 100.0, 0, 0).get("n", "") == spot.n and f.Vistas.near("river", float(spot.x) + 200.0, 0, 0).is_empty(), "走近了才认得出取景点")
	main.offline_preview = false
	f.stand(float(spot.x) + 600.0)
	var stay: float = f.minute
	f.minute = 700.0
	await f.take(spot)
	check(is_equal_approx(f.minute, 700.0) and w.me().position.x > float(spot.x) + 500.0, "过日子的时候得自己走过去，点了不搬人")
	main.offline_preview = true
	f.minute = stay
	main.sysmenu.close_studio()
	await _frames(2)
	check(st.lens == null and st.pose.is_empty() and st.minute == minute and st.weather != "cloudy" and w.modulate.a == 1.0, "收起以后全还回去：%s %s %s→%s %s %s" % [st.lens, st.pose, minute, st.minute, st.weather, w.modulate.a])
	for x in DirAccess.get_files_at(Snap.root):
		DirAccess.remove_absolute(Snap.root + "/" + x)
	print("✓ unit_photo_finder：取景、姿势、借天光、相片和照片墙" if fails == 0 else "%d 处不对" % fails)
	quit(1 if fails > 0 else 0)
