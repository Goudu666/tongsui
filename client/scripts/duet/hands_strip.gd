extends Control
## 「头一回牵手」结算卡上那一条：上头贴着牵上以后拍的那张，底下是走过的路——几盏灯把谁的手照回去了，两股线拧在一起的那一截是牵着走的。
## 重连、机器画不了 3D 的没有那张照片，只有路。

const P := preload("res://scripts/ui/palette.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const W := 1080.0
const PIC := Vector2(592, 333)
const ROAD := 138.0

var keep: Dictionary
var names: Dictionary
var photo: Texture2D


func _init(p_keep: Dictionary, p_names: Dictionary, p_photo: Texture2D) -> void:
	keep = p_keep
	names = p_names
	photo = p_photo
	custom_minimum_size = Vector2(W, ROAD + (PIC.y + 40.0 if photo != null else 0.0))
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var ci := get_canvas_item()
	var top := 0.0
	if photo != null:
		var r := Rect2(Vector2((W - PIC.x) / 2.0, 14.0), PIC)
		Paper.sheet(ci, r.grow(14.0), P.PAPER_HI, P.INK, Color(P.INK, 0.25), Vector2(6, 7), 3.0)
		draw_texture_rect(photo, r, false)
		Paper.tape(self, Vector2(W / 2.0, r.position.y - 12.0), 170.0)
		top = PIC.y + 40.0
	var y := top + 62.0
	var shy: Dictionary = keep.get("shy", {})
	var lamps := []
	for role in ["qing", "mei"]:
		for i in mini(int(shy.get(role, 0)), 4):
			lamps.append(role)
	var secs := int(keep.get("secs", 0))
	var x0 := 40.0
	var walk := 150.0 + lamps.size() * 70.0
	var x1 := W - 60.0
	# 各走各的那一截
	for role in ["qing", "mei"]:
		var s := -1.0 if role == "qing" else 1.0
		Paper.stroke(ci, PackedVector2Array([Vector2(x0, y + s * 15.0), Vector2(x0 + walk - 50.0, y + s * 15.0), Vector2(x0 + walk, y)]), P.role_color(role), 7.0, false, s)
	for i in lamps.size():
		var at := Vector2(x0 + 70.0 + i * 70.0, y - 26.0)
		draw_line(at, at + Vector2(0, -26), P.INK, 4.0)
		draw_circle(at + Vector2(0, -32), 12.0, P.role_color(lamps[i]), true, -1.0, true)
	# 牵着的那一截：两股拧着，越久越长
	var long := lerpf(120.0, x1 - x0 - walk, clampf(secs / 21.0, 0.0, 1.0))
	for pass_i in 2:
		for role in ["qing", "mei"]:
			var off := 0.0 if role == "qing" else PI
			var pts := PackedVector2Array()
			var n := int(long / 6.0)
			for i in n + 1:
				var u := float(i) * 6.0
				pts.append(Vector2(x0 + walk + u, y + sin(u * 0.055 + off) * 13.0 * minf(1.0, u / 40.0)))
			draw_polyline(pts, P.PAPER_HI if pass_i == 0 else P.role_color(role), 13.0 if pass_i == 0 else 7.0, true)
	var sq: Dictionary = keep.get("squeeze", {})
	var line := "牵了 %d 秒" % secs
	for role in ["qing", "mei"]:
		if int(sq.get(role, 0)) > 0:
			line += "，%s捏了 %d 下" % [str(names.get(role, "TA")), int(sq[role])]
	draw_string(P.font(), Vector2(x0, y + 66.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, P.INK_MID)
