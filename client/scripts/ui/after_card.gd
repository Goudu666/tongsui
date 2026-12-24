extends RefCounted
## 自己那件事（solo）选完以后的结果卡：选了什么、发生了什么（下文）、身上变了什么。
## 下文是内容里一个选项一句话（content/after/*.yaml，docs/AFTER.md），服务器结算时写进日志条目的 text；
## 变了什么是服务器比出来的（日志条目的 got，sim.ts → lifeGot）。没有下文的事不弹卡，变了的数一行字带过。
## 只管摆内容，弹窗和按钮由 main.gd 摆。

const P := preload("res://scripts/ui/palette.gd")
const Money := preload("res://scripts/ui/money.gd")
const Kit := preload("res://scripts/ui/kit.gd")

## 小签的先后：先是这个人（三项、运气），再是今天的状态，最后是钱和两个人之间
const ORDER := ["body", "mind", "charm", "luck", "mood", "energy", "hunger", "money", "close", "sync"]
const NAMES := {
	"body": "体魄", "mind": "心智", "charm": "魅力", "luck": "运气",
	"mood": "心情", "energy": "精力", "hunger": "饱腹", "money": "钱", "close": "亲近", "sync": "默契",
}
## 三项和运气按百分制带一位小数（和成长账一个口径），别的是整数
const FINE := ["body", "mind", "charm", "luck"]


## got（{ body: 1.2, mood: -3 }）排成小签：[{ "text": "体魄 +1.2", "up": true }]。没变的、认不得的不出
static func tags(got: Variant) -> Array:
	var out: Array = []
	if not got is Dictionary:
		return out
	for k in ORDER:
		if not got.has(k) or not (got[k] is float or got[k] is int):
			continue
		var v := float(got[k])
		if is_zero_approx(v):
			continue
		if k == "money":
			# 钱带单位，成年以后按年写（ui/money.gd）：「钱 −2 块」「钱 +2400 块」
			if str(Money.parts(v)[0]) != "0":
				out.append({"text": "%s %s" % [NAMES[k], Money.signed_text(v)], "up": v > 0})
			continue
		var num := ("%.1f" % absf(v)) if k in FINE and not is_equal_approx(absf(v), roundf(absf(v))) else str(int(roundf(absf(v))))
		if num == "0":
			continue
		out.append({"text": "%s %s%s" % [NAMES[k], "+" if v > 0 else "−", num], "up": v > 0})
	return out


## 一行字的写法（没有下文的事用它带过）：「心情 +2 · 亲近 +1」
static func line(got: Variant) -> String:
	var parts: Array = []
	for t in tags(got):
		parts.append(str(t.text))
	return " · ".join(parts)


## 往 parent 里摆：页眉（哪一天 · 哪件事）、选的那一项、下文、变了什么
static func build(parent: Container, e: Dictionary, me: String, title: String, option_text: String, nature := "", my_name := "") -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	parent.add_child(head)
	Kit.chip(head, title if title != "" else "这件事", P.role_color(me))
	var when := Kit.label(head, str(e.get("label", "")), 30, P.INK_SOFT)
	when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if option_text != "":
		Kit.label(parent, option_text, P.FS_BODY, P.INK_MID)
	Kit.rule(parent, Color(P.INK, 0.25))
	Kit.label(parent, str(e.get("text", "")), 44, P.INK)
	if e.get("aside") is Dictionary:  # 对方插过手：听没听（duet/aside_ui.gd）
		var said := str(e.aside.get("line", ""))
		if my_name != "":  # 长卷上两个人都写名字；自己这张卡上，自己是「你」
			said = said.replace(my_name, "你")
		Kit.label(parent, said, P.FS_BODY, P.role_color(str(e.aside.get("by", me))))
	add_tags(parent, mine(e, me), me, nature)


## 变了什么的那排小签（检定的结果卡也用）
static func add_tags(parent: Container, got: Variant, me: String, nature := "") -> void:
	var list := tags(got)
	if list.is_empty() and nature == "":
		return
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 8)
	parent.add_child(row)
	if nature != "":  # 这一项写着哪样性子（docs/NATURE.md）：一回一回攒下来，就是「你是个什么样的人」
		Kit.chip(row, nature, P.INK, P.FS_LABEL)
	for t in list:
		Kit.chip(row, str(t.text), P.role_color(me) if bool(t.up) else P.INK_SOFT, P.FS_LABEL)


## 日志条目里我的那份 got
static func mine(e: Dictionary, me: String) -> Variant:
	var all: Variant = e.get("got")
	return all.get(me) if all is Dictionary else null
