extends "res://scripts/world3d/place3d.gd"
## 四面能走的街的搭法底子（docs/TOWN3D.md）。画法还是 set3d / place3d 那一套，多了三样：
##   at(在哪, 朝哪, 搭什么)   在一个自己的坐标里搭（+Z 是脸），搭完整个转过去放好。横版那些铺面、门洞、棚子照样用，就是朝向随便；
##   side(长, 深, 第几面, …)  一栋房子的四面，每一面都当正脸搭；
##   flush()                  全搭完了按「一块地 24 米 × 哪种料」并起来：转着看也就几百次绘制，不在镜头里的整块不画。
## 单位米。X 往东，Z 往南（平面图的 y 往北，进来 Z = -y），地面 0。

const CELL := 24.0
const FINE := 12.0                        ## 走远了就不画的那些，格子切小一半，省得一大片跟着画
const REACH := {"touch": 22.0, "hull": 21.0, "flat": 34.0, "chalk": 26.0}   ## 小东西离主角多远就不画了（米）
const SHY := 24.0                         ## tier = 1 的细碎（盆、桶、瓶子）多远以外不画
const CLOTH := preload("res://shaders/3d/town_cloth.gdshader")

var frame := Transform3D.IDENTITY         ## 眼下在哪个坐标里搭
var tier := 0                             ## 1：细碎，走远了不画
var _bulk := {}                           ## [格x, 格z, 料, 投不投影, 远近档, 哪几季] -> SurfaceTool
var tris := 0
var when: Array = []                      ## 眼下搭的只有哪几季才有（season_only），空着就一年到头都在
var solids: Array = []                    ## 街上走不过去的东西：[正中 Vector3, 半宽 半深 Vector2, 朝哪, 多高]，给走路那边挡人用


## 在 pos、朝 yaw 的一个坐标里搭：+Z 是脸。里头随便用 bx / wall / prop / _label / _add_lamp，搭完一起挪过去
func at(pos: Vector3, yaw: float, build_it: Callable) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), pos)
	var keep_frame := frame
	var from := get_child_count()
	var keep_grounds := _grounds
	var keep_touch := _touch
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
	frame = keep_frame


## 房子的一面：i = 0 正脸（+Z）、1 右手（+X）、2 后身、3 左手。build_it 拿到这一面多宽，x 从 -宽/2 到 宽/2，墙面在 z = 0
func side(length: float, depth: float, i: int, build_it: Callable) -> void:
	var yaw := PI * 0.5 * i
	var off := depth * 0.5 if i % 2 == 0 else length * 0.5
	at(Vector3(sin(yaw) * off, 0.0, cos(yaw) * off), yaw, build_it.bind(length if i % 2 == 0 else depth))


## 平面图的坐标进引擎
static func pt(p: Variant, y := 0.0) -> Vector3:
	return Vector3(float(p[0]), y, -float(p[1]))


# ---------------------------------------------------------------- 并批

const GROUND := ["tarmac", "walk", "lane_ground", "yard_ground", "earth", "chalk", "lawn", "flagstone", "setts"]      ## 铺在地上的不描边

func _hull_ok(key: String, _z: float, size: Vector3) -> bool:
	if key in GROUND:
		return false
	return super._hull_ok(key, 0.0, size)


## 带朝向的料：瓦垄、地砖顺着房子、顺着街。名字后头跟 @角度，六度一档：差两三度看不出来，几堵墙就能并成一批
func along(key: String) -> String:
	return "%s@%d" % [key, posmod(snappedi(roundi(rad_to_deg(frame.basis.get_euler().y)), 6), 180)]


func _mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	if "@" in key:
		var part_of := key.split("@")
		var m: ShaderMaterial = super._mat(part_of[0]).duplicate()
		var a := deg_to_rad(float(part_of[1]))
		m.set_shader_parameter("turn", Vector2(cos(a), sin(a)))
		_mats[key] = m
		return m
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


func _dyed(m: ArrayMesh, col: Color) -> ArrayMesh:
	var arr := m.surface_get_arrays(0)
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	for i in cols.size():
		var c := cols[i]
		cols[i] = Color(c.r * col.r, c.g * col.g, c.b * col.b, c.a)
	arr[Mesh.ARRAY_COLOR] = cols
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


## shadow：0 不投 1 投 2 只投影
func _pour(key: String, mesh: Mesh, shadow: int) -> void:
	if mesh == null or mesh.get_surface_count() == 0:
		return
	if key in CRUMBLY and tier == 0:
		var two := _sift(mesh)
		_lay(key, two[0], shadow, 0)
		_lay("c", two[1], 0, 2)      # 这么小看不出亮不亮，都并进哑的那一份
	else:
		_lay(key, mesh, shadow, 1 if REACH.has(key) or tier > 0 else 0)


const CRUMBLY := ["c", "enamel", "shiny"]   ## 货架上的瓶瓶罐罐、桌腿、把手都在这几样料里
const CRUMB := 0.35                         ## 三角形最长的边不到这么长（米）算碎的：不投影，离远了不画
const CRUMB_END := 50.0                     ## 五十米外一拃长的东西只有几个像素

## 把一批面分成 [大的, 碎的]
func _sift(mesh: Mesh) -> Array:
	var arr := mesh.surface_get_arrays(0)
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
			out.append(null)
			continue
		arr[Mesh.ARRAY_INDEX] = part
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.append(m)
	return out


## far：0 一直画，1 小东西（格子也小），2 碎的
func _lay(key: String, mesh: Mesh, shadow: int, far: int) -> void:
	if mesh == null:
		return
	var c := frame * mesh.get_aabb().get_center()
	var cell := FINE if far == 1 else CELL
	var id := [floori(c.x / cell), floori(c.z / cell), key, shadow, far, ",".join(PackedStringArray(when))]
	if not _bulk.has(id):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_bulk[id] = st
	(_bulk[id] as SurfaceTool).append_from(mesh, 0, frame)


const NO_SHADOW := ["enamel", "glass", "glass_far", "vitrine", "lamp", "paper", "tuft", "mark", "bottle", "produce", "hull", "touch", "glow", "ember", "flat", "chalk"]

func _commit(parent: Node3D, shadows := true) -> void:
	if parent != self:
		super._commit(parent, shadows)
		return
	for key: String in _st:
		var m: ArrayMesh = (_st[key] as SurfaceTool).commit()
		var to := _plain(key)
		if to != key:
			var d: Array = extra_mats[key] if extra_mats.has(key) else MATS[key]
			m = _dyed(m, Color(str(d[1])))
		_pour(to, m, 1 if shadows and not (key in NO_SHADOW or to in NO_SHADOW or key.ends_with("~") or key.begins_with("rail_")) else 0)
	_st = {}
	if _hull != null:
		_pour("hull", _hull.commit(), 0)
		_hull = null
	for k: int in _prop_st:
		_pour("props", (_prop_st[k] as SurfaceTool).commit(), 1 if shadows else 0)
	for k: int in _prop_lump:
		_pour("props", (_prop_lump[k] as SurfaceTool).commit(), 0)
	for k: int in _prop_box:
		if shadows:
			_pour("props", (_prop_box[k] as SurfaceTool).commit(), 2)
	for k: int in _prop_line:
		_pour("hull", (_prop_line[k] as SurfaceTool).commit(), 0)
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
		_pour("touch", st.commit(), 0)


## 全搭完了：一格一格出网格
func flush() -> void:
	var cells := {}
	for id: Array in _bulk:
		var cell := Vector2i(id[0], id[1]) if id[4] != 1 else Vector2i(floori(id[0] * FINE / CELL), floori(id[1] * FINE / CELL))
		if not cells.has(cell):
			var n := Node3D.new()
			n.name = "cell_%d_%d" % [cell.x, cell.y]
			add_child(n)
			cells[cell] = n
		var mi := MeshInstance3D.new()
		var st: SurfaceTool = _bulk[id]
		st.index()
		mi.mesh = st.commit()
		tris += (mi.mesh as ArrayMesh).surface_get_array_index_len(0) / 3
		mi.name = "%s_%d%d" % [str(id[2]).validate_node_name(), id[3], id[4]]
		mi.material_override = _mat(id[2])
		mi.cast_shadow = [GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY][id[3]]
		if id[4] == 1:
			mi.visibility_range_end = float(REACH.get(id[2], SHY)) + FINE * 0.7
		elif id[4] == 2:
			mi.visibility_range_end = CRUMB_END
		elif str(id[2]).begins_with("props"):      # 车、箱子、桌椅：隔着大半条街就看不出来了
			mi.visibility_range_end = 48.0
		(cells[cell] as Node3D).add_child(mi)
		if id[5] != "":
			_by_season.append([mi, Array((id[5] as String).split(","))])
	_bulk = {}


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


## 有洞的墙。写法同 set3d.wall；那一份拿「x 小于 0」当没开头，这儿一面墙的正中是 0，左半边会整片不见，所以另写
func wall(key: String, x0: float, x1: float, y0: float, y1: float, z: float, thick: float, holes: Array) -> void:
	var xs: Array = [x0, x1]
	var ys: Array = [y0, y1]
	for h: Rect2 in holes:
		xs.append_array([clampf(h.position.x, x0, x1), clampf(h.end.x, x0, x1)])
		ys.append_array([clampf(h.position.y, y0, y1), clampf(h.end.y, y0, y1)])
	xs.sort()
	ys.sort()
	for yi in ys.size() - 1:
		if ys[yi + 1] - ys[yi] < 0.001:
			continue
		var from := NAN
		for xi in xs.size():
			var solid := xi < xs.size() - 1
			if solid:
				if xs[xi + 1] - xs[xi] < 0.001:
					continue
				var mid := Vector2((xs[xi] + xs[xi + 1]) * 0.5, (ys[yi] + ys[yi + 1]) * 0.5)
				solid = not holes.any(func(h: Rect2) -> bool: return h.has_point(mid))
			if solid and is_nan(from):
				from = xs[xi]
			elif not solid and not is_nan(from):
				bx(key, from, xs[xi], ys[yi], ys[yi + 1], z - thick, z)
				from = NAN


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
