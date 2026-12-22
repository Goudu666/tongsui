extends SceneTree
## 新底模的表情近景：一格一种表情，看肌肉联动对不对（client/scripts/world3d/muscles3d.gd）。
##   xvfb-run -a godot --path client --rendering-driver opengl3 -s res://../tools/shots/muscles.gd -- --out=/tmp/f.png --who=mei_young [--dir=模型目录] [--yaw=20] [--only=笑,难过]
## 表情写成姿势里那几个数（smile、open、brow_up……），再加 look（看哪）、lid（眼皮合几分）。

const Figure := preload("res://scripts/world3d/figure3d.gd")
const FACES := [
	["松着", {}], ["浅笑", {"smile": 0.35}], ["真笑", {"smile": 0.8, "squint": 0.1}], ["大笑", {"smile": 1.0, "open": 0.75, "brow_up": 0.3}],
	["难过", {"smile": -0.8, "brow_up": 0.6, "look": Vector2(0.1, -0.5)}], ["要哭", {"smile": -1.0, "brow_up": 0.9, "brow_knit": 0.5, "open": 0.2}], ["惊讶", {"wide": 0.8, "brow_up": 1.0, "open": 0.5}], ["生气", {"brow_knit": 1.0, "wide": 0.25, "squint": 0.3, "smile": -0.25}],
	["往下看", {"look": Vector2(0.0, -1.0)}], ["往上看", {"look": Vector2(0.0, 1.0)}], ["斜着看", {"look": Vector2(0.9, 0.0), "smile": 0.2}], ["眨到一半", {"lid": 0.5}],
	["闭眼笑", {"happy": 1.0, "smile": 0.9}], ["说「喔」", {"round": 0.9, "open": 0.4}], ["说「啊」", {"open": 0.7}], ["眯着", {"squint": 1.0, "brow_knit": 0.4}],
]
var opt := {"out": "/tmp/f.png", "who": "mei_young", "dir": "", "yaw": "18", "only": "", "size": "420", "cols": "4"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_run()


func _run() -> void:
	if opt.dir != "":
		Figure.dir_path = str(opt.dir).path_join("")
	var px := int(opt.size)
	var vp := SubViewport.new()
	vp.size = Vector2i(px, int(px * 1.15))
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var shade := Color(0.50, 0.48, 0.58)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#b9b6ae")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = shade
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-36, -40, 0)
	sun.light_color = Color(1.0 - shade.r, 0.97 - shade.g, 0.92 - shade.b)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 6.0
	sun.shadow_bias = 0.03          # 和场景里的太阳一样（stage3d.gd）
	sun.shadow_normal_bias = 1.2
	vp.add_child(sun)
	var f := Figure.new()
	vp.add_child(f)
	var who: PackedStringArray = str(opt.who).split("_")
	f.build(who[0], who[1])
	await process_frame   # 进了树引擎会把 _process 打开，等它打开了再关
	f.set_process(false)
	var bare: MeshInstance3D = f._skel.get_node_or_null("skin")
	if bare != null and f._skel.get_node_or_null("cloth") == null:
		var grey := StandardMaterial3D.new()
		grey.albedo_color = Color("#8b8f98")
		bare.material_override = grey
	# 身子摆正不动，只看脸
	for b in f._bones:
		(b as Node3D).rotation = Vector3.ZERO
	for n: String in f._twist:
		if f.j.has(n):
			(f.j[n] as Node3D).basis = (f._twist.get((f.j[n] as Node3D).get_parent().name, Basis.IDENTITY) as Basis).inverse() * (f._twist[n] as Basis)
	(f.j.root as Node3D).rotation.y = deg_to_rad(float(opt.yaw))
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.fov = 14.0
	var y: float = f._rel(f.j.head).origin.y + 0.055
	cam.look_at_from_position(Vector3(0, y, 0.29 * 0.5 / tan(deg_to_rad(7.0))), Vector3(0, y, 0))
	var pick: Array = FACES.filter(func(q: Array) -> bool: return opt.only == "" or q[0] in str(opt.only).split(","))
	var cols := mini(int(opt.cols), pick.size())
	var sheet := Image.create(vp.size.x * cols, vp.size.y * int(ceil(pick.size() / float(cols))), false, Image.FORMAT_RGB8)
	for i in pick.size():
		var p: Dictionary = pick[i][1]
		for n in 90:
			f.muscles.step(1.0 / 30.0, p, p.get("look", Vector2.ZERO), float(p.get("lid", 0.0)))
		for n: String in ["eye_l", "eye_r"]:
			(f.j[n] as Node3D).rotation = Vector3(-f.muscles.eyes.y, f.muscles.eyes.x, 0.0)
		f._pose_bones()
		for n in 2:
			await process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, vp.size), Vector2i(i % cols, i / cols) * vp.size)
	sheet.save_png(str(opt.out))
	quit()
