extends Control
## 目标面板展开以后的一行：一条线的名字、看什么、两个人各在哪、够没够着（尺的画法在 goal_panel.gd）

const P := preload("res://scripts/ui/palette.gd")
const Money := preload("res://scripts/ui/money.gd")
const GoalPanel := preload("res://scripts/ui/goal_panel.gd")
var line: Dictionary = {}
var theirs := -1.0
var mine_color := P.QING
var theirs_color := P.MEI
var compact := false  ## 小一号（投胎页上「头一道关」那几行）

func _init(p_line: Dictionary, p_theirs: float, p_mine_color: Color, p_theirs_color: Color, p_compact := false) -> void:
	line = p_line
	theirs = p_theirs
	mine_color = p_mine_color
	theirs_color = p_theirs_color
	compact = p_compact
	# 没够着、有本事挪得动的线多一行小字（「有驾照的低 4 分 · 你上了 2/4 回」）
	var hint := not bool(line.get("ok", false)) and GoalPanel.skill_text(line) != ""
	custom_minimum_size = Vector2(0, (76 if compact else 104) + (32 if hint else 0))
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## 数字前头那截小字：看什么（心愿的线是去哪儿做）、够没够着、年代挪了多少。
## 钱的线不写「看积蓄」：右边「11.13 万 / 5.4 万」已经说了是钱
static func by_text(line: Dictionary) -> String:
	var need := int(line.get("need", 0))
	if need <= 0:
		return ""
	var parts: Array = []
	var ok := bool(line.get("ok", false))
	var short := int(line.get("short", 0))  # 线够了、要交的钱还差（服务器 GoalLine.short）
	var wish := line.has("from")  # 心愿的线（服务器 wish.ts）：这截小字是去哪儿做，不是「看什么」
	var by := str(line.get("by", ""))
	if by != "":
		if wish:
			parts.append(by)
		elif str(line.get("unit", "分")) != "块":
			parts.append("看" + by)
		if ok and short > 0:
			parts.append("还差 %s" % Money.text(short))
		elif ok:
			parts.append("了了" if wish else "够着了")
	var out := "  ".join(parts)
	if str(line.get("era", "")) != "":
		out += ("  · " if out != "" else "") + str(line.era)  # 年代挪了这条线（服务器 GoalLine.era：「考大学 +7」）
	return out


## 线名用多大的字：放得下用原来的，放不下一号一号往小里缩，最小到小字那一号
static func name_fs(f: Font, text: String, fs: int, room: float) -> int:
	while fs > P.FS_CAPTION and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 2
	return fs


func _draw() -> void:
	var f := P.font()
	var unit := str(line.get("unit", "分"))
	var need := int(line.get("need", 0))
	var ok := bool(line.get("ok", false))
	var ft := P.FS_LABEL if compact else 34
	var fr := P.FS_LABEL if compact else 30
	var ty := 28.0 if compact else 36.0
	var right := Money.pair(float(line.have), float(need), unit) if need > 0 else ("%d" % int(line.have))
	var rw := f.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, fr).x
	var by := by_text(line)
	var bw := f.get_string_size(by, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x if by != "" else 0.0
	# 线名让着右边那两截字：放不下就小一号（成年以后钱按年写，「11.13 万 / 5.4 万」比原来的「37 / 18 块」长得多，
	# 原来线名固定留 300，小字就压到线名上了）
	var tw := maxf(60.0, size.x - rw - bw - 40.0)
	ft = name_fs(f, str(line.text), ft, tw)
	draw_string(f, Vector2(0, ty), str(line.text), HORIZONTAL_ALIGNMENT_LEFT, tw, ft, P.INK)
	draw_string(f, Vector2(size.x - rw, ty), right, HORIZONTAL_ALIGNMENT_LEFT, -1, fr, P.INK if ok or need == 0 else P.INK_SOFT)
	if by != "":
		draw_string(f, Vector2(size.x - rw - bw - 20, ty - 2.0), by, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION, P.MEI if ok and compact else P.INK_MID)
	GoalPanel.draw_ruler(self, Vector2(8, 58.0 if compact else 76.0), size.x - 16.0, line, theirs, mine_color, theirs_color)
	var sk_text := GoalPanel.skill_text(line) if not ok else ""
	if sk_text != "":
		draw_string(f, Vector2(8, (58.0 if compact else 76.0) + 44.0), "本事 · " + sk_text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 16.0, P.FS_CAPTION, P.INK_MID)
