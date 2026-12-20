extends Control
## 河畔里留影。按相纸的像素画，预览与导出用同一张。setup 可以换照片、改题字。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const SIZE := Vector2i(1440, 960)
const WINDOW := Rect2(40, 32, 1360, 765)

var _photo: Texture2D
var _meta: Dictionary


func setup(photo: Texture2D, meta: Dictionary) -> void:
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo = photo
	_meta = meta.duplicate()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), P.PAPER_HI)
	_paper()
	if _photo != null:
		draw_texture_rect(_photo, WINDOW, false)
	Kit.ink_frame(self, WINDOW, P.LINE_HAIR, P.HAIR, 0.0)
	_inscription()
	_postmark()


func _paper() -> void:
	# 纸浆纤维只画在留白里，换题字时还在原处。
	var rng := RandomNumberGenerator.new()
	rng.seed = 1996
	var fibers := PackedVector2Array()
	for i in 3600:
		var p := Vector2(rng.randf() * SIZE.x, rng.randf() * SIZE.y)
		if not WINDOW.has_point(p):
			fibers.append(p)
			fibers.append(p + Vector2(rng.randf_range(-3, 3), rng.randf_range(-2, 2)))
	draw_multiline(fibers, Color(P.INK_SOFT, 0.15), 1.0, true)
	# 航空信封的双色斜条
	for x in range(0, SIZE.x, 48):
		var stripe := PackedVector2Array([Vector2(x + 18, 948), Vector2(x + 42, 948),
				Vector2(x + 30, 960), Vector2(x + 6, 960)])
		draw_colored_polygon(stripe, P.QING if x % 96 == 0 else P.MEI)


func _inscription() -> void:
	Kit.draw_pair(self, Vector2(112, 872), 42, 57, 1.0, 1.5)
	Kit.text(self, Vector2(59, 886), "同", P.FS_H, P.PAPER_HI)
	Kit.text(self, Vector2(125, 886), "岁", P.FS_H, P.PAPER_HI)
	Kit.hair(self, Vector2(212, 824), Vector2(212, 920))
	# 题字用文楷。给满 18 个字的一行留够位置，下方小字遇到长名字一起收窄。
	var pen := load(P.FONT_PATH) as Font if ResourceLoader.exists(P.FONT_PATH) else P.font()
	var caption := str(_meta.get("caption", "")).strip_edges()
	if caption.is_empty():
		caption = "同一栋楼，同一年出生，同一生。"
	var width := 848.0
	var cw := pen.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_TITLE).x
	var fs := int(P.FS_TITLE * width / maxf(cw, width))
	draw_string(pen, Vector2(244, 866), caption, HORIZONTAL_ALIGNMENT_LEFT, width, fs, P.INK)
	var fields := PackedStringArray()
	for key in ["place", "date", "names"]:
		var s := str(_meta.get(key, "")).strip_edges()
		if key == "names" and s == "河畔里" and str(_meta.get("place", "")).begins_with(s):
			continue
		if not s.is_empty():
			fields.append(s)
	var info := "   /   ".join(fields)
	var w := P.font().get_string_size(info, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL).x
	var info_size := P.FS_LABEL
	if w > width:
		info = "  /  ".join(fields)
		info_size = P.FS_CAPTION
		w = P.font().get_string_size(info, HORIZONTAL_ALIGNMENT_LEFT, -1, info_size).x
	draw_set_transform(Vector2(246, 914), 0, Vector2(width / maxf(width, w), 1))
	Kit.text(self, Vector2.ZERO, info, info_size, P.INK_MID)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


func _postmark() -> void:
	# 印章压在照片角上，退一点底色，夜景也认得出印文。
	var ink := P.MEI.lerp(P.OVERLAP, 0.18)
	var center := Vector2(1294, 832)
	var tilt := -0.16
	draw_set_transform(center, tilt, Vector2.ONE)
	draw_circle(Vector2.ZERO, 103, Color(P.PAPER_HI, 0.94), true, -1, true)
	for radius in [98.0, 91.0, 55.0]:
		draw_arc(Vector2.ZERO, radius, 0, TAU, 100, ink, 4 if radius == 98 else 1.8, true)
	for x in [-74, 74]:
		draw_circle(Vector2(x, 0), 4.0, ink, true, -1, true)
	_bridge(ink)
	# 盖销波纹
	for y in [-11, 0, 11]:
		var wave := PackedVector2Array()
		for x in range(-184, -94, 2):
			wave.append(Vector2(x, y + 4.0 * sin(x * 0.088)))
		draw_polyline(wave, Color(ink, 0.75), 2.5, true)
	for top in [true, false]:
		var words := "天津·河畔里" if top else "留影纪念"
		var side := -1.0 if top else 1.0
		for i in words.length():
			var a := tilt - side * (i - (words.length() - 1) * 0.5) * 0.42
			var pos := center + Vector2(0, side * 73).rotated(a)
			draw_set_transform(pos, a, Vector2.ONE)
			draw_string(P.font(), Vector2(-16, 9), words[i], HORIZONTAL_ALIGNMENT_CENTER, 32, P.FS_CAPTION, ink)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


## 海河边的钢桁架、桥墩和水纹。
func _bridge(ink: Color) -> void:
	draw_circle(Vector2(16, -28), 11, ink, true, -1, true)
	for p in [Vector2(-24, -23), Vector2(-10, -34)]:
		draw_polyline(PackedVector2Array([p + Vector2(-8, -4), p, p + Vector2(6, -5)]), ink, 2.5, true)
	draw_line(Vector2(-53, 11), Vector2(53, 11), ink, 5, true)
	draw_line(Vector2(-30, -10), Vector2(30, -10), ink, 3, true)
	for x in range(-30, 31, 15):
		draw_line(Vector2(x, -10), Vector2(x, 10), ink, 2, true)
		if x % 30 == 0:
			for dx in [-15, 15]:
				draw_line(Vector2(x, -10), Vector2(x + dx, 10), ink, 3, true)
	for x in [-32, 32]:
		draw_rect(Rect2(x - 4, 11, 8, 13), ink)
	for y in range(24, 43, 9):
		var span := 43 - (y - 24)
		draw_line(Vector2(-span, y), Vector2(span, y), ink, 2, true)
