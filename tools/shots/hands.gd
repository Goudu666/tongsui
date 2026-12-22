extends SceneTree
## 手的近景：每种握法一格，上排看手心、下排看虎口。顺带报拇指、食指指尖隔多远、离 HAND_AT 那个捏点多远。
##   xvfb-run -a godot --path client --rendering-driver opengl3 -s res://../tools/shots/hands.gd -- --out=/tmp/h.png --who=qing_young [--dir=模型目录]

const Figure := preload("res://scripts/world3d/figure3d.gd")
const Motion := preload("res://scripts/world3d/motion3d.gd")
const Mannequin := preload("mannequin.gd")
const PX := 300
var opt := {"out": "/tmp/h.png", "who": "qing_young", "dir": "", "only": ""}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_run()


## 指尖：跟着这根骨头走的顶点里离骨头根最远的那个（骨头自己的坐标）
func _tip(f: Node3D, bone: String) -> Vector3:
	var mi: MeshInstance3D = f._skel.get_node("skin")
	var arr := (mi.mesh as ArrayMesh).surface_get_arrays(0)
	var n := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var per: int = (arr[Mesh.ARRAY_BONES] as PackedInt32Array).size() / n
	var bind := -1
	for i in mi.skin.get_bind_count():
		var name := str(mi.skin.get_bind_name(i))
		if bone == (name if name != "" else f._skel.get_bone_name(mi.skin.get_bind_bone(i))):
			bind = i
	var best := Vector3.ZERO
	for v in n:
		for k in per:
			if arr[Mesh.ARRAY_BONES][v * per + k] == bind and arr[Mesh.ARRAY_WEIGHTS][v * per + k] > 0.6:
				var at: Vector3 = mi.skin.get_bind_pose(bind) * (arr[Mesh.ARRAY_VERTEX][v] as Vector3)
				if at.length() > best.length():
					best = at
	return best


func _run() -> void:
	if opt.dir != "":
		Figure.dir_path = str(opt.dir).path_join("")
	var vp := SubViewport.new()
	vp.size = Vector2i(PX, PX)
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#cfc6b4")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.48, 0.58)
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.2
	vp.add_child(sun)
	var f := Figure.new()
	vp.add_child(f)
	var who: PackedStringArray = str(opt.who).split("_")
	f.build(who[0], who[1])
	await process_frame
	f.set_process(false)
	var tips := {}
	if f._skel.get_node_or_null("skin") != null:
		for b: String in ["thumb2_r", "index2_r"]:
			tips[b] = _tip(f, b)
	Mannequin.dress(f)
	var coat: Node3D = f._skel.get_node_or_null("cloth") if f._skel != null else null
	if coat != null:
		coat.visible = false     # 衣摆挡着手；布盖住的皮肤本来就去掉了，只剩手和头
	for n: String in ["chest", "hips", "th_l", "th_r"]:      # 身子挡镜头
		for c in (f.j[n] as Node3D).get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).visible = false
	var dots: Array = []
	for tone: Color in [Color.RED, Color.BLUE, Color.GREEN]:  # 拇指尖、食指尖、HAND_AT 的捏点
		var ball := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.004
		sm.height = 0.008
		ball.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.no_depth_test = true
		mat.albedo_color = tone
		ball.material_override = mat
		ball.visible = opt.has("dots")
		vp.add_child(ball)
		dots.append(ball)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.fov = 20.0
	var kinds: Array = Motion.GRIPS.keys().filter(func(k: String) -> bool: return opt.only == "" or k in str(opt.only).split(","))
	var sheet := Image.create(PX * kinds.size(), PX * 2, false, Image.FORMAT_RGB8)
	for i in kinds.size():
		# 胳膊垂直放下，只留手型
		for b in f._bones:
			(b as Node3D).rotation = Vector3.ZERO
		var p := {"grip_l": kinds[i], "grip_r": kinds[i]}
		f._grips(p)
		f._pose.merge(p, true)
		f._fingers()
		f._pose_bones()
		var hand: Transform3D = f._rel(f.j.hand_r)
		var at: Vector3 = hand * Vector3(0.0, -0.10, 0.0)
		if not tips.is_empty():
			var a: Vector3 = f._skel.get_bone_global_pose(f._skel.find_bone("thumb2_r")) * (tips.thumb2_r as Vector3)
			var b: Vector3 = f._skel.get_bone_global_pose(f._skel.find_bone("index2_r")) * (tips.index2_r as Vector3)
			var want: Vector3 = hand * (f.hand_at("pinch") * float(f._spec.hand))
			var local: Vector3 = hand.affine_inverse() * ((a + b) * 0.5) / float(f._spec.hand)
			dots[0].position = a
			dots[1].position = b
			dots[2].position = want
			print("%-6s 拇指食指隔 %3.0f mm，中点 %s（手掌长），离捏点 %3.0f mm" % [kinds[i], a.distance_to(b) * 1000.0, local.snappedf(0.01), want.distance_to((a + b) * 0.5) * 1000.0])
		for row in 2:
			var from := Vector3(0.62, 0.0, 0.16) if row == 0 else Vector3(0.18, 0.05, 0.62)
			cam.look_at_from_position(at + from, at)
			sun.global_transform = cam.global_transform.rotated_local(Vector3.UP, 0.6).rotated_local(Vector3.RIGHT, -0.5)
			for n in 2:
				await process_frame
			await RenderingServer.frame_post_draw
			var im := vp.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(0, 0, PX, PX), Vector2i(i * PX, row * PX))
	sheet.save_png(str(opt.out))
	quit()
