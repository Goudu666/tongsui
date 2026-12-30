extends RefCounted
## 游泳：真的下到水里去。蛙泳、自由泳、仰泳的划水从动作捕捉里抽出来（tools/art/life/ 的 strokes.json），狗刨、踩水、水里走、憋气是自己写的；
## 全都写成同一种「一格」（次序见 bake.py 的 STEP_PARTS：身子竖着的坐标，手从肩膀算、脚从髋关节算），互相能叠着过渡，摆到身上只有 _put 一处。
## 人先竖着摆好，再整个放平（p.lay：1 趴着、0 竖着、-1 仰着），胯沉到水面下 p.sink 米（motion3d.gd 的 _afloat）。
## 从岸上到水里、来回游的路线、两个人并排，stage3d.gd 的 _swim 管人在哪，这儿管姿势和水花；水面上的纹和溅起来的水珠在 wake3d.gd。
## 没有水的地方（少年宫、冬天、下雨）在岸上练划水。

const PATH := "res://art3d/humans/strokes.json"
const N := 46            ## 一格几个数
const ARMS := 12         ## 左边那一套从第几格起，右边接着
const SIDE := 17
## 哪张图上有能下的水：y 水面多高；edge 从哪儿下（人先跑到这儿）；land 落在哪；lane 游的那条道离走路的线多远；half 半条道多长；hop 蹦起来多高；low、lift、dist 自己下水时镜头压低多少、抬多高、退多远
const SITES := {
	"seaside": {"y": -0.38, "edge": -2.7, "land": -4.3, "lane": -10.2, "half": 2.4, "hop": 0.35, "low": 0.55, "lift": 1.1, "dist": 0.6},
	"river": {"y": -2.3, "edge": -0.62, "land": -4.6, "lane": -9.6, "half": 2.6, "hop": 1.25, "low": 0.55, "lift": 1.3, "dist": 0.8},
}
## 爱好的哪种做法游哪一样；没写的照本事：不会的狗刨，会一点的蛙泳，熟了的蛙泳、自由泳换着游
const WAYS := {
	"sp_sw_dip": "dip", "sp_sw_wade": "wade", "sp_sw_float": "back", "sp_sw_frog": "frog", "sp_sw_stone": "frog", "sp_sw_pair": "frog",
	"sp_sw_cross": "mix", "sp_sw_free": "crawl", "sp_sw_race": "crawl", "sp_sw_city": "crawl", "sp_sw_winter": "frog", "sp_sw_teach": "teach",
}
const FACE := ["frog", "crawl"]            ## 脸要埋进水里的：游之前把泳镜拉下来
const STILL := ["dip", "teach"]            ## 待在一处的
const PACE := {"childhood": 0.70, "teen": 1.05, "young": 1.12, "middle": 0.98, "old": 0.68}     ## 一般手艺一秒游几米（人是放大了一点三倍的）
const QUICK := {"crawl": 1.15, "frog": 1.0, "back": 0.80, "paddle": 0.62, "wade": 0.50}
const BEND := 0.62                         ## 掉头那个弯的半径（米）
## 歇着的时候：[几秒]
const TRICKS := {"wipe": 4.2, "look": 4.4, "dip": 5.4, "splash": 5.2, "gulp": 3.6}

static var _takes := {}
static var _rate := 30.0

var f: Node3D
var _row := PackedFloat32Array()
var _dice := RandomNumberGenerator.new()
var spot := {}            ## 有水的时候 stage3d 每帧给：{st: "leap" / "in", u, pal: 一块儿下水的那个人的 Swim（跟着他走）, side: 1 挨着镜头、-1 靠里}
var wet := 0.0            ## 下水几秒了
var go := 0.0             ## 0 踩着水，1 游开了
var yaw := 0.0
var speed := 0.0          ## 这会儿多快（米每秒）
var along := 0.0          ## 游到哪了（一圈里的米数）
var laps := 0             ## 还剩几圈
var rest := 0.0           ## 歇着：还剩几秒；0 是在游
var trick := ""
var long := 1.0
var clock := 0.0          ## 划水的钟
var pushed := 0.0         ## 这一下使了多大劲（0 到 1）：往前一蹿一蹿的
var splashes: Array = []  ## 这一帧溅起来的水：[小人自己坐标里的一点（世界方向、米，y 不管）, 多大]，wake3d 收走
var _round := 0
var _down := false        ## 泳镜这会儿罩在眼睛上
var _was_foot := [0.0, 0.0]
var _was_hand := [Vector3.ZERO, Vector3.ZERO]


static func ready() -> void:
	if not _takes.is_empty():
		return
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	_rate = float(all.rate)
	for name: String in all.takes:
		var one: Dictionary = all.takes[name]
		var raw := Marshalls.base64_to_raw(one.data)
		var rows := PackedFloat32Array()
		rows.resize(raw.size())
		for i in raw.size():
			rows[i] = raw.decode_s8(i) / 127.0 * float(one.top[i % N])
		_takes[name] = {"n": raw.size() / N, "rows": rows}


func _init(figure: Node3D) -> void:
	f = figure
	ready()
	_row.resize(N)
	_dice.seed = hash("%s%s" % [f.role, f.stage])
	rest = 4.2
	long = 4.2
	trick = "wipe"


static func _beat(u: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, u) * (1.0 - smoothstep(c, d, u))


## 这会儿游的是哪一样
func stroke() -> String:
	var way := str(WAYS.get(str(f.way), ""))
	if way == "mix":
		return ["frog", "crawl", "frog", "back"][_round % 4]
	if way == "crawl" and f.skill < 0.12:
		return "paddle"
	if way != "":
		return way
	if f.skill < 0.25:
		return "paddle"
	return "frog" if f.skill < 0.6 or _round % 2 == 0 else "crawl"


## 走一帧：half 半条道多长（米）。回来的 off 是离这条道正当中多远
func step(delta: float, half: float) -> Vector3:
	wet += delta
	var pal: RefCounted = spot.get("pal")
	var kind := stroke()
	var pace: float = float(PACE.get(f.stage, 1.0)) * lerpf(0.72, 1.22, f.skill) * float(QUICK.get(kind, 1.0))
	var h := maxf(half - BEND, 0.4)
	var around := 4.0 * h + TAU * BEND
	if pal != null:
		# 两个人下水：路线、歇着的时候都照一个人的钟，并排游
		along = move_toward(along, pal.along, delta * 3.0) if absf(along - pal.along) < 3.0 else pal.along
		rest = pal.rest
		trick = pal.trick
		long = pal.long
		_round = pal._round
		speed = pal.speed
	elif kind in STILL:
		rest -= delta
		if rest <= 0.0:
			trick = "dip" if kind == "dip" and _round % 2 == 0 else ["look", "wipe"][_dice.randi() % 2]
			if kind == "teach":
				trick = "teach" if _round % 3 != 2 else "look"
			long = float(TRICKS.get(trick, 7.0))
			rest = long
			_round += 1
	elif rest > 0.0:
		rest = maxf(rest - delta, 0.0)
		if rest <= 0.0:
			laps = 1 + int(round(1.4 * f.skill))
			along = 0.0
	else:
		var left := laps * around - along
		# 蹬一下、划一下往前蹿一截，再慢下来
		var most := pace * lerpf(0.72, 1.45, pushed)
		speed = move_toward(speed, minf(most, sqrt(1.6 * maxf(left, 0.0004))), delta * 1.6)
		along += speed * delta
		if left < 0.02:
			speed = 0.0
			_round += 1
			trick = _deal()
			long = float(TRICKS[trick])
			rest = long
	var swims := rest <= 0.0 and not kind in STILL
	go = move_toward(go, 1.0 if swims and rest <= 0.0 else 0.0, delta * 1.25)
	clock += delta * _tempo(kind)
	var q := fposmod(along + h, around)            # 从正当中出发
	var off := Vector3(q - h, 0, 0)
	var turn := 0.0
	if q > 4.0 * h + PI * BEND:
		turn = PI + (q - 4.0 * h - PI * BEND) / BEND
		off = Vector3(-h + BEND * sin(turn), 0, -BEND + BEND * cos(turn))
	elif q > 2.0 * h + PI * BEND:
		turn = PI
		off = Vector3(h - (q - 2.0 * h - PI * BEND), 0, -2.0 * BEND)
	elif q > 2.0 * h:
		turn = (q - 2.0 * h) / BEND
		off = Vector3(h + BEND * sin(turn), 0, -BEND + BEND * cos(turn))
	var want := atan2(cos(turn), -sin(turn))
	if not swims:
		want = float(spot.get("face", 0.0)) if spot.get("two", false) else 0.35 * f.dir + 0.25 * sin(wet * 0.4)
	elif kind == "back":
		want += PI
	yaw = rotate_toward(yaw, want, delta * (4.0 if go < 0.9 else 6.0)) if wet > 0.05 else want
	return off


func _tempo(kind: String) -> float:
	var young := 1.12 if f.stage in ["childhood", "teen"] else (0.80 if f.stage == "old" else 1.0)
	return young * {"crawl": lerpf(0.86, 1.05, f.skill), "frog": lerpf(1.18, 0.92, f.skill), "back": lerpf(0.90, 1.05, f.skill)}.get(kind, 1.0)


func _deal() -> String:
	if spot.get("two", false):
		return ["splash", "look", "splash", "wipe"][_round % 4]
	if f.skill < 0.45 and _dice.randf() < 0.35:
		return "gulp"
	return ["wipe", "look", "dip"][_dice.randi() % 3]


# ======================================================================
# 姿势
# ======================================================================

func play(p: Dictionary, t: float, dir: int) -> void:
	if spot.is_empty():
		_drill(p, t, dir)
		return
	if spot.st == "leap":
		_leap(p, float(spot.u))
		return
	var H: float = f.height
	var kind := stroke()
	_row.fill(0.0)
	var g := smoothstep(0.0, 1.0, go)
	if kind == "wade":
		_wade(1.0, g)
	else:
		if g < 1.0:
			_tread(1.0 - g)
		if g > 0.0:
			_stroke("frog" if kind in STILL else kind, g)      # 游着游着改成憋气、教人：剩下那几下照蛙泳收住
	p.lay = (0.0 if kind == "wade" else (-1.0 if kind == "back" else 1.0)) * g
	var up := smoothstep(0.50, 1.40, wet)                      # 刚落水：从水底下冒上来
	var chin := (float(f.j.neck.position.y + f.j.chest.position.y + f.j.spine.position.y) if f.j.has("chest") else 0.30 * H)
	p.sink = lerpf(chin - 0.035 * H + 0.012 * H * sin(wet * 2.6), {"crawl": 0.006, "back": 0.055, "paddle": 0.065, "wade": 0.13}.get(kind, 0.028) * H, g) + (1.0 - up) * 0.42 * H
	# 上身抬起来换气：抬的是肩膀，不是把人掀出水面。肩膀还在原来那么高，胯跟着往下沉，腿就不会翘到水上来
	p.sink += maxf(0.0, -_row[3] - _row[6] * 0.5 - 0.06) * 0.15 * H * g
	p.yaw = yaw
	_put(p)
	p.squat = 0.0
	p.look = Vector2(0.0, 0.10)
	p.brow_up = 0.30
	p.smile = 0.45
	p.open = 0.14
	if g < 1.0 and rest > 0.0:
		_trick(p, long - rest, 1.0 - g, up)
	_goggles(p, kind, 1.0 - g)
	if g > 0.3:
		_breathe(p, kind)
	_spray(kind, g)


## 划水的一格，照本事改一改：生手屁股往下沉、头一直抬着不敢埋、不滚身子
func _stroke(kind: String, w: float) -> void:
	if kind == "paddle":
		_dog(w)
		return
	var raw := 1.0 - smoothstep(0.15, 0.85, f.skill)
	var take: Dictionary = _takes[kind]
	var n: int = take.n
	var rows: PackedFloat32Array = take.rows
	var q := fposmod(clock * _rate, float(n))
	var i := int(q)
	var u := q - i
	var k := i * N
	var m := ((i + 1) % n) * N
	for c in N:
		_row[c] += lerpf(rows[k + c], rows[m + c], u) * w
	_row[1] *= 0.45                      # 架子上录的，身子一前一后荡得比水里大
	if kind == "crawl":
		_row[4] *= lerpf(2.2, 1.15, raw)  # 滚身子：真人在水里左右各滚四十来度，架子上滚不开
		_row[9] -= 0.42 * raw * w
		_row[10] *= lerpf(1.0, 0.45, raw)
	elif kind == "back":
		_row[4] *= 2.0
	else:
		_row[9] += (0.75 * minf(_row[9], 0.0) - 0.40 * raw) * w      # 换气那一下脸抬到冲着前头，看得见
	_row[3] -= 0.20 * raw * w * (-0.6 if kind == "back" else 1.0)
	for s in 2:
		_row[ARMS + SIDE * s + 14] -= 0.10 * raw * w


## 狗刨：身子斜着，头昂在水面上，两只手在胸前头一下一下往下扒，腿乱蹬
func _dog(w: float) -> void:
	var b := clock * 7.4
	_add(3, Vector3(-0.42, 0.10 * sin(b), 0), w)
	_add(6, Vector3(-0.10, -0.12 * sin(b), 0), w)
	_add(9, Vector3(-0.78, 0.10 * sin(b * 0.5), 0.05 * sin(b)), w)
	for i in 2:
		var sg := 1.0 - 2.0 * i
		var a := b + PI * i
		_hand(i, Vector3(0.02 + 0.05 * sin(a), 0.36 + 0.24 * cos(a), 0.52 - 0.20 * sin(a)), Vector3(0.0, 0.85, 0.35 - 0.5 * sin(a)), Vector3(0.0, -0.25, 1.0), Vector3(0.8, -0.5, 0.2), sg, w)
		_foot(i, Vector3(0.03, -0.88 + 0.05 * sin(a * 1.0), 0.02 + 0.20 * sin(b * 1.35 + PI * i)), 0.85, 0.05, w)


## 踩水：身子竖着往前倾一点，两只手在身前平着画八字，腿在底下轮着搅
func _tread(w: float) -> void:
	var b := wet * 3.1
	_add(3, Vector3(0.10, 0.05 * sin(wet * 0.7), 0.03 * sin(b * 0.5)), w)
	_add(9, Vector3(-0.16, 0.0, 0.0), w)
	for i in 2:
		var sg := 1.0 - 2.0 * i
		var a := sin(b)
		_hand(i, Vector3(0.44 + 0.26 * a, -0.22 + 0.04 * cos(2.0 * b), 0.52 - 0.12 * a), Vector3(0.45 + 0.35 * a, 0.10, 0.85), Vector3(-0.35 * cos(b), -1.0, 0.0), Vector3(0.8, -0.7, -0.2), sg, w)
		_foot(i, Vector3(0.14 + 0.08 * sin(b * 1.2 + PI * i), -0.80, 0.16 + 0.12 * cos(b * 1.2 + PI * i)), 0.45, 0.15, w)


## 水里走：水齐着腰，一脚一脚蹚，两只手在水面上拨
func _wade(w: float, g: float) -> void:
	var b := clock * 3.3
	_add(3, Vector3(0.12 * g, 0.20 * sin(b) * g, 0.05 * cos(b) * g), w)
	_add(6, Vector3(0.04, -0.30 * sin(b) * g, 0), w)
	_add(9, Vector3(-0.06, 0.08 * sin(b) * g, 0), w)
	for i in 2:
		var sg := 1.0 - 2.0 * i
		var a := sin(b + PI * i) * g
		_hand(i, Vector3(0.40 + 0.10 * absf(a), -0.62, 0.34 - 0.30 * a), Vector3(0.30, -0.10, 0.95), Vector3(0.0, -0.9, -0.4), Vector3(0.9, -0.3, -0.5), sg, w)
		_foot(i, Vector3(0.03, -0.94 + 0.12 * maxf(0.0, cos(b + PI * i)) * g, 0.26 * a), 0.0, 0.12, w)


func _add(at: int, v: Vector3, w: float) -> void:
	_row[at] += v.x * w
	_row[at + 1] += v.y * w
	_row[at + 2] += v.z * w


## 手：左手的写法，右手照镜子
func _hand(i: int, at: Vector3, fingers: Vector3, palm: Vector3, elbow: Vector3, sg: float, w: float) -> void:
	var o := ARMS + SIDE * i
	var flip := Vector3(sg, 1.0, 1.0)
	_add(o, at * flip, w)
	_add(o + 3, fingers.normalized() * flip, w)
	_add(o + 6, palm.normalized() * flip, w)
	_add(o + 9, elbow.normalized() * flip, w)


func _foot(i: int, at: Vector3, pitch: float, out: float, w: float) -> void:
	var o := ARMS + SIDE * i
	var sg := 1.0 - 2.0 * i
	_add(o + 12, at * Vector3(sg, 1.0, 1.0), w)
	_row[o + 15] += pitch * w
	_row[o + 16] += out * sg * w


func _v(at: int) -> Vector3:
	return Vector3(_row[at], _row[at + 1], _row[at + 2])


## 把这一格摆到身上。没有地：腿从髋关节往外够，胯就在原处
func _put(p: Dictionary, legs := true) -> void:
	var s: Dictionary = f._spec
	var leg: float = s.thigh + s.shin
	var arm: float = s.upper + s.fore
	if legs:
		p.hips = _v(3)
		p.x = _row[0] * leg
		p.y = _row[1] * leg
		p.z = _row[2] * leg
	var chest := _v(6)
	f._add(p, "spine", chest * 0.45)
	f._add(p, "chest", chest * 0.55)
	var head := _v(9)
	f._add(p, "neck", head * 0.50)
	f._add(p, "head", head * 0.50)
	var body: Transform3D = f._rel(f.j.get("chest", f.j.spine))
	for i in 2:
		var sg := 1.0 - 2.0 * i
		var n := "l" if i == 0 else "r"
		var o := ARMS + SIDE * i
		if legs:
			_leg(p, n, sg, _v(o + 12) * leg, _row[o + 15], _row[o + 16])
		var shoulder: Vector3 = f._rel(f.j["sh_" + n]).origin
		f._hand(p, sg, shoulder + body.basis * (_v(o) * arm), body.basis * _v(o + 3), body.basis * _v(o + 6), body.basis * (_v(o + 9) + Vector3(sg * 0.12, 0, 0)), "wrist", "flat")


## 腿：to 是髋关节到脚踝（胯的坐标）。motion3d 的 _leg_ik 是给站着的人写的，腿蜷得深、脚又在外侧时膝盖会翻到身子外头去，
## 蹬蛙腿正好就是那样；这儿先说膝盖朝哪撇（往前，略往外），两节腿就在那个面里折
func _leg(p: Dictionary, n: String, sg: float, to: Vector3, pitch: float, out: float) -> void:
	var T: float = f._spec.thigh
	var S: float = f._spec.shin
	var d := to.length()
	d *= 1.0 + 0.055 * smoothstep(0.78, 0.94, d / (T + S))      # 录的人绷直了腿也还差一截，漂着的时候伸直
	d = clampf(d, (T + S) * 0.46, (T + S) * 0.998)
	var k := PI - acos(clampf((T * T + S * S - d * d) / (2.0 * T * S), -1.0, 1.0))
	var bent := 1.0 - smoothstep(0.55, 0.95, d / (T + S))
	var u := Vector3(0.0, -T - S * cos(k), -S * sin(k)).normalized()
	var U := to.normalized()
	var pole := Vector3(sg * (0.06 + 0.75 * bent), 0.0, 1.0)
	var W := -(pole - U * U.dot(pole)).normalized()
	var th := Basis(U.cross(W), U, W) * Basis(Vector3.RIGHT, u, Vector3.RIGHT.cross(u)).transposed()
	p["th_" + n] = th.get_euler()
	p["kn_" + n] = Vector3(k, 0, 0)
	var shin := th * Basis(Vector3.RIGHT, k)
	var foot := Basis(Vector3.UP, out) * Basis(Vector3.RIGHT, pitch)
	var an := (shin.inverse() * foot).get_euler()
	p["an_" + n] = Vector3(clampf(an.x, -0.5, 1.0), clampf(an.y, -0.5, 0.5), clampf(an.z, -0.4, 0.4))
	p["ft_" + n] = Vector3(clampf(pitch, -0.2, 0.5) * 0.4, 0, 0)


## 换气：头转出水面、抬起来的时候张大嘴吸一口，埋下去鼓着腮帮子
func _breathe(p: Dictionary, kind: String) -> void:
	var out := 1.0
	match kind:
		"crawl":
			out = smoothstep(0.45, 0.95, absf(_row[10])) if f.skill > 0.3 else 0.6
		"frog":
			out = 1.0 - smoothstep(-0.45, 0.05, _row[9])
	p.open = lerpf(0.02, 0.55, out)
	p.puff = 0.5 * (1.0 - out)
	p.smile = 0.12
	p.squint = 0.35 * (1.0 - out)
	p.blink = 0.55 * (1.0 - out)
	p.look = Vector2(0.0, 0.25 * out)
	if kind in ["back", "wade"]:
		p.open = 0.10
		p.smile = 0.55
		p.blink = 0.0
		p.squint = 0.0
	elif kind == "paddle":
		p.open = 0.35 + 0.15 * sin(clock * 7.4)
		p.wide = 0.35
		p.brow_up = 0.6


## 泳镜：游完一趟推到额头上，要埋脸游了两只手捏着往下一拉。仰泳、狗刨、在水里走的一直推着
func _goggles(p: Dictionary, kind: String, e: float) -> void:
	if f.goggles == null:
		return
	var face := kind in FACE
	if rest <= 0.0:
		_down = face
		if go > 0.5 or not face:
			f.goggles.place(0.0 if face else 1.0)
		return
	var u := long - rest
	var off := smoothstep(0.32, 0.62, u) if _down else 1.0
	var on := 1.0 - smoothstep(0.65, 0.95, rest) if face else 0.0
	if u > 0.9:
		_down = false
	f.goggles.place(clampf(off - on, 0.0, 1.0))
	var hands := maxf(_beat(u, 0.0, 0.30, 0.62, 0.95) if _down else 0.0, _beat(rest, 0.15, 0.55, 1.05, 1.45) if face else 0.0) * smoothstep(0.0, 0.5, e)
	if hands <= 0.0:
		return
	var k: float = f.goggles.lift
	for sg: float in [1.0, -1.0]:
		f._hand_over(p, sg, f._on_head(Vector3(sg * 0.74, lerpf(0.02, 0.62, k), lerpf(1.02, 0.92, k))), Vector3(-sg * 0.45, 0.80, -0.10), Vector3(-sg * 0.70, 0.05, -0.70), Vector3(sg * 0.9, -0.9, 0.2), "pinch", "pinch", hands)
	p.blink = maxf(float(p.get("blink", 0.0)), 0.8 * hands * (1.0 - absf(k * 2.0 - 1.0)))


## 歇着的那几秒
func _trick(p: Dictionary, u: float, e: float, up: float) -> void:
	var H: float = f.height
	var fd := float(f.dir)
	match trick:
		"wipe":
			# 抹一把脸，甩甩头发
			var hand := _beat(u, 0.5, 1.0, 1.9, 2.4) * e
			var down := smoothstep(1.0, 1.9, u)
			for sg: float in [1.0, -1.0]:
				f._hand_over(p, sg, f._on_head(Vector3(sg * 0.42, lerpf(0.35, -0.75, down), 1.22)), Vector3(-sg * 0.30, 0.92, 0.10), Vector3(0, 0.05, -1.0), Vector3(sg * 0.7, -1.0, 0.3), "palm", "flat", hand)
			var shake := sin(u * 19.0) * _beat(u, 2.3, 2.5, 3.1, 3.4) * e
			f._add(p, "neck", Vector3(0.10 * hand, 0.34 * shake, 0.08 * shake))
			p.blink = maxf(hand, 0.8 * _beat(u, 2.2, 2.4, 3.1, 3.3))
			p.open = 0.35 * _beat(u, 2.0, 2.4, 3.6, 4.2)
			p.smile = 0.30 + 0.5 * smoothstep(3.0, 3.5, u)
			if absf(shake) > 0.20 * e and e > 0.5:
				splashes.append([Vector3(signf(shake) * 0.18, 0.30, 0.0), 0.10])
		"look":
			# 喘匀了，往四下里看看
			var side := _beat(u, 0.5, 1.0, 1.8, 2.3) - _beat(u, 2.2, 2.7, 3.5, 4.1)
			f._add(p, "neck", Vector3(-0.05, 0.55 * side * e, 0))
			p.look = Vector2(0.5 * side, 0.05)
			p.open = 0.18 + 0.16 * sin(u * 4.6)
			p.smile = 0.55
			p.brow_up = 0.45
		"dip":
			# 深吸一口气，捏着鼻子扎下去，憋不住了才冒出来
			var hold := _beat(u, 0.9, 1.3, 4.0, 4.3) * e
			var under := _beat(u, 1.5, 2.0, 3.7, 4.05) * e
			f._hand_over(p, -1.0, f._on_head(Vector3(-0.10, -0.42, 1.34)), Vector3(0.45, 0.85, 0.0), Vector3(0.35, 0.05, -0.95), Vector3(-0.8, -1.0, 0.3), "pinch", "pinch", hold)
			p.sink = float(p.sink) + 0.30 * H * under
			p.puff = 0.95 * hold
			p.open = 0.65 * _beat(u, 0.3, 0.7, 0.9, 1.2) + 0.75 * _beat(u, 4.0, 4.15, 4.6, 5.1)
			p.blink = maxf(under, _beat(u, 1.2, 1.5, 4.1, 4.4))
			p.brow_up = 0.6 * _beat(u, 0.3, 0.7, 1.0, 1.3)
			f._add(p, "neck", Vector3(-0.22 * _beat(u, 0.3, 0.8, 1.0, 1.4) - 0.20 * _beat(u, 4.0, 4.2, 4.6, 5.1), 0.30 * sin(u * 20.0) * _beat(u, 4.3, 4.45, 4.9, 5.2), 0) * e)
			if under > 0.95 and fmod(u, 0.30) < 0.05:
				splashes.append([Vector3(0.05, 0, 0.10), 0.05])       # 冒泡
			elif (absf(u - 1.75) < 0.02 or absf(u - 3.95) < 0.02) and e > 0.5:
				splashes.append([Vector3.ZERO, 0.45])
		"gulp":
			# 呛了一口：捂着嘴咳
			var hold := _beat(u, 0.2, 0.5, 2.3, 2.8) * e
			f._hand_over(p, -1.0, f._on_head(Vector3(-0.05, -0.85, 1.36)), Vector3(0.75, 0.55, 0.0), Vector3(0.10, 0.05, -1.0), Vector3(-0.8, -1.0, 0.2), "palm", "soft", hold)
			var cough := maxf(0.0, sin(u * 11.0)) * _beat(u, 0.3, 0.6, 2.0, 2.4) * e
			f._add(p, "neck", Vector3(0.22 * cough, 0, 0))
			p.open = 0.5 * cough
			p.blink = 0.9 * _beat(u, 0.2, 0.4, 2.2, 2.6)
			p.brow_knit = 0.6 * hold
			p.flush = 0.5 * hold
			p.smile = -0.2 + 0.7 * smoothstep(2.6, 3.2, u)
		"splash":
			# 打水仗：一个先泼，一个扭头拿手挡，再泼回去
			var me := u if (f.role == "qing") == (_round % 2 == 0) else u - 2.3
			var them := u - 2.3 if (f.role == "qing") == (_round % 2 == 0) else u
			var pull := _beat(me, 0.3, 0.7, 0.8, 0.95)
			var fling := _beat(me, 0.80, 1.05, 1.5, 2.0)
			var guard := _beat(them, 0.85, 1.05, 1.7, 2.1) * e
			for sg: float in [1.0, -1.0]:
				var low: Vector3 = f._on_chest(Vector3(sg * 0.12 * H, -0.02 * H, 0.12 * H))
				var far: Vector3 = f._on_chest(Vector3(sg * 0.07 * H, 0.17 * H, 0.36 * H))
				f._hand_over(p, sg, low.lerp(far, fling), Vector3(-sg * 0.2, 0.3 + 0.6 * fling, 0.8), Vector3(0, 0.25, 0.95), Vector3(sg * 0.9, -0.9, 0), "palm", "flat", maxf(pull, fling) * e)
				f._hand_over(p, sg, f._on_head(Vector3(sg * 0.45, 0.05, 1.75)), Vector3(-sg * 0.35, 0.92, 0.1), Vector3(0, 0.1, 1.0), Vector3(sg * 0.8, -1.0, 0.2), "palm", "open", guard)
			f._add(p, "neck", Vector3(0.12 * guard, fd * 0.45 * guard, 0))
			p.blink = maxf(guard, 0.0)
			p.happy = 0.75 * maxf(guard, _beat(me, 1.0, 1.3, 2.4, 2.8))
			p.smile = 0.95
			p.open = 0.45
			if me > 0.92 and me < 1.06 and e > 0.5:
				splashes.append([Vector3(0, 0.1, 0.45), 0.85, true])
		"teach":
			# 站在水里比划：两只手伸到前头，画给人看怎么划
			var c := fmod(u, 2.3) / 2.3
			var out := _beat(c, 0.10, 0.40, 0.45, 0.62)
			var back := _beat(c, 0.42, 0.60, 0.68, 0.92)
			for sg: float in [1.0, -1.0]:
				var at := Vector3(sg * (0.025 + 0.20 * out + 0.03 * back) * H, (0.12 - 0.05 * back) * H, (0.34 - 0.08 * out - 0.17 * back) * H)
				f._hand_over(p, sg, f._on_chest(at), Vector3(-sg * 0.3 * back, 0.15, 0.95), Vector3(sg * 0.5 * out, -0.85, -0.2), Vector3(sg, -0.6, 0), "palm", "flat", smoothstep(0.0, 0.6, u) * (1.0 - smoothstep(long - 0.6, long, u)) * e)
			f._add(p, "neck", Vector3(0.05 * sin(u * 5.0), fd * 0.25, 0))
			p.open = 0.25 * maxf(0.0, sin(u * 8.0)) + 0.05
			p.brow_up = 0.5
			p.smile = 0.6
	p.open = maxf(float(p.open), 0.5 * _beat(wet, 0.9, 1.2, 1.7, 2.2) * up)


## 跳下去：蜷着腿，两条胳膊扬起来
func _leap(p: Dictionary, u: float) -> void:
	var tuck := _beat(u, 0.05, 0.35, 0.62, 0.95)
	p.yaw = PI + 0.35 * f.dir * (1.0 - u)
	f._bend(p, 0.18 * tuck, 0.0, 0.0, -0.3)
	for sg: float in [1.0, -1.0]:
		var n := "l" if sg > 0.0 else "r"
		p["sh_" + n] = Vector3(-0.35, 0, sg * lerpf(0.5, 2.25, smoothstep(0.0, 0.35, u)))
		p["el_" + n] = Vector3(-0.45, 0, 0)
		p["grip_" + n] = "open"
		p["th_" + n] = Vector3(-1.35 * tuck, 0, sg * 0.12)
		p["kn_" + n] = Vector3(1.75 * tuck + 0.12, 0, 0)
		p["an_" + n] = Vector3(0.35, 0, 0)
	p.open = 0.7
	p.smile = 0.9
	p.wide = 0.4
	p.brow_up = 0.7


# ======================================================================
# 水花：手入水、腿打水、蹬水
# ======================================================================

func _spray(kind: String, g: float) -> void:
	var push := 0.0
	for i in 2:
		var o := ARMS + SIDE * i
		var foot := _row[o + 13]
		var hand := _v(o)
		if kind == "frog":
			push += clampf((_was_foot[i] - foot) * 9.0, 0.0, 1.0) * 0.5
		elif hand.z > 0.1:
			push += clampf((_was_hand[i].y - hand.y) * 9.0, 0.0, 1.0) * 0.8
		if g > 0.8:
			var sg := 1.0 - 2.0 * i
			if kind in ["crawl", "back"] and hand.y > 0.55 and _was_hand[i].y <= 0.55:
				splashes.append([Vector3(sg * 0.18, 0, 0.62 * (1.0 if kind == "crawl" else -1.0)), 0.30])
			var beat := _row[o + 14]
			if kind in ["crawl", "paddle", "back"] and beat < 0.0 and _was_foot[i] >= 0.0:
				splashes.append([Vector3(sg * 0.10, 0, -0.95 if kind != "back" else 0.95), 0.34 if kind == "paddle" else 0.20])
			_was_foot[i] = foot if kind == "frog" else beat
		else:
			_was_foot[i] = foot if kind == "frog" else _row[o + 14]
		_was_hand[i] = hand
	pushed = lerpf(pushed, clampf(push, 0.0, 1.0), 0.12)


# ======================================================================
# 岸上练：撅着身子，两条胳膊照着划，头跟着转出来换气
# ======================================================================

const DRILL := 21.0

func _drill(p: Dictionary, t: float, dir: int) -> void:
	var H: float = f.height
	var u := fmod(t, DRILL)
	var kind := stroke()
	if not kind in ["frog", "crawl"]:
		kind = "frog" if kind in ["dip", "wade", "teach"] or int(t / DRILL) % 2 == 0 else "crawl"
	var arms := _beat(u, 13.8, 14.4, 19.0, 19.6)        # 划一阵，直起腰抡抡胳膊、抖抖手
	var e := 1.0 - arms
	clock = t * _tempo(kind) * 0.86
	_row.fill(0.0)
	_stroke(kind, 1.0)
	var skirt: bool = f.hem != null and float(f.hem.thick) > 0.0
	var deep := (0.62 if skirt or f.stage == "old" else 0.80) * e
	p.yaw = dir * deg_to_rad(lerpf(30.0, 58.0, e))
	p.hips = Vector3(0.42 * deep, _row[4] * 0.35 * e, 0)
	p.z = -0.075 * H * e
	var hh: float = f._spec.hip_half
	f._plant(p, [[1.0, Vector3(hh * 1.25, 0, 0.075 * H * e), 0.0, 0.10], [-1.0, Vector3(-hh * 1.25, 0, -0.085 * H * e), 0.18 * e, 0.16]], 0.985, (0.05 + 0.02 * sin(clock * 3.6)) * e * float(f._spec.thigh + f._spec.shin))
	f._bend(p, 0.75 * deep, 0.0, 0.0, 0.0)
	for c in range(6, 12):
		_row[c] *= e
	if e > 0.01:
		_put(p, false)
	if e < 0.99:
		# 抡胳膊：一前一后画大圈；最后抖抖手
		var q := (u - 13.8) * 4.2
		var loosen := smoothstep(17.6, 18.0, u)
		for i in 2:
			var sg := 1.0 - 2.0 * i
			var n := "l" if i == 0 else "r"
			var a := q + PI * i
			var ring: Vector3 = f._rel(f.j["sh_" + n]).origin + Vector3(sg * 0.10 * H, 0.31 * H * cos(a), 0.31 * H * sin(a))
			var hang: Vector3 = f._rel(f.j["sh_" + n]).origin + Vector3(sg * 0.10 * H, -0.30 * H, (0.05 + 0.012 * sin(t * 23.0)) * H)
			var at := ring.lerp(hang, loosen)
			var way := (at - (f._rel(f.j["sh_" + n]).origin as Vector3)).normalized()
			f._hand_over(p, sg, at, way, Vector3(-sg, 0, 0), Vector3(sg * 0.5, 0, -1), "wrist", "relax", arms)
	p.look = Vector2(0.0, 0.05)
	p.open = 0.10 + 0.35 * smoothstep(0.45, 0.95, absf(_row[10]))
	p.smile = 0.30 + 0.25 * arms
	p.brow_up = 0.25
