extends SceneTree
## 人物定妆照。
##   xvfb-run -a godot --path client --rendering-driver opengl3 -s res://../tools/shots/figures3d.gd -- --out=/tmp/fig \
##     [--dir=/tmp/捏好的目录] [--who=qing:young,mei:old] [--pose=idle] [--close] [--spin] [--yaw=度] [--evening]
## 不给 --who 就十个人排一排。--spin：同一个人转四个面。--close：头和肩。--dir：直接读刚捏好的 glb，不用先导入。
## --face=brow_up:1,wide:1：直接拧脸上的表情零件（名字见 figure_face.gdshader）。
## --id：站直正视的证件照，配 --yaw=0,40,86 和 --smile=0.5。
## --season=summer：穿哪个季节的衣服，没有那一身的还穿平常的。
## --goggles=0：穿泳衣（--season=swim）的把泳镜拉到眼睛上，1 推在额头上。
## --plain：纯绿底、没有地，拿来抠剪影。
## --folk：街坊（who 写模型名，folk_xxx）。
## --lod=6：省面放宽到几个像素，手机档是 6（配 --size=1536x864 就是手机上看到的）。
const Figure := preload("res://scripts/world3d/figure3d.gd")
var opt := {"out": "/tmp/fig", "pose": "idle", "who": "", "dir": "", "yaw": "", "name": "", "phase": "", "size": "1920x1080", "t": "0.8"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1] if kv.size() > 1 else true
	DirAccess.make_dir_recursive_absolute(opt.out)
	_run()


func _run() -> void:
	if opt.dir != "":
		Figure.dir_path = str(opt.dir).path_join("")
	var vp := SubViewport.new()
	var sz := str(opt.size).split("x")
	vp.size = Vector2i(int(sz[0]), int(sz[1]))
	vp.msaa_3d = Viewport.MSAA_4X
	vp.mesh_lod_threshold = float(opt.get("lod", 1.0))
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(vp)
	# 光的约定见 ink.gdshaderinc：环境光 = 影色，太阳 / PI = 主光色 - 影色
	var evening := opt.has("evening")
	var shade := Color(0.36, 0.28, 0.50) if evening else Color(0.46, 0.43, 0.60)
	var lit := Color(1.0, 0.80, 0.56) if evening else Color(1.0, 0.98, 0.94)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#d8735a") if evening else Color("#cfc6b4")
	if opt.has("plain"):
		env.background_color = Color(0.0, 1.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = shade
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = not opt.has("noshadow")
	sun.rotation_degrees = Vector3(-38, -38, 0)
	sun.light_color = Color(lit.r - shade.r, lit.g - shade.g, lit.b - shade.b)
	sun.light_energy = 1.0
	sun.directional_shadow_max_distance = 20.0
	vp.add_child(sun)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	floor.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("#a89c88")
	fm.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	floor.material_override = fm
	floor.visible = not opt.has("plain")
	vp.add_child(floor)
	var who: Array = []
	if opt.who == "":
		for st in ["childhood", "teen", "young", "middle", "old"]:
			for r in ["qing", "mei"]:
				who.append([r, st])
	else:
		for w in str(opt.who).split(","):
			who.append(Array(w.split(":")))
	var turn := opt.has("spin")
	if turn:
		who = [who[0], who[0], who[0], who[0]]
	var close := opt.has("close")
	var gap := (0.36 if opt.has("id") else 0.50) if close else 0.86
	var figs: Array = []
	for i in who.size():
		var f := Figure.new()
		vp.add_child(f)
		var w: Array = who[i]
		if str(w[0]).begins_with("folk"):
			var girl: bool = str(w[0]).contains("woman") or str(w[0]).contains("girl") or str(w[0]).contains("granny")
			f.build("folk", w[1] if w.size() > 1 else "young", {"model": w[0], "girl": girl, "season": str(opt.get("season", ""))})
		else:
			f.build(w[0], w[1], {"season": str(opt.get("season", ""))})
		f.set_process(false)
		f.position.x = (i - (who.size() - 1) * 0.5) * gap
		f.dir = 1 if i % 2 == 0 else -1
		match opt.pose:
			"walk": f.walking = true
			"idle": pass
			"sleep": f.asleep = true
			_:
				if opt.pose in ["joy", "sad", "five", "shy", "wave"]:
					f.emote = opt.pose
				else:
					f.loop = opt.pose
		f.phase = float(opt.phase) if opt.phase != "" else 0.12 + 0.1 * i
		f._blink_t = 99.0
		for n in 20:
			f.animate(float(opt.t) / 20.0)
		if turn:
			f.rotation.y = -f._yaw + [0.35, 1.45, PI, -1.2][i]
		elif opt.yaw != "":  # 一个数是大家都转这么多；几个数用逗号隔开，一人一个
			var ys := str(opt.yaw).split(",")
			f.rotation.y = -f._yaw + deg_to_rad(float(ys[mini(i, ys.size() - 1)]))
		f.animate(0.0001)
		if f.goggles != null and opt.has("goggles"):
			f.goggles.place(float(opt.goggles))
		figs.append(f)
	var cam := Camera3D.new()
	vp.add_child(cam)
	var aspect := float(vp.size.x) / vp.size.y
	var tall := 0.0
	for f in figs:
		tall = maxf(tall, f.height)
	var span := maxf(tall * 1.22, gap * (who.size() + 0.15) / aspect)
	var mid := span * 0.5 - tall * 0.09
	if close:
		span = maxf(0.40 if opt.has("id") else 0.52, gap * who.size() / aspect)
		mid = tall - span * (0.42 if opt.has("id") else 0.36)
	cam.fov = 14.0
	var dist := span * 0.5 / tan(deg_to_rad(7.0))
	cam.look_at_from_position(Vector3(0, mid + span * (0.02 if close else 0.10), dist), Vector3(0, mid, 0))
	cam.make_current()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 6:
		await process_frame
	if opt.has("id"):  # 证件照：站直，正视前方，手垂着，脸上不使劲（--smile 带笑）
		for i in figs.size():
			var f: Node3D = figs[i]
			f.set_process(false)
			for n: Node3D in f._bones:
				n.rotation = Vector3.ZERO
			f._pose_bones()
			f.rotation.y = 0.0
			for c: Node in f.get_children():
				if c is Node3D and absf((c as Node3D).rotation.y) > 0.0:
					(c as Node3D).rotation.y = 0.0
			f.rotation.y = deg_to_rad(float(str(opt.yaw if opt.yaw != "" else "0").split(",")[mini(i, str(opt.yaw).count(","))]))
			f.muscles.step(5.0, {"smile": float(opt.get("smile", 0.0))}, Vector2.ZERO, 0.0)
			if figs.size() == 1:
				cam.position.x = (f.j.head as Node3D).global_position.x + 0.02 * sin(f.rotation.y)
		await process_frame
	if opt.has("face"):
		for f in figs:
			f.set_process(false)  # 进树以后引擎会把它重新打开
			for part in str(opt.face).split(","):
				var kv := part.split(":")
				f.face_mat.set_shader_parameter(kv[0], float(kv[1]))
		await process_frame
	await RenderingServer.frame_post_draw
	var name: String = opt.name if opt.name != "" else "%s%s%s" % [opt.pose, "_close" if close else "", ("_" + str(opt.who).replace(":", "_").replace(",", "-")) if opt.who != "" else ""]
	vp.get_texture().get_image().save_png("%s/%s.png" % [opt.out, name])
	print("saved ", name)
	quit()
