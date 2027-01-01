extends Node3D
## 「这儿有事」（docs/CUES.md 第四节）：今天够条件的几件事，在它那个地方露个马脚，一句话飘在头顶高一点的地方；差一样的灰着，写着差什么。
## 走到跟前牌才翻出来。服务器在 WORLD 的 hints 里说，city_view.gd 换成城图上的点递进来；小地图、整城地图上的点也照这一份画。

const Map := preload("res://scripts/walk/map.gd")
const P := preload("res://scripts/ui/palette.gd")
const HIGH := 2.9                 ## 离地多高：比大人的头顶高一截
const FAR := 42.0                 ## 多远以内看得见

var list: Array = []              ## [{at 城图上哪儿, text, lock 差什么}]
var _t := 0.0


func show_all(p_list: Array) -> void:
	if p_list == list:
		return
	list = p_list
	for n: Node in get_children():
		n.queue_free()
	for q: Dictionary in list:
		var l := Label3D.new()
		l.font = P.display()
		l.font_size = 72
		l.pixel_size = 0.0050
		l.width = 1100.0
		l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		l.text = q.text
		l.modulate = P.INK_SOFT if q.lock else P.INK
		l.outline_modulate = Color(P.PAPER_HI, 0.75) if q.lock else P.PAPER_HI
		l.outline_size = 30
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.visibility_range_end = FAR
		l.visibility_range_end_margin = 8.0
		l.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		l.set_meta("at", q.at)
		add_child(l)
	_place()


func _process(delta: float) -> void:
	_t += delta
	_place()


## 只画眼下这一块的：别的块的街没搭，字飘在半空没着落
func _place() -> void:
	for l: Node in get_children():
		if l.is_queued_for_deletion():
			continue
		var at: Vector2 = l.get_meta("at")
		l.visible = Map.area_at(at) == Map.area
		l.position = Map.to3(at, HIGH + 0.06 * sin(_t * 2.0 + at.x))
