extends SceneTree
## 捎一程走一遍（ui/lift_ui.gd、world3d/ride3d.gd）：点小签、选地方的卡、车来接、到地方。不联网，服务器那头由 Net 顶替。
##   xvfb-run -a godot --path client --rendering-driver opengl3 --fixed-fps 24 -s ../tools/shots/ride.gd -- \
##     --by=car --from=villa --to=cinema --stage=teen --age=16 --minute=1080 --out=/tmp/ride [--every=3] [--ta]
## --ta：不是我叫的，是 TA 叫了车来接我。--every：隔几格存一张。
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
var opt := {"by": "car", "from": "villa", "to": "cinema", "stage": "teen", "age": "16", "minute": "1080", "out": "/tmp/ride", "every": "3", "x": "2500"}
var main: Node


class Net extends "res://scripts/net/lifeline_client.gd":
	var tree: SceneTree
	var after := -1
	var to := ""
	func exit(id: String) -> void:
		to = id.get_slice(":", 1) if ":" in id else str(tree.opt.to)
		after = 4


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(str(opt.out))
	root.size = Vector2i(1280, 720)
	_run()


func _world(on: Variant) -> Dictionary:
	return {"turn": 1, "slot": 2, "actors": {}, "lift": {"can": {"qing": null if opt.has("ta") else opt.by, "mei": opt.by}, "on": on}}


func _shot(n: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [opt.out, n], 0.9)


func _run() -> void:
	Stage3D.set_mode("on", false)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 3:
		await process_frame
	main = current_scene
	main._start_preview()
	main.names = {"qing": "小满", "mei": "阿蘅"}
	var net := Net.new()
	net.tree = self
	main.life = {"abode": {"qing": "villa", "mei": "yard"}, "persons": {"qing": {"flags": ["p_known", "fam_rich"]}, "mei": {"flags": ["p_known"]}}}
	var w: Node = main.world
	var me: Node2D = w.me()
	var ta: Node2D = w.actors.mei
	var sc: Dictionary = w.scenes[str(opt.from)]
	me.position = Vector2(float(opt.x), float(sc.floors[-1]))
	me.walk_target = me.position
	ta.position = me.position + Vector2(130, 0)
	ta.net_target = ta.position
	ta.walk_target = ta.position
	w._enter_scene(sc)
	w.set_stage(str(opt.stage))
	w.age = int(opt.age)
	main._preview_minute = float(opt.minute)
	main.net = net
	var L: Node = main.lifts
	var on: Variant = {"role": "mei", "by": opt.by, "to": opt.to} if opt.has("ta") else null
	if on != null:
		ta.visible = false
	L.on_world(_world(on))
	for i in 12:
		await process_frame
	await _shot("a_tag")
	L.press()
	if not opt.has("ta"):
		for i in 20:
			await process_frame
		await _shot("b_card")
		main._close_modal()
		L._go("%s:%s" % [opt.by, opt.to], str(opt.by), str(opt.to))
	for i in 96:
		main._preview_minute = float(opt.minute)
		await process_frame
		if net.after > 0:
			net.after -= 1
			if net.after == 0:
				for ex in main.content.map.exits:
					if str(ex.to) == net.to:
						me.position = Vector2(main.content.birth.lift[opt.by].get("stops", {}).get(net.to, ex.arrive[0]), ex.arrive[1])
						me.walk_target = me.position
						break
				w._enter_scene(w.scenes[net.to])
				ta.visible = opt.has("ta")
				ta.position = me.position + Vector2(130, 0)
				ta.net_target = ta.position
				ta.walk_target = ta.position
				L.on_world(_world({"role": "mei" if opt.has("ta") else "qing", "by": opt.by, "to": net.to}))
		if i % int(opt.every) == 0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/f%03d.jpg" % [opt.out, i], 0.9)
	quit()
