extends Control
## 一张画：纸边、一条胶带，画从左上往右下一笔笔露出来（画是 paint_art.gd 画的）

const Art := preload("res://scripts/pursuit/paint_art.gd")
const P := preload("res://scripts/ui/palette.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const EDGE := 14.0
var work: Dictionary
var taped := true       ## 底下那张卡自己粘着胶带的，就不再贴一条
var tex: Texture2D
var _t := 0.0


func _init(p_work: Dictionary, p_taped := true) -> void:
	work = p_work
	taped = p_taped
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := Vector2(Art.size_of(work))
	custom_minimum_size = s * (420.0 / s.y) + Vector2(EDGE, EDGE) * 2.0 + Vector2(20, 28)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _ready() -> void:
	set_process(false)
	tex = await Art.of(get_tree().current_scene, work)
	if is_inside_tree() and tex != null:
		set_process(true)
		queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _t > 1.3:
		set_process(false)


func _draw() -> void:
	var tilt := deg_to_rad(-1.4 + float(int(work.get("id", 0)) % 5) * 0.6)
	var card := size - Vector2(20, 28)
	var base := Transform2D(tilt, size / 2.0 + Vector2(0, 6))
	draw_set_transform_matrix(base)
	var r := Rect2(-card / 2.0, card)
	Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, Color(P.INK, 0.2), Vector2(6, 8), 3.0, 3.0)
	var pic := r.grow(-EDGE)
	if tex != null:
		var rows := 12
		for i in rows:
			var k := clampf(_t / 0.9 * 1.8 - float(i) / rows, 0.0, 1.0)
			if k <= 0.0:
				break
			var band := Rect2(pic.position + Vector2(0, pic.size.y * i / rows), Vector2(pic.size.x * k, pic.size.y / rows + 1.0))
			var cut := Rect2(Vector2(0, float(tex.get_height()) * i / rows), Vector2(tex.get_width() * k, float(tex.get_height()) / rows))
			draw_texture_rect_region(tex, band, cut)
	if taped:
		Paper.tape(self, Vector2(0, r.position.y + 2.0), 130.0, base)
	draw_set_transform_matrix(Transform2D.IDENTITY)
