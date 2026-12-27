extends Node
## 画出来的画，真看得见：拿画那一刻游戏里的样子（在哪儿、什么季节、几点、TA 在不在跟前），过三遍画出来。
##   paint_flow    每个点上笔该顺着哪边走
##   paint_stroke  细碎的收成一笔一笔
##   paint_finish  落到纸上：蜡笔、铅笔、水彩、油画、插图、墙上的漆
## 照的相也走这儿（tag 是 photo、bw、studio）：同样是那一刻的地方、季节、钟点，不下笔，过一遍 photo_finish，
## 从屏幕那台相机的画面里再取一块景。头一卷里歪的、糊的、漏光的、手指头挡着的都有。
## 画得好不好看作品的分数（q）：头一回拿笔歪歪扭扭、颜色淌出去，画了一辈子的收得住、敢留白。
##
## 画完存在这台设备上（user://paint/<人生线>_<第几世>/<作品>.jpg），往后墙上、箱子里翻出来还是那一张。
## 别的设备上没有这张，或者跑不动 3D，就拿现成的底子（art/keyart）照那天的岁数画一张，不会空着。
##
##   PaintArt.show_on(卡, 作品)          在卡上摆一张画，画好了自己显出来
##   await PaintArt.of(main, 作品)       拿这张画的贴图；没有就现画
## 作品是 LifeState.works 里的一条：{ id, p, m, by, with, age, turn, title, q, tag, at }

const P := preload("res://scripts/ui/palette.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const DayAlbum := preload("res://scripts/ui/day_album.gd")
const FLOW := preload("res://shaders/paint_flow.gdshader")
const STROKE := preload("res://shaders/paint_stroke.gdshader")
const FINISH := preload("res://shaders/paint_finish.gdshader")

const PHOTO := preload("res://shaders/photo_finish.gdshader")

const InkArt := preload("res://scripts/ui/ink_art.gd")

const ROOT := "user://paint"
const LIVES := 6                    ## 一台设备留几世的画
const WIDE := Vector2i(960, 640)
const OTHERS := 1 << 15             ## 取景那一帧，除了自己，台上的东西多挂的一层
const TALL := Vector2i(640, 800)

## 作品的 tag → 落在什么纸上。没写的按水彩
const MEDIUM := {"crayon": 0, "pencil": 1, "water": 2, "oil": 3, "show": 3, "illustration": 4, "mural": 5, "class": 1, "portrait": 1, "photo": 6, "bw": 7, "studio": 8}
const FILM := 6                     ## 从这儿起是照片
## 相片里有人坐着的那几样（写法同 SITTER）。side 是没看镜头：偷着照的；wound 是补过的（photo_finish 的 wound）
const POSED := {
	"tafirst": "ta", "tasecret": "ta", "tayears": "ta", "portrait": "?", "hands": "worker", "family": "aunt", "window": "woman",
	"half": "woman", "mended": "?", "heir": "me",
}
const SIDE := {"tasecret": 62.0, "heir": -30.0, "hands": 34.0, "portrait": 8.0, "tafirst": 6.0, "tayears": 12.0}
## 隔几年回同一个地方照的那几张：取一样的景，摆在一块儿看得出变了什么
const SAME_SPOT := ["place", "placeone", "placefive", "placeten", "placethirty"]
const WOUND := {"mended": 1, "half": 2}
## 画的是人的那几样：ta 是对门，me 是自己，别的是街坊的模子（stage3d.gd 的 FOLK_LOOK）
const SITTER := {
	"first": "ta", "ta": "ta", "ta_mid": "ta", "ta_old": "ta", "pupil": "me", "postman": "grandpa", "ma": "aunt",
	"neighbor": "?", "opening": "man", "couple": "woman", "stallday": "?",
	"fidget": "boy", "nosmile": "?", "kidsday": "girl", "rainstall": "man", "sendhome": "worker",
}
## 画像用什么画：年纪小、手生用铅笔，后来上颜色，末了是油画
const SITTER_MEDIUM := {"first": 0, "pupil": 0, "ta_mid": 2, "ta_old": 3, "couple": 2, "fidget": 0, "kidsday": 2}

static var _tex: Dictionary = {}    ## 路径 → 贴图
static var _busy: Dictionary = {}   ## 正在画的


static func medium_of(work: Dictionary) -> int:
	var at: int = MEDIUM.get(str(work.get("tag", "")), 2)
	return at if at >= FILM else int(SITTER_MEDIUM.get(str(work.get("m", "")), at))


static func is_photo(work: Dictionary) -> bool:
	return medium_of(work) >= FILM


## 写的字不走画画那几遍，归 ink_art.gd
static func is_ink(work: Dictionary) -> bool:
	return str(work.get("p", "")) == "ink"


## 手有多熟，0~1
static func skill_of(work: Dictionary) -> float:
	return clampf((float(work.get("q", 50)) - 30.0) / 58.0, 0.0, 1.0)


static func stage_at(age: int) -> String:
	return "childhood" if age < 12 else ("teen" if age < 18 else ("young" if age < 30 else ("middle" if age < 60 else "old")))


static func sitter_of(work: Dictionary) -> String:
	var who := str((POSED if is_photo(work) else SITTER).get(str(work.get("m", "")), ""))
	if who == "?":
		var all := ["man", "worker", "uncle", "woman", "aunt", "granny", "grandpa", "boy", "girl"]
		who = all[hash(int(work.get("id", 0))) % all.size()]
	return who


static func size_of(work: Dictionary) -> Vector2i:
	if is_ink(work):
		return InkArt.size_of(work)
	return TALL if sitter_of(work) != "" else WIDE


static func path_of(main: Node, work: Dictionary) -> String:
	var line: String = DayAlbum.line
	if line == "" or main == null or int(work.get("id", 0)) <= 0:
		return ""
	return "%s/%s_%d/%d.jpg" % [ROOT, line.validate_filename(), int(work.get("life", main.life.get("life", 1))), int(work.get("id", 0))]


## 这张画的贴图：画过就拿存着的，没画过现画。没有显卡的环境（单测）给 null
static func of(main: Node, work: Dictionary) -> Texture2D:
	var path := path_of(main, work)
	if path != "" and _tex.has(path):
		return _tex[path]
	var img: Image = null
	if path != "" and FileAccess.file_exists(path):
		img = Image.load_from_file(path)
	else:
		while path != "" and _busy.has(path):
			await main.get_tree().process_frame
			if _tex.has(path):
				return _tex[path]
		_busy[path] = true
		img = await make(main, work)
		_busy.erase(path)
		if img != null and path != "":
			_keep(path, img)
	if img == null:
		return null
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	if path != "":
		_tex[path] = tex
	return tex


static func _keep(path: String, img: Image) -> void:
	var dir := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		_make_room()
		DirAccess.make_dir_recursive_absolute(dir)
	img.save_jpg(path, 0.88)


static func _make_room() -> void:
	if not DirAccess.dir_exists_absolute(ROOT):
		return
	var lives: Array = []
	for d in DirAccess.get_directories_at(ROOT):
		var newest := 0
		for f in DirAccess.get_files_at("%s/%s" % [ROOT, d]):
			newest = maxi(newest, FileAccess.get_modified_time("%s/%s/%s" % [ROOT, d, f]))
		lives.append([newest, d])
	lives.sort()
	while lives.size() >= LIVES:
		var old := "%s/%s" % [ROOT, lives.pop_front()[1]]
		for f in DirAccess.get_files_at(old):
			DirAccess.remove_absolute(old + "/" + f)
		DirAccess.remove_absolute(old)


# ---------------------------------------------------------------- 画

static func make(main: Node, work: Dictionary) -> Image:
	if main == null or DisplayServer.get_name() == "headless":
		return null
	if is_ink(work):
		return await InkArt.make(main, main.content, work, skill_of(work), InkArt.names(main))
	var src: Image = await _sit(main, work) if sitter_of(work) != "" else null
	if src == null:
		src = await look(main, work)
	return await brush(main, src, work)


## 眼前这一片。人还在画画的那张图上，就从同一个地方再看一眼街景，单单不画自己（自己在画画）；不在了就用现成的底子
static func look(main: Node, work: Dictionary) -> Image:
	var stage: Node = main.world.stage3d if main.get("world") != null else null
	var at := str(work.get("at", "")).split("|")
	var here: bool = stage != null and stage.active() and not main.world.actors.is_empty() and at[0] == str(main.world.scene.get("id", ""))
	# 上辈子的（life）、隔了几年才头一回要看的（TA 画的、换了设备的）：眼前已经不是那年的街，也用底子
	here = here and not work.has("life") and absi(int(main.world.age) - int(work.get("age", main.world.age))) < 2
	if not here:
		return _stock(work)
	# 屏幕上的那台相机不动。除了自己，台上的东西临时多挂一层，这台只看多出来的那层，就缺自己一个；影子照样落在地上
	var me: Node = stage.figures.get(str(main.world.my_role)) if stage.get("figures") != null else null
	var lent: Array = []
	for v: VisualInstance3D in stage.root3d.find_children("*", "VisualInstance3D", true, false):
		if v == stage._back:   # 人背后那层虚的是照整屏糊的，会把自己的影子印进画里
			continue
		if me == null or not me.is_ancestor_of(v):
			v.layers |= OTHERS
			lent.append(v)
	var eye := SubViewport.new()
	eye.size = WIDE
	eye.world_3d = stage.vp.find_world_3d()
	eye.msaa_3d = stage.vp.msaa_3d
	eye.positional_shadow_atlas_size = stage.vp.positional_shadow_atlas_size
	var cam: Camera3D = stage.cam.duplicate(0)
	cam.cull_mask = OTHERS
	eye.add_child(cam)
	main.add_child(eye)
	cam.global_transform = stage.cam.global_transform
	if is_photo(work):
		_frame(cam, work)
	cam.current = true
	eye.render_target_update_mode = SubViewport.UPDATE_ONCE
	var vp := _canvas(main, WIDE)
	var view := TextureRect.new()
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.texture = eye.get_texture()
	view.size = WIDE
	# 调色照屏幕上的来；柔光、移轴那几样是照整屏算的，对不上，关掉
	view.material = stage.post.duplicate()
	for k in ["sharp", "soft"]:
		view.material.set_shader_parameter(k, eye.get_texture())
	view.material.set_shader_parameter("far_glow", null)
	for k in ["tilt", "glow", "halo", "fade", "corner"]:
		view.material.set_shader_parameter(k, 0.0)
	vp.add_child(view)
	var img := await _shoot(vp)
	for v: Variant in lent:
		if is_instance_valid(v):
			v.layers &= ~OTHERS
	vp.queue_free()
	eye.queue_free()
	return img


## 同一个地方从前照过的头一张。没有就是空的
static func before(works: Array, work: Dictionary) -> Dictionary:
	var out := {}
	if not str(work.get("m", "")) in SAME_SPOT:
		return out
	for w: Variant in works:
		if w is Dictionary and str(w.get("p", "")) == "photo" and str(w.get("m", "")) in SAME_SPOT and str(w.get("by", "")) == str(work.get("by", "")) \
				and int(w.get("id", 0)) != int(work.get("id", 0)) and int(w.get("age", 0)) < int(work.get("age", 0)) \
				and (out.is_empty() or int(w.get("age", 0)) < int(out.get("age", 0))):
			out = w
	return out


## 照相的人自己取景：不出屏幕上那一框（框外头没搭景），往里凑近，偏一点。一张一个样，回同一个地方照的除外
static func _frame(cam: Camera3D, work: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("place") if str(work.get("m", "")) in SAME_SPOT else hash("%s%d" % [work.get("m", ""), int(work.get("id", 0))])
	var near := rng.randf_range(0.52, 0.72)
	var tall := cam.fov
	var wide := rad_to_deg(2.0 * atan(tan(deg_to_rad(tall) / 2.0) * float(WIDE.x) / WIDE.y))
	cam.fov = tall * near
	cam.rotate_object_local(Vector3.UP, deg_to_rad(wide * (1.0 - near) * rng.randf_range(-0.42, 0.42)))
	cam.rotate_object_local(Vector3.RIGHT, deg_to_rad(tall * (1.0 - near) * rng.randf_range(-0.10, 0.22)))


## 现成的底子：那几张照着游戏拍的图，按岁数挑一张
static func _stock(work: Dictionary) -> Image:
	var ch: int = {"childhood": 1, "teen": 2, "young": 4, "middle": 5, "old": 7}[stage_at(int(work.get("age", 10)))]
	var tex: Texture2D = load("res://art/keyart/ch%d.jpg" % ch)
	return tex.get_image()


## 有人坐在对面：半身像，后头衬一层淡的底色
static func _sit(main: Node, work: Dictionary) -> Image:
	var Portrait: GDScript = load("res://scripts/world3d/portrait_stage.gd")
	if not load("res://scripts/world3d/title3d.gd").live_ok():
		return null
	var who := sitter_of(work)
	var by := str(work.get("by", "qing"))
	var ta := "mei" if by == "qing" else "qing"
	var season := str(work.get("at", "")).get_slice("|", 2)
	var vp := _canvas(main, TALL)
	var film := is_photo(work)
	var back: Control = await _behind(main, work) if film else ColorRect.new()
	if not film:
		back.color = [Color("#FBF7EC"), Color("#F7F3EA"), Color("#E9DCC6"), Color("#A98F74"), Color("#F1E6D2"), Color("#C9B79C")][medium_of(work)]
	back.size = TALL
	vp.add_child(back)
	var st: Control = Portrait.new()
	st.size = Vector2(TALL) * Vector2(1.7, 0.97)
	st.position = Vector2(TALL.x * -0.15, TALL.y * 0.03)
	st.cue(-1)
	vp.add_child(st)
	if who in ["ta", "me"]:
		st.show_model(ta if who == "ta" else by, stage_at(int(work.get("age", 10))), "idle", true, season)
	else:
		var row: Array = load("res://scripts/world3d/stage3d.gd").FOLK_LOOK[who]
		var n := hash(int(work.get("id", 0)))
		st.dress = {"model": "folk_" + who, "season": "", "girl": who in ["woman", "aunt", "granny", "girl"], "old": row[0] == "old", "height": row[1],
			"pal": {"top": row[2][n % row[2].size()], "trim": "#" + Color(str(row[2][n % row[2].size()])).darkened(0.26).to_html(false), "bottom": row[3][n % row[3].size()]}}
		st.show_model("folk", str(row[0]), "idle", true, "")
	for i in 30:   # 从摊着手到坐稳
		st._person.animate(0.05)
	st.rotate_by(deg_to_rad(float(SIDE.get(str(work.get("m", "")), 16.0)) if film else 16.0) - st._angle)   # 稍微侧着点坐，脸还朝着画的人
	for i in 2:
		await main.get_tree().process_frame
	# 头摆到纸的正当中
	var head: Vector2 = st._camera.unproject_position(st._person.j.head.global_position) / Vector2(st._view.size) * st.size
	st.position.x = TALL.x * 0.5 - head.x
	var img := await _shoot(vp)
	vp.queue_free()
	return img


## 相片里人后头那一片：照相馆是一块画出来的布景，街上照的是虚掉的街
static func _behind(main: Node, work: Dictionary) -> Control:
	var back := TextureRect.new()
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if str(work.get("m", "")) in ["family", "window", "half", "mended", "idphoto"]:
		var wash := GradientTexture2D.new()
		wash.fill = GradientTexture2D.FILL_RADIAL
		wash.fill_from = Vector2(0.5, 0.36)
		wash.fill_to = Vector2(0.5, 1.12)
		wash.gradient = Gradient.new()
		wash.gradient.set_color(0, Color("#B9C3BE"))
		wash.gradient.set_color(1, Color("#4E5F63"))
		back.texture = wash
		return back
	var img: Image = _crop(await look(main, work), TALL)
	for s: int in [80, 20]:   # 缩小再放大，虚得匀，不费一遍着色器
		img.resize(s, s * TALL.y / TALL.x, Image.INTERPOLATE_TRILINEAR)
	img.resize(TALL.x / 2, TALL.y / 2, Image.INTERPOLATE_CUBIC)
	back.texture = ImageTexture.create_from_image(img)
	return back


## 洗一张：一遍就好
static func _develop(host: Node, src: Image, work: Dictionary) -> Image:
	var size := size_of(work)
	var tex := ImageTexture.create_from_image(_crop(src, size))
	var id := int(work.get("id", 1))
	var vp := _pass(host, PHOTO, tex, size, {"medium": medium_of(work), "skill": skill_of(work), "seed": float(id % 97), "aspect": float(size.x) / size.y,
		"px": Vector2.ONE / Vector2(size), "fault": hash(id * 31 + 7) % 5, "wound": int(WOUND.get(str(work.get("m", "")), 0))})
	await _drawn(host)
	var img: Image = vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return null
	img.convert(Image.FORMAT_RGB8)
	return img


## 三遍画完。src 多大都行，按画的尺寸裁
static func brush(host: Node, src: Image, work: Dictionary) -> Image:
	if src == null or DisplayServer.get_name() == "headless":
		return null
	if is_photo(work):
		return await _develop(host, src, work)
	var size := size_of(work)
	var medium := medium_of(work)
	var skill := skill_of(work)
	var seed := float(int(work.get("id", 1)) % 97)
	src = _crop(src, size)
	var tex := ImageTexture.create_from_image(src)
	var px := Vector2.ONE / Vector2(size)
	var aspect := float(size.x) / size.y
	var people := sitter_of(work) != ""
	var flow := _pass(host, FLOW, tex, size / 2, {"px": px, "reach": 2.5})
	await _drawn(host)   # 一遍一帧，每遍只画一回，手机上不顿
	# 手生的一大块一大块地涂，手熟了笔才细；画人的时候脸上得留得住五官
	var radius: int = [11, 4, 6, 9, 4, 7][medium]
	var part := 0.8 if people else 0.6   # 收笔那一遍最费，小一号算，勾线那遍还是原尺寸
	var small := Vector2i(Vector2(size) * part)
	radius = maxi(2, roundi(radius * part * lerpf(1.25, 0.8, skill) * (0.62 if people else 1.0)))
	var wobble: float = [0.020, 0.012, 0.010, 0.006, 0.006, 0.006][medium] * lerpf(1.6, 0.15, skill)
	var stroke := _pass(host, STROKE, tex, small, {"flow_tex": flow.get_texture(), "px": Vector2.ONE / Vector2(small), "radius": radius, "stretch": [0.4, 0.6, 0.7, 1.6, 0.6, 1.0][medium], "wobble": wobble, "seed": seed, "aspect": aspect})
	await _drawn(host)
	var done := _pass(host, FINISH, stroke.get_texture(), size, {"raw_tex": stroke.get_texture() if medium in [0, 5] else tex, "medium": medium, "skill": skill, "seed": seed, "aspect": aspect, "px": px})
	await _drawn(host)
	var img: Image = done.get_texture().get_image()
	for vp: SubViewport in [flow, stroke, done]:
		vp.queue_free()
	if img == null or img.is_empty():
		return null
	img.convert(Image.FORMAT_RGB8)
	return img


static func _crop(src: Image, size: Vector2i) -> Image:
	if src.is_compressed():
		src.decompress()
	var k := maxf(float(size.x) / src.get_width(), float(size.y) / src.get_height())
	var cut := Vector2i((Vector2(size) / k).floor())
	var at := (src.get_size() - cut) / 2
	var out := src.get_region(Rect2i(at, cut))
	out.convert(Image.FORMAT_RGB8)
	out.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
	return out


static func _canvas(host: Node, size: Vector2i) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = size
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	host.add_child(vp)
	return vp


static func _drawn(host: Node) -> void:
	await host.get_tree().process_frame
	await RenderingServer.frame_post_draw


static func _pass(host: Node, code: Shader, tex: Texture2D, size: Vector2i, set: Dictionary) -> SubViewport:
	var vp := _canvas(host, size)
	var r := TextureRect.new()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.texture = tex
	r.size = size
	r.material = ShaderMaterial.new()
	r.material.shader = code
	r.material.set_shader_parameter("src_tex", tex)
	for k: String in set:
		r.material.set_shader_parameter(k, set[k])
	vp.add_child(r)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	return vp


static func _shoot(vp: SubViewport) -> Image:
	await vp.get_tree().process_frame
	await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()


# ---------------------------------------------------------------- 摆出来

## 在一张卡上摆这张画。立刻占好地方，画好了再显出来。底下那张卡自己粘着胶带的，taped 给 false
static func show_on(card: Control, work: Dictionary, taped := true) -> Control:
	var hung: Control = load("res://scripts/pursuit/paint_card.gd").new(work, taped)
	card.add_child(hung)
	return hung
