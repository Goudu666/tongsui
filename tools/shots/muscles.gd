extends SceneTree
## 新底模的表情近景：一格一种表情，看肌肉联动对不对（client/scripts/world3d/muscles3d.gd）。
##   xvfb-run -a godot --path client --rendering-driver opengl3 -s res://../tools/shots/muscles.gd -- --out=/tmp/f.png --who=mei_young [--dir=模型目录] [--yaw=20] [--only=笑,难过]
## 录成连续帧：--film=24（一秒几帧）--hold=1.4（一种表情停几秒），--out 给目录；头会跟着转一点，头发也在动。
## --part=0/4：四个进程分着拍，动作照样一帧帧算，只画轮到自己的；已经有的不重画，断了接着拍。
## --book：拍表情册（faces3d.gd）里的脸，--only 写它们的代号或中文名。
## --raw="mouthHe=1;mouthHe=0.5,mouthSmileLeft=0.6"：不算表情，直接把形态键推到这些数，看每个键长什么样、掺在一起是什么。
## 表情写成姿势里那几个数（smile、open、brow_up……），再加 look（看哪）、lid（眼皮合几分）。

const Figure := preload("res://scripts/world3d/figure3d.gd")
const Mannequin := preload("mannequin.gd")
const Faces := preload("res://scripts/world3d/faces3d.gd")
const FACES := [
	["松着", {}], ["浅笑", {"smile": 0.35}], ["真笑", {"smile": 0.8, "squint": 0.1}], ["大笑", {"smile": 1.0, "open": 0.75, "brow_up": 0.3}],
	["难过", {"smile": -0.8, "brow_up": 0.6, "look": Vector2(0.1, -0.5)}], ["要哭", {"smile": -1.0, "brow_up": 0.9, "brow_knit": 0.5, "open": 0.2}], ["惊讶", {"wide": 0.8, "brow_up": 1.0, "open": 0.5}], ["生气", {"brow_knit": 1.0, "wide": 0.25, "squint": 0.3, "smile": -0.25}],
	["往下看", {"look": Vector2(0.0, -1.0)}], ["往上看", {"look": Vector2(0.0, 1.0)}], ["斜着看", {"look": Vector2(0.9, 0.0), "smile": 0.2}], ["眨到一半", {"lid": 0.5}],
	["闭眼笑", {"happy": 1.0, "smile": 0.9}], ["说「喔」", {"round": 0.9, "open": 0.4}], ["说「啊」", {"open": 0.7}], ["眯着", {"squint": 1.0, "brow_knit": 0.4}],
	["坏笑", {"smile": 0.25, "smirk": 0.8, "squint": 0.2}], ["赌气", {"smile": -0.5, "brow_knit": 0.95, "puff": 0.8, "look": Vector2(-0.6, 0.08)}], ["不好意思", {"smile": 0.6, "brow_up": 0.7, "flush": 1.0, "look": Vector2(-0.45, 0.2)}], ["笑得弯腰", {"smile": 1.0, "open": 0.8, "happy": 1.0, "brow_up": 0.6}],
]
var opt := {"out": "/tmp/f.png", "who": "mei_young", "dir": "", "yaw": "18", "only": "", "size": "420", "cols": "4", "film": "0", "hold": "1.4", "part": "0/1"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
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
	root.size = Vector2i(64, 64)     # 主窗口不看，别费工夫画它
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
	if who[0] == "folk":
		var girl: bool = who[1] in ["woman", "girl", "granny", "aunt"]      # 街坊：--who=folk_uncle，一个人一个样子
		f.build("folk", {"boy": "childhood", "girl": "childhood", "granny": "old", "grandpa": "old"}.get(who[1], "middle"), {"model": str(opt.who), "girl": girl})
	else:
		f.build(who[0], who[1])
	await process_frame   # 进了树引擎会把 _process 打开，等它打开了再关
	f.set_process(false)
	Mannequin.dress(f)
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
	var all: Array = FACES
	if opt.has("book"):
		all = Faces.BOOK.keys().map(func(id: String) -> Array:
			var p := Faces.of(id, f.stage, f.role)
			p.look = Faces.BOOK[id].get("look", Vector2.ZERO)
			p.lid = float(p.get("blink", 0.0))
			p.tilt = Faces.BOOK[id].get("head", Vector3.ZERO)
			return [id, p])
	if opt.has("raw"):
		opt.only = ""
		all = Array(str(opt.raw).split(";")).map(func(q: String) -> Array: return [q, {}])
	var pick: Array = all.filter(func(q: Array) -> bool: return opt.only == "" or q[0] in str(opt.only).split(","))
	if int(opt.film) > 0:
		await _film(f, vp, pick)
		quit()
		return
	var cols := mini(int(opt.cols), pick.size())
	var sheet := Image.create(vp.size.x * cols, vp.size.y * int(ceil(pick.size() / float(cols))), false, Image.FORMAT_RGB8)
	var rest: Basis = (f.j.head as Node3D).basis
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for i in pick.size():
		var p: Dictionary = pick[i][1]
		for n in 90:
			f.muscles.step(1.0 / 30.0, p, p.get("look", Vector2.ZERO), float(p.get("lid", 0.0)))
		for n: String in ["eye_l", "eye_r"]:
			(f.j[n] as Node3D).rotation = f.muscles.eye_turn(1.0 if n == "eye_l" else -1.0)
		var tilt: Vector3 = p.get("tilt", Vector3.ZERO)
		(f.j.head as Node3D).basis = rest * Basis.from_euler(tilt)
		if f.skin_mat != null:
			f.skin_mat.set_shader_parameter("flush", float(p.get("flush", 0.0)))
			f.skin_mat.set_shader_parameter("pale", float(p.get("pale", 0.0)))
			f.skin_mat.set_shader_parameter("tear", float(p.get("tear", 0.0)))
			f.skin_mat.set_shader_parameter("drip", Vector2(0.62, 0.30) if float(p.get("tear", 0.0)) > 0.62 else Vector2.ZERO)
			if f.eye_mat != null:
				f.eye_mat.set_shader_parameter("tear", float(p.get("tear", 0.0)))
		if opt.has("raw"):
			for q: Array in f.muscles.shapes:
				for n: String in q[1]:
					(q[0] as MeshInstance3D).set_blend_shape_value(q[1][n], float(f.muscles.out.get(n, 0.0)))
			for kv: String in str(pick[i][0]).split(","):
				for q: Array in f.muscles.shapes:
					if q[1].has(kv.get_slice("=", 0)):
						(q[0] as MeshInstance3D).set_blend_shape_value(q[1][kv.get_slice("=", 0)], float(kv.get_slice("=", 1)))
			f.muscles._sent.clear()
		f._pose_bones()
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE     # 一种脸只画一格，软件渲染才等得起
		await process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, vp.size), Vector2i(i % cols, i / cols) * vp.size)
	sheet.save_png(str(opt.out))
	quit()


func _film(f: Node3D, vp: SubViewport, pick: Array) -> void:
	DirAccess.make_dir_recursive_absolute(str(opt.out))
	var fps := int(opt.film)
	var hold := float(opt.hold)
	var head: Node3D = f.j.head
	var rest := head.basis
	var turn := Vector3.ZERO
	var look := Vector2.ZERO
	var blink_t := 1.1
	var seen := 0
	var part: PackedStringArray = str(opt.part).split("/")
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for i in int(pick.size() * hold * fps):
		var t := float(i) / fps
		var k := mini(int(t / hold), pick.size() - 1)
		var p: Dictionary = pick[k][1]
		# 眼睛先到，头慢半拍跟过去；换表情时常带一次眨眼
		var to: Vector2 = p.get("look", Vector2(0.10 * sin(t * 1.3), 0.0))
		look = look.lerp(to, 1.0 - exp(-20.0 / fps))
		var want := Vector3(-0.10 * to.y + 0.10 * maxf(0.0, -float(p.get("smile", 0.0))) - 0.05 * float(p.get("open", 0.0)), 0.16 * to.x + 0.07 * sin(t * 0.9), 0.05 * sin(t * 0.7) + 0.05 * float(p.get("smile", 0.0)))
		turn = turn.lerp(want, 1.0 - exp(-5.0 / fps))
		if k != seen:
			seen = k
			blink_t = minf(blink_t, 0.02)
		blink_t -= 1.0 / fps
		var lid := 0.0
		if blink_t <= 0.0:
			lid = maxf(0.0, f.muscles.blink_curve(-blink_t))
			if f.muscles.blink_curve(-blink_t) < 0.0:
				blink_t = 1.9
		head.basis = rest * Basis.from_euler(turn)
		f.muscles.step(1.0 / fps, p, look, maxf(lid, float(p.get("lid", 0.0))), sin(t * 1.7))
		for n: String in ["eye_l", "eye_r"]:
			(f.j[n] as Node3D).rotation = f.muscles.eye_turn(1.0 if n == "eye_l" else -1.0)
		f._pose_bones()
		if f.hair != null:
			f._t = t
			f._swing_hair(1.0 / fps)
		if i % int(part[1]) != int(part[0]) or FileAccess.file_exists("%s/%04d.jpg" % [opt.out, i]):
			continue
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_jpg("%s/%04d.jpg" % [opt.out, i], 0.93)
