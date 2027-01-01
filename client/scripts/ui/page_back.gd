extends Control
## 进世界之前那几页（一个人过、联机、配对码、找回、服务器、投胎、一生小结）和整屏的卡身后的版面：
## 左边一大张方格纸，右边是老楼傍晚的楼顶（标题页那个镜头，没有人，tools/shots/keyart3d.gd --only=roof），人站在画前头。
##   play(look, 字, people)   look：
##     "scene"  左边纸、右边画（字：画上贴的那枚圆印里的一个字，不要就给空串）
##     "plain"  整屏都是纸
##     "split"  整屏都是纸，淡淡印着「青」「梅」（投胎）
##     "album"  左边纸、右边一页相册（photos，见 photo_pile.gd）
##     "pause"  世界褪成淡的，人站左边（菜单）
## main.gd → stage_page 摆。换到同一种版面不重新来一遍。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Cutin := preload("res://scripts/ui/cutin.gd")
const PhotoPile := preload("res://scripts/ui/photo_pile.gd")

const IN := 0.24
const ART := "res://art/keyart/roof.jpg"
const GRID := 54.0  ## 方格本一格多大

var look := "plain"
var word := ""
var tone := P.QING  ## 那枚印、那道边用谁的颜色
var who: Cutin
var pile: PhotoPile
var tags: Control    ## 人脚底下的名牌：叫什么、是谁（people 里写了 tag 的才有）
var _named: Array = []
var _t := 0.0
var _tex: Texture2D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	who = Cutin.new()
	add_child(who)
	tags = Control.new()
	tags.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tags.draw.connect(_draw_tags)
	add_child(tags)
	pile = PhotoPile.new()
	pile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pile.visible = false
	add_child(pile)
	resized.connect(func(): who.place())


func play(p_look: String, p_word := "", people: Array = [], photos: Array = []) -> void:
	var again := not visible or p_look != look or p_word != word
	visible = true
	look = p_look
	word = p_word
	if look == "scene" and _tex == null and ResourceLoader.exists(ART):
		_tex = load(ART)
	if again:
		_t = 0.0
		set_process(true)
	who.play(people if Cutin.ok() else [], again)
	_named = people.filter(func(w: Dictionary) -> bool: return w.has("tag"))
	tags.queue_redraw()
	pile.left = edge()
	pile.play(photos)
	queue_redraw()


func stop() -> void:
	if visible:
		visible = false
		_tex = null  # 满屏的图别一直占着
		who.clear()
		pile.play([])


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	queue_redraw()
	if _t > IN:
		set_process(false)


## 纸到哪儿为止（屏幕上的 x）。内容栏照着它收右边
func edge() -> float:
	return size.x * 0.56


func _draw() -> void:
	var w := size.x
	var h := size.y
	var k := 1.0 - pow(1.0 - clampf(_t / IN, 0.0, 1.0), 3.0)
	match look:
		"pause":
			draw_rect(Rect2(Vector2.ZERO, size), Color(P.PAPER, 0.66 * k))
		"scene":
			draw_rect(Rect2(Vector2.ZERO, size), P.PAPER)
			if _tex != null:
				var ts := Vector2(_tex.get_size())
				var s := maxf(w / ts.x, h / ts.y)
				draw_texture_rect(_tex, Rect2((size - ts * s) / 2.0 + Vector2(w * 0.06, 0), ts * s), false)
				draw_rect(Rect2(Vector2.ZERO, size), Color(P.PAPER, 0.14))
			var x := edge() - (1.0 - k) * w * 0.3
			torn_sheet(self, x)
			if word != "":
				var at := Vector2(w - 150.0 - Kit.safe_sides(self).y, 226.0)
				draw_circle(at, 78.0, P.PAPER_HI, true, -1.0, true)
				Paper.ring(get_canvas_item(), at, 78.0, tone, 5.0)
				var f := P.serif()
				var fs := 92
				var tw := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				draw_string(f, at + Vector2(-tw / 2.0, (f.get_ascent(fs) - f.get_descent(fs)) / 2.0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tone)
		"album":
			draw_rect(Rect2(Vector2.ZERO, size), P.PAPER_DARK)
			torn_sheet(self, edge() - (1.0 - k) * w * 0.3)
		_:
			draw_rect(Rect2(Vector2.ZERO, size), P.PAPER)
			grid(self, Rect2(Vector2.ZERO, size))
			if look == "split":
				_word("青", Vector2(w * 0.16, h * 0.66), 620, Color(P.QING, 0.10))
				_word("梅", Vector2(w * 0.84, h * 0.66), 620, Color(P.MEI, 0.10))


## 方格本的格子，淡得刚看得见
static func grid(c: CanvasItem, r: Rect2) -> void:
	var line := Color(P.INK, 0.05)
	var x := r.position.x + GRID
	while x < r.end.x:
		c.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), line, 1.5)
		x += GRID
	var y := r.position.y + GRID
	while y < r.end.y:
		c.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), line, 1.5)
		y += GRID


## 从屏幕左边铺过来的一张方格纸，右边是撕下来的毛边，底下压着一道影子
static func torn_sheet(c: CanvasItem, x: float) -> void:
	var h := c.get_viewport_rect().size.y
	var edge_pts := PackedVector2Array()
	var y := -20.0
	var i := 0
	while y < h + 40.0:
		edge_pts.append(Vector2(x + Paper._rnd(3.0, i) * 4.0 + sin(y * 0.011) * 5.0, y))
		y += 17.0 + absf(Paper._rnd(7.0, i)) * 16.0
		i += 1
	var under := PackedVector2Array([Vector2(-20, -20)])
	var face := PackedVector2Array([Vector2(-20, -20)])
	for p in edge_pts:
		under.append(p + Vector2(12, 0))
		face.append(p)
	for pts in [under, face]:
		pts.append(Vector2(-20, h + 40.0))
	var ci := c.get_canvas_item()
	Paper.fill(ci, under, Color(P.INK, 0.22))
	Paper.fill(ci, face, P.PAPER)
	grid(c, Rect2(0, 0, x - 8.0, h))
	c.draw_polyline(edge_pts, P.INK, 2.6, true)


## 名牌：自己颜色的一条纸，大字是名字，小字是谁
func _draw_tags() -> void:
	for w: Dictionary in _named:
		var f := P.display()
		var name_w := f.get_string_size(str(w.tag), HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_H).x
		var note_w := P.font().get_string_size(str(w.note), HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL).x
		var box := Vector2(maxf(name_w, note_w) + 48.0, 118.0)
		var r := Rect2(Vector2(clampf(size.x * float(w.at) - box.x / 2.0, edge() + 12.0, size.x - box.x - Kit.safe_sides(self).y - 20.0), size.y - box.y - 44.0), box)
		Paper.sheet(tags.get_canvas_item(), r, P.PAPER_HI, P.INK, P.role_color(str(w.role)), Vector2(6, 7), 3.0)
		var mid := r.get_center().x
		tags.draw_string(f, Vector2(mid - name_w / 2.0, r.position.y + 56.0), str(w.tag), HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_H, P.role_color(str(w.role)))
		tags.draw_string(P.font(), Vector2(mid - note_w / 2.0, r.position.y + 98.0), str(w.note), HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, P.INK)


func _word(text: String, mid: Vector2, fs: int, color: Color) -> void:
	var f := P.serif()
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, mid + Vector2(-tw / 2.0, (f.get_ascent(fs) - f.get_descent(fs)) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
