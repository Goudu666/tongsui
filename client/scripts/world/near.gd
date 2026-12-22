extends RefCounted
## 两个人住得多近：快照里的 life.abode（谁生在哪张图上，服务器 birth.ts，设计见 docs/BIRTH.md）落到内容表上。
##
## 内容是按「两户门对门」写的：building 图上左边是阿青家、右边是阿梅家，文案里管 TA 叫「对门」。
## 投胎以后两个人多半不住一处，fit() 就照这一世的住处改一份副本给客户端用：
##   图    没有认识的人住的那一处，出口不画；自己家那张图上另一户是「别人家」，屋里的点位不摆；一落地就在自己家床边
##   文案  整段换掉的写在内容里（那一条旁边的 apart: { 字段: 新的 }）；剩下的「对门」换成「TA」
## 真对门（老存档、两个人都投到老楼）文案一个字不动，只是别处人家的出口不画。

const OLD_HOME := "building"
const STRANGER := "别人家"
## 按顺序一条条换：[正则, 换成什么]。「住对门」是两个人约好的事，留着
const RULES := [
	["(?<![住门])对门(家|爸|妈|的门)", "TA$1"],
	["去对门", "去找TA"], ["敲对门", "敲TA家的门"],
	["对门的(说|问|笑)", "TA$1"],
	["(?<![住门])对门", "TA"],
]
static var _rules: Array = []


## 两个人是不是真住对门。没有 abode（旧服务器、离线逛逛）就是
static func next_door(abode: Variant) -> bool:
	return not abode is Dictionary or home_of(abode, "qing") == home_of(abode, "mei")


## 这个人住哪张图
static func home_of(abode: Variant, role: String) -> String:
	return str((abode as Dictionary).get(role, OLD_HOME)) if abode is Dictionary else OLD_HOME


## 这一世用的内容（base 不改）
static func fit(base: Dictionary, abode: Variant) -> Dictionary:
	if base.is_empty():
		return base
	var out: Dictionary = base.duplicate() if next_door(abode) else _reword(base)
	if out.has("map"):
		out.map = _fit_map(out.map, abode)
	return out


## 服务器发来的一句话（提示、日志），两个人不住一处时换掉「对门」
static func say(text: String, abode: Variant) -> String:
	return text if next_door(abode) else plain(text)


## 服务器发来的一串日志，同上
static func say_all(entries: Array, abode: Variant) -> Array:
	return entries if next_door(abode) else _reword(entries)


## 长卷和一生小结的卷首：「河畔里 · 住对门」，不住一处就把两处都写上
static func where_line(content: Dictionary, abode: Variant) -> String:
	if next_door(abode):
		return "河畔里 · 住对门"
	return "%s · %s" % [place_of(content, abode, "qing"), place_of(content, abode, "mei")]


static func place_of(content: Dictionary, abode: Variant, role: String) -> String:
	return str(tier_of(content, home_of(abode, role)).get("place", "河畔里"))


## 住这张图的是第几等人家（content.birth.tiers 那一条），没有是 {}
static func tier_of(content: Dictionary, home: String) -> Dictionary:
	var birth: Variant = content.get("birth")
	for t in (birth.get("tiers", []) if birth is Dictionary else []):
		if str(t.home) == home:
			return t
	return {}


static func plain(text: String) -> String:
	if not text.contains("对门"):
		return text
	if _rules.is_empty():
		for r in RULES:
			_rules.append([RegEx.create_from_string(r[0]), r[1]])
	for r in _rules:
		text = (r[0] as RegEx).sub(text, r[1], true)
	return text


static func _reword(v: Variant) -> Variant:
	if v is String:
		return plain(v)
	if v is Array:
		return (v as Array).map(_reword)
	if v is Dictionary:
		var out := {}
		for k in v:
			if k != "apart":
				out[k] = _reword(v[k])
		var own: Variant = v.get("apart")
		if own is Dictionary:
			out.merge(own, true)
		return out
	return v


static func _fit_map(map: Dictionary, abode: Variant) -> Dictionary:
	var homes := {}  # 是人家的图 -> 谁住这儿
	for sc in map.get("scenes", []):
		if bool(sc.get("home", false)):
			homes[str(sc.id)] = ["qing", "mei"].filter(func(r): return home_of(abode, r) == str(sc.id))
	if homes.is_empty():
		return map
	var out := map.duplicate()
	var shut := {}
	out.zones = map.get("zones", []).map(func(z):
		var who: Variant = homes.get(str(z.get("scene", "")))
		if who == null or not z.get("owner") is String or (who as Array).has(str(z.owner)):
			return z
		shut[str(z.id)] = true
		var other: Dictionary = z.duplicate()
		other.erase("owner")
		other.name = STRANGER
		return other)
	out.spots = map.get("spots", []).filter(func(sp): return not shut.has(str(sp.get("zone", ""))))
	out.exits = map.get("exits", []).filter(func(ex):
		var who: Variant = homes.get(str(ex.get("to", "")))
		return who == null or not (who as Array).is_empty())
	var spawn: Dictionary = map.get("spawn", {}).duplicate()
	for r in spawn:
		var bed := _bed(out, home_of(abode, r), r)
		if home_of(abode, r) != OLD_HOME and not bed.is_empty():
			spawn[r] = [bed.at[0], bed.at[1]]
	out.spawn = spawn
	return out


static func _bed(map: Dictionary, scene: String, role: String) -> Dictionary:
	var mine := {}
	for z in map.get("zones", []):
		if str(z.get("scene", "")) == scene and str(z.get("owner", "")) == role:
			mine[str(z.id)] = true
	for sp in map.get("spots", []):
		if mine.has(str(sp.get("zone", ""))) and (sp.get("actions", []) as Array).has("sleep"):
			return sp
	return {}
