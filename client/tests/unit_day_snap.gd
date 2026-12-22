extends SceneTree
## 一天留一张相片（ui/day_snap.gd）：什么时候按快门、留哪一张、贴着的时候不许换。
## godot --headless --path client -s res://tests/unit_day_snap.gd

const DaySnap := preload("res://scripts/ui/day_snap.gd")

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


class FakeWorld extends Node:
	var stage3d := FakeStage.new()
	var actors := {"qing": FakeActor.new(), "mei": FakeActor.new()}

	func _init() -> void:
		add_child(stage3d)
		for r in actors:
			actors[r].position = Vector2(760, 760)
			add_child(actors[r])
		actors.mei.position.x = 2400

	func me() -> Node2D:
		return actors.qing


class FakeMain extends Node:
	var world := FakeWorld.new()
	var my_role := "qing"
	var day_card: Control = null

	func _init() -> void:
		add_child(world)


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

	check(s.photo() != null, "收工的卡拿得到相片")
	main.day_card = Control.new()
	me.together = true
	run.call(2.0)
	check(s.score == 3 and s._shown, "卡开着：贴着的那张不许换")
	main.day_card.free()
	main.day_card = null
	run.call(0.1)
	check(s.score == 0, "卡关了，下一天从头攒")
	main.world.stage3d.on = false
	run.call(6.0)
	check(s.score == 0 and s.photo() == null, "平面画面没有相片")
	print("✓ unit_day_snap：一天一张相片，留最要紧的那一刻" if fails == 0 else "%d 处不对" % fails)
	main.queue_free()
	await process_frame
	quit(1 if fails > 0 else 0)
