extends RefCounted
## 按快门：拿拍照的镜头（photo_rig3d.gd）洗一张大的，和屏幕多大、画质档位多低都没关系。
## 要几帧工夫，画面那会儿会变形，叫的人自己拿东西盖一下（取景框拿快门帘盖，photo_finder.gd）。
## 别处要自动拍一张两个人的（收工挑照片）：await Lab.pair(world)，拍完镜头、姿势原样还回去。

const Rig := preload("res://scripts/world3d/photo_rig3d.gd")
const BIG := Vector2i(3840, 2160)
const PHONE := Vector2i(2560, 1440)
const TAPS := 96


static func size_for() -> Vector2i:
	var most := RenderingServer.get_rendering_device() == null and OS.has_feature("web")
	return PHONE if most or OS.has_feature("mobile") or "--phone" in OS.get_cmdline_user_args() else BIG


## stage 得已经由 rig 接管镜头
static func expose(stage: CanvasLayer, rig: Node, size := Vector2i.ZERO) -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	if size == Vector2i.ZERO:
		size = size_for()
	var tree := stage.get_tree()
	var tall: float = rig.tall
	rig.tall = 1.0
	stage.vp.size = size
	stage.vp.mesh_lod_threshold = 1.0
	stage.soft_vp.size = size / 4
	rig.fit(TAPS)
	var paper := SubViewport.new()
	paper.disable_3d = true
	paper.size = size
	paper.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var pic := TextureRect.new()
	pic.texture = stage.out.texture
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.size = size
	pic.material = stage.post.duplicate()
	paper.add_child(pic)
	stage.add_child(paper)
	for i in 3:   # 3D、景深、合成一层压一层，各要一帧才拿得到前头那层的新画面
		await tree.process_frame
	await RenderingServer.frame_post_draw
	var img: Image = null
	if is_instance_valid(paper):
		img = paper.get_texture().get_image()
		paper.queue_free()
	if is_instance_valid(stage):
		stage.vp.mesh_lod_threshold = stage.lod_px()
		stage._resize()
		if is_instance_valid(rig):
			rig.tall = tall
			rig.fit()
	if img != null and not img.is_empty():
		img.convert(Image.FORMAT_RGB8)
	return img


## 替两个人自动拍一张：自己找角度，光圈开大。人不在一块儿就只拍自己
static func pair(world: Node, size := Vector2i(1600, 900)) -> Image:
	var stage: CanvasLayer = world.stage3d
	if stage == null or not stage.active() or stage.lens != null:
		return null
	var rig := Rig.new(stage)
	stage.add_child(rig)
	rig.greet(who(world))
	stage.lens = rig
	var img := await expose(stage, rig, size)
	if is_instance_valid(rig):
		rig.close()
	return img


## 自己在前，对门在后；不在这张图上、不在这一层的不算
static func who(world: Node) -> Array:
	var stage: CanvasLayer = world.stage3d
	var me: Node2D = world.me()
	var out: Array = []
	for r: String in [world.my_role, "mei" if world.my_role == "qing" else "qing"]:
		var a: Node2D = world.actors.get(r)
		var f: Node3D = stage.figures.get(r)
		if a != null and f != null and a.visible and absf(a.position.y - me.position.y) < 60.0:
			out.append(f)
	return out


## 三种站法各转多少（弧度）：看镜头、侧过去朝着对方、背对着
static func facing(k: int, yaw: float, left: bool) -> float:
	return deg_to_rad([yaw, yaw + (70.0 if left else -70.0), yaw + 180.0][clampi(k, 0, 2)])


## 站在画面左边的是谁
static func left_of(w: Array) -> String:
	if w.size() < 2:
		return "qing"
	return w[0].role if w[0].position.x < w[1].position.x else w[1].role


## 照对门发来的底片洗一张：钟点、天气、镜头都照它的，姿势由叫的人给（photo_call.pose_of）；洗完原样还回去。要几帧，叫的人自己拿东西盖一下
static func develop(world: Node, film: Dictionary, p: Dictionary, size := Vector2i.ZERO) -> Image:
	var stage: CanvasLayer = world.stage3d
	if stage == null or not stage.active() or stage.lens != null:
		return null
	var was: Dictionary = stage.pose
	var hush: bool = stage.hush
	var rig := Rig.new(stage)
	stage.add_child(rig)
	stage.borrow_air({"minute": float(film.m), "night": stage.night_at(float(film.m)), "weather": str(film.w)})
	rig.load_frame(film.fr)
	# 姿势没变就接着站，不从头演一遍
	p.n = was.get("n", 0) if was.get("name", "") == p.name else int(was.get("n", 0)) + 1
	var left := left_of(who(world))
	p.turn = {"qing": facing(int(film.turn[0]), rig.yaw, left == "qing"), "mei": facing(int(film.turn[1]), rig.yaw, left == "mei")}
	stage.pose = p
	stage.hush = int(film.h) == 1
	for i in 40:   # 人走过去站好、演到那一刻
		stage._sync_actors(0.1)
		for f: Node3D in who(world):
			f.animate(0.1)
	rig.subjects = who(world).filter(func(f: Node3D) -> bool: return film.on.is_empty() or f.role in film.on)
	stage.lens = rig
	var img := await expose(stage, rig, size)
	if is_instance_valid(rig):
		rig.close()
	if is_instance_valid(stage):
		stage.borrow_air({})
		stage.pose = was
		stage.hush = hush
	return img
