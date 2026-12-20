extends Control
## 标题页的实时 3D：3 号楼的楼顶，夏末秋初的傍晚。两个刚上中学的孩子并排坐在女儿墙上晃着腿说话，
## 背后是一片高高低低的屋顶、海河、铁桥，对岸的楼一格一格亮起灯来。镜头很慢地推近、又退回去；
## 风从河上吹过来：晾的床单一鼓一鼓、槐树叶子晃着往下掉、天上一群鸽子绕圈。
##
## 画法和游戏里的街（stage3d.gd）是一套：同一个 surface 材质、同一套手办小人（figure3d.gd）、
## 同一个合成（post3d.gdshader：移轴虚化、灯晕、调色、暗角、颗粒）。不同的是镜头：这里是电影镜头，
## 不跟 2D 对齐，从人前头斜着拍，太阳在人背后（逆光，头发、肩膀描一道金边）。
##
## 手机扛不扛得住：照游戏的「画面」设置走（Stage3D.want_3d）；自动模式下头 1.5 秒不算、量 4 秒平均帧时间，
## 超过 SLOW_MS 就发 gave_up（title_art.gd 换成静帧 title.jpg、拆掉这里），并记在 user://title3d.cfg，下回直接静帧。
## 主视觉、章首卡、商店图也是这里拍的（tools/shots/keyart3d.gd 换镜头、换景、换年纪，拍成底片）。

const Figure := preload("res://scripts/world3d/figure3d.gd")
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const Kit3 := preload("res://scripts/world3d/kit3d.gd")
const BLUR := preload("res://shaders/3d/blur_down.gdshader")
const POST := preload("res://shaders/3d/post3d.gdshader")
const SKY := preload("res://shaders/3d/title_sky.gdshader")

const FIG_LAYER := 2          ## 和 stage3d 一样：人身上多一层渲染层，补光、轮廓光只照人
const SLOW_MS := 45.0         ## 平均一帧超过这么久算太卡（和 stage3d 同一个门槛）
const WATCH_SKIP := 1.5
const WATCH_LEN := 4.0
const CFG := "user://title3d.cfg"

## 标题页这一镜：搭哪张景、几点、什么季节；两个人多大、在哪、干什么；镜头从哪推到哪
const TITLE := {
	"set": "res://scripts/world3d/roof3d.gd",
	"look": "teen", "season": "autumn", "minute": 1100.0, "night": 0.21,
	"figs": [
		{"role": "qing", "stage": "teen", "at": Vector3(2.05, 0.0, 0.2), "yaw": -0.14, "pose": "perch_q"},
		{"role": "mei", "stage": "teen", "at": Vector3(2.98, 0.0, 0.2), "yaw": -0.10, "pose": "perch_m"},
	],
	# 镜头：[机位, 看哪儿]；from → to 一来一回
	"cam_from": [Vector3(0.55, 1.23, 4.85), Vector3(2.42, 0.47, -5.7)],
	"cam_to": [Vector3(0.85, 1.18, 4.25), Vector3(2.57, 0.44, -5.85)],
	"fov": 32.0, "period": 48.0,
	# 太阳在哪个方向（从人看过去）：人背后偏右、贴着对岸的楼顶
	"sun": Vector3(0.374, 0.105, -0.922),
	# 天：头顶深蓝 → 半空玫瑰 → 天边橙金；对岸的城沉成暗紫的剪影，雾是暖的；环境光一半取天、一半偏冷：亮面暖、暗面冷
	"sky_top": Color("#3b5b87"), "sky_mid": Color("#c2828d"), "sky_hor": Color("#fba65f"),
	"fog_col": Color("#926e7e"), "fog": 0.0035, "ambient": 0.45, "amb_sky": 0.34, "amb_col": Color("#93a3db"),
	# 人：逆光里脸别发橙——补光偏冷、亮一点，轮廓光淡一点的暖，整体饱和度收一点
	"fill": 1.20, "fill_col": Color("#dddeff"), "rim_col": Color("#ffe2c8"), "sat": 0.97,
	"bloom": 0.20, "bloom_cut": 0.82,
	"focus": 0.5, "band": 0.22, "tilt": 0.29,
	"fig_scale": 1.12,
	"leaves": true,
}

signal gave_up                ## 自动模式量出来太卡

static var settings_gen := 0  ## 菜单里改一次画面加一（title_art 看到变了就照新设置来：改成 2D 就拆、选了实时 3D 就不量）

var shot: Dictionary = TITLE
var quality := "auto"         ## auto 跟着设备 / keyart 出图（满分辨率、8x 抗锯齿、没有颗粒）
var hold := -1.0              ## 0~1：镜头定在半路（出图用）；< 0 一来一回地推
var vp: SubViewport
var soft_vp: SubViewport
var out: TextureRect
var post: ShaderMaterial
var root3d: Node3D
var cam: Camera3D
var sun: DirectionalLight3D
var fill: DirectionalLight3D
var rim: DirectionalLight3D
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
	var mobile := OS.has_feature("mobile") or OS.has_feature("web")
	_render_scale = 1.0 if quality == "keyart" else (0.8 if mobile else 1.0)
	_build_viewports(mobile)
	_build_world(mobile)
	_build_set()
	_apply_light()
	_place_camera(0.0)
	_watching = quality != "keyart" and Stage3D.mode == "auto"
	_resize()
	resized.connect(_resize)


func _build_viewports(mobile: bool) -> void:
	soft_vp = SubViewport.new()
	soft_vp.disable_3d = true
	soft_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(soft_vp)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_8X if quality == "keyart" else (Viewport.MSAA_2X if mobile else Viewport.MSAA_4X)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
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
	out.material = post
	add_child(out)


func _resize() -> void:
	var px := size if size.x > 16.0 else Vector2(1920, 1080)
	var s := Vector2i((px * _render_scale).round())
	vp.size = s
	soft_vp.size = Vector2i(maxi(4, s.x / 4), maxi(4, s.y / 4))
	var bm: ShaderMaterial = (soft_vp.get_child(1) as TextureRect).material
	bm.set_shader_parameter("src_px", Vector2(1.0 / s.x, 1.0 / s.y))
	post.set_shader_parameter("soft_px", Vector2(1.0 / soft_vp.size.x, 1.0 / soft_vp.size.y))


func _build_world(mobile: bool) -> void:
	root3d = Node3D.new()
	vp.add_child(root3d)
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	sky = ShaderMaterial.new()
	sky.shader = SKY
	var sk := Sky.new()
	sk.sky_material = sky
	sk.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sk
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.03
	env.adjustment_saturation = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.32
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	root3d.add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 30.0
	sun.shadow_blur = 1.4
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	root3d.add_child(sun)
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	sun.light_angular_distance = 1.6
	fill = DirectionalLight3D.new()
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY  # 补光、轮廓光不在天上画太阳
	fill.light_cull_mask = FIG_LAYER
	fill.light_specular = 0.2
	root3d.add_child(fill)
	rim = DirectionalLight3D.new()
	rim.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	rim.light_cull_mask = FIG_LAYER
	rim.light_specular = 0.45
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
	if set3d.has_method("set_look"):
		set3d.set_look(str(shot.get("look", "teen")))
	for fd in shot.get("figs", []):
		var f := Fig.new()
		root3d.add_child(f)
		f.scale = Vector3.ONE * float(shot.get("fig_scale", 1.12))
		f.build(str(fd.role), str(fd.stage))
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
	m.albedo_color = Color("#d9a63e")
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.8
	m.backlight_enabled = true
	m.backlight = Color(0.6, 0.45, 0.15)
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


## 光：太阳在人背后（逆光），只照人的补光从镜头这边来，轮廓光就是太阳那边打过来的金边
func _apply_light() -> void:
	var minute := float(shot.get("minute", 1100.0))
	var night := float(shot.get("night", 0.0))
	var to_sun: Vector3 = (shot.get("sun", Vector3(-0.3, 0.08, -1.0)) as Vector3).normalized()
	var elev := clampf(to_sun.y * 3.0, 0.0, 1.0)  # 太阳越低越暖
	var warm := 1.0 - smoothstep(0.0, 0.6, elev)
	var weather := str(shot.get("weather", ""))
	var overcast := 0.8 if weather == "rain" else (0.6 if weather == "snow" else 0.0)
	sun.look_at_from_position(Vector3.ZERO, -to_sun, Vector3.UP)
	var day_col := Color(1.0, 0.96, 0.9).lerp(Color(1.0, 0.76, 0.58), warm)
	sun.light_color = day_col.lerp(Color(0.55, 0.65, 0.95), night)
	sun.light_energy = lerpf(lerpf(2.2, 1.7, warm) * (1.0 - overcast * 0.7), 0.2, night)
	sun.shadow_opacity = lerpf(0.92, 0.55, maxf(overcast, night))
	# 补光：从镜头左上方来，偏冷的白，让逆光里的脸不黑
	fill.look_at_from_position(Vector3.ZERO, -(Vector3(0.35, 0.45, 1.0).normalized()), Vector3.UP)
	fill.light_color = (shot.get("fill_col", Color(0.94, 0.93, 1.0)) as Color).lerp(Color(0.9, 0.88, 1.0), night)
	fill.light_energy = float(shot.get("fill", 0.55)) * lerpf(1.0, 0.7, night) * (1.0 + overcast * 0.3)
	# 轮廓光：从太阳那边、比太阳高一点打过来
	var rim_from := (to_sun + Vector3(0.0, 0.35, 0.0)).normalized()
	rim.look_at_from_position(Vector3.ZERO, -rim_from, Vector3.UP)
	rim.light_color = (shot.get("rim_col", Color(1.0, 0.86, 0.68)) as Color).lerp(Color(0.62, 0.74, 1.0), night)
	rim.light_energy = float(shot.get("rim", 0.9)) * lerpf(1.0, 0.5, night) * (1.0 - overcast * 0.5)
	# 天：头顶深蓝、半空粉紫、天边橙金；夜里深蓝（镜头可以自己给 sky_top / sky_mid / sky_hor）
	var top: Color = shot.get("sky_top", Color(0.25, 0.4, 0.7).lerp(Color(0.07, 0.13, 0.36), warm)).lerp(Color(0.02, 0.03, 0.08), night)
	var mid: Color = shot.get("sky_mid", Color(0.55, 0.66, 0.82).lerp(Color(0.46, 0.36, 0.56), warm)).lerp(Color(0.06, 0.07, 0.16), night)
	var hor: Color = shot.get("sky_hor", Color(0.82, 0.85, 0.88).lerp(Color(1.0, 0.6, 0.3), warm)).lerp(Color(0.16, 0.14, 0.24), night)
	var grey := Color(0.56, 0.58, 0.62).lerp(Color(0.1, 0.11, 0.15), night)
	top = top.lerp(grey, overcast)
	mid = mid.lerp(grey, overcast)
	hor = hor.lerp(grey.lightened(0.1), overcast)
	sky.set_shader_parameter("sky_height", 0.215)
	sky.set_shader_parameter("night", night)
	sky.set_shader_parameter("overcast", overcast)
	sky.set_shader_parameter("zenith", top)
	sky.set_shader_parameter("mid", mid)
	sky.set_shader_parameter("horizon", hor)
	sky.set_shader_parameter("glow", Color(1.0, 0.78, 0.56).lerp(Color(1.0, 0.95, 0.88), 1.0 - warm))
	sky.set_shader_parameter("sun_dir", to_sun)
	sky.set_shader_parameter("glow_k", (1.0 - night) * (1.0 - overcast * 0.85))
	env.ambient_light_energy = float(shot.get("ambient", 0.3)) * lerpf(1.0, 0.85, night) * (1.0 + overcast * 0.5)
	# 环境光：一部分取天（暖），一部分是偏冷的蓝紫——亮面暖、暗面冷，脸不会整张发橙
	env.ambient_light_sky_contribution = float(shot.get("amb_sky", 0.85))
	env.ambient_light_color = shot.get("amb_col", Color(0.56, 0.6, 0.82))
	# 雾：远处的城被吃成一层暖灰的剪影（朝着太阳那边亮一点）
	env.fog_light_color = shot.get("fog_col", mid.lerp(top, 0.35).darkened(0.25)).lerp(Color(0.12, 0.12, 0.2), night * 0.5)
	env.fog_sun_scatter = float(shot.get("scatter", 0.04)) * (1.0 - night)
	env.fog_density = float(shot.get("fog", 0.0035)) + overcast * 0.006
	env.tonemap_exposure = float(shot.get("exposure", 1.0)) * lerpf(1.0, 1.2, night)
	RenderingServer.global_shader_parameter_set("g_wet", 1.0 if weather == "rain" else 0.0)
	RenderingServer.global_shader_parameter_set("g_snow", 1.0 if weather == "snow" else (0.35 if str(shot.get("season", "")) == "winter" else 0.0))
	RenderingServer.global_shader_parameter_set("g_night", clampf(night * 1.15 + warm * 0.22 * (1.0 - night) + overcast * 0.2, 0.0, 1.0))
	if set3d != null and set3d.has_method("set_sun"):
		set3d.set_sun(to_sun, sun.light_color * 1.4, hor, mid.lerp(top, 0.5))
	_apply_lamps(clampf((night - 0.1) / 0.4 + overcast * 0.4, 0.0, 1.0))
	post.set_shader_parameter("gain", Color(1.0, 0.98, 0.95).lerp(Color(1.03, 0.98, 0.93), warm * (1.0 - night)).lerp(Color(0.9, 0.95, 1.08), night))
	post.set_shader_parameter("lift", Color(0.055, 0.045, 0.105).lerp(Color(0.0, 0.01, 0.03), night))
	post.set_shader_parameter("saturation", float(shot.get("sat", 1.08)) * lerpf(1.0, 0.9, night) * (1.0 - overcast * 0.2))
	post.set_shader_parameter("bloom", float(shot.get("bloom", lerpf(0.24, 0.38, night))))
	post.set_shader_parameter("bloom_cut", float(shot.get("bloom_cut", lerpf(0.86, 0.66, night))))
	post.set_shader_parameter("focus_y", float(shot.get("focus", 0.5)))
	post.set_shader_parameter("focus_band", float(shot.get("band", 0.2)))
	post.set_shader_parameter("tilt", float(shot.get("tilt", 0.6)))
	post.set_shader_parameter("vignette", 0.14)
	post.set_shader_parameter("grain", 0.009 if quality == "keyart" else 0.016)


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

	## 坐下时胯比脚底高多少（米，没乘缩放）：坐的那块要多高
	func seat_height() -> float:
		return _hip_y - float(_spec.get("thigh", 0.4)) * 0.92

	func _target_pose() -> Dictionary:
		if not pose.begins_with("perch"):
			return super._target_pose()
		var keep := loop
		loop = "sit"
		var p := super._target_pose()
		loop = keep
		var tt := _t
		var girl := role == "mei"
		var sd := 1.0 if girl else 0.0
		# 晃腿：两条腿错开着一前一后
		var sw := sin(tt * (1.5 if girl else 1.1) + sd)
		p.kn_l = Vector3(1.25 + sw * 0.28, 0, 0)
		p.kn_r = Vector3(1.25 - sw * 0.28, 0, 0)
		p.th_l = Vector3(-1.41, 0, 0.025 if girl else 0.17)
		p.th_r = Vector3(-1.37, 0, -0.012 if girl else -0.17)
		if not girl:
			# 他：两只手撑在身后的压顶上，身子往后仰一点，仰着脸看天；隔一会儿扭头看她一眼
			p.sh_l = Vector3(0.69, 0, 0.44)
			p.sh_r = Vector3(0.68, 0, -0.47)
			p.el_l = Vector3(-0.06, 0, 0)
			p.el_r = Vector3(-0.06, 0, 0)
			p.hand_l = Vector3(0.57, 0.0, 0.14)
			p.hand_r = Vector3(0.57, 0.0, -0.14)
			p.spine = Vector3(-0.08 + sin(tt * 1.7) * 0.012, 0.07, -0.039)
			var glance := smoothstep(0.55, 0.85, sin(tt * 0.27 + 0.6))
			p.neck = Vector3(lerpf(-0.165, 0.09, glance), lerpf(-0.12, 0.40, glance), 0.0)
			p.yaw = deg_to_rad(lerpf(6.0, 18.0, glance))
			p.smile = 0.55 + 0.35 * glance
		else:
			# 她：两只手搭在膝盖上，侧过身朝着他说话；说着说着笑出来，偶尔转回来朝前头（镜头这边）看
			p.sh_l = Vector3(-0.58, 0.04, -0.005)
			p.sh_r = Vector3(-0.42, 0, -0.1)
			p.el_l = Vector3(-1.12, 0.0, -0.13)
			p.hand_l = Vector3(0.67, 0, 0)
			p.el_r = Vector3(-0.55, 0, 0)
			p.spine = Vector3(0.072 + 0.02 * sin(tt * 2.1), -0.08, 0.055)
			var front := smoothstep(0.6, 0.9, sin(tt * 0.21 + 2.4))
			p.neck = Vector3(lerpf(-0.092, -0.065, front), lerpf(-0.49, 0.12, front), lerpf(0.08, -0.04, front))
			p.yaw = deg_to_rad(lerpf(-24.0, -10.0, front))
			# 说话的时候右手抬起来比划两下
			var talk := maxf(0.0, sin(tt * 0.5 + 1.0)) * (1.0 - front)
			p.sh_r = Vector3(lerpf(-0.42, -0.9, talk), 0, lerpf(-0.1, -0.28, talk))
			p.el_r = Vector3(lerpf(-0.55, -1.5, talk), 0, 0)
			p.hand_r = Vector3(-0.2 * talk, talk * 0.35, 0.18 * talk)
			p.open = maxf(0.0, sin(tt * 9.0)) * 0.35 * talk
			p.smile = 0.75
			p.happy = maxf(smoothstep(0.7, 1.0, sin(tt * 0.31 + 2.0)) * 0.8, front * 0.6)
		return p
