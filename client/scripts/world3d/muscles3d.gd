extends RefCounted
## 脸上的肌肉：把「笑几分、眉头皱几分、看哪儿」翻成一块块肌肉各使多大劲，再写到模型的形态键上。
## 名字用 ARKit 那 52 个（browInnerUp、eyeBlinkLeft、cheekSquintLeft……），中间按 FACS 的动作单元（AU）想：
## 真人的脸没有「笑脸」这个零件，只有几块肌肉一起收。所以这里管三件事——
##   联动  颧大肌把嘴角往斜上拉（AU12），眼轮匝肌跟着把脸颊顶起来、下眼皮往上推（AU6）；眼皮跟着眼珠上下走
##   先后  眉眼先动、嘴慢半拍；笑是慢慢漾开、更慢地收，不是开关
##   不齐  左右脸劲儿不一样大，松着的时候也有一点点动静
## 怎么来的、看过哪些资料：docs/MOTION.md

const Pack := preload("res://scripts/world3d/person_pack.gd")
const SIDES := ["Left", "Right"]

## 每块肌肉起、落要多久（秒，走完六成多）。眉毛、眼皮快，嘴角慢，落比起慢
const PACE := {
	"brow": Vector2(0.07, 0.16), "lid": Vector2(0.045, 0.09), "cheek": Vector2(0.17, 0.34), "corner": Vector2(0.15, 0.32),
	"jaw": Vector2(0.035, 0.05), "lip": Vector2(0.06, 0.09), "chin": Vector2(0.14, 0.24),
}
## 一次眨眼（秒）：合上、停住、睁开。睁开那段越来越慢
const BLINK := Vector3(0.075, 0.025, 0.24)
const EYE_YAW := 0.46      ## 眼珠转到头，左右几弧度（眼球半径 14 毫米时；球大了虹膜走得远，按半径折回来）
const EYE_PITCH := 0.34
const EYE_R := 0.014
## 眼皮的账：各个键推到头，占掉眼裂（上下眼皮的缝）几成。每张脸不一样，tools/art/figures/lids.py 量好写在模型的 json 里（lid）；
## 这里是没写时的估计。shut 是眨眼键推到多少正好合上——再多两片眼皮就叠在一起
const LID := {"shut": 0.60, "down": 0.45, "squint": 0.43, "cheek": 0.13, "up": 0.15, "wide": 0.50}
## 嘴角笑到头走多少米（瞳距 63 毫米的头）：真人抿嘴笑最大 9.3 毫米，这里放宽两成多当大笑。底模的形态键一推到头是十六七毫米，不打折就是小丑
const GRIN := 0.0115
## 脸在屏幕上只有几十个像素高的时候看不出来的几个键，远了就不写
const SMALL := ["mouthDimpleLeft", "mouthDimpleRight", "mouthPressLeft", "mouthPressRight", "mouthStretchLeft", "mouthStretchRight", "mouthShrugUpper",
	"noseSneerLeft", "noseSneerRight", "eyeLookOutLeft", "eyeLookOutRight", "eyeLookInLeft", "eyeLookInRight", "eyeLookUpLeft", "eyeLookUpRight"]
## 一个键在一张网格上挪不到这么多（米），这张网格就不写它。远了头不到一百来像素高，一个像素两三毫米
const FAR_LEAST := 0.0018
const NEAR_LEAST := 0.0002
## 手机上街坊的脸再宽一点：挪不到一个像素多一丝的不写（多半是眯眼，下眼皮就动那么一像素）。一位街坊省一两千个点
const FOLK_LEAST := 0.0037
## 会把两片嘴唇分开的键（日漫脸）
const PARTS := ["jawOpen", "mouthTri", "mouthFunnel", "mouthPucker", "mouthGrin"]
const STEP_FAR := 0.028    ## 远处隔多久动一回脸（秒）
const HALF_IPD := 0.031    ## 半个瞳距（米）：看近处的东西两只眼往中间转，不会平行望远
const FAR := 1.6           ## 平视时看多远（米）；低头看手里的东西只有半米不到
const NEAR := 0.42
const SINK := 0.0030       ## 闭严时眼珠往后退多少（米）
const REST := 0.07         ## 松着的脸嘴角也带一点点力，不是耷拉着的
const SLIT := 0.52         ## 醒着的时候眼裂最少留几成

## 日漫脸（meta 里 anime 为真）：虹膜是贴着脸的一片，转过十二度就顶到眼角
const FLAT_YAW := 0.20
const FLAT_PITCH := 0.17
const FLAP := 1.0 / 12.0   ## 嘴形停多久换一次（秒）：日本动画的口型一拍二，十二分之一秒一张，不是连着滑的

var flat := false          ## 是不是日漫脸
var _flap_t := 0.0
var _said := Vector3.ZERO  ## 这一格嘴形：张多大、圆几分、尖几分
var shapes: Array = []     ## [网格, {形态键名: 序号}, {形态键名: 推满了在这张网格上最远挪几米}]
var lid: Dictionary = LID  ## 这张脸的眼皮账
var turn := 1.0           ## 眼珠转角打几折
var grin := 1.0            ## 嘴角的键打几折
var _shut := 0.0           ## 这一帧眼睛闭上几分
var seen: Array[ShaderMaterial] = []  ## 透过刘海的那一遍眼白、虹膜：闭眼、笑眯了就不许透（anime_over.gdshaderinc）
var _hid := -1.0           ## 上回告诉它闭了几分
var awake := 0.0           ## 醒着时上眼皮平白提多少：捏小了的眼睛靠它睁到这个岁数该有的大小
var out: Dictionary = {}   ## 形态键名 -> 这一帧多大
var eyes := Vector2.ZERO   ## 眼珠这一帧转多少（弧度）：x 往本人左手，y 往上
var toe := 0.0             ## 每只眼往中间收多少（弧度，辐辏）
var _jit := Vector2.ZERO   ## 微扫视：盯着一处时眼珠也一两秒小跳一下，一度左右（弧度）
var _jit_to := Vector2.ZERO
var _jit_t := 0.4
var _rng := RandomNumberGenerator.new()
var _au: Dictionary = {}   ## 肌肉现在使多大劲
var _sent: Dictionary = {} ## 上回真写到网格上的
var _gape := false         ## 嘴里那张网格的键这一帧动过
var narrow := 1.0          ## 往上看转几成：中年、老年的眼睛细，转足了只剩眼白
var calm := 0.0            ## 眉头平白松开几分：小满的眉毛生得压眼，什么都不做也像在生气
var bow := 0.0             ## 笑开时眉头多抬几分：青年小满的眉毛往里压，不抬就是坏笑
var perk := 0.0            ## 笑开时眉梢多抬几分：老了眉梢往下耷拉，不抬就是苦笑
var crook := 0.0           ## 笑起来嘴往哪边歪几分（正的往本人左边），对面那条眉毛跟着挑：每个人笑法不一样，十张笑脸不能是一个印子盖的
var crinkle := 1.0         ## 笑的时候眼睛爱不爱眯：大于一的稍微一乐就眯没了，小于一的睁着眼乐
var guffaw := 1.0          ## 大笑时嘴咧到几成
var loud := 1.0            ## 离得远，表情往大里演几倍（motion3d.gd 按头在屏幕上多高给）：街上头只有六七十像素，照近处的分寸笑，看着就是没笑
var hoist := 0.0           ## 张嘴笑时嘴角多提几分：小满的嘴宽，嘴角不提就是一个方口子
var fine := true           ## 离得近，细的也写；远了只留看得见的（一个键显卡要多算一遍整张脸）
var far_least := FAR_LEAST ## 离得远的时候，挪不到这么多（米）的键不写
var _was_fine := true
var _owed := 0.0            ## 攒着还没走的时间
var _lean := 0.0           ## 哪边脸劲儿大：正 = 左
var _t := 0.0
var _smirk := 0.0          ## 只挑一边：正的是左边嘴角、右边眉毛（交叉着才俏皮），负的反过来
var _puff := 0.0           ## 鼓腮
var _ache := 0.0           ## 愁眉：只提眉头、压着眉梢，嘴在笑也算（硬撑着笑就靠它）
var _wide := 0.0           ## 惊：整条眉毛一起抬
var _happy := 0.0          ## 笑得眯成一条缝：几分
var purse := false         ## 抿嘴、撇嘴用哪个键：小满的 mouthHe 是一条往下弯的线；阿蘅的 mouthHe 会露一个小黑口，她得用 mouthFrown
var gape := 1.0            ## 远看时笑实了把嘴张开一点：几成。老年小满半张着嘴露一排牙，像假牙，他不张
var brow_top := 1.05       ## 眉头最多提到几分。小满的眉毛斜得厉害，提到两倍才看得出愁；阿蘅过了一就钻进头发里
var stare := 1.0           ## 睁大眼睛的键推到几倍：小满的眼睛窄，推过头才露得出一圈眼白
var _press := 0.0          ## 抿：两片嘴唇往一块儿使劲，嘴变短。笑着抿是憋笑，撇着抿是忍哭（AU23、AU24，害羞的人八成拿它压笑）
var _shake := 0.0          ## 抖：忍着的时候嘴角和眉头管不住地抽，一秒五六下
var _wink := 0.0           ## 只闭一只眼：正的左眼，负的右眼
var _quiver := Vector3.ZERO ## 抖到这一格的样子：嘴往哪歪、嘴角、眉头
var _quiver_t := 0.0


## 从一堆网格里找带表情形态键的；一张都没有就返回 null（旧模型，脸还是画在贴图上的）
static func find(meshes: Array, seed_ := 0, meta := {}) -> RefCounted:
	var got: Array = []
	for mi: MeshInstance3D in meshes:
		if mi == null or not mi.mesh is ArrayMesh:
			continue
		var names := {}
		for i in mi.get_blend_shape_count():
			names[str((mi.mesh as ArrayMesh).get_blend_shape_name(i))] = i
		if names.has("jawOpen") or names.has("eyeBlinkLeft"):
			got.append([mi, names, mi.mesh.get_meta(Pack.REACH, {})])
	if got.is_empty():
		return null
	var m: RefCounted = load("res://scripts/world3d/muscles3d.gd").new()
	m.shapes = got
	m.flat = bool(meta.get("anime", false))
	m.lid = LID.merged(meta.get("lid", {}), true)
	m.turn = clampf(EYE_R / float(meta.get("eye_r", EYE_R)), 0.5, 1.2)
	m.grin = clampf(GRIN / float(m.lid.get("grin", GRIN)), 0.4, 1.0)
	if m.flat:
		m.turn = 1.0
	if m.lid.has("gap") and not m.flat:
		# 眼裂从二十岁到八十岁只小一成，老人不是一条缝
		var gap := float(m.lid.gap)
		var open: float = {"middle": 0.0088, "old": 0.0078}.get(str(meta.get("stage", "")), 0.0)
		m.awake = clampf((open - gap) / (gap * float(m.lid.wide)), 0.0, 0.7)
	m._rng.seed = 7919 + seed_
	m._lean = [0.10, -0.08, 0.06, -0.12][absi(seed_) % 4]
	return m


## 眨到第 at 秒，眼皮合上几分；眨完了返回 -1
static func blink_curve(at: float) -> float:
	if at < BLINK.x:
		var u := at / BLINK.x
		return u * u * (3.0 - 2.0 * u)
	at -= BLINK.x + BLINK.y
	if at < 0.0:
		return 1.0
	if at > BLINK.z:
		return -1.0
	return pow(1.0 - at / BLINK.z, 2.2)


## 想要的表情 -> 各动作单元使多大劲。p 是姿势里那几个数：smile（负的是撇嘴）、open、happy、brow_up、brow_knit、wide、squint、round
static func units(p: Dictionary) -> Dictionary:
	var smile := clampf(float(p.get("smile", 0.0)), -1.0, 1.0)
	var open := clampf(float(p.get("open", 0.0)), 0.0, 1.0)
	var happy := clampf(float(p.get("happy", 0.0)), 0.0, 1.0)
	var up := clampf(float(p.get("brow_up", 0.0)), 0.0, 1.0)
	var knit := clampf(float(p.get("brow_knit", 0.0)), 0.0, 1.0)
	var wide := clampf(float(p.get("wide", 0.0)), 0.0, 1.0)
	var squint := clampf(float(p.get("squint", 0.0)), 0.0, 1.0)
	var rnd := clampf(float(p.get("round", 0.0)), 0.0, 1.0)
	var joy := maxf(maxf(0.0, smile), happy)
	var sad := maxf(0.0, -smile)
	# 真笑：嘴角一过三分，脸颊就跟着起来
	var cheek := smoothstep(0.30, 1.0, joy) * 0.85
	return {
		"au1": clampf(up * 0.95 + sad * 0.45 + joy * 0.30, 0.0, 1.0),    # 眉头往上（额肌内侧）：高兴时眉头得先抬，只抬眉梢就成了坏笑
		"au2": clampf(up * (1.0 - 0.9 * sad) + joy * 0.12, 0.0, 1.0),  # 眉梢往上：难过时只抬眉头，不抬眉梢
		"au4": clampf(knit + sad * 0.30, 0.0, 1.0),                      # 皱眉
		"au5": wide,                                                     # 睁大
		"au6": clampf(maxf(cheek, happy), 0.0, 1.0),                     # 脸颊、下眼皮
		"au7": clampf(squint * 0.8 + knit * 0.22, 0.0, 1.0),             # 眯
		"au9": 0.16 * joy * open + 0.12 * knit * sad,                    # 鼻翼
		"au12": joy * (1.0 - 0.45 * rnd),                                # 嘴角往斜上
		"au14": 0.22 * joy * (1.0 - open),                               # 嘴角往里一窝
		"au15": sad,                                                     # 嘴角往下
		"au17": sad * 0.55 * (1.0 - open),                               # 下巴往上一兜
		"au10": smoothstep(0.25, 0.9, open) * joy * 0.36,                # 咧嘴：露上牙
		"au16": smoothstep(0.15, 0.9, open) * (0.20 + 0.35 * joy),       # 下唇往下
		"au18": rnd * 0.75,                                              # 撅
		"au22": rnd * open * 0.7,                                        # 圆口
		"au24": 0.35 * knit * (1.0 - joy) * (1.0 - open),                # 抿
		"au26": open,                                                    # 下巴
	}


const GROUP := {"au1": "brow", "au2": "brow", "au4": "brow", "au5": "lid", "au6": "cheek", "au7": "lid", "au9": "cheek", "au10": "lip", "au12": "corner",
	"au14": "corner", "au15": "corner", "au16": "lip", "au17": "chin", "au18": "lip", "au22": "lip", "au24": "lip", "au26": "jaw"}


## 走一帧。look：眼睛看哪（-1..1，x 往本人左手，y 往上）；blink：眼皮合上几分；puff：这会儿正吸气还是呼气（-1..1）
func step(delta: float, p: Dictionary, look: Vector2, blink: float, puff := 0.0) -> void:
	# 离得远，脸一秒动三十回就够：一张脸走一帧要翻二十来个键，两个主角的脸占了一帧脚本的一成
	if not fine:
		_owed += delta
		if _owed < STEP_FAR:
			return
		delta = _owed
		_owed = 0.0
	_t += delta
	if flat and loud > 1.01:
		p = p.duplicate()
		for k: String in ["smile", "open", "brow_up", "brow_knit", "squint", "wide", "ache"]:
			if p.has(k):
				p[k] = float(p[k]) * loud
	var want := units(p)
	for k: String in want:
		var now := float(_au.get(k, want[k]))
		var to := float(want[k])
		var pace: Vector2 = PACE[GROUP[k]]
		_au[k] = lerpf(now, to, 1.0 - exp(-delta / (pace.x if to > now else pace.y)))
	# 微扫视：跳过去只要二三十毫秒，跳完停住；看近处时两眼往中间收
	_jit_t -= delta
	if _jit_t <= 0.0:
		_jit_t = _rng.randf_range(0.5, 1.7)
		_jit_to = Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.008, 0.024) * Vector2(1.0, 0.6)
	_jit = _jit.lerp(_jit_to, 1.0 - exp(-delta / 0.012))
	toe = lerpf(toe, atan(HALF_IPD / lerpf(FAR, NEAR, smoothstep(0.25, 0.8, -look.y))), 1.0 - exp(-delta / 0.12))
	_smirk = lerpf(_smirk, clampf(float(p.get("smirk", 0.0)), -1.0, 1.0), 1.0 - exp(-delta / 0.12))
	_puff = lerpf(_puff, clampf(float(p.get("puff", 0.0)), 0.0, 1.0), 1.0 - exp(-delta / 0.10))
	_happy = lerpf(_happy, clampf(float(p.get("happy", 0.0)), 0.0, 1.0), 1.0 - exp(-delta / 0.16))
	_ache = lerpf(_ache, clampf(float(p.get("ache", 0.0)), 0.0, 1.0), 1.0 - exp(-delta / 0.14))
	_press = lerpf(_press, clampf(float(p.get("press", 0.0)), 0.0, 1.0), 1.0 - exp(-delta / 0.08))
	_shake = lerpf(_shake, clampf(float(p.get("shake", 0.0)), 0.0, 1.0), 1.0 - exp(-delta / 0.10))
	_wink = lerpf(_wink, clampf(float(p.get("wink", 0.0)), -1.0, 1.0), 1.0 - exp(-delta / 0.05))
	_quiver_t -= delta
	if _quiver_t <= 0.0:
		# 一格一格地跳，和嘴形一样是一拍二；来回换边，幅度时大时小
		_quiver_t = FLAP
		var to := -signf(_quiver.x) if _quiver.x != 0.0 else 1.0
		_quiver = Vector3(to * _rng.randf_range(0.35, 1.0), _rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0))
	_wide = lerpf(_wide, clampf(float(p.get("wide", 0.0)), 0.0, 1.0), 1.0 - exp(-delta / 0.05))
	if flat:
		_flap_t -= delta
		if _flap_t <= 0.0:
			_flap_t = FLAP
			var open := clampf(float(p.get("open", 0.0)), 0.0, 1.0)
			var rnd := clampf(float(p.get("round", 0.0)), 0.0, 1.0)
			_said = Vector3(open, rnd, open * (1.0 - rnd) * float(sin(_t * 7.0) > 0.0))
		_write_flat(look.clamp(-Vector2.ONE, Vector2.ONE), clampf(blink, 0.0, 1.0))
		_veil()
	else:
		_write(look.clamp(-Vector2.ONE, Vector2.ONE), clampf(blink, 0.0, 1.0), puff)
	# 显卡是一个不为零的键算一遍整张网格：小到看不出来的一律当零，没怎么变的不重写。
	# 同一个键在脸上挪一厘米，在眼白上只挪一丝，所以挪没挪得出来是一张网格一张网格地看
	var least := NEAR_LEAST if fine else far_least
	if fine != _was_fine:
		_was_fine = fine
		_sent.clear()
	for n: String in out:
		var v := float(out[n]) if absf(out[n]) > (0.012 if fine else 0.05) and (fine or not n in SMALL) else 0.0
		if absf(v - float(_sent.get(n, -1.0))) < 0.004 and (v > 0.0 or float(_sent.get(n, -1.0)) == 0.0):
			continue
		_sent[n] = v
		for q: Array in shapes:
			if is_instance_valid(q[0]) and q[1].has(n):
				(q[0] as MeshInstance3D).set_blend_shape_value(q[1][n], v if absf(v) * float(q[2].get(n, 1.0)) > least else 0.0)
				if flat and q[0].name == &"mouth":
					_gape = true
	if _gape:
		_gape = false
		_inside()


## 两只眼里闭得多的那只说了算：挤眼的时候另一只少透一会儿，看不出来
func _veil() -> void:
	var v := 0.0
	for s: String in ["Left", "Right"]:
		v = maxf(v, maxf(float(out.get("eyeBlink" + s, 0.0)), float(out.get("eyeHappy" + s, 0.0))))
	if absf(v - _hid) < 0.02:
		return
	_hid = v
	for m in seen:
		m.set_shader_parameter("shut", v)


## 台上隔着老远，嘴又闭着：口腔、牙那张网格整个不画（十几个形态键，光它就占一张脸的两成）。
## 只看会张嘴的那几个键：抿着嘴笑、撇嘴的时候两片嘴唇合着，里头一个像素也露不出来
func _inside() -> void:
	var open := fine
	for n: String in PARTS:
		open = open or float(_sent.get(n, 0.0)) > 0.0
	for q: Array in shapes:
		if is_instance_valid(q[0]) and q[0].name == &"mouth":
			(q[0] as MeshInstance3D).visible = open


## 网格换过了（figure3d.gd 的 sharpen）：每个键都重写一遍
func rewrite() -> void:
	_sent.clear()


## 闭眼时眼珠往眼窝里缩多少米：真人眨眼眼珠也往后退一两毫米；不退的话，眼睛大的孩子一闭眼，角膜会从眼皮里顶出来
func eye_back() -> float:
	if flat:
		return 0.0
	return SINK * smoothstep(0.35, 0.9, _shut)


## 一只眼珠转多少（关节的旋转）。side：本人左眼 1，右眼 -1
func eye_turn(side: float) -> Vector3:
	if flat:
		return Vector3(-eyes.y, eyes.x, 0.0)
	return Vector3(-eyes.y, eyes.x - toe * side * turn, 0.0)


func _write(look: Vector2, blink: float, puff: float) -> void:
	var a := _au
	eyes = (Vector2(look.x * EYE_YAW, look.y * EYE_PITCH) + _jit) * turn
	blink = minf(1.0, blink / 0.8)            # 闭眼唱歌、陶醉的时候要闭就闭严，留一道白缝像翻白眼
	_shut = blink
	var down := maxf(0.0, -look.y) * 0.62     # 上眼皮跟到六成：眼珠转下去了，还看得见眼神
	var rise := maxf(0.0, look.y)
	# 松着的脸也不是死的：眉头、嘴角各有一点慢慢的紧和松
	var hum := 0.022 * sin(_t * 0.83 + 1.7) + 0.016 * sin(_t * 1.91)
	# 眉头隔几秒紧一下又松开，像心里过了个念头
	var thought := 0.16 * smoothstep(0.55, 0.95, sin(_t * 0.47 + _lean * 40.0) * sin(_t * 0.31 + 0.6)) * (1.0 - float(a.au12))
	var rest := REST * (1.0 - float(a.au15)) * (1.0 - float(a.au4)) * (1.0 - float(a.au18))
	out.browInnerUp = clampf(float(a.au1) + 0.5 * thought + hum + 0.10 * rise, 0.0, 1.0)
	out.jawOpen = clampf(float(a.au26) * 0.46 + 0.010 + 0.008 * puff, 0.0, 1.0)
	out.mouthFunnel = float(a.au22)
	out.mouthPucker = float(a.au18) * (1.0 - 0.5 * float(a.au26))
	out.mouthShrugLower = float(a.au17)
	out.mouthShrugUpper = float(a.au17) * 0.6     # 下唇顶上来，上唇得让，不然两片嘴唇穿在一起
	out.mouthClose = 0.0
	out.cheekPuff = _puff
	for i in 2:
		var s: String = SIDES[i]
		var side := 1.0 if i == 0 else -1.0
		var g := 1.0 + _lean * side               # 这半边脸劲儿多大
		var corner := clampf(maxf(float(a.au12) * g, rest * (1.0 + 1.5 * _lean * side)) + 0.6 * hum * side, 0.0, 1.0)
		corner = clampf(corner + 0.55 * maxf(0.0, _smirk * side) - 0.25 * maxf(0.0, -_smirk * side), 0.0, 1.0)
		var cheek := clampf(float(a.au6) * g, 0.0, 1.0)
		out["browOuterUp" + s] = clampf(float(a.au2) * (1.0 + 1.6 * _lean * side) + 0.06 * rise + 0.55 * maxf(0.0, -_smirk * side), 0.0, 1.0)
		out["browOuterUp" + s] = lerpf(out["browOuterUp" + s], 0.95, _wide * (1.0 - _ache)) * (1.0 - _ache)
		out["browDown" + s] = (1.0 - maxf(_ache, 0.8 * _wide)) * clampf(float(a.au4) * g + thought * (0.5 + 2.0 * _lean * side), 0.0, 1.0)
		# 眼皮按「眼裂还剩几成」算，不是几个键各写各的：往下看上眼皮跟着垂，笑起来下眼皮被脸颊顶上来，
		# 先把这些占掉的扣了，剩下的才归眨眼——这样怎么加都不会穿，眨到底也正好合上
		var tight := clampf(float(a.au7) * 0.75 + cheek * 0.26, 0.0, 1.0) * (1.0 - blink)
		# 往上看，上眼皮得跟着眼珠提上去（提上睑肌），不然黑眼珠钻进眼皮里，只剩眼白
		var lift: float = (0.26 + lid.up) / lid.wide * rise
		var wide := clampf(awake + float(a.au5) * 0.9 * (1.0 - 0.5 * rise) + lift - 0.5 * tight, 0.0, 1.0) * (1.0 - blink)
		var left: float = 1.0 - lid.down * down - lid.squint * tight - lid.cheek * cheek - lid.up * rise + lid.wide * wide
		var least: float = SLIT * (1.0 + lid.wide * awake)
		if left < least:                          # 醒着的眼睛再眯也留一条缝，少顶一点下眼皮
			tight = maxf(0.0, tight - (least - left) / lid.squint)
			left = least
		var shut := maxf(maxf(blink, 0.045 - 0.035 * puff), 0.22 * smoothstep(0.55, 1.0, _happy))
		out["eyeBlink" + s] = lid.shut * left * shut
		out["eyeSquint" + s] = tight
		out["eyeWide" + s] = wide
		out["cheekSquint" + s] = clampf(cheek + 0.10 * blink, 0.0, 1.0)
		out["noseSneer" + s] = float(a.au9)
		out["mouthSmile" + s] = corner * grin * (1.0 - 0.10 * float(a.au26))
		out["mouthDimple" + s] = float(a.au14) * g
		out["mouthFrown" + s] = clampf(float(a.au15) * g, 0.0, 1.0) * 0.85
		out["mouthUpperUp" + s] = float(a.au10) * g
		out["mouthLowerDown" + s] = float(a.au16)
		out["mouthPress" + s] = float(a.au24)
		out["mouthStretch" + s] = 0.18 * corner * float(a.au26)
		# 眼周的软肉跟着眼珠走（有眼球骨头也照写：这几个键管的是眼皮和眼窝，不是眼珠）
		var outw := look.x * side
		out["eyeLookOut" + s] = maxf(0.0, outw)
		out["eyeLookIn" + s] = maxf(0.0, -outw)
		out["eyeLookUp" + s] = rise
		out["eyeLookDown" + s] = down


## 离得多远了：0 近景，1 头只有六十来个像素高
func far() -> float:
	return clampf((loud - 1.0) / 0.6, 0.0, 1.0)


## 日漫脸的写法。这种脸靠几样东西说话：眉毛的高低和斜、眼睛睁多大还是弯成一条弧、嘴是哪个符号。
## 每样都推到头，不像真人的脸那样样样只动一点；左右故意不齐，眉毛一高一低，嘴角只挑一边
func _write_flat(look: Vector2, blink: float) -> void:
	var a := _au
	eyes = Vector2(look.x * FLAT_YAW, look.y * FLAT_PITCH * (narrow if look.y > 0.0 else 1.0)) + _jit * 0.35
	_shut = blink
	var joy := float(a.au12)
	var sad := float(a.au15)
	var knit := float(a.au4)
	var hum := 0.03 * sin(_t * 0.83 + 1.7)
	# 笑眼：整条上睫毛压下来弯成弧。它和眨眼二选一，笑眯了就不用再眨
	var arc := smoothstep(0.45, 0.80, _happy * crinkle + 3.0 * maxf(0.0, crinkle - 1.0) * smoothstep(0.7, 1.0, joy) * smoothstep(0.35, 0.7, _said.x))
	# 难过、低头看：上眼皮垂一点，眼睛就柔下来
	var down := maxf(0.0, -look.y)
	var droop := 0.16 * sad + 0.42 * down
	var open: float = _said.x
	var laugh := smoothstep(0.25, 0.60, joy) * smoothstep(0.22, 0.5, open)      # 张嘴笑是倒三角的大嘴，不是「啊」加上翘的嘴角
	# 远看：一条往上弯的细线和一条平线差不出几个像素。笑实了就让他把嘴张开一点，成个小小的倒三角；抿着笑、坏笑、含着泪笑不张
	var dist := far()
	laugh = maxf(laugh, 0.75 * gape * dist * smoothstep(0.80, 0.95, joy) * (1.0 - smoothstep(0.1, 0.35, _press)) * (1.0 - smoothstep(0.15, 0.4, absf(_smirk))) * (1.0 - _ache) * (1.0 - absf(_wink)))
	var pout := maxf(_puff, smoothstep(0.55, 0.95, knit) * smoothstep(0.2, 0.5, sad) * 0.8)
	pout = maxf(pout, 0.85 * sad * (1.0 - smoothstep(0.05, 0.25, open)))       # 难过是抿成往下弯的一条短线；嘴角往下硬拉会露一排牙
	# 哭出声、喊出来：上唇往两边咧、嘴角往下，是个方口子（Darwin 写小孩哭的那张嘴），不是「啊」
	var wail := smoothstep(0.35, 0.75, open) * (1.0 - _said.y) * maxf(maxf(sad, _ache), smoothstep(0.5, 0.9, knit)) * (1.0 - joy)
	pout *= 1.0 - wail
	# 抿：不笑就抿成一条往下弯的短线；笑着抿，嘴角提着、中间绷平
	var tense := _press * (1.0 - laugh) * (1.0 - smoothstep(0.1, 0.4, open))
	pout = maxf(pout, tense * lerpf(0.85, 0.45, joy))
	var tilt := crook * smoothstep(0.15, 0.6, joy) * (1.0 - absf(_smirk)) * (1.0 - _ache) * (1.0 - absf(_wink))      # 坏笑、挤眼、硬撑着笑自己就是歪的，不再添
	var talk := (1.0 - laugh) * (1.0 - pout) * (1.0 - wail)
	out.browInnerUp = clampf(float(a.au1) * 1.15 * (1.0 - 0.55 * clampf(joy, 0.0, 1.0)) + (0.5 + 1.2 * calm) * sad + 0.10 * clampf(joy, 0.0, 1.0) - 0.4 * knit + 0.32 * down + calm * (1.0 - clampf(knit * 2.0, 0.0, 1.0)) * (1.0 - 0.8 * clampf(joy, 0.0, 1.0)) + hum, 0.0, 1.0 + 1.2 * calm)      # 低着头干活，刘海只露出眉头那一截，眉头不松开就像在瞪人；笑的时候不能松，松了就成了苦笑。眉梢也跟着提（下头 outer 那个 down），光提眉头是八字眉，看个书像在发愁
	# 笑开了（张嘴笑、笑眯眼）：整条眉毛一起飞起来，眉梢不低于眉头。眉头高过眉梢，配上闭着的眼就是在哭
	var beam := maxf(laugh, arc) * smoothstep(0.35, 0.75, joy)
	beam *= 1.0 - _ache
	var lift := 0.22 + 0.30 * float(a.au2)
	beam = maxf(beam, 0.75 * smoothstep(0.15, 0.55, joy) * (1.0 - absf(_smirk)) * (1.0 - clampf(knit * 2.0, 0.0, 1.0)) * (1.0 - _ache))      # 没张嘴的笑也得把眉头松开，不然是坏笑
	out.browInnerUp = lerpf(out.browInnerUp, lift + bow, beam)
	# 惊：眉头眉梢一样高，抬成一道拱。眉头高过眉梢就成了发愁，不是吓一跳
	# 高兴得睁大眼：眉梢得飞在眉头上头，还照吓一跳那样抬眉头，配上红脸就成了犯愁
	var gleam := smoothstep(0.35, 0.70, joy)
	out.browInnerUp = lerpf(out.browInnerUp, lerpf(0.62, 0.15, gleam) + calm, _wide * (1.0 - _ache))
	out.browInnerUp = lerpf(out.browInnerUp, brow_top, _ache)
	out.browInnerUp *= 1.0 + 0.25 * dist * _ache
	out.jawOpen = clampf(maxf(open * talk * (1.0 - 0.7 * float(_said.z > 0.0)), 0.80 * wail), 0.0, 1.0)      # 哭、喊用张嘴，不用咧嘴那个键：那个键嘴角朝上，喊出来像在乐
	out.mouthTri = clampf(_said.z * talk * 0.9, 0.0, 1.0)
	out.mouthFunnel = clampf(_said.y * open * 1.2 * talk, 0.0, 1.0)
	out.mouthPucker = clampf(_said.y * (1.0 - open) * talk, 0.0, 1.0)
	out.mouthGrin = clampf(maxf(laugh, (0.0 if purse else 0.30) * wail) * (0.55 + 0.45 * open) * lerpf(1.0, guffaw, laugh), 0.0, 1.0)
	out.mouthHe = 0.0 if purse else pout * (1.0 + 0.7 * dist)
	var tug := 0.42 * _shake * _quiver.x
	out.mouthLeft = clampf(0.45 * maxf(0.0, _smirk) * (1.0 - laugh) + maxf(0.0, tug) + 0.30 * maxf(0.0, tilt), 0.0, 1.0)
	out.mouthRight = clampf(0.45 * maxf(0.0, -_smirk) * (1.0 - laugh) + maxf(0.0, -tug) + 0.30 * maxf(0.0, -tilt), 0.0, 1.0)
	out.browInnerUp = maxf(0.0, out.browInnerUp + 0.16 * _shake * _quiver.z)
	out.mouthSmirkLeft = maxf(0.0, _smirk) * (1.0 - laugh) * (1.0 - pout)
	for i in 2:
		var s: String = SIDES[i]
		var side := 1.0 if i == 0 else -1.0
		var g := 1.0 + 1.5 * _lean * side
		var cross := maxf(0.0, -_smirk * side)                                   # 嘴挑左边，眉抬右边
		out["browOuterUp" + s] = clampf(float(a.au2) * (1.1 - 0.5 * float(a.au1)) * g * (1.0 - 0.45 * clampf(joy, 0.0, 1.0)) + (0.10 if brow_top > 1.5 and calm < 0.1 else 0.32) * down * (1.0 - clampf(knit * 2.5, 0.0, 1.0)) * (1.0 - _ache) * (1.0 - clampf(sad * 2.0, 0.0, 1.0)) + 0.75 * cross + 0.10 * maxf(0.0, look.y) + hum * side, 0.0, 1.0)
		out["browOuterUp" + s] = lerpf(out["browOuterUp" + s], clampf((lift + 0.16 + perk) * g + 0.4 * cross - 0.30 * tilt * side, 0.0, 1.0), beam)
		out["browOuterUp" + s] = lerpf(out["browOuterUp" + s], lerpf(0.95, 1.25, gleam), _wide * (1.0 - _ache)) * (1.0 - _ache)
		out["browDown" + s] = (1.0 - maxf(_ache, 0.8 * _wide)) * clampf(knit * (1.0 + 0.8 * _lean * side) + (0.25 * float(a.au7) + 0.22 * maxf(0.0, _smirk * side)) * (1.0 - joy) * (1.0 - 0.8 * down), 0.0, 1.0)      # 笑着压眉、只挑眉梢，都成了反派
		# 真笑下眼皮得跟着往上推（杜兴的笑），光动嘴角是客气
		var tight := clampf(float(a.au7) * 0.8 + 0.35 * float(a.au6) + 0.30 * smoothstep(0.55, 0.85, joy), 0.0, 1.0) * (1.0 - blink)
		var shut := maxf(0.0, _wink * side)                                      # 挤眼：这只闭成一弯弧，那边的嘴角跟着提
		var curl := maxf(arc, shut)
		tight = clampf(tight + 0.10 * _shake * _quiver.z, 0.0, 1.0)
		out["eyeHappy" + s] = curl
		out["eyeBlink" + s] = maxf(blink, droop * (1.0 - blink)) * (1.0 - curl)
		out["eyeSquint" + s] = tight * (1.0 - curl)
		out["eyeWide" + s] = clampf(float(a.au5) + 0.25 * float(a.au2) * (1.0 - joy), 0.0, 1.0) * (1.0 - blink) * (1.0 - curl) * lerpf(1.0, stare, _wide)
		out["browDown" + s] *= 1.0 + 0.5 * dist
		out["cheekSquint" + s] = float(a.au6) * 0.7 * (1.0 - curl) * (1.0 - blink)
		var corner := joy * g * (1.0 + 0.55 * tilt * side) * (1.0 - (0.45 - hoist) * laugh) + 0.35 * shut + 0.22 * _shake * _quiver.y * side * maxf(joy, 0.4)
		out["mouthSmile" + s] = clampf(corner * loud + 0.5 * maxf(0.0, -_smirk) * float(side < 0.0) + 0.05, 0.0, 1.0 + 0.8 * (loud - 1.0)) * (1.0 - pout * (1.0 - 0.8 * joy))
		out["mouthSmile" + s] = minf(out["mouthSmile" + s], lerpf(1.8, 0.35, smoothstep(0.0, 0.35, laugh)))      # 大嘴张开了嘴角就别再往上拽，拽过头嘴角裂开，露出一块红
		out["mouthFrown" + s] = maxf(clampf(sad * g, 0.0, 1.0) * (1.0 - pout), (0.9 if purse else 1.4) * wail)
		if purse:
			out["mouthFrown" + s] = maxf(out["mouthFrown" + s], clampf(pout * g, 0.0, 1.0)) * (1.0 + 0.6 * dist)
