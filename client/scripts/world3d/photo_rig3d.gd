extends Node
## 拍照时的镜头：真透视，能绕着人转、拉远推近、升高压低、换焦段、歪一点，带真景深。
## 平时的镜头（stage3d._sync_camera）是跟 2D 画面逐像素对齐的移轴镜头，换不了角度；拍照时 stage3d.lens 指着这儿，就由这儿摆。
## 布景只有朝镜头这一面，所以不许绕到人背后去：左右转多少、多近多远，每张图在 LIMITS 里有数，没写的用 FREE。
## 摆好的一整套（frame()）就是一张照片的「底片」：几个数，发给对方、记进存档，哪台机器上都洗得出同一张。

const ABOARD := ["bus"]   ## 镜头自己也在屋里（车上）的图：剖面跟前也算屋里，雨和落叶一片都不撒
const Looks := preload("res://scripts/ui/photo_looks.gd")
const Air := preload("res://scripts/world3d/photo_air3d.gd")
const Figure := preload("res://scripts/world3d/figure3d.gd")
const COC := preload("res://shaders/3d/photo_coc.gdshader")
const DOF := preload("res://shaders/3d/photo_dof.gdshader")
const BLUR_MAX := 0.03       ## 最多虚到画面高的百分之三
const SENSOR := 20.25        ## 画幅的高（毫米）：全画幅裁成 16:9
const LENS := [20.0, 28.0, 35.0, 50.0, 85.0, 135.0]
const Z_MIN := 0.9           ## 镜头最近到 z 多少：再往里就扎进铺子里了
## 默认：左右各转多少度，抬头低头，离人多近多远（米）
const FREE := {"yaw": 38.0, "down": 24.0, "up": 12.0, "near": 1.1, "far": 13.0, "high": 5.2}
const LIMITS := {
	"greatwall": {"high": 7.5, "far": 16.0},   # 墙外头是一整片山，站高了才看得全
}

var stage: CanvasLayer
var mark := Vector3(0, 1.0, 0)   ## 对着哪儿
var yaw := 0.0                  ## 度。正的是镜头站到人的右边、往左看
var pitch := 4.0                ## 度。正的是从高处往下看
var dist := 6.0
var mm := 35.0
var roll := 0.0
var blur := 0.35                ## 虚化 0..1
var focus := 0.0                ## 对焦在多远；0 是对在人身上
var tall := 1.0                 ## 屏幕比相框高几倍：平板上下多出来的那截不算在焦段里
var look := 0                   ## 哪一味胶卷（ui/photo_looks.gd 的序号）、用几成
var look_k := 1.0
var free := false               ## 剧情镜头（director3d.gd）用：机位是算好的，不按拍照的范围收
var subjects: Array = []        ## 对焦、对准用的人（Node3D）
var _film: MeshInstance3D       ## 贴在镜头上的那片板：写每个点虚多大
var _coc: ShaderMaterial
var _dof: ShaderMaterial
var _dof_vp: SubViewport        ## 3D 的画面先在这儿虚化，再交给 stage3d 的成片（post3d）
var _pic: TextureRect
var air: Node3D                 ## 3D 里落的雨雪花瓣（photo_air3d.gd）
var _dome: MeshInstance3D       ## 背景透明的时候引擎不画天，自己罩一个
var _sky: ShaderMaterial
static var _dome_code := {}     ## 天的着色器 → 罩子用的那份


func _init(p_stage: CanvasLayer) -> void:
	stage = p_stage
	name = "PhotoRig"
	_coc = ShaderMaterial.new()
	_coc.shader = COC
	_coc.render_priority = 127
	_coc.set_shader_parameter("limit", BLUR_MAX)
	_film = MeshInstance3D.new()
	_film.mesh = QuadMesh.new()
	_film.material_override = _coc
	_film.extra_cull_margin = 16000.0
	_film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_film.position = Vector3(0, 0, -1)
	stage.cam.add_child(_film)
	_dome = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 48
	ball.rings = 24
	_dome.mesh = ball
	_dome.extra_cull_margin = 16000.0
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky = ShaderMaterial.new()
	_sky.shader = dome_shader(stage.sky.shader)
	_sky.render_priority = -128
	_dome.material_override = _sky
	stage.root3d.add_child(_dome)
	air = Air.new()
	stage.root3d.add_child(air)
	_see_through(true)
	Figure.solid_lines(true, stage.root3d)
	_dof = ShaderMaterial.new()
	_dof.shader = DOF
	_dof.set_shader_parameter("limit", BLUR_MAX)
	_dof.set_shader_parameter("src", stage.vp.get_texture())
	_dof.set_shader_parameter("src_near", stage.vp.get_texture())
	_dof_vp = SubViewport.new()
	_dof_vp.disable_3d = true
	_dof_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_pic = TextureRect.new()
	_pic.texture = stage.vp.get_texture()
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pic.material = _dof
	_dof_vp.add_child(_pic)
	add_child(_dof_vp)
	stage.post.set_shader_parameter("sharp", _dof_vp.get_texture())
	fit()


## 要画面带透明度那一层，好存每个点虚多大。引擎只在画面换大小的时候才换缓冲的格式（不透明的那种透明度只有四档），所以挪一下大小再挪回来
func _see_through(on: bool) -> void:
	var v: SubViewport = stage.vp
	var size := v.size
	v.transparent_bg = on
	v.size = size + Vector2i(2, 2)
	v.size = size


## 把天的着色器改成罩子用的：同一份代码，只换几个引擎给的名字，天怎么改这儿都跟着
static func dome_shader(sky: Shader) -> Shader:
	if not _dome_code.has(sky):
		var c := sky.code
		c = c.replace("shader_type sky;", "shader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;\nvarying vec3 dome_dir;\nvoid vertex() {\n\tdome_dir = VERTEX;\n}")
		c = c.replace("void sky()", "void fragment()").replace("AT_CUBEMAP_PASS", "false").replace("EYEDIR", "dome_dir").replace("COLOR =", "ALBEDO =")
		c = c.replace("#include \"ink", "#include \"res://shaders/3d/ink")
		var s := Shader.new()
		s.code = c
		_dome_code[sky] = s
	return _dome_code[sky]


## 天的颜色跟着 stage3d 那份走
func _match_sky() -> void:
	var src: ShaderMaterial = stage.sky
	if _sky.shader != dome_shader(src.shader):
		_sky.shader = dome_shader(src.shader)
	for u: Dictionary in src.shader.get_shader_uniform_list():
		_sky.set_shader_parameter(u.name, src.get_shader_parameter(u.name))


## 画面多大跟着 stage3d 走（洗大照片的时候它会变大）
func fit(taps := 32) -> void:
	_dof_vp.size = stage.vp.size
	_dof.set_shader_parameter("taps", taps)


func close() -> void:
	_film.queue_free()
	_dome.queue_free()
	air.queue_free()
	_see_through(false)
	Figure.solid_lines(false, stage.root3d)
	stage.post.set_shader_parameter("sharp", stage.vp.get_texture())
	if stage.lens == self:
		stage.lens = null
	queue_free()


static func limits(id: String) -> Dictionary:
	return FREE.merged(LIMITS.get(id, {}), true)


static func fov_of(focal: float) -> float:
	return rad_to_deg(2.0 * atan(SENSOR * 0.5 / focal))


## 收进这张图许的范围里
func hold() -> void:
	if free:
		return
	var l := limits(stage.scene_id)
	yaw = clampf(yaw, -float(l.yaw), float(l.yaw))
	pitch = clampf(pitch, -float(l.up), float(l.down))
	mm = clampf(mm, LENS[0], LENS[-1])
	# 焦段越长站得越远：同样大小的人，背景压得更近
	dist = clampf(dist, float(l.near) * maxf(1.0, mm / 50.0), float(l.far) * maxf(1.0, mm / 50.0))
	roll = clampf(roll, -20.0, 20.0)
	blur = clampf(blur, 0.0, 1.0)


func eye_at() -> Vector3:
	var b := Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, -deg_to_rad(pitch))
	return mark + b * Vector3(0, 0, dist)


## stage3d 每帧叫一次
func aim(cam: Camera3D) -> void:
	hold()
	var at := eye_at()
	var l := limits(stage.scene_id)
	if not free:
		at.y = clampf(at.y, 0.22, float(l.high))
		at.z = maxf(at.z, Z_MIN)
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.fov = rad_to_deg(2.0 * atan(SENSOR * 0.5 / mm * tall))
	cam.near = 0.08
	cam.far = float(l.get("sight", 320.0))
	cam.frustum_offset = Vector2.ZERO
	cam.global_position = at
	cam.look_at(mark, Vector3.UP)
	cam.rotate_object_local(Vector3.BACK, deg_to_rad(roll))
	var d := focus if focus > 0.0 else subject_depth(cam)
	if _dof_vp.size != stage.vp.size:
		fit()
	_match_sky()
	_dome.global_position = cam.global_position
	_dome.scale = Vector3.ONE * cam.far * 0.96
	_coc.set_shader_parameter("focus", d)
	_coc.set_shader_parameter("power", power_at(d) / tall if blur > 0.01 else 0.0)
	Looks.pour(_dof, look, look_k)
	stage.post.set_shader_parameter("halo", (0.0 if stage.scene_id in stage.SLANT_SETS else 0.3) * stage.night + Looks.halo(look, look_k))
	air.fall(Air.kind_of(stage.season, stage.weather, stage.scene_id in stage.INDOOR_SETS or stage.scene_id in ABOARD))
	air.follow(cam, not stage.weather_mask().is_empty(), stage.night)


## 虚化 0..1 → 光圈（f/16 到 f/0.7）→ 无穷远处的弥散圆半径占画面高几分之几
func power_at(d: float) -> float:
	var stop := 16.0 * pow(0.7 / 16.0, blur)
	var far_mm := maxf(d * 1000.0, mm * 1.5)
	return 0.5 * mm * mm / stop / (far_mm - mm) / SENSOR


## 人离镜头多远（顺着镜头方向）；两个人都在就取近的那个的脸再往里一点
func subject_depth(cam: Camera3D) -> float:
	var best := INF
	for f: Variant in subjects:   # 换了岁数、换了季节，小人会重搭，手里这个可能已经没了
		if is_instance_valid(f) and f.visible:
			var p: Vector3 = f.global_position + Vector3(0, float(f.height) * f.scale.y * 0.9, 0)
			best = minf(best, -(cam.global_transform.affine_inverse() * p).z)
	return maxf(best if best < INF else dist, 0.3)


## 几个数，够把这张照片再洗一遍
func frame() -> Dictionary:
	return {"a": [snappedf(mark.x, 0.01), snappedf(mark.y, 0.01), snappedf(mark.z, 0.01)], "y": snappedf(yaw, 0.1), "p": snappedf(pitch, 0.1), "d": snappedf(dist, 0.01),
		"l": snappedf(mm, 0.1), "r": snappedf(roll, 0.1), "b": snappedf(blur, 0.01), "f": snappedf(focus, 0.01), "k": look, "s": snappedf(look_k, 0.01)}


func load_frame(s: Dictionary) -> void:
	var a: Array = s.get("a", [mark.x, mark.y, mark.z])
	mark = Vector3(float(a[0]), float(a[1]), float(a[2]))
	yaw = float(s.get("y", yaw))
	pitch = float(s.get("p", pitch))
	dist = float(s.get("d", dist))
	mm = float(s.get("l", mm))
	roll = float(s.get("r", roll))
	blur = float(s.get("b", blur))
	focus = float(s.get("f", focus))
	look = clampi(int(s.get("k", look)), 0, Looks.LOOKS.size() - 1)
	look_k = clampf(float(s.get("s", look_k)), 0.0, 1.0)
	hold()


## 自己把人框好：一个人七分身，两个人都进来。离得太远框不下，就只拍头一个
func greet(who: Array) -> void:
	subjects = who.filter(func(f: Variant) -> bool: return is_instance_valid(f) and f.visible)
	if subjects.is_empty():
		return
	if subjects.size() > 1 and absf(subjects[0].global_position.x - subjects[1].global_position.x) > 4.5:
		subjects = [subjects[0]]
	var lo := INF
	var hi := -INF
	var tallest := 0.0
	var mid := Vector3.ZERO
	for f: Node3D in subjects:
		lo = minf(lo, f.global_position.x)
		hi = maxf(hi, f.global_position.x)
		tallest = maxf(tallest, float(f.height) * f.scale.y)
		mid += f.global_position / subjects.size()
	mark = Vector3((lo + hi) * 0.5, mid.y + tallest * 0.60, mid.z)
	mm = 50.0
	yaw = 14.0
	pitch = 3.0
	roll = 0.0
	focus = 0.0
	blur = 0.55
	var t := SENSOR * 0.5 / mm
	dist = maxf(tallest * 1.02 / (2.0 * t), (hi - lo + 1.1) / (2.0 * t * 16.0 / 9.0) * 1.35)
