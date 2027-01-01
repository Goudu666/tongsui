extends "res://scripts/world3d/place3d.gd"
## 四面能走的街的搭法底子（docs/TOWN3D.md）。画法还是 set3d / place3d 那一套，多了三样：
##   at(在哪, 朝哪, 搭什么)   在一个自己的坐标里搭（+Z 是脸），搭完整个转过去放好。横版那些铺面、门洞、棚子照样用，就是朝向随便；
##   side(长, 深, 第几面, …)  一栋房子的四面，每一面都当正脸搭；
##   flush()                  全搭完了一块地 24 米并成一件（砖、瓦、木头、玻璃都在一张料单上，见 _page），不在镜头里的整块不画。
## 单位米。X 往东，Z 往南（平面图的 y 往北，进来 Z = -y），地面 0。

const CELL := 24.0
const FINE := 12.0                        ## 走远了就不画的那些，格子切小一半，省得一大片跟着画
const REACH := {"touch": 22.0, "hull": 15.0, "flat": 25.0, "chalk": 25.0}   ## 小东西离主角多远就不画了（米）
const SHY := 25.0                         ## tier = 1 的细碎（盆、桶、瓶子）、贴在墙上的薄片多远以外不画
const HIGH := 2.7                         ## 比这高的（米）另算一层
const LINE := 8.0                         ## 描边最吃面，格子再小一号
const FAR_CELL := 48.0                        ## 天边那一圈：格子放大
const BOOK := preload("res://shaders/3d/town_surface.gdshader")
const CLOTH := preload("res://shaders/3d/town_cloth.gdshader")

var frame := Transform3D.IDENTITY         ## 眼下在哪个坐标里搭
var on_wall := false                      ## 正搭着房子的一面（side）：z = 0 是实墙，贴着它的那一面看不见，不出
var tier := 0                             ## 1：细碎，走远了不画
var away := false                         ## 正在搭天边那一圈：格子大，不投影
var _pages := {}                          ## 料 -> 料单上第几样
var _bulk := {}                           ## [格x, 格z, 哪一批, 远近档, 哪几季] -> Pile
var tris := 0
var when: Array = []                      ## 眼下搭的只有哪几季才有（season_only），空着就一年到头都在
var era := "old"                         ## 哪一套街景：old 九十年代、mil 千禧、now 现在。在 build_town() 以前给
var solids: Array = []                    ## 街上走不过去的东西：[正中 Vector3, 半宽 半深 Vector2, 朝哪, 多高]，给走路那边挡人用
## 街上自己立了站牌、搭了地铁口的站（plan.json「车站」的 id）。在这张单子里的，走路那边（walk/street.gd）就不再另立一根牌子。铺好一块往里添
var posted: Array = ["bus_hepan", "bus_xuexiao", "m_xuexiao", "bus_zhongxin", "m_zhongxin",
	"bus_laochang", "m_laochang", "coach", "rail", "bus_dayuan", "m_dayuan",
	"bus_yangfang", "boat_yangfang", "bus_zaoshi", "bus_gongyuan", "m_gongyuan", "boat_gongyuan"]


## 在 pos、朝 yaw 的一个坐标里搭：+Z 是脸。里头随便用 bx / wall / prop / _label / _add_lamp，搭完一起挪过去
func at(pos: Vector3, yaw: float, build_it: Callable) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), pos)
	var keep_frame := frame
	var from := get_child_count()
	var keep_grounds := _grounds
	var keep_touch := _touch
	var keep_wall := on_wall
	on_wall = false
	frame = frame * xf
	_grounds = []
	nested(func() -> void:
		build_it.call()
		_commit(self))
	for i in range(from, get_child_count()):   # 灯、字、热气这些单独的节点：跟着挪过去
		var n := get_child(i) as Node3D
		if n != null:
			n.transform = xf * n.transform
	_grounds = keep_grounds
	_touch = keep_touch
	on_wall = keep_wall
	frame = keep_frame


## 房子的一面：i = 0 正脸（+Z）、1 右手（+X）、2 后身、3 左手。build_it 拿到这一面多宽，x 从 -宽/2 到 宽/2，墙面在 z = 0
func side(length: float, depth: float, i: int, build_it: Callable) -> void:
	var yaw := PI * 0.5 * i
	var off := depth * 0.5 if i % 2 == 0 else length * 0.5
	at(Vector3(sin(yaw) * off, 0.0, cos(yaw) * off), yaw, func() -> void:
		on_wall = true
		build_it.call(length if i % 2 == 0 else depth))


## 平面图的坐标进引擎
static func pt(p: Variant, y := 0.0) -> Vector3:
	return Vector3(float(p[0]), y, -float(p[1]))


# ---------------------------------------------------------------- 并批

const GROUND := ["tarmac", "walk", "lane_ground", "yard_ground", "earth", "chalk", "lawn", "flagstone", "setts"]      ## 铺在地上的不描边

func _hull_ok(key: String, _z: float, size: Vector3) -> bool:
	if key in GROUND:
		return false
	return super._hull_ok(key, 0.0, size)


func set_sky_tint(c: Color) -> void:
	super.set_sky_tint(c)
	(_mat("book") as ShaderMaterial).set_shader_parameter("sky_tint", c)


func set_mirror(t: Texture2D) -> void:
	super.set_mirror(t)
	(_mat("book") as ShaderMaterial).set_shader_parameter("last_shot", t)
	(_mat("book") as ShaderMaterial).set_shader_parameter("mirror_on", 1.0 if t != null else 0.0)


## 带朝向的料：瓦垄、地砖顺着房子、顺着街。名字后头跟 @角度，六度一档：差两三度看不出来，几堵墙就能并成一批
func along(key: String) -> String:
	return "%s@%d" % [key, posmod(snappedi(roundi(rad_to_deg(frame.basis.get_euler().y)), 6), 180)]


func _mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	if key == "book":
		var m := ShaderMaterial.new()
		m.shader = BOOK
		BOOK.set_default_texture_parameter("grain", GRAIN)
		m.set_shader_parameter("sky_tint", _sky_tint)
		_mats[key] = m
		return m
	if key == "shade":
		_mats[key] = StandardMaterial3D.new()
		return _mats[key]
	if key == "cloth":
		var c := ShaderMaterial.new()
		c.shader = CLOTH
		_mats[key] = c
		return c
	if key == "touch":
		var t := ShaderMaterial.new()
		t.shader = CONTACT
		_mats[key] = t
		return t
	if key == "hull":
		var h := ShaderMaterial.new()
		h.shader = HULL
		h.render_priority = -8
		_mats[key] = h
		return h
	return super._mat(key)


## 没花纹的料并成三份（哑的、漆面、亮的），颜色写进顶点。返回并进哪一份，不并就原样
func _plain(key: String) -> String:
	if key in ["c", "enamel", "shiny", "flat", "props", "hull", "touch", "cloth", "glow", "ember", "lamp", "hearth", "lantern", "vitrine", "tuft", "mark", "boulder"] or "@" in key or extra_glow.has(key) or GLOW.has(key):
		return key
	if not (extra_mats.has(key) or MATS.has(key)):
		return key
	var d: Array = extra_mats[key] if extra_mats.has(key) else MATS[key]
	if int(d[0]) != 0:
		return key
	return "c" if float(d[4]) > 0.6 else ("enamel" if float(d[4]) > 0.36 else "shiny")


func _dyed(arr: Array, col: Color) -> Array:
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	for i in cols.size():
		var c := cols[i]
		cols[i] = Color(c.r * col.r, c.g * col.g, c.b * col.b, c.a)
	arr[Mesh.ARRAY_COLOR] = cols
	return arr


## 料单：几十样料用一份材质画（town_surface.gdshader），顶点里写着是第几样。不上单子的（布、描边、脚影、透明的）返回 -1
func _page(key: String) -> int:
	if _pages.has(key):
		return _pages[key]
	var base := key.get_slice("@", 0).trim_suffix("~")
	if base in LOOSE or not (extra_mats.has(base) or MATS.has(base)):
		return -1
	var book := _mat("book") as ShaderMaterial
	if not _pages.has(base):
		_pages[base] = _leaves.size()
		_leaves.append(base)
		assert(_leaves.size() <= 64, "料单只有六十四格")
		var d: Array = extra_mats[base] if extra_mats.has(base) else MATS[base]
		var g: Array = extra_glow.get(base, GLOW.get(base, [0.0, "#000000"]))
		for q: Array in [["book_a", str(d[1]), float(d[0]) + minf(float(d[7]), 0.99)], ["book_b", str(d[2]), float(d[6])], ["book_d", str(g[1]), float(g[0])]]:
			var c := Color(q[1])
			_book[q[0]].append(Vector4(c.r, c.g, c.b, q[2]))
		_book["book_c"].append(Vector4((d[3] as Vector2).x, (d[3] as Vector2).y, d[4], d[5]))
		for k: String in _book:
			var full: PackedVector4Array = (_book[k] as PackedVector4Array).duplicate()
			full.resize(64)
			book.set_shader_parameter(k, full)
	_pages[key] = _pages[base]
	return _pages[key]


const LOOSE := ["hull", "touch", "cloth", "vitrine", "tuft", "crowdcard"]
var _leaves: Array = []
var _book := {"book_a": PackedVector4Array(), "book_b": PackedVector4Array(), "book_c": PackedVector4Array(), "book_d": PackedVector4Array()}


## 搭的过程里一直拿成串的数（SurfaceTool.commit_to_arrays），到 flush() 才做成网格：网格交给显卡再读回来，一来一回都要画面那边应一声，
## 手机上慢，在后台搭（walk.gd 的 _scout）的时候更是一回等一帧。
## shadow：0 不投 1 投 2 只投影
func _pour(key: String, mesh: Array, shadow: int) -> void:
	if _hollow(mesh):
		return
	var page := _page(key)
	if page < 0:
		_lay(key, mesh, 1 if tier > 0 or REACH.has(key) else 0)
		return
	var big := mesh
	var bits: Array = []
	if tier == 0 and key in CRUMBLY:
		var two := _sift(mesh)
		big = two[0]
		bits = two[1]
	if shadow > 0 and not away and not key.get_slice("@", 0) in GROUND:
		_shade(big)
	if shadow == 2:
		return
	var turn := deg_to_rad(float(key.get_slice("@", 1))) if "@" in key else 0.0
	_lay("book", _write(big, page, turn), 1 if tier > 0 or REACH.has(key) else (2 if key == "props" else 0))
	_lay("book", _write(bits, page, turn), 2)


## 一件东西写上它是料单上的第几样。一律补齐颜色、带上索引：有的带有的不带，SurfaceTool 并到一起会悄悄丢面
func _write(src: Array, page: int, turn: float) -> Array:
	if _hollow(src):
		return []
	var n := (src[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV]:
		arr[k] = src[k]
	if arr[Mesh.ARRAY_COLOR] == null:
		var white := PackedColorArray()
		white.resize(n)
		white.fill(Color.WHITE)
		arr[Mesh.ARRAY_COLOR] = white
	var two := PackedVector2Array()
	two.resize(n)
	if arr[Mesh.ARRAY_TEX_UV] == null:
		arr[Mesh.ARRAY_TEX_UV] = two.duplicate()
	two.fill(Vector2(page, turn))
	arr[Mesh.ARRAY_TEX_UV2] = two
	arr[Mesh.ARRAY_INDEX] = src[Mesh.ARRAY_INDEX] if src[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(n))
	return arr


static func _hollow(arr: Array) -> bool:
	return arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null or (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty()


## 投影子的单出一件，只有位置：影子那一遍一块地也只画一次。太细的（顶点色的 a 不满）和碎的不投
func _shade(src: Array) -> void:
	if _hollow(src):
		return
	var ix: PackedInt32Array = src[Mesh.ARRAY_INDEX] if src[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range((src[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))
	if src[Mesh.ARRAY_COLOR] != null:
		var cols: PackedColorArray = src[Mesh.ARRAY_COLOR]
		var thick := PackedInt32Array()
		for i in range(0, ix.size(), 3):
			if cols[ix[i]].a >= 0.75:
				thick.append_array([ix[i], ix[i + 1], ix[i + 2]])
		ix = thick
	if ix.is_empty():
		return
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = src[Mesh.ARRAY_VERTEX]
	arr[Mesh.ARRAY_INDEX] = ix
	_lay("shade", arr, 0)


const CRUMBLY := ["c", "enamel", "shiny"]   ## 货架上的瓶瓶罐罐、桌腿、把手都在这几样料里
const CRUMB := 0.35                         ## 三角形最长的边不到这么长（米）算碎的：不投影，离远了不画
const CRUMB_END := 34.0                     ## 三十四米外一拃长的东西只有几个像素

## 把一批面分成 [大的, 碎的]
func _sift(arr: Array) -> Array:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ix := PackedInt32Array()
	if arr[Mesh.ARRAY_INDEX] != null:
		ix = arr[Mesh.ARRAY_INDEX]
	if ix.is_empty():
		ix.resize(v.size())
		for i in v.size():
			ix[i] = i
	var big := PackedInt32Array()
	var small_ := PackedInt32Array()
	var lim := CRUMB * CRUMB
	for i in range(0, ix.size(), 3):
		var a := v[ix[i]]
		var b2 := v[ix[i + 1]]
		var c := v[ix[i + 2]]
		if a.distance_squared_to(b2) < lim and b2.distance_squared_to(c) < lim and c.distance_squared_to(a) < lim:
			small_.append_array([ix[i], ix[i + 1], ix[i + 2]])
		else:
			big.append_array([ix[i], ix[i + 1], ix[i + 2]])
	var out: Array = []      # 一律带索引：有的带有的不带，SurfaceTool 并到一起会悄悄丢面
	for part: PackedInt32Array in [big, small_]:
		if part.is_empty():
			out.append([])
			continue
		var m := arr.duplicate()
		m[Mesh.ARRAY_INDEX] = part
		out.append(_pick(m))
	return out


## 只留索引用得着的点：一批分成两批以后，不然两批都背着全部的点
static func _pick(arr: Array) -> Array:
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var n := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var to := PackedInt32Array()
	to.resize(n)
	to.fill(-1)
	var keep := PackedInt32Array()
	for i in ix.size():
		var k := ix[i]
		if to[k] < 0:
			to[k] = keep.size()
			keep.append(k)
		ix[i] = to[k]
	if keep.size() == n:
		return arr
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_INDEX] = ix
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var v2 := PackedVector3Array()
	v2.resize(keep.size())
	for i in keep.size():
		v2[i] = v[keep[i]]
	out[Mesh.ARRAY_VERTEX] = v2
	if arr[Mesh.ARRAY_NORMAL] != null:
		var w: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var w2 := PackedVector3Array()
		w2.resize(keep.size())
		for i in keep.size():
			w2[i] = w[keep[i]]
		out[Mesh.ARRAY_NORMAL] = w2
	if arr[Mesh.ARRAY_COLOR] != null:
		var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		var c2 := PackedColorArray()
		c2.resize(keep.size())
		for i in keep.size():
			c2[i] = c[keep[i]]
		out[Mesh.ARRAY_COLOR] = c2
	if arr[Mesh.ARRAY_TEX_UV] != null:
		var u: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var u2 := PackedVector2Array()
		u2.resize(keep.size())
		for i in keep.size():
			u2[i] = u[keep[i]]
		out[Mesh.ARRAY_TEX_UV] = u2
	return out


## 一格一批的面，越摞越多，最后做成一件
class Pile:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
	var ix := PackedInt32Array()
	var bare := true               ## 进来的都不带索引：最后焊一遍

	func add(src: Array, xf: Transform3D) -> void:
		var base := v.size()
		var more: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
		var size := base + more.size()
		v.append_array(xf * more)
		if src[Mesh.ARRAY_NORMAL] != null:
			n.resize(base)
			n.append_array(Transform3D(xf.basis, Vector3.ZERO) * (src[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		if src[Mesh.ARRAY_COLOR] != null:
			c.resize(base)
			c.append_array(src[Mesh.ARRAY_COLOR])
		if src[Mesh.ARRAY_TEX_UV] != null:
			u.resize(base)
			u.append_array(src[Mesh.ARRAY_TEX_UV])
		if src[Mesh.ARRAY_TEX_UV2] != null:
			u2.resize(base)
			u2.append_array(src[Mesh.ARRAY_TEX_UV2])
		if src[Mesh.ARRAY_INDEX] == null:
			ix.append_array(PackedInt32Array(range(base, size)))
			return
		bare = false
		var on: PackedInt32Array = src[Mesh.ARRAY_INDEX]
		if base > 0:
			for i in on.size():
				on[i] += base
		ix.append_array(on)

	func mesh() -> ArrayMesh:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		for q: Array in [[Mesh.ARRAY_NORMAL, n], [Mesh.ARRAY_COLOR, c], [Mesh.ARRAY_TEX_UV, u], [Mesh.ARRAY_TEX_UV2, u2]]:
			if not q[1].is_empty():
				q[1].resize(v.size())
				arr[q[0]] = q[1]
		if bare:
			var st := SurfaceTool.new()
			st.create_from_arrays(arr)
			st.index()
			return st.commit()
		arr[Mesh.ARRAY_INDEX] = ix
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return out


static func _mid_of(v: PackedVector3Array) -> Vector3:
	var lo := v[0]
	var hi := v[0]
	for p: Vector3 in v:
		lo = lo.min(p)
		hi = hi.max(p)
	return (lo + hi) * 0.5


## far：0 一直画，1 小东西（格子也小），2 碎的、车和箱子，3 天边
func _lay(key: String, mesh: Array, far: int) -> void:
	if _hollow(mesh):
		return
	if away:
		far = 3
	var c := frame * _mid_of(mesh[Mesh.ARRAY_VERTEX])
	var cell: float = (LINE if key == "hull" else [FINE, FINE, FINE, FAR_CELL][far])
	var high := 1 if (far == 0 or far == 2) and key != "shade" and c.y > HIGH else 0      # 房顶、楼上单出一件：院墙后头只露出个房顶的，底下就不用画
	var id := [floori(c.x / cell), floori(c.z / cell), key, far, ",".join(PackedStringArray(when)), high]
	if not _bulk.has(id):
		_bulk[id] = Pile.new()
	(_bulk[id] as Pile).add(mesh, frame)


const NO_SHADOW := ["enamel", "glass", "glass_far", "vitrine", "lamp", "paper", "tuft", "mark", "bottle", "produce", "hull", "touch", "glow", "ember", "flat", "chalk"]

func _commit(parent: Node3D, shadows := true) -> void:
	if parent != self:
		super._commit(parent, shadows)
		return
	for key: String in _st:
		var m: Array = (_st[key] as SurfaceTool).commit_to_arrays()
		var to := _plain(key)
		if to != key and not _hollow(m):
			var d: Array = extra_mats[key] if extra_mats.has(key) else MATS[key]
			m = _dyed(m, Color(str(d[1])))
		_pour(to, m, 1 if shadows and not (key in NO_SHADOW or to in NO_SHADOW or key.ends_with("~") or key.begins_with("rail_")) else 0)
	_st = {}
	if _hull != null:
		_pour("hull", _hull.commit_to_arrays(), 0)
		_hull = null
	for k: int in _prop_st:
		_pour("props", (_prop_st[k] as SurfaceTool).commit_to_arrays(), 1 if shadows else 0)
	for k: int in _prop_lump:
		_pour("props", (_prop_lump[k] as SurfaceTool).commit_to_arrays(), 0)
	for k: int in _prop_box:
		if shadows:
			_pour("props", (_prop_box[k] as SurfaceTool).commit_to_arrays(), 2)
	for k: int in _prop_line:
		_pour("hull", (_prop_line[k] as SurfaceTool).commit_to_arrays(), 0)
	_prop_st = {}
	_prop_line = {}
	_prop_lump = {}
	_prop_box = {}
	_pour_touch()


## 落地的影：四边都有（横版那份背后不画）
func _pour_touch() -> void:
	var feet := _touch
	_touch = []
	if feet.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for f: Array in feet:
		var y: float = f[4]
		if y > 0.4:      # 台面、窗台上的不管
			continue
		var w: float = f[5]
		var inn := [Vector2(f[0], f[2]), Vector2(f[1], f[2]), Vector2(f[1], f[3]), Vector2(f[0], f[3])]
		var out := [Vector2(f[0] - w, f[2] - w), Vector2(f[1] + w, f[2] - w), Vector2(f[1] + w, f[3] + w), Vector2(f[0] - w, f[3] + w)]
		for i in 4:
			var j := (i + 1) % 4
			for q: Array in [[inn[i], 0.0], [out[i], 1.0], [out[j], 1.0], [inn[i], 0.0], [out[j], 1.0], [inn[j], 0.0]]:
				st.set_uv(Vector2(float(q[1]), float(f[6])))
				st.add_vertex(Vector3((q[0] as Vector2).x, y + 0.012, (q[0] as Vector2).y))
				n += 1
	if n > 0:
		_pour("touch", st.commit_to_arrays(), 0)


## 全搭完了：一格一格出网格
func flush() -> void:
	for id: Array in _bulk:
		var mi := MeshInstance3D.new()
		mi.mesh = (_bulk[id] as Pile).mesh()
		if id[2] != "shade":
			tris += (_bulk[id] as Pile).ix.size() / 3
		mi.name = "%s_%d%d_%d_%d" % [id[2], id[3], id[5], id[0], id[1]]
		mi.material_override = _mat(id[2])
		mi.cast_shadow = {"shade": GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "cloth": GeometryInstance3D.SHADOW_CASTING_SETTING_ON}.get(id[2], GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		if id[3] == 1:
			mi.visibility_range_end = float(REACH.get(id[2], SHY)) + (LINE if id[2] == "hull" else FINE) * 0.7
		elif id[3] == 2:
			mi.visibility_range_end = CRUMB_END
		add_child(mi)
		if id[4] != "":
			_by_season.append([mi, Array((id[4] as String).split(","))])
	_bulk = {}


## 只有这几套街景才搭。不搭就一点不花；随机数收好放回去，别的东西不跟着挪
func era_only(which: Array, build_it: Callable) -> void:
	var a := _rng.state
	var b2 := _deco.state
	if era in which:
		build_it.call()
	_rng.state = a
	_deco.state = b2


## 同一样东西，几套的字、颜色、料不一样：没写的那套用九十年代的
func pick(by: Dictionary) -> Variant:
	return by.get(era, by["old"])


## 只有这几季才有的东西
func season_only(seasons: Array, build_it: Callable) -> void:
	var keep := when
	at(Vector3.ZERO, 0.0, func() -> void:
		when = seasons
		build_it.call()
		_commit(self)
		when = keep)


## 灯笼：place3d 那份会先清掉手上这一批，所以先把手上的收好
func lantern(p: Vector3, s := 1.0, col := Color("#c8302a")) -> void:
	_commit(self)
	super.lantern(p, s, col)
	_begin()


## 走近了才画的细碎
func small(build_it: Callable) -> void:
	var keep := tier
	at(Vector3.ZERO, 0.0, func() -> void:
		tier = 1
		build_it.call()
		_commit(self)
		tier = keep)


## 这儿走不过去：给一个盒子
func solid(x0: float, x1: float, z0: float, z1: float, h := 1.0) -> void:
	solids.append([frame * Vector3((x0 + x1) * 0.5, 0.0, (z0 + z1) * 0.5), Vector2(absf(x1 - x0), absf(z1 - z0)) * 0.5, frame.basis.get_euler().y, h])


## 字：远了不画
func words(text: String, p: Vector3, px: float, col: Color, far := 60.0) -> Label3D:
	var l := _label(text, p, px, col)
	l.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	l.visibility_range_end = far
	return l


# ---------------------------------------------------------------- 只出看得见的面

const FF := 1          ## 一只盒子的六面：前（+Z）后 右 左 上 下
const BB := 2
const RR := 4
const LL := 8
const UU := 16
const DD := 32
const ALL := 63
const SHELF := FF | RR | LL | UU | DD      ## 贴墙的：背面不出
const BOX_FACES: Array = [[4, 5, 6, 7, Vector3.BACK], [1, 0, 3, 2, Vector3.FORWARD], [5, 1, 2, 6, Vector3.RIGHT],
		[0, 4, 7, 3, Vector3.LEFT], [7, 6, 2, 3, Vector3.UP], [0, 1, 5, 4, Vector3.DOWN]]

func _box6(st: SurfaceTool, size: Vector3, xf: Transform3D, col: Color, faces: int) -> void:
	if size.x + size.y + size.z - maxf(size.x, maxf(size.y, size.z)) - minf(size.x, minf(size.y, size.z)) < Kit.THIN:
		col.a *= 0.5
	var h := size * 0.5
	var c := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), h, Vector3(-h.x, h.y, h.z)]
	st.set_color(col)
	for k in 6:
		if faces & (1 << k) == 0:
			continue
		var f: Array = BOX_FACES[k]
		st.set_normal((xf.basis * (f[4] as Vector3)).normalized())
		for idx: int in [0, 2, 1, 0, 3, 2]:
			st.set_uv(Kit.FACE_UV[idx])
			st.add_vertex(xf * (c[f[idx]] as Vector3))


## 盒子。坐在地上的底面、贴在墙上的背面谁也看不见，不出
func bx(key: String, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, color := Color.WHITE) -> void:
	var faces := ALL
	if frame.origin.y + minf(y0, y1) < 0.012:
		faces &= ~DD
	if on_wall and absf(minf(z0, z1)) < 0.021 and absf(z1 - z0) < 0.6:
		faces &= ~BB
	if key == "lime" and absf(z1 - z0) < 0.04:      # 墙上刷出来写字的那块底子：薄薄一层，不掉皮，不然字悬在砖上
		key = "limewash"
	bit(key, x0, x1, y0, y1, z0, z1, faces, color, true)


## 盒子，自己说出哪几面（FF | UU …）；line 要不要描边
func bit(key: String, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, faces: int, color := Color.WHITE, line := false) -> void:
	var size := Vector3(absf(x1 - x0), absf(y1 - y0), absf(z1 - z0))
	if size.x < 0.0005 or size.y < 0.0005 or size.z < 0.0005:
		return
	var xf := Transform3D(Basis(), Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5))
	_box6(_tool(key), size, xf, color, faces)
	if line and _hull_worth(key, size, xf):
		_box6(_hull_tool(), size + Vector3.ONE * HULL_W * 2.0, xf, Color.WHITE, faces | BB)
	_foot(key, xf.origin - size * 0.5, xf.origin + size * 0.5)


## 哪些盒子不描，和 set3d._hull_box 一条规矩
func _hull_worth(key: String, size: Vector3, xf: Transform3D) -> bool:
	if size.z > 1.0 and xf.origin.y + size.y * 0.5 < 0.06:
		return false
	if size.y < 0.02 and absf(xf.origin.y) < 0.05:
		return false
	return _hull_ok(key, xf.origin.z + size.z * 0.5, size)


## 一块起线脚的板：四边斜上来，当中一块平的。斜边各接各的光，门心板、柜台、包厢都用它。z 是底，lift 鼓多高，rim 斜边多宽
func raised(key: String, x0: float, x1: float, y0: float, y1: float, z: float, lift: float, rim: float, col := Color.WHITE) -> void:
	var o := [Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z)]
	var i_ := [Vector3(x0 + rim, y0 + rim, z + lift), Vector3(x1 - rim, y0 + rim, z + lift), Vector3(x1 - rim, y1 - rim, z + lift), Vector3(x0 + rim, y1 - rim, z + lift)]
	var k := Vector2(absf(lift), rim).normalized() * signf(lift)
	var ns := [Vector3(0, -k.x, k.y), Vector3(k.x, 0, k.y), Vector3(0, k.x, k.y), Vector3(-k.x, 0, k.y)]
	for e in 4:
		var n: Vector3 = ns[e]
		quad(key, o[e], o[(e + 1) % 4], i_[(e + 1) % 4], i_[e], n if lift > 0.0 else Vector3(n.x, n.y, absf(n.z)), col)
	quad(key, i_[0], i_[1], i_[2], i_[3], Vector3.BACK, col)


## 窗台、压顶那样的石条：上面往外斜着泄水。z0 贴墙，z1 外沿，y 是里头那边的高，drop 外沿低多少，t 多厚
func weathered(key: String, x0: float, x1: float, y: float, z0: float, z1: float, drop: float, t: float, col := Color.WHITE, line := true) -> void:
	var st := _tool(key)
	var a := Vector3(x0, y, z0)
	var b2 := Vector3(x0, y - drop, z1)
	var c := Vector3(x0, y - drop - t, z1)
	var d := Vector3(x0, y - drop - t, z0)
	var w := Vector3(x1 - x0, 0, 0)
	var put := func(p: Array, n: Vector3) -> void:
		st.set_color(col)
		st.set_normal(n)
		for i: int in [0, 2, 1, 0, 3, 2]:
			st.set_uv(Kit.FACE_UV[i])
			st.add_vertex(p[i])
	put.call([b2, b2 + w, a + w, a], Vector3(0, z1 - z0, drop).normalized())
	put.call([c, c + w, b2 + w, b2], Vector3.BACK)
	put.call([d, d + w, c + w, c], Vector3.DOWN)
	put.call([c + w, d + w, a + w, b2 + w], Vector3.RIGHT)
	put.call([d, c, b2, a], Vector3.LEFT)
	if line:
		var size := Vector3(x1 - x0, t + drop, z1 - z0)
		var xf := Transform3D(Basis(), Vector3((x0 + x1) * 0.5, y - (drop + t) * 0.5, (z0 + z1) * 0.5))
		if _hull_worth(key, size, xf):
			_box6(_hull_tool(), size + Vector3.ONE * HULL_W * 2.0, xf, Color.WHITE, ALL)


## 有洞的墙。写法同 set3d.wall；那一份拿「x 小于 0」当没开头，这儿一面墙的正中是 0，左半边会整片不见，所以另写
func wall(key: String, x0: float, x1: float, y0: float, y1: float, z: float, thick: float, holes: Array, back := true) -> void:
	var xs: Array = [x0, x1]
	var ys: Array = [y0, y1]
	for h: Rect2 in holes:
		xs.append_array([clampf(h.position.x, x0, x1), clampf(h.end.x, x0, x1)])
		ys.append_array([clampf(h.position.y, y0, y1), clampf(h.end.y, y0, y1)])
	xs.sort()
	ys.sort()
	for yi in range(ys.size() - 1, 0, -1):      # 挨得太近的两道线算一道，格子不出缝
		if ys[yi] - ys[yi - 1] < 0.001:
			ys.remove_at(yi)
	for xi in range(xs.size() - 1, 0, -1):
		if xs[xi] - xs[xi - 1] < 0.001:
			xs.remove_at(xi)
	var open := func(x: float, y: float) -> bool:      # 这一点是不是空的：洞里，或者出了墙
		return x < x0 or x > x1 or y < y0 or y > y1 or holes.any(func(h: Rect2) -> bool: return h.has_point(Vector2(x, y)))
	for yi in ys.size() - 1:
		var mid := (float(ys[yi]) + float(ys[yi + 1])) * 0.5
		var from := -1
		for xi in xs.size():
			var solid := xi < xs.size() - 1 and not bool(open.call((float(xs[xi]) + float(xs[xi + 1])) * 0.5, mid))
			if solid and from < 0:
				from = xi
			elif not solid and from >= 0:
				var a: float = xs[from]
				var e: float = xs[xi]
				# 四条边各是真的棱，还是和邻居拼着的缝：拼缝不磨圆、不接光，不然一面墙上横一道竖一道
				var low := true
				var high := true
				for q in range(from, xi):
					var m := (float(xs[q]) + float(xs[q + 1])) * 0.5
					low = low and bool(open.call(m, float(ys[yi]) - 0.002))
					high = high and bool(open.call(m, float(ys[yi + 1]) + 0.002))
				_wall_piece(key, Vector3(a, ys[yi], z - thick), Vector3(e, ys[yi + 1], z), low, high, back)
				from = -1


## 墙上的一块：拼着的那两头不出面，UV 在拼缝那头不走到 4 或 5（着色器靠它认棱角，见 grain.gdshaderinc 的 rim_dist）
func _wall_piece(key: String, lo: Vector3, hi: Vector3, low: bool, high: bool, back: bool) -> void:
	var st := _tool(key)
	var v0 := 4.0 if low else 4.4
	var v1 := 5.0 if high else 4.6
	var put := func(a: Vector3, b2: Vector3, c: Vector3, d: Vector3, n: Vector3, uv: Array) -> void:
		var p := [a, b2, c, d]
		for i: int in [0, 2, 1, 0, 3, 2]:
			st.set_color(Color.WHITE)
			st.set_normal(n)
			st.set_uv(uv[i])
			st.add_vertex(p[i])
	var side_uv := [Vector2(4, v0), Vector2(5, v0), Vector2(5, v1), Vector2(4, v1)]
	put.call(Vector3(lo.x, lo.y, hi.z), Vector3(hi.x, lo.y, hi.z), hi, Vector3(lo.x, hi.y, hi.z), Vector3.BACK, side_uv)
	if back:
		put.call(Vector3(hi.x, lo.y, lo.z), lo, Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3.FORWARD, side_uv)
	put.call(Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, hi.y, lo.z), hi, Vector3.RIGHT, side_uv)
	put.call(lo, Vector3(lo.x, lo.y, hi.z), Vector3(lo.x, hi.y, hi.z), Vector3(lo.x, hi.y, lo.z), Vector3.LEFT, side_uv)
	if high:
		put.call(Vector3(lo.x, hi.y, hi.z), hi, Vector3(hi.x, hi.y, lo.z), Vector3(lo.x, hi.y, lo.z), Vector3.UP, Kit.FACE_UV)
	if low and lo.y > 0.02:
		put.call(lo, Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z), Vector3.DOWN, Kit.FACE_UV)
	_hull_box(key, hi - lo, Transform3D(Basis(), (lo + hi) * 0.5))
	_foot(key, lo, hi)


# ---------------------------------------------------------------- 面、三角、布

## 一个三角。和 set3d._tri 不一样：UV 写 0（写位置的话，过了 3.5 米着色器会当成盒子的面）
func _face3(st: SurfaceTool, a: Vector3, b2: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
	var flip := (b2 - a).cross(c - a).dot(n) > 0.0
	for p: Vector3 in ([a, c, b2] if flip else [a, b2, c]):
		st.set_color(col)
		st.set_normal(n)
		st.set_uv(Vector2.ZERO)
		st.add_vertex(p)


## 一块四边形：a b c d 按一圈给，n 朝外（正反自己认）
func quad(key: String, a: Vector3, b2: Vector3, c: Vector3, d: Vector3, n: Vector3, col := Color.WHITE) -> void:
	var st := _tool(key)
	_face3(st, a, b2, c, n, col)
	_face3(st, a, c, d, n, col)


func tri(key: String, a: Vector3, b2: Vector3, c: Vector3, n: Vector3, col := Color.WHITE) -> void:
	_face3(_tool(key), a, b2, c, n, col)


## 地上一块多边形（平面图的点），高 y
func slab(key: String, poly: PackedVector2Array, y := 0.0, col := Color.WHITE) -> void:
	var st := _tool(key)
	var idx := Geometry2D.triangulate_polygon(poly)
	for i in range(0, idx.size(), 3):
		var v: Array = [0, 1, 2].map(func(k: int) -> Vector3: return Vector3(poly[idx[i + k]].x, y, -poly[idx[i + k]].y))
		_face3(st, v[0], v[1], v[2], Vector3.UP, col)


## 立着的圆片，脸朝 +Z
func _disc(key: String, c: Vector3, rad: float, col := Color.WHITE, seg := 28) -> void:
	for i in seg:
		var a := TAU * i / seg
		var e := TAU * (i + 1) / seg
		tri(key, c, c + Vector3(cos(a), sin(a), 0) * rad, c + Vector3(cos(e), sin(e), 0) * rad, Vector3.BACK, col)


## 绳上晾的一件布，风吹着动（town_cloth.gdshader，一整块地的布只画一次）。top 是上沿正中，w 宽 h 长，绳子顺着 X 走。
## kind：0 素 1 横条 2 竖条 3 大花；shape：sheet / shirt / pants / towel
func cloth(top: Vector3, w: float, h: float, col: Color, kind := 0, shape := "sheet") -> void:
	var st := _tool("cloth")
	var nx := 6 if shape == "sheet" else 4
	var ny := 5 if shape == "sheet" else 4
	var own := _rng.randf()
	var put := func(u0: float, u1: float, v0: float, v1: float) -> void:
		for q: Vector2 in [Vector2(u0, v0), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1)]:
			st.set_color(Color(col.r, col.g, col.b, own))
			st.set_normal(Vector3.BACK)
			st.set_uv(Vector2(q.x * w, q.y))                      # x 是米，y 是离绳子几成
			st.set_uv2(Vector2(float(kind), h))
			var sag := 0.05 * w * (1.0 - pow(2.0 * q.x - 1.0, 2.0)) * (1.0 - q.y)
			st.add_vertex(top + Vector3((q.x - 0.5) * w, -q.y * h - sag, 0.0))
	for j in ny:
		for i in nx:
			var u0 := float(i) / nx
			var v0 := float(j) / ny
			if shape == "pants" and v0 >= 0.4 and (i == nx / 2 - 1 or i == nx / 2) and nx > 3:
				var mid := 0.5
				if i == nx / 2 - 1:
					put.call(u0, mid - 0.03, v0, v0 + 1.0 / ny)
				else:
					put.call(mid + 0.03, u0 + 1.0 / nx, v0, v0 + 1.0 / ny)
				continue
			if shape == "shirt" and v0 >= 0.4 and (i == 0 or i == nx - 1):
				continue
			put.call(u0, u0 + 1.0 / nx, v0, v0 + 1.0 / ny)


## 一根绳子，两头高 y，挂上一溜。wear = [[离左头几米, 宽, 长, 色, 花, 样子], …]
func clothesline(a: Vector3, b2: Vector3, wear: Array, sag := 0.10) -> void:
	_wire(a, b2, sag)
	var run := a.distance_to(b2)
	var yaw := atan2(-(b2 - a).z, (b2 - a).x)
	at(a, yaw, func() -> void:
		for w: Array in wear:
			var u := float(w[0]) / run
			var y := lerpf(0.0, b2.y - a.y, u) - sag * 4.0 * u * (1.0 - u)
			cloth(Vector3(float(w[0]), y, 0.0), w[1], w[2], w[3], w[4] if w.size() > 4 else 0, w[5] if w.size() > 5 else "sheet")
			for s: float in [-0.4, 0.4]:
				b(float(w[0]) + s * float(w[1]) - 0.012, float(w[0]) + s * float(w[1]) + 0.012, y - 0.05, y + 0.03, -0.012, 0.012, Color("#b08655")))
