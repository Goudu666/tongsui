extends SceneTree
## 拍照模式的界面走一遍出图：标题页「逛河畔里」进去，四张纸各开一次，换个地方，摆个姿势，按一下快门。
##   xvfb-run -a godot --path client --audio-driver Dummy --rendering-driver opengl3 --resolution 1920x1080 -s ../tools/shots/studio3d.gd -- --out=/tmp/st [--only=place,air,pose,look,lens,tray]
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
var out := "/tmp/st"
var only: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		elif a.begins_with("--only="): only = a.trim_prefix("--only=").split(",")
	DirAccess.make_dir_recursive_absolute(out)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _want(name: String) -> bool:
	return only.is_empty() or name in only


func _shot(name: String) -> void:
	if not _want(name):
		return
	await _frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("✓ ", name)


func _run() -> void:
	Stage3D.set_mode("on", false)
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(3)
	var main: Node = current_scene
	main._start_preview()
	await _frames(3)
	main.sysmenu._open_studio()
	await _frames(4)
	var st: Control = main.sysmenu.studio
	var f: Control = st.finder
	st.SnapAlbum.root = "user://snaps_shot"
	await _shot("place")
	main.world.set_stage("young")
	main.world.set_season("spring", 0)
	await f.go("park")
	f.minute = 1075.0
	f._air()
	if _want("air"):
		f.open_tab(1)
		await _shot("air")
	f.strike(1)
	_run_on(main, 4.0)
	if _want("pose"):
		f.tab = -1
		f.open_tab(2)
		await _shot("pose")
	f.rig.look = 1
	if _want("look"):
		f.tab = -1
		f.open_tab(3)
		await _shot("look")
	f._zoom_to(85.0)
	if _want("lens"):
		f.tab = -1
		f.open_tab(0)
		await _shot("lens")
	if _want("tray"):
		f._size = Vector2i(1920, 1080)
		await st._take()
		st._full.save_png(out + "/full.png")
		await create_timer(0.4).timeout
		await _shot("tray")
	if _want("wall") or _want("big"):
		var i := 0
		for id: String in ["river", "park", "seaside", "fair"]:
			await f.go(id)
			for se: String in ["spring", "summer", "autumn", "winter"].slice(i % 3, i % 3 + 2):
				main.world.set_season(se, 0)
				f.minute = [600.0, 1075.0, 1130.0, 760.0][i % 4]
				f._air()
				f.strike([1, 9, 10, 0][i % 4])
				_run_on(main, 2.0)
				f._size = Vector2i(960, 540)
				st.SnapAlbum.keep(await f.shoot(), {"map": id, "season": se, "cap": "", "label": id})
				i += 1
		main.sysmenu.open_album(true)
		main.sysmenu.album.show_page(0)
		await create_timer(1.2).timeout
		await _shot("wall")
		main.sysmenu.album.enlarge(st.SnapAlbum.all()[-1])
		await _shot("big")
	quit()


## 不等真钟，直接把人演到那一秒
func _run_on(main: Node, secs: float) -> void:
	var s3: Node = main.world.stage3d
	for i in int(secs * 20.0):
		s3._sync_actors(0.05)
		for g: Node3D in s3.figures.values():
			g.animate(0.05)
