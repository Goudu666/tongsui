extends Control
## 投胎「推门」的那条夜里的胡同：实时 3D 的两扇门（world3d/birth_doors3d.gd），外加门缝里射出来的光（shaders/door_rays.gdshader）。
## 只管画：谁推、推到哪、几时开，都听 birth_page.gd 的（cam / open / glow / crack / tint / jolt 这几个数，每帧照着摆）。

const Doors := preload("res://scripts/world3d/birth_doors3d.gd")
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const SKY := preload("res://shaders/3d/ink_sky.gdshader")
const RAYS := preload("res://shaders/door_rays.gdshader")

## 镜头：两扇门都看得见；凑到一扇门跟前；冲进门洞里。[机位, 看哪儿, 视角]
const WIDE := [Vector3(0.0, 1.72, 11.4), Vector3(0.0, 1.95, 0.0), 32.0]
const NEAR := [Vector3(-2.75, 1.35, 6.4), Vector3(-2.75, 1.62, 0.0), 33.0]
const IN := [Vector3(-2.75, 1.45, -1.2), Vector3(-2.75, 1.6, -5.0), 58.0]

var open := [0.0, 0.0]     ## 门开了几成
var glow := [0.0, 0.0]     ## 门后头多亮
var crack := [0.0, 0.0]    ## 关着的时候门缝里多亮
var tint := [Color.WHITE, Color.WHITE]
var jolt := [0.0, 0.0]     ## 推的时候门扇抖多少（弧度）
var cam_to: Array = WIDE   ## 镜头想去的地方
var shake := 0.0
var flash := 0.0
var flash_col := Color.WHITE

var vp: SubViewport
var set3d: Doors
var _cam: Camera3D
var _rays: ShaderMaterial
var _at: Array = WIDE.duplicate()
var _t := 0.0
var _dressed := {}


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X if Stage3D.phone() or OS.has_feature("web") else Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(vp)
	var pic := TextureRect.new()
	pic.texture = vp.get_texture()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(pic)
	pic.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var over := ColorRect.new()
	over.mouse_filter = MOUSE_FILTER_IGNORE
	_rays = ShaderMaterial.new()
	_rays.shader = RAYS
	over.material = _rays
	add_child(over)
	over.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_world()
	resized.connect(_fit)
	_fit()


func _world() -> void:
	var pal: Array = Stage3D.palette_at(1290.0, 1.0, 0.0)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := ShaderMaterial.new()
	sky.shader = SKY
	for kv in [["zenith", pal[2]], ["mid", pal[3]], ["horizon", pal[4]], ["cloud_col", pal[5]], ["cloud_shadow", pal[6]],
			["disc_col", Color("#f6f1e6")], ["night_k", 1.0], ["cloud_amt", 0.3], ["sun_dir", Vector3(0.28, 0.36, -1.0).normalized()], ["disc_r", 0.032], ["sky_height", 0.4]]:
		sky.set_shader_parameter(kv[0], kv[1])
	var sk := Sky.new()
	sk.sky_material = sky
	sk.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky = sk
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = (pal[1] as Color).darkened(0.12)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var moon := DirectionalLight3D.new()
	moon.look_at_from_position(Vector3.ZERO, Vector3(0.62, -0.66, -0.62), Vector3.UP)
	var key: Color = pal[0]
	moon.light_color = Color(maxf(key.r - pal[1].r, 0.0), maxf(key.g - pal[1].g, 0.0), maxf(key.b - pal[1].b, 0.0))
	moon.light_energy = 0.85
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon.directional_shadow_max_distance = 26.0
	vp.add_child(moon)
	set3d = Doors.new()
	vp.add_child(set3d)
	set3d.build({}, "childhood", "spring")
	set3d.harden()
	RenderingServer.global_shader_parameter_set("g_wet", 0.62)
	RenderingServer.global_shader_parameter_set("g_snow", 0.0)
	RenderingServer.global_shader_parameter_set("g_night", 1.0)
	for l in set3d.lamps:
		l[0].visible = true
		l[0].light_energy = float(l[0].get_meta("energy", 1.4)) * 0.8
	_cam = Camera3D.new()
	_cam.near = 0.05
	_cam.far = 200.0
	vp.add_child(_cam)
	_cam.current = true
	_place()


## 门开了，后头站着谁（一扇门只搭一回）
func dress(i: int, tier: int) -> void:
	if not _dressed.has(i):
		_dressed[i] = tier
		set3d.dress(i, tier)
		set3d.harden(set3d.get_node("who%d" % i))


## 门楣在屏幕上的哪儿：名字挂那儿
func lintel(i: int) -> Vector2:
	var s := size if size.x > 16.0 else Vector2(1920, 1080)
	return _cam.unproject_position(Vector3(Doors.DOOR_X[i], Doors.H + 1.28, 0.3)) * s / Vector2(vp.size)


func _fit() -> void:
	var k := 0.75 if Stage3D.phone() or OS.has_feature("web") else 1.0
	vp.size = Vector2i((size * (get_viewport().get_final_transform() * get_global_transform_with_canvas()).get_scale().abs() * k).round()).clamp(Vector2i(16, 16), Vector2i(2560, 1440))


## 右边那扇门的镜头是左边的翻过来
static func side(view: Array, i: int) -> Array:
	if i == 0:
		return view
	return [Vector3(-view[0].x, view[0].y, view[0].z), Vector3(-view[1].x, view[1].y, view[1].z), view[2]]


func cut(view: Array) -> void:
	cam_to = view
	_at = view.duplicate()


func step(delta: float, speed := 3.0) -> void:
	_t += delta
	var u := 1.0 - exp(-delta * speed)
	for k in 3:
		_at[k] = lerp(_at[k], cam_to[k], u)
	shake = maxf(0.0, shake - delta * 1.6)
	_place()


func _place() -> void:
	var o := Vector3(sin(_t * 47.0), cos(_t * 53.0), 0.0) * 0.045 * shake * shake + Vector3(sin(_t * 0.5) * 0.03, sin(_t * 0.7) * 0.02, 0.0)
	_cam.fov = float(_at[2])
	_cam.look_at_from_position(_at[0] + o, _at[1] + o * 0.6, Vector3.UP)
	for i in 2:
		set3d.swing(i, open[i], jolt[i])
		set3d.shine(i, glow[i], tint[i], crack[i])
	var s := size if size.x > 16.0 else Vector2(1920, 1080)
	_rays.set_shader_parameter("px", s)
	_rays.set_shader_parameter("t", _t)
	for i in 2:
		_rays.set_shader_parameter("box_" + "ab"[i], _box(i, s))
		_rays.set_shader_parameter("col_" + "ab"[i], tint[i])
	_rays.set_shader_parameter("power", Vector2(maxf(glow[0], crack[0] * 0.55), maxf(glow[1], crack[1] * 0.55)))
	_rays.set_shader_parameter("gap", Vector2(open[0], open[1]))
	_rays.set_shader_parameter("flash", flash)
	_rays.set_shader_parameter("flash_col", flash_col)


## 门洞在屏幕上的框（中心、半宽半高，像素）
func _box(i: int, s: Vector2) -> Vector4:
	var x: float = Doors.DOOR_X[i]
	var a := Vector3(x - Doors.W / 2.0, 0.36, -0.2)
	var b := Vector3(x + Doors.W / 2.0, Doors.H, -0.2)
	if _cam.is_position_behind(a) or _cam.is_position_behind(b) or _cam.position.z < 0.4:
		return Vector4(s.x / 2.0, s.y / 2.0, s.x / 2.0, s.y / 2.0)
	var k := s / Vector2(vp.size)
	var pa := _cam.unproject_position(a) * k
	var pb := _cam.unproject_position(b) * k
	return Vector4((pa.x + pb.x) / 2.0, (pa.y + pb.y) / 2.0, absf(pb.x - pa.x) / 2.0, absf(pb.y - pa.y) / 2.0)


## 出图用：一口气摆成某个样子（tools/shots）
func pose(d: Dictionary) -> void:
	for k in ["open", "glow", "crack", "jolt"]:
		if d.has(k):
			set(k, d[k])
	if d.has("tint"):
		tint = [Color(str(d.tint[0])), Color(str(d.tint[1]))]
	for i in d.get("who", []).size():
		if d.who[i] != null:
			dress(i, int(d.who[i]))
	flash = float(d.get("flash", 0.0))
	var v: Array = {"wide": WIDE, "near": NEAR, "in": IN}[str(d.get("cam", "wide"))]
	cut(side(v, int(d.get("side", 0))))
	_place()


func _exit_tree() -> void:  # 投胎页上还站着人，别让他们淋着胡同里的雨
	RenderingServer.global_shader_parameter_set("g_wet", 0.0)
	RenderingServer.global_shader_parameter_set("g_night", 0.0)
