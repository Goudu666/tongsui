extends Control
## 投胎的头一屏：两个人各站上五级台阶里的一级，盖章定死（规则在 server/src/birth.ts，设计见 docs/BIRTH.md）。
## 棋子一级一级跳，越跳越慢，停在哪级就是生在哪等人家；上头的相片跟着翻，停下来那张就是往后住的屋子
## （client/art/keyart/home_<图>.jpg，拍法见 tools/shots/homes.json）。能力值能重抽，这个不能，所以这儿一个按钮都没有：
## 点一下直接跳到停稳，停稳了再点一下翻过去，底下就是投胎页（roll_page.gd）。
## 只读快照 rolls[role].home（tier / rank / name / place / line / map）。每一世只放一回；旧服务器不发 home 就不放。

signal closed

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const PageBack := preload("res://scripts/ui/page_back.gd")

const RANKS := ["末等", "四等", "三等", "二等", "头等"]
const HOPS := 11              ## 一共跳几下
const LATE := 0.9             ## TA 的棋子晚多久动
const BASE_Y := 716.0         ## 台阶的底
const STEP := Vector2(56, 34)  ## 最矮一级多高、一级比一级高多少
const PIC_Y := 146.0
const HOMES := ["yard", "tongzi", "building", "compound", "villa"]  ## 各等人家住的那张图（翻相片用；停下来以服务器给的 map 为准）
const NUM := ["", "一", "两", "三", "四"]

var rows: Array = []          ## home_strip.gd 的 of()：[{ who, color, home }]，左边是我
var hold := Callable()        ## 还有别的卡盖在上面（头一回的「怎么玩」）：返回 true 就先不动
var gone := Callable()        ## 底下的投胎页已经翻走了（断线、退出）：返回 true 就跟着撤
var sound := Callable()       ## func(cue, db, pitch)
var _t := -0.35
var _walk: Array = []         ## 每个人的棋子依次站在哪几级
var _at: Array = []           ## 每一下几时起跳（最后多一个：停稳）
var _heard := [0, 0]
var _pics: Dictionary = {}    ## 图 id -> 相片
var _going := false


func setup(p_rows: Array) -> void:
	rows = p_rows
	var maps := HOMES.duplicate()
	for row in rows:
		_walk.append(walk(tier_of(row.home)))
		maps.append(str(row.home.get("map", "")))
	for id in maps:
		var pic := "res://art/keyart/home_%s.jpg" % id
		if not _pics.has(id) and ResourceLoader.exists(pic):
			_pics[id] = load(pic)
	_at = beats()


static func tier_of(home: Dictionary) -> int:
	return clampi(int(home.get("tier", 0)), 0, RANKS.size() - 1)


## 从停的那一级倒着走：到头就折回来，最后一格是 tier
static func walk(tier: int) -> Array:
	var out := [tier]
	var dir := 1 if tier < 2 else -1
	for i in HOPS:
		var next: int = out[-1] + dir
		if next < 0 or next >= RANKS.size():
			dir = -dir
			next = out[-1] + dir
		out.append(next)
	out.reverse()
	return out


## 每一下几时起跳：越跳越慢
static func beats() -> Array:
	var out := [0.0]
	for i in HOPS:
		out.append(float(out[-1]) + lerpf(0.09, 0.36, pow(float(i) / (HOPS - 1), 1.8)))
	return out


## 两个人隔着几等，最底下那一句
static func gap_line(mine: Dictionary, theirs: Dictionary) -> String:
	if str(mine.get("place", "")) == str(theirs.get("place", "")):
		return "同一栋楼，门对着门。"
	var gap := absi(tier_of(mine) - tier_of(theirs))
	return "差了%s等。同一座城，同一年生。" % NUM[gap] if gap > 0 else "同一座城，同一年生。"


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _start(i: int) -> float:
	return LATE * i


func _landed(i: int) -> float:
	return _t - _start(i) - float(_at[-1])


func settled() -> bool:
	return _landed(rows.size() - 1) > 0.9


func _gui_input(event: InputEvent) -> void:
	if not ((event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed)):
		return
	accept_event()
	if _t < 0.0 or _going:
		return
	if not settled():
		_t = maxf(_t, _start(rows.size() - 1) + float(_at[-1]) + 0.92)
		queue_redraw()
		return
	_going = true
	closed.emit()
	var tw := create_tween()
	tw.tween_property(self, "position:y", -size.y, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)


func _process(delta: float) -> void:
	if not _going and gone.is_valid() and gone.call():
		queue_free()
		return
	if hold.is_valid() and hold.call():
		return
	_t += minf(delta, 0.1)
	for i in rows.size():
		var n := _hop(i)
		if n > int(_heard[i]):
			_heard[i] = n
			if sound.is_valid():
				if n == HOPS:
					sound.call("stamp", -3.0, 1.0)
				else:
					sound.call("bead", -5.0, [0.8409, 1.0, 1.1225, 1.2599, 1.4983][int(_walk[i][n])])
	if _landed(rows.size() - 1) < 3.0:
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), P.PAPER)
	PageBack.grid(self, Rect2(Vector2.ZERO, size))
	var ci := get_canvas_item()
	var safe := Kit.safe_sides(self)
	var mid := size.x / 2.0
	var top := (size.y - 1080.0) / 2.0
	# 中缝：一道手画的墨线
	Paper.stroke(ci, PackedVector2Array([Vector2(mid, top + 60.0), Vector2(mid, top + 912.0)]), P.INK, 3.0, false, 2.0)
	var w := minf(mid - maxf(safe.x, safe.y) - 130.0, 760.0)
	for i in rows.size():
		var x := mid - 65.0 - w if i == 0 else mid + 65.0
		_half(i, Vector2(x, top), w)
	# 最底下：隔着几等；再底下告诉人这个改不了
	var a := clampf((_landed(rows.size() - 1) - 0.45) / 0.3, 0.0, 1.0)
	if a > 0.0 and rows.size() == 2:
		var line := gap_line(rows[0].home, rows[1].home)
		var f := P.serif()
		var tw := f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
		draw_string(f, Vector2(mid - tw / 2.0, top + 974.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(P.INK, a))
		var hint := "生在哪家定了就是定了，本事还能重抽。点一下接着投胎"
		var hw := P.font().get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL).x
		draw_string(P.font(), Vector2(mid - hw / 2.0, top + 1026.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, Color(P.INK_MID, a))


func _half(i: int, o: Vector2, w: float) -> void:
	var ci := get_canvas_item()
	var row: Dictionary = rows[i]
	var home: Dictionary = row.home
	var color: Color = row.color
	var tier := tier_of(home)
	var since := _landed(i)
	var df := P.display()
	var sf := P.serif()
	var who := str(row.who)
	# 谁
	var ww := df.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x + 36.0
	Paper.slab(ci, Rect2(o + Vector2(0, 58), Vector2(ww, 56)), color, 4.0)
	draw_string(df, o + Vector2(18, 100), who, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, P.PAPER_HI)
	draw_string(P.font(), o + Vector2(ww + 20.0, 98), "生在", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, P.INK_MID)
	# 相片：棋子跳到哪级就翻到哪等人家的屋子，停稳了上色
	var n := _hop(i)
	var id := str(home.get("map", "")) if since >= 0.0 else str(HOMES[int(_walk[i][n])])
	var settle := clampf(since / 0.25, 0.0, 1.0)
	_photo(id, Rect2(o + Vector2(0, PIC_Y), Vector2(w, w * 0.448)), settle, (0.008 if i == 0 else -0.008) * settle)
	# 五级台阶
	var sw := w / RANKS.size()
	for k in RANKS.size():
		var h := STEP.x + k * STEP.y
		var r := Rect2(o + Vector2(k * sw, BASE_Y - h), Vector2(sw + 3.0, h))
		var hot := since >= 0.0 and k == tier
		Paper.sheet(ci, r, color if hot else P.PAPER_HI, P.INK, Color(0, 0, 0, 0), Vector2.ZERO, 3.2, 2.0)
		var rw := sf.get_string_size(RANKS[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		draw_string(sf, Vector2(r.get_center().x - rw / 2.0, o.y + BASE_Y - 17.0), RANKS[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, P.PAPER_HI if hot else (P.INK_SOFT if since >= 0.0 else P.INK))
	# 棋子
	var pos := _token(i, o, sw)
	draw_circle(pos + Vector2(4, 5), 36.0, Color(P.INK, 0.25), true, -1.0, true)
	draw_circle(pos, 36.0, color, true, -1.0, true)
	Paper.ring(ci, pos, 36.0, P.INK, 3.4, i + 1.0)
	var ch := who.left(1)
	var cw := sf.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	draw_string(sf, pos + Vector2(-cw / 2.0, 14), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, P.PAPER_HI)
	if since < 0.0:
		return
	# 落稳了：什么人家、住哪儿、什么光景，一样跟一样出来
	var a := clampf(since / 0.2, 0.0, 1.0)
	var y := o.y + BASE_Y + 112.0
	var name := str(home.get("name", ""))
	var nw := sf.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 92).x
	Paper.marker(ci, Rect2(o.x, y - 12.0, nw * a, 21.0), Color(color, a), i + 2.0)
	draw_string(sf, Vector2(o.x, y + (1.0 - a) * 18.0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 92, Color(P.INK, a))
	var b := clampf((since - 0.18) / 0.25, 0.0, 1.0)
	draw_string(P.font(), Vector2(o.x + nw + 30.0, y - 50.0), "住", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(P.INK_MID, b))
	draw_string(df, Vector2(o.x + nw + 30.0, y - 4.0), str(home.get("place", "")), HORIZONTAL_ALIGNMENT_LEFT, w - nw - 180.0, 42, Color(P.INK, b))
	draw_string(P.font(), Vector2(o.x, y + 62.0), str(home.get("line", "")), HORIZONTAL_ALIGNMENT_LEFT, w, 32, Color(P.INK_MID, b))
	# 章
	var k := clampf((since - 0.3) / 0.13, 0.0, 1.0)
	if k > 0.0:
		var s := lerpf(2.2, 1.0, 1.0 - pow(1.0 - k, 3.0))
		draw_set_transform(Vector2(o.x + w - 70.0, y - 30.0), -0.16 + i * 0.1, Vector2(s, s))
		Paper.ring(ci, Vector2.ZERO, 62.0, Color(P.MEI, k * 0.92), 5.0, i + 2.0)
		for l in [[str(home.get("rank", RANKS[tier])), -5.0], ["定了", 36.0]]:
			var lw := sf.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 39).x
			draw_string(sf, Vector2(-lw / 2.0, l[1]), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 39, Color(P.MEI, k * 0.92))
		draw_set_transform(Vector2.ZERO)


## 第几下了（0 到 HOPS，HOPS 是停稳）
func _hop(i: int) -> int:
	var n := 0
	while n < HOPS and _t - _start(i) >= float(_at[n + 1]):
		n += 1
	return n


## 棋子这会儿在哪：在两级台阶之间跳一道弧
func _token(i: int, o: Vector2, sw: float) -> Vector2:
	var t := maxf(0.0, _t - _start(i))
	var n := _hop(i)
	var stand := func(k: int) -> Vector2: return o + Vector2((k + 0.5) * sw, BASE_Y - STEP.x - k * STEP.y - 39.0)
	var a: Vector2 = stand.call(int(_walk[i][n]))
	if n >= HOPS:
		return a
	var b: Vector2 = stand.call(int(_walk[i][n + 1]))
	var u := clampf((t - float(_at[n])) / (float(_at[n + 1]) - float(_at[n])), 0.0, 1.0)
	return a.lerp(b, u) - Vector2(0, sin(u * PI) * 34.0)


## 屋子的相片。还在翻的时候蒙一层纸（看得出是谁家，看不真），settle 到 1 是停稳了；那张图还没拍过相片的空着
func _photo(id: String, r: Rect2, settle: float, tilt: float) -> void:
	draw_set_transform(r.get_center(), tilt, Vector2.ONE * (1.0 + sin(settle * PI) * 0.03))
	var o := Rect2(-r.size / 2.0, r.size)
	Paper.sheet(get_canvas_item(), o, P.PAPER_HI, P.INK, Color(P.INK, 0.2), Vector2(6, 7), 2.8, 3.0)
	var pic := o.grow(-12.0)
	var tex: Texture2D = _pics.get(id)
	if tex == null and settle <= 0.0:  # 翻得飞快的时候，没拍过的那家拿老楼那张顶一下，别闪白
		tex = _pics.get("building")
	if tex != null:
		var ts := Vector2(tex.get_size())
		var sw := minf(ts.x, ts.y * pic.size.x / pic.size.y)
		var sh := sw * pic.size.y / pic.size.x
		draw_texture_rect_region(tex, pic, Rect2((ts.x - sw) / 2.0, (ts.y - sh) / 2.0, sw, sh))
		if settle < 1.0:
			draw_rect(pic, Color(P.PAPER, 0.55 * (1.0 - settle)))
	else:
		draw_rect(pic, P.PAPER_DARK)
	draw_rect(pic, Color(P.INK, 0.8), false, 1.8)
	draw_set_transform(Vector2.ZERO)
	Paper.tape(self, Vector2(r.get_center().x, r.position.y + 2.0), 120.0)
