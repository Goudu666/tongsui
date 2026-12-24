extends SceneTree
## 主视觉的底片（实时 3D 版）：标题页静帧、七章章首、商店宣传图，都是游戏里真的 3D 画面。
##   xvfb-run -a godot --path client --rendering-driver opengl3 --resolution 2400x1080 -s res://../tools/shots/keyart3d.gd -- --out=DIR [--only=title,ch1] [--small]
## 出来：DIR/<名字>.png，外加 DIR/meta.json（每张两个人脚底中点、头顶在画面里的像素位置，keyart.py 按它裁横条）。
## 然后 python3 tools/art/keyart.py DIR --store OUT 排字、裁切。
##
## 标题（title）：world3d/title3d.gd 的镜头本身，停在推拉的起点（hold = 0）——标题页先铺的静帧和随后化开的活 3D 是同一个画面。
## 其余：进游戏摆好图、钟点、年纪、季节、两个人在做的事，然后把实时 3D 的镜头从侧视换成一台低一点、近一点的透视镜头，
## 对着两个人（Rig 每帧在 stage3d 之后改相机），舞台那一层提到最上面盖住所有 2D 字和界面。hud = true 的那张照游戏里原样拍（商店截图）。
## 楼里、海河边、小学这几张图的 3D 要实时 3D 铺开以后才有（stage3d.BUILDERS 里没有的图会拍成 2D）。

const Title3D := preload("res://scripts/world3d/title3d.gd")
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const Faces := preload("res://scripts/world3d/faces3d.gd")
const Regard := preload("res://scripts/world3d/regard3d.gd")

## 镜头：cam = 相机相对两个人脚底中点的位置（米），aim = 看向哪儿（相对同一点），fov 竖直视角。
## x = 我在 2D 图上的位置，gap = 对门离我多远（null = 只有我），floor = 第几层（图上从上往下），
## me / other = 两个人在做的事（map.yaml 的行动 id，决定演哪套动作）。
## face = 两个人各是什么脸（faces3d.gd 的 BOOK），没写就是浅笑。游戏里的脸是随机演的，照片要点名，不然离别那张会抽到大笑。
const SHOTS := [
	# 标题页的静帧是天还没亮的那一刻（活的 3D 从这儿接着亮）；title_up 是太阳出来以后，商店图用
	{"name": "title", "title": true, "rise": 0.0},
	{"name": "title_up", "title": true, "rise": 1.0},
	# 没人的楼顶：大厅、开场白这些整页的右边（ui/page_back.gd），人另外站在前头。出来以后转成 client/art/keyart/roof.jpg
	{"name": "roof", "title": true, "empty": true, "rise": 1.0},
	# 一 对门：三四岁，楼道里，两扇门对着；他朝对门招手
	{"name": "ch1", "scene": "building", "floor": 1, "x": 1430, "gap": 260, "minute": 470, "stage": "childhood", "season": "spring", "turn": 0,
		"me": "knock", "turn_to": {"qing": 35.0, "mei": -40.0}, "cam": Vector3(-0.35, 0.75, 4.4), "aim": Vector3(0.0, 0.8, 0.0), "fov": 34.0},
	# 二 一个班：校门口，秋天早上
	{"name": "ch2", "scene": "primary", "floor": 0, "x": 470, "gap": 115, "minute": 470, "stage": "childhood", "season": "autumn", "turn": 0,
		"turn_to": {"qing": 25.0, "mei": -30.0}, "cam": Vector3(0.5, 0.8, 4.2), "aim": Vector3(0.0, 0.85, 0.0), "fov": 32.0},
	# 三 过桥：海河边的栏杆，傍晚
	{"name": "ch3", "scene": "river", "floor": 0, "x": 1300, "gap": 105, "minute": 1135, "stage": "teen", "season": "summer", "turn": 0,
		"me": "rail_talk", "other": "rail_talk", "face": {"qing": "smile", "mei": "smile"}, "turn_to": {"qing": 50.0, "mei": -45.0}, "cam": Vector3(-1.0, 1.55, 4.6), "aim": Vector3(0.2, 1.05, -0.6), "fov": 32.0},
	# 四 远近：冬天傍晚下着雪，楼下车站，一个人搬着箱子要走
	{"name": "ch4", "scene": "street", "floor": 0, "x": 410, "gap": 130, "minute": 1150, "stage": "young", "season": "winter", "turn": 0,
		"me": "help_out", "mood": 0.0, "face": {"qing": "miss_you", "mei": "hold_tears"}, "turn_to": {"mei": -35.0}, "cam": Vector3(0.7, 1.0, 5.0), "aim": Vector3(0.0, 1.1, 0.0), "fov": 32.0},
	# 五 安家：楼道里，晚上，两家门口说话
	{"name": "ch5", "scene": "building", "floor": 1, "x": 1560, "gap": 120, "minute": 1150, "stage": "middle", "season": "spring", "turn": 0,
		"me": "chat", "other": "chat", "face": {"qing": "smile", "mei": "smile"}, "cam": Vector3(-0.5, 1.0, 4.6), "aim": Vector3(0.0, 1.1, 0.0), "fov": 33.0},
	# 六 半辈子：早点铺，夏天早上
	{"name": "ch6", "scene": "street", "floor": 0, "x": 520, "gap": 125, "minute": 430, "stage": "middle", "season": "summer", "turn": 0,
		"me": "chat", "other": "chat", "face": {"qing": "smile", "mei": "smile"}, "cam": Vector3(0.6, 1.0, 4.8), "aim": Vector3(0.0, 0.98, 0.0), "fov": 33.0},
	# 七 河边：老了，秋天傍晚钓鱼
	{"name": "ch7", "scene": "river", "floor": 0, "x": 1960, "gap": 120, "minute": 1135, "stage": "old", "season": "autumn", "turn": 0,
		"me": "fish", "other": "walk_river", "cam": Vector3(-0.9, 1.6, 4.8), "aim": Vector3(0.2, 1.0, -0.4), "fov": 33.0},
	# 商店：下雨的晚上，茶社的灯笼底下躲雨
	{"name": "store_rain", "scene": "street", "floor": 0, "x": 3420, "gap": 115, "minute": 1185, "stage": "young", "season": "summer", "turn": 2,
		"turn_to": {"qing": 30.0, "mei": -30.0}, "exposure": 1.35, "cam": Vector3(0.9, 1.1, 5.6), "aim": Vector3(0.0, 1.3, 0.0), "fov": 36.0},
	# 商店：老了，还是对门（海河边，傍晚，远处是铁桥）
	{"name": "store_old", "scene": "river", "floor": 0, "x": 2300, "gap": 110, "minute": 1140, "stage": "old", "season": "autumn", "turn": 0,
		"me": "walk_river", "other": "walk_river", "turn_to": {"qing": 45.0, "mei": -40.0}, "cam": Vector3(-2.2, 1.15, 4.0), "aim": Vector3(1.1, 1.55, -1.0), "fov": 40.0},
	# 商店：游戏里原样（侧视、界面都在）
	{"name": "store_play", "scene": "street", "floor": 0, "x": 1540, "gap": 120, "minute": 1100, "stage": "teen", "season": "autumn", "turn": 0,
		"me": "chat", "other": "chat", "hud": true, "label": "15 岁 · 秋分", "zoom": 3.0, "look": Vector2(60, -110)},
]

var out_dir := "/tmp/keyart3d"
var only: Array = []
var small := false
var main: Node
var meta := {}


## 每帧在 stage3d 之后（process_priority 大的后跑）把相机换成透视镜头，对着两个人
class Rig extends Node:
	var stage: Node = null
	var shot: Dictionary = {}
	var feet := Vector3.ZERO
	var _precip: CPUParticles3D = null

	func _init() -> void:
		process_priority = 1000

	func figs() -> Array:
		var res: Array = []
		if stage == null:
			return res
		for f in stage.figures.values():
			if is_instance_valid(f) and f.visible:
				res.append(f)
		return res

	func _process(_d: float) -> void:
		if stage == null or shot.is_empty() or shot.get("hud", false) or stage.cam == null:
			return
		# 街坊、路人：镜头里只要两个人（shot.folks = true 才留着）
		if not shot.get("folks", false) and "folk_figs" in stage:
			for f in stage.folk_figs.values():
				if is_instance_valid(f):
					f.visible = false
		var fs := figs()
		if fs.is_empty():
			return
		# 两个人朝哪儿：侧视里只有左右，透视镜头下转一点才是「看着对方」（度，正 = 往右转）
		var turn: Dictionary = shot.get("turn_to", {})
		for r in turn:
			var f = stage.figures.get(r)
			if f != null and "j" in f and f.j.has("root"):
				(f.j.root as Node3D).rotation.y = deg_to_rad(float(turn[r]))
				if f._skel != null:
					f._pose_bones()   # 骨头也得跟着转：不然头发转走了，脸还朝原来那边，正面看是个没刘海的
		if shot.has("exposure"):
			stage.env.tonemap_exposure = float(shot.exposure)
		var m := Vector3.ZERO
		for f in fs:
			m += (f as Node3D).global_position
		m /= fs.size()
		feet = m
		var cam: Camera3D = stage.cam
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.frustum_offset = Vector2.ZERO
		cam.fov = float(shot.get("fov", 34.0))
		cam.global_position = m + (shot.get("cam", Vector3(0, 1, 5)) as Vector3)
		cam.look_at(m + (shot.get("aim", Vector3(0, 1, 0)) as Vector3), Vector3.UP)
		# 移轴对准两个人的胸口；清楚的那条宽一点，远处的楼才化开
		var chest := cam.unproject_position(m + Vector3(0, 0.75 * float(fs[0].scale.y), 0))
		var vy := float(stage.vp.size.y)
		stage.post.set_shader_parameter("focus_y", clampf(chest.y / vy, 0.2, 0.9))
		stage.post.set_shader_parameter("focus_band", float(shot.get("band", 0.22)))
		stage.post.set_shader_parameter("tilt", float(shot.get("tilt", 0.7)))
		stage.post.set_shader_parameter("grain", 0.012)
		_rain_snow(str(stage.weather) if "weather" in stage else "", m)

	## 雨、雪：游戏里是 2D 一层飘在上头，透视镜头下对不上，拍照时换成 3D 的（雨丝是竖着的细条，雪是小白片）
	func _rain_snow(kind: String, at: Vector3) -> void:
		if kind != "rain" and kind != "snow":
			if _precip != null:
				_precip.queue_free()
				_precip = null
			return
		if _precip != null and _precip.get_meta("kind", "") == kind:
			return
		if _precip != null:
			_precip.queue_free()
		var rain := kind == "rain"
		var p := CPUParticles3D.new()
		p.set_meta("kind", kind)
		var q := QuadMesh.new()
		q.size = Vector2(0.008, 0.36) if rain else Vector2(0.05, 0.05)
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if rain else BaseMaterial3D.BILLBOARD_PARTICLES
		mt.albedo_color = Color(0.78, 0.84, 0.95, 0.32) if rain else Color(1.0, 1.0, 1.0, 0.95)
		if not rain:
			# 雪片是一团软的圆点，不是方块
			var g := Gradient.new()
			g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
			g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)])
			var gt := GradientTexture2D.new()
			gt.gradient = g
			gt.fill = GradientTexture2D.FILL_RADIAL
			gt.fill_from = Vector2(0.5, 0.5)
			gt.fill_to = Vector2(1.0, 0.5)
			gt.width = 32
			gt.height = 32
			mt.albedo_texture = gt
		q.material = mt
		p.mesh = q
		p.amount = 2400 if rain else 1600
		p.lifetime = 0.9 if rain else 7.0
		p.preprocess = p.lifetime
		p.local_coords = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(7.0, 0.3, 4.0)
		p.direction = Vector3(0.06, -1.0, 0.0)
		p.spread = 2.0 if rain else 25.0
		p.initial_velocity_min = 8.0 if rain else 0.35
		p.initial_velocity_max = 9.5 if rain else 0.6
		p.gravity = Vector3(0, -6.0, 0) if rain else Vector3(0.12, -0.35, 0.05)
		p.scale_amount_min = 0.5 if not rain else 0.7
		p.scale_amount_max = 1.3
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# 先放到位再进树：预热（preprocess）是在进树那一刻按当时的位置算的
		p.position = stage.root3d.to_local(at + Vector3(0.0, 6.5 if rain else 4.5, 1.5)) if stage.root3d.is_inside_tree() else at
		stage.root3d.add_child(p)
		_precip = p

	## 两个人脚底中点、头顶（最高的那个）在画面上的位置（屏幕像素）
	func marks(screen: Vector2) -> Dictionary:
		var cam: Camera3D = stage.cam
		var k := screen / Vector2(stage.vp.size)
		var fp := cam.unproject_position(feet) * k
		var top := INF
		var xs: Array = []
		for f in figs():
			var h: Node3D = f.j.get("head") if "j" in f else null
			var hp: Vector3 = h.global_position + Vector3(0, 0.24 * f.scale.y, 0) if h != null else f.global_position + Vector3(0, 1.7, 0)
			top = minf(top, (cam.unproject_position(hp) * k).y)
			xs.append(roundi((cam.unproject_position(f.global_position) * k).x))
		return {"feet": [roundi(fp.x), roundi(fp.y)], "head": roundi(top), "xs": xs}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			only = Array(a.trim_prefix("--only=").split(","))
		elif a == "--small":
			small = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	var old := FileAccess.get_file_as_string(out_dir + "/meta.json")
	if old != "":
		var d = JSON.parse_string(old)
		if d is Dictionary:
			meta = d
	Stage3D.Cine.steady = true
	Stage3D.set_mode("on", false)  # 软件渲染很慢，别让自动模式退回 2D
	_run()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wanted(s: Dictionary) -> bool:
	return only.is_empty() or str(s.name) in only


func _snap(n: String, extra: Dictionary = {}) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, n])
	var m := extra.duplicate()
	m["size"] = [img.get_width(), img.get_height()]
	meta[n] = m
	var f := FileAccess.open(out_dir + "/meta.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(meta, "  "))
	f.close()
	print("shot ", n, " ", img.get_size(), " ", extra)


func _run() -> void:
	for s in SHOTS:
		if s.get("title", false) and _wanted(s):
			await _title(s)
	var rest := SHOTS.filter(func(s): return not s.get("title", false) and _wanted(s))
	if not rest.is_empty():
		await _game(rest)
	quit()


## 标题页：title3d 的镜头停在起点
func _title(s: Dictionary) -> void:
	var t3 := Title3D.new()
	t3.quality = "keyart"
	t3.hold = 0.0
	t3.rise = float(s.get("rise", 1.0))
	if s.get("empty", false):
		t3.shot = t3.shot.duplicate()
		t3.shot["figs"] = []
	root.add_child(t3)
	await _frames(2)
	# 风筝、鸽群、落叶要动起来一会儿才在该在的地方；头几帧编译 shader
	while t3.t < 6.0:
		await process_frame
	await _snap(str(s.name))
	t3.queue_free()
	await _frames(2)


func _game(shots: Array) -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(3)
	main = current_scene
	main._start_preview()
	main.names = {"qing": "", "mei": ""}
	await _frames(4)
	var w: Node = main.world
	w.push_lock = 1.0   # 机位都是照整幅定的
	var rig := Rig.new()
	root.add_child(rig)
	for s in shots:
		var sc: Dictionary = w.scenes.get(str(s.scene), {})
		if sc.is_empty():
			push_error("没有这张图：" + str(s.scene))
			continue
		var floors: Array = sc.floors
		var y := float(floors[int(s.get("floor", floors.size() - 1))])
		var me: Node2D = w.me()
		var other: Node2D = w.actors.mei
		me.position = Vector2(float(s.x), y)
		me.walk_target = me.position
		other.visible = s.get("gap", 120) != null
		if other.visible:
			other.position = Vector2(float(s.x) + float(s.gap), y)
			other.net_target = other.position
			other.walk_target = other.position
		w._enter_scene(sc)
		w.set_stage(str(s.get("stage", "childhood")))
		w.set_season(str(s.get("season", "spring")), int(s.get("turn", 0)))
		main._preview_minute = float(s.get("minute", 600))
		var a_me := str(s.get("me", ""))
		var a_ot := str(s.get("other", ""))
		for pair in [[me, a_me], [other, a_ot]]:
			var a: Node2D = pair[0]
			var act: String = pair[1]
			a.doing = act
			a.action_label = "" if act == "" else str(w.actions.get(act, {}).get("label", act))
			a.together = act != "" and a_me == a_ot
		w._pair_faces(a_me != "" and a_me == a_ot)
		var st: Node = w.stage3d
		var hud: bool = s.get("hud", false)
		_hide_ui(w, hud)
		if hud:
			main.names = {"qing": "小满", "mei": "阿蘅"}
			for r in ["qing", "mei"]:
				w.actors[r].display_name = main.names[r]
			main.hud.time_label = str(s.get("label", ""))
			main.hud.stage = str(s.get("stage", "childhood"))
		if st != null:
			st.layer = -1 if hud else 100  # 3D 那层盖住所有 2D（名字牌、气泡、互动点）
			if st.vp != null:
				st.vp.msaa_3d = Viewport.MSAA_8X
			st._faces = Posed.new(s.get("face", {}))
		rig.stage = st
		rig.shot = s
		# 游戏里原样拍的那张：2D 镜头推近一点（3D 跟着 2D 镜头走）
		var zoom0: Vector2 = w.camera.zoom
		var zoomed: bool = hud and s.has("zoom")
		if zoomed:
			_zoom_on(w, zoom0 * float(s.zoom), me.position + (s.get("look", Vector2.ZERO) as Vector2))
		w.camera.reset_smoothing()
		await _frames(6)
		main._preview_minute = float(s.get("minute", 600))
		# 动作循环走到一半（钓竿甩出去、碗端起来），风吹的东西也动起来
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < (2500 if small else 4000):
			main._preview_minute = float(s.get("minute", 600))  # 预览的钟一直在走：按住
			for a in [me, other]:
				a._emote = ""  # 进图时的招呼、惊叹号：照片里不要
			if zoomed:
				_zoom_on(w, zoom0 * float(s.zoom), me.position + (s.get("look", Vector2.ZERO) as Vector2))
			await process_frame
		# 软件渲染一秒画不满一帧：人的动作、头发另外走够两秒半，不然定格在半道上（头发还飞在脑后）
		if st != null and st.active():
			for i in 50:
				st._sync_actors(0.05)
				for f: Node3D in st.figures.values():
					f.mood = float(s.get("mood", 0.6))   # 章首、宣传图里的脸：平时带点笑，要走的那天不笑
					f.felt = f.mood
					f.animate(0.05)
			await process_frame
		var extra := {}
		if st != null and st.active() and not hud:
			extra = rig.marks(Vector2(root.size))
			extra["weather"] = str(st.weather)
			extra["night"] = snappedf(float(st.night), 0.01)
		await _snap(str(s.name), extra)
		w.camera.zoom = zoom0
		w.camera.offset = Vector2.ZERO
	rig._rain_snow("", Vector3.ZERO)
	rig.queue_free()


## 2D 镜头推近、画面中心对准 at（世界坐标）；游戏里换图时会把缩放改回去，所以每帧都按一下
func _zoom_on(w: Node, z: Vector2, at: Vector2) -> void:
	var cam: Camera2D = w.camera
	cam.zoom = z
	cam.offset = Vector2.ZERO
	cam.offset = at - cam.get_screen_center_position()
	cam.reset_smoothing()


func _hide_ui(w: Node, keep: bool) -> void:
	main.hud.visible = keep
	for n in ["toast", "action_btn", "slot_btn", "goal_panel", "banner", "guide", "juice", "stat_strip", "fill_btn", "menu_box"]:
		var c = main.get(n)
		if c is CanvasItem or c is CanvasLayer:
			c.visible = keep and n in ["action_btn", "slot_btn"]
	for n in root.find_children("*", "CanvasLayer", true, false):
		if n != w.stage3d and (n as CanvasLayer).layer >= 1:
			n.visible = keep
	if keep:
		main.hud.tag = ""
		for r in ["qing", "mei"]:
			w.actors[r].display_name = main.names[r]


## 两个人的脸钉住：点了什么脸就一直是什么脸（换掉 stage3d 那份随机演的）
class Posed extends Regard:
	var face := {}

	func _init(face_: Dictionary) -> void:
		super(1)
		face = face_

	func tick(_delta: float, q: Node3D, m: Node3D, _near: bool, _busy := false) -> void:
		for f: Node3D in [q, m]:
			var o := m if f == q else q
			f.regard = {"mix": Faces.blend([[str(face.get(f.role, "soft")), 1.0]], f.stage, f.role), "w": 1.0,
				"dir": 1 if o.position.x > f.position.x else -1, "body": 0.6, "eyes": 0.6, "turn": 0.2, "pair": true}
