extends SceneTree
## 动作连续帧：一个动作按时间切成几格排一条，或者一帧帧存成视频。站姿、走路、做事、表情改完都用它自己看一遍。
##   xvfb-run -a godot --path client --rendering-driver opengl3 -s res://../tools/shots/motion3d.gd -- --out=/tmp/mo \
##     --jobs="walk@qing:young;chess@mei:teen;idle@folk_uncle:old" [--cols=8] [--step=0.25] [--t0=1.0] [--close] [--yaw=度] [--dir=刚捏好的目录]
## 走路按一整步均分，--pace= 走多快（米每秒，2.54 是游戏里赶路的速度，会跑起来；1.3 是走）；别的动作从 t0 起每格隔 step 秒。--film=24：每个 job 存 --secs 秒的连续帧（jpg），文件夹名就是动作名，
## --up=0.3：镜头抬高多少（离人多远的几成），看得见桌面上的东西。
## 走路时人真的往前走。岁数后头再跟一个数是心情：walk@mei:young:-1 难过着走，:1 高兴着走。一个 job 里用逗号隔开几个人就一起拍。
const Figure := preload("res://scripts/world3d/figure3d.gd")
const Kit := preload("res://scripts/world3d/kit3d.gd")
const EMOTES := ["joy", "sad", "five", "shy", "wave", "laugh", "mad"]
const Mannequin := preload("mannequin.gd")
var opt := {"out": "/tmp/mo", "jobs": "", "cols": "8", "step": "0.25", "t0": "1.0", "dir": "", "yaw": "", "film": "0", "secs": "3", "size": "", "skit": "", "pace": "2.54"}
var vp: SubViewport
var cam: Camera3D
var bag: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var i := a.find("=")
		if i > 0:
			opt[a.substr(2, i - 2)] = a.substr(i + 1)
		else:
			opt[a.trim_prefix("--")] = true
	DirAccess.make_dir_recursive_absolute(opt.out)
	_run()


func _world() -> void:
	vp = SubViewport.new()
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var shade := Color(0.46, 0.43, 0.60)
	var lit := Color(1.0, 0.98, 0.94)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#cfc6b4")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = shade
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-38, -38, 0)
	sun.light_color = Color(lit.r - shade.r, lit.g - shade.g, lit.b - shade.b)
	sun.directional_shadow_max_distance = 40.0
	vp.add_child(sun)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 40)
	floor.mesh = pm
	floor.material_override = _flat(Color("#a89c88"))
	vp.add_child(floor)
	cam = Camera3D.new()
	cam.fov = 14.0
	vp.add_child(cam)
	cam.make_current()


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


func _box(size: Vector3, at: Vector3, c := Color("#8d8577")) -> void:
	var b := MeshInstance3D.new()
	b.mesh = Kit.box(size)
	b.position = at
	b.material_override = _flat(c)
	vp.add_child(b)
	bag.append(b)


func _person(who: String, act_: String) -> Node3D:
	var act := act_.get_slice("/", 0)      # strum/solo：只看弹吉他的 solo 那一出，和 --trick 一样
	var trick := act_.get_slice("/", 1) if "/" in act_ else str(opt.get("trick", ""))
	var w := who.split(":")
	var f := Figure.new()
	vp.add_child(f)
	if w[0].begins_with("folk"):
		var girl: bool = w[0].contains("woman") or w[0].contains("girl") or w[0].contains("granny") or w[0].contains("aunt")
		f.build("folk", w[1] if w.size() > 1 else "middle", {"model": w[0], "girl": girl, "stance": w[2] if w.size() > 2 else "", "season": str(opt.get("season", ""))})
	else:
		f.build(w[0], w[1], {"season": str(opt.get("season", ""))})
		if w.size() > 2:
			f.mood = float(w[2])
			f.felt = f.mood
	f.set_process(false)
	Mannequin.dress(f)
	seed(7)
	f.skill = float(opt.get("skill", 0.5))   # --skill=0..1：手上几分功夫（pursuit3d.gd）
	if act in ["walk", "skit"]:
		f.walking = act == "walk"
		f.speed = float(opt.pace)
		if opt.has("carry"):   # --carry=nape：手怎么放（walks3d.gd 的 carry）
			f._trip = maxi(0, (Figure.Walks.BASE[str(f.role) + "_" + str(f.stage)].carry as Array).find(str(opt.carry)))
	elif act == "sleep":
		f.asleep = true
	elif act in EMOTES:
		f.emote = act
	elif not act in ["idle", "skit"] and not act.begins_with("fid-") and not act.begins_with("st-") and not act.begins_with("duo-"):
		f.loop = act
		if act in Figure.Daily.ALL:
			f.live = act
	if trick != "":                    # --trick=solo：一直做的那几件事只看这一出花样，t0 从它起手算
		f.animate(0.01)
		f._everyday().pursuit.only(act, trick)
	for kv in str(opt.get("place", "")).split(",", false):
		f.place[kv.get_slice(":", 0)] = float(kv.get_slice(":", 1))   # --place=seat:0.44,table:0.73,edge:0.24
	bag.append(f)
	return f


func _advance(f: Node3D, secs: float) -> void:
	var n := maxi(1, int(ceil(secs * 30.0)))
	for i in n:
		f.animate(secs / n)


## 待机小动作（fidgets3d.gd）只看一出：job 写 fid-stretch@qing:young，t0 从这一出开头算起
func _fidget(f: Node3D, name: String) -> void:
	f.animate(0.01)
	var deck: RefCounted = f._actor().deck
	if name.begins_with("st-"):
		deck.stand = name.substr(3)
		name = ""
	deck.only(name)
	_advance(f, 0.5 / f._actor().pace)


func _aim(span: float, mid: float, x := 0.0) -> void:
	var dist := span * 0.5 / tan(deg_to_rad(7.0))
	cam.look_at_from_position(Vector3(x, mid + dist * float(opt.get("up", 0.025)), dist), Vector3(x, mid, 0))


func _shoot(path: String) -> void:
	for i in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image()
	if path.ends_with(".jpg"):
		im.save_jpg(path, 0.92)
	else:
		im.save_png(path)


func _run() -> void:
	if opt.dir != "":
		Figure.dir_path = str(opt.dir).path_join("")
	await process_frame   # 树还没就绪就把人放进去，set_process(false) 会被就绪那一下冲掉，人自己又走一遍时间，录出来快好几倍
	_world()
	var film := int(opt.film)
	for job in str(opt.jobs).split(";", false):
		var act: String = job.get_slice("@", 0)
		var who := job.get_slice("@", 1).split(",")
		var label := "%s_%s" % [act.replace("/", "-"), job.get_slice("@", 1).replace(":", "_").replace(",", "-")]
		if act.begins_with("duo-"):
			label = job.replace("@", "_")
			await _duo(act.substr(4), who[0], label, film)
		elif opt.has("reach"):
			_reach(act, who[0], label)
		elif film > 0:
			await _film(act, who, label, film)
		elif opt.has("grid"):
			await _grid(act, who[0], label)
		else:
			await _strip(act, who[0], label)
		for b in bag:
			b.free()
		bag.clear()
		print("saved ", label)
	quit()


## 对手戏（duo3d.gd）：job 写 duo-clap@childhood。不录像就按 --t0、--step 切 cols 格
func _duo(name: String, stage: String, label: String, fps: int) -> void:
	const Duo := preload("res://scripts/world3d/duo3d.gd")
	var pair := [_person("qing:" + stage, "idle"), _person("mei:" + stage, "idle")]
	var gap: float = Duo.gap(name, stage) * (pair[0].height + pair[1].height) * 0.5
	for i in 2:
		var f: Node3D = pair[i]
		var o: Node3D = pair[1 - i]
		f.position.x = (-0.5 if i == 0 else 0.5) * gap
		f.partner = o
		f.dir = 1 if i == 0 else -1
		f.duet = name
		f.duet_n = int(opt.get("turn", 0))
	for f: Node3D in pair:
		f.mate = f.partner.position
	var tall: float = maxf(pair[0].height, pair[1].height)
	var rate := fps if fps > 0 else 30
	var span := tall * 1.25 if not opt.has("close") else 0.75
	var dir := "%s/%s" % [opt.out, label]
	var sz := str(opt.size if opt.size != "" else ("640x640" if fps > 0 else "330x420")).split("x")
	vp.size = Vector2i(int(sz[0]), int(sz[1]))
	_aim(span, tall * 0.53 if not opt.has("close") else tall * 0.80)
	if fps > 0:
		DirAccess.make_dir_recursive_absolute(dir)
	var strip := Image.create(vp.size.x * int(opt.cols), vp.size.y, false, Image.FORMAT_RGB8)
	var shot := 0
	for i in int(float(Duo.SHOW[name].len) * rate):
		for f: Node3D in pair:
			f.duet_t = float(i) / rate
			f.animate(1.0 / rate)
		if fps > 0:
			await _shoot("%s/%04d.jpg" % [dir, i])
		elif shot < int(opt.cols) and i / float(rate) >= float(opt.t0) + shot * float(opt.step):
			for k in 2:
				await process_frame
			await RenderingServer.frame_post_draw
			var im := vp.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			strip.blit_rect(im, Rect2i(Vector2i.ZERO, vp.size), Vector2i(vp.size.x * shot, 0))
			shot += 1
	if fps <= 0:
		strip.save_png("%s/%s.png" % [opt.out, label])


## 接触误差：手该落在哪、实际落在哪，差多少毫米；手腕折不过去、只好换个朝向时，手指偏了几度
func _reach(act: String, who: String, label: String) -> void:
	var f := _person(who, act)
	var worst := {"l": 0.0, "r": 0.0}
	var when := {"l": 0.0, "r": 0.0}
	var wrist := 0.0
	for i in 240:
		f.animate(1.0 / 20.0)
		if i < 24:
			continue
		for n: String in worst:
			if float(f._pose.get("w_" + n, 0.0)) < 0.95:
				continue
			var hand: Node3D = f.j["hand_" + n]
			var got: Vector3 = f._rel(hand) * (f._pose["ik_of_" + n] as Vector3)
			var e: float = (got - (f._pose["ik_at_" + n] as Vector3)).length() * 1000.0
			if e > worst[n]:
				worst[n] = e
				when[n] = i / 20.0
			var fd: Vector3 = f._rel(hand).basis * Vector3.DOWN
			wrist = maxf(wrist, rad_to_deg(fd.angle_to(f._pose["ik_fd_" + n])))
	print("%-28s 左手差 %4.0f mm（%4.1f 秒） 右手差 %4.0f mm（%4.1f 秒） 手指朝向最多偏 %3.0f 度" % [label, worst.l, when.l, worst.r, when.r, wrist])


## 一出连着的短戏：--skit="walk:1.6,run:1,back:1,idle:2,turn:1,wave:1.4,…"，job 写 skit@谁。turn 是换个方向站着；看的是动作和动作之间接得顺不顺
func _cue(f: Node3D, t: float, dt: float) -> void:
	var at := 0.0
	var what := "idle"
	var turns := 0
	var skit := str(opt.skit).split(",", false)
	for i in skit.size():
		if t < at:
			break
		what = skit[i].get_slice(":", 0)
		turns += int(what == "turn")
		at += float(skit[i].get_slice(":", 1))
	f.dir = -1 if turns % 2 == 1 else 1
	var v := {"walk": 1.3, "run": 2.54, "back": -2.54}.get(what, 0.0) as float
	if v != 0.0:
		f.dir = signi(int(signf(v)))
	var goal: Vector3 = f.get_meta("goal", f.position) + Vector3(v * dt, 0, 0)
	f.set_meta("goal", goal)
	f.position = f.follow(goal, dt, v != 0.0)
	var e := what if what in EMOTES else ""
	if f.emote != e:
		f.emote_t = 0.0
	f.emote = e
	f.loop = "" if what in EMOTES or what in ["walk", "run", "back", "idle", "turn"] else what


func _strip(act: String, who: String, label: String) -> void:
	var cols := int(opt.cols)
	var close := opt.has("close")
	var figs: Array = []
	var gap := 0.0
	for i in cols:
		var f := _person(who, act)
		gap = 0.52 if close else f.height * (0.72 if act != "walk" else 0.62)
		f.position.x = (i - (cols - 1) * 0.5) * gap
		if act == "walk":
			f.phase = float(i) / cols
			for n in 40:
				f.animate(0.033)
		else:
			if act.begins_with("fid-"):
				_fidget(f, act.substr(4))
			elif act.begins_with("st-"):
				_fidget(f, act)          # 站法（stands3d.gd）：st-arms@qing:young
			_advance(f, float(opt.t0) + i * float(opt.step))
		if opt.yaw != "":
			f.rotation.y = -f._yaw + deg_to_rad(float(opt.yaw))
			f.animate(0.0001)
		figs.append(f)
	var tall: float = figs[0].height
	var aspect := gap * (cols + 0.2) / (tall * 1.25 if not close else 0.62)
	vp.size = Vector2i(int(420 * aspect), 420)
	if close:
		_aim(0.62, float(figs[0].height) * (0.62 if str(opt.close) == "hands" else 1.0) - (0.0 if str(opt.close) == "hands" else 0.22))
	else:
		_aim(tall * 1.25, tall * 0.53)
	await _shoot("%s/%s.png" % [opt.out, label])


## 一个人一格一格照（--grid，格子大小 --cell=360x420）：镜头正对着他，不像 _strip 那样越靠边看得越斜。看朝镜头的角度、脸露不露用这个
func _grid(act: String, who: String, label: String) -> void:
	var f := _person(who, act)
	var cell := str(opt.get("cell", "340x400")).split("x")
	vp.size = Vector2i(int(cell[0]), int(cell[1]))
	if opt.has("close"):
		_aim(float(opt.get("tall", 0.66)), f.height * float(opt.get("eye", 0.86)) - (0.30 * f.height if opt.has("sit") else 0.0))
	else:
		_aim(f.height * 1.22, f.height * 0.53)
	var cols := int(opt.cols)
	var rows := int(opt.get("rows", 1))
	var sheet := Image.create(vp.size.x * cols, vp.size.y * rows, false, Image.FORMAT_RGB8)
	_advance(f, float(opt.t0))
	for i in cols * rows:
		if opt.yaw != "":
			f.rotation.y = -f._yaw + deg_to_rad(float(opt.yaw) + (360.0 / (cols * rows) * i if opt.has("spin") else 0.0))   # --spin：一格转一点，转一圈
		for k in 2:
			await process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, vp.size), Vector2i(i % cols, i / cols) * vp.size)
		_advance(f, float(opt.step))
	sheet.save_png("%s/%s.png" % [opt.out, label])


func _film(act: String, who: Array, label: String, fps: int) -> void:
	var dir := "%s/%s" % [opt.out, label]
	DirAccess.make_dir_recursive_absolute(dir)
	var figs: Array = []
	var x := 0.0
	var tall := 0.0
	for w in who:
		var f := _person(w, act)
		x += f.height * 0.36
		f.position.x = x
		x += f.height * 0.36
		tall = maxf(tall, f.height)
		_advance(f, 0.5)
		figs.append(f)
	var sz := str(opt.size if opt.size != "" else "960x540").split("x")
	vp.size = Vector2i(int(sz[0]), int(sz[1]))
	var aspect := float(vp.size.x) / vp.size.y
	var secs := float(opt.secs)
	var span := maxf(tall * 1.25, x / aspect)
	if opt.has("close"):
		span = maxf(0.6, x / aspect)
		_aim(span, tall - span * 0.36, x * 0.5)
	else:
		_aim(span, span * 0.5 - tall * 0.09, x * 0.5)
	for i in int(secs * fps):
		for f in figs:
			if act == "skit":
				_cue(f, float(i) / fps, 1.0 / fps)
			if f.walking and act != "skit":
				var step: float = f.speed / fps
				f.position.x += step * f.dir
				f.phase = fmod(f.phase + step / f._stride_len(), 1.0)
				if f == figs[figs.size() / 2]:
					cam.position.x += step * f.dir   # 镜头跟着走
			f.animate(1.0 / fps)
		await _shoot("%s/%04d.jpg" % [dir, i])
