extends Control
## 照片墙：一行一个地方，四格春夏秋冬，拍过的贴着最近那张，没拍过的空着、写着缺的是哪儿的哪一季。
## 点贴着的那张放大看；逛逛的时候点空格就去那儿。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const SnapAlbum := preload("res://scripts/ui/snap_album.gd")
const SEASON := {"spring": "春", "summer": "夏", "autumn": "秋", "winter": "冬"}
const ROWS := 5

signal opened(p: Dictionary)
signal wanted(map: String, season: String)

var left := 0.0
var can_go := false            ## 空格点了去不去得了（逛逛的时候去得了）
var _rows: Array = []          ## [{id, name}]
var _shots: Array = []         ## 每行四张的记录
var _t := 0.0
var _hover := -1


func _init() -> void:
	mouse_filter = MOUSE_FILTER_PASS


## 一页五个地方
static func pages(content: Dictionary) -> Array:
	var out: Array = []
	var map: Dictionary = content.get("map", {}) if content.get("map") is Dictionary else {}
	var all: Array = map.get("scenes", [])
	for i in range(0, all.size(), ROWS):
		out.append(all.slice(i, i + ROWS).map(func(s: Dictionary) -> Dictionary: return {"id": str(s.id), "name": str(s.get("name", ""))}))
	return out


## 贴满了几格，一共几格
static func score(content: Dictionary) -> Vector2i:
	var n := 0
	var most := 0
	for page: Array in pages(content):
		for r: Dictionary in page:
			for s: String in SnapAlbum.SEASONS:
				most += 1
				if not SnapAlbum.latest(r.id, s).is_empty():
					n += 1
	return Vector2i(n, most)


func play(rows: Array) -> void:
	_rows = rows
	_shots = rows.map(func(r: Dictionary) -> Array: return SnapAlbum.SEASONS.map(func(s: String) -> Dictionary: return SnapAlbum.latest(r.id, s)))
	_t = 0.0
	visible = true
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _t > 1.2:
		set_process(false)


## 第几行第几列那格在哪
func cell(i: int) -> Rect2:
	var right := size.x - Kit.safe_sides(self).y - 40.0
	var name_w := 150.0
	var gap := Vector2(20, 22)
	var w := (right - left - name_w - gap.x * 3.0) / 4.0
	var h := minf(w * 9.0 / 16.0, (size.y - 150.0 - gap.y * (ROWS - 1)) / ROWS)
	w = h * 16.0 / 9.0
	var x0 := left + name_w + (right - left - name_w - (w * 4.0 + gap.x * 3.0)) * 0.5
	return Rect2(x0 + (i % 4) * (w + gap.x), 104.0 + (i / 4) * (h + gap.y), w, h)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var h := _at((e as InputEventMouseMotion).position)
		if h != _hover:
			_hover = h
			queue_redraw()
		return
	var mb := e as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var i := _at(mb.position)
	if i < 0:
		return
	accept_event()
	var p: Dictionary = _shots[i / 4][i % 4]
	if not p.is_empty():
		opened.emit(p)
	elif can_go:
		wanted.emit(_rows[i / 4].id, SnapAlbum.SEASONS[i % 4])


func _at(p: Vector2) -> int:
	for i in _rows.size() * 4:
		if cell(i).has_point(p):
			return i
	return -1


func _draw() -> void:
	if _rows.is_empty():
		return
	var f := P.display()
	for k in 4:
		var c := cell(k)
		draw_string(f, Vector2(c.position.x, c.position.y - 24.0), SEASON[SnapAlbum.SEASONS[k]], HORIZONTAL_ALIGNMENT_CENTER, c.size.x, P.FS_BODY, P.INK)
	for i in _rows.size() * 4:
		var c := cell(i)
		if i % 4 == 0:
			draw_string(f, Vector2(left, c.get_center().y + 10.0), str(_rows[i / 4].name), HORIZONTAL_ALIGNMENT_RIGHT, c.position.x - left - 22.0, P.FS_LABEL, P.INK)
		var p: Dictionary = _shots[i / 4][i % 4]
		if p.is_empty():
			var ink := Color(P.INK, 0.55 if i == _hover and can_go else 0.26)
			for e: Array in [[c.position, Vector2(c.end.x, c.position.y)], [Vector2(c.end.x, c.position.y), c.end], [c.end, Vector2(c.position.x, c.end.y)], [Vector2(c.position.x, c.end.y), c.position]]:
				draw_dashed_line(e[0], e[1], ink, 2.0, 10.0)
			draw_string(f, Vector2(c.position.x, c.get_center().y + 9.0), "去拍" if i == _hover and can_go else "还没拍", HORIZONTAL_ALIGNMENT_CENTER, c.size.x, P.FS_CAPTION, ink)
			continue
		var on := 1.0 - pow(1.0 - clampf((_t - i * 0.03) / 0.22, 0.0, 1.0), 3.0)
		if on <= 0.0:
			continue
		var tilt := deg_to_rad(sin(i * 7.3) * 1.3)
		draw_set_transform(c.get_center() - Vector2(0, 26.0 * (1.0 - on)), tilt, Vector2.ONE * (1.1 - 0.1 * on + (0.03 if i == _hover else 0.0)))
		var r := Rect2(-c.size * 0.5, c.size)
		Paper.sheet(get_canvas_item(), r.grow(7.0), P.PAPER_HI, P.INK, Color(P.INK, 0.22), Vector2(5, 6), 2.4, 3.0)
		var tex := SnapAlbum.texture(p)
		if tex != null:
			draw_texture_rect(tex, r, false)
		draw_rect(r, Color(P.INK, 0.8), false, 1.5)
		draw_set_transform(Vector2.ZERO)
