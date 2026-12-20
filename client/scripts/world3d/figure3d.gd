extends Node3D
## 实时 3D 人物：头、躯干、上臂、小臂、手、大腿、小腿和鞋由关节连接，
## 关节是一串 Node3D（骨骼），每帧按「在干什么」算出各关节的角度（程序动画），和 2D 精灵表的那几套动作一一对上：
##   走（按走过的距离推步子，脚底不打滑）、站着喘气眨眼、坐、睡、招手、高兴、泄气、击掌、不好意思，
##   和 actor.gd ACT_LOOP 的二十一套专属动作（写字、看书、吃饭、颠球、对踢、修车、做饭、钓鱼……）。
## 脸由 Kit.anime_head 的截面和 face_anime 的局部彩绘配合，发束按曲线铺开，手和裙摆随动作形变。
## 人朝 +Z（对着镜头）是 0；侧着走时转到七十度（脸还看得见），停下来转回三分之一。
## 不带任何模型文件：长相、衣服、身高都在 LOOKS / _spec 里，改数就变。

const Kit := preload("res://scripts/world3d/kit3d.gd")
const Wardrobe := preload("res://scripts/world3d/wardrobe.gd")
const FACE := preload("res://shaders/3d/face_anime.gdshader")
const TOON := preload("res://shaders/3d/toon.gdshader")
const OUTLINE := preload("res://shaders/3d/outline.gdshader")

## 日漫风的三种画法（菜单 / 出图挑一种，所有人一起换）：
##   清透：明暗交界软一点、细细的暖色勾线、颜色略淡（日常番的感觉）
##   青春：交界硬、勾线粗、颜色饱和、轮廓光亮（热闹一点）
##   绘本：没有勾线、明暗晕开、带一点纸纹（水彩绘本）
const STYLES := {
	"qingtou": {"name": "清透", "soft": 0.06, "band": 0.16, "outline": 0.00235, "line_k": 0.46, "rim": 0.24, "sat": 0.95, "shade": Color(0.68, 0.66, 0.83), "floor": 0.98, "paper": 0.0},
	"qingchun": {"name": "青春", "soft": 0.008, "band": 0.18, "outline": 0.0075, "line_k": 0.18, "rim": 0.75, "sat": 1.18, "shade": Color(0.6, 0.5, 0.72), "floor": 0.95, "paper": 0.0},
	"huiben": {"name": "绘本", "soft": 0.45, "band": -0.1, "outline": 0.0, "line_k": 0.5, "rim": 0.1, "sat": 0.78, "shade": Color(0.86, 0.74, 0.7), "floor": 1.2, "paper": 0.45},
}
static var style := "qingtou"
const USE_GLB := false  ## 造型甲的 glb（#82）；换成日漫风以后不用了，留着接口
const CLOTH := preload("res://shaders/3d/cloth.gdshader")
const P := preload("res://scripts/ui/palette.gd")
const FACE_TEX := preload("res://shaders/3d/face_tex.gdshader")

## 旧 GLB 造型可用 USE_GLB 切回。现在两位主角和街坊都由程序生成。
const GLB_DIR := "res://art3d/figures/"
const GLB_STAGE := {"childhood": "child", "teen": "teen", "young": "young", "middle": "middle", "old": "old"}
static var _portrait_meshes := {}  ## 只缓存主角十套固定网格，表情材质逐人实例化
static var _face_spots := {}  ## 脸贴图 → 眼睛、嘴在哪（读一次）

## 身高（米）：和 actor.gd 的 HEIGHT 一样（世界像素 ÷ 100）
const HEIGHT := {"childhood": 1.12, "teen": 1.52, "young": 1.72, "middle": 1.70, "old": 1.60}
## 头多大（半径，米）：小孩头大、显得可爱；大人收一点
## 手办的比例：小孩四头半（可爱）、少年六头、青年近七头（腿长）、中年六头半、老人六头
const HEAD := {"childhood": 0.138, "teen": 0.126, "young": 0.12, "middle": 0.127, "old": 0.126}  ## 比手办略大一号：游戏镜头远，脸要看得清
const SKIN := Color(1.0, 0.86, 0.77)
const HAIR_DARK := Color(0.22, 0.17, 0.15)
const HAIR_GREY := Color(0.88, 0.89, 0.93)  ## 银白，带一点冷
## 主角的头发：青蓝黑（冷蓝的光泽），梅栗红（暖的光泽）——剪影一眼分得开
const HAIR := {"qing": Color("#25283a"), "mei": Color("#582f34")}
const HAIR_SHADER := preload("res://shaders/3d/hair_anime.gdshader")
## 眼睛：[深色, 浅色]
const IRIS := {"qing": [Color(0.07, 0.11, 0.17), Color(0.28, 0.58, 0.64)], "mei": [Color(0.24, 0.08, 0.06), Color(0.95, 0.52, 0.28)]}

## 衣服：每个人每个岁数段一套。top 上衣（stripe 横条纹颜色、band 领口袖口的颜色、sleeve 0 无袖 / 0.5 短袖 / 1 长袖）、
## bottom 下装（legs 0.35 短裤 / 1 长裤；dress 连衣裙长到哪：大腿的几分之几）、shoes、socks
const LOOKS := {
	"qing": {
		"childhood": {"top": "#F3EFE6", "stripe": "#2E8B7A", "sleeve": 0.5, "bottom": "#2F3B57", "legs": 0.42, "socks": "#F5F2EA", "shoes": "#E9E6E0", "shoe2": "#2E8B7A", "hair": "boy"},
		"teen": {"top": "#343b4c", "band": "#2d3444", "side": "#eee8db", "inner": "#ece6d8", "inner_w": 0.041, "sleeve": 1.0, "bottom": "#333a48", "legs": 1.0, "shoes": "#ECE8E0", "shoe2": "#2B2A33", "hair": "boy_long"},
		"young": {"top": "#384e57", "band": "#384e57", "inner": "#F3EFE6", "inner_w": 0.3, "sleeve": 1.0, "bottom": "#384153", "legs": 1.0, "shoes": "#EFEBE4", "shoe2": "#36565e", "hair": "boy_side"},
		"middle": {"top": "#3E4A5A", "band": "#3E4A5A", "inner": "#DCD6C8", "inner_w": 0.24, "sleeve": 1.0, "bottom": "#7D6E55", "legs": 1.0, "shoes": "#4A3328", "shoe2": "#2E221C", "hair": "boy_short"},
		"old": {"top": "#5B6E68", "band": "#5B6E68", "inner": "#DDD6C6", "inner_w": 0.22, "sleeve": 1.0, "bottom": "#5E5A55", "legs": 1.0, "shoes": "#2B2724", "shoe2": "#1E1B19", "hair": "boy_old"},
	},
	"mei": {
		"childhood": {"top": "#f2e6d4", "dress": "#b44a47", "dress_len": 0.55, "sleeve": 0.5, "bottom": "#f2e6d4", "legs": 0.0, "socks": "#F8F5EE", "shoes": "#C23A4F", "shoe2": "#7A2030", "hair": "pigtails"},
		"teen": {"top": "#343b4c", "band": "#2d3444", "side": "#eee8db", "inner": "#ece6d8", "inner_w": 0.041, "sleeve": 1.0, "bottom": "#333a48", "legs": 1.0, "shoes": "#ECE8E0", "shoe2": "#b44a47", "hair": "ponytail"},
		"young": {"top": "#e0ceaf", "inner": "#863746", "inner_w": 0.3, "dress": "#863746", "dress_len": 0.66, "sleeve": 1.0, "bottom": "#3A3440", "legs": 1.0, "shoes": "#5B3A2E", "shoe2": "#3A251D", "hair": "long"},
		"middle": {"top": "#A98762", "band": "#A98762", "inner": "#C8475B", "inner_w": 0.26, "sleeve": 1.0, "bottom": "#3B3A46", "legs": 1.0, "dress": "#3B3A46", "dress_len": 0.8, "shoes": "#4B3229", "shoe2": "#2E1F19", "hair": "bun"},
		"old": {"top": "#a74354", "band": "#DDD6C6", "inner": "#DDD6C6", "inner_w": 0.22, "sleeve": 1.0, "bottom": "#4A4650", "legs": 1.0, "shoes": "#2B2724", "shoe2": "#1E1B19", "hair": "bun_grey"},
	},
}

var role := "qing"
var stage := "childhood"
var look: Dictionary = {}  ## 街坊用：不用 LOOKS，自己给一套（同样的键）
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
var _bob := 0.0
var _tail: Node3D = null   ## 马尾 / 辫子：跟着走路甩
var _loose_hair: ShaderMaterial
var _tail_v := 0.0
var _tail_a := 0.0
var _tail_py := 0.0
var _shadow: MeshInstance3D
var from_glb := false      ## 用的是造型甲的模型（不是程序搭的）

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
	look = p_look if not p_look.is_empty() else LOOKS.get(role, LOOKS.qing).get(stage, {})
	for c in get_children():
		c.queue_free()
	j.clear()
	props.clear()
	_pose.clear()
	# 两人同框时错开第一次眨眼，也避免换年龄时继承半闭的眼睛。
	_blink_t = 2.67 if role == "mei" else 1.84
	_blink = 0.0
	_look = Vector2.ZERO
	_tail = null
	_loose_hair = null
	_tail_v = 0.0
	_tail_a = 0.0
	_tail_py = 0.0
	height = float(look.get("height", HEIGHT[stage]))
	if role == "mei" and p_look.is_empty():
		height -= 0.06  # 梅比青矮一点（actor.gd：同岁数矮 6 像素）
	_spec = _make_spec()
	from_glb = USE_GLB and p_look.is_empty() and _build_glb()
	if not from_glb:
		_build_body()
	_layers(self)
	_drop_lite(false)  # 旧的低模跟着旧部件一起拆了


## 人身上的网格都多挂一层（stage3d 的补光只照这一层）
func _layers(n: Node) -> void:
	for c in n.get_children():
		if c is VisualInstance3D:
			(c as VisualInstance3D).layers = 1 | 2
		_layers(c)


## 按身高和头的大小推出各段的长度（米）
func _make_spec() -> Dictionary:
	var hgt := height
	var hr: float = float(look.get("head", HEAD.get(stage, 0.124)))
	var kid := stage == "childhood"
	var girl := role == "mei" or bool(look.get("girl", false))
	var fuller := stage == "middle" or stage == "old" or bool(look.get("old", false))
	var bld := float(look.get("build", 1.0))
	var s := {}
	s.hr = hr
	s.head_c = hgt - hr * 1.08
	# 脖子细、略长一点（日漫手办的脖子），小孩短
	s.neck = (0.04 if kid else 0.065) * (1.0 if not girl else 0.97) * (0.9 if stage == "old" else 1.0)
	s.shoulder_y = s.head_c - hr * 0.93 - s.neck
	# 腿长：年轻人腿最长
	s.hip_y = hgt * float({"childhood": 0.44, "teen": 0.49, "young": 0.51, "middle": 0.5, "old": 0.49}.get(stage, 0.49))
	s.torso = s.shoulder_y - s.hip_y
	s.ankle = hgt * 0.045
	s.thigh = (s.hip_y - s.ankle) * 0.52
	s.shin = (s.hip_y - s.ankle) * 0.48
	var broad := 0.0 if girl else 1.0
	# 男孩肩宽而直，女孩肩窄、腰细、胯宽一点
	s.sh_half = hgt * (0.1 if kid else lerpf(0.094, 0.108 if stage == "teen" else 0.111, broad)) * bld
	s.hip_half = hgt * (0.072 if kid else lerpf(0.086, 0.074, broad)) * bld * (1.04 if fuller else 1.0)
	s.waist = hgt * (0.074 if kid else lerpf(0.066, 0.079, broad)) * bld * (1.14 if fuller else 1.0)
	s.depth = 0.72 if kid else 0.62
	s.upper = hgt * (0.148 if kid else 0.163)
	s.fore = hgt * (0.126 if kid else 0.137)
	s.arm_r = hgt * (0.026 if kid else 0.0215) * (0.9 if girl else 1.0) * (1.06 if fuller else 1.0)
	s.leg_r = hgt * (0.04 if kid else 0.034) * (0.93 if girl else 1.0) * (1.04 if fuller else 1.0)
	s.hand = hgt * (0.039 if kid else 0.041)
	s.foot = hgt * (0.125 if kid else 0.13)
	return s


func _cloth(c: Variant, stripe: Variant = null, _band: Variant = null, _rough := 0.85) -> ShaderMaterial:
	var m := _toon(Color(str(c)))
	m.set_shader_parameter("weave", 0.065 if stage == "young" else 0.044)
	m.set_shader_parameter("sheen", 0.19)
	m.set_shader_parameter("cut_size", Vector2(_spec.sh_half, _spec.torso))
	if stripe != null:
		m.set_shader_parameter("stripe_col", Color(str(stripe)))
		m.set_shader_parameter("stripes", 1.0)
	return m


## 日漫的材质：赛璐璐两块明暗 + 描边（按选的那一版风格）
func _toon(c: Color, hair_mat := false, metal := false) -> ShaderMaterial:
	var st: Dictionary = STYLES.get(style, STYLES.qingtou)
	var m := ShaderMaterial.new()
	m.shader = TOON
	m.set_shader_parameter("base", c)
	_style_params(m, st)
	if metal:
		m.set_shader_parameter("metal_trim", 1.0)
	if hair_mat:
		m.set_shader_parameter("hair", 1.0)
		m.set_shader_parameter("rim", float(st.rim) * 0.6)
	_outline(m, c, st, 0.36 if metal else 0.74)
	return m


func _style_params(m: ShaderMaterial, st: Dictionary) -> void:
	m.set_shader_parameter("soft", float(st.soft))
	m.set_shader_parameter("band", float(st.band))
	m.set_shader_parameter("shade_tint", st.shade)
	m.set_shader_parameter("shade_floor", float(st.floor))
	m.set_shader_parameter("rim", float(st.rim))
	m.set_shader_parameter("sat", float(st.sat))
	m.set_shader_parameter("paper", float(st.paper))


func _outline(m: ShaderMaterial, c: Color, st: Dictionary, scale := 1.0) -> void:
	# 细线：小孩按身高缩，大人再细一点（大人的线粗了显得卡通）
	var w := float(st.outline) * scale * (height / 1.6 if height < 1.6 else 0.88)
	if w <= 0.0:
		return
	var o := ShaderMaterial.new()
	o.shader = OUTLINE
	var k := float(st.line_k)
	# 线色 = 那块颜色压暗、往暖棕里偏（浅色的布、皮肤是浅棕线，深色的布是更深一档的同色）
	var lc := Color(c.r * k + 0.07, c.g * k * 0.9 + 0.035, c.b * k * 0.84 + 0.03)
	o.set_shader_parameter("col", lc)
	o.set_shader_parameter("width", w)
	m.next_pass = o


## 鼻尖、唇缝和眼睛按头半径定位。浮雕和面部彩绘共用同一组锚点。
func _features(girl: bool) -> Vector3:
	# 童年眼位低。青的眉骨离眼睑近，鼻梁和下庭稍长。
	var v: Vector3 = {
		"childhood": Vector3(-0.236, -0.478, -0.646),
		"teen": Vector3(-0.176, -0.49, -0.659) if girl else Vector3(-0.156, -0.506, -0.692),
		"young": Vector3(-0.151, -0.501, -0.679) if girl else Vector3(-0.123, -0.522, -0.712),
		"middle": Vector3(-0.145, -0.503, -0.68) if girl else Vector3(-0.118, -0.519, -0.706),
		"old": Vector3(-0.132, -0.49, -0.668) if girl else Vector3(-0.115, -0.521, -0.69),
	}.get(stage, Vector3(-0.18, -0.46, -0.65))
	return v


func _face_mat(lk: Dictionary) -> ShaderMaterial:
	var st: Dictionary = STYLES.get(style, STYLES.qingtou)
	var m := ShaderMaterial.new()
	m.shader = FACE
	var kid := stage == "childhood"
	var girl := role == "mei" or bool(lk.get("girl", false))
	var folk := role != "qing" and role != "mei"
	var sk := Color(str(lk.get("skin", SKIN.to_html())))
	var landmarks := _features(girl)
	m.set_shader_parameter("radius", _spec.hr)
	var complexion := sk * (Color(1.023, 1.004, 1.008) if girl else Color(1.018, 0.99, 0.98))
	if stage == "old":
		complexion *= Color(0.985, 0.951, 0.925)
	m.set_shader_parameter("skin", complexion)
	# 眼裂长宽不同比例，避免只把同一个五官等比缩放。
	var size: Vector2 = {
		"childhood": Vector2(0.21, 0.155),
		"teen": Vector2(0.214, 0.138) if girl else Vector2(0.21, 0.112),
		"young": Vector2(0.211, 0.129) if girl else Vector2(0.207, 0.103),
		"middle": Vector2(0.206, 0.13) if girl else Vector2(0.204, 0.108),
		"old": Vector2(0.192, 0.133) if girl else Vector2(0.185, 0.102),
	}.get(stage, Vector2(0.195, 0.12))
	m.set_shader_parameter("eye_w", size.x * (0.84 if folk else 1.0))
	m.set_shader_parameter("eye_t", size.y * (0.8 if folk else 1.0))
	m.set_shader_parameter("eye_h", landmarks.x)
	m.set_shader_parameter("eye_gap", 0.368 if kid else (0.351 if girl else 0.354))
	m.set_shader_parameter("tilt", 0.016 if kid else (0.118 if girl else 0.145))
	m.set_shader_parameter("lash", 1.0 if girl else 0.0)
	m.set_shader_parameter("iris_size", (1.0 if not folk else 0.93) * {"childhood": 1.09, "teen": 1.035, "middle": 0.945, "old": 0.914}.get(stage, 1.0))
	m.set_shader_parameter("brow_arch", 0.22 if girl else 0.115)
	m.set_shader_parameter("brow_w", 0.771 if kid else (0.885 if girl else 1.19))
	m.set_shader_parameter("nose_h", landmarks.y)
	m.set_shader_parameter("mouth_h", landmarks.z)
	m.set_shader_parameter("mouth_w", 0.124 if kid else (0.149 if girl else 0.174))
	m.set_shader_parameter("mole", role == "mei" and not kid)
	# 眼珠：青是青绿（上深下透亮），梅是琥珀；街坊是普通的褐色
	var iris: Array = [Color(0.15, 0.1, 0.08), Color(0.5, 0.36, 0.24)]
	if role == "qing":
		iris = [Color("#222040"), Color("#32a2b7")]
	elif role == "mei":
		iris = [Color("#511a34"), Color("#ec753b")]
	if stage == "old":
		iris[1] = (iris[1] as Color).darkened(0.15)  # 老了眼珠的颜色沉一点、柔一点
	m.set_shader_parameter("iris_dark", iris[0])
	m.set_shader_parameter("iris_light", iris[1])
	var age: float = {"childhood": 0.0, "teen": 0.1, "young": 0.2, "middle": 0.56, "old": 0.9}.get(stage, 0.2)
	m.set_shader_parameter("age", age)
	var bl: float = 0.59 if kid else (0.398 if girl else 0.134)
	if stage == "old":
		bl *= 0.7
	elif stage == "middle":
		bl *= 0.8
	m.set_shader_parameter("blush", bl * (0.7 if folk else 1.0))
	var hc := _hair_col(lk)
	var grey := hc.get_luminance() > 0.5
	m.set_shader_parameter("brow_col", hc.darkened(0.56 if grey else 0.0).lerp(Color("#54243a" if girl else "#342337"), 0.55))
	m.set_shader_parameter("line_col", Color("#331427" if girl else "#181427").lerp(hc, 0.15))
	m.set_shader_parameter("lip", Color("#d35861" if girl else "#ad5554"))
	m.set_shader_parameter("blush_col", Color(1.0, 0.516, 0.516))
	m.set_shader_parameter("smile", 0.6)
	# 正面的明暗分界由头部朝向决定，耳侧与后颈仍跟随网格法线。
	m.set_shader_parameter("soft", clampf(float(st.soft) * 2.5, 0.14, 0.6))
	m.set_shader_parameter("band", minf(float(st.band), 0.0) - 0.12)
	m.set_shader_parameter("sss", 0.14)
	m.set_shader_parameter("shade_tint", Color(1.0, 0.79, 0.79) * (st.shade as Color).lightened(0.35))
	m.set_shader_parameter("shade_floor", float(st.floor))
	m.set_shader_parameter("rim", float(st.rim))
	m.set_shader_parameter("sat", float(st.sat))
	m.set_shader_parameter("paper", float(st.paper))
	_outline(m, sk * Color(0.43, 0.30, 0.47), st, 0.54)
	return m


func _hair_col(lk: Dictionary) -> Color:
	if lk.has("hair_col"):
		return Color(str(lk.hair_col))
	var kind := str(lk.get("hair", "boy"))
	if kind.ends_with("_grey") or kind == "boy_old":
		return HAIR_GREY
	return HAIR.get(role, HAIR_DARK)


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


func _sculpt(head: Node3D, head_c: Vector3, hrv: Vector3, skin: ShaderMaterial, sk_col: Color, girl: bool, tailored: bool) -> void:
	var kid := stage == "childhood"
	var adult := stage in ["young", "middle", "old"]
	var hr := hrv.y
	var mature := 0.0 if kid else (0.64 if stage == "teen" else 1.0)
	var key := role + "/" + stage
	var parts: Array = _portrait_meshes.get(key, []) if tailored else []
	if parts.is_empty():
		parts = [Kit.anime_head(hrv, mature, girl, _features(girl), tailored, stage == "old"), Kit.ears(hrv)]
		if tailored:
			_portrait_meshes[key] = parts
	_mesh(head, parts[0], face_mat, head_c).name = "face"
	var ear_mat: ShaderMaterial = skin.duplicate()
	ear_mat.set_shader_parameter("base", sk_col * Color(0.975, 0.84, 0.839))
	ear_mat.next_pass = null
	_mesh(head, parts[1], ear_mat, head_c).name = "ears"
	if tailored and role == "qing" and stage == "old":
		var frame := _toon(Color("#574544"), false, true)
		frame.next_pass = null
		_mesh(head, Kit.spectacles(hr, _features(girl).x), frame, head_c).name = "glasses"
	if tailored and role == "mei" and adult:
		var gold := _toon(Color("#dcab62"), false, true)
		var bead := _toon(Color("#358985" if stage == "young" else "#fff1d9"), false, true)
		for side: float in [-1.0, 1.0]:
			var pin := head_c + hr * Vector3(side * 0.826, -0.363, 0.112)
			_mesh(head, Kit.ellipsoid(Vector3.ONE * hr * 0.038, 10, 6), gold, pin)
			if stage == "young":
				_mesh(head, Kit.tube(PackedVector3Array([Vector3.ZERO, Vector3.DOWN * 0.12 * hr]), 0.008 * hr), gold, pin)
				pin.y -= 0.143 * hr
			else:
				pin.z += hr * 0.02
			_mesh(head, Kit.ellipsoid(Vector3(0.027, 0.039, 0.027) * hr, 10, 6), bead, pin)


func _build_body() -> void:
	var s := _spec
	var lk := look
	var kid := stage == "childhood"
	var girl := role == "mei" or bool(lk.get("girl", false))
	var adult := not kid and stage != "teen"
	var st_: Dictionary = STYLES.get(style, STYLES.qingtou)
	# 皮肤：比脸略深一点点（手、胳膊常在暗处），交界透暖红，没有布纹和绒光
	var sk_col := Color(str(lk.get("skin", SKIN.to_html())))
	var skin := _toon(sk_col * Color(0.97, 0.92, 0.89))
	skin.set_shader_parameter("weave", 0.0)
	skin.set_shader_parameter("sheen", 0.0)
	skin.set_shader_parameter("skin_k", 1.0)
	skin.set_shader_parameter("shade_tint", Color(0.98, 0.72, 0.68) * (st_.shade as Color).lightened(0.3))
	var top := _cloth(lk.get("top", "#ffffff"), lk.get("stripe"))
	# 短袖和上身各有原点。肩关节恰好隔整数条纹，垂手时能对花。
	if kid and lk.has("stripe"):
		var drop: float = 0.568 * s.torso
		top.set_shader_parameter("stripe_pitch", drop / maxf(roundf(drop / 0.045), 1.0))
	var bottom := _cloth(lk.get("bottom", "#333344"))
	if lk.has("side"):
		# 运动校服：袖子、裤腿两侧白条
		for m in [top, bottom]:
			m.set_shader_parameter("side", 1.0)
			m.set_shader_parameter("side_col", Color(str(lk.side)))
	# 前襟：敞开的外套 / 开衫露出里面那件（只在前胸那块网格上，袖子用 top）
	var front: ShaderMaterial = top.duplicate()
	front.set_shader_parameter("side", 0.0)
	if lk.has("inner"):
		front.set_shader_parameter("panel", 1.0)
		if stage == "teen" and role in ["qing", "mei"]:
			front.set_shader_parameter("zip", Vector2(_spec.torso * (0.5 if girl else 0.39), _spec.torso * 0.78))
			front.set_shader_parameter("yoke", Vector2(_spec.torso * 0.423, _spec.sh_half))
			front.set_shader_parameter("piping", Color("#b24944" if girl else "#387877"))
		front.set_shader_parameter("panel_col", Color(str(lk.inner)))
		front.set_shader_parameter("panel_w", _spec.sh_half * float(lk.get("inner_w", 0.25)))
	var band: Variant = lk.get("band")
	var band_m := _cloth(band) if band != null else top
	var shoe_m := _toon(Color(str(lk.get("shoes", "#eeeeee"))))
	shoe_m.set_shader_parameter("sheen", 0.12)
	shoe_m.set_shader_parameter("weave", 0.0)
	var sole_m := _toon(Color(str(lk.get("shoe2", "#333333"))))
	sole_m.set_shader_parameter("weave", 0.0)
	var sock_m := _cloth(lk.get("socks", lk.get("bottom", "#333344")))
	var root := _joint("root", self, Vector3.ZERO)
	_shadow = Kit.blob_shadow(s.sh_half * 4.2, s.sh_half * 2.6, 0.5)
	add_child(_shadow)
	var hips := _joint("hips", root, Vector3(0, s.hip_y, 0))
	_hip_y = s.hip_y
	var tailored: bool = role in ["qing", "mei"] and lk == LOOKS[role][stage]
	var T: float = s.torso
	var hh: float = s.hip_half
	var d: float = s.depth
	var wa: float = s.waist
	var dress: Variant = lk.get("dress")
	# 胯：裆、胯骨（女孩宽一点）、收到腰；裤腰那圈压暗（腰带的窝）
	var pelvis_rings := [
		[-0.11 * T, hh * 0.42, hh * 0.4 * d / 0.6, 0.0, 0.0, 0.8],
		[-0.06 * T, hh * 0.92, hh * 0.74 * d / 0.6, 0.0, -hh * 0.03, 0.92],
		[0.02 * T, hh * 1.04, hh * 0.84 * d / 0.6, 0.0, -hh * 0.05],
		[0.14 * T, lerpf(hh, wa, 0.45) * 1.02, lerpf(hh, wa, 0.45) * 0.8 * d / 0.6, 0.0, -hh * 0.03],
		[0.27 * T, wa * 0.98, wa * 0.76 * d / 0.6, 0.0, 0.0, 0.88],
		[0.31 * T, wa * 0.94, wa * 0.72 * d / 0.6, 0.0, 0.0, 0.8],
	]
	var pants_on_hips: Material = bottom
	if dress != null:
		# 穿裙子：胯整个藏在裙子里，用裙子的布（走路胯一拧，深色裤腰会从裙腰边上露出一小块）
		pants_on_hips = _cloth(dress)
	if dress != null:
		# 裙子里头的胯收小一圈，免得从裙腰鼓出来
		for r in pelvis_rings:
			r[1] *= 0.8
			r[2] *= 0.8
	_mesh(hips, Kit.loft(pelvis_rings, 20), pants_on_hips)
	# 裙子：从腰往下撑开，长到大腿的几分之几（腿在里头摆）；裙摆一圈褶，小孩、年轻的褶深（百褶），中年的浅（A 字）
	if dress != null:
		var L: float = (s.thigh + s.shin) * float(lk.get("dress_len", 0.6))
		var flare: float = hh * (1.85 if kid else (1.5 if stage != "middle" else 1.38))
		var pl := 0.16 if kid else (0.1 if stage == "young" or stage == "teen" else 0.05)
		var skirt_m := _cloth(dress)
		var pleats := 16 if kid else 20
		if tailored and role == "mei":
			skirt_m.set_shader_parameter("skirt_trim", Vector2(pleats, 0.56 if stage == "middle" else 1.0))
		skirt_m.set_shader_parameter("hem", 1.0)
		skirt_m.set_shader_parameter("hem_y", -L + 0.012 * height)
		var w0 := Vector2(wa * 0.97, wa * 0.76)
		var w1 := Vector2(flare, flare * 0.9)
		# 裙子前后两片能荡出去（blend shape）：走路时膝盖、小腿顶到哪，那半边裙子就荡到哪
		var push := flare * 0.9
		var skirt := _mesh(hips, Kit.skirt(0.2 * T, L + 0.2 * T, w0, w1, pleats, pl, 60, push), skirt_m)
		skirt.material_override.set_shader_parameter("double", 1.0)
		skirt.set_meta("fit", {"top": 0.2 * T, "len": L + 0.2 * T, "w0": w0, "w1": w1, "pl": pl, "push": push})
		j["skirt"] = skirt
	# 上身：腰细、肋骨往上撑开、胸口（女孩有一点胸型、男孩胸口平而宽）、肩线、斜方肌收到脖子
	var spine := _joint("spine", hips, Vector3(0, 0.26 * T, 0))
	var sh: float = s.sh_half
	var tucked := dress != null or kid
	# 上衣下摆：塞进去的（裙子、小孩）停在腰上；外套、卫衣盖过胯
	var hem_y: float = -0.06 * T if tucked else -float(lk.get("top_len", 0.36 if lk.has("inner") else 0.3)) * T
	var bust: float = 0.0 if not girl or kid else (0.55 if stage == "teen" or stage == "old" else 0.85)
	var dk: float = d / 0.6
	var chest_rings := []
	if not tucked:
		var hw: float = maxf(hh * 1.1, wa * 1.08)
		chest_rings.append([hem_y, hw, hw * 0.78 * dk, 0.0, -hh * 0.04, 0.82])
		chest_rings.append([hem_y + 0.04 * T, hw * 1.01, hw * 0.79 * dk, 0.0, -hh * 0.04])
		chest_rings.append([lerpf(hem_y, 0.0, 0.6), lerpf(hw, wa * 1.04, 0.6), lerpf(hw * 0.78, wa * 0.8, 0.6) * dk])
	else:
		chest_rings.append([-0.06 * T, wa * 1.0, wa * 0.78 * dk, 0.0, 0.0, 0.84])
	chest_rings.append_array([
		[0.04 * T, wa * (1.0 if not tucked else 0.98), wa * 0.78 * dk],
		[0.18 * T, lerpf(wa, sh * 0.82, 0.45), lerpf(wa * 0.8, sh * 0.55, 0.45) * dk, 0.0, sh * 0.02 * bust, 1.0 - 0.06 * bust],
		[0.3 * T, sh * (0.8 + 0.02 * bust), sh * (0.56 + 0.06 * bust) * dk, 0.0, sh * (0.03 + 0.07 * bust)],
		[0.42 * T, sh * 0.88, sh * (0.57 + 0.04 * bust) * dk, 0.0, sh * (0.04 + 0.05 * bust)],
		[0.53 * T, sh * 0.95, sh * 0.54 * dk, 0.0, sh * 0.02],
		[0.61 * T, sh * 1.0, sh * 0.5 * dk],
		[0.665 * T, sh * 0.9, sh * 0.46 * dk],
		[0.73 * T, sh * 0.58, sh * 0.38 * dk, 0.0, -sh * 0.02],
		[0.78 * T, s.hr * 0.4, s.hr * 0.36, 0.0, -sh * 0.02, 0.78],
	])
	if not tucked:
		# 盖过胯的那截下摆：每圈都比裤腰、胯骨大一点（不让裤子从衣服里戳出来）
		for r in chest_rings:
			var hy: float = float(r[0]) + 0.26 * T
			if hy > 0.33 * T:
				continue
			var k := 0
			while k < pelvis_rings.size() - 2 and float(pelvis_rings[k + 1][0]) < hy:
				k += 1
			var p0: Array = pelvis_rings[k]
			var p1: Array = pelvis_rings[k + 1]
			var f := clampf((hy - float(p0[0])) / maxf(float(p1[0]) - float(p0[0]), 0.0001), 0.0, 1.0)
			r[1] = maxf(float(r[1]), lerpf(float(p0[1]), float(p1[1]), f) * 1.14)
			r[2] = maxf(float(r[2]), lerpf(float(p0[2]), float(p1[2]), f) * 1.14 + hh * 0.05)
	if tailored and kid and dress == null:
		for row in chest_rings.slice(0, 3):
			row[1] *= 1.10
			row[2] *= 1.09
	if tailored and not kid:
		# 从颈根到肩头是一条斜坡，袖窿贴进去，避免两粒圆球凸在锁骨两头。
		chest_rings[-4][1] = sh * 1.122
		chest_rings[-3][1] = sh * 1.012
		chest_rings[-3][0] = 0.676 * T
		chest_rings.insert(-3, [0.652 * T, sh * 1.091, sh * 0.48 * dk])
		chest_rings[-2][0] = 0.746 * T
	if tailored and not tucked:
		# 外套的下摆拢成两道褶，腰侧留出内衬的厚度。
		for row in chest_rings:
			var fullness := 1.0 - smoothstep(0.10, 0.63, float(row[0]) / T)
			row[1] *= 1.0 + fullness * 0.082
			row[2] *= 1.0 + fullness * 0.11
		if stage == "old":
			# 老年人有一点前倾，前襟给裤子的上沿留出余量。
			for row in chest_rings.slice(0, 2):
				row[2] *= 1.10
		var rib: Array = chest_rings[1]
		chest_rings.insert(2, [hem_y + 0.088 * T, rib[1] * 1.06, rib[2] * 1.055, 0.0, 0.0, 0.96])
		chest_rings.insert(3, [hem_y + 0.129 * T, rib[1] * 1.03, rib[2] * 1.02, 0.0, -0.003, 0.81])
	var chest_m: ShaderMaterial = front
	if tailored and stage == "young" and girl:
		chest_m.set_shader_parameter("ribbing", 1.0)
	if dress != null and kid and not tailored:
		chest_m = _cloth(dress)  # 主角的背带裙另裁衣片
	chest_m = chest_m.duplicate()
	if not tucked:
		# 下摆一道收边（罗纹 / 折边），深一点
		chest_m.set_shader_parameter("hem", 1.0)
		chest_m.set_shader_parameter("hem_y", hem_y + 0.045 * T)
	_mesh(spine, Kit.loft(chest_rings, 32), chest_m)
	if tailored:
		var trim := _lite_mat(chest_m)
		trim.next_pass = null
		trim.set_shader_parameter("zip", Vector2.ZERO)
		trim.set_shader_parameter("yoke", Vector2.ZERO)
		trim.set_shader_parameter("weave", 0.049)
		trim.set_shader_parameter("ribbing", 0.0)
		_mesh(spine, Wardrobe.new().cut(chest_rings, s, role, stage, lk), trim).name = "tailoring"
	if kid and dress != null:
		# 白领子：小圆领，翻在外面
		var collar := Kit.loft([[0.69 * T, sh * 0.66, sh * 0.5, 0.0, 0.0, 0.85], [0.73 * T, sh * 0.6, sh * 0.47], [0.775 * T, s.hr * 0.48, s.hr * 0.44, 0.0, -sh * 0.02]], 18, false, false)
		_mesh(spine, collar, _cloth(lk.get("top")))
	elif tailored and not kid:
		var stand := Kit.loft([
			[-0.035 * T, sh * 0.5, sh * 0.365, 0, 0, 0.75],
			[0.0, s.hr * 0.47, s.hr * 0.435, 0, 0, 0.90],
			[0.047 * T, s.hr * 0.423, s.hr * 0.40],
			[0.052 * T, s.hr * 0.4, s.hr * 0.374, 0, 0, 0.76],
			[0.049 * T, s.hr * 0.29, s.hr * 0.265, 0, 0, 0.6],
		], 24, false, false)
		var neckband := _cloth(lk.get("inner", "#ece6d8"))
		if girl and stage == "young":
			neckband.set_shader_parameter("ribbing", 1.0)
		_mesh(spine, stand, neckband, Vector3(0, 0.765 * T, 0), Vector3(0.17, 0, 0))
	elif band != null:
		# 领子：运动服是立领（拉链拉到底）；外套、衬衫是翻领，前低后高（往前倾着放），底下一圈影
		var stand := lk.has("side")
		var collar2 := Kit.loft([[-0.035 * T, sh * 0.6, sh * 0.45 * dk, 0.0, 0.0, 0.8], [0.0, sh * 0.5, sh * 0.39 * dk], [0.045 * T, s.hr * 0.5, s.hr * 0.45, 0.0, -sh * 0.01]], 20, false, false)
		_mesh(spine, collar2, band_m, Vector3(0, 0.74 * T, -sh * 0.03), Vector3(0.0 if stand else 0.32, 0, 0))
	# 脖子、头（日漫：脖子细、头大一点、下巴收尖）
	var neck := _joint("neck", spine, Vector3(0, 0.76 * T, 0))
	# 脖子比脸暗一档（下巴底下的影），日漫的头才「立」在脖子上
	var neck_m: ShaderMaterial = skin.duplicate()
	neck_m.set_shader_parameter("base", sk_col * Color(0.9, 0.8, 0.79))
	# 颈根向斜方肌展开，后颈向颅底倾斜；下颌挡住的半边压一层暖影。
	var nr: float = s.hr * (0.239 if girl else 0.301)
	var neck_length: float = s.neck
	var neck_rows := [
		[-0.024, nr * 1.53, nr * 1.19, 0, -0.005, 0.78],
		[0.002, nr * 1.26, nr * 1.12, 0, -0.004, 0.95],
		[neck_length * 0.43, nr * 1.02, nr, 0, -0.002],
		[neck_length * 0.70, nr * 0.96, nr, 0, 0, 0.95],
		[neck_length * 0.78, nr * 0.96, nr, 0, 0, 0.66],
		[neck_length, nr, nr * 1.08, 0, 0, 0.58],
		[neck_length + 0.05, nr * 1.19, nr * 1.23, 0, 0.001, 0.53],
	]
	_mesh(neck, Kit.loft(neck_rows, 24), neck_m)
	var head := _joint("head", neck, Vector3(0, s.neck, 0))
	var hr: float = s.hr
	var hrv := Vector3(hr * (0.914 if kid else 0.854), hr, hr * 0.95)
	var head_c := Vector3(0, hr * 0.92, 0)
	face_mat = _face_mat(lk)
	_sculpt(head, head_c, hrv, skin, sk_col, girl, tailored)
	_build_hair(head, head_c, hrv, str(lk.get("hair", "boy")), lk)
	# 胳膊
	# 上臂鼓在上头、往手肘收；小臂往手腕收细（手腕要「细」才秀气）；袖口一道边
	var sleeve := float(lk.get("sleeve", 1.0))
	var sleeve_m: ShaderMaterial = top if not (kid and dress != null) else _cloth(lk.get("top"))
	if tailored and stage == "teen":
		sleeve_m = sleeve_m.duplicate()
		sleeve_m.set_shader_parameter("yoke", Vector2(-0.10 * s.upper, -0.036 * s.upper))
		sleeve_m.set_shader_parameter("piping", Color("#b24944" if girl else "#387877"))
	var cuff_m: ShaderMaterial = sleeve_m.duplicate()
	cuff_m.set_shader_parameter("hem", 1.0)
	cuff_m.set_shader_parameter("hem_y", -s.fore + 0.022 * height if sleeve >= 1.0 else -s.upper * sleeve + 0.016 * height)
	# 外套收袖，衬衫从里面露一道。运动衫的袖口另织罗纹。
	var jacket := tailored and stage in ["young", "middle"]
	var knit: ShaderMaterial
	if tailored and sleeve >= 1.0:
		knit = band_m.duplicate()
		knit.set_shader_parameter("ribbing", 0.0 if jacket else 1.0)
		knit.set_shader_parameter("side", 0.0)
		knit.set_shader_parameter("hem", 1.0)
		knit.set_shader_parameter("hem_y", height * 0.014)
	var lining := _cloth(lk.get("inner", "#eee7dc")) if jacket else null
	var brass := _toon(Color("#bd9754"), false, true) if jacket else null
	if jacket:
		brass.next_pass = null
	for side in [["l", 1.0], ["r", -1.0]]:
		var n: String = side[0]
		var sg: float = side[1]
		var shj := _joint("sh_" + n, spine, Vector3(sg * sh * (0.954 if tailored and dress != null else 0.90), (0.589 if tailored and not kid else 0.568) * T, 0))
		var ar: float = s.arm_r
		if sleeve < 1.0:
			_mesh(shj, Kit.limb(s.upper, ar * 1.05, ar * 0.84, 12, 1.0, 0.07, 0.3), skin)
			if sleeve > 0.0:
				# 短袖：袖筒套在上臂上半截，口大一点、往外张
				var reach: float = s.upper * sleeve
				var rim := ar * (1.58 if girl else 1.73)
				_mesh(shj, Kit.loft([
					[-reach * 0.95, ar * 0.99, ar * 0.99, 0, 0, 0.51],
					[-reach * 1.005, rim * 0.94, rim * 0.94, 0, 0, 0.61],
					[-reach, rim, rim], [-reach * 0.83, rim, rim],
					[-reach * 0.77, rim * 0.98, rim * 0.98, 0, 0, 0.78],
					[-reach * 0.64, rim * 1.02, rim * 1.02, 0, 0, 1, 0.1],
					[0, rim, rim, 0, 0, 1, 0.05],
					[ar * 0.84, rim * 0.84, rim * 0.84, -sg * ar * 0.14],
					[ar * 1.2, rim * 0.51, rim * 0.53, -sg * ar * 0.37],
					[ar * 1.37, rim * 0.2, rim * 0.27, -sg * ar * 0.55]
				], 18, false, true, 6), cuff_m)
		else:
			_mesh(shj, Wardrobe.folds(s.upper, ar * 1.59, false, false, sg) if tailored else Kit.limb(s.upper, ar * 1.08, ar * 0.98, 12, 1.0, 0.07, 0.3), sleeve_m)
		var el := _joint("el_" + n, shj, Vector3(0, -s.upper, 0))
		if sleeve < 1.0:
			# 桡骨、尺骨在腕口压扁，两侧与手背汇合。末端缩进手掌内。
			_mesh(el, Kit.loft([
				[-s.fore - ar * 0.16, ar * 0.31, ar * 0.39],
				[-s.fore, ar * 0.42, ar * 0.54],
				[-s.fore * 0.85, ar * 0.48, ar * 0.60],
				[-s.fore * 0.61, ar * 0.66, ar * 0.72, sg * ar * 0.03],
				[-s.fore * 0.30, ar * 0.84, ar * 0.90, sg * ar * 0.075],
				[-s.fore * 0.15, ar * 0.88, ar * 0.94, sg * ar * 0.04],
				[0.0, ar * 0.84, ar * 0.85],
				[ar * 0.55, ar * 0.63, ar * 0.64],
				[ar * 0.8, ar * 0.22, ar * 0.22]
			], 14), skin)
		else:
			_mesh(el, Wardrobe.folds(s.fore, ar * 1.49, true, false, sg) if tailored else Kit.limb(s.fore, ar * 1.0, ar * 0.84, 12, 1.0, 0.05, 0.3), top if tailored or band != null else cuff_m)
			if tailored:
				var h := height * 0.023
				var cr := ar * (1.21 if jacket else 1.11)
				var offset: float = -s.fore + (0.14 if jacket else -0.09) * h
				_mesh(el, Kit.loft([
					[h * 0.08, cr * 0.55, cr * 0.55, 0, 0, 0.5],
					[-h * 0.034, cr * 0.92, cr * 0.92, 0, 0, 0.74],
					[0.0, cr, cr], [h * 0.83, cr * 1.035, cr * 1.035],
					[h, cr, cr, 0, 0, 0.85],
					[h * 0.99, cr * 0.81, cr * 0.81, 0, 0, 0.5]
				], 18, false), knit, Vector3(0, offset, 0))
				if jacket:
					_mesh(el, Kit.loft([
						[-h * 0.25, cr * 0.73, cr * 0.73], [h * 0.33, cr * 0.82, cr * 0.82, 0, 0, 0.73]
					], 16), lining, Vector3(0, offset, 0))
					var stud := Kit.ellipsoid(Vector3(0.12, 0.17, 0.17) * h, 10, 6)
					for y: float in [0.29, 0.71]:
						_mesh(el, stud, brass, Vector3(sg * cr * 0.94, offset + h * y, cr * 0.4))
			elif band != null:
				_mesh(el, Kit.limb(0.034 * height / 1.6, ar * 0.95, ar * 0.92, 12, 1.0, 0.0, 0.5, 0.8), band_m, Vector3(0, -s.fore + 0.03 * height / 1.6, 0))
		var hand := _joint("hand_" + n, el, Vector3(0, -s.fore, 0))
		var size: float = s.hand * (1.115 if tailored else 1.0)
		var fingers := _mesh(hand, Kit.hand(size, 0.915 if girl else 1.0, sg, tailored), skin)
		if tailored:
			j["fingers_" + n] = fingers
	# 腿：大腿鼓在上头、膝盖收、小腿肚、脚踝细；裤腿到脚面有一道折边
	var legs := float(lk.get("legs", 1.0))
	if lk.has("socks"):
		sock_m.set_shader_parameter("ribbing", 1.0)
	var bottom_hem: ShaderMaterial = bottom.duplicate()
	bottom_hem.set_shader_parameter("hem", 1.0)
	bottom_hem.set_shader_parameter("hem_y", -s.shin + 0.025 * height / 1.6)
	var fl: float = s.foot
	var fw: float = s.leg_r * (0.78 if girl else 0.86)
	var fh: float = s.ankle * (0.95 if girl and adult else 1.12)
	var boot := jacket and girl
	var shoe_mesh := Kit.shoe(fl, fw, fh, false, boot)
	var sole_mesh := Kit.shoe(fl, fw, fh, true, boot)
	var shaft: ArrayMesh
	var belt: ArrayMesh
	var buckle: ArrayMesh
	if boot:
		buckle = Kit.shoe_buckle(fw)
		shoe_m.set_shader_parameter("sheen", 0.21)
		# 靴筒跟小腿动，鞋面跟脚动。两者在踝关节重叠，踮脚也不露缝。
		shaft = Kit.loft([
			[-0.34 * fh, fw * 0.74, fw * 0.82],
			[0.03 * fh, fw * 0.98, fw * 1.13, 0, 0, 0.80],
			[0.23 * fh, fw * 1.0, fw * 1.18, 0, 0, 1.0, 0.08],
			[0.34 * fh, fw * 0.98, fw * 1.14, 0, -0.003, 0.74],
			[0.78 * fh, fw * 1.05, fw * 1.20, 0, 0, 0.84],
			[1.05 * fh, fw * 1.13, fw * 1.26],
			[1.09 * fh, fw * 1.11, fw * 1.24],
			[1.06 * fh, fw * 0.82, fw * 0.92, 0, 0, 0.55],
		], 20, false, true, 5)
		belt = Kit.loft([
			[0.45 * fh, fw * 1.02, fw * 1.16],
			[0.48 * fh, fw * 1.09, fw * 1.24],
			[0.70 * fh, fw * 1.11, fw * 1.26],
			[0.73 * fh, fw * 1.04, fw * 1.17]
		], 20, false, false)
	for side in [["l", 1.0], ["r", -1.0]]:
		var n: String = side[0]
		var sg: float = side[1]
		var th := _joint("th_" + n, hips, Vector3(sg * hh * 0.52, 0, 0))
		var lr: float = s.leg_r
		if legs >= 0.5:
			# 长裙底下的大腿用裙子的布：走路迈到最大、站着胯一拧，大腿根顶出裙面时看着像裙子被膝盖顶起，不是一块深色裤子戳出来
			var thigh_m: Material = pants_on_hips if dress != null and float(lk.get("dress_len", 0.0)) >= 0.6 else bottom
			# 换成裙子布时膝盖那头收细一点，整个缩进小腿顶上的半球里：不然坐下、蹲下膝盖一弯，红的大腿头和深色膝盖抢同一块像素，膝盖上一闪一闪的红点
			var knee_r: float = lr * (0.76 if thigh_m != bottom else 0.84)
			_mesh(th, Wardrobe.folds(s.thigh, lr * 1.20, false, true, sg) if tailored and dress == null else Kit.limb(s.thigh, lr * 1.08, knee_r, 14, 1.0, 0.05, 0.25), thigh_m)
		else:
			_mesh(th, Kit.limb(s.thigh, lr * (0.9 if legs > 0.0 else 1.0), lr * 0.74, 14, 1.0, 0.07, 0.25), skin)
		if legs > 0.0 and legs < 0.5:
			# 短裤腿：口大一点，裤口压一道边
			var sh_m: ShaderMaterial = bottom.duplicate()
			sh_m.set_shader_parameter("hem", 1.0)
			sh_m.set_shader_parameter("hem_y", -s.thigh * legs * 1.6 + 0.014 * height)
			var leg_len: float = s.thigh * legs
			_mesh(th, Kit.loft([
				[-leg_len * 1.6, lr * 1.27, lr * 1.34, 0, 0, 0.87],
				[-leg_len * 1.43, lr * 1.29, lr * 1.36],
				[-leg_len * 1.38, lr * 1.27, lr * 1.33, 0, 0, 0.76],
				[-leg_len * 1.05, lr * 1.3, lr * 1.41, 0, 0, 1.0, 0.12],
				[-leg_len * 0.50, lr * 1.24, lr * 1.29, 0, 0, 1.0, 0.06],
				[0, lr * 1.06, lr * 1.17], [lr * 0.86, lr * 0.64, lr * 0.72]
			], 18, true, true, 6), sh_m)
		var kn := _joint("kn_" + n, th, Vector3(0, -s.thigh, 0))
		if boot:
			# 小腿肚在膝盖后面，膝盖与胫骨前侧的轮廓接成一条线。
			_mesh(kn, Kit.loft([
				[-s.shin, lr * 0.54, lr * 0.55],
				[-s.shin * 0.82, lr * 0.59, lr * 0.62],
				[-s.shin * 0.56, lr * 0.72, lr * 0.79, 0, -lr * 0.09],
				[-s.shin * 0.36, lr * 0.82, lr * 0.91, -sg * lr * 0.08, -lr * 0.17],
				[-s.shin * 0.21, lr * 0.85, lr * 0.95, -sg * lr * 0.06, -lr * 0.14],
				[-s.shin * 0.11, lr * 0.80, lr * 0.84],
				[0, lr * 0.86, lr * 0.89],
				[lr * 0.61, lr * 0.61, lr * 0.65],
				[lr * 0.84, lr * 0.17, lr * 0.18]
			], 18), bottom)
			var ankle := Vector3(0, -s.shin, 0)
			_mesh(kn, shaft, shoe_m, ankle)
			_mesh(kn, belt, sole_m, ankle)
			_mesh(kn, buckle, brass, ankle + Vector3(sg * fw * 0.96, 0.59 * fh, fw * 0.72), Vector3(0, -sg * 0.53, 0))
		elif legs >= 1.0:
			_mesh(kn, Wardrobe.folds(s.shin, lr * 1.13, true, true, sg) if tailored and dress == null else Kit.limb(s.shin, lr * 0.86, lr * 0.74, 14, 1.0, 0.04, 0.3), bottom_hem)
		elif lk.has("socks"):
			# 小腿露着（小腿肚、细脚踝），袜子到小腿肚，袜口一圈
			_mesh(kn, Kit.limb(s.shin, lr * 0.74, lr * 0.5, 12, 1.0, 0.16, 0.3), skin)
			_mesh(kn, Kit.loft([
				[-s.shin * 0.48, lr * 0.59, lr * 0.57],
				[-s.shin * 0.26, lr * 0.62, lr * 0.62],
				[-s.shin * 0.1, lr * 0.69, lr * 0.7],
				[-s.shin * 0.089, lr * 0.74, lr * 0.75],
				[0.0, lr * 0.79, lr * 0.8], [0.006, lr * 0.68, lr * 0.69, 0, 0, 0.71]
			], 16, false, false), sock_m, Vector3(0, -s.shin * 0.58, 0))
		else:
			_mesh(kn, Kit.limb(s.shin, lr * 0.74, lr * 0.5, 12, 1.0, 0.16, 0.3), skin)
		var an := _joint("an_" + n, kn, Vector3(0, -s.shin, 0))
		_mesh(an, shoe_mesh, shoe_m, Vector3(0, -s.ankle, 0))
		_mesh(an, sole_mesh, sole_m, Vector3(0, -s.ankle, 0))
	_build_props()


## 造型甲：读 glb，把一节节部件挂到和程序小人同名的关节上（hips/spine/neck/head/sh/el/hand/th/kn/an），动画就通用了。
## glb 的休息姿势是 A 字（胳膊往外张 35°）：胳膊那几节整体先转回竖直，关节的「0」就和程序小人一样是垂手站着。
func _build_glb() -> bool:
	var path := GLB_DIR + "%s_%s.glb" % [role, GLB_STAGE.get(stage, "child")]
	if not ResourceLoader.exists(path):
		return false
	var ps := load(path) as PackedScene
	if ps == null:
		return false
	var src := ps.instantiate()
	var parts := {}
	for n in ["pelvis", "torso", "head", "hair", "upper_arm_L", "lower_arm_L", "hand_L", "upper_arm_R", "lower_arm_R", "hand_R", "thigh_L", "shin_L", "shoe_L", "thigh_R", "shin_R", "shoe_R"]:
		var mi := src.find_child(n, true, false) as MeshInstance3D
		if mi == null:
			src.free()
			return false
		parts[n] = mi
	var mats := {}
	var s := _spec
	var root := _joint("root", self, Vector3.ZERO)
	var pel: MeshInstance3D = parts.pelvis
	var hips := _joint("hips", root, pel.position)
	_hip_y = hips.position.y
	_part(hips, pel, mats)
	var torso: MeshInstance3D = parts.torso
	var spine := _joint("spine", hips, torso.position)
	_part(spine, torso, mats)
	var hd: MeshInstance3D = parts.head
	var neck := _joint("neck", spine, hd.position)
	var head := _joint("head", neck, Vector3.ZERO)
	_part(head, hd, mats)
	_part(head, parts.hair, mats)
	var hbox := hd.mesh.get_aabb()
	s.hr = hbox.size.y * 0.5
	if face_mat != null:
		var hc := hbox.get_center()
		face_mat.set_shader_parameter("sphere", Vector4(hc.x, hc.y, hc.z, s.hr))
	for side in [["l", "L"], ["r", "R"]]:
		var n: String = side[0]
		var S: String = side[1]
		var up: MeshInstance3D = parts["upper_arm_" + S]
		var lo: MeshInstance3D = parts["lower_arm_" + S]
		var ha: MeshInstance3D = parts["hand_" + S]
		var ang := atan2(lo.position.x, -lo.position.y)
		var R := Basis(Vector3(0, 0, 1), -ang)
		var shj := _joint("sh_" + n, spine, up.position)
		_part(shj, up, mats, R)
		var el := _joint("el_" + n, shj, R * lo.position)
		_part(el, lo, mats, R)
		var hand := _joint("hand_" + n, el, R * ha.position)
		_part(hand, ha, mats, R).scale = Vector3.ONE * 0.85  # 圆手套垂下来显大，收一点
		s.upper = lo.position.length()
		s.fore = ha.position.length()
		s.hand = ha.mesh.get_aabb().size.y * 0.5
		s.sh_half = absf(up.position.x)
		var th: MeshInstance3D = parts["thigh_" + S]
		var sh: MeshInstance3D = parts["shin_" + S]
		var so: MeshInstance3D = parts["shoe_" + S]
		var thj := _joint("th_" + n, hips, th.position)
		_part(thj, th, mats)
		var kn := _joint("kn_" + n, thj, sh.position)
		_part(kn, sh, mats)
		var an := _joint("an_" + n, kn, so.position)
		_part(an, so, mats)
		s.thigh = -sh.position.y
		s.shin = -so.position.y
	src.free()
	_shadow = Kit.blob_shadow(s.sh_half * 4.4, s.sh_half * 2.8, 0.5)
	add_child(_shadow)
	_build_props()
	return true


## 一节部件：同一个网格新建一个 MeshInstance3D 挂到关节下（rot：A 字转回竖直），材质换成游戏里的（布、皮肤、头发、能眨眼的脸）
func _part(joint: Node3D, src: MeshInstance3D, mats: Dictionary, rot := Basis.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = src.mesh
	mi.basis = rot
	joint.add_child(mi)
	for i in src.mesh.get_surface_count():
		var m := src.get_active_material(i)
		if m == null:
			continue
		if not mats.has(m):
			mats[m] = _game_mat(m)
		mi.set_surface_override_material(i, mats[m])
	return mi


func _game_mat(m: Material) -> Material:
	var bm := m as BaseMaterial3D
	if bm == null:
		return m
	var nm := bm.resource_name.to_lower()
	var c := bm.albedo_color
	if bm.albedo_texture != null or nm == "face":
		face_mat = ShaderMaterial.new()
		face_mat.shader = FACE_TEX
		face_mat.set_shader_parameter("tex", bm.albedo_texture)
		var spots := _find_face(bm.albedo_texture)
		for k in spots:
			face_mat.set_shader_parameter(k, spots[k])
		return face_mat
	if nm.begins_with("fabric"):
		return _cloth(c.to_html(false), null, null, 0.9)
	if nm == "skin":
		return Kit.mat(c * Color(0.86, 0.84, 0.84), 0.6, 0.0, 0.2)
	if nm == "hair":
		var hm := Kit.mat(c, 0.6, 0.0, 0.0)
		hm.metallic_specular = 0.22
		return hm
	var other := bm.duplicate() as BaseMaterial3D
	other.normal_enabled = false
	return other


## 读脸的贴图找眼睛和嘴：深色的连成片，两边最大的两块是眼睛，正中间的是嘴（同一张贴图只找一次）
static func _find_face(tex: Texture2D) -> Dictionary:
	if tex == null:
		return {}
	var key := tex.resource_path if tex.resource_path != "" else str(tex.get_instance_id())
	if _face_spots.has(key):
		return _face_spots[key]
	var out := {}
	var img := tex.get_image()
	if img == null or img.is_empty():
		_face_spots[key] = out
		return out
	if img.is_compressed():
		img.decompress()
	var N := 256
	img = img.duplicate()
	img.resize(N, N, Image.INTERPOLATE_BILINEAR)
	var x0 := int(N * 0.3)
	var x1 := int(N * 0.7)
	var y0 := int(N * 0.15)
	var y1 := int(N * 0.75)
	var seen := {}
	var comps := []
	for y in range(y0, y1):
		for x in range(x0, x1):
			var k := y * N + x
			if seen.has(k) or img.get_pixel(x, y).get_luminance() > 0.3:
				continue
			# 连成片
			var stack := [k]
			seen[k] = true
			var bb := Rect2i(x, y, 1, 1)
			var area := 0
			while not stack.is_empty():
				var q: int = stack.pop_back()
				var qx := q % N
				var qy := q / N
				area += 1
				bb = bb.expand(Vector2i(qx, qy))
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = qx + d.x
					var ny: int = qy + d.y
					if nx < x0 or nx >= x1 or ny < y0 or ny >= y1:
						continue
					var nk := ny * N + nx
					if seen.has(nk) or img.get_pixel(nx, ny).get_luminance() > 0.3:
						continue
					seen[nk] = true
					stack.append(nk)
			comps.append({"area": area, "bb": Rect2(Vector2(bb.position) / N, Vector2(bb.size + Vector2i.ONE) / N)})
	var left: Dictionary = {}
	var right: Dictionary = {}
	var mid: Dictionary = {}
	for c in comps:
		var r: Rect2 = c.bb
		var cx := r.get_center().x
		if absf(cx - 0.5) < 0.03:
			if mid.is_empty() or c.area > mid.area:
				mid = c
		elif cx < 0.5:
			if left.is_empty() or c.area > left.area:
				left = c
		elif right.is_empty() or c.area > right.area:
			right = c
	if left.is_empty() or right.is_empty():
		_face_spots[key] = out
		return out
	for e in [["eye_l", left], ["eye_r", right]]:
		var r: Rect2 = e[1].bb
		out[e[0]] = Vector4(r.get_center().x, r.get_center().y, r.size.x * 0.5, r.size.y * 0.5)
	var eye_y := ((left.bb as Rect2).get_center().y + (right.bb as Rect2).get_center().y) * 0.5
	if not mid.is_empty():
		var mr: Rect2 = mid.bb
		out["mouth"] = Vector4(mr.get_center().x, mr.get_center().y, maxf(mr.size.x * 0.5, 0.006), maxf(mr.size.y * 0.5, 0.004))
		out["down"] = signf(mr.get_center().y - eye_y)
	# 皮肤色：两眼中间偏上一点的那个像素
	out["skin"] = img.get_pixel(N / 2, int(eye_y * N))
	_face_spots[key] = out
	return out


## 头发（日漫手办）：贴头皮一层光滑的发壳打底（不起棱），上面是一缕一缕上面鼓、底下平、尖梢的发束，
## 都从头顶发旋往下铺：刘海（盖到眉毛、不挡眼睛）、两边鬓角（框住脸颊）、后脑一圈盖到后颈、男孩头顶一根呆毛。
## 扎起来的（马尾、发髻）后面的发束往扎的地方收。发束全并进一张网格（少 draw call），各自带描边；
## 材质是 hair_anime：根深梢浅、发束缝里暗、顺着发丝断开的天使环。
func _build_hair(head: Node3D, c: Vector3, r: Vector3, kind: String, lk: Dictionary) -> void:
	const Hair := preload("res://scripts/world3d/hairdressing.gd")
	var hero := role in ["qing", "mei"]
	var hm := _hair_mat(_hair_col(lk), kind)
	if kind == "long":
		_loose_hair = hm
	# 只缓存青梅预设的十套网格。画风、眨眼、发带与马尾关节都是每个角色自己的。
	var preset: bool = hero and lk == LOOKS[role][stage]
	var key := role + "/" + stage
	var parts: Dictionary = Hair.cache.get(key, {}) if preset else {}
	if parts.is_empty():
		parts = _hair_meshes(r, kind, hero)
		if preset:
			Hair.cache[key] = parts
	_mesh(head, parts.shell, hm, c).name = "hair"
	_mesh(head, parts.locks, hm, c).name = "hair_locks"
	if face_mat != null and face_mat.shader == FACE:
		face_mat.set_shader_parameter("bang_lat", 0.15 + float(parts.crop))
		face_mat.set_shader_parameter("bang_shadow", 0.55)
		if hero:
			face_mat.set_shader_parameter("fringe", parts.shadow)
	# ---- 扎起来的：小辫、马尾 ----
	var tie := _cloth("#b44a47" if role == "mei" else "#B04B55")
	if role == "mei":
		var pin := _mesh(head, parts.pin, null, c)
		pin.name = "plum"
		var gold := _toon(Color("#f3c277"), false, true)
		var pearl := _toon(Color("#fff1e4" if kind != "pigtails" else "#f99c9d"))
		gold.next_pass = null
		pearl.next_pass = null
		pin.set_surface_override_material(0, gold)
		pin.set_surface_override_material(1, pearl)
	if kind == "pigtails":
		for sgn in [-1.0, 1.0]:
			var tail := Node3D.new()
			tail.position = c + Vector3(sgn * r.x * 0.94, r.y * 0.01, -r.z * 0.4)
			tail.rotation.z = sgn * 0.24
			tail.set_meta("base_z", sgn * 0.24)
			head.add_child(tail)
			var ts := SurfaceTool.new()
			ts.begin(Mesh.PRIMITIVE_TRIANGLES)
			for k in 5:
				var a := TAU * float(k) / 5.0
				var off := Vector3(cos(a) * r.x * 0.06, 0.0, sin(a) * r.x * 0.06)
				var L := r.y * (1.05 + 0.14 * float(k % 2))
				var pts := PackedVector3Array()
				var os := PackedVector3Array()
				for q in 8:
					var t := float(q) / 7.0
					# 先往外鼓（一小把），再往下、梢往外卷一点
					var fan := 0.6 + 1.2 * sin(PI * minf(t * 1.3, 1.0))
					pts.append(off * fan + Vector3(sgn * (r.x * (0.2 * sin(t * PI) + 0.27 * t * t * t)), -L * t, -r.z * 0.04 * t))
					os.append((off.normalized() + Vector3(sgn * 0.5, 0, 0)).normalized())
				Kit.lock_into(ts, pts, os, r.x * 0.215, r.x * 0.095, 7, 0.0, -1.0, 0.4)
			ts.index()
			ts.generate_normals()
			_mesh(tail, ts.commit(), hm)
			# 单网格发圈 + 柔和双翼发带蝴蝶结
			var bt := SurfaceTool.new()
			bt.begin(Mesh.PRIMITIVE_TRIANGLES)
			Kit.loft_into(bt, [
				[-r.x * 0.07, r.x * 0.13, r.x * 0.13, 0.0, 0.0, 0.92],
				[0.0, r.x * 0.165, r.x * 0.165, 0.0, 0.0, 1.0],
				[r.x * 0.07, r.x * 0.13, r.x * 0.13, 0.0, 0.0, 0.92],
			], 12, true, true, Transform3D(Basis(Vector3.FORWARD, sgn * 0.2), Vector3(sgn * r.x * 0.03, r.y * 0.01, 0.0)))
			for wing_s: float in [-1.0, 1.0]:
				var wxf := Transform3D(Basis(Vector3.UP, wing_s * 0.35) * Basis(Vector3.RIGHT, 0.18) * Basis(Vector3.FORWARD, sgn * 0.25 + wing_s * 0.9), Vector3(sgn * r.x * 0.15, r.y * 0.05, r.z * 0.04))
				Kit.loft_into(bt, [
					[0.0, r.x * 0.04, r.x * 0.025, 0.0, 0.0, 0.9],
					[r.x * 0.14, r.x * 0.095, r.x * 0.035, 0.0, 0.0, 1.0],
					[r.x * 0.24, r.x * 0.06, r.x * 0.022, 0.0, 0.0, 0.92],
				], 8, true, true, wxf)
				var r_pts := PackedVector3Array([
					Vector3(sgn * r.x * 0.14, r.y * 0.02, r.z * 0.04),
					Vector3(sgn * r.x * (0.19 + wing_s * 0.05), -r.y * 0.15, r.z * 0.05),
					Vector3(sgn * r.x * (0.23 + wing_s * 0.09), -r.y * 0.33, r.z * 0.02),
				])
				Kit.tube_into(bt, r_pts, r.x * 0.028, 6, r.x * 0.014, Color.WHITE, false)
			bt.generate_normals()
			_mesh(tail, bt.commit(), tie)
			if _tail == null:
				_tail = tail
			else:
				tail.set_meta("twin", true)
				_tail.set_meta("twin_node", tail)
	elif kind == "ponytail":
		var tail := Node3D.new()
		tail.position = c + Kit._sph(0.92, PI, r * 1.12)
		# 扎头的梅红布带，带尾随马尾一起晃。
		for sg in [-1.0, 1.0]:
			var bow := Kit.loft([[-r.y*0.38, r.x*0.08, r.z*0.028], [-r.y*0.24, r.x*0.102, r.z*0.035], [0.0, r.x*0.034, r.z*0.026]], 10)
			_mesh(tail, bow, tie, Vector3(0, r.y * 0.04, -r.z * 0.14), Vector3(-0.5, 0.2, sg * 2.05))
		head.add_child(tail)
		_mesh(tail, parts.tail, hm)
		var bt := SurfaceTool.new()
		bt.begin(Mesh.PRIMITIVE_TRIANGLES)
		Kit.loft_into(bt, [
			[-r.x * 0.07, r.x * 0.12, r.x * 0.1, 0.0, 0.0, 0.92],
			[0.0, r.x * 0.155, r.x * 0.13, 0.0, 0.0, 1.0],
			[r.x * 0.07, r.x * 0.12, r.x * 0.1, 0.0, 0.0, 0.92],
		], 12, true, true, Transform3D(Basis(Vector3.RIGHT, 1.2), Vector3(0, 0, -r.z * 0.02)))
		for wing_s in [-1.0, 1.0]:
			var r_pts := PackedVector3Array([
				Vector3(wing_s * r.x * 0.08, -r.y * 0.02, -r.z * 0.05),
				Vector3(wing_s * r.x * 0.16, -r.y * 0.24, -r.z * 0.13),
				Vector3(wing_s * r.x * 0.21, -r.y * 0.48, -r.z * 0.18),
			])
			Kit.tube_into(bt, r_pts, r.x * 0.028, 6, r.x * 0.014, Color.WHITE, false)
		bt.generate_normals()
		_mesh(tail, bt.commit(), tie)
		_tail = tail


func _hair_meshes(r: Vector3, kind: String, hero: bool) -> Dictionary:
	const Hair := preload("res://scripts/world3d/hairdressing.gd")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := r.x * 0.19   # 一缕的半宽
	var s := _spec
	# 身子在头心坐标里的大概位置（长发垂下来要从肩膀、后背外面过）：[左右半宽, 前后半深, 肩顶多高]
	var clr := Vector3.ZERO
	if not s.is_empty():
		var T: float = s.torso
		clr = Vector3(float(s.sh_half) * 0.86 + float(s.arm_r) * 1.25, float(s.sh_half) * float(s.depth) + 0.012, -(float(s.hr) * 0.92 + float(s.neck) + 0.1 * T) + float(s.arm_r) * 1.2)
	var tied := kind in ["ponytail", "bun", "bun_grey"]
	# 扎的地方（马尾 / 发髻）的纬度
	var tie_th := 0.92
	match kind:
		"bun":
			tie_th = 2.08   # 低低的髻，在后颈上面
		"bun_grey":
			tie_th = 1.7
	# ---- 发壳：前面只到刘海根（额头让刘海去盖），两边到耳朵上，后面盖到后颈 ----
	var front := 1.12
	var side := 1.62
	var back := 2.62
	match kind:
		"boy_old":
			front = 0.86
			side = 1.52
			back = 2.5
		"boy_short":
			front = 1.0
			side = 1.56
			back = 2.55
		"boy":
			back = 2.56
		"ponytail", "bun", "bun_grey":
			back = 2.5
		"bob":
			side = 1.7
			back = 2.6
		"long":
			side = 1.72
			back = 2.66
	if hero:
		side = 1.56
		back -= 0.37 if tied else 0.25
		front -= 0.09
	var line := func(phi: float) -> float:
		var a := absf(phi)
		return lerpf(front, side, smoothstep(0.5, 1.4, a)) + (back - side) * smoothstep(1.7, 2.9, a)
	var shell := Kit.hair_shell(r, line, 0.064 if hero else 0.095, 0.009, 13.0, 52, 18)
	var short := kind.begins_with("boy")
	var grown := kind in ["boy_short", "boy_old", "bun", "bun_grey"]
	var crop := 0.24 if grown else (0.10 if stage == "childhood" else 0.0)
	if kind == "boy_old":
		crop = 0.43
	if kind == "boy_side":
		crop = 0.045
	var shadow: Texture2D
	if hero:
		shadow = Hair.new().cut(st, r, kind, crop)
	else:
		_folk_fringe(st, r, short, grown, crop, w, kind)
	# ---- 鬓角：两边各两缕，挡在耳朵前面框住脸颊 ----
	var side_tip := 1.85
	var side_hang := 0.0
	match kind:
		"boy":
			side_tip = 1.76
		"boy_long":
			side_tip = 1.98
		"boy_side":
			side_tip = 1.82
		"boy_short", "boy_old":
			side_tip = 1.6
		"pigtails", "bob":
			side_tip = 2.12
		"ponytail":
			side_tip = 1.95   # 脸边垂两缕（贴着脸颊直直垂下来，不在下巴那儿拐弯）
			side_hang = r.y * 0.71
		"long":
			side_tip = 2.05
			side_hang = r.y * 1.65
		"bun", "bun_grey":
			side_tip = 1.98
	if not hero:
		for sg in [-1.0, 1.0]:
			_lock(st, r, 0.42, sg * 0.72, side_tip, sg * 1.12, w * 1.05, 1.06, 1.05, 0.035, side_hang, -r.x * 0.05 if side_hang > 0.0 else 0.0, 10, 0.0, clr)
			if kind != "boy_old" and kind != "boy_short":
				_lock(st, r, 0.5, sg * 0.98, side_tip - 0.2, sg * 1.38, w * 0.95, 1.07, 1.05, 0.03, side_hang * 0.65, 0.0, 10, 0.0, clr)
	# ---- 后脑：从发旋往下一圈，盖到后颈（扎起来的往扎的地方收） ----
	var back_tip := 2.6
	var back_hang := 0.0
	var flick := 0.0
	var n_k := 12
	match kind:
		"boy":
			back_tip = 2.5
			flick = r.x * 0.1   # 小男孩：后脑发梢往外翘
		"boy_long":
			back_tip = 2.66
			flick = r.x * 0.05
		"boy_side":
			back_tip = 2.58
		"boy_short", "boy_old":
			back_tip = 2.48
			n_k = 10
		"bob":
			back_tip = 2.62
			flick = -r.x * 0.07  # 往里扣
		"long":
			back_tip = 2.4
			back_hang = r.y * 2.6
			n_k = 13
			flick = -r.x * 0.12
		"pigtails":
			back_tip = 2.5
			n_k = 10
	if tied and not hero:
		# 上半圈：从头顶往扎的地方收；下半圈：从后颈往上收
		for i in n_k:
			var f := float(i) / float(n_k - 1)
			var ph := lerpf(1.3, TAU - 1.3, f)
			var ph_t := lerpf(ph, PI, 0.82)
			_lock(st, r, 0.16, ph, tie_th - 0.06, ph_t, w * 1.3, 1.06, 1.05, 0.035, 0.0, 0.0, 11)
		for i in 7:
			var f := float(i) / 6.0
			var ph := lerpf(2.1, TAU - 2.1, f)
			_lock(st, r, 2.46, ph, tie_th + 0.08, lerpf(ph, PI, 0.78), w * 1.05, 1.02, 1.04, 0.01, 0.0, 0.0, 9)
		# 两边往后梳到扎的地方（耳朵上面）
		for sg in [-1.0, 1.0]:
			_lock(st, r, 0.4, sg * 1.02, tie_th + 0.05, sg * 2.55, w * 1.2, 1.06, 1.05, 0.03, 0.0, 0.0, 11)
	elif not (hero and (kind == "long" or tied)):
		for i in n_k:
			var f := float(i) / float(n_k - 1)
			var edge := 1.34 if hero else 1.28
			var ph := lerpf(edge, TAU - edge, f)    # 从左耳后绕到右耳后
			var tt := back_tip - 0.05 * sin(float(i) * 1.7) - 0.1 * absf(f - 0.5)
			if kind.begins_with("boy"):
				# 男孩的短发：耳朵后面那几缕短，后颈那几缕长、收尖（不然从正面看像个蘑菇头）
				tt = lerpf(tt, minf(side_tip + 0.12, tt), pow(absf(f - 0.5) * 2.0, 1.6))
			if hero and short and i == 1:
				ph += 0.27
				tt -= 0.11
			var hang := back_hang * (1.0 - 0.3 * absf(f - 0.5) * 2.0)
			_lock(st, r, 0.14, ph, tt, ph + 0.06 * sin(float(i) * 2.1), w * (1.75 if back_hang > 0.0 else 1.3), 1.06, 1.05, 0.045, hang, flick, 12, 0.0, clr)
	# ---- 小男孩头顶翘起来的几根（俏皮） ----
	if kind == "boy":
		for i in 3:
			var ph := PI + (float(i) - 1.0) * 0.6
			_lock(st, r, 0.05, ph * 0.3, 1.0 + 0.12 * float(i % 2), ph, w * 1.15, 1.06, 1.16, 0.06, 0.0, r.x * 0.08, 9)
	# ---- 呆毛 ----
	if kind == "boy":
		var a0 := Kit._sph(0.32, 0.15, r * 1.05)
		var ah := PackedVector3Array([a0, a0 + Vector3(0.0, r.y * 0.16, -r.z * 0.02), a0 + Vector3(r.x * 0.06, r.y * 0.3, r.z * 0.1), a0 + Vector3(r.x * 0.1, r.y * 0.33, r.z * 0.26), a0 + Vector3(r.x * 0.12, r.y * 0.27, r.z * 0.36)])
		var ao := PackedVector3Array()
		for k in ah.size():
			ao.append(Vector3(1, 0, 0))
		Kit.lock_into(st, ah, ao, w * 0.5, w * 0.2, 6)
	# ---- 发髻（贴着头的，一起并进来） ----
	if kind == "bun" or kind == "bun_grey":
		var dirb := Kit._sph(tie_th, PI, r).normalized()
		var rb := r.x * (0.4 if kind == "bun" else 0.36)
		Kit.bun_into(st, Kit._sph(tie_th, PI, r * 1.06) + dirb * rb * 0.62, dirb, Vector3(rb, rb * 0.86, rb * 0.8))
	st.index()
	st.generate_normals()
	var parts := {"shell": shell, "locks": st.commit(), "crop": crop, "shadow": shadow}
	if role == "mei":
		parts.pin = Hair.plum(r, kind)
	if kind == "ponytail":
		parts.tail = Hair.ponytail(r)
	return parts


## 街坊沿用原来较轻的发片。
func _folk_fringe(st: SurfaceTool, r: Vector3, short: bool, grown: bool, crop: float, w: float, kind: String) -> void:
	var fringe := [
		[-1.15, 1.94, 0.24, -0.14], [-0.75, 1.69, 0.27, -0.16], [-0.48, 1.49, 0.20, -0.15],
		[-0.21, 1.72, 0.26, -0.17], [0.02, 1.86, 0.125, -0.18], [0.27, 1.59, 0.29, -0.13],
		[0.51, 1.36, 0.15, -0.10], [0.80, 1.67, 0.25, -0.08], [1.17, 1.85, 0.29, -0.16],
	] if short else [
		[-1.10, 2.05, 0.31, -0.06], [-0.81, 1.76, 0.23, -0.15], [-0.63, 1.44, 0.29, 0.11],
		[-0.25, 1.39, 0.16, 0.04], [-0.08, 1.67, 0.145, 0.16], [0.13, 1.50, 0.25, 0.15],
		[0.57, 1.42, 0.21, 0.09], [0.77, 1.77, 0.26, 0.14], [1.02, 2.12, 0.29, 0.14],
	]
	var part := -0.52 if short else 0.36
	if kind == "boy_side":
		part = -0.72
	for i in fringe.size():
		var b: Array = fringe[i]
		var end: float = b[0]
		var phi0 := lerpf(part, end, 0.39)
		var th1 := float(b[1]) - crop
		var bend: float = b[3]
		# 里层填住发根，外层舒展开再收尖，不能让发壳截断眉上那一小段。
		_lock(st, r, 0.32, phi0, th1 - 0.16, end - 0.095, r.x * 0.35, 1.03, 1.022, 0.042, 0.0, 0.0, 10)
		var path := PackedVector3Array()
		var outs := PackedVector3Array()
		for jx in 14:
			var t := float(jx) / 13.0
			var a := lerpf(phi0, end, t) + bend * sin(PI * t)
			var bulge := (0.113 if short else 0.084) + 0.035 * sin(3.3 * i)
			var rad := 1.04 + bulge * sin(PI * t) + 0.025 * t
			var p := Kit._sph(lerpf(0.15, th1, t), a, r * rad)
			path.append(p)
			outs.append(p.normalized())
		Kit.lock_into(st, path, outs, float(b[2]) * r.x, r.z * 0.071, 8, 0.0, -1.0, 0.52)
	# 短发有几个方向往外掠的碎发，轮廓不会连成一个半圆。
	if short and not grown:
		for sg in [-1.0, 1.0]:
			for k in 5:
				var ph: float = sg * (1.24 + 0.23 * k)
				var crown: float = 0.86 + 0.33 * float(k) + 0.1 * sg
				_lock(st, r, 0.09, ph * 0.6, crown, ph, w * 1.34, 1.05, 1.33 + 0.035 * sg - 0.022 * k, 0.02)
				_lock(st, r, 0.43, ph, 1.53 + 0.20 * k, ph + 0.21 * sg, w, 1.08, 1.24, 0.092)
	# 后脑和两侧翘起的碎发。过了发旋以后逐渐离开头皮，弯向后脑。
			for i in 6:
				var angle: float = 0.47 + i * 0.275 + 0.10 * sg
				var phi: float = sg * (1.47 + 0.16 * sin(2.9 * i))
				var path := PackedVector3Array()
				var outs := PackedVector3Array()
				for jx in 10:
					var t := jx / 9.0
					var theta := angle + 0.59 * t + 0.10 * sin(PI * t)
					var p := Kit._sph(theta, phi + sg * t * 0.35, r * (1.065 + 0.32 * t * t + 0.023 * sin(i * 4.0)))
					path.append(p)
					outs.append(p.normalized())
				Kit.lock_into(st, path, outs, w * (0.7 + 0.4 * sin(i * 3.7)), w * 0.4)


## 头发的材质：按发色配梢色、天使环的颜色（黑发偏冷蓝、栗色偏暖、白发银白带一点冷）
func _hair_mat(col: Color, kind := "") -> ShaderMaterial:
	var st: Dictionary = STYLES.get(style, STYLES.qingtou)
	var m := ShaderMaterial.new()
	m.shader = HAIR_SHADER
	_style_params(m, st)
	var lum := col.get_luminance()
	var grey := lum > 0.55 or kind.ends_with("_grey") or kind == "boy_old"
	var cool := col.b > col.r * 1.02
	var base := col
	m.set_shader_parameter("height_scale", 1.0 / float(_spec.hr))
	if grey:
		base = col * 0.87
		m.set_shader_parameter("tip_col", Color("#dddcdf"))
		m.set_shader_parameter("spec_col", Color("#faf9ff"))
		m.set_shader_parameter("shade_tint", Color("#bbbfd7"))
		m.set_shader_parameter("ring_amt", 0.58)
	elif cool:
		if role == "qing":
			base = Color("#202844")
		m.set_shader_parameter("tip_col", base.lerp(Color("#4b5790"), 0.56))
		m.set_shader_parameter("spec_col", base.lerp(Color("#87c3ff"), 0.88))
		m.set_shader_parameter("shade_tint", Color("#acb4db"))
		m.set_shader_parameter("ring_amt", 0.59)
	else:
		if role == "mei":
			base = Color("#642235")
		m.set_shader_parameter("tip_col", base.lerp(Color("#c73747"), 0.56))
		m.set_shader_parameter("spec_col", base.lerp(Color("#ff9cba"), 0.88))
		m.set_shader_parameter("shade_tint", Color("#dfadca"))
		m.set_shader_parameter("ring_amt", 0.55)
	m.set_shader_parameter("base", base)
	m.set_shader_parameter("rim", float(st.rim) * 0.7)
	_outline(m, base, st, 0.34)
	return m


## 一缕：从 (θ0, φ0) 贴着头皮走到 (θ1, φ1)。k0/k1 离头心几倍半径，bulge 中段鼓出来多少；
## hang 走到头以后再往下垂多长（米，长发）；flick 发梢往外（+）或往里（-）翘多少（米）。
## clr：[身子左右半宽, 前后半深, 肩顶高]（头心坐标），垂下来的长发从肩膀、后背外面过
func _lock(st: SurfaceTool, r: Vector3, th0: float, ph0: float, th1: float, ph1: float, w: float, k0 := 1.06, k1 := 1.04, bulge := 0.03, hang := 0.0, flick := 0.0, n := 8, tip := 0.0, clr := Vector3.ZERO) -> void:
	var path := PackedVector3Array()
	var outs := PackedVector3Array()
	for i in n:
		var t := float(i) / float(n - 1)
		var k := lerpf(k0, k1, t) + bulge * sin(PI * t)
		if th0 < 0.4:
			k -= 0.07 * maxf(0.0, 1.0 - t / 0.18)  # 根埋进发壳里（发旋那儿不露出一堆根和描边）
		var p := Kit._sph(lerpf(th0, th1, t), lerpf(ph0, ph1, t), r * k)
		path.append(p)
		outs.append(Vector3(p.x / (r.x * r.x), p.y / (r.y * r.y), p.z / (r.z * r.z)).normalized())
	var last := path[path.size() - 1]
	var o := outs[outs.size() - 1]
	var wide := 0.3
	if hang > 0.0:
		# 垂下来：一路往下，略往外散开；过肩膀、后背时从外面绕；梢往里收（flick < 0）
		var oh := Vector3(o.x, 0.0, o.z).normalized()
		var steps := 12
		for i in range(1, steps + 1):
			var t := float(i) / float(steps)
			var p := last + Vector3(0, -hang * t, 0) + oh * (r.x * 0.05 * sin(PI * 0.5 * t) + flick * t * t)
			if hang > r.y:
				p.x += r.x * 0.15 * sin(t * 1.85 * PI) * sin(ph1)
				p.z -= r.z * 0.09 * sin(t * 1.5 * PI)
			if clr != Vector3.ZERO:
				# 顺着肩膀慢慢披出去（一下子推出去会在肩上鼓一个台阶）
				var e := sqrt(pow(p.x / clr.x, 2.0) + pow(p.z / clr.y, 2.0))
				var bl := smoothstep(clr.z + 0.14, clr.z - 0.03, p.y)
				if e < 1.03 and e > 1e-4:
					var sc := lerpf(1.0, 1.03 / e, bl)
					p.x *= sc
					p.z *= sc
			path.append(p)
			outs.append(oh)
		wide = 0.62
	elif flick != 0.0:
		path[path.size() - 1] = last + o * flick
	Kit.lock_into(st, path, outs, w, w * 0.45, 8, tip, -1.0, wide)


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
	if lite:
		_pose_lite()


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
	if j.has("fingers_r") and waving:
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
	if j.has("fingers_r"):
		# 张开与握住共用手部的两组形变。共伞时另一只手仍可以打招呼。
		var prop: String = target.get("prop", "")
		for sg: int in [-1, 1]:
			var mesh: MeshInstance3D = j.fingers_l if sg > 0 else j.fingers_r
			var holding: bool = umbrella_side == sg or (sg == -1 and (target.get("umb_on", false) or prop == "rod"))
			var raised := emote == "joy" or (waving and sg == (1 if umbrella_side < 0 else -1))
			var grip := 1.0 if holding else 0.0
			if not holding and not raised:
				if loop == "kite" or (sg < 0 and loop in ["write", "chalk", "eat"]):
					grip = 0.73
				elif prop in ["book", "box", "bowl"]:
					grip = 0.32
			var spread := 1.0 if raised and not holding else 0.0
			# 手型定下后不再让渲染器每帧重算。
			for index in 2:
				var value := mesh.get_blend_shape_value(index)
				var goal := grip if index == 0 else spread
				if value != goal:
					mesh.set_blend_shape_value(index, goal if absf(goal - value) < 0.002 else lerpf(value, goal, k))
	if _shadow != null:
		_shadow.position.x = float(_pose.get("x", 0.0))
	if j.has("skirt"):
		# 裙摆跟着腿撑开：走路、站着时膝盖、小腿顶到哪，裙子就鼓到哪（腿别从裙子里戳出来）；坐、蹲、做事照旧
		if walking or (loop == "" and emote == "" and not asleep):
			_skirt_fit()
		else:
			var spread := absf(((j.th_l as Node3D).rotation.x - (j.th_r as Node3D).rotation.x))
			var lift := maxf(0.0, -minf((j.th_l as Node3D).rotation.x, (j.th_r as Node3D).rotation.x))
			(j.skirt as Node3D).scale = Vector3(1.0 + lift * 0.25, 1.0 - lift * 0.08, 1.0 + spread * 0.55 + lift * 0.5)
			(j.skirt as MeshInstance3D).set_blend_shape_value(0, 0.0)
			(j.skirt as MeshInstance3D).set_blend_shape_value(1, 0.0)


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
	if not from_glb:
		var glance := Vector2(0.55 * signf(face_to), 0.0) if face_to != 0 else Vector2(0.24 * tanh(sin(_t * 1.04) * 5.0), 0.06 * sin(_t * 1.65))
		if target.get("prop") in ["book", "bowl"]:
			glance = Vector2(0.0, -0.74)
		_look = _look.lerp(target.get("look", glance), 1.0 - exp(-delta * 7.0))
		if not _look.is_finite():
			_look = Vector2.ZERO
		face_mat.set_shader_parameter("look", _look)
	face_mat.set_shader_parameter("blink", b)
	var smile := float(target.get("smile", 0.55))
	if emote == "" and loop == "" and not asleep:
		var quiet := role == "qing" and stage in ["teen", "young"]
		smile = (0.035 if quiet else 0.363) + 0.154 * sin(1.33 * _t) + 0.23 * absf(look_partner)
	face_mat.set_shader_parameter("smile", smile)
	face_mat.set_shader_parameter("open", float(target.get("open", 0.0)))
	face_mat.set_shader_parameter("happy", float(target.get("happy", 0.0)))


func _swing_tail(delta: float) -> void:
	if _tail == null and _loose_hair == null:
		return
	# 二级弹性摆动：阻尼弹簧跟着步频起伏 + 微风轻拂（限幅保护确保任何帧率下有限平滑）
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
	var walk_lat := sin(phase * TAU) * 0.095 if walking else 0.0
	var lat := breeze * 0.8 + walk_lat
	if _loose_hair != null:
		# 散发在左右换脚时滞后小半步，行走时略向脑后扬起。
		var slip := sin(phase * TAU - 0.87) * 0.021 if walking else 0.0
		var sway := Vector2(breeze * 0.183 + slip, -0.017 * absf(_tail_a) - (0.014 if walking else 0.0))
		_loose_hair.set_shader_parameter("lock_sway", sway)
		if _loose_hair.next_pass is ShaderMaterial:
			(_loose_hair.next_pass as ShaderMaterial).set_shader_parameter("lock_sway", sway)
		return
	var rot := Vector3(0.12 + _tail_a * 0.34, lat * 0.42, 0.0)
	# 头低下、仰起来时发辫顺重力垂落（只抵前后俯仰，保留侧摆）
	var head_b := Basis.IDENTITY
	var cur: Node = _tail.get_parent()
	while cur != null and cur != j.root and cur != self:
		head_b = (cur as Node3D).transform.basis * head_b
		cur = cur.get_parent()
	head_b = head_b.orthonormalized()
	var pitch := clampf(head_b.get_euler().x, -1.2, 1.2)
	if _tail.has_meta("twin_node"):
		var s1 := -1.0
		var bz1 := float(_tail.get_meta("base_z", 0.0))
		var bounce := absf(_tail_a) * 0.1 + maxf(0.0, _tail_a) * 0.05
		_tail.rotation = Vector3(rot.x - pitch, rot.y * 0.6, bz1 + s1 * bounce + lat * 0.65)
		var tw: Node3D = _tail.get_meta("twin_node")
		var s2 := 1.0
		var bz2 := float(tw.get_meta("base_z", 0.0))
		tw.rotation = Vector3(rot.x - pitch, rot.y * 0.6, bz2 + s2 * bounce + lat * 0.65)
	else:
		_tail.rotation = Vector3(rot.x - pitch, rot.y, 0.29 + lat * 0.85 + 0.074 * sin(2.6 * _t))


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
	var girl := role == "mei" or bool(look.get("girl", false))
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


## 每个岁数、男女走路的样子（幅度都是弧度 / 身高、腿长的几分之几）
func _gait() -> Dictionary:
	var girl := role == "mei" or bool(look.get("girl", false))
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
	if look.get("dress") != null and float(look.get("dress_len", 0.0)) >= 0.6:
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


## 裙子跟着腿（走路、站着）：量两条腿（大腿、膝盖、小腿到裙摆那一截）在胯的坐标里在哪。
## 横着顶出去就把裙子横着撑一点（最多 1.15）；前后顶出去不再把整条裙子前后撑大（腰上也跟着鼓，像灯笼），
## 而是推裙子的两个 blend shape：只让前半边 / 后半边从胯往下荡出去，正好盖住膝盖、小腿顶到的地方
func _skirt_fit() -> void:
	var sk: MeshInstance3D = j.skirt
	var fit: Dictionary = sk.get_meta("fit")
	var s := _spec
	var top: float = fit.top
	var ln: float = fit.len
	var w0: Vector2 = fit.w0
	var w1: Vector2 = fit.w1
	var pl: float = fit.pl
	var push: float = fit.push
	var lr: float = s.leg_r
	# 大腿抬起来裙子往上缩一点（腿一抬布就被提起来）；下面量的时候把腿的高度按这个缩放折回裙子网格里
	var lift := maxf(0.0, -minf((j.th_l as Node3D).rotation.x, (j.th_r as Node3D).rotation.x))
	var sy := 1.0 - minf(lift, 1.0) * 0.06
	var hem_y := (top - ln) * sy
	var pts := []  # [这一点, 腿在这儿多粗]
	for n in ["l", "r"]:
		var th: Node3D = j["th_" + n]
		var kn: Node3D = j["kn_" + n]
		var hp: Vector3 = th.position
		var kp: Vector3 = hp + th.basis * kn.position
		var ap: Vector3 = kp + th.basis * kn.basis * Vector3(0, -s.shin, 0)
		for f in [0.4, 0.7, 1.0]:
			pts.append([hp.lerp(kp, f), lr * lerpf(1.08, 0.84, f)])
		for f in [0.25, 0.5, 0.75, 1.0]:
			pts.append([kp.lerp(ap, f), lr * lerpf(0.86, 0.74, f)])
		# 后跟：蹬地时脚跟抬起来往后翻，长裙后摆也得盖住
		var an: Node3D = j["an_" + n]
		pts.append([ap + th.basis * kn.basis * an.basis * Vector3(0, -s.ankle * 0.5, -s.foot * 0.28), lr * 0.7])
		# 小腿穿过裙摆那一圈的那一点（裙摆最容易漏）
		if ap.y < hem_y and kp.y > hem_y:
			pts.append([kp.lerp(ap, (kp.y - hem_y) / (kp.y - ap.y)), lr * 0.8])
	var sx := 1.0
	var need := [0.0, 0.0]  # 前、后那片要荡出去多少
	for pr in pts:
		var q: Vector3 = pr[0]
		var u := (top - q.y / sy) / ln
		if u < 0.0 or u > 1.002:
			continue
		u = minf(u, 1.0)
		var rq: float = float(pr[1]) * 1.12  # 裙子比腿再宽一点点（布有厚度，腿是斜着穿过这一圈的）
		var rr := Kit.skirt_ring(u, w0, w1) * (1.0 - 0.6 * pl * smoothstep(0.0, 0.6, u))  # 褶往里折的地方也得盖住
		# 横着：腿的外沿要在裙子里
		sx = maxf(sx, (absf(q.x) + rq) / (rr.x * 0.92))
		# 前后：腿这一圈朝前（朝后）的那半边，几个点各自量一下裙子在那个 x 上有多深，不够就让那半边裙子荡出去
		# （只量正对着的那一点不够：膝盖在侧前方时，裙子鼓出来的那块的斜边会先碰到它）
		var rx: float = rr.x * minf(sx, 1.15)
		var side := 0 if q.z > 0.0 else 1
		for a in [0.0, 0.6, 1.1]:
			var px := absf(q.x) + rq * sin(a)
			var xx := px / rx
			if xx > 0.9:
				continue  # 快到侧面了：那是横着撑的事
			var deep := rr.y * sqrt(1.0 - xx * xx)
			var over := absf(q.z) + rq * cos(a) - deep
			if over <= 0.0:
				continue
			var k := Kit.skirt_push(u, deep / Vector2(px, deep).length())
			if k < 0.1:
				continue  # 胯上头那一截裙子荡不动（也用不着）
			need[side] = maxf(need[side], over / (push * k))
	# 横着撑得太开像灯笼裙：最多 1.15
	sk.scale = Vector3(minf(sx, 1.15), sy, 1.0)
	sk.set_blend_shape_value(0, minf(need[0], 1.0))
	sk.set_blend_shape_value(1, minf(need[1], 1.0))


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


# ======================================================================
# 远处的街坊换低模（stage3d._folk_lod 按离主角多远、在不在镜头里切；两个主角不用）
# ======================================================================
## 低模不是另搭一个人：还是这些网格，形状、颜色、明暗、勾线都不变，只是
##   身子上二十来节（各挂在自己的关节上、各带一圈描边）并成一张蒙皮网格——皮肤一块、布一块，骨头就是那串关节，
##   底色烤进顶点（toon.gdshader / outline.gdshader 的 vcol：线色也按顶点里的底色配），下摆、袖口压暗的那一圈也烤进去，
##   顶点去重加索引（程序搭的部件都是一个三角形三个顶点，并起来以后同一个点只算一遍），再减掉一半的面（_reduce）；
##   发壳和发束并成一块、也减一半面；脸照旧（眨眼、笑都在脸的材质上，面数也不动）。
##   丢掉的只有布的细织纹、下摆那道缝线和一些圆润（远处不到一个像素）。
## 一个街坊从四十多个 draw call（阴影图里再二十多个）降到十个上下。全模的部件只是藏起来：走近了换回去不用重搭。
var lite := false
var _lite_of: Node3D = null      ## 并的是哪一次 build 的部件（重搭以后旧的作废）
var _lite_nodes: Array = []      ## 低模才显示的：蒙皮的身子、并好的头发
var _full_parts: Array = []      ## 全模才显示的部件（并进低模的那些）
var _bones: Array = []           ## 骨头序号 → 关节
var _skel: Skeleton3D = null


## 换成低模 / 换回全模（头一回换低模时现并，以后只是换着藏）
func set_lite(on: bool) -> void:
	if j.is_empty() or from_glb:
		return
	if on and _lite_of != j.get("root"):
		_bake_lite()
	if _lite_of == null:
		lite = false
		return
	lite = on
	for mi in _full_parts:
		(mi as Node3D).visible = not on
	for n in _lite_nodes:
		(n as Node3D).visible = on
	if on:
		_pose_lite()


## 关节在小人自己坐标里的整个变换（_local_of 只要位置）
func _fig_xf(n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != self:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


## 低模并好了没有（并好了换过去不花时间；没并的头一回换要现并）
func lite_ready() -> bool:
	return _lite_of != null and _lite_of == j.get("root")


## 骨头跟着关节走（关节还是 animate 在摆，骨头每帧抄一遍）
func _pose_lite() -> void:
	if _skel == null:
		return
	for i in _bones.size():
		_skel.set_bone_pose(i, (_bones[i] as Node3D).transform)


func _drop_lite(free_nodes := true) -> void:
	if free_nodes:
		for mi in _full_parts:
			if is_instance_valid(mi):
				(mi as Node3D).visible = true
		if _skel != null and is_instance_valid(_skel):
			_skel.queue_free()
		for n in _lite_nodes:
			if is_instance_valid(n):
				(n as Node).queue_free()
	lite = false
	_lite_of = null
	_lite_nodes.clear()
	_full_parts.clear()
	_bones.clear()
	_skel = null


func _bake_lite() -> void:
	_drop_lite()
	var root: Node3D = j.get("root")
	if root == null:
		return
	var joints := {}
	for k in j:
		if not j[k] is VisualInstance3D:  # 裙子（j.skirt）是网格，每帧撑开，不并
			joints[j[k]] = k
	# 骨头：从 root 往下一节一节（父亲总在前头）
	_skel = Skeleton3D.new()
	_skel.name = "lite_skel"
	add_child(_skel)
	var bone_of := {}
	var todo: Array = [[root, -1]]
	while not todo.is_empty():
		var it: Array = todo.pop_back()
		var n: Node3D = it[0]
		var b := _skel.get_bone_count()
		_skel.add_bone(str(joints[n]))
		if int(it[1]) >= 0:
			_skel.set_bone_parent(b, int(it[1]))
		bone_of[n] = b
		_bones.append(n)
		for c in n.get_children():
			if joints.has(c):
				todo.append([c, b])
	# 挂在关节上的部件：布、皮肤并进身子；头上的发壳、发束并成一块；脸、裙子（走起来每帧撑开）、辫子（挂在会甩的节点上）、手上的东西不动
	var skin_parts: Array = []
	var cloth_parts: Array = []
	var hair_parts: Array = []
	var head: Node3D = j.get("head")
	var skirt: Node = j.get("skirt")
	for n in bone_of:
		for c in (n as Node).get_children():
			var mi := c as MeshInstance3D
			if mi == null or mi == _shadow or mi == skirt or mi.mesh == null:
				continue
			var m := mi.material_override as ShaderMaterial
			if m == null:
				continue
			if m.shader == TOON:
				var sk = m.get_shader_parameter("skin_k")
				(skin_parts if sk != null and float(sk) > 0.5 else cloth_parts).append([mi, bone_of[n], m, _fig_xf(n) * mi.transform])
			elif m.shader == HAIR_SHADER and n == head:
				if hair_parts.is_empty() or (m == hair_parts[0].material_override and mi.transform.is_equal_approx(hair_parts[0].transform)):
					hair_parts.append(mi)
	if skin_parts.is_empty() and cloth_parts.is_empty():
		_skel.queue_free()
		_skel = null
		_bones.clear()
		return
	var body := ArrayMesh.new()
	for grp in [skin_parts, cloth_parts]:
		if grp.is_empty():
			continue
		body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _lite_body_arrays(grp))
		body.surface_set_material(body.get_surface_count() - 1, _lite_mat(grp[0][2]))
		for p in grp:
			_full_parts.append(p[0])
	var skin := Skin.new()
	for i in _bones.size():
		skin.add_bind(i, _fig_xf(_bones[i]).affine_inverse())  # 顶点摆在并的那一刻的姿势里（左右腿不叠在一块，减面才不会并错）
	var bm := MeshInstance3D.new()
	bm.name = "lite_body"
	bm.mesh = body
	bm.skin = skin
	bm.skeleton = NodePath("..")  # 挂在骨架底下（默认是空的，不指就不蒙皮）
	_skel.add_child(bm)
	# 蒙皮网格的包围盒按人站的那一圈给死（不用每帧按骨头重算）
	bm.custom_aabb = AABB(Vector3(-0.9, -0.1, -0.9), Vector3(1.8, height + 0.5, 1.8))
	_lite_nodes.append(bm)
	if hair_parts.size() > 1:
		var hmi := MeshInstance3D.new()
		hmi.name = "lite_hair"
		hmi.mesh = _merge_meshes(hair_parts)
		hmi.material_override = (hair_parts[0] as MeshInstance3D).material_override  # 同一份材质（带描边）
		hmi.transform = (hair_parts[0] as MeshInstance3D).transform
		head.add_child(hmi)
		_lite_nodes.append(hmi)
		_full_parts.append_array(hair_parts)
	for n in _lite_nodes:
		(n as VisualInstance3D).layers = 1 | 2
		(n as Node3D).visible = false
	_lite_of = root


## 低模的材质：同一套明暗（皮肤的、布的），底色和线色从顶点来；靠部件自己坐标的花样（织纹、条纹、前襟、侧条、下摆线）关掉
## （蒙皮以后的「物体坐标」是整个人的，不再是那一节自己的；街坊的衣服本来就没有条纹、前襟、侧条，那是主角的校服）
func _lite_mat(src: ShaderMaterial) -> ShaderMaterial:
	var m: ShaderMaterial = src.duplicate()
	for k in ["stripes", "panel", "side", "hem", "weave"]:
		m.set_shader_parameter(k, 0.0)
	m.set_shader_parameter("vcol", 1.0)
	var line := src.next_pass as ShaderMaterial
	if line != null:
		line = line.duplicate()
		line.set_shader_parameter("vcol", 1.0)
		line.set_shader_parameter("line_k", float((STYLES.get(style, STYLES.qingtou) as Dictionary).line_k))
		m.next_pass = line
	return m


## 一组部件并成一张蒙皮网格的数组：顶点、法线摆到并的那一刻人身上的位置（xf），每个顶点只认自己那节骨头；
## 底色放 UV、UV2.x，下摆压暗放 UV2.y，顶点色照旧是关节窝的压暗；最后去重加索引
func _lite_body_arrays(parts: Array) -> Array:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var bones := PackedInt32Array()
	var ws := PackedFloat32Array()
	for p in parts:
		var mi: MeshInstance3D = p[0]
		var b: int = p[1]
		var xf: Transform3D = p[3]
		var m: ShaderMaterial = p[2]
		var lin := Color(m.get_shader_parameter("base"))  # 和 base 一样原样交给 shader（兼容渲染器不另外转线性）
		var hem = m.get_shader_parameter("hem")
		var hem_y = m.get_shader_parameter("hem_y")
		for s in mi.mesh.get_surface_count():
			var a := _flat_arrays(mi.mesh.surface_get_arrays(s))
			var v: PackedVector3Array = a[0]
			var cnt := v.size()
			vs.append_array(xf * v)
			ns.append_array(Transform3D(xf.basis, Vector3.ZERO) * (a[1] as PackedVector3Array))
			cs.append_array(a[2])
			var u := PackedVector2Array()
			u.resize(cnt)
			u.fill(Vector2(lin.r, lin.g))
			uv.append_array(u)
			var u2 := PackedVector2Array()
			u2.resize(cnt)
			u2.fill(Vector2(lin.b, 1.0))
			if hem != null and float(hem) > 0.5 and hem_y != null:
				# 和 toon.gdshader 的 hem 一样：部件自己坐标里低于 hem_y 的压暗一档
				for i in cnt:
					if v[i].y < float(hem_y):
						u2[i] = Vector2(lin.b, 0.84)
			uv2.append_array(u2)
			var bi := PackedInt32Array()
			bi.resize(cnt * 4)
			bi.fill(b)
			bones.append_array(bi)
			var w := PackedFloat32Array()
			w.resize(cnt * 4)
			w.fill(0.25)  # 四个槽都是同一节骨头
			ws.append_array(w)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = ws
	# 去重加索引：同一个点（位置、法线、颜色、骨头都一样）只留一份
	var st := SurfaceTool.new()
	st.create_from_arrays(arr, Mesh.PRIMITIVE_TRIANGLES)
	st.index()
	return _reduce(st.commit_to_arrays())


## 一块网格摊成不带索引的三角形：[顶点, 法线, 顶点色]（没颜色的补白：shader 里没颜色就是白）
static func _flat_arrays(a: Array) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n = a[Mesh.ARRAY_NORMAL]
	var c = a[Mesh.ARRAY_COLOR]
	if n == null or (n as PackedVector3Array).size() != v.size():
		n = PackedVector3Array()
		n.resize(v.size())
		n.fill(Vector3.UP)
	if c == null or (c as PackedColorArray).size() != v.size():
		c = PackedColorArray()
		c.resize(v.size())
		c.fill(Color.WHITE)
	var ix = a[Mesh.ARRAY_INDEX]
	if ix == null or (ix as PackedInt32Array).is_empty():
		return [v, n, c]
	var v2 := PackedVector3Array()
	var n2 := PackedVector3Array()
	var c2 := PackedColorArray()
	v2.resize(ix.size())
	n2.resize(ix.size())
	c2.resize(ix.size())
	for i in ix.size():
		var k: int = ix[i]
		v2[i] = v[k]
		n2[i] = n[k]
		c2[i] = c[k]
	return [v2, n2, c2]


## 几块同材质、同摆法的网格并成一块（头发：发束在前、发壳接在后面，索引往后挪），再减面
static func _merge_meshes(mis: Array) -> ArrayMesh:
	var parts: Array = []
	for mi in mis:
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			parts.append(mesh.surface_get_arrays(s))
	parts.sort_custom(func(a, b): return a[Mesh.ARRAY_VERTEX].size() > b[Mesh.ARRAY_VERTEX].size())
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var uv := PackedVector2Array()
	var ids := PackedInt32Array()
	for a in parts:
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var cnt := v.size()
		var off := vs.size()
		vs.append_array(v)
		var n = a[Mesh.ARRAY_NORMAL]
		if n == null or (n as PackedVector3Array).size() != cnt:
			n = PackedVector3Array()
			n.resize(cnt)
			n.fill(Vector3.UP)
		ns.append_array(n)
		var c = a[Mesh.ARRAY_COLOR]
		if c == null or (c as PackedColorArray).size() != cnt:
			c = PackedColorArray()
			c.resize(cnt)
			c.fill(Color.WHITE)
		cs.append_array(c)
		var u = a[Mesh.ARRAY_TEX_UV]
		if u == null or (u as PackedVector2Array).size() != cnt:
			u = PackedVector2Array()
			u.resize(cnt)
		uv.append_array(u)
		var ix = a[Mesh.ARRAY_INDEX]
		if ix == null or (ix as PackedInt32Array).is_empty():
			ix = PackedInt32Array(range(cnt))
		if off == 0:
			ids.append_array(ix)
		else:
			var ix2: PackedInt32Array = (ix as PackedInt32Array).duplicate()
			for i in ix2.size():
				ix2[i] += off
			ids.append_array(ix2)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ids
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _reduce(arr))
	return mesh


## 减面：网格简化（ImporterMesh 的 LOD，按形状和法线挑着并点）取面数剩一半上下的那一级；
## 剩下的点、法线、颜色还是原来的，远处轮廓、明暗不变。这台机器的引擎没带简化就原样返回
const LITE_KEEP := 0.55   ## 面数最多留几成
static func _reduce(arr: Array) -> Array:
	var ix = arr[Mesh.ARRAY_INDEX]
	if ix == null or (ix as PackedInt32Array).size() < 300:
		return arr
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(25.0, 60.0, [])
	for l in im.get_surface_lod_count(0):
		var lod := im.get_surface_lod_indices(0, l)
		if lod.size() <= int((ix as PackedInt32Array).size() * LITE_KEEP) and lod.size() >= 3:
			var out := im.get_surface_arrays(0)
			out[Mesh.ARRAY_INDEX] = lod
			return out
	return arr
