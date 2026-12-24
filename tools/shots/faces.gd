extends SceneTree
## 两个人互相变脸：regard3d.gd 的一出，按时刻切成几格排一条，或者一帧帧存下来拼片子。
##   xvfb-run -a godot --path client --rendering-driver opengl3 -s res://../tools/shots/faces.gd -- --out=/tmp/fa \
##     --jobs="caught@young;cold@teen;laugh@childhood" [--lead=mei] [--at=0.5,1.9,2.4,3.5] [--film=24 --secs=8] [--size=960x540] [--span=0.8]
## job 也可以写成 wave@young：起头的那个演这个动作，看另一个人脸上怎么接。一个人的走神写 solo@young:-1（后头是心情）
const Figure := preload("res://scripts/world3d/figure3d.gd")
const Regard := preload("res://scripts/world3d/regard3d.gd")
var opt := {"out": "/tmp/fa", "jobs": "", "at": "0.4,1.2,1.9,2.6,3.4,4.6,6.0", "film": "0", "secs": "8", "lead": "mei", "size": "", "span": "0.80", "gap": "0.36", "seed": "3", "season": "", "paper": "#cfc6b4"}
var vp: SubViewport
var cam: Camera3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var i := a.find("=")
		if i > 0:
			opt[a.substr(2, i - 2)] = a.substr(i + 1)
	DirAccess.make_dir_recursive_absolute(opt.out)
	_run()


func _world() -> void:
	vp = SubViewport.new()
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(str(opt.paper))
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.46, 0.43, 0.60)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-38, -38, 0)
	sun.light_color = Color(0.54, 0.55, 0.34)
	sun.directional_shadow_max_distance = 40.0
	vp.add_child(sun)
	cam = Camera3D.new()
	cam.fov = 14.0
	vp.add_child(cam)
	cam.make_current()


func _snap() -> Image:
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await process_frame
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	return im


func _run() -> void:
	await process_frame
	_world()
	var film := int(opt.film)
	var sz := str(opt.size if opt.size != "" else ("960x540" if film > 0 else "420x300")).split("x")
	vp.size = Vector2i(int(sz[0]), int(sz[1]))
	for job: String in str(opt.jobs).split(";", false):
		var what := job.get_slice("@", 0)
		var who := job.get_slice("@", 1).split(":")
		var pair := {}
		for r: String in ["qing", "mei"]:
			var f := Figure.new()
			vp.add_child(f)
			f.build(r, who[0], {"season": str(opt.season)})
			f.set_process(false)
			pair[r] = f
		var q: Node3D = pair.qing
		var m: Node3D = pair.mei
		if who.size() > 1:
			q.mood = float(who[1])
			q.felt = q.mood
			m.mood = q.mood if what == "solo" else 0.0
			m.felt = m.mood
		var gap: float = float(opt.gap) * (q.height + m.height) * 0.5
		for r: String in pair:
			var f: Node3D = pair[r]
			f.position.x = (-0.5 if r == "qing" else 0.5) * gap
			f.dir = 1 if r == "qing" else -1
			f.partner = pair["mei" if r == "qing" else "qing"]
		q.mate = m.position
		m.mate = q.position
		q.look_partner = 0.0
		var brain := Regard.new(int(opt.seed))
		for i in 30:
			q.animate(1.0 / 30.0)
			m.animate(1.0 / 30.0)
		brain.tick(0.001, q, m, true)
		if Regard.PLAYS.has(what):
			brain.ask(what, str(opt.lead))
		elif what != "solo":
			pair[opt.lead].emote = what
			pair[opt.lead].emote_t = 0.0
			pair[opt.lead].emote_n += 1
		var span: float = float(opt.span) * (q.height + m.height) * 0.5 / 1.65
		var mid: float = (q.height + m.height) * 0.5 - span * 0.30
		cam.look_at_from_position(Vector3(0, mid + span * 0.05, span * 0.5 / tan(deg_to_rad(7.0))), Vector3(0, mid, 0))
		var label := job.replace("@", "_").replace(":", "_")
		var fps := film if film > 0 else 30
		var marks: Array = Array(str(opt.at).split(",", false)).map(func(s: String) -> float: return float(s))
		var row: Array = []
		var secs: float = float(opt.secs) if film > 0 else float(marks[-1]) + 0.05
		if film > 0:
			DirAccess.make_dir_recursive_absolute("%s/%s" % [opt.out, label])
		for i in int(secs * fps):
			brain.tick(1.0 / fps, q, m, true)
			q.animate(1.0 / fps)
			m.animate(1.0 / fps)
			if film > 0:
				(await _snap()).save_jpg("%s/%s/%04d.jpg" % [opt.out, label, i], 0.93)
			elif row.size() < marks.size() and (i + 1.0) / fps >= float(marks[row.size()]):
				row.append(await _snap())
		if film <= 0 and not row.is_empty():
			var sheet := Image.create(vp.size.x * row.size(), vp.size.y, false, Image.FORMAT_RGB8)
			for i in row.size():
				sheet.blit_rect(row[i], Rect2i(Vector2i.ZERO, vp.size), Vector2i(vp.size.x * i, 0))
			sheet.save_jpg("%s/%s.jpg" % [opt.out, label], 0.93)
		q.free()
		m.free()
		print("saved ", label)
	quit()
