extends Camera3D
## 跟在身后的镜头。人不碰它，它慢慢转到人走的方向；人一拖，听人的，松手一会儿再接着跟。
## 往几个方向探路：侧面要撞墙了先绕开，绕不开才拉近；拉近要快、退回去要慢，不然一路抽。
## 不晃、不自己急转；高低限在一个范围里（低头看地、抬头看天都收着），是给容易晕的人留的。

const FOV := 52.0
const PITCH := [-0.16, 0.72]      ## 抬头、低头各到多少（弧度，正的是从上往下看）
const TURN := 1.5                 ## 自己跟过去最快一秒几弧度
const OVER := 0.86                ## 后头没地方了，最多抬到多高往下看（弧度）
const STEPS := [0.32, 0.56, OVER]  ## 一档一档试：矮摊子抬一点就越过去了，别一下抬到只看得见地皮
const CLEAR := 0.75               ## 镜头底下至少空这么高：身后是台阶，不贴着踏步看
const HOLD := 1.4                 ## 人松手以后多久再接着跟（秒）
const SHOULDER := 0.38            ## 往旁边偏一点，人不挡住要去的地方、不盖住远处的高地标
const CRAMPED := 2.0              ## 站住做事的时候，身后不到这么些米就往宽敞的那边转
const SPIN := 1.3                 ## 有人、有树干挡在当中，让开时最快一秒转多少
const LET := 0.12                 ## 人有半米宽，盖住这么一点边不算挡
const FEEL := [0.0, 0.35, -0.35, 0.75, -0.75]

var yaw := 0.0                    ## 镜头朝哪
var pitch := 0.06
var auto := 1.0                   ## 自己跟得多紧：0 不跟
var away := 1.0                   ## 远近倍数（菜单里调）
var pull := 1.0                   ## 这会儿拉近到几成
var close := false                ## 贴得太近，人先不画
var fixed := {}                   ## 不跟人，停在一处看（栏杆那一处）：{eye, at}
var boxed := false                 ## 人在地铁车厢里：横着站也转到顺着车厢看
var posts: Array = []             ## 街上的树干、灯杆：[脚下, 多粗（半径）]，walk.gd 换块的时候给
var turned := 0.0                 ## 上一秒自己转了多少（量「急转」用）
var _free := 9.0
var _ball := SphereShape3D.new()
var _h := 1.0
var _lift := 0.0
var _tip := OVER                  ## 这会儿往哪一档抬
var _rise := 0.0                  ## 底下不够高，垫上来多少
var _d := 3.4
var _side := 1.0                  ## 肩膀那一点偏移用几成：偏过去正好顶着墙根、桌角就收回来
var _long := 3.4                  ## 这会儿打算退多远：平时就是 _d，抬高了看短一点
var _spin := 0.0                  ## 这会儿为了让开转得多快
var _dodge := false               ## 正在让
var _goal := INF                  ## 认准了往哪个方向让
var _aim := INF                   ## 做事的时候要转到哪个方向；INF 是不用转


func _init() -> void:
	fov = FOV
	near = 0.08
	far = 320.0
	_ball.radius = 0.20


func drag(px: Vector2) -> void:
	yaw = wrapf(yaw - px.x * 0.0042, -PI, PI)
	pitch = clampf(pitch + px.y * 0.0030, PITCH[0], PITCH[1])
	_free = 0.0
	_aim = INF


func snap(w: Node3D) -> void:
	yaw = w.face
	pitch = 0.06
	_h = w.cam()[0]
	_d = w.cam()[1]
	_long = _d
	_free = 9.0
	_aim = INF


## 刚落脚：正后方要是贴着墙，就从宽敞的那一侧看。aside 是从口子里出来：身后就是门框，先从斜里看，人和站名都在画面里
func settle(w: Node3D, aside := false) -> void:
	var space := get_world_3d().direct_space_state
	var hub := w.position + Vector3.UP * _h
	var best := -1.0
	for a: float in [1.0, -1.0, 1.35, -1.35, 0.7, -0.7] if aside else [0.0, 0.5, -0.5, 0.9, -0.9, 1.4, -1.4, PI]:
		var go := _back(w.face + a, pitch) * _d
		var room := _sweep(space, hub, go)
		# 灶台、柜台、桌子不挡镜头，可退到它后头，头一眼满屏都是锅沿：有它们隔着的那边少算一半
		var worth := lerpf(room, minf(room, _sweep(space, hub, go, 1 | 4 | 16)), 0.5)
		if worth > best + 0.08:
			best = worth
			pull = room
			yaw = wrapf(w.face + a, -PI, PI)
	_lift = 0.0


## 挡在镜头和人当中的让开：TA 站过来了、人站到树后头了，就绕着人转到看得见的那一边。ta 是 TA 在哪，没有就 INF
## 树干只在站住以后才让：走着的时候一晃就过去了，每棵都让就晃
func _clear_view(w: Node3D, body: Vector3, ta: Vector3, space: PhysicsDirectSpaceState3D, delta: float) -> void:
	var things: Array = []          # [在我哪边（平面上）, 半径]
	var reach := _long + 0.3
	if ta.is_finite() and absf(ta.y - body.y) < 1.2:
		things.append([Vector2(ta.x - body.x, ta.z - body.z), 0.34])
	if w.pace < 0.4:
		for q: Array in posts:
			var to := Vector2(q[0].x - body.x, q[0].z - body.z)
			if to.length() < reach:
				things.append([to, q[1]])
	var turn := 0.0
	var now := _long * pull
	var over := _bar(things, yaw, now, 0.75)
	# 让开了一点就停，会停在半道上：转起来以后要让干净才算完。让树干顶着的时候，还得转到退得出去
	_dodge = _free > HOLD and auto > 0.0 and _aim == INF and (over > (-0.05 if _dodge else LET) or now < 1.2 and over > -0.35)
	if _dodge:
		var hub := body + Vector3.UP * _h
		var ok := minf(1.6, now * 0.7) if now > 1.2 else now + 0.5
		# 认准了一个方向就转到底，那边也挡上了才另找，不来回摆
		if _goal == INF or not _clear(things, hub, _goal, ok * 0.8, space):
			_goal = INF
			for k in range(1, 30):
				var at := yaw + ceilf(k * 0.5) * 0.1 * (1.0 if k % 2 else -1.0)
				if _clear(things, hub, at, ok, space):
					_goal = at
					break
		if _goal != INF:
			turn = clampf(angle_difference(yaw, _goal) * 3.5, -SPIN, SPIN) * (0.6 if w.pace > 0.4 else 1.0)
	else:
		_goal = INF
	_spin = lerpf(_spin, turn, 1.0 - exp(-delta * 7.0))
	if absf(_spin) > 0.002:
		yaw = wrapf(yaw + _spin * delta, -PI, PI)


## 转到那个方向看得见人、也退得开
func _clear(things: Array, hub: Vector3, at: float, ok: float, space: PhysicsDirectSpaceState3D) -> bool:
	if _bar(things, at, _long) > -0.08:
		return false
	var room := _sweep(space, hub, _back(at, pitch) * _d) * _d
	return room > ok and _bar(things, at, room) <= -0.08


## 从这个方向、退 far_ 这么远看过去，最挡的那一样盖住人多少（米，人有半米宽），让开了就是负的。镜头偏在肩膀那边，看人的线是斜的。
## 有的树干撞得着，镜头是被它顶到人跟前来的：镜头后头 more 米以内的也算，按镜头本来要退的那么远量
func _bar(things: Array, at: float, far_: float, more := 0.0) -> float:
	var back := Vector2(-sin(at), -cos(at))
	var right := Vector2(-cos(at), sin(at))
	var worst := -1.0
	for q: Array in things:
		var s := (q[0] as Vector2).dot(back)
		if s > 0.35 and s < far_ + more:
			var t := s / (far_ if s < far_ else maxf(_long, s))
			var line := SHOULDER * _side * t
			worst = maxf(worst, (float(q[1]) - absf((q[0] as Vector2).dot(right) - line)) / maxf(1.0 - t, 0.15) + 0.26)
	return worst


func track(w: Node3D, delta: float, held := false, ta := Vector3.INF) -> void:
	if not fixed.is_empty():
		look_at_from_position(fixed.eye, fixed.at, Vector3.UP)
		close = false
		return
	_free = 0.0 if held else _free + delta
	_h = lerpf(_h, float(w.cam()[0]), 1.0 - exp(-delta * 3.0))
	_d = lerpf(_d, float(w.cam()[1]) * clampf(away, 0.6, 1.8), 1.0 - exp(-delta * 3.0))
	var body: Vector3 = w.fig.position if w.fig != null else w.position
	var hub := body + Vector3.UP * _h
	var before := yaw
	if auto > 0.0 and _free > HOLD and w.pace > 0.4:
		# 跟着走的方向转。迎着镜头走来的时候不转（sin 到 180 度是 0），不然一回头就天旋地转
		var gap := angle_difference(yaw, w.face)
		var hurry := 1.0 + 1.8 * (1.0 - pull)        # 贴着墙的时候转快一点，早点看见前头
		yaw += clampf(sin(gap) * TURN, -TURN, TURN) * auto * hurry * clampf(w.pace / 3.0, 0.0, 1.0) * smoothstep(HOLD, HOLD + 0.8, _free) * delta
		pitch = lerpf(pitch, 0.06, (1.0 - exp(-delta * 0.5)) * auto)
	var space := get_world_3d().direct_space_state
	# 五根探线：正后方不够长，就往宽敞的那边绕一点
	var room := []
	for a: float in FEEL:
		var to := hub + _back(yaw + a, pitch) * _d
		var q := PhysicsRayQueryParameters3D.create(hub, to, 1)
		var hit := space.intersect_ray(q)
		room.append(1.0 if hit.is_empty() else hub.distance_to(hit.position) / _d)
	if _free > HOLD and w.pace > 0.4 and room[0] < 0.92:
		var left := float(room[1]) + float(room[3])
		var right := float(room[2]) + float(room[4])
		if absf(left - right) > 0.12:
			yaw += (1.0 if left > right else -1.0) * 1.2 * (1.0 - float(room[0])) * delta
	_clear_view(w, body, ta, space, delta)
	yaw = wrapf(yaw, -PI, PI)
	turned = absf(angle_difference(before, yaw)) / maxf(delta, 0.001)
	# 肩膀那一点偏移也得先看看有没有墙
	var right_way := Vector3(-cos(yaw), 0.0, sin(yaw))
	var mid := hub
	var lean := right_way * SHOULDER * maxf(_sweep(space, hub, right_way * SHOULDER * 1.6) * 1.6 - 0.6, 0.0)      # 离墙留一截，球挨着墙起步哪儿也扫不出去
	# 偏过去就让摊子、桌角顶住，正后方却是空的：不偏
	var plain := _sweep(space, mid, _back(yaw, pitch) * _d)
	var leant := _sweep(space, mid + lean, _back(yaw, pitch) * _d)
	_side = move_toward(_side, 0.0 if leant < plain - (0.25 if _side > 0.5 else 0.08) else 1.0, delta * 3.0)
	hub += lean * smoothstep(0.0, 1.0, _side)
	# 身后太挤：试试从高处看下来，胡同的墙两米八，抬高了正好越过墙头
	var free := _sweep(space, hub, _back(yaw, pitch) * _d)
	# 站住做事：贴着墙、贴着东西站，镜头挤得看不见人，就慢慢转到宽敞的那一边
	if w.pace > 0.4:
		_aim = INF
	elif _aim == INF and (boxed or not (w.working as Dictionary).is_empty()) and _free > HOLD and free * _d < CRAMPED:
		var best := free * _d + 0.6
		for i in range(1, 16):
			var a := wrapf(i * TAU / 16.0, -PI, PI)
			var far_ := _sweep(space, mid, _back(yaw + a, pitch) * _d) * _d - absf(a) * 0.2
			if far_ > best:
				best = far_
				_aim = wrapf(yaw + a, -PI, PI)
	if _aim != INF:
		var step := clampf(angle_difference(yaw, _aim) * 3.0, -TURN, TURN) * delta
		yaw = wrapf(yaw + step, -PI, PI)
		turned = absf(step) / maxf(delta, 0.001)
	# 正转着、或者站住了身后够宽，就不抬：房顶没有碰撞，站在檐底下抬上去会抬进房顶里
	var low: bool = _aim != INF or (w.pace <= 0.4 and free * _d >= CRAMPED)
	# 每一档算个分：退得开多远，减去要低多少头。低头太多只剩地皮，宁可贴近一点平着看，街还在画面里
	var up := false
	if not low and (free < 0.8 or _lift > 0.0):
		var most := _worth(free, pitch) + (0.05 if _lift > 0.0 else 0.25)
		var tip := _tip
		for t: float in STEPS:
			var far_ := _worth(_sweep(space, hub, _back(yaw, t) * _d), t)
			if t > pitch and far_ > most:
				most = far_
				tip = t
				up = true
		_tip = lerpf(_tip, tip, 1.0 - exp(-delta * 4.0)) if _lift > 0.0 else tip
	_lift = move_toward(_lift, 1.0 if up else 0.0, delta * 2.4)
	var tilt := lerpf(pitch, maxf(pitch, _tip), smoothstep(0.0, 1.0, _lift))
	# 抬起来以后别退到屋顶上头去，不然底下半个画面都是瓦：退到墙跟前就够了，人还装得下
	_long = lerpf(_long, lerpf(_d, clampf(free * _d * 1.45, minf(3.0, _d), _d), _lift), 1.0 - exp(-delta * 5.0))
	var go := _back(yaw, tilt) * minf(_long, _d)
	if _lift > 0.0:
		free = _sweep(space, hub, go)
	pull = minf(free, lerpf(pull, free, 1.0 - exp(-delta * (30.0 if free < pull else 2.6))))
	var eye := hub + go * pull
	var under := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + Vector3.DOWN * CLEAR, 1))
	var short := 0.0 if under.is_empty() else CLEAR - (eye.y - float(under.position.y))
	if short > 0.0:
		short *= _sweep(space, eye, Vector3.UP * short)
	_rise = lerpf(_rise, short, 1.0 - exp(-delta * 8.0))
	eye.y = maxf(eye.y, body.y + 0.30) + _rise
	position = eye
	look_at(hub - go.normalized() * 2.2, Vector3.UP)
	close = pull * minf(_long, _d) < 0.85


func _worth(room: float, t: float) -> float:
	return minf(room * _d, 2.6) - t * 1.6


static func _back(y: float, p: float) -> Vector3:
	return Vector3(-sin(y) * cos(p), sin(p), -cos(y) * cos(p))


func _sweep(space: PhysicsDirectSpaceState3D, from: Vector3, go: Vector3, mask := 1 | 16) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _ball
	q.transform = Transform3D(Basis.IDENTITY, from)
	q.motion = go
	q.collision_mask = mask            # 平常只认墙、坡顶（city.gd 的 HIT、EAVES）
	return space.cast_motion(q)[0]


## 人和镜头当中的细杆子（树干、灯杆）先不画，影子还留着
func clear_poles(poles: Array, head: Vector3) -> void:
	var way := head - position
	var run := maxf(way.length(), 0.01)
	for q: Array in poles:
		var foot: Vector3 = q[1]
		var t := clampf(((foot - position) * Vector3(1, 0, 1)).dot(way * Vector3(1, 0, 1)) / maxf(Vector2(way.x, way.z).length_squared(), 0.01), 0.0, 1.0)
		var at := position + way * t
		var off := Vector2(at.x - foot.x, at.z - foot.z).length()
		var hide := off < 0.45 and t < 1.0 - 0.3 / run and at.y < foot.y + float(q[2])
		(q[0] as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if hide else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
