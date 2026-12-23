extends RefCounted
## 一生回放的时间表：笔尖第几秒走到长卷的哪儿。纯计算，不碰节点（单测 tests/unit_replay.gd）。
##
## 回放和正放着的结局曲一样长，也照着它分段。放哪首、几拍一分钟、五段各从第几小节起，问歌单（audio/song_book.gd）：
##   - 新歌的 ending 在 songs.json 里写着 child / teen / young / middle / old / close 六段各从第几小节起，
##     和收住以后哪几下（hits）要对着画面。follow() 照它把下面这些数换掉，所以换一首结局曲不用改这里。
##   - 没有新歌就是老的那首（OLD，audio/music/ending.ogg，music.py 的 ending()）：每分钟 74 拍、四拍一小节，
##     童年 / 少年 / 青年各四小节，中年 / 老年各两小节，第 16 小节收住，后面是八音盒的三下。
##     曲子本来就是「时间的密度」：童年慢，中年两小节就过去了。
##   - 笔尖走到哪个人生阶段，曲子就放到哪一段；每一站都落在半拍上。
##   - 没活到老年的人生对不上这五段：那就按纸上的距离匀着走，站还是落在半拍上。
##   - 收住以后笔尖走进卷尾，卷尾的字跟着八音盒一段一段印；最后镜头拉远，看见整张长卷。
## 时间表是一串结点 (t, x)，中间用保单调的三次插值（PCHIP）：笔尖不回头，过站不顿。

const LifeTime := preload("res://scripts/ui/life_time.gd")

const SongBook := preload("res://scripts/audio/song_book.gd")
const PARTS := ["child", "teen", "young", "middle", "old", "close"]
## 老的那首结局曲
const OLD := {"seconds": 61.14, "bpm": 74.0, "beats": 4, "sections": [
	{"name": "child", "bar": 0}, {"name": "teen", "bar": 4}, {"name": "young", "bar": 8},
	{"name": "middle", "bar": 12}, {"name": "old", "bar": 14}, {"name": "close", "bar": 16}]}
const HITS := [1.2, 2.2, 3.45]    ## 没写 hits 的：收住以后第几秒印那三样（老的那首八音盒的三下）
const TAIL_SWEEP := 2.8           ## 笔尖从线的尽头扫到纸的最右边用多久

# 下面这些跟着曲子走（follow）。一回只有一场回放，放静态变量里就行
static var beat := 0.0
static var bar := 0.0
static var half := 0.0
static var parts: Array = []      ## 五段各从第几秒起，最后一个数是收住的那一刻
static var body := 0.0            ## 两条线画完的那一刻（最后一个合音）
static var hits: Array = []       ## 收住以后的三下：两个人各一段字、最后那行数
static var length := 0.0          ## 整首曲子
static var start := 0.0           ## 头一拍先看卷首，第二拍笔尖才动
static var pull := Vector2.ZERO   ## 镜头拉远：从最后一下的余音里开始

var knots := PackedVector2Array()   ## (t, x)，t 和 x 都递增
var strict := false                 ## 是不是照着曲子的五段走的（活到了老年）
var tail := {}                      ## 卷尾那几段各第几秒印：pair / text / qing / mei / counts / art
var _slopes := PackedFloat32Array() ## 每个结点上的斜率（PCHIP）


static func _static_init() -> void:
	follow({})


## 照这首结局曲排时间（歌单里的一首；空的就是老的那首）
static func follow(song: Dictionary) -> void:
	var s := song if not song.is_empty() else OLD
	beat = 60.0 / float(s.bpm)
	bar = SongBook.bar_len(s)
	half = beat * 0.5
	parts = PARTS.map(func(p): return SongBook.section_at(s, p))
	body = float(parts[-1])
	hits = s.get("hits", [])
	if hits.size() < 3:
		hits = HITS.map(func(h): return body + h)
	length = float(s.seconds)
	start = beat
	pull = Vector2(float(hits[2]) + 1.15, float(hits[2]) + 3.75)


## 五个阶段各从第几个日子起：[0, 36, 48, 60, 70]
static func stage_starts() -> Array:
	var out: Array = []
	var day := 0
	for st in LifeTime.STAGES:
		out.append(day)
		day += int(round(float(st.years) * float(st.tpy)))
	return out


## 第 turn 个日子，曲子放到第几秒（照五段走的时候）。end_turn 是卷尾那个结点的日子
static func music_time(turn: float, end_turn: float) -> float:
	var starts := stage_starts()
	for i in range(starts.size() - 1, -1, -1):
		if turn >= float(starts[i]):
			var hi := float(starts[i + 1]) if i < starts.size() - 1 else maxf(end_turn, float(starts[i]) + 1.0)
			var u := clampf((turn - float(starts[i])) / maxf(0.001, hi - float(starts[i])), 0.0, 1.0)
			return lerpf(float(parts[i]), float(parts[i + 1]), u)
	return 0.0


static func snap(t: float) -> float:
	return round(t / half) * half


## anchors：长卷的 [{ turn, x }]（卷首、每一站、线的尽头）；total：整张纸多宽
static func make(anchors: Array, total: float) -> RefCounted:
	follow(SongBook.song("ending"))
	var tl: RefCounted = load("res://scripts/ui/life_replay_timeline.gd").new()
	tl._build(anchors, total)
	return tl


func _build(anchors: Array, total: float) -> void:
	knots = PackedVector2Array()
	if anchors.size() < 2:
		knots.append(Vector2(start, 0.0))
		knots.append(Vector2(body, maxf(total, 1.0)))
		_finish()
		return
	var x0 := float(anchors[0].x)
	var x1 := float(anchors[-1].x)
	var end_turn := float(anchors[-1].turn)
	strict = end_turn > float(stage_starts()[-1])
	var times: Array = [start]
	for i in range(1, anchors.size() - 1):
		var t := music_time(float(anchors[i].turn), end_turn) if strict \
			else lerpf(start, body, (float(anchors[i].x) - x0) / maxf(1.0, x1 - x0))
		times.append(snap(t))
	times.append(body)
	# 一站至少隔半拍：先从前往后推，再从后往前收（最后一个合音不能挪）
	for i in range(1, times.size() - 1):
		times[i] = maxf(float(times[i]), float(times[i - 1]) + half)
	for i in range(times.size() - 2, 0, -1):
		times[i] = minf(float(times[i]), float(times[i + 1]) - half)
	for i in times.size():
		knots.append(Vector2(float(times[i]), float(anchors[i].x)))
	if total > x1 + 1.0:
		knots.append(Vector2(body + TAIL_SWEEP, total))
	_finish()


func _finish() -> void:
	tail = {"pair": body, "text": body + 0.6, "qing": hits[0], "mei": hits[1], "art": lerpf(hits[1], hits[2], 0.48), "counts": hits[2]}
	# PCHIP（Fritsch–Carlson）：相邻两段的斜率同号才取调和平均，不然取 0，插出来的线不会回头
	var n := knots.size()
	_slopes.resize(n)
	var d := PackedFloat32Array()
	for i in n - 1:
		d.append((knots[i + 1].y - knots[i].y) / maxf(0.0001, knots[i + 1].x - knots[i].x))
	for i in n:
		if i == 0:
			_slopes[i] = d[0] if n > 1 else 0.0
		elif i == n - 1:
			_slopes[i] = 0.0  # 走到纸边停住
		elif d[i - 1] * d[i] <= 0.0:
			_slopes[i] = 0.0
		else:
			var h0 := knots[i].x - knots[i - 1].x
			var h1 := knots[i + 1].x - knots[i].x
			var w0 := 2.0 * h1 + h0
			var w1 := h1 + 2.0 * h0
			_slopes[i] = (w0 + w1) / (w0 / d[i - 1] + w1 / d[i])


## 第 t 秒笔尖在哪儿
func x_at(t: float) -> float:
	var n := knots.size()
	if n == 0:
		return 0.0
	if t <= knots[0].x:
		return knots[0].y
	if t >= knots[n - 1].x:
		return knots[n - 1].y
	var i := 0
	while i < n - 2 and t > knots[i + 1].x:
		i += 1
	var h := knots[i + 1].x - knots[i].x
	var u := (t - knots[i].x) / h
	var u2 := u * u
	var u3 := u2 * u
	return (2.0 * u3 - 3.0 * u2 + 1.0) * knots[i].y + (u3 - 2.0 * u2 + u) * h * _slopes[i] \
		+ (-2.0 * u3 + 3.0 * u2) * knots[i + 1].y + (u3 - u2) * h * _slopes[i + 1]


## 笔尖第几秒走到 x（x_at 的反函数，二分）。卷首那一段（笔尖还没动）算第 0 秒
func time_at(x: float) -> float:
	var n := knots.size()
	if n == 0 or x <= knots[0].y:
		return 0.0
	if x >= knots[n - 1].y:
		return knots[n - 1].x
	var lo := knots[0].x
	var hi := knots[n - 1].x
	for _i in 28:
		var mid := (lo + hi) * 0.5
		if x_at(mid) < x:
			lo = mid
		else:
			hi = mid
	return hi


## 镜头拉远拉了多少（0 还贴着纸，1 整张长卷都在屏幕里）
static func pull_at(t: float) -> float:
	return smoothstep(pull.x, pull.y, t)


## 第 t 秒离最近的那一拍有多近（1 正在拍子上，0 在两拍正中间），笔尖那一圈跟着它亮
static func pulse_at(t: float) -> float:
	var u := fposmod(t, beat) / beat
	return pow(1.0 - u, 2.0)
