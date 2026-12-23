extends Control
## 相册的一页：几张带白边的相片一张压一张落下来，白边上写一行小字（头一回的「怎么玩」那几张卡，画在 page_back.gd 的右半边）。
## 相片用 client/art/keyart 里现成的那几张，一页写成 [{ art, cap, from }, …]：
##   art   文件名（不带 .jpg）
##   cap   白边上的字
##   tex   直接给一张图（相册里自己拍下的），art、from 就不看了
##   from  取原图里哪一块：[左, 上, 宽] 都按原图的宽高算，高照相片的比例来
## 只有一张的放大摆在中间，底下画两条并到一块儿的线（长卷上的那两条）。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")

const DROP := 0.26    ## 一张落下来多久
const GAP := 0.14     ## 隔多久落下一张
const PAGE := Vector2(800, 1080)  ## 下面的数都按这么大的一页写，屏幕多大照着缩放
const SPOTS := [[Vector2(330, 222), -2.6], [Vector2(500, 540), 1.9], [Vector2(320, 858), -1.4]]
const SMALL := Vector2(540, 236)
const BIG := Vector2(660, 452)
## 整屏的相册（album_page.gd）用的宽页：一张、两张、三张各怎么摆 [中心, 歪几度, 相片多大]
const WIDE := Vector2(1320, 1080)
const WIDE_SPOTS := [
	[[Vector2(660, 520), -1.5, Vector2(1000, 562)]],
	[[Vector2(440, 330), -2.2, Vector2(720, 405)], [Vector2(870, 750), 1.8, Vector2(720, 405)]],
	[[Vector2(332, 262), -2.4, Vector2(586, 330)], [Vector2(992, 480), 1.7, Vector2(586, 330)], [Vector2(345, 805), -1.2, Vector2(586, 330)]],
]
const EDGE := 16.0    ## 白边多宽
const FOOT := 50.0    ## 底下写字的那道白边

var photos: Array = []
var wide := false     ## 整屏的相册
var left := 0.0       ## 这一页从屏幕的哪个 x 开始
var _tex: Array = []
var _t := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func play(p_photos: Array) -> void:
	photos = p_photos
	_tex = photos.map(func(p: Dictionary) -> Texture2D:
		if p.has("tex"):
			return p.tex
		var path := "res://art/keyart/%s.jpg" % str(p.art)
		return load(path) if ResourceLoader.exists(path) else null)
	_t = 0.0
	visible = not photos.is_empty()
	set_process(visible)
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _t > DROP + GAP * photos.size() + 0.7:
		set_process(false)


func _draw() -> void:
	if photos.is_empty():
		return
	var right := size.x - Kit.safe_sides(self).y
	var page := WIDE if wide else PAGE
	var k := minf((right - left) / page.x, size.y / page.y)
	var org := Vector2((left + right - page.x * k) / 2.0, (size.y - page.y * k) / 2.0)
	if wide:
		var spots: Array = WIDE_SPOTS[mini(photos.size(), WIDE_SPOTS.size()) - 1]
		for i in spots.size():
			_photo(i, org + (spots[i][0] as Vector2) * k, spots[i][1], spots[i][2], k)
		return
	if photos.size() == 1:
		_photo(0, org + Vector2(400, 430) * k, -1.6, BIG, k)
		_lines(org, k)
		return
	for i in mini(photos.size(), SPOTS.size()):
		_photo(i, org + (SPOTS[i][0] as Vector2) * k, SPOTS[i][1], SMALL, k)


## 点着的是第几张（只有整屏相册用），没点着是 -1
func hit(at: Vector2) -> int:
	if photos.is_empty() or not wide:
		return -1
	var k := minf((size.x - Kit.safe_sides(self).y - left) / WIDE.x, size.y / WIDE.y)
	var org := Vector2((left + size.x - Kit.safe_sides(self).y - WIDE.x * k) / 2.0, (size.y - WIDE.y * k) / 2.0)
	var spots: Array = WIDE_SPOTS[mini(photos.size(), WIDE_SPOTS.size()) - 1]
	for i in range(spots.size() - 1, -1, -1):
		if Rect2(org + ((spots[i][0] as Vector2) - (spots[i][2] as Vector2) * 0.5) * k, (spots[i][2] as Vector2) * k).has_point(at):
			return i
	return -1


func _photo(i: int, at: Vector2, tilt: float, pic: Vector2, k: float) -> void:
	var on := clampf((_t - GAP * i) / DROP, 0.0, 1.0)
	if on <= 0.0:
		return
	var ease_out := 1.0 - pow(1.0 - on, 3.0)
	var base := Transform2D(deg_to_rad(tilt * (2.4 - 1.4 * ease_out)), Vector2.ONE * k * (1.12 - 0.12 * ease_out), 0.0, at - Vector2(0, 46.0 * (1.0 - ease_out)) * k)
	draw_set_transform_matrix(base)
	var r := Rect2(-pic / 2.0 - Vector2(0, FOOT / 2.0), pic)
	var card := Rect2(r.position - Vector2(EDGE, EDGE), pic + Vector2(EDGE * 2.0, EDGE + FOOT))
	Paper.sheet(get_canvas_item(), card, P.PAPER_HI, P.INK, Color(P.INK, 0.24), Vector2(8, 10), 3.0, 3.0)
	var tex: Texture2D = _tex[i]
	if tex != null:
		var ts := Vector2(tex.get_size())
		var from: Array = photos[i].get("from", [0.0, 0.0, 1.0])
		var w := float(from[2]) * ts.x
		draw_texture_rect_region(tex, r, Rect2(float(from[0]) * ts.x, float(from[1]) * ts.y, w, w * pic.y / pic.x))
	draw_rect(r, Color(P.INK, 0.8), false, 1.8)
	var f := P.display()
	var y := r.end.y + (FOOT + f.get_ascent(P.FS_BODY) - f.get_descent(P.FS_BODY)) / 2.0
	draw_string(f, Vector2(r.position.x + 4.0, y), str(photos[i].cap), HORIZONTAL_ALIGNMENT_LEFT, pic.x, P.FS_BODY, P.INK)
	Paper.tape(self, Vector2(0, card.position.y + 2.0), 130.0, base)
	draw_set_transform(Vector2.ZERO)


## 相片底下：青的一条、梅的一条，走着走着并成一条
func _lines(org: Vector2, k: float) -> void:
	var on := clampf((_t - DROP) / 0.6, 0.0, 1.0)
	if on <= 0.0:
		return
	draw_set_transform(org, 0.0, Vector2.ONE * k)
	var qing := PackedVector2Array()
	var mei := PackedVector2Array()
	for i in 41:
		var x := i / 40.0
		if x > on:
			break
		var apart := 46.0 * (1.0 - smoothstep(0.25, 0.62, x))
		qing.append(Vector2(80.0 + 640.0 * x, 880.0 - apart))
		mei.append(Vector2(80.0 + 640.0 * x, 880.0 + apart))
	if qing.size() > 1:
		draw_polyline(qing, P.QING, 12.0, true)
		draw_polyline(mei, P.MEI, 12.0, true)
	var both := PackedVector2Array()
	for p in qing:
		if p.x >= 80.0 + 640.0 * 0.62:
			both.append(p)
	if both.size() > 1:
		draw_polyline(both, P.OVERLAP, 16.0, true)
	draw_circle(Vector2(80, 834), 15.0, P.QING, true, -1.0, true)
	draw_circle(Vector2(80, 926), 15.0, P.MEI, true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
