extends CanvasLayer
## 实时 3D 的舞台：把一张横版图换成真的 3D 场景，人换成 3D 小人，其余（互动点、名字牌、气泡、HUD、雨雪）还是 2D 画在上头。
##
## 怎么和 2D 对上：2D 的世界坐标 1 像素 = 1 厘米。3D 里 X = x / 100，Y = (这张图最下一层地面 − y) / 100，人走的那条线是 Z = 0。
## 镜头是「移轴镜头」：相机抬高 LIFT 米、镜头平着朝 -Z 看，再把取景框往下平移（frustum_offset），
## 于是 Z = 0 这个面上的东西和 2D 镜头（Camera2D）看到的世界矩形逐像素重合——2D 的点位、名字牌、气泡照旧对得上人；
## 同时人眼比街面高，看得见人行道的进深、桌面、地上的影子，前面的东西大、后面的楼小，是真透视。
##
## 画面：SubViewport 里实时渲染（真阴影、天光、雾、夜里路灯和亮窗），再缩一张四分之一的糊图，
## 最后 post3d.gdshader 合成：移轴虚化（只有人站的那一条清楚）、灯晕、调色、暗角、颗粒。
## 兼容渲染器（手机上最稳的那个）没有景深，所以虚化是自己做的；这也是为什么装在 CanvasLayer -1：在世界 2D 层底下。
##
## 哪张图有 3D：BUILDERS（全部 14 张图已上实时 3D：楼下这条街、楼里、海河边、小学、中学、河对岸、早市、公园、海边、乡下、新家、医院、外地、出租屋；每张一个 *3d.gd，都从 set3d.gd 派生）。

const Figure := preload("res://scripts/world3d/figure3d.gd")
const Kit := preload("res://scripts/world3d/kit3d.gd")
const BLUR := preload("res://shaders/3d/blur_down.gdshader")
const POST := preload("res://shaders/3d/post3d.gdshader")
const ANIME_SKY := preload("res://shaders/3d/anime_sky.gdshader")

## 每张图的搭法脚本用到再读（builder()）：十四张图的脚本一起解析太慢，标题页一张也用不上
const BUILDERS := {
	"street": "res://scripts/world3d/street3d.gd", "building": "res://scripts/world3d/building3d.gd", "river": "res://scripts/world3d/river3d.gd",
	"primary": "res://scripts/world3d/primary3d.gd", "middle": "res://scripts/world3d/middle3d.gd", "across": "res://scripts/world3d/across3d.gd",
	"market": "res://scripts/world3d/market3d.gd", "park": "res://scripts/world3d/park3d.gd", "seaside": "res://scripts/world3d/seaside3d.gd",
	"village": "res://scripts/world3d/village3d.gd", "newhome": "res://scripts/world3d/newhome3d.gd", "hospital": "res://scripts/world3d/hospital3d.gd",
	"away": "res://scripts/world3d/away3d.gd", "rental": "res://scripts/world3d/rental3d.gd",
}
const INDOOR_SETS := ["building", "hospital", "rental"]  ## 整图室内，下雨时不打伞
static var _builders := {}
const DIST := 15.0    ## 相机离人走的那条线多远（米）
const LIFT := 2.6     ## 相机比取景框中心高多少（米）：看得见地面的进深
const NEAR := 0.5
const FIG_SCALE := 1.3  ## 人比房子放大一点（微缩模型里人偶总是偏大，脸才看得清；2D 精灵放大 1.5）  改了要同步 actor.gd 的 BODY_3D_K（头顶的字）
## 总开关：关掉就全走 2D（单测、性能探针、对比截图用）
static var enabled := true
## 玩家在菜单里选的画面：auto 自动（开头几秒测帧时间，太卡就退回 2D）/ on 实时 3D / off 2D；"" 还没读设置
static var mode := ""
## 自动模式下测出来太卡、退回了 2D；记在设置里，下次打开也是 2D，菜单里再选一次「自动」或「实时 3D」就重试
static var auto_off := false
const VIDEO_CFG := "user://video.cfg"
const SLOW_MS := 45.0       ## 平均一帧超过这么久（不到 22 帧）算太卡
const WATCH_SKIP := 1.5     ## 刚搭好的头一秒半不算（编译 shader、建阴影图会卡一下）
const WATCH_LEN := 4.0      ## 量多久
const WATCH_CAP := 0.25     ## 一帧最多算这么久：搭一张新图、编 shader 偶尔卡一下，不该一帧就把平均拉过线（真慢的机器每帧都慢，照样退）
## 菜单里每选一次画面就加一：自动模式该从头再量一回（set_mode 是静态的，碰不到舞台上的计数）
static var _watch_gen := 0

signal fell_back            ## 自动模式测出太卡，刚退回 2D（world_view 换回 2D、提示一句）

var _watch_t := 0.0
var _watch_sum := 0.0
var _watch_n := 0
var _watched := false
var _seen_gen := 0

var world: Node = null          ## world_view
var vp: SubViewport             ## 实时 3D
var soft_vp: SubViewport        ## 四分之一糊图
var out: TextureRect            ## 合成到屏幕
var post: ShaderMaterial
var root3d: Node3D
var cam: Camera3D
var sun: DirectionalLight3D
var fill: DirectionalLight3D    ## 只照人的补光（从镜头这边来，不投影）：夜里、逆光时脸不黑
var rim: DirectionalLight3D     ## 只照人的轮廓光（从人背后斜上方来，不投影）：头发、肩膀描一道亮边，手办一样从背景里「跳」出来
const FIG_LAYER := 2            ## 人身上多一层渲染层，补光只照这一层
var env: Environment
var sky: ProceduralSkyMaterial  ## 保留并同步给 river3d.gd 读取天色（sky_horizon_color / sky_top_color）
var sky_mat: ShaderMaterial     ## 真正挂在 env.sky.sky_material 上的日漫天空材质（anime_sky.gdshader）
var sun_dir := Vector3(0.3, 0.5, -0.8)  ## 指向太阳/月亮（供新 3D 场景水面读取星芒高光方向）
var sky_top_col := Color(0.16, 0.42, 0.86)
var sky_hor_col := Color(0.84, 0.93, 0.99)
var _sky_time := 0.0
var set3d: Node3D = null        ## 眼前这张图的 3D（builder 搭出来的）
var _sets: Dictionary = {}      ## 图 id -> 搭好的 3D（不在眼前的藏着）
var _recent: Array = []         ## 最近去过的有 3D 的图，最后一个是眼前这张
const KEEP_SETS := 3            ## 最多留几张搭好的图（楼下、楼里，再加一张）
var scene_id := ""
var ground_y := 760.0           ## 这张图最下一层地面（世界 y）
var figures: Dictionary = {}    ## role -> Figure
var folk_figs: Dictionary = {}  ## 街坊、路人的 2D 节点 -> Figure
var minute := 480.0
var night := 0.0
var season := "spring"
var weather := ""
var today := ""                   ## 外头今天下的（只管积雪，不管天阴不阴）
var look := "childhood"
var _ball: MeshInstance3D       ## 两人对踢的那个球
var _render_scale := 1.0
var _lamps: Array = []          ## [OmniLight3D, 在不在镜头附近]
var _lamp_on := 0.0             ## 路灯这会儿亮几成（天黑、阴雨）


func _init() -> void:
	layer = -1
	# 等相机、人（Camera2D、Actor）这一帧都挪完了再对 3D：不然 3D 拖一帧，走路时出口牌、名字、点位圈
	# 跟 3D 里的东西错开十几像素，一停下又弹回去
	process_priority = 100
	_render_scale = 0.8 if OS.has_feature("mobile") else 1.0
	_build_viewports()
	_build_world()
	visible = false
	set_process(false)


func _ready() -> void:
	_resize()
	get_viewport().size_changed.connect(_resize)


func _build_viewports() -> void:
	soft_vp = SubViewport.new()
	soft_vp.disable_3d = true
	soft_vp.transparent_bg = false
	soft_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(soft_vp)
	# 3D 的那个挂在糊图下面：子视口先画，糊图这一帧就拿得到新画面（不会拖一帧的影）
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X if OS.has_feature("mobile") else Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.positional_shadow_atlas_size = 1024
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
	var px: Vector2 = Vector2(get_tree().root.size) if is_inside_tree() else Vector2(1920, 1080)
	if px.x < 16.0:
		px = Vector2(1920, 1080)
	var size := Vector2i((px * _render_scale).round())
	vp.size = size
	soft_vp.size = Vector2i(maxi(4, size.x / 4), maxi(4, size.y / 4))
	var bm: ShaderMaterial = (soft_vp.get_child(1) as TextureRect).material
	bm.set_shader_parameter("src_px", Vector2(1.0 / size.x, 1.0 / size.y))
	post.set_shader_parameter("soft_px", Vector2(1.0 / soft_vp.size.x, 1.0 / soft_vp.size.y))


func _build_world() -> void:
	# 全局参数 g_wet / g_snow / g_night 在 project.godot 的 [shader_globals] 里声明（运行时加会拖慢）
	root3d = Node3D.new()
	vp.add_child(root3d)
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	sky = ProceduralSkyMaterial.new()
	sky.sun_angle_max = 8.0
	sky.sun_curve = 0.08
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = ANIME_SKY
	var sk := Sky.new()
	sk.sky_material = sky_mat
	sk.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sk
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.86
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0028
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.10
	env.glow_enabled = true
	env.glow_intensity = 0.28
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	root3d.add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 42.0
	sun.shadow_blur = 1.6
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	root3d.add_child(sun)
	fill = DirectionalLight3D.new()
	fill.shadow_enabled = false
	fill.light_cull_mask = FIG_LAYER
	fill.light_specular = 0.2
	fill.rotation = Vector3(-0.35, 0.25, 0.0)  # 从镜头左上方一点照过来
	root3d.add_child(fill)
	rim = DirectionalLight3D.new()
	rim.shadow_enabled = false
	rim.light_cull_mask = FIG_LAYER
	rim.light_specular = 0.35
	root3d.add_child(rim)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_FRUSTUM
	cam.near = NEAR
	cam.far = 260.0
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	root3d.add_child(cam)
	cam.current = true
	_ball = MeshInstance3D.new()
	_ball.mesh = Kit.ellipsoid(Vector3.ONE * 0.1, 16, 10)
	_ball.material_override = Kit.mat(Color("#F6F3EC"), 0.35)
	_ball.visible = false
	root3d.add_child(_ball)
	RenderingServer.directional_shadow_atlas_set_size(2048 if OS.has_feature("mobile") else 4096, true)


## 这张图的搭法脚本（set3d.gd 的子类）。读过的记在 _builders 里：图拆掉以后脚本也不放，回来不用再解析一遍
static func builder(id: String) -> GDScript:
	if not _builders.has(id):
		_builders[id] = load(BUILDERS[id])
	return _builders[id]


## 这张图有没有 3D
static func supports(id: String) -> bool:
	return want_3d() and BUILDERS.has(id)


## 照设置该不该开 3D
static func want_3d() -> bool:
	_load_mode()
	return enabled and (mode == "on" or (mode == "auto" and not auto_off))


static func _load_mode() -> void:
	if mode != "":
		return
	mode = "auto"
	var cf := ConfigFile.new()
	if cf.load(VIDEO_CFG) == OK:
		mode = str(cf.get_value("video", "mode", "auto"))
		auto_off = bool(cf.get_value("video", "auto_off", false))
	if not mode in ["auto", "on", "off"]:
		mode = "auto"


## 菜单里换画面（重新选一次就清掉「测出太卡」的记录，再给 3D 一次机会）；save = false 出图工具用，不写设置
static func set_mode(m: String, save := true) -> void:
	_load_mode()
	mode = m if m in ["auto", "on", "off"] else "auto"
	auto_off = false
	_watch_gen += 1
	if save:
		_save_mode()


static func _save_mode() -> void:
	var cf := ConfigFile.new()
	cf.set_value("video", "mode", mode)
	cf.set_value("video", "auto_off", auto_off)
	cf.save(VIDEO_CFG)


## 自动模式：3D 开着的头几秒量平均帧时间，太卡就记下来、退回 2D（一次运行只量一回；菜单里再选一次就再量）
func _watch(delta: float) -> void:
	if _seen_gen != _watch_gen:
		_seen_gen = _watch_gen
		_watched = false
		_restart_watch()
	if _watched or mode != "auto" or auto_off:
		return
	_watch_t += delta
	if _watch_t < WATCH_SKIP:
		return
	_watch_sum += minf(delta, WATCH_CAP)
	_watch_n += 1
	if _watch_t < WATCH_SKIP + WATCH_LEN:
		return
	_watched = true
	var avg := _watch_sum / maxf(1.0, float(_watch_n)) * 1000.0
	print("[3d] 开头 %.1f 秒平均一帧 %.1f ms" % [WATCH_LEN, avg])
	if avg > SLOW_MS:
		auto_off = true
		_save_mode()
		fell_back.emit()


## 从头量：跳过头一秒半再量四秒
func _restart_watch() -> void:
	_watch_t = 0.0
	_watch_sum = 0.0
	_watch_n = 0


## 换图：有 3D 的搭起来，没有的整层藏起来、2D 接手。
## 搭好的图按 id 留着（最多 KEEP_SETS 张，最久没去的先拆）：楼下 ↔ 楼里是一天来回好几趟的路，
## 每回都在主线程上整张重搭（几千个方块、一棵树十几团叶子）要卡一下。走到没有 3D 的图上也只是藏起来；
## 换成 2D、自动模式测出太卡，才真拆掉腾内存
func show_scene(sc: Dictionary) -> void:
	var id := str(sc.get("id", ""))
	if not supports(id):
		if want_3d():
			_hide_set()
		else:
			_clear()
		visible = false
		set_process(false)
		root3d.process_mode = Node.PROCESS_MODE_DISABLED  # 看不见的时候人偶也别每帧摆姿势
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		soft_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	visible = true
	set_process(true)
	root3d.process_mode = Node.PROCESS_MODE_INHERIT
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	soft_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var floors: Array = sc.get("floors", [760])
	ground_y = float(floors[-1])
	if id != scene_id or set3d == null:
		_hide_set()
		scene_id = id
		set3d = _sets.get(id)
		if set3d == null or not is_instance_valid(set3d):
			set3d = builder(id).new()
			set3d.stage = self
			root3d.add_child(set3d)
			set3d.build(sc, look, season)
			_sets[id] = set3d
			# 刚搭了一张新图（头一回编它的 shader、建阴影图），这几秒不算：出生在楼里，一开局下楼正撞上测速窗口，
			# 搭街那几帧几百毫秒就能把平均拉过线、退回 2D 还记进设置
			if not _watched:
				_restart_watch()
		_recent.erase(id)
		_recent.append(id)
		while _recent.size() > KEEP_SETS:
			var old: String = _recent.pop_front()
			if _sets.has(old) and is_instance_valid(_sets[old]):
				(_sets[old] as Node).queue_free()
			_sets.erase(old)
		_lamps = set3d.lamps if "lamps" in set3d else []
		# 藏着的时候年代、季节可能变过：拿出来先对一遍
		if set3d.has_method("set_look"):
			set3d.set_look(look)
		if set3d.has_method("set_season"):
			set3d.set_season(season)
	set3d.visible = true
	_apply_time()
	_apply_season()
	# 当场就把镜头、人摆到位：不然头一帧（头一回还要编译 shader，卡好一会儿）用的是上一张图/原点的镜头，
	# 满屏灰地、看不见人，出口牌悬在半空
	if world != null:
		_sync_camera()
		_sync_actors(0.0)


## 2D 的雨雪不该落进去的框（世界坐标像素）：只有敞着前脸的屋里（set3d.open_dry，学校教室剖面、车棚）。
## 屋里的盒子按 Z = 0 面换算（前脸离那个面不到半米，差几个像素）
func weather_mask() -> Array:
	var out: Array = []
	if set3d == null or not ("open_dry" in set3d):
		return out
	for i in set3d.open_dry:
		var lo: Vector3 = set3d._dry_lo[i]
		var hi: Vector3 = set3d._dry_hi[i]
		out.append(Rect2(lo.x * 100.0, ground_y - hi.y * 100.0, (hi.x - lo.x) * 100.0, (hi.y - lo.y) * 100.0))
	return out


## 眼前这张图收起来（留着下回用），街坊路人拆掉（下张图的人不一样）
func _hide_set() -> void:
	if set3d != null and is_instance_valid(set3d):
		set3d.visible = false
	set3d = null
	scene_id = ""
	_lamps = []
	_free_folks()


## 全拆：换成 2D、自动模式退回 2D
func _clear() -> void:
	for s in _sets.values():
		if is_instance_valid(s):
			(s as Node).queue_free()
	_sets.clear()
	_recent.clear()
	set3d = null
	scene_id = ""
	_lamps = []  # 路灯跟着 set3d 一起拆了；留着的话换图/退回 2D 以后 _apply_lamps 每帧碰已释放的灯
	_free_folks()


func _free_folks() -> void:
	for f in folk_figs.values():
		f.queue_free()
	folk_figs.clear()


## 年代（街上的店招、空调、防盗窗）
func set_look(p_look: String) -> void:
	look = p_look
	if set3d != null and set3d.has_method("set_look"):
		set3d.set_look(look)


## p_weather：这张图上正下着的（屋里的图是 ""，天不阴）；p_today：外头今天下的（楼里那张图下雪天楼顶、楼下照样积满）
func set_season(p_season: String, p_weather: String, p_today := "") -> void:
	season = p_season
	weather = p_weather
	today = p_today
	_apply_season()


## 积雪多厚（g_snow）：这张图上或外头今天下雪就积满，不下的冬天一层薄雪
func snow_cover() -> float:
	return 1.0 if "snow" in [weather, today] else (0.35 if season == "winter" else 0.0)


func _apply_season() -> void:
	RenderingServer.global_shader_parameter_set("g_wet", 1.0 if weather == "rain" else 0.0)
	RenderingServer.global_shader_parameter_set("g_snow", snow_cover())
	if set3d != null and set3d.has_method("set_season"):
		set3d.set_season(season)
	_apply_time()


## 时钟：太阳从左边（东）升起、右边落下；傍晚暖、夜里月光冷，路灯、亮窗、店里的灯一盏盏亮
func set_time(p_minute: float, p_night: float) -> void:
	minute = p_minute
	night = p_night
	_apply_time()


func _apply_time() -> void:
	if sun == null:
		return
	var t := clampf((minute - 330.0) / (1170.0 - 330.0), 0.0, 1.0)  # 5:30 日出 ~ 19:30 日落
	var elev := sin(t * PI)
	var warm := 1.0 - smoothstep(0.0, 0.34, elev)  # 太阳低：暖（晨曦或黄昏）
	var dawn := warm * (1.0 - smoothstep(0.18, 0.48, t))  # 晨曦：清透青蓝带桃金
	var dusk := warm * smoothstep(0.52, 0.82, t)          # 黄昏：粉玫瑰琥珀紫
	var rain := 1.0 if weather == "rain" else 0.0
	var snow := 1.0 if weather == "snow" else 0.0
	var overcast := maxf(rain * 0.8, snow * 0.6)
	# 白天的太阳：保持原有方向规律（确保清晨影子朝左拖，兼容 unit_world3d 测影断言）；夜里换成冷月光
	var day_dir := Vector3(-cos(t * PI) * 0.9, -maxf(0.12, elev * 0.95), -0.55).normalized()
	var moon_dir := Vector3(0.45, -0.8, -0.4).normalized()
	var dir := day_dir.lerp(moon_dir, night).normalized()
	sun.look_at_from_position(Vector3.ZERO, dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.BACK)
	# 天空与水面可见方向的太阳/月亮（落在镜头前方的 -Z 半球，让云边、日晕与水面星芒自然入画）
	var sky_day_sun := Vector3(-day_dir.x, -day_dir.y * 0.78, -0.64).normalized()
	var sky_moon_sun := Vector3(-moon_dir.x, -moon_dir.y * 0.65, -0.72).normalized()
	sun_dir = sky_day_sun.lerp(sky_moon_sun, night).normalized()

	var day_col := Color(1.0, 0.97, 0.91).lerp(Color(1.0, 0.82, 0.64), dawn).lerp(Color(1.0, 0.64, 0.40), dusk)
	sun.light_color = day_col.lerp(Color(0.58, 0.68, 0.98), night)
	sun.light_energy = lerpf(lerpf(2.25, 1.42, warm) * (1.0 - overcast * 0.68), 0.20, night)
	sun.shadow_opacity = lerpf(0.96, 0.52, maxf(overcast, night))

	fill.light_color = Color(1.0, 0.95, 0.90).lerp(Color(0.92, 0.90, 0.98), overcast * 0.4).lerp(Color(0.94, 0.88, 0.84), night)
	fill.light_energy = lerpf(lerpf(0.24, 0.54, overcast * 0.62), 0.38, night)

	# 轮廓光：从人背后与太阳相反侧斜上方打过来，手办角色和日漫绘景自然融合
	var rim_x := -signf(day_dir.x) if absf(day_dir.x) > 0.05 else 1.0
	var rim_dir := Vector3(rim_x * 0.55, -0.42, 0.72).normalized()
	rim.look_at_from_position(Vector3.ZERO, rim_dir, Vector3.UP)
	rim.light_color = Color(1.0, 0.96, 0.90).lerp(Color(1.0, 0.84, 0.68), dawn).lerp(Color(1.0, 0.70, 0.48), dusk).lerp(Color(0.64, 0.76, 1.0), night)
	rim.light_energy = lerpf(lerpf(0.58, 0.82, warm), 0.46, night) * (1.0 - overcast * 0.42)

	# 分时段日漫色表：晴午钴蓝白云 / 晨曦清透青蓝 / 黄昏粉玫瑰琥珀紫 / 深蓝星夜
	var top := Color(0.16, 0.42, 0.86).lerp(Color(0.20, 0.44, 0.78), dawn).lerp(Color(0.22, 0.24, 0.56), dusk)
	var mid := Color(0.42, 0.68, 0.95).lerp(Color(0.52, 0.72, 0.88), dawn).lerp(Color(0.66, 0.44, 0.62), dusk)
	var hor := Color(0.84, 0.93, 0.99).lerp(Color(1.0, 0.84, 0.72), dawn).lerp(Color(1.0, 0.62, 0.40), dusk)
	var c_lit := Color(1.0, 0.99, 0.97).lerp(Color(1.0, 0.90, 0.82), dawn).lerp(Color(1.0, 0.78, 0.58), dusk)
	var c_shd := Color(0.62, 0.73, 0.90).lerp(Color(0.56, 0.64, 0.82), dawn).lerp(Color(0.46, 0.34, 0.52), dusk)
	var cloud_amt := 0.52

	# 四季微调（晴朗白天叠加，保持天津四季辨识度）
	var season_k := (1.0 - night) * (1.0 - overcast)
	match season:
		"spring":
			hor = hor.lerp(Color(0.95, 0.90, 0.93), 0.18 * season_k)
			c_lit = c_lit.lerp(Color(1.0, 0.96, 0.97), 0.2 * season_k)
		"summer":
			top = top.lerp(Color(0.12, 0.38, 0.88), 0.22 * season_k)
			mid = mid.lerp(Color(0.36, 0.66, 0.96), 0.16 * season_k)
			cloud_amt += 0.10 * season_k
		"autumn":
			hor = hor.lerp(Color(0.96, 0.88, 0.78), 0.18 * season_k)
			mid = mid.lerp(Color(0.48, 0.66, 0.88), 0.14 * season_k)
			cloud_amt -= 0.08 * season_k
		"winter":
			top = top.lerp(Color(0.28, 0.48, 0.76), 0.22 * season_k)
			hor = hor.lerp(Color(0.84, 0.90, 0.95), 0.20 * season_k)
			cloud_amt -= 0.06 * season_k

	# 夜晚过渡到深蓝星夜
	top = top.lerp(Color(0.025, 0.045, 0.12), night)
	mid = mid.lerp(Color(0.06, 0.09, 0.20), night)
	hor = hor.lerp(Color(0.13, 0.16, 0.30), night)
	c_lit = c_lit.lerp(Color(0.26, 0.32, 0.48), night)
	c_shd = c_shd.lerp(Color(0.08, 0.10, 0.19), night)
	cloud_amt = lerpf(cloud_amt, 0.34, night)

	# 阴雨/落雪：柔灰蓝（非死灰）
	var ov_top := Color(0.36, 0.42, 0.52).lerp(Color(0.05, 0.07, 0.13), night)
	var ov_mid := Color(0.50, 0.56, 0.65).lerp(Color(0.08, 0.10, 0.17), night)
	var ov_hor := Color(0.66, 0.71, 0.77).lerp(Color(0.11, 0.13, 0.21), night)
	top = top.lerp(ov_top, overcast)
	mid = mid.lerp(ov_mid, overcast)
	hor = hor.lerp(ov_hor, overcast)
	c_lit = c_lit.lerp(ov_hor, overcast * 0.85)
	c_shd = c_shd.lerp(ov_top.darkened(0.08), overcast * 0.85)
	cloud_amt = lerpf(cloud_amt, 0.90, overcast)

	# 保留并持续同步 ProceduralSkyMaterial（river3d.gd 直接读取 sky.sky_top_color / sky_horizon_color）
	sky_top_col = top
	sky_hor_col = hor
	if sky != null:
		sky.sky_top_color = top
		sky.sky_horizon_color = hor
		sky.ground_horizon_color = hor.darkened(0.2)
		sky.ground_bottom_color = hor.darkened(0.6)
		sky.sun_angle_max = 8.0 if night < 0.5 else 2.0
		sky.sky_energy_multiplier = lerpf(1.0, 0.5, night)

	# 同步日漫程序化天空着色器
	if sky_mat != null:
		var glow_col := Color(1.0, 0.93, 0.80).lerp(Color(1.0, 0.80, 0.58), dawn).lerp(Color(1.0, 0.68, 0.42), dusk)
		sky_mat.set_shader_parameter("zenith", top)
		sky_mat.set_shader_parameter("mid", mid)
		sky_mat.set_shader_parameter("horizon", hor)
		sky_mat.set_shader_parameter("glow", glow_col)
		sky_mat.set_shader_parameter("sun_dir", sun_dir)
		sky_mat.set_shader_parameter("sun_cos", lerpf(0.9995, 0.99925, warm))
		sky_mat.set_shader_parameter("glow_k", (1.0 - night) * (1.0 - overcast * 0.88))
		sky_mat.set_shader_parameter("cloud_col", c_lit)
		sky_mat.set_shader_parameter("cloud_shadow", c_shd)
		sky_mat.set_shader_parameter("cloud_amt", clampf(cloud_amt, 0.0, 1.0))
		sky_mat.set_shader_parameter("night_k", night)
		sky_mat.set_shader_parameter("time_s", _sky_time)

	env.ambient_light_energy = lerpf(lerpf(0.54, 0.44, warm), 0.30, night) * (1.0 + overcast * 0.45)
	env.fog_light_color = hor.lerp(mid, 0.22).lerp(Color(0.09, 0.11, 0.20), night * 0.55)
	env.fog_density = 0.0028 + overcast * 0.009
	env.tonemap_exposure = lerpf(0.96, 1.18, night)
	RenderingServer.global_shader_parameter_set("g_night", clampf(night * 1.15 + warm * 0.25 * (1.0 - night) + overcast * 0.2, 0.0, 1.0))
	_lamp_on = clampf((night - 0.15) / 0.45 + overcast * 0.4, 0.0, 1.0)
	_apply_lamps()
	if post != null:
		var gain_day := Color(1.0, 0.99, 0.96).lerp(Color(1.02, 0.98, 0.94), dawn).lerp(Color(1.05, 0.94, 0.87), dusk)
		post.set_shader_parameter("gain", gain_day.lerp(Color(0.91, 0.95, 1.07), night))
		post.set_shader_parameter("lift", Color(0.007, 0.005, 0.012).lerp(Color(0.002, 0.009, 0.026), night))
		post.set_shader_parameter("saturation", lerpf(1.08, 0.94, night) * (1.0 - overcast * 0.18))
		post.set_shader_parameter("bloom", lerpf(0.14, 0.40, night))
		post.set_shader_parameter("bloom_cut", lerpf(0.90, 0.62, night))
		post.set_shader_parameter("grain", lerpf(0.024, 0.028, night))


func _process(delta: float) -> void:
	if world == null or set3d == null:
		return
	_watch(delta)
	if set3d == null:  # 刚测出太卡、退回了 2D（fell_back 里已经把 3D 拆了）
		return
	_sky_time += delta
	if sky_mat != null:
		sky_mat.set_shader_parameter("time_s", _sky_time)
	_sync_camera()
	_sync_actors(delta)
	_bakes_left = LITE_BAKES_PER_FRAME
	_sync_folks()
	if set3d.has_method("tick"):
		set3d.tick(delta, cam.global_position.x)
	_apply_lamps()


func _apply_lamps() -> void:
	for l in _lamps:
		if not is_instance_valid(l[0]):
			continue
		var light: Light3D = l[0]
		var on := maxf(_lamp_on, float(light.get_meta("day", 0.0))) * float(l[1])
		light.visible = on > 0.02
		light.light_energy = on * float(light.get_meta("energy", 1.6))


## 2D 镜头看到的世界矩形 → 3D 相机（Z = 0 的面上逐像素重合）
func _sync_camera() -> void:
	var c2: Camera2D = world.camera
	if c2 == null:
		return
	var center: Vector2 = c2.get_screen_center_position()
	var view: Vector2 = world.get_viewport_rect().size / c2.zoom
	var h := view.y / 100.0
	var cx := center.x / 100.0
	var cy := (ground_y - center.y) / 100.0
	cam.position = Vector3(cx, cy + LIFT, DIST)
	cam.rotation = Vector3.ZERO
	cam.size = h * NEAR / DIST
	cam.frustum_offset = Vector2(0.0, -LIFT * NEAR / DIST)
	# 移轴对准自己站的那一层（楼里两层：在楼顶就对楼顶）
	var me = world.me() if world.has_method("me") else null
	var feet_y: float = me.position.y if me != null else ground_y
	post.set_shader_parameter("focus_y", focus_line(feet_y, center.y, view.y))


## 移轴对准的那条线在屏幕上的高度（0 顶 1 底）：人身子的正中（地面往上半个大人），人比身后的墙清楚
static func focus_line(ground: float, center_y: float, view_y: float) -> float:
	var feet := (ground - center_y) / view_y + 0.5
	var body := 75.0 * FIG_SCALE / view_y
	return clampf(feet - body, 0.2, 0.9)


## 世界坐标（2D 像素）→ 3D
func to3d(p: Vector2, z := 0.0) -> Vector3:
	return Vector3(p.x / 100.0, (ground_y - p.y) / 100.0, z)


func _is_under_cover(pos: Vector3) -> bool:
	if scene_id in INDOOR_SETS:
		return true
	if set3d == null or not ("_dry_lo" in set3d) or not ("_dry_hi" in set3d):
		return false
	var los: PackedVector3Array = set3d._dry_lo
	var his: PackedVector3Array = set3d._dry_hi
	var n := mini(los.size(), his.size())
	# 人站在 Z = 0，敞口雨棚/教室常把防雨盒放在 Z < 0 一侧：Z 方向略放宽到 +0.6m
	for i in n:
		var lo: Vector3 = los[i]
		var hi: Vector3 = his[i]
		if pos.x >= lo.x and pos.x <= hi.x and pos.y + 0.25 >= lo.y and pos.y + 0.25 <= hi.y and pos.z >= lo.z - 0.2 and pos.z <= hi.z + 0.6:
			return true
	return false


func _sync_actors(_delta: float) -> void:
	var raining := weather == "rain"
	for r in world.actors:
		var a = world.actors[r]
		var f: Node3D = figures.get(r)
		if f == null or f.stage != a.stage:
			if f != null:
				f.queue_free()
			f = Figure.new()
			root3d.add_child(f)
			f.scale = Vector3.ONE * FIG_SCALE
			f.build(r, a.stage)
			figures[r] = f
		f.visible = a.visible
		f.position = to3d(a.position, 0.0 if r == world.my_role else -0.08)
		f.walking = a.walking
		f.phase = fmod(a._phase / 8.0, 1.0)
		f.dir = -1 if a._dir == 3 else 1
		f.face_to = 0 if a.face_to == 0 else (1 if a.face_to == 2 else -1)
		var lp: String = a._loop
		if f.loop != lp:
			f.loop_t = 0.0
		f.loop = lp
		if f.emote != a._emote:
			f.emote_t = 0.0
		f.emote = a._emote
		f.asleep = a.asleep
		f.umbrella = raining and not a.asleep and not _is_under_cover(f.position)
		var look_p := 0.0
		if not a.walking and lp == "" and not a.asleep and a.visible:
			var other_r := "mei" if r == "qing" else "qing"
			if world.actors.has(other_r):
				var other = world.actors[other_r]
				if other.visible and absf(a.position.y - other.position.y) < 90.0:
					var dx: float = other.position.x - a.position.x
					if absf(dx) > 12.0 and absf(dx) < 280.0:
						look_p = clampf(dx / 90.0, -1.0, 1.0) * (1.0 - clampf((absf(dx) - 140.0) / 160.0, 0.0, 0.6))
		f.look_partner = look_p
		if lp == "pass":
			f.pass_phase = a._pass_phase()
	_sync_ball()


## 两人对踢：球从出脚的人脚边滚到另一个人脚边（和 actor._draw_pass 一个算法）
func _sync_ball() -> void:
	var lead = null
	for a in world.actors.values():
		if a.pass_lead and a._loop == "pass" and a.pass_with != null and a.visible:
			lead = a
	_ball.visible = lead != null
	if lead == null:
		return
	var other = lead.pass_with
	var u := fmod(lead.pass_clock / lead.PASS_PERIOD, 1.0)
	var f := fmod(u * 2.0, 1.0)
	var mine := u < 0.5
	var h: float = lead._height() / 100.0
	var reach := h * 0.2
	var s := signf(other.position.x - lead.position.x)
	var a3 := to3d(lead.position) + Vector3(s * reach, 0, 0.12)
	var b3 := to3d(other.position) + Vector3(-s * reach, 0, 0.12)
	var from := a3 if mine else b3
	var to := b3 if mine else a3
	var e := 1.0 - pow(1.0 - f, 1.7)
	var p := from.lerp(to, e)
	var r := 0.085 * h / 1.7 + 0.015
	p.y += r + absf(sin(f * PI * 2.0)) * (1.0 - f) * h * 0.09
	_ball.position = p
	_ball.scale = Vector3.ONE * (r / 0.1)
	_ball.rotation.z = -(p.x - from.x) / r


## 街坊、路人：2D 那边照旧管谁在、干活还是歇着、往哪边让；这里只换成 3D 小人
func _sync_folks() -> void:
	var street = world.street
	if street == null:
		return
	var mains: Array = []
	for r in figures:
		var mf: Node3D = figures[r]
		if is_instance_valid(mf) and mf.visible:
			mains.append(mf.position.x)
	if mains.is_empty():
		mains.append(cam.position.x)
	var shadow := _shadow_dir()
	var live := {}
	var nodes: Array = []
	nodes.append_array(street._people)
	nodes.append_array(street._walkers)
	for n in nodes:
		if not is_instance_valid(n):
			continue
		live[n] = true
		var f: Node3D = folk_figs.get(n)
		if f == null:
			f = Figure.new()
			root3d.add_child(f)
			f.scale = Vector3.ONE * FIG_SCALE
			var lk := _folk_look(n)
			var st := "young"
			if "speed" in n:
				var kinds: Array = street._index.get("walkers", [])
				var kind := str(kinds[n._row]) if n._row < kinds.size() else ""
				if kind == "kid":
					st = "childhood"
					lk["height"] = 1.15
					lk["head"] = 0.15
				elif kind.contains("old") or bool(lk.get("old", false)):
					st = "old"
					lk["hair"] = "boy_old" if not lk.girl else "bun_grey"
					lk.erase("hair_col")
			if st == "young" and bool(lk.get("old", false)):
				st = "old"  # 摆摊、坐着的老街坊：脸也是老人的（眼睛细、眼尾有纹）
			f.build("folk", st, lk)
			f.set_meta("work", "busy")
			folk_figs[n] = f
		var x: float = n.position.x
		var walker: bool = "speed" in n
		var walking := false
		var dir := 1
		var z := -0.4
		if "_sprite" in n and n._sprite != null and not walker:
			x += n._sprite.position.x
		if walker:
			walking = float(n._pause) <= 0.0
			dir = 1 if float(n.speed) > 0.0 else -1
			f.phase = fmod(float(n._phase) / 8.0, 1.0)
			# 后道、前道都走在人跟前那一溜空地上（z 0.4~1.1）：人身后 -1.15~-0.23 摆满了摊子、桌凳、冰柜、
			# 邮筒、树，原来后道放在 -0.75 正好从这些东西里头穿过去；再往前是路灯杆（1.14 起）
			z = 0.6 if n.position.y < ground_y else 0.92
			# 两道只隔三十来厘米：后道的人偶小一号（和 2D 里一样），迎面对穿时肩膀不打架，也读得出前后
			f.scale = Vector3.ONE * FIG_SCALE * (0.9 if n.position.y < ground_y else 1.0)
		elif "_flip" in n:
			dir = -1 if n._flip else 1
		f.position = to3d(Vector2(x, ground_y), z)
		f.walking = walking
		f.dir = dir
		var working: bool = bool(n.get("_working")) if "_working" in n else false
		var want := str(f.get_meta("work", "busy")) if working else ""
		if f.loop != want:
			f.loop_t = 0.0
		f.loop = want
		_folk_lod(f, n.visible, mains, shadow)
	for n in folk_figs.keys():
		if not live.has(n):
			folk_figs[n].queue_free()
			folk_figs.erase(n)


## 人多的镜头（校门口、楼道、街上）大半的开销在小人身上：一个手办二十来节、每节一圈描边、再进一遍阴影图。
## 街坊、路人照远近分三档（主角不动）：
##   跟主角隔得近（LOD_NEAR 以内）：手办原样；
##   离主角远（过了 LOD_FAR；中间那一截保持原样，不在人跟前来回换）、或者人在镜头外只有影子落进来：低模（figure3d.set_lite，
##     还是那些网格和勾线，并成几块，只丢了布的细织纹和下摆缝线，远处看不出来）；
##   出了镜头、影子也落不进镜头：整个藏起来，不进阴影图、不摆姿势。
## folk_lod 关掉就全是手办（性能探针对比用）。
var folk_lod := true
## 头一回换低模要现并一次（约 0.8 个人偶的搭建时间，在主线程上）：一帧最多并这么多个，轮不上的先照旧用全模，
## 不然一进图、一群路人进画面，几个人同一帧一起并，手机上卡一下
const LITE_BAKES_PER_FRAME := 1
var _bakes_left := LITE_BAKES_PER_FRAME
const LOD_NEAR := 2.5   ## 米（默认镜头一米一百六十像素：两米半是小半个屏幕）
const LOD_FAR := 3.5
const CULL_PAD := 0.9   ## 镜头框外再留这么宽（米）才算出了镜头：半个身子、伸出去的胳膊还在框里


func _folk_lod(f: Node3D, shown: bool, mains: Array, shadow: Vector2) -> void:
	if not folk_lod:
		if f.lite:
			f.set_lite(false)
		f.visible = shown
		f.set_process(true)
		return
	var x := f.position.x
	var fr := _frame_x(f.position.z)
	var on_screen := x > fr.x - CULL_PAD and x < fr.y + CULL_PAD
	var reach := on_screen
	if not reach and shadow != Vector2.ZERO:
		# 影子从脚底拖到影子尖：这一截落没落进镜头（影子往后墙那边去，那儿镜头框更宽，按影子尖的深度量）
		var h: float = f.height * f.scale.y + 0.15
		var tip := x + shadow.x * h
		var fb := _frame_x(f.position.z + shadow.y * h)
		reach = maxf(x, tip) > fb.x - CULL_PAD and minf(x, tip) < fb.y + CULL_PAD
	shown = shown and reach
	f.visible = shown
	f.set_process(shown)  # 藏着的不摆姿势；再露面前姿势还是走之前的，几帧就追上（那时还在框外）
	if not shown:
		return
	var near := INF
	for mx in mains:
		near = minf(near, absf(x - float(mx)))
	if not on_screen:
		if not f.lite:
			_to_lite(f)  # 只有影子在镜头里：低模的影子和手办一模一样
	elif f.lite and near < LOD_NEAR:
		f.set_lite(false)
	elif not f.lite and near > LOD_FAR:
		_to_lite(f)


## 换低模：并过的直接换；没并过的这一帧还有名额才并，没名额就下帧再说（先照旧全模）
func _to_lite(f: Node3D) -> void:
	if not f.lite_ready():
		if _bakes_left <= 0:
			return
		_bakes_left -= 1
	f.set_lite(true)


## 镜头框在 Z = z 那个面上的左右边（世界 x，米）
func _frame_x(z: float) -> Vector2:
	var aspect := float(vp.size.x) / maxf(1.0, float(vp.size.y))
	var half := cam.size * 0.5 * aspect * maxf(cam.position.z - z, NEAR) / NEAR
	return Vector2(cam.position.x - half, cam.position.x + half)


## 太阳（夜里是月光）的影子往哪拖：人每高 1 米，影子尖在地上挪 (x, z) 米；太阳贴着地平线时按 6 倍封顶
func _shadow_dir() -> Vector2:
	if sun == null or not sun.shadow_enabled or not sun.visible:
		return Vector2.ZERO
	var d := -(sun.global_transform if sun.is_inside_tree() else sun.transform).basis.z
	if d.y > -0.02:
		return Vector2.ZERO
	var v := Vector2(d.x, d.z) / -d.y
	return v.limit_length(6.0)


## 街坊长什么样：按 id 挑一套（衣服颜色、身高、胖瘦、发型）；行当决定手上干什么
func _folk_look(n: Node) -> Dictionary:
	var id := str(n.get("id")) if "id" in n else str(n.get_instance_id())
	var h := hash(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = h
	var tops := ["#5A6B7D", "#8C5A44", "#3F5E52", "#B9A27A", "#6E4E66", "#2F3E55", "#C8B79A", "#7A7F5A", "#4B4A55"]
	var bottoms := ["#2F3340", "#4A4038", "#3C4A5C", "#5A5248", "#262A33"]
	var girl := rng.randf() < 0.45
	var old := rng.randf() < 0.3
	var lk := {
		"top": tops[rng.randi() % tops.size()], "bottom": bottoms[rng.randi() % bottoms.size()],
		"sleeve": 1.0 if rng.randf() < 0.7 else 0.5, "legs": 1.0,
		"shoes": ["#2B2724", "#4A3328", "#5B5E63"][rng.randi() % 3], "shoe2": "#1E1B19",
		"height": rng.randf_range(1.55, 1.78) - (0.08 if girl else 0.0) - (0.05 if old else 0.0),
		"head": 0.132, "build": rng.randf_range(0.95, 1.12), "girl": girl, "old": old,
		"hair": (["bun_grey", "bob"] if old else ["bob", "bun", "ponytail"])[rng.randi() % 2] if girl else (["boy_old", "boy_short"][0 if old else 1]),
		# 日漫的肤色：浅、偏暖，人和人之间差一点
		"skin": Color(1.0, 0.88, 0.8).lerp(Color(0.93, 0.76, 0.64), rng.randf()).to_html(),
	}
	if old and not girl:
		lk["hair"] = "boy_old"
	if not old:
		# 头发：黑、深棕、栗色几种
		var hairs := ["#2A2328", "#3B2A26", "#4A3428", "#24232E", "#5A3B2C"]
		lk["hair_col"] = hairs[rng.randi() % hairs.size()]
	return lk


## 截图、对比用：画面里有没有 3D
func active() -> bool:
	return visible and set3d != null
