extends RefCounted
## 「拼一片天」的桌面：两台手机挨着放在一张桌上，这张桌面有自己的格子，两边说位置都用它。
##   x 从两块屏中间的缝往右数（左边那台全是负的），y 从两块屏共同的下沿往上数，共同看得见的高是 66 格，一格约一毫米。
## 缝是真有宽度的（两条黑边加手机壳），东西从缝里过的时候两边都看不见，出来的时候才接得上。
##
## 只有算术，不画也不发消息：往哪儿换算、两台机器的钟差多少、流星飞到哪儿了。unit_side.gd 查的就是它。

const TALL := 66.0            ## 共同看得见的高，格
const MM_DEFAULT := 66.0      ## 不知道屏多大的时候当它这么高，毫米（六寸多的手机横着放）
const GAP_MM := 7.0           ## 两块亮着的屏之间隔多宽：黑边加壳
const APART := 1.0            ## 不挨着放的时候，缝只留这么一点

var size := Vector2(1920, 1080)   ## 这块屏多大，像素
var side := -1                ## -1 我在左边，1 我在右边
var ppm := 1080.0 / MM_DEFAULT    ## 一毫米多少像素
var touch_mm := 33.0          ## 指尖碰上的那一点，离我这块屏下沿多少毫米
var ta_mm := Vector2(144.0, 66.0)  ## 对方那块屏多大，毫米
var ta_touch := 33.0          ## 对方那边，指尖离下沿多少毫米
var gap := GAP_MM

# 算出来的
var ppu := 1080.0 / TALL      ## 一格多少像素
var unit := 1.0               ## 一格多少毫米
var base := 1080.0            ## 共同的下沿在我这块屏的第几个像素高


func mm() -> Vector2:
	return size / ppm


## 两块屏谁高谁低都行：取都看得见的那一段，按它定格子。碰的地方差得离谱（重合不到四成）就当是下沿对齐的
func fit() -> void:
	var my := mm()
	var low := maxf(-touch_mm, -ta_touch)
	var top := minf(my.y - touch_mm, ta_mm.y - ta_touch)
	if top - low < minf(my.y, ta_mm.y) * 0.4:
		low = -touch_mm
		top = low + minf(my.y, ta_mm.y)
	unit = (top - low) / TALL
	ppu = ppm * unit
	base = size.y - (low + touch_mm) * ppm


func to_table(px: Vector2) -> Vector2:
	var half := gap / unit / 2.0
	var x := (px.x - size.x) / ppu - half if side < 0 else px.x / ppu + half
	return Vector2(x, (base - px.y) / ppu)


func to_px(at: Vector2) -> Vector2:
	var half := gap / unit / 2.0
	var x := (at.x + half) * ppu + size.x if side < 0 else (at.x - half) * ppu
	return Vector2(x, base - at.y * ppu)


## 我这块屏是桌面上的哪一块（y 朝上）
func window() -> Rect2:
	var a := to_table(Vector2(0.0, size.y))
	var b := to_table(Vector2(size.x, 0.0))
	return Rect2(a, b - a)


## 靠缝的那条边，在桌面上的第几格
func edge() -> float:
	return side * gap / unit / 2.0


## 对方那块屏最远到第几格
func far_edge() -> float:
	return -side * (gap / 2.0 + ta_mm.x) / unit


## 对线：缝上高 y 格的那条线，手指把它拖到了 to_y（像素）。held 是另一条线（格）：拖一条的时候那条钉住不动，
## 于是上下和大小一块儿改了。只改我这块屏怎么画，格子有多大是碰指尖的时候两边说好的，不动，也就不用跟对方说
func drag_line(y: float, held: float, to_y: float) -> void:
	if absf(y - held) < 1.0:
		return
	var keep := base - held * ppu
	var want := absf(to_y - keep) / absf(y - held)
	ppu *= clampf(want / ppu, 0.96, 1.04)              # 一下别改太多，手一滑整片天就飞了
	ppu = clampf(ppu, 6.0 * unit, 40.0 * unit)
	base = keep + held * ppu
	ppm = ppu / unit


## 屏转了一下、窗口拉了一下：接上以后格子不能重算，跟着放大缩小就行
func scale_to(now_size: Vector2) -> void:
	var k := now_size.y / size.y
	size = now_size
	ppm *= k
	ppu *= k
	base *= k


# ----------------------------------------------------------------------
# 钟：两台机器各走各的。每条消息都带着发的那一刻（发的人的钟），收的人看差多少。
# 差出来的 = 两个钟差多少 + 路上走了多久；路上最快的那一条，两个方向各挑一条，一减，路上的就抵掉了。
# 服务器一秒转十回，一条消息在那儿等零到一百毫秒不等，所以要挑最快的，不能取平均。
# ----------------------------------------------------------------------

class Clock extends RefCounted:
	const KEEP := 45.0            ## 只看最近这么多秒的：手机的钟会慢慢走偏
	var offset := 0.0             ## 对方的钟 = 我的钟 + offset
	var good := false
	var _seen: Array = []         ## [[我什么时候收的, 收的时刻减发的时刻]]
	var best := INF               ## 我这边收到的里头最小的那个差
	var ta_best := INF            ## 对方那边最小的那个差（它告诉我的）

	func hear(sent: float, now: float, their_best: Variant) -> void:
		_seen.append([now, now - sent])
		while _seen.size() > 1 and now - float(_seen[0][0]) > KEEP:
			_seen.pop_front()
		best = INF
		for s: Array in _seen:
			best = minf(best, s[1])
		if their_best is float or their_best is int:
			ta_best = float(their_best)
			# best = 路 - offset，ta_best = 路 + offset
			offset = (ta_best - best) / 2.0
			good = true


# ----------------------------------------------------------------------
# 流星：扔出来以后两边各自算，不用再说话。从 at 出发，越飞越慢，停下来就留在天上当一颗星。
# ----------------------------------------------------------------------

const DRAG := 0.95                ## 飞多久慢下来（秒）
const REST := 2.7                 ## 飞够这么久就算停住了
const SLOW := 90.0
const FAST := 230.0
const CROSS := 0.2                ## 冲着缝去的，至少飞这么久才到：消息在路上的那一百来毫秒藏在这里头
const SKY_LOW := 34.0             ## 停在多高到多高之间：低了叫人和楼挡着
const SKY_TOP := 62.0


## 手一甩：速度收一收，别快得看不见，也别停在画外头。wide 是这片天从中间往两边各有多宽
static func throw(at: Vector2, vel: Vector2, wide := 140.0) -> Vector2:
	var v := vel.limit_length(FAST)
	if v.length() < SLOW:
		v = v.normalized() * SLOW if v.length() > 1.0 else Vector2(0.0, SLOW * 0.3)
	if v.x * at.x < 0.0 and absf(at.x / v.x) < CROSS:
		v *= maxf(absf(at.x / v.x) / CROSS, 0.35)
	var stop := at + v * DRAG
	stop.x = clampf(stop.x, -wide, wide)
	stop.y = clampf(stop.y, SKY_LOW, SKY_TOP)
	return (stop - at) / DRAG


static func fly(at: Vector2, vel: Vector2, t: float) -> Vector2:
	return at + vel * DRAG * (1.0 - exp(-maxf(t, 0.0) / DRAG))
