extends CanvasLayer
## 那片街的天光、调色和画布（docs/TOWN3D.md）。颜色还是横版那一套（stage3d 的时辰表、mood3d 的歌、look3d 的调色），换了四样：
##   太阳真的东升西落（正午在南），日头、影子、天上的太阳是一个方向；
##   只照人的补光、边光跟着镜头转，从哪边看脸都不黑；
##   g_me / g_look 每帧告诉着色器主角在哪、镜头朝哪（set_light.gdshaderinc 的 stage_of）；
##   天换成一圈接得上的（town_sky.gdshader）。
## 用法：var air := Air.new(); add_child(air); air.world.add_child(town); air.clock(1080.0); 每帧 air.follow(主角脚下, 镜头朝向 yaw, 俯仰, 多高, 多远)

const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const Look := preload("res://scripts/world3d/look3d.gd")
const Mood := preload("res://scripts/world3d/mood3d.gd")
const Sky3D := preload("res://scripts/world3d/sky3d.gd")
const SKY := preload("res://shaders/3d/town_sky.gdshader")
const POST := preload("res://shaders/3d/post3d.gdshader")
const BLUR := preload("res://shaders/3d/blur_down.gdshader")

const TINT := 0.45
const RATIO := 0.62      ## 光比收一收：四面走总有一半时间对着背阴的墙，暗面得看得清

var vp := SubViewport.new()
var soft := SubViewport.new()
var glow: SubViewport
var out := TextureRect.new()
var post := ShaderMaterial.new()
var world := Node3D.new()
var cam := Camera3D.new()
var env := Environment.new()
var sky := ShaderMaterial.new()
var sun := DirectionalLight3D.new()
const FILL := 0.42          ## 补光开到头多亮
var fill := DirectionalLight3D.new()
var rim := DirectionalLight3D.new()
var rim_b := DirectionalLight3D.new()
var town: Node3D
var figures: Array = []

var minute := 600.0
var night := 0.0
var weather := ""
var mood := "child"
var lamp_on := 0.0
var skin: Array = []
var _to_sun := Vector3.UP
var _yaw := 0.0


func _init() -> void:
	layer = -1
	soft.disable_3d = true
	glow = Look.glow_view(soft)
	add_child(glow)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X if Stage3D.phone() else Viewport.MSAA_4X
	vp.positional_shadow_atlas_size = 1024
	vp.use_occlusion_culling = true      # 墙后头整块看不见的不画（town3d._occluders）；网页版没有这一层，照样能跑，只是多画些
	soft.add_child(vp)
	var down := TextureRect.new()
	down.texture = vp.get_texture()
	down.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	down.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bm := ShaderMaterial.new()
	bm.shader = BLUR
	bm.set_shader_parameter("src", vp.get_texture())
	down.material = bm
	soft.add_child(down)
	out.texture = vp.get_texture()
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.set_anchors_preset(Control.PRESET_FULL_RECT)
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post.shader = POST
	post.set_shader_parameter("sharp", vp.get_texture())
	post.set_shader_parameter("soft", soft.get_texture())
	post.set_shader_parameter("far_glow", glow.get_texture())
	out.material = post
	add_child(out)
	_build()


func _build() -> void:
	vp.add_child(world)
	env.background_mode = Environment.BG_SKY
	sky.shader = SKY
	sky.set_shader_parameter("cloud_tex", Sky3D.CLOUDS)
	var sk := Sky.new()
	sk.sky_material = sky
	sk.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sk
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 40.0
	sun.directional_shadow_fade_start = 0.85
	sun.shadow_blur = 1.6
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.4
	world.add_child(sun)
	for l: DirectionalLight3D in [fill, rim, rim_b]:
		l.light_cull_mask = Stage3D.FIG_LAYER
		l.light_specular = 0.3
		world.add_child(l)
	cam.near = 0.12
	cam.far = 260.0
	cam.fov = 52.0
	world.add_child(cam)
	cam.current = true


func size_to(px: Vector2i, k := 1.0) -> void:
	vp.size = Vector2i(Vector2(px) * k)
	soft.size = vp.size / 4
	Look.size_glow(glow, vp.size)
	for v: SubViewport in [vp, soft, glow]:
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	((soft.get_child(1) as TextureRect).material as ShaderMaterial).set_shader_parameter("src_px", Vector2(1.0 / vp.size.x, 1.0 / vp.size.y))
	sky.set_shader_parameter("dot_px", vp.size.y / 1080.0 * 5.0)
	post.set_shader_parameter("dot_px", px.y / 1080.0 * 5.0)
	post.set_shader_parameter("soft_px", Vector2(1.0 / soft.size.x, 1.0 / soft.size.y))
	vp.mesh_lod_threshold = Stage3D.lod_px()
	RenderingServer.directional_shadow_atlas_set_size(2048 if Stage3D.phone() else 4096, true)


## 有别的东西把城整个盖住了（双人戏、相册）：不画，掀开了接着画
func still(on: bool) -> void:
	for v: SubViewport in [vp, soft, glow]:
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED if on else SubViewport.UPDATE_ALWAYS


## 太阳在哪边（朝太阳的方向）：六点正东，正午在南、五十八度高，下午六点落到门前街的西头，正对着街
static func sun_at(m: float) -> Vector3:
	var t := (m - 360.0) / 720.0                       # 0 六点，1 十八点
	var az := lerpf(-1.35, 1.32, t)                     # 从正南往两边转多少：西头略偏南，和那段街一个方向
	var up := maxf(0.17, sin(clampf(t, 0.0, 1.0) * PI) * 0.98)
	return Vector3(-sin(az), tan(up) * 0.95, cos(az)).normalized()


func clock(m: float, w := "", snowing := false) -> void:
	minute = m
	night = Stage3D.night_at(m)
	weather = "snow" if snowing else w
	var rain := 1.0 if weather == "rain" else 0.0
	var snow := 1.0 if weather == "snow" else 0.0
	var dusk := Look.dusk(minute)
	var overcast := maxf(rain * 0.9, snow * lerpf(0.72, 0.42, dusk))
	var tone := Mood.tone(mood)
	# 横版一张图一个小景，颜色跟着歌走得浓；这儿抬头是整片天、四面都是墙，歌的颜色只借一半
	var plain := Stage3D.palette_at(minute, night, overcast, weather)
	var pal := Mood.tint(plain, tone, dusk, night, overcast)
	for i in 7:
		pal[i] = (plain[i] as Color).lerp(pal[i], TINT)
	var key: Color = pal[0]
	var shade: Color = Look.shade_for("street", key, pal[1], minute, night, overcast, 0.0, float(tone.ratio) * RATIO, 1.8 if snow < 0.5 else 3.6)
	shade = shade.lerp(Color("#a3b4bc"), 0.13 * rain * (1.0 - night))      # 雨天四面都是墙，暗处再托一点
	var day := sun_at(minute)
	_to_sun = day.slerp(Vector3(-0.55, 0.72, 0.42).normalized(), night).normalized()
	sun.look_at_from_position(Vector3.ZERO, -_to_sun, Vector3.UP)
	sun.light_color = Color(maxf(key.r - shade.r, 0.0), maxf(key.g - shade.g, 0.0), maxf(key.b - shade.b, 0.0))
	sun.shadow_opacity = 1.0 - (0.72 * rain + 0.40 * snow) * (1.0 - night)
	env.ambient_light_color = shade
	for k: Array in [["zenith", 2], ["mid", 3], ["horizon", 4], ["cloud_col", 5], ["cloud_shadow", 6]]:
		sky.set_shader_parameter(k[0], pal[k[1]])
	var low := smoothstep(960.0, 1070.0, minute) + (1.0 - smoothstep(370.0, 450.0, minute))
	sky.set_shader_parameter("disc_col", Color("#f6f1e6").lerp(Color("#ffdf8c"), clampf(low, 0.0, 1.0) * (1.0 - night)).lerp(pal[3], overcast))
	sky.set_shader_parameter("night_k", night * (1.0 - overcast))
	sky.set_shader_parameter("cloud_amt", lerpf(0.36, 0.28, night) + overcast * 0.42)
	sky.set_shader_parameter("sun_dir", _to_sun)
	sky.set_shader_parameter("low", clampf(low, 0.0, 1.0) * (1.0 - night))
	sky.set_shader_parameter("disc_r", lerpf(lerpf(0.026, 0.050, low), 0.034, night))
	var early := Stage3D._early(minute)
	RenderingServer.global_shader_parameter_set("g_night", clampf(maxf(night * 1.15 + maxf(overcast * 0.2, 0.36 * maxf(rain, snow)), early * 0.5), 0.0, 1.0))
	RenderingServer.global_shader_parameter_set("g_wet", rain)
	RenderingServer.global_shader_parameter_set("g_snow", snow)
	lamp_on = clampf(maxf((night - 0.15) / 0.45 + overcast * (0.4 + 0.35 * maxf(rain, snow)), early * 0.55), 0.0, 1.0)
	fill.light_color = key.lerp(Color("#ffd9c4"), 0.5).lerp(Color(1.0, 0.86, 0.74), night)
	skin = Look.town_skin(sun.light_color, shade, key, fill.light_color * FILL, minute, night)
	for f in figures:
		f.sunlit(skin)
	var edge := Look.rim(-_to_sun, key, minute, night, overcast)
	rim.light_color = edge[1]
	rim.light_energy = minf(edge[2], 0.8)
	var other := Look.rim_b(edge[0], night, 0.0)
	rim_b.light_color = other[1]
	rim_b.light_energy = minf(other[2], 0.6)
	rim_b.visible = rim_b.light_energy > 0.01
	Look.dress(post, minute, night, overcast, false, float(tone.vivid), [key, shade], 1.0, snow)
	post.set_shader_parameter("pool", 0.0)
	if town != null:
		town.set_tone(tone)
		town.set_sky_tint((pal[3] as Color).lerp(pal[2], 0.35))
		town.set_mirror(soft.get_texture() if rain > 0.5 else null)
		town.light_up(lamp_on)
		town.water_sky(sky)
	_turn_lights()


## 镜头跟在主角后头：yaw 镜头朝哪（0 朝北，往东为正），pitch 往下看为正，high 镜头离地多高，back 在后头几米
func follow(me: Vector3, yaw: float, pitch := 0.0, high := 1.75, back := 4.4) -> void:
	_yaw = yaw
	var dir := Vector3(sin(yaw), 0, -cos(yaw))
	var eye := me - dir * back + Vector3(0, high, 0)
	cam.look_at_from_position(eye, eye + dir * cos(pitch) - Vector3(0, sin(pitch), 0), Vector3.UP)
	eyes(me, dir)
	_turn_lights()


## 镜头归别人管（scripts/walk/follow_cam.gd）的时候每帧喊这个：主角在哪，镜头朝哪
func look(me: Vector3, dir: Vector3) -> void:
	_yaw = atan2(dir.x, -dir.z)
	eyes(me, dir)
	_turn_lights()


func eyes(me: Vector3, dir: Vector3) -> void:
	RenderingServer.global_shader_parameter_set("g_me", me)
	RenderingServer.global_shader_parameter_set("g_look", Vector3(dir.x, 1.0, dir.z))


## 横版还要用的话，走之前还回去
func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("g_me", Vector3.ZERO)
	RenderingServer.global_shader_parameter_set("g_look", Vector3(0, 0, -1))


func _turn_lights() -> void:
	var turn := Basis(Vector3.UP, -_yaw)
	var ahead := turn * Vector3.FORWARD
	# 正脸背着太阳的时候，镜头这边补一点
	var against := clampf(_to_sun.dot(ahead) * 1.4, 0.0, 1.0) * (1.0 - night)
	fill.light_energy = FILL * maxf(against, night)
	fill.visible = fill.light_energy > 0.01
	fill.look_at_from_position(Vector3.ZERO, turn * Vector3(-0.23, -0.34, -0.91), Vector3.UP)
	var s := signf((turn.inverse() * _to_sun).x + 0.001)
	rim.look_at_from_position(Vector3.ZERO, turn * Vector3(-s * 0.66, -0.42, 0.62), Vector3.UP)
	rim_b.look_at_from_position(Vector3.ZERO, turn * Vector3(s * 0.66, -0.42, 0.62), Vector3.UP)
	# 太阳那一角染的光：看着太阳的时候才有
	var p := cam.unproject_position(cam.global_position + _to_sun * 50.0) / Vector2(vp.size) if vp.size.x > 8 and not cam.is_position_behind(cam.global_position + _to_sun * 50.0) else Vector2(-0.6 * s + 0.5, -0.3)
	post.set_shader_parameter("wash_at", p.clamp(Vector2(-0.8, -0.8), Vector2(1.8, 1.2)))
