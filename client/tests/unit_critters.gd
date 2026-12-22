extends SceneTree
## 场景里的麻雀（critters3d.gd）：没人就在地上，人走近一哄而飞，人走开过一阵落回来；夜里、下雨不出来。
## 跑：godot --headless --path client -s res://tests/unit_critters.gd

const Critters := preload("res://scripts/world3d/critters3d.gd")

var _failed := 0


class FakeStage extends RefCounted:
	var cam: Node3D
	var figures := {}
	var night := 0.0
	var weather := ""
	var season := "spring"


func _initialize() -> void:
	var st := FakeStage.new()
	st.cam = Node3D.new()
	root.add_child(st.cam)
	var man := Node3D.new()
	root.add_child(man)
	man.position.x = 8.0
	st.figures["qing"] = man
	var c := Critters.new()
	c.n = 4
	c.stage = st
	c.mat = StandardMaterial3D.new()
	root.add_child(c)
	await process_frame
	c.set_process(false)  # 时间由这里推，不看真实帧率

	_run(c, 6.0)
	_check(_on_ground(c) == 4, "没人的时候四只都在地上")
	man.position.x = 1.2
	_run(c, 0.7)
	_check(_on_ground(c) == 0 and _shown(c) == 4, "人走近就全飞起来")
	_run(c, 2.0)
	_check(_shown(c) == 0, "飞远了就不见了")
	_run(c, 30.0)
	_check(_shown(c) == 0, "人还站在那儿，不回来")
	man.position.x = 8.0
	_run(c, 20.0)
	_check(_on_ground(c) == 4, "人走开了，落回原来那块地")
	st.night = 1.0
	_run(c, 3.0)
	_check(_shown(c) == 0, "天黑了就走")
	_run(c, 30.0)
	_check(_shown(c) == 0, "夜里不回来")
	st.night = 0.0
	st.weather = "rain"
	_run(c, 30.0)
	_check(_shown(c) == 0, "下雨也不出来")
	st.weather = ""
	_run(c, 20.0)
	_check(_on_ground(c) == 4, "雨停了回来")
	# 夜里才进图：一只也看不见，不会当着人的面飞走
	st.night = 1.0
	var late := Critters.new()
	late.stage = st
	late.mat = c.mat
	root.add_child(late)
	await process_frame
	_check(_shown(late) == 0, "夜里进图，地上没有麻雀")
	late.set_process(false)
	st.night = 0.0
	# 萤火虫只有夏天夜里、不下雨才亮
	var ff := Critters.new()
	ff.kind = "firefly"
	ff.n = 6
	ff.stage = st
	root.add_child(ff)
	await process_frame
	ff.set_process(false)
	for row in [["summer", 1.0, "", 1], ["summer", 0.0, "", 0], ["autumn", 1.0, "", 0], ["summer", 1.0, "rain", 0]]:
		st.season = row[0]
		st.night = row[1]
		st.weather = row[2]
		_run(ff, 0.2)
		_check(_shown(ff) == int(row[3]), "萤火虫：%s 夜%s %s" % [row[0], row[1], row[2]])
	# 天上的和水边的：按季节、天黑、下雨出不出来；动一阵不跑丢
	for row in [["pigeon", "autumn", 0.0, "", true], ["pigeon", "autumn", 1.0, "", false], ["pigeon", "summer", 0.0, "rain", false], ["gull", "winter", 0.0, "", true],
			["kite", "spring", 0.0, "", true], ["kite", "summer", 0.0, "", false], ["dragonfly", "summer", 0.0, "", true], ["dragonfly", "autumn", 0.0, "", false],
			["traffic", "winter", 0.0, "rain", true], ["traffic", "summer", 1.0, "", true],
			["firework", "winter", 1.0, "", true], ["firework", "winter", 0.0, "", false], ["firework", "summer", 1.0, "", false],
			["beacon", "autumn", 1.0, "rain", true], ["beacon", "summer", 0.0, "", false]]:
		var k := Critters.new()
		k.kind = row[0]
		k.n = 3
		k.spread = 4.0
		k.stage = st
		k.mat = StandardMaterial3D.new()
		st.season = row[1]
		st.night = row[2]
		st.weather = row[3]
		root.add_child(k)
		k.set_process(false)
		_run(k, 8.0)
		_check((_shown(k) > 0) == bool(row[4]), "%s：%s 夜%s %s" % [row[0], row[1], row[2], row[3]])
		for p in k._parts:
			for i in p.multimesh.instance_count:
				_check(p.multimesh.get_instance_transform(i).origin.length() < 11.0, "%s 没飞出自己那一圈" % row[0])
	if _failed == 0:
		print("✓ 麻雀：没人就在地上啄、人走近一哄而飞、走开了落回来、夜里和下雨不出来；鸽群、海鸥、蜻蜓、风筝、对岸的车、烟花各按各的时候")
	quit(1 if _failed > 0 else 0)


func _run(c: Node3D, secs: float) -> void:
	for i in int(secs * 30.0):
		c._process(1.0 / 30.0)


func _shown(c: Node3D) -> int:
	return c.get_children().filter(func(b: Node3D) -> bool: return b.visible).size()


func _on_ground(c: Node3D) -> int:
	return c.get_children().filter(func(b: Node3D) -> bool: return b.visible and b.position.y < 0.1).size()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("✗ ", what)
