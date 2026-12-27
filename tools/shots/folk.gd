extends SceneTree
## 街坊的快照（docs/FOLK.md）：那一页、街上站着的人、陪丁大爷钓鱼、田壮来敲门。
##   node tools/shots/folk_data.mjs /tmp/folk.json
##   xvfb-run -a -s "-screen 0 2600x1300x24" godot --path client --rendering-driver opengl3 --resolution 1920x1080 --fixed-fps 60 \
##     --script "$PWD/tools/shots/folk.gd" -- --data=/tmp/folk.json --out=<目录> [--notch=96] [--flat] [--only=page,one,gone,cold,kid,river,street,market,park,visit,knock]
## 谁过到哪儿了是真规则算的，别的 WORLD 是假的。

var out_dir := "user://shots"
var only: Array = []
var main: Node
var folk := {}
var age := 42


func _initialize() -> void:
	load("res://scripts/world3d/stage3d.gd").mode = "on"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		if a.begins_with("--data="):
			folk = JSON.parse_string(FileAccess.get_file_as_string(a.trim_prefix("--data=")))
		if a.begins_with("--only="):
			only = Array(a.trim_prefix("--only=").split(","))
		if a == "--flat":
			load("res://scripts/world3d/stage3d.gd").mode = "off"
		if a.begins_with("--notch="):
			var n := float(a.trim_prefix("--notch="))
			load("res://scripts/ui/kit.gd").safe_override = Vector2(n, n)
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()


func _wants(id: String) -> bool:
	return only.is_empty() or only.has(id)


## 等着的时候不画（没有显卡的机器上画一帧要一秒多），出图前头五帧再画。
## 得带 --fixed-fps 60：不画的帧极短。哪天游戏里用了 GPU 粒子就得把这个开关去掉
func _wait(sec: float) -> void:
	RenderingServer.render_loop_enabled = false
	await create_timer(sec).timeout
	RenderingServer.render_loop_enabled = true
	for i in 5:
		await process_frame


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("shot ", name)


func _at(spot: String) -> Vector2:
	for sp in main.content.map.spots:
		if str(sp.id) == spot:
			return Vector2(sp.at[0], sp.at[1])
	return Vector2(1610, 720)


func _world(at: Vector2, minute: float, free := {}, act: Variant = null) -> void:
	var f := {"min": minute} if free.is_empty() else free
	main.world.set_stage({9: "childhood", 16: "teen", 25: "young", 33: "young", 42: "middle", 55: "middle", 70: "old"}[age])
	main.world.age = age
	main._on_world_state({"tick": int(main.last_world.get("tick", 0)) + 2, "minute": minute, "slot": 3, "ready": {"qing": false, "mei": false}, "playing": false, "rest": true, "event": null,
		"actors": {"qing": {"x": at.x, "y": at.y, "act": act, "spot": null, "sleep": false}, "mei": {"x": at.x - 190.0, "y": at.y, "act": null, "spot": null, "sleep": false}},
		"needs": {"qing": {"hunger": 72, "energy": 58, "mood": 81}}, "money": {"qing": 46}, "bond": {"sync": 30, "close": 58},
		"goals": {"qing": null, "mei": null}, "stats": {"qing": {"body": 4.1, "mind": 5.6, "charm": 6.3, "luck": 5.0}, "mei": {"body": 4.4, "mind": 6.6, "charm": 6.9, "luck": 3.0}},
		"fine": {"qing": {"body": 41.2, "mind": 56.4, "charm": 63.7}}, "eff": {"qing": 1.1, "mei": 0.9}, "story": {"chapter": 3, "title": "", "next": {"qing": null, "mei": null}},
		"tracks": {}, "free": {} if free.is_empty() else f, "pursuit": {"qing": {"visit": [4, 62, 0], "guitar": [3, 42, 0]}, "mei": {}}, "part_folk": folk[str(age)]})


func _free(minute: float, way := "", knock := {}) -> Dictionary:
	var f := {"day": 3, "min": minute, "night": false, "spd": 3, "who": {}}
	if way != "":
		f.who["qing"] = {"id": "visit", "way": way, "st": "do", "m": 24, "n": 4, "k": 4, "spark": 0, "last": {"xp": 14.0, "s": {}, "money": 0, "say": ""}, "make": ["一条三斤的鲤鱼", 66, 6]}
	if not knock.is_empty():
		f["knock"] = knock
	return f


## 走到一张图上站定，拍街上的人
func _scene(name: String, years: int, spot: Vector2, minute: float, free := {}, act: Variant = null) -> void:
	age = years
	for i in 4:
		_world(spot, minute, free, act)
		await _wait(0.4)
	await _wait(2.2)
	main.toast.visible = false
	print(name, " ", main.world.street._people.map(func(f): return [f.display_name, int(f.position.x)]))
	await _snap(name)


func _page(name: String, years: int, who: String) -> void:
	age = years
	_world(Vector2(1610, 720), 1000.0)
	await _wait(0.3)
	main.hobby.open()
	main.hobby._line = "folk"
	main.hobby.part("folk")._pick = who
	main.hobby._fill()
	await _wait(0.8)
	main.toast.visible = false
	await _snap(name)
	main._close_modal()
	await _wait(0.4)


func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(0.4)
	main = current_scene
	main.guide.process_mode = Node.PROCESS_MODE_DISABLED
	main._start_preview()
	main.names = {"qing": "小满", "mei": "阿蘅"}
	main.real_names = main.names
	for r in ["qing", "mei"]:
		main.world.actors[r].display_name = main.names[r]
	await _wait(1.0)
	main.net = load((get_script() as Script).resource_path.get_base_dir().path_join("fake_net.gd")).new()
	main.add_child(main.net)
	main.offline_preview = false
	main.life = {"turn": 60, "persons": {"qing": {"flags": [], "needs": {}}, "mei": {"flags": [], "needs": {}}}}
	main._partner_online = true
	main._met = true
	_world(Vector2(1610, 720), 1000.0)
	await _wait(1.0)
	while main.fx.is_busy():
		main.fx._era_tap_at = 0.0
		main.fx.dismiss()
		await _wait(0.4)
	for x in [["page", 42, ""], ["one", 42, "tian"], ["cold", 42, "qin"], ["gone", 42, "ding"], ["kid", 9, "ding"], ["old", 70, "fang"]]:
		if _wants(x[0]):
			await _page("page_" + x[0], x[1], x[2])
	if _wants("street"):
		await _scene("street9", 9, Vector2(_at("chess_table").x - 60.0, _at("chess_table").y), 1000.0)
		await _scene("street42", 42, Vector2(760.0, _at("chess_table").y), 1180.0)
	if _wants("river"):
		await _scene("river9", 9, Vector2(1560.0, _at("river_fish").y), 1180.0)
	if _wants("visit"):
		await _scene("visit", 9, _at("river_fish"), 1000.0, _free(1000.0, "fk_ding_fish"), "fish")
	if _wants("knock"):
		await _scene("knock", 42, Vector2(1300.0, _at("chess_table").y), 1000.0, _free(1000.0, "", {"role": "qing", "part": "folk", "who": "tian", "id": "fa_tian_x", "text": "田壮端着个锅站在门口，说新熬的，帮忙尝尝。", "options": ["尝一口", "留他坐会儿"]}))
	quit()
