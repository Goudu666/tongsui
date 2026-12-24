extends RefCounted
## 稳帧：一段一段地量帧时间，决定锁在多少帧、画质落在哪一级（stage3d.gd 每帧喂一次，docs/STAGE3D.md「手机上」）。
## 只管算，不碰引擎：同样的帧时间喂进去，结果永远一样，好单测。
##   吃力时先锁到慢的那一挡（稳稳的 30 帧，比 38 到 60 之间乱跳看着顺，画质一点不掉），锁了还撑不住才一级一级降画质。
##   缓过来了往回试：试一次不成就退回去，下回等的时间翻倍，不来回跳。
##   温了、开了省电：直接锁慢挡；再烫就降画质。凉下来才许往回试。
##   歇着的时候（rest3d.gd）只画慢挡那么多帧：该有多久照慢挡算，不算掉帧，也不算撑得住快挡。

const SKIP := 1.5       ## 每回换挡、搭图、切回前台以后，头一秒半不算
const SPAN := 3.0       ## 一段量多久
const HITCH := 0.25     ## 一帧最多算这么久：搭图、编着色器偶尔卡一下，不该一帧就把整段拉过线
const MISS := 1.35      ## 一帧超过该有的时间这么多倍，算掉了一帧
const FLAT_MS := 70.0   ## 画质降到底、平均一帧还要这么久（不到 15 帧），才退回 2D
const WAIT := 60.0      ## 稳了多久才往回试一级
const WAIT_MAX := 960.0
const COOL := 30.0      ## 太烫时隔多久再降一级
const EVEN := 0.18      ## 一帧和该有的时间差在这么多以内，算匀

var gears: Array = [30]     ## 一挡一挡的帧数，快的在前；没有锁帧的机器上只有一挡
var last_rung := 3          ## 画质最低到第几级
var can_flat := true        ## 许不许退回 2D（菜单里选了「实时 3D」就不许）
var gear := 0
var rung := 0
var heat := 0               ## 0 凉 1 温 2 烫 3 很烫
var saver := false          ## 系统开了省电
var rest := false           ## 歇着：只画慢挡那么多帧
var warm_at := 1            ## 烫到第几级就锁慢挡（玩家要更顺，就等到 2）
var stats := {}             ## 上一段：avg、p95、low（最慢百分之一的平均）毫秒，miss 掉帧占几成

var _skip := SKIP
var _t := 0.0
var _dt: PackedFloat32Array = []
var _due := 0.0             ## 这一段的每一帧该有多久，加起来
var _miss := 0
var _even := 0
var _rested := 0
var _bad := 0
var _calm := 0.0
var _wait := WAIT
var _trial := 0             ## 往回试着呢：还剩几段没过
var _tried := ""
var _hot_t := 0.0


## 该重新量了：换图、切回前台、菜单里改了画面
func restart() -> void:
	_skip = SKIP
	_clear()
	_bad = 0


func _clear() -> void:
	_t = 0.0
	_dt.clear()
	_due = 0.0
	_miss = 0
	_even = 0
	_rested = 0


## 一帧该有多久（秒）
func target() -> float:
	return 1.0 / maxf(1.0, float(gears[-1] if rest else gears[gear]))


## 喂一帧，回这一帧该做什么："" 没事，"gear" 换了锁帧，"rung" 换了画质，"flat" 退回 2D，"beat" 屏幕其实不是那个刷新率、挡位换了一套
func step(delta: float) -> String:
	_hot_t = maxf(0.0, _hot_t - delta)
	if (heat >= warm_at or saver) and gear < gears.size() - 1:
		gear = gears.size() - 1
		return _changed("gear")
	if heat >= 3 and _hot_t <= 0.0 and rung < last_rung:
		_hot_t = COOL
		rung += 1
		return _changed("rung")
	if _skip > 0.0:
		_skip -= delta
		return ""
	var d := minf(delta, HITCH)
	_t += d
	_dt.append(d)
	var goal := target()
	_due += goal
	_miss += int(d > goal * MISS)
	_even += int(absf(d - goal) < goal * EVEN)
	_rested += int(rest)
	if _t < SPAN:
		return ""
	return _judge()


func _judge() -> String:
	var q := _dt.duplicate()
	q.sort()
	var n := q.size()
	var goal := _due / n
	var rested := _rested * 2 > n
	var even := float(_even) / n
	var tail := maxi(1, n / 100)
	var low := 0.0
	for i in tail:
		low += q[n - 1 - i]
	var avg := _t / n
	stats = {"avg": avg * 1000.0, "p95": q[int((n - 1) * 0.95)] * 1000.0, "low": low / tail * 1000.0, "miss": float(_miss) / n, "even": even, "frames": n}
	_clear()
	# 平均刚好、可一长一短：系统只给了 60 赫兹（安卓 15 起游戏默认这样），却报的是屏幕的 120。换成 60 赫兹那一套
	if even < 0.4 and absf(avg - goal) < goal * 0.12 and not rested and gears != gears_for(60.0):
		gears = gears_for(60.0)
		gear = mini(gear, gears.size() - 1)
		return _changed("beat")
	var bad: bool = stats.miss > 0.25 or avg > goal * 1.12
	if not bad:
		_bad = 0
		if rested:   # 歇着当然撑得住，不能算数
			return ""
		if _trial > 0:
			_trial -= 1
			if _trial == 0:
				_wait = WAIT
			return ""
		_calm = _calm + SPAN if stats.miss < 0.05 else 0.0
		return _climb() if _calm >= _wait and heat == 0 and not saver else ""
	_calm = 0.0
	if _trial > 0:
		# 试的这一级撑不住：马上退回去，下回等久一点
		_trial = 0
		_wait = minf(_wait * 2.0, WAIT_MAX)
		if _tried == "gear":
			gear += 1
		else:
			rung += 1
		return _changed(_tried)
	_bad += 1
	if _bad < 2 and avg < goal * 2.0:
		return ""
	if gear < gears.size() - 1:
		gear += 1
		return _changed("gear")
	if rung < last_rung:
		rung += 1
		return _changed("rung")
	if can_flat and avg * 1000.0 > FLAT_MS and _bad >= 2:
		return _changed("flat")
	return ""


## 往回试一级：先把画质要回来，再要帧数
func _climb() -> String:
	if rung > 0:
		rung -= 1
		_tried = "rung"
	elif gear > 0:
		gear -= 1
		_tried = "gear"
	else:
		return ""
	_trial = 3
	return _changed(_tried)


func _changed(what: String) -> String:
	restart()
	_calm = 0.0
	return what


## 屏幕刷新率能整除出来的几挡，快的在前，最后一挡三十上下。除不尽的帧数会一长一短，看着一顿一顿的。
## 平时最快只到四十来帧（整除不出来的屏才上 60）：过了四十，眼睛看着差不多，电多费一半。smooth 是玩家在菜单里要更顺，才给六十。
static func gears_for(hz: float, smooth := false) -> Array:
	if is_nan(hz) or hz < 40.0:  # 问不到
		hz = 60.0
	var fast := 0.0
	var mid := 0.0
	var slow := 0.0
	for k in range(1, 9):
		var f := hz / k
		if fast == 0.0 and f <= 62.0 and f > 50.0:
			fast = f
		if mid == 0.0 and f <= 50.0 and f > 34.0:
			mid = f
		if slow == 0.0 and f <= 31.0:
			slow = f
	var out: Array = []
	if fast > 0.0 and (smooth or mid == 0.0):
		out.append(fast)
	if mid > 0.0:
		out.append(mid)
	out.append(slow)
	return out


## 交给 Engine.max_fps 的数：比那一挡略快一点，省下的零头让垂直同步去等。正好写 30 的话，睡醒的时刻在刷新前后晃，一会儿 33 一会儿 50 毫秒
static func cap_for(fps: float) -> int:
	return ceili(fps * 1.06)
