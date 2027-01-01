extends Node3D
## 实时 3D 一张图的搭法底子（street3d、building3d、river3d、primary3d、middle3d 都从这儿派生）。
## 坐标：米。X = 2D 的 x / 100，这张图最下一层地面 Y = 0，人走的那条线 Z = 0，往后是 -Z，镜头在 +Z。
## 搭法：大部分是盒子和圆柱，按材质并成一张网格（一种材质一个 draw call）；材质全在 surface.gdshader 里现算（砖缝、方砖缝、木纹）。
##   _begin() → bx/bc/cyl/tube/wall/window… 往批次里加 → _commit(parent) 一种材质出一个 MeshInstance3D。
##   材质表 MATS 是大家共用的；派生的图要自己的材质就在 build() 开头往 extra_mats / extra_glow 里加（同样的格式），别改 MATS 的老条目。
## 灯：_add_lamp 加进 lamps，stage3d 按钟点开、tick 只开镜头附近的（兼容渲染器一个东西最多吃八盏灯）。
## 年代：_era_nodes 里 [节点, 从第几个年代起有, 到第几个止]，set_look 整批开关。季节：_foliage 里的树冠换颜色、冬天藏起来。
## 屋里：_dry(lo, hi) 登记一个盒子（set 坐标 = 世界坐标，set 节点都在原点），盒子里的面下雪不白、下雨不湿；_room() 自动登记。
## stage：Stage3D（build 之前塞进来），要读世界的状态（屋里有什么、谁在哪）从 stage.world 拿。

const Kit := preload("res://scripts/world3d/kit3d.gd")
const Plum := preload("res://scripts/world3d/plum3d.gd")
const Twigs := preload("res://scripts/world3d/twig3d.gd")
const Sky3D := preload("res://scripts/world3d/sky3d.gd")
const SURF := preload("res://shaders/3d/surface.gdshader")
const GRAIN := preload("res://art3d/grain/grain.png")  ## 八层细纹（tools/art/build_grain.py）
const FOLIAGE := preload("res://shaders/3d/foliage.gdshader")
const HULL := preload("res://shaders/3d/hull.gdshader")
const HULL_GROW := preload("res://shaders/3d/hull_grow.gdshader")
const P := preload("res://scripts/ui/palette.gd")

const FLOOR_H := 3.1  ## 一层多高

## 材质：名字 → [花纹, 主色, 第二色, 一块多大, 粗糙, 起伏, 脏, 颜色差, 金属]
const MATS := {
	# 地上的零碎（_tufts / _patch / _ribbon / _boulder）：白底，颜色写在顶点里
	"tuft": [0, "#ffffff", "#000000", Vector2.ONE, 0.96, 0.0, 0.0, 0.0, 0.0],
	"mark": [0, "#ffffff", "#000000", Vector2.ONE, 0.96, 0.0, 0.0, 0.0, 0.0],
	"boulder": [0, "#ffffff", "#000000", Vector2.ONE, 0.9, 0.0, 0.0, 0.0, 0.0],
	"brick": [1, "#8b443a", "#b3a693", Vector2(0.24, 0.065), 0.88, 1.0, 0.55, 0.16, 0.0],
	"brick_dark": [1, "#6c2c2c", "#a1958a", Vector2(0.24, 0.065), 0.9, 1.0, 0.6, 0.14, 0.0],
	"brick_grey": [1, "#6f6a64", "#a39c90", Vector2(0.24, 0.065), 0.9, 1.0, 0.5, 0.12, 0.0],
	"plaster": [6, "#d6c8ab", "#a86c55", Vector2.ONE, 0.92, 0.7, 0.6, 0.1, 0.0],
	"plaster_grey": [6, "#aaa498", "#9c6654", Vector2.ONE, 0.92, 0.7, 0.55, 0.1, 0.0],
	"plaster_green": [6, "#5f806f", "#8a6a58", Vector2.ONE, 0.85, 0.6, 0.5, 0.1, 0.0],
	"plaster_far": [6, "#b9b2a4", "#000000", Vector2.ONE, 0.95, 0.3, 0.4, 0.1, 0.0],
	"cellar": [6, "#4a3f46", "#000000", Vector2.ONE, 0.9, 0.5, 0.2, 0.1, 0.0],   # 剖面底下看不清的那一截
	"concrete": [6, "#a29d93", "#000000", Vector2.ONE, 0.9, 0.5, 0.4, 0.1, 0.0],
	"pavers": [2, "#aaa294", "#6f6961", Vector2(0.5, 0.5), 0.9, 1.0, 0.4, 0.12, 0.0],
	"curb": [2, "#8d8880", "#5f5a55", Vector2(1.0, 0.25), 0.85, 1.0, 0.3, 0.08, 0.0],
	"asphalt": [3, "#3f3e42", "#000000", Vector2.ONE, 0.92, 0.6, 0.0, 0.1, 0.0],
	"paint": [0, "#e1dccd", "#000000", Vector2.ONE, 0.8, 0.0, 0.0, 0.0, 0.0],
	"wood": [4, "#5d3e2b", "#3a2619", Vector2(0.12, 1.0), 0.75, 1.0, 0.3, 0.12, 0.0],
	"wood_green": [4, "#3f6c5b", "#2c4a3f", Vector2(0.14, 1.0), 0.6, 1.0, 0.55, 0.06, 0.0],
	"wood_red": [4, "#8a3029", "#5e211c", Vector2(0.14, 1.0), 0.6, 1.0, 0.45, 0.06, 0.0],
	"wood_light": [10, "#a9875f", "#7a5f42", Vector2(0.1, 1.0), 0.8, 1.0, 0.2, 0.15, 0.0],
	"bamboo": [10, "#c7a56d", "#9a7d4f", Vector2(0.03, 1.0), 0.75, 0.8, 0.1, 0.1, 0.0],
	"metal": [0, "#2f3236", "#000000", Vector2.ONE, 0.45, 0.2, 0.0, 0.0, 0.7],
	"metal_green": [0, "#2c5f50", "#000000", Vector2.ONE, 0.45, 0.2, 0.0, 0.0, 0.4],
	"metal_white": [0, "#d8d6cf", "#000000", Vector2.ONE, 0.35, 0.1, 0.0, 0.0, 0.2],
	"chrome": [0, "#c7c9cc", "#000000", Vector2.ONE, 0.2, 0.0, 0.0, 0.0, 0.95],
	"iron": [5, "#7d8186", "#000000", Vector2(0.09, 1.0), 0.6, 1.2, 0.8, 0.1, 0.5],
	"glass": [8, "#26313d", "#000000", Vector2(1.0, 1.0), 0.08, 0.0, 0.0, 0.0, 0.0],
	"glass_far": [8, "#2f3a46", "#000000", Vector2(1.0, 1.0), 0.15, 0.0, 0.0, 0.0, 0.0],
	"shopglass": [0, "#9fb4bf", "#000000", Vector2.ONE, 0.05, 0.0, 0.0, 0.0, 0.0],
	"awning": [7, "#c33d36", "#efe5d3", Vector2(0.5, 1.0), 0.9, 0.5, 0.3, 0.0, 0.0],
	"tar": [9, "#4b4643", "#000000", Vector2(1.0, 0.9), 0.95, 1.0, 0.2, 0.1, 0.0],
	"tiles": [11, "#55524e", "#000000", Vector2(0.2, 0.28), 0.8, 1.2, 0.3, 0.1, 0.0],
	"sign_green": [0, "#2c6b56", "#000000", Vector2.ONE, 0.5, 0.0, 0.0, 0.0, 0.0],
	"sign_red": [0, "#b53a30", "#000000", Vector2.ONE, 0.5, 0.0, 0.0, 0.0, 0.0],
	"sign_ink": [0, "#2b2a33", "#000000", Vector2.ONE, 0.5, 0.0, 0.0, 0.0, 0.0],
	"paper": [0, "#eee5d0", "#000000", Vector2.ONE, 0.95, 0.0, 0.0, 0.0, 0.0],
	"goods": [0, "#ffffff", "#000000", Vector2.ONE, 0.6, 0.0, 0.0, 0.0, 0.0],
	"stone": [6, "#8f8b84", "#000000", Vector2.ONE, 0.85, 1.0, 0.3, 0.1, 0.0],
	"rubber": [0, "#1f1f22", "#000000", Vector2.ONE, 0.7, 0.0, 0.0, 0.0, 0.0],
	"trunk": [4, "#4b3c2f", "#2f251c", Vector2(0.05, 1.0), 0.95, 1.4, 0.0, 0.2, 0.0],
	"props": [0, "#ffffff", "#000000", Vector2.ONE, 0.7, 0.0, 0.0, 0.0, 0.0],
	"hearth": [0, "#2b3440", "#000000", Vector2.ONE, 0.4, 0.0, 0.0, 0.0, 0.0],  # 远处人家的窗：白天是黑的，天一暗亮成一格黄
	"lamp": [0, "#fff2cf", "#000000", Vector2.ONE, 0.4, 0.0, 0.0, 0.0, 0.0],
	"lantern": [0, "#c8302a", "#000000", Vector2.ONE, 0.6, 0.0, 0.0, 0.0, 0.0],
	"water": [0, "#4a5f63", "#000000", Vector2.ONE, 0.05, 0.0, 0.0, 0.0, 0.3],
}
## 夜里自己发光的几样：[材质名, 强度, 颜色]
const GLOW := {"hearth": [4.0, "#ffb95a"], "lamp": [4.0, "#ffd9a0"], "lantern": [1.6, "#ff6a40"]}
## 派生的图自己加的材质、发光（格式同 MATS / GLOW），build() 开头填
var extra_mats: Dictionary = {}
var extra_glow: Dictionary = {}
var stage = null              ## Stage3D（build 之前塞进来）

var lamps: Array = []         ## [OmniLight3D, 亮度系数]（stage3d 按钟点开关）
var heroes: Array = []        ## 夜里的主灯在哪（Vector3，搭图的时候写）：离它们一米以内的灯照旧，别的压到三成。空着就都一样亮
var sun_to := {}              ## 这张图自己的太阳往哪走：{"day": Vector3, "dusk": Vector3}，写哪个换哪个（不写照 look3d.sun_dir）
var eye := {}                 ## 这张图的镜头比平时差多少（米）：{"lift": 高, "dist": 远, "side": 偏}
var _mats: Dictionary = {}
var _bulb_k := 1.0   ## 灯泡、灯罩亮几成（dim_bulbs）
var _st: Dictionary = {}      ## 当前批次：材质名 → SurfaceTool
var _era_nodes: Array = []    ## [节点, 从哪个年代起有, 到哪个年代止]
var _season_now := "summer"
var _tone := {}               ## 这会儿的歌给的颜色（mood3d.tone）：树叶、河水用
var _foliage: Array = []      ## 树冠（季节换颜色）
var _rng := RandomNumberGenerator.new()
var _labels: Dictionary = {}  ## 店招 → Label3D
var _dry_lo := PackedVector3Array()  ## 屋里的盒子（surface.gdshader 的 dry_lo / dry_hi）
var _dry_hi := PackedVector3Array()
var open_dry: Array = []     ## 哪几个屋里的盒子敞着前脸（教室剖面、车棚）：2D 的雨雪不往里落（stage3d.weather_mask）
const DRY_MAX := 8            ## 和 surface.gdshader 里数组一样长
var look := "childhood"
const LOOKS := ["childhood", "teen", "young", "middle", "old"]


## 派生的图覆盖：照着 2D 那张图（content/maps/<id>.yaml）搭出来
func build(_sc: Dictionary, p_look: String, season: String) -> void:
	look = p_look
	set_look(look)
	set_season(season)


# ======================================================================
# 批次：同一种材质的东西并成一张网格
# ======================================================================

## 细纹是着色器的默认贴图：谁拿 SURF 建材质都带着，不用一个个设
func _init() -> void:
	SURF.set_default_texture_parameter("grain", GRAIN)
	VAPOR.set_default_texture_parameter("grain", GRAIN)


func _mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	if key == "vitrine":  # 看得见里头的玻璃（橱窗、站棚、大堂）：透明，不投影，不描边（NO_HULL）
		var g := StandardMaterial3D.new()
		g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		g.albedo_color = Color(0.72, 0.88, 0.96, 0.14)
		_mats[key] = g
		return g
	if key == "crowdcard":  # 远处站着的人：贴片（place3d.bystander）
		var cm := ShaderMaterial.new()
		preload("res://scripts/world3d/tiles3d.gd").guard()
		cm.shader = load("res://shaders/3d/crowd.gdshader")
		cm.set_shader_parameter("sheet", load("res://art3d/crowd/crowd.png"))  # 换季见 set_season
		_mats[key] = cm
		return cm
	var d: Array = extra_mats[key] if extra_mats.has(key) else MATS[key]
	var m := ShaderMaterial.new()
	m.shader = SURF
	m.set_shader_parameter("pattern", int(d[0]))
	m.set_shader_parameter("col_a", Color(str(d[1])))
	m.set_shader_parameter("col_b", Color(str(d[2])))
	m.set_shader_parameter("cell", d[3])
	m.set_shader_parameter("rough", float(d[4]))
	m.set_shader_parameter("relief", float(d[5]))
	m.set_shader_parameter("grime", float(d[6]))
	m.set_shader_parameter("vary", float(d[7]))
	m.set_shader_parameter("metal", float(d[8]))
	var g: Array = extra_glow.get(key, GLOW.get(key, []))
	if not g.is_empty():
		m.set_shader_parameter("emit", float(g[0]))
		m.set_shader_parameter("emit_col", Color(str(g[1])))
	m.set_shader_parameter("sky_tint", _sky_tint)
	_apply_dry(m)
	_mats[key] = m
	return m


## 屋里：这个盒子里朝上的面冬天不积雪、下雨不湿（楼里的地砖、床面、课桌面）。
## 盒子用 set 自己的坐标（set 节点都在世界原点，等于世界坐标）；已经建好的材质、以后新建的都带上
func _dry(lo: Vector3, hi: Vector3) -> void:
	if _dry_lo.size() >= DRY_MAX:
		push_warning("屋里的盒子超过 %d 个，多的不挡雪" % DRY_MAX)
		return
	_dry_lo.append(Vector3(minf(lo.x, hi.x), minf(lo.y, hi.y), minf(lo.z, hi.z)))
	_dry_hi.append(Vector3(maxf(lo.x, hi.x), maxf(lo.y, hi.y), maxf(lo.z, hi.z)))
	for m in _mats.values():
		_apply_dry(m)


func _apply_dry(m: Material) -> void:
	if _dry_lo.is_empty() or not (m is ShaderMaterial) or (m as ShaderMaterial).shader != SURF:
		return
	# 数组按 8 个整写（没用到的填 0，dry_n 管用几个）
	var lo := _dry_lo.duplicate()
	var hi := _dry_hi.duplicate()
	lo.resize(DRY_MAX)
	hi.resize(DRY_MAX)
	m.set_shader_parameter("dry_n", _dry_lo.size())
	m.set_shader_parameter("dry_lo", lo)
	m.set_shader_parameter("dry_hi", hi)


func _begin() -> void:
	_st = {}
	_touch = []
	_hull = null
	_prop_st = {}
	_prop_line = {}
	_prop_lump = {}
	_prop_box = {}


# ----------------------------------------------------------------------
# 落地的影：东西挨着地的那一圈发黑，不然像飘着。搭的时候记下每件东西的脚印（_foot），够宽的平面记成地（_ground_at），
# 交批的时候脚印落在哪块地上就在那儿贴一圈往外淡掉的墨。一批只多画一次
# ----------------------------------------------------------------------

const CONTACT := preload("res://shaders/3d/contact.gdshader")
static var _contact_mat: ShaderMaterial = null
var _touch: Array = []        ## 这一批的脚印：[x0, x1, z0, z1, 底在多高, 晕多宽, 多深]
var _grounds: Array = []      ## 地：[x0, x1, z0, z1, 面在多高]
var _outdoor_y := 0.0         ## 露天那层地多高：没搭成盒子的地也接得住影子


func _foot(key: String, lo: Vector3, hi: Vector3, is_prop := false) -> void:
	var size := hi - lo
	if not is_prop and size.x > 2.4 and size.z > 0.55 and size.y < 0.6:
		_grounds.append([lo.x, hi.x, lo.z, hi.z, hi.y])
		return
	if size.y < 0.1 or hi.z < HULL_BACK - 4.0 or key.begins_with("glass") or key == "lamp" or key == "vitrine":
		return
	if not is_prop and not _hull_ok(key, hi.z, size):
		if size.y > 0.9 and size.x > 0.12:  # 墙：墙根一道宽的
			_touch.append([lo.x, hi.x, lo.z, hi.z, lo.y, 0.42, 0.75])
		return
	var small := minf(size.x, size.z)
	_touch.append([lo.x, hi.x, lo.z, hi.z, lo.y, clampf(small * 0.4, 0.035, 0.20), clampf(0.55 + small, 0.6, 1.0)])


## 一件道具有几处挨着地：最底下 5 厘米的点按 12 厘米一格归堆，连着的格子算一处。桌子四条腿是四处，自行车两个轮子是两处，柜子是一整块
static var _sole := {}   ## 名字 → [AABB, …]
static var _sole_lock := Mutex.new()      ## 街在后台搭的时候（walk.gd 的 _scout），前台也可能正搭着别的

func _soles(n: String, m: Mesh) -> Array:
	_sole_lock.lock()
	var had: Variant = _sole.get(n)
	_sole_lock.unlock()
	if had != null:
		return had
	var out: Array = []
	var ab := m.get_aabb()
	if absf(ab.position.y) < 0.04 and ab.size.y > 0.1:
		var at := {}
		for v: Vector3 in m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if v.y < ab.position.y + 0.05:
				var c := Vector2i(floori(v.x / 0.12), floori(v.z / 0.12))
				at[c] = (at[c] as AABB).expand(v) if at.has(c) else AABB(v, Vector3.ZERO)
		while not at.is_empty() and out.size() < 8:
			var todo: Array = [at.keys()[0]]
			var one: AABB = at[todo[0]]
			while not todo.is_empty():
				var c: Vector2i = todo.pop_back()
				if not at.has(c):
					continue
				one = one.merge(at[c])
				at.erase(c)
				for dx in range(-2, 3):
					for dz in range(-2, 3):
						if at.has(c + Vector2i(dx, dz)):
							todo.append(c + Vector2i(dx, dz))
			one.size.y = maxf(ab.size.y, 0.12)
			out.append(one)
	_sole_lock.lock()
	_sole[n] = out
	_sole_lock.unlock()
	return out


func _commit_touch(parent: Node3D) -> void:
	var feet := _touch
	_touch = []
	if feet.is_empty() or (parent != self and not parent.transform.basis.is_equal_approx(Basis())):
		return
	var off := Vector3.ZERO if parent == self else parent.position
	var st: SurfaceTool = null
	for f: Array in feet:
		var x0: float = f[0] + off.x
		var x1: float = f[1] + off.x
		var z0: float = f[2] + off.z
		var z1: float = f[3] + off.z
		var y: float = f[4] + off.y
		var mx := (x0 + x1) * 0.5
		var mz := (z0 + z1) * 0.5
		var g: Array = []
		for c: Array in _grounds:
			if absf(float(c[4]) - y) < 0.035 and mz < float(c[3]) + 0.3 and z1 > float(c[2]) - 0.05 and mx > float(c[0]) - 0.05 and mx < float(c[1]) + 0.05:
				g = c
				break
		if g.is_empty():
			if absf(y - _outdoor_y) > 0.035:
				continue
			g = [-1e3, 1e3, -1e3, 1e3, _outdoor_y]
		if st == null:
			st = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var w: float = f[5]
		var top := maxf(float(g[4]), y) + 0.007 - off.y
		# 里圈（贴着东西，最深）、外圈（淡没了）；外圈不出那块地的边
		var inn := [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]
		var out := [Vector2(x0 - w, z0 - w), Vector2(x1 + w, z0 - w), Vector2(x1 + w, z1 + w), Vector2(x0 - w, z1 + w)]
		for i in 4:
			if i == 0:
				continue  # 背后那边看不见
			var j := (i + 1) % 4
			for q: Array in [[inn[i], 0.0], [out[i], 1.0], [out[j], 1.0], [inn[i], 0.0], [out[j], 1.0], [inn[j], 0.0]]:
				var v: Vector2 = q[0]
				st.set_uv(Vector2(float(q[1]), float(f[6])))
				st.add_vertex(Vector3(clampf(v.x, float(g[0]), float(g[1])) - off.x, top, clampf(v.y, float(g[2]), float(g[3])) - off.z))
	if st == null:
		return
	if _contact_mat == null:
		var mat := ShaderMaterial.new()
		mat.shader = CONTACT
		_contact_mat = mat
	var mi := MeshInstance3D.new()
	mi.name = "touch"
	mi.mesh = st.commit()
	mi.material_override = _contact_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


# ----------------------------------------------------------------------
# 描边：人这一层的物件（桌、摊、车、门框、窗框）一圈墨。每件东西加进批次的时候顺手把它胀大一圈放进 _hull，
# 一批只多画一次。墙、地、远景不描（docs/ART_DIRECTION.md 第 3 节）
# ----------------------------------------------------------------------

const HULL_W := 0.011        ## 线多宽（米）：1080p 下 2 像素
const HULL_BACK := -4.2      ## 比这儿还靠后的不描
## 透明的玻璃也不能描：外壳是实心的墨色，隔着玻璃看进去整块发黑
const NO_HULL := ["brick", "brick_dark", "brick_grey", "plaster", "plaster_grey", "plaster_green", "plaster_far", "pavers", "curb", "asphalt",
	"glass", "glass_far", "shopglass", "pane", "vitrine", "tar", "lamp", "water", "trunk", "tuft", "mark", "leaf_flat"]
var _hull: SurfaceTool = null
static var _hull_mat: ShaderMaterial = null


func _hull_ok(key: String, z_front: float, size: Vector3) -> bool:
	if z_front < HULL_BACK or key in NO_HULL or key.begins_with("wall") or key.begins_with("floor") or key.begins_with("facade") or key.begins_with("far"):
		return false
	# 大片的面（墙、地、楼板）和细得没边的小零件都不描
	var big := maxf(size.x, maxf(size.y, size.z))
	var small := minf(size.x, minf(size.y, size.z))
	return big > 0.07 and not (size.x > 5.0 and size.y > 1.2) and not (size.x > 3.0 and size.z > 1.6 and size.y < 0.12) and small < 2.6


func _hull_tool() -> SurfaceTool:
	if _hull == null:
		_hull = SurfaceTool.new()
		_hull.begin(Mesh.PRIMITIVE_TRIANGLES)
	return _hull


func _hull_box(key: String, size: Vector3, xf: Transform3D) -> void:
	# 贴着地的平板（路面、沙地、矮台阶）是地，不是物件：描了就是地上横着几道黑杠
	if size.z > 1.0 and xf.origin.y + size.y * 0.5 < 0.06:
		return
	# 地上的粉笔道、糖纸、落叶薄得贴着地：描了就是一地的黑框
	if size.y < 0.02 and absf(xf.origin.y) < 0.05 and absf(xf.basis.y.y) > 0.8:
		return
	if _hull_ok(key, xf.origin.z + size.z * 0.5, size):
		Kit.box_into(_hull_tool(), size + Vector3.ONE * HULL_W * 2.0, xf)


func _hull_mi(parent: Node3D) -> void:
	if _hull == null:
		return
	_line_mi(parent, "hull", _hull)
	_hull = null


func _line_mi(parent: Node3D, n: String, st: SurfaceTool) -> MeshInstance3D:
	if _hull_mat == null:
		var mat := ShaderMaterial.new()
		mat.shader = HULL
		mat.render_priority = -8   # 墨是半透的：先画它，玻璃、光柱、薄气再盖上来
		_hull_mat = mat
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = st.commit()
	mi.material_override = _hull_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# ----------------------------------------------------------------------
# 道具：Blender 里做好的家具和小件（tools/art/build_props.py → art3d/props/props.res），按名字摆。
# 一批里不管摆多少件，只多画两次：东西一次、描边一次
# ----------------------------------------------------------------------

const PROPS_PATH := "res://art3d/props/props.res"
## 道具库可以有几个（几条线各做各的，二进制文件不撞）：从前往后找，先找到的算数
const Critters := preload("res://scripts/world3d/critters3d.gd")
const SCANS_PATH := "res://art3d/props/scans.res"   ## 实拍模型减面来的（tools/art/build_scans.py，来源记在 docs/ASSETS.md）
const PROP_LIBS := [PROPS_PATH, SCANS_PATH]
static var _prop_mesh := {}   ## 名字 → 网格
## 一张图的道具按 x 切成几段，各是一个网格：镜头外的那几段整个不画（合成一个的时候，拐角那头的菜摊也跟着画一遍）
const PROP_SPAN := 9.0
const BLOOM_KEY := 1000  ## 地里的花（bloom_*）另记一套段号：冬天整批收起来，雪地里不开花
var _prop_st := {}    ## 第几段 → SurfaceTool
var _prop_line := {}  ## 同上，描边
## 一筐一筐堆着的（一筐菜两三千面）：影子拿一只方盒子顶替，面数省一半，地上看不出来。盒子只到东西的半腰，筐里的菜不会被自己遮黑
const LUMPS := ["tray_", "basket_", "cabbage_", "crates", "coal_stack", "skewer_top", "jianbing_top", "planter_long", "pots_row"]
var _prop_lump := {}  ## 第几段 → 这几样东西，自己不投影
var _prop_box := {}   ## 同上，替它们投影的盒子


## 摆一件：at 落地（或贴墙那面）的正中，yaw 绕 Y 转（弧度），s 放大几倍
func prop(n: String, at: Vector3, yaw := 0.0, s := 1.0) -> void:
	if _prop_mesh.is_empty():
		var all := {}              # 填齐了才换上去：后台搭街和前台搭别的可能同时头一回用到
		for path: String in PROP_LIBS:
			var lib: MeshLibrary = load(path)
			for id in lib.get_item_list():
				if not all.has(lib.get_item_name(id)):
					all[lib.get_item_name(id)] = lib.get_item_mesh(id)
		_prop_mesh = all
	if not _prop_mesh.has(n):
		push_error("没有这件道具：%s" % n)
		return
	var k := floori(at.x / PROP_SPAN) + (BLOOM_KEY if n.begins_with("bloom") else 0)
	var m: Mesh = _prop_mesh[n]
	var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), at)
	var lump := LUMPS.any(func(x: String) -> bool: return n.begins_with(x))
	var far := at.z < -7.0      # 影子落在看不见的地上，和远处的树一样不投
	_span_tool(_prop_lump if lump or far else _prop_st, k).append_from(m, 0, xf)
	if lump and not far:
		var whole := m.get_aabb()
		Kit.box_into(_span_tool(_prop_box, k), whole.size * Vector3(0.94, 0.55, 0.94), xf * Transform3D(Basis(), whole.position + whole.size * Vector3(0.5, 0.275, 0.5)))
	for f: AABB in _soles(n, m):
		var box := xf * f
		_foot("props", box.position, box.end, true)
	if n == "far_house":
		for w: Vector2 in [Vector2(-1.46, 0.42), Vector2(-0.94, 0.42), Vector2(1.65, 0.62)]:
			Kit.box_into(_tool("hearth"), Vector3(w.y, 0.82, 0.02), xf * Transform3D(Basis(), Vector3(w.x, 1.5, 1.56)))
	if m.get_surface_count() > 1 and at.z > HULL_BACK:
		_span_tool(_prop_line, k).append_from(m, 1, xf)


func _span_tool(spans: Dictionary, k: int) -> SurfaceTool:
	if not spans.has(k):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		spans[k] = st
	return spans[k]


func _commit_props(parent: Node3D, shadows: bool) -> void:
	for k: int in _prop_st:
		var mi := MeshInstance3D.new()
		mi.name = "props"
		mi.mesh = (_prop_st[k] as SurfaceTool).commit()
		mi.material_override = _mat("props")
		if not shadows:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		if k > BLOOM_KEY / 2:
			_by_season.append([mi, ["spring", "summer", "autumn"]])
	for k: int in _prop_lump:
		var mi := MeshInstance3D.new()
		mi.name = "props"
		mi.mesh = (_prop_lump[k] as SurfaceTool).commit()
		mi.material_override = _mat("props")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		if k > BLOOM_KEY / 2:
			_by_season.append([mi, ["spring", "summer", "autumn"]])
		if shadows and _prop_box.has(k):
			var box := MeshInstance3D.new()
			box.name = "props_box"
			box.mesh = (_prop_box[k] as SurfaceTool).commit()
			box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			parent.add_child(box)
	for k: int in _prop_line:
		var line := _line_mi(parent, "props_line", _prop_line[k])
		if k > BLOOM_KEY / 2:
			_by_season.append([line, ["spring", "summer", "autumn"]])
	_prop_st = {}
	_prop_line = {}
	_prop_lump = {}
	_prop_box = {}


## 各张图里零散用 Kit.mat 上色的小东西（不走批次的）：换成同一套料，明暗才跟别的一样是硬边两块；够大的再加一圈描边。
## 发光的、透明的、绑着别的着色器的不动。stage3d 搭完一张图调一次
func harden(n: Node = self) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			var mi := c as MeshInstance3D
			var m := mi.material_override as StandardMaterial3D
			if m != null and not m.emission_enabled and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
					and m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED and m.albedo_texture == null:
				mi.material_override = _hard_mat(m, mi)
		harden(c)


var _hard := {}

func _hard_mat(m: StandardMaterial3D, mi: MeshInstance3D) -> Material:
	var ab := mi.mesh.get_aabb().size * mi.scale
	var lined := maxf(ab.x, maxf(ab.y, ab.z)) > 0.16 and mi.position.z > HULL_BACK
	var key := "%s_%s_%s" % [m.albedo_color.to_html(), m.cull_mode, lined]
	if not _hard.has(key):
		var h := ShaderMaterial.new()
		h.shader = SURF
		h.set_shader_parameter("pattern", 0)
		h.set_shader_parameter("col_a", m.albedo_color)
		h.set_shader_parameter("rough", 0.8)
		h.set_shader_parameter("grime", 0.0)
		h.set_shader_parameter("sky_tint", _sky_tint)
		_apply_dry(h)
		if lined:
			var line := ShaderMaterial.new()
			line.shader = HULL_GROW
			h.next_pass = line
		_hard[key] = h
	return _hard[key]


## 玻璃上那两刀天光的颜色（stage3d 按时段给）
func set_sky_tint(c: Color) -> void:
	_sky_tint = c
	for m in _mats.values():
		if m is ShaderMaterial and (m as ShaderMaterial).shader == SURF:
			(m as ShaderMaterial).set_shader_parameter("sky_tint", c)


## 湿地里照出来的那张图（stage3d 的糊图，上一帧的）。不下雨的时候不接：着色器里那一段整个跳过
func set_mirror(t: Texture2D) -> void:
	for m in _mats.values():
		if m is ShaderMaterial and (m as ShaderMaterial).shader == SURF:
			(m as ShaderMaterial).set_shader_parameter("last_shot", t)
			(m as ShaderMaterial).set_shader_parameter("mirror_on", 1.0 if t != null else 0.0)


var _sky_tint := Color(0.42, 0.62, 0.72)


func _tool(key: String) -> SurfaceTool:
	if not _st.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[key] = st
	return _st[key]


## 把这一批并好挂到 parent 下（每种材质一个 MeshInstance3D）
func _commit(parent: Node3D, shadows := true) -> void:
	for key in _st:
		var st: SurfaceTool = _st[key]
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = _mat(key)
		mi.name = key
		# 栏杆的细竖条不投影：太阳一低，影子是一地密密的道道，把人脚下全占满了；阴影图也少画一批
		if not shadows or key.ends_with("~") or key.begins_with("rail_") or key in ["glass", "glass_far", "vitrine", "lamp", "paper", "tuft", "mark", "bottle", "produce"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
	_st = {}
	_hull_mi(parent)
	_commit_props(parent, shadows)
	_commit_touch(parent)


## 合批：merge 里写着「材质 → 并进哪一批」的那些面，把各自材质的底色乘进顶点色，并成一批，再交给 _commit（一张图少画几十批）。
## 批的名字（matte / gloss / shiny…）要在 MATS 或 extra_mats 里有一份白底的材质。楼里、小学、中学在各自的 _commit 里先调它
func _merge_batches(merge: Dictionary) -> void:
	var groups := {}
	for key in _st.keys():
		var g: String = merge.get(key, "")
		if g == "":
			continue
		var arr: Array = (_st[key] as SurfaceTool).commit_to_arrays()
		var d: Array = extra_mats[key] if extra_mats.has(key) else MATS[key]
		var base := Color(str(d[1]))  # 原样：兼容渲染器不把 source_color 转线性，乘进顶点色也不能转
		var n := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		if cols.size() != n:
			cols.resize(n)
			cols.fill(Color.WHITE)
		for i in n:
			var c := cols[i]
			cols[i] = Color(c.r * base.r, c.g * base.g, c.b * base.b, c.a)
		arr[Mesh.ARRAY_COLOR] = cols
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		if not groups.has(g):
			var nt := SurfaceTool.new()
			nt.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[g] = nt
		(groups[g] as SurfaceTool).append_from(m, 0, Transform3D.IDENTITY)
		_st.erase(key)
	for g in groups:
		_st[g] = groups[g]


## 会动的小东西（critters3d.gd）：地上一小群麻雀（人走近就飞）、花上头的蝴蝶、夏夜的萤火虫、锅上的热气
func sparrows(at: Vector3, n := 4, spread := 0.8) -> Node3D:
	return _critters("sparrow", at, n, spread)


func butterflies(at: Vector3, n := 2, spread := 1.0) -> Node3D:
	return _critters("butterfly", at, n, spread)


## 夏天夜里的萤火虫，一群只画一次
func fireflies(at: Vector3, n := 10, spread := 1.8) -> Node3D:
	return _critters("firefly", at, n, spread)


## 走道前头：路沿石、水沟边、柏油路，铺到镜头底下。z 是走道的前沿。老图的底下原来是一条灰砖断面
func kerb_road(x0: float, x1: float, z: float) -> void:
	bx("curb", x0, x1, -2.2, 0.0, z, z + 0.26)
	bx("asphalt", x0, x1, -2.2, -0.16, z + 0.26, 26.0)
	var x := x0 + 1.0
	while x < x1:
		bx("paint", x, x + 2.2, -0.16, -0.155, 5.6, 5.75)
		x += 4.5
	x = x0 + 9.4
	while x < x1 - 1.0:  # 雨水箅子
		bx("metal", x, x + 0.8, -0.165, -0.15, z + 0.28, z + 0.63)
		for i in 10:
			bx("rubber", x + 0.03 + i * 0.076, x + 0.08 + i * 0.076, -0.15, -0.14, z + 0.3, z + 0.61)
		x += 14.5


## 剖开的屋子底下：一层楼板的断面，再往下是暗的
func slab_cut(x0: float, x1: float, z: float, top := -0.05) -> void:
	bx("concrete", x0, x1, top - 0.17, top, z - 3.0, z)
	bx("cellar", x0, x1, top - 1.6, top - 0.17, z - 3.0, z - 0.1)


const VAPOR := preload("res://shaders/3d/vapor.gdshader")


## 热气、白烟：从 at 往上 h 米，最宽 w 米。一处一片板，丝在着色器里自己飘
func vapor(at: Vector3, w: float, h: float, col := Color(0.97, 0.95, 0.92), dense := 0.75, speed := 0.3, parent: Node3D = null) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = VAPOR
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("dense", dense)
	m.set_shader_parameter("size", Vector2(w, h))
	m.set_shader_parameter("speed", speed)
	m.set_shader_parameter("seed", fposmod(at.x * 0.37 + at.y * 0.71, 1.0))
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	var mi := MeshInstance3D.new()
	mi.name = "vapor"
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at + Vector3(0, h * 0.5, 0)
	(parent if parent != null else self).add_child(mi)
	return mi


## rise：飘多高（米）；n 是有多浓
func steam(at: Vector3, rise := 0.9, n := 5) -> Node3D:
	return vapor(at, rise * 0.62, rise * 1.15, Color(0.97, 0.95, 0.92), 0.12 * n + 0.15)


## 天上一圈一圈盘着的鸽群。at 是圈的正中，spread 是圈的半径；放在 z = -14 往后，y 照那么深的地方看得见的天来定
func pigeons(at: Vector3, n := 9, spread := 6.0) -> Node3D:
	return _critters("pigeon", at, n, spread)


func gulls(at: Vector3, n := 5, spread := 7.0) -> Node3D:
	return _critters("gull", at, n, spread)


## 夏天水边的蜻蜓
func dragonflies(at: Vector3, n := 3, spread := 1.2) -> Node3D:
	return _critters("dragonfly", at, n, spread)


## 春天的沙燕风筝。look 是花色（0 红、1 蓝、2 绿），hand 是线牵到哪儿（谁手里、哪根栏杆）
func sand_kite(at: Vector3, look: int, hand: Vector3) -> Node3D:
	var c := Critters.new()
	c.foot = hand - at
	return _critters("kite", at, look, 1.0, c)


## 远处路上来回的车（at 是路面当中，half 是路的半截长）。vintage 是八九十年代的面包车；一样的路分两批摆，挂进 _era_nodes
func traffic(at: Vector3, n: int, half: float, vintage: bool) -> Node3D:
	var c := Critters.new()
	c.vintage = vintage
	return _critters("traffic", at, n, half, c)


## 冬天夜里远处放的烟花。at 是炸开的高处，n 是几个炮位，spread 是左右散多开
func fireworks(at: Vector3, n := 2, spread := 10.0) -> Node3D:
	return _critters("firework", at, n, spread)


## 灯塔夜里转着的光。at 是灯的位置，reach 是光有多长
func beacon(at: Vector3, reach := 40.0) -> Node3D:
	return _critters("beacon", at, 1, reach)


func _critters(kind: String, at: Vector3, n: int, spread: float, c := Critters.new()) -> Node3D:
	c.kind = kind
	c.n = n
	c.spread = spread
	c.stage = stage
	c.mat = _mat("goods")
	c.position = at
	add_child(c)
	return c


## 同一种料、但不投影子的一份：屋子剖面两头的山墙用它，不然太阳从左边斜进来，头一间屋整个泡在墙影里
func ns(key: String) -> String:
	if _mats.has(key):  # 别的着色器的料（老楼的墙）：已经建好了，直接共用
		_mats[key + "~"] = _mats[key]
	else:
		extra_mats[key + "~"] = extra_mats[key] if extra_mats.has(key) else MATS[key]
	return key + "~"


## 盒子：按范围给（x0..x1, y0..y1, z0..z1）
func bx(key: String, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, color := Color.WHITE) -> void:
	var size := Vector3(absf(x1 - x0), absf(y1 - y0), absf(z1 - z0))
	if size.x < 0.0005 or size.y < 0.0005 or size.z < 0.0005:
		return
	var xf := Transform3D(Basis(), Vector3((x0 + x1) / 2.0, (y0 + y1) / 2.0, (z0 + z1) / 2.0))
	Kit.box_into(_tool(key), size, xf, color)
	_hull_box(key, size, xf)
	_foot(key, xf.origin - size * 0.5, xf.origin + size * 0.5)


## 盒子：按中心、大小，可绕 Y 转、绕 X 斜
func bc(key: String, c: Vector3, size: Vector3, yaw := 0.0, pitch := 0.0, color := Color.WHITE) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	Kit.box_into(_tool(key), size, Transform3D(b, c), color)
	_hull_box(key, size, Transform3D(b, c))
	if absf(pitch) < 0.02:
		var wide := (Transform3D(b, c) * AABB(size * -0.5, size))
		_foot(key, wide.position, wide.end)


func cyl(key: String, base: Vector3, r0: float, r1: float, h: float, seg := 10, color := Color.WHITE) -> void:
	Kit.cyl_into(_tool(key), base, r0, r1, h, seg, color)
	if _hull_ok(key, base.z + r0, Vector3(r0 * 2.0, h, r0 * 2.0)):
		Kit.cyl_into(_hull_tool(), base - Vector3(0, HULL_W, 0), r0 + HULL_W, r1 + HULL_W, h + HULL_W * 2.0, seg)
		_foot(key, base - Vector3(r0, 0.0, r0) * 0.8, base + Vector3(r0 * 0.8, h, r0 * 0.8))


func tube(key: String, pts: PackedVector3Array, r: float, seg := 6, r_end := -1.0) -> void:
	Kit.tube_into(_tool(key), pts, r, seg, r_end)
	if r > 0.011 and pts.size() > 1 and _hull_ok(key, pts[0].z + r, Vector3(r * 2.0, r * 2.0, 0.5)):
		Kit.tube_into(_hull_tool(), pts, r + HULL_W * 0.8, seg, -1.0 if r_end < 0.0 else r_end + HULL_W * 0.8)


## 一堵有窗洞的墙：墙面在 z（前脸），往里厚 thick；holes 是 Rect2(x, y, w, h)。
## 按窗洞的边把墙切成格子，不在洞里的格子各出一块（同一行连着的并成一块）
func wall(key: String, x0: float, x1: float, y0: float, y1: float, z: float, thick: float, holes: Array) -> void:
	var xs: Array = [x0, x1]
	var ys: Array = [y0, y1]
	for h in holes:
		var r: Rect2 = h
		xs.append_array([clampf(r.position.x, x0, x1), clampf(r.end.x, x0, x1)])
		ys.append_array([clampf(r.position.y, y0, y1), clampf(r.end.y, y0, y1)])
	xs.sort()
	ys.sort()
	for yi in ys.size() - 1:
		var ya: float = ys[yi]
		var yb: float = ys[yi + 1]
		if yb - ya < 0.001:
			continue
		var run_start := -1.0
		for xi in xs.size() - 1:
			var xa: float = xs[xi]
			var xb: float = xs[xi + 1]
			if xb - xa < 0.001:
				continue
			var mid := Vector2((xa + xb) / 2.0, (ya + yb) / 2.0)
			var inside := false
			for h in holes:
				if (h as Rect2).has_point(mid):
					inside = true
					break
			if inside:
				if run_start >= 0.0:
					bx(key, run_start, xa, ya, yb, z - thick, z)
					run_start = -1.0
			elif run_start < 0.0:
				run_start = xa
		if run_start >= 0.0:
			bx(key, run_start, x1, ya, yb, z - thick, z)


## 一扇窗：玻璃缩进去、白漆窗框十字棂、水泥窗台凸出来。lit 夜里亮不亮的随机数
func window(x: float, y: float, w: float, h: float, z: float, frame := "paint", sill := true) -> void:
	var rz := z - 0.16
	bx("glass", x, x + w, y, y + h, rz - 0.02, rz, Color(_rng.randf(), _rng.randf(), _rng.randf()))
	var t := 0.045
	bx(frame, x, x + w, y, y + t, rz, rz + 0.05)
	bx(frame, x, x + w, y + h - t, y + h, rz, rz + 0.05)
	bx(frame, x, x + t, y, y + h, rz, rz + 0.05)
	bx(frame, x + w - t, x + w, y, y + h, rz, rz + 0.05)
	bx(frame, x + w / 2.0 - t / 2.0, x + w / 2.0 + t / 2.0, y, y + h, rz, rz + 0.04)
	bx(frame, x, x + w, y + h * 0.68, y + h * 0.68 + t * 0.8, rz, rz + 0.04)
	if sill:
		bx("concrete", x - 0.06, x + w + 0.06, y - 0.07, y, z - 0.05, z + 0.1)


## 一栋楼的上半截：floors 层（从 y0 起），每层一排窗；前脸 z，往后到 back
## body_y0：楼身从多高起（一层是通透的铺面、里头有 _room 时给 y0，不然实心楼身把屋里挡上）
func upper_floors(key: String, x0: float, x1: float, y0: float, floors: int, z: float, back: float, win_w := 1.1, pitch := 1.9, parapet := 0.55, body_y0 := 0.0) -> void:
	var holes: Array = []
	var top := y0 + floors * FLOOR_H
	for f in floors:
		var fy := y0 + f * FLOOR_H
		var n := int(floor((x1 - x0 - 0.6) / pitch))
		var span := n * pitch
		var start := x0 + (x1 - x0 - span) / 2.0 + (pitch - win_w) / 2.0
		for i in n:
			var wx := start + i * pitch
			var r := Rect2(wx, fy + 0.9, win_w, 1.45)
			holes.append(r)
			window(wx, fy + 0.9, win_w, 1.45, z)
			_rng.randf()
		# 楼层之间一道水泥腰线
		if f > 0:
			bx("concrete", x0, x1, fy - 0.08, fy + 0.08, z, z + 0.06)
	wall(key, x0, x1, y0, top + parapet, z, 0.3, holes)
	# 女儿墙压顶、楼身往后
	bx("concrete", x0 - 0.05, x1 + 0.05, top + parapet, top + parapet + 0.1, z - 0.32, z + 0.06)
	bx(key, x0, x1, body_y0, top, back, z - 0.3)
	bx("tar", x0, x1, top - 0.05, top + 0.02, back, z - 0.3)


## 后头的城：一层比一层远、一层比一层淡，中间留着缝，上头三分之一是天。
## 近的一排是平房瓦顶，隔一条巷子是三层的红砖楼，再远是六七层的居民楼；烟囱和电视塔戳在天上，走到哪儿都看得见。
## 高低按镜头算：人眼高、离墙不到八米，z 处看得见的最高处是 2.05 + 0.34 × (6.5 - z)，楼顶压在它的六成上下
func _background() -> void:
	for row: Array in [[-17.0, 1, 2, 2.0], [-31.0, 1, 3, 9.0], [-50.0, 2, 5, 5.0]]:
		var bz: float = row[0]
		var x := -30.0 + float(row[3])
		while x < 74.0:
			var w := _rng.randf_range(8.0, 15.0)
			var floors := _rng.randi_range(int(row[1]), int(row[2]))
			var h := floors * 2.9
			var key: String = ["plaster_far", "brick_grey", "plaster_far", "brick"][_rng.randi() % 4]
			bx(key, x, x + w, 0.0, h, bz - 9.0, bz)
			# 一格格窗（不挖洞，贴一层就行，远了看不出）
			for f in floors:
				var wx := x + 0.7
				while wx < x + w - 1.4:
					_pane(wx, wx + 1.0, f * 2.9 + 0.9, f * 2.9 + 2.2, bz + 0.03, Color(_rng.randf(), _rng.randf(), _rng.randf()))
					wx += 1.75
			if floors <= 2:
				tile_roof(x - 0.3, x + w + 0.3, h, bz + 0.5, bz - 9.4, 1.7)
			else:
				bx("concrete", x - 0.05, x + w + 0.05, h, h + 0.4, bz - 9.0, bz + 0.05)
				if _rng.randf() < 0.6:  # 楼顶的水箱、天线
					bx("concrete", x + w * 0.3, x + w * 0.3 + 2.0, h + 0.4, h + 1.8, bz - 6.0, bz - 4.0)
				for k in 2:
					cyl("metal", Vector3(x + w * (0.6 + 0.2 * k), h + 0.4, bz - 3.0), 0.03, 0.02, 1.6 + k, 5)
			x += w + _rng.randf_range(1.5, 7.0)


## 远处楼上的一扇窗：只有朝镜头的那一面（盒子要多画五面，几百扇窗就是好几千面）
func _pane(x0: float, x1: float, y0: float, y1: float, z: float, color: Color) -> void:
	var st := _tool("glass_far")
	var p := [Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z)]
	for i: int in [0, 2, 1, 0, 3, 2]:
		st.set_color(color)
		st.set_normal(Vector3.BACK)
		st.set_uv(Kit.FACE_UV[i])
		st.add_vertex(p[i])


## 两面坡的瓦顶：檐口高 y，前后檐在 z0、z1，屋脊再高 rise；脊上一道灰脊、两头翘一点
func tile_roof(x0: float, x1: float, y: float, z0: float, z1: float, rise: float) -> void:
	var half := (z0 - z1) * 0.5
	var pitch := atan2(rise, half)
	var run := half / cos(pitch) + 0.12
	for side: float in [1.0, -1.0]:
		var mid := Vector3((x0 + x1) * 0.5, y + rise * 0.5, (z0 + z1) * 0.5 + side * half * 0.5)
		Kit.box_into(_tool("tiles"), Vector3(x1 - x0, 0.09, run), Transform3D(Basis(Vector3.RIGHT, side * pitch), mid))
	var zm := (z0 + z1) * 0.5
	bx("concrete", x0 + 0.1, x1 - 0.1, y + rise - 0.02, y + rise + 0.16, zm - 0.11, zm + 0.11)
	for ex: float in [x0 + 0.1, x1 - 0.1]:
		bx("concrete", ex - 0.1, ex + 0.1, y + rise + 0.1, y + rise + 0.34, zm - 0.12, zm + 0.12)


## 屋脊顺着进深走的瓦顶（夹着胡同的那些平房）：檐口在 x0、x1，高 y，屋脊再高 rise，两头砌上山墙尖
func gable_roof(x0: float, x1: float, y: float, z0: float, z1: float, rise: float, wall_key := "brick_grey") -> void:
	var half := (x1 - x0) * 0.5
	var pitch := atan2(rise, half)
	var xm := (x0 + x1) * 0.5
	for side: float in [1.0, -1.0]:
		var mid := Vector3(xm + side * half * 0.5, y + rise * 0.5, (z0 + z1) * 0.5)
		Kit.box_into(_tool("tiles"), Vector3(half / cos(pitch) + 0.14, 0.09, z0 - z1), Transform3D(Basis(Vector3.BACK, -side * pitch), mid))
	bx("concrete", xm - 0.11, xm + 0.11, y + rise - 0.02, y + rise + 0.15, z1, z0)
	for k in 6:   # 山墙尖：一层层往里收
		var u := half * (1.0 - float(k) / 6.0) - 0.14
		if u > 0.05:
			bx(wall_key, xm - u, xm + u, y + rise * k / 6.0 - 0.02, y + rise * (k + 1) / 6.0 - 0.05, z1 + 0.12, z0 - 0.12)


## 斜着穿过来的光柱：一头在 a（窗口、门洞），一头在 b（光落下的地方），宽 w 米。早晚有光的时候才亮（stage3d 每次改钟点叫 set_beams）
const BEAM := preload("res://shaders/3d/beam.gdshader")
var _tube_lights: Array = []   ## 霓虹灯管和字
var neon_lift := 1.0       ## 副歌来了霓虹的晕涨一点（stage3d.swell）
var _tubes_on := 0.0       ## 霓虹开几成
var _tube_lamp := 0.0      ## 这会儿灯开了几成：白天霓虹整根不在，不然大太阳底下拱门上一道亮黄
var _beams: Array = []   ## [材质, 什么时候亮]："day" 白天的窗光 / "dusk" 傍晚的落日 / "lamp" 夜里的灯

func beam(a: Vector3, b: Vector3, w: float, when := "day", k := 1.0, w_end := -1.0) -> void:
	var m := ShaderMaterial.new()
	m.shader = BEAM
	m.set_shader_parameter("k", k)
	m.set_shader_parameter("seed", fposmod(a.x * 0.37 + a.z * 0.71, 1.0))
	var we := w if w_end < 0.0 else w_end
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u := Vector3.RIGHT if absf((b - a).x) < absf((b - a).y) else Vector3.UP
	var p := [a - u * w * 0.5, a + u * w * 0.5, b + u * we * 0.5, b - u * we * 0.5]
	var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_uv(uv[i])
		st.add_vertex(p[i])
	var mi := MeshInstance3D.new()
	mi.name = "beam"
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_beams.append([m, when])


## 一团光：落日化开的那一圈、灯泡外头的晕。朝着镜头的一片板，半径 r 米
func glow_spot(at: Vector3, r: float, when := "dusk", k := 1.0) -> void:
	beam(at + Vector3(0, r, 0), at - Vector3(0, r, 0), r * 2.0, when, k)
	(_beams[-1][0] as ShaderMaterial).set_shader_parameter("round_glow", true)


## 夜里这盏灯该亮几成：标了主灯的图，别的灯都让着它
func lamp_share(at: Vector3) -> float:
	if heroes.is_empty():
		return 1.0
	for h: Vector3 in heroes:
		if h.distance_to(at) < 1.0:
			return 1.0
	return 0.3


## 灯泡、灯罩自己亮几成：平常是 1，停电（stage3d.gd 的 moment 写了 lamp）跟着灯一起暗
func dim_bulbs(k: float) -> void:
	if is_equal_approx(k, _bulb_k):
		return
	_bulb_k = k
	for key: String in ["lamp", "bulb"]:
		var g: Array = extra_glow.get(key, GLOW.get(key, []))
		if _mats.has(key) and not g.is_empty():
			(_mats[key] as ShaderMaterial).set_shader_parameter("emit", float(g[0]) * k)
	for n in get_children():   # 灯边上的光晕（glow3d.gd）：灯灭了晕也得灭
		if n.has_meta("gain"):
			((n as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("gain", float(n.get_meta("gain")) * k)


## sun：太阳光（主光色减影色）；day、dusk、lamp 各亮几成
func set_beams(sun: Color, day: float, dusk: float, lamp: float) -> void:
	_tube_lamp = lamp
	_show_tubes()
	for b: Array in _beams:
		var k: float = {"day": day, "dusk": dusk, "lamp": lamp, "neon": lamp * _tubes_on * neon_lift}[b[1]]
		if b[1] != "neon":  # 霓虹自己的颜色，定下来就不变
			(b[0] as ShaderMaterial).set_shader_parameter("col", Color("#ffb469") if b[1] == "lamp" else sun)
		(b[0] as ShaderMaterial).set_shader_parameter("on", k)


## 一根霓虹灯管，外头带一圈晕。只在青年那几年的夜里亮（mood3d 的 neon），别的时候整根不在
func tube_light(pts: PackedVector3Array, col: Color, halo := 0.0) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.tube_into(st, pts, 0.02, 5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col.lightened(0.45)
	var mi := MeshInstance3D.new()
	mi.name = "neon"
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	_tube_lights.append(mi)
	if halo > 0.0:
		var box := mi.mesh.get_aabb()
		tube_glow(box.get_center() + Vector3(0, 0, 0.05), maxf(box.size.x, box.size.y) * 0.5 + halo, col)


## 霓虹字：发亮的字，后头一团晕
func tube_text(text: String, at: Vector3, px: float, col: Color) -> void:
	var l := _label(text, at, px, col.lightened(0.5))
	l.shaded = false
	l.visible = false
	_tube_lights.append(l)


func _show_tubes() -> void:
	for n: Node3D in _tube_lights:
		n.visible = _tubes_on > 0.5 and _tube_lamp > 0.05


func tube_glow(at: Vector3, r: float, col: Color, k := 0.8) -> void:
	glow_spot(at, r, "neon", k)
	(_beams[-1][0] as ShaderMaterial).set_shader_parameter("col", col)


## 刚加的那盏灯，霓虹亮着的时候换成这个颜色（不另外加灯：一个东西最多吃八盏）
func tube_lamp(col: Color) -> void:
	var l: Light3D = lamps[-1][0]
	l.set_meta("neon", col)
	l.set_meta("plain", l.light_color)


## 老厂的烟囱：一道道箍，顶上三圈白
func chimney(at: Vector3, h: float) -> void:
	cyl("brick", at, h * 0.052, h * 0.032, h, 12)
	for k in 3:
		cyl("paint", at + Vector3(0, h * (0.80 + 0.06 * k), 0), h * (0.0375 - 0.0012 * k), h * (0.0365 - 0.0012 * k), h * 0.025, 12)
	cyl("concrete", at + Vector3(0, h, 0), h * 0.036, h * 0.036, h * 0.012, 12)


## 天津的电视塔（1991 年立在水上公园边上）：细高的一根、八成高的地方一个碟子、顶上的天线。全城哪儿都看得见
func tv_tower(at: Vector3, h: float) -> void:
	cyl("plaster_far", at, h * 0.040, h * 0.016, h * 0.64, 12)
	cyl("plaster_far", at + Vector3(0, h * 0.600, 0), h * 0.020, h * 0.062, h * 0.030, 18)
	cyl("glass_far", at + Vector3(0, h * 0.630, 0), h * 0.064, h * 0.064, h * 0.022, 18)
	cyl("plaster_far", at + Vector3(0, h * 0.652, 0), h * 0.062, h * 0.030, h * 0.026, 18)
	cyl("plaster_far", at + Vector3(0, h * 0.678, 0), h * 0.011, h * 0.008, h * 0.12, 8)
	cyl("sign_red", at + Vector3(0, h * 0.798, 0), h * 0.006, h * 0.004, h * 0.10, 6)
	cyl("paint", at + Vector3(0, h * 0.898, 0), h * 0.004, h * 0.002, h * 0.10, 6)
	cyl("lantern", at + Vector3(0, h, 0), h * 0.006, h * 0.006, h * 0.010, 6)


# ======================================================================
# 小零件
# ======================================================================

## 一间敞着的屋子（铺面里头）：后墙、两侧、天花、地面。屋里自动登记成不下雪、不淋雨的盒子
func _room(x0: float, x1: float, y0: float, y1: float, z: float, depth: float, wall_key: String, floor_key: String) -> void:
	_dry(Vector3(x0, y0 - 0.05, z - depth), Vector3(x1, y1 - 0.05, z))
	bx(wall_key, x0, x1, y0, y1, z - depth - 0.1, z - depth)
	bx(wall_key, x0 - 0.1, x0, y0, y1, z - depth, z - 0.3)
	bx(wall_key, x1, x1 + 0.1, y0, y1, z - depth, z - 0.3)
	bx(wall_key, x0, x1, y1, y1 + 0.1, z - depth, z - 0.3)
	bx(floor_key, x0, x1, y0 - 0.02, y0 + 0.005, z - depth, z)


func _folding_table(at: Vector3, stools := true) -> void:
	bx("metal_white", at.x - 0.38, at.x + 0.38, 0.68, 0.71, at.z - 0.3, at.z + 0.3)
	for dx in [-0.33, 0.33]:
		for dz in [-0.25, 0.25]:
			bx("metal", at.x + dx - 0.015, at.x + dx + 0.015, 0.0, 0.68, at.z + dz - 0.015, at.z + dz + 0.015)
	if stools:
		for sx in [at.x - 0.55, at.x + 0.55]:
			bx("sign_red", sx - 0.14, sx + 0.14, 0.3, 0.33, at.z - 0.12, at.z + 0.12)
			for dx in [-0.11, 0.11]:
				bx("metal", sx + dx - 0.012, sx + dx + 0.012, 0.0, 0.3, at.z - 0.1, at.z + 0.1)


## 二八自行车：两个大轮子、三角大梁、车把、车座、后架。upside = 倒扣着修
func _bike(at: Vector3, yaw: float, upside: bool, frame_key: String) -> void:
	var r := 0.33
	var wb := 1.1
	var b := Basis(Vector3.UP, yaw)
	if upside:
		b = b * Basis(Vector3.FORWARD, PI)
	var lift := 0.0 if not upside else 1.02
	var o := at + Vector3(0, lift, 0)
	var rear := o + b * Vector3(-wb / 2.0, r, 0)
	var front := o + b * Vector3(wb / 2.0, r, 0)
	_ring_b("rubber", rear, r, 0.022, b)
	_ring_b("rubber", front, r, 0.022, b)
	_ring_b("chrome", rear, r * 0.92, 0.008, b)
	_ring_b("chrome", front, r * 0.92, 0.008, b)
	var seat := o + b * Vector3(-0.2, 0.95, 0)
	var head := o + b * Vector3(0.38, 0.98, 0)
	var crank := o + b * Vector3(-0.05, 0.3, 0)
	for seg in [[rear, crank], [crank, seat], [seat, head], [crank, head], [head, front], [rear, seat]]:
		tube(frame_key, PackedVector3Array([seg[0], seg[1]]), 0.018, 5)
	tube("chrome", PackedVector3Array([head, head + b * Vector3(-0.05, 0.12, 0.28)]), 0.012, 5)
	tube("chrome", PackedVector3Array([head, head + b * Vector3(-0.05, 0.12, -0.28)]), 0.012, 5)
	Kit.box_into(_tool("rubber"), Vector3(0.24, 0.05, 0.11), Transform3D(b, seat + b * Vector3(0, 0.04, 0)))
	Kit.box_into(_tool(frame_key), Vector3(0.36, 0.02, 0.12), Transform3D(b, o + b * Vector3(-0.55, 0.78, 0)))


func _ring(key: String, c: Vector3, r: float, t: float) -> void:
	_ring_b(key, c, r, t, Basis())


## 一圈管子（车轮、轮胎）：在 b 的 XY 面上
func _ring_b(key: String, c: Vector3, r: float, t: float, b: Basis) -> void:
	var pts := PackedVector3Array()
	for i in 21:
		var a := TAU * float(i) / 20.0
		pts.append(c + b * Vector3(cos(a) * r, sin(a) * r, 0))
	tube(key, pts, t, 6)


func _wire(a: Vector3, b: Vector3, sag: float) -> void:
	var pts := PackedVector3Array()
	for i in 13:
		var t := float(i) / 12.0
		var p := a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		pts.append(p)
	tube("metal", pts, 0.009, 4)


func _street_lamp(at: Vector3) -> void:
	cyl("metal", at, 0.055, 0.038, 4.8, 8)
	# 铸铁的底座和两道箍，下头贴着小广告撕剩的白印子
	cyl("metal", at, 0.13, 0.12, 0.1, 10)
	cyl("metal", at + Vector3(0, 0.1, 0), 0.1, 0.062, 0.34, 10)
	for y: float in [0.46, 2.6]:
		cyl("metal", at + Vector3(0, y, 0), 0.066, 0.066, 0.04, 10)
	bx("paper", at.x - 0.035, at.x + 0.035, at.y + 1.3, at.y + 1.42, at.z + 0.05, at.z + 0.056)
	var top := at + Vector3(0, 4.8, 0)
	# 灯臂伸到马路上（朝镜头这边），灯照着人行道和人，不贴着墙打出一块亮斑
	var arm := PackedVector3Array([top, top + Vector3(0, 0.25, 0.3), top + Vector3(0, 0.3, 1.1), top + Vector3(0, 0.22, 1.5)])
	tube("metal", arm, 0.03, 6)
	var head := top + Vector3(0, 0.12, 1.5)
	bx("metal", head.x - 0.18, head.x + 0.18, head.y, head.y + 0.1, head.z - 0.28, head.z + 0.28)
	bx("lamp", head.x - 0.15, head.x + 0.15, head.y - 0.03, head.y, head.z - 0.24, head.z + 0.24)
	_add_lamp(head + Vector3(0, -0.3, 0), Color(1.0, 0.72, 0.42), 10.0, 1.8, 0.0, HIGH_LAMP)


func _lamp_post(at: Vector3, h: float, k: float) -> void:
	cyl("metal", at, 0.025, 0.02, h, 6)
	bx("lamp", at.x - 0.08, at.x + 0.08, at.y + h - 0.12, at.y + h, at.z - 0.08, at.z + 0.08)
	_add_lamp(at + Vector3(0, h - 0.2, 0.2), Color(1.0, 0.8, 0.55), 4.0, 1.4 * k)


## 木杆子挑一只白铁罩的灯泡：乡下的地头、海边的沙滩
func _pole_bulb(at: Vector3, h: float, side := 1.0, fall := 0.85) -> void:
	cyl("wood", at, 0.055, 0.042, h, 7)
	tube("wood", PackedVector3Array([at + Vector3(0, h - 0.12, 0), at + Vector3(side * 0.62, h + 0.02, 0.12)]), 0.024, 5)
	tube("metal", PackedVector3Array([at + Vector3(0, h - 0.5, 0), at + Vector3(side * 0.34, h - 0.06, 0.06)]), 0.012, 4)
	var b := at + Vector3(side * 0.56, h - 0.3, 0.12)
	tube("metal", PackedVector3Array([b + Vector3(0, 0.3, 0), b + Vector3(0, 0.08, 0)]), 0.008, 4)
	cyl("metal_white", b, 0.17, 0.035, 0.11, 12)
	cyl("lamp", b + Vector3(0, -0.075, 0), 0.03, 0.045, 0.08, 8)
	_add_lamp(b + Vector3(0, -0.2, 0.3 if fall > HIGH_LAMP else 1.6), Color(1.0, 0.82, 0.54), 7.5, 1.5, 0.0, fall)  # 高杆灯往镜头这边挪，照得到人的正脸


func _lamp_wall(at: Vector3) -> void:
	bx("metal", at.x - 0.1, at.x + 0.1, at.y, at.y + 0.08, at.z - 0.1, at.z + 0.1)
	bx("lamp", at.x - 0.08, at.x + 0.08, at.y - 0.03, at.y, at.z - 0.08, at.z + 0.08)
	_add_lamp(at + Vector3(0, -0.2, 0), Color(1.0, 0.78, 0.5), 6.0, 1.3)


func _shop_light(at: Vector3, k: float) -> void:
	_add_lamp(at, Color(1.0, 0.82, 0.58), 5.5, 1.5 * k, 0.35)


const HIGH_LAMP := 0.62

## 一盏灯：夜里 stage3d 按钟点开；day 白天也留一点（店里开着灯）
## fall 是衰减：着色器在 0.30 切硬边，默认 0.85 只照得到 4 米以内；挂得更高的灯给 HIGH_LAMP，不然地上只剩一圈网点
func _add_lamp(at: Vector3, col: Color, rng: float, energy: float, day := 0.0, fall := 0.85) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = col
	l.omni_range = rng
	l.omni_attenuation = fall  # 圈有多大由 range 定，圈里一样亮（set_light.gdshaderinc 的 lamp_lit 切硬边）
	l.light_energy = energy
	l.set_meta("energy", energy)
	l.set_meta("day", day)
	l.shadow_enabled = false
	l.visible = false
	add_child(l)
	lamps.append([l, 1.0])


func _lantern(at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Kit.ellipsoid(Vector3(0.16, 0.19, 0.16), 14, 10)
	mi.material_override = _mat("lantern")
	mi.position = at
	add_child(mi)
	bx("sign_ink", at.x - 0.08, at.x + 0.08, at.y + 0.17, at.y + 0.22, at.z - 0.08, at.z + 0.08)
	bx("sign_ink", at.x - 0.08, at.x + 0.08, at.y - 0.22, at.y - 0.17, at.z - 0.08, at.z + 0.08)


## 写着价钱的牌子：五个年代（LOOKS 的次序）各写一句，跟着 set_look 换。写死的价钱过二十年就不对了（docs/MONEY.md 第四节）
func _tag(texts: Array, at: Vector3, px: float, col: Color) -> Label3D:
	var l := _label(str(texts[maxi(0, LOOKS.find(look))]), at, px, col)
	_tags.append([l, texts])
	return l


func _label(text: String, at: Vector3, px: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = P.font()
	l.font_size = 96
	l.pixel_size = px * 0.45
	l.modulate = col
	l.outline_size = 0
	l.position = at
	l.double_sided = false
	l.shaded = true
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.line_spacing = -8.0
	if at.z < -0.6:   # 人身后的字要不透明，身后那层虚（stage3d._sync_back）才带得上它，不然墙虚了字还浮在上头
		l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	add_child(l)
	return l


## 树：主干分几杈往上，杈子顶上一团团树冠（季节换颜色，冬天只剩枝子）
func _tree(at: Vector3, s: float, kind: String) -> void:
	var trunk_h := 2.6 * s
	tube("trunk", PackedVector3Array([at, at + Vector3(0.05, trunk_h * 0.5, 0.02), at + Vector3(-0.05, trunk_h, 0.0)]), 0.16 * s, 8, 0.11 * s)
	var crown := at + Vector3(0, trunk_h, 0)
	var tips: Array = []
	var limbs: Array = []
	for i in 5:
		var a := TAU * float(i) / 5.0 + _rng.randf() * 0.5
		var tip := crown + Vector3(cos(a) * 1.3 * s, (1.2 + _rng.randf() * 1.1) * s, sin(a) * 0.9 * s)
		var limb := PackedVector3Array([crown, crown.lerp(tip, 0.5) + Vector3(0, 0.25 * s, 0), tip])
		tube("trunk", limb, 0.08 * s, 6, 0.025 * s)
		limbs.append([limb, 0.08 * s, 0.025 * s])
		tips.append(tip)
	Twigs.grow(self, limbs, s, kind)
	var mat := ShaderMaterial.new()
	mat.shader = FOLIAGE
	var holder := Node3D.new()
	holder.position = at
	add_child(holder)
	# 树冠：枝头一团团（模型树的海绵团），中间再填几团，外圈的小、里头的大
	var clumps: Array = []
	for t in tips:
		clumps.append([(t as Vector3), 0.75])
		clumps.append([(t as Vector3).lerp(crown, 0.35) + Vector3(0, 0.35 * s, 0), 0.65])
	for i in 7:
		var a2 := TAU * float(i) / 7.0 + 0.3
		var rr := _rng.randf_range(0.4, 1.3) * s
		clumps.append([crown + Vector3(cos(a2) * rr, (1.5 + _rng.randf() * 1.3) * s, sin(a2) * rr * 0.7), 0.6])
	clumps.append([crown + Vector3(0, 2.7 * s, 0), 0.7])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shade: SurfaceTool = null
	if at.z >= -7.0:   # 远处的树：影子落在看不见的地上，不进阴影图
		shade = SurfaceTool.new()
		shade.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in clumps:
		var r: float = (float(c[1]) + _rng.randf() * 0.2) * s * (0.85 if kind == "willow" else 1.0)
		var off: Vector3 = (c[0] as Vector3) - at + (Vector3(0, -0.6 * s, 0) if kind == "willow" else Vector3.ZERO)
		_crown(st, off, Vector3(r * 1.1, r * (1.35 if kind == "willow" else 0.82), r), 26, 0.62 * s, shade)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)
	if shade != null:
		var dark := MeshInstance3D.new()
		dark.name = "crown_shade"
		dark.mesh = shade.commit()
		dark.material_override = mat
		dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		holder.add_child(dark)
	_foliage.append([holder, mat, kind])


## 树冠里实心的芯。顶点色、UV 都写上，和叶片同一个格式：append_from 一张没有这两样的网格，后头的叶片就丢了 UV
func _core(st: SurfaceTool, r: Vector3, xf: Transform3D, seg: int, rings: int) -> void:
	var a := Kit.ellipsoid(r, seg, rings).surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i in v.size():
		st.set_color(Color.WHITE)
		st.set_normal(xf.basis * n[i])
		st.set_uv(Vector2.ZERO)
		st.add_vertex(xf * v[i])


## 一团叶子：里头一个深色的芯，朝镜头这半边插一圈叶片。叶片的法线用团的朝向，整团才分得出亮暗两块
## shade：另记一份给阴影图，叶片照抄，芯粗一档
## core：芯子占几成；叶子稀的树（银杏）小一点，从底下看上去才不是一个个球
func _crown(st: SurfaceTool, c: Vector3, r: Vector3, cards: int, size: float, shade: SurfaceTool = null, far := false, core := 0.86) -> void:
	_core(st, r * core, Transform3D(Basis(), c), 6 if far else 8, 4 if far else 6)      # 芯子外头插满了叶片，边又被着色器啃成毛的，八棱看不出来
	var into := [st] if shade == null else [st, shade]
	if shade != null:
		_core(shade, r * 0.86, Transform3D(Basis(), c), 6, 4)
	for i in cards:
		# 撒在朝镜头的大半个球面上
		var v := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.9, 1.0), _rng.randf_range(-0.25, 1.0))
		if v.length_squared() < 0.02:
			continue
		v = v.normalized()
		var at := c + Vector3(v.x * r.x, v.y * r.y, v.z * r.z) * _rng.randf_range(0.86, 1.06)
		# 片子大致朝镜头，叶尖朝外
		var up := Vector3(v.x, v.y + 0.12, 0.0)
		up = up.normalized() if up.length_squared() > 0.01 else Vector3.UP
		up = up.rotated(Vector3.BACK, _rng.randf_range(-0.7, 0.7))
		var right := up.cross(Vector3(v.x * 0.35, v.y * 0.35, 1.0).normalized()).normalized()
		var h := size * _rng.randf_range(0.42, 0.62)
		var n := Vector3(v.x / r.x, v.y / r.y, v.z / r.z).normalized()
		var tint := Color(_rng.randf(), 0, 0)
		var q := [at - right * h - up * h, at + right * h - up * h, at + right * h + up * h, at - right * h + up * h]
		var uv := [Vector2(2, 0), Vector2(3, 0), Vector2(3, 1), Vector2(2, 1)]
		if shade != null and i % 2 == 1:      # 影子里只要叶片的一半：芯是实的，叶片只管把影子的边弄毛
			into = [st]
		elif shade != null:
			into = [st, shade]
		for k in [0, 2, 1, 0, 3, 2]:
			for t: SurfaceTool in into:
				t.set_color(tint)
				t.set_normal(n)
				t.set_uv(uv[k])
				t.add_vertex(q[k])


# ----------------------------------------------------------------------
# 地上的零碎：草丛、贴地的色块、长条、石头。平地上没有这些就是一块色板。
# 用自己的随机数，加一处不会把别处摆好的东西挪了位置
# ----------------------------------------------------------------------

var _deco := RandomNumberGenerator.new()
const TUFT_COL := {"spring": "#86b35c", "summer": "#5f9a49", "autumn": "#b99c50", "winter": "#978d74"}


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
	for p in [a, b, c]:
		st.set_color(col)
		st.set_normal(n)
		st.set_uv(Vector2(p.x, p.z))
		st.add_vertex(p)


## 一片草丛：n 丛撒在 x0..x1、z0..z1 里，一丛五六根叶子。法线朝上，和脚下的草地吃一样的光；颜色跟着季节（set_season）
func _tufts(x0: float, x1: float, z0: float, z1: float, n: int, h := 0.16, y := -0.02) -> void:
	var st := _tool("tuft")
	for i in n:
		var c := Vector3(_deco.randf_range(x0, x1), y, _deco.randf_range(z0, z1))
		var k := _deco.randf_range(0.7, 1.3)
		var base := _deco.randf_range(0.78, 1.12)
		for j in 6:
			var lean := (float(j) - 2.5) / 2.5
			var foot := c + Vector3(lean * 0.05 * k, 0.0, _deco.randf_range(-0.03, 0.03))
			var tip := foot + Vector3(lean * h * 0.75 + _deco.randf_range(-0.03, 0.03), h * k * (1.15 - absf(lean) * 0.5), _deco.randf_range(-0.03, 0.05))
			var w := 0.016 * k
			var t := base * (0.86 if j % 2 else 1.12)
			_tri(st, foot + Vector3(-w, 0, 0), tip, foot + Vector3(w, 0, 0), Vector3.UP, Color(t, t, t * 0.94))


## 只有某几季才有的一批道具：items = [[名字, 位置, 朝向, 大小], …]，后两样可以不写。在 set_season 之前调，别夹在 _begin / _commit 中间
func _props_in(seasons: Array, items: Array, prints: Array = []) -> void:
	var nd := Node3D.new()
	nd.name = "props_" + str(seasons[0])
	add_child(nd)
	_begin()
	for it: Array in items:
		prop(str(it[0]), it[1], float(it[2]) if it.size() > 2 else 0.0, float(it[3]) if it.size() > 3 else 1.0)
	for p: Array in prints:
		_snow_prints(float(p[0]), float(p[1]), float(p[2]))
	_commit(nd, false)
	_by_season.append([nd, seasons])


## 雪地上一行脚印，从 x0 走到 x1。法线朝镜头：朝上的面会被积雪盖白
func _snow_prints(x0: float, x1: float, z: float, y := 0.014) -> void:
	var st := _tool("mark")
	var n := int(absf(x1 - x0) / 0.36)
	var dir := signf(x1 - x0)
	for i in n:
		var c := Vector3(x0 + dir * i * 0.36, y, z + (0.075 if i % 2 else -0.075) + sin(i * 0.31) * 0.1)
		for part: Array in [[0.045, 0.085, 0.042], [-0.085, 0.045, 0.034]]:  # 前掌、后跟
			var m := c + Vector3(dir * float(part[0]), 0, 0)
			var rim := PackedVector3Array()
			for k in 8:
				var a := TAU * k / 8
				rim.append(m + Vector3(cos(a) * float(part[1]), 0, sin(a) * float(part[2])))
			for k in 8:
				_tri(st, m, rim[k], rim[(k + 1) % 8], Vector3.BACK, Color("#8fa3c4"))


## 贴在地上的一块不规则的色（土坑、湿印子、掉的叶子底下那滩）：y 要比地面高一点点
func _patch(at: Vector3, rx: float, rz: float, col: Color, seg := 14, rough := 0.22, key := "mark") -> void:
	var st := _tool(key)
	var rim := PackedVector3Array()
	var ph := _deco.randf() * TAU
	for i in seg:
		var a := TAU * i / seg
		var k := 1.0 + rough * (0.6 * sin(a * 3.0 + ph) + 0.4 * sin(a * 5.0 - ph * 2.0))
		rim.append(at + Vector3(cos(a) * rx * k, 0.0, sin(a) * rz * k))
	for i in seg:
		_tri(st, at, rim[i], rim[(i + 1) % seg], Vector3.UP, col)


## 贴在地上的一条（车辙、水线、沙纹）：沿 pts 走，宽 w，两头收尖
func _ribbon(pts: PackedVector3Array, w: float, col: Color) -> void:
	var st := _tool("mark")
	var n := pts.size()
	var l := PackedVector3Array()
	var r := PackedVector3Array()
	for i in n:
		var d := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := Vector3(d.z, 0.0, -d.x) * w * 0.5 * minf(1.0, 3.0 * minf(i, n - 1 - i) / float(n - 1))
		l.append(pts[i] + side)
		r.append(pts[i] - side)
	for i in n - 1:
		_tri(st, l[i], l[i + 1], r[i + 1], Vector3.UP, col)
		_tri(st, l[i], r[i + 1], r[i], Vector3.UP, col)


## 一块有棱有面的石头：一圈圈点往里外错开，每个面自己一个法线，亮面暗面是切出来的。
## size 是半径；朝上的面用 top 的颜色，侧面用 col，贴地那一圈用 foot（长了青苔、泡过水）
func _boulder(at: Vector3, size: Vector3, col: Color, top: Color, foot: Color, seg := 7) -> void:
	var rows := [[-0.12, 1.02], [0.3, 1.0], [0.72, 0.78], [1.0, 0.36]]
	var ring: Array = []
	var spin := _deco.randf() * TAU
	for r in rows:
		var row := PackedVector3Array()
		for i in seg:
			var a := TAU * (i + _deco.randf_range(-0.22, 0.22)) / seg + spin
			var k: float = float(r[1]) * _deco.randf_range(0.86, 1.1)
			row.append(Vector3(cos(a) * size.x * k, (float(r[0]) + _deco.randf_range(-0.07, 0.07)) * size.y, sin(a) * size.z * k))
		ring.append(row)
	var crest := Vector3(_deco.randf_range(-0.1, 0.1) * size.x, size.y * 1.04, _deco.randf_range(-0.1, 0.1) * size.z)
	var faces: Array = []
	for j in ring.size() - 1:
		for i in seg:
			var i2 := (i + 1) % seg
			faces.append([ring[j][i], ring[j + 1][i], ring[j + 1][i2], j])
			faces.append([ring[j][i], ring[j + 1][i2], ring[j][i2], j])
	for i in seg:
		faces.append([ring[-1][i], crest, ring[-1][(i + 1) % seg], 3])
	var st := _tool("boulder")
	var hull := _hull_tool() if at.z + size.z > HULL_BACK else null
	var fat := Vector3.ONE + Vector3(HULL_W / size.x, HULL_W / size.y, HULL_W / size.z) * 1.3
	for f in faces:
		var a: Vector3 = f[0]
		var b: Vector3 = f[1]
		var c: Vector3 = f[2]
		var n := (c - a).cross(b - a).normalized()
		if n.dot((a + b + c) / 3.0) < 0.0:  # 正面是顺时针：朝外
			n = -n
			var t := b
			b = c
			c = t
		var tint := foot if f[3] == 0 else (top if n.y > 0.62 else col)
		tint = tint * _deco.randf_range(0.93, 1.06)
		tint.a = 1.0
		_tri(st, at + a, at + b, at + c, n, tint)
		if hull != null:
			_tri(hull, at + a * fat, at + b * fat, at + c * fat, n, Color.WHITE)


## 人前头那一溜矮花池：[左, 右, z, 顶多高]。剧情镜头压低了拍，得从它上头看过去（shots3d.gd）
var fences: Array = []
## 哪张图、哪几处有前景的枝子：露天、边上真有树的地方（米；负的是从右往左探）。隔开放，走几步露一枝
const BOUGHS := {
	"street": [4.6, -15.8, 24.2, -35.6], "park": [3.4, -12.6, 21.8, -29.0], "zoo": [5.4, -15.0, 24.0, -34.6],
	"lane": [2.6, -12.4, 23.0], "village": [5.0, -15.4, 23.4, -32.0], "compound": [15.6, -23.4, 30.8],
	"villa": [16.2, -25.4, 34.4], "primary": [2.8, -25.2], "middle": [2.4], "fair": [3.0, -20.0, 38.0], "funfair": [4.0, -16.4, 31.0],
}

var _front_boughs: Array = []
var _bare: Array = []        ## 前景枝子的木头：冬天叶子没了，剩一根棍儿飘在天上，也收起来


## 镜头被别人接管的时候（拍照、剧情）收起来：机位一往前，这几枝就怼在脸上。树影留着
func show_boughs(on: bool) -> void:
	for n: Node3D in _front_boughs:
		n.visible = on and not (_season_now == "winter" and n in _bare)


## 镜头往前走，这几枝跟着往前让、小一圈：在画面里还是压在顶上那一成，不会走到镜头后头去。
## eye 相机这会儿在哪，whole 整幅的时候该在哪，near 近了几倍
func ride_boughs(eye: Vector3, whole: Vector3, near: float) -> void:
	for n: Node3D in _front_boughs:
		n.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE / near), eye - whole / near)


func boughs(id: String) -> void:
	for x: float in BOUGHS.get(id, []):
		bough(absf(x), signf(x))


## 镜头跟前探进来的一枝（前景）：从画面顶上垂下来一截，暗的，压住最近的那一层，后头就显得深。
## 只占顶上一成多，不挡人；冬天不要（只剩一根棍儿）。shade 是头顶上看不见的那棵：只投影子，树影落在墙上地上
func bough(x: float, side := 1.0, shade := true, z := 3.1) -> void:
	var holder := Node3D.new()
	holder.name = "bough"
	add_child(holder)
	var mat := ShaderMaterial.new()
	mat.shader = FOLIAGE
	var rng := RandomNumberGenerator.new()
	rng.seed = int(x * 100.0) + 7
	var pts := PackedVector3Array([Vector3(x - side * 1.5, 3.85, z), Vector3(x - side * 0.5, 3.36, z - 0.1), Vector3(x + side * 0.35, 3.10, z), Vector3(x + side * 1.0, 3.02, z + 0.1)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.tube_into(st, pts, 0.035, 5, 0.012)
	var stem := _leaf_mesh(st, _mat("trunk"), GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	add_child(stem)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 5:
		var c := pts[0].lerp(pts[3], 0.24 + 0.19 * k) + Vector3(0, -0.13 + rng.randf() * 0.16, rng.randf() * 0.2)
		_crown(st, c, Vector3(0.36, 0.17, 0.2) * (1.1 - 0.12 * k), 9, 0.34)
	var front := _leaf_mesh(st, mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	holder.add_child(front)
	_front_boughs.append_array([stem, front])
	_bare.append(stem)
	if shade:
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 4:
			var c := Vector3(x - 3.2 + 1.1 * k, 5.5 + 0.5 * sin(k * 2.3 + x), 2.7 + 0.4 * cos(k * 1.7))
			_crown(st, c, Vector3(0.75, 0.45, 0.6), 12, 0.6)
		holder.add_child(_leaf_mesh(st, mat, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY))
	_foliage.append([holder, mat, "bough"])


func _leaf_mesh(st: SurfaceTool, mat: Material, casts: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = casts as GeometryInstance3D.ShadowCastingSetting
	return mi


func _hedge(at: Vector3, w: float, h: float) -> void:
	if at.z > 0.5:
		fences.append([at.x - w * 0.5 - 0.3, at.x + w * 0.5 + 0.3, at.z, at.y + h])
	var mat := ShaderMaterial.new()
	mat.shader = FOLIAGE
	mat.set_shader_parameter("sway", 0.2)
	var mi := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_crown(st, Vector3.ZERO, Vector3(w / 2.0, h, 0.4), int(18.0 * maxf(w, 1.0)), 0.42)
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = at
	add_child(mi)
	_foliage.append([mi, mat, "hedge"])


# ======================================================================
# ======================================================================
# 年代、季节
# ======================================================================

## 年代：_era_nodes 整批开关（派生的图要换店招之类，覆盖了记得 super.set_look）
func set_look(p_look: String) -> void:
	look = p_look
	var i := LOOKS.find(look)
	if i < 0:
		i = 0
	for e in _era_nodes:
		(e[0] as Node3D).visible = i >= int(e[1]) and i <= int(e[2])
	for t in _tags:
		(t[0] as Label3D).text = str(t[1][i])



var _tags: Array = []  ## [Label3D, 五个年代各写什么]，_tag 挂的
var _by_season: Array = []  ## [Node3D, 哪几季有]，_props_in 搭的


func set_season(season: String) -> void:
	_season_now = season
	if season == "winter":
		Twigs.sprout(self)
	for g: Array in _by_season:
		(g[0] as Node3D).visible = season in (g[1] as Array)
	if _mats.has("crowdcard"):  # 远处的人也换季：夏天、冬天各有一张（tools/shots/crowd_atlas.gd）
		(_mats.crowdcard as ShaderMaterial).set_shader_parameter("sheet", load("res://art3d/crowd/crowd%s.png" % ("_" + season if season in ["summer", "winter"] else "")))
	if _mats.has("tuft"):
		(_mats["tuft"] as ShaderMaterial).set_shader_parameter("col_a", Color(str(TUFT_COL.get(season, TUFT_COL.summer))))
	_tint_leaves()


## 树叶的颜色：季节定底子，再往这会儿的歌那边偏
func _tint_leaves() -> void:
	var season := _season_now
	# 场景比人低一档饱和：叶子的暗面靠墨绿，亮面是一块平的
	var cols := {
		"spring": [Color("#3f6b58"), Color("#9db368")],
		"summer": [Color("#274f48"), Color("#6f9450")],
		"autumn": [Color("#7c3f38"), Color("#d6963f")],
		"winter": [Color("#4c4a48"), Color("#7c776a")],
	}
	var c: Array = cols.get(season, cols.summer)
	for f in _foliage:
		var mat: ShaderMaterial = f[1]
		var kind: String = f[2]
		var a: Color = c[0]
		var b: Color = c[1]
		if kind == "willow" and season != "autumn":
			a = a.darkened(0.13)
			b = b.lightened(0.07)
		elif kind == "willow":  # 柳树秋天是黄的，不红
			a = Color("#a37a26")   # 底子要亮：傍晚的光一压，深一点的黄就成了褐
			b = Color("#efc646")
		elif kind == "maple" and season == "autumn":  # 黄栌、枫树红透了
			a = Color("#9c2f2c")
			b = Color("#ee6a34")
		elif kind == "far_maple":   # 隔着河的红叶：空气会洗淡，先多给几成
			a = {"autumn": Color("#8c1c20"), "spring": Color("#2f6a4c"), "summer": Color("#1f4c42")}.get(season, a)
			b = {"autumn": Color("#ff5a22"), "spring": Color("#a6cc62"), "summer": Color("#6ea04c")}.get(season, b)
		elif kind == "bamboo":      # 竹子四季都绿，秋天只是黄一点
			a = {"spring": Color("#4c7d3e"), "autumn": Color("#7f8c38"), "winter": Color("#486a4a")}.get(season, Color("#2f6c42"))
			b = {"spring": Color("#b8d06a"), "autumn": Color("#dccb62"), "winter": Color("#9db06e")}.get(season, Color("#92c254"))
		elif kind == "poplar":      # 胡杨：秋天金黄，不红；别的时候也比别的树黄一点
			a = {"spring": Color("#5d7d3e"), "autumn": Color("#c98a1c")}.get(season, Color("#4a7440"))
			b = {"spring": Color("#b4c662"), "autumn": Color("#ffd23c")}.get(season, Color("#9ab854"))
		if kind == "pine":          # 海边的松：一年到头墨绿
			a = Color("#23493f")
			b = Color("#7f9c50") if season != "winter" else Color("#6a8458")
		if kind == "hedge":
			a = Color("#24463f")
			b = Color("#5a7d4a")
		if _tone.get("leaf", []).size() == 2 and season != "winter":  # 跟着歌走；秋天的红黄留着，少偏一点
			var k := 0.24 if season == "autumn" else 0.5
			a = a.lerp(_tone.leaf[0], k)
			b = b.lerp(_tone.leaf[1], k)
		if kind == "bough":   # 前景压暗，亮的留给后头
			a = a.darkened(0.55)
			b = b.darkened(0.42)
		mat.set_shader_parameter("leaf", a)
		mat.set_shader_parameter("leaf2", b)
		(f[0] as Node3D).visible = season != "winter" or kind in ["hedge", "bamboo", "pine"]


## 颜色跟着歌走（stage3d 在换图、长大的时候喊）：树叶和水一起偏过去
func set_tone(t: Dictionary) -> void:
	_tone = t
	_tubes_on = float(t.neon)
	_show_tubes()
	for l: Array in lamps:
		if (l[0] as Node).has_meta("neon"):
			(l[0] as Light3D).light_color = (l[0].get_meta("plain") as Color).lerp(l[0].get_meta("neon"), _tubes_on)
	_tint_leaves()
	var m: ShaderMaterial = (get("_water_mat") as ShaderMaterial) if "_water_mat" in self else null
	if m != null:
		m.set_shader_parameter("tone", t.water if t.water != null else m.get_shader_parameter("deep"))
		m.set_shader_parameter("tone_k", 0.5 if t.water != null else 0.0)


## 每帧：只开镜头附近的灯（兼容渲染器一个东西最多吃八盏灯）
func tick(_delta: float, cam_x: float) -> void:
	for l in lamps:
		var light: OmniLight3D = l[0]
		l[1] = 1.0 if absf(light.position.x - cam_x) < 13.0 else 0.0
