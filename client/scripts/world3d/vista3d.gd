extends "res://scripts/world3d/place3d.gd"
## 看风景的图共用的底子（长城 wall3d、雪乡……）：烘好的远山（art3d/vista，tools/art/build_vista.gd）、云海，颜色跟着钟点和季节走。

const LAND := preload("res://shaders/3d/vista_land.gdshader")
const CLOUD := preload("res://shaders/3d/vista_cloud.gdshader")
const FLAME := preload("res://shaders/3d/flame.gdshader")
## 一季一套山色：[叶一, 叶二, 叶三, 成片的那种颜色, 有几成]
const HILLS := {
	"spring": ["#5c8a42", "#8bb04e", "#3f6b42", "#f7b9c6", 0.42],
	"summer": ["#2f7040", "#5a9a42", "#22553c", "#8dbb4a", 0.24],
	"autumn": ["#c98224", "#e6b43a", "#7a6a30", "#c93a22", 0.50],
	"winter": ["#6d675c", "#857a68", "#4e5a50", "#9c907c", 0.15],
}

static var _nz: Texture2D
var _land: ShaderMaterial
var _land_wet: ShaderMaterial  ## 翻在水里那份山的料
var _clouds: Array = []        ## 云海的料
## 烘 2D 底图时收起远山和云海（烘不进去，只剩几截断的）：2D 那边另有远景条
var parked := false:
	set(v):
		parked = v
		for n in ["hills", "clouds", "far", "far_in_water", "grove_pond", "grove_pond_in_water", "drift", "boat_in_water", "lamps", "lamps_in_water", "lamps_glow"]:
			var far := get_node_or_null(n)
			if far != null:
				(far as Node3D).visible = not v
		for c in get_children():   # 烟：一片一片拍会断
			var mi := c as MeshInstance3D
			if mi != null and mi.material_override is ShaderMaterial and (mi.material_override as ShaderMaterial).shader == VAPOR:
				mi.visible = not v
		var pond := get_node_or_null("pond") as MeshInstance3D
		if v and pond != null:   # 倒影一片一片拍会错开，2D 那边铺一层平的水色
			var flat := StandardMaterial3D.new()
			flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			flat.albedo_color = Color("#6f94a0")
			pond.material_override = flat
var _fire: Array = []          ## 火堆的灯：[灯, 本来多亮]
var _burn := 0.0
var thick_k := 1.0             ## 空气比平常厚几倍：山只是垫在后头的图（公园、乡下），要淡一点，不跟人抢
var night_wall := 0.0          ## 夜里远处那道城墙上的灯亮几成（天全黑时）


## 不是从这儿长出来的图（公园、乡下、海边）也要一片烘好的山：挂一个在它底下，换季、换钟点时那张图转告一声（set_season、air）
static func backdrop(root: Node3D, id: String) -> Node3D:
	var v := new()
	v.name = "backdrop"
	root.add_child(v)
	v.hills(id)
	return v


## 山的料上改一个数
func land(what: String, v: Variant) -> void:
	_land.set_shader_parameter(what, v)


## 远山：id 是 build_vista.gd 里那片山的名字
func hills(id: String) -> void:
	_land = ShaderMaterial.new()
	_land.shader = LAND
	var all := Node3D.new()
	all.name = "hills"
	add_child(all)
	var lib: MeshLibrary = load("res://art3d/vista/%s.res" % id)
	for i in lib.get_item_list():      # 竖着切成几条，镜头外的不画
		var mi := MeshInstance3D.new()
		mi.mesh = lib.get_item_mesh(i)
		mi.material_override = _land
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		all.add_child(mi)


## 山在水里也有一份：y 是水面。用自己的一份料，每次换钟点、换季从岸上那份抄
func hills_in_water(y: float) -> void:
	_land_wet = ShaderMaterial.new()
	_land_wet.shader = LAND
	var m := get_node("hills").duplicate() as Node3D
	m.name = "hills_in_water"
	m.transform = Transform3D(Basis.from_scale(Vector3(1, -1, 1)), Vector3(0, y * 2.0, 0))
	for c: GeometryInstance3D in m.get_children():
		c.material_override = _land_wet
	add_child(m)
	_land_wet.set_shader_parameter("flip", 1.0)
	_land_wet.set_shader_parameter("flip_at", y)


func _copy_to_wet() -> void:
	if _land_wet == null:
		return
	for u: Dictionary in LAND.get_shader_uniform_list():
		if not str(u.name).begins_with("flip"):
			var v: Variant = _land.get_shader_parameter(u.name)
			if v != null:
				_land_wet.set_shader_parameter(u.name, v)


## 云海：y 多高，铺在 x0..x1、z0（近）..z1（远）。cols × rows 格，近处密
func cloud_sea(y: float, x0: float, x1: float, z0: float, z1: float, cols: int, rows: int, look_of := {}) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in rows + 1:
		var v := pow(float(j) / rows, 1.6)
		for i in cols + 1:
			var u := float(i) / cols * 2.0 - 1.0
			st.add_vertex(Vector3(lerpf(x0, x1, 0.5) + signf(u) * pow(absf(u), 1.4) * (x1 - x0) * 0.5, y, lerpf(z0, z1, v)))
	for j in range(rows - 1, -1, -1):   # 先画远的，近的盖在上头
		for i in cols:
			var k := j * (cols + 1) + i
			for t in [k, k + 1, k + cols + 1, k + 1, k + cols + 2, k + cols + 1]:
				st.add_index(t)
	var m := ShaderMaterial.new()
	m.shader = CLOUD
	m.set_shader_parameter("nz", _noise())
	for key: String in look_of:
		m.set_shader_parameter(key, look_of[key])
	var mi := MeshInstance3D.new()
	mi.name = "clouds"
	mi.mesh = st.commit()
	mi.material_override = m
	mi.extra_cull_margin = 20.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_clouds.append(m)


static func _noise() -> Texture2D:
	if _nz == null:
		var f := FastNoiseLite.new()
		f.seed = 23
		f.noise_type = FastNoiseLite.TYPE_CELLULAR
		f.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		f.cellular_jitter = 0.9
		f.frequency = 0.022
		f.fractal_type = FastNoiseLite.FRACTAL_NONE
		# 离最近的团心多远，倒过来鼓成半球：一团团的积云。先算大的再缩小，法线才不起楞
		var img := f.get_seamless_image(512, 512, false, false, 0.2, true)
		img.convert(Image.FORMAT_RGBAH)
		img.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		img.generate_mipmaps()
		_nz = ImageTexture.create_from_image(img)
	return _nz


func set_season(season: String) -> void:
	super.set_season(season)
	if _land == null:
		return
	var h: Array = HILLS[season]
	for i in 3:
		_land.set_shader_parameter(["leaf_a", "leaf_b", "leaf_c"][i], Color(h[i]))
	_land.set_shader_parameter("bloom", Color(h[3]))
	_land.set_shader_parameter("bloom_k", float(h[4]))
	_copy_to_wet()


## stage3d 每次换钟点、换天气最后叫一声：把天光抄给远山和云
func air(st: Node) -> void:
	var sky: ShaderMaterial = st.sky
	var shade: Color = st.env.ambient_light_color
	var sun: Color = st.sun.light_color
	var e: float = st.sun.light_energy
	var key := Color(shade.r + sun.r * e, shade.g + sun.g * e, shade.b + sun.b * e)
	var to_sun: Vector3 = st.sun.global_basis.z if st.sun.is_inside_tree() else st.sun.basis.z
	var hor: Color = sky.get_shader_parameter("horizon")
	var mid: Color = sky.get_shader_parameter("mid")
	var disc: Color = sky.get_shader_parameter("disc_col")
	var night: float = st.night
	var gray := 1.0 if st.weather in ["rain", "snow", "cloudy"] else 0.0
	var glow := hor.lerp(disc, (0.65 if st.minute > 900.0 or st.minute < 480.0 else 0.35) * (1.0 - night * 0.7) * (1.0 - gray * 0.8))
	for m: ShaderMaterial in [_land] + _clouds:
		if m == null:
			continue
		m.set_shader_parameter("to_sun", to_sun)
		m.set_shader_parameter("sun_az", sky.get_shader_parameter("sun_dir"))
		m.set_shader_parameter("haze", hor)
		m.set_shader_parameter("glow", glow)
	if _land != null:
		_land.set_shader_parameter("key", key)
		_land.set_shader_parameter("shade", shade)
		_land.set_shader_parameter("haze_up", mid)
		_land.set_shader_parameter("thick", lerpf(0.0062, 0.015, gray) * thick_k)
		_land.set_shader_parameter("lit_wall", night_wall * clampf((night - 0.35) * 1.8, 0.0, 1.0))
		_copy_to_wet()
	for m: ShaderMaterial in _clouds:
		var lit: Color = sky.get_shader_parameter("cloud_col")
		var dark: Color = sky.get_shader_parameter("cloud_shadow")
		m.set_shader_parameter("lit_col", lit.lerp(key, 0.35 * (1.0 - night)))
		m.set_shader_parameter("dark_col", dark.lerp(hor, 0.18))
		m.set_shader_parameter("thick", lerpf(0.0095, 0.02, gray))


# ---------------------------------------------------------------- 篝火（雪乡、草原）

## 当中一堆火：几根架起来的木头，石头围一圈，两边各一根剖开的圆木当凳子
func hearth(at: Vector3, wood: Color, wood_end: Color) -> void:
	for i in 11:
		var a := TAU * i / 11.0
		ell(at + Vector3(cos(a) * 0.56, 0.06, sin(a) * 0.36), Vector3(0.13, 0.10, 0.11), Color("#7b7873").darkened(_rng.randf() * 0.2), 8, 6)
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		rod([at + Vector3(cos(a) * 0.40, 0.05, sin(a) * 0.26), at + Vector3(-cos(a) * 0.05, 0.62, -sin(a) * 0.04)], 0.055, Color("#4a2f22"), 6)
	for s: float in [-1.0, 1.0]:
		var c := at + Vector3(s * 1.55, 0, 0.35)
		rod([c + Vector3(-0.46, 0.22, 0), c + Vector3(0.46, 0.22, 0)], 0.20, wood, 10)
		for e: float in [-1.0, 1.0]:
			ell(c + Vector3(e * 0.46, 0.22, 0), Vector3(0.012, 0.19, 0.19), wood_end, 5, 10, "flat")
		b(c.x - 0.45, c.x + 0.45, 0.40, 0.44, c.z - 0.15, c.z + 0.15, wood_end.darkened(0.12))
	# 吊着的大茶壶
	rod([at + Vector3(-0.75, 0.0, -0.1), at + Vector3(0.0, 1.5, 0), at + Vector3(0.75, 0.0, -0.1)], 0.03, WOOD_D, 5)
	rod([at + Vector3(0, 1.48, 0), at + Vector3(0, 1.12, 0)], 0.01, IRON, 4)
	lathe(at + Vector3(0, 0.84, 0), [[0.09, 0.0], [0.15, 0.05], [0.14, 0.17], [0.06, 0.24], [0.02, 0.28]], Color("#4b4d52"), 12)


## 火苗，连着照人的两盏灯
func flames(at: Vector3) -> void:
	for f_at: Array in [[Vector3(-0.17, 0.05, 0.05), 0.46, 0.66], [Vector3(0.18, 0.05, 0.02), 0.44, 0.58], [Vector3(0.0, 0.03, 0.10), 0.62, 0.84]]:
		var q := QuadMesh.new()
		q.center_offset = Vector3(0, 0.5, 0)
		var m := ShaderMaterial.new()
		m.shader = FLAME
		m.set_shader_parameter("at", float(f_at[1]) * 3.7)
		var mi := MeshInstance3D.new()
		mi.name = "flame"
		mi.mesh = q
		mi.material_override = m
		mi.position = at + f_at[0]
		mi.scale = Vector3(f_at[1], f_at[2], 1.0)
		mi.custom_aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 1, 2))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	steam(at + Vector3(0.1, 0.95, -0.1), 2.0, 3)
	# 火照人：一盏低的、一盏托着脸的
	_add_lamp(at + Vector3(0, 0.55, 0.9), Color(1.0, 0.56, 0.26), 5.2, 1.5, 0.12)
	_fire.append([lamps[-1][0], 1.5])
	_flood(at + Vector3(0, 1.9, 2.6), Color(1.0, 0.66, 0.38), 6.5, 1.15)
	_fire.append([lamps[-1][0], 1.15])


## 火苗一跳一跳，照在人身上的光也跟着晃
func tick(delta: float, cam_x: float) -> void:
	super.tick(delta, cam_x)
	if _fire.is_empty():
		return
	_burn += delta
	var k := 0.92 + 0.10 * sin(_burn * 9.0) * sin(_burn * 3.7 + 1.0) + 0.05 * sin(_burn * 23.0)
	for l: Array in _fire:
		(l[0] as Node3D).set_meta("energy", float(l[1]) * k)
