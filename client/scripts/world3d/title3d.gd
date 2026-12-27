extends Control
## 标题页的实时 3D：3 号楼的楼顶，夏末秋初，天快亮了。两个刚上中学的孩子并排坐在女儿墙上晃着腿说话，
## 背后是一片高高低低的屋顶、海河、铁桥，对岸的楼一格一格亮起灯来。镜头很慢地推近、又退回去；
## 风从河上吹过来：晾的床单一鼓一鼓、槐树叶子晃着往下掉、天上一群鸽子绕圈。
##
## 画法和游戏里的街（stage3d.gd）是一套：同一个 surface 材质、同一套手办小人（figure3d.gd）、
## 同一个合成（post3d.gdshader）、同一份光（docs/STAGE3D.md：环境光 = 影色，太阳 = 主光 - 影，硬边），
## 颜色直接取 Stage3D.palette_at。不同的是镜头：这里是电影镜头，不跟 2D 对齐，从人前头斜着拍；
## 落日画在人背后的天上，照人的光从左前方低低地斜过来（和游戏里一样，脸不落在影里）。
##
## 手机扛不扛得住：照游戏的「画面」设置走（Stage3D.want_3d）；自动模式下头 1.5 秒不算、量 4 秒平均帧时间，
## 超过 SLOW_MS 就发 gave_up（title_art.gd 换成静帧 title.jpg、拆掉这里），并记在 user://title3d.cfg，下回直接静帧。
## 主视觉、章首卡、商店图也是这里拍的（tools/shots/keyart3d.gd 换镜头、换景、换年纪，拍成底片）。

const Figure := preload("res://scripts/world3d/figure3d.gd")
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const Kit3 := preload("res://scripts/world3d/kit3d.gd")
const BLUR := preload("res://shaders/3d/blur_down.gdshader")
const Look := preload("res://scripts/world3d/look3d.gd")
const POST := preload("res://shaders/3d/post3d.gdshader")
const Sky3D := preload("res://scripts/world3d/sky3d.gd")

const SLOW_MS := 45.0         ## 平均一帧超过这么久算太卡（和 stage3d 同一个门槛）
const WATCH_SKIP := 1.5
const WATCH_LEN := 4.0
const CFG := "user://title3d.cfg"

## 标题页这一镜：搭哪张景、几点、什么季节；两个人多大、在哪、干什么；镜头从哪推到哪
const TITLE := {
	"set": "res://scripts/world3d/roof3d.gd",
	"look": "teen", "season": "autumn", "minute": 985.0, "night": 0.0, "dawn": true,
	"figs": [
		{"role": "qing", "stage": "teen", "at": Vector3(2.05, 0.0, 0.2), "yaw": -0.14, "pose": "perch_q"},
		{"role": "mei", "stage": "teen", "at": Vector3(2.98, 0.0, 0.2), "yaw": -0.10, "pose": "perch_m"},
	],
	# 镜头：[机位, 看哪儿]；from → to 一来一回
	"cam_from": [Vector3(0.55, 1.23, 4.85), Vector3(2.42, 0.47, -5.7)],
	"cam_to": [Vector3(0.85, 1.18, 4.25), Vector3(2.57, 0.44, -5.85)],
	"fov": 32.0, "period": 48.0,
	# 天上的太阳在哪个方向（从人看过去）：两个人中间偏左，贴着对岸的楼顶；key 是照人的光往哪边走
	"sun": Vector3(0.335, 0.088, -0.938), "disc_r": 0.062, "sky_height": 0.20,
	"key": Vector3(0.74, -0.34, -0.58), "lift": 0.16, "windows": 0.42,
	"clouds": Vector2(0.20, 1.75),   # 云多少、从云图的哪儿铺起：人坐在天前头，头边上留空。天没亮的时候只有淡淡一层，太阳出来才亮起来
	"tilt": 0.0,
	"fig_scale": 1.12,
	"leaves": true,
}

## 天亮（《同岁》，dawn 写了 true 的镜头）：歌一起，天还没亮，粉青；第八小节合成器一掀，太阳正好出来，一小节里全亮。
## [主光, 影, 天顶, 半空, 天边, 云亮, 云影]，前一行天亮前，后一行天亮了
const DAWN := [
	["#9fb4e4", "#4a5896", "#1f3f86", "#5aa6cc", "#f6b6b4", "#f2bccb", "#4c5c9e"],
	["#ffe0a0", "#8276b4", "#3288c8", "#8cd2d8", "#ffd896", "#fff0c8", "#c890b2"],
]
const RISE_AT := 24.0        ## 没有歌的时候（静音、放老歌），也是这一秒太阳出来

signal gave_up                ## 自动模式量出来太卡

static var settings_gen := 0  ## 菜单里改一次画面加一（title_art 看到变了就照新设置来：改成 2D 就拆、选了实时 3D 就不量）

var shot: Dictionary = TITLE
var quality := "auto"         ## auto 跟着设备 / keyart 出图（满分辨率、8x 抗锯齿、没有颗粒）
var rise := 0.0               ## 天亮到几成（只有 dawn 的镜头用）
var _rise_drawn := -1.0
var _flash := 0.0             ## 太阳出来那一下，光多漫出来一口
var _heard := -1.0            ## 标题曲放到第几秒（audio/main_observer.gd 写）；没在放是 -1
var glow_vp: SubViewport
var rim: DirectionalLight3D
var hold := -1.0              ## 0~1：镜头定在半路（出图用）；< 0 一来一回地推
var vp: SubViewport
var soft_vp: SubViewport
var out: TextureRect
var post: ShaderMaterial
var root3d: Node3D
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var sky: ShaderMaterial
var set3d: Node3D
var figs: Array = []
var leaves: CPUParticles3D
var t := 0.0
var _render_scale := 1.0
var _watch_t := 0.0
var _watch_sum := 0.0
var _watch_n := 0
var _watching := false


## 这台机器上标题页放不放实时 3D：画面设成 2D、自动模式测出太卡（游戏里或者标题页上）就放静帧
static func live_ok() -> bool:
	if not Stage3D.want_3d():
		return false
	if Stage3D.mode == "on":
		return true
	if not FileAccess.file_exists(CFG):  # 头一回打开：还没量过（别让 ConfigFile.load 报 ERR_CANT_OPEN）
		return true
	var cf := ConfigFile.new()
	if cf.load(CFG) == OK and bool(cf.get_value("title", "slow", false)):
		return false
	return true


## 菜单里重新选画面时清掉「标题页太卡」的记录（再给一次机会）
static func forget_slow() -> void:
	settings_gen += 1
	var cf := ConfigFile.new()
	cf.set_value("title", "slow", false)
	cf.save(CFG)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("hears_title")
	var mobile := Stage3D.phone() or OS.has_feature("web")
	_render_scale = 1.0 if quality == "keyart" else (0.8 if mobile else 1.0)
	_build_viewports(mobile)
	_build_world(mobile)
	_build_set()
	_place_camera(0.0)
	_watching = quality != "keyart" and Stage3D.mode == "auto"
	_resize()
	_apply_light()   # 要先知道镜头朝哪、画面多大：光从太阳在画面上的那一点漫开
	resized.connect(_resize)


## 还没进树之前先问一声：这一页的人都在后台读好了没有。没好就接着放静帧，别把点按钮的手指卡住
func warm() -> bool:
	var ok := true
	for fd: Dictionary in shot.get("figs", []):
		ok = Stage3D.Figure.warm("%s_%s" % [fd.role, fd.stage]) and ok
	return ok


func _build_viewports(mobile: bool) -> void:
	soft_vp = SubViewport.new()
	soft_vp.disable_3d = true
	soft_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	glow_vp = Look.glow_view(soft_vp)
	glow_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(glow_vp)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_8X if quality == "keyart" else (Viewport.MSAA_2X if mobile else Viewport.MSAA_4X)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if quality != "keyart":
		vp.mesh_lod_threshold = Stage3D.lod_px()
	soft_vp.add_child(vp)
	var down := TextureRect.new()
	down.texture = vp.get_texture()
	down.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	down.stretch_mode = TextureRect.STRETCH_SCALE
	down.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bm := ShaderMaterial.new()
	bm.shader = BLUR
	bm.set_shader_parameter("src", vp.get_texture())
	down.material = bm
	soft_vp.add_child(down)
	out = TextureRect.new()
	out.texture = vp.get_texture()
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.stretch_mode = TextureRect.STRETCH_SCALE
	out.set_anchors_preset(Control.PRESET_FULL_RECT)
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post = ShaderMaterial.new()
	post.shader = POST
	post.set_shader_parameter("sharp", vp.get_texture())
	post.set_shader_parameter("soft", soft_vp.get_texture())
	post.set_shader_parameter("far_glow", glow_vp.get_texture())
	out.material = post
	add_child(out)


func _resize() -> void:
	var px := size if size.x > 16.0 else Vector2(1920, 1080)
	var s := Vector2i((px * _render_scale).round())
	vp.size = s
	soft_vp.size = Vector2i(maxi(4, s.x / 4), maxi(4, s.y / 4))
	Look.size_glow(glow_vp, s)
	var bm: ShaderMaterial = (soft_vp.get_child(1) as TextureRect).material
	bm.set_shader_parameter("src_px", Vector2(1.0 / s.x, 1.0 / s.y))
	sky.set_shader_parameter("dot_px", s.y / 1080.0 * 5.0)
	post.set_shader_parameter("dot_px", px.y / 1080.0 * 5.0)
	post.set_shader_parameter("soft_px", Vector2(1.0 / soft_vp.size.x, 1.0 / soft_vp.size.y))


func _build_world(mobile: bool) -> void:
	root3d = Node3D.new()
	vp.add_child(root3d)
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	sky = Sky3D.material()
	var sk := Sky.new()
	sk.sky_material = sky
	sk.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sk
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	root3d.add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 30.0
	sun.shadow_blur = 2.2
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	root3d.add_child(sun)
	rim = DirectionalLight3D.new()   # 轮廓光：太阳在两个人身后，边上勾一道亮的，只照人
	rim.shadow_enabled = false
	rim.light_cull_mask = Stage3D.FIG_LAYER
	rim.light_specular = 0.35
	rim.visible = false
	root3d.add_child(rim)
	cam = Camera3D.new()
	cam.near = 0.2
	cam.far = 900.0
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	root3d.add_child(cam)
	cam.current = true
	RenderingServer.directional_shadow_atlas_set_size(4096 if quality == "keyart" else (2048 if mobile else 4096), true)


func _build_set() -> void:
	var path := str(shot.get("set", ""))
	if not ResourceLoader.exists(path):
		path = "res://scripts/world3d/roof3d.gd"
	set3d = load(path).new()
	if "stage" in set3d:
		set3d.set("stage", null)
	root3d.add_child(set3d)
	set3d.build(shot.get("sc", {}), str(shot.get("look", "teen")), str(shot.get("season", "autumn")))
	set3d.harden()
	if set3d.has_method("set_look"):
		set3d.set_look(str(shot.get("look", "teen")))
	for fd in shot.get("figs", []):
		var f := Fig.new()
		root3d.add_child(f)
		f.scale = Vector3.ONE * float(shot.get("fig_scale", 1.12))
		f.build(str(fd.role), str(fd.stage))
		for g: GeometryInstance3D in f.find_children("*", "GeometryInstance3D", true, false):
			g.layers |= Stage3D.FIG_LAYER
		f.position = fd.at
		f.rotation.y = float(fd.get("yaw", 0.0))
		f.pose = str(fd.get("pose", ""))
		f.dir = 1 if f.role == "qing" else -1
		f.face_to = f.dir
		if fd.has("loop"):
			f.loop = str(fd.loop)
		if fd.has("walking"):
			f.walking = bool(fd.walking)
		# 坐在墙头：胯落在压顶上（按这个人的腿长算，大人小孩一样）
		if f.pose.begins_with("perch"):
			f.bag = null   # 书包搁在墙根了（roof3d.gd），身上不再背一份
		if f.pose.begins_with("perch") and "PH" in set3d:
			f.position.y = float(set3d.PH) - f.seat_height() * f.scale.y
		figs.append(f)
	if bool(shot.get("leaves", false)):
		_build_leaves()


## 风里飘的叶子：从左后方的树上被吹下来，打着旋儿横穿画面
func _build_leaves() -> void:
	leaves = CPUParticles3D.new()
	leaves.amount = 20
	leaves.lifetime = 9.0
	leaves.preprocess = 9.0
	leaves.local_coords = false
	leaves.mesh = Kit3.ellipsoid(Vector3(0.015, 0.002, 0.009), 8, 4)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	leaves.material_override = m
	leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	leaves.emission_box_extents = Vector3(2.5, 1.0, 1.6)
	leaves.position = Vector3(-1.5, 2.2, -0.8)
	leaves.direction = Vector3(1.0, -0.15, 0.35)
	leaves.spread = 25.0
	leaves.initial_velocity_min = 0.6
	leaves.initial_velocity_max = 1.3
	leaves.gravity = Vector3(0.25, -0.32, 0.08)
	leaves.angular_velocity_min = -220.0
	leaves.angular_velocity_max = 220.0
	leaves.angle_min = 0.0
	leaves.angle_max = 360.0
	leaves.particle_flag_rotate_y = false
	leaves.scale_amount_min = 0.7
	leaves.scale_amount_max = 1.4
	var g := Gradient.new()
	g.colors = PackedColorArray([Color("#e0b14a"), Color("#b9772e"), Color("#9aa84a")])
	g.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	leaves.color_initial_ramp = g
	root3d.add_child(leaves)


## 光和天：颜色全取 Stage3D.palette_at，和游戏里同一个时辰一个样
func _apply_light() -> void:
	var night := float(shot.get("night", 0.0))
	var weather := str(shot.get("weather", ""))
	var overcast := 0.9 if weather == "rain" else (0.6 if weather == "snow" else 0.0)
	var pal: Array = Stage3D.palette_at(float(shot.get("minute", 985.0)), night, overcast)
	var dawn := bool(shot.get("dawn", false))
	if dawn:
		for k in 7:
			pal[k] = Color(str(DAWN[0][k])).lerp(Color(str(DAWN[1][k])), rise)
	var key: Color = pal[0]
	var shade: Color = (pal[1] as Color).lightened(float(shot.get("lift", 0.1)) * (1.0 - night))
	sun.look_at_from_position(Vector3.ZERO, (shot.get("key", Vector3(0.74, -0.34, -0.58)) as Vector3).normalized(), Vector3.UP)
	sun.light_color = Color(maxf(key.r - shade.r, 0.0), maxf(key.g - shade.g, 0.0), maxf(key.b - shade.b, 0.0))
	sun.light_energy = lerpf(0.45, 1.0, rise) if dawn else 1.0
	env.ambient_light_color = shade
	for f in figs:
		f.sunlit(Look.sun_skin(sun.light_color, shade, key, float(shot.get("minute", 985.0)), night))
	var disc: Vector3 = (shot.get("sun", Vector3(0.3, 0.1, -1.0)) as Vector3).normalized()
	if dawn:
		disc = (disc + Vector3(0.0, -0.13 * pow(1.0 - rise, 1.5), 0.0)).normalized()   # 从对岸楼顶底下升上来
	var clouds: Vector2 = shot.get("clouds", Vector2(0.36, 0.0))
	for kv in [["zenith", pal[2]], ["mid", pal[3]], ["horizon", pal[4]], ["cloud_col", pal[5]], ["cloud_shadow", pal[6]],
			["disc_col", Color("#ffe9a8").lerp(Color("#f6f1e6"), night).lerp(pal[3], overcast)], ["night_k", night * (1.0 - overcast)],
			["cloud_amt", clouds.x * (lerpf(0.3, 1.0, rise) if dawn else 1.0) + overcast * 0.4], ["cloud_at", clouds.y], ["sun_dir", disc], ["disc_r", float(shot.get("disc_r", 0.05))],
			["sky_height", float(shot.get("sky_height", 0.2))]]:
		sky.set_shader_parameter(kv[0], kv[1])
	RenderingServer.global_shader_parameter_set("g_wet", 1.0 if weather == "rain" else 0.0)
	RenderingServer.global_shader_parameter_set("g_snow", 1.0 if weather == "snow" else (0.35 if str(shot.get("season", "")) == "winter" else 0.0))
	# windows：天还亮着，近处几户先开了灯
	var lit := clampf(maxf(night * 1.15, float(shot.get("windows", 0.0)) * (lerpf(1.3, 0.35, rise) if dawn else 1.0)) + overcast * 0.2, 0.0, 1.0)
	RenderingServer.global_shader_parameter_set("g_night", lit)
	if set3d != null and set3d.has_method("set_sky_tint"):
		set3d.set_sky_tint((pal[3] as Color).lerp(pal[2], 0.35))
	if set3d != null and set3d.has_method("set_sky"):
		set3d.set_sky(pal, disc, night)
		Sky3D.pour(set3d.water.material_override, sky)
	_apply_lamps(clampf((night - 0.1) / 0.4 + overcast * 0.4, 0.0, 1.0))
	post.set_shader_parameter("halo", 0.3 * night)
	post.set_shader_parameter("tilt", float(shot.get("tilt", 0.0)))
	post.set_shader_parameter("grain", 0.006 if quality == "keyart" else 0.010)
	var at := cam.unproject_position(cam.global_position + disc * 50.0) / Vector2(vp.size) if cam.is_inside_tree() and vp.size.x > 8 else Vector2(0.56, 0.42)
	_grade(pal, rise if dawn else 1.0, night, overcast, at)


## 成片那一层：光从太阳那儿漫开，暗处偏影色、亮处偏主光（look3d.gd）
func _grade(pal: Array, up: float, night: float, overcast: float, at: Vector2) -> void:
	Look.dress(post, float(shot.get("minute", 985.0)), night, overcast, false, 1.04, [pal[0], pal[1]])
	var clear := (1.0 - overcast) * (1.0 - night)
	post.set_shader_parameter("glow", lerpf(0.5, 0.46, up) + 0.5 * _flash)
	post.set_shader_parameter("wash_at", at)
	post.set_shader_parameter("wash_r", lerpf(0.7, 1.0, up))
	post.set_shader_parameter("wash_col", pal[4])
	post.set_shader_parameter("wash", clear * (lerpf(0.10, 0.13, up) + 0.28 * _flash))
	post.set_shader_parameter("gain", lerpf(1.02, 1.08, up))
	rim.visible = clear > 0.05
	rim.look_at_from_position(Vector3.ZERO, Vector3(-0.42, -0.06, 0.90), Vector3.UP)
	rim.light_color = (pal[4] as Color).lerp(Color("#fff0c8"), 0.35)
	rim.light_energy = clear * (lerpf(0.45, 0.95, up) + 0.4 * _flash)


## 标题曲放到第几秒。歌放完一遍会从头来，天亮了就不再黑回去
func hear(sec: float) -> void:
	_heard = sec


## 天亮多少：前二十四秒慢慢透一点亮，掀开那一小节（三秒）里太阳出来
static func rise_at(sec: float) -> float:
	return 0.30 * smoothstep(2.0, RISE_AT, sec) + 0.70 * smoothstep(RISE_AT, RISE_AT + 3.0, sec)


func _apply_lamps(on: float) -> void:
	if set3d == null or not "lamps" in set3d:
		return
	for l in set3d.lamps:
		var light: Light3D = l[0]
		var k := maxf(on, float(light.get_meta("day", 0.0)))
		light.visible = k > 0.02
		light.light_energy = k * float(light.get_meta("energy", 1.6))


func _place_camera(u: float) -> void:
	var a: Array = shot.cam_from
	var b: Array = shot.cam_to
	var pos: Vector3 = (a[0] as Vector3).lerp(b[0], u)
	var at: Vector3 = (a[1] as Vector3).lerp(b[1], u)
	# 手持的一点晃（很小）
	if hold < 0.0:
		pos += Vector3(sin(t * 0.31) * 0.025, sin(t * 0.47 + 1.0) * 0.018, 0.0)
	cam.fov = float(shot.get("fov", 36.0))
	cam.look_at_from_position(pos, at, Vector3.UP)


func _process(delta: float) -> void:
	t += delta
	if bool(shot.get("dawn", false)) and hold < 0.0:
		var sec := _heard if _heard >= 0.0 else t
		rise = maxf(rise, rise_at(sec))
		_flash = exp(-maxf(sec - RISE_AT, 0.0) * 0.9) * smoothstep(RISE_AT, RISE_AT + 0.4, sec) if rise < 1.0 or _flash > 0.01 else 0.0
		if absf(rise + _flash - _rise_drawn) > 0.002:
			_rise_drawn = rise + _flash
			_apply_light()
	var u := hold
	if u < 0.0:
		var per := float(shot.get("period", 48.0))
		u = 0.5 - 0.5 * cos(t / per * TAU)
	_place_camera(u)
	if set3d != null and set3d.has_method("tick"):
		set3d.tick(delta, cam.global_position.x)
	_watch(delta)


func _watch(delta: float) -> void:
	if not _watching:
		return
	_watch_t += delta
	if _watch_t < WATCH_SKIP:
		return
	_watch_sum += delta
	_watch_n += 1
	if _watch_t < WATCH_SKIP + WATCH_LEN:
		return
	_watching = false
	var avg := _watch_sum / maxf(1.0, float(_watch_n)) * 1000.0
	print("[title3d] 开头 %.1f 秒平均一帧 %.1f ms" % [WATCH_LEN, avg])
	if avg > SLOW_MS:
		var cf := ConfigFile.new()
		cf.set_value("title", "slow", true)
		cf.save(CFG)
		gave_up.emit()


## 标题页的人：照游戏里的手办小人，多几个只在这里用的姿势（坐在墙头晃腿、说话、看天）
class Fig extends "res://scripts/world3d/figure3d.gd":
	var pose := ""

	## 坐面比脚底高多少（米，没乘缩放）：坐的那块要多高
	func seat_height() -> float:
		return float(_spec.shin) + float(_spec.ankle)

	func _target_pose() -> Dictionary:
		if not pose.begins_with("perch"):
			return super._target_pose()
		place = {"seat": seat_height() * scale.y}
		var keep := loop
		loop = "sit"
		var p := super._target_pose()
		loop = keep
		_free_arm(p, 1.0)
		_free_arm(p, -1.0)
		var tt := _t
		var girl := role == "mei"
		var sd := 1.0 if girl else 0.0
		var H := height
		var hh: float = _spec.hip_half
		var top := seat_height()   # 墙头
		var thigh_y := _hip_y + float(p.y) + float(_spec.leg_r) * 1.10
		# 晃腿：两条腿错开着一前一后
		var sw := sin(tt * (1.5 if girl else 1.1) + sd)
		p.kn_l = Vector3(1.25 + sw * 0.28, 0, 0)
		p.kn_r = Vector3(1.25 - sw * 0.28, 0, 0)
		p.th_l = Vector3(-1.41, 0, 0.025 if girl else 0.17)
		p.th_r = Vector3(-1.37, 0, -0.012 if girl else -0.17)
		p.an_l = Vector3(0.30 - sw * 0.10, 0, 0)
		p.an_r = Vector3(0.30 + sw * 0.10, 0, 0)
		if not girl:
			# 他：两只手撑在身后的压顶上，身子往后仰一点，仰着脸看天；隔一会儿扭头看她一眼
			for sg: float in [1.0, -1.0]:
				_hand(p, sg, Vector3(sg * (hh * 1.0 + 0.085 * H), top + 0.012 * H, -0.150 * H), Vector3(sg * 0.55, -0.10, -0.80), Vector3(0, -1, 0), Vector3(sg * 0.5, 0.0, -1.0), "palm", "flat")
			p.spine = Vector3(-0.16 + sin(tt * 1.7) * 0.012, 0.05, -0.03)
			p.chest = Vector3(-0.06, 0.04, 0.0)
			var glance := smoothstep(0.55, 0.85, sin(tt * 0.27 + 0.6))
			p.neck = Vector3(lerpf(-0.10, 0.14, glance), lerpf(-0.12, 0.40, glance), 0.0)
			p.yaw = deg_to_rad(lerpf(6.0, 18.0, glance))
			p.smile = 0.55 + 0.35 * glance
		else:
			# 她：左手撑着墙沿，右手搭在腿上，侧过身朝着他说话；说着说着笑出来，偶尔转回来朝前头（镜头这边）看
			p.spine = Vector3(0.072 + 0.02 * sin(tt * 2.1), -0.06, 0.05)
			p.chest = Vector3(0.0, -0.05, 0.02)
			var front := smoothstep(0.6, 0.9, sin(tt * 0.21 + 2.4))
			p.neck = Vector3(lerpf(-0.03, 0.0, front), lerpf(-0.44, 0.12, front), lerpf(0.08, -0.04, front))
			p.yaw = deg_to_rad(lerpf(-24.0, -10.0, front))
			_hand(p, 1.0, Vector3(hh * 1.0 + 0.055 * H, top + 0.012 * H, 0.030 * H), Vector3(0.30, -0.12, 0.90), Vector3(0, -1, 0), Vector3(0.9, 0.0, -0.8), "palm", "drape")
			# 说话的时候右手抬起来比划两下，说完落回腿上
			var talk := smoothstep(0.2, 0.7, sin(tt * 0.5 + 1.0)) * (1.0 - front)
			var lap := Vector3(-hh * 0.62, thigh_y + 0.016 * H, float(_spec.thigh) * 0.70)
			var say := _on_chest(Vector3(-0.115 * H, (-0.05 + 0.02 * sin(tt * 4.2)) * H, 0.17 * H))
			_hand(p, -1.0, lap.lerp(say, talk), Vector3(0.45 - 0.55 * talk, -0.30 + 0.45 * talk, 0.85), Vector3(0.0 + 0.3 * talk, -1.0 + 1.8 * talk, -0.1), Vector3(-1.0, -0.6, -0.4), "palm", "drape" if talk < 0.5 else "cup")
			p.open = maxf(0.0, sin(tt * 9.0)) * 0.35 * talk
			p.smile = 0.75
			p.happy = maxf(smoothstep(0.7, 1.0, sin(tt * 0.31 + 2.0)) * 0.8, front * 0.6)
		return p
