extends "res://scripts/world3d/place3d.gd"
## 看风景的图共用的底子（长城 wall3d、雪乡……）：烘好的远山（art3d/vista，tools/art/build_vista.gd）、云海，颜色跟着钟点和季节走。

const LAND := preload("res://shaders/3d/vista_land.gdshader")
const CLOUD := preload("res://shaders/3d/vista_cloud.gdshader")
## 一季一套山色：[叶一, 叶二, 叶三, 成片的那种颜色, 有几成]
const HILLS := {
	"spring": ["#5c8a42", "#8bb04e", "#3f6b42", "#f7b9c6", 0.42],
	"summer": ["#2f7040", "#5a9a42", "#22553c", "#8dbb4a", 0.24],
	"autumn": ["#c98224", "#e6b43a", "#7a6a30", "#c93a22", 0.50],
	"winter": ["#6d675c", "#857a68", "#4e5a50", "#9c907c", 0.15],
}

static var _nz: Texture2D
var _land: ShaderMaterial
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
var night_wall := 0.0          ## 夜里远处那道城墙上的灯亮几成（天全黑时）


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
		_land.set_shader_parameter("thick", lerpf(0.0062, 0.015, gray))
		_land.set_shader_parameter("lit_wall", night_wall * clampf((night - 0.35) * 1.8, 0.0, 1.0))
	for m: ShaderMaterial in _clouds:
		var lit: Color = sky.get_shader_parameter("cloud_col")
		var dark: Color = sky.get_shader_parameter("cloud_shadow")
		m.set_shader_parameter("lit_col", lit.lerp(key, 0.35 * (1.0 - night)))
		m.set_shader_parameter("dark_col", dark.lerp(hor, 0.18))
		m.set_shader_parameter("thick", lerpf(0.0095, 0.02, gray))
