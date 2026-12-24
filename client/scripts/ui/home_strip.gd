extends Control
## 投胎页最上头那条「户口簿」：两个人各一格，生在什么人家、住哪儿、靠什么过日子，右头盖着「定了」的章。
## 家境一落地就定死，重抽换的是底下那张出生证，所以这儿没有任何能按的东西（字段见 docs/HOME.md，快照 rolls[role].home）。
## 旧服务器不发 home：of() 给空的，投胎页就不摆这一条。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")

const H := 158.0
const TIERS := 5

var rows: Array = []  ## [{ who, color, home, fam }]，左边是我；fam 是哪一户
var _t := 0.0


## rolls 里有 home 才有这一条
static func of(rolls: Dictionary, names: Dictionary, me: String, other: String, families: Array = []) -> Array:
	var out: Array = []
	for role in [me, other]:
		var r: Variant = rolls.get(role)
		if not r is Dictionary or not (r as Dictionary).get("home") is Dictionary:
			return []
		var fam := ""
		for f in families:
			if str(f.id) == str(r.get("familyId", "")):
				fam = str(f.name)
		out.append({"who": str(names.get(role, P.ROLE_NAME[role])), "color": P.role_color(role), "home": r.home, "fam": fam})
	return out


func _init(p_rows: Array, played := false) -> void:
	rows = p_rows
	_t = 9.0 if played else 0.0
	custom_minimum_size = Vector2(0, H + 8.0)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _t > 1.2:
		set_process(false)


func _draw() -> void:
	var ci := get_canvas_item()
	var r := Rect2(0, 0, size.x - 6.0, H)
	Paper.sheet(ci, r, P.PAPER_HI, P.INK, P.SHADE, Vector2(4, 6), 3.4)
	var half := r.size.x / 2.0
	# 中缝：一本翻开的簿子，两颗钉
	Paper.stroke(ci, PackedVector2Array([Vector2(half, 8), Vector2(half, H - 8.0)]), P.INK, 2.4, false, 2.0)
	for y in [40.0, H - 40.0]:
		draw_line(Vector2(half - 7.0, y), Vector2(half + 7.0, y), P.INK_MID, 3.0, true)
	for i in rows.size():
		_half(Rect2(half * i, 0, half, H), rows[i], i)


func _half(r: Rect2, row: Dictionary, i: int) -> void:
	var home: Dictionary = row.home
	var x := r.position.x + 30.0
	var right := r.end.x - 150.0
	var color: Color = row.color
	# 谁家
	var df := P.display()
	var ww := df.get_string_size(str(row.who), HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 28.0
	Paper.slab(get_canvas_item(), Rect2(x, 14, ww, 38), color, 4.0)
	draw_string(df, Vector2(x + 14.0, 43), str(row.who), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, P.PAPER_HI)
	Kit.text(self, Vector2(x + ww + 16.0, 43), "生在", P.FS_CAPTION, P.INK_MID)
	# 家境：最大的两个字；后头五级台阶，站在第几级
	var sf := P.serif()
	var nw := Kit.text(self, Vector2(x, 109), str(home.get("name", "")), 56, P.INK, false, -1.0, sf)
	var tier := clampi(int(home.get("tier", 0)), 0, TIERS - 1)
	var sx := x + nw + 24.0
	for k in TIERS:
		var h := 14.0 + k * 8.0
		var b := Rect2(sx + k * 21.0, 108.0 - h, 17.0, h)
		Paper.slab(get_canvas_item(), b, P.INK if k <= tier else P.PAPER_DARK, 2.0)
	var px := sx + TIERS * 21.0 + 18.0
	Kit.text(self, Vector2(px, 78), "住" if str(home.get("place", "")) != "" else "", P.FS_CAPTION, P.INK_MID)
	Kit.text(self, Vector2(px, 108), str(home.get("place", "")), P.FS_LABEL, P.INK, false, right - px, df)
	Kit.text(self, Vector2(x, 142), str(home.get("line", "")), P.FS_CAPTION, P.INK_MID, false, r.end.x - x - 24.0)
	# 章：落地就定了，盖下来
	var k := clampf((_t - 0.35 - i * 0.16) / 0.13, 0.0, 1.0)
	if k <= 0.0:
		return
	var s := lerpf(1.9, 1.0, 1.0 - pow(1.0 - k, 3.0))
	var at := Vector2(r.end.x - 82.0, 62.0)
	draw_set_transform(at, -0.16 + i * 0.09, Vector2(s, s))
	Paper.ring(get_canvas_item(), Vector2.ZERO, 45.0, Color(P.MEI, k * 0.9), 4.0, i + 2.0)
	var top := str(home.get("rank", ""))
	for l in [[top, -4.0], ["定了", 27.0]]:
		var w := sf.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 29).x
		draw_string(sf, Vector2(-w / 2.0, l[1]), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 29, Color(P.MEI, k * 0.9))
	draw_set_transform(Vector2.ZERO)
