extends Node3D
## 实时 3D 人物。模型由 tools/art/figures 用 Blender 脚本捏好（client/art3d/figures/*.glb），这里装起来、上色、摆姿势。
## 关节是一串 Node3D（j），每帧按「在干什么」算出各关节的角度（程序动画），骨架逐节照抄：
##   走（按走过的距离推步子，脚底不打滑）、站着喘气眨眼、坐、睡、招手、高兴、泄气、击掌、不好意思，
##   和 actor.gd ACT_LOOP 的二十一套专属动作（写字、看书、吃饭、颠球、对踢、修车、做饭、钓鱼……）。
## 一个人只有三四张网格：身子（一张蒙皮，颜色按格子从 pal 取）、脸、头发、辫子。
## 人朝 +Z（对着镜头）是 0；侧着走时转到六十度（脸还看得见），停下来转回三分之一。
## 画风见 docs/ART_DIRECTION.md。

const Kit := preload("res://scripts/world3d/kit3d.gd")
const BODY := preload("res://shaders/3d/figure.gdshader")
const FACE := preload("res://shaders/3d/figure_face.gdshader")
const HAIR := preload("res://shaders/3d/figure_hair.gdshader")
const LINE := preload("res://shaders/3d/figure_line.gdshader")

## 模型在哪。出图脚本可以指到别的目录（刚捏好、还没导入的）。
static var dir_path := "res://art3d/figures/"
static var _models := {}  ## 名字 → {meta, body, face, hair, tails, skin, fringe}，网格大家共用，材质一人一份

## 身高（米）：和 actor.gd 的 HEIGHT 一样（世界像素 ÷ 100），梅矮 6 厘米
const HEIGHT := {"childhood": 1.12, "teen": 1.52, "young": 1.72, "middle": 1.70, "old": 1.60}

## 颜色格：和 tools/art/figures/fig.py 的 SLOTS 一一对应
const WEAVES := ["", "wool", "denim", "leather", "cord", "check", "floral", "knit", "quilt"]  ## 料子，次序和 figure.gdshader 的 weave 对上
const SLOTS := ["skin", "top", "inner", "bottom", "shoes", "sole", "accent", "ink", "paper", "metal", "trim", "leather", "stripe", "socks", "extra", "extra2"]
const BASE_PAL := {"skin": "#F8D9CB", "ink": "#14121A", "paper": "#F6F1E6", "metal": "#D9B45A", "leather": "#3A2A28", "sole": "#14121A", "socks": "#F6F1E6"}

## 脸：眼睛多大多高、眉毛多重。照岁数分，男女各一份；街坊用 plain 收掉细节。
const FACES := {
	"boy_childhood": {"eye_w": 0.228, "eye_h": -0.235, "eye_gap": 0.385, "lid_up": 0.80, "lid_low": 0.50, "tilt": 0.02, "iris_size": 1.34, "brow_y": 1.30, "brow_w": 0.17, "brow_slope": 0.08, "nose_h": -0.41, "mouth_h": -0.57, "mouth_w": 0.11, "blush": 0.7},
	"girl_childhood": {"eye_w": 0.234, "eye_h": -0.235, "eye_gap": 0.385, "lid_up": 0.86, "lid_low": 0.52, "tilt": 0.03, "iris_size": 1.38, "brow_y": 1.42, "brow_w": 0.11, "brow_slope": 0.08, "nose_h": -0.41, "mouth_h": -0.57, "mouth_w": 0.10, "blush": 0.8, "lash": 1.0},
	"boy_teen": {"eye_w": 0.232, "eye_h": -0.185, "eye_gap": 0.368, "lid_up": 0.6, "lid_low": 0.42, "tilt": 0.10, "iris_size": 1.08, "brow_y": 1.0, "brow_w": 0.18, "brow_slope": 0.26, "nose_h": -0.39, "mouth_w": 0.135, "mouth_h": -0.61},
	"girl_teen": {"eye_w": 0.244, "eye_h": -0.195, "eye_gap": 0.372, "lid_up": 0.6, "lid_low": 0.44, "tilt": 0.16, "iris_size": 1.14, "brow_y": 1.16, "brow_w": 0.12, "brow_slope": 0.26, "nose_h": -0.385, "mouth_h": -0.6, "mouth_w": 0.12, "lash": 1.0, "blush": 0.22},
	"boy_young": {"eye_w": 0.208, "eye_h": -0.145, "eye_gap": 0.355, "lid_up": 0.48, "lid_low": 0.36, "tilt": 0.14, "iris_size": 1.0, "brow_y": 0.92, "brow_w": 0.2, "brow_slope": 0.28, "nose_h": -0.39, "mouth_w": 0.155, "mouth_h": -0.61},
	"girl_young": {"eye_w": 0.23, "eye_h": -0.155, "eye_gap": 0.36, "lid_up": 0.49, "lid_low": 0.35, "tilt": 0.23, "iris_size": 1.08, "brow_y": 1.06, "brow_w": 0.12, "brow_slope": 0.3, "nose_h": -0.385, "mouth_h": -0.6, "mouth_w": 0.135, "lash": 1.0},
	"boy_middle": {"eye_w": 0.196, "eye_h": -0.14, "eye_gap": 0.365, "lid_up": 0.40, "lid_low": 0.28, "tilt": 0.10, "iris_size": 0.90, "brow_y": 0.90, "brow_w": 0.21, "brow_slope": 0.26, "mouth_w": 0.165, "mouth_h": -0.61, "age": 0.62},
	"girl_middle": {"eye_w": 0.202, "eye_h": -0.145, "eye_gap": 0.368, "lid_up": 0.50, "lid_low": 0.32, "tilt": 0.13, "iris_size": 0.95, "brow_y": 1.06, "brow_w": 0.12, "brow_slope": 0.32, "mouth_h": -0.605, "mouth_w": 0.14, "lash": 1.0, "age": 0.55},
	"boy_old": {"eye_w": 0.178, "eye_h": -0.13, "eye_gap": 0.355, "lid_up": 0.40, "lid_low": 0.24, "tilt": 0.0, "iris_size": 0.80, "brow_y": 1.06, "brow_w": 0.27, "brow_slope": 0.02, "mouth_w": 0.17, "mouth_h": -0.615, "age": 1.0},
	"girl_old": {"eye_w": 0.182, "eye_h": -0.135, "eye_gap": 0.358, "lid_up": 0.44, "lid_low": 0.26, "tilt": 0.02, "iris_size": 0.84, "brow_y": 1.10, "brow_w": 0.13, "brow_slope": 0.04, "mouth_h": -0.61, "mouth_w": 0.145, "lash": 0.0, "age": 1.0},
}
const IRIS := {"qing": ["#0C3440", "#22A99C"], "mei": ["#4A1020", "#D8485E"], "folk": ["#1E1512", "#6B4A34"]}

var role := "qing"
var stage := "childhood"
var look: Dictionary = {}  ## 街坊用：{model, pal, hair_col, height, girl, old}
var height := 1.12
var j: Dictionary = {}     ## 关节名 → Node3D
var face_mat: ShaderMaterial
var props: Dictionary = {} ## 手上的东西：book / bowl / box / rod / ball / umbrella
var _pose: Dictionary = {} ## 现在各关节的角度（平滑过去）
var _yaw := 0.0
var _t := 0.0
var _blink_t := 2.0
var _blink := 0.0
var _look := Vector2.ZERO  ## 当前平滑后的眼神偏移（传给 face_mat 的 look）
var _spec: Dictionary = {}
var _hip_y := 0.5
var _tails: Array = []     ## 马尾、辫子：[节点, 往外张的角度]，跟着走路甩
var _hair_mats: Array = [] ## 头发和它的描边：发梢跟着风和步子动
var _tail_v := 0.0
var _tail_a := 0.0
var _tail_py := 0.0
var _shadow: MeshInstance3D
var _skel: Skeleton3D
var _bones: Array = []     ## 骨头序号 → 关节

## 动画输入（stage3d 每帧从 2D 的 Actor 抄过来）
var walking := false
var phase := 0.0           ## 一整步走到哪儿（0~1）
var dir := 1               ## 1 朝右 -1 朝左
var face_to := 0           ## 0 照走的方向；1 朝右 -1 朝左（搭伴面对面）
var loop := ""             ## ACT_LOOP 里的名字 / sit / wave / busy；"" 没在做事
var loop_t := 0.0
var emote := ""            ## joy / sad / five / shy / wave
var emote_t := 0.0
var asleep := false
var umbrella_side := 0      ## +1 左手、-1 右手，0 没有举伞
var pass_phase := 0.0      ## 对踢：0 = 正好轮到我出脚
var speed := 1.0           ## 走路快慢（街坊慢一点）
var umbrella := false:      ## 一人独行时的小伞
	set(value):
		if umbrella and not value and props.has("umbrella"):
			props.umbrella.visible = false
		umbrella = value
var look_partner := 0.0    ## 眼神/头部轻轻偏向对门（-1.0 ~ 1.0，默认 0）


func build(p_role: String, p_stage: String, p_look: Dictionary = {}) -> void:
	role = p_role
	stage = p_stage if HEIGHT.has(p_stage) else "childhood"
	look = p_look
	for c in get_children():
		c.queue_free()
	j.clear()
	props.clear()
	_pose.clear()
	_tails.clear()
	_hair_mats.clear()
	_bones.clear()
	# 两人同框时错开第一次眨眼，也避免换年龄时继承半闭的眼睛。
	_blink_t = 2.67 if role == "mei" else 1.84
	_blink = 0.0
	_look = Vector2.ZERO
	_tail_v = 0.0
	_tail_a = 0.0
	_tail_py = 0.0
	var model := _model(str(look.get("model", "%s_%s" % [role, stage])))
	_assemble(model)
	_build_props()
	_layers(self)


## 人身上的网格都多挂一层（stage3d 的补光只照这一层）
func _layers(n: Node) -> void:
	for c in n.get_children():
		if c is VisualInstance3D:
			(c as VisualInstance3D).layers = 1 | 2
		_layers(c)


func _girl() -> bool:
	return role == "mei" or bool(look.get("girl", false))


## 读一份模型（读过的记着）。glb 里：body 蒙皮，face、hair、tail* 是头这一节上的硬块。
static func _model(id: String) -> Dictionary:
	if _models.has(id):
		return _models[id]
	var scene: Node
	var from_res := dir_path.begins_with("res://")
	if from_res:
		scene = (load(dir_path + id + ".glb") as PackedScene).instantiate()
	else:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		doc.append_from_file(dir_path.path_join(id + ".glb"), state)
		scene = doc.generate_scene(state)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir_path.path_join(id + ".json")))
	var m := {"meta": meta, "tails": {}}
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var key := str(mi.name)
		if key.begins_with("tail"):
			m.tails[key] = mi.mesh
		else:
			m[key] = mi.mesh
		if key == "body":
			m.skin = mi.skin
			var names := []
			var sk: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
			for i in sk.get_bone_count():
				names.append([sk.get_bone_name(i), sk.get_bone_parent(i)])
			m.bones = names
	var png := dir_path.path_join(id + "_fringe.png")
	m.fringe = load(png) if from_res else ImageTexture.create_from_image(Image.load_from_file(png))
	scene.free()
	_models[id] = m
	return m


func _assemble(m: Dictionary) -> void:
	var meta: Dictionary = m.meta
	_spec = meta.spec.duplicate()
	var at: Dictionary = meta.joints
	var want: float = float(look.get("height", HEIGHT[stage] - (0.06 if role == "mei" else 0.0)))
	# 街坊同一个模型高矮差一点：整个人按比例缩放
	var k: float = want / float(_spec.height)
	if absf(k - 1.0) > 0.001:
		for key in _spec:
			if _spec[key] is float and key != "depth":
				_spec[key] *= k
	height = want
	_hip_y = _spec.hip_y
	for b in m.bones:
		var name: String = b[0]
		var parent: Node3D = self if int(b[1]) < 0 else j[m.bones[int(b[1])][0]]
		var p: Array = at[name]
		_bones.append(_joint(name, parent, Vector3(p[0], p[1], p[2]) * k))
	_shadow = Kit.blob_shadow(_spec.sh_half * 4.0, _spec.sh_half * 2.4, 0.55)
	add_child(_shadow)
	# 身子
	_skel = Skeleton3D.new()
	_skel.name = "skeleton"
	add_child(_skel)
	for b in m.bones:
		var i := _skel.add_bone(b[0])
		if int(b[1]) >= 0:
			_skel.set_bone_parent(i, int(b[1]))
	var pal := {}
	pal.merge(BASE_PAL)
	pal.merge(meta.get("pal", {}), true)
	pal.merge(look.get("pal", {}), true)
	var skin := Color(str(look.get("skin", pal.skin)))
	pal.skin = skin.to_html(false)
	var cols: Array[Color] = []
	for s in SLOTS:
		cols.append(Color(str(pal.get(s, pal.get({"stripe": "top", "trim": "top", "extra": "accent", "extra2": "accent"}.get(s, "ink"), "#14121A")))))
	var bm := ShaderMaterial.new()
	bm.shader = BODY
	var arr := PackedVector3Array()
	for c in cols:
		arr.append(Vector3(c.r, c.g, c.b))
	bm.set_shader_parameter("pal", arr)
	var cloth := PackedInt32Array()
	for s in SLOTS:
		cloth.append(maxi(0, WEAVES.find(str(meta.get("weave", {}).get(s, "")))))
	bm.set_shader_parameter("weave", cloth)
	bm.next_pass = _line_mat(true)
	var body := MeshInstance3D.new()
	body.name = "body"
	body.mesh = m.body
	body.skin = m.skin
	body.skeleton = NodePath("..")
	body.material_override = bm
	body.custom_aabb = AABB(Vector3(-0.9, -0.1, -0.9) * k, Vector3(1.8, height + 0.6, 1.8))
	_skel.add_child(body)
	_skel.scale = Vector3.ONE * k
	# 头
	var hc: Array = _spec.head_c
	var pivot := Vector3(hc[0], hc[1], hc[2]) * k
	face_mat = _face_mat(m, skin, pal)
	var face := _mesh(j.head, m.face, face_mat, pivot)
	face.name = "face"
	face.scale = Vector3.ONE * k
	var hair := _mesh(j.head, m.hair, _hair_mat(pal), pivot)
	hair.name = "hair"
	hair.scale = Vector3.ONE * k
	var tp: Dictionary = meta.get("tails", {})
	for key in m.tails:
		var p: Array = tp[key]
		var piv := Vector3(p[0], p[1], p[2]) * k
		var t := _mesh(j.head, m.tails[key], _hair_mat(pal, piv / k), pivot + piv)
		t.name = key
		t.scale = Vector3.ONE * k
		_tails.append([t, signf(piv.x) if absf(piv.x) > 0.02 else 0.0])


func _line_mat(body: bool, scale := 1.0, col := Color("#14121A")) -> ShaderMaterial:
	var o := ShaderMaterial.new()
	o.shader = LINE
	o.set_shader_parameter("body", 1.0 if body else 0.0)
	o.set_shader_parameter("scale", scale)
	o.set_shader_parameter("col", Vector3(col.r, col.g, col.b))
	if role != "qing" and role != "mei":
		o.set_shader_parameter("width", 0.0045)  # 街坊的线细一档
		o.set_shader_parameter("px", Vector2(1.2, 4.0))
	else:
		var cut := ShaderMaterial.new()
		cut.shader = LINE
		cut.set_shader_parameter("rim", 0.9)
		cut.set_shader_parameter("body", 1.0 if body else 0.0)
		cut.set_shader_parameter("col", Vector3(0.62, 0.58, 0.58))
		o.next_pass = cut
	return o


func _vec(c: Variant) -> Vector3:
	var q := c as Color if c is Color else Color(str(c))
	return Vector3(q.r, q.g, q.b)


func _hair_mat(pal: Dictionary, shift := Vector3.ZERO) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = HAIR
	m.set_shader_parameter("base", _vec(pal.get("hair", "#1D1C28")))
	m.set_shader_parameter("dark", _vec(pal.get("hair_dark", "#100F17")))
	m.set_shader_parameter("shine", _vec(pal.get("shine", "#3C5A66")))
	m.set_shader_parameter("radius", float(_spec.hr))
	m.set_shader_parameter("shift", shift)
	m.next_pass = _line_mat(false, 0.62)
	m.next_pass.set_shader_parameter("col", _vec(pal.get("hair_dark", "#100F17")))  # 发束之间用头发自己的深色勾，不用黑墨，不然一头黑线
	_hair_mats.append(m)
	_hair_mats.append(m.next_pass)
	if m.next_pass.next_pass != null:
		_hair_mats.append(m.next_pass.next_pass)
	return m


func _face_mat(m: Dictionary, skin: Color, pal: Dictionary) -> ShaderMaterial:
	var f := ShaderMaterial.new()
	f.shader = FACE
	var folk := role != "qing" and role != "mei"
	var kind: Dictionary = FACES["%s_%s" % ["girl" if _girl() else "boy", stage]]
	for k in kind:
		f.set_shader_parameter(k, kind[k])
	f.set_shader_parameter("skin", _vec(skin))
	f.set_shader_parameter("fringe", m.fringe)
	var iris: Array = IRIS.get(role, IRIS.folk)
	f.set_shader_parameter("iris_dark", _vec(iris[0]))
	f.set_shader_parameter("iris_light", _vec(iris[1]))
	var brow := Color(str(pal.get("hair", "#1D1C28")))
	f.set_shader_parameter("brow_col", _vec(brow.darkened(0.35 if brow.v > 0.4 else 0.0)))
	f.set_shader_parameter("mole", 1.0 if role == "mei" and stage != "childhood" else 0.0)
	f.set_shader_parameter("plain", 1.0 if folk else 0.0)
	f.next_pass = _line_mat(false, 0.55)
	(f.next_pass as ShaderMaterial).set_shader_parameter("face", 1.0)
	return f


func _joint(name: String, parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.position = pos
	parent.add_child(n)
	j[name] = n
	return n


func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


## 手上的小东西：和人同一套硬边明暗，纯一个颜色
func _toon(c: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = BODY
	var arr := PackedVector3Array()
	arr.resize(16)
	arr.fill(Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("pal", arr)
	m.set_shader_parameter("prop", 1.0)
	m.next_pass = _line_mat(false, 0.7)
	return m


func _build_props() -> void:
	var s := _spec
	var hand: Node3D = j.hand_r
	var hl: Node3D = j.hand_l
	var book := Node3D.new()
	hl.add_child(book)
	var cover := _toon(Color("#C9563F"))
	var paper := _toon(Color("#F2EBDC"))
	_mesh(book, Kit.box(Vector3(0.12, 0.16, 0.022) * (s.hr / 0.13)), cover, Vector3(-0.04, -s.hand * 1.4, 0.03))
	_mesh(book, Kit.box(Vector3(0.11, 0.15, 0.024) * (s.hr / 0.13)), paper, Vector3(-0.035, -s.hand * 1.4, 0.03))
	props.book = book
	var bowl := Node3D.new()
	hl.add_child(bowl)
	_mesh(bowl, Kit.loft([[0.0, 0.035, 0.035], [0.02, 0.055, 0.055], [0.05, 0.068, 0.068]], 16, true, false), _toon(Color("#EDEBE4")), Vector3(0, -s.hand * 1.6, 0.02))
	_mesh(bowl, Kit.loft([[0.04, 0.062, 0.062], [0.042, 0.0, 0.0]], 16, false, false), _toon(Color("#E3C68E")), Vector3(0, -s.hand * 1.6, 0.02))
	props.bowl = bowl
	var box := Node3D.new()
	add_child(box)
	_mesh(box, Kit.box(Vector3(0.36, 0.24, 0.26) * (height / 1.6)), _toon(Color("#B48A5A")))
	props.box = box
	var rod := Node3D.new()
	hand.add_child(rod)
	var rp := PackedVector3Array([Vector3(0, -s.hand, 0), Vector3(0, -s.hand + 0.4, 0.5), Vector3(0, -s.hand + 0.75, 1.1)])
	_mesh(rod, Kit.tube(rp, 0.012, 5, 0.004), _toon(Color("#6B4A2B")))
	props.rod = rod
	var ball := Node3D.new()
	add_child(ball)
	var br := 0.11 * height / 1.6 + 0.02
	_mesh(ball, Kit.ellipsoid(Vector3.ONE * br, 16, 10), _toon(Color("#F6F3EC")), Vector3(0, br, 0))
	_mesh(ball, Kit.ellipsoid(Vector3.ONE * br * 1.01, 6, 4), _toon(Color("#2B2A33")), Vector3(0, br, 0)).scale = Vector3(0.45, 0.45, 1.0)
	ball.set_meta("r", br)
	props.ball = ball
	for k in props:
		props[k].visible = false


## 只有主角独自淋雨时才搭个人伞。街坊、定妆照、标题画面都省下这套网格。
func _build_solo_umbrella() -> void:
	var s := _spec
	var hand: Node3D = j.hand_r
	var umb := Node3D.new()
	umb.name = "umbrella"
	umb.position = Vector3(0.0, -float(s.hand) * 0.4, 0.02)
	hand.add_child(umb)
	var ur: float = height * (0.37 if stage == "childhood" else 0.34)
	var uh: float = ur * 0.29
	var ulen: float = height * 0.49 + 0.16
	var shaft_pts := PackedVector3Array([
		Vector3(0.0, -0.10, -0.05),
		Vector3(0.0, -0.125, -0.025),
		Vector3(0.0, -0.10, 0.0),
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.0, ulen + 0.032, 0.0),
	])
	var h_col := Color("#2B6E68") if role == "qing" else (Color("#B44C62") if role == "mei" else Color("#7A6858"))
	var h_mat := StandardMaterial3D.new()
	h_mat.albedo_color = h_col
	h_mat.roughness = 0.58
	h_mat.metallic_specular = 0.25
	var h_mi := _mesh(umb, Kit.tube(shaft_pts, 0.0085, 6, 0.006), h_mat)
	h_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tip_mi := _mesh(umb, Kit.ellipsoid(Vector3(0.014, 0.011, 0.014), 8, 5), h_mat, Vector3(0.0, ulen + 0.014, 0.0))
	tip_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var canopy_rings: Array = [
		[ulen - uh, ur, ur],
		[ulen - uh * 0.60, ur * 0.84, ur * 0.84],
		[ulen - uh * 0.25, ur * 0.56, ur * 0.56],
		[ulen - uh * 0.04, ur * 0.20, ur * 0.20],
		[ulen, 0.014, 0.014],
	]
	var c_tint := Color(0.60, 0.85, 0.88, 0.72)
	if role == "mei":
		c_tint = Color(0.96, 0.72, 0.78, 0.74)
	elif role != "qing":
		c_tint = Color(0.82, 0.90, 0.95, 0.66)
	var c_mat := StandardMaterial3D.new()
	c_mat.albedo_color = c_tint
	c_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	c_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	c_mat.roughness = 0.26
	c_mat.metallic_specular = 0.35
	c_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var c_mi := _mesh(umb, Kit.loft(canopy_rings, 10, false, true), c_mat)
	c_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rt := SurfaceTool.new()
	rt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hub := Vector3(0.0, ulen - uh * 0.14, 0.0)
	for i in 10:
		var ang := TAU * float(i) / 10.0
		var mid_pt := Vector3(sin(ang) * ur * 0.56, ulen - uh * 0.25, cos(ang) * ur * 0.56)
		var rim_pt := Vector3(sin(ang) * ur, ulen - uh, cos(ang) * ur)
		Kit.tube_into(rt, PackedVector3Array([hub, mid_pt, rim_pt]), 0.0028, 4, 0.0020)
	var rib_mat := StandardMaterial3D.new()
	rib_mat.albedo_color = Color("#E4E0D9")
	rib_mat.roughness = 0.42
	rib_mat.metallic = 0.25
	var rib_mi := _mesh(umb, rt.commit(), rib_mat)
	rib_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	props.umbrella = umb
	_layers(umb)


# ======================================================================
# 动画
# ======================================================================

func _process(delta: float) -> void:
	animate(delta)


func _use_umbrella() -> bool:
	if not umbrella or asleep:
		return false
	if walking:
		return true
	if loop != "":
		return loop in ["sit", "gaze", "talk"]
	if emote != "":
		return emote == "sad"
	return true


func animate(delta: float) -> void:
	if j.is_empty():
		return
	_t += delta
	loop_t += delta
	if emote != "":
		emote_t += delta
	var target := _target_pose()
	if umbrella_side != 0 and not asleep:
		_pose_umbrella(target)
	elif _use_umbrella():
		if not props.has("umbrella"):
			_build_solo_umbrella()
		# 温和抬起右臂举伞（保留走路时左手摆动与步态，不覆盖睡觉与重动作）
		var sway_x := sin(_t * 1.4) * 0.018 + (sin(phase * TAU) * 0.03 if walking else 0.0)
		target["sh_r"] = Vector3(-0.44 + sway_x, 0.0, -0.22)
		target["el_r"] = Vector3(-1.18, 0.0, 0.0)
		target["hand_r"] = Vector3(0.08, 0.0, 0.0)
		target["umb_on"] = true
	if absf(look_partner) > 0.02 and not asleep and not walking and loop == "" and emote == "":
		# 空闲站立时，轻微把头部朝向和眼珠视线偏向对门
		var lp := clampf(look_partner, -1.0, 1.0)
		var nk: Vector3 = target.get("neck", Vector3.ZERO)
		target["neck"] = nk + Vector3(0.0, lp * 0.24, -lp * 0.03)
		target["look"] = Vector2(lp * 0.72, 0.04)
	var waving := not asleep and not walking and (emote in ["wave", "five"] or loop == "wave")
	if waving:
		# 亮出掌心，拇指朝内。右手撑伞时改用左手。
		if umbrella_side < 0:
			target.hand_l = Vector3(0, 1.41, 0)
		else:
			target.hand_r = Vector3(0, -1.41, 0)
	var k := 1.0 - exp(-delta * (30.0 if walking else 10.0))  # 走路跟得紧：慢半拍脚就会在地上打滑
	for name in target:
		var v: Variant = target[name]
		if v is Vector3:
			var cur: Vector3 = _pose.get(name, Vector3.ZERO)
			cur = cur.lerp(v, k)
			_pose[name] = cur
			if j.has(name):
				(j[name] as Node3D).rotation = cur
		elif v is float:
			_pose[name] = lerpf(float(_pose.get(name, v)), v, k)
	# 没写到的关节回到 0
	for name in _pose.keys():
		if not target.has(name) and _pose[name] is Vector3:
			var cur: Vector3 = (_pose[name] as Vector3).lerp(Vector3.ZERO, k)
			_pose[name] = cur
			if j.has(name):
				(j[name] as Node3D).rotation = cur
	var h: Node3D = j.hips
	h.position = Vector3(float(_pose.get("x", 0.0)), _hip_y + float(_pose.get("y", 0.0)), float(_pose.get("z", 0.0)))
	# 朝向：走着侧过去七十度，站着转回来一点；搭伴面对面
	var want := float(target.get("yaw", 0.0))
	_yaw = lerp_angle(_yaw, want, 1.0 - exp(-delta * 9.0))
	(j.root as Node3D).rotation.y = _yaw
	_face(delta, target)
	_swing_tail(delta)
	_place_props(target)
	_fingers(target, k, waving)
	if _shadow != null:
		_shadow.position.x = float(_pose.get("x", 0.0))
	_pose_bones()


## 手指：松着微弯、攥住、张开。前半节、后半节各一个角度。
func _fingers(target: Dictionary, k: float, waving: bool) -> void:
	var prop: String = target.get("prop", "")
	for sg: int in [-1, 1]:
		var n := "l" if sg > 0 else "r"
		var holding: bool = umbrella_side == sg or (sg == -1 and (target.get("umb_on", false) or prop == "rod"))
		var raised := emote == "joy" or (waving and sg == (1 if umbrella_side < 0 else -1))
		var curl := 0.10
		if holding:
			curl = 1.0
		elif raised:
			curl = -0.12
		elif target.has("curl_" + n):
			curl = float(target["curl_" + n])
		elif loop == "kite" or (sg < 0 and loop in ["write", "chalk", "eat"]):
			curl = 0.8
		elif prop in ["book", "box", "bowl"]:
			curl = 0.4
		var key := "curl_now_" + n
		var cur := lerpf(float(_pose.get(key, curl)), curl, k)
		_pose[key] = cur
		(j["fk_" + n] as Node3D).rotation = Vector3(0, 0, -sg * cur * 1.45)
		(j["fm_" + n] as Node3D).rotation = Vector3(0, 0, -sg * cur * 1.55)


func _face(delta: float, target: Dictionary) -> void:
	_blink_t -= delta
	if _blink_t <= 0.0:
		_blink_t = randf_range(2.2, 5.0)
		_blink = 1.0
	_blink = maxf(0.0, _blink - delta * 5.6)
	# 眨眼：先闭上、停一下、再慢慢睁开（中间有半睁的一两帧，不是一下开一下关）
	var b := smoothstep(0.0, 0.43, _blink) * (1.0 - smoothstep(0.67, 1.0, _blink))
	if target.has("blink"):
		b = float(target.blink)
	if face_mat == null:
		return
	# 同框时目光跟着对方，读书写字时落在手边。
	if true:
		var glance := Vector2(0.55 * signf(face_to), 0.0) if face_to != 0 else Vector2(0.24 * tanh(sin(_t * 1.04) * 5.0), 0.06 * sin(_t * 1.65))
		if target.get("prop") in ["book", "bowl"]:
			glance = Vector2(0.0, -0.74)
		_look = _look.lerp(target.get("look", glance), 1.0 - exp(-delta * 7.0))
		if not _look.is_finite():
			_look = Vector2.ZERO
		face_mat.set_shader_parameter("look", _look)
	var hb := (j.head as Node3D).global_basis if is_inside_tree() else _fig_xf(j.head).basis
	face_mat.set_shader_parameter("head_x", hb.x.normalized())
	face_mat.set_shader_parameter("head_z", hb.z.normalized())
	face_mat.set_shader_parameter("blink", b)
	var smile := float(target.get("smile", 0.55))
	if emote == "" and loop == "" and not asleep:
		var quiet := role == "qing" and stage in ["teen", "young"]
		smile = (0.035 if quiet else 0.363) + 0.154 * sin(1.33 * _t) + 0.23 * absf(look_partner)
	face_mat.set_shader_parameter("smile", smile)
	face_mat.set_shader_parameter("open", float(target.get("open", 0.0)))
	face_mat.set_shader_parameter("happy", float(target.get("happy", 0.0)))


## 辫子、发梢：阻尼弹簧跟着步子起伏，再加一点风
func _swing_tail(delta: float) -> void:
	var dt := clampf(delta, 0.0, 0.04)
	var y := float(_pose.get("y", 0.0))
	var vy := clampf((y - _tail_py) / maxf(delta, 1e-3), -2.0, 2.0)
	_tail_py = y
	var breeze := sin(_t * 1.85 + 0.4) * 0.055 + sin(_t * 3.15) * 0.02
	var drive := clampf(vy * 0.72, -0.95, 0.95) + (sin(phase * TAU * 2.0) * 0.34 if walking else 0.0) + breeze * 1.1
	# 两步小步积分防过冲
	for _s in 2:
		var h := dt * 0.5
		_tail_v += (drive - _tail_a) * 44.0 * h - _tail_v * 5.8 * h
		_tail_v = clampf(_tail_v, -6.0, 6.0)
		_tail_a = clampf(_tail_a + _tail_v * h, -0.95, 0.95)
	var lat := breeze * 0.8 + (sin(phase * TAU) * 0.095 if walking else 0.0)
	var sway := Vector2(breeze * 0.05 + lat * 0.04, -0.012 * absf(_tail_a) - (0.012 if walking else 0.0))
	for m: ShaderMaterial in _hair_mats:
		m.set_shader_parameter("sway", sway)
	if _tails.is_empty():
		return
	# 头低下、仰起来时发辫顺重力垂落
	var pitch := clampf(_fig_xf(j.head).basis.orthonormalized().get_euler().x, -1.2, 1.2)
	for t in _tails:
		var side: float = t[1]
		var bounce := absf(_tail_a) * 0.12 * side
		(t[0] as Node3D).rotation = Vector3(0.10 + _tail_a * 0.34 - pitch, lat * 0.42, bounce + lat * 0.8)


func _place_props(target: Dictionary) -> void:
	var want: String = str(target.get("prop", ""))
	var show_umb := bool(target.get("umb_on", false)) and props.has("umbrella")
	for k in props:
		props[k].visible = (k == want) or (k == "umbrella" and show_umb)
	if show_umb and j.has("hand_r") and j.has("head"):
		var umb: Node3D = props.umbrella
		var hb := _fig_xf(j.hand_r).basis.orthonormalized()
		var head_p := _local_of(j.head)
		var hand_p := _local_of(j.hand_r)
		# 伞面轻微朝头顶与身后偏一点，确保大体朝上、不插头且不挡脸
		var lean := Vector2(head_p.x - hand_p.x, head_p.z - hand_p.z - 0.08).limit_length(0.22)
		var up := Vector3(lean.x, 1.0, lean.y).normalized()
		var rt := up.cross(Vector3.BACK)
		rt = rt.normalized() if rt.length_squared() > 1e-6 else Vector3.RIGHT
		var fw := rt.cross(up).normalized()
		var ub := hb.inverse() * Basis(rt, up, fw)
		if ub.is_finite():
			umb.basis = ub
	if want == "box":
		var b: Node3D = props.box
		# 两只手中间
		var hl: Vector3 = _local_of(j.hand_l)
		var hr: Vector3 = _local_of(j.hand_r)
		b.position = (hl + hr) / 2.0 + Vector3(0, -0.04, 0)
		b.rotation.y = _yaw
	elif want == "ball":
		var bl: Node3D = props.ball
		bl.position = target.get("ball", Vector3.ZERO)
		bl.rotation.z = -float(target.get("ball_spin", 0.0))


## 伞柄靠近掌心，不随着手腕旋转倾倒。腾出另一只手招手、击掌。
func umbrella_grip() -> Vector3:
	var hand: Node3D = j.hand_l if umbrella_side > 0 else j.hand_r
	return transform * _local_of(hand, Vector3(-0.22 * umbrella_side, -0.93, 0.05) * float(_spec.hand))


func _pose_umbrella(p: Dictionary) -> void:
	var side := float(umbrella_side)
	if side < 0.0 and (emote in ["wave", "five", "shy"] or loop == "wave"):
		p.sh_l = p.sh_r * Vector3(1, -1, -1)
		p.el_l = p.el_r * Vector3(1, -1, -1)
	if not walking and loop == "" and emote == "":
		p.yaw = side * 0.40
		p.neck.y += side * 0.12
	var n := "l" if side > 0.0 else "r"
	p["sh_" + n] = Vector3(-0.41, -side * 0.23, side * 0.16)
	p["el_" + n] = Vector3(-1.96, 0, 0)
	p["hand_" + n] = Vector3(0.44, 0, -side * 0.16)


## 关节在小人自己坐标里的位置（一级级乘上去；不在场景树里也算得出）
func _local_of(n: Node3D, offset := Vector3.ZERO) -> Vector3:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != self:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf * offset


## 这一刻各关节该在哪（弧度）。键：关节名 → Vector3；x/y/z 胯的位移；yaw 朝向；smile/open/blink 脸；prop 手上拿什么
func _target_pose() -> Dictionary:
	var s := _spec
	var p := {}
	var face_dir := face_to if face_to != 0 and not walking else dir
	var old := stage == "old"
	# 站着的底子：胳膊微微张开，手肘略弯；老人背有点驼
	p.sh_l = Vector3(0.05, 0, 0.09)
	p.sh_r = Vector3(0.05, 0, -0.09)
	p.el_l = Vector3(-0.18, 0, 0)
	p.el_r = Vector3(-0.18, 0, 0)
	p.spine = Vector3(0.12 if old else 0.0, 0, 0)
	p.neck = Vector3(-0.035 if old else 0.0, 0, 0)
	p.yaw = face_dir * deg_to_rad(28.0)
	p.smile = 0.55
	var breath := sin(_t * 2.1)
	p.spine = (p.spine as Vector3) + Vector3(breath * 0.012, 0, 0)
	p.y = breath * 0.003
	if asleep:
		_pose_sleep(p)
		return p
	if walking:
		_pose_walk(p, face_dir)
		return p
	if loop != "":
		p.yaw = face_dir * deg_to_rad(32.0)
		_pose_loop(p, loop, face_dir)
		return p
	if emote != "":
		p.yaw = face_dir * deg_to_rad(40.0)
		_pose_emote(p, emote)
		return p
	_pose_idle(p, face_dir)
	return p


func _pose_walk(p: Dictionary, face_dir: int) -> void:
	# 走路：脚按一整步走过的距离踩在地上（不打滑），腿用两节的 IK 够到脚；
	# 胯在两脚撑开时最低、过渡步最高，左右晃、前后拧；肩膀反着拧，胳膊和腿反着甩，手肘慢半拍
	var s := _spec
	var g := _gait()
	var old := stage == "old"
	var L: float = s.thigh + s.shin
	p.yaw = face_dir * deg_to_rad(60.0)
	# 人侧着六十度走，脚在自己的前后方向上只有 sin60 落在街的方向上：步子放大到 1/sin60，镜头里看脚才是踩住的
	var C := _stride_len() / sin(absf(float(p.yaw)))
	var a := phase * TAU
	var sway := sin(a - TAU * 0.05)
	p.x = float(g.sway) * height * sway
	p.z = 0.0
	var roll := float(g.roll) * sway
	var yw := -float(g.pyaw) * cos(a)
	p.hips = Vector3(0.0, yw, roll)
	# 两只脚这一刻在哪（左脚 phase=0 落地，右脚差半步）
	var hb := Basis.from_euler(p.hips)
	var feet := []
	var reach := L * float(g.reach)
	var h := L
	var dip := 0.0
	for i in 2:
		var sg := 1.0 if i == 0 else -1.0
		var u := fmod(phase + 0.5 * float(i), 1.0)
		var f := _foot_track(u, C, g)
		var fx: float = sg * s.hip_half * 0.52 * float(g.width)
		var jt := hb * Vector3(sg * s.hip_half * 0.52, 0, 0) + Vector3(float(p.x), 0, 0)
		var dx: float = fx - jt.x
		# 胯最高只能到这条腿够得着的地方
		h = minf(h, sqrt(maxf(reach * reach - f.x * f.x - dx * dx, 0.01)) + f.y - jt.y)
		# 落地以后膝盖接一下力（down）
		var t := u / float(g.duty)
		if t < 0.4:
			dip = maxf(dip, sin(PI * t / 0.4))
		feet.append(Vector4(fx, f.x, f.y, f.z))
	h -= dip * float(g.dip) * L
	p.y = h - L
	for i in 2:
		var f: Vector4 = feet[i]
		var sg := 1.0 if i == 0 else -1.0
		_leg_ik(p, "l" if i == 0 else "r", sg, Vector3(f.x, s.ankle + f.z, f.y), f.w, float(g.toe_out))
	# 上身：往前倾一点；肩膀和胯反着拧、反着歪
	var lean := float(g.lean)
	var sy := (float(g.shoulder) + float(g.pyaw)) * cos(a)
	var sz := -roll * 1.25
	p.spine = Vector3(lean + 0.02 * cos(2.0 * a), sy, sz)
	# 头稳住（抵掉身子的拧和歪），再往镜头这边转一点：侧着走也看得见脸
	p.neck = Vector3(-lean * 0.5 + (0.08 if old else 0.0) + 0.015 * cos(2.0 * a), -(sy + yw) * 0.85 - face_dir * 0.45, -(roll + sz) * 0.8)
	# 胳膊：和对侧的腿一起往前；往前甩时手肘弯得多，而且慢半拍；肩歪了胳膊照样往下垂
	var arm := float(g.arm)
	var tilt := roll + sz
	for i in 2:
		var n := "l" if i == 0 else "r"
		var sg := 1.0 if i == 0 else -1.0
		var ai := a + PI * float(i)
		var sw := cos(ai - TAU * 0.04)
		var fwd := maxf(0.0, -sw)
		p["sh_" + n] = Vector3(arm * sw - float(g.arm_fwd), -sg * 0.12 * fwd * arm, sg * (float(g.arm_out) - 0.03 * fwd) - tilt)
		p["el_" + n] = Vector3(-(float(g.el0) + float(g.el1) * (0.5 - 0.5 * cos(ai - TAU * 0.1))), 0, 0)
		p["hand_" + n] = Vector3(-0.12 - 0.14 * sin(ai - TAU * 0.16), 0, sg * 0.1)


## 站着：重心在两条腿之间慢慢换，换过去就在那条腿上站一会儿；胯往撑着的那边顶、另一边落下，肩膀反着歪（对立平衡）；
## 不吃劲的那条腿膝盖松着、脚跟虚点地；脚一直踩在原地。头偶尔往旁边瞟一眼；小孩站不住，踮脚晃
func _pose_idle(p: Dictionary, face_dir: int) -> void:
	var s := _spec
	var kid := stage == "childhood"
	var old := stage == "old"
	var girl := _girl()
	var seed := float(role.length()) * 1.3 + float(stage.length()) * 0.7 + float(get_instance_id() % 97) * 0.05
	var w := clampf(sin(_t * (0.5 if kid else 0.36) + seed) * 2.0, -1.0, 1.0)
	w = w * (1.5 - 0.5 * w * w)  # +1：重心在左腿
	var amt := 0.5 if old else 1.0
	var L: float = s.thigh + s.shin
	var hh: float = s.hip_half
	p.x = w * hh * 0.32 * amt
	p.z = 0.0
	var roll := w * (0.065 if girl else 0.045) * amt
	p.hips = Vector3(0.0, w * 0.05 * amt, roll)
	var sz := -roll * 1.68
	p.spine = (p.spine as Vector3) + Vector3(0.0, -w * 0.06 * amt, sz)
	# 两只脚踩在原地：左脚稍前，女孩站得窄一点
	var fw := hh * (0.422 if girl else 0.704)
	var tip := 0.0
	if kid:
		tip = 0.3 * pow(maxf(0.0, sin(_t * 1.7 + seed)), 2.0)
	var hb := Basis.from_euler(p.hips)
	var hgt := L
	var legs := []
	for i in 2:
		var sg := 1.0 if i == 0 else -1.0
		var wt := 0.5 + 0.5 * w * sg  # 这条腿吃多少劲
		var free := 1.0 - wt
		var pr := 0.16 * free * free + tip
		var pv := _pivot(pr, s.foot * 0.45, s.ankle, false)
		var fz := (0.035 if i == 0 else -0.012) * height + pv.x
		var fx := sg * fw
		var jt := hb * Vector3(sg * hh * 0.52, 0, 0) + Vector3(float(p.x), 0, 0)
		# 承重腿接近伸直，另一条腿只随胯部高差和足尖支点弯曲。
		var reach := L * lerpf(0.972 if kid or old else 0.988, 0.998, wt)
		hgt = minf(hgt, sqrt(maxf(reach * reach - fz * fz - (fx - jt.x) * (fx - jt.x), 0.01)) + pv.y - jt.y)
		legs.append([fx, fz, pv.y, pr])
	p.y = hgt - L
	for i in 2:
		var lg: Array = legs[i]
		_leg_ik(p, "l" if i == 0 else "r", 1.0 if i == 0 else -1.0, Vector3(lg[0], s.ankle + float(lg[2]), lg[1]), lg[3], 0.16 if not girl else 0.04)
	# 胳膊顺着往下垂（肩歪了也垂直），手松松地弯着；小孩手前后晃
	var tilt := roll + sz
	var breath := sin(_t * 2.1 + (0.96 if girl else 0.0))
	var fidget := sin(_t * 1.7 + seed) * 0.12 if kid else (0.067 * w + breath * 0.012)
	p.sh_l = Vector3(0.04 + fidget, 0, (0.07 if girl else 0.09) - tilt + breath * 0.008)
	p.sh_r = Vector3(0.04 - fidget, 0, -(0.07 if girl else 0.09) - tilt - breath * 0.008)
	var bend := 0.335 if girl else 0.213
	p.el_l = Vector3(-bend - w * 0.097, 0.04, -0.063)
	p.el_r = Vector3(-bend + w * 0.097, -0.04, 0.063)
	p.hand_l = Vector3(-0.15, 0, 0.12)
	p.hand_r = Vector3(-0.15, 0, -0.12)
	# 头：放平（抵掉身子的歪），偶尔往旁边瞟一眼再转回来
	var gl := smoothstep(0.6, 0.9, sin(_t * 0.29 + seed * 1.7)) - smoothstep(0.6, 0.9, sin(_t * 0.21 + seed * 0.6))
	var incline := (-0.041 if girl else 0.024) if stage in ["teen", "young"] else 0.0
	p.neck = (p.neck as Vector3) + Vector3(
		incline * 0.4 - 0.03 * absf(gl) + breath * 0.009,
		sin(_t * 0.37) * 0.05 - face_dir * 0.2 + gl * 0.42,
		-tilt * 0.7 + w * (0.067 if girl else 0.033) + gl * 0.055 + incline)
	_stance(p, w, breath)


## 每个人站着的架子（街坊看 look.stance）。手的位置是相对上身的，按身高的几分之几给，再用两节 IK 够过去。
const STANCE := {
	"qing_childhood": "strap", "mei_childhood": "behind", "qing_teen": "pockets", "mei_teen": "behind", "qing_young": "pocket",
	"mei_young": "hip", "qing_middle": "pockets", "mei_middle": "clasp", "qing_old": "behind", "mei_old": "clasp",
}


func _stance(p: Dictionary, w: float, breath: float) -> void:
	var s := _spec
	var kind: String = str(look.get("stance", STANCE.get("%s_%s" % [role, stage], "")))
	var hip: float = s.hip_half
	var low: float = -float(s.torso) * 0.26   # 胯在上身坐标里的高度
	var U: float = float(s.upper) + float(s.fore)
	match kind:
		"pocket", "pockets":
			# 手插兜：肘往外撇，肩膀松着
			for sg: float in ([-1.0] if kind == "pocket" else [-1.0, 1.0]):
				_arm_ik(p, sg, Vector3(sg * (hip + 0.012), low + 0.01, hip * 0.36), Vector3(sg * 1.0, -0.2, -0.75))
				p["hand_" + ("l" if sg > 0 else "r")] = Vector3(0.15, 0, -sg * 0.30)
				p["curl_" + ("l" if sg > 0 else "r")] = 0.5
			if kind == "pockets":
				p.spine += Vector3(0.05, 0, 0)
				p.neck += Vector3(-0.02, 0, 0.05)
		"hip":
			_arm_ik(p, -1.0, Vector3(-(hip + 0.018), low + float(s.torso) * 0.30, hip * 0.25), Vector3(-1.0, 0.0, -0.35))
			p.hand_r = Vector3(0.0, 0.5, 0.75)
			p.curl_r = 0.55
			p.hips += Vector3(0, 0, -0.05)
			p.spine += Vector3(-0.03, 0, 0.07)
		"behind":
			# 背着手：小孩是藏着什么，老人是遛弯
			for sg: float in [-1.0, 1.0]:
				_arm_ik(p, sg, Vector3(-sg * 0.012, low + float(s.torso) * (0.16 if sg > 0 else 0.10), -(hip * 0.95 + float(s.hand) * 0.5)), Vector3(sg * 1.0, 0.1, -0.35))
				p["hand_" + ("l" if sg > 0 else "r")] = Vector3(0.0, sg * 0.6, 0.0)
				p["curl_" + ("l" if sg > 0 else "r")] = 0.6
			if stage != "old":
				p.spine += Vector3(0.05, 0, 0)
				p.neck += Vector3(-0.03, 0, 0.07)
		"clasp":
			for sg: float in [-1.0, 1.0]:
				_arm_ik(p, sg, Vector3(sg * U * 0.055, low + float(s.torso) * (0.20 if sg > 0 else 0.15), hip * 1.12 + float(s.hand) * 0.35), Vector3(sg * 1.0, -0.35, -0.55))
				p["hand_" + ("l" if sg > 0 else "r")] = Vector3(0.1, 0, -sg * 0.55)
				p["curl_" + ("l" if sg > 0 else "r")] = 0.5
		"strap":
			# 揪着书包带
			_arm_ik(p, 1.0, Vector3(hip * 0.35, float(s.torso) * 0.42, hip * 1.05), Vector3(1.0, -0.6, -0.2))
			p.hand_l = Vector3(0, 0, -0.3)
			p.curl_l = 1.0
		"arms":
			# 抱着胳膊
			for sg: float in [-1.0, 1.0]:
				_arm_ik(p, sg, Vector3(-sg * hip * 0.30, float(s.torso) * (0.30 if sg > 0 else 0.25), hip * (1.45 if sg > 0 else 1.2)), Vector3(sg * 1.0, -0.8, 0.1))
				p["hand_" + ("l" if sg > 0 else "r")] = Vector3(0, 0, -sg * 0.2)


## 两节胳膊够到一点：to 是上身（spine）坐标里手腕的位置，pole 是手肘往哪边撇
func _arm_ik(p: Dictionary, sg: float, to: Vector3, pole: Vector3) -> void:
	var s := _spec
	var n := "l" if sg > 0.0 else "r"
	var jt := (j["sh_" + n] as Node3D).position
	var U: float = s.upper
	var F: float = s.fore
	var d := to - jt
	var D := clampf(d.length(), absf(U - F) + 0.01, (U + F) * 0.998)
	d = d.normalized()
	var k := PI - acos(clampf((U * U + F * F - D * D) / (2.0 * U * F), -1.0, 1.0))
	var wrist := Vector3(0, -U - F * cos(k), F * sin(k))
	var a1 := wrist.normalized()
	var a2 := (Vector3(0, -1, 0) - a1 * a1.dot(Vector3(0, -1, 0))).normalized()
	var b2 := (pole - d * pole.dot(d)).normalized()
	if not a2.is_finite() or a2.length_squared() < 0.5:
		return
	var A := Basis(a1, a2, a1.cross(a2))
	var B := Basis(d, b2, d.cross(b2))
	p["sh_" + n] = (B * A.transposed()).orthonormalized().get_euler()
	p["el_" + n] = Vector3(-k, 0, 0)


## 每个岁数、男女走路的样子（幅度都是弧度 / 身高、腿长的几分之几）
func _gait() -> Dictionary:
	var girl := _girl()
	var g := {"duty": 0.6, "reach": 0.995, "clr": 0.075, "heel": 0.3, "toe": 0.62, "dip": 0.022, "sway": 0.007, "roll": 0.04, "pyaw": 0.1, "shoulder": 0.08,
		"lean": 0.05, "arm": 0.42, "arm_fwd": 0.03, "arm_out": 0.11, "el0": 0.22, "el1": 0.38, "width": 1.15, "toe_out": 0.12}
	match stage:
		"childhood":
			g.merge({"duty": 0.56, "reach": 0.985, "clr": 0.11, "heel": 0.34, "toe": 0.72, "dip": 0.04, "arm": 0.62, "el1": 0.55, "lean": 0.03, "sway": 0.01, "roll": 0.045}, true)
		"teen":
			g.merge({"duty": 0.58, "reach": 0.993, "clr": 0.09, "toe": 0.7, "dip": 0.03, "arm": 0.5, "el1": 0.45, "lean": 0.07}, true)
		"middle":
			g.merge({"duty": 0.61, "clr": 0.06, "heel": 0.24, "toe": 0.5, "dip": 0.016, "arm": 0.3, "el1": 0.26, "pyaw": 0.08, "lean": 0.04}, true)
		"old":
			g.merge({"duty": 0.66, "reach": 0.988, "clr": 0.04, "heel": 0.1, "toe": 0.28, "dip": 0.008, "arm": 0.14, "el0": 0.42, "el1": 0.1,
				"pyaw": 0.05, "shoulder": 0.03, "roll": 0.025, "sway": 0.009, "lean": 0.15, "toe_out": 0.2}, true)
	if girl:
		# 女孩：脚落在一条线上（稍微交叉），胯摆得多一点，胳膊贴着身子、甩得小
		g.width = 0.25
		g.roll = float(g.roll) * 1.7
		g.sway = float(g.sway) * 1.25
		g.pyaw = float(g.pyaw) * 1.25
		g.arm = float(g.arm) * 0.78
		g.arm_out = 0.06
		g.el0 = float(g.el0) + 0.08
		g.toe_out = float(g.toe_out) * 0.3
		g.clr = float(g.clr) * 0.85
		g.dip = float(g.dip) * 0.8
	if bool(_spec.get("long_skirt", false)):
		# 长裙：脚抬得低一点、蹬地脚跟翻得少一点（穿长裙的人都这么走，膝盖、后跟不去顶裙摆）
		g.clr = float(g.clr) * 0.8
		g.toe = float(g.toe) * 0.85
		g.heel = float(g.heel) * 0.85
	return g


## 一整步（两步）在小人自己的坐标里走多远：2D 那边 STRIDE 像素走完一整步，1 像素 = 1 厘米，再抵掉小人的放大
func _stride_len() -> float:
	const ACT := {"childhood": 74.0, "teen": 104.0, "young": 120.0, "middle": 112.0, "old": 78.0}
	var px: float = ACT.get(stage, 110.0)
	if role == "folk":
		px = 74.0 if stage == "childhood" else (94.0 if stage == "old" else 108.0)
	if has_meta("stride"):
		px = float(get_meta("stride"))
	var sc: float = global_transform.basis.get_scale().x if is_inside_tree() else scale.x
	return px / 100.0 / maxf(sc, 0.01)


## 一只脚在一整步里的轨迹。u：这只脚自己的进度（0 = 脚跟着地）。
## 返回 (前后 z, 脚踝抬高, 脚的俯仰：正 = 脚尖朝下)：着地时脚尖翘、绕脚跟放平；蹬地时绕前脚掌抬脚跟；腾空时抬起来往前送
func _foot_track(u: float, C: float, g: Dictionary) -> Vector3:
	var s := _spec
	var duty := float(g.duty)
	var fa: float = s.ankle
	var heel_b: float = s.foot * 0.3  # 脚跟在脚踝后面多远
	var ball_f: float = s.foot * 0.45  # 前脚掌在脚踝前面多远
	if u < duty:
		var t := u / duty
		var z := C * duty * (0.5 - t)
		var hs := float(g.heel) * (1.0 - smoothstep(0.0, 0.18, t))
		var r := clampf((t - 0.5) / 0.5, 0.0, 1.0)
		var tp := float(g.toe) * r * r
		var hz := _pivot(-hs, heel_b, fa, true)
		var tz := _pivot(tp, ball_f, fa, false)
		return Vector3(z + hz.x + tz.x, hz.y + tz.y, tp - hs)
	var t2 := (u - duty) / (1.0 - duty)
	var z0 := -C * duty * 0.5
	var z1 := C * duty * 0.5
	var p0 := _pivot(float(g.toe), ball_f, fa, false)
	var p1 := _pivot(-float(g.heel), heel_b, fa, true)
	var e := t2 * t2 * (3.0 - 2.0 * t2)
	var z := lerpf(z0 + p0.x, z1 + p1.x, e)
	var lift: float = lerpf(p0.y, p1.y, e) + float(g.clr) * (s.thigh + s.shin) * sin(PI * pow(t2, 0.8))
	var pitch := lerpf(float(g.toe), -float(g.heel), smoothstep(0.0, 0.9, t2))
	return Vector3(z, lift, pitch)


## 脚绕脚跟（脚尖翘起，ang < 0）或绕前脚掌（脚跟抬起，ang > 0）转 ang 时，脚踝跟着挪多少：(前后, 上下)
func _pivot(ang: float, arm: float, fa: float, heel: bool) -> Vector2:
	var c := cos(ang)
	var sn := sin(absf(ang))
	if heel:
		return Vector2(arm * (c - 1.0) - fa * sn, fa * (c - 1.0) + arm * sn)
	return Vector2(arm * (1.0 - c) + fa * sn, fa * (c - 1.0) + arm * sn)


## 两节腿的 IK：胯（p.x/p.y/p.z、p.hips 已经定了）→ 脚踝落到 foot（小人自己的坐标）；脚底按 pitch 俯仰，左右放平
func _leg_ik(p: Dictionary, n: String, sg: float, foot: Vector3, pitch: float, toe_out: float) -> void:
	var s := _spec
	var hp: Vector3 = p.get("hips", Vector3.ZERO)
	var hb := Basis.from_euler(hp)
	var hip := Vector3(float(p.get("x", 0.0)), _hip_y + float(p.get("y", 0.0)), float(p.get("z", 0.0)))
	var jt := hip + hb * Vector3(sg * s.hip_half * 0.52, 0, 0)
	var ty := -hp.y + sg * toe_out
	var d := Basis(Vector3.UP, ty).inverse() * (hb.inverse() * (foot - jt))
	var T: float = s.thigh
	var S: float = s.shin
	var D := clampf(d.length(), absf(T - S) + 0.01, (T + S) * 0.9995)
	var k := PI - acos(clampf((T * T + S * S - D * D) / (2.0 * T * S), -1.0, 1.0))
	var ey := -T - S * cos(k)
	var ez := -S * sin(k)
	var tz := asin(clampf(d.x / maxf(-ey, 1e-4), -1.0, 1.0))
	var tx := wrapf(atan2(d.z, d.y) - atan2(ez, ey * cos(tz)), -PI, PI)
	p["th_" + n] = Vector3(tx, ty, tz)
	p["kn_" + n] = Vector3(k, 0, 0)
	p["an_" + n] = Vector3(pitch - tx - k, 0, -tz - hp.z)


func _pose_sleep(p: Dictionary) -> void:
	# 坐着打盹：头歪下来，胳膊搭着
	_pose_sit(p)
	p.neck = Vector3(0.55, 0.0, 0.25)
	p.spine = Vector3(0.25, 0, 0)
	p.blink = 1.0
	p.smile = 0.2
	p.yaw = deg_to_rad(10.0) * dir


func _pose_sit(p: Dictionary) -> void:
	var s := _spec
	p.y = -s.thigh * 0.92
	p.z = -s.thigh * 0.15
	p.th_l = Vector3(-1.45, 0, 0.08)
	p.th_r = Vector3(-1.45, 0, -0.08)
	p.kn_l = Vector3(1.4, 0, 0)
	p.kn_r = Vector3(1.4, 0, 0)
	p.sh_l = Vector3(-0.35, 0, 0.12)
	p.sh_r = Vector3(-0.35, 0, -0.12)
	p.el_l = Vector3(-0.6, 0, 0)
	p.el_r = Vector3(-0.6, 0, 0)


func _crouch(p: Dictionary, depth := 1.0) -> void:
	var s := _spec
	p.y = -s.thigh * 0.55 * depth
	p.th_l = Vector3(-1.2 * depth, 0, 0.18)
	p.th_r = Vector3(-1.0 * depth, 0, -0.18)
	p.kn_l = Vector3(2.0 * depth, 0, 0)
	p.kn_r = Vector3(1.9 * depth, 0, 0)
	p.an_l = Vector3(-0.7 * depth, 0, 0)
	p.an_r = Vector3(-0.8 * depth, 0, 0)
	p.spine = Vector3(0.45 * depth, 0, 0)


func _pose_emote(p: Dictionary, e: String) -> void:
	var t := emote_t
	match e:
		"wave":
			var w := sin(t * 11.0)
			p.sh_r = Vector3(-0.3, 0, -2.5 + w * 0.12)
			p.el_r = Vector3(-0.25, 0, -0.35 - w * 0.35)
			p.neck = Vector3(-0.05, 0, 0.12)
			p.smile = 0.9
			p.open = 0.3
		"joy":
			var hop := maxf(0.0, sin(t * 9.0)) * (1.0 if t < 1.0 else 0.0)
			p.y = hop * 0.12 * height / 1.4
			p.sh_l = Vector3(-0.2, 0, 2.5)
			p.sh_r = Vector3(-0.2, 0, -2.5)
			p.el_l = Vector3(-0.3, 0, 0)
			p.el_r = Vector3(-0.3, 0, 0)
			p.kn_l = Vector3(hop * 0.9, 0, 0)
			p.kn_r = Vector3(hop * 0.9, 0, 0)
			p.th_l = Vector3(-hop * 0.4, 0, 0)
			p.th_r = Vector3(-hop * 0.4, 0, 0)
			p.smile = 1.0
			p.open = 0.6
			p.happy = 1.0
			p.blink = 1.0
		"sad":
			p.neck = Vector3(0.45, 0, 0)
			p.spine = Vector3(0.22, 0, 0)
			p.sh_l = Vector3(0.1, 0, 0.04)
			p.sh_r = Vector3(0.1, 0, -0.04)
			p.smile = -0.8
			p.y = -0.01
		"five":
			p.sh_r = Vector3(-2.7, 0, -0.25)
			p.el_r = Vector3(-0.2, 0, 0)
			p.yaw = (face_to if face_to != 0 else dir) * deg_to_rad(70.0)
			p.smile = 1.0
			p.open = 0.4
		"shy":
			p.sh_r = Vector3(-2.3, 0, -0.75)
			p.el_r = Vector3(-2.3, 0, 0)
			p.neck = Vector3(0.12, 0.2, 0.18)
			p.smile = 0.7
			p.th_l = Vector3(0, 0, -0.06)
			p.kn_l = Vector3(0.2, 0, 0)


func _pose_loop(p: Dictionary, lp: String, face_dir: int) -> void:
	var t := loop_t
	var s := _spec
	match lp:
		"sit":
			_pose_sit(p)
			p.neck = Vector3(0.05, sin(t * 0.5) * 0.2, 0)
		"wave":
			_pose_emote(p, "wave")
		"write", "chalk":
			if lp == "chalk":
				p.sh_r = Vector3(-2.0 + sin(t * 3.0) * 0.1, 0, -0.2 + sin(t * 5.0) * 0.15)
				p.el_r = Vector3(-0.5, 0, 0)
				p.neck = Vector3(-0.15, 0, 0)
				p.yaw = face_dir * deg_to_rad(60.0)
			else:
				p.neck = Vector3(0.4, 0, 0)
				p.spine = Vector3(0.12, 0, 0)
				p.sh_l = Vector3(-0.6, 0, 0.15)
				p.el_l = Vector3(-1.4, 0, 0)
				p.sh_r = Vector3(-0.55 + sin(t * 6.0) * 0.05, 0, -0.2 + cos(t * 6.0) * 0.06)
				p.el_r = Vector3(-1.3, 0, 0)
				p.prop = "book"
		"read":
			p.neck = Vector3(0.35, 0, 0)
			p.sh_l = Vector3(-0.75, 0, 0.12)
			p.el_l = Vector3(-1.25, 0, 0)
			p.sh_r = Vector3(-0.75, 0, -0.12)
			p.el_r = Vector3(-1.25, 0, 0)
			if fmod(t, 6.0) > 5.4:
				p.sh_r = Vector3(-0.9, 0, -0.35)
			p.prop = "book"
		"eat":
			var bite := smoothstep(0.0, 0.3, fmod(t, 1.6)) * (1.0 - smoothstep(0.7, 1.0, fmod(t, 1.6)))
			p.sh_l = Vector3(-0.55, 0, 0.18)
			p.el_l = Vector3(-1.35, 0, 0)
			p.sh_r = Vector3(-0.4 - bite * 0.55, 0, -0.15)
			p.el_r = Vector3(-1.2 - bite * 1.1, 0, 0)
			p.neck = Vector3(0.15 - bite * 0.1, 0, 0)
			p.open = bite * 0.6
			p.smile = 0.8
			p.prop = "bowl"
		"type", "piano", "busy", "wash":
			var f := 10.0 if lp != "wash" else 5.0
			p.sh_l = Vector3(-0.55, 0, 0.1)
			p.sh_r = Vector3(-0.55, 0, -0.1)
			p.el_l = Vector3(-1.0 + sin(t * f) * 0.12, 0, 0)
			p.el_r = Vector3(-1.0 + sin(t * f + 1.7) * 0.12, 0, 0)
			p.neck = Vector3(0.3, 0, 0)
			if lp == "piano":
				_pose_sit(p)
				p.sh_l = Vector3(-0.8, 0, 0.15)
				p.sh_r = Vector3(-0.8, 0, -0.15)
				p.el_l = Vector3(-0.6 + sin(t * f) * 0.15, 0, 0)
				p.el_r = Vector3(-0.6 + sin(t * f + 1.7) * 0.15, 0, 0)
			if lp == "wash":
				p.el_l = Vector3(-1.3, 0, sin(t * f) * 0.3)
				p.el_r = Vector3(-1.3, 0, -sin(t * f) * 0.3)
				p.spine = Vector3(0.2, 0, 0)
		"kick":
			# 颠球：右脚一下一下往上踢，球在脚面上方跳
			var period := 0.72
			var u := fmod(t, period) / period
			var kick := smoothstep(0.0, 0.18, u) * (1.0 - smoothstep(0.25, 0.55, u))
			p.th_r = Vector3(-0.9 * kick, 0, 0)
			p.kn_r = Vector3(0.5 + 0.4 * kick, 0, 0)
			p.an_r = Vector3(-0.3 * kick, 0, 0)
			p.sh_l = Vector3(-0.3, 0, 0.6)
			p.sh_r = Vector3(-0.2, 0, -0.55)
			p.neck = Vector3(0.35, 0, 0)
			var hball := 0.08 + absf(sin(u * PI)) * 0.42 * height / 1.4
			p.ball = _forward(0.18) + Vector3(0, hball, 0)
			p.ball_spin = t * 6.0
			p.prop = "ball"
		"pass":
			# 对着踢：球滚到脚边那一下出脚
			var ph := pass_phase
			var kick2 := 1.0 - smoothstep(0.0, 0.16, ph) if ph < 0.5 else smoothstep(0.82, 1.0, ph) * 0.5
			p.th_r = Vector3(-0.85 * kick2 + 0.25 * smoothstep(0.82, 0.95, ph), 0, 0)
			p.kn_r = Vector3(0.3 + 0.3 * kick2, 0, 0)
			p.sh_l = Vector3(-0.3, 0, 0.45)
			p.sh_r = Vector3(0.2, 0, -0.4)
			# 侧过去一半、头往镜头这边转，从高处的镜头看得见脸（不然只看见头顶）
			p.neck = Vector3(0.1, -face_dir * 0.35, 0)
			p.yaw = face_dir * deg_to_rad(55.0)
		"hop":
			var u2 := fmod(t, 0.62) / 0.62
			var up := sin(u2 * PI)
			p.y = up * 0.1 * height / 1.4
			p.th_l = Vector3(-0.5 * up, 0, 0)
			p.kn_l = Vector3(1.3 * up, 0, 0)
			p.th_r = Vector3(0.1 * up, 0, 0)
			p.kn_r = Vector3(0.3 * up, 0, 0)
			p.sh_l = Vector3(-0.3, 0, 0.7)
			p.sh_r = Vector3(-0.3, 0, -0.7)
			p.smile = 1.0
			p.open = 0.3 * up
		"fix":
			_crouch(p, 1.0)
			p.sh_l = Vector3(-1.0, 0, 0.2)
			p.sh_r = Vector3(-1.1 + sin(t * 4.0) * 0.15, 0, -0.2)
			p.el_l = Vector3(-0.6, 0, 0)
			p.el_r = Vector3(-0.7 + sin(t * 8.0) * 0.2, 0, 0)
			p.neck = Vector3(0.25, 0, 0)
			p.yaw = face_dir * deg_to_rad(55.0)
		"carry":
			p.sh_l = Vector3(-0.85, 0, 0.2)
			p.sh_r = Vector3(-0.85, 0, -0.2)
			p.el_l = Vector3(-1.0, 0, -0.3)
			p.el_r = Vector3(-1.0, 0, 0.3)
			p.spine = Vector3(-0.08, 0, 0)
			p.y = -absf(sin(t * 4.0)) * 0.01
			p.prop = "box"
		"cook":
			p.sh_l = Vector3(-0.6, 0, 0.15)
			p.el_l = Vector3(-1.0, 0, 0)
			p.sh_r = Vector3(-0.7 + sin(t * 4.5) * 0.18, 0, -0.25 + cos(t * 4.5) * 0.18)
			p.el_r = Vector3(-0.9, 0, 0)
			p.neck = Vector3(0.3, 0, 0)
			p.spine = Vector3(0.1, 0, 0)
			p.yaw = face_dir * deg_to_rad(15.0)
		"fish":
			p.sh_r = Vector3(-0.9 + sin(t * 1.3) * 0.05, 0, -0.1)
			p.el_r = Vector3(-0.6, 0, 0)
			p.sh_l = Vector3(-0.7, 0, 0.3)
			p.el_l = Vector3(-1.0, 0, 0)
			p.neck = Vector3(0.1, 0, 0)
			p.yaw = face_dir * deg_to_rad(65.0)
			p.prop = "rod"
		"chess":
			_pose_sit(p)
			var reach := smoothstep(0.0, 0.3, fmod(t, 4.0)) * (1.0 - smoothstep(0.6, 1.0, fmod(t, 4.0)))
			p.sh_r = Vector3(-0.7 - reach * 0.4, 0, -0.1)
			p.el_r = Vector3(-0.8 + reach * 0.5, 0, 0)
			p.sh_l = Vector3(-0.5, 0, 0.3)
			p.el_l = Vector3(-1.6, 0, 0.0)
			p.neck = Vector3(0.35, 0, 0)
			p.yaw = face_dir * deg_to_rad(70.0)
		"talk":
			var g := sin(t * 2.3)
			p.sh_r = Vector3(-0.5 - maxf(0.0, g) * 0.4, 0, -0.25 - maxf(0.0, g) * 0.3)
			p.el_r = Vector3(-1.1, 0, 0)
			p.sh_l = Vector3(-0.1, 0, 0.12)
			p.neck = Vector3(sin(t * 3.1) * 0.08, 0, sin(t * 1.7) * 0.06)
			p.open = maxf(0.0, sin(t * 11.0)) * 0.45 * (0.5 + 0.5 * maxf(0.0, sin(t * 1.3)))
			p.smile = 0.7
			p.yaw = face_dir * deg_to_rad(62.0)
		"sing":
			p.sh_r = Vector3(-1.2, 0, -0.6 + sin(t * 1.8) * 0.15)
			p.el_r = Vector3(-0.3, 0, 0)
			p.sh_l = Vector3(-0.5, 0, 0.15)
			p.el_l = Vector3(-1.4, 0, 0)
			p.neck = Vector3(-0.2, 0, sin(t * 1.8) * 0.1)
			p.open = 0.55 + sin(t * 4.0) * 0.25
			p.blink = 1.0 if fmod(t, 5.0) < 2.0 else 0.0
			p.smile = 0.6
		"kite":
			var tug := sin(t * 1.7)
			p.sh_r = Vector3(-2.2 + tug * 0.15, 0, -0.2)
			p.el_r = Vector3(-0.2, 0, 0)
			p.sh_l = Vector3(-0.8, 0, 0.2)
			p.el_l = Vector3(-0.9, 0, 0)
			p.neck = Vector3(-0.55, 0, 0)
			p.smile = 0.9
			p.open = 0.2
		"gaze":
			p.sh_l = Vector3(0.45, 0, 0.12)
			p.sh_r = Vector3(0.45, 0, -0.12)
			p.el_l = Vector3(-0.9, 0, 0)
			p.el_r = Vector3(-0.9, 0, 0)
			p.neck = Vector3(-0.15, sin(t * 0.4) * 0.3, 0)
			p.spine = Vector3(-0.05, 0, 0)
			p.smile = 0.4
			p.yaw = face_dir * deg_to_rad(50.0)
		"exercise":
			var u3 := sin(t * 2.6)
			p.sh_l = Vector3(-0.2, 0, 1.4 + u3 * 1.2)
			p.sh_r = Vector3(-0.2, 0, -1.4 - u3 * 1.2)
			p.el_l = Vector3(-0.1, 0, 0)
			p.el_r = Vector3(-0.1, 0, 0)
			p.y = -maxf(0.0, -u3) * 0.05
			p.kn_l = Vector3(maxf(0.0, -u3) * 0.3, 0, 0)
			p.kn_r = Vector3(maxf(0.0, -u3) * 0.3, 0, 0)
			p.th_l = Vector3(-maxf(0.0, -u3) * 0.15, 0, 0.08)
			p.th_r = Vector3(-maxf(0.0, -u3) * 0.15, 0, -0.08)
		"brush":
			# 蹲着在地上写（老人拿水笔写地书 / 小孩堆沙子）
			_crouch(p, 0.8)
			p.sh_r = Vector3(-1.0 + sin(t * 2.0) * 0.2, 0, -0.3 + cos(t * 2.0) * 0.2)
			p.el_r = Vector3(-0.3, 0, 0)
			p.sh_l = Vector3(-0.6, 0, 0.3)
			p.el_l = Vector3(-1.2, 0, 0)
			p.neck = Vector3(0.4, 0, 0)
		_:
			p.sh_l = Vector3(-0.5, 0, 0.1)
			p.sh_r = Vector3(-0.5 + sin(t * 5.0) * 0.1, 0, -0.1)
			p.el_l = Vector3(-1.0, 0, 0)
			p.el_r = Vector3(-1.1, 0, 0)
			p.neck = Vector3(0.3, 0, 0)


## 人前面多远的一点（人自己的坐标里，按朝向）
func _forward(dist: float) -> Vector3:
	return Vector3(sin(_yaw) * dist, 0, cos(_yaw) * dist)


## 关节在小人自己坐标里的整个变换（_local_of 只要位置）
func _fig_xf(n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != self:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


## 骨头跟着关节走。骨架整个按身高缩放过，位置要折回去。
func _pose_bones() -> void:
	var k: float = _skel.scale.x
	for i in _bones.size():
		var n: Node3D = _bones[i]
		_skel.set_bone_pose_position(i, n.position / k)
		_skel.set_bone_pose_rotation(i, n.quaternion)
