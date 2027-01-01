extends SceneTree
## 一天留一张相片（ui/day_snap.gd）：什么时候按快门、留哪一张、贴着的时候不许换。
## godot --headless --path client -s res://tests/unit_day_snap.gd

const DaySnap := preload("res://scripts/ui/day_snap.gd")
const AlbumPage := preload("res://scripts/ui/album_page.gd")

var fails := 0


class FakeStage extends Node:
	var on := true
	var scene_id := "hall"
	var vp := SubViewport.new()
	var post := ShaderMaterial.new()
	var cam := Camera3D.new()

	func _init() -> void:
		vp.size = Vector2i(1600, 900)
		add_child(vp)
		cam.position = Vector3(8, 1.5, 8)
		vp.add_child(cam)

	func active() -> bool:
		return on

	func to3d(p: Vector2, z := 0.0) -> Vector3:
		return Vector3(p.x / 100.0, (760.0 - p.y) / 100.0, z)


class FakeActor extends Node2D:
	var asleep := false
	var walking := false
	var together := false
	var action_label := ""

	func _height() -> float:
		return 160.0


class FakeWorld extends Node2D:
	var stage3d := FakeStage.new()
	var scene := {"id": "hall"}
	var camera := Camera2D.new()
	var actors := {"qing": FakeActor.new(), "mei": FakeActor.new()}

	func _init() -> void:
		add_child(stage3d)
		add_child(camera)
		camera.limit_left = 0
		camera.limit_top = 0
		camera.limit_right = 3000
		camera.limit_bottom = 900
		for r in actors:
			actors[r].position = Vector2(760, 760)
			add_child(actors[r])
		actors.mei.position.x = 2400

	func me() -> Node2D:
		return actors.qing

	# 下面四样和 world_view.gd 的同名同义
	func on_foot() -> bool:
		return me().walking

	func picture() -> Node:
		return stage3d if stage3d.active() else null

	func in_picture(a: Node2D, up: float) -> Vector2:
		return stage3d.cam.unproject_position(stage3d.to3d(a.position - Vector2(0, a._height() * up))) / Vector2(stage3d.vp.size)

	func ta_beside() -> bool:
		return actors.mei.visible and absf(actors.mei.position.x - actors.qing.position.x) < 420.0 and absf(actors.mei.position.y - actors.qing.position.y) < 40.0


class FakePeople extends RefCounted:
	var on: Array = []

	func pictures() -> Array:
		return on


class FakeMain extends Node:
	var world := FakeWorld.new()
	var modal := Control.new()
	var modal_who := FakePeople.new()
	var my_role := "qing"
	var day_card: Control = null

	func _init() -> void:
		add_child(world)
		add_child(modal)


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _initialize() -> void:
	await process_frame
	var main := FakeMain.new()
	root.add_child(main)
	var s := DaySnap.new(main)
	main.add_child(s)
	s.set_process(false)
	await process_frame
	var me: FakeActor = main.world.actors.qing
	var ta: FakeActor = main.world.actors.mei
	var run := func(secs: float) -> void:
		for i in int(secs * 20.0):
			s._process(0.05)

	check(s.photo() == null, "还没拍着就没有相片，卡片照旧")
	run.call(1.0)
	check(s.score == 0, "刚站住不急着拍")
	run.call(4.0)
	check(s.score == 1, "什么也没做，站久了也留一张：%d" % s.score)
	me.action_label = "写作业"
	run.call(1.0)
	check(s.score == 2, "在做事的比站着的要紧：%d" % s.score)
	me.together = true
	run.call(1.0)
	check(s.score == 3, "和 TA 一起的最要紧：%d" % s.score)
	me.together = false
	me.action_label = "踢球"
	run.call(1.0)
	check(s.score == 3, "有了一起的那张，自己一个人的不换它")

	var alone := s.frame()
	ta.position.x = 960
	var both := s.frame()
	for r: Rect2 in [alone, both]:
		check(r.position.x >= -0.001 and r.position.y >= -0.001 and r.end.x <= 1.001 and r.end.y <= 1.001, "取景不出画面：%s" % r)
		check(absf(r.size.x * 1600.0 / (r.size.y * 900.0) - 800.0 / 450.0) < 0.01, "取景的宽高比和相片一样：%s" % r)
	for x in [760.0, 960.0]:
		var at: Vector2 = main.world.stage3d.cam.unproject_position(main.world.stage3d.to3d(Vector2(x, 700))) / Vector2(1600, 900)
		check(both.has_point(at), "TA 就在旁边：两个人都框进来")

	# 两个人一起碰上的事：合影最要紧，背景虚掉，两个人一左一右
	main.modal_who.on = [PlaceholderTexture2D.new()]
	s.pair()
	run.call(2.0)
	check(s.score == 3 and not s._soft.visible, "只站着一个人的卡不照合影")
	main.modal_who.on = [PlaceholderTexture2D.new(), PlaceholderTexture2D.new()]
	s.pair()
	run.call(0.4)
	check(s.score == 3, "人还没站开，不急着照")
	run.call(0.4)
	check(s.score == 4 and s._soft.visible and s._two[0].visible and s._two[0].position.x < s._two[1].position.x, "一起碰上的事照合影，一左一右")
	me.together = true
	me.action_label = "跳皮筋"
	run.call(2.0)
	check(s.score == 4 and s._two[0].visible, "有了合影，后来一起做的不换它")
	s.snap(4)
	check(not s._soft.visible and not s._two[1].visible, "照平常的相片时把合影那一层收起来")

	check(s.photo() != null, "收工的卡拿得到相片")
	main.day_card = Control.new()
	me.together = true
	run.call(2.0)
	check(s.score == 4 and s._shown, "卡开着：贴着的那张不许换")
	main.day_card.free()
	main.day_card = null
	run.call(0.1)
	check(s.score == 0, "卡关了，下一天从头攒")
	main.world.stage3d.on = false
	main.world.modulate.a = 0.0
	run.call(6.0)
	check(s.score == 0, "平面画面演重场戏时世界是藏着的，不照")
	main.world.modulate.a = 1.0
	run.call(6.0)
	check(s.score == 3 and s._on_flat, "平面画面也照得出来：%d" % s.score)
	var flat := s.flat_frame()
	check(Rect2(0, 0, 3000, 900).grow(0.01).encloses(flat) and flat.has_point(me.position) and flat.has_point(ta.position) and absf(flat.size.aspect() - 16.0 / 9.0) < 0.01, "平面的取景：两个人都在里头，不出图的边：%s" % flat)
	main.modal_who.on = []
	s.pair()
	run.call(2.0)
	check(s.score == 4 and not s._two[0].visible, "平面画面没有立像：两个人在跟前就照这一刻")

	# 相册：一章最多三张，留要紧的、散得开的；换一世换一本；最多留六世
	var album := DaySnap.DayAlbum
	album.line = "unit-album"
	var life := {"life": 1}
	var img := Image.create(80, 45, false, Image.FORMAT_RGB8)
	check(album.list(life).is_empty(), "还没存过：空的")
	for it in [[1, 3], [2, 1], [3, 2], [9, 2], [10, 2]]:
		album.keep(life, img.duplicate(), 1, it[0], it[1], "%d 岁" % it[0])
	var turns: Array = album.list(life).map(func(p: Dictionary) -> int: return int(p.turn))
	check(turns.size() == 5, "正过着的这一章先都留着，章末要摆出来挑：%s" % str(turns))
	album.held = {9: false, 2: true}
	album.keep(life, img.duplicate(), 2, 12, 1, "")
	turns = album.list(life).filter(func(p: Dictionary) -> bool: return int(p.ch) == 1).map(func(p: Dictionary) -> int: return int(p.turn))
	check(turns.size() == 3 and 2 in turns and 9 in turns, "摆出来过的那几天不丢：%s" % str(turns))
	album.held = {}
	album.keep(life, img.duplicate(), 1, 1, 3, "")
	album.keep(life, img.duplicate(), 1, 3, 2, "")
	turns = album.list(life).filter(func(p: Dictionary) -> bool: return int(p.ch) == 1).map(func(p: Dictionary) -> int: return int(p.turn))
	turns.sort()
	check(turns.size() == 3 and 1 in turns and not 2 in turns and 3 in turns, "过完的一章留三张，站着的那张先丢：%s" % str(turns))
	album.keep(life, img.duplicate(), 1, 1, 3, "再来一回")
	check(album.list(life).size() == 4, "同一天再来一回：换掉，不多出一张")
	check(DirAccess.get_files_at(album.dir(life)).size() == 5, "丢掉的那几张文件也删了")
	check(album.texture(life, album.list(life)[0]) != null, "读得回来")
	# 整屏的相册：有相片的章才有一页；一开就翻在最近那一页，翻过头停住，合上就没了
	album.keep(life, img.duplicate(), 3, 45, 2, "15 岁")
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	var page := AlbumPage.new(life, content)
	root.add_child(page)
	await process_frame
	check(page.pages.size() == 3 and page.at == 2, "三章有相片就是三页，先翻在最近的：%d / %d" % [page.at, page.pages.size()])
	check(page.pages[0].photos.size() == 3 and page._next.disabled, "一章的相片都在一页上；最后一页不能再往下翻")
	page.show_page(0)
	page.show_page(-1)
	check(page.at == 0 and page._prev.disabled, "头一页不能再往前翻")
	var shut := [false]
	page.closed.connect(func() -> void: shut[0] = true)
	page.close()
	await process_frame
	check(shut[0] and not is_instance_valid(page), "合上")
	check(album.list({"life": 2}).is_empty(), "下一世另开一本")
	for n in range(2, 9):
		album.keep({"life": n}, img.duplicate(), 1, 1, 1, "")
	check(DirAccess.get_directories_at(album.ROOT).size() <= album.LIVES, "一台设备最多留六世")
	for d in DirAccess.get_directories_at(album.ROOT):
		for f in DirAccess.get_files_at(album.ROOT + "/" + d):
			DirAccess.remove_absolute("%s/%s/%s" % [album.ROOT, d, f])
		DirAccess.remove_absolute(album.ROOT + "/" + d)
	print("✓ unit_day_snap：一天一张相片，留最要紧的那一刻" if fails == 0 else "%d 处不对" % fails)
	main.queue_free()
	await process_frame
	quit(1 if fails > 0 else 0)
