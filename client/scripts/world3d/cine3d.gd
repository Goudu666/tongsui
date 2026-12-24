extends RefCounted
## 剧情镜头：平时那台移轴镜头（stage3d._sync_camera）自己会动。
##
## 移轴镜头有个好处：高（lift）、远（dist）、偏（side）随便变，人站的那条线（Z = 0）和 2D 的字、点位、名牌照旧逐像素重合，
## 只有前后景在动。所以这几招随时能用，不抢操作，也不用把名牌藏起来：
##   开场（establishing move）：头一回到一张图，镜头从侧面、低处滑过来，前景先掠过去，远处慢慢对上；
##   推背景（dolly zoom，希区柯克变焦）：人不动，身后的天和楼慢慢压过来。人生大事的卡一弹就来；
##   跟走（lead）：往哪边走，镜头往哪边让一点，前后景错开，像有人扛着机器跟在旁边。
## 要真换角度（绕、近景、虚化）用 photo_rig3d.gd，不在这儿做。

const OPEN_SECS := 3.4       ## 头一回来的开场多长
const BACK_SECS := 1.5       ## 再来的时候短一点
const OPEN_FROM := {"side": -2.6, "lift": -0.35, "dist": -1.4}   ## 开场从哪儿来：比平时偏多少
const BEAT_SECS := 9.0       ## 大事推到底以后停多久
const BEAT_IN := 5.0         ## 推过去要多久：慢，才觉得出是心里在动
const BEAT := {"side": 0.0, "lift": -0.18, "dist": 4.5}
const LEAD := 0.42           ## 走路时让多少（米）
const DRIFT := 0.07          ## 站着的时候镜头微微晃（像手里端着）

static var steady := false   ## 出图的工具打开：一台都不许动，每次拍出来一样
var still := false           ## 这台先端稳（拍照取景的时候）
var side := 0.0
var lift := 0.0
var dist := 0.0
var _been := {}
var _t := 99.0
var _long := OPEN_SECS
var _way := 1.0
var _beat := 99.0
var _lead := 0.0
var _clock := 0.0


## 到了一张图
func enter(id: String) -> void:
	_long = BACK_SECS if _been.has(id) else OPEN_SECS
	_way = 0.45 if _been.has(id) else 1.0
	_been[id] = true
	_t = 0.0
	_beat = 99.0
	_lead = 0.0


## 这张图来过没有
func been(id: String) -> bool:
	return _been.has(id)


## 人生大事：身后的世界压过来
func beat() -> void:
	_beat = 0.0


## walk：自己往哪边走（-1 / 0 / 1）
func tick(delta: float, walk: float) -> void:
	if still or steady:
		side = 0.0
		lift = 0.0
		dist = 0.0
		return
	delta = minf(delta, 0.1)   # 换图那一帧很长：开场别一下跳完
	_t += delta
	_beat += delta
	_clock += delta
	var u := clampf(_t / _long, 0.0, 1.0)
	var open := pow(1.0 - u, 3.0) * _way
	var push := smoothstep(0.0, BEAT_IN, _beat) * (1.0 - smoothstep(BEAT_IN + BEAT_SECS, BEAT_IN + BEAT_SECS + 3.0, _beat))
	_lead = lerpf(_lead, walk * LEAD, 1.0 - exp(-1.6 * delta))
	side = OPEN_FROM.side * open + _lead + sin(_clock * 0.31) * DRIFT * u
	lift = OPEN_FROM.lift * open + BEAT.lift * push + sin(_clock * 0.23 + 1.0) * DRIFT * 0.4 * u
	dist = OPEN_FROM.dist * open + BEAT.dist * push
