extends SceneTree
## 捎一程在界面上的那几样（不需要服务器）：godot --headless --path client -s res://tests/unit_lift.gd
## 查：去得了的地方列得对不对、相片齐不齐、卡摆不摆得出来；车和墙遮得住人、遮住了才报、开走了收起来。

const Card := preload("res://scripts/ui/lift_card.gd")
const Ride := preload("res://scripts/world3d/ride3d.gd")

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _ids(list: Array) -> Array:
	return list.map(func(x: Dictionary) -> String: return x.id)


func _initialize() -> void:
	_run.call_deferred()


## 家里的车来接（事件带着 ride）：先演车，演完用不带 ride 的那份摆卡；平面画面不接手
func _fetched(c: Dictionary) -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in 3:
		await process_frame
	var main: Node = current_scene
	main._start_preview()
	var ev := {"eventId": "rj_vl_coins", "kind": "mirror", "roles": ["qing", "mei"], "ride": true}
	check(c.events.any(func(e: Dictionary) -> bool: return e.id == ev.eventId and bool(e.get("treat", false))), "内容里有这件")
	var dealt: Array = []
	var card := func(d: Dictionary) -> void: dealt.append(d)
	var plain := ev.duplicate()
	plain.erase("ride")
	check(not main.lifts.fetched({"event": plain}, card), "没带 ride 的不接手")
	if main.lifts._stage() == null:
		check(not main.lifts.fetched({"event": ev}, card), "平面画面演不了车，直接摆卡")
		return
	main.last_world["event"] = ev
	check(main.lifts.fetched({"event": ev}, card) and dealt.is_empty(), "先演车，卡等着")
	main.lifts._deal()
	check(dealt.size() == 1 and not dealt[0].event.has("ride") and ev.has("ride"), "演完摆卡，不会再演一遍")
	check(main.lifts._stage().riding.is_empty(), "两个人都下来了")
	check(main.lifts.fetched({"event": ev}, card), "下一回照样接")
	main.last_world["event"] = null
	main.lifts._deal()
	check(dealt.size() == 1, "车还没停稳那件事就结了：不摆了")
	var far := {"eventId": "rj_vl_wall", "kind": "mirror", "roles": ["qing", "mei"], "ride": true}
	main.last_world["event"] = far
	check(main.lifts.fetched({"event": far}, card) and main.lifts._stage().riding.is_empty(), "长城上车开不上去：不演车，人直接站在那儿")
	main.lifts._deal()
	check(dealt.size() == 2, "卡照样摆")


## 护着人的那几件两个人各看各的
func _two_sides(c: Dictionary) -> void:
	var Cards := preload("res://scripts/ui/event_cards.gd")
	var ev: Dictionary = c.events.filter(func(e: Dictionary) -> bool: return e.id == "rj_vl_train")[0]
	check("你打了一个电话" in Cards.body_text(ev, ["born_villa"]), "头等人家那一头：你打了一个电话")
	check("TA 打了一个电话" in Cards.body_text(ev, ["born_yard"]), "另一头：TA 打了一个电话")
	check(Cards.body_text(ev, null) == str(ev.textTa) and Cards.body_text({"text": "一样"}, null) == "一样", "没写两份的看一样的")


func _run() -> void:
	var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	for by in c.birth.lift:
		for id in c.birth.lift[by].to:
			check(ResourceLoader.exists(Card.PHOTO % id), "%s 有相片" % id)
	var kid := _ids(Card.places(c, "car", "villa", 8, ["villa"], ["fam_rich"]))
	check("cinema" in kid and "zoo" in kid and "across" in kid, "八岁的富家孩子去得了电影院、动物园、河对岸（%s）" % [kid])
	check(not ("villa" in kid or "yard" in kid or "middle" in kid or "park" in kid), "脚底下的、没认识的人家、没到岁数的不列")
	check(not "across" in _ids(Card.places(c, "car", "villa", 8, ["villa"], [])), "没有那个由头的不列")
	var met := Card.places(c, "car", "cinema", 16, ["villa", "yard"], ["fam_rich"], "middle", "zoo", "阿蘅")
	var tags := {}
	for it in met:
		tags[it.id] = it.tag
	check(tags.get("yard") == "阿蘅家" and tags.get("villa") == "回家" and tags.get("zoo") == "阿蘅在这儿" and tags.get("middle") == "今天该去", "家、TA 在的地方、今天该去的都写着（%s）" % [tags])
	check(str(met[0].tag) != "" and str(met[-1].tag) == "", "写着字的排前头")
	var body := VBoxContainer.new()
	root.add_child(body)
	var asked: Array = []
	var grid := Card.build(body, "car", met, "阿蘅", func(id: String) -> void: asked.append(id))
	check(grid.get_child_count() == met.size(), "一处一张相片")
	(grid.get_child(1) as BaseButton).pressed.emit()
	check(asked == [str(met[1].id)], "点哪张去哪张")
	body.free()
	var ride := Ride.new()
	root.add_child(ride)
	ride.build({}, "", "spring")
	for by in ["car", "lane"]:
		var n: Node3D = ride._what(by)
		var hid := [false]
		ride.fetch(by, 10.0, func() -> void: hid[0] = true)
		check(n.visible and n.position.x < 0.0 and not hid[0], "%s：从镜头外头过来" % by)
		for i in 40:
			ride._tw.custom_step(0.05)
			if hid[0]:
				break
		check(hid[0] and absf(n.position.x - 10.0) < 0.01, "%s：到了人跟前才算遮住" % by)
		var seen := [false]
		ride.drop(by, 10.0, func() -> void: seen[0] = true)
		for i in 60:
			if ride._tw.is_valid():
				ride._tw.custom_step(0.05)
		check(seen[0] and not n.visible, "%s：让开了，人露出来，自己收起来" % by)
	ride.free()
	_two_sides(c)
	await _fetched(c)
	print("unit_lift: ok" if fails == 0 else "unit_lift: %d 处不对" % fails)
	quit(0 if fails == 0 else 1)
