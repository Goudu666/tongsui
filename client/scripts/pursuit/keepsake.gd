extends Control
## 几十年后又碰上的那一件，摆在事情的卡上：画是当年画的那一张（paint_card.gd），书是那本书的书皮，诗和文章是一页稿纸，歌是一页谱子；
## 卷子上有红笔的分数，奖状镶着红边（念书的，content/pursuits/study.yaml 的 tag）；
## 老对手是一页记分的账，两行「正」字（server/src/sport_back.ts），赢过的那一场是一张自己写的条子。
## 隔的年头越多越旧：颜色退了，角卷了，留着水印。服务器在事情里带 piece（server/src/pursuit_work.ts 的 workPiece），没带就不摆。
##
##   Keepsake.beside(卡身子, 标题, 字号, 正文, piece, 现在几岁)   左边标题和正文、右边那一件
##   Keepsake.cover(piece, 几岁)                       只要那一件（做成一本书的那张小卡也用）

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const PAINT_ART := "res://scripts/pursuit/paint_art.gd"

const BOOK := Vector2(214, 292)
const LEAF := Vector2(232, 292)
const PIC := Vector2(400, 300)      ## 画最宽、最高
const COVERS := [Color("#2F7F78"), Color("#B8434F"), Color("#C98F2B"), Color("#4A5D86"), Color("#6B4A6E"), Color("#5E7A4B")]
const FADED := Color("#CDBFA3")
const TALLY_MAX := 25     ## 一行画得下五个「正」
const RULE := Color(0.72, 0.30, 0.28, 0.30)
const WORDS := {"河边": "tide", "码头": "tide", "桥": "across", "站台": "car", "电车": "car", "停电": "tiger", "半夜": "night", "电影院": "night", "钟": "clock", "晌午": "clock", "月圆": "sky", "楼顶": "sky",
	"楼梯": "floors", "邮": "rivermail", "传达室": "rivermail", "锅炉": "home", "早点": "home", "搪瓷缸": "home", "椅": "wood", "公园": "tree", "开春": "tree", "菜市场": "sand", "粮店": "sand", "后门": "tongsui", "胡同": "ustwo", "雪": "slow", "布鞋": "slow"}
const PAST := 60   ## 上辈子的那本，旧成什么样
const BOOKS := ["book", "mybook", "picturebook", "copybook", "draft", "novel", "thick", "strip", "manual", "given", "notebook"]

var piece: Dictionary
var years := 0
var _seed := 0


## 一行：左边标题和正文，右边那一件（标题也收进左边，卡才不会高出屏幕）
static func beside(body: Container, title: String, fs: int, text: String, p: Dictionary, age: int) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", P.SP_M)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	Kit.title(col, title, fs)
	Kit.label(col, text, P.FS_BODY + 2, P.INK)
	row.add_child(cover(p, age))


static func cover(p: Dictionary, age: int) -> Control:
	if str(p.get("p", "")) in ["paint", "ink"] and ResourceLoader.exists(PAINT_ART):
		var box := Control.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var hung: Control = load(PAINT_ART).show_on(box, p)
		var full := hung.get_combined_minimum_size()
		hung.size = full
		var k := minf(PIC.x / full.x, PIC.y / full.y)
		hung.scale = Vector2(k, k)
		box.custom_minimum_size = full * k
		box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return box
	return (load("res://scripts/pursuit/keepsake.gd") as GDScript).new(p, age)


func _init(p: Dictionary, age: int) -> void:
	piece = p
	years = PAST if p.has("life") else maxi(0, age - int(p.get("age", age)))
	_seed = absi(hash(str(p.get("title", "")) + str(p.get("m", ""))))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = (BOOK if is_book() else LEAF) + Vector2(26, 26)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER


## 当场起的名字自己带着书名号，印在书皮上就不要了
func _title() -> String:
	var t := str(piece.get("title", ""))
	return t.substr(1, t.length() - 2) if t.begins_with("《") and t.ends_with("》") else t


func is_book() -> bool:
	return str(piece.get("tag", "")) in BOOKS


## 旧到什么份上，0~1
func worn() -> float:
	return clampf(years / 45.0, 0.0, 1.0)


func _draw() -> void:
	var s := BOOK if is_book() else LEAF
	var tilt := deg_to_rad(-3.0 + float(_seed % 7))
	draw_set_transform(size / 2.0, tilt, Vector2.ONE)
	if is_book():
		_book(Rect2(-s / 2.0, s))
	else:
		_leaf(Rect2(-s / 2.0, s))
	draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- 书

func _book(r: Rect2) -> void:
	var ci := get_canvas_item()
	var ink := P.INK.lerp(P.INK_MID, worn() * 0.7)
	var face: Color = (COVERS[_seed % COVERS.size()] as Color).lerp(FADED, worn() * 0.55)
	# 夹着的那半张纸，从书口上露出来一截
	if years >= 40:
		draw_colored_polygon(PackedVector2Array([Vector2(12, r.position.y - 16), Vector2(52, r.position.y - 20), Vector2(56, r.position.y + 20), Vector2(14, r.position.y + 20)]), P.PAPER_HI)
		draw_line(Vector2(18, r.position.y - 9), Vector2(46, r.position.y - 11), P.INK_SOFT, 2.0, true)
	# 书页：右边、底下各露一条
	var pages := Rect2(r.position + Vector2(6, 6), r.size)
	draw_rect(pages, P.PAPER_DARK.lerp(FADED, worn()))
	for i in 3:
		draw_line(Vector2(r.end.x + 1.5 + i * 1.6, r.position.y + 10), Vector2(r.end.x + 1.5 + i * 1.6, r.end.y + 4), Color(P.INK, 0.16), 1.0)
	Paper.sheet(ci, r, face, ink, Color(0, 0, 0, 0), Vector2.ZERO, 3.0, 4.0)
	draw_rect(Rect2(r.position + Vector2(3, 3), Vector2(17, r.size.y - 6)), Color(P.INK, 0.20))
	draw_line(r.position + Vector2(27, 5), Vector2(r.position.x + 27, r.end.y - 5), Color(P.PAPER_HI, 0.22), 1.5)
	# 书名竖着写在一条白签上，图印在右边底下
	var name := _title()
	var chars := name.replace("，", " ").replace("、", " ")
	var n := chars.length()
	var fs := clampi(int((r.size.y - 62.0) / (maxi(n, 5) * 1.12)), 20, 38)
	var step := fs * 1.12
	var slip := Rect2(r.position + Vector2(38, 20), Vector2(fs + 20.0, step * n + 20.0))
	draw_rect(slip, P.PAPER_HI.lerp(FADED, worn() * 0.4))
	draw_rect(slip, ink, false, 1.5)
	var f := P.serif()
	for i in n:
		draw_string(f, slip.position + Vector2(10, 8 + step * i + f.get_ascent(fs) * 0.92), chars[i], HORIZONTAL_ALIGNMENT_CENTER, fs, fs, ink)
	var room := Rect2(Vector2(slip.end.x + 12, r.end.y - 122), Vector2(r.end.x - slip.end.x - 24, 104))
	_mark(room.get_center(), minf(room.size.x, room.size.y) / 100.0, P.PAPER_HI.lerp(FADED, worn() * 0.3), face.darkened(0.35))
	_wear(r, ink)


## 年头留下的：折角、茶杯印、几道白印子
func _wear(r: Rect2, ink: Color) -> void:
	if years >= 8:
		var c := Vector2(r.end.x, r.position.y)
		var d := 16.0 + worn() * 16.0
		draw_colored_polygon(PackedVector2Array([c + Vector2(-d, -1), c + Vector2(1, -1), c + Vector2(1, d)]), P.PAPER)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-d, 0), c + Vector2(0, d), c + Vector2(-d * 0.92, d * 0.86)]), P.PAPER_DARK.lerp(FADED, worn()))
		draw_line(c + Vector2(-d, 0), c + Vector2(0, d), ink, 1.6, true)
	if years >= 20:
		var at := r.position + Vector2(r.size.x * 0.66, r.size.y * 0.34)
		draw_arc(at, 34.0, 0.4, 5.6, 40, Color(0.42, 0.28, 0.12, 0.20), 5.0, true)
	for i in int(worn() * 7.0):
		var y := r.position.y + 24.0 + float((_seed / (i + 3)) % int(r.size.y - 50.0))
		var x := r.position.x + 4.0 + (r.size.x - 40.0 if i % 2 else 0.0)
		draw_line(Vector2(x, y), Vector2(x + 14.0 + i * 3.0, y + 5.0), Color(P.PAPER_HI, 0.35), 2.0, true)


## 印哪个图。写死的书各有各的；名字当场起的（content/pursuits/vary.yaml）看名字里有哪个词
func _motif() -> String:
	var m := str(piece.get("m", ""))
	if m.begins_with("v_"):
		for word: String in WORDS:
			if word in _title():
				return WORDS[word]
	return m


## 书皮上那个小图：认得的书各有各的，不认得的印一枚圆章。k 是一百像素见方缩到多大
func _mark(at: Vector2, k: float, a: Color, b: Color) -> void:
	var v := func(x: float, y: float) -> Vector2: return at + Vector2(x, y) * k
	var line := func(x0: float, y0: float, x1: float, y1: float, c: Color, w := 5.0) -> void: draw_line(v.call(x0, y0), v.call(x1, y1), c, w * k, true)
	var dot := func(x: float, y: float, rad: float, c: Color) -> void: draw_circle(v.call(x, y), rad * k, c, true, -1.0, true)
	var bar := func(x: float, y: float, w: float, h: float, c: Color) -> void: draw_rect(Rect2(v.call(x, y), Vector2(w, h) * k), c)
	match _motif():
		"lamp":  # 灯塔
			draw_colored_polygon(PackedVector2Array([v.call(-12, -18), v.call(12, -18), v.call(20, 44), v.call(-20, 44)]), a)
			bar.call(-15, 0, 30, 9, b)
			bar.call(-10, -34, 20, 16, a)
			draw_colored_polygon(PackedVector2Array([v.call(14, -30), v.call(50, -44), v.call(50, -12)]), Color(P.LAMP, 0.9))
		"sleuth":  # 三块饼，中午剩了两块
			dot.call(-26, 10, 20, a); dot.call(24, 10, 20, a)
			draw_arc(v.call(0, -28), 19.0 * k, 0, TAU, 24, a, 3.0 * k, true)
		"home":  # 一口锅
			bar.call(-34, 0, 68, 30, a); bar.call(-46, 4, 12, 7, a); bar.call(34, 4, 12, 7, a)
			bar.call(-38, -8, 76, 6, a); dot.call(0, -14, 6, a)
		"sky":  # 勺子
			var pts := [[-46, -20], [-26, -26], [-8, -16], [10, -10], [14, 12], [40, 14], [44, -8]]
			for i in pts.size():
				if i > 0: line.call(pts[i - 1][0], pts[i - 1][1], pts[i][0], pts[i][1], Color(a, 0.5), 2.0)
				dot.call(pts[i][0], pts[i][1], 5.5, a)
			line.call(44, -8, 14, 12, Color(a, 0.0), 1.0)
		"wood":  # 头一把椅子
			line.call(-22, -44, -22, 44, a, 7); line.call(-22, 0, 26, 0, a, 8); line.call(26, 0, 26, 38, a, 7); line.call(-22, -30, 4, -30, a, 5)
		"tree":  # 一棵树
			line.call(0, 44, 0, -6, a, 8); dot.call(0, -22, 26, a); dot.call(-20, -6, 16, a); dot.call(20, -6, 16, a)
		"tide", "across":  # 水
			for j in 3:
				for i in 4:
					draw_arc(v.call(-36 + i * 24, -18 + j * 22), 12.0 * k, 0.2, PI - 0.2, 12, a, 4.5 * k, true)
			if _motif() == "across": line.call(-48, -34, 48, -34, a, 6)
		"car":  # 八号车厢
			bar.call(-46, -24, 92, 42, a)
			for i in 4: bar.call(-38 + i * 21, -14, 13, 14, b if i != 1 else P.LAMP)
			dot.call(-26, 26, 8, a); dot.call(26, 26, 8, a)
		"sand":  # 沙地上一棵葱
			draw_arc(v.call(0, 74), 60.0 * k, PI + 0.5, TAU - 0.5, 20, a, 5.0 * k, true)
			line.call(0, 14, 0, -20, a, 5); line.call(0, -8, -16, -34, a, 4); line.call(0, -8, 16, -36, a, 4)
		"night":  # 亮着的一扇窗
			for j in 3:
				for i in 3: bar.call(-38 + i * 28, -40 + j * 28, 20, 20, P.LAMP if i == 1 and j == 2 else Color(a, 0.35))
		"clock":  # 三点十分
			draw_arc(v.call(0, 0), 40.0 * k, 0, TAU, 40, a, 6.0 * k, true)
			line.call(0, 0, 21, 2, a, 6); line.call(0, 0, 27, -16, a, 4); dot.call(0, 0, 4, a)
		"slow":  # 两串脚印
			for i in 4:
				dot.call(-20 + (6 if i % 2 else -6), 38 - i * 24, 7, a); dot.call(18 + (6 if i % 2 else -6), 30 - i * 24, 5.5, a)
		"floors":  # 楼梯
			for i in 5: bar.call(-44 + i * 18, 30 - i * 16, 18, 16 * i + 14, a)
		"tongsui", "ustwo":  # 两扇门
			bar.call(-42, -40, 34, 80, a); bar.call(8, -40, 34, 80, a); dot.call(-14, 2, 3.5, b); dot.call(14, 2, 3.5, b)
		"tiger":  # 停电那页，两只眼睛
			bar.call(-48, -34, 96, 68, P.INK); dot.call(-18, 0, 10, P.LAMP); dot.call(18, 0, 10, P.LAMP); dot.call(-18, 0, 3.5, P.INK); dot.call(18, 0, 3.5, P.INK)
		"rivermail":  # 一封信
			bar.call(-40, -26, 80, 54, a); line.call(-40, -26, 0, 6, b, 4); line.call(40, -26, 0, 6, b, 4)
		_:  # 一枚藏书章，花心每本不一样
			draw_arc(v.call(0, 0), 36.0 * k, 0, TAU, 36, a, 4.0 * k, true)
			var petals := 5 + _seed % 4
			for i in petals:
				draw_circle(at + Vector2.from_angle(TAU * i / petals - PI / 2) * 18.0 * k, (13.5 - petals * 0.7) * k, a, true, -1.0, true)
			dot.call(0, 0, 6, b)


# ---------------------------------------------------------------- 一页纸

func _leaf(r: Rect2) -> void:
	var ci := get_canvas_item()
	var ink := P.INK.lerp(P.INK_SOFT, worn() * 0.6)
	var face := P.PAPER_HI.lerp(Color("#E8D9B8"), worn())
	Paper.sheet(ci, r, face, ink, Color(P.INK, 0.18), Vector2(5, 7), 2.6, 3.0)
	var name := _title()
	var fs := 34
	var f := P.hand()
	var wide := r.size.x - (90.0 if str(piece.get("tag", "")) in ["exam", "sheets"] else 36.0)  # 卷子右上角圈着分数，名字让开
	while fs > 15 and f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > wide:
		fs -= 2
	draw_string(f, r.position + Vector2(18, 26 + f.get_ascent(fs) * 0.8), name, HORIZONTAL_ALIGNMENT_CENTER, wide, fs, ink)
	var top := r.position.y + 78.0
	match str(piece.get("tag", "")):
		"song": _staves(r, top, ink)
		"exam", "sheets": _exam(r, top, ink)
		"award": _award(r, top, ink)
		"foe": _tally(r, top, ink)
		"cup", "beat": _underline(r, top, ink)
		_: _cells(r, top, ink)
	# 对折过的印子
	if years >= 3:
		draw_line(Vector2(r.position.x + 4, 6), Vector2(r.end.x - 4, 4), Color(P.INK, 0.10 + worn() * 0.12), 2.0, true)
		draw_line(Vector2(r.position.x + 4, 8.5), Vector2(r.end.x - 4, 6.5), Color(P.PAPER_HI, 0.7), 1.5, true)
	if years >= 20:
		draw_arc(r.end - Vector2(56, 60), 30.0, 0.8, 5.9, 36, Color(0.42, 0.28, 0.12, 0.18), 5.0, true)


## 稿纸：红格子，一行一行写着字。字看不清，长短是这一首自己的
func _cells(r: Rect2, top: float, ink: Color) -> void:
	var w := 23.0
	for j in 7:
		var y := top + j * 28.0
		for i in 8:
			draw_rect(Rect2(r.position.x + 24.0 + i * w, y, w, 22.0), RULE, false, 1.2)
		if j % 4 == 3:
			continue
		var n := 3 + (_seed >> (j * 3)) % 5
		for i in n:
			_scrawl(Vector2(r.position.x + 24.0 + (i + 0.5) * w, y + 11.0), 7.5, ink, j * 11 + i)


## 一个看不清的字：三四笔
func _scrawl(at: Vector2, s: float, ink: Color, i: int) -> void:
	var h := absi(hash(_seed + i * 7919))
	draw_line(at + Vector2(-s, -s * 0.4 + h % 4), at + Vector2(s, -s * 0.5 + h % 3), ink, 1.7, true)
	draw_line(at + Vector2(-2 + h % 5, -s), at + Vector2(-3 + (h >> 3) % 5, s), ink, 1.7, true)
	if h % 3:
		draw_line(at + Vector2(-s * 0.7, s * 0.5), at + Vector2(s * 0.8, s * 0.6), ink, 1.6, true)
	if h % 2:
		draw_line(at + Vector2(1, 0), at + Vector2(s, s), ink, 1.5, true)


## 谱子：五线，音符高低照歌名定
func _staves(r: Rect2, top: float, ink: Color) -> void:
	for j in 4:
		var y := top + j * 50.0
		for l in 5:
			draw_line(Vector2(r.position.x + 20, y + l * 6.0), Vector2(r.end.x - 20, y + l * 6.0), Color(ink, 0.45), 1.0)
		for i in 6 - j % 2:
			var h := absi(hash(_seed + j * 97 + i * 13))
			var at := Vector2(r.position.x + 44.0 + i * 28.0, y + float(h % 9) * 3.0)
			draw_circle(at, 4.6, ink, h % 4 != 0, 1.6 if h % 4 == 0 else -1.0, true)
			var up := at.y > y + 12.0
			draw_line(at + Vector2(4.2 if up else -4.2, 0), at + Vector2(4.2 if up else -4.2, -24 if up else 24), ink, 1.7, true)


## 记分的账：「我」一行、「TA」一行，五回一个「正」。画不下的写在末尾：几回
func _tally(r: Rect2, top: float, ink: Color) -> void:
	var won: Array = piece.get("won", [0, 0])
	var f := P.hand()
	for row in 2:
		var y := top + row * 100.0
		var n := int(won[row]) if row < won.size() else 0
		var pen := ink if row == 0 else P.MEI.lerp(P.INK_SOFT, worn() * 0.5)
		draw_line(Vector2(r.position.x + 18, y + 92), Vector2(r.end.x - 18, y + 92), RULE, 1.2)
		draw_string(f, Vector2(r.position.x + 20, y + 26), "我" if row == 0 else "TA", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, pen)
		draw_string(f, Vector2(r.position.x + 20, y + 26), "%d 回" % n, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 42.0, 24, pen)
		for i in mini(n, TALLY_MAX):
			_stroke(Vector2(r.position.x + 22.0 + (i / 5) * 38.0, y + 35.0), i % 5, pen, i / 5)


## 「正」字的第几笔，三十见方
func _stroke(at: Vector2, i: int, ink: Color, seed: int) -> void:
	var j := float((_seed >> (seed % 8)) % 3) - 1.0  # 一个字和一个字不一样齐
	var a: Vector2 = [Vector2(3, 3), Vector2(15, 3), Vector2(15, 15), Vector2(6, 13), Vector2(0, 29)][i]
	var b: Vector2 = [Vector2(28, 2), Vector2(15, 29), Vector2(26, 14), Vector2(6, 29), Vector2(31, 28)][i]
	draw_line(at + a + Vector2(j, 0), at + b + Vector2(j, j), ink, 2.6, true)


## 自己写的条子：底下三道杠，头一道描过
func _underline(r: Rect2, top: float, ink: Color) -> void:
	for i in 3:
		var y := top - 14.0 + i * 11.0
		draw_line(Vector2(r.position.x + 26 + i * 5, y), Vector2(r.end.x - 24 - i * 9, y - 3 + (_seed >> i) % 5), P.MEI.lerp(P.INK_SOFT, worn() * 0.4), 3.4 if i == 0 else 2.2, true)
	for i in 3:
		_scrawl(Vector2(r.end.x - 86 + i * 24, r.end.y - 34), 7.5, ink, 90 + i)  # 角上记的日子


## 卷子：左边一道装订线，一题一题写着字，红笔打的勾，右上角圈着分数。末一道空着
func _exam(r: Rect2, top: float, ink: Color) -> void:
	var red := Color(P.MEI, 0.85 - worn() * 0.35)
	for i in 9:
		draw_line(Vector2(r.position.x + 16, r.position.y + 14 + i * 31.0), Vector2(r.position.x + 16, r.position.y + 30 + i * 31.0), Color(ink, 0.35), 1.4)
	for j in 6:
		var y := top + 12.0 + j * 31.0
		draw_circle(Vector2(r.position.x + 32, y), 3.0, ink, true, -1.0, true)
		if j == 5:
			for i in 3:
				draw_line(Vector2(r.position.x + 44, y + i * 12.0), Vector2(r.end.x - 24, y + i * 12.0), Color(ink, 0.25), 1.2)
			break
		for i in 3 + (_seed >> (j * 3)) % 4:
			_scrawl(Vector2(r.position.x + 52.0 + i * 20.0, y), 7.0, ink, j * 13 + i)
		var at := Vector2(r.end.x - 40.0 + (_seed >> j) % 9, y)
		draw_polyline(PackedVector2Array([at + Vector2(-9, -2), at + Vector2(-2, 7), at + Vector2(14, -12)]), red, 3.0, true)
	var score := str(clampi(int(piece.get("q", 80)), 38, 100))
	var c := Vector2(r.end.x - 36, r.position.y + 28)
	draw_arc(c, 26.0, 0.3, TAU + 0.1, 36, red, 3.0, true)
	draw_string(P.hand(), c + Vector2(-24, 9), score, HORIZONTAL_ALIGNMENT_CENTER, 48, 25, red)


## 奖状：两道红边，当中几行字，右下角一枚红章
func _award(r: Rect2, top: float, ink: Color) -> void:
	var red := Color(P.MEI, 0.8 - worn() * 0.35)
	draw_rect(r.grow(-7), red, false, 4.0)
	draw_rect(r.grow(-13), red, false, 1.4)
	for j in 4:
		for i in 6 - j % 2:
			_scrawl(Vector2(r.position.x + 48.0 + i * 27.0, top + 16.0 + j * 32.0), 8.0, ink, j * 17 + i)
	var c := r.end - Vector2(58, 56)
	draw_arc(c, 27.0, 0, TAU, 40, red, 3.0, true)
	var star := PackedVector2Array()
	for i in 10:
		star.append(c + Vector2.from_angle(TAU * i / 10.0 - PI / 2) * (15.0 if i % 2 == 0 else 6.2))
	draw_colored_polygon(star, red)
