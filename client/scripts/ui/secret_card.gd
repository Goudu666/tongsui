extends RefCounted
## 没告诉 TA 的事（服务器 secret.ts，content/secrets.yaml，说明见 docs/WANTS.md 第三节）。
## 过日子的时候：TA 瞒着我的那几件，服务器只发来一条 kind: hush，这里出一句提示。
## 走完一辈子：两个人各瞒过什么，摆在「一生」那张纸底下。我一直不知道的先折着，自己点开。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")


## 当时能看见的就这一句
static func hush_line(who: String) -> String:
	return "%s有件事，没跟你说。" % who


## 快照里的 secrets → 一行一件：{ role, age, text, note, sealed }。sealed：TA 的事，我到走也不知道
static func rows(life: Dictionary, names: Dictionary, me: String) -> Array:
	var out: Array = []
	var list: Variant = life.get("secrets")
	for x in list if list is Array else []:
		if not x is Dictionary or str(x.get("text", "")) == "":
			continue
		var role := str(x.get("role", ""))
		var other := "mei" if role == "qing" else "qing"
		var note := "%s到最后也不知道" % str(names.get(other, "TA"))
		if x.get("knew") == true:
			var at: Variant = x.get("knewAge")
			var when := "%d 岁" % int(at) if at is float or at is int else "后来"
			note = ("%s %s自己说的" if x.get("told") == true else "%s %s知道的") % [str(names.get(role if x.get("told") == true else other, "TA")), when]
		out.append({"role": role, "age": int(x.get("age", 0)), "text": str(x.text), "note": note, "sealed": role != me and x.get("knew") != true})
	return out


## 摆成一张卡。一件都没有就什么也不摆，返回 null
static func add(parent: Container, life: Dictionary, names: Dictionary, me: String) -> Control:
	var list := rows(life, names, me)
	if list.is_empty():
		return null
	var card := Kit.card(P.OVERLAP, 44.0)
	card.name = "SecretCard"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 22)
	card.add_child(col)
	Kit.title(col, "没告诉 TA 的事", P.FS_TITLE)
	for i in list.size():
		if i > 0:
			Kit.rule(col, Color(P.INK, 0.25), 1.5)
		_row(col, list[i], names)
	return card


static func _row(col: Container, x: Dictionary, names: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	col.add_child(row)
	var age := Kit.label(row, "%d 岁" % x.age, P.FS_BODY, P.role_color(x.role))
	age.custom_minimum_size.x = 120.0
	age.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN  # Kit.label 默认撑满，会和右边的字对半分
	age.autowrap_mode = TextServer.AUTOWRAP_OFF
	age.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 6)
	row.add_child(side)
	if not x.sealed:
		_open(side, x)
		return
	var b := Kit.button(side, "%s有件事没跟你说。点开看" % str(names.get(x.role, "TA")), func(): pass)
	Kit.make_quiet(b)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.autowrap_mode = TextServer.AUTOWRAP_OFF
	b.pressed.connect(func():
		b.hide()
		b.queue_free()
		_open(side, x)
		side.modulate.a = 0.0
		side.create_tween().tween_property(side, "modulate:a", 1.0, 0.6))


static func _open(side: Container, x: Dictionary) -> void:
	Kit.label(side, x.text, P.FS_BODY, P.INK)
	Kit.label(side, x.note, P.FS_LABEL, P.INK_MID)
