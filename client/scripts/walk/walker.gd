extends CharacterBody3D
## 一个在城里走的人：身子是一根撞得着墙的胶囊，看得见的小人（free_figure.gd）沿着身子走过的脚印跟在后头，
## 起步慢半拍、停步多滑半步，那点分量是横版里就调好的（motion3d.gd 的 follow），这儿原样拿来用。
## 三种走法：自己走（go）、翻墙钻洞（start_climb）、被别处定住位置（put：牵着的那个、从网上来的那个）。
## 还有一种是站定了干活（work / rest）：弹琴、下棋、切菜，动作名和横版的一样（figure3d.gd 的 loop）。

signal rested                     ## 手上的活停了：推了摇杆、点了别处、被叫走

const Map := preload("res://scripts/walk/map.gd")
const Figure := preload("res://scripts/walk/free_figure.gd")
const FIG_SCALE := 1.3       ## 和 stage3d.gd 的 FIG_SCALE 一样：人放大三成
## 各岁数走多快、跑多快（世界里的米每秒）；wide 牵着时两人隔多开；cam 镜头 [离地, 跟多远]（Pt.2 试拍出来的起步数，老了那份是照身高推的）
const AGES := {
	"childhood": {"walk": 1.75, "run": 3.6, "slow": 2.6, "wide": 0.62, "cam": [1.0, 3.4], "season": "summer", "hand": "pull"},
	"teen": {"walk": 2.2, "run": 4.8, "slow": 3.4, "wide": 0.76, "cam": [1.55, 4.1], "season": "summer", "hand": "hold"},
	"young": {"walk": 2.3, "run": 4.8, "slow": 3.6, "wide": 0.80, "cam": [1.75, 4.4], "season": "summer", "hand": "hold"},
	"middle": {"walk": 2.1, "run": 4.3, "slow": 3.3, "wide": 0.80, "cam": [1.75, 4.4], "season": "summer", "hand": "hold"},
	"old": {"walk": 1.35, "run": 2.1, "slow": 1.7, "wide": 0.70, "cam": [1.6, 3.9], "season": "summer", "hand": "arm"},
}
const TAKES := {"low": 1.15, "hole": 1.7, "high": 1.9, "ladder": 2.6, "stairs": 1.6}   ## 翻一回几秒

static var slow := false           ## 跑起来慢一档（六岁 3.6 降到 2.6）

var role := "qing"
var stage := "childhood"
var fig: Node3D = null            ## 不要小人的时候（机器人走一千趟）是 null
var bare := false
var wear := ""                    ## 穿哪一身（figure3d.gd 的 season：winter、rich_summer……）；空着就照岁数
var face := 0.0                   ## 朝哪
var pace := 0.0                   ## 这会儿走多快
var climbing := {}                ## {c 哪一处, fwd 从 a 到 b, t}
var call_t := -1.0                ## 喊出去几秒了
var fell := 0                     ## 掉出去被捡回来几回（该是 0）
var step := Callable()            ## 落一脚叫一声：step.call(在哪, 跑没跑)
var _trail: Array = []            ## 脚印：[走了多远, 在哪, 朝哪]
var _dist := 0.0
var _phase := 0.0
var _pinned := 0.0        ## 推着摇杆却走不动有多久了
var _dodge := 1.0         ## 上回往哪边让的
var _v := 0.0
var _way := 0.0                   ## 这会儿往哪走着：脸转得过来，脚底下的劲一下收不住
var working := {}                 ## 手上正做着：{loop, at, face}


func setup(p_role: String, p_stage: String, at: Vector3, sun_skin := []) -> void:
	role = p_role
	collision_layer = 2
	collision_mask = 1 | 4            # 墙、矮东西（city.gd 的 HIT、LOW）
	floor_snap_length = 0.35
	var c := CollisionShape3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.32
	s.height = 1.4
	c.shape = s
	c.position.y = 0.69      # 站稳了鞋底高出地面一公分：路面、斑马线铺在地上一公分上下，低了鞋底就埋进去
	add_child(c)
	position = at
	grow(p_stage, sun_skin)


## 换岁数：原地重搭
func grow(p_stage: String, sun_skin := []) -> void:
	stage = p_stage
	if bare:
		return
	if fig == null:
		fig = Figure.new()
		add_child(fig)
		fig.top_level = true
		fig.scale = Vector3.ONE * FIG_SCALE
	fig.build(role, stage, {"season": wear if wear != "" else AGES[stage].season})
	fig.air = {"season": "summer", "weather": "", "night": false, "inside": false, "energy": 70.0, "hunger": 70.0}
	fig.mood = 0.25
	if not sun_skin.is_empty():
		fig.sunlit(sun_skin)
	_settle()


func _settle() -> void:
	_trail = [[_dist, position, face]]
	_way = face
	if fig != null:
		fig.eyes.aim = NAN
		fig.follow(Vector3(_dist, 0, 0), 0.0, false, true)
		fig.position = position
		fig.face = face


## 站到 at、朝 yaw，一直做 loop 这个动作。place 是手边的家具（{seat, table…}，米，和 town_folk.gd 一样写），没有就空着
func work(loop: String, at: Vector3, yaw: float, place := {}) -> void:
	position = at
	face = yaw
	velocity = Vector3.ZERO
	climbing = {}
	_v = 0.0
	pace = 0.0
	_settle()
	working = {"loop": loop, "at": at, "face": yaw}
	if fig != null:
		fig.emote = ""
		fig.place = place.duplicate()
		fig.loop_t = 0.0
		fig.loop = loop


func rest() -> void:
	if working.is_empty():
		return
	working = {}
	if fig != null:
		fig.loop = ""
		fig.place = {}
	_settle()
	rested.emit()


func jump(at: Vector3) -> void:
	if not at.is_finite():      # 找不着落脚处的会给个无穷远：站上去就再也回不来，原地不动
		return
	rest()
	position = at
	velocity = Vector3.ZERO
	climbing = {}
	_settle()


func cam() -> Array:
	return AGES[stage].cam


func head() -> Vector3:
	return (fig.position if fig != null else position) + Vector3.UP * (float(fig.height) * FIG_SCALE * 0.9 if fig != null else 1.3)


## 自己走：want 是世界里的方向（x, z），长短 0 到 1；半程以内是走，推到头是跑
func go(want: Vector2, delta: float) -> void:
	if delta <= 0.0:      # 零秒的一帧：底下要拿它当除数，算出来人就没了位置，再也回不来
		return
	if not climbing.is_empty():
		_climb(delta)
		return
	var a: Dictionary = AGES[stage]
	var k := minf(want.length(), 1.0)
	if not working.is_empty():
		if k <= 0.15:
			_busy(delta)
			return
		rest()
	var top := 0.0
	if k > 0.12:
		top = lerpf(0.7, float(a.walk), smoothstep(0.12, 0.62, k)) if k < 0.72 else float(a.slow if slow else a.run)
	var dir := want.normalized() if k > 0.12 else Vector2(sin(face), cos(face))
	# 往身后推：先刹住再走；拐得急就慢下来。不然推一下反方向，人一帧就倒着飞
	if k > 0.12:
		var to := atan2(dir.x, dir.y)
		if _v > 1.2 and absf(angle_difference(_way, to)) > 1.9:
			top = 0.0
			dir = Vector2(sin(_way), cos(_way))
		else:
			_way = to
			top *= 1.0 - 0.55 * smoothstep(0.8, 2.2, absf(angle_difference(face, to)))
		if fig != null:
			fig.eyes.aim = to           # 头先往要去的那边转
	elif fig != null:
		fig.eyes.aim = NAN
	_v = move_toward(_v, top, delta * (16.0 if top > _v else 22.0))
	var fall := velocity.y - 18.0 * delta if not is_on_floor() else -1.0
	velocity = Vector3(dir.x * _v, fall, dir.y * _v)
	if _pinned > 0.12:      # 正顶着一根杆子、一个桌角：往旁边让半步就过得去，不用人自己挪
		var by := _way_round(Vector3(dir.x, 0.0, dir.y))
		velocity.x = lerpf(velocity.x, by.x * _v, 0.9)
		velocity.z = lerpf(velocity.z, by.z * _v, 0.9)
	var was := position
	# move_and_slide 只认引擎这一帧的时长；卡了一下、快进着跑的时候和我们算的不一样，按比例折回来
	var k_t := delta / maxf(get_physics_process_delta_time() if Engine.is_in_physics_frame() else get_process_delta_time(), 0.00001)
	velocity *= k_t
	move_and_slide()
	velocity /= k_t
	if position.y < -3.0:      # 不该有的事：漏出去了就放回最近的路上，记一笔
		fell += 1
		position = Vector3(was.x, 0.5, was.z)
		velocity = Vector3.ZERO
	var gone := Vector2(position.x - was.x, position.z - was.z)
	pace = gone.length() / maxf(delta, 0.001)
	_pinned = _pinned + delta if top > 0.0 and gone.dot(dir) < _v * delta * 0.3 else maxf(_pinned - delta * 0.6, 0.0)
	if k > 0.12:
		face = rotate_toward(face, atan2(want.x, want.y), delta * (13.0 if pace < 2.5 else 10.0))
	_walked(gone.length(), top > 0.0 and pace > 0.25, delta)


## 顶住了往哪边让：挪开半步、前头就空了的那一边。两边都不空（是堵墙）就不挪，人停在墙跟前
func _way_round(ahead: Vector3) -> Vector3:
	var side := Vector3(-ahead.z, 0.0, ahead.x)
	var up := Transform3D(global_transform.basis, global_position + Vector3.UP * 0.06)
	if not test_move(up, ahead * 0.25):      # 前头已经空了
		_pinned = 0.0
		return ahead
	for off: float in [0.35, 0.7]:
		for s: float in [_dodge, -_dodge]:
			if not test_move(up, side * s * off) and not test_move(up.translated(side * s * off), ahead * 0.6):
				_dodge = s
				return side * s
	return ahead


## 别处说了算：站到 at、朝 yaw
func put(at: Vector3, yaw: float, moving: bool, delta: float) -> void:
	if not climbing.is_empty():
		_climb(delta)
		return
	var gone := Vector2(at.x - position.x, at.z - position.z).length()
	if not working.is_empty():
		if gone < 0.6 and not moving:
			_busy(delta)
			return
		rest()
	var far := gone > 3.0
	position = at
	face = yaw
	velocity = Vector3.ZERO
	pace = 0.0 if far else gone / maxf(delta, 0.001)
	if far:
		_settle()
	else:
		_walked(gone, moving or pace > 0.35, delta)


## 手上做着：站着不挪，动作自己走
func _busy(delta: float) -> void:
	pace = 0.0
	velocity = Vector3.ZERO
	if fig != null:
		fig.follow(Vector3(_dist, 0, 0), delta, false, true)
		fig.position = position
		fig.face = face


## 小人照脚印跟上
func _walked(gone: float, moving: bool, delta: float) -> void:
	_dist += gone
	if not _trail.is_empty() and float(_trail[-1][0]) == _dist:      # 站着：脚印不加，只改朝哪，小人才转得过来
		_trail[-1] = [_dist, position, face]
	else:
		_trail.append([_dist, position, face])
	if call_t >= 0.0:
		call_t += delta
		if call_t > 1.7:
			call_t = -1.0
	if fig == null:
		while _trail.size() > 2:
			_trail.pop_front()
		return
	var s: Vector3 = fig.follow(Vector3(_dist, 0, 0), delta, moving)
	while _trail.size() > 2 and float(_trail[1][0]) < s.x:
		_trail.pop_front()
	var a: Array = _trail[0]
	var b: Array = _trail[1] if _trail.size() > 1 else a
	var run := float(b[0]) - float(a[0])
	var u := clampf((s.x - float(a[0])) / run, 0.0, 1.0) if run > 0.0001 else 1.0
	fig.position = (a[1] as Vector3).lerp(b[1], u)
	fig.face = lerp_angle(float(a[2]), float(b[2]), u)
	fig.climb = {}
	var em := "wave" if call_t >= 0.0 and not fig.walking else ""
	if fig.emote != em:
		fig.emote_t = 0.0
		fig.emote = em
	if step.is_valid() and fig.walking and floori(fig.phase * 2.0) != floori(_phase * 2.0):
		step.call(fig.position, fig.speed > 2.0)
	_phase = fig.phase


# ---------- 翻墙、钻洞、爬梯子 ----------

func start_climb(c: Dictionary, fwd: bool) -> void:
	rest()
	climbing = {"c": c, "fwd": fwd, "t": 0.0, "from": position}
	velocity = Vector3.ZERO
	_v = 0.0


static func spot(v: Vector3) -> Vector3:
	return Vector3(v.x, v.y, -v.z)      # CLIMBS 里写的是（x, 高, 图上的 y）


func _climb(delta: float) -> void:
	var c: Dictionary = climbing.c
	var a := spot(c.a if climbing.fwd else c.b)
	var b := spot(c.b if climbing.fwd else c.a)
	climbing.t = float(climbing.t) + delta
	var u := minf(float(climbing.t) / float(TAKES[c.kind]), 1.0)
	var over := Vector3(b.x - a.x, 0, b.z - a.z)
	face = rotate_toward(face, atan2(over.x, over.z), delta * 14.0)
	var down := b.y < a.y - 0.5
	var at := a
	match str(c.kind):
		"hole":
			at = a.lerp(b, smoothstep(0.15, 0.85, u))
		"low":
			at = a.lerp(b, smoothstep(0.30, 0.90, u)) + Vector3.UP * float(c.h) * 0.72 * sin(PI * clampf((u - 0.15) / 0.75, 0.0, 1.0))
		"stairs":      # 楼梯没搭：天黑一下，人就在另一头了（walk.gd 管黑那一下）
			at = a if u < 0.5 else b
		_:      # 高墙、梯子：先贴着往上，到顶了再往里；下来倒着走
			var w := 1.0 - u if down else u
			var lo := b if down else a
			var hi := a if down else b
			at = Vector3(lerpf(lo.x, hi.x, 0.18 * smoothstep(0.0, 0.15, w) + 0.82 * smoothstep(0.72, 0.96, w)), lerpf(lo.y, hi.y, smoothstep(0.10, 0.82, w)), lerpf(lo.z, hi.z, smoothstep(0.72, 0.96, w)))
			if down:
				face = rotate_toward(face, atan2(-over.x, -over.z), delta * 28.0)     # 下梯子脸朝墙
	position = (climbing.from as Vector3).lerp(at, smoothstep(0.0, 0.12, u))
	pace = 0.0
	if fig != null:
		fig.follow(Vector3(_dist, 0, 0), delta, false, true)
		fig.position = position
		fig.face = face
		var mid := a.lerp(b, 0.5)
		var top := Vector3(mid.x, float(c.h) + 0.03, position.z)
		fig.climb = {} if c.kind == "stairs" else {"kind": c.kind, "u": 1.0 - u if down else u, "top": top}
	if u >= 1.0:
		position = b
		climbing = {}
		_v = 0.0
		if fig != null:
			fig.climb = {}
		_settle()


## 挨着哪一处翻的地方：[哪一处, 从 a 到 b 吗]，没有就是空的
static func reach(p: Vector3) -> Array:
	for c: Dictionary in Map.CLIMBS:
		for fwd: bool in [true, false]:
			var at := spot(c.a if fwd else c.b)
			if absf(at.y - p.y) < 1.0 and Vector2(at.x - p.x, at.z - p.z).length() < 1.5:
				return [c, fwd]
	return []
