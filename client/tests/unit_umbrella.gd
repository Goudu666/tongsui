extends SceneTree
## 从舞台同步入口检查共伞，包含实际的关节、伞面网格、伞下雨丝遮罩。

const Figure := preload("res://scripts/world3d/figure3d.gd")
const Stage := preload("res://scripts/world3d/stage3d.gd")
const Place := preload("res://scripts/world3d/set3d.gd")
const Weather := preload("res://scripts/world/weather.gd")

class Street extends Node:
	var weather: Node2D

var fails := 0


func check(ok: bool, note: String) -> void:
	if not ok:
		fails += 1
		printerr("✗ ", note)


func _initialize() -> void:
	_run()


func _run() -> void:
	var w := Street.new()
	root.add_child(w)
	var rain := Weather.new()
	w.weather = rain
	w.add_child(rain)
	await process_frame
	var stage := Stage.new()
	w.add_child(stage)
	stage.world = w
	var place := Place.new()
	stage.root3d.add_child(place)
	stage.set3d = place
	var q := Figure.new()
	var m := Figure.new()
	stage.root3d.add_child(q)
	stage.root3d.add_child(m)
	stage.figures = {"qing": q, "mei": m}
	q.scale = Vector3.ONE * Stage.FIG_SCALE
	m.scale = q.scale
	q.position = Vector3(32.1, 0, 0)
	m.position = Vector3(33.4, 0, -0.08)
	stage._sync_umbrella(0.1)
	check(stage._umbrella == null, "晴天不建伞")
	stage.weather = "rain"
	for age in Figure.HEIGHT:
		q.build("qing", age)
		m.build("mei", age)
		for i in 8:
			q.animate(0.1)
			m.animate(0.1)
			stage._sync_umbrella(0.1)
		var u := stage._umbrella
		check(u != null and u.visible and q.umbrella_side == 1 and m.umbrella_side == 0, age + " 相距 130 像素青举伞")
		check(u.shaft.position.is_equal_approx(q.umbrella_grip()), age + " 伞柄在手里")
		check((u.shaft.transform * Vector3.UP).is_equal_approx(u.crown.position), age + " 伞杆接上伞顶")
		check(u.crown.position.y > q.height * q.scale.y + 0.55, age + " 伞沿高于发梢")
		check(rain._canopy.z > 100 and rain._p.material != null, age + " 伞下不淋雨")
		check(u.find_children("*", "MeshInstance3D", true, false).size() == 3, age + " 共伞只多三张网格")
	var same := stage._umbrella
	m.position.x = q.position.x - 0.8
	stage._sync_umbrella(0.1)
	q.emote = "wave"
	for i in 8:
		q.animate(0.1)
	check(q.umbrella_side == -1 and q._rel(q.j.hand_l).origin.y > q._rel(q.j.neck).origin.y, "另一只手照样能招手（手举过肩）")
	q.loop = "carry"
	stage._sync_umbrella(0.1)
	check(q.umbrella_side == 0 and m.umbrella_side == 1, "青搬箱子，梅接过来")
	m.loop = "read"
	stage._sync_umbrella(0.1)
	check(not same.visible and rain._p.material == null, "两人都有道具，收掉伞和雨丝遮罩")
	q.loop = ""
	m.loop = ""
	for key in ["asleep", "visible"]:
		var prev: bool = m.get(key)
		m.set(key, not prev)
		stage._sync_umbrella(0.1)
		check(not same.visible, "睡着或不在眼前不撑伞")
		m.set(key, prev)
	for far in [Vector3(33.41, 0, 0), Vector3(32.1, 3.0, 0), Vector3(32.1, -20, 0)]:
		m.position = far
		stage._sync_umbrella(0.1)
		check(not same.visible, "分开、不同层、不同图不撑伞")
	m.position = q.position + Vector3.RIGHT
	stage._sync_umbrella(0.1)
	check(same.visible and same == stage._umbrella, "重逢沿用原来那把伞")
	stage.scene_id = "street"
	q.emote = ""
	m.position.x = q.position.x + 1.62
	q.look_partner = 1
	m.look_partner = -1
	stage._sync_umbrella(0.3)
	q.animate(0.3)
	m.animate(0.3)
	check(not same.visible and q.props.umbrella.visible and m.props.umbrella.visible, "走开后各打各的伞")
	check(q._look.x > 0.4 and m._look.x < -0.4, "靠近时两边视线都转向对门")
	m.position.x = q.position.x + 1.1
	stage._sync_umbrella(0.3)
	check(same.visible and not q.props.umbrella.visible and not m.props.umbrella.visible, "共伞时当帧收起两把小伞")
	for scene in ["hospital", "rental", "building"]:
		stage.scene_id = scene
		stage._sync_umbrella(0.3)
		q.animate(0.3)
		m.animate(0.3)
		check(not same.visible and not q.props.umbrella.visible and not m.props.umbrella.visible, scene + " 屋里三把伞都要收好")
	stage.scene_id = "newhome"
	rain.set_mask([Rect2(3100, 460, 150, 300)])
	place.open_dry = [0]
	place._dry(Vector3(31, 0, -2.85), Vector3(32.5, 3, -0.4))
	stage._sync_umbrella(0.1)
	check(not same.visible and rain._canopy == Vector4.ZERO, "走进教室剖面的雨雪遮罩就收伞")
	check(rain._p.material.get_shader_parameter("n") == 1, "收伞不丢教室的遮罩")
	place.open_dry.clear()
	stage._sync_umbrella(0.1)
	stage._hide_set()
	check(not same.visible and rain._canopy == Vector4.ZERO and q.umbrella_side == 0, "切图清掉共伞姿态和遮罩")
	w.free()
	if fails == 0:
		print("✓ 雨天共伞：五段身高、同层距离、抬手和道具、遮雨、切图与网格复用")
	quit(1 if fails > 0 else 0)
