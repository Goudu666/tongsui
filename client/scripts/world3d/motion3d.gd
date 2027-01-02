extends Node3D
## 人怎么动：站、走、坐、做事、表情。figure3d.gd 继承它，那边管把人装起来、上色。
##
## 一帧的次序（animate）：
##   1. _target_pose 按「在干什么」写出这一刻的姿势 p（关节角、手要落在哪一点、脸）；
##   2. _spring 让每个关节带着弹簧追过去：近躯干的快，手和头慢半拍，停下来时过头一点再回来（重叠动作、跟随）；
##   3. _solve_arms 身子定了以后再用两节 IK 把手送到那一点（握书、落子、插兜），所以身子怎么晃手都不脱开；
##   4. _helpers 半角骨、前臂的拧；_fingers 手型；_face 眼神、眨眼、表情。
## 专业词和取舍见 docs/MOTION.md。
##
## 坐标：p 里的点都在 root 坐标里（人转身之前）：+X 是人的左手边，+Y 上，+Z 前，单位米，没乘 stage3d.FIG_SCALE。
## 角度：sh.x、th.x 负数往前抬；el.x 负数弯肘；kn.x 正数弯膝；spine、chest、neck 的 x 正数往前低。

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
var _aside := 0.0          ## 站着时头偏开多少，眼睛要看回来多少（弧度，每帧重算）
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
var calm := false          ## 站着的时候不带笑，也不做小动作（送别、一个人的早上，portrait_stage.gd 的 still）
var chat := 0.0           ## 手里干着活、正和人说话：活停一停，脸抬起来（剧情镜头给，0 到 1；现在只有挖坑认它）
var posed := false         ## 半身人像里站着：蹲下看蚂蚁、转圈这种会掉出画外的不做
var emote := ""            ## joy / sad / five / shy / wave
var emote_t := 0.0
var emote_n := 0          ## 这是 actor 那边的第几出（stage3d.gd 喂）
var asleep := false
var umbrella_side := 0      ## +1 左手、-1 右手，0 没有举伞
var pass_phase := 0.0      ## 对踢：0 = 正好轮到我出脚
var umbrella := false:      ## 一人独行时的小伞
	set(value):
		if umbrella and not value and props.has("umbrella"):
			props.umbrella.visible = false
		umbrella = value
var look_partner := 0.0    ## 眼神/头部轻轻偏向对门（-1.0 ~ 1.0，默认 0）


## 手边的家具（stage3d 按点位给，单位世界米，见 contacts3d.gd）：
##   seat 坐面多高；own 坐面底下没有现成的凳子（自己带一张马扎）；table 桌面多高；edge 桌子近边离人多远；
##   rail 身后的栏杆多高、back 离人多远；board 棋盘、车轴在哪（从脚底下算的偏移）；crate 棋盘底下要自己摆只木箱；yaw 朝哪（弧度）
var place: Dictionary = {}
var heading := INF         ## 走着时身子朝哪（弧度）；INF = 顺着左右走。走去座位那几步要用
var mate := Vector3.INF    ## 对门这会儿在哪（世界坐标），击掌、说话时用；INF = 不在跟前
var partner: Node3D = null ## 对门那个小人；两个人要碰到对方身上时找他的胸口、胳膊在哪
var live := ""             ## 做的这件事单有一出演法（daily3d.gd），stage3d 按行动 id 给；"" 就照 loop 演
var way := ""              ## 手上这件爱好是哪种做法（content/pursuits 的 id），stage3d 给；游泳照它挑游哪一样
var skill := 0.5            ## 手上这件事有几分功夫（0 生手，1 熟手），stage3d 按本事喂；pursuit3d.gd 照它挑快慢和花样
var duet := ""             ## 两个人站着没事时正在演的那一出（duo3d.gd），stage3d 定
var regard := {}           ## 这会儿脸上走着的那一段（regard3d.gd 每帧给）：{mix, w, dir, body, eyes, turn}
var duet_t := 0.0          ## 演到第几秒，两边同一个数
var duet_n := 0            ## 第几回了：谁先动手、猜拳谁赢，按它定
var tidy := false          ## 拍照（stage3d.pose）：腾不出手的那只包不搁在脚边，收到画面外头去
var air := {}              ## 这会儿的光景：季节、天气、夜里、在不在屋里、饿不饿累不累。待机小动作照它挑
var resting := false      ## 没事做，自己过去坐着、倚着歇会儿（stage3d 的 _rests）：背的包搁在脚边
var duo_t := -1.0             ## 两个人挨着、手上都有活，已经多久了；两边同一个钟，对得上眼（stage3d 喂）。负数 = 没在一块儿

var speed := -1.0          ## 这会儿走多快（小人自己的坐标，米每秒，stage3d 喂）。负数 = 不知道，照各岁数定死的步长走
var mood := 0.0           ## 这会儿心情：-1 难受到底，0 平常，1 乐开花（stage3d 喂）
var tired := 0.0          ## 累了几分（0 到 1）
var felt := 0.0           ## 心情慢慢变过来的那个数：姿势、步子、脸都照它
var push := 0.0            ## 往前加速（正）还是在刹（负），米每秒方：起步身子先探出去，刹车往后坐
var _runs := false         ## 这会儿是走还是跑（_gear 定）
var _off := 9.0            ## 迈开步多久了：起步先把胯挪到吃重的那条腿上，脚才离地
var _off_left := false     ## 起步那一下左脚踩着没有
var _settle := 9.0         ## 站住多久了：最后那半步怎么收
var _lead := 1.0           ## 站住时哪只脚落在后头，先收它：1 左 -1 右

var _state := ""           ## 走 / 哪套动作 / 哪种情绪：换了就重新起一次过渡
var _relax := false        ## 刚演完一出，往平常站姿收：手松松地落回来，别一下跳回去
var _drop := false         ## 刚站住：迈到一半的腿、甩着的胳膊慢慢收，别一帧里就站成平常的样子
var _was_arm: Dictionary = {}   ## 上一帧胳膊各节转到哪
var _since := 9.0          ## 换到现在这个状态多久了
var _hold := 0.0           ## 街坊隔几帧才摆一次姿势，攒着的时间
var _fix := Vector2.ZERO   ## 眼睛盯着哪
var _fix_t := 0.0
var _blink_at := -1.0      ## 这一次眨眼眨到第几秒；-1 没在眨
var _seed := 0.0
var _set_bones := false

const Gear := preload("res://scripts/world3d/gear3d.gd")
const Rank := preload("res://scripts/world3d/rank3d.gd")
const Ware := preload("res://scripts/world3d/ware3d.gd")
const Works := preload("res://scripts/world3d/works3d.gd")
const Toys := preload("res://scripts/world3d/toys3d.gd")
const Brushes := preload("res://scripts/world3d/brushes3d.gd")
const Hair := preload("res://scripts/world3d/hair3d.gd")
const Hem := preload("res://scripts/world3d/hem3d.gd")
const Rig := preload("res://scripts/world3d/rig3d.gd")
var _twist: Dictionary = {}   ## 新底模：每根骨头掰直时转了多少（rig3d.gd）；旧模型是空的
var _eye_at := {}              ## 两只眼珠睁着时在哪
var _upright: Variant = null  ## 上身没探出去之前，腰的朝向
var _fit: Dictionary = {}     ## 新底模：胸口、头上那些点怎么折算
const Walks := preload("res://scripts/world3d/walks3d.gd")
const Muscles := preload("res://scripts/world3d/muscles3d.gd")
const Daily := preload("res://scripts/world3d/daily3d.gd")
const Carry := preload("res://scripts/world3d/carry3d.gd")
const Acting := preload("res://scripts/world3d/acting3d.gd")
const Life := preload("res://scripts/world3d/life3d.gd")
const Street := preload("res://scripts/world3d/street_acts3d.gd")
const Now := preload("res://scripts/world3d/now_acts3d.gd")
const Aware := preload("res://scripts/world3d/aware3d.gd")
const ActingChild := preload("res://scripts/world3d/acting_child3d.gd")
const ActingTeen := preload("res://scripts/world3d/acting_teen3d.gd")
const ActingMiddle := preload("res://scripts/world3d/acting_middle3d.gd")
const ActingOld := preload("res://scripts/world3d/acting_old3d.gd")
var _acting: RefCounted = null   ## 主角青年时一套一套的表演（acting3d.gd）
var _daily: RefCounted = null
var vs: Node3D = null            ## 隔着球台跟谁打（stage3d 喂，站到位了才给）；空着就是一个人对着墙打
var vs_t := 0.0                  ## 两个人照同一个钟
var _life: RefCounted = null     ## 真人的底子（life3d.gd），垫在姿势底下
var _life_t := 0.0
var _mirror := INF               ## 底子照哪边镜像，-1 到 1：转过身去的工夫慢慢翻，一下翻过去胯会先跳一下
var _crisp := false              ## 这会儿演的是定好了时间的关键姿势，弹簧跟紧，别把节奏抹平
var _turn_u := -1.0              ## 原地转身转到几成；-1 没在转
var _turn_yaw := 0.0
var hem: RefCounted = null       ## 大衣下摆和裤脚（hem3d.gd）；没有布料模拟的旧衣服没有
var goggles: Node3D = null       ## 泳镜（goggles3d.gd）：只有换了泳衣才有
var bag: RefCounted = null       ## 随身带的东西（carry3d.gd）；没有的人是 null
var hair: RefCounted = null      ## 发片头发怎么垂（hair3d.gd）；旧模型没有
var skin_mat: ShaderMaterial = null   ## 日漫脸的皮肤：脸红、头朝哪每帧喂给它
var eye_mat: ShaderMaterial = null    ## 虹膜，含着泪时喂给它
var _flush := 0.0
var _wet := 0.0                ## 眼眶湿了几分
var _pale := 0.0
var _drip := Vector2.ZERO      ## 两只眼那滴泪淌到哪了
var _near_t := 0.0
var muscles: RefCounted = null   ## 带表情形态键的模型才有；没有的脸还是画在贴图上的

const EXPR := ["smile", "open", "happy", "brow_up", "brow_knit", "wide", "squint", "round", "flush", "tear"]

## 手型：[食指根, 食指尖, 张开, 三指根, 三指尖, 拇指收拢, 拇指弯, 中指跟着食指伸几分]，弧度，末一个可以不写。食指和另外三指永远不是一个弯度。
const GRIPS := {
	"relax": [0.20, 0.32, 0.03, 0.42, 0.58, 0.30, 0.22],
	"open": [-0.10, 0.02, 0.16, -0.06, 0.06, -0.20, -0.05],
	"fist": [1.35, 1.55, 0.0, 1.45, 1.60, 0.85, 0.80],
	"hold": [1.05, 1.30, 0.0, 1.25, 1.45, 0.75, 0.55],
	"point": [0.04, 0.06, 0.0, 1.35, 1.50, 0.80, 0.60],
	"pinch": [0.72, 0.62, 0.04, 1.00, 0.85, 0.62, 0.42],
	"cup": [0.40, 0.42, 0.05, 0.46, 0.50, -0.10, 0.25],
	"flat": [0.06, 0.10, 0.05, 0.10, 0.14, 0.10, 0.10],
	"drape": [0.30, 0.42, 0.04, 0.42, 0.52, 0.22, 0.20],
	"tap": [0.42, 0.62, 0.05, 0.50, 0.70, 0.25, 0.25],
	"soft": [0.10, 0.22, 0.05, 0.38, 0.50, 0.18, 0.18],
	"pinky": [1.35, 1.55, 0.0, 1.40, 1.55, 0.85, 0.80],
	"two": [0.02, 0.05, 0.03, 1.20, 1.40, 0.80, 0.70, 1.0],
	"vee": [-0.04, 0.02, 0.26, 1.32, 1.52, 0.85, 0.80, 1.0],
}
## 五根手指的手另有几套：捏东西时拇指肚要真贴上食指肚
const GRIPS_FIVE := {
	"pinch": [0.69, 0.58, 0.20, 1.00, 0.85, 0.31, 0.40],
}


func _girl() -> bool:
	return role == "mei" or bool(look.get("girl", false))


func _build_solo_umbrella() -> void:
	pass


func refine(_px: float) -> void:
	pass


func _build_prop(_kind: String) -> void:
	pass


# ======================================================================
# 一帧
# ======================================================================

func _process(delta: float) -> void:
	if role == "folk":
		# 街坊隔几帧摆一次：站着一秒十五次，走着三十次。远处看不出来，手机上省一大半
		_hold += delta
		if _hold < (0.031 if walking else 0.062):
			return
		delta = _hold
		_hold = 0.0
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


## 同一个动作又来一遍：当成刚换的动作，弹簧先松后紧，不会一下跳回头一张
func restage() -> void:
	_state = ""


func animate(delta: float) -> void:
	if j.is_empty():
		return
	_t += delta
	loop_t += delta
	if emote != "":
		emote_t += delta
	felt = lerpf(felt, clampf(mood, -1.0, 1.0), 1.0 - exp(-delta / 0.8))
	_gear()
	if _pivot_t < 0.0:      # 原地转身有自己的先后（头、胸、胯、脚），这会儿底子停住，等转完再接着走
		_life_t += delta
	if _pivot_t < 0.0 or not is_finite(_mirror):
		_mirror = move_toward(_mirror, float(_face_dir()), delta * 2.5) if is_finite(_mirror) else float(_face_dir())
	var state := "zzz" if asleep else (("run" if _runs else "walk") if walking else ("do:" + loop + live if loop != "" else ("em:" + emote if emote != "" or duet == "" else "duo:" + duet)))
	_settle += delta
	_off += delta
	if state != _state:
		if _state in ["walk", "run"] and not walking and not asleep:
			_settle = 0.0
			_lead = 1.0 if fmod(phase, 1.0) > 0.5 else -1.0
		_relax = _state.length() > 3 and _state.begins_with("em:") and (state == "em:" or not state.begins_with("em:"))
		if walking and not _state in ["", "walk", "run", "zzz"]:
			_relax = true
		if _relax:
			_debt_t = 0.0
		_drop = state == "em:" and _state in ["walk", "run"]
		if state == "walk" or not walking:
			_gait_now = {}
			if state == "walk" and Walks.BASE.has(role + "_" + stage):
				_carry = Walks.carry(role + "_" + stage, _trip, felt, air)
				if bag != null and bag.clashes(_carry):
					_carry = "pockets"
				_trip += 1
		_state = state
		_since = 0.0
	_since += delta
	_crisp = false
	# 先把上一帧探出去的那一下收回来再量胸口在哪：书、本子是捧在胸前的，不收的话身子越探东西越远，东西越远身子越探
	if _upright != null:
		(j.spine as Node3D).basis = _upright
		_upright = null
	var p := _target_pose()
	if bag != null:
		bag.pose(p, dir)
	_feeling(p)
	_regard(p)
	if umbrella_side != 0 and not asleep:
		_pose_umbrella(p)
	elif _use_umbrella():
		if not props.has("umbrella"):
			_build_solo_umbrella()
		_free_arm(p, -1.0)
		p.sh_r = Vector3(-0.50 + sin(_t * 1.4) * 0.018 + (sin(phase * TAU) * 0.03 if walking else 0.0), 0.25, -0.10)
		p.el_r = Vector3(-1.72, 0.0, 0.0)
		p.hand_r = Vector3(0.10, 0.0, 0.0)
		p.grip_r = "hold"
		p.umb_on = true
	_hold_k = move_toward(_hold_k, 1.0 if hand != "" and umbrella_side == 0 and not umbrella and not asleep and emote == "" else 0.0, delta * 3.2)
	if _hold_k > 0.0 and mate.is_finite() and partner != null:
		_pose_hand(p, smoothstep(0.0, 1.0, _hold_k))
	if absf(look_partner) > 0.02 and not roams and duet == "" and not asleep and not walking and loop == "" and emote == "":
		# 空闲站立时，眼睛先看过去，头跟过去一半，肩膀再带一点
		var own := float(regard.get("w", 0.0))      # 脸上正演着一段，眼睛归那一段
		var lp := clampf(look_partner, -1.0, 1.0) * (1.0 - own)
		_add(p, "neck", Vector3(0.0, lp * 0.30, -lp * 0.05))
		_add(p, "chest", Vector3(0.0, lp * 0.07, 0.0))
		p.look = Vector2(lp * 0.72, 0.04).lerp(p.get("look", Vector2.ZERO), own)
	_momentum(p)
	# 转身：头先转过去，身子随后
	var want := float(p.get("yaw", 0.0))
	if _pivot_t < 0.0 and not roams:
		_add(p, "neck", Vector3(0.0, clampf(angle_difference(_yaw, want), -1.2, 1.2) * 0.35, 0.0))
	if muscles != null and muscles.flat and not asleep and not p.has("lay"):      # 趴在水里，抬头是冲着前头
		_chin(p)
	if role == "folk" and muscles != null and not roams and is_inside_tree():
		_notice(p, delta)
	_tuck_elbows(p)
	_grips(p)
	_spring(p, delta)
	var h: Node3D = j.hips
	h.position = Vector3(float(_pose.get("x", 0.0)), _hip_y + float(_pose.get("y", 0.0)), float(_pose.get("z", 0.0)))
	# 站着换重心正好碰上换一出戏：两条腿对调，胯和膝盖各走各的，半道上脚会扎进地里一厘多。胯跟着抬一点，脚底不下地
	if _state.begins_with("em:") and not p.has("lay"):
		var low := minf(_rel(j.an_l).origin.y, _rel(j.an_r).origin.y) - float(_spec.ankle)
		h.position.y += maxf(0.0, -low - 0.004)
	_turn(delta, want)
	(j.root as Node3D).rotation.y = _yaw + float(p.get("spin", 0.0))
	_afloat(p)
	if aware != null:
		aware.feet(delta)
	if not p.has("lay"):
		_lean_in()
	_solve_arms()
	if not p.has("lay"):
		_lean_more()
		if _street:      # 街上四面看的那些；横版台上的一出戏有自己的拍子
			_ease_lean(delta)
	_carry_over(delta)
	_no_flip(delta)
	_helpers()
	_fingers()
	_face(delta, p)
	_swing_tail(delta)
	if hair != null:
		_swing_hair(delta)
	if hem != null:
		_swing_hem(delta)
	_place_props(p)
	if _shadow != null:
		_shadow.visible = not _floats
		var at := Vector3(float(_pose.get("x", 0.0)), 0.0, float(_pose.get("z", 0.0)) * 0.6).rotated(Vector3.UP, _yaw)      # 影子挂在小人身上，不跟着转身
		_shadow.position.x = at.x
		_shadow.position.z = at.z
	_pose_bones()
	if aware != null:
		aware.folds()
	if bag != null:
		bag.place(delta, _face_dir())      # 骨头摆好了再放：挎着的那几样跟的是骨架，早一步就慢一帧


## 街上有主角走动（free_figure.gd 把自己记在 stars 这一组里），街坊就看得见他们：aware3d.gd
const STARS := "stars"
var aware: RefCounted = null
var _street := false        ## 是街上四面看的那些人，不是横版台上的

func _notice(p: Dictionary, delta: float) -> void:
	var all := get_tree().get_nodes_in_group(STARS)
	_street = look.get("street", false) or not all.is_empty()
	var stars := all.filter(func(n: Node3D) -> bool: return n.global_position.distance_to(global_position) < 12.0)
	if aware == null:
		if stars.is_empty() and not (_street and loop == ""):
			return
		aware = Aware.new(self)
	aware.apply(p, stars, delta)


## 在水里：人竖着摆好了，绕着胯放平（lay：1 趴着，-1 仰着），胯沉到水面下 sink 米。小人站的那一点就是水面
var _floats := false

func _afloat(p: Dictionary) -> void:
	var root_n: Node3D = j.root
	if not p.has("lay"):
		if _floats:
			if hair != null:
				hair.reach = Hair.REACH
			root_n.transform = Transform3D(Basis(Vector3.UP, root_n.rotation.y), Vector3.ZERO)
			_floats = false
		return
	if not _floats and hair != null:
		hair.reach = 0.12        # 头发泡在水里、湿透了贴着，不照着重力往脸前头掉
	_floats = true
	_yaw = float(p.yaw)
	var b := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, float(_pose.lay) * PI * 0.5)
	root_n.transform = Transform3D(b, b * Vector3(0.0, -_hip_y, 0.0) - Vector3(0.0, float(_pose.sink), 0.0))


## 日漫脸别把下巴亮给镜头：仰过头就只剩下颌底下那一片，鼻子眼睛全压扁了。
## 低过头就只剩一个头顶，刘海把整张脸盖住。头颈一共只在这两个数之间，多出来的交给眼睛
const CHIN_UP := -0.20
const CHIN_DOWN := 0.20

func _chin(p: Dictionary) -> void:
	var up := 0.0
	for n: String in ["hips", "spine", "chest", "neck", "head"]:
		up += (p.get(n, Vector3.ZERO) as Vector3).x
	var over := CHIN_UP - up
	var down := CHIN_DOWN + 0.13 * maxf(0.0, -felt)      # 难受的时候准他把头垂得低一点：低头是最认得出来的难过
	if up > down:
		over = (down - up) * 0.85   # 往回抬，留一点点，还看得出是低着头干活
	elif over <= 0.0:
		return
	_add(p, "neck", Vector3(over * 0.55, 0.0, 0.0))
	_add(p, "head", Vector3(over * 0.45, 0.0, 0.0))
	var eye: Vector2 = p.get("look", Vector2.ZERO)
	p.look = Vector2(eye.x, clampf(eye.y + over * 1.6, -1.0, 1.0))


## 对方紧挨在我哪一边：1 左手边，-1 右手边，0 没挨着
func _beside() -> float:
	if not mate.is_finite() or not is_inside_tree():
		return 0.0
	var to := (global_transform.affine_inverse() * mate).rotated(Vector3.UP, -_yaw)
	if Vector2(to.x, to.z).length() > height * 0.42 or absf(to.x) < absf(to.z):
		return 0.0
	return signf(to.x)


## 两个人挤一张桌子：挨着对方那边的胳膊肘收下来，别架着捅进人家袖子里
func _tuck_elbows(p: Dictionary) -> void:
	var by := _beside()
	if by == 0.0:
		return
	var n := "l" if by > 0.0 else "r"
	if p.has("ik_pl_" + n):
		var pole: Vector3 = p["ik_pl_" + n]
		p["ik_pl_" + n] = Vector3(pole.x * 0.2, minf(pole.y, 0.0) - 0.9, pole.z)


## 转身。站着的主角原地转：头先过去，胸、胯一节一节跟上，再一只脚一只脚倒过去（_step_turn）；
## 演着戏的时候先慢后快再慢，零点四秒；别的时候身子追着方向走
func _turn(delta: float, want: float) -> void:
	var gap := angle_difference(_yaw, want)
	if _step_turn(delta, want, gap):
		return
	if _crisp and _turn_u < 0.0 and absf(gap) > 0.5 and _since > 0.05:
		_turn_u = 0.0
		_turn_yaw = _yaw
	if _turn_u >= 0.0 and _crisp:
		_turn_u += delta / 0.42
		_yaw = lerp_angle(_turn_yaw, want, smoothstep(0.0, 1.0, _turn_u))
		if _turn_u >= 1.0:
			_turn_u = -1.0
		return
	_turn_u = -1.0
	_yaw = lerp_angle(_yaw, want, 1.0 - exp(-delta * 9.0))


## 原地转身的先后（秒，[开始, 到位]）：头、胸、胯，然后外侧那只脚、另一只脚。
## 真人转身就是这个次序：眼和头先去，胸晚三五十毫秒，胯再晚一点，脚两三百毫秒以后才挪（出处见 docs/MOTION.md）
const PIVOT := {"head": [0.0, 0.28], "chest": [0.05, 0.46], "hips": [0.10, 0.62], "lead": [0.18, 0.42], "rear": [0.34, 0.62]}
var _pivot_t := -1.0        ## 转到第几秒；-1 没在转
var roams := false          ## 四面走的那种（free_figure.gd）：镜头跟在身后，不用侧过脸给镜头看
var pivot_at := 0.6         ## 差多少才倒脚（四面走的时候由 free_figure.gd 定）
var _pivot_gap := 0.0
var _pivot_yaw := 0.0
var _pivot_foot := {}       ## 起转那一刻两只脚在哪：[位置, 朝向, 俯仰]（小人自己的坐标）
var _ahead := Vector2.ZERO  ## 头比胸、胸比胯多转出去的那点

func _foot_now(n: String) -> Array:
	var root_n: Node3D = j.root
	var b := (root_n.global_transform.affine_inverse() * (j["an_" + n] as Node3D).global_transform)
	var z := b.basis.z.normalized()
	return [b.origin, atan2(z.x, z.z), asin(clampf(-z.y, -1.0, 1.0))]


func _part(n: String) -> float:
	return smoothstep(float(PIVOT[n][0]), float(PIVOT[n][1]), _pivot_t)


func _step_turn(delta: float, want: float, gap: float) -> bool:
	var may := muscles != null and role != "folk" and is_inside_tree() and not walking and not asleep and loop == "" and emote == "" and duet == "" and delta < 0.12
	if not may:
		_pivot_t = -1.0
	elif _pivot_t < 0.0 and absf(gap) > pivot_at:
		_pivot_t = 0.0
		_pivot_gap = gap
		_pivot_yaw = _yaw
		var turn := Basis(Vector3.UP, _yaw)
		for n: String in ["l", "r"]:
			var f := _foot_now(n)
			_pivot_foot[n] = [turn * (f[0] as Vector3), float(f[1]) + _yaw, f[2]]
	var aim := Vector2.ZERO
	if _pivot_t >= 0.0:
		_pivot_t += delta
		_yaw = _pivot_yaw + _pivot_gap * _part("hips")
		aim = Vector2(0.0 if roams else clampf(_pivot_gap * (_part("head") - _part("chest")), -0.9, 0.9), clampf(_pivot_gap * (_part("chest") - _part("hips")), -0.6, 0.6))
	_ahead = aim if _pivot_t >= 0.0 else _ahead * exp(-delta * 12.0)
	for q: Array in [["head", 0.5 * _ahead.x], ["neck", 0.5 * _ahead.x], ["chest", 0.5 * _ahead.y], ["spine", 0.5 * _ahead.y]]:
		if absf(float(q[1])) > 0.001:
			(j[q[0]] as Node3D).rotation.y += float(q[1])
	if _pivot_t < 0.0:
		return false
	var q := {"hips": _pose.get("hips", Vector3.ZERO), "x": _pose.get("x", 0.0), "y": _pose.get("y", 0.0), "z": _pose.get("z", 0.0)}
	for n: String in ["l", "r"]:
		var sg := 1.0 if n == "l" else -1.0
		var u := _part("lead" if (sg > 0.0) == (_pivot_gap > 0.0) else "rear")
		if u >= 1.0:
			continue
		var was: Array = _pivot_foot[n]
		var f := _foot_now(n)
		var goal := Basis(Vector3.UP, _pivot_yaw + _pivot_gap) * (f[0] as Vector3)
		var at := (was[0] as Vector3).lerp(goal, u) + Vector3(0.0, sin(PI * u) * 0.045 * height, 0.0)
		var face := lerpf(float(was[1]), float(f[1]) + _pivot_yaw + _pivot_gap, u)
		_leg_ik(q, n, sg, Basis(Vector3.UP, -_yaw) * at, lerpf(float(was[2]), float(f[2]), u) + sin(PI * u) * 0.25, sg * wrapf(face - _yaw, -PI, PI))
		for w: String in ["th_", "kn_", "an_"]:
			(j[w + n] as Node3D).rotation = q[w + n]
	if _pivot_t >= 0.64:
		_pivot_t = -1.0
		_yaw = _pivot_yaw + _pivot_gap
	return true


func _add(p: Dictionary, key: String, v: Vector3) -> void:
	p[key] = (p.get(key, Vector3.ZERO) as Vector3) + v


## 每种关节的弹簧：[追得多快（弧度每秒）, 阻尼]。离躯干越远越慢、越会过头：手腕、头是最后到的。
const SPRING := {
	"hips": [15.0, 0.86], "x": [13.0, 0.9], "y": [14.0, 0.80], "z": [13.0, 0.9], "spine": [14.0, 0.82], "chest": [12.5, 0.78], "neck": [10.5, 0.72],
	"cl": [12.0, 0.75], "sh": [12.0, 0.80], "el": [11.0, 0.76], "hand": [9.5, 0.62], "th": [16.0, 0.92], "kn": [16.0, 0.92], "an": [16.0, 0.92], "ft": [18.0, 0.9],
	"ik": [12.5, 0.84], "gi": [15.0, 0.9],
}


## 弹簧的账一格一格排成定长数组，姿势里的名字只在头一回见着时查一遍（_slot），往后按格子号走：
## 一个人一帧六十来个名字，每个名字在几张字典里来回查，比算弹簧本身还贵。
## _pose 照旧每帧写一份（别处按名字读它），所以要删一个名字得走 _let_go，清空得走 _clear_springs，光动 _pose 账就对不上了
const IDLE := 1       ## 不过弹簧（yaw、own_…）
const ARM := 2        ## 算胳膊
const LEG := 4        ## 算腿和胯
const BY_HAND := 8    ## 手的 IK，权重不到就直接去新的
const LIVE := 16      ## 已经有数了
const VEC := 32
var _row: Dictionary = {}                 ## 名字 → 第几格
var _names := PackedStringArray()
var _bits := PackedInt32Array()
var _gate := PackedInt32Array()           ## 管着这只手的那个 IK 权重在第几格
var _turns: Array[Node3D] = []            ## 这个名字是哪个关节，不是关节就空着
var _met := PackedInt32Array()            ## 哪一帧还见过它
var _lap_n := 0
var _x := PackedVector3Array()            ## 现在到哪了、多快。角度、位置是一份，单个的数是一份
var _v := PackedVector3Array()
var _xf := PackedFloat64Array()
var _vf := PackedFloat64Array()
var _om0 := PackedFloat64Array()          ## 自己的弹簧：追得多快、阻尼
var _ze0 := PackedFloat64Array()
var _om := PackedFloat64Array()           ## 照这一帧的松紧折好的
var _damp := PackedFloat64Array()
var _tight := -1.0


func _slot(key: String) -> int:
	if _row.has(key):
		return _row[key]
	var head := key.get_slice("_", 0)
	var own: Array = SPRING.get(key, SPRING.get(head, [13.0, 0.9]))
	var i := _names.size()
	_row[key] = i
	_names.append(key)
	_bits.append((IDLE if key in ["yaw", "spin"] or key.begins_with("own_") else 0)
		| (ARM if head in ["sh", "el", "cl", "hand", "w", "ik"] else 0)
		| (LEG if head in ["hips", "x", "y", "z", "th", "kn", "an", "ft"] else 0)
		| (BY_HAND if head == "ik" else 0))
	_gate.append(-1)
	_turns.append(j.get(key))
	_met.append(-1)
	_x.append(Vector3.ZERO)
	_v.append(Vector3.ZERO)
	_xf.append(0.0)
	_vf.append(0.0)
	_om0.append(own[0])
	_ze0.append(own[1])
	_om.append(0.0)
	_damp.append(0.0)
	_tune(i)
	if head == "ik":
		_gate[i] = _slot("w_" + key[-1])
	return i


## 照这一帧的松紧折一遍这一格的弹簧
func _tune(i: int) -> void:
	var om := lerpf(_om0[i], maxf(34.0, _om0[i]), _tight)
	_damp[i] = 2.0 * lerpf(_ze0[i], 0.95, _tight) * om
	_om[i] = om * om


## 这个名字不要了，下回再来当新的
func _let_go(key: String) -> void:
	_pose.erase(key)
	if _row.has(key):
		_bits[_row[key]] &= ~LIVE


func _clear_springs() -> void:
	_pose.clear()
	_row.clear()
	_turns.clear()
	for a: Variant in [_names, _bits, _gate, _met, _x, _v, _xf, _vf, _om0, _ze0, _om, _damp]:
		a.clear()


## 这个名字现在多快（单测看手停稳了没有）
func speed_of(key: String) -> float:
	var i: int = _row.get(key, -1)
	return 0.0 if i < 0 else _v[i].length() if _bits[i] & VEC else absf(_vf[i])


func _spring(p: Dictionary, delta: float) -> void:
	# 刚换动作时照弹簧走（有过渡、有过头）；换完以后跟紧，不然敲键盘、颠球这种快动作会被抹平
	var tight := smoothstep(0.30, 0.95, _since)
	if _crisp:
		tight = lerpf(0.80, 1.0, tight) if not _relax else smoothstep(0.35, 0.90, _since)
	var loose := smoothstep(0.35, 0.90, _since)
	var stiff := delta > 0.12
	var k := 1.0 - exp(-delta * (lerpf(14.0, 46.0, smoothstep(0.05, 0.30, _since)) if walking else 12.0))
	# 走稳了以后腿照算出来的走，不再平滑：慢这一两帧，脚跟着地那一下就是滑进去的
	var kl := 1.0 - exp(-delta * lerpf(14.0, 240.0, smoothstep(0.10, 0.45, _since))) if walking else k
	var n := maxi(1, int(ceil(delta / 0.02)))
	var dt := delta / n
	var tg := minf(tight, loose) if _drop else tight
	if tg != _tight:
		_tight = tg
		for i in _names.size():
			_tune(i)
	if not p.has("squat"):
		p.squat = 0.0
	for w: String in ["l", "r"]:
		if not p.has("w_" + w):
			# 手松开以后，IK 的那几个量留在原处，等权重退到 0
			for q: String in ["ik_at_", "ik_fd_", "ik_pn_", "ik_pl_", "ik_of_"]:
				if _pose.has(q + w):
					p[q + w] = _pose[q + w]
			p["w_" + w] = 0.0
	var skip := ARM if _relax and not stiff and _since < 0.6 else 0      # 这几节直接去新姿势，中间差的那一截由 _carry_over 慢慢还。迈步也一样：手上的事没做完就走，手是一路放下来的
	var follow_up := walking or stiff
	_lap_n += 1
	var todo := p.keys()
	for lap in 2:
		for key: String in todo:
			var to: Variant = p[key]
			var kind := typeof(to)
			if kind != TYPE_VECTOR3 and kind != TYPE_FLOAT:
				continue
			var i: int = _row.get(key, -1)
			if i < 0:
				i = _slot(key)
			var bits := _bits[i]
			if bits & IDLE:
				continue
			_met[i] = _lap_n
			var jump := (bits & LIVE) == 0 or (bits & skip) != 0 or ((bits & BY_HAND) != 0 and _xf[_gate[i]] < 0.02)
			if kind == TYPE_VECTOR3:
				var x: Vector3 = to
				if jump:
					_bits[i] = bits | LIVE | VEC
					_v[i] = Vector3.ZERO
				elif follow_up:
					x = _x[i].lerp(x, kl if bits & LEG else k)
					_v[i] = Vector3.ZERO
				else:
					var goal := x
					var om := _om[i]
					var damp := _damp[i]
					var v := _v[i]
					x = _x[i]
					for step in n:
						v += ((goal - x) * om - v * damp) * dt
						x += v * dt
					_v[i] = v
				_x[i] = x
				_pose[key] = x
				if _turns[i] != null:
					_turns[i].rotation = x
			else:
				var x: float = to
				if jump:
					_bits[i] = bits | LIVE
					_vf[i] = 0.0
				elif follow_up:
					x = lerpf(_xf[i], x, kl if bits & LEG else k)
					_vf[i] = 0.0
				else:
					var goal := x
					var om := _om[i]
					var damp := _damp[i]
					var v := _vf[i]
					x = _xf[i]
					for step in n:
						v += ((goal - x) * om - v * damp) * dt
						x += v * dt
					_vf[i] = v
				_xf[i] = x
				_pose[key] = x
		if lap == 0:
			# 上一帧有、这一帧没提到的角度：回到零
			todo = []
			for i in _names.size():
				if _met[i] != _lap_n and _bits[i] & VEC and _bits[i] & LIVE:
					p[_names[i]] = Vector3.ZERO
					todo.append(_names[i])


# ======================================================================
# 手：先说手掌落在哪、手指朝哪、手心朝哪，胳膊自己算
# ======================================================================

## 手上的哪一点对到目标：手腕、手心、指尖、拇指食指捏住的地方。手的坐标，单位是手掌长；x 正数是手心那边。
const HAND_AT := {"wrist": Vector3.ZERO, "palm": Vector3(0.17, -0.58, 0.02), "tips": Vector3(0.10, -1.72, 0.05), "pinch": Vector3(0.34, -1.22, 0.36), "grip": Vector3(0.30, -0.88, 0.02)}
## 五根手指的新底模：真人的指头是往掌心弯着长的，捏点、指尖都比旧的块状手靠里、靠上。
## 在网格上量的（tools/shots/hands.gd 报数）：小满、阿蘅两只手量出来差不到两毫米
const HAND_AT_FIVE := {"palm": Vector3(0.17, -0.58, 0.02), "tips": Vector3(0.56, -1.33, 0.18), "pinch": Vector3(0.70, -0.88, 0.24), "grip": Vector3(0.42, -0.78, 0.02)}


func hand_at(point: String) -> Vector3:
	return HAND_AT_FIVE.get(point, HAND_AT[point]) if j.has("index1_l") else HAND_AT[point]


## sg：+1 左手 -1 右手。at 目标点；fingers 手指朝哪；palm 手心朝哪；pole 手肘往哪撇。
func _hand(p: Dictionary, sg: float, at: Vector3, fingers: Vector3, palm: Vector3, pole: Vector3, point := "palm", grip := "relax", w := 1.0) -> void:
	var n := "l" if sg > 0.0 else "r"
	p["ik_at_" + n] = at
	p["ik_fd_" + n] = fingers.normalized()
	p["ik_pn_" + n] = palm.normalized()
	p["ik_pl_" + n] = pole.normalized()
	var of: Vector3 = hand_at(point)
	p["ik_of_" + n] = Vector3(of.x * -sg, of.y, of.z) * float(_spec.hand)
	p["w_" + n] = w
	p["grip_" + n] = grip


## 手本来就搁在一处（叉着腰、插着兜），要挪到另一处：两处之间走一条往外鼓的弧，不先松开再重新够
func _hand_over(p: Dictionary, sg: float, at: Vector3, fingers: Vector3, palm: Vector3, pole: Vector3, point: String, grip: String, e: float) -> void:
	var n := "l" if sg > 0.0 else "r"
	if float(p.get("w_" + n, 0.0)) < 0.5:
		_hand(p, sg, at, fingers, palm, pole, point, grip, e)
		return
	var was := {}
	for q: String in ["at", "fd", "pn", "pl", "of"]:
		was[q] = p["ik_%s_%s" % [q, n]]
	var held: String = p.get("grip_" + n, grip)
	_hand(p, sg, at, fingers, palm, pole, point, grip)
	for q: String in was:
		var key := "ik_%s_%s" % [q, n]
		p[key] = (was[q] as Vector3).slerp(p[key], e) if q in ["fd", "pn", "pl"] else (was[q] as Vector3).lerp(p[key], e)
	p["ik_at_" + n] += Vector3(sg * 0.6, 0.0, 0.8) * 4.0 * e * (1.0 - e) * minf((was.at as Vector3).distance_to(at) * 0.22, 0.09)
	if e < 0.5:
		p["grip_" + n] = held


## 这只胳膊不用 IK 了，照关节角来
func _free_arm(p: Dictionary, sg: float) -> void:
	var n := "l" if sg > 0.0 else "r"
	for q in ["at", "fd", "pn", "pl", "of"]:
		p.erase("ik_%s_%s" % [q, n])
	p.erase("w_" + n)


## n 在 root 坐标里的变换（不算转身）
func _rel(n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != j.root:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


## 手腕折得到的极限（弧度）：x 往拇指、小指两边偏，z 往手心、手背折
const WRIST := Vector3(0.62, 0.0, 1.22)


## 胳膊伸直了还差一点，就从腰上往那边探一探（最多十来度），和真人一样；差得多说明东西摆远了，不硬够
func _lean_in() -> void:
	if muscles == null:
		return        # 旧模型的姿势是照着旧胳膊长短调好的
	var sp: Node3D = j.spine
	_upright = sp.basis
	var long := (float(_spec.upper) + float(_spec.fore)) * 0.985
	for turn in 2:
		var add := Vector3.ZERO
		var base := _rel(sp)
		for n: String in ["l", "r"]:
			var w := clampf(float(_pose.get("w_" + n, 0.0)), 0.0, 1.0)
			if w < 0.01:
				continue
			var y: Vector3 = -(_pose["ik_fd_" + n] as Vector3).normalized()
			var sg := 1.0 if n == "l" else -1.0
			var x: Vector3 = (_pose["ik_pn_" + n] as Vector3) * -sg
			x = (x - y * x.dot(y)).normalized()
			if not x.is_finite() or x.length_squared() < 0.5:
				x = y.cross(Vector3.BACK).normalized()
			var wrist: Vector3 = (_pose["ik_at_" + n] as Vector3) - Basis(x, y, x.cross(y)) * (_pose["ik_of_" + n] as Vector3)
			var sh := _rel(j["sh_" + n]).origin
			var miss := (wrist - sh).length() - long
			if miss <= 0.0:
				continue
			var arm := sh - base.origin
			var pull := (wrist - sh).normalized()
			var axis := arm.cross(pull)           # 绕腰转哪根轴，肩膀才往那边去
			if axis.length() > 0.02:
				add += axis.normalized() * minf(miss, 0.08) * w / axis.length()
		if add.length() < 0.0005:
			return
		add = add.limit_length(0.22)
		if muscles.flat:
			(j.neck as Node3D).rotation.x -= 0.75 * maxf(add.x, 0.0)   # 身子探出去，脸还抬着，别拿头顶对着人
		var up := _rel(sp.get_parent()).basis.orthonormalized()
		sp.basis = (up.inverse() * Basis(add.normalized(), add.length()) * up * sp.basis).orthonormalized()


## 探过去的时候按手想摆的样子算，手腕折不到那个角度，手改了朝向，就又差一截（画架横在身子另一边、棋子在盘子那头）。
## 所以摆完再量一遍：胳膊真伸直了还差，就照真差的那一截再探一回，胳膊重摆
func _lean_more() -> void:
	if muscles == null:
		return
	var sp: Node3D = j.spine
	var base := _rel(sp)
	var add := Vector3.ZERO
	for n: String in ["l", "r"]:
		var w := clampf(float(_pose.get("w_" + n, 0.0)), 0.0, 1.0)
		if w < 0.5:
			continue
		var hand := _rel(j["hand_" + n])
		var sh := _rel(j["sh_" + n]).origin
		var straight := smoothstep(0.95, 0.98, (hand.origin - sh).length() / (float(_spec.upper) + float(_spec.fore)))
		var gap: Vector3 = (_pose["ik_at_" + n] as Vector3) - hand * (_pose["ik_of_" + n] as Vector3)
		var miss := maxf(gap.length() - 0.006, 0.0) * straight * smoothstep(0.5, 1.0, w)
		if miss <= 0.0:
			continue
		var axis := (sh - base.origin).cross(gap.normalized())
		if axis.length() > 0.02:
			add += axis.normalized() * minf(miss, 0.10) / axis.length()
	if add.length() < 0.002:
		return
	add = add.limit_length(0.26)
	# 锁骨、胳膊都退回摆之前的样子，不然送肩膀那一下会叠两遍
	for n: String in _arm_before:
		(j[n] as Node3D).quaternion = _arm_before[n]
	if muscles.flat:
		(j.neck as Node3D).rotation.x -= 0.75 * maxf(add.x, 0.0)
	var up := _rel(sp.get_parent()).basis.orthonormalized()
	sp.basis = (up.inverse() * Basis(add.normalized(), add.length()) * up * sp.basis).orthonormalized()
	_solve_arms()


## 街坊的手一会儿够得着、一会儿差一点，探身子那一下不能说来就来：慢慢探过去，慢慢收回来。手晚到半拍看不出，身子一抽就看出来了
var _leaned := Quaternion.IDENTITY

func _ease_lean(delta: float) -> void:
	if muscles == null or _upright == null:
		return
	var sp: Node3D = j.spine
	var up: Basis = (_upright as Basis).orthonormalized()
	var want := (up.inverse() * sp.basis.orthonormalized()).get_rotation_quaternion()
	if want.angle_to(_leaned) < 0.002:
		_leaned = want
		return
	_leaned = _leaned.slerp(want, 1.0 - exp(-delta * 7.0))
	for n: String in _arm_before:
		(j[n] as Node3D).quaternion = _arm_before[n]
	sp.basis = up * Basis(_leaned)
	_solve_arms()


const ARM_BOTH := ["cl_l", "sh_l", "el_l", "hand_l", "cl_r", "sh_r", "el_r", "hand_r"]
var _arm_before: Dictionary = {}     ## 这一帧伸手之前，胳膊各节在哪

func _solve_arms() -> void:
	for n: String in ARM_BOTH:
		if j.has(n):
			_arm_before[n] = (j[n] as Node3D).quaternion
	var s := _spec
	for sg: float in [1.0, -1.0]:
		var n := "l" if sg > 0.0 else "r"
		var cl: Node3D = j.get("cl_" + n)
		var sh: Node3D = j["sh_" + n]
		var w := clampf(float(_pose.get("w_" + n, 0.0)), 0.0, 1.0)
		if cl != null and w < 0.99:
			# 胳膊侧抬、前抬过了肩，肩胛跟着转（肩肱节律：抬三份里锁骨出一份）
			var hi := smoothstep(-0.25, 0.9, (sh.basis * Vector3.DOWN).y)
			cl.rotation += Vector3(0.0, 0.0, sg * 0.36 * hi * (1.0 - w))
		if w > 0.001:
			var y: Vector3 = -(_pose["ik_fd_" + n] as Vector3).normalized()
			var x: Vector3 = (_pose["ik_pn_" + n] as Vector3) * -sg
			x = (x - y * x.dot(y)).normalized()
			if not x.is_finite() or x.length_squared() < 0.5:
				x = y.cross(Vector3.BACK).normalized()
			var hb := Basis(x, y, x.cross(y))
			var wrist: Vector3 = (_pose["ik_at_" + n] as Vector3) - hb * (_pose["ik_of_" + n] as Vector3)
			var up := _rel(sh.get_parent())
			var d := up.affine_inverse() * wrist - sh.position
			if cl != null:
				# 够远处、抬过肩，锁骨先送出去一点，肩膀不会像钉死的
				var far := smoothstep(0.82, 1.08, d.length() / (float(s.upper) + float(s.fore)))
				var high := smoothstep(-0.1, 0.8, d.normalized().y)
				cl.rotation += Vector3(0.0, -sg * far * 0.22 * clampf(d.normalized().z, -1.0, 1.0), sg * (high * 0.34 + far * 0.06)) * w
				up = _rel(cl)
				d = up.affine_inverse() * wrist - sh.position
			# 手腕折不过去的角度就不折（屈伸七十度、左右偏三十五度）；手改了朝向，手腕的位置跟着重算，
			# 手掌该挨着哪还挨着哪：先保证碰得到，再管手摆成什么样
			var pole := up.basis.inverse() * (_pose["ik_pl_" + n] as Vector3)
			var shb := Basis.IDENTITY
			var elb := Basis.IDENTITY
			var wr := Basis.IDENTITY
			var ok := true
			var best := INF
			for turn in 8:
				var got := _two_bone(d, pole)
				if got.is_empty():
					ok = best < INF
					break
				var el_now := Basis(Vector3.RIGHT, -float(got[1]))
				var arm := (up.basis * (got[0] as Basis) * el_now).orthonormalized()
				var e := (arm.inverse() * hb).get_euler()
				var wr_now := Basis.from_euler(Vector3(clampf(e.x, -WRIST.x, WRIST.x), e.y, clampf(e.z, -WRIST.z, WRIST.z)))
				var free := absf(e.x) <= WRIST.x and absf(e.z) <= WRIST.z
				var to := up.affine_inverse() * ((_pose["ik_at_" + n] as Vector3) - arm * wr_now * (_pose["ik_of_" + n] as Vector3)) - sh.position
				# 手离身子太近时这几步会来回跳、不往一处收：记住差得最少的那一次，跳起来就半步半步地走
				var off := 0.0 if free else to.distance_to(d)
				if off < best:
					best = off
					shb = got[0]
					elb = el_now
					wr = wr_now
				if off < 0.002:
					break
				d = to if turn < 2 else d.lerp(to, 0.5)
			if not ok:
				continue
			sh.quaternion = sh.quaternion.slerp(shb.get_rotation_quaternion(), w)
			(j["el_" + n] as Node3D).quaternion = (j["el_" + n] as Node3D).quaternion.slerp(elb.get_rotation_quaternion(), w)
			(j["hand_" + n] as Node3D).quaternion = (j["hand_" + n] as Node3D).quaternion.slerp(wr.get_rotation_quaternion(), w)


## 惯性化过渡（inertialization，《战争机器 4》的办法）：一出演完换回平常的姿势，胳膊从肩到手都已经照新姿势摆好了，
## 再把换的那一刻「现在转到哪」和「该转到哪」差的那一截叠回去，照一条五次曲线还清：起头、收尾速度都是零。
## 不混两套动作，所以没有插到一半的怪姿势；手走得远就还得久，最快不过四米多一秒
## 腰和脖子也在里头：原来为了够着什么探出去的那一截（_lean_in），手一松也得慢慢收，不能一帧弹回来
const ARM_CHAIN := ["spine", "neck", "cl_l", "sh_l", "el_l", "hand_l", "cl_r", "sh_r", "el_r", "hand_r"]
var _debt: Dictionary = {}     ## 每节胳膊还欠着的那一截（四元数）
var _debt_t := 9.0             ## 还了多久；0 = 这一帧刚换
var _debt_len := 0.35
var _hand_was: Dictionary = {}

func _carry_over(delta: float) -> void:
	if _debt_t == 0.0 and delta < 0.12 and _was_arm.has("cl_l"):
		_debt = {}
		var far := 0.0
		for n: String in ["hand_l", "hand_r"]:
			far = maxf(far, (_hand_was[n] as Vector3).distance_to(_rel(j[n]).origin))
		_debt_len = clampf(far * 0.80, 0.28, 0.90)
		for n: String in ARM_CHAIN:
			_debt[n] = (_was_arm[n] as Quaternion) * (j[n] as Node3D).quaternion.inverse()
	elif _debt_t == 0.0:
		_debt_t = 9.0
	if _debt_t < _debt_len and not _debt.is_empty():
		var u := _debt_t / _debt_len
		var left := 1.0 - u * u * u * (10.0 - 15.0 * u + 6.0 * u * u)
		for n: String in ARM_CHAIN:
			var b: Node3D = j[n]
			b.quaternion = Quaternion.IDENTITY.slerp(_debt[n], left) * b.quaternion
	_debt_t += delta
	for n: String in ARM_CHAIN:
		if j.has(n):
			_was_arm[n] = (j[n] as Node3D).quaternion
	for n: String in ["hand_l", "hand_r"]:
		_hand_was[n] = _rel(j[n]).origin


## 胳膊一帧里最多转这么多：手从头顶落回腰上时，两种摆法之间差着大半圈，插值会抄近道翻过去，看着就是手闪了一下
var _flip_was: Dictionary = {}
const ARM_FOLK := 5.0     ## 街坊手上都是慢活。手腕折到头的时候两种摆法差一点点就会来回换，看着是手抽了一下，所以一直管着
const ARM_MAX := 11.0     ## 弧度每秒，手梢约合每秒七米。再快就看不出是怎么过去的，只看见手闪了一下

func _no_flip(delta: float) -> void:
	var slow := _street and muscles != null and loop != "hop" and loop != ""
	var most := ARM_FOLK if slow else ARM_MAX
	for n: String in ["sh_l", "sh_r", "el_l", "el_r", "hand_l", "hand_r"]:
		var b: Node3D = j[n]
		var q := b.quaternion
		if _flip_was.has(n) and delta < 0.12 and not walking and (slow or _since < 0.9):
			var w: Quaternion = _flip_was[n]
			var ang := w.angle_to(q)
			if ang > most * delta:
				q = w.slerp(q, most * delta / ang)
				b.quaternion = q
		_flip_was[n] = q


## 两节胳膊够到 d（肩的坐标）：返回 [肩的朝向, 肘弯多少]
func _two_bone(d: Vector3, pole: Vector3) -> Array:
	var U: float = _spec.upper
	var F: float = _spec.fore
	var D := clampf(d.length(), absf(U - F) + 0.012, (U + F) * 0.997)
	d = d.normalized()
	var k := PI - acos(clampf((U * U + F * F - D * D) / (2.0 * U * F), -1.0, 1.0))
	var a1 := Vector3(0, -U - F * cos(k), F * sin(k)).normalized()
	var a2 := (Vector3.DOWN - a1 * a1.dot(Vector3.DOWN)).normalized()
	var b2 := (pole - d * pole.dot(d)).normalized()
	if not a2.is_finite() or a2.length_squared() < 0.5:
		a2 = Vector3.BACK * -1.0
		a2 = (a2 - a1 * a1.dot(a2)).normalized()
	if not b2.is_finite() or b2.length_squared() < 0.5 or not d.is_finite():
		return []
	return [(Basis(d, b2, d.cross(b2)) * Basis(a1, a2, a1.cross(a2)).transposed()).orthonormalized(), k]


## 半角骨跟着转一半，膝盖骨、肘尖再往外顶一点（修正形态的做法，换成骨头来做）；手腕的拧分一半给前臂，手腕不会拧成糖纸
func _helpers() -> void:
	if not j.has("sb_l"):
		return
	var s := _spec
	for n in ["l", "r"]:
		for q: Array in [["sb_", "sh_"], ["eb_", "el_"], ["hb_", "th_"], ["kb_", "kn_"]]:
			var full := (j[q[1] + n] as Node3D).quaternion
			var bind: Quaternion = (_twist[q[1] + n] as Basis).get_rotation_quaternion() if not _twist.is_empty() else Quaternion.IDENTITY
			(j[q[0] + n] as Node3D).quaternion = Quaternion.IDENTITY.slerp(full * bind.inverse(), 0.5) * bind
		var ke: float = absf((j["el_" + n] as Node3D).rotation.x)
		var kk: float = (j["kn_" + n] as Node3D).rotation.x
		(j["eb_" + n] as Node3D).position = (j["el_" + n] as Node3D).position + Vector3(0, 0, -float(s.arm_r) * 0.42 * sin(minf(ke, PI) * 0.5))
		(j["kb_" + n] as Node3D).position = (j["kn_" + n] as Node3D).position + Vector3(0, 0, float(s.leg_r) * 0.34 * sin(clampf(kk, 0.0, PI) * 0.5))
		(j["tw_" + n] as Node3D).rotation = Vector3(0, clampf((j["hand_" + n] as Node3D).rotation.y, -2.4, 2.4) * 0.55, 0)


## 手型换成三组角度，跟别的关节一起过弹簧
func _grips(p: Dictionary) -> void:
	for n in ["l", "r"]:
		var kind := str(p.get("grip_" + n, "relax"))
		var g: Array = GRIPS.get(kind, GRIPS.relax)
		if j.has("index1_" + n):
			g = GRIPS_FIVE.get(kind, g)
		var tap: Vector2 = p.get("tap_" + n, Vector2.ZERO)
		p["gi0_" + n] = Vector3(g[0] + tap.x, g[1], g[2])
		p["gi1_" + n] = Vector3(g[3] + tap.y, g[4], 0)
		p["gi2_" + n] = Vector3(g[5], g[6], g[7] if g.size() > 7 else 0.0)
		p["gi3_" + n] = 1.0 if kind == "pinky" else 0.0


func _fingers() -> void:
	for sg: float in [1.0, -1.0]:
		var n := "l" if sg > 0.0 else "r"
		var a: Vector3 = _pose["gi0_" + n]
		var b: Vector3 = _pose["gi1_" + n]
		var c: Vector3 = _pose["gi2_" + n]
		if j.has("index1_" + n):
			_five(n, sg, a, b, c)
			continue
		(j["fk_" + n] as Node3D).rotation = Vector3(a.z * 0.4, 0, -sg * b.x)
		(j["fm_" + n] as Node3D).rotation = Vector3(0, 0, -sg * b.y)
		if j.has("fi_" + n):
			(j["fi_" + n] as Node3D).rotation = Vector3(-a.z, 0, -sg * a.x)
			(j["fj_" + n] as Node3D).rotation = Vector3(0, 0, -sg * a.y)
			(j["ta_" + n] as Node3D).rotation = Vector3(c.x * 0.45, -sg * c.x, 0)
			(j["tb_" + n] as Node3D).rotation = Vector3(c.y * 0.6, 0, -sg * c.y * 0.7)


## 五根手指各弯各的（新底模）。a：食指 [根, 尖, 张开]；b：中、无、小 [根, 尖]；c：拇指 [收拢, 弯]。
## 松着的手从食指到小指一根比一根弯得多；攥紧了就齐了。末节跟着中节弯三分之二（同一根腱拉着）
## 底模是张着手绑的，食指到小指岔开三十五度；松着的手只岔十来度，差的在这里收回来（弧度，正的往拇指那边）
const CLOSE := {"index": -0.17, "middle": 0.09, "ring": 0.27, "pinky": 0.37}
const CASCADE := {"middle": Vector3(-0.09, -0.06, 0.10), "ring": Vector3(0.02, 0.03, -0.35), "pinky": Vector3(0.12, 0.05, -1.0)}

func _five(n: String, sg: float, a: Vector3, b: Vector3, c: Vector3) -> void:
	var loose := 1.0 - smoothstep(0.9, 1.4, b.x)
	var drift := 0.018 * sin(_t * 0.7 + _seed + sg)   # 手指也不是钉死的
	var fan := smoothstep(0.06, 0.14, a.z)            # 招手、摊开手才岔开；捏东西的食指照解出来的角度，不动它
	_finger("index", n, sg, a.x + drift, a.y, a.z, CLOSE.index * (1.0 - fan))
	fan *= 1.0 - smoothstep(0.3, 0.8, b.x)
	for k: String in CASCADE:
		var q: Vector3 = CASCADE[k]
		var root_ := b.x + q.x * loose + drift * (1.0 + q.x * 6.0)
		var tip := b.y + q.y * loose
		if k == "middle":
			root_ = lerpf(root_, a.x + drift, c.z)
			tip = lerpf(tip, a.y, c.z)
		elif k == "pinky":
			var hook := float(_pose.get("gi3_" + n, 0.0))      # 拉钩：别的指头攥着，小指单独伸出来，末两节弯成钩
			root_ = lerpf(root_, 0.12, hook)
			tip = lerpf(tip, 0.75, hook)
		_finger(k, n, sg, root_, tip, a.z * q.z, float(CLOSE[k]) * (1.0 - fan))
	(j["thumb1_" + n] as Node3D).rotation = Vector3(c.x * 0.45, -sg * c.x, 0)
	(j["thumb2_" + n] as Node3D).rotation = Vector3(c.y * 0.6, 0, -sg * c.y * 0.7)
	if j.has("thumb3_" + n):
		(j["thumb3_" + n] as Node3D).rotation = Vector3(c.y * 0.5, 0, -sg * c.y * 0.6)


func _finger(k: String, n: String, sg: float, root_: float, mid: float, open: float, close: float) -> void:
	# 先并拢再弯，后两节也绕并拢以后的那根轴弯：不然小指一弯就往外撇
	var c := Basis(Vector3.RIGHT, -close)
	(j[k + "1_" + n] as Node3D).basis = Basis.from_euler(Vector3(-open, 0, -sg * root_)) * c
	(j[k + "2_" + n] as Node3D).basis = c.inverse() * Basis(Vector3.BACK, -sg * mid) * c
	if j.has(k + "3_" + n):
		(j[k + "3_" + n] as Node3D).basis = c.inverse() * Basis(Vector3.BACK, -sg * mid * 0.66) * c


# ======================================================================
# 脸：眼睛先到，头再跟上；眨眼闭得快、睁得慢；表情有轻重
# ======================================================================

## 脑袋在屏幕上多高（像素）；没有镜头（单测、出图）就当很近
func _head_px() -> float:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return 9999.0
	var tall: float = get_viewport().get_visible_rect().size.y
	var head := 0.23 * scale.x
	if cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
		return tall * head / cam.size
	if cam.projection == Camera3D.PROJECTION_FRUSTUM:
		# 舞台那台镜头（stage3d.gd）：画幅是在近平面上量的
		return tall * head * cam.near / (cam.size * maxf(0.05, -(cam.global_transform.affine_inverse() * (global_position + Vector3.UP * height * scale.x)).z))
	return tall * head / (2.0 * tan(deg_to_rad(cam.fov) * 0.5) * maxf(0.05, cam.global_position.distance_to(global_position + Vector3.UP * height * scale.x)))


func _face(delta: float, p: Dictionary) -> void:
	if face_mat == null and muscles == null:
		return
	# 视线：盯一处，停一两秒，再一下子跳到别处（扫视）。来回匀速转眼珠就是木偶
	_fix_t -= delta
	if _fix_t <= 0.0:
		var far := randf() < 0.3
		_fix = Vector2(randf_range(-0.55, 0.55) if far else randf_range(-0.16, 0.16), randf_range(-0.10, 0.14))
		_fix_t = randf_range(0.5, 1.0) if far else randf_range(1.0, 2.8)
		if far and randf() < 0.5:
			_blink_t = minf(_blink_t, 0.03)
	var glance := _fix - Vector2(_aside / Muscles.EYE_YAW * 0.8, 0.0)
	_aside = 0.0
	if face_to != 0:
		glance = Vector2(0.50 * signf(face_to), 0.0) + _fix * 0.25
	if p.has("look"):
		glance = (p.look as Vector2) + _fix * 0.12
	var was := _look
	_look = _look.lerp(glance, 1.0 - exp(-delta * 20.0))
	if not _look.is_finite():
		_look = Vector2.ZERO
	if was.distance_to(glance) > 0.62 and _blink_at < 0.0:
		_blink_t = minf(_blink_t, 0.02)  # 眼睛一下挪很远会带一次眨眼
	# 眨眼：合得快、睁得慢（曲线在 muscles3d.gd）；五次里有一次连眨两下
	_blink_t -= delta
	if float(p.get("wide", 0.0)) > 0.6:
		_blink_t = maxf(_blink_t, 0.25)      # 愣住的人不眨眼，缓过来才眨
	if _blink_t <= 0.0 and _blink_at < 0.0:
		_blink_at = 0.0
		_blink_t = 0.34 if randf() < 0.2 else randf_range(2.0, 5.2)
	var b := 0.0
	if _blink_at >= 0.0:
		b = Muscles.blink_curve(_blink_at)
		_blink_at += delta
		if b < 0.0:
			b = 0.0
			_blink_at = -1.0
	_blink = b
	if muscles != null:
		if skin_mat != null:
			_flush = lerpf(_flush, clampf(float(p.get("flush", 0.0)) + 0.2 * smoothstep(0.55, 0.85, float(p.get("smile", 0.0))), 0.0, 1.0), 1.0 - exp(-delta / 0.35))   # 脸红是慢慢漫上来的
			skin_mat.set_shader_parameter("flush", _flush)
			_pale = lerpf(_pale, clampf(float(p.get("pale", 0.0)), 0.0, 1.0), 1.0 - exp(-delta / 0.12))     # 脸色唰地就下来了
			skin_mat.set_shader_parameter("pale", _pale)
			skin_mat.set_shader_parameter("bold", lerpf(1.0, 2.2, muscles.far()))
			_weep(delta, clampf(float(p.get("tear", 0.0)), 0.0, 1.0))
			skin_mat.set_shader_parameter("head_x", ((j.head as Node3D).global_basis if is_inside_tree() else _fig_xf(j.head).basis).x.normalized())
		_near_t -= delta
		if _near_t <= 0.0:
			_near_t = 0.4
			var px := _head_px()
			if hair != null:
				hair.detail(px)
			muscles.fine = px > (90.0 if muscles.fine else 110.0)
			refine(px)
			muscles.loud = lerpf(1.6, 1.2, smoothstep(64.0, 120.0, px)) if px < 120.0 else lerpf(1.2, 1.0, smoothstep(120.0, 220.0, px))
		muscles.step(delta, p, _look, maxf(b, float(p.get("blink", 0.0))), sin(_t * 1.7 + _seed))
		for n: String in ["eye_l", "eye_r"]:
			if j.has(n):
				(j[n] as Node3D).rotation = muscles.eye_turn(1.0 if n == "eye_l" else -1.0)
				if not _eye_at.has(n):
					_eye_at[n] = (j[n] as Node3D).position
				(j[n] as Node3D).position = (_eye_at[n] as Vector3) - Vector3(0, 0, muscles.eye_back())
	if face_mat == null:
		return
	face_mat.set_shader_parameter("look", _look)
	face_mat.set_shader_parameter("blink", maxf(b, float(p.get("blink", 0.0))))
	var hb := (j.head as Node3D).global_basis if is_inside_tree() else _fig_xf(j.head).basis
	face_mat.set_shader_parameter("head_x", hb.x.normalized())
	face_mat.set_shader_parameter("head_z", hb.z.normalized())
	# 表情换得比身子快，但也不是一帧就换
	var k := 1.0 - exp(-delta * 13.0)
	for e: String in EXPR:
		var now := lerpf(float(_pose.get("e_" + e, p.get(e, 0.0))), float(p.get(e, 0.0)), 1.0 if e == "open" else k)
		_pose["e_" + e] = now
		face_mat.set_shader_parameter(e, now)


## 眼泪：先在眼眶里打转（高光晃、眼圈红），攒够了才掉；一滴走走停停淌到下巴，另一只眼晚一步。wet 是这会儿想哭几分
func _weep(delta: float, wet: float) -> void:
	if wet <= 0.0 and _wet <= 0.001:
		return
	_wet = lerpf(_wet, wet, 1.0 - exp(-delta / (0.9 if wet > _wet else 1.6)))
	if wet < 0.05 and _wet < 0.02:
		_wet = 0.0
		_drip = Vector2.ZERO
	for i in 2:
		if _drip[i] > 0.0:
			# 攒着、滑一段、停、再滑到底；到了下巴以后印子慢慢干，干了才掉下一滴
			var at := _drip[i]
			_drip[i] += delta * (0.10 if at < 0.07 else (0.85 if at < 0.42 else (0.14 if at < 0.50 else (0.95 if at < 1.0 else 0.24))))
			if _drip[i] > 2.3:
				_drip[i] = 0.0
		elif _wet > (0.62 if i == 0 else 0.78) and wet > 0.5:
			_drip[i] = 0.001
	skin_mat.set_shader_parameter("tear", _wet)
	skin_mat.set_shader_parameter("drip", _drip)
	if eye_mat != null:
		eye_mat.set_shader_parameter("tear", _wet)
		if eye_mat.next_pass is ShaderMaterial:      # 透过刘海又画的那一层
			(eye_mat.next_pass as ShaderMaterial).set_shader_parameter("tear", _wet)


# ======================================================================
# 姿势的底子
# ======================================================================

## 弯一段身子：腰、胸、脖子各分一点，脊柱是一条弧，不是一块板折一下。
func _bend(p: Dictionary, x: float, y := 0.0, z := 0.0, head := 0.4) -> void:
	_add(p, "spine", Vector3(x * 0.45, y * 0.4, z * 0.5))
	_add(p, "chest", Vector3(x * 0.55, y * 0.6, z * 0.5))
	_add(p, "neck", Vector3(x * head, y * 0.3, -z * 0.4))


## 心情写在身上。认一个人难不难过，先看头低没低，再看肩膀和胳膊，最后才轮到脸（docs/MOTION.md「心情」）：
## 低落：头垂着、肩膀往前往下塌、胸口收着；高兴：上身立起来，肩膀打开。走路的那几样（甩胳膊、颠不颠）在 _gait 里。
## 正演着情绪动作的不叠，那一出自己有脸；手上有活、两个人在闹的叠一半
func _feeling(p: Dictionary) -> void:
	if asleep or emote != "" or muscles == null:
		return
	var k := 0.45 if duet != "" else (0.6 if loop != "" else 1.0)
	var low := maxf(0.0, -felt) * k
	var high := maxf(0.0, felt) * k
	var sag := maxf(low, clampf(tired, 0.0, 1.0) * 0.65 * k)     # 累了身子也塌，脸上不难过
	if sag < 0.02 and high < 0.02:
		return
	_add(p, "chest", Vector3(0.10 * sag - 0.09 * high, 0.0, 0.0))
	_add(p, "neck", Vector3(0.09 * sag, 0.0, 0.0))
	_add(p, "head", Vector3(0.11 * sag - 0.02 * high, 0.0, -0.05 * high * dir * sin(phase * TAU) if walking else 0.0))
	for sg: float in [1.0, -1.0]:
		_add(p, "cl_l" if sg > 0.0 else "cl_r", Vector3(0.0, sg * (0.05 * high - 0.13 * sag), sg * (0.02 * high - 0.09 * sag)))
	var smile := float(p.get("smile", 0.0))
	smile = lerpf(smile, minf(smile, -0.45), low)
	p.smile = lerpf(smile, maxf(smile, 0.85), high * 0.8)
	p.happy = float(p.get("happy", 0.0)) * (1.0 - low) + 0.18 * high
	p.open = float(p.get("open", 0.0)) * (1.0 - 0.6 * low)
	p.smirk = float(p.get("smirk", 0.0)) * (1.0 - low)
	p.ache = maxf(float(p.get("ache", 0.0)), 0.75 * low)
	p.brow_up = lerpf(float(p.get("brow_up", 0.0)), 0.5, 0.5 * low) + 0.15 * high
	p.blink = maxf(float(p.get("blink", 0.0)), 0.14 * low + 0.24 * clampf(tired, 0.0, 1.0) * k)
	var eye: Vector2 = p.get("look", Vector2.ZERO)
	p.look = Vector2(eye.x * (1.0 - 0.6 * low), eye.y - 0.40 * low)


## 脸上走着的那一段盖上来。眼睛先到，头跟着转过去一截（弹簧自己会慢半拍）
func _regard(p: Dictionary) -> void:
	if regard.is_empty() or asleep or emote != "" or muscles == null:
		return
	Acting.Faces.put(p, regard.mix, regard.w, regard.dir, regard.body, regard.eyes)
	var to := float((regard.mix.look as Vector2).x) * float(regard.dir) * float(regard.turn) * float(regard.w) * float(regard.body)
	_add(p, "neck", Vector3(0.0, to * 0.55, 0.0))
	_add(p, "head", Vector3(0.0, to * 0.45, 0.0))


## 每个岁数平常怎么挺着：小孩挺肚子，少年含胸，青年直，中年往后坐，老人背弯、下巴往前送
func _carriage(p: Dictionary) -> void:
	var girl := _girl()
	match stage:
		"childhood":
			p.spine = Vector3(-0.07, 0, 0)
			p.chest = Vector3(0.03, 0, 0)
			p.neck = Vector3(0.03, 0, 0)
		"teen":
			p.spine = Vector3(-0.03, 0, 0) if girl else Vector3(-0.05, 0, 0)
			p.chest = Vector3(-0.02, 0, 0) if girl else Vector3(0.13, 0, 0)
			p.neck = Vector3(0.03, 0, 0) if girl else Vector3(-0.05, 0, 0)
		"young":
			p.spine = Vector3(-0.05, 0, 0) if girl else Vector3(-0.02, 0, 0)
			p.chest = Vector3(-0.04, 0, 0)
			p.neck = Vector3(0.05, 0, 0)
		"middle":
			p.spine = Vector3(-0.06, 0, 0)
			p.chest = Vector3(0.05, 0, 0) if girl else Vector3(0.09, 0, 0)
			p.neck = Vector3(0.0, 0, 0)
		"old":
			p.spine = Vector3(0.09, 0, 0)
			p.chest = Vector3(0.17, 0, 0)
			p.neck = Vector3(-0.17, 0, 0)
	if not _fit.is_empty():
		if stage == "old":
			# 底模的背自己就带驼，这里只添一半，不然弯成九十度的老太太
			for k: String in ["spine", "chest", "neck"]:
				p[k] = (p[k] as Vector3) * 0.5
		# 收下巴：脖子往后立，头反着转回来，眼睛还是平视；老人留一半，背本来就弯
		var tuck: float = float(_fit.tuck) * (0.5 if stage == "old" else 1.0)
		_add(p, "neck", Vector3(-tuck, 0, 0))
		_add(p, "head", Vector3(tuck * 0.90 - (0.02 if role == "qing" and stage == "young" else 0.0), 0, 0))
	# 喘气：胸口和锁骨一起起来，肩膀慢一点落下
	var rate := 2.3 if stage == "childhood" else (1.55 if stage == "old" else 1.8)
	var br := sin(_t * rate + _seed)
	_add(p, "chest", Vector3(-0.014 * br, 0, 0))
	_add(p, "neck", Vector3(0.008 * br, 0, 0))
	var up := 0.022 * (0.5 + 0.5 * sin(_t * rate + _seed - 0.5))
	p.cl_l = Vector3(0, 0, up)
	p.cl_r = Vector3(0, 0, -up)


## 站着：重心压在一条腿上（对立平衡）。w：+1 全在左腿，-1 全在右腿；home：哪条腿是站惯了的那条，另一只脚伸到前外侧。
## 胯顶向承重腿、那边高；肩膀反着斜；头再正回来，一身是一条 S。
func _stand(p: Dictionary, w: float, home := 1.0, wide := 1.0) -> void:
	var s := _spec
	var girl := _girl()
	var kid := stage == "childhood"
	var old := stage == "old"
	var hh: float = s.hip_half
	var big := 0.05 if kid else (0.035 if old else (0.125 if girl else 0.095))
	if stage == "middle":
		big *= 0.7
	var roll := w * big
	p.x = float(p.get("x", 0.0)) + w * hh * ((0.42 if role == "folk" and muscles != null else 0.16) if old else (0.16 if kid else 0.34))
	# 人站着重心落在脚踝前头、脚心上（unit_balance.gd 量的），不是压在脚后跟上往后倒
	p.z = float(p.get("z", 0.0)) + {"childhood": 0.022, "old": 0.0}.get(stage, 0.030) * height
	_add(p, "hips", Vector3(0.0, -w * 0.07, roll))
	_add(p, "spine", Vector3(0.0, w * 0.03, -roll * 0.95))
	_add(p, "chest", Vector3(0.0, w * 0.05, -roll * 0.75))
	_add(p, "neck", Vector3(0.0, 0.0, roll * 0.45))
	var feet := []
	for sg: float in [1.0, -1.0]:
		var foot := Vector3(sg * hh * (0.62 if kid else 0.72) * wide, 0, 0)
		var out := 0.20
		var heel := 0.0
		if kid or old:
			foot.x = sg * hh * (0.70 if kid else 0.80) * wide
			out = 0.10 if kid else 0.32
		elif sg == home:
			foot = Vector3(sg * hh * (0.26 if girl else 0.42) * wide, 0, -0.008 * height)
			out = 0.10 if girl else 0.18
		else:
			# 松的那条腿：往前、往外搁着，膝盖弯一点，脚尖往外撇
			foot = Vector3(sg * hh * (0.62 if girl else 0.98) * wide, 0, (0.052 if girl else 0.040) * height)
			out = 0.42 if girl else 0.38
			heel = 0.10 * absf(w) if girl else 0.0
		feet.append([sg, foot, heel, out])
	_plant(p, feet, 0.972 if old else (0.985 if kid else 0.996))


## 脚踩在地上，胯落到腿够得着的高度。feet：[[左右, 脚底在哪, 脚跟抬多少弧度, 脚尖往外撇多少], …]；drop 胯再往下蹲多少
func _plant(p: Dictionary, feet: Array, reach := 0.996, drop := 0.0) -> void:
	var s := _spec
	var L: float = s.thigh + s.shin
	var hb := Basis.from_euler(p.get("hips", Vector3.ZERO))
	var hgt := INF
	var at := []
	for f: Array in feet:
		var sg: float = f[0]
		var foot: Vector3 = f[1]
		var pv := _pivot(f[2], s.foot * 0.45, s.ankle, false)
		var a := Vector3(foot.x, s.ankle + foot.y + pv.y, foot.z + pv.x)
		var jt := hb * _leg_at(sg) + Vector3(float(p.get("x", 0.0)), 0, float(p.get("z", 0.0)))
		var r := L * reach
		var dx := a.x - jt.x
		var dz := a.z - jt.z
		hgt = minf(hgt, sqrt(maxf(r * r - dx * dx - dz * dz, 0.004)) + a.y - jt.y)
		at.append(a)
	p.y = minf(float(p.get("y", 0.0)), 0.0) + hgt - _hip_y - drop
	for i in feet.size():
		var f: Array = feet[i]
		var n := "l" if f[0] > 0.0 else "r"
		_leg_ik(p, n, f[0], at[i], f[2], f[3])
		p["ft_" + n] = Vector3(-float(f[2]), 0, 0)


## 往下沉一沉（米）：两条腿跟着弯，脚还在原地。姿势摆好以后再加的起伏都走这儿，光改 p.y 脚会陷进地里
func _dip(p: Dictionary, d: float) -> void:
	if d <= 0.0:
		return
	var a: float = _spec.thigh
	var b: float = _spec.shin
	p.y = float(p.y) - d
	for n: String in ["l", "r"]:
		var th: Vector3 = p.get("th_" + n, Vector3.ZERO)
		var kn: Vector3 = p.get("kn_" + n, Vector3.ZERO)
		var k := kn.x
		var reach := sqrt(a * a + b * b + 2.0 * a * b * cos(k)) - d
		var k2 := acos(clampf((reach * reach - a * a - b * b) / (2.0 * a * b), -1.0, 1.0))
		var h := atan2(b * sin(k), a + b * cos(k))
		var h2 := atan2(b * sin(k2), a + b * cos(k2))
		th.x -= h2 - h
		kn.x = k2
		p["th_" + n] = th
		p["kn_" + n] = kn
		p["an_" + n] = (p.get("an_" + n, Vector3.ZERO) as Vector3) - Vector3(k2 - k - (h2 - h), 0, 0)


## 头上的一点（v 以头半径为单位，头心起算）、胸前的一点（胸的坐标，米）、胯边的一点，都换到 root 坐标
func _on_head(v: Vector3) -> Vector3:
	var hc: Array = _spec.head_c
	var k: float = _skel.scale.x if _skel != null else 1.0
	return _rel(j.head) * (Vector3(hc[0], hc[1], hc[2]) * k + (v if _fit.is_empty() else Rig.on_head(v, bool(_fit.get("flat", false)))) * float(_spec.hr))


func _on_chest(v: Vector3) -> Vector3:
	return _rel(j.get("chest", j.spine)) * (v + (_fit.get("chest", Vector3.ZERO) as Vector3))


## 髋关节在胯骨上的位置
func _leg_at(sg: float) -> Vector3:
	return (j["th_l" if sg > 0.0 else "th_r"] as Node3D).position


## 对方身上的一点（part：chest、head、hips），换到我的 root 坐标
func _on_mate(part: String, v: Vector3) -> Vector3:
	var at: Vector3 = partner.call("_on_" + part, v)
	return (j.root as Node3D).global_transform.affine_inverse() * ((partner.j.root as Node3D).global_transform * at)


func _on_hips(v: Vector3) -> Vector3:
	return _rel(j.hips) * v


## 膝盖上：n 哪条腿，y 往上是大腿，z 往前是膝盖骨
func _on_knee(n: String, v: Vector3) -> Vector3:
	return _rel(j["kn_" + n]) * v


## 世界里相对脚下的一点（米）→ root 坐标
## 做事时朝哪：座位定了朝向就照座位
func _facing(y: float) -> float:
	return float(place.get("yaw", y))


func _here(p: Dictionary, v: Vector3) -> Vector3:
	return Basis(Vector3.UP, -float(p.get("yaw", 0.0))) * (v / maxf(scale.x, 0.01))


# ======================================================================
# 这一刻的姿势
# ======================================================================

## p 的键：关节名 → Vector3；x/y/z 胯的位移；yaw 朝向；ik_* 手（_hand 写）；grip_l/r 手型；EXPR 里的表情；look 视线；prop 手上拿什么
func _target_pose() -> Dictionary:
	if _seed == 0.0:
		_seed = 0.1 + float(role.length()) * 1.3 + float(stage.length()) * 0.7 + float(get_instance_id() % 97) * 0.05
	var p := {}
	var face_dir := _face_dir()
	_carriage(p)
	p.sh_l = Vector3(0.05, 0, 0.09)
	p.sh_r = Vector3(0.05, 0, -0.09)
	p.el_l = Vector3(-0.22, 0, 0)
	p.el_r = Vector3(-0.22, 0, 0)
	p.x = 0.0
	p.y = 0.0
	p.z = 0.0
	p.yaw = face_dir * deg_to_rad(28.0)
	p.smile = 0.5
	if asleep:
		_pose_sleep(p)
	elif walking and _runs:
		_pose_run(p, face_dir)
	elif walking:
		_pose_walk(p, face_dir)
	elif loop != "" and live != "" and muscles != null:
		_everyday().play(p, live, loop_t, face_dir)
		_alive(p, live)
	elif loop != "":
		p.yaw = _facing(face_dir * deg_to_rad(32.0))
		var own := _lively() and loop in MANNERED
		if own:
			_actor().manner(p, loop, _beat_t(), face_dir)
		_pose_loop(p, loop, face_dir)
		if own:
			_actor().manner_face(p, loop, _beat_t())
		if muscles != null:
			_alive(p, loop)
	elif emote != "":
		p.yaw = face_dir * deg_to_rad(38.0)
		if _can_act(emote):
			_act(p, emote, emote_t, face_dir)
		else:
			_pose_emote(p, emote, face_dir)
	elif duet != "" and _can_act("idle") and partner != null:
		_crisp = true
		_actor().duo.play(p, duet, duet_t, face_dir)
	elif _can_act("idle"):
		_act(p, "idle", _since, face_dir)
		if calm:
			p.smile = -0.32
			p.smirk = 0.0
	else:
		_pose_idle(p, face_dir)
	if walking and is_finite(heading):
		p.yaw = heading
	return p


## 手上有活的时候身子也是活的：胯、胸、头跟着真人的底子动，手还在原来要够的地方，脚踩着不挪
func _alive(p: Dictionary, what: String) -> void:
	if what in Life.OWN:
		return
	var row: Array = Life.WORK.get(what, Life.ANY)
	var some := 1.0 - 0.85 * clampf(float(p.get("squat", 0.0)), 0.0, 1.0)      # 蹲着：膝盖折紧了，胯没处挪
	if is_instance_valid(vs) or what == "chess" and stage != "old":
		some *= 0.4 if is_instance_valid(vs) else 0.55          # 两个人头挨着头、胳膊伸到头了：身子倒多了会撞上、够不着
	var feet := [_ankle_of(p, 1.0), _ankle_of(p, -1.0)]
	var roll := (p.get("hips", Vector3.ZERO) as Vector3).z
	_undertone(p, row[0], row[1], float(row[2]) * some, float(row[3]) * some * (0.5 if stage == "childhood" else 1.0), place.has("seat") or p.has("own_stool"))
	if stage != "childhood":
		_resettle(p, 4.5 if stage != "old" else 6.0, some * float(NUDGE.get(what, 1.6)), place.has("seat") or p.has("own_stool"))
	roll -= (p.hips as Vector3).z
	_keep_feet(p, feet, roll)


## 叠一层真人的动静：body、head 各几成。seated：屁股坐在凳子上，胯不挪、只略微歪一歪，动的是腰往上
func _undertone(p: Dictionary, a: String, b: String, body: float, head: float, seated := false, shift := 1.0) -> void:
	if _life == null:
		_life = Life.new()
	var r: PackedFloat32Array = _life.at(a, b, _life_t * 1.35, _seed)
	var m := _mirror
	var hips := body * (0.35 if seated else 1.0)
	if not seated:
		# 上身往哪边歪，胯就往另一边让一点，重心才留在脚底下
		p.x = float(p.get("x", 0.0)) + m * (r[0] / Life._tall * shift + r[4] * 0.14 + r[7] * 0.07) * body * height
		p.z = float(p.get("z", 0.0)) + (r[1] / Life._tall * shift - r[2] * 0.14 - r[5] * 0.07) * body * height
	_add(p, "hips", Vector3(r[2], m * r[3], m * r[4]) * hips)
	p.tip = r[2] * hips               # 胯前后歪的这一点，脚踝要找回来，不然脚尖扎进地里
	var chest := Vector3(r[5], m * r[6], m * r[7]) * body
	_add(p, "spine", chest * 0.5)
	_add(p, "chest", chest * 0.5)
	var top := Vector3(r[8], m * r[9], m * r[10]) * head
	_add(p, "neck", top * 0.45)
	_add(p, "head", top * 0.55)


## 做着这件事的时候身子挪多大。下棋胳膊伸到头了，挪大了手够不着棋子；闲坐着没有手上的事拴着
const NUDGE := {"chess": 0.7, "sit": 2.4}

## 隔几秒挪一下身子：真人站着、坐着从不匀速地晃，是停一会儿、挪一下、再停一会儿（大的二十来秒一回，小的一直有）。
## 胯先挪，胸晚一拍跟过去，垂着的胳膊再晚一点荡回来。every 平均多久一回，k 挪多大
func _resettle(p: Dictionary, every: float, k: float, seated := false) -> void:
	var q := _t / every + _seed * 2.3
	var i := floorf(q)
	var u := (q - i - 0.35 * _dice(i + 0.5)) * every      # 有时早有时晚
	var a := Vector3(_dice(i - 1.0), _dice(i + 40.0), _dice(i + 90.0)) * 2.0 - Vector3.ONE
	var b := Vector3(_dice(i), _dice(i + 41.0), _dice(i + 91.0)) * 2.0 - Vector3.ONE
	var way := Vector3(_mirror, _mirror, 1.0)      # 朝左朝右是镜像
	a *= way
	b *= way
	var low := a.lerp(b, smoothstep(0.0, 0.70, u)) * k
	var top := a.lerp(b, smoothstep(0.14, 1.05, u)) * k
	if seated:
		_add(p, "hips", Vector3(0.0, 0.0, 0.035 * low.x))
		_add(p, "spine", Vector3(0.045 * top.z, 0.05 * top.y, -0.075 * top.x))
	else:
		p.x = float(p.get("x", 0.0)) + 0.011 * low.x * height
		_add(p, "hips", Vector3(0.0, 0.02 * low.y, 0.020 * low.x))
		_add(p, "spine", Vector3(0.020 * top.z, 0.02 * top.y, -0.040 * top.x))
	_add(p, "chest", Vector3(0.025 * top.z, 0.05 * top.y, -0.030 * top.x))
	_add(p, "head", Vector3(-0.03 * top.z, -0.05 * top.y, 0.035 * top.x))
	var swing := (b.x - a.x) * k * sin(clampf((u - 0.15) / 1.5, 0.0, 1.0) * TAU) * (1.0 - smoothstep(0.4, 1.6, u))
	for n: String in ["l", "r"]:
		_add(p, "sh_" + n, Vector3(0.10 * absf(swing), 0.0, 0.05 * swing))


## 隔 every 秒换一个地方、换过去要半秒多的一个数，负一到一；n 是第几样，各换各的
func _now_and_then(every: float, n: float) -> float:
	var q := _t / every + _dice(n)
	var i := floorf(q)
	return (lerpf(_dice(i + n * 7.0), _dice(i + 1.0 + n * 7.0), smoothstep(0.0, 0.75, (q - i) * every)) - 0.5) * 2.0


## 第 i 回的一个数，0 到 1：同一个人同一回总是它
func _dice(i: float) -> float:
	return fposmod(sin(i * 12.9898 + _seed * 41.7) * 43758.5453, 1.0)


## 走路一步和一步不一样：腰往上叠一点真人的动静，胯和脚不碰（碰了脚就在地上滑）
func _unlike(p: Dictionary) -> void:
	if _life == null:
		_life = Life.new()
	var r: PackedFloat32Array = _life.at("wait2", "gangly", _life_t, _seed)
	var m := _mirror
	var chest := Vector3(r[5], m * r[6], m * r[7]) * 0.30
	if chest.x < 0.0:      # 站着能往后仰，走着不会：往后的那一半收小，不然有的人一走路上身就仰着
		chest.x *= 0.45
	_add(p, "spine", chest * 0.5)
	_add(p, "chest", chest * 0.5)
	_add(p, "head", Vector3(r[8], m * r[9], m * r[10]) * 0.12)
	for n: String in ["l", "r"]:
		_add(p, "sh_" + n, Vector3((r[5] if n == "l" else r[10]) * 0.35, 0, 0))


## 照姿势 p 算脚踝在哪（root 坐标），和它的俯仰
func _ankle_of(p: Dictionary, sg: float) -> Vector3:
	var n := "l" if sg > 0.0 else "r"
	var hb := Basis.from_euler(p.get("hips", Vector3.ZERO))
	var hip := Vector3(float(p.get("x", 0.0)), _hip_y + float(p.get("y", 0.0)), float(p.get("z", 0.0)))
	var th := hb * Basis.from_euler(p.get("th_" + n, Vector3.ZERO))
	return hip + hb * _leg_at(sg) + th * Vector3(0, -float(_spec.thigh), 0) + th * Basis.from_euler(p.get("kn_" + n, Vector3.ZERO)) * Vector3(0, -float(_spec.shin), 0)


## 胯挪过、歪过以后，两只脚还踩回原来的地方：够不着就把胯落低一点
func _keep_feet(p: Dictionary, feet: Array, roll: float) -> void:
	var hb := Basis.from_euler(p.get("hips", Vector3.ZERO))
	var most: float = (float(_spec.thigh) + float(_spec.shin)) * 0.997
	var drop := 0.0
	for i in 2:
		var jt := Vector3(float(p.x), _hip_y + float(p.y), float(p.z)) + hb * _leg_at(1.0 - 2.0 * i)
		var d: Vector3 = jt - (feet[i] as Vector3)
		drop = maxf(drop, d.y - sqrt(maxf(most * most - d.x * d.x - d.z * d.z, 0.0)))
	p.y = float(p.y) - drop
	for i in 2:
		var sg := 1.0 - 2.0 * i
		var n := "l" if i == 0 else "r"
		var th: Vector3 = p.get("th_" + n, Vector3.ZERO)
		var kn: Vector3 = p.get("kn_" + n, Vector3.ZERO)
		var an: Vector3 = p.get("an_" + n, Vector3.ZERO)
		var hp: Vector3 = p.get("hips", Vector3.ZERO)
		_leg_ik(p, n, sg, feet[i], 0.0, sg * (th.y + hp.y))
		var to: Vector3 = p["th_" + n]
		p["an_" + n] = an + Vector3(th.x + kn.x - to.x - (p["kn_" + n] as Vector3).x - float(p.tip), 0.0, th.z - to.z + roll)


func _everyday() -> RefCounted:
	if _daily == null:
		_daily = Daily.new(self)
	return _daily


func _face_dir() -> int:
	return face_to if face_to != 0 and not walking else dir


## 这一段有没有排好的表演。只给新底模用：旧模型没有五根手指，脸也不会这么动
func _can_act(what: String) -> bool:
	return muscles != null and umbrella_side == 0 and not umbrella and Acting.knows(role, stage, what)


func _act(p: Dictionary, what: String, t: float, face_dir: int) -> void:
	_crisp = true
	# 演给镜头看的，脸要朝着人：面对面时才侧过去
	p.yaw = face_dir * deg_to_rad(36.0 if face_to != 0 else 24.0)
	_actor().play(p, what, t, face_dir)


func _actor() -> Acting:
	if _acting == null:
		var by: GDScript = {"childhood": ActingChild, "teen": ActingTeen, "middle": ActingMiddle, "old": ActingOld}.get(stage, Acting)
		_acting = by.new(self)
	return _acting


## 手上有活、上身还能带点性格的那些。蹦、踢、做操、唱歌本来就满身是动作，不掺
const MANNERED := ["busy", "cook", "wash", "fix", "brush", "sweep", "chalk", "carry", "gaze", "sit", "type", "knit", "eat", "read", "write", "chess", "fish", "fan", "camera", "flyer"]


## 踩砖缝的时候身子往哪边歪
func _tipsy(a: float) -> float:
	return 0.10 * sin(a - 0.6) + 0.20 * sin(_t * 1.7 + _seed) * _beat(fmod(_t + _seed, 4.6), 1.6, 2.1, 2.9, 3.5)


## 起步那一下（预备姿势调整 APA）：0.1 秒里胯挪到支撑腿上、身子沉一点往前探，另一只脚才离地；一步走完就没了。
## 返回 [胯往左挪多少（身高的几分之几）, 左脚还踩着几成, 右脚还踩着几成, 这一下有多重]
func _set_off() -> Array:
	if _off > 0.45:
		return [0.0, 0.0, 0.0, 0.0]
	var e := smoothstep(0.0, 0.10, _off) * (1.0 - smoothstep(0.14, 0.42, _off))
	var stay := 1.0 - smoothstep(0.03, 0.12, _off)
	return [(0.016 if _off_left else -0.016) * e, 0.0 if _off_left else stay, stay if _off_left else 0.0, e]


## 走路。contact：脚跟着地，两腿撑到最开；down：膝盖接住，身子最低；passing：一条腿撑直，另一条折着过去；up：前脚掌蹬起，身子最高。
## 胯和肩反着拧；胳膊慢半拍，手腕再慢半拍；头稳着。
func _pose_walk(p: Dictionary, face_dir: int) -> void:
	var s := _spec
	var g := _gait()
	var old := stage == "old"
	var L: float = s.thigh + s.shin
	p.yaw = face_dir * deg_to_rad(60.0)
	# 人侧着六十度走，脚在自己的前后方向上只有 sin60 落在街的方向上：步子放大到 1/sin60，镜头里看脚才是踩住的
	var C := _stride_len() / (1.0 if is_finite(heading) else sin(absf(float(p.yaw))))
	var a := phase * TAU
	var sway := sin(a - TAU * 0.05)
	var off := _set_off()
	p.x = (float(g.sway) * sway + float(off[0])) * height
	p.z = float(g.ahead) * height   # 身子走在脚前头：后腿蹬得出去，大腿才往后伸得开；不然像坐着走
	var roll := float(g.roll) * sway
	var yw := -float(g.pyaw) * cos(a)
	p.hips = Vector3(float(g.tuck), yw, roll)
	var hb := Basis.from_euler(p.hips)
	var feet := []
	var reach := L * float(g.reach)
	var h := L
	var dip := 0.0
	for i in 2:
		var sg := 1.0 if i == 0 else -1.0
		var u := fmod(phase + 0.5 * float(i), 1.0)
		var f := _foot_track(u, C, g) * Vector3(1.0, 1.0 - float(off[1 + i]), 1.0 - float(off[1 + i]))
		var fx: float = _leg_at(sg).x * float(g.width)
		var jt := hb * _leg_at(sg) + Vector3(float(p.x), 0, 0)
		var dx: float = fx - jt.x
		h = minf(h, sqrt(maxf(reach * reach - pow(f.x - float(p.z), 2.0) - dx * dx, 0.01)) + f.y - jt.y)
		var t := u / float(g.duty)
		if t < 0.42:
			dip = maxf(dip, sin(PI * t / 0.42))
		feet.append(Vector4(fx, f.x, f.y, f.z))
		# 前脚掌：蹬地时脚跟抬起、脚趾还贴着地；离地后放松；着地前翘一点
		var toe := 0.0
		if u < float(g.duty):
			toe = -maxf(f.z, 0.0)
		else:
			var t2 := (u - float(g.duty)) / (1.0 - float(g.duty))
			toe = lerpf(-float(g.toe), 0.0, smoothstep(0.0, 0.3, t2)) - 0.16 * smoothstep(0.55, 1.0, t2)
		p["ft_l" if i == 0 else "ft_r"] = Vector3(toe, 0, 0)
	# 腿一直绷到底的话，身子会照圆弧上下颠七八厘米；真人在最高的地方膝盖松一点，把它削平到五厘米上下
	var low := _walk_low(C, g, reach)
	h = low + (h - low) * float(g.bounce)
	h -= (dip * float(g.dip) + 0.012 * float(off[3])) * L
	p.y = h - L
	for i in 2:
		var f: Vector4 = feet[i]
		_leg_ik(p, "l" if i == 0 else "r", 1.0 if i == 0 else -1.0, Vector3(f.x, s.ankle + f.z, f.y), f.w, float(g.toe_out))
	# 上身：胸反着胯拧、反着歪；落地那一下胸往前沉一点、慢一拍
	var lean := float(g.lean) + 0.09 * float(off[3]) + (0.016 if stage in ["young", "middle"] else 0.0)      # 青壮年上身略往前送：真人走路躯干前倾两三度，往后仰过两度半就像腆着肚子
	var tw := (float(g.shoulder) + float(g.pyaw)) * cos(a - TAU * 0.02)
	_add(p, "spine", Vector3(lean * 0.5 - float(g.tuck), tw * 0.35, -roll * 0.65))
	_add(p, "chest", Vector3(lean * 0.5 + 0.022 * cos(2.0 * a - 1.0), tw * 0.65, -roll * 0.75))
	_add(p, "neck", Vector3(-lean * 0.55 - 0.02 * cos(2.0 * a - 1.7), -(tw + yw) * 0.8 - face_dir * 0.42, roll * 0.35))
	var arm := float(g.arm)
	var carry: String = str(g.arms)
	for i in 2:
		var n := "l" if i == 0 else "r"
		var sg := 1.0 if i == 0 else -1.0
		var ai := a + PI * float(i)
		var sw := cos(ai - TAU * 0.04)   # +1 在身后
		var fwd := maxf(0.0, -sw)
		p["sh_" + n] = Vector3(arm * sw * (1.0 if sw > 0.0 else 0.85) + float(g.arm_back), -sg * 0.20 * fwd, sg * (float(g.arm_out) - 0.05 * fwd) + roll * 0.4)
		p["el_" + n] = Vector3(-(float(g.el0) + float(g.el1) * (0.5 - 0.5 * cos(ai - TAU * 0.10))), 0, 0)
		# 手腕拖在后头：往前甩时手往后垂，往后甩时手往前折
		p["hand_" + n] = Vector3(-0.06 - 0.24 * sin(ai - TAU * 0.10), -sg * 0.30, sg * 0.06)
		_add(p, "cl_" + n, Vector3(0, sg * 0.10 * sw * arm / 0.4, 0))
		if carry == "pockets" or (carry == "pocket" and sg < 0.0):
			_pocket(p, sg)
		elif carry == "behind":
			_behind(p, sg)
		elif carry == "nape":
			var up := 0.03 * float(sg < 0.0)
			_hand(p, sg, _on_head(Vector3(sg * 0.26, 0.02 + up * 4.0, -1.02 - up)), Vector3(-sg * 0.90, 0.34, -0.10), Vector3(-sg * 0.1, 0.0, 1.0), Vector3(sg, 0.30, -0.15), "palm", "drape")
			_add(p, "cl_" + n, Vector3(0, sg * 0.10, sg * 0.22))
		elif carry == "beam":
			# 踩着砖缝走：两只胳膊张开，一边高一边低地找平衡，每隔一阵歪大一点再扳回来
			var tip := _tipsy(a)
			p["sh_" + n] = Vector3(0.06, 0, sg * 1.18 - 0.9 * tip)
			p["el_" + n] = Vector3(-0.22, 0, 0)
			p["hand_" + n] = Vector3(0, -sg * 0.5, sg * 0.42)
			p["grip_" + n] = "flat"
	if carry == "beam":
		var tip := _tipsy(a)
		_add(p, "spine", Vector3(0, 0, tip * 0.35))
		_add(p, "chest", Vector3(0, 0, tip * 0.45))
		_add(p, "head", Vector3(0.16, 0, -tip * 0.5))
	elif carry == "nape":
		_add(p, "chest", Vector3(-0.10, 0, 0))
	if carry == "swing" and stage == "childhood":
		p.grip_l = "relax"
	# 心情、累、天气压在身上的那一层（walks3d.gd 的 pose）：冷了耸肩，低落了驼着
	for n: String in _gait_pose:
		var v := float(_gait_pose[n])
		if n == "cl":
			_add(p, "cl_l", Vector3(0, 0, v))
			_add(p, "cl_r", Vector3(0, 0, -v))
		else:
			_add(p, n, Vector3(v, 0, 0))
	if muscles != null and carry != "beam":
		_unlike(p)
	if _styled():
		_walk_style(p, a, roll, face_dir)
		_walk_with(p)
		return
	if muscles != null and role != "folk":
		_walk_age(p, a, roll, face_dir)
		_walk_with(p)
		return
	# 边走边看：大半时候看前头，偶尔朝镜头这边瞟
	p.look = Vector2(face_dir * 0.35, -0.05) if sin(_t * 0.7 + _seed) > -0.3 else Vector2(-face_dir * 0.2, 0.0)
	p.smile = 0.45 if stage == "childhood" else 0.25
	if stage == "childhood":
		p.brow_up = 0.2


## 两个人挨着走：隔几步扭头看对方一眼，看着就笑一下。他要是落在后头，就不拧着脖子看了
func _walk_with(p: Dictionary) -> void:
	if not mate.is_finite() or not is_inside_tree():
		return
	var to := (global_transform.affine_inverse() * mate).rotated(Vector3.UP, -_yaw)
	var ang := atan2(to.x, to.z)
	if absf(ang) > 2.0:
		return
	var u := fmod(_t + _seed * 1.3, 6.4)
	var eye := _beat(u, 1.5, 1.65, 3.7, 3.85)
	var on := _beat(u, 1.6, 2.0, 3.8, 4.3) * clampf(1.0 + felt * 1.2, 0.0, 1.0)      # 难受的人顾不上看
	ang = clampf(ang, -1.15, 1.15)
	_add(p, "chest", Vector3(0.0, ang * 0.10 * on, 0.0))
	_add(p, "neck", Vector3(0.0, ang * 0.34 * on, 0.0))
	_add(p, "head", Vector3(0.0, ang * 0.34 * on, 0.0))
	p.look = (p.get("look", Vector2.ZERO) as Vector2).lerp(Vector2(signf(ang) * 0.45, 0.02), eye * clampf(1.0 + felt * 1.2, 0.0, 1.0))
	p.smile = float(p.get("smile", 0.0)) + 0.30 * on


## 有自己那套表演、手上有活时也带着性格的：两位主角。小孩干活是全身都在动，不叠这一层
func _lively() -> bool:
	return muscles != null and role != "folk" and stage != "childhood"


## 走路也带性格的：青年和少年。中年、老年的步子本来就是照岁数写的（_gait）
func _styled() -> bool:
	return muscles != null and stage in ["young", "teen"] and role != "folk"


## 走路里的性格，叠在步子上头：阿蘅抬着下巴、手腕拖在后头；小满含着胸、低一点头，肩膀跟着步子左右晃。
## 两个人都看着前头的路，几秒钟朝镜头这边瞟一眼：眼睛先走，头才跟
func _walk_style(p: Dictionary, a: float, roll: float, face_dir: int) -> void:
	var beat := cos(2.0 * a - 1.2)   # 每落一脚沉一下，比脚慢半拍
	var u := fmod(_t + _seed, 6.5)
	var eye := _beat(u, 3.6, 3.7, 5.2, 5.3)
	var head := _beat(u, 3.72, 4.0, 5.25, 5.6)
	if roams:      # 四面走：没有固定的镜头可瞟，头往哪看归 gaze3d.gd
		eye = 0.0
		head = 0.0
	if _girl():
		_add(p, "chest", Vector3(-0.03, 0, 0))
		_add(p, "neck", Vector3(-0.02, 0, -roll * 0.25))
		_add(p, "head", Vector3(-0.03 - 0.025 * beat, -face_dir * 0.28 * head, -roll * 0.55 - 0.07 * face_dir * head))
		for n: String in ["l", "r"]:
			var sg := 1.0 if n == "l" else -1.0
			var ai := a + (0.0 if n == "l" else PI)
			p["hand_" + n] = Vector3(0.04 + 0.26 * sin(ai - TAU * 0.13), -sg * 0.35, sg * (0.16 + 0.22 * cos(ai - TAU * 0.16)))
			p["grip_" + n] = "soft"
		p.smile = 0.42 + 0.25 * head
		p.brow_up = 0.15 + 0.35 * head
	else:
		# 插着兜就松松垮垮地含着胸；甩开胳膊走，身子是立起来的
		var slack := 0.35 if _carry in ["swing", "nape"] else 1.0
		_add(p, "spine", Vector3(-0.05 * slack - (1.0 - slack) * 0.03, 0, 0))
		_add(p, "chest", Vector3(0.17 * slack + 0.020 * beat, 0, roll * 1.1))
		_add(p, "neck", Vector3(0.05 * slack, 0, -roll * 0.5))
		_add(p, "head", Vector3(0.05 - 0.020 * beat, -face_dir * 0.30 * head, -roll * 0.5 - 0.06 * face_dir * head))
		for n: String in ["l", "r"]:
			var sg := 1.0 if n == "l" else -1.0
			_add(p, "cl_" + n, Vector3(0, -sg * 0.10, sg * (0.05 + 0.05 * sin(a + (0.0 if n == "l" else PI)))))
		p.smile = 0.06 + 0.12 * head
		p.squint = 0.12
		p.smirk = 0.35 * head * face_dir
	p.look = Vector2(face_dir * lerpf(0.06, -0.55, eye), -0.03)


## 另外三个岁数走路里的性格。脚步照 _gait 写的来，这里只管上身、手和脸：
## 童年阿蘅翘着两只手、脑袋一步一点；童年小满揪着书包带，另一只胳膊甩得老高；
## 中年阿蘅一只手揣兜、下巴抬着；中年小满两手揣兜、肩膀一边一下；老年两个人慢慢看景，时不时扭头看看身边那位
func _walk_age(p: Dictionary, a: float, roll: float, face_dir: int) -> void:
	var beat := cos(2.0 * a - 1.2)
	var u := fmod(_t + _seed, 5.0 if stage == "childhood" else 7.5)
	var eye := _beat(u, 2.6, 2.7, 4.2, 4.3)
	var head := _beat(u, 2.75, 3.1, 4.3, 4.8)
	var girl := _girl()
	match stage:
		"childhood":
			_add(p, "head", Vector3(-0.05 - 0.060 * beat, -face_dir * 0.34 * head, -roll * 0.7 - 0.08 * face_dir * head))
			if girl and _carry == "penguin":
				# 企鹅手：胳膊往下伸、手掌往外翘
				_add(p, "chest", Vector3(-0.04, 0, 0))
				for n: String in ["l", "r"]:
					var sg := 1.0 if n == "l" else -1.0
					var ai := a + (0.0 if n == "l" else PI)
					p["el_" + n] = Vector3(-(0.22 + 0.24 * (0.5 - 0.5 * cos(ai - TAU * 0.10))), 0, 0)
					p["hand_" + n] = Vector3(0.10 + 0.14 * sin(ai - TAU * 0.13), -sg * 0.7, sg * (0.62 + 0.18 * beat))
					p["grip_" + n] = "flat"
					_add(p, "sh_" + n, Vector3(0, 0, sg * 0.10))
			elif _carry == "strap":
				var hip: float = _spec.hip_half
				_hand(p, 1.0, _on_chest(Vector3(hip * 0.02, float(_spec.torso) * 0.17, hip * 0.96)), Vector3(-0.75, 0.62, 0.1), Vector3(0.1, 0.0, -1.0), Vector3(1.0, -0.9, 0.0), "grip", "fist")
				_add(p, "chest", Vector3(-0.04, 0, roll * 0.6))
				p.grip_r = "fist"
			p.smile = 0.50 + 0.30 * head
			p.open = 0.12 * head
			p.brow_up = 0.25 + 0.35 * head
		"middle":
			if girl:
				_add(p, "chest", Vector3(-0.05, 0, 0))
				p["hand_l"] = Vector3(0.02 + 0.20 * sin(a - TAU * 0.13), -0.35, 0.12)
				p.grip_l = "soft"
			else:
				_add(p, "chest", Vector3(0.06, 0, roll * 0.9))
			_add(p, "head", Vector3((-0.03 if girl else 0.02) - 0.018 * beat, -face_dir * 0.26 * head, -roll * 0.5 - 0.05 * face_dir * head))
			p.smile = (0.32 if girl else 0.16) + 0.25 * head
			p.brow_up = 0.10 + 0.25 * head
		_:
			# 上身跟着脚往两边挪一点，不颠；看人时是连肩膀一起转过去的
			_add(p, "spine", Vector3(0, 0, roll * 0.5))
			_add(p, "chest", Vector3(0, -face_dir * 0.12 * head, 0))
			_add(p, "head", Vector3(-0.07 + 0.012 * beat, -face_dir * 0.24 * head, -0.05 * face_dir * head))
			if girl:
				# 身子往前探着，胳膊得往回收一点，不然两只手都吊在身前
				for n: String in ["l", "r"]:
					_add(p, "sh_" + n, Vector3(0.20, 0, 0))
					_add(p, "el_" + n, Vector3(0.14, 0, 0))
					p["grip_" + n] = "soft"
			p.smile = 0.30 + 0.30 * head
			p.happy = 0.20 * head
			p.brow_up = 0.15 + 0.20 * head
	p.look = Vector2(face_dir * lerpf(0.08, -0.50, eye), -0.03)


## 手插兜：手腕收进兜口，肘往后外撇，肩膀就松了。兜里的手是攥着的，指头伸着会从前襟里露出来
func _pocket(p: Dictionary, sg: float) -> void:
	var s := _spec
	var hip: float = s.hip_half
	_hand(p, sg, _on_hips(Vector3(sg * hip * 0.88, 0.012 * height, hip * 0.24)), Vector3(-sg * 0.28, -1.0, -0.02), Vector3(-sg, 0.0, -0.1), Vector3(sg * 0.75, -0.1, -1.0), "wrist", "hold")


## 背着手：一只手攥着另一只的手腕，搁在后腰
func _behind(p: Dictionary, sg: float) -> void:
	var s := _spec
	var hip: float = s.hip_half
	var back := -(hip * 0.98 + 0.022 * height)
	if sg > 0.0:
		_hand(p, sg, _on_hips(Vector3(-0.012 * height, 0.075 * height, back)), Vector3(-0.9, -0.42, -0.1), Vector3(0.1, 0.2, -1.0), Vector3(1.0, 0.15, -0.55), "palm", "drape")
	else:
		_hand(p, sg, _on_hips(Vector3(0.020 * height, 0.060 * height, back - 0.012 * height)), Vector3(0.92, -0.30, 0.0), Vector3(-0.1, 0.1, 1.0), Vector3(-1.0, 0.15, -0.55), "palm", "hold")


# ----------------------------------------------------------------------
# 站着
# ----------------------------------------------------------------------

## 每个人站着的架子（街坊看 look.stance，没写就按身段、按人挑一个）
const STANCE := {
	"qing_childhood": "strap", "mei_childhood": "behind", "qing_teen": "pockets", "mei_teen": "clasp_back", "qing_young": "pocket",
	"mei_young": "hip", "qing_middle": "pockets", "mei_middle": "elbow", "qing_old": "behind", "mei_old": "clasp",
}
const FOLK_STANCE := {
	"folk_man": ["pockets", "arms", "pocket"], "folk_worker": ["hip2", "arms", "hang", "pocket"], "folk_uncle": ["behind", "arms", "hip2"], "folk_woman": ["elbow", "clasp", "hip"],
	"folk_aunt": ["hip2", "clasp", "arms"], "folk_granny": ["clasp", "muff", "behind"], "folk_grandpa": ["behind", "muff"], "folk_boy": ["hang", "pockets", "hip2"], "folk_girl": ["behind", "clasp", "hang"],
}


func _stance_kind() -> String:
	var kind := str(look.get("stance", STANCE.get("%s_%s" % [role, stage], "")))
	if kind == "" and look.has("model"):
		var row: Array = FOLK_STANCE.get(str(look.model).get_slice("@", 0), ["hang"])
		kind = row[int(_seed * 100.0) % row.size()]
	return kind if kind != "" else "hang"


func _pose_idle(p: Dictionary, face_dir: int) -> void:
	var kid := stage == "childhood"
	var girl := _girl()
	var quiet := role == "qing" and stage in ["teen", "young"]
	# 站惯了的那条腿：离镜头远的那条，松的那条腿就在前头，看得见膝盖弯着
	var home := float(-face_dir)
	var w := home * (0.86 + 0.14 * sin(_t * 0.5 + _seed))
	if kid:
		# 小孩站不住：两条腿倒来倒去，还踮脚
		w = home * clampf(sin(_t * 0.8 + _seed) * 1.7, -1.0, 1.0)
		w *= 1.5 - 0.5 * w * w
	elif stage == "old" and muscles != null and role == "folk":   # 老街坊：八九秒倒一次腿，慢慢挪过去，站一会儿再挪回来
		w = 0.72 * home * (1.0 - 2.0 * smoothstep(-0.55, 0.55, sin(_t * 0.36 + _seed * 3.0)))
	elif stage == "old":
		w = 0.5 * sin(_t * 0.33 + _seed)
	else:
		# 站久了松一下，再压回去
		w *= 1.0 - 0.55 * smoothstep(0.80, 0.97, sin(_t * 0.27 + _seed * 2.0))
		if muscles != null and role == "folk":   # 街坊换腿：十几秒倒一次，慢慢倒过去，歇一阵再倒回来
			w *= 1.0 - 1.7 * smoothstep(0.25, 0.75, sin(_t * 0.42 + _seed * 3.0))
	p.smile = 0.08 if quiet else (0.42 if kid or girl else 0.25)
	if muscles != null and role == "folk":
		p.smile = 0.55          # 街坊的眉眼平白看着发苦，见人带三分笑
	if calm:
		p.smile = -0.32
	_stance(p, _stance_kind(), w)
	_stand(p, w, home)
	_add(p, "neck", Vector3(0.0, -face_dir * 0.20, 0.0))
	if muscles != null and not kid:
		# 头不正对着看的那一处，偏开七八度，眼睛再看回来：正脸正眼像证件照
		_aside = 0.13 * signf(sin(_t * 0.23 + _seed * 1.7))
		_add(p, "head", Vector3(0.0, _aside, 0.03 * signf(_aside)))
	_fidget(p, w)
	if muscles != null and role == "folk":      # 街坊也喘气、也漂着重心、也东张西望，和两个主角一个做法
		_actor()._sway(p)
		_actor()._peer(p, -1.0, face_dir)


func _stance(p: Dictionary, kind: String, w: float) -> void:
	var s := _spec
	var hip: float = s.hip_half
	var H := height
	var tor: float = s.torso
	match kind:
		"pocket":
			_pocket(p, -1.0)
			_hang(p, 1.0, w)
		"pockets":
			_pocket(p, 1.0)
			_pocket(p, -1.0)
			_add(p, "cl_l", Vector3(0, 0, 0.06))
			_add(p, "cl_r", Vector3(0, 0, -0.06))
			_add(p, "neck", Vector3(0.0, 0.0, 0.05))
		"hip", "hip2":
			# 叉腰：虎口卡在胯骨上头，手指朝前，肘往外撑，三角形的空要看得见
			for sg: float in ([-1.0] if kind == "hip" else [-1.0, 1.0]):
				_hand(p, sg, _on_hips(Vector3(sg * (hip * 1.06 + 0.004), 0.072 * H, hip * 0.10)), Vector3(-sg * 0.35, -0.42, 0.85), Vector3(-sg, -0.25, -0.2), Vector3(sg * 1.0, 0.0, -0.45), "palm", "drape")
			if kind == "hip":
				_hang(p, 1.0, w)
		"behind":
			_behind(p, 1.0)
			_behind(p, -1.0)
			_add(p, "chest", Vector3(-0.04, 0, 0))
		"clasp_back":
			# 女孩把手背在身后拎着，身子跟着晃
			for sg: float in [1.0, -1.0]:
				_hand(p, sg, _on_hips(Vector3(sg * 0.012 * H, -0.030 * H, -(hip * 1.0 + 0.030 * H))), Vector3(-sg * 0.45, -0.85, 0.05), Vector3(-sg * 0.3, 0.1, -1.0), Vector3(sg * 0.8, 0.0, -0.8), "palm", "hold")
			_add(p, "chest", Vector3(-0.05, 0.06 * sin(_t * 1.1), 0))
		"clasp":
			# 两手在身前搭着，一只盖着另一只
			for sg: float in [1.0, -1.0]:
				_hand(p, sg, _on_hips(Vector3(sg * 0.010 * H, 0.035 * H if sg < 0.0 else 0.050 * H, hip * 1.0 + 0.046 * H + (0.010 * H if sg < 0.0 else 0.0))), Vector3(-sg * 0.90, -0.42, 0.10), Vector3(0.0, 0.15, -1.0), Vector3(sg * 1.0, -0.2, -0.45), "palm", "drape")
		"muff":
			# 揣着手：两只手对着塞进袖筒里
			for sg: float in [1.0, -1.0]:
				_hand(p, sg, _on_hips(Vector3(sg * 0.030 * H, 0.115 * H + sg * 0.006 * H, hip * 1.0 + 0.062 * H)), Vector3(-sg * 1.0, 0.08, 0.05), Vector3(0.0, 0.0, -1.0), Vector3(sg * 1.0, -0.6, -0.1), "wrist", "fist")
			_add(p, "cl_l", Vector3(0, 0.05, 0.08))
			_add(p, "cl_r", Vector3(0, -0.05, -0.08))
			_add(p, "chest", Vector3(0.05, 0, 0))
		"elbow":
			# 一只手垂着，另一只横过来搭着这边的胳膊肘
			_hang(p, 1.0, w)
			_hand(p, -1.0, _on_chest(Vector3(hip * 1.12, -tor * 0.12, hip * 0.62)), Vector3(0.95, 0.10, -0.30), Vector3(0.25, 0.0, -1.0), Vector3(-1.0, -0.65, 0.1), "palm", "drape")
		"strap":
			# 揪着书包带
			_hand(p, 1.0, _on_chest(Vector3(hip * 0.30, tor * 0.14, hip * 0.92)), Vector3(-0.75, 0.62, 0.1), Vector3(0.1, 0.0, -1.0), Vector3(1.0, -0.9, 0.0), "grip", "fist")
			_hang(p, -1.0, w)
		"arms":
			# 抱着胳膊：一只手塞在腋下，一只手搭在外头
			_hand(p, -1.0, _on_chest(Vector3(hip * 0.72, tor * 0.02, hip * 0.92)), Vector3(0.90, 0.32, -0.25), Vector3(0.2, -0.1, -1.0), Vector3(-1.0, -0.9, 0.35), "palm", "drape")
			_hand(p, 1.0, _on_chest(Vector3(-hip * 0.62, tor * 0.05, hip * 0.62)), Vector3(-0.95, 0.15, -0.35), Vector3(0.0, 0.1, -1.0), Vector3(1.0, -0.9, 0.35), "palm", "flat")
			_add(p, "spine", Vector3(-0.04, 0, 0))
		_:
			_hang(p, 1.0, w)
			_hang(p, -1.0, w)


## 胳膊垂着：不是一根棍。上臂贴着身子略往后，前臂往前弯，手心朝着大腿，承重那边的胳膊离身子近
func _hang(p: Dictionary, sg: float, w: float) -> void:
	var n := "l" if sg > 0.0 else "r"
	var girl := _girl()
	var kid := stage == "childhood"
	var old := stage == "old"
	var br := sin(_t * 1.8 + _seed)
	var swing := dir * sin(_t * 1.6 + _seed) * 0.10 if kid else 0.0   # 朝左朝右是镜像，甩的那只手也要换
	# 穿裙子的胳膊往外让一点，手搁在裙摆外头
	var skirt := 0.11 if girl and (stage in ["childhood", "teen"] or str(look.get("model", "")).get_slice("@", 0) == "folk_woman") else 0.0
	if role == "mei" and stage == "young":
		skirt = 0.075   # 阔腿裤比胯还宽，胳膊不让开手就陷进裤子里
	p["sh_" + n] = Vector3(0.09 + swing * sg - (0.10 if old else 0.0), sg * 0.10, sg * ((0.11 if kid else (0.075 if girl else 0.105)) + skirt + 0.03 * w * sg + br * 0.006))
	p["el_" + n] = Vector3(-(0.50 if old else (0.40 if girl else 0.32)) - 0.05 * w * sg, 0, -sg * 0.06)
	p["hand_" + n] = Vector3(-0.10, -sg * (0.20 if girl else 0.42), -sg * 0.05)


## 站久了的小动作，十来秒一次：小孩踮脚，少年挠后脖颈，姑娘别头发，青年看表，中年揉腰，老人捶腿
func _fidget(p: Dictionary, _w: float) -> void:
	if muscles != null and role == "folk":
		_folk_habit(p)
		return
	var T := 12.5
	var t := fmod(_t + _seed * 3.7, T)
	var e := smoothstep(0.0, 0.55, t) * (1.0 - smoothstep(2.3, 3.0, t))
	if stage == "childhood":
		var up := pow(maxf(0.0, sin(_t * 1.9 + _seed)), 3.0) * smoothstep(0.2, 0.8, sin(_t * 0.4 + _seed))
		if up > 0.02:
			var hh: float = _spec.hip_half
			p.y = 0.0
			_plant(p, [[1.0, Vector3(hh * 0.7, 0, 0), up * 0.5, 0.1], [-1.0, Vector3(-hh * 0.7, 0, 0), up * 0.5, 0.1]], 0.99)
		return
	if e < 0.01 or umbrella_side != 0 or umbrella:
		return
	var H := height
	var sg := 1.0
	var key := "w_l"
	match stage:
		"teen", "young":
			if _girl():
				# 把头发别到耳后
				var go := smoothstep(0.7, 1.6, t)
				_hand(p, sg, _on_head(Vector3(0.80, lerpf(0.05, -0.20, go), lerpf(0.75, 0.10, go))), Vector3(-0.35, 0.55, -0.75), Vector3(-0.9, 0.0, -0.3), Vector3(0.7, -1.0, 0.35), "tips", "drape", e)
				_add(p, "neck", Vector3(0.05, 0.0, 0.10) * e)
				p.look = Vector2(-0.25, -0.25)
			elif stage == "teen":
				var rub := sin(t * 9.0) * 0.012 * H * smoothstep(0.6, 0.9, t)
				_hand(p, sg, _on_head(Vector3(0.35, -0.62, -0.85)) + Vector3(rub, 0, 0), Vector3(-0.75, 0.25, -0.5), Vector3(0.1, 0.1, 1.0), Vector3(1.0, 0.25, 0.35), "palm", "drape", e)
				_add(p, "neck", Vector3(0.14, 0.0, 0.10) * e)
				p.look = Vector2(0.3, -0.35)
			else:
				# 抬腕看一眼表
				_hand(p, sg, _on_chest(Vector3(0.02 * H, -0.02 * H, 0.155 * H)), Vector3(-0.92, 0.10, 0.25), Vector3(0.0, -1.0, 0.15), Vector3(1.0, -0.5, 0.0), "wrist", "fist", e)
				_add(p, "neck", Vector3(0.26, 0.10, 0.0) * e)
				p.look = Vector2(0.1, -0.7)
		"middle":
			var rub := sin(t * 5.0) * 0.012 * H
			_hand(p, sg, _on_hips(Vector3(0.045 * H, 0.085 * H + rub, -(float(_spec.hip_half) + 0.012 * H))), Vector3(-0.35, -0.9, 0.0), Vector3(0.0, 0.1, 1.0), Vector3(1.0, 0.1, -0.5), "palm", "flat", e)
			_add(p, "spine", Vector3(-0.10, 0, 0) * e)
			p.brow_knit = 0.35 * e
		_:
			var beat := absf(sin(t * 6.5)) * 0.030 * H
			_hand(p, sg, _on_hips(Vector3(float(_spec.hip_half) * 1.15 + beat, -0.035 * H, 0.01 * H)), Vector3(-0.5, -0.75, 0.5), Vector3(-1.0, 0, 0), Vector3(1.0, 0.2, -0.4), "palm", "fist", e)
			_add(p, "spine", Vector3(0.05, 0, 0.05) * e)
			key = "w_l"
	p[key] = maxf(float(p.get(key, 0.0)), e)


## 街坊各有各的习惯动作，站在一块儿也看得出谁是谁：[多久来一回, [[哪一样, 做多久], ...]]，几样轮着来；各人的钟再错开，不会一起动手
const HABIT := {
	"folk_man": [9.0, [["watch", 4.2], ["peer", 4.6]]], "folk_worker": [9.5, [["cap", 3.6], ["brow", 3.8]]], "folk_uncle": [7.2, [["belly", 4.6], ["step", 5.6], ["waist", 5.0], ["peer", 5.2]]],
	"folk_woman": [8.6, [["hair", 3.4], ["peer", 4.2]]], "folk_aunt": [8.6, [["shoulder", 4.4], ["peer", 4.6]]],
	"folk_granny": [7.4, [["smooth", 4.8], ["step", 5.8], ["thigh", 5.0], ["peer", 5.4]]], "folk_grandpa": [7.4, [["chin", 5.2], ["step", 5.8], ["waist", 5.2], ["peer", 5.6]]],
	"folk_boy": [7.5, [["scratch", 2.8]]], "folk_girl": [7.0, [["twist", 3.4]]],
}

func _folk_habit(p: Dictionary) -> void:
	if umbrella_side != 0 or umbrella:
		return
	var who := str(look.get("model", "")).get_slice("@", 0)
	if not HABIT.has(who):
		return
	var T: float = float(HABIT[who][0]) * (0.88 + 0.24 * fmod(_seed * 7.3, 1.0))
	var lap := (_t + _seed * 5.3) / T
	var row: Array = HABIT[who][1][int(lap) % HABIT[who][1].size()]
	var t := fposmod(lap, 1.0) * T
	var long: float = row[1]
	var slow := 0.95 if stage == "old" else (0.75 if stage == "middle" else 0.60)
	var e := smoothstep(0.0, slow, t) * (1.0 - smoothstep(long - slow, long, t))
	if e < 0.005:
		return
	var H := height
	var hip: float = _spec.hip_half
	var tor: float = _spec.torso
	var sg := float(dir)      # 动离镜头远的那只手，朝左朝右是镜像
	var u := clampf(t / long, 0.0, 1.0)
	match str(row[0]):
		"watch":
			# 抬腕看表，看完往路口望一眼
			var up := smoothstep(0.50, 0.68, u)
			_hand_over(p, sg, _on_chest(Vector3(sg * 0.02 * H, (-0.02 - 0.03 * up) * H, 0.155 * H)), Vector3(-sg * 0.92, 0.10, 0.25), Vector3(0.0, -1.0, 0.15), Vector3(sg, -0.5, 0.0), "wrist", "fist", e)
			_add(p, "neck", Vector3(lerpf(0.26, -0.04, up), sg * lerpf(0.10, -0.30, up), 0.0) * e)
			_add(p, "chest", Vector3(0.05, -sg * 0.16 * up, 0.0) * e)
			p.look = Vector2(-sg * 0.4 * up, lerpf(-0.7, 0.1, up)) * e
		"cap":
			# 捏着帽檐挪一挪，腰往后一挺
			_hand_over(p, sg, _on_head(Vector3(sg * 0.42, 0.62 + 0.10 * sin(u * TAU * 2.0), 1.22)), Vector3(-sg * 0.80, 0.50, 0.10), Vector3(-sg * 0.1, -0.35, -0.95), Vector3(sg, -0.45, 0.2), "pinch", "pinch", e)
			_add(p, "spine", Vector3(-0.10, 0.0, 0.0) * e)
			_add(p, "neck", Vector3(-0.06, 0.0, sg * 0.10) * e)
			p.squint = 0.5 * e
		"belly":
			# 拍拍肚子，左右看看
			var pat := maxf(0.0, sin(t * 7.0)) * 0.016 * H * smoothstep(0.2, 0.3, u) * (1.0 - smoothstep(0.65, 0.75, u))
			_hand_over(p, sg, _on_hips(Vector3(sg * 0.012 * H, 0.105 * H, hip + 0.050 * H + pat)), Vector3(-sg * 0.92, 0.12, 0.10), Vector3(0.0, 0.0, -1.0), Vector3(sg, -0.5, -0.1), "palm", "flat", e)
			_add(p, "spine", Vector3(-0.11, 0.0, 0.0) * e)
			_add(p, "neck", Vector3(-0.02, 0.32 * sin(u * TAU), 0.0) * e)
			p.smile = lerpf(float(p.smile), 0.8, e)
		"hair":
			# 把头发别到耳后，头往那边偏
			var go := smoothstep(0.25, 0.60, u)
			_hand_over(p, sg, _on_head(Vector3(sg * 0.80, lerpf(0.05, -0.20, go), lerpf(0.75, 0.10, go))), Vector3(-sg * 0.35, 0.55, -0.75), Vector3(-sg * 0.9, 0.0, -0.3), Vector3(sg * 0.7, -1.0, 0.35), "tips", "drape", e)
			_add(p, "neck", Vector3(0.05, 0.0, sg * 0.12) * e)
			_add(p, "chest", Vector3(0.0, sg * 0.08, 0.0) * e)
			p.look = Vector2(-sg * 0.25, -0.25) * e
		"shoulder":
			# 捶肩膀：拳头搭到对面肩上，一下一下
			var beat := (sin(PI * fmod(t * 1.9, 1.0) / 0.7) if fmod(t * 1.9, 1.0) < 0.7 else 0.0) * 0.022 * H * smoothstep(0.2, 0.3, u) * (1.0 - smoothstep(0.68, 0.78, u))
			_hand_over(p, sg, _on_chest(Vector3(-sg * hip * 0.92, tor * 0.36 + beat, hip * 0.62)), Vector3(-sg * 0.80, 0.45, -0.40), Vector3(-sg * 0.10, -0.75, -0.65), Vector3(sg, -0.45, 0.35), "palm", "fist", e)
			_add(p, "neck", Vector3(0.05, 0.0, sg * 0.18) * e)
			_add(p, "chest", Vector3(0.04, -sg * 0.06, 0.0) * e)
			p.squint = 0.45 * e
		"smooth":
			# 抻抻前襟：两只手从肚子上往下抹平，低头看看
			var y := lerpf(0.150, 0.015, smoothstep(0.28, 0.66, u))
			for s: float in [1.0, -1.0]:
				_hand_over(p, s, _on_hips(Vector3(s * hip * 0.42, y * H, hip + 0.055 * H)), Vector3(-s * 0.35, -0.92, 0.05), Vector3(-s * 0.10, 0.0, -1.0), Vector3(s, -0.2, -0.3), "palm", "flat", e)
			_add(p, "chest", Vector3(0.10, 0.0, 0.0) * e)
			_add(p, "neck", Vector3(0.20, 0.0, 0.0) * e)
			p.look = Vector2(0.0, -0.6) * e
		"chin":
			# 捋下巴，身子往后仰着打量
			var rub := sin(t * 3.4) * 0.10
			_hand_over(p, sg, _on_head(Vector3(sg * 0.10, -1.36 + rub, 1.06)), Vector3(-sg * 0.45, 0.88, 0.05), Vector3(-sg * 0.35, 0.1, -0.95), Vector3(sg * 0.6, -1.0, 0.1), "tips", "cup", e)
			_add(p, "spine", Vector3(-0.09, 0.0, 0.0) * e)
			_add(p, "neck", Vector3(-0.05, 0.20 * sin(u * TAU * 0.8), sg * 0.05) * e)
			p.squint = 0.35 * e
		"peer":
			# 街口有动静：身子跟着转过去瞧，瞧一会儿，再慢慢转回来看另一边
			var see := sg * (smoothstep(0.05, 0.38, u) - 1.55 * smoothstep(0.52, 0.86, u))
			p.x = float(p.get("x", 0.0)) + see * hip * 0.30 * e
			p.z = float(p.get("z", 0.0)) + absf(see) * 0.012 * H * e
			_add(p, "hips", Vector3(0.0, 0.16 * see, 0.0) * e)
			_add(p, "spine", Vector3(0.05, 0.12 * see, 0.0) * e)
			_add(p, "chest", Vector3(0.0, 0.17 * see, 0.0) * e)
			_add(p, "neck", Vector3(0.07 * absf(see), 0.42 * see, 0.0) * e)
			p.look = Vector2(0.35 * see, 0.05) * e
		"step":
			# 站麻了，挪半步：重心先让开，脚抬起来搁到斜前头，压上去歇一会儿，再收回来
			var side := -sg
			var go := smoothstep(0.14, 0.30, u) - smoothstep(0.70, 0.86, u)
			var lift := 4.0 * go * (1.0 - go)
			p.x = side * hip * (0.55 * go - 0.50 * lift)
			p.y = 0.0
			p.z = (0.030 * go) * H
			_plant(p, [[side, Vector3(side * hip * (0.80 + 0.30 * go), 0.022 * H * lift, 0.085 * H * go), 0.10 * lift, 0.32 + 0.12 * go], [-side, Vector3(-side * hip * 0.80, 0.0, 0.0), 0.0, 0.32]], 0.972)
			_add(p, "spine", Vector3(0.05 * lift, 0.0, side * 0.07 * lift))
			_add(p, "neck", Vector3(0.16 * lift, 0.0, 0.0))
			p.look = Vector2(side * 0.2, -0.5) * lift
		"waist":
			# 一只手托着后腰揉，揉着揉着腰往后一挺
			var knead := sin(t * 3.6) * 0.016 * H
			var arch := smoothstep(0.42, 0.60, u) * (1.0 - smoothstep(0.76, 0.90, u))
			_hand_over(p, sg, _on_hips(Vector3(sg * (hip * 0.72), 0.080 * H + knead, -(hip * 0.95 + 0.012 * H))), Vector3(-sg * 0.55, -0.80, 0.0), Vector3(0.0, 0.1, 1.0), Vector3(sg, 0.1, -0.6), "palm", "flat", e)
			_add(p, "hips", Vector3(-0.07 * arch, 0.0, 0.0) * e)
			_add(p, "spine", Vector3(0.03 - 0.16 * arch, 0.0, sg * 0.05) * e)
			_add(p, "neck", Vector3(-0.08 * arch, 0.0, sg * 0.08) * e)
			p.squint = 0.5 * arch * e
		"thigh":
			# 欠着身子捶大腿
			var knock := absf(sin(t * 5.0)) * 0.026 * H * smoothstep(0.18, 0.28, u) * (1.0 - smoothstep(0.70, 0.80, u))
			_hand_over(p, sg, _on_hips(Vector3(sg * (hip * 1.12) + sg * knock, -0.045 * H, 0.030 * H)), Vector3(-sg * 0.30, -0.80, 0.50), Vector3(-sg, 0.0, 0.0), Vector3(sg, 0.2, -0.4), "palm", "fist", e)
			_add(p, "spine", Vector3(0.13, 0.0, -sg * 0.07) * e)
			_add(p, "neck", Vector3(-0.05, sg * 0.10, 0.0) * e)
			p.look = Vector2(sg * 0.15, -0.4) * e
		"brow":
			# 手背抹一把脑门上的汗
			var wipe := smoothstep(0.28, 0.62, u)
			_hand_over(p, sg, _on_head(Vector3(sg * lerpf(-0.45, 0.62, wipe), 0.16, 1.16 - 0.22 * wipe)), Vector3(-sg * 0.92, 0.36, 0.05), Vector3(0.0, 0.1, 1.0), Vector3(sg, -0.5, 0.2), "wrist", "relax", e)
			_add(p, "neck", Vector3(0.10, 0.0, -sg * 0.10) * e)
			p.squint = 0.6 * e
		"scratch":
			# 挠后脑勺，另一条腿不老实
			var rub := sin(t * 11.0) * 0.012 * H
			_hand_over(p, sg, _on_head(Vector3(sg * 0.45, 0.20, -1.02)) + Vector3(rub, 0, 0), Vector3(-sg * 0.75, 0.45, -0.3), Vector3(0.0, 0.0, 1.0), Vector3(sg, 0.25, 0.2), "palm", "drape", e)
			_add(p, "neck", Vector3(0.10, 0.0, sg * 0.14) * e)
			p.smile = lerpf(float(p.smile), 0.9, e)
		"twist":
			# 背着手拧着身子晃，裙子跟着甩
			var turn := sin(t * 3.7)
			for s: float in [1.0, -1.0]:
				_hand_over(p, s, _on_hips(Vector3(s * 0.012 * H, -0.030 * H, -(hip + 0.030 * H))), Vector3(-s * 0.45, -0.85, 0.05), Vector3(-s * 0.3, 0.1, -1.0), Vector3(s * 0.8, 0.0, -0.8), "palm", "hold", e)
			_add(p, "hips", Vector3(0.0, 0.22 * turn, 0.0) * e)
			_add(p, "chest", Vector3(-0.05, 0.16 * sin(t * 3.7 - 0.5), 0.0) * e)
			_add(p, "neck", Vector3(0.0, -0.20 * turn, 0.06) * e)


## 这一帧走路用的那套数：走着的时候十分之一秒重算一次就够（心情、天气变得慢）
var _gait_now: Dictionary = {}
var _gait_t := -9.0
var _stride_k := 2.12          ## 步子多长（walks3d.gd 的 k）
var _gait_pose: Dictionary = {}
var _carry := "swing"          ## 这一趟手怎么放，迈步那一下定，半道上不换
var _trip := 0
var jogging := false            ## 在跑圈（stage3d 的 _run_laps）：过弯慢下来也还是跑着，不换成走
var winded := 0.0               ## 连着跑了几秒：跑久了停下来要撑着膝盖喘一阵（fidgets3d.gd 的 pant）

func _gait() -> Dictionary:
	if _gait_now.is_empty() or absf(_t - _gait_t) > 0.1:
		_gait_now = _gait_of()
		_gait_t = _t
	return _gait_now


## 每个岁数、男女走路的样子（幅度都是弧度 / 身高、腿长的几分之几）。arms：甩着 / 插兜 / 背着
func _gait_of() -> Dictionary:
	var girl := _girl()
	var g := {"duty": 0.6, "reach": 0.996, "clr": 0.070, "heel": 0.36, "toe": 0.84, "dip": 0.008, "sway": 0.008, "roll": 0.05, "pyaw": 0.13, "shoulder": 0.10,
		"lean": 0.12, "tuck": 0.03, "arm": 0.40, "arm_back": 0.08, "arm_out": 0.09, "el0": 0.24, "el1": 0.34, "width": 1.0, "toe_out": 0.12, "arms": "swing", "ahead": 0.032, "bounce": 1.0}
	match stage:
		"childhood":
			# 小孩：步子碎、一颠一颠，胳膊甩得开，头大身子跟着晃
			g.merge({"duty": 0.55, "reach": 0.985, "clr": 0.13, "heel": 0.36, "toe": 0.80, "dip": 0.055, "arm": 0.70, "arm_out": 0.20, "el0": 0.45, "el1": 0.55, "lean": 0.10, "bounce": 1.0, "sway": 0.014, "roll": 0.075, "shoulder": 0.16, "width": 1.25, "ahead": 0.036}, true)
		"teen":
			# 少年：手插兜、含胸，脚跟不怎么落实，一步一弹
			g.merge({"duty": 0.58, "reach": 0.995, "clr": 0.085, "toe": 0.84, "dip": 0.018, "arm": 0.48, "el1": 0.42, "lean": 0.07, "arms": "swing" if girl or role == "folk" else "pockets"}, true)
		"middle":
			# 中年：重心靠后，脚往外撇，胳膊甩得小，每一步都落得实
			g.merge({"duty": 0.62, "clr": 0.085, "heel": 0.30, "toe": 0.70, "dip": 0.006, "arm": 0.28, "arm_out": 0.13, "el1": 0.22, "pyaw": 0.09, "lean": 0.08, "bounce": 1.0, "tuck": 0.0, "roll": 0.055, "width": 1.25, "toe_out": 0.24}, true)
		"old":
			# 老人：步子短、脚擦着地，膝盖一直不打直，两脚都在地上的时间长，上身往前探
			g.merge({"duty": 0.68, "reach": 0.968, "clr": 0.062, "heel": 0.10, "toe": 0.26, "dip": 0.010, "arm": 0.13, "arm_back": 0.0, "arm_out": 0.12, "el0": 0.62, "el1": 0.12,
				"pyaw": 0.05, "shoulder": 0.03, "roll": 0.035, "sway": 0.013, "lean": 0.12, "tuck": 0.0, "width": 1.35, "toe_out": 0.30, "ahead": 0.012, "bounce": 0.8, "arms": "swing" if girl else "behind"}, true)
	if girl:
		# 女孩：脚落在一条线上，胯摆得多一点，胳膊贴着身子、甩得小
		g.width = float(g.width) * (0.7 if stage in ["childhood", "old"] else 0.22)
		g.roll = float(g.roll) * 1.7
		g.sway = float(g.sway) * 1.25
		g.pyaw = float(g.pyaw) * 1.25
		g.arm = float(g.arm) * 0.80
		g.arm_out = float(g.arm_out) * 0.75
		g.el0 = float(g.el0) + 0.06
		g.toe_out = float(g.toe_out) * 0.3
		g.clr = float(g.clr) * 0.95
		g.dip = float(g.dip) * 0.8
	if bool(_spec.get("long_skirt", false)):
		# 长裙：脚抬得低一点、蹬地脚跟翻得少一点（穿长裙的人都这么走，膝盖、后跟不去顶裙摆）
		g.clr = float(g.clr) * 0.8
		g.toe = float(g.toe) * 0.85
		g.heel = float(g.heel) * 0.85
	if _styled():
		if girl:
			# 阿蘅：步子轻、弹，胯摆得开，胳膊甩得高，上身立着
			g.merge({"roll": 0.125, "pyaw": 0.21, "shoulder": 0.15, "arm": 0.52, "arm_out": 0.13, "arm_back": 0.13, "el0": 0.34, "el1": 0.50, "lean": 0.15, "sway": 0.013, "width": 0.05, "ahead": 0.030}, true)
		else:
			# 小满：两手插兜，肩膀一边一下地晃，背松着
			g.merge({"roll": 0.062, "pyaw": 0.15, "shoulder": 0.20, "lean": 0.03, "sway": 0.014, "width": 0.80, "toe_out": 0.20, "arms": "pockets"}, true)
	if look.has("walk"):
		g.arms = str(look.walk)
	if muscles != null and role != "folk":
		if Walks.BASE.has(role + "_" + stage):
			g = Walks.mix(role + "_" + stage, Walks.overlays(felt, tired, air, umbrella or umbrella_side != 0), g)
			_stride_k = g.k
			_gait_pose = g.pose
			g = g.g
			g.arms = _carry
			if _carry == "beam":     # 后脚跟贴着前脚尖，一脚一脚落在一条线上
				g.merge({"width": 0.0, "sway": 0.004, "roll": 0.05, "pyaw": 0.05, "shoulder": 0.03, "clr": float(g.clr) * (1.0 if hem != null and float(hem.thick) > 0.0 else 1.3), "toe_out": 0.0}, true)
	if stage == "old" and speed > 1.3:
		# 老人赶路：步子放开，胳膊甩起来，还是两只脚轮着踩地，不腾空
		var w := smoothstep(1.3, 2.1, speed)
		for k: Array in [["duty", 0.55], ["clr", 0.070], ["heel", 0.20], ["toe", 0.58], ["arm", 0.42], ["el1", 0.40], ["lean", 0.19], ["ahead", 0.028], ["pyaw", 0.10], ["shoulder", 0.10], ["width", 0.9], ["toe_out", 0.16], ["reach", 0.985]]:
			g[k[0]] = lerpf(float(g[k[0]]), k[1], w)
		if w > 0.5:
			g.arms = "swing"
	return g


## 一整步（两步）在小人自己的坐标里走多远：2D 那边 STRIDE 像素走完一整步，1 像素 = 1 厘米，再抵掉小人的放大
func _stride_len() -> float:
	if speed >= 0.0:
		return _natural_stride(speed)
	const ACT := {"childhood": 74.0, "teen": 104.0, "young": 120.0, "middle": 112.0, "old": 78.0}
	var px: float = ACT.get(stage, 110.0)
	if role == "folk":
		px = 74.0 if stage == "childhood" else (94.0 if stage == "old" else 108.0)
	if has_meta("stride"):
		px = float(get_meta("stride"))
	var sc: float = global_transform.basis.get_scale().x if is_inside_tree() else scale.x
	return px / 100.0 / maxf(sc, 0.01)


## 换挡。走和跑的分界看弗劳德数 v²/(g·腿长)：真人过了 0.5 就跑起来，腿越短越早跑。老人不跑，只把步子迈快。
## 上下两道线隔开一点，卡在分界上时不会一会儿走一会儿跑
func _gear() -> void:
	if not walking or speed < 0.0 or stage == "old":
		_runs = false
		return
	var fr := speed * speed / (9.8 * (float(_spec.thigh) + float(_spec.shin)))
	_runs = fr > (0.05 if jogging else 0.34 if _runs else 0.47)


## 这个快慢下，一整步（两步）自然该迈多远。走：步长跟速度的平方根走；跑：步频差不多不变，全靠步长。
## 以前步长是定死的，三米多一秒的速度下青年一秒倒五步半、老人八步，像踩着小轮子
const RUN_BEAT := {"childhood": 1.78, "teen": 1.50, "young": 1.40, "middle": 1.46, "old": 1.95}   ## 一秒几整步

func _natural_stride(v: float) -> float:
	var L: float = float(_spec.thigh) + float(_spec.shin)
	if _runs:
		return maxf(v, 0.6) / (float(RUN_BEAT.get(stage, 1.4)) * clampf(pow(maxf(v, 0.6) / 2.54, 0.22), 0.80, 1.20))
	if muscles != null and Walks.BASE.has(role + "_" + stage):
		_gait()
		return L * _stride_k * sqrt(maxf(v, 0.12) / sqrt(9.8 * L))
	var s := L * 2.12 * sqrt(maxf(v, 0.12) / sqrt(9.8 * L))
	if stage == "old":
		s *= 0.80
	return s


## 跟着一个说走就走、说停就停的点。人有分量：拿一根临界阻尼的弹簧去追，起步慢半拍、停步多滑半步，掉头先刹住再蹬回去。
## 步子按自己真走了多远来迈，快慢决定是走是跑。返回这一帧该站在哪（at 的坐标系；moving 那边算不算在走；snap 直接跳过去）
const GLIDE := 17.0     ## 跟得多紧（弧度每秒）：跑起来落后三十来厘米，停下后不到四分之一秒收住
var _go := Vector3.INF
var _go_v := 0.0

func follow(at: Vector3, delta: float, moving: bool, snap := false) -> Vector3:
	if snap or not _go.is_finite() or absf(at.x - _go.x) > 1.6 or absf(at.y - _go.y) > 0.6:
		_go = at
		_go_v = 0.0
	var was := _go_v
	var from := _go.x
	var x := from
	var n := maxi(1, int(ceil(delta / 0.008)))
	for i in n:
		var dt := delta / n
		_go_v += ((at.x - x) * GLIDE * GLIDE - 2.0 * GLIDE * _go_v) * dt
		x += _go_v * dt
	_go = Vector3(x, at.y, at.z)
	var sc := maxf(scale.x, 0.01)
	speed = absf(_go_v) / sc
	var on := not snap and (moving or speed > 0.22 and walking)
	if on and not walking:
		# 起步：没吃重的那只脚先提。胯偏在哪边，哪条腿就吃着重；差不多居中就照上回停下来的脚
		var on_l := float(_pose.get("x", 0.0))
		_off_left = on_l > 0.0 if absf(on_l) > 0.006 * height else phase > 0.5
		phase = (0.17 if _runs else 0.20) + (0.0 if _off_left else 0.5)
		_off = 0.0
	walking = on
	if delta > 0.0:
		push = lerpf(push, (_go_v - was) / delta * dir / sc, 1.0 - exp(-delta * 24.0))
	if on:
		winded = clampf(winded + (delta if _runs else -delta), 0.0, 8.0)
		phase = fmod(phase + absf(x - from) / (_stride_len() * sc), 1.0)
	return _go


## 起步、停步、拐弯时的那股劲，叠在走和站上头。起步：身子先往前倒，脚才跟上；刹车：上身往后坐，膝盖吃住；
## 站住以后拖在后头的那只脚提起来并过去，另一只再挪一点，肩膀往前晃一下才停
func _momentum(p: Dictionary) -> void:
	if asleep:
		return
	if walking and speed >= 0.0:
		var a := clampf(push / 9.8, -1.2, 1.2)
		var fwd := 0.17 * maxf(a, 0.0) - 0.22 * maxf(-a, 0.0)
		_add(p, "spine", Vector3(fwd * 0.6, 0.0, 0.0))
		_add(p, "chest", Vector3(fwd * 0.5, 0.0, 0.0))
		_add(p, "neck", Vector3(-fwd * 0.7, 0.0, 0.0))
		return
	if _settle > 0.75 or loop != "" and place.has("seat"):
		return
	var t := _settle
	var one := sin(PI * clampf(t / 0.24, 0.0, 1.0))
	var two := sin(PI * clampf((t - 0.15) / 0.22, 0.0, 1.0)) * 0.55
	for n: String in ["l", "r"]:
		var up: float = one if (n == "l") == (_lead > 0.0) else two
		_add(p, "th_" + n, Vector3(-0.42 * up, 0.0, 0.0))
		_add(p, "kn_" + n, Vector3(0.80 * up, 0.0, 0.0))
		_add(p, "an_" + n, Vector3(-0.22 * up, 0.0, 0.0))
	# 跟随：上身往前晃一下、再回来；手和头发晚到，交给弹簧
	var sway := sin(TAU * clampf(t / 0.75, 0.0, 1.0)) * (1.0 - t / 0.75)
	_add(p, "spine", Vector3(0.07 * sway, 0.0, 0.0))
	_add(p, "chest", Vector3(0.05 * sway, 0.0, 0.0))
	_add(p, "head", Vector3(0.05 * sway, 0.0, 0.0))


## 跑。contact：前脚掌先着地，落在身子底下一点点前头；down：膝盖吃住，身子最低；蹬离：后腿蹬直、脚跟翻起来；
## 腾空：两只脚都离地，身子最高，后头那只脚跟往屁股上甩，前头那条腿膝盖顶出去
const RUN := {
	"childhood": {"duty": 0.36, "kick": 0.40, "knee": 0.20, "hop": 0.026, "lean": 0.16, "arm": 0.85, "el": 1.25, "out": 0.26, "roll": 0.09, "pyaw": 0.16, "tw": 0.30, "width": 0.9},
	"teen": {"duty": 0.34, "kick": 0.46, "knee": 0.20, "hop": 0.027, "lean": 0.20, "arm": 0.72, "el": 1.50, "out": 0.12, "roll": 0.06, "pyaw": 0.17, "tw": 0.26, "width": 0.6},
	"young": {"duty": 0.35, "kick": 0.44, "knee": 0.17, "hop": 0.024, "lean": 0.19, "arm": 0.64, "el": 1.52, "out": 0.12, "roll": 0.06, "pyaw": 0.16, "tw": 0.24, "width": 0.5},
	"middle": {"duty": 0.41, "kick": 0.28, "knee": 0.10, "hop": 0.017, "lean": 0.13, "arm": 0.42, "el": 1.38, "out": 0.16, "roll": 0.07, "pyaw": 0.12, "tw": 0.17, "width": 0.9},
}

func _pose_run(p: Dictionary, face_dir: int) -> void:
	var s := _spec
	var g: Dictionary = (RUN.get(stage, RUN.young) as Dictionary).duplicate()
	# 慢跑和快跑不是同一个样子放慢：慢跑脚离地近、蹬得浅、胳膊收着；冲起来身子压下去、膝盖提上来
	var jog := 1.0 - smoothstep(1.75, 2.45, speed) if speed >= 0.0 else 0.0
	var rush := smoothstep(2.65, 3.4, speed)
	for q: Array in [["kick", 0.66, 1.18], ["knee", 0.60, 1.35], ["hop", 0.85, 1.05], ["lean", 0.55, 1.35], ["arm", 0.66, 1.22], ["tw", 0.75, 1.10], ["pyaw", 0.8, 1.1]]:
		g[q[0]] = float(g[q[0]]) * lerpf(lerpf(1.0, q[1], jog), q[2], rush)
	g.duty = float(g.duty) + 0.05 * jog - 0.03 * rush
	var girl := _girl()
	var L: float = s.thigh + s.shin
	p.yaw = face_dir * deg_to_rad(66.0)
	var C := _stride_len() / (1.0 if is_finite(heading) else sin(absf(float(p.yaw))))
	var duty := float(g.duty)
	var kick := float(g.kick) * (0.88 if girl else 1.0)
	var knee := float(g.knee)
	if hem != null and float(hem.thick) > 0.0:
		# 穿裙子跑：膝盖不往上提，步子贴着地送出去，裙摆才盖得住腿
		kick *= 0.72 if stage == "childhood" else 0.80
		knee = -0.55 if stage == "childhood" else -0.35
	var a := phase * TAU
	var mid := TAU * duty * 0.5   # 左脚踩实的那一刻
	var sway := cos(a - mid)      # +1 身子压在左脚上
	var off := _set_off()
	p.x = (0.007 * sway + float(off[0])) * height
	p.z = 0.030 * height
	var yw := -float(g.pyaw) * cos(a)
	var roll := float(g.roll) * sway * (1.5 if girl else 1.0)
	p.hips = Vector3(0.10 - 0.03 * jog + 0.10 * rush, yw, roll)
	var hb := Basis.from_euler(p.hips)
	var beat := cos(2.0 * (a - mid))   # +1 踩实，-1 腾空
	var h := L * 0.985 - float(g.hop) * height * beat
	var feet := []
	for i in 2:
		var sg := 1.0 if i == 0 else -1.0
		var u := fmod(phase + 0.5 * float(i), 1.0)
		var f := _run_track(u, C, duty, kick, knee) * Vector3(1.0, 1.0 - float(off[1 + i]), 1.0 - float(off[1 + i]))
		var fx: float = _leg_at(sg).x * float(g.width) * (0.5 if girl else 1.0)
		var jt := hb * _leg_at(sg) + Vector3(float(p.x), 0, 0)
		if u < duty:
			h = minf(h, sqrt(maxf(L * L * 0.990 - pow(f.x - float(p.z), 2.0) - pow(fx - jt.x, 2.0), 0.01)) + f.y - jt.y)
		feet.append(Vector4(fx, f.x, f.y, f.z))
		p["ft_l" if i == 0 else "ft_r"] = Vector3(-clampf(f.z, 0.0, 0.8) if u < duty else 0.12, 0, 0)
	p.y = h - L
	for i in 2:
		var f: Vector4 = feet[i]
		_leg_ik(p, "l" if i == 0 else "r", 1.0 if i == 0 else -1.0, Vector3(f.x, s.ankle + f.z, f.y), f.w, 0.06)
	# 上身：往前探着，胸反着胯拧；落地时沉一下，头稳着看前头
	var lean := float(g.lean)
	var tw := (float(g.tw) + float(g.pyaw)) * cos(a - TAU * 0.02)
	_add(p, "spine", Vector3(lean * 0.45 - 0.06, tw * 0.4, -roll * 0.6))
	_add(p, "chest", Vector3(lean * 0.55 + 0.035 * cos(2.0 * (a - mid) - 0.7), tw * 0.6, -roll * 0.7))
	_add(p, "neck", Vector3(-lean * 0.55 - 0.03 * cos(2.0 * (a - mid) - 1.4), -(tw + yw) * 0.8 - face_dir * 0.44, roll * 0.3))
	_add(p, "head", Vector3(-lean * 0.35, 0, 0))
	for i in 2:
		var n := "l" if i == 0 else "r"
		var sg := 1.0 if i == 0 else -1.0
		var ai := a + PI * float(i)
		var sw := cos(ai - TAU * 0.03)       # +1 在身后
		var fwd := 0.5 - 0.5 * cos(ai - TAU * 0.07)
		# 肘一直弯着，劲从肩膀来：往后甩得比往前高，手从胯边到胸前，往里收一点但不过中线
		p["sh_" + n] = Vector3(float(g.arm) * sw * (1.0 if sw > 0.0 else 0.62) + 0.12, -sg * 0.30 * fwd, sg * (float(g.out) + (0.05 if girl else 0.0)))
		p["el_" + n] = Vector3(-(float(g.el) - 0.18 + 0.42 * fwd), 0, 0)
		p["hand_" + n] = Vector3(-0.05 - 0.14 * sin(ai - TAU * 0.10), -sg * 0.35, sg * 0.05)
		p["grip_" + n] = "soft" if girl else "fist"
		_add(p, "cl_" + n, Vector3(0, sg * 0.14 * sw, sg * 0.05))
	if muscles == null or role == "folk":
		p.smile = 0.3
		return
	_run_mood(p, a, mid, roll, face_dir)


## 跑起来各是各的样：童年小满两只胳膊往后张开像架飞机，跑一阵换回甩胳膊；童年阿蘅两只手翘着；
## 青年阿蘅小臂往外撇、下巴抬着，隔几步拢一下耳边的头发；中年人跑两步就皱一下眉，喘
func _run_mood(p: Dictionary, a: float, mid: float, roll: float, face_dir: int) -> void:
	var girl := _girl()
	var beat := cos(2.0 * (a - mid) - 0.9)
	var u := fmod(_t + _seed, 7.0)
	p.look = Vector2(face_dir * 0.10, -0.03)
	match stage:
		"childhood":
			p.smile = 0.75
			p.open = 0.30
			p.happy = 0.25
			p.brow_up = 0.40
			if girl:
				for n: String in ["l", "r"]:
					var sg := 1.0 if n == "l" else -1.0
					p["hand_" + n] = Vector3(0.10, -sg * 0.6, sg * (0.55 + 0.15 * beat))
					p["grip_" + n] = "flat"
			else:
				var fly := _beat(u, 1.6, 2.0, 5.2, 5.6)
				for n: String in ["l", "r"]:
					var sg := 1.0 if n == "l" else -1.0
					p["sh_" + n] = (p["sh_" + n] as Vector3).lerp(Vector3(1.05, 0.0, sg * 0.62), fly)
					p["el_" + n] = (p["el_" + n] as Vector3).lerp(Vector3(-0.18, 0.0, 0.0), fly)
					p["hand_" + n] = (p["hand_" + n] as Vector3).lerp(Vector3(0.25 + 0.10 * beat, 0.0, sg * 0.1), fly)
				if fly > 0.5:
					p.grip_l = "flat"
					p.grip_r = "flat"
				_add(p, "chest", Vector3(0.10 * fly, 0, 0))
				_add(p, "neck", Vector3(-0.10 * fly, 0, 0))
		"teen", "young":
			if girl:
				for n: String in ["l", "r"]:
					var sg := 1.0 if n == "l" else -1.0
					_add(p, "sh_" + n, Vector3(0, sg * 0.22, 0))
					p["hand_" + n] = Vector3(0.12 + 0.16 * sin(a + (0.0 if sg > 0.0 else PI) - TAU * 0.13), -sg * 0.3, sg * 0.32)
				_add(p, "head", Vector3(-0.03, 0, -roll * 0.6))
				p.smile = 0.50
				p.brow_up = 0.30
			else:
				p.smile = 0.14
				p.brow_knit = 0.10
				_add(p, "head", Vector3(0.04, 0, -roll * 0.5))
			p.open = 0.10 + 0.08 * beat
		_:
			var puff := _beat(u, 3.0, 3.3, 4.8, 5.2)
			p.smile = 0.12
			p.open = 0.12 + 0.12 * puff
			p.brow_knit = 0.10 + 0.25 * puff
			_add(p, "head", Vector3(-0.03 * beat, 0, 0))


## 跑的时候一只脚的轨迹，返回和 _foot_track 一样。前脚掌落地，蹬完往屁股后头甩，再从膝盖底下穿过去
func _run_track(u: float, C: float, duty: float, kick: float, knee: float) -> Vector3:
	var s := _spec
	var L: float = s.thigh + s.shin
	var ball: float = s.foot * 0.45
	var fa: float = s.ankle
	var span := C * duty
	const TOE := 0.92
	if u < duty:
		var t := u / duty
		var tp := TOE * pow(clampf((t - 0.42) / 0.58, 0.0, 1.0), 1.6) + 0.10 * (1.0 - smoothstep(0.0, 0.15, t))
		var pv := _pivot(tp, ball, fa, false)
		return Vector3(span * (0.46 - t) + pv.x, pv.y, tp)
	var t2 := (u - duty) / (1.0 - duty)
	var p0 := _pivot(TOE, ball, fa, false)
	var p1 := _pivot(0.10, ball, fa, false)
	var e := smoothstep(0.06, 0.94, t2)
	var z := lerpf(-span * 0.54 + p0.x, span * 0.46 + p1.x, e)
	# 高低：先甩到最高，再落到膝盖下头带过去，快着地时伸出去
	var up := kick * L * pow(sin(PI * clampf(pow(t2, 0.72), 0.0, 1.0)), 1.3) + knee * 0.35 * L * sin(PI * clampf((t2 - 0.35) / 0.65, 0.0, 1.0))
	up = maxf(up, 0.085 * L * sin(PI * t2))
	var pitch := lerpf(TOE, 1.35, smoothstep(0.0, 0.25, t2))
	pitch = lerpf(pitch, -0.12, smoothstep(0.30, 0.78, t2))
	pitch = lerpf(pitch, 0.10, smoothstep(0.88, 1.0, t2))
	return Vector3(z, lerpf(p0.y, p1.y, e) + up, pitch)


## 两脚都着地那一会儿胯有多低（一步里最低的地方）
func _walk_low(C: float, g: Dictionary, reach: float) -> float:
	var z := float(g.ahead) * height
	var low := INF
	for k in 4:
		for i in 2:
			var f := _foot_track(fmod(float(k) * 0.035 + 0.5 * float(i), 1.0), C, g)
			low = minf(low, sqrt(maxf(reach * reach - pow(f.x - z, 2.0), 0.01)) + f.y)
	return low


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
	var pitch := lerpf(float(g.toe), -float(g.heel), smoothstep(0.0, 0.72, t2))   # 脚尖早点勾起来，过中线时才不擦地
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
	var jt := hip + hb * _leg_at(sg)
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
	# 脚踝把胯和腿转过的都转回来，脚底才平。胯一歪一拧，几个角直接相加就不准了，脚尖会扎进地里，所以按转动来算
	var leg := hb * Basis.from_euler(p["th_" + n]) * Basis(Vector3.RIGHT, k)
	var flat := Basis(Vector3.UP, sg * toe_out) * Basis(Vector3.RIGHT, pitch - float(p.get("tip", 0.0)))
	p["an_" + n] = (leg.inverse() * flat).get_euler()


# ----------------------------------------------------------------------
# 坐着、蹲着
# ----------------------------------------------------------------------

## 坐：胯落在坐面上，脚踩地（够不着就悬着），腿怎么摆看人。arms = false 时手不管，由那套动作自己安排
func _pose_sit(p: Dictionary, arms := true) -> void:
	var s := _spec
	var girl := _girl()
	var hh: float = s.hip_half
	var low: float = s.shin + s.ankle
	var seat := low * 1.0
	if place.has("seat"):
		seat = float(place.seat) / maxf(scale.x, 0.01)
	if not place.has("seat") or bool(place.get("own", false)):
		p.own_stool = seat
	var hy: float = seat + float(s.leg_r) * 1.12
	var back := girl or stage in ["childhood", "old"]
	p.hips = Vector3(-0.10 if back else -0.16, 0, 0)
	p.x = 0.0
	p.y = hy - _hip_y
	# 坐得比小腿高一点，大腿就往下斜一点，脚照样踩着地；高出太多（小孩坐大人椅子）才悬着晃
	var foot_y := maxf(0.0, hy - float(s.shin) - s.ankle - float(s.thigh) * 0.24)
	var fz: float = s.thigh * 0.98
	var gap := 0.42 if girl and stage != "childhood" else (0.62 if stage == "childhood" else 1.05)
	if stage == "old":
		gap = 0.95 if not girl else 0.62
	var swing := 0.0
	if foot_y > 0.02 or stage == "childhood":
		swing = sin(loop_t * 2.6) * 0.055 * height
	# 穿裙子坐着两膝并拢，裙子也就搭得住；穿长裤的不用，并紧了两条裤腿糊成一条；男的往外敞着
	var skirt: bool = hem != null and hem.thick > 0.0
	var knees := 0.24 if not girl else (-0.16 if skirt else 0.02)
	for sg: float in [1.0, -1.0]:
		var n := "l" if sg > 0.0 else "r"
		var tuck := 0.0
		if girl and stage in ["teen", "young", "middle"]:
			tuck = -0.03 * height if sg > 0.0 else 0.0   # 一只脚往后收一点，两条腿不并成一块
		elif not girl and stage in ["teen", "young"]:
			tuck = 0.05 * height if sg > 0.0 else -0.05 * height
		_leg_ik(p, n, sg, Vector3(sg * hh * gap, s.ankle + foot_y, fz + tuck + swing * sg), 0.0, knees)
	p.spine = (p.spine as Vector3) + Vector3(0.10, 0, 0)
	if not arms:
		return
	var ty: float = hy + float(s.leg_r) * 1.18
	var rub := _now_and_then(6.0, 20.0)      # 手搁在腿上也不是粘住的：隔几秒往前捋一下，过会儿再收回来
	if place.has("table"):
		# 跟前有桌子：两只小臂搭在桌沿上，手松松地叠着
		_bend(p, 0.22, 0.0, 0.0, -0.3)
		var top := float(place.table) / maxf(scale.x, 0.01)
		var far := float(place.get("edge", 0.2)) / maxf(scale.x, 0.01)
		for sg: float in [1.0, -1.0]:
			_hand(p, sg, Vector3(sg * 0.022 * height, top + (0.022 if sg < 0.0 else 0.008) * height, far + 0.075 * height), Vector3(-sg * 0.85, -0.10, 0.50), Vector3(0, -1, 0), Vector3(sg * 1.0, -0.2, -0.3), "palm", "drape")
	elif not girl and stage in ["teen", "young"]:
		# 男孩坐着：往前探，胳膊肘撑在膝盖上，两手松松地搭在一块
		_bend(p, 0.42, 0.0, 0.0, -0.55)
		for sg: float in [1.0, -1.0]:
			_hand(p, sg, Vector3(sg * 0.012 * height, ty + (0.012 if sg > 0.0 else -0.004) * height, fz * 1.02), Vector3(-sg * 0.55, -0.62, 0.55), Vector3(-sg * 0.8, -0.3, -0.45), Vector3(sg * 1.0, -0.5, -0.2), "palm", "relax")
	elif girl and stage != "childhood":
		for sg: float in [1.0, -1.0]:
			_hand(p, sg, Vector3(sg * 0.012 * height, ty + (0.016 if sg < 0.0 else 0.002) * height, fz * (0.56 + rub * 0.10)), Vector3(-sg * 0.80, -0.22, 0.55), Vector3(0, -1, 0.1), Vector3(sg * 1.0, -0.2, -0.5), "palm", "drape")
	elif stage == "childhood":
		# 小孩：两手撑着坐面边
		for sg: float in [1.0, -1.0]:
			_hand(p, sg, Vector3(sg * hh * 1.5, seat + 0.01, 0.04 * height), Vector3(sg * 0.25, -0.35, 0.9), Vector3(0, -1, -0.2), Vector3(sg * 0.7, 0.2, -1.0), "palm", "drape")
	else:
		for sg: float in [1.0, -1.0]:
			_hand(p, sg, Vector3(sg * hh * 0.95, ty, fz * (0.76 + 0.11 * _now_and_then(7.0, 20.0 + sg))), Vector3(-sg * 0.22, -0.30, 0.95), Vector3(0, -1, -0.15), Vector3(sg * 1.0, 0.0, -0.5), "palm", "drape")


## 坐着摇蒲扇：胸口前头慢慢扇，扇一阵停下来搁在腿上，过会儿接着扇
func _fan(p: Dictionary, t: float) -> void:
	var H := height
	var u := fmod(t, 13.0)
	var on := smoothstep(0.0, 0.9, u) * (1.0 - smoothstep(9.2, 10.2, u))
	var beat := sin(t * 4.6) * on
	var lap := Vector3(-float(_spec.hip_half) * 0.85, _hip_y + float(p.y) + float(_spec.leg_r) * 1.18 + 0.022 * H, float(_spec.thigh) * 0.70)
	var up := _on_chest(Vector3(-0.100 + 0.012 * beat, -0.085, 0.165) * H)
	var at := lap.lerp(up, on) + Vector3(0, 0, 0.16) * H * on * (1.0 - on)
	_hand(p, -1.0, at, Vector3(0.62, 0.05, 0.75), Vector3(0.35, -0.60, -0.45), Vector3(-1.0, -0.5, -0.2), "grip", "hold")
	p.prop = "fan"
	p.prop_at = at
	p.prop_rot = Vector3(1.25, 0.35, 0.0).lerp(Vector3(-0.30 + 0.34 * beat, 0.25, 0.50), on)


func _pose_sleep(p: Dictionary) -> void:
	# 坐着打盹：头一点一点往下掉，掉到底惊一下又抬起来
	_pose_sit(p)
	var c := fmod(_t + _seed, 7.0) / 7.0
	var nod := 0.32 + 0.30 * smoothstep(0.0, 0.85, c) - 0.30 * smoothstep(0.90, 0.96, c)
	_bend(p, 0.16, 0.0, 0.06, 0.0)
	_add(p, "neck", Vector3(nod, 0.05, 0.20))
	p.blink = 1.0
	p.smile = 0.15
	p.open = 0.12 * smoothstep(0.4, 0.8, c)
	p.yaw = deg_to_rad(14.0) * dir


## 蹲：一只脚全踩实，另一只脚跟抬着，膝盖一高一低；depth 0 站着，1 蹲到底
func _crouch(p: Dictionary, depth := 1.0, kneel := false) -> void:
	var s := _spec
	var hh: float = s.hip_half
	var L: float = s.thigh + s.shin
	p.hips = Vector3(0.10 * depth, 0, 0)
	p.z = -0.05 * height * depth
	p.squat = clampf(depth, 0.0, 1.0)      # 裙子要知道：蹲着的时候大腿底下没有凳子
	var prim := _girl() and stage in ["teen", "young", "middle"]   # 穿裙子的蹲法：两膝并着，一只脚在后，脚跟踮起来
	if kneel and prim:
		p.y = 0.0
		_plant(p, [[1.0, Vector3(hh * 0.45, 0, 0.13 * height), 0.0, 0.02], [-1.0, Vector3(-hh * 0.40, 0, -0.17 * height), 1.15, 0.02]], 0.99, L * 0.43)
	elif prim:
		_plant(p, [[1.0, Vector3(hh * 0.42, 0, 0.065 * height), 0.0, 0.0], [-1.0, Vector3(-hh * 0.36, 0, -0.075 * height), 0.90 * depth, 0.0]], 0.99, L * 0.52 * depth)
	elif kneel:
		# 单膝点地
		p.y = 0.0
		_plant(p, [[1.0, Vector3(hh * 0.85, 0, 0.15 * height), 0.0, 0.12], [-1.0, Vector3(-hh * 0.75, 0, -0.17 * height), 1.15, 0.05]], 0.99, L * 0.43)
	else:
		# 一只脚踩平在前，一只脚跟踮着在后，膝盖朝前收，屁股往脚后跟上坐；老人蹲不了那么低
		var old := stage == "old"
		_plant(p, [[1.0, Vector3(hh * 0.80, 0, 0.065 * height), 0.0, 0.16], [-1.0, Vector3(-hh * 0.72, 0, -0.080 * height), (0.70 if old else 0.95) * depth, 0.14]], 0.99, L * (0.54 if old else 0.62) * depth)


# ----------------------------------------------------------------------
# 情绪
# ----------------------------------------------------------------------

func _pose_emote(p: Dictionary, e: String, face_dir: int) -> void:
	var t := emote_t
	var H := height
	var home := float(-face_dir)
	e = {"laugh": "joy", "mad": "sad"}.get(e, e)   # 这两出只给主角青年时排过，别人还用老的
	match e:
		"wave":
			# 招手：上臂先抬，前臂从肘上甩，手腕慢半拍；另一只胳膊不闲着，身子往那边斜
			var on := smoothstep(0.0, 0.28, t)
			var w := sin(t * 10.0) * on
			var lag := sin(t * 10.0 - 0.9) * on
			var big := 1.0 if stage == "childhood" else (0.55 if stage in ["middle", "old"] else 0.8)
			var sg := 1.0 if umbrella_side < 0 else -1.0
			var n := "l" if sg > 0.0 else "r"
			p["sh_" + n] = Vector3(-0.35, sg * 0.25, sg * lerpf(1.55, 2.15, big))
			p["el_" + n] = Vector3(-0.55, 0, sg * (0.42 + w * 0.34 * big))
			p["hand_" + n] = Vector3(0.0, sg * 1.25, sg * -lag * 0.30)
			p["grip_" + n] = "open"
			_stand(p, -sg * 0.8, home)
			_bend(p, -0.05, 0.0, sg * 0.10, 0.4)
			if sg < 0.0:
				_hang(p, 1.0, 0.0)
			p.smile = 0.95
			p.open = 0.35 * smoothstep(0.1, 0.3, t) * (1.0 - smoothstep(0.7, 1.0, t))
			p.brow_up = 0.7
			p.squint = 0.3
		"joy":
			_pose_joy(p, t)
		"sad":
			# 泄气：先吸一口，再整个塌下去；锁骨往下掉，手最后停
			var fall := smoothstep(0.12, 0.62, t)
			var sigh := sin(clampf(t / 0.22, 0.0, 1.0) * PI) * (1.0 - fall)
			_stand(p, home * 0.7, home)
			_bend(p, (0.24 if muscles != null else 0.34) * fall - 0.10 * sigh, 0.0, 0.0, -0.1)   # 新底模的脸会说话，背不用弓那么狠
			# 头低一点、歪一点就够了：再低下去脸全藏在刘海里，难过给谁看
			_add(p, "neck", Vector3(0.05 * fall, -0.12 * fall, 0.13 * fall))
			for sg: float in [1.0, -1.0]:
				_hang(p, sg, 0.0)
				var n := "l" if sg > 0.0 else "r"
				p["cl_" + n] = Vector3(0, -sg * 0.16 * fall, sg * (0.16 * sigh - 0.20 * fall))
				p["sh_" + n] = Vector3(-0.16 * fall, 0, sg * 0.05)
				p["el_" + n] = Vector3(-0.14, 0, 0)
			p.y = float(p.y) - 0.012 * H * fall
			p.smile = -0.85
			p.brow_knit = 0.25
			p.brow_up = 0.6 * fall
			p.look = Vector2(-0.1 * face_dir, -0.65)
			p.blink = (0.10 if muscles != null else 0.28) * fall
		"five":
			_pose_five(p, t, face_dir)
		"shy":
			# 不好意思：挠后脑勺，眼睛躲开，脚尖往里
			var rub := sin(t * 12.0) * 0.012 * H
			var hh: float = _spec.hip_half
			var girl := _girl()
			if girl:
				# 姑娘：手背挡在嘴前
				var five: bool = j.has("index1_l")   # 真人的手指往掌心弯：离脸远一点、手放平，不然指尖插进额头
				_hand(p, -1.0, _on_head(Vector3(-0.16, -0.95, 1.52) if five else Vector3(-0.10, -0.62, 1.18)), Vector3(0.80, 0.42, 0.10) if five else Vector3(0.75, 0.62, 0.0), Vector3(0.1, 0.1, -1.0) if five else Vector3(0.1, 0.1, 1.0), Vector3(-0.8, -1.0, 0.2), "palm", "flat" if five else "drape")
				_hand(p, 1.0, _on_chest(Vector3(-hh * 0.75, -float(_spec.torso) * 0.12, hh * 0.80)), Vector3(-0.9, 0.2, -0.3), Vector3(0, 0, -1), Vector3(1.0, -0.8, 0.1), "palm", "drape")
			else:
				_hand(p, -1.0, _on_head(Vector3(-0.42 + rub * 4.0, -0.10, -0.98)), Vector3(0.70, 0.45, -0.3), Vector3(0.1, 0.0, 1.0), Vector3(-1.0, 0.45, 0.25), "palm", "drape")
				_hang(p, 1.0, 0.0)
			_plant(p, [[1.0, Vector3(hh * 0.55, 0, 0.02 * H), 0.0, -0.22], [-1.0, Vector3(-hh * 0.55, 0, 0), 0.0, -0.10]], 0.985)
			_bend(p, 0.04, face_dir * -0.16, 0.06, 0.6)
			_add(p, "neck", Vector3(0.16, -face_dir * 0.30, 0.16))
			_add(p, "cl_r", Vector3(0, 0, -0.10))
			p.look = Vector2(-0.6 * face_dir, -0.45)
			p.smile = 0.75
			p.flush = 1.0
			p.brow_up = 0.5
			p.squint = 0.35


## 高兴：蹲（预备）→ 蹦起来，胳膊甩上去，身子拉长 → 落地压一下 → 站稳还颠着。老人不蹦，拍手
func _pose_joy(p: Dictionary, t: float) -> void:
	var s := _spec
	var H := height
	var hh: float = s.hip_half
	p.smile = 1.0
	p.happy = 1.0
	p.brow_up = 0.8
	p.open = 0.6
	if stage in ["middle", "old"]:
		var clap := absf(sin(t * 7.0))
		_stand(p, 0.3 * sin(t * 3.5), 1.0)
		_bend(p, 0.06 + 0.03 * clap, 0.0, 0.0, -0.4)
		for sg: float in [1.0, -1.0]:
			_hand(p, sg, _on_chest(Vector3(sg * (0.006 + 0.055 * clap) * H, 0.02 * H, 0.185 * H)), Vector3(-sg * 0.15, 0.75, 0.6), Vector3(-sg, 0, 0), Vector3(sg * 1.0, -0.8, 0.0), "palm", "flat")
		p.open = 0.4
		return
	var u := fmod(t, 0.72)
	var crouch := sin(clampf(u / 0.16, 0.0, 1.0) * PI) * 0.8 + sin(clampf((u - 0.52) / 0.20, 0.0, 1.0) * PI)
	var air := clampf((u - 0.14) / 0.38, 0.0, 1.0)
	var hop := 4.0 * air * (1.0 - air)
	var up := smoothstep(0.08, 0.24, u) * (1.0 - 0.35 * smoothstep(0.50, 0.70, u))
	if t > 1.44:
		hop = 0.0
		crouch *= 0.4
		up = 0.85 + 0.1 * sin(t * 9.0)
	_plant(p, [[1.0, Vector3(hh * 0.85, hop * 0.13 * H, -0.05 * H * hop), hop * 0.9, 0.2], [-1.0, Vector3(-hh * 0.85, hop * 0.13 * H, -0.12 * H * hop), hop * 1.1, 0.2]], 0.992, (0.15 * crouch + 0.05 * hop) * float(s.thigh + s.shin))
	_bend(p, 0.24 * crouch - 0.14 * hop, 0.0, 0.0, 0.3)
	for sg: float in [1.0, -1.0]:
		var n := "l" if sg > 0.0 else "r"
		p["sh_" + n] = Vector3(lerpf(0.55, -0.40, up), 0, sg * lerpf(0.25, 2.45, up))
		p["el_" + n] = Vector3(-lerpf(0.5, 0.75, up), 0, sg * 0.25 * up)
		p["hand_" + n] = Vector3(0.1, sg * 0.9 * up, 0)
		p["grip_" + n] = "fist"


## 击掌：先往后引，再拍上去，拍实停一下，弹回来。对门在跟前就拍在两人正中间
func _pose_five(p: Dictionary, t: float, face_dir: int) -> void:
	var H := height
	p.yaw = face_dir * deg_to_rad(72.0)
	var wind := smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(0.20, 0.34, t))
	var hit := smoothstep(0.18, 0.34, t) * (1.0 - smoothstep(0.52, 0.85, t))
	var to := Vector3(-0.02 * H, float(_hip_y) + float(_spec.torso) * 1.22, 0.36 * H)
	if mate.is_finite():
		var mid := (mate - global_position if is_inside_tree() else mate - position) * 0.5
		if absf(mid.x) < 0.9 * maxf(scale.x, 0.01) * H * 0.62:
			to = _here(p, Vector3(mid.x, 0, mid.z))
			to.y = (float(_hip_y) + float(_spec.torso) * 1.22)
	# 靠镜头里侧的那只手拍，免得挡脸
	var sg := 1.0 if face_dir > 0 else -1.0
	var back := Vector3(sg * 0.13 * H, to.y + 0.02 * H, -0.02 * H)
	var at := back.lerp(to, hit)
	_hand(p, sg, at, Vector3(0, 1.0, 0.12 - 0.5 * wind), Vector3(0, 0.05, 1.0), Vector3(sg * 1.0, -0.8, -0.2), "palm", "open", maxf(wind, hit))
	_hang(p, -sg, 0.0)
	var hh: float = _spec.hip_half
	p.z = 0.05 * H * hit - 0.02 * H * wind
	_plant(p, [[1.0, Vector3(hh * 0.7, 0, 0.09 * H if sg < 0.0 else -0.07 * H), 0.0 if sg < 0.0 else 0.35 * hit, 0.12], [-1.0, Vector3(-hh * 0.7, 0, 0.09 * H if sg > 0.0 else -0.07 * H), 0.0 if sg > 0.0 else 0.35 * hit, 0.12]], 0.99)
	_bend(p, 0.10 * hit - 0.10 * wind, -sg * 0.35 * hit + sg * 0.30 * wind, 0.0, -0.4)
	p.smile = 1.0
	p.open = 0.45 * hit
	p.happy = hit
	p.brow_up = 0.6


# ----------------------------------------------------------------------
# 做事
# ----------------------------------------------------------------------

## 0→1→0 的一下：a 起，b 到，c 开始回，d 回完
static func _beat(u: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, u) * (1.0 - smoothstep(c, d, u))


## 手上这件事做到第几秒。两个人一起坐下吃饭、一起炒菜，各有各的快慢，不能一个节拍抬筷子
func _beat_t() -> float:
	if not _lively() or not loop in MANNERED:
		return loop_t
	return loop_t * 0.91 if role == "qing" else loop_t * 1.04 + 1.3


func _pose_loop(p: Dictionary, lp: String, face_dir: int) -> void:
	var t := _beat_t()
	var s := _spec
	var H := height
	var hh: float = s.hip_half
	var home := float(-face_dir)
	var tor: float = s.torso
	var fd := float(face_dir)
	# 站着做事的台面：有桌子照桌子，没有就齐胯上头一点
	var top := _hip_y + tor * 0.22
	if place.has("table"):
		top = float(place.table) / maxf(scale.x, 0.01)
	match lp:
		"sit":
			_pose_sit(p)
			if look.get("fan", false):
				_fan(p, t)
			_add(p, "neck", Vector3(0.0, sin(t * 0.45) * 0.22 - fd * 0.15, 0.04))
			_bend(p, 0.0, 0.0, 0.03 * sin(t * 0.6), 0.5)
			p.smile = 0.4
		"wave":
			_pose_emote(p, "wave", face_dir)
		"write":
			_pose_write(p, t, face_dir)
		"read":
			if place.has("seat"):
				_pose_sit(p, false)
			else:
				_stand(p, home * 0.85, home)
			_bend(p, 0.12, 0.0, 0.0, 0.0)
			_add(p, "neck", Vector3(0.26 + 0.03 * sin(t * 0.7), -fd * 0.05, 0.03 * sin(t * 0.5)))
			var at := _on_chest(Vector3(0, -tor * 0.10, 0.215 * H))
			# 每六秒翻一页：右手拈起书角，带过去，再捋平
			var u := fmod(t, 6.0)
			var turn := smoothstep(4.6, 5.3, u) * (1.0 - smoothstep(5.55, 6.0, u))
			var wd: float = s.hr * 0.86
			for sg: float in [1.0, -1.0]:
				_hand(p, sg, at + Vector3(sg * wd, -0.028 * H, 0.0), Vector3(-sg * 0.45, 0.55, 0.70), Vector3(-sg * 0.35, 0.80, -0.50), Vector3(sg * 0.8, -1.0, -0.1), "palm", "cup")
			if turn > 0.01:
				var arc := at + Vector3(lerpf(-wd, wd * 0.55, turn), 0.02 * H + 0.05 * H * sin(turn * PI), -0.02 * H)
				_hand_over(p, -1.0, arc, Vector3(0.45, 0.35, 0.80), Vector3(0.35, -0.75, 0.2), Vector3(-0.8, -1.0, -0.1), "pinch", "pinch", turn)
			p.prop = "book"
			p.prop_at = at
			p.prop_rot = Vector3(0.80, 0, 0)
			# 眼睛一行行扫，到头跳回来
			p.look = Vector2(0.22 - 0.44 * fmod(t * 0.55, 1.0), -0.62)
			p.smile = 0.22
			p.brow_up = 0.35 * _beat(fmod(t, 9.0), 5.6, 6.0, 7.4, 8.0)
		"eat":
			_pose_eat(p, t, face_dir)
		"type", "piano":
			_pose_keys(p, t, face_dir, lp == "piano")
		"busy":
			_stand(p, home * (0.75 + 0.2 * sin(t * 0.8)), home)
			_bend(p, 0.16, 0.10 * sin(t * 1.5), 0.0, 0.9)
			for sg: float in [1.0, -1.0]:
				var q := t * 2.6 + (0.0 if sg > 0.0 else 1.9)
				_hand(p, sg, Vector3(sg * (0.075 + 0.030 * sin(q * 0.7)) * H, top + 0.030 * H * maxf(0.0, sin(q)), (0.215 + 0.030 * cos(q)) * H), Vector3(-sg * 0.35, -0.30, 0.90), Vector3(-sg * 0.25, -1.0, 0.0), Vector3(sg * 0.9, -0.5, -0.6), "tips", "tap")
			p.look = Vector2(0.1 * sin(t * 1.3), -0.6)
			p.brow_knit = 0.2
		"wash":
			# 搓衣服：两只手一前一后在盆里搓，身子跟着手一起一伏
			var q := t * 5.2
			_stand(p, 0.0, home, 1.25)
			_bend(p, 0.80 + 0.05 * sin(q), 0.0, 0.0, 0.05)
			for sg: float in [1.0, -1.0]:
				var r := sin(q) * sg
				_hand(p, sg, Vector3(sg * 0.042 * H, _hip_y - 0.085 * H + 0.012 * H * r, (0.245 + 0.036 * r) * H), Vector3(-sg * 0.35, -0.65, 0.65), Vector3(-sg * 0.35, -0.75, -0.4), Vector3(sg * 1.0, 0.1, -0.5), "palm", "hold")
			p.look = Vector2(0.0, -0.6)
			p.brow_knit = 0.15
		"cut", "scrub", "pour":
			Street.play(self, p, lp, t, home)
		"scroll", "ring", "selfie", "film", "haul", "rider":
			Now.play(self, p, lp, t, home)
		"kick":
			_pose_kick(p, t)
		"pass":
			_pose_pass(p, face_dir)
		"hop":
			_pose_hop(p, t)
		"fix":
			# 单膝点地修车：左手扶住，右手拧扳子，拧到头松一下再上劲
			_crouch(p, 1.0, true)
			var u := fmod(t, 1.5) / 1.5
			var pull := smoothstep(0.05, 0.50, u) - smoothstep(0.62, 0.95, u)
			_bend(p, 0.46 + 0.05 * pull, -0.10 * pull, 0.0, 0.3)
			p.yaw = _facing(fd * deg_to_rad(55.0))
			var hub := Vector3(-0.02 * H, 0.250 * H, 0.255 * H)
			if place.has("board"):
				hub = _here(p, place.board)
			_hand(p, 1.0, hub + Vector3(0.085 * H, 0.03 * H, -0.02 * H), Vector3(-0.25, 0.05, 1.0), Vector3(-1.0, 0, 0), Vector3(1.0, -0.4, -0.4), "palm", "hold")
			var ang := lerpf(0.9, -0.5, pull)
			_hand(p, -1.0, hub + Vector3(-0.030 * H, sin(ang) * 0.095 * H, -cos(ang) * 0.095 * H), Vector3(0.75, 0.0, 0.65), Vector3(0.2, -1.0, 0.1), Vector3(-1.0, 0.3, -0.4), "grip", "fist")
			p.prop = "wrench"
			p.prop_at = hub + Vector3(-0.030 * H, 0, 0)
			p.prop_rot = Vector3(ang, 0, 0)
			p.look = Vector2(-0.1, -0.5)
			p.brow_knit = 0.55 * pull + 0.2
			p.smile = 0.05
		"carry":
			# 搬箱子：重心往后仰，两手托住箱底两角，胳膊贴着肋骨；隔一会儿往上颠一下
			var jog := _beat(fmod(t, 4.2), 3.4, 3.6, 3.7, 4.0)
			_stand(p, 0.25 * sin(t * 0.9), home, 1.2)
			p.y = float(p.y) - 0.018 * H * (1.0 - jog)
			_bend(p, -0.16 - 0.05 * jog, 0.0, 0.0, -0.4)
			var at := Vector3(0, _hip_y + tor * 0.30 + 0.022 * H * jog, hh * 0.9 + 0.135 * H)
			for sg: float in [1.0, -1.0]:
				_hand(p, sg, at + Vector3(sg * 0.118 * H, -0.062 * H, 0.012 * H), Vector3(-sg * 0.45, -0.05, 0.90), Vector3(-sg * 0.55, 0.85, 0.0), Vector3(sg * 1.0, -0.6, -0.8), "palm", "cup")
				_add(p, "cl_l" if sg > 0.0 else "cl_r", Vector3(0, 0, -sg * 0.10))
			p.prop = "box"
			p.prop_at = at
			p.prop_rot = Vector3.ZERO
			p.brow_knit = 0.5
			p.smile = 0.0
			p.squint = 0.3
		"cook":
			# 掌勺：左手攥锅把，右手拿铲子画圈翻，隔几下颠一回锅
			var q := t * 4.6
			var toss := _beat(fmod(t, 5.0), 4.0, 4.2, 4.3, 4.6)
			_stand(p, home * 0.8, home)
			_bend(p, 0.16 - 0.10 * toss, 0.08 * sin(q), 0.0, 0.8)
			var pan := Vector3(-0.055 * H * _beside(), top + 0.035 * H * toss, 0.285 * H - 0.03 * H * toss)
			_hand(p, 1.0, pan + Vector3(0.125 * H, 0.020 * H, -0.045 * H), Vector3(-0.35, -0.10, 0.9), Vector3(-0.3, -1.0, 0.0), Vector3(1.0, -0.4, -0.7), "grip", "hold")
			_hand(p, -1.0, pan + Vector3(-0.055 * H + 0.030 * H * cos(q), 0.105 * H + 0.012 * H * sin(q), -0.030 * H + 0.025 * H * sin(q)), Vector3(0.45, -0.45, 0.75), Vector3(0.7, -0.4, -0.2), Vector3(-1.0, -0.6, -0.3), "grip", "hold")
			p.tool = "spatula"
			p.stick_at = p.ik_at_r
			p.stick_tip = pan + Vector3(-0.020 * H + 0.026 * H * cos(q), 0.012 * H, 0.025 * H * sin(q))
			p.prop = "pan"
			p.prop_at = pan
			p.prop_rot = Vector3(-0.30 * toss, 0, 0)
			p.yaw = _facing(fd * deg_to_rad(18.0))
			p.look = Vector2(0.0, -0.62)
			p.smile = 0.4
			p.squint = 0.25
		"fish":
			# 钓鱼：两手攥着竿，竿梢轻轻颤；隔一阵一抖一提
			var bite := _beat(fmod(t, 8.0), 6.2, 6.45, 6.9, 7.6)
			if place.has("seat"):
				_pose_sit(p, false)
			else:
				_stand(p, home * 0.85, home)
			_bend(p, 0.06 - 0.20 * bite, 0.0, 0.0, 0.0)
			var at := Vector3(-0.03 * H, _hip_y + float(p.y) + tor * (0.30 + 0.16 * bite), 0.20 * H - 0.03 * H * bite)
			_hand(p, -1.0, at, Vector3(0.55, -0.10, 0.80), Vector3(0.75, -0.2, -0.6), Vector3(-1.0, -0.7, -0.2), "grip", "hold")
			_hand(p, 1.0, at + Vector3(0.015 * H, -0.058 * H, -0.085 * H), Vector3(-0.75, 0.10, 0.60), Vector3(-0.4, 0.75, -0.5), Vector3(1.0, -0.6, -0.2), "grip", "hold")
			p.yaw = _facing(fd * deg_to_rad(62.0))
			p.prop = "rod"
			p.prop_at = at
			p.prop_rot = Vector3(0.05 * sin(t * 1.3) - 0.45 * bite + 0.02 * sin(t * 17.0) * bite, 0, 0)
			# 水在里头，人侧背着镜头：脸往回转一点，看得见侧脸
			var away := maxf(0.0, absf(float(p.yaw)) - 1.45) * signf(float(p.yaw))
			_add(p, "neck", Vector3(0.0, -clampf(away, -0.62, 0.62), 0.0))
			_add(p, "chest", Vector3(0.0, -clampf(away * 0.25, -0.16, 0.16), 0.0))
			p.look = Vector2(0.0, -0.15)
			p.wide = bite
			p.brow_up = bite
			p.open = 0.3 * bite
		"chess":
			_pose_chess(p, t, face_dir)
		"talk":
			_pose_talk(p, t, face_dir)
		"sing":
			# 唱：气从肚子往上提，一手按着胸口，一手随着句子送出去，唱到长音闭眼
			var ph := t * 1.35
			var long := smoothstep(0.35, 0.8, sin(ph * 0.5))
			var out := 0.5 + 0.5 * sin(ph)
			_stand(p, home * 0.7 + 0.2 * sin(ph * 0.5), home)
			_bend(p, -0.10 - 0.05 * long, fd * -0.06 * out, 0.04 * sin(ph * 0.5), 0.7)
			_hand(p, 1.0, _on_chest(Vector3(0.012 * H, 0.0, 0.098 * H)), Vector3(-0.85, 0.35, -0.1), Vector3(0, 0, -1), Vector3(1.0, -0.8, -0.1), "palm", "drape")
			_hand(p, -1.0, _on_chest(Vector3((-0.17 - 0.09 * out) * H, (-0.02 + 0.11 * out) * H, (0.20 + 0.05 * out) * H)), Vector3(-0.35, 0.25, 0.85), Vector3(0.25, 1.0, 0.1), Vector3(-0.8, -1.0, -0.2), "palm", "cup")
			var syl := absf(sin(t * 3.4))
			p.open = 0.30 + 0.35 * syl + 0.25 * long
			p.round = 0.8 * smoothstep(0.2, 0.7, sin(t * 1.7 + 1.0))
			p.blink = long * 0.95
			p.brow_up = 0.3 + 0.5 * long
			p.smile = 0.4
		"kite":
			# 放风筝：一手举高扯着线，一手在胸前攥着线轴；身子往后仰，跟着一拽一松
			var tug := _beat(fmod(t, 2.4), 0.2, 0.5, 0.7, 1.5)
			_stand(p, home * (0.7 + 0.2 * tug), home, 1.15)
			_bend(p, -0.16 - 0.08 * tug, 0.0, 0.0, 0.8)
			_add(p, "neck", Vector3(-0.32 if _fit.is_empty() else -0.18, -fd * 0.10, 0.06))
			_hand(p, -1.0, _on_chest(Vector3(-(0.13 if stage != "childhood" else 0.215) * H, (0.335 - 0.07 * tug) * H, (0.17 - 0.05 * tug) * H)), Vector3(0.30, 0.85, 0.35), Vector3(0.7, 0.0, 0.5), Vector3(-1.0, -0.4, 0.1), "pinch", "pinch")
			_hand(p, 1.0, _on_chest(Vector3(0.050 * H, (-0.045 - 0.025 * tug) * H, 0.185 * H)), Vector3(-0.75, 0.10, 0.60), Vector3(-0.3, 0.3, -0.9), Vector3(1.0, -0.8, 0.0), "grip", "hold")
			p.smile = 0.9
			p.open = 0.25 + 0.2 * tug
			p.brow_up = 0.8
			p.look = Vector2(0.15 * sin(t * 0.8), 0.75)
		"gaze":
			_pose_gaze(p, t, face_dir)
		"exercise":
			_pose_exercise(p, t, home)
		"chalk":
			# 写板书：踮着够高处，一笔一顿往右写，写完一截退半步看看
			var u := fmod(t, 7.0)
			var see := _beat(u, 5.3, 5.8, 6.4, 6.9)
			var x := fmod(u, 5.3) / 5.3
			var stroke := sin(t * 8.0) * (1.0 - see)
			_stand(p, -fd * (0.6 - 0.9 * x) * (1.0 - see), home)
			_bend(p, -0.05 - 0.05 * see, 0.0, 0.0, 0.2)
			_hand(p, -1.0, _on_chest(Vector3((-0.10 + 0.13 * x + (0.085 if face_dir > 0 else 0.0)) * H, ((0.20 if face_dir < 0 else (0.12 if stage == "childhood" else 0.245)) + 0.018 * stroke) * H, 0.25 * H)).lerp(_on_chest(Vector3(-0.10 * H, -0.05 * H, 0.14 * H)), see), Vector3(0.25, 0.55, 0.80), Vector3(0.55, -0.25, 0.8), Vector3(-1.0, -0.8, 0.0), "pinch", "pinch")
			_hand(p, 1.0, _on_hips(Vector3(hh * 1.08, 0.070 * H, hh * 0.1)), Vector3(-0.35, -0.42, 0.85), Vector3(-1, -0.25, -0.2), Vector3(1.0, 0.0, -0.45), "palm", "drape")
			p.yaw = _facing(fd * deg_to_rad(58.0 if face_dir < 0 else 72.0))      # 朝右写的时候右手靠镜头：身子多转一点、手往高处够，别挡住脸
			p.look = Vector2(0.0, 0.25)
			p.brow_knit = 0.3 * (1.0 - see)
			p.smile = 0.2 + 0.4 * see
		"brush":
			# 蹲着在地上写画：左手撑着膝盖，右手拿笔慢慢拖一笔、提起来、再落
			_crouch(p, 1.0)
			var u := fmod(t, 2.6) / 2.6
			var drag := smoothstep(0.10, 0.70, u) - smoothstep(0.78, 1.0, u)
			var lift := _beat(u, 0.70, 0.80, 0.92, 1.02)
			_bend(p, 0.62, 0.10 * drag, 0.0, 0.25)
			var tip := Vector3((-0.13 + 0.20 * drag) * H, (0.012 + 0.05 * lift) * H, (0.285 - 0.04 * sin(drag * PI)) * H)
			var gripat := tip + Vector3(-0.034 * H, 0.155 * H, -0.050 * H)
			_hand(p, -1.0, gripat, Vector3(0.35, -0.75, 0.55), Vector3(0.75, -0.2, -0.3), Vector3(-1.0, 0.2, -0.2), "pinch", "pinch")
			_hand(p, 1.0, _rel(j.kn_l) * Vector3(0, 0.0, float(s.leg_r) * 1.1), Vector3(-0.35, -0.5, 0.75), Vector3(-0.2, -0.9, -0.3), Vector3(1.0, 0.1, -0.3), "palm", "drape")
			p.prop = "pen"
			p.prop_at = gripat
			p.prop_rot = Vector3(-0.32, 0, 0.22)
			p.prop_len = 1.9
			p.look = Vector2(0.1 * drag, -0.6)
			p.smile = 0.3
		"knit", "fan", "call", "flyer", "camera", "conduct", "sweep":
			_pose_trade(p, lp, t, face_dir)
		_:
			_stand(p, home * 0.8, home)
			_stance(p, "hang", home * 0.8)


## 街坊的营生：织毛衣、摇蒲扇、吆喝、发传单、拍照、指挥、扫地。每样都有个歇气的空当，不是一个动作转到底
func _pose_trade(p: Dictionary, lp: String, t: float, face_dir: int) -> void:
	var H := height
	var fd := float(face_dir)
	var home := -fd
	var hh: float = _spec.hip_half
	p.yaw = _facing(fd * deg_to_rad(34.0))
	match lp:
		"knit":
			# 两根针在肚子前头一挑一绕，织一阵低头数数针脚，再抬眼看看街面
			_pose_sit(p, false)
			var u := fmod(t, 7.0)
			var see := _beat(u, 4.6, 5.1, 6.2, 6.8)
			var q := t * 7.0
			_bend(p, 0.16 - 0.08 * see, 0.0, 0.0, 0.0)
			_add(p, "neck", Vector3(0.24 * (1.0 - see), -fd * 0.35 * see, 0.0))
			var at := _on_chest(Vector3(0.0, -0.012 * H, 0.215 * H))
			for sg: float in [1.0, -1.0]:
				var k := (0.5 + 0.5 * sin(q + (0.0 if sg > 0.0 else PI))) * (1.0 - see)
				_hand(p, sg, at + Vector3(sg * (0.034 - 0.010 * k) * H, 0.010 * H * k, 0.006 * H * k), Vector3(-sg * 0.62, 0.05, 0.75), Vector3(-sg * 0.35, -0.85, 0.25), Vector3(sg * 0.85, -1.0, -0.2), "pinch", "pinch")
			p.prop = "knit"
			p.prop_at = at
			p.prop_rot = Vector3(0.10 * sin(q), 0.0, 0.06 * sin(q * 0.5))
			p.look = Vector2(0.0, -0.65).lerp(Vector2(fd * 0.35, 0.05), see)
			p.smile = 0.25 + 0.3 * see
		"fan":
			# 蒲扇：手腕带着扇，一下一下往胸口送风；另一只手搭在膝盖上
			_pose_sit(p, false)
			var q := t * 3.4
			var slow := 0.55 + 0.45 * sin(t * 0.5)
			var sw := sin(q) * (0.35 + 0.65 * slow)
			_bend(p, -0.02, 0.0, 0.03 * sin(t * 0.5), 0.4)
			_add(p, "neck", Vector3(0.02, -fd * 0.18 + 0.22 * sin(t * 0.4), 0.05))
			var grip := _on_chest(Vector3((-0.105 + 0.012 * sw) * H, -0.045 * H, (0.165 + 0.014 * sw) * H))
			_hand(p, -1.0, grip, Vector3(0.62, 0.30, 0.55), Vector3(0.45, -0.55, -0.55), Vector3(-0.7, -1.0, 0.0), "grip", "hold")
			var lap := _rel(j.th_l)
			_hand(p, 1.0, lap * Vector3(0, -float(_spec.thigh) * (0.62 if stage == "old" else 0.72), float(_spec.leg_r) * 1.12), Vector3(-0.25, -0.35, 0.9), Vector3(-0.1, -0.95, -0.2), Vector3(1.0, 0.0, -0.4), "palm", "drape")
			p.prop = "fan"
			p.prop_at = grip
			p.prop_rot = Vector3(-0.25 - 0.38 * sw, 0.35, -0.30)
			p.look = Vector2(0.25 * sin(t * 0.4), -0.05)
			p.squint = 0.35
			p.smile = 0.5
		"call":
			# 吆喝：吸一口气往后仰，手拢在嘴边喊出去，另一只手往摊子上一引；喊完听听有没有人应
			var u := fmod(t, 5.2)
			var go := _beat(u, 0.3, 0.85, 2.5, 3.1)
			var push := _beat(u, 0.75, 1.0, 2.2, 2.6)
			_stand(p, home * (0.8 - 0.5 * go), home)
			_bend(p, -0.09 * _beat(u, 0.2, 0.55, 0.7, 1.0) + 0.11 * push, 0.10 * fd * go, 0.0, 0.7)
			_add(p, "neck", Vector3(-0.10 * push, -fd * 0.12, 0.0))
			_hand(p, 1.0, (_on_hips(Vector3(hh * 1.10, 0.070 * H, hh * 0.1))).lerp(_on_head(Vector3(0.80, -1.12, 1.02)), go), Vector3(-0.30, lerpf(-0.42, 0.85, go), lerpf(0.85, 0.42, go)), Vector3(-1.0, -0.15, lerpf(-0.2, 0.15, go)), Vector3(1.0, lerpf(0.0, -0.9, go), lerpf(-0.45, 0.1, go)), "palm", "cup" if go > 0.4 else "drape")
			_hand(p, -1.0, _on_chest(Vector3((-0.150 - 0.055 * push) * H, (-0.105 + 0.045 * push) * H, (0.100 + 0.085 * push) * H)), Vector3(-0.35, 0.05, 0.9), Vector3(0.30, lerpf(-0.2, 0.95, push), 0.0), Vector3(-0.8, -1.0, -0.3), "palm", "cup" if push > 0.4 else "relax")
			p.open = push * (0.55 + 0.25 * sin(t * 6.0))
			p.brow_up = 0.6 * go
			p.look = Vector2(fd * 0.25 * (1.0 - go), 0.05)
			p.smile = 0.35
		"flyer":
			# 发传单：左胳膊托着一沓，右手抽一张递出去，身子跟着往前一送，没人接就收回来
			var u := fmod(t, 3.4)
			var give := _beat(u, 0.5, 1.0, 1.9, 2.4)
			_stand(p, home * (0.8 - 0.9 * give), home)
			_bend(p, 0.03 + 0.13 * give, 0.12 * fd * give, 0.0, 0.7)
			var pile := _on_chest(Vector3(0.050 * H, -0.095 * H, 0.140 * H))
			_hand(p, 1.0, pile, Vector3(-0.80, 0.05, 0.55), Vector3(-0.1, 0.95, 0.0), Vector3(1.0, -1.0, -0.2), "palm", "cup")
			var out := (pile + Vector3(-0.035, 0.022, 0.012) * H).lerp(_on_chest(Vector3(-0.075 * H, -0.015 * H, 0.300 * H)), give)
			_hand(p, -1.0, out, Vector3(0.35, 0.05, 0.9), Vector3(0.5, -0.75, 0.0), Vector3(-0.7, -1.0, -0.1), "pinch", "pinch")
			p.prop = "flyer"
			p.prop_at = out
			p.prop_rot = Vector3(-0.25 - 0.55 * give, 0.0, 0.12)
			p.look = Vector2(fd * 0.10, 0.05 - 0.5 * (1.0 - give))
			p.open = 0.35 * _beat(u, 0.8, 1.0, 1.5, 1.8) * absf(sin(t * 9.0))
			p.smile = 0.75
			p.brow_up = 0.5 * give
		"camera":
			# 拍照：端起来贴着眼，胳膊肘夹住肋骨稳住，按一下，放下来看看景再找下一张
			var u := fmod(t, 6.0)
			var eye := _beat(u, 0.4, 1.0, 3.6, 4.2)
			var snap := _beat(u, 2.5, 2.58, 2.68, 2.85)
			_stand(p, home * 0.35, home, 1.2)
			_bend(p, 0.05 + 0.07 * eye, 0.0, 0.0, 0.4)
			var cam_at := _on_chest(Vector3(0.0, -0.050 * H, 0.150 * H)).lerp(_on_head(Vector3(0.0, 0.02, 1.42)), eye)
			for sg: float in [1.0, -1.0]:
				_hand(p, sg, cam_at + Vector3(sg * 0.036 * H, -0.010 * H, -0.006 * H), Vector3(-sg * 0.40, 0.55, 0.65), Vector3(-sg * 0.95, 0.10, 0.05), Vector3(sg * 0.45, -1.0, 0.0), "pinch", "pinch")
			p.prop = "camera"
			p.prop_at = cam_at
			p.prop_rot = Vector3(lerpf(0.35, -0.02, eye) + 0.02 * snap, 0.0, 0.0)
			p.squint = 0.6 * eye
			p.look = Vector2(0.0, 0.0).lerp(Vector2(fd * 0.35, 0.15), 1.0 - eye)
			p.smile = 0.3 + 0.3 * (1.0 - eye)
		"conduct":
			# 指挥四拍：下、里、外、上；两只手对着打，左手隔一句往上托一把
			var b := t * 1.75
			var bar := fmod(b, 4.0)
			var k := int(floor(bar))
			var e := smoothstep(0.0, 0.8, bar - float(k))
			var pts := [Vector2(0.085, 0.235), Vector2(0.100, 0.010), Vector2(0.030, 0.085), Vector2(0.190, 0.100), Vector2(0.085, 0.235)]
			var at: Vector2 = (pts[k] as Vector2).lerp(pts[k + 1], e) + Vector2(0.0, -0.022 * sin(e * PI))
			var lift := _beat(fmod(b, 16.0), 11.6, 12.4, 14.6, 15.6)
			_stand(p, home * 0.5 * sin(b * PI * 0.25), home, 1.1)
			_bend(p, 0.05 - 0.07 * lift + 0.03 * cos(b * TAU), 0.06 * sin(b * PI * 0.5), 0.0, 0.5)
			_hand(p, -1.0, _on_chest(Vector3((-0.045 - at.x) * H, at.y * H, 0.205 * H)), Vector3(0.18, 0.42, 0.85), Vector3(0.25, -0.9, 0.2), Vector3(-1.0, -0.7, 0.0), "pinch", "pinch")
			_hand(p, 1.0, _on_chest(Vector3((0.045 + at.x) * H, at.y * H, 0.205 * H).lerp(Vector3(0.150, 0.130, 0.200) * H, lift)), Vector3(-0.18, 0.42, 0.85), Vector3(-0.25, lerpf(-0.9, 0.9, lift), 0.2), Vector3(1.0, -0.7, 0.0), "palm", "cup")
			p.stick_at = p.ik_at_r
			p.stick_tip = (p.ik_at_r as Vector3) + Vector3(0.10, 0.45, 0.80) * 0.2 * H
			p.tool = "baton"
			p.blink = 0.8 * lift
			p.open = 0.20 + 0.25 * absf(sin(b * PI * 0.5))
			p.brow_up = 0.3 + 0.6 * lift
			p.smile = 0.5
		"sweep":
			# 扫地：扫帚头贴着地往一边带，带到头提起来收回；上手管方向、下手管劲
			var u := fmod(t, 1.9) / 1.9
			var go := smoothstep(0.05, 0.62, u) - smoothstep(0.70, 1.0, u)
			var up := _beat(u, 0.62, 0.74, 0.88, 1.0)
			_stand(p, home * (0.9 - 1.6 * go), home, 1.25)
			_bend(p, 0.30, 0.20 - 0.40 * go, 0.0, 0.3)
			var tip := Vector3((0.10 - 0.30 * go) * H, (0.012 + 0.045 * up) * H, 0.27 * H)
			var high := _on_chest(Vector3(0.015 * H, -0.045 * H, 0.135 * H))
			var low := high.lerp(tip, 0.19)
			_hand(p, 1.0, high, Vector3(-0.75, -0.15, 0.55), Vector3(-0.3, -0.75, -0.5), Vector3(1.0, -0.5, -0.1), "grip", "hold")
			_hand(p, -1.0, low, Vector3(0.65, -0.35, 0.65), Vector3(0.75, -0.15, -0.5), Vector3(-1.0, -0.6, -0.2), "grip", "hold")
			p.stick_at = tip + (low - tip).normalized() * 0.375 * H
			p.stick_tip = tip
			p.tool = "broom"
			p.look = Vector2(0.15 - 0.3 * go, -0.6)
			p.smile = 0.1


## 写字：有桌子就坐下趴在桌上写；没有就把本子架在左胳膊上写。笔尖一直在纸上
func _pose_write(p: Dictionary, t: float, face_dir: int) -> void:
	var H := height
	var fd := float(face_dir)
	var line := fmod(t, 3.2) / 3.2
	var x := smoothstep(0.0, 0.86, line) - smoothstep(0.90, 1.0, line)
	var jot := Vector3(0.006 * sin(t * 13.0), 0.0, 0.007 * cos(t * 17.0)) * H * (1.0 - smoothstep(0.84, 0.9, line))
	var think := _beat(fmod(t + 2.0, 11.0), 8.2, 8.7, 10.2, 10.8)
	var pad: Vector3
	if place.has("table"):
		var top := float(place.table) / maxf(scale.x, 0.01)
		if place.has("seat"):
			_pose_sit(p, false)
		else:
			_stand(p, -fd * 0.85, -fd)
		var far := float(place.get("edge", 0.24 * scale.x)) / maxf(scale.x, 0.01)
		var raw := Rank.raw(skill)
		var sure := Rank.sure(skill)
		# 生手趴着写，鼻子快碰着纸；高手坐得直，纸推得远，低一低眼就看见了
		_bend(p, 0.34 - 0.18 * think * (1.0 - raw) + 0.20 * raw - 0.17 * sure, 0.0, 0.05 * raw, 0.30)
		Rank.bearing(self, p, 0.45)
		pad = Vector3(0, top + 0.008, far + 0.11 * H)
		_hand(p, 1.0, pad + Vector3(0.095 * H, 0.012, -0.012 * H), Vector3(-0.72, -0.10, 0.68), Vector3(0, -1, 0), Vector3(1.0, -0.2, -0.5), "palm", "flat")
		if raw > 0.02:
			# 写不出来：左手托着腮帮子，整个脑袋的分量都搁在手上
			_hand_over(p, 1.0, _on_head(Vector3(0.62, -0.72, 0.42)), Vector3(0.10, 0.95, -0.15), Vector3(-0.85, 0.30, -0.30), Vector3(0.75, -1.0, 0.35), "palm", "drape", raw)
			_add(p, "neck", Vector3(0.0, 0.0, -0.14 * raw))
		p.own_pile_pen = Transform3D(Basis(Vector3.UP, 0.22), pad + Vector3(-0.235 * H, 0.0, 0.055 * H))
		p.prop_rot = Vector3(PI * 0.5, 0, 0)
	elif place.has("seat"):
		# 有凳子没桌子：本子垫在腿上
		_pose_sit(p, false)
		_bend(p, 0.30 - 0.20 * think, 0.0, 0.0, 0.30)
		Rank.bearing(self, p)
		pad = Vector3(0.012 * H, _hip_y + float(p.y) + float(_spec.leg_r) * 1.45 + 0.022 * H, float(_spec.thigh) * 0.74)
		_hand(p, 1.0, pad + Vector3(0.062 * H, 0.004 * H, 0.0), Vector3(-0.60, -0.15, 0.75), Vector3(-0.2, -1.0, 0), Vector3(1.0, -0.4, -0.4), "palm", "drape")
		p.prop_rot = Vector3(PI * 0.5 - 0.22, 0, 0)
	else:
		_stand(p, -fd * 0.85, -fd)
		_bend(p, 0.10, 0.0, 0.0, 0.0)
		Rank.bearing(self, p)
		_add(p, "neck", Vector3(0.30 - 0.40 * think, 0.10, 0.04))
		pad = _on_chest(Vector3(0.030 * H, -float(_spec.torso) * 0.20, 0.170 * H))
		_hand(p, 1.0, pad + Vector3(0.055 * H, -0.045 * H, 0.0), Vector3(-0.72, 0.30, 0.62), Vector3(-0.25, 0.80, -0.55), Vector3(1.0, -0.9, 0.0), "palm", "cup")
		p.prop_rot = Vector3(1.05, 0, 0)
	var rot := Basis.from_euler(p.prop_rot)
	var nib := pad + rot * (Vector3((0.030 - 0.070 * x) * H, 0.022 * H, -0.006 * H)) + rot * Vector3(jot.x, jot.z, 0.0)
	nib = nib.lerp(_on_head(Vector3(-0.30, -1.12, 1.30) if _fit.get("flat", false) else Vector3(-0.35, -0.78, 1.25)), think)   # 想不出来：笔杆抵着下巴
	var grip := nib + (rot * Vector3(0.0, 0.0, -1.0) * 0.040 + Vector3(-0.012, 0.014, -0.012)) * H * (1.0 - think * 0.5)
	# 写的时候手指朝下、朝前；想的时候手抬到下巴底下，手指朝上
	_hand(p, -1.0, grip, Vector3(0.55, -0.40, 0.68).lerp(Vector3(0.42, 0.88, 0.05), think), Vector3(0.70, -0.55, -0.25).lerp(Vector3(0.55, 0.0, -0.85), think), Vector3(-1.0, -0.7, -0.4).lerp(Vector3(-0.6, -1.0, 0.15), think), "pinch", "pinch")
	p.prop = "pad"
	p.prop_at = pad
	p.pen_at = grip
	p.look = Vector2(0.10 - 0.25 * x, -0.68).lerp(Vector2(0.45, 0.45), think)
	p.brow_knit = 0.22 + 0.40 * think
	p.smile = 0.05


## 吃：碗端到胸口，筷子夹一口送到嘴边，头迎上去；嚼的时候筷子落回碗里，眼睛抬起来看人
func _pose_eat(p: Dictionary, t: float, face_dir: int) -> void:
	var H := height
	var fd := float(face_dir)
	if place.has("seat"):
		_pose_sit(p, false)
	else:
		_stand(p, -fd * 0.85, -fd)
	var u := fmod(t, 2.6) / 2.6
	var up := _beat(u, 0.16, 0.36, 0.46, 0.66)
	var dig := _beat(u, 0.66, 0.74, 0.80, 0.98) * sin(t * 14.0)
	_bend(p, 0.10 + 0.06 * up, 0.0, 0.0, 0.0)
	_add(p, "neck", Vector3(0.14 + 0.16 * up, -fd * 0.06, 0.0))
	# 桌子对面近近地坐着人：碗往怀里收，不然两只碗、两双筷子在桌子当中打架
	var gap := mate.distance_to(global_position) / maxf(scale.x, 0.01) if mate.is_finite() and is_inside_tree() else INF
	var bowl := _on_chest(Vector3(0.045 * H, 0.012 * H + 0.050 * H * up, (0.125 if gap < 0.9 and place.has("seat") else 0.165) * H))
	_hand(p, 1.0, bowl + Vector3(0.010 * H, -0.012 * H, 0.0), Vector3(-0.55, 0.15, 0.80), Vector3(-0.15, 1.0, -0.1), Vector3(1.0, -1.0, 0.0), "palm", "cup")
	var mouth := _on_head(Vector3(-0.02, -0.72 if _fit.get("flat", false) else -0.66, 1.08))
	var tip := (bowl + Vector3(-0.012 * H, 0.040 * H + 0.006 * H * dig, 0.0)).lerp(mouth, up)
	# 送到嘴边时手停在下巴底下、筷子斜着往上送：手越低肘越低，剪影里脸不被胳膊挡住
	var grip := tip + Vector3(-0.074, lerpf(0.050, -0.058, up), lerpf(0.036, 0.030, up)) * H
	_hand(p, -1.0, grip, Vector3(0.78, lerpf(-0.25, 0.20, up), 0.05), Vector3(0.30, -0.70, -0.60), Vector3(-0.35, -1.0, 0.0), "pinch", "pinch")
	p.prop = "bowl"
	p.prop_at = bowl
	p.prop_rot = Vector3.ZERO
	p.stick_at = grip
	p.stick_tip = tip
	var chew := smoothstep(0.50, 0.56, u) + (1.0 - smoothstep(0.10, 0.18, u))
	p.open = 0.60 * _beat(u, 0.26, 0.35, 0.40, 0.47) + 0.10 * absf(sin(t * 8.5)) * clampf(chew, 0.0, 1.0)
	p.smile = 0.55
	p.look = Vector2(0.0, -0.62).lerp(Vector2(0.4 * fd, 0.05), _beat(u, 0.50, 0.55, 0.80, 0.86))
	p.squint = 0.35 * clampf(chew, 0.0, 1.0)
	p.brow_up = 0.4 * up


## 敲键盘、弹琴：手腕稳着，手指一下一下点；弹琴胳膊横着走，重音落下去身子也跟着
func _pose_keys(p: Dictionary, t: float, face_dir: int, piano: bool) -> void:
	var H := height
	var fd := float(face_dir)
	_pose_sit(p, false)
	var top: float = _hip_y + float(p.y) + float(_spec.torso) * 0.34
	if place.has("table"):
		top = float(place.table) / maxf(scale.x, 0.01) + 0.012 * H
	var far := float(place.get("edge", 0.0)) / maxf(scale.x, 0.01)
	far = (far + 0.055 * H) if far > 0.0 else 0.235 * H
	if not place.has("table") or piano:
		# 跟前没有桌子：自己带一张小桌摆打字机，弹琴就是一架脚踏风琴
		p.own_desk = Vector3(0.0, top, far)
		p.own_desk_kind = "organ" if piano else "typer"
	var swell := sin(t * 1.1)
	_bend(p, (0.16 + 0.06 * swell) if piano else 0.14, 0.05 * swell if piano else 0.0, 0.03 * swell if piano else 0.0, 0.5)
	for sg: float in [1.0, -1.0]:
		var n := "l" if sg > 0.0 else "r"
		var q := t * (5.5 if piano else 10.0) + (0.0 if sg > 0.0 else 1.7)
		var hit := maxf(0.0, sin(q))
		var x := sg * 0.060 * H
		if piano:
			x = sg * (0.115 + 0.055 * sin(t * 0.9 + sg)) * H
		_hand(p, sg, Vector3(x, top + (0.030 if piano else 0.010) * H * hit, far + 0.008 * H * sin(q * 0.5)), Vector3(-sg * (0.10 if piano else 0.28), -0.22, 1.0), Vector3(-sg * 0.10, -1.0, 0.0), Vector3(sg * 0.55, -1.0, -0.4), "tips", "tap")
		p["tap_" + n] = Vector2(-0.28 * maxf(0.0, sin(q * 1.3)), -0.28 * maxf(0.0, sin(q * 1.3 + 1.9)))
	if piano:
		p.look = Vector2(0.3 * sin(t * 0.9), -0.45)
		p.blink = 0.9 * smoothstep(0.75, 0.95, swell)
		p.smile = 0.45
		p.brow_up = 0.4 * maxf(0.0, swell)
	else:
		# 盯着屏幕，偶尔低头看一眼键盘
		p.look = Vector2(0.06 * sin(t * 2.0), -0.05 if sin(t * 0.8) > -0.6 else -0.6)
		p.brow_knit = 0.25
		p.smile = 0.05
	p.yaw = _facing(fd * deg_to_rad(40.0))


## 下棋：一人一步。轮到我：看一眼、伸手拈起自己这边一颗、走一个弧落到棋盘中间、按实、收手；轮到对门：手托着下巴想。
func _pose_chess(p: Dictionary, t: float, face_dir: int) -> void:
	var H := height
	var fd := float(face_dir)
	var k := maxf(scale.x, 0.01)
	_pose_sit(p, false)
	p.yaw = _facing(fd * deg_to_rad(74.0))
	var c := Vector3(0, 0.42 * H, 0.33 * H)
	if place.has("board"):
		c = _here(p, place.board)
		if bool(place.get("crate", false)):
			p.own_crate = c
	var T := 8.0
	var u := fmod(_t + (0.0 if role != "mei" else T * 0.5), T)
	var go := _beat(u, 0.6, 1.25, 3.1, 3.8)
	var carry := smoothstep(1.55, 2.35, u)
	var press := _beat(u, 2.35, 2.48, 2.62, 2.8)
	# 孩子胳膊短：往凳子前沿挪一挪，走子时整个人趴过去，子也落在棋盘自己这半边
	var short := maxf(0.0, Vector2(c.x, c.z).length() - 0.33 * H)
	p.z = float(p.z) + minf(short * 0.35, 0.07 * H)
	_bend(p, 0.26 + (0.12 + clampf(short * 2.4, 0.0, 0.42)) * go, 0.0, 0.0, -0.10)
	_add(p, "neck", Vector3(0.18, -fd * 0.30, 0.04))
	# 走子用靠镜头这边的手，托腮用里侧的手：脸不挡
	var near := -1.0 if fd > 0.0 else 1.0
	var from := c + Vector3(near * 0.040 * H, 0.0, -0.085 * H)
	var to := c + Vector3(near * 0.006 * H, 0.0, 0.004 * H - minf(short * 0.75, 0.13))
	var at := from.lerp(to, carry) + Vector3(0, (0.012 + 0.055 * sin(carry * PI)) * H - 0.008 * H * press, 0)
	var thigh_y := _hip_y + float(p.y) + float(_spec.leg_r) * 1.18
	var rest := Vector3(near * float(_spec.hip_half) * 0.9, thigh_y, float(_spec.thigh) * 0.72)
	if go > 0.01:
		var lift := Vector3(0, 0.05 * H * sin(go * PI), 0)
		_hand(p, near, rest.lerp(at, go) + lift, Vector3(-near * 0.30, -0.34 * go - 0.2, 0.90), Vector3(-near * 0.45, -0.95, 0.0), Vector3(near * 0.8, -0.6, -0.3), "pinch" if go > 0.35 else "palm", "pinch" if go > 0.35 else "drape")
	else:
		_hand(p, near, rest, Vector3(-near * 0.22, -0.25, 0.95), Vector3(0, -1, -0.15), Vector3(near * 1.0, 0.0, -0.5), "palm", "drape")
	# 另一只手：胳膊肘支在桌沿，手托着下巴；自己走子时放下来搭在桌边
	var chin := _on_head(Vector3(-near * 0.42, -0.98, 0.62))
	var edge := c + Vector3(-near * 0.085 * H, 0.012 * H, -0.135 * H)
	_hand(p, -near, chin.lerp(edge, go), Vector3(near * lerpf(0.10, 0.75, go), lerpf(0.95, -0.05, go), lerpf(0.10, 0.60, go)), Vector3(near * lerpf(0.55, 0.0, go), lerpf(0.35, -1.0, go), lerpf(-0.75, 0.0, go)), Vector3(-near * 0.55, -1.0, 0.45), "palm", "drape")
	p.prop = "stone" if go > 0.35 and u > 1.45 and u < 2.62 else ""
	p.prop_at = at
	p.prop_rot = Vector3.ZERO
	# 落完子抬眼看对门一下，得意
	var smug := _beat(u, 2.7, 2.9, 4.0, 4.4)
	p.look = Vector2(-fd * 0.05, -0.58).lerp(Vector2(fd * 0.30, 0.12), smug)
	p.smile = 0.12 + 0.65 * smug
	p.brow_knit = 0.45 * (1.0 - smug) * (1.0 - go * 0.5)
	p.brow_up = 0.5 * smug


## 说话：一人说一人听。说的人手跟着重音走，听的人点头；几个手势轮着来，不是一只胳膊上下摆
func _pose_talk(p: Dictionary, t: float, face_dir: int) -> void:
	var H := height
	var fd := float(face_dir)
	var home := -fd
	p.yaw = _facing(fd * deg_to_rad(56.0))
	if _can_act("talk") and not place.has("seat"):
		_act(p, "talk", _t + (4.0 if role == "mei" else 0.0), face_dir)
		p.yaw = _facing(fd * deg_to_rad(44.0))
		return
	var T := 7.6
	var clock := _t + (T * 0.5 if role == "mei" or role == "folk" and stage == "old" else 0.0)
	var u := fmod(clock, T)
	var mine := _beat(u, 0.1, 0.5, 3.6, 4.1) if role != "folk" else _beat(u, 0.1, 0.8, 4.3, 5.1)
	var beat := maxf(0.0, sin(t * 4.4)) * mine
	var sat := place.has("seat")
	if sat:
		_pose_sit(p)
	else:
		_stand(p, home * (0.80 - 0.25 * mine * sin(t * 0.9)), home)
	_bend(p, 0.05 + 0.05 * mine * sin(t * 2.2), -fd * 0.05, 0.03 * sin(t * 1.1), 0.0)
	_add(p, "neck", Vector3(0.05 * beat, -fd * 0.22, 0.05 * sin(t * 1.3)))
	var kind := (int(floor(clock / T)) + int(_seed * 7.0)) % 3      # 换手势赶在换人说话的当口，不能比画到一半换
	var sg := -1.0 if fd > 0.0 else 1.0
	if not sat:
		_stance(p, _stance_kind(), home * 0.8)      # 听的时候这么站；说起来，手从这儿抬上去
	if mine > 0.02:
		match kind:
			0:   # 一只手摊开，往外送
				_hand_over(p, sg, _on_chest(Vector3(sg * (0.135 + 0.035 * beat) * H, (-0.075 + 0.030 * beat) * H, 0.195 * H)), Vector3(sg * 0.25, 0.12, 0.92), Vector3(-sg * 0.30, 0.95, 0.0), Vector3(sg * 0.8, -1.0, -0.4), "palm", "cup", mine)
			1:   # 两只手比个大小
				for q: float in [1.0, -1.0]:
					_hand_over(p, q, _on_chest(Vector3(q * (0.075 + 0.050 * beat) * H, (-0.045 + 0.015 * beat) * H, 0.200 * H)), Vector3(-q * 0.10, 0.35, 0.92), Vector3(-q * 1.0, 0.2, 0.0), Vector3(q * 1.0, -0.9, -0.3), "palm", "relax", mine)
			_:   # 掰着指头点
				_hand_over(p, sg, _on_chest(Vector3(sg * 0.090 * H, (0.010 - 0.032 * beat) * H, 0.190 * H)), Vector3(-sg * 0.15, 0.55, 0.80), Vector3(-sg * 0.8, -0.2, 0.3), Vector3(sg * 1.0, -0.9, -0.2), "palm", "point", mine)
	# 听着：隔一会儿点两下头
	var nod := _beat(fmod(u, 2.0), 0.9, 1.0, 1.35, 1.5) * (1.0 - mine)
	_add(p, "neck", Vector3(0.12 * nod * absf(sin(t * 9.0)), 0, 0.05 * (1.0 - mine)))
	# 嘴：一个字一个字地动，有轻有重，字和字之间合一下
	var syl := absf(sin(t * 9.2)) * (0.45 + 0.55 * absf(sin(t * 2.7 + 0.6)))
	p.open = 0.42 * syl * mine
	p.round = 0.55 * smoothstep(0.55, 0.9, sin(t * 3.9)) * mine
	p.smile = 0.35 + 0.25 * sin(t * 0.7) + 0.2 * nod
	p.brow_up = 0.65 * beat + 0.25 * nod
	p.look = Vector2(fd * 0.22, 0.02)


## 望着：手搭在栏杆上，没栏杆就照自己平常的站法；头慢慢扫过去，停住，看见什么眉毛抬一下
func _pose_gaze(p: Dictionary, t: float, face_dir: int) -> void:
	var fd := float(face_dir)
	var home := -fd
	var H := height
	p.yaw = _facing(fd * deg_to_rad(48.0))
	var pan := smoothstep(-0.5, 0.5, sin(t * 0.42)) * 2.0 - 1.0
	if place.has("seat"):
		_pose_sit(p)
	elif place.has("rail"):
		# 背靠着栏杆：屁股抵着，身子往后倚，两只手一边一只搭在栏杆上，一条腿往前伸着
		var k := maxf(scale.x, 0.01)
		var hh: float = _spec.hip_half
		var rail := float(place.rail) / k
		var back := float(place.get("back", 0.25)) / k
		p.z = -maxf(0.0, back - hh * 0.95 - 0.045 * H) * 0.6
		_stand(p, home * 0.9, home, 1.1)
		_bend(p, -0.13, 0.05 * pan, 0.0, 0.8)
		for sg: float in [1.0, -1.0]:
			_hand(p, sg, Vector3(sg * (hh * 1.0 + 0.115 * H), rail + 0.014 * H, -back + 0.004 * H), Vector3(sg * 0.80, -0.12, -0.45), Vector3(0, -1, 0), Vector3(sg * 0.7, 0.1, -1.0), "palm", "drape")
	else:
		_stance(p, _stance_kind(), home * 0.85)
		_stand(p, home * 0.85, home)
		_bend(p, -0.04, 0.05 * pan, 0.0, 0.3)
	_add(p, "neck", Vector3(-0.10, 0.26 * pan - fd * 0.12, 0.04 * pan))
	p.look = Vector2(0.35 * pan, 0.18)
	p.smile = 0.32
	p.brow_up = 0.45 * _beat(fmod(t, 7.0), 3.0, 3.4, 5.0, 5.8)


## 活动：年轻人做操，伸展、蹲、振臂；老人打太极，抱球、推手，慢
func _pose_exercise(p: Dictionary, t: float, home: float) -> void:
	var s := _spec
	var H := height
	var hh: float = s.hip_half
	if stage == "old":
		var q := t * 0.75
		var w := sin(q)
		var push := 0.5 + 0.5 * sin(q * 2.0 - 0.7)
		p.x = w * 0.045 * H
		p.hips = Vector3(0, 0.25 * w, 0)
		_plant(p, [[1.0, Vector3(hh * 2.0, 0, 0.05 * H), 0.0, 0.35], [-1.0, Vector3(-hh * 2.0, 0, -0.03 * H), 0.0, 0.35]], 0.99, 0.10 * float(s.thigh + s.shin))
		_bend(p, -0.10, 0.22 * w, 0.0, 0.3)
		# 一手在上一手在下抱着个球，转过去再推出去
		var a := smoothstep(-0.6, 0.6, w)
		_hand(p, 1.0, _on_chest(Vector3((0.02 + 0.06 * w) * H, lerpf(-0.13, 0.06, a) * H, (0.17 + 0.07 * push * a) * H)), Vector3(-0.75, 0.25 * a, 0.5), Vector3(-0.1, lerpf(1.0, -0.6, a), 0.5 * a), Vector3(1.0, -0.5, 0.0), "palm", "relax")
		_hand(p, -1.0, _on_chest(Vector3((-0.02 + 0.06 * w) * H, lerpf(0.06, -0.13, a) * H, (0.17 + 0.07 * push * (1.0 - a)) * H)), Vector3(0.75, 0.25 * (1.0 - a), 0.5), Vector3(0.1, lerpf(-0.6, 1.0, a), 0.5 * (1.0 - a)), Vector3(-1.0, -0.5, 0.0), "palm", "relax")
		p.smile = 0.3
		p.look = Vector2(0.5 * w, 0.0)
		return
	var u := fmod(t, 3.2) / 3.2
	var up := _beat(u, 0.02, 0.22, 0.34, 0.52)
	var down := _beat(u, 0.50, 0.66, 0.74, 0.92)
	var side := _beat(u, 0.30, 0.40, 0.44, 0.54) * home
	_plant(p, [[1.0, Vector3(hh * 1.35, 0, 0), 0.28 * up, 0.25], [-1.0, Vector3(-hh * 1.35, 0, 0), 0.28 * up, 0.25]], 0.996, 0.24 * down * float(s.thigh + s.shin))
	_bend(p, 0.16 * down - 0.12 * up, 0.0, side * 0.22, -0.3)
	for sg: float in [1.0, -1.0]:
		var n := "l" if sg > 0.0 else "r"
		p["sh_" + n] = Vector3(-0.10 - 1.35 * down, 0, sg * (0.12 + 2.70 * up))
		p["el_" + n] = Vector3(-0.10 - 0.12 * (1.0 - up), 0, 0)
		p["hand_" + n] = Vector3(0, sg * 0.6 * up, 0)
		p["grip_" + n] = "open" if up > 0.3 else "flat"
	p.smile = 0.5
	p.open = 0.25 * down
	p.brow_up = 0.4 * up


## 颠球：支撑腿微弯，踢的那条腿从胯甩、膝盖再跟、脚面最后绷；胳膊张开找平衡，眼睛盯着球
func _pose_kick(p: Dictionary, t: float) -> void:
	var s := _spec
	var H := height
	var T := 0.80
	var n := int(floor(t / T))
	var u := fmod(t, T) / T
	var sg := -1.0 if n % 4 < 3 else 1.0    # 三下右脚，一下左脚
	var k := _beat(u, 0.72, 0.98, 1.0, 1.01) + (1.0 - smoothstep(0.02, 0.34, u))
	var hh: float = s.hip_half
	p.x = -sg * hh * 0.35
	p.hips = Vector3(-0.12 * k, 0, -sg * 0.08)
	var low := 0.40 if hem != null and hem.thick > 0.0 else 1.0     # 穿裙子的用脚背轻轻颠，膝盖不往上提，裙子不翻
	var foot := Vector3(sg * hh * 0.5, 0.17 * H * k * low, (0.03 + (0.17 + 0.06 * (1.0 - low)) * k) * H)
	var other := Vector3(-sg * hh * 0.5, 0, 0)
	var L: float = s.thigh + s.shin
	_plant(p, [[-sg, other, 0.0, 0.22]], 0.975)
	var q := "l" if sg > 0.0 else "r"
	_leg_ik(p, q, sg, Vector3(foot.x, s.ankle + foot.y, foot.z), 0.10 + 0.25 * k, 0.15)
	p["ft_" + q] = Vector3(-0.1, 0, 0)
	p.y = float(p.y) - 0.012 * L * (1.0 - k)
	_bend(p, 0.16 - 0.10 * k, sg * 0.10 * k, sg * 0.06, 0.8)
	p.sh_l = Vector3(-0.15 - (0.35 * k if sg < 0.0 else 0.0), 0, 0.62 + 0.18 * k)
	p.sh_r = Vector3(-0.15 - (0.35 * k if sg > 0.0 else 0.0), 0, -0.62 - 0.18 * k)
	p.el_l = Vector3(-0.55, 0, 0)
	p.el_r = Vector3(-0.55, 0, 0)
	p.hand_l = Vector3(0.0, 0.4, 0.25)
	p.hand_r = Vector3(0.0, -0.4, -0.25)
	p.prop = "ball"
	var fly := 4.0 * u * (1.0 - u)
	p.prop_at = Vector3(lerpf(sg, -1.0 if (n + 1) % 4 < 3 else 1.0, u) * hh * 0.5, (0.20 - 0.17 * (1.0 - low)) * H + 0.30 * H * fly, (0.235 + 0.10 * (1.0 - low)) * H)
	p.prop_rot = Vector3(-t * 6.0, 0, 0)
	p.look = Vector2(0.0, lerpf(-0.62, -0.05, fly))
	_add(p, "neck", Vector3(-0.16 * fly, 0, 0))
	p.smile = 0.6
	p.open = 0.2


## 对着踢：球滚到脚边那一下出脚。引腿 → 踢 → 随挥
func _pose_pass(p: Dictionary, face_dir: int) -> void:
	var s := _spec
	var H := height
	var ph := pass_phase
	var hh: float = s.hip_half
	var wind := smoothstep(0.80, 0.97, ph)
	var kick := 1.0 - smoothstep(0.02, 0.20, ph) if ph < 0.5 else 0.0
	var ready := 0.5 + 0.5 * sin(_t * 5.0)
	p.yaw = _facing(face_dir * deg_to_rad(55.0))
	p.x = hh * 0.30
	p.hips = Vector3(0.06 * wind - 0.14 * kick, 0.20 * (wind - kick), 0.05)
	_plant(p, [[1.0, Vector3(hh * 0.6, 0, 0), 0.0, 0.22]], 0.965)
	var low := 0.40 if hem != null and hem.thick > 0.0 else 1.0     # 穿裙子的推着踢，膝盖不提
	var z := 0.0 - 0.20 * wind + (0.24 - 0.07 * (1.0 - low)) * kick
	_leg_ik(p, "r", -1.0, Vector3(-hh * 0.62, s.ankle + (0.07 * wind + 0.09 * kick * low) * H, z * H), 0.65 * wind - 0.10 * kick, 0.25)
	_bend(p, 0.12 + 0.03 * ready, -0.22 * (wind - kick), 0.0, 0.0)
	# 侧过去一半、头往镜头这边转，从高处的镜头看得见脸（不然只看见头顶）
	_add(p, "neck", Vector3(0.06, -face_dir * 0.32, 0))
	p.sh_l = Vector3(0.35 * kick - 0.55 * wind, 0, 0.42)
	p.sh_r = Vector3(0.45 * wind - 0.45 * kick, 0, -0.42)
	p.el_l = Vector3(-0.75, 0, 0)
	p.el_r = Vector3(-0.75, 0, 0)
	p.look = Vector2(face_dir * 0.2, -0.35)
	p.smile = 0.7
	p.open = 0.35 * kick
	p.brow_up = 0.5 * kick


## 跳皮筋：蹲一下、蹬起来、在空中收一条腿、落地压住；两边换着来，辫子慢半拍
func _pose_hop(p: Dictionary, t: float) -> void:
	var s := _spec
	var H := height
	var hh: float = s.hip_half
	var T := 0.64
	var u := fmod(t, T) / T
	var sg := 1.0 if int(floor(t / T)) % 2 == 0 else -1.0
	var air := clampf((u - 0.18) / 0.62, 0.0, 1.0)
	var hop := 4.0 * air * (1.0 - air)
	var squash := (1.0 - smoothstep(0.0, 0.18, u)) + smoothstep(0.82, 1.0, u)
	var base := hop * 0.11 * H
	_plant(p, [[sg, Vector3(sg * hh * 0.45, base, 0), 0.75 * hop, 0.1]], 0.99, 0.10 * squash * float(s.thigh + s.shin))
	var n := "l" if sg < 0.0 else "r"
	_leg_ik(p, n, -sg, Vector3(-sg * hh * 0.75, s.ankle + base + 0.10 * H + 0.05 * H * hop, -0.10 * H + 0.03 * H * hop), 0.8, 0.1)
	_bend(p, 0.10 * squash - 0.05 * hop, 0.0, -sg * 0.06, 0.2)
	var arm := 0.55 + 0.75 * hop
	p.sh_l = Vector3(-0.25, 0, arm)
	p.sh_r = Vector3(-0.25, 0, -arm)
	p.el_l = Vector3(-0.55 + 0.25 * hop, 0, 0)
	p.el_r = Vector3(-0.55 + 0.25 * hop, 0, 0)
	p.grip_l = "relax"
	p.hand_l = Vector3(0, 0.3, 0.35 - 0.7 * hop)
	p.hand_r = Vector3(0, -0.3, -0.35 + 0.7 * hop)
	p.smile = 1.0
	p.open = 0.35 * hop
	p.brow_up = 0.5 * hop
	p.squint = 0.4


# ======================================================================
# 伞、手上的东西、辫子、骨头
# ======================================================================

## 伞柄靠近掌心，不随着手腕旋转倾倒。腾出另一只手招手、击掌。
func umbrella_grip() -> Vector3:
	var hand: Node3D = j.hand_l if umbrella_side > 0 else j.hand_r
	return transform * _local_of(hand, Vector3(-0.22 * umbrella_side, -0.93, 0.05) * float(_spec.hand))


## 和 TA 牵着（stage3d 说的）：pull 小时候拽着跑，hold 手牵手，arm 老了一个架着胳膊、一个搀着；"" 没牵
var hand := ""
var _hold_k := 0.0
var _hold_how := "hold"

## 两个人的手落在同一个点上（世界里的，两边各自换算成自己的坐标），跟着他的步子一块儿前后荡。
## 隔一阵看 TA 一眼，两个人错开着看，偶尔对上
func _pose_hand(p: Dictionary, w: float) -> void:
	if hand != "":
		_hold_how = hand
	var his: Node3D = self if role == "qing" else partner
	var hers: Node3D = partner if role == "qing" else self
	var gap: Vector3 = hers.position - his.position
	var k := scale.x
	var tall := minf(height, float(partner.height)) * k
	var go := Vector3(float(his.dir), 0.0, 0.0)
	var beat := sin(float(his.phase) * TAU) if walking else 0.0
	var at := his.position + gap * 0.5
	var to := _here(p, mate - position)
	var sg := 1.0 if to.x >= 0.0 else -1.0
	var fd := Vector3(sg * 0.12, -1.0, 0.10)
	var pn := Vector3(sg, 0.0, 0.15)
	var pole := Vector3(sg * 0.6, 0.1, -1.0)
	var grip := "hold"
	if _hold_how == "arm":
		at = his.position + gap * 0.52 + go * 0.17 * tall + Vector3.UP * (0.585 * tall)
		if role == "qing":
			fd = Vector3(-sg * 0.35, 0.10, 0.95)
			pn = Vector3(-sg * 0.9, -0.3, 0.0)
			grip = "fist"
		else:
			at += Vector3.UP * 0.028 * tall
			fd = Vector3(sg * 0.85, -0.10, 0.45)
			pn = Vector3(0.0, -1.0, 0.0)
	elif _hold_how == "pull":
		at += go * (0.03 + 0.05 * beat) * tall + Vector3.UP * (0.545 + 0.03 * absf(beat)) * tall
		fd = Vector3(sg * 0.65, -0.55, 0.10)
	else:
		at += go * (0.05 + 0.05 * beat) * tall + Vector3.UP * (0.500 + 0.010 * absf(beat)) * tall
	var mine := _here(p, at - position) - Vector3(sg * 0.014 * height, 0.0, 0.0)
	_hand(p, sg, mine, fd, pn, pole, "palm", grip, w)
	var turn := fmod(_t + (0.0 if role == "qing" else 2.7), 6.4)
	var see := smoothstep(0.0, 0.5, turn) * (1.0 - smoothstep(1.5, 2.1, turn)) * w
	_add(p, "neck", Vector3(0.0, sg * 0.30 * see, 0.0))
	_add(p, "head", Vector3(0.0, sg * 0.26 * see, 0.0))
	p.look = (p.get("look", Vector2.ZERO) as Vector2).lerp(Vector2(sg * 0.6, 0.04), see)
	p.smile = maxf(float(p.get("smile", 0.0)), 0.35 * w + 0.35 * see)


func _pose_umbrella(p: Dictionary) -> void:
	var side := float(umbrella_side)
	var n := "l" if side > 0.0 else "r"
	if not walking and loop == "" and emote == "":
		p.yaw = side * 0.40
		_add(p, "neck", Vector3(0, side * 0.12, 0))
	_free_arm(p, side)
	p["sh_" + n] = Vector3(-0.41, -side * 0.23, side * 0.16)
	p["el_" + n] = Vector3(-1.96, 0, 0)
	p["hand_" + n] = Vector3(0.44, 0, -side * 0.16)
	p["grip_" + n] = "hold"


## 东西先定在哪，手再去够它；东西都挂在 root 上，不跟着手腕乱转
func _place_props(p: Dictionary) -> void:
	var want: String = str(p.get("prop", ""))
	var show_umb := bool(p.get("umb_on", false)) and props.has("umbrella")
	var tool_k := str(p.get("tool", "sticks"))
	# 不拿了的东西，弹簧会把它的位置往原点收：目标是原点就是不拿了，不然一双筷子掉在脚边
	var pens: bool = p.get("pen_at", Vector3.ZERO) != Vector3.ZERO
	var sticks: bool = p.get("stick_at", Vector3.ZERO) != Vector3.ZERO
	var pen_k := str(p.get("pen_kind", "pen"))       # 第二件跟着手走的小东西：平常是笔，打球的时候是球
	for k: String in [want, pen_k if pens else "", tool_k if sticks else ""]:
		if k != "":
			_need(k)
	for k in props:
		if k.begins_with("own_"):
			continue
		(props[k] as Node3D).visible = (k == want) or (k == "umbrella" and show_umb) or (k == pen_k and pens) or (k == tool_k and sticks)
	if show_umb:
		var umb: Node3D = props.umbrella
		var hb := _fig_xf(j.hand_r).basis.orthonormalized()
		var head_p := _local_of(j.head)
		var hand_p := _local_of(j.hand_r)
		# 伞面轻微朝头顶与身后偏一点，确保大体朝上、不插头且不挡脸
		var lean := Vector2(head_p.x - hand_p.x, head_p.z - hand_p.z - 0.08).limit_length(0.22)
		var up := Vector3(lean.x, 1.0, lean.y).normalized()
		var rt := up.cross(Vector3.BACK).normalized()
		var ub := hb.inverse() * Basis(rt, up, rt.cross(up).normalized())
		if ub.is_finite():
			umb.basis = ub
	if want != "" and props.has(want):
		var n: Node3D = props[want]
		n.position = _pose.get("prop_at", Vector3.ZERO)
		n.rotation = _pose.get("prop_rot", Vector3.ZERO)
		if p.has("prop_way"):      # 抡起来转大半圈的（球拍）：三个角各走各的弹簧会翻跟头，朝向直接给
			n.basis = p.prop_way
		n.scale = Vector3.ONE * float(p.get("prop_len", 1.0))
		if want == "book":
			# 正翻过去的那一页：从右手这边绕着书脊掀到左边
			var leaf: Node3D = n.get_node("leaf")
			leaf.visible = float(p.get("leaf", -1.0)) >= 0.0
			leaf.rotation.y = lerpf(0.24, -PI - 0.24, clampf(float(p.get("leaf", 0.0)), 0.0, 1.0))
		elif want == "flask":
			Gear.stain(n, float(p.get("tint", 0.0)))
		elif want == "wok":
			Ware.run_wok(n, p.pan, height)
		elif want == "notes":
			Works.flick(n, float(p.get("flick", 0.0)))
		elif want == "slr":
			Toys.wind(n, p.slr[0], p.slr[1], [_on_chest(Vector3(0.036, 0.098, -0.004) * height), _on_chest(Vector3(-0.036, 0.098, -0.004) * height)], height)
		elif want == "print":
			Toys.show_photo(n.get_node("pic"), p.photo[0], p.photo[1])
	if pens and props.has(pen_k):
		var pen: Node3D = props[pen_k]
		pen.position = _pose.pen_at
		pen.rotation = Vector3(-0.55, 0, 0.45)
		if p.has("pen_way"):       # 羽毛球：球托朝着飞的方向
			pen.basis = p.pen_way
			pen.position = p.pen_at      # 位置也直接给：飞得快、说弹就弹的球过一道弹簧，拐角就被抹圆了，碰不到拍面
		pen.scale = Vector3.ONE
	if sticks and props.has(tool_k):
		var st: Node3D = props[tool_k]
		var a: Vector3 = _pose.stick_at
		var d: Vector3 = (_pose.stick_tip as Vector3) - a
		if d.length_squared() > 1e-6:
			st.transform = Transform3D(p.get("stick_way", Basis(Quaternion(Vector3.DOWN, d.normalized()))), a)
		if tool_k == "laying":
			Works.load_up(st, float(p.get("mud", 0.0)))
	_place_own(p)
	for key in ["prop_at", "prop_rot", "pen_at", "stick_at", "stick_tip"]:
		if not p.has(key) or p[key] == Vector3.ZERO and (want == "" or not key.begins_with("prop_")):
			_let_go(key)


## 要用这件了：没搭过就搭；手艺换了档，手里的家伙跟着换（rank3d.gd）
func _need(k: String) -> void:
	if props.has(k):
		if not Rank.stale(self, k):
			return
		(props[k] as Node3D).free()
		props.erase(k)
	_build_prop(k)


## 自己带的家什：马扎、打字机小桌、脚踏风琴、当棋桌的木箱。没有现成家具的地方，人也不坐在空气上、不敲空气
func _place_own(p: Dictionary) -> void:
	var desk := "own_" + str(p.get("own_desk_kind", ""))
	var show := {"own_stool": p.has("own_stool") and not walking, desk: p.has("own_desk"), "own_crate": p.has("own_crate"), "own_easel": p.has("own_easel"), "own_board": p.has("own_board"), "own_table": p.has("own_table"), "own_bench": p.has("own_bench"), "own_range": p.has("own_range"), "own_rack": p.has("own_rack")}
	for k in Rank.OWN:
		show[k] = p.has(k)
	var wall: Dictionary = p.get("own_slate", {})      # 黑板、大画布
	if not wall.is_empty():
		show[wall.kind] = true
	var job: Dictionary = p.get("own_job", {})         # 砖墙、钳工台、柜台（works3d.gd）
	if not job.is_empty():
		show[job.kind] = true
	for k: String in ["own_stool", "own_typer", "own_organ", "own_crate", "own_easel", "own_board", "own_table", "own_bench", "own_slate", "own_canvas", "own_range", "own_rack", "own_wall", "own_vise", "own_till", "own_chess", "own_dark", "own_desk_ink", "own_ground", "own_pad"] + Rank.OWN:
		var on := bool(show.get(k, false))
		if on:
			_need(k)
		if props.has(k):
			(props[k] as Node3D).visible = on
	# 家什搭的时候坐面、桌面都在 1 米高，按这会儿要多高压下来
	if bool(show.own_stool):
		(props.own_stool as Node3D).scale = Vector3(1.0, float(p.own_stool), 1.0)
	if bool(show.get(desk, false)):
		var n: Node3D = props[desk]
		var at: Vector3 = p.own_desk
		n.position = Vector3(0.0, 0.0, at.z)
		(n.get_node("legs") as Node3D).scale = Vector3(1.0, at.y, 1.0)
		(n.get_node("top") as Node3D).position.y = at.y
	if bool(show.own_easel):
		var n: Node3D = props.own_easel
		n.transform = Transform3D(Basis(Vector3.UP, float(p.easel_turn)), p.own_easel)
		(n.get_node("legs") as Node3D).scale.y = maxf((p.own_easel as Vector3).y, 0.1)
		var sheet: ShaderMaterial = (n.get_node("sheet") as MeshInstance3D).material_override
		sheet.set_shader_parameter("prog", p.easel_prog)
		sheet.set_shader_parameter("hand", skill)
		Rank.hang(sheet, p.easel_pick)
	if bool(show.own_board):
		(props.own_board as Node3D).position = p.own_board
	if bool(show.own_table):
		(props.own_table as Node3D).transform = p.own_table
	if not wall.is_empty():
		# 钉在地上的：人转多少，它倒着转回来多少
		var n: Node3D = props[wall.kind]
		n.transform = (j.root as Node3D).transform.affine_inverse() * Transform3D(Basis.IDENTITY, wall.at)
		var face: ShaderMaterial = (n.get_node("face") as MeshInstance3D).material_override
		for k: String in wall.put:
			if k == "pick":
				Rank.hang(face, wall.put[k])
			else:
				face.set_shader_parameter(k, wall.put[k])
	for k: String in ["own_pile_pen", "own_pile_read", "own_done", "own_pile_ball"]:      # 做出来的东西
		if bool(show[k]):
			(props[k] as Node3D).transform = p[k]
	if bool(show.own_strap):
		Rank.run_strap(props.own_strap, p.own_strap[0], p.own_strap[1], p.own_strap[2])
	if bool(show.own_bands):
		Rank.run_bands(props.own_bands, [_rel(j.hand_l).origin, _rel(j.hand_r).origin, _rel(j.el_l).origin, _rel(j.el_r).origin], height)
	if bool(show.own_bench):
		Gear.run_bench(props.own_bench, p.own_bench, height)
	if bool(show.own_range):
		Ware.run_range(props.own_range, p.own_range, height)
	if bool(show.own_rack):
		Ware.run_rack(props.own_rack, p.own_rack, height)
	if not job.is_empty():
		(Brushes if job.kind in Brushes.OWN else Toys if job.kind in Toys.OWN else Works).run(props[job.kind], job, height)
	if props.has("can"):
		var can: Node3D = props.can
		var out: Array = p.get("pour", [0.0, 0.0])
		var nose := can.transform * (Ware.ROSE * height)
		Ware.pour(can, nose, Vector3(nose.x, float(out[1]), nose.z), float(out[0]))
	if props.has("snips") and p.has("snip"):
		Ware.snip(props.snips, p.snip)
	if bool(show.own_crate):
		var c: Vector3 = p.own_crate
		var n: Node3D = props.own_crate
		n.position = Vector3(c.x, 0.0, c.z)
		n.scale = Vector3(1.0, c.y, 1.0)


func _swing_hair(delta: float) -> void:
	var at := _fig_xf(j.head)
	var up: Transform3D = global_transform if is_inside_tree() else transform
	at = up * at
	at.basis = at.basis.orthonormalized() * (_twist.head as Basis).inverse()
	hair.step(delta, at, _gust())


## 大衣下摆和裤脚
func _swing_hem(delta: float) -> void:
	var up: Transform3D = global_transform if is_inside_tree() else transform
	hem.step(delta, {"coat": _fig_xf(j.hips), "l": _fig_xf(j.kn_l), "r": _fig_xf(j.kn_r)}, up, _gust() * 0.6)
	hem.drape([_fig_xf(j.th_l).origin, _fig_xf(j.th_r).origin], [_fig_xf(j.kn_l).origin, _fig_xf(j.kn_r).origin],
		[_fig_xf(j.an_l).origin, _fig_xf(j.an_r).origin], clampf(float(_pose.get("squat", 0.0)), 0.0, 1.0))


func _gust() -> Vector3:
	var gust := sin(_t * 0.61 + _seed) * sin(_t * 1.73) * 0.05 + sin(_t * 3.1 + _seed) * 0.012
	return Vector3(gust, 0.0, gust * 0.4)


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


## 人前面多远的一点（人自己的坐标里，按朝向）
func _forward(dist: float) -> Vector3:
	return Vector3(sin(_yaw) * dist, 0, cos(_yaw) * dist)


## 关节在小人自己坐标里的位置（一级级乘上去；不在场景树里也算得出）
func _local_of(n: Node3D, offset := Vector3.ZERO) -> Vector3:
	return _fig_xf(n) * offset


func _fig_xf(n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != self:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


## 每根骨头要拧回去多少，按序号排好：一帧几十根，别每帧按名字找爹、求逆
var _twist_up: Array[Basis] = []
var _twist_back: Array[Basis] = []
var _bone_at := PackedVector3Array()

func _untwist() -> void:
	_twist_up.clear()
	_twist_back.clear()
	_bone_at.resize(_bones.size())
	for n: Node3D in _bones:
		_twist_up.append(_twist.get(n.get_parent().name, Basis.IDENTITY))
		_twist_back.append((_twist.get(n.name, Basis.IDENTITY) as Basis).inverse())


## 骨头跟着关节走。骨架整个按身高缩放过，位置要折回去。长短不变的关节只在头一回放位置
func _pose_bones() -> void:
	var k: float = _skel.scale.x
	if not _set_bones:
		_untwist()
	for i in _bones.size():
		var n: Node3D = _bones[i]
		if not _twist.is_empty():
			var up := _twist_up[i]
			var at := n.position
			if not _set_bones or at != _bone_at[i]:      # 除了胯，骨头接在哪儿几乎不变
				_bone_at[i] = at
				_skel.set_bone_pose_position(i, up * at / k)
			_skel.set_bone_pose_rotation(i, (up * n.basis * _twist_back[i]).get_rotation_quaternion())
			continue
		if not _set_bones or i == 1 or n.name.begins_with("kb_") or n.name.begins_with("eb_"):
			_skel.set_bone_pose_position(i, n.position / k)
		_skel.set_bone_pose_rotation(i, n.quaternion)
	_set_bones = true
