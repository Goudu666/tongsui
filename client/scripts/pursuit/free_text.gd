extends RefCounted
## 爱好在界面上的字和数（docs/PURSUITS.md）：全是不带状态的 static 函数，单测 tests/unit_free.gd。
## 规则在服务器（pursuit.ts、free.ts），这里只照着内容和 WORLD 把该写什么理出来。

const P := preload("res://scripts/ui/palette.gd")

const STATS := ["mind", "body", "charm"]
const TOP := 10
const MIX := "mix"  ## 「轮着来」发给服务器写这个（free_mix.ts 的 MIX_WAY）


static func dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


static func list(v: Variant) -> Array:
	return v if v is Array else []


## 有哪几条线（common.yaml 的 lines），按钮页照这个先后摆
static func lines(content: Dictionary) -> Array:
	return list(dict(content.get("pursuits")).get("lines"))


static func line(content: Dictionary, id: String) -> Dictionary:
	for l in lines(content):
		if str(l.id) == id:
			return l
	return {}


## 这样爱好在按钮页摆在哪条线底下：书法摆在画画那栏、跳舞摆在音乐那栏，别的就是自己那条线
static func shelf_of(h: Dictionary) -> String:
	return str(h.get("shelf", h.get("line", "")))


static func hobbies(content: Dictionary) -> Array:
	return list(dict(content.get("pursuits")).get("list"))


static func hobby(content: Dictionary, id: String) -> Dictionary:
	for h in hobbies(content):
		if str(h.id) == id:
			return h
	return {}


static func way(h: Dictionary, id: String) -> Dictionary:
	for w in list(h.get("ways")):
		if str(w.id) == id:
			return w
	return {}


## 我这样爱好 [几级, 离下一级几成, 岁数压着没有]。没碰过就是零
static func row(mine: Dictionary, id: String) -> Array:
	var r: Variant = mine.get(id)
	return r if r is Array and r.size() >= 3 else [0, 0, 0]


## 挑的那页先摆哪些：正做着的，做得了的从难到易，再是没开的从近到远
static func order(rows: Array, now: String) -> Array:
	var out := rows.duplicate()
	var rank := func(r: Array) -> int:
		if str(r[0].id) == now:
			return -100
		return -int(r[0].lv) if str(r[1]) == "" else 100 + int(r[0].lv)
	out.sort_custom(func(a, b): return rank.call(a) < rank.call(b))
	return out


## 一种做法能做成的东西：[做成过几样, 还有几样]。一直能做的（again）和不进单子的（keep: false）不算
static func makes(w: Dictionary, works: Array, role: String, id: String) -> Array:
	var got := {}
	for x in works:
		if x is Dictionary and str(x.get("by", "")) == role and str(x.get("p", "")) == id:
			got[str(x.get("m", ""))] = true
	var out := [0, 0]
	for k in list(w.get("makes")):
		if not k is Dictionary or bool(k.get("again", false)) or not bool(k.get("keep", true)):
			continue
		out[0 if got.has(str(k.id)) else 1] += 1
	return out


## 攒下的东西一样一张：同一个人做的同一样只摆最好的那回，记做过几回。新的在前，上几世的排在后头
static func shelf(works: Array, old: Array) -> Array:
	var out: Array = []
	var seen := {}
	for from in [works, old]:
		var part: Array = []
		for i in range(from.size() - 1, -1, -1):
			var x: Variant = from[i]
			if not x is Dictionary or str(x.get("title", "")) == "":
				continue
			var key := "%s|%s|%s|%s" % [x.get("life", 0), x.get("by", ""), x.get("p", ""), x.title]
			if not seen.has(key):
				seen[key] = {"work": x, "n": 0}
				part.append(seen[key])
			seen[key].n += 1
			if int(x.get("q", 0)) > int(seen[key].work.get("q", 0)):
				seen[key].work = x
		out.append_array(part)
	return out


static func makes_text(n: Array) -> String:
	if int(n[0]) == 0:
		return "有 %d 样东西等着做" % int(n[1]) if int(n[1]) > 0 else ""
	return "做成 %d 样，还有 %d 样" % n if int(n[1]) > 0 else "这里头的都做成了"


static func level(mine: Dictionary, id: String) -> int:
	return int(row(mine, id)[0])


## 级数怎么叫：「3 级 · 会弹几首了」；零级还没有叫法
static func rank(h: Dictionary, lv: int) -> String:
	var ranks: Array = list(h.get("ranks"))
	return str(ranks[lv - 1]) if lv >= 1 and lv <= ranks.size() else "刚开始"


## 十级往上没有级了，走的是功夫（WORLD.pursuit 第四格）：下一程叫什么
static func next_name(r: Array) -> String:
	return "功夫第 %d 层" % (int(r[3]) + 1) if int(r[0]) >= TOP and r.size() > 3 else "%d 级" % (int(r[0]) + 1)


## 标记、岁数合不合。和服务器 pursuitMeets 一样
static func meets(req: Dictionary, age: int, flags: Array) -> bool:
	if req.has("minAge") and age < int(req.minAge) or req.has("maxAge") and age > int(req.maxAge):
		return false
	return list(req.get("flags")).all(func(f): return flags.has(f)) and not list(req.get("notFlags")).any(func(f): return flags.has(f))


## 这个岁数、这个人，摆不摆这样爱好
static func shown(h: Dictionary, age: int, flags: Array) -> bool:
	var ages: Array = list(h.get("ages"))
	if ages.size() == 2 and (age < int(ages[0]) or age > int(ages[1])):
		return false
	return meets(dict(h.get("requires")), age, flags)


## 这种做法现在做不做得了："" 能做；"3 级" 级数不够；别的是内容写的由头；"-" 是不摆出来
static func lock(w: Dictionary, lv: int, age: int, flags: Array) -> String:
	if not meets(dict(w.get("requires")), age, flags):
		return str(w.get("lock", "-")) if str(w.get("lock", "")) != "" else "-"
	return "%d 级" % int(w.lv) if lv < int(w.lv) else ""


## 摆哪几种，先能做的、再没开的
static func ways(h: Dictionary, lv: int, age: int, flags: Array) -> Array:
	var open: Array = []
	var shut: Array = []
	for w in list(h.get("ways")):
		var why := lock(w, lv, age, flags)
		if why == "":
			open.append([w, why])
		elif why != "-":
			shut.append([w, why])
	return open + shut


## 下一回升级开什么：[几级, [做法名]]；没有了是空的
static func next_open(h: Dictionary, lv: int, age: int, flags: Array) -> Array:
	var at := 99
	var names: Array = []
	for w in list(h.get("ways")):
		var n := int(w.lv)
		if n <= lv or not meets(dict(w.get("requires")), age, flags):
			continue
		if n < at:
			at = n
			names = []
		if n == at:
			names.append(str(w.name))
	return [] if names.is_empty() else [at, names]


## 长什么：「长心智、魅力」，长得多的在前
static func gains(w: Dictionary) -> String:
	var st := dict(w.get("stats"))
	var keys: Array = st.keys().filter(func(k): return float(st[k]) > 0.0 and P.STAT_NAME.has(k))
	keys.sort_custom(func(a, b): return float(st[a]) > float(st[b]))
	var out: Array = keys.map(func(k): return P.STAT_NAME[k])
	var text := "长" + "、".join(PackedStringArray(out)) if not out.is_empty() else ""
	if float(w.get("money", 0.0)) > 0.0:
		text += (" · " if text != "" else "") + "能挣钱"
	return text


## 离下一级的熟练度要多少（content/pursuits/common.yaml 的 xp：到第 n 级一共要多少）
static func span(content: Dictionary, lv: int) -> float:
	var xp: Array = list(dict(content.get("pursuits")).get("xp"))
	if lv >= xp.size():
		return float(dict(content.get("pursuits")).get("ring", 0.0))  # 十级往上：一层功夫要多少
	if lv < 0:
		return 0.0
	return float(xp[lv]) - (float(xp[lv - 1]) if lv > 0 else 0.0)


## 条上画到哪儿（0~1）：服务器一轮报一回，这一轮走过的那几分钟也先画上去，条是一点点往前爬的。
## gain 是一轮大约长多少熟练度；永远不越过服务器说的下一格
static func bar(content: Dictionary, r: Array, minute: float, gain: float) -> float:
	if int(r[2]) == 1 or int(r[0]) >= TOP and r.size() < 4:
		return 1.0
	var need := span(content, int(r[0]))
	var creep := gain / need * clampf(minute / 60.0, 0.0, 1.0) if need > 0.0 else 0.0
	return clampf(float(r[1]) / 100.0 + creep, 0.0, 1.0)


## 这一轮大约长多少：刚过的那一轮有就照它，没有就照内容算
static func gain_of(content: Dictionary, w: Dictionary, last: Dictionary) -> float:
	if float(last.get("xp", 0.0)) > 0.0:
		return float(last.xp)
	return float(dict(content.get("pursuits")).get("round", 10.0)) * float(w.get("xp", 1.0))


## 照这一轮的劲头，离下一级还要现实里多久。一轮六十分钟，一秒走 spd 分钟
static func eta(content: Dictionary, r: Array, minute: float, gain: float, spd: int) -> String:
	if int(r[2]) == 1 or int(r[0]) >= TOP and r.size() < 4 or gain <= 0.0:
		return ""
	var left := span(content, int(r[0])) * (100.0 - float(r[1])) / 100.0
	var secs := maxf(0.0, ceilf(left / gain) * 60.0 - minute) / maxf(1.0, spd)
	return "快了" if secs < 45.0 else "再有 %d 分钟" % maxi(1, int(round(secs / 60.0)))


## 冲着 TA 做的那几样，TA 在旁边干什么。没写的是坐着听
const HEARING := {"cook": "坐着等开饭", "photo": "站好了，等着照"}


## 离着还有几年：「明年：头一朵茉莉」「再过 4 年：……」
static func waiting(w: Array) -> String:
	if w.size() < 2:
		return ""
	return "%s：%s" % ["明年" if int(w[1]) == 1 else "再过 %d 年" % int(w[1]), str(w[0])]


## 手上在忙什么：「弹给人听」「去那边」「先吃口饭」「歇会儿」「睡了」
static func doing(content: Dictionary, d: Dictionary) -> String:
	if d.has("err"):  # 口子打发去办件小事（free.ts 的 freeSend）
		return str(d.err) if str(d.err) != "" else "去去就来"
	match str(d.get("st", "")):
		"go":
			return "这就去" + _name(content, d)
		"eat":
			return "先吃口饭"
		"rest":
			return "累了，歇会儿"
		"hear":
			return str(HEARING.get(str(d.get("id", "")), "坐在旁边听"))
		"sleep":
			return "睡了"
	return ("轮着来 · " if bool(d.get("mix", false)) else "") + _name(content, d)


## TA 要弹给我听、写了等我来画：叫我过去那一句
static func calling(name: String, w: Dictionary) -> String:
	if str(w.get("near", "")) == "hear":
		return "%s要%s" % [name, str(w.get("name", "")).replace(" TA ", "你")]
	return "%s写好了，等你来画" % name


static func _name(content: Dictionary, d: Dictionary) -> String:
	return str(way(hobby(content, str(d.get("id", ""))), str(d.get("way", ""))).get("name", ""))


## 刚过的那一轮头上飘什么：[[小字, 数, 飞去哪, 零点几分]]，juice.gd 的 _pop_items 收的那种。
## 能力值满一分的那一下 juice.gd 自己会飘「+1」，这里只飘零点几分的
static func floats(last: Dictionary, fine: Dictionary) -> Array:
	var out: Array = []
	var xp := int(round(float(last.get("xp", 0.0))))
	if xp > 0:
		out.append(["熟练度", xp, "pursuit"])
	var s := dict(last.get("s"))
	for k in STATS:
		var add := float(s.get(k, 0.0)) * 10.0
		if add < 0.05:
			continue
		var now := float(fine.get(k, 0.0))
		if floorf(now + 0.001) > floorf(now - add + 0.001):
			continue
		out.append([P.STAT_NAME[k], snappedf(add, 0.1), k, true])
	return out


## 几颗星（作品的分数 0~100）
static func stars(q: int) -> int:
	return clampi(int(round(q / 20.0)), 1, 5)


## 家里的点位写成哪儿；不是家里的返回空的
## 今天带着手上的活去了哪儿（server/src/free_roam.ts）；在老地方是 ""
static func roam_name(content: Dictionary, sp: String) -> String:
	for p in list(dict(dict(content.get("pursuits")).get("roam")).get("places")):
		if str(p.get("sp", "")) == sp:
			return str(p.name)
	return ""


## 这种做法带不带得走，和服务器的 roamCan、roamOpen 一个说法
static func roams(content: Dictionary, id: String, way: Dictionary, sp: String) -> bool:
	var r := dict(dict(content.get("pursuits")).get("roam"))
	if sp == "" or not dict(r.get("with")).has(id) or way.has("near"):
		return false
	for p in list(r.get("places")):
		if str(p.sp) == sp and (p.has("only") and not list(p.only).has(id) or list(p.get("not")).has(id)):
			return false
	var own: Variant = dict(r.get("ways")).get(id)
	return list(own).has(str(way.get("id", ""))) if own != null else bool(way.get("anywhere", false))


static func home_spot(id: String, corner := "") -> String:
	if id.contains("desk_"):
		return "家里，书桌跟前"
	if not id.contains("corner_"):
		return ""
	return "家里，" + (corner if corner != "" else "空着的那个角")


## 岁数压着的那一级，几岁上得去（common.yaml 的 caps：[几岁以前, 封在几级]）
static func grown(content: Dictionary, age: int) -> String:
	for c in list(dict(content.get("pursuits")).get("caps")):
		if age < int(c[0]):
			return "%d 岁才上得去" % int(c[0])
	return "长大了才上得去"


## 底下那句「离下一级」
static func pct_text(r: Array) -> String:
	if int(r[0]) >= TOP:
		return "离功夫第 %d 层还差 %d%%" % [int(r[3]) + 1, 100 - int(r[1])] if r.size() > 3 else "到顶了"
	if int(r[2]) == 1:
		return "长大了才上得去"
	return "离 %d 级还差 %d%%" % [int(r[0]) + 1, 100 - int(r[1])]
