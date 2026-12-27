extends "res://scripts/world3d/street3d.gd"
## 3 号楼的楼顶（标题页的实时 3D）：傍晚，两个人坐在女儿墙上，背后是一片高高低低的屋顶、海河、铁桥和对岸亮起来的楼。
## 只给标题页 / 主视觉用（title3d.gd 搭、摆人、动镜头），游戏里不走这里。
##
## 坐标：米。楼顶地面 Y = 0，女儿墙在 Z = 0（墙顶 PH 高），楼顶往 +Z（镜头这边）铺开；楼外头往 -Z 是街、
## 再往后一片老楼的屋顶（低的两层、高的五六层），海河在 -50 ~ -125，河面 Y = WATER_Y；铁桥在右手边横跨过去；
## 对岸的楼「缩小了摆远」（微缩模型的老办法），雾一吃就是很远的一整片城。
## 楼顶上：晾衣绳（床单、被面、衬衫，风里一鼓一鼓，太阳从背后透过来）、泡沫箱里种的葱、鱼骨天线、铁皮水箱、
## 楼梯间的小屋、几只停在墙头的鸽子；天上一群鸽子在绕圈。
##
## 搭法照抄楼下这条街（street3d.gd）：盒子、圆柱、管子按材质并成一张网格，材质是同一个 surface.gdshader，
## 所以楼顶和街上是一个质感。会动的（床单、鸽子、河面、云）是单独的节点，title3d.gd 每帧推。

const CLOTH_WAVE := preload("res://shaders/3d/cloth_wave.gdshader")
const WATER := preload("res://shaders/3d/river_water.gdshader")

const PH := 0.62          ## 女儿墙压顶的上沿（人坐的高度）
const PT := 0.13          ## 女儿墙半厚
const STREET_Y := -9.3    ## 楼下街面（三层楼）
const WATER_Y := -11.2
const RIVER_NEAR := -22.0 ## 河畔里就在河边：楼下这条街过去就是河堤
const RIVER_FAR := -112.0
const BRIDGE_X := 17.5    ## 铁桥中线（人的右手边）
const BRIDGE_W := 7.0
const DECK_Y := -8.4

var sheets: Array = []    ## 晾的东西：MeshInstance3D（cloth_wave 材质）
var birds: Array = []     ## [Node3D, 绕圈半径, 相位, 高, 速度, 翅膀两片]
var perched: Array = []   ## 墙头的鸽子：[Node3D, 相位]
var water: MeshInstance3D
var kite: Node3D           ## 河边有人放风筝：风一阵一阵，风筝跟着摆
var _kite_line: MeshInstance3D
var _t := 0.0
var _lofts := {}          ## 放样的东西（圆树冠、凉席卷）按材质各一批：loft 不带法线，不能和 bx/tube 并在一个批次里

## 楼顶多出来的几种材质（街上没有的）：[花纹, 主色, 第二色, 一块多大, 粗糙, 起伏, 脏, 颜色差, 金属]（同 MATS）
const ROOF_MATS := {
	"leaf": [0, "#5d8a3a", "#000000", Vector2.ONE, 0.8, 0.0, 0.0, 0.15, 0.0],
	"bridge": [0, "#2f5c4f", "#000000", Vector2.ONE, 0.62, 0.3, 0.0, 0.0, 0.0],
}


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 20261128
	look = p_look
	_begin()
	_roof()
	_parapet()
	_stair_hut()
	_tank_and_antenna()
	_scallions()
	_bags()
	_coop()
	_laundry_poles()
	_living()
	_neighbors()
	_riverside()
	_bridge()
	_far_city()
	_commit(self)
	_commit_lofts()
	_laundry()
	_pigeons()
	_flock()
	_water()
	_kite()
	# 楼下街边、对面楼上的两棵树探上来（风吹着晃）
	_tree(Vector3(-13.0, STREET_Y - 0.3, -19.0), 1.25, "willow")
	_tree(Vector3(-3.5, STREET_Y - 0.3, -19.4), 1.0, "willow")
	for f in _foliage:
		var m: ShaderMaterial = f[1]
		m.set_shader_parameter("sway", 2.2)
	set_look(look)
	_props_in(["spring", "summer", "autumn"], [["pots_row", Vector3(-0.1, 0.0, 0.42), 0.0, 1.0], ["pot_flower", Vector3(0.62, 0.0, 0.42), 0.4]])
	_props_in(["winter"], [["pots_winter", Vector3(-0.1, 0.0, 0.42), 0.0, 1.0]])
	set_season(season)


func _loft(key: String) -> SurfaceTool:
	if not _lofts.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_lofts[key] = st
	return _lofts[key]


func _commit_lofts() -> void:
	for key in _lofts:
		var st: SurfaceTool = _lofts[key]
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		if key == "leaf_far":
			var crowns := ShaderMaterial.new()
			crowns.shader = FOLIAGE
			crowns.set_shader_parameter("distant", true)
			mi.material_override = crowns
			_foliage.append([mi, crowns, "huai"])
		else:
			mi.material_override = _mat(key)
		mi.name = "loft_" + key
		add_child(mi)
	_lofts = {}


## 材质：楼顶自己的几种先找，其余照街上的
func _mat(key: String) -> Material:
	if key.begins_with("far"):
		# 对岸的剪影：平涂，不吃光；颜色 set_sky 按天色给（far 楼身、fars 背光那面、farw 亮着的窗）
		if not _mats.has(key):
			var flat := StandardMaterial3D.new()
			flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_mats[key] = flat
		return _mats[key]
	if not ROOF_MATS.has(key):
		return super._mat(key)
	if _mats.has(key):
		return _mats[key]
	var d: Array = ROOF_MATS[key]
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
	_mats[key] = m
	return m


# ======================================================================
# 我们这栋楼的楼顶
# ======================================================================

func _roof() -> void:
	# 油毡屋面（往镜头这边铺开），一道道接缝压条
	bx("tar", -16.0, 14.0, -0.08, 0.0, PT, 14.0)
	for k in 9:
		var z := 1.2 + k * 1.45
		bx("tar", -16.0, 14.0, -0.03, 0.012, z, z + 0.06)
	# 雨水口、几块压油毡的砖
	cyl("metal", Vector3(1.0, 0.0, 0.5), 0.12, 0.12, 0.02, 16)
	cyl("rubber", Vector3(1.0, 0.02, 0.5), 0.103, 0.103, 0.003, 16)
	for j in range(-2, 3):
		var half := 0.104 - absi(j) * 0.014
		bx("stone", 1.0 - half, 1.0 + half, 0.023, 0.03, 0.493 + j * 0.035, 0.507 + j * 0.035)
	for p in [Vector3(-2.6, 0, 1.4), Vector3(-2.35, 0, 1.55), Vector3(6.1, 0, 2.2), Vector3(-6.4, 0, 0.9)]:
		bc("brick", p + Vector3(0, 0.035, 0), Vector3(0.24, 0.065, 0.115), _rng.randf() * PI)
	# 楼身往下（从楼顶上看不到，只挡一挡阴影、雾）
	bx("brick", -16.0, 14.0, STREET_Y, -0.08, -PT, 14.0)


## 女儿墙：红砖，水泥压顶；墙头上一溜排水的豁口
func _parapet() -> void:
	bx("brick", -16.0, 14.0, 0.0, PH - 0.06, -PT, PT)
	bx("concrete", -16.05, 14.05, PH - 0.06, PH, -PT - 0.04, PT + 0.04)
	# 侧墙（左右两头往镜头这边拐过来）
	bx("brick", -16.0, -15.76, 0.0, PH - 0.06, PT, 14.0)
	bx("concrete", -16.04, -15.72, PH - 0.06, PH, PT, 14.0)


## 楼梯间：顶上出来的小屋，绿漆铁门半开着
func _stair_hut() -> void:
	var x0 := -13.6
	var x1 := -10.2
	var z0 := 2.6
	var z1 := 6.8
	bx("brick", x0, x1, 0.0, 2.55, z0, z1)
	bx("concrete", x0 - 0.08, x1 + 0.08, 2.55, 2.68, z0 - 0.08, z1 + 0.08)
	bx("metal_green", x1 + 0.01, x1 + 0.05, 0.0, 2.05, z0 + 0.6, z0 + 1.45)
	bx("concrete", x1, x1 + 0.6, 2.1, 2.18, z0 + 0.45, z0 + 1.6)
	# 门边一只旧藤椅（谁家老人上来晒太阳）
	var c := Vector3(x1 + 1.3, 0, z0 + 2.6)
	bx("bamboo", c.x - 0.25, c.x + 0.25, 0.36, 0.42, c.z - 0.25, c.z + 0.25)
	bx("bamboo", c.x - 0.25, c.x + 0.25, 0.42, 0.95, c.z + 0.2, c.z + 0.26)
	for dx in [-0.22, 0.22]:
		for dz in [-0.22, 0.22]:
			bx("bamboo", c.x + dx - 0.02, c.x + dx + 0.02, 0.0, 0.38, c.z + dz - 0.02, c.z + dz + 0.02)


## 鱼骨天线、铁皮水箱
func _tank_and_antenna() -> void:
	# 水箱：四根角铁腿托着一个铁皮方箱（锈了）
	var tx := 8.8
	var tz := 3.0
	for dx in [-0.9, 0.9]:
		for dz in [-0.7, 0.7]:
			bx("iron", tx + dx - 0.04, tx + dx + 0.04, 0.0, 1.2, tz + dz - 0.04, tz + dz + 0.04)
	bx("iron", tx - 1.05, tx + 1.05, 1.2, 2.5, tz - 0.85, tz + 0.85)
	bx("metal", tx - 1.08, tx + 1.08, 2.5, 2.56, tz - 0.88, tz + 0.88)
	tube("metal", PackedVector3Array([Vector3(tx - 0.9, 1.3, tz - 0.86), Vector3(tx - 0.9, 0.2, tz - 1.0), Vector3(tx - 0.9, 0.05, -0.1)]), 0.03, 6)
	# 鱼骨天线：一根竹竿绑着铁管，横着一排排的铝杆
	var ax := 5.6
	var az := 0.45
	cyl("bamboo", Vector3(ax, 0.0, az), 0.035, 0.03, 4.2, 6)
	var top := Vector3(ax, 4.0, az)
	tube("chrome", PackedVector3Array([top + Vector3(-0.1, 0, -0.9), top + Vector3(0.1, 0, 0.9)]), 0.012, 4)
	for k in 9:
		var p := top + Vector3(-0.1 + 0.2 * k / 8.0, 0.0, -0.85 + k * 0.21)
		var w := 0.55 - k * 0.035
		tube("chrome", PackedVector3Array([p + Vector3(-w, 0, 0), p + Vector3(w, 0, 0)]), 0.007, 4)
	# 拉线
	for d in [Vector3(-1.2, 0, 1.0), Vector3(1.1, 0, 0.9)]:
		_wire(top + Vector3(0, -0.4, 0), Vector3(ax, 0.02, az) + d, 0.05)
	# 馈线顺着墙头搭下去
	_wire(Vector3(ax, 3.2, az), Vector3(ax - 1.4, PH, 0.0), 0.3)


## 泡沫箱里种的葱、一盆蒜苗（楼顶的小菜园）
func _scallions() -> void:
	for p in [Vector3(-1.7, 0, 0.42), Vector3(-1.05, 0, 0.42), Vector3(-6.9, 0, 0.42)]:
		bx("paint", p.x - 0.28, p.x + 0.28, 0.0, 0.27, p.z - 0.2, p.z + 0.2)
		# 泡沫箱的口沿：比箱身宽一圈（不然就是一块白方块）
		bx("paint", p.x - 0.3, p.x + 0.3, 0.27, 0.31, p.z - 0.22, p.z + 0.22)
		bx("tar", p.x - 0.25, p.x + 0.25, 0.28, 0.315, p.z - 0.17, p.z + 0.17)
		for k in 14:
			var q: Vector3 = p + Vector3(_rng.randf_range(-0.22, 0.22), 0.28, _rng.randf_range(-0.14, 0.14))
			var h := _rng.randf_range(0.22, 0.42)
			tube("leaf", PackedVector3Array([q, q + Vector3(_rng.randf_range(-0.04, 0.04), h * 0.6, 0.0), q + Vector3(_rng.randf_range(-0.08, 0.08), h, _rng.randf_range(-0.04, 0.04))]), 0.012, 4, 0.003)
	cyl("tiles", Vector3(-3.2, 0, 0.5), 0.17, 0.22, 0.26, 12)
	for k in 9:
		var q2 := Vector3(-3.2 + _rng.randf_range(-0.12, 0.12), 0.26, 0.5 + _rng.randf_range(-0.1, 0.1))
		tube("leaf", PackedVector3Array([q2, q2 + Vector3(_rng.randf_range(-0.1, 0.1), 0.3, _rng.randf_range(-0.05, 0.05))]), 0.01, 4, 0.004)


## 两个书包：放学直接上的楼顶，书包靠着墙根一扔（绿的是他的、红的是她的）。
## 鼓鼓囊囊的圆角包身 + 前兜 + 顶上的提手 + 一根垂下来的背带，不是方块
func _bags() -> void:
	for b in [[1.62, Color("#438976"), 0.2], [3.55, Color("#d85d61"), -0.25]]:
		var x: float = b[0]
		var c: Color = b[1]
		var yaw: float = b[2]
		var bag := MeshInstance3D.new()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# 包身：底下收一点、肚子鼓、顶上圆过去
		Kit.loft_into(st, [[0.0, 0.13, 0.055, 0, 0, 0.8], [0.025, 0.165, 0.075], [0.2, 0.172, 0.088], [0.33, 0.165, 0.08], [0.385, 0.13, 0.062], [0.415, 0.06, 0.03, 0, 0, 0.9]], 20)
		# 前兜：贴在肚子上一块小一点的
		Kit.loft_into(st, [[0.04, 0.11, 0.03, 0, 0.075, 0.75], [0.06, 0.125, 0.04, 0, 0.08], [0.2, 0.125, 0.042, 0, 0.082], [0.225, 0.105, 0.03, 0, 0.078, 0.85]], 16)
		st.generate_normals()
		bag.mesh = st.commit()
		var m: ShaderMaterial = (_mat("goods") as ShaderMaterial).duplicate()
		m.set_shader_parameter("col_a", c)
		m.set_shader_parameter("pattern", 12)
		m.set_shader_parameter("relief", 0.7)
		m.set_shader_parameter("rough", 0.85)
		bag.material_override = m
		# 往墙上一靠：底在地上，顶歪向墙
		bag.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.3), Vector3(x, 0.0, PT + 0.2))
		add_child(bag)
		var shade := Kit.blob_shadow(0.62, 0.48, 0.74)
		shade.position = Vector3(x, 0.004, PT + 0.22)
		add_child(shade)
		var xf := bag.transform
		# 提手、拉链、背带（深一点的织带色）
		tube("rubber", PackedVector3Array([xf * Vector3(-0.05, 0.4, 0.0), xf * Vector3(0.0, 0.46, 0.0), xf * Vector3(0.05, 0.4, 0.0)]), 0.01, 4)
		# 前兜的拉链顺着包肚子走，弧形滚边、两排车线和拉片。
		var zip := PackedVector3Array()
		var trim := PackedVector3Array()
		for j in 15:
			var a := (float(j) / 14.0 - 0.5) * 2.6
			zip.append(xf * Vector3(0.126 * sin(a), 0.189 + 0.014 * cos(a), 0.082 + 0.046 * cos(a)))
			trim.append(xf * Vector3(0.174 * sin(a), 0.274, 0.089 * cos(a)))
		tube("metal", zip, 0.0045, 5)
		tube("paint", trim, 0.0045, 5)
		for sign_x in [-1, 1]:
			var welt := PackedVector3Array()
			for v in [Vector3(0.12, 0.04, 0.049), Vector3(0.132, 0.21, 0.061), Vector3(0.122, 0.33, 0.058), Vector3(0.091, 0.385, 0.048), Vector3(0, 0.417, 0.032)]:
				welt.append(xf * Vector3(v.x * sign_x, v.y, v.z))
			tube("rubber", welt, 0.003, 4)
		bc("metal_white", xf * Vector3(-0.074, 0.18, 0.125), Vector3(0.012, 0.044, 0.007), yaw, -0.3)
		bc("paint", xf * Vector3(0.027, 0.119, 0.126), Vector3(0.077, 0.038, 0.006), yaw, -0.3)
		bc("sign_red", xf * Vector3(0.014, 0.119, 0.131), Vector3(0.043, 0.01, 0.003), yaw, -0.3)
		tube("rubber", PackedVector3Array([xf * Vector3(-0.12, 0.36, -0.06), xf * Vector3(-0.17, 0.14, 0.12), xf * Vector3(-0.1, 0.01, 0.24)]), 0.013, 5)
		bc("metal", xf * Vector3(-0.14, 0.09, 0.177), Vector3(0.033, 0.022, 0.019), yaw, -0.3)


## 鸽子棚（文风手册 §10：楼顶是鸽子棚、晾衣绳、凉席）：在画面右边探进来一截，墙头那几只鸽子就是这儿养的。
## 木框、铁丝网的前脸、斜着的油毡顶，底下垫两块砖架空；棚边立着一卷夏天收起来的凉席
func _coop() -> void:
	var x0 := 4.4
	var x1 := 5.6
	var z0 := PT + 0.08
	var z1 := PT + 0.78
	var y0 := 0.14
	var y1 := 0.9    # 前沿（朝镜头）
	var y2 := 1.04   # 后沿（靠墙，高一点，雨水往前流）
	# 架空的腿（砖垛）
	for px in [x0 + 0.12, x1 - 0.12]:
		for pz in [z0 + 0.12, z1 - 0.12]:
			bx("brick", px - 0.12, px + 0.12, 0.0, y0, pz - 0.06, pz + 0.06)
	# 底板、两侧和后背：横木板
	bx("wood_light", x0, x1, y0, y0 + 0.04, z0, z1)
	bx("wood_light", x0, x0 + 0.03, y0, y1, z0, z1)
	bx("wood_light", x1 - 0.03, x1, y0, y1, z0, z1)
	bx("wood_light", x0, x1, y0, y2, z0, z0 + 0.03)
	# 前脸：木框分两格，格里是铁丝网（细管子拉的网格），中间一扇小门
	var zf := z1 - 0.015
	for fx in [x0 + 0.02, (x0 + x1) * 0.5, x1 - 0.02]:
		bx("wood", fx - 0.025, fx + 0.025, y0, y1, zf - 0.02, zf + 0.02)
	for fy in [y0 + 0.03, y0 + 0.34, y1 - 0.03]:
		bx("wood", x0, x1, fy - 0.022, fy + 0.022, zf - 0.02, zf + 0.02)
	var gx := x0 + 0.06
	while gx < x1 - 0.04:
		tube("metal", PackedVector3Array([Vector3(gx, y0 + 0.37, zf), Vector3(gx, y1 - 0.05, zf)]), 0.004, 3)
		gx += 0.055
	var gy := y0 + 0.39
	while gy < y1 - 0.04:
		tube("metal", PackedVector3Array([Vector3(x0 + 0.04, gy, zf), Vector3(x1 - 0.04, gy, zf)]), 0.004, 3)
		gy += 0.055
	# 下半截是木板（窝在里面），挂一个搪瓷水碗
	bx("wood_light", x0 + 0.03, x1 - 0.03, y0 + 0.04, y0 + 0.32, zf - 0.03, zf - 0.01)
	cyl("paint", Vector3(x0 + 0.3, y0 + 0.35, zf + 0.06), 0.06, 0.075, 0.045, 12)
	# 顶：油毡压在斜木板上，前后都探出去一点，压几块砖
	var rise := y2 - y1
	var run := z1 - z0
	var tilt := atan2(rise, run)
	var rl := sqrt(rise * rise + run * run) + 0.22
	bc("tar", Vector3((x0 + x1) * 0.5, (y1 + y2) * 0.5 + 0.03, (z0 + z1) * 0.5), Vector3(x1 - x0 + 0.16, 0.035, rl), 0.0, tilt)
	for bxp in [x0 + 0.35, x1 - 0.4]:
		bc("brick", Vector3(bxp, (y1 + y2) * 0.5 + 0.09, (z0 + z1) * 0.5), Vector3(0.24, 0.065, 0.115), 0.3, tilt)
	# 一卷凉席：竹篾横着一道道，两根布条捆着，靠在棚子左边
	var mat_at := Vector3(x0 - 0.42, 0.0, PT + 0.3)
	var lean := Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, -0.1) * Basis(Vector3.FORWARD, 0.3)
	var mx := Transform3D(lean, mat_at)
	Kit.loft_into(_loft("bamboo"), [[0.0, 0.07, 0.07, 0, 0, 0.8], [0.02, 0.075, 0.075], [0.98, 0.075, 0.075], [1.0, 0.068, 0.068, 0, 0, 0.85]], 14, true, true, mx)
	for ty in [0.24, 0.76]:
		Kit.loft_into(_loft("sign_red"), [[ty - 0.02, 0.079, 0.079], [ty + 0.02, 0.079, 0.079]], 14, false, false, mx)


## 楼顶上过日子的东西：花盆、马扎、鸟笼、墙头的猫（道具库的件，docs/STAGE3D.md）
func _living() -> void:
	prop("cat_sit", Vector3(3.78, PH, 0.0), -0.35)
	prop("pothos", Vector3(4.86, 0.0, 1.12), 0.3)
	prop("chair_plastic", Vector3(-2.4, 0.0, 1.05), 0.5)
	prop("boombox", Vector3(-1.55, 0.0, 1.15), -0.2)
	prop("crates", Vector3(6.35, 0.0, 0.55), -0.15)
	prop("bucket_mop", Vector3(-4.6, 0.0, 0.5), 0.2)


func _laundry_poles() -> void:
	for x in [-10.6, -3.9]:
		cyl("metal", Vector3(x, 0, 1.7), 0.03, 0.03, 2.05, 6)
	tube("metal", PackedVector3Array([Vector3(-10.6, 1.98, 1.7), Vector3(-7.25, 1.86, 1.7), Vector3(-3.9, 1.98, 1.7)]), 0.006, 4)


# ======================================================================
# 四周：一片屋顶、河、桥、对岸的城
# ======================================================================

## 四周的老楼：楼下街对面是河堤，两边是高高低低的老楼（左边高、挡一挡，画面左边是字）；楼顶上有水箱、小屋、晾的被子
func _neighbors() -> void:
	# 左手边：同一条街上的楼，一栋比一栋远
	_block(-40.0, -22.0, 5, -2.0, 13.0, true)
	_block(-21.5, -16.4, 3, -1.0, 12.0, true)
	# 右手边：一栋同样三层的、一栋两层的，再往右一栋高的
	_block(14.4, 22.0, 3, 5.5, 12.0, true)
	_block(22.6, 30.0, 2, 4.0, 10.0, true)
	_block(30.5, 44.0, 6, 3.0, 14.0, true)
	# 河堤边的小房子（看车的、卖鱼食的）
	bx("plaster", -26.0, -22.5, STREET_Y - 0.3, STREET_Y + 2.4, RIVER_NEAR + 3.2, RIVER_NEAR + 5.6)
	bx("tiles", -26.3, -22.2, STREET_Y + 2.4, STREET_Y + 2.6, RIVER_NEAR + 3.0, RIVER_NEAR + 5.8)


## 一栋楼：x0..x1，fl 层，前脸在 z（朝河那边），往后（朝我们这边）深 depth；side 两边都开窗
func _block(x0: float, x1: float, fl: int, z: float, depth: float, side := false) -> void:
	var top := STREET_Y + fl * FLOOR_H
	var key: String = ["brick", "brick_dark", "brick_grey", "plaster", "plaster_grey"][_rng.randi() % 5]
	bx(key, x0, x1, STREET_Y, top, z, z + depth)
	# 朝河的那面、朝我们的那头：一格格窗（贴一层，远了看不出没挖洞）
	for f in fl:
		var wx := x0 + 0.6
		while wx < x1 - 1.4:
			bx("glass_far", wx, wx + 1.05, STREET_Y + f * FLOOR_H + 0.9, STREET_Y + f * FLOOR_H + 2.25, z - 0.03, z, Color(_rng.randf(), _rng.randf(), _rng.randf()))
			wx += 1.8
		if side:
			var sz := z + 0.8
			var ex := x1 if x0 < 0.0 else x0
			var dx := 0.03 if x0 < 0.0 else -0.03
			while sz < z + depth - 1.2:
				bx("glass_far", minf(ex, ex + dx), maxf(ex, ex + dx), STREET_Y + f * FLOOR_H + 0.9, STREET_Y + f * FLOOR_H + 2.25, sz, sz + 1.05, Color(_rng.randf(), _rng.randf(), _rng.randf()))
				sz += 1.8
	# 压顶、楼顶的东西
	bx("concrete", x0 - 0.05, x1 + 0.05, top, top + 0.45, z - 0.05, z + 0.25)
	bx("tar", x0, x1, top - 0.02, top + 0.05, z + 0.25, z + depth)
	if _rng.randf() < 0.7:
		var hx := x0 + (x1 - x0) * _rng.randf_range(0.15, 0.6)
		bx("brick_grey", hx, hx + 2.6, top, top + 2.3, z + depth * 0.35, z + depth * 0.7)
	if _rng.randf() < 0.6:
		var tx := x0 + (x1 - x0) * _rng.randf_range(0.5, 0.85)
		bx("iron", tx, tx + 1.6, top + 0.9, top + 2.0, z + 2.6, z + 4.0)
		for dx in [0.1, 1.5]:
			bx("iron", tx + dx - 0.03, tx + dx + 0.03, top, top + 0.9, z + 3.8, z + 3.9)
	if _rng.randf() < 0.75:
		var ax := x0 + (x1 - x0) * _rng.randf()
		cyl("metal", Vector3(ax, top, z + 1.5), 0.03, 0.02, 2.6 + _rng.randf() * 1.2, 5)
		var ty := top + 2.4
		for k in 5:
			tube("metal", PackedVector3Array([Vector3(ax - 0.4 + k * 0.04, ty, z + 1.1 + k * 0.18), Vector3(ax + 0.4 - k * 0.04, ty, z + 1.1 + k * 0.18)]), 0.008, 4)
	if _rng.randf() < 0.5:
		# 楼顶晾的被子（不动，远了看不出）
		var lx := x0 + (x1 - x0) * _rng.randf_range(0.1, 0.5)
		bx("goods", lx, lx + 1.3, top + 0.6, top + 1.7, z + 1.0, z + 1.04, [Color("#e9e1cf"), Color("#c8473f"), Color("#6c86a8"), Color("#d8b25a")][_rng.randi() % 4])


## 河边：楼下的街、滨河的步道、石头河堤和栏杆；对岸的河堤、一溜树
func _riverside() -> void:
	bx("asphalt", -120.0, 120.0, STREET_Y - 0.25, STREET_Y, RIVER_NEAR + 5.0, -PT)
	bx("pavers", -120.0, 120.0, STREET_Y - 0.3, STREET_Y - 0.05, RIVER_NEAR, RIVER_NEAR + 5.0)
	bx("stone", -120.0, 120.0, WATER_Y - 2.0, STREET_Y - 0.3, RIVER_NEAR - 0.8, RIVER_NEAR)
	# 栏杆：石柱 + 铸铁扶手
	var x := -60.0
	while x < 60.0:
		bx("stone", x - 0.16, x + 0.16, STREET_Y - 0.05, STREET_Y + 0.95, RIVER_NEAR + 0.1, RIVER_NEAR + 0.42)
		x += 2.4
	bx("metal", -60.0, 60.0, STREET_Y + 0.78, STREET_Y + 0.86, RIVER_NEAR + 0.22, RIVER_NEAR + 0.3)
	bx("metal", -60.0, 60.0, STREET_Y + 0.25, STREET_Y + 0.3, RIVER_NEAR + 0.22, RIVER_NEAR + 0.3)
	# 步道上的路灯（球灯）
	x = -38.0
	while x < 40.0:
		cyl("metal", Vector3(x, STREET_Y - 0.05, RIVER_NEAR + 0.9), 0.06, 0.05, 3.4, 8)
		Kit.box_into(_tool("lamp"), Vector3(0.36, 0.36, 0.36), Transform3D(Basis(), Vector3(x, STREET_Y + 3.55, RIVER_NEAR + 0.9)))
		x += 12.0
	# 对岸河堤
	bx("stone", -400.0, 400.0, WATER_Y - 2.0, WATER_Y + 2.0, RIVER_FAR - 4.0, RIVER_FAR)
	bx("pavers", -400.0, 400.0, WATER_Y + 2.0, WATER_Y + 2.15, RIVER_FAR - 14.0, RIVER_FAR)
	# 堤上是一排高低参差的树梢，轮廓分成几簇。树干底下留出光带，能看到后头的灯。
	x = -180.0
	while x < 240.0:
		var r := _rng.randf_range(1.8, 3.2)
		var tall := _rng.randf_range(0.9, 2.3)
		var base := Vector3(x, WATER_Y + 2.15, RIVER_FAR - 7.0 + _rng.randf_range(-2.5, 2.5))
		var lean := _rng.randf_range(-0.22, 0.22) * r
		var phase := _rng.randf() * TAU
		var ht := r * (0.5 + tall * 0.4)
		cyl("trunk", base, 0.22, 0.13, ht, 5)
		for i in 5:
			var a := phase + i * 2.4
			var p := base + Vector3(lean + cos(a) * r * 0.65, ht + r * 0.36 * sin(a * 3.0), sin(a) * r * 0.56)
			var b := r * (0.48 + 0.14 * (1.0 + cos(a * 2.3)))
			if i % 2 == 0:
				tube("trunk", PackedVector3Array([base + Vector3.UP * ht * 0.36, p]), 0.082, 4, 0.035)
			Kit.loft_into(_loft("leaf_far"), [[-b * 0.78, b * 0.3, b * 0.26], [-b * 0.4, b * 0.83, b * 0.8], [0.05, b, b], [b * 0.64, b * 0.77, b * 0.8, b * 0.14], [b * 0.88, b * 0.3, b * 0.33]], 7, true, true, Transform3D(Basis(Vector3.UP, a), p))
		x += _rng.randf_range(2.6, 6.2) * (1.0 if _rng.randf() < 0.85 else 2.6)
	# 对岸的路灯：一溜小亮点，各有一根灯杆，矮在树冠下面（不然浮在树上像一块块窗光）
	x = -240.0
	while x < 280.0:
		cyl("metal", Vector3(x, WATER_Y + 2.15, RIVER_FAR - 1.5), 0.09, 0.07, 3.4, 5)
		Kit.box_into(_tool("lamp"), Vector3(0.42, 0.42, 0.42), Transform3D(Basis(), Vector3(x, WATER_Y + 5.7, RIVER_FAR - 1.5)))
		x += 14.0


## 铁桥：两片钢桁架（上弦、下弦、竖杆、斜杆），桥面、桥头石墩，桁架上一串灯
func _bridge() -> void:
	var z0 := RIVER_NEAR + 6.0
	var z1 := RIVER_FAR - 8.0
	var hw := BRIDGE_W / 2.0
	var top := DECK_Y + 7.2
	# 桥面、两头的石墩、河中间的桥墩
	bx("concrete", BRIDGE_X - hw, BRIDGE_X + hw, DECK_Y - 0.5, DECK_Y, z1, z0)
	bx("asphalt", BRIDGE_X - hw + 0.6, BRIDGE_X + hw - 0.6, DECK_Y, DECK_Y + 0.04, z1, z0)
	# 桥头往我们这边接到街上
	bx("concrete", BRIDGE_X - hw - 0.4, BRIDGE_X + hw + 0.4, STREET_Y - 0.4, DECK_Y - 0.5, RIVER_NEAR - 1.0, z0)
	for pz in [RIVER_NEAR - 30.0, RIVER_FAR + 30.0]:
		bx("stone", BRIDGE_X - hw - 0.3, BRIDGE_X + hw + 0.3, WATER_Y - 1.0, DECK_Y - 0.5, pz - 2.0, pz + 2.0)
	var panels := 14
	for side in [-1.0, 1.0]:
		var sx: float = BRIDGE_X + side * hw
		var pts_top := PackedVector3Array()
		for i in panels + 1:
			var z := lerpf(z0, z1, float(i) / panels)
			# 上弦两头往下收（老式的弓弦桁架）
			var u := float(i) / panels
			var y := DECK_Y + lerpf(4.2, 7.2, sin(u * PI))
			pts_top.append(Vector3(sx, y, z))
		tube("bridge", pts_top, 0.18, 6)
		tube("bridge", PackedVector3Array([Vector3(sx, DECK_Y + 0.2, z0), Vector3(sx, DECK_Y + 0.2, z1)]), 0.3, 6)
		for i in panels + 1:
			var a := Vector3(sx, DECK_Y + 0.2, lerpf(z0, z1, float(i) / panels))
			tube("bridge", PackedVector3Array([a, pts_top[i]]), 0.12, 5)
			if i < panels:
				var b := pts_top[i + 1] if i < panels / 2 else pts_top[i]
				var c := Vector3(sx, DECK_Y + 0.2, lerpf(z0, z1, float(i + (0 if i < panels / 2 else 1)) / panels))
				if i < panels / 2:
					tube("bridge", PackedVector3Array([a, b]), 0.14, 5)
				else:
					tube("bridge", PackedVector3Array([pts_top[i], Vector3(sx, DECK_Y + 0.2, lerpf(z0, z1, float(i + 1) / panels))]), 0.14, 5)
		# 桁架上一串灯（傍晚亮起来）
		for i in range(1, panels, 2):
			var p: Vector3 = pts_top[i] + Vector3(-side * 0.1, 0.28, 0)
			bc("lamp", p, Vector3(0.4, 0.4, 0.4))
	# 两片桁架顶上的横撑
	for i in range(2, panels - 1, 2):
		var u2 := float(i) / panels
		var z2 := lerpf(z0, z1, u2)
		var y2 := DECK_Y + lerpf(4.2, top - DECK_Y, sin(u2 * PI)) - 0.1
		tube("bridge", PackedVector3Array([Vector3(BRIDGE_X - hw, y2, z2), Vector3(BRIDGE_X + hw, y2, z2)]), 0.14, 5)


## 对岸的城：「缩小了摆远」——近的一排老厂房、烟囱、水塔，后头一排排楼，最远起来几栋高楼和塔吊；
## 雾一吃就是剪影，傍晚窗一格格亮（surface 的玻璃窗跟 g_night 走）
func _far_city() -> void:
	var y0 := WATER_Y + 2.15
	# 三排楼：[离河堤多远, 缩多少, 最少几层, 最多几层]
	# [离河堤多远, 缩多少, 最少几层, 最多几层, 偶尔冒出来的高楼几层, 冒出来的几率]
	var rows := [[RIVER_FAR - 16.0, 0.55, 2, 5, 8, 0.1], [RIVER_FAR - 60.0, 0.55, 4, 7, 12, 0.16], [RIVER_FAR - 140.0, 0.6, 5, 9, 18, 0.16]]
	for ri in rows.size():
		var row: Array = rows[ri]
		var body := "far%d" % ri
		var dark := "fars%d" % ri
		var bz: float = row[0]
		var k: float = row[1]
		var x := -330.0 + _rng.randf() * 10.0
		while x < 360.0:
			var w := _rng.randf_range(14.0, 28.0) * k
			var floors := _rng.randi_range(int(row[2]), int(row[3]))
			if _rng.randf() < float(row[5]):
				floors = int(row[4]) + _rng.randi_range(-2, 3)
				w *= 0.6
			var fh := 2.9 * k
			var h := floors * fh
			var key := body
			bx(key, x, x + w, y0, y0 + h, bz - 12.0 * k, bz)
			for f in floors:
				var wx := x + 0.7 * k
				while wx < x + w - 1.3 * k:
					# 只画亮着的那几扇，一片楼才不花
					if _rng.randf() < 0.3:
						bx("farw%d" % ri, wx, wx + 1.0 * k, y0 + f * fh + 0.9 * k, y0 + f * fh + 2.1 * k, bz, bz + 0.05)
					wx += 1.8 * k
			# 右边一条背光面：一栋楼两块颜色
			bx(dark, x + w * 0.74, x + w, y0, y0 + h, bz, bz + 0.03)
			var top := y0 + h
			var d := 12.0 * k
			var roll := _rng.randf()
			if floors <= 4 and roll < 0.3:
				# 矮楼：两坡瓦顶（屋脊顺着河）
				var pitch := 0.55
				var half := d * 0.5 / cos(pitch) + 0.2
				for sgn in [-1.0, 1.0]:
					bc(dark, Vector3(x + w * 0.5, top + tan(pitch) * d * 0.25, bz - d * 0.5 + sgn * d * 0.25), Vector3(w + 0.4, 0.18, half), 0.0, sgn * pitch)
			elif floors >= 6 and roll < 0.35:
				# 退台：顶上两三层收进去一截
				var inset := w * _rng.randf_range(0.18, 0.3)
				var extra := _rng.randi_range(1, 3) * fh
				bx(key, x + inset, x + w - inset, top, top + extra, bz - d + 1.0, bz - 1.2)
				top += extra
			if roll > 0.25 and roll < 0.75:
				# 楼顶的小屋 / 水箱
				var hx := x + w * _rng.randf_range(0.15, 0.6)
				var hw := minf(w * 0.3, _rng.randf_range(2.0, 4.0) * k)
				bx(dark, hx, hx + hw, top, top + _rng.randf_range(1.4, 2.6) * k, bz - d * 0.7, bz - d * 0.3)
			if _rng.randf() < 0.3:
				# 天线 / 避雷针
				var axp := x + w * _rng.randf_range(0.2, 0.8)
				tube(dark, PackedVector3Array([Vector3(axp, top, bz - d * 0.5), Vector3(axp, top + _rng.randf_range(2.5, 5.0) * k, bz - d * 0.5)]), 0.12 * k, 3)
			if floors > 11 and _rng.randf() < 0.6:
				# 高楼楼顶的红灯
				bc("lantern", Vector3(x + w * 0.5, top + 0.4, bz - 3.0), Vector3(0.5, 0.5, 0.5))
			x += w + _rng.randf_range(2.0, 14.0) * k
	# 老厂子：锯齿屋顶的厂房、两根烟囱、一座水塔（离桥不远，在人的左后方）
	var fz := RIVER_FAR - 22.0
	var fx := -95.0
	for i in 7:
		var x0 := fx + i * 5.0
		bx("far0", x0, x0 + 4.9, y0, y0 + 4.2, fz - 22.0, fz)
		bc("fars0", Vector3(x0 + 2.45, y0 + 5.1, fz - 11.0), Vector3(4.9, 0.16, 22.0), 0.0, 0.0)
		bc("farw0", Vector3(x0 + 4.1, y0 + 4.9, fz - 11.0), Vector3(0.12, 1.7, 21.0))
	for p in [Vector3(-52.0, y0, fz - 16.0), Vector3(-118.0, y0, fz - 40.0)]:
		cyl("fars0", p, 1.5, 0.9, 30.0, 12)
		for k2 in 3:
			cyl("far0", p + Vector3(0, 21.0 + k2 * 3.0, 0), 1.08 - k2 * 0.06, 1.08 - k2 * 0.06, 0.45, 12)
	var wt := Vector3(-30.0, y0, fz - 6.0)
	cyl("far0", wt, 1.1, 0.95, 15.0, 10)
	cyl("far0", wt + Vector3(0, 15.0, 0), 2.6, 2.9, 3.4, 14)
	# 塔吊：新楼在起来（太阳左边；长臂朝左伸，别横穿太阳——太阳在 x≈60 一带）
	var cr := Vector3(22.0, y0, RIVER_FAR - 90.0)
	for dx in [-0.6, 0.6]:
		for dz in [-0.6, 0.6]:
			tube("fars1", PackedVector3Array([cr + Vector3(dx, 0, dz), cr + Vector3(dx, 38.0, dz)]), 0.09, 4)
	tube("fars1", PackedVector3Array([cr + Vector3(-26.0, 38.0, 0), cr + Vector3(9.0, 38.0, 0)]), 0.25, 4)
	tube("fars1", PackedVector3Array([cr + Vector3(-21, 38, 0), cr + Vector3(0, 42, 0), cr + Vector3(8, 38, 0)]), 0.07, 4)
	tube("fars1", PackedVector3Array([cr + Vector3(-16, 38, 0), cr + Vector3(-16, 31, 0)]), 0.06, 4)
	bc("fars1", cr + Vector3(-16, 31, 0), Vector3(0.56, 0.75, 0.48))
	bx("far0", cr.x + 7.0, cr.x + 10.5, cr.y + 36.6, cr.y + 38.0, cr.z - 0.9, cr.z + 0.9)


# ======================================================================
# 会动的：晾的东西、鸽子、河面、云
# ======================================================================

## 晾衣绳上：一张白床单、一床红底花被面、一件蓝衬衫、两条毛巾
func _laundry() -> void:
	var items := [
		[-10.15, -8.55, 1.55, Color("#f2eee4"), 0, 1.0],   # 白床单
		[-8.35, -6.75, 1.3, Color("#c9413c"), 2, 1.25],    # 红底花被面
		[-6.4, -5.75, 0.62, Color("#6d8fb8"), 0, 0.7],     # 蓝衬衫
		[-5.5, -5.05, 0.7, Color("#e8d7a8"), 1, 0.6],      # 毛巾（黄白条）
		[-4.8, -4.35, 0.7, Color("#e9e4da"), 1, 0.6],
	]
	for it in items:
		var x0: float = it[0]
		var x1: float = it[1]
		var h: float = it[2]
		var pm := PlaneMesh.new()
		pm.size = Vector2(x1 - x0, h)
		pm.orientation = PlaneMesh.FACE_Z
		pm.subdivide_width = 10
		pm.subdivide_depth = 8
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		var y_line := 1.92 + 0.08 * absf((x0 + x1) / 2.0 + 7.25) / 3.4
		mi.position = Vector3((x0 + x1) / 2.0, y_line - h / 2.0, 1.7)
		var m := ShaderMaterial.new()
		m.shader = CLOTH_WAVE
		m.set_shader_parameter("col", it[3])
		m.set_shader_parameter("pattern", int(it[4]))
		m.set_shader_parameter("height", h)
		m.set_shader_parameter("gust", float(it[5]))
		m.set_shader_parameter("seed", _rng.randf() * 10.0)
		mi.material_override = m
		add_child(mi)
		sheets.append(mi)
		# 夹子
		for k in 2:
			bx("sign_ink", lerpf(x0, x1, 0.15 + k * 0.7) - 0.015, lerpf(x0, x1, 0.15 + k * 0.7) + 0.015, y_line - 0.05, y_line + 0.02, 1.69, 1.73)
	var holder := Node3D.new()
	add_child(holder)
	_commit(holder)


## 鸽子：身子一个椭球、头一个小球、两片翅膀（飞的时候扇）
func _pigeon(col: Color) -> Array:
	var root := Node3D.new()
	var m := Kit.mat(col, 0.8)
	var body := MeshInstance3D.new()
	body.mesh = Kit.ellipsoid(Vector3(0.07, 0.068, 0.13), 10, 7)
	body.material_override = m
	body.rotation.x = -0.35  # 胸脯挺着、尾巴往下
	root.add_child(body)
	var neck := MeshInstance3D.new()
	neck.mesh = Kit.ellipsoid(Vector3(0.042, 0.05, 0.045), 8, 6)
	neck.material_override = Kit.mat(col.darkened(0.1).lerp(Color("#5f7f6a"), 0.35), 0.5, 0.3)
	neck.position = Vector3(0, 0.06, 0.09)
	root.add_child(neck)
	var head := MeshInstance3D.new()
	head.mesh = Kit.ellipsoid(Vector3(0.045, 0.048, 0.05), 8, 6)
	head.material_override = Kit.mat(col.darkened(0.25), 0.7)
	head.position = Vector3(0, 0.11, 0.12)
	root.add_child(head)
	var beak := MeshInstance3D.new()
	beak.mesh = Kit.ellipsoid(Vector3(0.008, 0.008, 0.022), 6, 4)
	beak.material_override = Kit.mat(Color("#2b2a33"), 0.6)
	beak.position = Vector3(0, -0.005, 0.05)
	head.add_child(beak)
	var tail := MeshInstance3D.new()
	tail.mesh = Kit.box(Vector3(0.07, 0.014, 0.12))
	tail.material_override = Kit.mat(col.darkened(0.3), 0.8)
	tail.position = Vector3(0, -0.02, -0.16)
	tail.rotation.x = 0.3
	root.add_child(tail)
	var wings: Array = []
	for s in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(s * 0.05, 0.03, 0.0)
		root.add_child(pivot)
		var w := MeshInstance3D.new()
		w.mesh = Kit.ellipsoid(Vector3(0.143, 0.01, 0.075), 8, 5)
		w.material_override = m
		w.position = Vector3(s * 0.13, 0, -0.01)
		pivot.add_child(w)
		wings.append(pivot)
	return [root, head, wings]


func _pigeons() -> void:
	# 墙头上停着三只（灰、白、灰花）
	var at := [[0.75, -0.4], [1.05, 0.5], [1.32, 2.6]]
	var cols := [Color("#8d9099"), Color("#ece9e2"), Color("#6f7480")]
	for i in at.size():
		var pg := _pigeon(cols[i])
		var n: Node3D = pg[0]
		n.scale = Vector3.ONE * 0.72
		n.position = Vector3(float(at[i][0]), PH + 0.085, 0.0)
		n.rotation.y = float(at[i][1]) + PI * 0.5
		for w in pg[2]:
			(w as Node3D).visible = false
		# 折起的飞羽压住尾根，黑眼睛跟着头一起动。
		var c: Color = cols[i]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side in [-1.0, 1.0]:
			var eye := MeshInstance3D.new()
			eye.mesh = Kit.ellipsoid(Vector3(0.006, 0.008, 0.008), 7, 4)
			eye.material_override = _mat("rubber")
			eye.position = Vector3(side * 0.041, 0.005, 0.013)
			pg[1].add_child(eye)
			var wing := MeshInstance3D.new()
			wing.mesh = Kit.ellipsoid(Vector3(0.024, 0.052, 0.117), 10, 6)
			wing.position = Vector3(side * 0.054, 0.002, -0.039)
			wing.rotation.x = -0.23
			wing.material_override = Kit.mat(c.lerp(Color("#888797"), 0.32).lightened(0.08), 0.9)
			n.add_child(wing)
			var toe := Vector3(0.026 * side, -0.115, -0.004)
			Kit.tube_into(st, PackedVector3Array([toe + Vector3(0.0, 0.072, 0.02), toe, toe + Vector3(0.0, 0.0, 0.069)]), 0.006, 5, 0.003)
		var paws := MeshInstance3D.new()
		paws.mesh = st.commit()
		paws.material_override = Kit.mat(Color("#9f5e4c"), 0.86)
		n.add_child(paws)
		add_child(n)
		var shade := Kit.blob_shadow(0.33, 0.19, 0.64)
		shade.position = Vector3(n.position.x, PH + 0.002, 0)
		add_child(shade)
		perched.append([n, pg[1], _rng.randf() * TAU])


## 天上一群鸽子绕圈（傍晚放鸽子，鸽哨）
func _flock() -> void:
	for i in 9:
		var pg := _pigeon(Color("#4c4f58").lerp(Color("#d8d4ca"), _rng.randf() * 0.5))
		var n: Node3D = pg[0]
		n.scale = Vector3.ONE * 2.2
		add_child(n)
		birds.append([n, _rng.randf_range(8.0, 12.0), float(i) * 0.33 + _rng.randf() * 0.2, _rng.randf_range(6.0, 9.5), _rng.randf_range(0.34, 0.4), pg[2]])


func _water() -> void:
	water = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(500.0, RIVER_NEAR - RIVER_FAR)
	water.mesh = pm
	water.position = Vector3(10.0, WATER_Y, (RIVER_NEAR + RIVER_FAR) / 2.0)
	var m := ShaderMaterial.new()
	m.shader = WATER
	water.material_override = m
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


## 风筝：一只红沙燕似的菱形风筝（不画字、不画脸），拖两条尾巴；线从河堤上拉上来
func _kite() -> void:
	kite = Node3D.new()
	add_child(kite)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.55
	var h := 0.75
	var pts := [Vector3(0, h * 0.55, 0), Vector3(w * 0.5, 0, 0), Vector3(0, -h * 0.45, 0), Vector3(-w * 0.5, 0, 0)]
	for tri in [[0, 1, 2], [0, 2, 3]]:
		for k in tri:
			st.set_normal(Vector3.BACK)
			st.add_vertex(pts[k])
	var body := MeshInstance3D.new()
	body.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#c8423c")
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.backlight_enabled = true
	m.backlight = Color(0.7, 0.3, 0.2)
	body.material_override = m
	kite.add_child(body)
	for s in [-1.0, 1.0]:
		var tail := MeshInstance3D.new()
		tail.mesh = Kit.box(Vector3(0.05, 1.6, 0.005))
		tail.material_override = m
		tail.position = Vector3(s * 0.08, -h * 0.45 - 0.8, 0)
		tail.name = "tail"
		kite.add_child(tail)
	_kite_line = MeshInstance3D.new()
	_kite_line.material_override = Kit.mat(Color(0.9, 0.88, 0.84), 0.9)
	_kite_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_kite_line)


## 天的颜色（title3d 设光时告诉河面和对岸的城）。对岸一排比一排贴近天边色，像一层层剪纸；窗里的灯天擦黑才亮
func set_sky(pal: Array, disc_dir: Vector3, night: float) -> void:
	var m: ShaderMaterial = water.material_override
	m.set_shader_parameter("sky_hor", pal[4])
	m.set_shader_parameter("sky_top", pal[2])
	m.set_shader_parameter("sun_dir", disc_dir)
	m.set_shader_parameter("glint_col", (pal[5] as Color).lerp(Color("#fff3cf"), 0.5 * (1.0 - night)))
	m.set_shader_parameter("bank_col", (pal[1] as Color).lerp(pal[3], 0.3))
	var base: Color = (pal[1] as Color).lerp(pal[3], 0.32)
	for i in 3:
		var body := base.lerp(pal[4], [0.10, 0.34, 0.58][i])
		(_mat("far%d" % i) as StandardMaterial3D).albedo_color = body
		(_mat("fars%d" % i) as StandardMaterial3D).albedo_color = body.lerp(pal[1], 0.30)
		var win := body.lerp(Color("#ffdf8c"), clampf(0.62 + night, 0.0, 1.0) * [1.0, 0.8, 0.55][i])
		(_mat("farw%d" % i) as StandardMaterial3D).albedo_color = win


## 每帧：鸽子绕圈、扇翅膀；墙头的鸽子点头
func tick(delta: float, _cam_x: float) -> void:
	_t += delta
	var center := Vector3(2.0, 0.0, -22.0)
	if kite != null:
		var g := sin(_t * 0.7) * 0.6 + sin(_t * 1.9) * 0.25
		# 在太阳右边、画面右上角（别压着太阳）
		kite.position = Vector3(22.0 + g * 0.9, 6.6 + sin(_t * 0.9) * 0.45, -34.0)
		kite.rotation = Vector3(0.2, 0.0, g * 0.35)
		for c in kite.get_children():
			if c.name.begins_with("tail"):
				(c as Node3D).rotation.z = sin(_t * 3.0 + c.position.x * 20.0) * 0.25 - g * 0.2
		var a := Vector3(9.0, STREET_Y + 1.2, RIVER_NEAR + 1.5)
		var bpt := kite.position + Vector3(0, -0.3, 0)
		var pts := PackedVector3Array()
		for i in 9:
			var u := float(i) / 8.0
			var p := a.lerp(bpt, u)
			p.y -= sin(u * PI) * 1.2
			pts.append(p)
		_kite_line.mesh = Kit.tube(pts, 0.006, 3)
	for b in birds:
		var n: Node3D = b[0]
		var r: float = b[1]
		var a := _t * float(b[4]) + float(b[2]) * TAU * 0.12
		var p := center + Vector3(cos(a) * r * 1.6, float(b[3]) + sin(a * 2.0 + float(b[2])) * 0.8, sin(a) * r)
		var nxt := center + Vector3(cos(a + 0.05) * r * 1.6, float(b[3]) + sin((a + 0.05) * 2.0 + float(b[2])) * 0.8, sin(a + 0.05) * r)
		n.position = p
		n.look_at(nxt, Vector3.UP, true)
		n.rotation.z = -0.35
		var flap := sin(_t * 14.0 + float(b[2]) * 9.0)
		# 扇几下、滑一阵
		var glide := smoothstep(0.2, 0.6, sin(_t * 0.9 + float(b[2]) * 5.0))
		var wings: Array = b[5]
		(wings[0] as Node3D).rotation.z = lerpf(flap * 0.9, 0.12, glide)
		(wings[1] as Node3D).rotation.z = -lerpf(flap * 0.9, 0.12, glide)
	for pc in perched:
		var head: Node3D = pc[1]
		var ph: float = pc[2]
		var bob := maxf(0.0, sin(_t * 2.3 + ph)) * 0.025
		head.position = Vector3(0, 0.11 - bob, 0.12 + bob * 1.4)
		(pc[0] as Node3D).rotation.y += sin(_t * 0.4 + ph) * 0.002
