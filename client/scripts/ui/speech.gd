extends RefCounted
## 对门说的一句话（一个人过时电脑陪着的那个人，server/src/pal.ts，docs/PAL.md）：一张带尖儿的小纸条。
## 人在画面里，纸条冒在头顶上；走出画面了，贴在屏幕边那个圆（hud 的 pointer）旁边。hud.gd 画，main.gd 算位置、管它留多久。
## 话是服务器给的（WORLD actors[role].say = { n, k, t }，n 变了才是新的一句），这里只管摆。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")

const FS := P.FS_LABEL
const PAD := Vector2(18, 12)
const LINE_H := 38.0
const MAX_W := 430.0      ## 一行最多这么宽，再长折成两行
const TAIL := 16.0        ## 尖儿多长
const MARGIN := 14.0      ## 离屏幕边至少这么远
const BREAKS := "，。？！：；、"


## 这一句留多久（秒）：看得完，又不赖着
static func seconds(text: String) -> float:
	return clampf(2.4 + text.length() * 0.16, 3.2, 6.5)


## 服务器这一回带来的 say 是不是新的一句。seen：上回看到的序号（-1 是刚进来，还没看过）。
## 刚进来时手里那句是进来以前说的，不再冒一回；序号变小了是房间重新拉起来了，照新的算
static func is_new(seen: int, say: Dictionary) -> bool:
	if say.is_empty() or str(say.get("t", "")) == "":
		return false
	var n := int(say.get("n", 0))
	return seen >= 0 and n != seen


## 折行：一行放得下就一行；放不下，在靠中间的标点后面折；没有标点就对半折。最多两行
static func lines(f: Font, text: String, max_w := MAX_W) -> PackedStringArray:
	if f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x <= max_w:
		return PackedStringArray([text])
	var mid := text.length() / 2.0
	var cut := -1
	for i in range(1, text.length() - 1):
		if BREAKS.contains(text[i - 1]) and (cut < 0 or absf(i - mid) < absf(cut - mid)):
			cut = i
	if cut < 0:
		cut = int(ceil(mid))
		# 别把标点甩到下一行的行首
		while cut < text.length() - 1 and BREAKS.contains(text[cut]):
			cut += 1
	return PackedStringArray([text.substr(0, cut), text.substr(cut)])


## 纸条多大
static func size_of(f: Font, text: String) -> Vector2:
	var w := 0.0
	var ls := lines(f, text)
	for l in ls:
		w = maxf(w, f.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x)
	return Vector2(w, ls.size() * LINE_H) + PAD * 2.0


## 纸条摆在哪：尖儿指着 anchor（头顶上那一点，或者屏幕边那个圆），纸条在它的 side 那一侧（Vector2.UP 是上面），不出 view
static func rect_at(anchor: Vector2, size: Vector2, view: Rect2, side := Vector2.UP) -> Rect2:
	var c := anchor + side * (TAIL + (size.y if absf(side.y) > absf(side.x) else size.x) / 2.0)
	var r := Rect2(c - size / 2.0, size)
	r.position.x = clampf(r.position.x, view.position.x + MARGIN, maxf(view.position.x + MARGIN, view.end.x - MARGIN - size.x))
	r.position.y = clampf(r.position.y, view.position.y + MARGIN, maxf(view.position.y + MARGIN, view.end.y - MARGIN - size.y))
	return r.abs()


## 画：纸条、朝着 anchor 的尖儿、字。color 是说话那个人的颜色（垫在纸条底下的那一层）
static func draw(c: CanvasItem, f: Font, text: String, anchor: Vector2, view: Rect2, color: Color, side := Vector2.UP) -> Rect2:
	var r := rect_at(anchor, size_of(f, text), view, side)
	var near := Vector2(clampf(anchor.x, r.position.x + 20.0, r.end.x - 20.0), clampf(anchor.y, r.position.y + 10.0, r.end.y - 10.0))
	var dir := anchor - near
	if dir.length() > 6.0:
		var n := dir.normalized().orthogonal() * 11.0
		var tip := near + dir.limit_length(TAIL + 14.0)
		c.draw_colored_polygon(PackedVector2Array([tip, near + n, near - n]), P.PAPER_HI)
		c.draw_line(tip, near + n, P.INK, P.LINE, true)
		c.draw_line(tip, near - n, P.INK, P.LINE, true)
	Kit.draw_sheet(c, r, color, 5.0)
	# 尖儿接着纸条的那一截盖掉边线
	if dir.length() > 6.0:
		var n2 := dir.normalized().orthogonal() * 9.0
		c.draw_line(near + n2, near - n2, P.PAPER_HI, P.LINE + 2.0)
	var ls := lines(f, text)
	for i in ls.size():
		Kit.text(c, r.position + PAD + Vector2(0, LINE_H * i + 28.0), ls[i], FS, P.INK)
	return r
