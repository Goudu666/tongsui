extends Control
## 投胎「推门」进去以后看见的（birth_page.gd 摆拍子，这儿只管画）：
##   look(i)   一家一家看：三眼近的（client/art/keyart/birth_<图>_1~3.jpg，话在 content/birth.yaml 的 shots），再退出来看整间，盖章
##   both()    两家并排：中间一道墙，亮的那家的光漏到另一家地上；底下写隔着几等
## 头等有自己的一套：切得快、金字、红纸金箔一天一地。别的四等切得慢，字是墨的，各有各的光。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const PageBack := preload("res://scripts/ui/page_back.gd")

const RANKS := ["末等", "四等", "三等", "二等", "头等"]
## 门缝里的光，一等一个颜色；也是这家整屏字底下那一笔的颜色
const TINT := [Color("#c8743a"), Color("#d98a46"), Color("#ffb45e"), Color("#fff0cf"), Color("#ffc436")]
const FOIL := [Color("#ffd65a"), Color("#ffb62e"), Color("#fff0b0"), Color("#d8332f"), Color("#b3202c")]
const NUM := ["", "一", "两", "三", "四"]

var rows: Array = []
var mode := ""            ## "" 不画 / look / both
var who := 0              ## look：看谁家
var t := 0.0              ## 这一段走了多久
var quick := false        ## 不是头一世：三眼只看一眼
var cues: Array = []      ## 这一帧该响的声音 [名字, 音量, 音高]，birth_page 拿走
var shake := 0.0
var _pics: Dictionary = {}
var _shot := -1
var _slam := false


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


static func tier_of(home: Dictionary) -> int:
	return clampi(int(home.get("tier", 0)), 0, RANKS.size() - 1)


## 两个人隔着几等，最底下那一句
static func gap_line(mine: Dictionary, theirs: Dictionary) -> String:
	if str(mine.get("place", "")) == str(theirs.get("place", "")):
		return "同一栋楼，门对着门。"
	var gap := absi(tier_of(mine) - tier_of(theirs))
	return "差了%s等。同一座城，同一年生。" % NUM[gap] if gap > 0 else "同一座城，同一年生。"


func load_pics() -> void:
	for row in rows:
		var id := str(row.home.get("map", ""))
		for k in 4:
			var path := "res://art/keyart/birth_%s_%d.jpg" % [id, k]
			if not _pics.has("%s%d" % [id, k]) and ResourceLoader.exists(path):
				_pics["%s%d" % [id, k]] = load(path)


## 每一眼看多久，最后一个是整间屋
func beats(i: int) -> Array:
	var top := tier_of(rows[i].home) == RANKS.size() - 1
	if quick:
		return [0.55, 2.1] if top else [2.0]
	return [0.72, 0.72, 0.72, 3.0] if top else [1.15, 1.15, 2.5]


func length(i: int) -> float:
	var sum := 0.0
	for b in beats(i):
		sum += float(b)
	return sum


func look(i: int) -> void:
	mode = "look"
	who = i
	t = 0.0
	_shot = -1
	_slam = false


## 点一下：还在三眼里就跳到整间屋；章盖稳了再点才算看完（返回 true）。正推着门的手点快了，也跳不过「富贵」那两个字
func tap() -> bool:
	var at := _cut_at()
	var last := beats(who).size() - 1
	if int(at[0]) < last:
		t = length(who) - float(beats(who)[last])
		return false
	return float(at[1]) > 0.9


func both() -> void:
	mode = "both"
	t = 0.0
	_slam = false


func step(delta: float) -> void:
	if mode == "":
		return
	t += delta
	shake = maxf(0.0, shake - delta * 3.4)
	if mode == "look":
		var at := _cut_at()
		var top := tier_of(rows[who].home) == RANKS.size() - 1
		if at[0] != _shot:
			_shot = at[0]
			if _shot < beats(who).size() - 1:
				cues.append(["gate_beat", 0.0 if top else -7.0, 1.0 + 0.0595 * 2.0 * _shot if top else 0.8])
				shake = 0.35 if top else 0.0
		if not _slam and _shot == beats(who).size() - 1 and float(at[1]) > 0.42:
			_slam = true
			cues.append(["gate_top" if top else "seal", 0.0 if top else -3.0, 1.0])
			shake = 1.0 if top else 0.3
	elif not _slam and t > 0.55:
		_slam = true
		cues.append(["stamp", -3.0, 1.0])
	queue_redraw()


## [第几眼, 这一眼看了多久, 这一眼一共多久]
func _cut_at() -> Array:
	var left := t
	var bs := beats(who)
	for k in bs.size():
		if left < float(bs[k]) or k == bs.size() - 1:
			return [k, left, float(bs[k])]
		left -= float(bs[k])
	return [0, 0.0, 1.0]


func _draw() -> void:
	if mode == "look":
		_draw_look()
	elif mode == "both":
		_draw_both()


# ---------------------------------------------------------------- 一家一家看

func _draw_look() -> void:
	var row: Dictionary = rows[who]
	var home: Dictionary = row.home
	var tier := tier_of(home)
	var top := tier == RANKS.size() - 1
	var at := _cut_at()
	var last: bool = at[0] == beats(who).size() - 1
	var u := clampf(float(at[1]) / float(at[2]), 0.0, 1.0)
	var jig := Vector2(sin(t * 91.0), cos(t * 77.0)) * 14.0 * shake * shake
	# 相片铺满：头等是猛地推上去再稳住，别家慢慢往里走
	var id := "%s%d" % [home.get("map", ""), 0 if last else int(at[0]) + 1]
	var z := 1.03 + 0.17 * exp(-float(at[1]) * 9.0) + 0.03 * u if top else 1.03 + 0.05 * u
	draw_rect(Rect2(Vector2.ZERO, size), P.INK)
	_cover(_pics.get(id), Rect2(jig, size), z, Vector2(0.5, 0.5))
	var ci := get_canvas_item()
	var safe := Kit.safe_sides(self)
	var x := maxf(safe.x, 0.0) + 110.0
	if not last:
		# 一眼一句：一张纸条拍在左下
		var lines: Array = home.get("shots", [])
		if int(at[0]) < lines.size():
			var line := str(lines[at[0]])
			var f := P.display()
			var w := f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x + 76.0
			var k := _back(clampf(float(at[1]) / 0.16, 0.0, 1.0))
			var r := Rect2(Vector2(x - (1.0 - k) * 220.0, size.y - 212.0), Vector2(w, 100.0))
			Paper.sheet(ci, r, P.PAPER_HI, P.INK, TINT[tier].darkened(0.1), Vector2(9, 10), 3.0, float(at[0]))
			draw_string(f, r.position + Vector2(38, 68), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 50, P.INK)
	else:
		_title(Vector2(x, 0.0), row, tier, float(at[1]), top)
	if float(at[1]) < 0.12:  # 切的那一下闪一闪
		draw_rect(Rect2(Vector2.ZERO, size), Color(TINT[tier].lerp(Color.WHITE, 0.6), (0.8 if top else 0.35) * (1.0 - float(at[1]) / 0.12)))
	if top:
		_foil(minf(1.0, t * 0.5) if last else 0.3)


## 整间屋上头砸下来的字
func _title(o: Vector2, row: Dictionary, tier: int, s: float, top: bool) -> void:
	var ci := get_canvas_item()
	var home: Dictionary = row.home
	# 底下压一层墨，字才看得清
	var a0 := clampf(s / 0.3, 0.0, 1.0)
	var top_y := size.y * 0.44
	draw_polygon(PackedVector2Array([Vector2(0, top_y), Vector2(size.x, top_y), size, Vector2(0, size.y)]),
		PackedColorArray([Color(P.INK, 0.0), Color(P.INK, 0.0), Color(P.INK, a0 * 0.94), Color(P.INK, a0 * 0.94)]))
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x * 0.62, 0), Vector2(size.x * 0.62, size.y), Vector2(0, size.y)]),
		PackedColorArray([Color(P.INK, 0.0), Color(P.INK, 0.0), Color(P.INK, 0.0), Color(P.INK, a0 * 0.9)]))
	var df := P.display()
	var sf := P.serif()
	var y := size.y - 250.0
	var name := str(home.get("name", ""))
	var fs := 268 if top else 196
	var k := clampf((s - 0.26) / 0.16, 0.0, 1.0)
	var nw := sf.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if k > 0.0:
		var z := lerpf(2.1 if top else 1.25, 1.0, 1.0 - pow(1.0 - k, 3.0))
		draw_set_transform(o + Vector2(nw / 2.0, y - fs * 0.36), 0.0, Vector2(z, z))
		var p := Vector2(-nw / 2.0, fs * 0.36)
		if top:
			draw_string_outline(sf, p + Vector2(9, 12), name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 26, Color(P.INK, k))
			draw_string_outline(sf, p, name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 22, Color("#7d1420", k))
			draw_string(sf, p, name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#ffcf4a", k))
			# 金字上扫过一道亮
			var glint := clampf((s - 0.75) / 0.5, 0.0, 1.0)
			if glint > 0.0 and glint < 1.0:
				draw_string(sf, p, name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 0.9, sin(glint * PI) * 0.75))
		else:
			draw_string_outline(sf, p + Vector2(5, 7), name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 14, Color(P.INK, k))
			draw_string(sf, p, name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(P.PAPER_HI, k))
		draw_set_transform(Vector2.ZERO)
	# 谁、哪一家
	var b := clampf((s - 0.5) / 0.22, 0.0, 1.0)
	var who_ := str(row.who)
	var ww := df.get_string_size(who_, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x + 40.0
	var hy := y - fs * 0.92 - 78.0
	Paper.slab(ci, Rect2(o + Vector2(-(1.0 - b) * 60.0, hy), Vector2(ww, 64)), Color(row.color, b), 4.0)
	draw_string(df, o + Vector2(20.0 - (1.0 - b) * 60.0, hy + 48.0), who_, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(P.PAPER_HI, b))
	draw_string_outline(df, o + Vector2(ww + 24.0, hy + 47.0), "生在 " + _fam(row), HORIZONTAL_ALIGNMENT_LEFT, -1, 40, 12, Color(P.INK, b))
	draw_string(df, o + Vector2(ww + 24.0, hy + 47.0), "生在 " + _fam(row), HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(P.PAPER_HI, b))
	draw_string(df, o + Vector2(4, y + 92.0), str(home.get("place", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 52, Color(TINT[tier] if top else P.PAPER_HI, b))
	var pw := df.get_string_size(str(home.get("place", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 52).x
	draw_string(P.font(), o + Vector2(pw + 36.0, y + 90.0), str(home.get("line", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(P.PAPER, b * 0.92))
	# 章
	var q := clampf((s - 0.42) / 0.13, 0.0, 1.0)
	if q > 0.0:
		_seal(o + Vector2(nw + 128.0, y - fs * 0.32), str(home.get("rank", RANKS[tier])), 92.0 if top else 74.0, q, -0.14, Color("#d2283a"), true)


func _seal(c: Vector2, rank: String, r: float, q: float, tilt: float, col: Color, solid := false) -> void:
	var ci := get_canvas_item()
	var z := lerpf(2.4, 1.0, 1.0 - pow(1.0 - q, 3.0))
	var sf := P.serif()
	var fs := int(r * 0.63)
	draw_set_transform(c, tilt, Vector2(z, z))
	var ink := Color(col, q * 0.95)
	if solid:  # 压在相片上的：实心红印，字是纸白的
		draw_circle(Vector2.ZERO, r * 1.06, ink, true, -1.0, true)
		ink = Color(P.PAPER_HI, q)
		Paper.ring(ci, Vector2.ZERO, r * 0.9, ink, r * 0.045, 2.0)
	else:
		Paper.ring(ci, Vector2.ZERO, r, ink, r * 0.08, 2.0)
	for l in [[rank, -r * 0.08], ["定了", r * 0.58]]:
		var lw := sf.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(sf, Vector2(-lw / 2.0, l[1]), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	draw_set_transform(Vector2.ZERO)


## 红纸屑和金箔：从上头撒下来，打着转，位置只跟时间走
func _foil(k: float, r := Rect2()) -> void:
	if r.size.x <= 0.0:
		r = Rect2(Vector2.ZERO, size)
	var n := int(150.0 * k * r.size.x / 1920.0)
	for i in n:
		var h := fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
		var h2 := fposmod(sin(i * 78.233) * 12543.123, 1.0)
		var v := 190.0 + 260.0 * h2
		var y := fposmod(h * 1400.0 + t * v, r.size.y + 160.0) - 80.0
		if y > t * v * 1.6 + 200.0 * h:  # 头几下是从上沿下来的，不是一上来就满天
			continue
		var x := h2 * r.size.x + sin(t * (1.2 + h) + i) * 46.0
		var turn := t * (3.0 + 5.0 * h) + i
		var w := (9.0 + 13.0 * h2) * absf(cos(turn)) + 1.5
		var c: Color = FOIL[i % FOIL.size()]
		if absf(cos(turn)) > 0.9 and i % 5 < 3:
			c = c.lightened(0.5)
		draw_set_transform(r.position + Vector2(clampf(x, 0.0, r.size.x), clampf(y, 0.0, r.size.y)), turn * 0.4)
		draw_rect(Rect2(-w / 2.0, -8.0, w, 9.0 + 9.0 * h), c)
	draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- 两家并排

func _draw_both() -> void:
	var ci := get_canvas_item()
	draw_rect(Rect2(Vector2.ZERO, size), P.PAPER)
	PageBack.grid(self, Rect2(Vector2.ZERO, size))
	var safe := Kit.safe_sides(self)
	var mid := size.x / 2.0
	var top := (size.y - 1080.0) / 2.0
	var low := 0.0 if rows.any(func(r: Dictionary) -> bool: return not (r.home.get("perks", []) as Array).is_empty()) else 44.0  # 没有「有什么招」那三行，整块往下落一点
	var w := minf(mid - maxf(safe.x, safe.y) - 116.0, 790.0)
	for i in rows.size():
		_half(i, Vector2(mid - 52.0 - w if i == 0 else mid + 52.0, top + low), w)
	# 亮的那家的光，从墙那边漏过来
	if rows.size() == 2:
		var d := tier_of(rows[0].home) - tier_of(rows[1].home)
		if d != 0:
			var side := 1.0 if d > 0 else -1.0  # 左边亮就往右漏
			var col: Color = TINT[maxi(tier_of(rows[0].home), tier_of(rows[1].home))]
			var a := 0.05 * absf(d) * clampf((t - 0.5) / 0.6, 0.0, 1.0)
			var reach := 90.0 + 70.0 * absf(d)
			var y0 := top + low + 118.0
			var y1 := top + low + 118.0 + w * 0.5625
			var x := mid + side * 52.0
			draw_polygon(PackedVector2Array([Vector2(x, y0 + 60.0), Vector2(x + side * reach, y0 + 130.0), Vector2(x + side * reach * 1.5, y1), Vector2(x, y1)]),
				PackedColorArray([Color(col, a * 1.6), Color(col, 0.0), Color(col, 0.0), Color(col, a * 2.4)]))
	Paper.stroke(ci, PackedVector2Array([Vector2(mid, top + 50.0), Vector2(mid, top + 908.0)]), P.INK, 7.0, false, 2.0)
	var a := clampf((t - 0.7) / 0.3, 0.0, 1.0)
	if a > 0.0 and rows.size() == 2:
		var line := gap_line(rows[0].home, rows[1].home)
		var f := P.serif()
		var tw := f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x
		draw_string(f, Vector2(mid - tw / 2.0, top + 976.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 48, Color(P.INK, a))
		var hint := "生在哪家定了就是定了，本事还能重抽。点一下接着投胎"
		var hw := P.font().get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL).x
		draw_string(P.font(), Vector2(mid - hw / 2.0, top + 1028.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, Color(P.INK_MID, a))


func _half(i: int, o: Vector2, w: float) -> void:
	var ci := get_canvas_item()
	var row: Dictionary = rows[i]
	var home: Dictionary = row.home
	var color: Color = row.color
	var tier := tier_of(home)
	var top := tier == RANKS.size() - 1
	var df := P.display()
	var sf := P.serif()
	var who_ := str(row.who)
	var ww := df.get_string_size(who_, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x + 36.0
	Paper.slab(ci, Rect2(o + Vector2(0, 42), Vector2(ww, 56)), color, 4.0)
	draw_string(df, o + Vector2(18, 84), who_, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, P.PAPER_HI)
	draw_string(df, o + Vector2(ww + 20.0, 83), "生在 " + _fam(row), HORIZONTAL_ALIGNMENT_LEFT, w - ww - 30.0, 34, P.INK)
	# 相片
	var h := w * 0.5625
	var slide := (1.0 - _back(clampf(t / 0.34, 0.0, 1.0))) * (-90.0 if i == 0 else 90.0)
	var r := Rect2(o + Vector2(slide, 118), Vector2(w, h))
	Paper.sheet(ci, r, P.PAPER_HI, P.INK, TINT[tier] if top else Color(P.INK, 0.2), Vector2(9, 10) if top else Vector2(6, 7), 3.0, 3.0 + i)
	_cover(_pics.get("%s0" % home.get("map", "")), r.grow(-11.0), 1.0 + 0.02 * minf(t, 6.0) / 6.0, Vector2(0.5, 0.5))
	draw_rect(r.grow(-11.0), Color(P.INK, 0.8), false, 1.8)
	if top:
		_foil(0.7, r.grow(-11.0))
	# 什么人家、住哪儿
	var a := clampf((t - 0.25) / 0.2, 0.0, 1.0)
	var y := o.y + 118.0 + h + 104.0
	var name := str(home.get("name", ""))
	var nw := sf.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 92).x
	Paper.marker(ci, Rect2(o.x, y - 12.0, nw * a, 21.0), Color(P.LAMP if top else color, a), i + 2.0)
	draw_string(sf, Vector2(o.x, y), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 92, Color(P.INK, a))
	draw_string(P.font(), Vector2(o.x + nw + 30.0, y - 50.0), "住", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(P.INK_MID, a))
	draw_string(df, Vector2(o.x + nw + 30.0, y - 4.0), str(home.get("place", "")), HORIZONTAL_ALIGNMENT_LEFT, w - nw - 190.0, 42, Color(P.INK, a))
	var q := clampf((t - 0.45) / 0.13, 0.0, 1.0)
	if q > 0.0:
		_seal(Vector2(o.x + w - 74.0, y - 32.0), str(home.get("rank", RANKS[tier])), 62.0, q, -0.16 + i * 0.1, P.MEI)
	# 这家有什么招：三样，投胎的时候就告诉你（content/birth.yaml 的 perks）
	var perks: Array = home.get("perks", [])
	if perks.is_empty():
		draw_string(P.font(), Vector2(o.x, y + 60.0), str(home.get("line", "")), HORIZONTAL_ALIGNMENT_LEFT, w, 32, Color(P.INK_MID, a))
	for k in mini(3, perks.size()):
		var b := clampf((t - 0.7 - k * 0.14) / 0.2, 0.0, 1.0)
		var py := y + 40.0 + k * 50.0
		var nm := str(perks[k].get("name", ""))
		var tw := df.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 26.0
		Paper.slab(ci, Rect2(Vector2(o.x, py - 6.0), Vector2(tw, 41)), Color(P.INK, b), 3.0)
		draw_string(df, Vector2(o.x + 13.0, py + 25.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(P.LAMP if top else P.PAPER_HI, b))
		draw_string(P.font(), Vector2(o.x + tw + 16.0, py + 25.0), str(perks[k].get("text", "")), HORIZONTAL_ALIGNMENT_LEFT, w - tw - 16.0, 28, Color(P.INK_MID, b))


# ---------------------------------------------------------------- 小零件

## 哪一户；老服务器、出图时没有就说住处
static func _fam(row: Dictionary) -> String:
	var fam := str(row.get("fam", ""))
	return fam if fam != "" else str(row.home.get("place", ""))


static func _back(u: float) -> float:
	var v := u - 1.0
	return 1.0 + v * v * (2.4 * v + 1.4)


## 相片铺满一块，zoom 是再放大几倍
func _cover(tex: Texture2D, r: Rect2, zoom: float, at: Vector2) -> void:
	if tex == null:
		draw_rect(r, P.PAPER_DARK)
		return
	var ts := Vector2(tex.get_size())
	var sw := minf(ts.x, ts.y * r.size.x / r.size.y) / zoom
	var sh := sw * r.size.y / r.size.x
	draw_texture_rect_region(tex, r, Rect2((ts.x - sw) * at.x, (ts.y - sh) * at.y, sw, sh))
