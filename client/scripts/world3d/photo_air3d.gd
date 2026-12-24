extends Node3D
## 拍照时下的雨、雪、飘的花瓣柳絮落叶。平时那一层（world/weather.gd）是跟 2D 画面对齐的，镜头一转就不对了；
## 这一层在 3D 里真的从镜头跟前落到远处：近的大、虚成一团光，远的是一层薄雾。
## 屋里外一起画的剖面图（stage3d.weather_mask 不空），只落在敞着的那一面跟前，不落进屋。

const DEEP := 13.0     ## 从镜头往里落多深（米）

var kind := ""
var _fresh := false
var _at := Vector3.ZERO
var _p: CPUParticles3D
static var _dots := {}


## 这会儿该下什么：借来的天气说了算；没雨没雪就看季节
static func kind_of(season: String, weather: String, indoor: bool) -> String:
	if indoor:
		return ""
	if weather in ["rain", "snow"]:
		return weather
	return {"spring": "petal", "autumn": "leaf"}.get(season, "") if weather == "" else ""


func fall(what: String) -> void:
	if what == kind:
		return
	kind = what
	if _p != null:
		_p.queue_free()
		_p = null
	if kind == "":
		return
	_p = CPUParticles3D.new()
	_p.local_coords = false
	_p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_p.extra_cull_margin = 100.0
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_receive_shadows = true
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA   # 贴着镜头的那几片会糊成一大团白，挡住脸
	m.distance_fade_min_distance = 0.7
	m.distance_fade_max_distance = 2.4
	var q := QuadMesh.new()
	match kind:
		"rain":
			_p.amount = 1900
			_p.lifetime = 0.9
			_p.direction = Vector3(-0.10, -1.0, 0.0)
			_p.spread = 1.0
			_p.gravity = Vector3.ZERO
			_p.initial_velocity_min = 8.5
			_p.initial_velocity_max = 10.5
			q.size = Vector2(0.010, 0.46)
			m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
			m.albedo_texture = _dot("rain")
			_p.color = Color(0.88, 0.94, 1.0, 0.55)
			_p.scale_amount_min = 0.7
			_p.scale_amount_max = 1.3
		"snow":
			_p.amount = 1500
			_p.lifetime = 9.0
			_p.direction = Vector3(0.25, -1.0, 0.1)
			_p.spread = 22.0
			_p.gravity = Vector3(0.0, -0.05, 0.0)
			_p.initial_velocity_min = 0.45
			_p.initial_velocity_max = 0.95
			_p.tangential_accel_min = -0.06
			_p.tangential_accel_max = 0.06
			q.size = Vector2.ONE * 0.05
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			m.albedo_texture = _dot("snow")
			_p.color = Color(1, 1, 1, 0.95)
			_p.scale_amount_min = 0.45
			_p.scale_amount_max = 1.25
		"petal", "leaf":
			_p.amount = 46 if kind == "petal" else 34
			_p.lifetime = 12.0
			_p.direction = Vector3(1.0, -0.5, 0.15)
			_p.spread = 24.0
			_p.gravity = Vector3(0.02, -0.05, 0.0)
			_p.initial_velocity_min = 0.35
			_p.initial_velocity_max = 0.8
			_p.angle_min = 0.0
			_p.angle_max = 360.0
			_p.angular_velocity_min = -110.0
			_p.angular_velocity_max = 110.0
			q.size = Vector2(0.045, 0.032) if kind == "petal" else Vector2(0.085, 0.05)
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			m.albedo_texture = _dot("petal")
			var ramp := Gradient.new()
			ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
			ramp.colors = PackedColorArray([Color("#fff4f3"), Color("#ffd3da"), Color("#f7a9b8")] if kind == "petal" else [Color("#f2c14b"), Color("#e08a34"), Color("#b8442f")])
			_p.color_initial_ramp = ramp
			_p.scale_amount_min = 0.7
			_p.scale_amount_max = 1.2
	q.material = m
	_p.mesh = q
	_p.preprocess = _p.lifetime   # 摆好位置再进树（follow）：先空跑的那一轮是在哪儿撒的，就落在哪儿


## 跟着镜头走：盒子罩住镜头跟前到 DEEP 米。shut 是屋里外一起画的图，只在 Z = 0 往镜头这边落
func follow(cam: Camera3D, shut: bool, night: float) -> void:
	if _p == null:
		return
	if not _p.is_inside_tree():
		add_child(_p)
		_fresh = true
	var ahead := -cam.global_basis.z
	ahead.y = 0.0
	var mid := cam.global_position + ahead.normalized() * (DEEP * 0.5 + 1.6)   # 贴着镜头的一片能挡住半张脸，让开一点
	var half := Vector3(5.2, 0.4, DEEP * 0.5)
	if shut:
		var far := 0.35
		var near := cam.global_position.z - 0.2
		mid.z = (far + near) * 0.5
		half.z = maxf((near - far) * 0.5, 0.2)
	var top := maxf(cam.global_position.y + 3.2, 4.6)
	if kind in ["petal", "leaf"]:
		half.y = 2.4
		top = 2.6
	elif kind == "rain":
		half.y = 1.5
		top += 1.5
	_p.global_position = Vector3(mid.x, top, mid.z)
	_p.emission_box_extents = half
	# 镜头一下子挪远了（换地方、换焦段）：重新撒满，别等它慢慢落过来
	if _fresh or _p.global_position.distance_to(_at) > 6.0:
		_fresh = false
		_at = _p.global_position
		_p.restart()
	# 不受光的料：天黑了自己暗下去，不然满天萤火虫
	(_p.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = Color.WHITE.lerp(Color("#8d97c4"), night * (0.55 if kind in ["snow", "rain"] else 0.8))


## 现画的小图：雨是一道两头虚的丝，雪是软球，花瓣和叶子是一头尖的一片
static func _dot(what: String) -> Texture2D:
	if _dots.has(what):
		return _dots[what]
	var size := Vector2i(8, 64) if what == "rain" else Vector2i(48, 48)
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var u := (x + 0.5) / size.x * 2.0 - 1.0
			var v := (y + 0.5) / size.y * 2.0 - 1.0
			var a := 0.0
			var lit := 1.0
			match what:
				"rain":
					a = (1.0 - absf(u)) * pow(1.0 - absf(v), 0.7)
				"snow":
					a = pow(clampf(1.0 - sqrt(u * u + v * v), 0.0, 1.0), 0.8) * 1.4
				_:
					var wide := 0.62 * sqrt(clampf(1.0 - u * u, 0.0, 1.0)) * (0.75 + 0.35 * u)
					a = clampf((wide - absf(v)) * 14.0, 0.0, 1.0)
					lit = 0.86 + 0.14 * clampf(v * 3.0 + 0.5, 0.0, 1.0) - 0.10 * (1.0 - clampf(absf(v) * 20.0, 0.0, 1.0))
			img.set_pixel(x, y, Color(lit, lit, lit, clampf(a, 0.0, 1.0)))
	img.generate_mipmaps()
	_dots[what] = ImageTexture.create_from_image(img)
	return _dots[what]
