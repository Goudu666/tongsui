extends RefCounted
## 心思（服务器 server/src/focus.ts，设计说明见 docs/FOCUS.md）：把服务器给的数理成界面要摆的东西。
## 都是不带状态的函数，不画（单测 unit_focus.gd）。画在 focus_sheet.gd，什么时候递、怎么收由 focus_ui.gd 定。

const P := preload("res://scripts/ui/palette.gd")
## 刻在章上的那个字
const MARK := {"study": "书", "body": "跑", "people": "人", "you": "伴", "earn": "钱", "craft": "艺", "home": "家", "free": "逛"}
## 卡上那几个箭头的叫法（focus.yaml 的 up / down）
const MARK_NAME := {"mind": "心智", "body": "体魄", "charm": "魅力", "luck": "新鲜事", "mood": "心情", "energy": "精力", "money": "钱", "close": "亲近", "skill": "本事", "kid": "孩子"}
## 自己翻页等多久（秒）：收工页看一眼就够；结果卡按字数，看得慢的人碰一下就停住
const DAY_SECS := 5.0
const RESULT_SECS := 3.5
const CHAR_SECS := 0.09
const RESULT_MAX := 14.0


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


static func _list(v: Variant) -> Array:
	return v if v is Array else []


## 服务器 WORLD.focus 里这个人的那一份（旧服务器不发就是空的）
static func view_of(world: Dictionary, role: String) -> Dictionary:
	return _dict(_dict(world.get("focus")).get(role))


static func find(content: Dictionary, id: String) -> Dictionary:
	for f in _list(_dict(content.get("focus")).get("list")):
		if str(f.get("id", "")) == id:
			return f
	return {}


## 摆得出来的几样，按内容里的先后
static func choices(content: Dictionary, view: Dictionary) -> Array:
	var can := _list(view.get("can"))
	return _list(_dict(content.get("focus")).get("list")).filter(func(f): return can.has(str(f.get("id", ""))))


## 这个年纪怎么叫
static func name_of(f: Dictionary, stage: String) -> String:
	var n := _dict(f.get("name"))
	return str(n.get(stage, n.get("all", "")))


static func mark(f: Dictionary) -> String:
	return str(MARK.get(str(f.get("id", "")), "心"))


static func marks(f: Dictionary, k: String) -> String:
	return "、".join(_list(f.get(k)).map(func(x): return str(MARK_NAME.get(str(x), str(x)))))


## 照这样过下去：{ text: "这样过下去　62 → 84", hit: 够得着没有, line: "重点高中 80 分" }，算不出来是空的
static func aim_of(view: Dictionary, id: String) -> Dictionary:
	var a := _dict(_dict(view.get("aim")).get(id))
	if a.is_empty():
		return {}
	var have := int(a.get("have", 0))
	var to := int(a.get("to", 0))
	var need := int(a.get("need", 0))
	return {"have": have, "to": to, "need": need, "hit": to >= need, "gate": str(a.get("gate", "")), "line": str(a.get("line", ""))}


static func aim_text(a: Dictionary) -> String:
	if a.is_empty():
		return ""
	if int(a.have) >= int(a.need):
		return "%s的线已经够了" % str(a.gate)
	return "%s %d → %d，要 %d" % [str(a.gate), int(a.have), int(a.to), int(a.need)]


## 上一段过得怎么样，两句话：[「6 岁到 9 岁，心思在满街疯跑上」, 「体魄 +21，心智 +3。最常做的是踢球，和 TA 一起过了 30 个钟头」]
static func recap(content: Dictionary, last: Dictionary, their_name: String) -> Array:
	var f := find(content, str(last.get("id", "")))
	if f.is_empty() or int(last.get("n", 0)) < 1:
		return []
	var from := int(last.get("from", 0))
	var head := "%d 岁到 %d 岁，心思在「%s」上" % [from, int(last.get("to", from)), name_of(f, stage_at(from))]
	var bits: Array = []
	var d := _dict(last.get("d"))
	for k in ["mind", "body", "charm"]:
		var v := int(round(float(d.get(k, 0.0)) * 10.0))
		if v != 0:
			bits.append("%s %s%d" % [P.STAT_NAME[k], "+" if v > 0 else "−", absi(v)])
	var close := int(last.get("close", 0))
	if close != 0:
		bits.append("亲近 %s%d" % ["+" if close > 0 else "−", absi(close)])
	var tail: Array = []
	if str(last.get("top", "")) != "":
		tail.append("做得最多的是%s" % str(last.top))
	if float(last.get("tg", 0)) >= 60.0:
		tail.append("有不少工夫和%s在一块儿" % their_name if float(last.tg) >= 600.0 else "和%s搭过几回伴" % their_name)
	var line := "　".join(bits)
	if not tail.is_empty():
		line += ("。" if line != "" else "") + "，".join(tail) + "。"
	return [head, line]


static func stage_at(age: int) -> String:
	if age < 12:
		return "childhood"
	if age < 18:
		return "teen"
	if age < 30:
		return "young"
	return "middle" if age < 60 else "old"


## 自己翻页等几秒。chars 是卡上一共多少个字
static func turn_secs(day: bool, chars: int) -> float:
	return DAY_SECS if day else clampf(RESULT_SECS + chars * CHAR_SECS, RESULT_SECS, RESULT_MAX)


## 大按钮上那行小字：「念书 · 多长 12%」
static func auto_sub(content: Dictionary, view: Dictionary, stage: String) -> String:
	var f := find(content, str(view.get("id", "")))
	if f.is_empty():
		return ""
	var x := int(view.get("x", 0))
	return "心思在：" + name_of(f, stage) + (" · 劲头 +%d%%" % x if x > 0 else "")
