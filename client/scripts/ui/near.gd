extends RefCounted
## 两个人住得多近：快照里的 life.abode（谁生在哪张图上，服务器 birth.ts，设计见 docs/BIRTH.md）落到内容表上。
##
## 内容是按「两户门对门」写的：building 图上左边是阿青家、右边是阿梅家，文案里管 TA 叫「对门」。
## 投胎以后两个人多半不住一处，fit() 就照这一世的住处改一份副本给客户端用：
##   图    没有认识的人住的那一处，出口不画；自己家那张图上另一户是「别人家」，屋里的点位不摆；一落地就在自己家床边
##   文案  整段换掉的写在内容里（那一条旁边的 apart: { 字段: 新的 }）；剩下的「对门」换成「TA」
## 真对门（老存档、两个人都投到老楼）文案一个字不动，只是别处人家的出口不画。

const P := preload("res://scripts/ui/palette.gd")
const OLD_HOME := "building"
const STRANGER := "别人家"
## 「对门」怎么换（故事线程照全部内容跑过一遍定的）：[正则, 换成什么]，从上到下依次换，前头的窄、后头的宽。
## 「住对门」「三楼对门」是两个人约好的事、写死的地址，留着。可有可无的那一截写成 ((?:…)?)：空着的捕获组 Godot 会当出错
const NOT := "(?<!住)(?<!住在)(?<!三楼)"
const RULES := [
	["「对门」", "「TA」"],
	["你对门那位", "你那个同岁的"],
	[NOT + "对门那(个|孩子|位)", "TA"],
	[NOT + "挂在对门(?=[。，」]|$)", "挂在TA家"],
	[NOT + "(去|来|到)对门(窗台|门口|楼下|吃|蹭)", "$1TA家$2"],
	[NOT + "敲((?:了|开了|开|响了)?)对门(的|那扇|家的|家)?门", "敲$1TA家的门"],
	[NOT + "敲((?:了|开了|开|响了)?)对门(?!家|屋|那)", "敲$1TA家的门"],
	[NOT + "(看|瞧)对门的(?=[。，」]|$)", "$1TA的"],
	[NOT + "对门的(门牌|门框|门|窗户|窗台|灯|铺子|把手|门把)", "TA家的$1"],
	[NOT + "对门的(那扇门|那扇窗|那一格)", "TA家$1"],
	[NOT + "对门的(报纸|名字|耳朵|胳膊|手|表|茶缸|生日|事|两套|后脑勺|肩膀|怀|眼色)(?!往|把)", "TA的$1"],
	[NOT + "对门的", "TA"],
	[NOT + "(?<=[去到来])对门(家|屋里|那屋)", "TA$1"],
	[NOT + "(冲|扎|拐|溜|躲|跑|送|端|揣|拿|抱|拎|带|搬|领|扛)(到|回)了?对门", "$1$2TA家"],
	[NOT + "(去|来)对门", "$1找TA"],
	[NOT + "在对门(?=吃|住|睡|待|写|坐|门口)", "在TA家"],
	[NOT + "从对门", "从TA家"],
	[NOT + "对门那扇(窗|门)", "TA家那扇$1"],
	[NOT + "对门(家|妈|爸|屋|那屋)", "TA$1"],
	[NOT + "对门两家", "你们两家"],
	[NOT + "(?<!门)对门", "TA"],
	# 两个人不住一栋楼：「叫 TA 下楼」走不通
	["(叫|喊|约|拉)(了?)TA下楼", "$1$2TA出来"],
	# 「TA」和汉字之间空一格，和界面上别处的写法一样（「和 TA 一起」）
	["(?<=[\\x{4e00}-\\x{9fff}])TA(?=[\\x{4e00}-\\x{9fff}])", " TA "],
	["(?<=[\\x{4e00}-\\x{9fff}])TA", " TA"],
	["TA(?=[\\x{4e00}-\\x{9fff}])", "TA "],
]
## 住大杂院的没有楼：没写在哪儿发生的、各自的事，里头的「楼道」「下楼」换成院子里的说法
const YARD := "yard"
const YARD_RULES := [
	["跑上三楼", "跑进院"],
	["一口气上了?三楼", "一口气进了院"],
	["楼道口|楼门口", "院门口"],
	["楼道里?", "院里"],
	["隔壁楼", "隔壁院"],
	["楼上那家", "前院那家"],
	["楼上的", "前院的"],
	["楼顶", "房顶"],
	["三楼的", "北屋的"],
	["楼里", "院里"],
	["下了楼", "出了门"],
	["下楼", "出门"],
	["上了楼", "进了屋"],
	["上楼", "进屋"],
	["楼下", "门口"],
]
static var _regex := {}  # 正则 -> RegEx（编一回用一辈子）


## 两个人是不是真住对门。没有 abode（旧服务器、离线逛逛）就是
static func next_door(abode: Variant) -> bool:
	return not abode is Dictionary or home_of(abode, "qing") == home_of(abode, "mei")


## 这个人住哪张图
static func home_of(abode: Variant, role: String) -> String:
	return str((abode as Dictionary).get(role, OLD_HOME)) if abode is Dictionary else OLD_HOME


## 章首卡上「新去处」写的那张图：老楼换成我自己家那一处
static func own_home(scene: String, abode: Variant, me: String) -> String:
	return home_of(abode, me) if scene == OLD_HOME else scene


## 这一世用的内容（base 不改）。me 是我这个角色：住大杂院的，自己那些事里没有楼
## away：谁已经搬出去住了（moved_out），那一家的路牌写「老屋」
static func fit(base: Dictionary, abode: Variant, me := "", away := [], house := {}) -> Dictionary:
	if base.is_empty() or not abode is Dictionary:
		return base  # 还没投胎（标题页上随便逛逛、截图工具）：哪儿都去得了
	var out: Dictionary = base.duplicate() if next_door(abode) else _reword(base)
	if me != "" and home_of(abode, me) == YARD:
		out.events = (out.get("events", []) as Array).map(func(ev): return _reword(ev, YARD_RULES) if _indoors(ev) else ev)
	if out.has("map"):
		out.map = _fit_map(out.map, abode, me, away, house)
	return out


## 服务器发来的一句话（提示、日志），两个人不住一处时换掉「对门」
static func say(text: String, abode: Variant) -> String:
	return text if next_door(abode) else plain(text)


## 服务器发来的一串日志，同上。events 是内容里的事（id -> 那一条），大杂院的那套换法要看是哪件事
static func say_all(entries: Array, abode: Variant, events := {}, me := "") -> Array:
	if next_door(abode):
		return entries
	var out: Array = _reword(entries)
	if home_of(abode, me) != YARD:
		return out
	return out.map(func(e):
		if not e is Dictionary or str(e.get("kind", "")) != "solo" or not e.get("events") is Dictionary or not (e.events as Dictionary).has(me):
			return e
		return _reword(e, YARD_RULES) if _indoors(events.get(str(e.events[me]), {})) else e)


## 各自的、没写在哪儿发生的事：多半在自己家里外头
static func _indoors(ev: Dictionary) -> bool:
	return str(ev.get("kind", "")) == "solo" and (ev.get("where") == null or str(ev.where) == "")


## 长卷和一生小结的卷首：「河畔里 · 住对门」，不住一处就把两处都写上
static func where_line(content: Dictionary, abode: Variant) -> String:
	if next_door(abode):
		return "河畔里 · 住对门"
	return "%s · %s" % [place_of(content, abode, "qing"), place_of(content, abode, "mei")]


## 两个人认不认识（server/src/birth.ts 的 p_known）：真对门、老存档一直算认识
static func known(life: Dictionary) -> bool:
	if next_door(life.get("abode")) or not life.get("persons") is Dictionary:
		return true
	for p in (life.persons as Dictionary).values():
		if p is Dictionary and p.get("flags") is Array and (p.flags as Array).has("p_known"):
			return true
	return false


## 刚认识（日志带着 meet）：标记要等下一个快照才到，先自己记上
static func meet(life: Dictionary) -> void:
	if not life.get("persons") is Dictionary:
		return
	for p in (life.persons as Dictionary).values():
		if p is Dictionary and p.get("flags") is Array and not (p.flags as Array).has("p_known"):
			(p.flags as Array).append("p_known")


## 谁已经不住落地那一家了：三十岁起买了房的、租了房住进小院的，或者生在两处、成了一家的（同 server/src/world.ts 的 worldHomeBed）
static func moved_out(life: Dictionary, age: int) -> Array:
	var persons: Variant = life.get("persons")
	if age < 30 or not persons is Dictionary:
		return []
	var flags_of := func(r: String) -> Array:
		var p: Variant = (persons as Dictionary).get(r)
		return p.flags if p is Dictionary and p.get("flags") is Array else []
	var lets := func(flags: Array) -> bool: return flags.has("home_rent") or flags.has("home_share")
	return ["qing", "mei"].filter(func(r):
		var flags: Array = flags_of.call(r)
		var other: Array = flags_of.call("mei" if r == "qing" else "qing")
		if flags.has("home_own") or lets.call(flags):
			return true
		return flags.has("p_married") and (flags.has("p_apart") or (other.has("p_married") and lets.call(other))))


## 生在两处的两个人成了一家，三十岁起住到一处了（server/src/world.ts 的 worldHomeBed）：牌子上不再写 TA 住爸妈那儿
static func one_roof(life: Dictionary, age: int) -> bool:
	var persons: Variant = life.get("persons")
	if age < 30 or not persons is Dictionary:
		return false
	for r in ["qing", "mei"]:
		var p: Variant = (persons as Dictionary).get(r)
		if not p is Dictionary or not p.get("flags") is Array or not (p.flags as Array).has("p_married"):
			return false
	return true


## 头一回认识的那张墨卡：[[字, 字号, 颜色], …]（fx.era_cards 的写法）
static func met_card(content: Dictionary, abode: Variant, names: Dictionary) -> Array:
	var who := func(r: String) -> String: return "%s的%s" % [place_of(content, abode, r), str(names.get(r, P.ROLE_NAME[r]))]
	var homes: Array = ["qing", "mei"].map(func(r: String) -> Dictionary: return {"art": "home_" + home_of(abode, r), "cap": who.call(r), "from": [0.0, 0.0, 1.0]})
	return [
		["@photos", 0, homes],
		["头一回", 36, Color(P.PAPER, 0.7)],
		["认识了", 132, P.PAPER],
		[who.call("qing"), 38, P.QING.lightened(0.22)],
		[who.call("mei"), 38, P.MEI.lightened(0.22)],
		["@rule", 0, Color(P.PAPER, 0.3)],
		["往后上得了对方家的门。", 32, Color(P.PAPER, 0.85)],
	]


## 两个人生下来住的图（born_ 标记）：搬过家的（大杂院拆了），卷首写的还是生的那一处。没有标记的按今天住的算
static func born_in(life: Dictionary) -> Dictionary:
	var out := {}
	var persons: Variant = life.get("persons")
	for r in ["qing", "mei"]:
		out[r] = home_of(life.get("abode"), r)
		var p: Variant = persons.get(r) if persons is Dictionary else null
		for f in (p.get("flags", []) if p is Dictionary and p.get("flags") is Array else []):
			if str(f).begins_with("born_"):
				out[r] = str(f).trim_prefix("born_")
	return out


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
	return _swap(text, RULES) if text.contains("对门") else text


static func _swap(text: String, rules: Array) -> String:
	for r in rules:
		if not _regex.has(r[0]):
			_regex[r[0]] = RegEx.create_from_string(r[0])
		text = (_regex[r[0]] as RegEx).sub(text, r[1], true)
	return text


static func _reword(v: Variant, rules: Array = RULES) -> Variant:
	if v is String:
		return plain(v) if rules == RULES else _swap(v, rules)
	if v is Array:
		return (v as Array).map(func(x): return _reword(x, rules))
	if v is Dictionary:
		var out := {}
		for k in v:
			if k != "apart":
				out[k] = _reword(v[k], rules)
		var own: Variant = v.get("apart")
		if own is Dictionary:
			out.merge(own, true)
		return out
	return v


static func _fit_map(map: Dictionary, abode: Variant, me := "", away := [], house := {}) -> Dictionary:
	var homes := {}  # 是人家的图 -> 谁住这儿
	for sc in map.get("scenes", []):
		if bool(sc.get("home", false)):
			homes[str(sc.id)] = ["qing", "mei"].filter(func(r): return home_of(abode, r) == str(sc.id) or str(house.get(r, "")) == str(sc.id))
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
		return who == null or not (who as Array).is_empty()).map(func(ex):
		var who: Variant = homes.get(str(ex.get("to", "")))
		if me == "" or who == null or (who as Array).size() != 1 or str(ex.get("scene", "")) == str(ex.get("to", "")):  # 同一栋里上楼顶、下楼道的照旧
			return ex
		var sign: Dictionary = ex.duplicate()  # 这一家只住一个人：路牌写谁的家，比写哪栋楼好认
		var left: bool = away.has((who as Array)[0]) and str(house.get((who as Array)[0], "")) != str(ex.get("to", ""))  # 搬出去了：这儿剩下的是老屋，家在别处
		if (who as Array)[0] == me:
			sign.label = "回老屋" if left else "回家"
		else:
			sign.label = "去 TA 家老屋" if left else "去 TA 家"
		return sign)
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
