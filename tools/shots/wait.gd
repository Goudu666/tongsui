extends SceneTree
## 两个人联机时谁等谁的几张：你不在的时候、TA 走开了还等多久、TA 在等你、这一段还剩几秒、我先走了而 TA 不在（日子停着）。
##   xvfb-run -a -s "-screen 0 2600x1300x24" godot --path client --rendering-driver opengl3 --resolution 1920x1080 --script tools/shots/wait.gd -- --out=<目录>
## 不联网：往 main.gd 里喂假数据（和服务器发来的结构一致，见 docs/TECH.md「两个人过一辈子」）。

var out_dir := "user://shots"
var main: Node


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _snap(name: String) -> void:
	while main.fx.is_busy():  # 翻页、长大的过场还没走完
		await process_frame
	await _wait(0.4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("shot ", name)


func _world(extra: Dictionary) -> void:
	var spot: Dictionary = main.content.map.spots.filter(func(s): return s.id == "door_qing")[0]
	var actor := func(dx: float) -> Dictionary: return {"x": float(spot.at[0]) + dx, "y": float(spot.at[1]), "act": null, "spot": null, "sleep": false, "seq": 0, "fr": 0, "rd": 0, "pm": 600, "sp": 0, "did": null}
	var needs := {"hunger": 70, "energy": 62, "mood": 74, "clean": 80}
	var st := {"body": 4.2, "mind": 5.6, "charm": 5.1, "luck": 5.0}
	var w := {"tick": 100, "minute": 600, "slot": 1, "ready": {"qing": false, "mei": true}, "playing": false, "wait": 0, "rest": true, "event": null,
		"actors": {"qing": actor.call(0.0), "mei": actor.call(180.0)}, "needs": {"qing": needs, "mei": needs}, "money": {"qing": 32, "mei": 28},
		"stats": {"qing": st, "mei": st}, "fine": {"qing": {"body": 42.0, "mind": 56.0, "charm": 51.0}, "mei": {"body": 42.0, "mind": 56.0, "charm": 51.0}},
		"bond": {"sync": 40, "close": 62, "distance": 0}, "hints": [], "goals": {}, "tracks": {}, "story": {}, "hold": null, "still": false}
	w.merge(extra, true)
	main._on_world_state(w)


func _run() -> void:
	load("res://scripts/world3d/stage3d.gd").set_mode("on", false)  # 出图机器慢，别让它自己退回平面画
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(1.5)
	main = current_scene
	main.names = {"qing": "小满", "mei": "阿蘅"}
	main.my_role = "qing"
	var exam: Dictionary = main.events_by_id["m_gaokao"]
	var solo: Dictionary = main.content.events.filter(func(e): return e.kind == "solo" and str(e.get("stage", "")) == "young" and e.get("options", []).size() >= 2)[0]
	var now := 0
	while int(main.LifeTime.at(now).age) < 19:
		now += 1
	var day := func(back: int) -> Dictionary: return {"turn": now - back, "age": int(main.LifeTime.at(now - back).age), "label": str(main.LifeTime.at(now - back).label)}
	var kite: Dictionary = main.events_by_id["d_kite_tree"]
	var none := {"qing": null, "mei": null}
	var log := [
		day.call(2).merged({"kind": "solo", "events": {"qing": solo.id, "mei": null}, "choices": {"qing": solo.options[0].id, "mei": null}, "shadow": ["qing"], "text": ""}),
		day.call(1).merged({"kind": "milestone", "events": {"qing": exam.id, "mei": exam.id}, "choices": {"qing": exam.options[0].id, "mei": exam.options[0].id}, "shadow": ["qing"], "text": ""}),
		day.call(1).merged({"kind": "day", "events": none, "choices": none, "shadow": [], "text": ""}),
	]
	main._start_preview()
	main.life = {"phase": "life", "turn": now, "log": log, "logTotal": 3, "memories": [], "persons": {"qing": {"alive": true, "flags": []}, "mei": {"alive": true, "flags": []}},
		"duet": {"keep": 8, "epitaph": [], "owed": {"mei": [], "qing": [day.call(2).merged({"eventId": kite.id, "shadow": "wait", "partner": "climb", "outcome": "miss"})]}}}
	main.names = {"qing": "小满", "mei": "阿蘅"}
	main._grow_up(main.LifeTime.at(now))
	await _wait(8.0)
	main.offline_preview = false
	main.net = load((get_script() as Script).resource_path.get_base_dir().path_join("fake_net.gd")).new()
	main.add_child(main.net)
	main._partner_online = true
	_world({})
	await _wait(1.5)
	while main.fx.is_busy():
		await process_frame

	main.waits.on_snapshot({"away": {"turn": now - 2, "days": 2, "log": 0}})
	await _wait(1.5)
	await _snap("1_away")
	main._close_modal()
	main._close_modal()

	var ev := {"eventId": exam.id, "kind": "milestone", "roles": ["qing", "mei"], "chosen": {"qing": true, "mei": false}}
	main.cards.on_event_started({"event": {"eventId": exam.id, "kind": "milestone", "roles": ["qing", "mei"]}})
	await _wait(0.8)
	main.modal.set_meta("chosen", exam.options[0].id)
	main.cards.pick_shown(str(exam.options[0].id), str(exam.options[0].text), true)
	_world({"event": ev, "hold": {"role": "mei", "sec": 168, "away": true, "slot": false}})
	await _wait(1.2)
	await _snap("2_ta_away")
	main._close_modal()

	main.cards.on_event_started({"event": {"eventId": kite.id, "kind": "mirror", "roles": ["qing", "mei"]}})
	await _wait(1.2)
	_world({"event": {"eventId": kite.id, "kind": "mirror", "roles": ["qing", "mei"], "chosen": {"qing": false, "mei": true}}, "hold": {"role": "qing", "sec": 58, "away": false, "slot": false}})
	await _wait(0.8)
	await _snap("3_ta_waits_you")
	main._close_modal()
	main.life.duet.owed.qing = []
	main._close_modal()
	await _wait(3.5)
	_world({"hold": {"role": "qing", "sec": 34, "away": false, "slot": true}})
	await _wait(1.0)
	await _snap("4_slot")

	main.life.persons.qing = {"alive": false, "diedAtAge": 71, "flags": []}
	main.life.turn = 74
	main._grow_up(main.LifeTime.at(74))
	await _wait(1.0)
	while main.fx.is_busy():
		await process_frame
	main.after.begin()
	_world({"still": true, "actors": {"qing": null, "mei": main.last_world.actors.mei}})
	await _wait(1.5)
	await _snap("5_still")
	quit()
