extends Control
## 河畔里的 HUD（横屏）。全部自己画，垫着纸片，压在地图上也看得清。
## 构图是「对门」：我的东西靠左，对门的靠右，中间留给河畔里。
## 12-22 重做（docs/UI.md「常驻信息」）：黑底斜切的片，一眼只看得见最大的那个字，别的都小一档；没到要紧的时候不写数。
##   左上「我」：黑片，年纪是整屏最大的数字，斜着；右边白片上是钟点；底下三条斜杠（饱、精、心），低了变梅红、抖、才写出数；
##         最底下一条白的是成长账（stat_strip.gd 画字）
##   中上：下一个关口（goal_panel.gd，main.gd 按 strip_rect() 摆）；底下两张小签：零花钱，主线
##   右上「对门」：两个圆压在黑片左头，越亲近叠得越多；名字是 TA 颜色的一条，大字是 TA 在做什么
##   左边底下：有孩子时一张小牌（名字、几岁，一行三项；两口子共用的标「两家的」）
##   屏幕边上：对门走出画面时，一个 TA 颜色的小箭头指着方向
## 刘海和圆角在左右两边，inset 是要让开的宽度（Kit.safe_sides）。

const P := preload("res://scripts/ui/palette.gd")
const Money := preload("res://scripts/ui/money.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Icons := preload("res://scripts/ui/icons.gd")
const Speech := preload("res://scripts/ui/speech.gd")
const Cut := preload("res://scripts/ui/cut.gd")
const NEED_KEYS := ["hunger", "energy", "mood"]  ## 清洁 11-11 砍了（#47；旧服务器还会发，不画）
const NEED_GLYPH := {"hunger": "饱", "energy": "精", "mood": "心", "clean": "净"}
const STAGE_NAME := {"childhood": "童年", "teen": "少年", "young": "青年", "middle": "中年", "old": "老年"}
const WHEN := ["立春", "立夏", "立秋", "立冬", "上学期", "下学期"]  ## LifeTime 标签里岁数后面那一截（没有的就写人生阶段）

const LOW := 30.0          ## 需求低于这个数：圆表变梅红并抖动
const TOP := 28.0          ## 顶上那条横带的上沿
const SIDE := 32.0         ## 离屏幕左右边的距离（再加上 inset）
const GAP := 20.0          ## 三块之间的空
const BAND := 48.0         ## 牌子顶上色条的高
## 左上「我」的牌：色条 + 年纪钟点 → 三个圆表 → 成长账（stat_strip.gd 画字，框是这里画的）
const ME_W := 352.0
const AGE_H := 92.0
const NEEDS_H := 88.0
const STATS_H := 60.0
## 右上「对门」的牌：色条 + 左边两个圆 / 右边 TA 在做什么
const THEM_W := 448.0
const BOND_W := 128.0
const THEM_H := 160.0
const STRIP_H := 112.0     ## 关口纸带的高
const STRIP_MAX := 1280.0  ## 关口纸带最宽这么多（再长尺子就空了）
const TAG_H := 44.0        ## 纸带底下的小签（零花钱、主线）
## 「我」的牌底下：孩子的小牌（WORLD actors[我].kid，见 docs/FAMILY.md）
const KID_GAP := 16.0
const KID_H := 96.0
const CARD := Vector2(ME_W, BAND + AGE_H)  ## 只有日历那一截（离线逛逛时就这么高）
const CLOCK_FS := 36
const CHAPTER_NUM := ["", "一", "二", "三", "四", "五", "六", "七", "八", "九"]

var time_label := ""    ## LifeTime.at().label，例如 "7 岁 · 立夏"；服务器给了年代，后面再跟年代名（"7 岁 · 立夏 · 九十年代"，ui/era.gd）
var stage := "childhood"
var minute := 390.0
var slot_name := ""     ## 一天五段里的哪一段（早上 / 上午……）。日历牌上现在一直写钟点（一件一件做，钟是自己的），这个留给别处用
var playing := false
var tag := ""           ## 日历牌色条上额外的一个词（上学日、预览）
var note := ""          ## 日历牌底下的一行小字（网络延迟）
var needs: Dictionary = {}
var money := -1.0
var bond: Dictionary = {}
var partner: Dictionary = {}  ## 对门的牌 { name, color, online, big, small }；空的不画（离线逛逛）
var pointer: Dictionary = {}  ## 对门走出画面了 { at: 屏幕上贴边的位置, dir: 方向, color, name }；在画面里是空的
var speech: Dictionary = {}   ## 对门刚说的一句（ui/speech.gd）{ text, at: 尖儿指着哪, side: 纸条在哪一侧, color, view?: 纸条不出这一块 }；没说话是空的
var inset := Vector2.ZERO     ## (左, 右) 给刘海让开的宽度
var story: Dictionary = {}    ## 主线 { chapter, title, next, force }（WORLD 的 story，next 是我这一句）；空的不画
var kid: Dictionary = {}      ## 我的孩子 { name, age, stats: {body, mind, charm}（0~10）, shared }；没孩子是空的
var story_rect := Rect2()     ## 主线小签上一回画在哪（开局引导的纸条贴在它底下）
var money_rect := Rect2()     ## 零花钱那一小块上一回画在哪（飘字的钢镚儿往这儿飞，ui/juice.gd）
var _money_shown := -1.0      ## 零花钱正在显示的数：钢镚儿落下来才拨上去
var _money_hold := 0.0
var _bump := 0.0              ## 亲近 / 默契刚涨：两个圆往一块儿挤一下
var _kid_hold := 0.0          ## 孩子牌上的数先别拨（「孩子 心智 +3」还在路上）
var _kid_held: Dictionary = {} ## 拨之前显示的那份 stats
var _kid_bump := 0.0          ## 飘字落进孩子牌：牌子跳一下
var _kid_hot := ""            ## 刚落进来的是哪一项（那一项的数印成我的颜色，一会儿褪回墨色）
var _shown: Dictionary = {}   ## 圆表上正在显示的值（慢慢追上真实值）
var _t := 0.0
var _idle := 0.0
var _sig: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 只在有东西在动时每帧重画：圆表还在追数、有需求见底在抖、显示的内容变了。
## 其余时候一秒画十次，够两个圆慢慢呼吸。
func _process(delta: float) -> void:
	_t += delta
	_idle += delta
	var moving := false
	for k in needs:
		var target := float(needs[k])
		var cur := float(_shown.get(k, target))
		if absf(cur - target) > 0.05:
			cur = lerpf(cur, target, 1.0 - exp(-6.0 * delta))
			moving = true
		else:
			cur = target
		_shown[k] = cur
		if target < LOW:
			moving = true
	if money >= 0 and (_money_shown < 0.0 or money < _money_shown - 0.5):
		_money_shown = float(money)  # 头一回、花了钱：直接到位
	elif money >= 0 and absf(_money_shown - money) > 0.01 and _t >= _money_hold:
		_money_shown = move_toward(_money_shown, float(money), maxf(1.0, absf(money - _money_shown) * 5.0) * delta)
		moving = true
	if _bump > 0.0:
		_bump = maxf(0.0, _bump - delta)
		moving = true
	if _kid_bump > 0.0:
		_kid_bump = maxf(0.0, _kid_bump - delta)
		moving = true
	if not _kid_held.is_empty() and _t >= _kid_hold:
		_kid_held = {}
		moving = true
	var sig := [time_label, stage, int(minute), slot_name, playing, tag, note, money, bond.hash(), partner.hash(), pointer.hash(), speech.hash(), story.hash(), kid.hash(), inset, size]
	if moving or _idle >= 0.1 or sig != _sig:
		_sig = sig
		_idle = 0.0
		queue_redraw()


## 零花钱先别拨（钢镚儿还在路上）
func hold_money(sec: float) -> void:
	_money_hold = _t + sec


## 亲近、默契涨了：两个圆挤一下
func bump() -> void:
	_bump = 0.45


## 孩子牌上的数先停在现在显示的样子，sec 秒后再拨（飘字飞到了 kid_land 会提前放开）
func hold_kid(sec: float) -> void:
	if _kid_held.is_empty():
		_kid_held = _dict(kid.get("stats")).duplicate()
	_kid_hold = maxf(_kid_hold, _t + sec)


## 「孩子 心智 +3」落进孩子牌：数拨上去，牌子跳一下
func kid_land(key: String) -> void:
	_kid_held = {}
	_kid_bump = 0.4
	_kid_hot = key


## 孩子那张小牌在 HUD 里的位置（没孩子是空的；飘字「孩子 心智 +3」往这儿飞）
func kid_rect() -> Rect2:
	if kid.is_empty():
		return Rect2()
	return Rect2(left(), me_rect().end.y + KID_GAP, ME_W, KID_H)


## 孩子牌上那一行：[["体魄", 42], ["心智", 55], ["魅力", 38]]，百分制往下取整（和关口纸带一个口径）
static func kid_points(stats: Dictionary) -> Array:
	var out: Array = []
	for k in ["body", "mind", "charm"]:
		out.append([P.STAT_NAME[k], int(floor(float(stats.get(k, 0.0)) * 10.0 + 0.001))])
	return out


## 几岁：刚生下来那几年写「不到一岁」
static func kid_age_text(age: int) -> String:
	return "不到一岁" if age <= 0 else "%d 岁" % age


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


## 两个圆在 HUD 里的位置（飘字的「亲近 +1」往这儿飞）
func bond_rect() -> Rect2:
	var them := them_rect()
	if partner.is_empty():
		return them
	return Rect2(them.position + Vector2(0, BAND), Vector2(BOND_W, them.size.y - BAND))


func left() -> float:
	return SIDE + inset.x


func right() -> float:
	return size.x - SIDE - inset.y


## 左上「我」的牌整张（在河畔里有圆表、成长账的时候最高）
func me_rect() -> Rect2:
	var h := BAND + AGE_H
	if not needs.is_empty():
		h += NEEDS_H + STATS_H
	return Rect2(left(), TOP, ME_W, h)


## 右上「对门」的牌整张（没有对门时只剩两个圆那一截）
func them_rect() -> Rect2:
	var w := THEM_W if not partner.is_empty() else BOND_W
	return Rect2(right() - w, TOP, w, THEM_H)


## 关口纸带该摆在哪：「我」的牌和「对门」的牌中间，居中，最宽 STRIP_MAX
func strip_rect() -> Rect2:
	var x := left() + ME_W + GAP
	var end := right() - THEM_W - GAP
	var w := clampf(end - x, 420.0, STRIP_MAX)
	return Rect2(x + maxf(0.0, (end - x - w) / 2.0), TOP, w, STRIP_H)


## 三个圆表下面那条成长账（ui/stat_strip.gd）的上沿
func stats_top() -> float:
	return TOP + BAND + AGE_H + NEEDS_H


## 右上角那张牌下面第一个空着的位置（音量按钮放这儿）
func right_slot_top() -> float:
	return TOP + THEM_H + 16.0


func _draw() -> void:
	var f := P.font()
	_scrim()
	_me(f, me_rect())
	if not kid.is_empty():
		_kid(f, kid_rect())
	if not needs.is_empty() or not partner.is_empty():
		_them(f, them_rect())
	var strip := strip_rect()
	var x := strip.position.x
	var y := strip.end.y + 12.0
	money_rect = Rect2()
	if money >= 0:
		x += _money(f, Vector2(x, y)) + 12.0
	story_rect = Rect2()
	if not story.is_empty():
		x += _story(f, Vector2(x, y), strip.end.x - x) + 12.0
	if note != "":
		var nw := f.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x
		draw_rect(Rect2(x, y + 4, nw + 24, TAG_H - 8), Color(P.PAPER_HI, 0.9))
		Kit.text(self, Vector2(x + 12, y + 30), note, P.FS_CAPTION, P.INK_MID)
	if not pointer.is_empty():
		_pointer(f)
	if not speech.is_empty():
		Speech.draw(self, f, str(speech.text), speech.at, speech.get("view", Rect2(Vector2.ZERO, size)), speech.get("color", P.MEI), speech.get("side", Vector2.UP))


## 顶上、底下各压一层墨，从边上往里淡掉：白片黑片压在再花的画面上也跳得出来
const SCRIM_A := 0.42
const SCRIM_TOP := 330.0
const SCRIM_BOTTOM := 220.0


func _scrim() -> void:
	var clear := Color(P.INK, 0.0)
	var thick := Color(P.INK, SCRIM_A)
	var w := size.x
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, SCRIM_TOP), Vector2(0, SCRIM_TOP)]),
		PackedColorArray([thick, thick, clear, clear]))
	var h := size.y
	draw_polygon(PackedVector2Array([Vector2(0, h - SCRIM_BOTTOM), Vector2(w, h - SCRIM_BOTTOM), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([clear, clear, thick, thick]))


## 日历牌色条上的字：time_label 岁数后面那几截（节气 / 学期、年代名）；只有岁数的（青年往后）写人生阶段，再跟年代名
static func band_text(label: String, p_stage: String, p_tag := "") -> String:
	var parts := label.split(" · ")
	var rest: Array = []
	for i in range(1, parts.size()):
		rest.append(parts[i])
	if rest.is_empty() or not str(rest[0]) in WHEN:
		rest.push_front(str(STAGE_NAME.get(p_stage, "")))
	var band := " · ".join(PackedStringArray(rest.filter(func(x): return str(x) != "")))
	if p_tag != "":
		band += (" · " if band != "" else "") + p_tag
	return band


## 「我」：上头一片黑（年纪、钟点、三条斜杠），底下一条白（成长账，字是 stat_strip.gd 画的）
func _me(_f: Font, r: Rect2) -> void:
	var at := r.position
	var ci := get_canvas_item()
	var top_h := r.size.y - (STATS_H if not needs.is_empty() else 0.0)
	if not needs.is_empty():
		var low_r := Rect2(at + Vector2(-4, top_h - 6), Vector2(r.size.x, STATS_H + 6))
		Cut.sheet(ci, low_r, P.PAPER_HI, P.INK, Color(0, 0, 0, 0), Vector2.ZERO, 3.0, 8.0)
	# 专色先劈出来一角，再压黑片
	Cut.fill(ci, PackedVector2Array([at + Vector2(-14, 30), at + Vector2(r.size.x * 0.62, -16), at + Vector2(r.size.x + 22, 12), at + Vector2(r.size.x + 6, top_h + 8), at + Vector2(-22, top_h + 6)]), Kit.accent)
	Cut.sheet(ci, Rect2(at, Vector2(r.size.x, top_h)), P.INK, P.PAPER_HI, Color(0, 0, 0, 0), Vector2.ZERO, 3.0, 14.0)
	# 年纪："34 岁那几年" 拆成大数字和后头的字
	var parts := time_label.split(" · ")
	var age_text := str(parts[0]) if parts.size() > 0 else ""
	var digits := ""
	for ch in age_text:
		if ch in "0123456789":
			digits += ch
		else:
			break
	var tail := age_text.substr(digits.length()).strip_edges()
	var x := at.x + 22.0
	var age_base := at.y + BAND + AGE_H - 12.0
	if digits != "":
		var nf := P.num()
		var nfs := 118
		var nw := nf.get_string_size(digits, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x
		draw_set_transform(Vector2(x, age_base), -0.09)
		draw_string(nf, Vector2(6, 5), digits, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, Kit.accent)
		draw_string(nf, Vector2.ZERO, digits, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, P.PAPER_HI)
		draw_set_transform(Vector2.ZERO)
		x += nw + 14.0
	var room := r.end.x - 14.0 - x
	var tfs := P.FS_H
	while tfs > P.FS_CAPTION and P.face(tfs).get_string_size(tail, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x > room:
		tfs -= 2
	Kit.text(self, Vector2(x, age_base), tail, tfs, P.PAPER_HI, false, room, P.display())
	# 右上：白片上的钟点，歪一点；前面太阳 / 月亮
	var clock := P.clock(minute)
	var cr := Rect2(at + Vector2(r.size.x - 164.0, 8.0), Vector2(156.0, 52.0))
	Cut.slab(ci, cr, P.PAPER_HI, 10.0, 2.0)
	var night := minute >= 1110.0 or minute < 360.0
	Icons.draw(self, "moon" if night else "sun", cr.position + Vector2(28.0, 26.0), 15.0, Kit.accent)
	Kit.text(self, cr.position + Vector2(146.0, 39.0), clock, 36, P.INK, true, -1.0, P.num())
	# 钟点底下一行小字：节气 / 学期 · 年代 · 上学日
	var band := band_text(time_label, stage, tag)
	var bfs := P.FS_CAPTION
	while bfs > 18 and P.display().get_string_size(band, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs).x > room:
		bfs -= 1
	Kit.text(self, Vector2(r.end.x - 12.0, at.y + 90.0), band, bfs, P.hot(Kit.accent), true, maxf(room, 150.0), P.display())
	if needs.is_empty():
		return
	var y := at.y + BAND + AGE_H
	var pitch := (r.size.x - 34.0) / NEED_KEYS.size()
	for i in NEED_KEYS.size():
		_gauge(Rect2(Vector2(at.x + 14.0 + pitch * i, y + 10.0), Vector2(pitch - 10.0, NEEDS_H - 30.0)), NEED_KEYS[i])


## 一样需求：左头一个字，右边一条斜杠，满了就是一整条白；低了变梅红、抖、杠子上头写出还剩多少
func _gauge(r: Rect2, key: String) -> void:
	var v := clampf(float(_shown.get(key, 0.0)) / 100.0, 0.0, 1.0)
	var low := float(needs.get(key, 100.0)) < LOW
	var at := r.position
	if low:
		at.x += sin(_t * 26.0) * 2.4 * maxf(0.0, sin(_t * 2.6))
	var color := P.MEI_HOT if low else P.PAPER_HI
	var mid := at.y + r.size.y / 2.0
	var gw := Kit.text(self, Vector2(at.x, mid + 13.0), NEED_GLYPH[key], 34, color, false, -1.0, P.black())
	var bar := Rect2(at.x + gw + 10.0, mid - 9.0, r.size.x - gw - 12.0, 18.0)
	var ci := get_canvas_item()
	Cut.slab(ci, bar, Color(0.33, 0.31, 0.38), 8.0)
	if v > 0.03:
		Cut.slab(ci, Rect2(bar.position, Vector2(bar.size.x * v, bar.size.y)), P.MEI if low else P.PAPER_HI, 8.0)
	if low:
		Kit.text(self, Vector2(bar.end.x, bar.position.y - 5.0), str(int(round(v * 100.0))), P.FS_CAPTION, P.MEI_HOT, true, -1.0, P.num())


## 孩子的小牌：上一行名字、几岁（两口子共用的，右头两个叠着的小圆 +「两家的」），细线，下一行三项。
## 错位的色块是我的颜色；两家的孩子用两色叠印的那种深色
func _kid(f: Font, r: Rect2) -> void:
	var lift := sin(clampf(_kid_bump / 0.4, 0.0, 1.0) * PI) * 4.0
	r.position.y -= lift
	var at := r.position
	var shared := bool(kid.get("shared", false))
	Kit.draw_sheet(self, r, P.OVERLAP if shared else Kit.accent)
	var right_room := 0.0
	if shared:
		var mark := "两家的"
		var mw := f.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x
		Kit.text(self, Vector2(r.end.x - 16.0, at.y + 38.0), mark, P.FS_CAPTION, P.INK_MID, true)
		Kit.draw_pair(self, Vector2(r.end.x - 16.0 - mw - 22.0, at.y + 30.0), 8.0, 7.0)
		right_room = mw + 56.0
	var name := str(kid.get("name", "孩子"))
	var age := kid_age_text(int(kid.get("age", 0)))
	var nw := Kit.text(self, Vector2(at.x + 18.0, at.y + 40.0), name, P.FS_LABEL, P.INK, false, r.size.x - 130.0 - right_room)
	Kit.text(self, Vector2(at.x + 18.0 + nw + 14.0, at.y + 40.0), age, P.FS_CAPTION, P.INK_MID)
	Kit.hair(self, Vector2(at.x + 14, at.y + 54.0), Vector2(r.end.x - 14, at.y + 54.0))
	var stats: Dictionary = _kid_held if not _kid_held.is_empty() else _dict(kid.get("stats"))
	var pitch := (r.size.x - 36.0) / 3.0
	var keys := ["body", "mind", "charm"]
	var row := kid_points(stats)
	for i in 3:
		var x := at.x + 18.0 + pitch * i
		var lw := Kit.text(self, Vector2(x, at.y + 84.0), str(row[i][0]), P.FS_CAPTION, P.INK_MID)
		var hot: bool = keys[i] == _kid_hot and _kid_bump > 0.0
		Kit.text(self, Vector2(x + lw + 8.0, at.y + 84.0), str(row[i][1]), P.FS_LABEL, Kit.accent if hot else P.INK)


## 零花钱：一片白签，钢镚儿 + 几块
func _money(_f: Font, at: Vector2) -> float:
	var text := Money.held(_money_shown if _money_shown >= 0.0 else money)  # 成年以后是折子上的数，按年写（ui/money.gd）
	var w := P.display().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL + 2).x
	var r := Rect2(at, Vector2(w + 72, TAG_H))
	money_rect = r
	Cut.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, Color(0, 0, 0, 0), Vector2.ZERO, 3.0, 10.0)
	Icons.draw(self, "coin", at + Vector2(30, TAG_H / 2.0), 15.0, P.LAMP)
	Kit.text(self, at + Vector2(54, 33), text, P.FS_LABEL + 2, P.INK, false, -1.0, P.display())
	return r.size.x


## 主线的小签：左边一块墨印着「第几章」，右边是章名和今天的下一件事（没排上就只写章名）。
## 章末躲不过去的那一件，签头换成两色叠印的那种深色（P.OVERLAP，两个人的事；梅红是梅自己的颜色），一早就写明「今天傍晚，河边的长椅 · 到点一定会去」：
## 到了它那一段，人在哪儿都会被叫过去。先说好，玩家有准备，不是被拽过去的（人本来就在那儿就照常发生）
static func story_text(st: Dictionary) -> Array:
	var n := int(st.get("chapter", 0))
	var head := "第%s章" % (CHAPTER_NUM[n] if n > 0 and n < CHAPTER_NUM.size() else str(n))
	var next: Variant = st.get("next")
	var body := str(st.get("title", ""))
	if next is String and next != "":
		if bool(st.get("force", false)):
			body += " · 今天%s · 到点一定会去" % next
		else:
			body += " · 下一件事 " + next
	return [head, body]


func _story(_f: Font, at: Vector2, room: float) -> float:
	var parts := story_text(story)
	var force := bool(story.get("force", false))
	var hw := P.display().get_string_size(parts[0], HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL).x + 36.0
	var bw := minf(P.font().get_string_size(parts[1], HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x + 38.0, maxf(160.0, room - hw))
	var r := Rect2(at, Vector2(hw + bw, TAG_H))
	story_rect = r
	var ci := get_canvas_item()
	Cut.sheet(ci, r, P.INK, P.PAPER_HI, Color(0, 0, 0, 0), Vector2.ZERO, 2.5, 10.0)
	Cut.slab(ci, Rect2(at, Vector2(hw, TAG_H)), P.OVERLAP if force else Kit.accent, 10.0)
	Kit.text(self, at + Vector2(18, 32), parts[0], P.FS_LABEL, P.PAPER_HI, false, -1.0, P.display())
	Kit.text(self, at + Vector2(hw + 14, 31), parts[1], P.FS_CAPTION, P.PAPER_HI, false, bw - 30.0)
	return r.size.x


## 「对门」：黑片，左头压着两个圆（亲近决定叠多少），名字在 TA 颜色的一条上，大字是 TA 在做什么，小字补一句
func _them(_f: Font, r: Rect2) -> void:
	var at := r.position
	var ci := get_canvas_item()
	var color: Color = partner.get("color", P.MEI)
	var b := bond_rect()
	if partner.is_empty():
		Cut.sheet(ci, r, P.INK, P.PAPER_HI, Color(0, 0, 0, 0), Vector2.ZERO, 3.0, 12.0)
	else:
		Cut.fill(ci, PackedVector2Array([at + Vector2(6, -14), at + Vector2(r.size.x + 16, 8), at + Vector2(r.size.x + 18, r.size.y + 10), at + Vector2(-20, r.size.y + 6)]), color)
		Cut.sheet(ci, r, P.INK, P.PAPER_HI, Color(0, 0, 0, 0), Vector2.ZERO, 3.0, 14.0)
	var close := clampf(float(bond.get("close", 0)) / 100.0, 0.0, 1.0)
	var rad := 30.0
	var squeeze := sin(clampf(_bump / 0.45, 0.0, 1.0) * PI) * rad * 0.55
	var gap := lerpf(rad * 1.9, rad * 0.5, close) + sin(_t * 1.4) * 1.2 - squeeze
	var top := at.y
	draw_circle(Vector2(b.get_center().x - gap / 2.0, top + 48.0), rad + 4.0, P.PAPER_HI, true, -1.0, true)
	draw_circle(Vector2(b.get_center().x + gap / 2.0, top + 48.0), rad + 4.0, P.PAPER_HI, true, -1.0, true)
	Kit.draw_pair(self, Vector2(b.get_center().x, top + 48.0), rad, gap)
	for i in 2:
		var y := top + 112.0 + i * 30.0
		var num := str(int(bond.get("close" if i == 0 else "sync", 0)))
		var cx := b.get_center().x
		Kit.text(self, Vector2(cx + 6.0, y), "亲近" if i == 0 else "默契", P.FS_CAPTION, P.PAPER_HI if i == 0 else Color(0.72, 0.7, 0.76), true)
		Kit.text(self, Vector2(cx + 14.0, y + 1.0), num, P.FS_LABEL, P.PAPER_HI if i == 0 else Color(0.72, 0.7, 0.76), false, -1.0, P.num())
	if partner.is_empty():
		return
	var x := b.end.x + 14.0
	var room := r.end.x - x - 18.0
	# 名字：一条 TA 的颜色，从黑片里往右冲出去
	Cut.slab(ci, Rect2(Vector2(x - 6.0, at.y + 12.0), Vector2(room + 14.0, 42.0)), color, 10.0)
	Kit.text(self, Vector2(x + 8.0, at.y + 43.0), str(partner.get("name", "TA")), P.FS_LABEL + 4, P.PAPER_HI, false, room - 40.0, P.display())
	# 在线是一个实心的点；人不在、影子替着，是一个空圈
	var dot := Vector2(x + room - 10.0, at.y + 33.0)
	if bool(partner.get("online", false)):
		draw_circle(dot, 8.0, P.PAPER_HI, true, -1.0, true)
	else:
		draw_arc(dot, 7.0, 0, TAU, 16, P.PAPER_HI, 2.5, true)
	var big := str(partner.get("big", ""))
	var fs := 50
	while fs > P.FS_LABEL and P.display().get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 2
	Kit.text(self, Vector2(x, at.y + 106.0), big, fs, P.PAPER_HI, false, room, P.display())
	Kit.text(self, Vector2(x, at.y + 142.0), str(partner.get("small", "")), P.FS_CAPTION, Color(0.72, 0.7, 0.76), false, room)


## 对门不在画面里：贴着屏幕边一个 TA 颜色的圆，尖儿朝着 TA 的方向
func _pointer(_f: Font) -> void:
	var at: Vector2 = pointer.at
	var dir: Vector2 = pointer.dir
	var color: Color = pointer.get("color", P.MEI)
	var r := 30.0 + sin(_t * 2.4) * 1.5
	var tip := at + dir * (r + 22.0)
	var side := dir.orthogonal() * 15.0
	var base := at + dir * (r - 6.0)
	draw_colored_polygon(PackedVector2Array([tip + Vector2(3, 3), base + side + Vector2(3, 3), base - side + Vector2(3, 3)]), P.SHADE)
	draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), color)
	Cut.burst(get_canvas_item(), at, r + 18.0, r + 5.0, 9, P.INK, _t * 0.25, 2.0)
	draw_circle(at, r, color, true, -1.0, true)
	var ch := str(pointer.get("name", "TA")).left(1)
	var bf := P.black()
	var w := bf.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	draw_string(bf, at + Vector2(-w / 2.0, 12), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, P.PAPER_HI)
