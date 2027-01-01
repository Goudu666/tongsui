extends Node2D
## 河畔里：一张张横着的图（content/maps/<图>.yaml），剖面和街景，人只左右走。
## 眼前只画自己所在的那一张（scene_art.gd）；换图走出口（门、楼梯、街口），点一下就到，不花时间。
## 世界坐标里每张图占一条（第 i 张图 y 从 i × map.stride 起），服务器的距离判定照旧是二维的，不同的图自然够不着。

signal move_report(pos: Vector2)
signal took                 ## 日子自己过着的时候人推了摇杆：这一段要自己来（走着玩的城才发）
signal note(text: String)  ## 想在屏幕上提一句（自动模式退回 2D 时）

const P := preload("res://scripts/ui/palette.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Money := preload("res://scripts/ui/money.gd")
const Actor := preload("res://scripts/world/actor.gd")
const Overlay := preload("res://scripts/ui/overlay.gd")
const PuppetShow := preload("res://scripts/ui/puppet_show.gd")
const SceneArt := preload("res://scripts/world/scene_art.gd")
const PrintLight := preload("res://scripts/world/print_light.gd")
const Weather := preload("res://scripts/world/weather.gd")
const Folks := preload("res://scripts/world/folks.gd")
const Atmos := preload("res://scripts/world/atmos.gd")
const Era := preload("res://scripts/ui/era.gd")
const Folk := preload("res://scripts/ui/folk_book.gd")
const Kin := preload("res://scripts/world/kin.gd")
const HomeLife := preload("res://scripts/world/home_life.gd")
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const SPOT_RADIUS := 100.0  ## 比服务器的 110 小一点，避免边缘抖动
const MOVE_SEND_INTERVAL := 0.1
const SnapshotBuffer := preload("res://scripts/net/snapshot_buffer.gd")
const TICK_RATE := 10.0
const CORRECT_DEADZONE := 6.0   ## 服务器和本地差这么点就不管
const SNAP_DIST := 220.0        ## 差太多（换天回家、被叫去事件）直接到位
## 一天五段 [从, 到, 名字]：和服务器 world.ts 的 SLOTS 一样（server/test/arch.test.mjs 对着查）
const SLOTS := [[390, 480, "早上"], [480, 720, "上午"], [720, 930, "下午"], [930, 1110, "傍晚"], [1110, 1320, "晚上"]]
const ACTOR_SCALE := 1.5        ## 横版里人画大一点（精灵表是给俯视的大地图画的）
const VIEW_MIN := 900.0         ## 镜头竖着至少看这么高（世界像素）：一层的图，地面在下面五分之四
const HEAD_ROOM := 430.0        ## 最上一层地面往上留这么多：头、头顶上的字、HUD 那一条
const FOOT_ROOM := 220.0        ## 最下一层地面往下留这么多：底下的按钮
const VIEW_3D := 545.0          ## 实时 3D 的图镜头推近一点：人是真比例的，远了看不清脸
const FOOT_ROOM_3D := 118.0

var map: Dictionary = {}
var actions: Dictionary = {}
var my_role := "qing"
var age := 3                 ## 现在几岁（main 喂）：一个点位上挂着几件事，按年纪取第一件合适的
var family: Dictionary = {}  ## role -> { mate, kid }（WORLD 的 actors）：家里看得见的人
var kid_age := -1  ## 我孩子几岁（WORLD actors[我].kid.age）；没孩子 -1。带孩子的事 requires.kidAge 看它
var goal_keys: Array = []    ## 纸带上正盯着的那条线看哪几项（main 喂）：能长这几项的点位，标签上写「长魅力」、用自己的颜色
var _route: Array = []     ## 今天该去的地方下一步走哪几个出口（route_exits 的结果，按 _route_key 记着，不每帧重算）
var _hint_ex := {}         ## 今天有事的地方该走哪个出口：出口 id → 那句提示（hint_exits 的结果，按 _hint_key 记着）
var _hint_key := ""
var _route_key := ""
var beds: Dictionary = {}    ## role -> 今晚回哪张床（点位 id，服务器 WORLD 的 tracks[role].bed）。老服务器不发 = 晚上不指回家的路
var duties: Dictionary = {}  ## role -> 今天该去的地方 { label, spot, arrive, until, done, open }，没有是 null（服务器 WORLD 里的 tracks）
var unlocks: Dictionary = {} ## role -> 关口上挣来的去处（带 requires.flags 的行动 id，服务器 WORLD 里的 tracks[role].unlocks）
var homes: Dictionary = {}   ## role -> 这一刻那户人家有哪些东西（物件 id：tv、books…，服务器 WORLD.homes）。老服务器不发 = 两家都空
var buys: Dictionary = {}    ## role -> 这个人现在能在自己家买的（行动 id：buy_tape…，服务器 WORLD.buys）
var skills: Dictionary = {}  ## role -> { got: [本事 id], open: { 行动 id: [上到第几回, 要几回, 这一回要交的学费] } }（服务器 WORLD.skills，content/skills.yaml）
var _zone_owner: Dictionary = {}  ## 地点 id -> 哪一户（content.map.zones 的 owner），没有就不在表里
var home: HomeLife  ## 两家屋里的东西和家境陈设（只是画面）
var home_wealth: Dictionary = {}  ## role -> 0 清贫 / 1 小康 / 2 殷实（main 喂）
var decade := ""                  ## 年代名（era.decade）：电视、电脑长什么样
var minute := 0.0            ## 现在几点（一天里的第几分钟）：有的去处只在一段钟点里开
var slot := 0                ## 现在是一天里的第几段（SLOTS）。离线预览跟着 minute 算
var playing := false         ## 两个人都定了，这一段正在眼前过：这时候不能走、不能做事
var bond_close := 0.0   ## 默契里的「亲近」（main 喂）：两个人站着没事时演哪几出，看它
var actors: Dictionary = {}  ## role -> Actor
var hints: Array = []
var controllable := true
## 日子自己在过（ui/focus_ui.gd）：我这个人跟着服务器走，不报位置。收回来的那一刻从眼前站的地方接着走
var led := false:
	set(v):
		if v == led:
			return
		led = v
		var a := me()
		if a == null:
			return
		a.led = v
		buffers[my_role].clear()
		a.net_target = a.position
		a.walk_target = a.position
		_correction = Vector2.ZERO
		_corrected_upto = net.last_move_seq() if net != null else 0
		_last_sent = Vector2.INF
## 画面比平常再晚几秒（剪接的日子，ui/skim_ui.gd）：换场的色版盖满了，人再换地方；地上的点位牌子这时候也不画
var lag := 0.0
var camera: Camera2D
var doing_names := {}  ## role -> 头上那行字写什么：做爱好的时候动作是借来的，字写做法自己的名字（pursuit/free_ui.gd）
var folk_now := {}    ## WORLD.part_folk：十二位街坊这会儿过到哪儿了（pursuit/parts/folk.gd 填）
var folk_book := {}   ## content 的 folk
var folk_guest := {}  ## 正在跟前的 { 谁: 站哪儿 }：来敲门的、去串门陪着的
var free_now := {}    ## WORLD.free 和 WORLD.pursuit 原样（docs/PURSUITS.md）：小人照做的是哪一样、练到几级来演（stage3d.gd）
var pursuit := {}
var bar_says := ""    ## 这个人在做什么顶上那条已经写着了，头上不再写一遍（爱好的条，pursuit/free_ui.gd）
var hush := false     ## 重场戏演着、一世头一天牌子还没露面：路牌、点位的钉子都不画（main.gd 每帧定）
var drift := false      ## 在城里、日子照着心思自己过着：脚还归人（walk/city_view.gd 的 roaming）
var free_walk := false  ## 走着玩的城（walk/city_view.gd）：没有出口和直接到，去哪儿都用脚走
var watching := ""  ## 我先走了：镜头跟着这个人（对门），地上的点位牌子都不画
var _taking_photo := false
var photo_close := true
var art: SceneArt
var street = null  ## 横版的街坊和路人（folks.gd）：各干各的营生，走近了搭一句；只是画面
var scene: Dictionary = {}   ## 我现在在哪张图上
var scenes: Dictionary = {}  ## id -> 图
var _exiting := 0.0          ## 刚按了出口：等服务器把人挪过去，这期间不报位置（报的是上一张图的横坐标）
var light: PrintLight  ## 昼夜和旧纸感（夜版套印）
var weather: Weather   ## 雨、雪、柳絮、落叶（只是画面）
var atmos: Atmos       ## 光与空气：调色、晕、光柱、地气、压角（只是画面）
## 实时 3D（world3d/stage3d.gd）：有 3D 的图（现在是楼下这条街）换成真 3D 场景和 3D 小人，2D 的底图、夜版、光与空气藏起来；
## 互动点、名字牌、气泡、雨雪还是这边画。没有 3D 的图照旧全走 2D
var stage3d: Stage3D
var _season := "spring"
var _marks: Node2D  ## 互动点和命运提示：画在叠印层上面
var _tap_fx := Vector2.INF
var _tap_t := 0.0
var _send_timer := 0.0
var _last_sent := Vector2.INF
## 联机客户端（lifeline_client.gd）：提供服务器时钟和「第 seq 条 MOVE 我在哪」。离线逛逛时为 null
var net = null
var buffers: Dictionary = {}    ## role -> SnapshotBuffer（只用于对方）
var _correction := Vector2.ZERO ## 本地角色还没消化掉的服务器校正量
var _corrected_upto := 0        ## 这个序号及以前的 MOVE 是在校正之前发的，不再拿来校正（避免重复校正）
var _stage_set := false
var _stage_now := "childhood"  ## 人的岁数那一段（人物外观、纸的旧）
var look := ""                ## 年代的样子（era.look）；空就照 _stage_now
var _flash: Dictionary = {}  ## role -> {act, label, tg, until, did}：刚当场做完的一回，人在那个点上把它做一会儿给人看
const FLASH_SECS := 1.6
## 两个人一起做事挨着站：一般错开半步；面对面的几样（聊天、下棋、吃饭）错开一大步，再各自转过脸来
const PAIR_GAP := 24.0
const FACE_GAP := 46.0
const PASS_GAP := 84.0  ## 一起踢球：面对面隔开几步，中间滚一个球
var _apart := true  ## 两个人上一次离得远（碰面招手用）
var _lit_id := ""   ## 夜版的灯图现在烘的是哪张图
var _warm: Array = []  ## 正在后台线程上读的贴图（_prewarm）
var _warm_exit := ""   ## 这些贴图是替哪个出口读的
var _warm_near := 0.0  ## 在这个出口跟前站了多久
var _warm_away := 0.0  ## 离开出口多久了
const WARM_DWELL := 0.25  ## 在出口跟前待够这么久才预读（路过不算）
const WARM_KEEP := 3.0    ## 走开这么久还没按，读好的放掉


func setup(content: Dictionary, role: String, names: Dictionary) -> void:
	map = content.map
	for a in map.actions:
		actions[a.id] = a
	for sc in map.get("scenes", []):
		scenes[str(sc.id)] = sc
	for z in map.get("zones", []):
		if z.has("owner") and z.owner != null:
			_zone_owner[str(z.id)] = str(z.owner)
	my_role = role
	y_sort_enabled = true
	art = SceneArt.new()
	art.z_index = -10
	add_child(art)
	home = HomeLife.new()
	home.z_index = -9  ## 贴在底图上面、人和互动点下面
	add_child(home)
	light = PrintLight.new()
	add_child(light)
	weather = Weather.new()
	add_child(weather)
	weather.art = art
	weather.light = light
	atmos = Atmos.new()
	atmos.art = art
	atmos.light = light
	add_child(atmos)
	light.setup(Vector2(float(map.size[0]), SceneArt.BOTTOM - SceneArt.TOP), {})
	street = Folks.new()
	street.world = self
	add_child(street)
	stage3d = Stage3D.new()
	stage3d.fell_back.connect(func():
		reapply_3d()
		note.emit("这台设备跑实时 3D 有点吃力，画面先换回 2D 了（菜单里可以改）"))
	stage3d.world = self
	add_child(stage3d)
	_marks = _Marks.new(self)
	_marks.z_index = 70
	_marks.visibility_layer = Overlay.LABEL_LAYER
	add_child(_marks)
	# 出生的那张图要是 3D 的，人一搭出来就别读 2D 的精灵表（两个人四张，解开 160 MB）
	var three_first := Stage3D.supports(str(scene_at(float(map.spawn[role][1])).get("id", "")))
	for r in ["qing", "mei"]:
		var sp: Array = map.spawn[r]
		var actor := Actor.new()
		actor.body_3d = three_first
		actor.setup(r, str(names.get(r, P.ROLE_NAME[r])), r == role, Vector2(sp[0], sp[1]))
		actor.scale = Vector2.ONE * ACTOR_SCALE
		if r == role:
			actor.z_index = 1  # 两个人站在同一个点上：自己画在上面，别让对门把自己整个挡住（只剩 TA 的名牌）
		add_child(actor)
		actors[r] = actor
		buffers[r] = SnapshotBuffer.new()
		light.actors.append(actor)
	actors.qing.neighbor = actors.mei
	actors.mei.neighbor = actors.qing
	atmos.subject = me()
	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 6.0
	add_child(camera)
	camera.make_current()
	_enter_scene(scene_at(float(map.spawn[role][1])))
	queue_redraw()


## 这个世界 y 在哪张图上（content.map.stride 一条）
func scene_at(y: float) -> Dictionary:
	var i := int(floor(y / float(map.get("stride", 2000))))
	for sc in scenes.values():
		if int(sc.index) == i:
			return sc
	return {}


## 换到另一张图：画、镜头、夜版跟着过去
func _enter_scene(sc: Dictionary) -> void:
	if sc.is_empty() or str(sc.get("id", "")) == str(scene.get("id", "")):
		return
	scene = sc
	# 这张图由 3D 画：2D 的底图、街坊图集、精灵表都别读（_apply_3d 里还会照实际摆一遍）
	var three := stage3d != null and Stage3D.supports(str(sc.get("id", "")))
	art.show_scene(sc, map.zones, map.get("exits", []), three)
	_frame_camera(sc)
	if weather != null:
		weather.set_scene(str(sc.id))
	if street != null:
		street.show_scene(sc, three)
		sync_kin()
	if atmos != null:
		atmos.set_scene(sc)
	if home != null:
		home.show_scene(sc)
	_apply_3d(sc)
	_refresh_visible()
	_settle_warm()


## 镜头框住这张图：竖着正好装下这一截（3D 的图推近一点）
func _frame_camera(sc: Dictionary) -> void:
	var floors: Array = sc.floors
	var three := stage3d != null and Stage3D.supports(str(sc.get("id", "")))
	_cam_floor = _floor_of(sc) if three else -1.0
	var bottom := (_cam_floor if three else float(floors[-1])) + (FOOT_ROOM_3D if three else FOOT_ROOM)
	var top := (bottom - VIEW_3D) if three else minf(float(floors[0]) - HEAD_ROOM, bottom - VIEW_MIN)
	var view := get_viewport_rect().size
	# 竖着正好装下这一截；横着比这张图还宽的长屏，再放大一点，别露出图外面
	camera.zoom = Vector2.ONE * maxf(view.y / (bottom - top), view.x / float(sc.width))
	camera.offset = Vector2(0, 0)
	camera.limit_left = 0
	camera.limit_right = int(sc.width)
	camera.limit_top = int(top)
	camera.limit_bottom = int(bottom)
	_ahead_t = 0.0
	_still = SEAM_STILL
	_zoom0 = camera.zoom.x
	# 头一回到一个地方，先看整幅，再慢慢走近；来过的只退一小步
	var been: bool = stage3d != null and stage3d.cine.been(str(sc.get("id", "")))
	_push = 1.0 if not been else lerpf(1.0, PUSH_WALK, 0.6)
	_push_v = 0.0
	camera.position.y = (top + bottom) / 2.0
	_show_push()
	_ahead = _ahead_want(eye()) if eye() != null else 0.0
	camera.position.x = eye().position.x + _ahead if eye() != null else 0.0
	camera.reset_smoothing()
	camera.force_update_scroll()  # reset_smoothing 留下的屏幕中心是平滑过一步的旧值；再算一遍，进街那一帧 3D 镜头才对得上


## 自己站在哪一层（那层地面的 y）：3D 的图镜头只框人这一层，人才够大；楼里爬上楼顶，镜头跟着升上去
var _cam_floor := -1.0
const FLOOR_FOLLOW := 5.0  ## 换层时镜头追得多快

func _floor_of(sc: Dictionary) -> float:
	var floors: Array = sc.floors
	var y := eye().position.y if eye() != null else float(floors[-1])
	var best := float(floors[-1])
	for f in floors:
		if absf(float(f) - y) < absf(best - y):
			best = float(f)
	return best


## 视线余量（lead room）：往哪边走、往哪边看，哪边就多留一截空，人落在三分线上，不总在正中间。
## 对门在跟前就取两个人当中。换了方向要走上一会儿才跟着换（软区），左右挪两步镜头不晃。
const AHEAD := 0.12        ## 留多宽：画面宽的几成（0.17 就是三分线）
const AHEAD_NEAR := 0.05   ## 两个人在一起时少留一点
const AHEAD_HOLD := 0.45   ## 新方向走满这么久才算数
const AHEAD_EASE := 1.5    ## 挪得多快
const AHEAD_CATCH := 0.85  ## 镜头的平滑会落在人后头一截，走起来正好把余量抵光：补回来这几成
const SEAM_OUT := 0.36     ## 剖开的图上，墙的切面离画面当中至少这么远（画面宽的几成）：站定了看见的是一间屋，不是一道墙缝
const SEAM_SHIFT := 0.24   ## 为这个最多挪多少：人还得在画面里
const SEAM_STILL := 0.35   ## 站定这么久才挪；走着的时候穿墙过去，镜头不跟着来回甩
var _ahead := 0.0
var _ahead_dir := 0.0
var _ahead_t := 0.0
var _still := 0.0   ## 站定了多久
var _go := 0.0      ## 这一趟走了多久

func _look_ahead(delta: float, who: Actor) -> void:
	var dir := signf(who.going) if absf(who.going) > 40.0 else 0.0
	_ahead_t = _ahead_t + delta if dir != 0.0 and dir != _ahead_dir else 0.0
	if _ahead_t > AHEAD_HOLD:
		_ahead_dir = dir
		_ahead_t = 0.0
	_go = _go + delta if absf(who.going) >= 40.0 else 0.0
	_still = still_for(_still, _go, delta)
	_ahead = lerpf(_ahead, _ahead_want(who), 1.0 - exp(-AHEAD_EASE * delta))


func _ahead_want(who: Actor) -> float:
	var other: Actor = actors.get("mei" if who == actors.get("qing") else "qing")
	var beside := other != null and other.visible and absf(other.position.y - who.position.y) < 60.0
	var wide := get_viewport_rect().size.x / camera.zoom.x
	var want := ahead_of(_ahead_dir, other.position.x - who.position.x if beside else INF, wide, _wide())
	if _still < SEAM_STILL:
		return want
	var to := want + seam_shift(who.position.x + want, who.position.x, _seams(), wide)
	if not beside:
		return to
	# 躲墙缝归躲墙缝，别把对门挤出去
	var gap := other.position.x - who.position.x
	var room := wide * 0.5 - BOTH_PAD * 0.6
	return lerpf(to, clampf(to, maxf(0.0, gap) - room, minf(0.0, gap) + room), both_in(absf(gap), _wide())) if absf(gap) < room * 2.0 else to


## 镜头对着 at、人站在 who 的时候，要再挪多少才不把墙缝摆在画面当中：往人站的那间屋里挪
static func seam_shift(at: float, who: float, seams: Array, wide: float) -> float:
	var push := 0.0
	for x: float in seams:
		var side := 1.0 if who >= x else -1.0
		var lack := SEAM_OUT * wide - (at + push - x) * side
		if lack > 0.0 and absf(who - x) < SEAM_OUT * wide:
			push += side * lack
	return clampf(push, -SEAM_SHIFT * wide, SEAM_SHIFT * wide)


## 这张图上墙的切面都在哪（横坐标）。只算人这一层的：楼里楼顶没有墙
func _seams() -> Array:
	var sid := str(scene.get("id", ""))
	if not sid in SEAMED:
		return []
	var out: Array = []
	for z in map.get("zones", []):
		if str(z.get("scene", "")) == sid and float(z.rect[0]) > 0.0 and str(z.id) != "roof":
			out.append(float(z.rect[0]))
	return out


## 站定了几秒。挪一小步不算走：走满这么久才从头数，不然脚下一动镜头就退、一停又推，像在喘
const STEP_FREE := 0.4

static func still_for(still: float, go: float, delta: float) -> float:
	return still + delta if go <= 0.0 else (still if go < STEP_FREE else 0.0)


## 镜头中心比人偏出去多少（世界像素）。dir 朝哪边走，gap 对门在哪边、隔多远（不在跟前是 INF），wide 画面多宽，whole 整幅多宽。
## 两个人在一起时也往前多留一点，留到对门快贴着画面边为止
static func ahead_of(dir: float, gap: float, wide: float, whole: float) -> float:
	var alone := dir * AHEAD * wide
	if is_inf(gap):
		return alone
	var spare := maxf(0.0, wide * 0.5 - absf(gap) * 0.5 - BOTH_PAD)
	return lerpf(alone, gap * 0.5 + dir * minf(AHEAD_NEAR * wide, spare), both_in(absf(gap), whole))


## 楼里上下楼：镜头的上下边一帧帧挪过去
func _follow_floor(delta: float) -> void:
	if _cam_floor < 0.0 or (scene.get("floors", []) as Array).size() < 2:
		return
	var want := _floor_of(scene)
	if absf(want - _cam_floor) < 0.5:
		return
	_cam_floor = lerpf(_cam_floor, want, 1.0 - exp(-FLOOR_FOLLOW * delta))
	if absf(want - _cam_floor) < 0.5:
		_cam_floor = want
	_show_push()


## 平时镜头的远近，只由 _push 这一个数管（1 是整幅，越大越近）。推近是相机往前走（stage3d.usual_eye），远处的楼和天不跟着放大。
## 走着就看得清脸：头占画面高一成；挨着站定再近一点；跑起来退一点，看得见路；两个人隔开几步，退到刚好都在画面里；
## 站着好一会儿没动，慢慢退开，让人看看风景，一动又回来。
const PUSH_WALK := 1.55    ## 平常：走着、站着
const PUSH_RUN := 1.3      ## 小跑、跑着
const PUSH_HAND := 1.6    ## 两个人牵着（duet/walk_ui.gd）：框住的是两个人，电影里两个人同框的那种中景
const PUSH_PAIR := 1.65    ## 两个人挨着站定了。再近，头顶上的名牌和话就没处放了
const PUSH_HOBBY := 1.46   ## 停下来做爱好：顶上多了两条字，近到 PUSH_PAIR 站着的大人半张脸在字底下
const PUSH_REST := 1.15    ## 歇着看风景
const PUSH_WAIT := 2.2     ## 站定这么久才算站定
const PUSH_IDLE := 14.0    ## 站这么久、手上也没事，算歇着
const PUSH_NEAR := 260.0   ## 两个人离这么近算挨着
const PUSH_IN := 1.5       ## 推进去、退出来各有多慢（秒，走完大半程的时间）
const PUSH_OUT := 1.1
const PUSH_SLOW := 5.0     ## 歇着往后退：慢得觉不出来
const PUSH_FOOT := 1.7     ## 推近时脚底下那截收得比画面还快一点：路沿让出来，头顶多一点天；再快脚下的名牌就出画了
const PUSH_SMALL := 0.4    ## 人矮，镜头再近一点（矮几成的几次方）：孩子和大人的脸一样看得清
const BOTH_PAD := 105.0    ## 两个人都框住的时候，人外头各留多宽（世界像素）
const BOTH_LEAST := 1.28   ## 为了框住对门最多退到这么远；再远就不等了，镜头还是我的，对门在屏幕边上有箭头
var paired := false     ## 正牵着（duet/walk_ui.gd）
var push_lock := 0.0    ## 拍图的工具把镜头定在这么近（1 是整幅），0 是照平时的规矩
var _push := 1.0
var _push_v := 0.0
var _still_ta := 0.0    ## 对门站定了多久
var _go_ta := 0.0
var _zoom0 := 1.0

func _push_in(delta: float) -> void:
	var a := me()
	if a == null:
		return
	var b := _ta()
	_go_ta = _go_ta + delta if b != null and absf(b.going) >= 40.0 else 0.0
	_still_ta = still_for(_still_ta, _go_ta, delta)
	var want := _push_want()
	if absf(want - _push) < 0.0005 and absf(_push_v) < 0.0005:
		return
	# 临界阻尼：不过冲，起步和收住都是软的
	var w := 2.0 / (PUSH_IN if want > _push else (PUSH_SLOW if _still >= PUSH_IDLE else PUSH_OUT))
	var x := w * delta
	var k := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var gap := _push - want
	var tmp := (_push_v + w * gap) * delta
	_push_v = (_push_v - w * tmp) * k
	_push = want + (gap + tmp) * k
	_show_push()


func _show_push() -> void:
	if _cam_floor < 0.0:
		return   # 2D 的图不推
	camera.zoom = Vector2.ONE * _zoom0 * _push
	var high := get_viewport_rect().size.y / camera.zoom.y
	var bottom := _cam_floor + FOOT_ROOM_3D * pow(_push, -PUSH_FOOT)
	camera.position.y = bottom - high * 0.5
	# 限位取整、留一个像素的缝：推着的时候镜头听上面那个数的，不然一像素一像素地跳
	camera.limit_bottom = ceili(bottom) + 1
	camera.limit_top = floori(bottom - high) - 1


## 镜头这会儿比整幅近几倍（stage3d.usual_eye 照它往前走）
func closeness() -> float:
	return _push


func _ta() -> Actor:
	return actors.get("mei" if my_role == "qing" else "qing")


func _push_want() -> float:
	if push_lock > 0.0:
		return push_lock
	if watching != "" or stage3d == null or not stage3d.active():
		return 1.0
	var a := me()
	var idle := _still if a.doing == "" and not playing else minf(_still, PUSH_WAIT)
	var small := pow(Actor.HEIGHT.young / a._height(), PUSH_SMALL)
	var want := push_for(_gap(a), _wide(), paired, idle, _still_ta, absf(a.going), small)
	if bar_says != "":
		want = minf(want, PUSH_HOBBY * small)
	if stage3d.look_wide > 0.0:
		return 1.0
	return lerpf(want, 1.0, stage3d.stand_back)   # 车、墙从镜头跟前过，得让出地方来（ride3d.gd）


## 对门离我多远；不在跟前、不在这一层是 INF
func _gap(a: Actor) -> float:
	var b := _ta()
	return absf(b.position.x - a.position.x) if b != null and b.visible and absf(a.position.y - b.position.y) < 1.0 else INF


## 整幅的时候画面多宽（世界像素）
func _wide() -> float:
	return get_viewport_rect().size.x / _zoom0


## 该推多近。gap 两个人隔多远（不在跟前是 INF），wide 整幅多宽，hand 牵着，still / still_ta 我、对门站定了几秒，speed 我走多快，small 人矮，再近几倍
static func push_for(gap: float, wide: float, hand: bool, still: float, still_ta: float, speed := 0.0, small := 1.0) -> float:
	var near := gap < PUSH_NEAR
	if still >= PUSH_IDLE and (still_ta >= PUSH_IDLE or not near):
		return PUSH_REST
	var want := lerpf(PUSH_WALK, PUSH_RUN, smoothstep(190.0, 270.0, speed))
	if near and still >= PUSH_WAIT and still_ta >= PUSH_WAIT:
		want = PUSH_PAIR
	elif hand and not is_inf(gap):
		want = PUSH_HAND
	want *= small
	return lerpf(want, minf(want, both_fit(gap, wide)), both_in(gap, wide))


## 两个人都框得住，最多能推多近
static func both_fit(gap: float, wide: float) -> float:
	return 1.0 if is_inf(gap) else wide / (gap + BOTH_PAD * 2.0)


## 镜头管不管对门：1 两个人都框住，0 只跟着我。走远了是慢慢松开的
static func both_in(gap: float, wide: float) -> float:
	var most := wide / BOTH_LEAST - BOTH_PAD * 2.0
	return 0.0 if is_inf(gap) else 1.0 - smoothstep(most, most * 1.35, gap)


## 镜头当场就位、定住（拍图用）。stood：像已经站了一会儿那样；不写就是走着的时候那样
func settle_camera(stood := false) -> void:
	_still = PUSH_WAIT if stood else 0.0
	_still_ta = _still
	push_lock = 0.0
	push_lock = _push_want()
	_push = push_lock
	_push_v = 0.0
	_show_push()
	_ahead = _ahead_want(eye())
	camera.position.x = eye().position.x + _ahead
	camera.reset_smoothing()
	camera.force_update_scroll()


func taking_photo() -> bool:
	return _taking_photo


## 取景用世界里真正的镜头，3D 舞台照旧跟它对齐。只挪镜头，不碰两个人的位置。
## 我正走着
func on_foot() -> bool:
	return me() != null and me().walking


## 取景的时候手指拖着转镜头：横版的镜头不转（city_view.gd 转）
func photo_turn(_by: Vector2) -> void:
	pass


## 拍照、攒相片照的是哪一张 3D 画布（有 vp、post 两样）；平面画面是 null
func picture() -> Node:
	return stage3d if stage3d != null and stage3d.active() else null


## 这个人（up：头顶往上数几成身高）在那张画布上哪儿，0 到 1
func in_picture(a: Node2D, up: float) -> Vector2:
	return stage3d.cam.unproject_position(stage3d.to3d(a.position - Vector2(0, a._height() * up))) / Vector2(stage3d.vp.size)


## TA 就在跟前（框得进一张相片）
func ta_beside() -> bool:
	var a: Node2D = me()
	var b: Node2D = actors.get("mei" if my_role == "qing" else "qing")
	return a != null and b != null and b.visible and absf(b.position.x - a.position.x) < 420.0 and absf(b.position.y - a.position.y) < 40.0


func set_photo_mode(on: bool) -> void:
	_taking_photo = on
	if stage3d != null:
		stage3d.cine.still = on   # 取景的时候镜头端稳
	camera.position_smoothing_enabled = not on
	camera.limit_enabled = not on
	_push = 1.0
	_push_v = 0.0
	_show_push()   # 取景从整幅算起
	if on:
		_photo_camera()
	else:
		_frame_camera(scene)


func _photo_camera() -> void:
	var a := me()
	var b: Actor = actors["mei" if my_role == "qing" else "qing"]
	var view := get_viewport_rect().size
	var h := a._height() * (Actor.BODY_3D_K if a.body_3d else 1.0)
	var span := h * 2.05 if photo_close else VIEW_MIN
	var width := span * 16.0 / 9.0
	var center := a.position - Vector2(0, h * 0.62 if photo_close else span * 0.2)
	# 距离合适时平稳地把两个人一起框进来。太远时镜头跟着自己。
	if b.visible and is_equal_approx(a.position.y, b.position.y):
		var dx := b.position.x - a.position.x
		center.x += dx * 0.5 * (1.0 - smoothstep(width * 0.70, width * 1.05, absf(dx)))
	# 在楼顶看戏，把影人、幕布和台下的人都收进相框。
	if photo_close and PuppetShow.near(scene, a.position):
		span = 540.0
		center = PuppetShow.AT - Vector2(0, 152)
	# 只约束会印上纸的部分。平板上下多出来的那截也算在内，镜头就会被顶下来，裁掉戏台顶。
	span = minf(span, float(camera.limit_bottom - camera.limit_top))
	var zoom := maxf(minf(view.y, view.x * 9.0 / 16.0) / span, view.x / float(scene.width))
	var half := Vector2(view.x, minf(view.y, view.x * 9.0 / 16.0)) * 0.5 / zoom
	center.x = clampf(center.x, camera.limit_left + half.x, camera.limit_right - half.x)
	center.y = clampf(center.y, camera.limit_top + half.y, camera.limit_bottom - half.y)
	camera.zoom = Vector2.ONE * zoom
	camera.position = center
	camera.force_update_scroll()


## 菜单里换了画面（实时 3D / 2D），或者自动模式测出太卡：当前这张图按新设置重摆
func reapply_3d() -> void:
	if scene.is_empty():
		return
	_frame_camera(scene)
	_apply_3d(scene)


## 这张图有 3D 就换上，2D 的画（底图、屋里陈设、夜版、光与空气、人和街坊的身子）收起来
func _apply_3d(sc: Dictionary) -> void:
	if stage3d == null:
		return
	stage3d.show_scene(sc)
	var three := stage3d.active()
	_flat_idle(three)
	art.visible = not three
	home.visible = not three and str(sc.get("id", "")) == home.scene_id  # 屋里陈设只在楼里那张图上摆
	light.visible = not three
	atmos.visible = not three
	if not three:
		_relight(sc)
	if weather != null:
		weather.set_mask(stage3d.weather_mask() if three else [])
	if three:
		stage3d.set_age(_stage_now)
		stage3d.set_look(scene_look())
		stage3d.set_season(_season, weather.kind if weather != null else "", weather.today() if weather != null else "")
		stage3d.set_time(minute, light.night)


## 2D 的画歇着（three）还是干活：歇着时底图、主角的精灵表、街坊图集都不读进显存，回到 2D 的图再读
func _flat_idle(three: bool) -> void:
	art.set_dormant(three)
	street.set_body_3d(three)
	for a in actors.values():
		a.body_3d = three


## 按了出口、服务器还没把人挪过去的这一小会儿：那边要是 2D 画的图，先在后台线程把它的大贴图（底图切片、两个人的精灵表、
## 街坊图集）解出来，人到的那一帧 load() 拿现成的，不卡在主线程上解图。3D 的图上这些贴图平时不占显存，全靠这一下垫着
## 那边是 3D 画的图：贴图用不着，只有它的搭法脚本（stage3d.BUILDERS，用到再读）头一回去时要解析，也放到后台去
func _prewarm(ex: Dictionary) -> void:
	if not ex.has("arrive"):
		return
	var id := str(scene_at(float(ex.arrive[1])).get("id", ""))
	if id == "" or id == str(scene.get("id", "")):
		return
	var paths: Array = []
	if Stage3D.supports(id):
		paths.append(Stage3D.BUILDERS[id])
		stage3d.warm_folks(street.who_at(id))
	else:
		paths = SceneArt.slice_paths(id)
		paths.append_array(street.sheet_paths(id))
		for a in actors.values():
			paths.append_array(a.sheet_paths())
	for p in paths:
		if not p in _warm and ResourceLoader.exists(p) and not ResourceLoader.has_cached(p) and ResourceLoader.load_threaded_request(p) == OK:
			_warm.append(p)


## 后台读的贴图收个尾：换完图（要用的已经被精灵拿住了）或者没走成，把读取任务手里那一份放掉
func _settle_warm() -> void:
	for p in _warm:
		ResourceLoader.load_threaded_get(p)
	_warm.clear()
	_warm_exit = ""
	_warm_near = 0.0


## 站在出口回标题或关游戏，也要取回后台读取任务，免得下一次进屋还占着上一张图的资源。
func _exit_tree() -> void:
	_settle_warm()


## 走到出口跟前（「去公园」的按钮亮着）就开始预读，不等按下去：按下去到服务器把人挪过去只有零点一二秒，
## 不够后台把那边的大贴图解完；人在出口跟前站住、看一眼、再按，这半秒一秒才够。走开几秒还没按就放掉
func _warm_ahead(delta: float) -> void:
	if _exiting > 0.0:
		return
	var ex := nearest_exit()
	if ex.is_empty():
		_warm_near = 0.0
		if not _warm.is_empty():
			_warm_away += delta
			if _warm_away > WARM_KEEP:
				_settle_warm()
		return
	_warm_away = 0.0
	if str(ex.id) == _warm_exit:
		return
	_warm_near += delta
	if _warm_near >= WARM_DWELL:
		_warm_for(ex)


## 替这个出口预读（已经替它读着就不重来；原先替别的出口读的先放掉）
func _warm_for(ex: Dictionary) -> void:
	var id := str(ex.get("id", ""))
	if id == "" or id == _warm_exit:
		return
	_settle_warm()
	_warm_exit = id
	_prewarm(ex)


## 夜版的灯图：只有 2D 画这张图时才烘（一张图一套灯，烘过的不再烘；3D 的图有真灯，用不着）
func _relight(sc: Dictionary) -> void:
	var id := str(sc.get("id", ""))
	if id == _lit_id:
		return
	_lit_id = id
	light.position = Vector2(0, float(sc.top) + SceneArt.TOP)
	light.relight(Vector2(float(sc.width), SceneArt.BOTTOM - SceneArt.TOP), SceneArt.anchors_for(id), SceneArt.scene_mask(id))


## 对门在别的图上（楼上楼下、外地）：这张图上看不见 TA
func _refresh_visible() -> void:
	for r in actors:
		var a: Actor = actors[r]
		if not a.is_local:
			a.visible = a.visible and str(scene_at(a.position.y).get("id", "")) == str(scene.get("id", ""))


func me() -> Actor:
	return actors.get(my_role)


## 镜头跟着谁：平时是我
func eye() -> Actor:
	return actors.get(watching if watching != "" else my_role)


## 人生阶段变了（长大了），换外观
## 人身上离脚 up（世界像素）高的那一点在屏上哪儿。界面上往人头顶、身上摆东西都问这儿，别自己拿画布去换：走着玩的城里人是 3D 镜头看的
func on_screen(a: Node2D, up := 0.0) -> Vector2:
	return get_canvas_transform() * (a.global_position + Vector2(a.fig_dx, -up))


## 世界里的一个像素在屏上有多大（照 a 站的地方）
func px_of(_a: Node2D) -> float:
	return get_canvas_transform().get_scale().x


## TA 要走几步才到（在别处算远）
func ta_far() -> bool:
	return false


## 走到 TA 跟前去。横版照旧由 duet/walk_ui.gd 自己找路，返回 false
func walk_to_ta() -> bool:
	return false


## 新的一份人生到了（快照）：横版不用管，走着玩的城（walk/city_view.gd）要照它摆人
func on_life(_life: Dictionary, _solo: bool) -> void:
	pass


func set_stage(stage: String) -> void:
	_stage_now = stage
	for a in actors.values():
		a.set_stage(stage)
	if light != null:
		light.set_stage(stage, not _stage_set)
	_stage_set = true
	if stage3d != null:
		stage3d.set_age(stage)
	_apply_scene_look()


## 年代（服务器 era.look，取值是五个阶段键）：街景、远景用它，不跟着人的岁数走（ui/era.gd）。空 = 照人生阶段
func set_look(p_look: String) -> void:
	if p_look == look:
		return
	look = p_look
	_apply_scene_look()


## 街上、远处现在按哪一套画
func scene_look() -> String:
	return look if look in Era.LOOKS else _stage_now


func _apply_scene_look() -> void:
	var key := scene_look()
	if street != null:
		street.set_stage(key)
	if art != null:
		art.set_stage(key)
		art.queue_redraw()
	if stage3d != null:
		stage3d.set_look(key)
	_push_home()


## 季节（只是画面：树、天气）。LifeTime.season_of(turn)；turn 决定这一天下不下雨雪
func set_season(season: String, turn := -1) -> void:
	if art != null:
		art.set_season(season)
	if weather != null:
		weather.set_season(season, turn)
	_season = season
	if stage3d != null:
		stage3d.set_season(season, weather.kind if weather != null else "", weather.today() if weather != null else "")


## 时钟：决定昼夜（联机时 apply_world 自动调用；离线预览由 main 喂）
func set_minute(m: float) -> void:
	minute = m
	slot = slot_at(m)
	if street != null:
		street.set_minute(m)
	if light != null:
		light.set_minute(m)
		if art != null:
			art.set_time(light.night, light.dusk(), light.dawn(), m)
		# 互动点的小纸片在夜版上面，夜里跟着暗一点，不然太扎眼
		if _marks != null:
			_marks.modulate = Color.WHITE.lerp(Color(0.72, 0.76, 0.9), light.night)
		if street != null:
			street.set_night(light.night)
		if stage3d != null and stage3d.active():
			stage3d.set_time(m, light.night)


func _process(delta: float) -> void:
	var a := me()
	if a == null:
		return
	# 本地预测的校正：每帧吃掉一部分，人不会瞬移
	if not led and _correction.length_squared() > 0.01:
		var step := _correction * minf(1.0, delta * 10.0)
		a.nudge(step)
		_correction -= step
	# 对方：落后服务器 DELAY 秒，从插值缓冲里取位置
	if net != null and net.clock.is_ready():
		var render_t: float = net.clock.server_now() - SnapshotBuffer.DELAY - lag
		for r in actors:
			var other: Actor = actors[r]
			var buf = buffers[r]
			if (not other.is_local or led) and not buf.is_empty():
				other.net_target = buf.sample(render_t)
	var seen := eye()
	_look_ahead(delta, seen)
	camera.position.x = seen.position.x + _ahead + seen.going * AHEAD_CATCH / camera.position_smoothing_speed
	if not _taking_photo:
		_follow_floor(delta)
		_push_in(delta)
	_enter_scene(scene_at(seen.position.y))
	if _taking_photo:
		_photo_camera()
	_tap_t += delta
	_marks_t += delta
	if _marks_t >= MARKS_EVERY:
		_marks_t = 0.0
		_marks.visible = lag <= 0.0 and not (stage3d != null and stage3d.pool.away())      # 镜头跟到水里去了，岸上的牌子对不上
		_marks.queue_redraw()
	seen.no_tag = watching != ""
	if watching != "":
		seen.visible = true
		return
	_send_timer += delta
	_warm_ahead(delta)
	if _exiting > 0.0:
		_exiting -= delta  # 没走成（服务器没放行）：人还在出口跟前，读好的先留着，走开了 _warm_ahead 再放
		return
	if _send_timer >= MOVE_SEND_INTERVAL and not led:
		_send_timer = 0.0
		if a.position.distance_to(_last_sent) > 2.0:
			_last_sent = a.position
			move_report.emit(a.position)


func _unhandled_input(event: InputEvent) -> void:
	if not controllable or led or me() == null:
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		# 人只在脚下这层地面上左右走：点哪儿，走到那个横坐标
		var target := Vector2(off_seam(clampf(get_global_mouse_position().x, 0.0, float(scene.get("width", map.size[0])))), me().position.y)
		me().far_k = closeness()
		me().walk_target = target
		me().far_k = 1.0
		_tap_fx = target
		_tap_t = 0.0


## 剖开的图上，两间屋子中间立着一道墙的切面。点到墙上的，停在墙旁边：站在墙缝里，人像被切成两半，截图也没法看
const SEAMED := ["ownshop", "building", "primary", "middle", "rental", "newhome", "hospital", "yard", "villa", "tongzi", "compound", "library", "station", "store", "lane", "hotel", "arcade", "nook", "cinema", "campus"]
const SEAM := 58.0


func off_seam(x: float) -> float:
	for at: float in _seams():
		if absf(x - at) < SEAM:
			return at + (SEAM if x >= at else -SEAM)
	return x


## 断线重连 / 进房时的快照：所有人直接放到服务器的位置
func apply_snapshot_actors(server_actors: Variant) -> void:
	if not server_actors is Dictionary:
		return
	for r in ["qing", "mei"]:
		var s: Variant = server_actors.get(r)
		var a: Actor = actors[r]
		if s == null:
			a.visible = false
			continue
		a.visible = true
		var pos := Vector2(float(s.x), float(s.y))
		a.position = pos
		a.walk_target = pos
		a.net_target = pos
		a.snap_remote = true
		buffers[r].clear()
	_correction = Vector2.ZERO
	_corrected_upto = 0
	_last_sent = Vector2.INF


## 服务器 5Hz 的世界广播
func apply_world(view: Dictionary) -> void:
	hints = view.get("hints", [])
	var tracks: Variant = view.get("tracks")
	if tracks is Dictionary:
		for r in tracks:
			duties[r] = tracks[r].get("duty") if tracks[r] is Dictionary else null
			unlocks[r] = tracks[r].get("unlocks", []) if tracks[r] is Dictionary else []
			beds[r] = str(tracks[r].get("bed", "")) if tracks[r] is Dictionary else ""
	# 家里的东西：老服务器没有这两样，当两家都空着
	homes = _role_lists(view.get("homes"))
	buys = _role_lists(view.get("buys"))
	skills = view.get("skills") if view.get("skills") is Dictionary else {}
	if home != null:
		home.set_items(homes)
	if view.has("minute"):
		set_minute(float(view.minute))
	if view.has("slot"):
		slot = int(view.slot)
	playing = bool(view.get("playing", false))
	var t := float(view.get("tick", 0)) / TICK_RATE
	var busy: Array = []
	var qs: Variant = view.actors.get("qing")
	var ms: Variant = view.actors.get("mei")
	# 两个人在同一个点上做同一件事：左右错开半步，别叠成一个人
	var side_by_side: bool = qs != null and ms != null and qs.get("act") != null \
		and qs.get("act") == ms.get("act") and Vector2(qs.x, qs.y).distance_to(Vector2(ms.x, ms.y)) < 4.0
	for r in ["qing", "mei"]:
		var a: Actor = actors[r]
		var s: Variant = view.actors.get(r)
		if s == null:
			a.visible = false
			continue
		var server_pos := Vector2(s.x, s.y)
		# 不在我这张图上的人（楼上、外地）：这儿看不见
		a.visible = a.is_local or str(scene_at(server_pos.y).get("id", "")) == str(scene.get("id", ""))
		if side_by_side:
			var gap := pair_gap(_act_loop(str(qs.get("act")), str(qs.get("spot", ""))))
			server_pos.x += -gap if r == "qing" else gap
		var act: Variant = s.get("act")
		if act != null:
			busy.append(str(act))
		a.asleep = bool(s.get("sleep", false))
		a.doing = "" if act == null else str(act)
		var hob: Dictionary = _free_of(r)
		a.way = str(hob.get("way", "")) if str(hob.get("st", "")) == "do" else ""
		if str(hob.get("st", "")) == "hear" and str(hob.get("id", "")) == "photo":
			a.doing = "photo_take"  # TA 在照我：站好了摆样子
		a.at_spot = str(s.get("spot", "")) if s.get("spot") != null else ""
		a.action_label = "" if act == null or a.asleep else str(doing_names.get(r, _doing_label(r, str(act))))
		a.together = bool(s.get("tg", false)) and a.action_label != ""
		_apply_flash(r, a, act == null and not a.asleep)
		if a.is_local and not led:
			_reconcile(a, server_pos, act != null or a.asleep, int(s.get("seq", 0)))
		else:
			var buf = buffers[r]
			if net == null or not view.has("tick"):
				a.net_target = server_pos
			else:
				buf.push(t, server_pos)
	if street != null:
		street.set_busy(busy)
	for r in ["qing", "mei"]:
		var row: Variant = view.actors.get(r)
		family[r] = {"mate": row.get("mate"), "kid": row.get("kid")} if row is Dictionary else {}
	sync_kin()
	var needs: Variant = view.get("needs")
	if needs is Dictionary:
		for r in actors:
			if needs.get(r) is Dictionary:
				actors[r].needs = needs[r]
	_pair_faces(side_by_side)
	queue_redraw()


## WORLD.free 里这个人那一行（没停下来做爱好是空的）
func _free_of(r: String) -> Dictionary:
	var who: Variant = free_now.get("who")
	var row: Variant = who.get(r) if who is Dictionary else null
	return row if row is Dictionary else {}


## 一个弹一个听（爱好里的「弹给 TA 听」，WORLD.free 的 st 是 hear）：都站定了就脸对着脸
func _hearing(q: Actor, m: Actor) -> bool:
	if q.position.distance_to(m.position) > 260.0 or q.walking or m.walking:
		return false
	var who: Variant = free_now.get("who")
	for r in ["qing", "mei"]:
		if who is Dictionary and who.get(r) is Dictionary and str(who[r].get("st", "")) == "hear":
			return true
	return false


## 搭伴：面对面的几样转过脸来；两人从远处走到一块儿时招个手
func _pair_faces(side_by_side: bool) -> void:
	var q: Actor = actors.get("qing")
	var m: Actor = actors.get("mei")
	if q == null or m == null:
		return
	# 一起踢球：配成对，面对面对着踢一个球
	var passing := side_by_side and q.base_loop() == "kick" and m.base_loop() == "kick"
	q.pass_with = m if passing else null
	m.pass_with = q if passing else null
	q.pass_lead = passing
	m.pass_lead = false
	var lp := q.loop_name()
	var facing := side_by_side and (passing or (lp in Actor.FACE_LOOPS and lp == m.loop_name()))
	if facing or _hearing(q, m):
		q.face_to = 2 if q.position.x <= m.position.x else 3
		m.face_to = 3 if q.position.x <= m.position.x else 2
	elif q._emote == "" and m._emote == "":
		q.face_to = 0
		m.face_to = 0
	var both := q.visible and m.visible and str(scene_at(q.position.y).get("id", "")) == str(scene_at(m.position.y).get("id", ""))
	var d := q.position.distance_to(m.position) if both else INF
	# 挨得近：「一起……中」只写一份（写在两人中间），名字牌往两边让开
	var near := d < 130.0 or (passing and d < PASS_GAP * 2.0 + 30.0)
	var left: Actor = q if q.position.x <= m.position.x else m
	var right: Actor = m if left == q else q
	var one := near and q.together and m.together and q.doing == m.doing
	left.quiet_label = not one and left.role == bar_says
	right.quiet_label = one or right.role == bar_says
	var push := maxf(0.0, (130.0 - d) / 2.0) / maxf(q.scale.x, 0.01) if near else 0.0
	left.tag_dx = -push
	right.tag_dx = push
	left.label_dx = (absf(right.position.x - left.position.x) / 2.0) / maxf(q.scale.x, 0.01) if one else 0.0
	right.label_dx = 0.0
	left.label_dy = 0.0
	# 挨着各做各的事（两行字会叠）：右边那个人的字抬高一行
	right.label_dy = -32.0 if absf(right.position.x - left.position.x) < 420.0 and not right.quiet_label \
		and left.action_label != "" and right.action_label != "" else 0.0
	if d > 700.0:
		_apart = true
	elif _apart and d < 320.0 and not q.walking and not m.walking:
		_apart = false
		for pair in [[q, m], [m, q]]:
			var a: Actor = pair[0]
			if a.loop_name() == "" and not a.asleep:
				a.face_to = 2 if a.position.x <= pair[1].position.x else 3
				a.play_emote("wave", 1.3)
				a.bubble("bang", 1.4)


## 本地预测 + 服务器校正：
## 服务器说「处理完你第 seq 条 MOVE 后你在 P」，我们查当时自己上报的位置 Q；
## P≈Q 说明服务器认可，什么都不做（不会被 200ms 前的旧位置往回拽）；
## P≠Q 说明被限速/边界截过，把差值 P-Q 平滑地加到现在的位置上。
func _reconcile(a: Actor, server_pos: Vector2, busy: bool, seq: int) -> void:
	if busy:
		# 在忙（被服务器放到行动点上、睡着了）：以服务器为准
		a.position = server_pos
		a.walk_target = server_pos
		_correction = Vector2.ZERO
		return
	var reference: Variant = null
	if seq > 0 and seq <= _corrected_upto:
		return
	if net != null and seq > 0:
		reference = net.sent_position(seq)
	if reference == null:
		if a.position.distance_to(server_pos) > SNAP_DIST:
			a.position = server_pos
			a.walk_target = server_pos
			_correction = Vector2.ZERO
		return
	var err: Vector2 = server_pos - (reference as Vector2)
	if err.length() > SNAP_DIST:
		a.position = server_pos
		a.walk_target = server_pos
		_correction = Vector2.ZERO
	elif err.length() > CORRECT_DEADZONE:
		_correction += err
		_corrected_upto = net.last_move_seq()


## 头顶上写的「正在做什么」。日程（duty）的名字跟着这个人走的路：上学 / 出摊 / 过桥上班
## 服务器刚当场结算了一回（main 看到 did 变了）：这个人在那个点上做一会儿这件事
func flash_doing(role: String, act: String, label: String, together: bool, did: Dictionary = {}) -> void:
	_flash[role] = {"act": act, "label": label, "tg": together, "until": Time.get_ticks_msec() + int(FLASH_SECS * 1000.0), "did": did}
	var a: Actor = actors.get(role)
	if a != null:
		_apply_flash(role, a, a.doing == "" and not a.asleep)


func _apply_flash(role: String, a: Actor, idle: bool) -> void:
	var f: Dictionary = _flash.get(role, {})
	if f.is_empty():
		return
	if not idle or Time.get_ticks_msec() > int(f.until):
		_flash.erase(role)
		if idle:
			a.doing = ""
			a.action_label = ""
			a.together = false
			_react(role, a, f)
		return
	a.doing = str(f.act)
	a.action_label = str(f.label)
	a.together = bool(f.tg)


## 这件事在这个点上演哪一套动作（和 actor.loop_name 一样的对法，给还没设上 doing 的时候用）
## 两个人在同一个点做同一件事，左右各让开多远
func pair_gap(loop: String) -> float:
	if loop == "kick":
		return PASS_GAP
	return FACE_GAP if loop in Actor.FACE_LOOPS else PAIR_GAP


func _act_loop(act: String, spot: String) -> String:
	if act == "duty":
		return str(Actor.DUTY_LOOP.get(spot, "wave"))
	return str(Actor.ACTION_LOOP.get(act, ""))


## 演完一回：按 did 的变化给个反应；两个人刚一起做完一回、又挨着，就转过来击个掌
func _react(role: String, a: Actor, f: Dictionary) -> void:
	var did: Dictionary = f.get("did", {}) if f.get("did") is Dictionary else {}
	a.react(did)
	if not bool(f.get("tg", false)):
		return
	var other: Actor = actors.get("mei" if role == "qing" else "qing")
	if other == null or not other.visible or other.asleep or other.loop_name() != "":
		return
	if absf(other.position.x - a.position.x) > 160.0 or absf(other.position.y - a.position.y) > 40.0:
		return
	a.face_to = 2 if a.position.x <= other.position.x else 3
	a.play_emote("five", 1.2)
	if other._emote != "five":
		other.face_to = 3 if a.position.x <= other.position.x else 2
		other.play_emote("five", 1.2)


func _doing_label(role: String, act: String) -> String:
	if bool(actions.get(act, {}).get("duty", false)):
		var d: Variant = duties.get(role)
		if d is Dictionary:
			return str(d.get("label", "忙"))
	return str(actions.get(act, {}).get("label", act))


## 这个位置叫什么（HUD 上「对门在哪」用）。自己家写「家里」，串门写「你家」，不在哪块地方上就写那张图的名字
func place_name(pos: Vector2, role: String) -> String:
	for z in map.zones:
		if Rect2(z.rect[0], z.rect[1], z.rect[2], z.rect[3]).has_point(pos):
			if z.has("owner"):
				return "家里" if str(z.owner) == role else ("你家" if str(z.owner) == my_role else str(z.name))
			return str(z.name)
	var sc := scene_at(pos.y)
	return str(sc.get("name", "路上")) if not sc.is_empty() else "路上"


## 跟前的出口（门、楼梯、街口）。没有返回 {}
## 家里人（爱人、孩子）、有名有姓的街坊，该在眼前这张图上的摆出来
func sync_kin() -> void:
	if street != null:
		var slot := str(street.SLOT_IDS[street._slot_of(minute)])
		var rows := Kin.rows(family, beds, map, str(scene.get("id", "")), slot, _season, street.stage == "old")
		street.set_kin(rows + Folk.rows(folk_book, folk_now, my_role, scene, slot, folk_guest), Folk.known(folk_book, folk_now))


func nearest_exit() -> Dictionary:
	var a := me()
	if a == null or not a.visible or a.action_label != "" or a.asleep or _exiting > 0.0:
		return {}
	var best: Dictionary = {}
	var best_d := SPOT_RADIUS
	for ex in map.get("exits", []):
		var d := absf(float(ex.at[0]) - a.position.x)
		if d >= best_d or absf(float(ex.at[1]) - a.position.y) > 1.0 or vacant(ex):
			continue
		best_d = d
		best = ex
	return best


## 离线逛逛：自己走过去（联机时由服务器挪人）
func walk_through(exit_id: String) -> void:
	for ex in map.get("exits", []):
		if str(ex.id) == exit_id and me() != null:
			var to := Vector2(float(ex.arrive[0]), float(ex.arrive[1]))
			me().position = to
			me().walk_target = to
			_enter_scene(scene_at(to.y))


## 按了出口：先停下，等服务器把人挪到那边（WORLD 里看见自己到了别的图就接着报位置）
func begin_exit() -> void:
	_warm_for(nearest_exit())  # 路过就按的（没站够 WARM_DWELL）：这会儿才开始读，能垫多少垫多少
	_warm_away = 0.0
	_exiting = 1.2
	if me() != null:
		me().walk_target = me().position


var _spots_of: Array = []
var _spots_at := PackedVector2Array()


## 离自己最近、够得着、现在有事可做的互动点
func nearest_spot() -> Dictionary:
	var a := me()
	if a == null or not a.visible or a.action_label != "" or a.asleep or playing:
		return {}
	if not is_same(_spots_of, map.spots):      # 一帧问好几回，几百个点位的坐标先摊平
		_spots_of = map.spots
		_spots_at.clear()
		for sp in _spots_of:
			_spots_at.append(Vector2(sp.at[0], sp.at[1]))
	var best: Dictionary = {}
	var best_d := SPOT_RADIUS
	var here := a.position
	for i in _spots_at.size():
		if absf(_spots_at[i].x - here.x) >= best_d:
			continue
		var d := here.distance_to(_spots_at[i])
		if d < best_d and not action_of(_spots_of[i]).is_empty():
			best_d = d
			best = _spots_of[i]
	return best


## 通往没人住的小院（scene 的 lodge）的门：两个人都不住那儿，就当没有这扇门，街上不挂牌子也走不进去
func vacant(ex: Dictionary) -> bool:
	if bool((scenes.get(str(ex.to), {}) as Dictionary).get("trade", false)):   # 自己的店：两个人谁也没开，老街上就没有这条巷子
		return not _trading()
	if not bool((scenes.get(str(ex.to), {}) as Dictionary).get("lodge", false)):
		return false
	for r in beds:
		if str(_spot(str(beds[r])).get("scene", "")) == str(ex.to):
			return false
	return true


## 两个人里有谁开着店（WORLD.part_work）
func _trading() -> bool:
	var main := get_parent()
	var part: Variant = main.life.get("part_work") if main != null and "life" in main and main.life is Dictionary else null
	for r in ["qing", "mei"]:
		if part is Dictionary and part.get(r) is Dictionary and part[r].get("shop") is Dictionary:
			return true
	return false


## 我今天该去的地方（还去得了才算）。没有返回 {}
func my_duty() -> Dictionary:
	var d: Variant = duties.get(my_role)
	if d is Dictionary and bool(d.get("open", false)):
		return d
	return {}


## 这会儿该奔哪儿：{ spot: 点位（内容里的 spot）, label: 去干什么 }。都不是返回 {}
##   有日程、还去得了：日程那个点位，「过桥上班」「上学」。
##   到了晚上（最后一段）人还醒着、手上没事：回去睡觉。这张图上就有谁都能睡的床（出租屋、海边的招待所、乡下的院子）就睡这儿，
##   不然回服务器说的那张床（beds：自己家、三十岁以后的新家、外地的出租屋）。
func aim() -> Dictionary:
	var duty := my_duty()
	if not duty.is_empty():
		var sp := _spot(str(duty.get("spot", "")))
		return {} if sp.is_empty() else {"spot": sp, "label": str(duty.get("label", ""))}
	var my := me()
	if my == null or slot < SLOTS.size() - 1 or my.asleep or my.doing != "":
		return {}
	var here := str(scene.get("id", ""))
	var bed := _spot(str(beds.get(my_role, "")))
	if not bed.is_empty() and str(bed.get("scene", "")) == here:
		return {"spot": bed, "label": "睡觉"}  # 小院里两张床，回自己那张
	for sp in map.get("spots", []):
		if str(sp.get("scene", "")) == here and (sp.get("actions", []) as Array).has("sleep") and spot_owner(sp) == "":
			return {"spot": sp, "label": "睡觉"}
	return {} if bed.is_empty() else {"spot": bed, "label": "回家睡觉"}


func _spot(id: String) -> Dictionary:
	if id == "":
		return {}
	for sp in map.get("spots", []):
		if str(sp.id) == id:
			return sp
	return {}


## 该奔的那个地方，站在这儿下一步走哪几个出口（出口 id，见 route_exits）。换了图、换了一层、换了目的地才重算
func aim_route() -> Array:
	var sp: Dictionary = aim().get("spot", {})
	var my := me()
	if sp.is_empty() or my == null:
		_route = []
		_route_key = ""
		return _route
	var here := str(scene.get("id", ""))
	var key := "%s|%d|%s" % [here, int(my.position.y), str(sp.id)]
	if key != _route_key:
		_route_key = key
		_route = route_exits(map.get("exits", []), here, my.position.y, str(sp.get("scene", "")), float(sp.at[1]))
	return _route


## 今天命运准备的事在别的图上：该走的那个出口底下挂上那句提示（「庙会上有人喊套圈」），跟着走就到了。
## 原来提示只飘在它自己那张图上，人不在那儿就不知道今天哪儿有事，写好的相遇十件有九件白白过去。
## 只替 role 指他自己的和两个人的；过了钟点的不挂，没到钟点的前头写上是哪一段。返回 { 出口 id: 字 }，一个出口只挂一句，两个人的事在前（服务器就是这么排的）。
## 纯函数，单测 unit_day.gd
static func hint_exits(m: Dictionary, list: Array, role: String, here: String, y: float, now: int) -> Dictionary:
	var out := {}
	for h: Dictionary in list:
		if str(h.get("role", role)) != role or h.has("lock"):  # 差一样的不往那儿指
			continue
		var text := str(h.get("text", ""))
		var span: Array = h.get("when", []) if h.get("when") is Array else []
		if span.size() == 2:
			var first := -1
			for i in range(clampi(now, 0, SLOTS.size() - 1), SLOTS.size()):
				if float(span[0]) < SLOTS[i][1] and float(span[1]) > SLOTS[i][0]:
					first = i
					break
			if first < 0:
				continue
			if first > now:
				text = "%s：%s" % [SLOTS[first][2], text]
		for z: Dictionary in m.get("zones", []):
			if str(z.id) != str(h.zone):
				continue
			var there := str(z.get("scene", ""))
			var floors: Array = []
			for sc: Dictionary in m.get("scenes", []):
				if str(sc.id) == there:
					floors = sc.get("floors", [])
			var f := int(z.get("floor", 0))
			for id: String in route_exits(m.get("exits", []), here, y, there, float(floors[f]) if f < floors.size() else y):
				if not out.has(id):
					out[id] = text
			break
	return out


func _hint_exits() -> Dictionary:
	var my := me()
	if my == null or hints.is_empty():
		return {}
	var here := str(scene.get("id", ""))
	var key := "%s|%d|%d|%s" % [here, int(my.position.y), slot, str(hints)]
	if key != _hint_key:
		_hint_key = key
		_hint_ex = hint_exits(map, hints, my_role, here, my.position.y, slot)
	return _hint_ex


## 该奔的那个地方，在这张图上先奔哪一点：{ at: 世界坐标（贴边的箭头指着它）, x: 走到哪个横坐标, label: 「过桥上班」 }。
## 要走出口就是离我最近的那个该走的出口，已经到了那一层就是点位自己。没处可奔、走不到返回 {}。
## ui/guide.gd 拿它在那一点走出画面时贴一个屏幕边上的箭头，点一下箭头人就走到 x
func aim_mark() -> Dictionary:
	var a := aim()
	var my := me()
	if a.is_empty() or my == null:
		return {}
	var sp: Dictionary = a.spot
	var route := aim_route()
	var best := {}
	for ex in map.get("exits", []):
		if route.has(str(ex.id)) and (best.is_empty() or absf(float(ex.at[0]) - my.position.x) < absf(float(best.at[0]) - my.position.x)):
			best = ex
	if not best.is_empty():
		return {"at": Vector2(float(best.at[0]), float(best.at[1]) - 290.0), "x": float(best.at[0]), "label": a.label}  # 牌子上头一截：贴边的箭头不压着别的牌子
	if str(sp.get("scene", "")) == str(scene.get("id", "")) and absf(float(sp.at[1]) - my.position.y) <= 1.0:
		return {"at": Vector2(float(sp.at[0]), float(sp.at[1]) - 120.0), "x": float(sp.at[0]), "label": a.label}  # 半人高：不压着地上那排点位的字
	return {}


## 贴边的箭头被点了一下（guide.gd）：走到该走的那个出口、那个点位跟前。没处可奔返回 false
func walk_to_aim() -> bool:
	var mark := aim_mark()
	var my := me()
	if mark.is_empty() or my == null or not controllable:
		return false
	return walk_to_x(float(mark.x))


## 顺着脚下这层地面走到这个横坐标
func walk_to_x(x: float) -> bool:
	var my := me()
	if my == null or not controllable:
		return false
	var target := Vector2(clampf(x, 0.0, float(scene.get("width", map.size[0]))), my.position.y)
	my.walk_target = target
	_tap_fx = target
	_tap_t = 0.0
	return true


## WORLD 里 { qing: [...], mei: [...] } 这种按人分的单子；不是这个形状就当空的
static func _role_lists(v: Variant) -> Dictionary:
	var out := {"qing": [], "mei": []}
	if v is Dictionary:
		for r in out:
			var l: Variant = v.get(r)
			if l is Array:
				out[r] = (l as Array).map(func(x): return str(x))
	return out


## 这个点位是哪一户的：点位所在地点的 owner；不在哪户人家里（楼道、街上）是 ""
func spot_owner(spot: Dictionary) -> String:
	return str(_zone_owner.get(str(spot.get("zone", "")), ""))


## 两家的家境（main 从 life 的家庭里读：0 清贫 1 小康 2 殷实）和现在的年代名（era.decade）：屋里怎么摆
func set_home_look(wealth: Dictionary, p_decade: String) -> void:
	home_wealth = wealth
	decade = p_decade
	_push_home()


func _push_home() -> void:
	if home != null:
		home.set_look(home_wealth, decade, scene_look())


## 我现在在这个点位上能做的事。和服务器 world.ts 的 worldPickAction 一个规则：
## 点位上的行动按顺序看，日程只给今天该来这儿、还来得及的人，其余按年纪、关口上挣来的资格、钟点取第一件合适的。没有就是 {}
func action_of(spot: Dictionary, want := "", menu_fallback := true) -> Dictionary:
	var menu := actions_of(spot)
	if want != "":
		for a in menu:
			if str(a.get("id", "")) == want:
				return a
	# 不点菜单：头一件现在就能做的；都不在钟点上，还是头一件（点了服务器回「现在不是时候」）。
	# menu 的事只在点到时做，不点的时候轮不到它（和服务器 worldPickAction 一样）
	var first := {}
	for a in menu:
		if bool(a.get("menu", false)):
			continue
		if not bool(a.get("_late", false)):
			return a
		if first.is_empty():
			first = a
	if not first.is_empty() or not menu_fallback:
		return first
	# 原来那几件这个人一件都做不了（不是这一行的、没那样本事），可菜单上有后添的事：这个点位照样用得上，先摆菜单上的头一件。
	# 驾校就是这样：没驾照的人「开夜班出租」做不了，「去驾校学车」得摆得出来（12-09 截图才查出来驾校一直是隐形的）
	for a in menu:
		if bool(a.get("menu", false)) and not bool(a.get("_late", false)):
			return a
	for a in menu:
		if bool(a.get("menu", false)):
			return a
	return first


## 不点菜单时服务器会做的那一件（menu 的事不算）：按钮按下去要不要带上「点的是哪件」靠它比（main.gd 的 first）
## 上学上班没到点也算头一件：服务器不管钟点，先轮到它再回「还没到点」。这儿照着认，早到的人点别的事才会带上点的是哪件
func head_of(spot: Dictionary) -> Dictionary:
	for a in actions_of(spot):
		if not bool(a.get("menu", false)) and (bool(a.get("duty", false)) or not bool(a.get("_late", false))):
			return a
	return action_of(spot, "", false)


## 这个点位的菜单：这个人现在看得见的几件事，按 spots[].actions 的顺序（和服务器 worldPickAction 同一套规矩）。
## 不在钟点上的也列着，带 _late（按钮上写「几点以后」）；上学上班只在是自己那份日程的地方才有
func actions_of(spot: Dictionary) -> Array:
	var out: Array = []
	var ids: Array = spot.get("actions", [])
	if ids.is_empty() and spot.has("action"):
		ids = [spot.action]
	for id in ids:
		var act: Dictionary = actions.get(id, {})
		if act.is_empty():
			continue
		if bool(act.get("duty", false)):
			var d := my_duty()
			if not d.is_empty() and str(d.get("spot", "")) == str(spot.id):
				var mine := act.duplicate()
				mine["label"] = str(d.get("label", act.get("label", "")))
				var from := int((d.get("slots", [slot]) as Array)[0])
				if slot < from:  # 没到上课上班的那一段：灰着，写几点开始，别等按了才说
					mine["_late"] = true
					mine["_from"] = SLOTS[from][0]
				for k in ["until", "money", "energy"]:
					mine[k] = d.get(k)
				out.append(mine)
				# 今天这个班还能怎么上（服务器 shift.ts）：多干一阵、少干半天。算 menu 的事，不点就是照常
				for way in (d.get("ways", []) as Array):
					var alt := act.duplicate()
					alt.merge(way as Dictionary, true)
					alt["menu"] = true
					if slot < from:
						alt["_late"] = true
						alt["_from"] = SLOTS[from][0]
					out.append(alt)
			continue
		var rq: Dictionary = act.get("requires", {})
		if rq.has("minAge") and age < int(rq.minAge):
			continue
		if rq.has("maxAge") and age > int(rq.maxAge):
			continue
		# 带孩子的事：孩子在这个岁数段才做得了，没孩子做不了（服务器 requires.kidAge，docs/FAMILY.md）
		var ka: Variant = rq.get("kidAge")
		if ka is Array and ka.size() == 2 and (kid_age < 0 or kid_age < int(ka[0]) or kid_age > int(ka[1])):
			continue
		# 标记在服务器手里，客户端只认它发来的那张单子
		if (rq.has("flags") or rq.has("notFlags")) and not (unlocks.get(my_role, []) as Array).has(str(id)):
			continue
		# 家里得有这样东西（content/home.yaml）：看点位那一户——去对门就看对门家；不在谁家的点位看自己家
		var need_home: Variant = rq.get("home")
		if need_home is Array and not (need_home as Array).is_empty():
			var owner := spot_owner(spot)
			var have: Array = homes.get(owner if owner != "" else my_role, [])
			if not (need_home as Array).all(func(x): return have.has(str(x))):
				continue
		# 攒钱买：只在自己家、而且服务器说现在买得了（buys[我] 里有它）
		var buy: Variant = act.get("buys")
		if buy != null and str(buy) != "":
			if spot_owner(spot) != my_role or not (buys.get(my_role, []) as Array).has(str(id)):
				continue
		# 上课（content/skills.yaml）：学会了的、外头还没有教的不摆；摆着的带上「上到第几回、学费」（_learn，按钮和菜单牌子上写）
		if str(act.get("learns", "")) != "":
			var lr := learn_of(str(id))
			# 菜单上的课没开着就不摆。不在菜单上的（夜校）学会了照常去，只是不再写回数
			if lr.is_empty() and bool(act.get("menu", false)):
				continue
			if not lr.is_empty():
				act = act.duplicate()
				act["_learn"] = lr
		var hours: Variant = rq.get("hours")
		if hours is Array and hours.size() == 2 and not overlaps(hours, slot):
			var late := act.duplicate()
			late["_late"] = true
			out.append(late)
			continue
		out.append(act)
	return out


## 这门课我上到哪了：[上到第几回, 要几回, 这一回要交的学费]；学会了、报不了名、老服务器不发，都是空的
func learn_of(action_id: String) -> Array:
	var mine: Variant = skills.get(my_role)
	var open: Variant = mine.get("open") if mine is Dictionary else null
	var v: Variant = open.get(action_id) if open is Dictionary else null
	return v if v is Array and v.size() >= 3 else []


## 回数：整数就写整数，半回写一位小数
static func learn_n(v: Variant) -> String:
	var n := float(v)
	return str(int(round(n))) if absf(n - round(n)) < 0.05 else "%.1f" % n


## 上课的按钮小字：没报名写学费和一共几回，报了名写上到第几回。money 是手头的钱（不够交学费就说）
static func learn_text(lr: Array, money: float) -> String:
	var fee := float(lr[2])
	if fee > 0.0:
		return "学费 %s %d 回%s" % [Money.text(fee), int(lr[1]), "（钱不够）" if money < fee else ""]
	if float(lr[0]) > 0.0:
		return "上了 %s/%d 回" % [learn_n(lr[0]), int(lr[1])]
	return "上 %d 回" % int(lr[1])


## 菜单牌子上跟在名字后面的那一截：报了名的写「2/4」，没报名、要交学费的写「25 块」
static func learn_chip(lr: Array) -> String:
	if float(lr[0]) > 0.0:
		return " %s/%d" % [learn_n(lr[0]), int(lr[1])]
	return " " + Money.text(float(lr[2])) if float(lr[2]) > 0.0 else ""


## 这一分钟在第几段
static func slot_at(m: float) -> int:
	for i in SLOTS.size():
		if m < float(SLOTS[i][1]):
			return i
	return SLOTS.size() - 1


## 钟点窗 [从, 到] 和第 i 段有没有重叠（服务器 worldOverlaps）
static func overlaps(win: Array, i: int) -> bool:
	return float(win[0]) < float(SLOTS[i][1]) and float(win[1]) > float(SLOTS[i][0])


## 对门正在这个点位上做同一件事：现在过去就是搭伴
func partner_doing(spot: Dictionary, act: Dictionary) -> bool:
	var other: Actor = actors.get("mei" if my_role == "qing" else "qing")
	if other == null or not other.visible or other.asleep or act.is_empty():
		return false
	return other.doing == str(act.get("id", "")) and other.at_spot == str(spot.get("id", ""))


# ======================================================================
# 互动点 + 命运提示（在叠印层之上）
# ======================================================================

func draw_marks(c: CanvasItem) -> void:
	# 点位不写的时候（停下来做爱好）人脚下的名字、头顶的话照样写着，得照样缩
	tag_k = clampf(1.12 / camera.zoom.x, 0.24, 1.0)
	for r in actors:
		actors[r].tag_k = tag_k
	if map.is_empty() or watching != "" or hush:
		return
	var f := P.display()
	var near := nearest_spot()
	var t := _tap_t
	_taken = body_rects()
	var seen := seen_rect()
	var labeled: Array = []  ## 挨得很近的同名互动点（两扇门）只写一次
	var tags: Array = []     ## 要写的牌子 [先后, 字, 钉子在哪, 底色]，攒齐了一块儿排
	var who: Actor = actors.get(my_role)
	var me_at: Vector2 = who.position if who != null else Vector2.INF
	# 点击落点：一个墨圈散开
	if _tap_fx != Vector2.INF and t < 0.6:
		c.draw_arc(_tap_fx, 10.0 + t * 40.0, 0, TAU, 24, Color(P.INK, 0.6 * (1.0 - t / 0.6)), 2.0)
	var duty := my_duty()
	var here := str(scene.get("id", ""))
	# 今天该去的地方怎么走：这一层该走的那个出口亮着，牌子底下挂着去干什么（「过桥上班」）
	var going := aim()
	var route := aim_route()
	_draw_exits(c, f, here, route, str(going.get("label", "")))
	for sp in map.spots:
		if str(sp.get("scene", "")) != here:
			continue
		var at := Vector2(sp.at[0], sp.at[1])
		if not seen.has_point(at):
			continue  # 整张图的钉子原来每帧都画一遍，街上一帧四百多次绘制，九成在镜头外头
		var act := action_of(sp)
		if act.is_empty():
			continue  # 这个年纪、这个时候在这儿没事可做：不画，免得走过去扑个空
		var is_near: bool = not near.is_empty() and near.id == sp.id
		var is_duty: bool = not duty.is_empty() and str(duty.get("spot", "")) == str(sp.id)
		var is_aim: bool = is_duty or (not going.is_empty() and str((going.spot as Dictionary).id) == str(sp.id))
		if is_aim and not is_near:
			# 今天该去的地方、晚上该回的那张床：一圈自己颜色的波纹往外散，远远就看得见
			var k := fmod(Time.get_ticks_msec() / 1400.0, 1.0)
			c.draw_arc(at, 14.0 + k * 34.0, 0, TAU, 32, Color(P.role_color(my_role), 0.9 * (1.0 - k)), 4.0, true)
		_draw_pin(c, at, is_near, P.role_color(my_role) if is_aim else P.INK)
		if is_near:
			continue  # 走近了由底部按钮显示，不重复
		var label := str(act.get("label", ""))
		var aim := goal_stat(act)  ## 这儿能长关口要看的那一项
		if is_duty:
			var from: int = int((duty.get("slots", [slot]) as Array)[0])
			label = str(duty.get("label", label))  # 没到点的时候 act 是这儿眼下能做的别的事，牌子照样写上班
			label += " · %s" % ("现在" if from <= slot else str(SLOTS[from][2]))
		elif aim != "":
			label += " · 长" + aim
		# 离得远的只留一个钉子，走近了牌子才翻出来；今天该去的、冲关口用得上的老远就写着
		var far := me_at.distance_to(at) if me_at != Vector2.INF else 0.0
		if not is_aim and aim == "" and far > TAG_NEAR:
			continue
		var dup := false
		for l in labeled:
			if l[0] == label and (l[1] as Vector2).distance_to(at) < 120.0:
				dup = true
		if dup:
			continue
		labeled.append([label, at])
		tags.append([0.0 if is_aim else (1.0 if aim != "" else 2.0) + far * 0.0001, label, at, P.role_color(my_role) if is_aim or aim != "" else P.INK])
	# 要紧的先占地方，后来的往下让；三层都占满了就只留钉子，不硬挤
	tags.sort_custom(func(a, b): return a[0] < b[0])
	for tg in tags:
		var tw0 := f.get_string_size(tg[1], HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FS).x
		var spot_box := place_tag(Rect2((tg[2] as Vector2) + Vector2(-tw0 / 2.0 - 14.0, 20.0) * tag_k, Vector2(tw0 + 28.0, 36.0) * tag_k), 40.0 * tag_k, _taken)
		if spot_box.size.x <= 0.0:
			continue
		_taken.append(spot_box)
		draw_tag(c, spot_box, str(tg[1]), tg[3], TAG_FS, tag_k)
	# 露出来的马脚：一行字，飘在那个地方（TA 一个人的不飘给我看）。差一样的灰着，写明差什么
	for h in hints:
		if h.has("cue") and str(h.get("role", my_role)) != my_role:
			continue
		for z in map.zones:
			if z.id == h.zone and str(z.get("scene", "")) == here:
				var top := Vector2(z.rect[0] + z.rect[2] / 2.0, z.rect[1] + 36 + sin(Time.get_ticks_msec() / 900.0) * 4.0)
				var tw := f.get_string_size(str(h.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
				draw_tag(c, Rect2(top + Vector2(-tw / 2.0 - 14, -26) * tag_k, Vector2(tw + 28, 38) * tag_k), str(h.text), P.INK_SOFT if h.has("lock") else P.OVERLAP, 26, tag_k)


const MARKS_EVERY := 0.030   ## 点位和门牌多久重画一回（秒）：它们画在世界里，镜头挪了不用重画，高刷屏上别跟着一秒画一百二十回
const SEEN_PAD := 280.0      ## 镜头框外头再留这么宽（世界像素），这以外的点位和门牌不画
var _marks_t := 0.0


## 镜头这会儿看得见的那一块（世界坐标，留了边）
func seen_rect() -> Rect2:
	var size := get_viewport_rect().size / camera.zoom
	return Rect2(camera.get_screen_center_position() - size * 0.5, size).grow(SEEN_PAD)


const TAG_FS := 24
const TAG_NEAR := 560.0   ## 离我这么近的点位才写字
var tag_k := 1.0          ## 牌子缩到几成：镜头推近了字不跟着变大，屏幕上总是一般大小
var _taken: Array = []    ## 这一帧已经有人占着的地方（人、名字牌、排好的牌子）


## 人和他脚下的名字牌占着的地方：牌子不盖人
func body_rects() -> Array:
	var out: Array = []
	for r in actors:
		var a: Actor = actors[r]
		if a == null or not a.visible:
			continue
		# 画出来多高和节点的 scale 没关系（精灵、人偶都把它除掉了，见 actor.gd 的 _draw_over）：多乘一遍，牌子会让得太高，钻到顶上那排按钮底下
		var h := a._height() * (Actor.BODY_3D_K if a.body_3d else 1.0)
		out.append(Rect2(a.position + Vector2(-46.0, -h - 20.0), Vector2(92.0, h + 20.0)))
		out.append(Rect2(a.position + a.name_box().position * a.scale, a.name_box().size * a.scale))
	return out


## 牌子想摆在 want；碰着谁就一格一格（step，负的往上）挪开，最多挪两格。都不行返回空的
static func place_tag(want: Rect2, step: float, taken: Array) -> Rect2:
	for i in 3:
		var r := Rect2(want.position + Vector2(0, step * i), want.size)
		var free := true
		for t in taken:
			if (t as Rect2).grow(3.0).intersects(r):
				free = false
				break
		if free:
			return r
	return Rect2()


## 一块小纸签：color 是墨就是白纸黑字；是谁的颜色，就整块印成那个颜色、反白
static func draw_tag(c: CanvasItem, box: Rect2, text: String, color: Color, fs := TAG_FS, k := 1.0) -> void:
	c.draw_set_transform(box.position, 0.0, Vector2(k, k))
	var r := Rect2(Vector2.ZERO, box.size / k)
	var plain := color == P.INK
	Paper.sheet(c.get_canvas_item(), r, P.PAPER_HI if plain else color, P.INK, P.SHADE, Vector2(2, 4), 2.4, 6.0)
	var f := P.display()
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	c.draw_string(f, Vector2(r.get_center().x - w / 2.0, r.get_center().y + fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, P.INK if plain else P.PAPER_HI)
	c.draw_set_transform(Vector2.ZERO)


## 点位上的钉子：一枚图钉；走到跟前外头多一个手画的圈，一胀一缩
func _draw_pin(c: CanvasItem, at: Vector2, near: bool, color: Color) -> void:
	var ci := c.get_canvas_item()
	c.draw_set_transform(at, 0.0, Vector2(tag_k, tag_k))
	at = Vector2.ZERO
	Paper.pin(ci, at, 10.0, P.role_color(my_role) if near else color)
	if near:
		var r := 20.0 + sin(Time.get_ticks_msec() / 160.0) * 2.5
		Paper.ring(ci, at, r + 1.0, P.PAPER_HI, 7.0, 4.0)
		Paper.ring(ci, at, r, P.role_color(my_role), 4.0, 4.0)
	c.draw_set_transform(Vector2.ZERO)


## 这件事能长纸带上正盯着的那一项吗：能就回那一项的名字（「魅力」），不能回空串。一回长得太少（< 0.2）的不算
func goal_stat(act: Dictionary) -> String:
	if goal_keys.is_empty() or bool(act.get("sleep", false)) or bool(act.get("duty", false)):
		return ""
	var st: Dictionary = act.get("stats", {}) if act.get("stats") is Dictionary else {}
	for k in goal_keys:
		if float(st.get(k, 0.0)) >= 0.2:
			return str(P.STAT_NAME[k])
	return ""


## 出口：门框上头挂一块搪瓷门牌，写往哪儿去。今天要去的地方在那边，牌子上一圈自己颜色的波纹
## 该奔的那个地方怎么走：站在 here 这张图、脚下是 y 这条地平线，下一步该走哪几个出口（出口 id）。
## exits 是内容里的出口表；to_scene / to_y 是该去的那个点位在哪张图、哪条地平线。
## 先按图找最短的路（过一个出口算一步）：这一层有通向下一张图的出口就是它；没有，先走这张图里通到那一层的楼梯（楼顶下楼道）。
## 已经和那个点位在同一层了返回空（点位自己有波纹）。走不到也返回空。纯函数，单测 unit_day.gd
static func route_exits(exits: Array, here: String, y: float, to_scene: String, to_y: float) -> Array:
	var out: Array = []
	if to_scene == "":
		return out
	# 从目的地往回数：每张图离它几步
	var dist := {to_scene: 0}
	var queue: Array = [to_scene]
	while not queue.is_empty():
		var cur := str(queue.pop_front())
		for ex in exits:
			var from := str(ex.scene)
			if str(ex.to) == cur and from != cur and not dist.has(from):
				dist[from] = int(dist[cur]) + 1
				queue.append(from)
	if not dist.has(here):
		return out
	var want_y: Array = []  # 这张图上要先走到的那几条地平线
	if here == to_scene:
		want_y.append(to_y)
	else:
		for ex in exits:
			if str(ex.scene) == here and dist.has(str(ex.to)) and int(dist[str(ex.to)]) == int(dist[here]) - 1:
				if absf(float(ex.at[1]) - y) <= 1.0:
					out.append(str(ex.id))
				want_y.append(float(ex.at[1]))
	if not out.is_empty():
		return out
	for wy in want_y:
		if absf(float(wy) - y) <= 1.0:
			return out
	for ex in exits:
		if str(ex.scene) != here or str(ex.to) != here or absf(float(ex.at[1]) - y) > 1.0:
			continue
		for wy in want_y:
			if absf(float(ex.arrive[1]) - float(wy)) <= 1.0 and not out.has(str(ex.id)):
				out.append(str(ex.id))
	return out


## route：今天该去的地方要走的那几个出口（route_exits），牌子外头一圈波纹，底下挂 duty_label
func _draw_exits(c: CanvasItem, f: Font, here: String, route: Array, duty_label: String) -> void:
	var near := nearest_exit()
	var said: Rect2 = street.said_rect() if street != null else Rect2()
	var told := _hint_exits()
	var seen := seen_rect()
	for ex in map.get("exits", []):
		if str(ex.scene) != here or vacant(ex):
			continue
		var at := Vector2(float(ex.at[0]), float(ex.at[1]))
		if at.x < seen.position.x or at.x > seen.end.x:
			continue
		var label := str(ex.label)
		var to: Dictionary = scenes.get(str(ex.to), {})
		var is_near: bool = not near.is_empty() and str(near.id) == str(ex.id)
		var on_route := route.has(str(ex.id))
		var young := not on_route and too_young(to, age)
		if young and not is_near:
			continue  # 照岁数还去不了的不挂牌子：城跟着人一点一点变大，长到了才冒出来（章首卡写「新去处」）
		var far_away: bool = not to.is_empty() and to.get("far", false)
		if far_away:
			label += "（外地）"
		# 箭头：往左还是往右、往上还是往下（同一张图上下楼）
		var dir := Vector2.UP if str(ex.to) == here and float(ex.arrive[1]) < at.y else (Vector2.DOWN if str(ex.to) == here else (Vector2.LEFT if at.x < float(scene.get("width", 0)) / 2.0 else Vector2.RIGHT))
		var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, EXIT_FS).x
		var want := Rect2(at + Vector2((-w / 2.0 - 44.0) * tag_k, -238.0), Vector2(w + 88.0, 50.0) * tag_k)
		var box := place_tag(want, -56.0 * tag_k, _taken)
		if box.size.x <= 0.0:
			box = Rect2(want.position + Vector2(0, -112.0 * tag_k), want.size)
		_taken.append(box)
		if box.grow(4.0).intersects(said):
			continue  # 街坊正站在牌子跟前说话：这几秒让他说完，底下的大按钮上写着去哪儿
		var mine := P.role_color(my_role)
		var ci := c.get_canvas_item()
		if on_route:
			var k := fmod(Time.get_ticks_msec() / 1400.0, 1.0)
			Paper.stroke(ci, Paper.outline(box.grow(6.0 + k * 20.0), 12.0), Color(mine, 0.9 * (1.0 - k)), 5.0, true)
		var hot := (is_near or on_route) and not young
		c.draw_set_transform(box.position, 0.0, Vector2(tag_k, tag_k))
		var plate := Rect2(Vector2.ZERO, box.size / tag_k)
		Kit.draw_plate(c, plate, label, EXIT_FS, mine if hot else Color(0, 0, 0, 0), 22.0, young)
		var ink := P.PAPER_HI if hot else (P.INK_MID if young else P.INK)
		var tip := Vector2(34.0, plate.get_center().y)
		var across := dir.orthogonal()
		Paper.fill(ci, PackedVector2Array([tip + dir * 11.0, tip - dir * 7.0 + across * 10.0, tip - dir * 7.0 - across * 10.0]), ink)
		c.draw_set_transform(Vector2.ZERO)
		# 那边有能长关口那一项的地方：牌子底下挂一小条自己颜色的「长魅力」
		# 今天该去的地方走这边：那一小条写去干什么（「上学」「过桥上班」），比「长魅力」要紧，占了它的位置
		var aim := _aim_in(str(ex.to)) if str(ex.to) != here and not young else ""
		var strip := duty_label if on_route and duty_label != "" else ("那边长" + aim if aim != "" else "")
		var under := box.end.y + 6.0 * tag_k
		if told.has(str(ex.id)):
			# 今天那边有事：叠印色的一条，和飘在那张图上的提示一个颜色。一句话挺长，压在牌子上沿，挂底下会糊住站在跟前的街坊的脸
			var hw := f.get_string_size(str(told[ex.id]), HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
			var hb := Rect2(Vector2(box.get_center().x - (hw / 2.0 + 14.0) * tag_k, box.position.y - 42.0 * tag_k), Vector2(hw + 28.0, 36.0) * tag_k)
			draw_tag(c, hb, str(told[ex.id]), P.OVERLAP, 24, tag_k)
			_taken.append(hb)
		if strip != "":
			var aw := f.get_string_size(strip, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			draw_tag(c, Rect2(Vector2(box.get_center().x - (aw / 2.0 + 13.0) * tag_k, under), Vector2(aw + 26.0, 32.0) * tag_k), strip, P.INK, 22, tag_k)


## 那张图照岁数铁定还去不了（content/map.yaml 的 unlock）：最宽的那一条也嫌小。牌子先不挂，走到跟前才印一块灰的，按钮上写一声。
## 别的由头（认不认识、有没有那本事）客户端说不准，今天要去报到、有人领着的又去得了，所以只是说一声，按下去还是服务器定
static func too_young(to: Dictionary, now: int) -> bool:
	var u: Variant = to.get("unlock")
	if not u is Dictionary:
		return false
	if now < int(u.get("minAge", 0)):
		return true
	var ways: Array = u.get("any", [])
	return not ways.is_empty() and ways.all(func(w: Dictionary) -> bool: return now < int(w.get("minAge", 0)))


const EXIT_FS := 28


## 那张图上有没有能长关口那一项的点位（有就回那一项的名字）
func _aim_in(scene_id: String) -> String:
	if goal_keys.is_empty():
		return ""
	for sp in map.spots:
		if str(sp.get("scene", "")) != scene_id:
			continue
		var act := action_of(sp)
		if act.is_empty():
			continue
		var aim := goal_stat(act)
		if aim != "":
			return aim
	return ""


class _Marks extends Node2D:
	var view: Node

	func _init(v: Node) -> void:
		view = v

	func _draw() -> void:
		view.draw_marks(self)
