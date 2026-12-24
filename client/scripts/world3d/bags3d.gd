extends RefCounted
## 身上挎的东西：书包、水壶、画筒、吉他包、帆布包、马扎。样子和带子由 tools/art/bags.gd 烘好，这里挂上去、让它跟着身子荡。
## 带子和衣服蒙在同一副骨架上（权重抄的布的），包是硬的，挂在一根骨头上，走起来有一点晚半拍的摆。

## 谁挎什么
const OF := {"qing_childhood": "satchel", "mei_childhood": "bottle", "mei_teen": "tube", "qing_young": "guitar", "mei_young": "tote", "qing_old": "stool"}

## 这几身衣服做的时候就带着书包，不再挂一只
const OWN := ["qing_childhood"]

## 怎么挂。side：+1 在自己左边、-1 右边。挎在胯边的：az 从正前往边上转多少，y 离胯高多少；背在背后的：back 往 side 那边歪多少，half、wide 是半长半宽，tie 是带子两头拴在哪；lay 的放下时横躺着（一根圆筒立着像路桩）。
## bone 挂在哪根骨头，thick 半厚，k 个头再乘一道，swing 走路时摆多大
const WAY := {
	"satchel": {"side": -1.0, "az": 1.95, "y": -0.03, "bone": "hips", "thick": 0.050, "k": 1.12, "swing": 0.10, "band": 0.034},
	"bottle": {"side": 1.0, "az": 1.90, "y": -0.02, "bone": "hips", "thick": 0.062, "k": 1.15, "swing": 0.16, "band": 0.022},
	"tube": {"side": -1.0, "back": 0.86, "x": 0.0, "y": -0.22, "lay": true, "half": 0.40, "wide": 0.04, "bone": "chest", "thick": 0.052, "swing": 0.03, "band": 0.028, "tie": [Vector3(0, 0.24, 0.03), Vector3(0, -0.30, 0.03)]},
	"guitar": {"side": 1.0, "back": 0.40, "x": -0.01, "y": -0.24, "half": 0.42, "wide": 0.14, "bone": "chest", "thick": 0.066, "swing": 0.03, "band": 0.046, "tie": [Vector3(0.0, 0.16, 0.05), Vector3(-0.196, -0.300, 0.030)]},
	"tote": {"side": 1.0, "az": 2.10, "y": 0.10, "bone": "chest", "thick": 0.062, "swing": 0.07, "handle": [0.095, 0.150, 0.043]},
	"stool": {"side": 1.0, "back": 0.38, "x": 0.03, "y": -0.155, "half": 0.20, "wide": 0.15, "bone": "chest", "thick": 0.034, "swing": 0.03, "band": 0.018, "tie": [Vector3(0.0, 0.18, 0.02), Vector3(-0.14, -0.17, 0.02)]},
}

## 颜色：1 主料 2 副料 3 带子 4 扣子 5 点缀。富贵、清贫另有一套，没写的用平常那套
const TONE := {
	"satchel": ["#5E6B3E", "#6F7C49", "#8C8256", "#C9A15A", "#D2413A"],
	"satchel_rich": ["#7A4526", "#8E5430", "#5A3220", "#E0B860", "#2E8B7A"],
	"satchel_poor": ["#7C7A5C", "#8B8768", "#6F6A4C", "#8F8A7A", "#A8584A"],
	"bottle": ["#D9485F", "#F4EEE1", "#F0D9A8", "#F4EEE1", "#F0C24B"],
	"bottle_rich": ["#E7A9B8", "#FFF6EC", "#C2566F", "#E0B860", "#D9485F"],
	"bottle_poor": ["#7D8A5B", "#A8A384", "#6B6A4C", "#B9B4A2", "#C0503F"],
	"tube": ["#C2505E", "#4A3546", "#4A3A3E", "#F4EEE1", "#F0C24B"],
	"tube_rich": ["#6E2C38", "#C99A4A", "#7A4526", "#FBF6EA", "#E0B860"],
	"tube_poor": ["#B08D66", "#6E5A48", "#7D6F58", "#EFE6D2", "#B4564E"],
	"guitar": ["#2C3140", "#3A4256", "#1F2330", "#A9AEB8", "#2E8B7A"],
	"guitar_rich": ["#5A3A28", "#6E4932", "#3A2620", "#E0B860", "#2E8B7A"],
	"guitar_poor": ["#4E5560", "#5E6672", "#3C424C", "#8B8F96", "#5E9486"],
	"tote": ["#EFE3C8", "#E0D0AE", "#C7AE84", "#F0C24B", "#D9485F"],
	"tote_rich": ["#8C2F3C", "#A23C49", "#6E2430", "#E0B860", "#F4EEE1"],
	"tote_poor": ["#8FA0A8", "#A5B2B6", "#73848C", "#E8DFCB", "#C75A5F"],
	"stool": ["#B07A45", "#3E6B62", "#6B5136", "#8F8A7A", "#E9DCC0"],
}
const WEAVE := {"satchel": [2, 2, 2, 0, 0], "tube": [0, 0, 2, 0, 0], "guitar": [2, 2, 2, 0, 0], "tote": [2, 2, 2, 0, 0], "bottle": [0, 0, 2, 0, 0], "stool": [0, 2, 2, 0, 2]}
const BODY := preload("res://shaders/3d/figure.gdshader")

static var _book: Dictionary = {}

var kind := ""
var body: MeshInstance3D
var strap: MeshInstance3D
var shown := true:
	set(on):
		shown = on
		body.visible = on
		strap.visible = on
var _f: Node3D
var _bone := -1
var _rest: Transform3D
var _hang: Vector3          ## 从哪儿荡起：包口正中
var _sway := Vector2.ZERO
var _rush := Vector2.ZERO
var _was := Vector3.INF
var _put := 0.0             ## 放在脚边的哪一侧（1 左，-1 右），0 是还没放


## 这个人这身衣服有没有挎的：有他的份、不是衣服自己带着的、带子烘过
static func fits(f: Node3D) -> bool:
	if not OF.has("%s_%s" % [f.role, f.stage]) or f.role == "folk" or f._skel == null:
		return false
	if _book.is_empty() and ResourceLoader.exists("res://art3d/props/bags.res"):
		_book = (load("res://art3d/props/bags.res") as Resource).get_meta("bags")
	return _book.has("wear") and (_book.wear as Dictionary).has(f.wearing)


## 给这个人挂上，没有的返回 null
static func wear(f: Node3D, line: Material = null) -> RefCounted:
	if not fits(f):
		return null
	var k: String = OF["%s_%s" % [f.role, f.stage]]
	return new(f, k, _book.wear[f.wearing], _book.body[k], line)


func _init(f: Node3D, k: String, fit: Dictionary, mesh: ArrayMesh, line: Material) -> void:
	_f = f
	kind = k
	var means := ""
	for m: String in ["rich", "poor"]:
		if ("_" + m) in str(f.wearing) and TONE.has(k + "_" + m):
			means = "_" + m
	var mat := ShaderMaterial.new()
	mat.shader = BODY
	var pal := PackedVector3Array()
	pal.resize(16)
	var weave := PackedInt32Array()
	weave.resize(16)
	for i in 5:
		var c := Color(str(TONE[k + means][i]))
		pal[i + 1] = Vector3(c.r, c.g, c.b)
		weave[i + 1] = WEAVE[k][i]
	mat.set_shader_parameter("pal", pal)
	mat.set_shader_parameter("weave", weave)
	mat.next_pass = line
	var skel: Skeleton3D = f._skel
	var cloth: MeshInstance3D = f._worn.cloth[0]
	strap = MeshInstance3D.new()
	strap.name = "strap"
	strap.mesh = (fit.strap as Dictionary).mesh
	strap.skin = cloth.skin
	strap.skeleton = NodePath("..")
	strap.custom_aabb = cloth.custom_aabb
	body = MeshInstance3D.new()
	body.name = "bag"
	body.mesh = mesh
	for mi: MeshInstance3D in [strap, body]:
		mi.material_override = mat
		mi.layers = 1 | 2
		skel.add_child(mi)
	_bone = skel.find_bone(str(WAY[k].bone))
	_rest = (fit.bind as Transform3D) * (fit.at as Transform3D)
	_hang = Vector3(0, mesh.get_aabb().end.y, 0)


## 每帧摆好骨头以后叫一次。down 是搁在脚边几分（0 挎着，1 在地上）
func step(delta: float, down := 0.0) -> void:
	if not shown:
		_was = Vector3.INF
		return
	var skel: Skeleton3D = _f._skel
	var on := skel.get_bone_global_pose(_bone) * _rest
	# 荡：身子往哪边一快，包就落在后头，再荡回来
	var here := on * _hang
	var k := float(WAY[kind].swing)
	if _was != Vector3.INF and delta > 0.0005:
		var go := (here - _was) / delta
		var local := on.basis.orthonormalized().inverse() * go
		_rush += (Vector2(-local.z, -local.x) * k * 3.0 - _sway * 90.0 - _rush * 9.0) * minf(delta, 0.034)
		_sway = (_sway + _rush * minf(delta, 0.034)).limit_length(k * 1.6)
		_sway.x = maxf(_sway.x, 0.0) if WAY[kind].has("back") else maxf(_sway.x, -k * 0.3)
	_was = here
	body.transform = on * Transform3D(Basis.IDENTITY, _hang) * Transform3D(Basis.from_euler(Vector3(-_sway.x, 0, _sway.y)), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -_hang)
	strap.visible = down < 0.02
	if down <= 0.0:
		_put = 0.0
	else:
		# 往哪边放：背着对方的那一边，不然插进 TA 两腿当中。放下的时候定，中途不换
		if _put == 0.0:
			var o: Node3D = _f.partner
			_put = float(WAY[kind].side) if o == null else -signf(o.global_position.x - _f.global_position.x + 0.0001)
			if _f.duet == "" and not _f.resting:
				_put = -float(_f._face_dir())      # 蹲下去：搁在身后，前头是膝盖和手
		var side := _put
		var box := body.mesh.get_aabb()
		var k_ := _rest.basis.get_scale().x
		var spot := Transform3D(Basis(Vector3.UP, side * 0.35).scaled(Vector3.ONE * k_), Vector3(side * (float(_f._spec.hip_half) * 2.2 + box.size.x * 0.5 * k_), -box.position.y * k_, -0.02))
		if WAY[kind].has("lay"):
			spot = Transform3D((Basis(Vector3.UP, side * 0.45) * Basis(Vector3.BACK, -side * PI / 2.0)).scaled(Vector3.ONE * k_), Vector3(side * (float(_f._spec.hip_half) * 1.6 + box.size.y * 0.5 * k_), box.size.x * 0.5 * k_, 0.06))
		if _f.resting:
			spot.origin.z += 0.25 * float(_f.height)      # 坐着的时候搁在脚前头，不塞进椅子底下
		body.transform = body.transform.interpolate_with(skel.get_bone_global_pose(0) * spot, down)
