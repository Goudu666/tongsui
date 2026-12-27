extends RefCounted
## 来送的人（docs/FOLK.md）：一辈子走完，「一生」那张纸底下，处过的街坊朋友一人一张小票。
## 还在的来送一句，先走的留下了什么；底下小字是两个人之间末一件事。处得近的排前头，最多九位。
## 数据是服务器结局时给的 life.part_folk（part_folk.ts 的 folkView），老存档没有就什么也不摆。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Book := preload("res://scripts/ui/folk_book.gd")

const COLS := 2


## 一位一行：{ d, age, gone, head, text, mem, c }
static func rows(life: Dictionary, content: Dictionary, me: String) -> Array:
	var now: Variant = life.get("part_folk")
	if not now is Dictionary or not now.get("who") is Dictionary or not now.get(me) is Dictionary:
		return []
	var out: Array = []
	var names: Array = Book.book(content).get("names", [])
	var end := _left_at(life, me, int(now.get("age", 0)))
	for d in Book.defs(content):
		var who: Variant = now.who.get(str(d.id))
		var tie: Variant = now[me].get(str(d.id))
		if not who is Array or not tie is Array or int(tie[1]) < 1:
			continue
		var gone: bool = who.size() > 3 and int(who[3]) <= end
		var bye: Dictionary = d.get("bye", {})
		var text := str(bye.get("gone" if gone else ("near" if int(tie[1]) >= 3 else "far"), ""))
		if text == "":
			continue
		var age := int(who[3]) if gone else end
		out.append({
			"d": d, "age": age, "gone": gone, "c": int(tie[0]), "text": text, "mem": _last(content, d, str(tie[4])),
			"head": "先走的，那年你 %d 岁" % age if gone else str(names[int(tie[1])]) if int(tie[1]) < names.size() else "",
		})
	out.sort_custom(func(a, b): return a.c > b.c if a.gone == b.gone else not a.gone)
	return out


## 我是几岁走的（TA 比我晚走的那几年，街坊还接着过，轮不到我来数）
static func _left_at(life: Dictionary, me: String, age: int) -> int:
	var ps: Variant = life.get("persons")
	var p: Variant = ps.get(me) if ps is Dictionary else null
	var at: Variant = p.get("diedAtAge") if p is Dictionary else null
	return int(at) if at is float or at is int else age


## 两个人之间末一件做过的事；没做过哪件，光是走动着处深了的，写哪年处成的
static func _last(content: Dictionary, d: Dictionary, mem: String) -> String:
	var all := Book.marks(mem)
	var got := all.filter(func(x): return not str(x[1]).begins_with("_") and not str(x[1]).begins_with("!"))
	if got.is_empty():
		var up := all.filter(func(x): return str(x[1]).begins_with("_"))
		return "%d 岁，处成了%s" % [up[-1][0], str(Book.book(content).names[int(str(up[-1][1]).substr(1))])] if not up.is_empty() else ""
	return "%d 岁，%s" % [got[-1][0], Book.between(content, d, got[-1][1])]


static func add(parent: Container, life: Dictionary, content: Dictionary, me: String) -> Control:
	var list := rows(life, content, me)
	if list.is_empty():
		return null
	var card := Kit.card(P.role_color(me), 44.0)
	card.name = "FolkFarewell"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 22)
	card.add_child(col)
	Kit.title(col, "来送的人" if list.any(func(x): return not x.gone) else "先走的人", P.FS_TITLE)
	var grid := GridContainer.new()
	grid.columns = COLS
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 18)
	col.add_child(grid)
	for x in list:
		var row := Row.new(x, Book.face(content, x.d, x.age), P.role_color(me))
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(row)
	return card


class Row extends Control:
	const FACE := 132.0
	var x: Dictionary
	var face: Texture2D
	var color: Color

	func _init(row: Dictionary, f: Texture2D, c: Color) -> void:
		x = row
		face = f
		color = c
		custom_minimum_size = Vector2(560, FACE + 8.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		accessibility_name = "%s，%s。%s%s" % [Book.called(x.d, x.age), x.head, x.text, x.mem]

	func _draw() -> void:
		var ink := P.INK_MID if x.gone else P.INK
		Paper.sheet(get_canvas_item(), Rect2(2, 2, FACE, FACE), P.PAPER if x.gone else P.PAPER_HI, P.INK, P.SHADE, Vector2(3, 4), 2.6)
		if face != null:
			draw_texture_rect(face, Rect2(6, 6, FACE - 8.0, FACE - 8.0), false, Color(1, 1, 1, 0.55) if x.gone else Color.WHITE)
		var at := FACE + 24.0
		var room := size.x - at
		var w := Kit.text(self, Vector2(at, 38), Book.called(x.d, x.age), P.FS_BODY, ink, false, -1.0, P.display())
		Kit.text(self, Vector2(at + w + 18.0, 37), x.head, P.FS_CAPTION, P.INK_MID if x.gone else color, false, room - w - 18.0)
		Kit.text(self, Vector2(at, 82), x.text, P.FS_LABEL, ink, false, room)
		if x.mem != "":
			Kit.text(self, Vector2(at, 120), x.mem, P.FS_CAPTION, P.INK_MID, false, room)
