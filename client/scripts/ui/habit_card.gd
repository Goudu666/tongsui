extends RefCounted
## 习惯（服务器 server/src/habit.ts，设计说明见 docs/HABIT.md）：把服务器给的数理成界面要摆的东西。
## 都是不带状态的函数，不画（单测 unit_habit.gd）。画在 habit_sheet.gd，摆在哪由 habit_ui.gd、stat_strip.gd、juice.gd 定。

const P := preload("res://scripts/ui/palette.gd")
const KEYS := ["body", "mind", "charm"]
## 差这么几分以内，收工那一页才提一句（再远就不是「明天」的事了）
const SOON := 10
const MARK := {"legs": "腿", "sleep": "觉", "busy": "忙", "dawn": "晨", "grit": "扛", "streak": "气", "stroll": "步", "go": "走", "tough": "力",
	"sit": "坐", "ask": "问", "fresh": "新", "calm": "稳", "link": "通", "quick": "快", "ledger": "账", "late": "书", "sure": "数",
	"letgo": "忘", "sweet": "甜", "laugh": "笑", "miss": "念", "copy": "学", "earn": "事", "guide": "带", "easy": "心", "hand": "手"}


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


static func _list(v: Variant) -> Array:
	return v if v is Array else []


static func defs(content: Dictionary) -> Dictionary:
	return _dict(content.get("habits"))


static func find(content: Dictionary, id: String) -> Dictionary:
	for h in _list(defs(content).get("list")):
		if str(h.get("id", "")) == id:
			return h
	return {}


## 服务器 WORLD.habits 里这个人的那一份（旧服务器不发就是空的）
static func view_of(world: Dictionary, role: String) -> Dictionary:
	return _dict(_dict(world.get("habits")).get(role))


static func offer_of(view: Dictionary) -> Dictionary:
	return _dict(view.get("offer"))


## 这道坎上摆的三个
static func choices(content: Dictionary, offer: Dictionary) -> Array:
	return _list(defs(content).get("list")).filter(func(h): return not offer.is_empty() and str(h.get("stat", "")) == str(offer.get("stat")) and int(h.get("tier", 0)) == int(offer.get("tier", -1)))


## 第几道坎：{ need: 60（百分制）, age, name: "结实" }
static func tier_of(content: Dictionary, stat: String, tier: int) -> Dictionary:
	var tiers := _list(defs(content).get("tiers"))
	if tier < 1 or tier > tiers.size():
		return {}
	var t: Dictionary = tiers[tier - 1]
	return {"need": int(round(float(t.get("need", 0)) * 10.0)), "age": int(t.get("age", 0)), "name": str(_dict(t.get("name")).get(stat, ""))}


## 「走路快 20%」→「20%」：台阶上写的那个数，直接从服务器给的那句话里取，不另算一遍
static func amount(does: String) -> String:
	var re := RegEx.create_from_string("[0-9]+(\\.[0-9]+)?%?")
	var hit := re.search(does)
	return hit.get_string() if hit != null else ""


static func mark(h: Dictionary) -> String:
	return str(MARK.get(str(h.get("id", "")), str(h.get("name", "")).left(1)))


## 三项各三道坎，一格一格理好：[{ stat, tier, need, age, name, state, …}]，state：
##   got   养成了（habit 整条、lv 第几档、years 养了几年、left 再养几年长一档，到头了是 0）
##   due   这会儿就能挑
##   wait  分够了，岁数没到，或者今天已经养成过一个
##   far   还差几分（gap）
## points：这个人的三项（百分制）
static func slots(content: Dictionary, view: Dictionary, points: Dictionary, age: int) -> Array:
	var got := {}
	for g in _list(view.get("got")):
		if g is Array and g.size() >= 3:
			var h := find(content, str(g[0]))
			if not h.is_empty():
				got["%s%d" % [h.stat, int(h.tier)]] = [h, int(g[1]), int(g[2])]
	var offer := offer_of(view)
	var years := _list(defs(content).get("years"))
	var out: Array = []
	for stat in KEYS:
		for i in _list(defs(content).get("tiers")).size():
			var t := tier_of(content, stat, i + 1)
			var s := {"stat": stat, "tier": i + 1, "need": t.need, "age": t.age, "name": t.name, "gap": maxi(0, int(t.need) - int(floor(float(points.get(stat, 0)) + 0.001)))}
			var g: Variant = got.get("%s%d" % [stat, i + 1])
			if g != null:
				s.state = "got"
				s.habit = g[0]
				s.lv = g[1]
				s.years = maxi(0, age - int(g[2]))
				s.left = maxi(1, int(years[g[1]]) - int(s.years)) if int(g[1]) < years.size() else 0
			elif str(offer.get("stat", "")) == stat and int(offer.get("tier", 0)) == i + 1:
				s.state = "due"
			else:
				s.state = "wait" if int(s.gap) == 0 else "far"
			out.append(s)
	return out


## 一格底下那行小字
static func slot_note(s: Dictionary, age: int) -> String:
	match str(s.state):
		"got":
			var l := "养了 %d 年" % int(s.years) if int(s.years) > 0 else "刚养成"
			return l + (" · 再有 %d 年更灵" % int(s.left) if int(s.left) > 0 else " · 养到家了")
		"due":
			return "过了 %d 分，挑一个" % int(s.need)
		"wait":
			return "%d 岁起" % int(s.age) if age < int(s.age) else "分够了，过一天再挑"
	var note := "还差 %d 分" % int(s.gap)
	return note + (" · %d 岁起" % int(s.age) if age < int(s.age) else "")


## 收工那一页提的一句：离哪道坎最近。有等着挑的、都还远着就是空的
static func soon_text(content: Dictionary, view: Dictionary, points: Dictionary, age: int) -> String:
	if view.is_empty() or not offer_of(view).is_empty():
		return ""
	var best := {}
	for s in slots(content, view, points, age):
		if str(s.state) == "far" and age >= int(s.age) and int(s.gap) <= SOON and (best.is_empty() or int(s.gap) < int(best.gap)):
			best = s
	return "" if best.is_empty() else "%s再长 %d 分，就能养成一个习惯" % [P.STAT_NAME[best.stat], int(best.gap)]


## 做完一件事，是哪几个习惯帮上了忙（服务器 did.hb）：[小字, 大字, "hb"]，最多两张，帮得多的在前
static func did_tags(content: Dictionary, did: Dictionary) -> Array:
	var rows := _list(did.get("hb")).filter(func(x): return x is Array and x.size() >= 2 and not find(content, str(x[0])).is_empty())
	rows.sort_custom(func(a, b): return float(a[1]) > float(b[1]))
	var out: Array = []
	for x in rows.slice(0, 2):
		out.append([str(find(content, str(x[0])).name), "+%d%%" % int(x[1]) if int(x[1]) > 0 else "管用", "hb"])
	return out


## 走路快几成（1 是照常）。只有自己这台客户端管走多快，服务器只限速
static func walk_factor(content: Dictionary, view: Dictionary) -> float:
	for g in _list(view.get("got")):
		if g is Array and g.size() >= 2:
			var h := find(content, str(g[0]))
			if str(h.get("fx", "")) == "walk":
				var v := _list(h.get("v"))
				return 1.0 + float(v[mini(int(g[1]), v.size() - 1)])
	return 1.0


static func info(e: Dictionary) -> Dictionary:
	return _dict(e.get("habit"))
