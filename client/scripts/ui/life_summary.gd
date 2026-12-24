extends Control
## 一生：结局页最上面那一张纸。横屏一屏看得完，也能整张存成一张图拿去给人看。
##
## 讲三件事：
##   - 两个人一起走到的结局：pair 的标题和那段字；哪个年代生的，第几世
##   - 两个人各自的一生（青在左，梅在右）：称号（lives 结局的标题）和那段小结、活到几岁、出身；
##     一路走过的路（关口上走上的路，加上服务器每天收工记下的换了的路：辍学、下岗、摆摊……；同一条路往上升的并成一站、写最后那一档），
##     哪一关考进了名次就在那一站盖个章；四项走的时候是多少（实色），最高到过多少（浅色），生来多少（一道短线），和兜里剩的钱
##   - 两个人之间：两个圆按最后有多亲近叠在一起；搭伴几回、同路几关、共同回忆几段、默契率、一起过了几个日子，有孩子就写上；
##     页脚一串共同回忆（同一个名字的并成一颗、写几回），最底下是街坊替这一辈子说的那句话（duet 的 epitaph）
## 数据全部来自结局时服务器给的 life（log / persons / bond / memories / ending / kids / duet）和内容表，不另存东西。
## 老存档、半截日志缺什么就不画什么，不报错。
## 宽度跟着页面走（setup 的 width），高度按内容算好放进 custom_minimum_size。

const Near := preload("res://scripts/ui/near.gd")
const P := preload("res://scripts/ui/palette.gd")
const Money := preload("res://scripts/ui/money.gd")
const Wish := preload("res://scripts/ui/wish_card.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const LifeScroll := preload("res://scripts/ui/life_scroll.gd")
const Juice := preload("res://scripts/ui/juice.gd")

const ROLES := ["qing", "mei"]
const STATS := ["body", "mind", "charm", "luck"]

## 结局的标题是这张纸的大字：比 FS_HERO 大一档的展示字（只在这张纸和标题页上用）
const FS_DISPLAY := 104
const PAD := 48.0          ## 纸边到内容
const GAP := 30.0          ## 两张人卡和中间那一栏之间
const MID_W := 300.0       ## 中间「两人之间」那一栏
const BAND := 58.0         ## 人卡顶上的色条
const ROW := 38.0          ## 一路上一站一行
const DIAL_H := 112.0      ## 四项和钱那一排
const SKILL_H := 42.0      ## 学到手的本事那一行（有才占）
const WISH_NOTE_H := 30.0  ## 心愿底下「哪桩没了」那一行（有才占）
const MAX_STOPS := 7       ## 一路最多几站（多了先省掉中间没盖章的站）
const MIN_W := 1400.0      ## 再窄四个圆表和钱就挤到一起了（手机上 body 最窄也有 1488）
const ORIGIN_H := 30.0     ## 色条下面出身那一行
const CLIMB_H := 96.0      ## 生来第几等、走时第几等那五级台阶
const TITLE_H := 80.0      ## 称号、活到几岁那一行

var model: Dictionary = {}
var _w := 1560.0
var _layout: Dictionary = {}


## 键在、值却是 null 的时候当空的用
static func _list(v: Variant) -> Array:
	return v if v is Array else []


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


static func _num(v: Variant) -> bool:
	return v is float or v is int


## 0~10 的属性 → 界面上的百分制（和 HUD、成绩单一个口径：往下取整）
static func points(v: float) -> int:
	return clampi(int(floor(v * 10.0 + 0.0001)), 0, 100)


static func _float_or_null(v: Variant) -> Variant:
	var out: Variant = null
	if _num(v):
		out = float(v)
	return out


static func _round_or_null(v: Variant) -> Variant:
	var out: Variant = null
	if _num(v):
		out = int(round(float(v)))
	return out


static func _find(list: Variant, id: Variant) -> Dictionary:
	for it in _list(list):
		if it is Dictionary and str(it.get("id", "")) == str(id):
			return it
	return {}


## 第几等人家叫什么（birth.yaml）：赤贫 / 清贫 / 小康 / 殷实 / 富贵
static func _tier_name(content: Dictionary, tier: Variant) -> String:
	for t in _list(_dict(content.get("birth")).get("tiers")):
		if _num(tier) and int(t.tier) == int(tier):
			return str(t.name)
	return ""


## 把 life 整理成这张纸要画的东西（纯数据，单测用）。
## 返回 { pair, end_text, life_no, cohort, people: { qing, mei }, between, memories }
static func build(life: Dictionary, content: Dictionary, names: Dictionary) -> Dictionary:
	var scroll: Dictionary = LifeScroll.build(life, content)
	var persons := _dict(life.get("persons"))
	# 只拿到半截日志（快照带着 logTotal，比手里的多）：从日志里数的东西（一路、搭伴、同路、默契率、日子）都不画，免得写错数
	var whole := not (_num(life.get("logTotal")) and int(life.logTotal) > _list(life.get("log")).size())
	var tracks := {}
	for t in _list(content.get("tracks")):
		if t is Dictionary:
			tracks[str(t.get("id", ""))] = t
	var events := {}
	for ev in _list(content.get("events")):
		if ev is Dictionary and str(ev.get("kind", "")) == "milestone":
			events[str(ev.id)] = ev
	var people := {}
	for r in ROLES:
		var p := _dict(persons.get(r))
		var nm := str(names.get(r, p.get("name", P.ROLE_NAME[r])))
		var fam := _find(content.get("families"), p.get("familyId"))
		var tal := _find(content.get("talents"), p.get("talentId"))
		var origin: Array = []
		var climb := {}        # 生来第几等、走时第几等：画成五级台阶，出身那行就不写家境了
		var short: Array = []  # 放不下的时候省掉家境那个词，天赋留着
		if not fam.is_empty():
			origin.append(str(fam.get("name", "")))
			short.append(str(fam.get("name", "")))
			var from := _tier_name(content, fam.get("tier", -1))
			var later := _tier_name(content, _dict(_dict(life.get("ending")).get("later")).get(r, -1))
			if from != "" and later != "":
				climb = {"from": int(fam.tier), "to": int(life.ending.later[r]), "text": "生来%s，走时%s" % [from, later]}
			elif from != "":
				origin.append(from)
		if not tal.is_empty():
			origin.append(str(tal.get("name", "")))
			short.append(str(tal.get("name", "")))
		var died: Variant = null
		if _num(p.get("diedAtAge")):
			died = int(p.diedAtAge)
		elif _dict(scroll.deaths).has(r):
			died = int(scroll.deaths[r].age)
		var ending := _dict(_dict(scroll.lives).get(r))
		people[r] = {
			"name": nm,
			"title": str(ending.get("title", "")),
			"text": str(ending.get("text", "")),
			"died": died,
			"origin": " · ".join(origin),
			"origin_short": " · ".join(short),
			"climb": climb,
			"stops": _stops(life, r, tracks, events) if whole else [],
			"stats": _stats(life, p, r),
			"money": _round_or_null(p.get("money")),
			"skills": skills_of(life, r),
			"habits": habits_of(life, r),
			"wishes": Wish.summary_text(Wish.summary(p.get("wishes"), _dict(content.get("wishes")).get("list"))),
			"wish_note": Wish.summary_note(Wish.summary(p.get("wishes"), _dict(content.get("wishes")).get("list"))),
		}
	# 两个人之间：数和长卷卷尾的题词一个口径（LifeScroll.build 的 counts），默契率和服务器 lifeStats 一个口径
	var mirrors := 0
	var hits := 0
	for e in _list(life.get("log")):
		if e is Dictionary and str(e.get("kind", "")) == "mirror":
			if str(_dict(e.get("talk")).get("kind", "")) in ["agree", "fist"]:  # 商量出来的不算默契（server/src/sim.ts → lifeStats）
				continue
			mirrors += 1
			if e.get("resonance") == true:
				hits += 1
	var bond := _dict(life.get("bond"))
	# 共同回忆按发生的先后排（服务器是按记下的先后存的：关口那几段和别的混着）。
	# 同一个名字的（「又走到一块儿」每回又走到一块儿都记一段）并成一颗珠子，记几回，按头一回的先后排；有一回记得清就算记得清
	var mem_n := 0
	var by_title := {}
	var mems: Array = []
	for m in _list(life.get("memories")):
		if not m is Dictionary or str(m.get("title", "")) == "":
			continue
		mem_n += 1
		var turn := int(m.turn) if _num(m.get("turn")) else 0
		var vivid: bool = _num(m.get("vivid")) and int(m.vivid) > 0
		var title := str(m.title)
		if by_title.has(title):
			var same: Dictionary = by_title[title]
			same.n = int(same.n) + 1
			same.turn = mini(int(same.turn), turn)
			same.vivid = bool(same.vivid) or vivid
			continue
		var bead := {"turn": turn, "title": title, "vivid": vivid, "n": 1}
		by_title[title] = bead
		mems.append(bead)
	mems.sort_custom(func(a, b): return int(a.turn) < int(b.turn))
	var kids: Array = []
	for k in _list(life.get("kids")):
		if k is Dictionary and str(k.get("name", "")) != "":
			var of: Array = _list(k.get("of"))
			kids.append({"name": str(k.name), "of": of.map(func(x): return str(x))})
	# 街坊的闲话（duet 的 epitaph）：「这二位……」那句是给这一辈子下的话，放纸的最底下；
	# 前面那几句（谁猜中谁几回、影子像不像）是数，跟在它后面写小一号
	var last_lines := {}
	for it in _list(_dict(_dict(content.get("duet")).get("epitaph")).get("last")):
		if it is Dictionary:
			last_lines[str(it.get("text", ""))] = true
	var quote := ""
	var notes: Array = []
	for line in _list(_dict(life.get("duet")).get("epitaph")):
		if str(line) == "":
			continue
		if quote == "" and last_lines.has(str(line)):
			quote = str(line)
		else:
			notes.append(str(line))
	# 内容表里对不上结局（内容还没同步完）：从服务器写在日志里的那段结局拆出来（sim.ts 的 lifeEndingText：
	# 第一行「标题」那段字，后面一人一行「名字 ·「称号」那段字」，最后是题词，题词的数中间那一栏已经有了）。拆不出来照抄
	var end_text := ""
	for e in _list(life.get("log")):
		if e is Dictionary and str(e.get("kind", "")) == "end":
			end_text = str(e.get("text", ""))
	var pair: Dictionary = scroll.pair
	var end_lines := end_text.split("\n", false)
	var head_re := RegEx.create_from_string("^「([^」]+)」(.*)$")
	var life_re := RegEx.create_from_string("^(.+?) ?·「([^」]+)」(.*)$")
	if pair.is_empty() and not end_lines.is_empty():
		var hm := head_re.search(end_lines[0])
		if hm != null:
			pair = {"id": "", "title": hm.get_string(1), "text": hm.get_string(2)}
	# 一人一行，先青后梅（和 ROLES 一个顺序）：按行的先后分，名字只拿来对一下（两个人同名也不会对调）
	var life_lines: Array = []
	for i in range(1, end_lines.size()):
		var lm := life_re.search(end_lines[i])
		if lm != null:
			life_lines.append(lm)
	for k in mini(life_lines.size(), ROLES.size()):
		var lm: RegExMatch = life_lines[k]
		var r: String = ROLES[k]
		var person: Dictionary = people[r]
		var who := str(_dict(persons.get(r)).get("name", ""))
		if str(person.title) == "" and (lm.get_string(1) == who or lm.get_string(1) == str(person.name)):
			person.title = lm.get_string(2)
			person.text = lm.get_string(3)
	var cohort := _dict(life.get("cohort"))
	var counts: Dictionary = scroll.counts
	# 折行时不拆开的名字：两个人界面上的名字和存档里的名字（结局那段字里写的是存档里的）
	var keep: Array = []
	for r in ROLES:
		for nm in [str(people[r].name), str(_dict(persons.get(r)).get("name", ""))]:
			if nm.strip_edges().length() > 1 and not keep.has(nm.strip_edges()):
				keep.append(nm.strip_edges())
	return {
		"pair": pair,
		"keep": keep,
		"end_text": end_text,
		"life_no": int(life.get("life", 1)) if _num(life.get("life")) else 1,
		"cohort": str(cohort.get("name", "")),
		"where": Near.where_line(content, Near.born_in(life)),
		"people": people,
		"between": {
			"close": _float_or_null(bond.get("close")),
			"sync": _float_or_null(bond.get("sync")),
			"whole": whole,
			"together": int(counts.together), "days": int(counts.days),
			"same": int(counts.same), "apart": int(counts.apart),
			"memories": mem_n if life.get("memories") is Array else -1,
			"mirrors": mirrors, "hits": hits, "rate": int(round(100.0 * hits / mirrors)) if mirrors > 0 and whole else -1,
			"kids": kids,
			"quote": quote,
			"notes": notes,
		},
		"memories": mems,
		"lines": two_lines(life, persons, whole),
		"atlas": atlas_of(life, content),
	}


## 这个人这辈子学到手的本事（日志里 kind "skill" 的那几条，content/skills.yaml），按学到手的先后
static func skills_of(life: Dictionary, r: String) -> Array:
	var out: Array = []
	for e in _list(life.get("log")):
		if not e is Dictionary or str(e.get("kind", "")) != "skill":
			continue
		var sk := _dict(e.get("skill"))
		var nm := str(sk.get("name", ""))
		if str(sk.get("role", "")) == r and nm != "" and not out.has(nm):
			out.append(nm)
	return out


## 这个人养成的习惯（日志里 kind "habit"、头一档的那几条，content/habits.yaml），按养成的先后
static func habits_of(life: Dictionary, r: String) -> Array:
	var out: Array = []
	for e in _list(life.get("log")):
		if not e is Dictionary or str(e.get("kind", "")) != "habit":
			continue
		var hb := _dict(e.get("habit"))
		if str(hb.get("role", "")) == r and int(hb.get("lv", 0)) == 0 and str(hb.get("name", "")) != "":
			out.append(str(hb.name))
	return out


## 两条线：这一辈子两个人隔着多远。按日子（turn）排，每个日子记下那天几岁、有没有一块儿做事（together）；
## 页脚把它画成从同一个门口出发的两条线，一块儿做事多的那几年挨得近，各忙各的那几年隔得远。
## 不在一起的结局（各走各的、点头之交、楼里的邻居……）在这儿看得见是哪年散开的；成了一家的两条线一直挨着。
## 返回 { ages: [...], with: [...], last: 最后一回一块儿做事那年几岁（没有是 -1）, end: {role: 画到几岁}, gone: {role: 走了没有} }。
## 半截日志、日子太少就不画（返回空的）
static func two_lines(life: Dictionary, persons: Dictionary, whole: bool) -> Dictionary:
	if not whole:
		return {}
	var by_turn := {}
	for e in _list(life.get("log")):
		if not e is Dictionary or not _num(e.get("turn")) or not _num(e.get("age")):
			continue
		var kind := str(e.get("kind", ""))
		if kind != "day" and kind != "together":
			continue
		var t := int(e.turn)
		if not by_turn.has(t):
			by_turn[t] = {"age": int(e.age), "with": false}
		if kind == "together":
			by_turn[t].with = true
	var turns: Array = by_turn.keys()
	turns.sort()
	if turns.size() < 4:
		return {}
	var ages: Array = []
	var withs: Array = []
	var last := -1
	for t in turns:
		ages.append(int(by_turn[t].age))
		withs.append(bool(by_turn[t].with))
		if bool(by_turn[t].with):
			last = int(by_turn[t].age)
	var end := {}
	var gone := {}
	for r in ROLES:
		var p := _dict(persons.get(r))
		gone[r] = _num(p.get("diedAtAge"))
		end[r] = int(p.diedAtAge) if bool(gone[r]) else int(ages[-1])
	return {"ages": ages, "with": withs, "last": last, "end": end, "gone": gone}


## 两条线每一岁挨得多近（0 隔得最远，1 挨着）：那一岁的日子里一块儿做事的占几成；没记日子的那几岁（中年以后三年一回）
## 按前后两头连起来；第一个日子以前（刚生下来、住对门）当是挨着的；再按岁数抹匀一点（前后三岁），线不会一格一格地跳
static func closeness_by_age(ages: Array, withs: Array, span: int) -> Array:
	var got := {}
	for i in ages.size():
		var a := int(ages[i])
		if not got.has(a):
			got[a] = Vector2.ZERO
		got[a] += Vector2(1.0 if bool(withs[i]) else 0.0, 1.0)
	var known: Array = got.keys()
	known.sort()
	var raw: Array = []
	for a in span + 1:
		var v := 1.0
		if got.has(a):
			v = got[a].x / got[a].y
		elif not known.is_empty() and a > int(known[0]):
			var lo := int(known[0])
			var hi := -1
			for k in known:
				if int(k) < a:
					lo = int(k)
				elif hi < 0:
					hi = int(k)
			var vl: float = got[lo].x / got[lo].y
			v = vl if hi < 0 else lerpf(vl, got[hi].x / got[hi].y, float(a - lo) / float(hi - lo))
		raw.append(v)
	var out: Array = []
	for a in span + 1:
		var sum := 0.0
		var cnt := 0.0
		for k in range(-3, 4):
			var j := clampi(a + k, 0, span)
			var wgt := exp(-float(k * k) / 4.5)
			sum += wgt * float(raw[j])
			cnt += wgt
		out.append(Vector2(float(a), sum / cnt))
	return out


## 一个组合的名字：和服务器 atlasComboKey 一样，pair|qing|mei，没有（null）的算空的
static func combo_key(pair: Variant, qing: Variant, mei: Variant) -> String:
	var bits: Array = []
	for v in [pair, qing, mei]:
		bits.append("" if v == null else str(v))
	return "|".join(bits)


## 结局图鉴在这张纸上的那一条：两个人的结局一格一个（见过的涂上、这一回的那格是梅色、藏着的只有四个角），
## 见过几种、还差几种，一生见过几种，走过几种「结局 × 两个人各自的一生」的组合；这一世头一回走到的写出来。
## 数都是服务器记的（legacy.seen，见 server/src/atlas.ts），组合从小传（legacy.past）里数。没有图鉴的老服务器返回空的
static func atlas_of(life: Dictionary, content: Dictionary) -> Dictionary:
	var lg := _dict(life.get("legacy"))
	var seen := _dict(lg.get("seen"))
	var endings := _dict(content.get("endings"))
	if seen.is_empty() or endings.is_empty():
		return {}
	var sp := _dict(seen.get("pair"))
	var sl := _dict(seen.get("lives"))
	var hidden: Array = _list(_dict(content.get("atlas")).get("hidden"))
	var ending := _dict(life.get("ending"))
	var this_pair := str(ending.get("pair", ""))
	var this_lives := _dict(ending.get("lives"))
	var n := int(life.get("life", 1)) if _num(life.get("life")) else 1
	var cells: Array = []
	var have := 0
	var fresh: Array = []
	for e in _list(endings.get("pair")):
		if not e is Dictionary:
			continue
		var id := str(e.get("id", ""))
		var got := sp.has(id)
		have += 1 if got else 0
		var state := "seen" if got else ("hidden" if hidden.has(id) else "none")
		if id == this_pair:
			state = "this"
		# 记的是头一回走到那是第几世：等于这一世就是头一回（不靠 life.ending，老快照里没有也照样认）
		if got and _num(sp[id]) and int(sp[id]) == n:
			fresh.append(str(e.get("title", "")))
		cells.append({"id": id, "state": state})
	var lives_total := 0
	var lives_have := 0
	for e in _list(endings.get("lives")):
		if not e is Dictionary:
			continue
		var id := str(e.get("id", ""))
		lives_total += 1
		if sl.has(id):
			lives_have += 1
			if _num(sl[id]) and int(sl[id]) == n and not fresh.has(str(e.get("title", ""))):
				fresh.append(str(e.get("title", "")))
	# 走过几种组合：小传里一世一条（这一世走完也在里头），再把这一世补上（老服务器小传里可能还没有）
	var combos := {}
	for past in _list(lg.get("past")):
		if past is Dictionary:
			var pp := _dict(past.get("persons"))
			combos[combo_key(past.get("pair"), _dict(pp.get("qing")).get("ending"), _dict(pp.get("mei")).get("ending"))] = true
	if this_pair != "":
		combos[combo_key(this_pair, this_lives.get("qing"), this_lives.get("mei"))] = true
	# 服务器记着跨世的组合（seen.combos，不像小传只留最近几世）就合在一起算；老服务器没有，就只能说「最近几世」
	var kept := _dict(seen.get("combos"))
	for k in kept:
		combos[str(k)] = true
	var recent := 0 if not kept.is_empty() else _list(lg.get("past")).size()
	return {"cells": cells, "have": have, "total": cells.size(), "lives_have": lives_have, "lives_total": lives_total,
		"combos": combos.size(), "combos_recent": recent, "fresh": fresh}


## 一路走过的路，按先后排：关口上走上的路（milestone 的 results.track），和服务器每天收工记下的换了的路（day 的 track：
## 辍学、下岗、摆摊、到岁数退下来……老存档没有，就只有关口上的）。同一个日子里记了两回的（关口上选了、当天收工时又换了），后来的算。
## 同一条路（内容表里的 group）并成一站、写最后那一档；升了一档（job_*_r1 / _r2）记下升上去那年几岁（top）。「还没上学」不算一站。
## 哪一关考进了名次（Juice.rank_of 认的那几档），就记在那一站上
static func _stops(life: Dictionary, r: String, tracks: Dictionary, events: Dictionary) -> Array:
	# 先按日子收拢：一个日子只留最后记下的那条路，名次留着
	var seq: Array = []
	for e in _list(life.get("log")):
		if not e is Dictionary:
			continue
		var kind := str(e.get("kind", ""))
		var tid := ""
		var rank := ""
		if kind == "milestone":
			var res := _dict(_dict(e.get("results")).get(r))
			tid = str(res.get("track", ""))
			var ev := _dict(events.get(str(_dict(e.get("events")).get(r, ""))))
			rank = Juice.rank_of(ev, str(res.grade)) if res.get("grade") != null else ""
		elif kind == "day":
			tid = str(_dict(e.get("track")).get(r, ""))
		if tid == "":
			continue
		var turn := int(e.turn) if _num(e.get("turn")) else -1
		if not seq.is_empty() and int(seq[-1].turn) == turn and turn >= 0:
			seq[-1].tid = tid
			if rank != "":
				seq[-1].rank = rank
			continue
		seq.append({"turn": turn, "age": int(e.get("age", 0)), "tid": tid, "rank": rank})
	var tier := RegEx.create_from_string("_r\\d+$")
	var stops: Array = []
	for it in seq:
		var tid := str(it.tid)
		if tid == "preschool":
			continue
		var t := _dict(tracks.get(tid))
		var label := str(t.get("label", ""))
		if label == "":
			continue
		var group := str(t.get("group", "")) if t.get("group") != null and str(t.get("group", "")) != "" else tid
		var age := int(it.age)
		var rank := str(it.rank)
		if not stops.is_empty() and str(stops[-1].group) == group:
			var last: Dictionary = stops[-1]
			if str(last.label) != label and last.top == last.age and tier.search(tid) == null:
				last.first = label  # 还没升过档、只是换了个说法：起步那一档也跟着换
			if str(last.label) != label:
				last.label = label
				# 升了一档才记哪年升的；同一段路上换个说法（不上奥数班了、放了学去帮家里）不算升
				if tier.search(tid) != null:
					last.top = age
			if rank != "":
				last.rank = rank
			continue
		stops.append({"age": age, "top": age, "label": label, "first": label, "group": group, "rank": rank, "gap": false})
	# 太多了：先省掉中间没盖章的站（第一站和最后一站一定留着），省过的地方那一截线上点三个点
	while stops.size() > MAX_STOPS:
		var cut := 1
		for i in range(1, stops.size() - 1):
			if str(stops[i].rank) == "":
				cut = i
				break
		stops.remove_at(cut)
		stops[cut].gap = true
	for st in stops:
		st.erase("group")
	return stops


## 四项：生来多少（born）、最高到过多少、走的时候多少（stats），都是百分制。
## 最高的那个数先看服务器记的 persons.peak；老存档没有，就拿每个日子的小结（day 那条的 gains）从生来往上一天一天加出来；日志里也没有就当最后就是最高
static func _stats(life: Dictionary, p: Dictionary, r: String) -> Dictionary:
	var now := _dict(p.get("stats"))
	if now.is_empty():
		return {}
	var born := _dict(p.get("born"))
	var acc := {}
	var peak := {}
	for k in STATS:
		acc[k] = float(born.get(k, now.get(k, 0.0))) if _num(born.get(k)) else float(now.get(k, 0.0))
		peak[k] = acc[k]
	if not born.is_empty() and not (_num(life.get("logTotal")) and int(life.logTotal) > _list(life.get("log")).size()):
		for e in _list(life.get("log")):
			if not e is Dictionary:
				continue
			var g := _dict(_dict(e.get("gains")).get(r))
			for k in g:
				if acc.has(k) and _num(g[k]):
					acc[k] = float(acc[k]) + float(g[k])
					peak[k] = maxf(float(peak[k]), float(acc[k]))
	# 服务器记着的最高（persons.peak，每天收工时更新）是准数，有就用它；老存档没有才用上面加回去的
	var kept := _dict(p.get("peak"))
	var out := {}
	for k in STATS:
		var fin := float(now.get(k, 0.0)) if _num(now.get(k)) else 0.0
		var b := float(born.get(k, fin)) if _num(born.get(k)) else fin
		if _num(kept.get(k)):
			# 部署那天还在过的一辈子：服务器从那天才开始记，前半辈子到过的高点只有日志里加回去的知道。
			# 加回去的比记的高出 2 分以上才信它（差一两分是每天按 0.01 存出来的零头）
			var pk := float(kept[k])
			if float(peak[k]) - pk >= 0.2:
				pk = float(peak[k])
			out[k] = {"born": points(b), "peak": maxi(points(fin), points(minf(10.0, pk))), "final": points(fin)}
			continue
		# 一天天加回去，封顶的那项常差个零点零几到不了 10：离 10 不到 0.05 就算到过顶
		var pk := float(peak[k])
		if pk >= 9.95:
			pk = 10.0
		var top := maxi(points(fin), points(minf(10.0, pk)))
		# 日志里每天的涨落是按 0.01 存的，一项一项加回去会差出一分来：差一分的不算往下掉过
		if top - points(fin) < 2:
			top = points(fin)
		out[k] = {"born": points(b), "peak": top, "final": points(fin)}
	return out


# ----------------------------------------------------------------------
# 排字：中文按字折行（标点不放行首、「不放行尾、一串数字不拆开），行距自己定
# ----------------------------------------------------------------------

const NO_HEAD := "，。、；：！？」』）》…—％%·"
const NO_TAIL := "「『（《"


static func _ascii(ch: String) -> bool:
	return ch.length() == 1 and ch.unicode_at(0) < 128 and ch != " "


## 把一段字按 width 折成几行。clause：居中的短段落，尽量在逗号句号后面断（往回找不超过 CLAUSE_BACK 个字）
const CLAUSE := "，。；！？、："
const CLAUSE_BACK := 9


static func wrap_text(text: String, width: float, fs: int, clause := false, keep: Array = []) -> PackedStringArray:
	var f := P.font()
	var out := PackedStringArray()
	for para in text.split("\n"):
		var cur := ""
		var para_at := 0  # cur 在 para 里从哪儿开始
		for i in para.length():
			var ch := para[i]
			if cur != "" and not NO_HEAD.contains(ch) and f.get_string_size(cur + ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
				var carry := ""
				# 数字、英文不从中间断；「不留在行尾
				var j := cur.length()
				if _ascii(ch):
					while j > 0 and _ascii(cur[j - 1]):
						j -= 1
					if j == 0:
						j = cur.length()
				while j > 1 and NO_TAIL.contains(cur[j - 1]):
					j -= 1
				if clause:
					for back in range(j - 1, maxi(0, j - 1 - CLAUSE_BACK), -1):
						if CLAUSE.contains(cur[back]):
							j = back + 1
							break
				# 名字不从中间断：断点落在一个名字里（不管是哪一步退到这儿的），就退到名字前面；名字就在这一行开头的，没处退，照断
				j = _keep_names(para, para_at, j, keep)
				carry = cur.substr(j)
				# 名字两边的空格到了行首行尾就不要了（不然下一行看着缩进了一格）
				out.append(cur.substr(0, j).rstrip(" "))
				var nc := carry + ch
				cur = nc.lstrip(" ")
				para_at = i + 1 - cur.length()
			else:
				cur += ch
		out.append(cur)
	return out


## 断点 j（这一行的第 j 个字前面断）落在 keep 里哪个名字中间，就挪到那个名字前面。line_at 是这一行在 para 里从哪儿开始
static func _keep_names(para: String, line_at: int, j: int, keep: Array) -> int:
	for _pass in 2:  # 挪了一回可能又落进另一个名字里（两个名字挨着）
		var moved := false
		for nm in keep:
			var n := str(nm)
			if n.length() < 2:
				continue
			var cut := line_at + j
			var at := para.find(n, maxi(line_at, cut - n.length() + 1))
			while at != -1 and at < cut:
				if at + n.length() > cut and at > line_at:
					j = at - line_at
					moved = true
					break
				at = para.find(n, at + 1)
		if not moved:
			break
	return j


## 居中的几行字别一行长一行短：同样的行数下，取最窄的那个宽度
static func balanced(text: String, width: float, fs: int, keep: Array = []) -> PackedStringArray:
	var lines := wrap_text(text, width, fs, true, keep)
	if lines.size() < 2:
		return lines
	var lo := width * 0.5
	var hi := width
	for _i in 12:
		var mid := (lo + hi) * 0.5
		if wrap_text(text, mid, fs, true, keep).size() > lines.size():
			lo = mid
		else:
			hi = mid
	return wrap_text(text, hi + 2.0, fs, true, keep)


## 人卡里那段字：别剩一两个字单独一行（「里。」），剩了就把宽度收一点重折，行数不多出来、末行也不再那么短才用
static func card_lines(text: String, width: float, fs: int, keep: Array = []) -> PackedStringArray:
	if text == "":
		return PackedStringArray()
	var lines := wrap_text(text, width, fs, false, keep)
	for k in range(1, 4):
		if lines.size() < 2 or lines[-1].length() > 2:
			break
		var narrow := wrap_text(text, width - fs * k, fs, false, keep)
		if narrow.size() == lines.size() and narrow[-1].length() > 2:
			return narrow
	return lines


static func _lh(fs: int) -> float:
	return round(fs * 1.46)


## 光是数字的用数字那套窄黑体，别的按字号来（小标题最粗的黑体，正文半粗）
static func _font(s: String, fs: int) -> Font:
	return P.num() if fs >= P.FS_LABEL and s.is_valid_float() else P.face(fs)


static func _sw(s: String, fs: int) -> float:
	return _font(s, fs).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


# ----------------------------------------------------------------------
# 量尺寸
# ----------------------------------------------------------------------

const HEAD_TOP := 150.0    ## 结局大字的基线
const TEXT_W := 1400.0     ## 居中那几段字最宽多少
const MEM_LINES := 3       ## 共同回忆那一串最多几行
const LINES_H := 262.0     ## 两条线那一段（分割线 + 线 + 岁数刻度）
const CELL := 26.0         ## 结局图鉴一格多大
const CELL_GAP := 12.0

func setup(life: Dictionary, content: Dictionary, names: Dictionary, width := 1560.0) -> void:
	model = build(life, content, names)
	_w = maxf(MIN_W, width)
	_layout = _measure()
	custom_minimum_size = Vector2(_w, float(_layout.h))
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _measure() -> Dictionary:
	var paper_w := _w - 12.0  # 右下留出错开的色块
	var inner := paper_w - PAD * 2.0
	var tw := minf(TEXT_W, inner)
	var card_w := (inner - MID_W - GAP * 2.0) / 2.0
	var lay := {"paper_w": paper_w, "inner": inner, "tw": tw, "card_w": card_w}
	# 页头：小章一行，结局的大字，那段字
	var pair: Dictionary = model.pair
	var head_lines := PackedStringArray()
	var head := 0.0
	if not pair.is_empty():
		head_lines = balanced(str(pair.text), tw, P.FS_BODY, _keep())
		head = HEAD_TOP + 38.0 + head_lines.size() * _lh(P.FS_BODY)
	else:
		head_lines = balanced(str(model.end_text), tw, P.FS_LABEL, _keep())
		head = 104.0 + head_lines.size() * _lh(P.FS_LABEL)
	lay.head_lines = head_lines
	lay.head = head + 26.0
	# 两张人卡一样高。称号两边用同一个字号：一边的称号长、放不下大字，两边一起缩，并排看着才齐
	var text_lines := {}
	var card_h := 0.0
	var title_fs := P.FS_TITLE
	for r in ROLES:
		var person: Dictionary = model.people[r]
		text_lines[r] = card_lines(str(person.text), card_w - 56.0, P.FS_LABEL, _keep())
		card_h = maxf(card_h, _card_h(person, text_lines[r].size()))
		if str(person.title) != "":
			var room := card_w - 56.0 - _age_w(person)
			var t := "「%s」" % str(person.title)
			while title_fs > P.FS_CAPTION and _sw(t, title_fs) > room:
				title_fs -= 2
	lay.text_lines = text_lines
	lay.title_fs = title_fs
	# 积蓄的数两边一个字号（一边三位数一边两位数，并排时别一大一小）
	var money_fs := P.FS_H
	for r in ROLES:
		var person: Dictionary = model.people[r]
		if person.money == null:
			continue
		var cw := _cell_w(person, card_w - 56.0)
		var shown: Array = Money.parts(float(person.money), true)  # 一辈子攒下的：按年写（ui/money.gd）
		while money_fs > P.FS_CAPTION and _sw(str(shown[0]), money_fs) + 4.0 + _sw(str(shown[1]), P.FS_CAPTION) > cw - 8.0:
			money_fs -= 2
	lay.money_fs = money_fs
	# 一路左边那一列岁数：最宽的那个岁数靠着卡片正文的左边，两张卡一样
	var age_w := 0.0
	for r in ROLES:
		for st in model.people[r].stops:
			age_w = maxf(age_w, _sw("%d 岁" % int(st.age), P.FS_CAPTION))
	lay.stop_lx = age_w + 22.0
	lay.card_h = maxf(card_h, _mid_h())
	# 页脚：两条线，共同回忆一串，街坊的那句话，跟着的几句数，结局图鉴
	var y := float(lay.head) + float(lay.card_h) + 34.0
	lay.lines_top = y
	if not _dict(model.get("lines")).is_empty():
		y += LINES_H
	lay.mem_top = y
	var rows := _bead_rows(tw)
	lay.beads = rows
	if not rows.is_empty():
		y += 44.0 + rows.size() * 50.0 + 6.0
	var b: Dictionary = model.between
	lay.quote_lines = balanced("「%s」" % str(b.quote), tw, P.FS_BODY, _keep()) if str(b.quote) != "" else PackedStringArray()
	lay.quote_top = y
	if not lay.quote_lines.is_empty():
		y += 20.0 + lay.quote_lines.size() * _lh(P.FS_BODY)
	var notes := PackedStringArray()
	# 一句一句地折：拼成一段再折，句子会从中间断开（「…12 回，有 / 9 回选得跟本人一样。」）
	for n in b.notes:
		notes.append_array(balanced(str(n), tw, P.FS_CAPTION, _keep()))
	lay.note_lines = notes
	lay.note_top = y
	if not lay.note_lines.is_empty():
		y += 10.0 + lay.note_lines.size() * _lh(P.FS_CAPTION)
	# 结局图鉴：一格一个结局，一行排不下就折；底下两行字
	var atlas := _dict(model.get("atlas"))
	lay.atlas_top = y
	lay.atlas_rows = 0
	lay.atlas_lines = PackedStringArray()
	if not atlas.is_empty():
		var per := maxi(1, int(floor((tw + CELL_GAP) / (CELL + CELL_GAP))))
		lay.atlas_per = per
		lay.atlas_rows = int(ceil(float(atlas.cells.size()) / per))
		lay.atlas_lines = balanced(atlas_text(atlas), tw, P.FS_CAPTION)
		y += 34.0 + 44.0 + lay.atlas_rows * (CELL + CELL_GAP) + 10.0 + lay.atlas_lines.size() * _lh(P.FS_CAPTION)
		if not atlas.fresh.is_empty():
			y += _lh(P.FS_LABEL) + 4.0
	lay.h = y + (92.0 if not lay.note_lines.is_empty() or int(lay.atlas_rows) > 0 else 76.0)
	return lay


## 结局图鉴底下那行字：见过几种、还差几种、一生几种、走过几种组合
static func atlas_text(a: Dictionary) -> String:
	var left := int(a.total) - int(a.have)
	var bits: Array = ["两个人的结局见过 %d / %d" % [int(a.have), int(a.total)] + ("，还有 %d 种没见过" % left if left > 0 else "，都见过了")]
	bits.append("各自的一生 %d / %d" % [int(a.lives_have), int(a.lives_total)])
	var recent := int(a.get("combos_recent", 0))
	bits.append(("最近 %d 世走过 %d 种组合" % [recent, int(a.combos)]) if recent > 1 else ("走过 %d 种组合" % int(a.combos)))
	return "　·　".join(bits)


## 折行时不拆开的名字（老的 model 里没有就不管）
func _keep() -> Array:
	return _list(model.get("keep"))


## 四项 + 钱那一排一格多宽（和 _draw_person 里一样分）
static func _cell_w(person: Dictionary, w: float) -> float:
	var n := 0
	for k in STATS:
		if _dict(person.stats).has(k):
			n += 1
	if person.money != null:
		n += 1
	return w / float(maxi(n, 1))


## 一路上一站写什么：最后那一档的路名，升过档的后面跟「（N 岁起）」。
## 放不下先省掉逗号后面的补充，再一起缩字（最小 FS_CAPTION）；还放不下，就写这一站起步时的那条路——
## 左边写的是起步那年的岁数，不能配上后来才升到的那一档。
## 返回 { text, fs, later }：text 用 fs 号字写，later 不空就用 FS_CAPTION 跟在后面；text 还放不下的由 _fit 收尾
static func stop_text(s: Dictionary, room: float) -> Dictionary:
	var label := str(s.label)
	var later := ""
	if int(s.get("top", s.age)) != int(s.age):
		later = "（%d 岁起）" % int(s.top)
	if later != "":
		var lw := _sw(later, P.FS_CAPTION) + 4.0
		var cands: Array = [label]
		var head := label.get_slice("，", 0)
		if head != "" and head.length() < label.length():
			cands.append(head)
		var fs := P.FS_LABEL
		while fs >= P.FS_CAPTION:
			for c in cands:
				if _sw(str(c), fs) + lw <= room:
					return {"text": str(c), "fs": fs, "later": later}
			fs -= 2
		label = str(s.get("first", label))
	# 没有「岁起」：路名放不下先省掉逗号后面的补充（课余打工、放了学帮家里），再省掉「 · 」后面的，都放不下才缩字
	for short in [label.get_slice("，", 0), label.get_slice(" · ", 0)]:
		if _sw(label, P.FS_LABEL) <= room:
			break
		if short != "" and short.length() < label.length():
			label = short
	return {"text": label, "fs": P.FS_LABEL, "later": ""}


## 称号那一行（称号、活到几岁）有没有东西写
static func _has_title(person: Dictionary) -> bool:
	return str(person.title) != "" or person.died != null


## 「活到 79 岁」那一截有多宽（称号要给它让地方；和 _draw_person 里一样量）
static func _age_w(person: Dictionary) -> float:
	if person.died == null:
		return 0.0
	return _sw("岁", P.FS_LABEL) + 6.0 + _sw(str(person.died), P.FS_HERO) + 10.0 + _sw("活到", P.FS_CAPTION)


func _card_h(person: Dictionary, text_n: int) -> float:
	var h := BAND + (ORIGIN_H if str(person.origin) != "" else 0.0) + (TITLE_H if _has_title(person) else 16.0)
	h += text_n * _lh(P.FS_LABEL) + 34.0 + (0.0 if _dict(person.get("climb")).is_empty() else CLIMB_H)
	var stops: Array = person.stops
	if not stops.is_empty():
		h += stops.size() * ROW + 14.0
	if not _list(person.get("skills")).is_empty():
		h += SKILL_H
	if not _list(person.get("habits")).is_empty():
		h += SKILL_H
	if str(person.get("wishes", "")) != "":
		h += SKILL_H + (WISH_NOTE_H if str(person.get("wish_note", "")) != "" else 0.0)
	if not _dict(person.stats).is_empty() or person.money != null:
		h += DIAL_H
	return h + 18.0


## 中间那一栏的几行数：[数, 单位, 说的是什么]。从日志里数的只在日志完整时写
func _mid_rows() -> Array:
	var b: Dictionary = model.between
	var rows: Array = []
	if bool(b.whole):
		rows.append([str(b.together), "回", "搭伴做事"])
		if int(b.same) + int(b.apart) > 0:
			rows.append([str(b.same), "关", "同路" if int(b.apart) == 0 else "同路，各走各的 %d 关" % int(b.apart)])
	if int(b.memories) >= 0:
		rows.append([str(b.memories), "段", "共同回忆"])
	if int(b.rate) >= 0:
		rows.append([str(b.rate), "%", "默契时刻想到一块儿"])
	if bool(b.whole) and int(b.days) > 0:
		rows.append([str(b.days), "个", "被记住的日子"])
	return rows


## 中间那一栏要多高：两个圆、几行数、孩子
func _mid_h() -> float:
	var b: Dictionary = model.between
	return 196.0 + _mid_rows().size() * MID_ROW + b.kids.size() * 56.0 + 10.0


const MID_ROW := 84.0
const BEAD_GAP := 34.0


## 一颗珠子连名字（并了几回的带「×几」）有多宽
static func _bead_w(m: Dictionary) -> float:
	var w := 26.0 + _sw(str(m.title), P.FS_LABEL)
	if int(m.get("n", 1)) > 1:
		w += 6.0 + _sw("×%d" % int(m.n), P.FS_CAPTION)
	return w


## 共同回忆一串：一颗珠子一个名字，按宽度排成几行（最多 MEM_LINES 行）。放不下的褪了色的先让，再放不下让最早的；
## 让掉的写成末尾的「还有几段」，它也占地方，一起量
func _bead_rows(width: float) -> Array:
	var mems: Array = model.memories
	if mems.is_empty():
		return []
	var all := 0
	for m in mems:
		all += int(m.n)
	var keep: Array = mems.duplicate()
	while true:
		var items: Array = keep.duplicate()
		var kept := 0
		for m in keep:
			kept += int(m.n)
		if kept < all:
			items.append({"title": "还有 %d 段" % (all - kept), "more": true, "n": 1})
		var rows: Array = [[]]
		var x := 0.0
		for m in items:
			var w := _bead_w(m)
			if x > 0.0 and x + BEAD_GAP + w > width:
				rows.append([])
				x = 0.0
			rows[-1].append(m)
			x += (BEAD_GAP if x > 0.0 else 0.0) + w
		if rows.size() <= MEM_LINES or keep.size() <= 1:
			return rows
		# 先让褪了色的，从最早的让起；都记得清就让最早的
		var drop := -1
		for i in keep.size():
			if not bool(keep[i].vivid):
				drop = i
				break
		keep.remove_at(maxi(drop, 0))
	return []


# ----------------------------------------------------------------------
# 画
# ----------------------------------------------------------------------

func _draw() -> void:
	if model.is_empty() or _layout.is_empty():
		return
	var paper := Rect2(0, 0, float(_layout.paper_w), float(_layout.h) - 12.0)
	Kit.draw_sheet(self, paper, Color(P.OVERLAP, 0.9), 12.0, P.PAPER_HI, 3.0)
	_draw_head()
	var top := float(_layout.head)
	var cw := float(_layout.card_w)
	var ch := float(_layout.card_h)
	_draw_person("qing", Rect2(PAD, top, cw, ch))
	_draw_person("mei", Rect2(paper.end.x - PAD - cw, top, cw, ch))
	_draw_between(Rect2(PAD + cw + GAP, top, float(_layout.inner) - cw * 2.0 - GAP * 2.0, ch))
	_draw_foot()


## 画一行字（y 是基线），返回字宽。align：-1 左、0 中、1 右
func _t(at: Vector2, s: String, fs: int, color: Color, align := -1) -> float:
	var tw := _sw(s, fs)
	var x := at.x - (tw * 0.5 if align == 0 else (tw if align > 0 else 0.0))
	draw_string(_font(s, fs), Vector2(x, at.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
	return tw


## 写一行，宽过 max_w 就缩字（最小 FS_CAPTION）；还放不下就截掉尾巴加「…」
func _fit(at: Vector2, s: String, fs: int, color: Color, max_w: float, align := -1) -> float:
	var fsz := fs
	while fsz > P.FS_CAPTION and _sw(s, fsz) > max_w:
		fsz -= 2
	var text := s
	while text.length() > 1 and _sw(text, fsz) > max_w:
		text = text.substr(0, text.length() - 2) + "…"
	return _t(at, text, fsz, color, align)


## 一行一行画折好的字，top 是第一行字的顶。返回底边
func _lines(lines: PackedStringArray, top: float, x: float, fs: int, color: Color, align := -1) -> float:
	var lh := _lh(fs)
	var asc := P.font().get_ascent(fs)
	for i in lines.size():
		_t(Vector2(x, top + (lh - fs) * 0.5 + asc + i * lh), lines[i], fs, color, align)
	return top + lines.size() * lh


func _draw_head() -> void:
	var right := float(_layout.paper_w) - PAD
	var cx := float(_layout.paper_w) * 0.5
	# 左上：「一生」小章 + 哪个年代生的；右上：第几世
	var chip := "一生"
	var cw := _sw(chip, P.FS_LABEL) + 30.0
	draw_rect(Rect2(PAD, 40, cw, 44), P.OVERLAP)
	_t(Vector2(PAD + 15, 72), chip, P.FS_LABEL, P.PAPER_HI)
	var where := str(model.get("where", "河畔里 · 住对门"))
	if str(model.cohort) != "":
		where = str(model.cohort) + " · " + where
	_t(Vector2(PAD + cw + 20, 71), where, P.FS_CAPTION, P.INK_MID)
	if int(model.life_no) > 1:
		_t(Vector2(right, 71), "第 %d 世" % int(model.life_no), P.FS_LABEL, P.INK_MID, 1)
	var pair: Dictionary = model.pair
	if pair.is_empty():
		_lines(_layout.head_lines, 104.0, cx, P.FS_LABEL, P.INK, 0)
		return
	# 结局的名字：粗宋体，底下一道荧光笔
	var title := str(pair.title)
	var f := P.serif()
	var tw := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, FS_DISPLAY).x
	var base := HEAD_TOP
	Paper.marker(get_canvas_item(), Rect2(cx - tw * 0.5, base - 6.0, tw * 0.5, FS_DISPLAY * 0.2), P.QING, 1.0)
	Paper.marker(get_canvas_item(), Rect2(cx, base - 6.0, tw * 0.5, FS_DISPLAY * 0.2), P.MEI, 4.0)
	draw_string(f, Vector2(cx - tw * 0.5, base), title, HORIZONTAL_ALIGNMENT_LEFT, -1, FS_DISPLAY, P.INK)
	_lines(_layout.head_lines, base + 38.0, cx, P.FS_BODY, P.INK, 0)


func _draw_person(r: String, rect: Rect2) -> void:
	var p: Dictionary = model.people[r]
	var col := P.role_color(r)
	Kit.draw_sheet(self, rect, col, 8.0)
	Kit.draw_band(self, rect, col, BAND)
	var x := rect.position.x + 28.0
	var w := rect.size.x - 56.0
	var y := rect.position.y
	# 色条里只写名字（名字长就缩）；出身在色条底下单独一行，放不下先省掉家境那个词
	_fit(Vector2(x, y + 42), str(p.name), P.FS_H, P.PAPER_HI, w)
	y += BAND
	if str(p.origin) != "":
		var origin := str(p.origin)
		if _sw(origin, P.FS_CAPTION) > w and str(p.origin_short) != "":
			origin = str(p.origin_short)
		_fit(Vector2(x, y + 30.0), origin, P.FS_CAPTION, P.INK_MID, w)
		y += ORIGIN_H
	# 称号 + 活到几岁
	if p.died != null:
		var ax := rect.end.x - 28.0
		var aw := _t(Vector2(ax, y + 63), "岁", P.FS_LABEL, P.INK_MID, 1)
		aw += _t(Vector2(ax - aw - 6.0, y + 65), str(p.died), P.FS_HERO, P.INK, 1) + 6.0
		_t(Vector2(ax - aw - 10.0, y + 63), "活到", P.FS_CAPTION, P.INK_SOFT, 1)
	if str(p.title) != "":
		_fit(Vector2(x - 12.0, y + 61), "「%s」" % str(p.title), int(_layout.title_fs), col, w - _age_w(p))
	y += TITLE_H if _has_title(p) else 16.0
	if not _dict(p.get("climb")).is_empty():
		_draw_climb(p.climb, Vector2(x, y), w, col)
		y += CLIMB_H
	y = _lines(_layout.text_lines[r], y, x, P.FS_LABEL, P.INK_MID) + 16.0
	Kit.hair(self, Vector2(x, y), Vector2(x + w, y))
	y += 18.0
	# 一路：竖着一条线，一站一个圈，走到最后的那站涂实；中间省掉过站的那一截画虚线；考进名次的那站盖个章
	var stops: Array = p.stops
	if not stops.is_empty():
		var lx := x + float(_layout.get("stop_lx", 74.0))
		for i in range(1, stops.size()):
			var a := Vector2(lx, y + (i - 0.5) * ROW)
			var b := Vector2(lx, y + (i + 0.5) * ROW)
			draw_line(a, b, Color(col, 0.75), 4.0, true)
			if bool(stops[i].get("gap", false)):
				# 中间省掉过几站：线上三个点
				var mid := (a + b) * 0.5
				draw_rect(Rect2(mid.x - 5.0, mid.y - 8.0, 10.0, 16.0), P.PAPER_HI)
				for k in [-6.0, 0.0, 6.0]:
					draw_circle(mid + Vector2(0, k), 2.2, col, true, -1.0, true)
		for i in stops.size():
			var s: Dictionary = stops[i]
			var cy := y + (i + 0.5) * ROW
			_t(Vector2(lx - 22.0, cy + 9.0), "%d 岁" % int(s.age), P.FS_CAPTION, P.INK_MID, 1)
			draw_circle(Vector2(lx, cy), 11.0, P.PAPER_HI, true, -1.0, true)
			if i == stops.size() - 1:
				draw_circle(Vector2(lx, cy), 9.0, col, true, -1.0, true)
			draw_arc(Vector2(lx, cy), 9.0, 0, TAU, 24, P.INK, 2.0, true)
			var room := x + w - (lx + 28.0)
			var rank := str(s.get("rank", ""))
			var stamp_w := 0.0
			if rank != "":
				stamp_w = _sw(rank, P.FS_CAPTION) + 20.0
				if stamp_w > room * 0.55:
					stamp_w = 0.0
			var label_room := room - (stamp_w + 16.0 if stamp_w > 0.0 else 0.0)
			# 同一条路后来升了一档：写升到这一档那年几岁；放不下就写起步时那条路（见 stop_text）
			var said := stop_text(s, label_room)
			var lw := 0.0
			if str(said.later) != "":
				lw = _t(Vector2(lx + 28.0, cy + 10.0), str(said.text), int(said.fs), P.INK)
				lw += 4.0 + _t(Vector2(lx + 28.0 + lw + 4.0, cy + 9.0), str(said.later), P.FS_CAPTION, P.INK_SOFT)
			else:
				lw = _fit(Vector2(lx + 28.0, cy + 10.0), str(said.text), int(said.fs), P.INK, label_room)
			if stamp_w > 0.0:
				_stamp(Vector2(lx + 28.0 + lw + 16.0, cy), rank, col, i)
		y += stops.size() * ROW + 14.0
	# 学到手的本事：一行小字，放不下就缩
	var learned: Array = _list(p.get("skills"))
	if not learned.is_empty():
		var lw0 := _t(Vector2(x, y + 28.0), "学到手的", P.FS_CAPTION, P.INK_SOFT)
		_fit(Vector2(x + lw0 + 16.0, y + 28.0), " · ".join(learned), P.FS_CAPTION, P.INK, w - lw0 - 16.0)
		y += SKILL_H
	# 养成的习惯：也是一行
	var formed: Array = _list(p.get("habits"))
	if not formed.is_empty():
		var hw0 := _t(Vector2(x, y + 28.0), "习惯", P.FS_CAPTION, P.INK_SOFT)
		_fit(Vector2(x + hw0 + 16.0, y + 28.0), " · ".join(formed), P.FS_CAPTION, P.INK, w - hw0 - 16.0)
		y += SKILL_H
	# 心愿（服务器 wish.ts）：几桩了了几桩；底下一行是没了的那一桩（「那盘棋，到了也没下完」）
	var wished := str(p.get("wishes", ""))
	if wished != "":
		var ww0 := _t(Vector2(x, y + 28.0), "心愿", P.FS_CAPTION, P.INK_SOFT)
		_fit(Vector2(x + ww0 + 16.0, y + 28.0), wished, P.FS_CAPTION, P.INK, w - ww0 - 16.0)
		y += SKILL_H
		var note := str(p.get("wish_note", ""))
		if note != "":
			_fit(Vector2(x + ww0 + 16.0, y + 14.0), note, P.FS_CAPTION, P.INK_MID, w - ww0 - 16.0)
			y += WISH_NOTE_H
	# 四项 + 钱：贴着人卡的底边，两张卡并排的时候一样高
	var st: Dictionary = p.stats
	var cells: Array = []
	for k in STATS:
		if st.has(k):
			cells.append(k)
	if p.money != null:
		cells.append("money")
	if cells.is_empty():
		return
	y = rect.end.y - 18.0 - DIAL_H
	var cell_w := _cell_w(p, w)
	for i in cells.size():
		var c := Vector2(x + cell_w * (i + 0.5), y + 40.0)
		if cells[i] == "money":
			# 数大字、「块」小字跟在后面，和中间那一栏的数一个写法；数太长就缩
			var shown: Array = Money.parts(float(p.money), true)
			var num := str(shown[0])
			var fs := int(_layout.get("money_fs", P.FS_H))
			var nw := _sw(num, fs)
			var x0 := c.x - (nw + 4.0 + _sw(str(shown[1]), P.FS_CAPTION)) * 0.5
			_t(Vector2(x0, c.y + 14), num, fs, P.INK)
			_t(Vector2(x0 + nw + 4.0, c.y + 14), str(shown[1]), P.FS_CAPTION, P.INK_MID)
			_t(Vector2(c.x, y + 104.0), "积蓄", P.FS_CAPTION, P.INK_MID, 0)
		else:
			_dial(c, st[cells[i]], col)
			_t(Vector2(c.x, y + 104.0), str(P.STAT_NAME[cells[i]]), P.FS_CAPTION, P.INK_MID, 0)


## 一项属性的圆表：细的一整圈是满分；实色到走的时候，浅色到最高到过的（比走的时候高才有），
## 生来的那个数是圈上一道短墨线（往下掉了也看得出来）；中间写走的时候的数
## 这辈子走了几等：五级小台阶，空心圈是生来站的那级，实心的是走的时候站的那级，走过的几级涂上颜色
func _draw_climb(c: Dictionary, at: Vector2, w: float, col: Color) -> void:
	var from := int(c.from)
	var to := int(c.to)
	var top := func(k: int) -> Vector2: return at + Vector2(k * 38.0 + 19.0, 78.0 - 14.0 - k * 8.0)
	for k in 5:
		var h := 14.0 + k * 8.0
		var on := k >= mini(from, to) and k <= maxi(from, to)
		Paper.sheet(get_canvas_item(), Rect2(at + Vector2(k * 38.0, 78.0 - h), Vector2(39.0, h)), Color(col, 0.28) if on else P.PAPER_HI, P.INK, Color(0, 0, 0, 0), Vector2.ZERO, 2.2, 1.0)
	for d in [[from, P.PAPER_HI], [to, col]]:
		var o: Vector2 = top.call(int(d[0])) - Vector2(0, 11.0)
		draw_circle(o, 10.0, d[1], true, -1.0, true)
		draw_arc(o, 10.0, 0, TAU, 28, P.INK, 2.4, true)
	var x := at.x + 5 * 38.0 + 26.0
	var room := at.x + w - x
	_fit(Vector2(x, at.y + 40.0), str(c.text), P.FS_BODY, P.INK, room)
	var gap := absi(to - from)
	var note := "还是那一等" if gap == 0 else "往%s走了%s等" % ["上" if to > from else "下", ["", "一", "两", "三", "四"][gap]]
	_fit(Vector2(x, at.y + 76.0), note, P.FS_CAPTION, P.INK_MID, room)


func _dial(c: Vector2, v: Dictionary, col: Color) -> void:
	var r := 36.0
	var start := -PI * 0.5
	draw_arc(c, r, 0, TAU, 64, P.HAIR, 6.0, true)
	var peak := float(v.peak) / 100.0
	var fin := float(v.final) / 100.0
	var born := float(v.born) / 100.0
	if peak > fin:
		draw_arc(c, r, start, start + TAU * peak, 64, Color(col, 0.3), 6.0, true)
	if fin > 0.0:
		draw_arc(c, r, start, start + TAU * fin, 64, col, 6.0, true)
	if born > 0.0:
		var a := start + TAU * born
		var d := Vector2(cos(a), sin(a))
		draw_line(c + d * (r - 8.0), c + d * (r + 6.0), P.PAPER_HI, 6.0, true)
		draw_line(c + d * (r - 7.0), c + d * (r + 5.0), P.INK, 3.0, true)
	# 满分那三位数小一号，别挨着圈
	_t(c + Vector2(0, 10 if int(v.final) < 100 else 8), str(int(v.final)), P.FS_LABEL if int(v.final) < 100 else P.FS_CAPTION, P.INK, 0)


## 名次的章：专色底纸色字，歪一点，像刚盖上去（上下挨着的两个章歪向两边，盒子比一行矮，不叠在一起）
func _stamp(at: Vector2, text: String, col: Color, i: int) -> void:
	var tw := _sw(text, P.FS_CAPTION)
	var tilt := -0.025 if i % 2 == 0 else 0.025
	draw_set_transform(at + Vector2(tw * 0.5 + 10.0, 0), tilt, Vector2.ONE)
	var box := Rect2(Vector2(-tw * 0.5 - 10.0, -15.0), Vector2(tw + 20.0, 30.0))
	draw_rect(Rect2(box.position + Vector2(2, 2), box.size), Color(P.INK, 0.25))
	draw_rect(box, col)
	draw_string(P.font(), Vector2(-tw * 0.5, 8.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION, P.PAPER_HI)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_between(rect: Rect2) -> void:
	var b: Dictionary = model.between
	var cx := rect.get_center().x
	var y := rect.position.y + 8.0
	# 两个圆：最后有多亲近就叠多少（和长卷卷尾一个算法）
	var close: Variant = b.close
	var k := clampf(float(close) / 100.0, 0.0, 1.0) if close != null else 0.0
	Kit.draw_pair(self, Vector2(cx, y + 72.0), 62.0, lerpf(116.0, 0.0, k), 1.0, 3.0)
	y += 168.0
	# 和 HUD、菜单一个写法：往下取整
	var bits: Array = []
	if close != null:
		bits.append("亲近 %d" % int(float(close)))
	if b.sync != null:
		bits.append("默契 %d" % int(float(b.sync)))
	if not bits.is_empty():
		_t(Vector2(cx, y), "  ·  ".join(bits), P.FS_CAPTION, P.INK_MID, 0)
	y += 28.0
	for row in _mid_rows():
		Kit.hair(self, Vector2(rect.position.x + 20.0, y), Vector2(rect.end.x - 20.0, y))
		var nw := _sw(str(row[0]), P.FS_H)
		var uw := _sw(str(row[1]), P.FS_CAPTION)
		var x0 := cx - (nw + 6.0 + uw) * 0.5
		_t(Vector2(x0, y + 46.0), str(row[0]), P.FS_H, P.OVERLAP)
		_t(Vector2(x0 + nw + 6.0, y + 46.0), str(row[1]), P.FS_CAPTION, P.OVERLAP)
		_fit(Vector2(cx, y + 74.0), str(row[2]), P.FS_CAPTION, P.INK_MID, rect.size.x - 16.0, 0)
		y += MID_ROW
	# 孩子：两个人一起的写「孩子」，一个人的写是谁家的
	for kid in b.kids:
		var of: Array = kid.of
		var parent := str(_dict(model.people.get(str(of[0]))).get("name", "")) if of.size() == 1 else ""
		var tail := " · " + str(kid.name)
		var room := rect.size.x - 16.0
		var line := ("%s家的孩子" % parent if parent != "" else "孩子") + tail
		var fs := P.FS_LABEL
		while fs > P.FS_CAPTION and _sw(line, fs) > room:
			fs -= 2
		# 还放不下：截的是大人的名字，孩子的名字留着
		while parent.length() > 1 and _sw(line, fs) > room:
			parent = parent.substr(0, parent.length() - 1)
			line = parent + "…家的孩子" + tail
		Kit.hair(self, Vector2(rect.position.x + 20.0, y), Vector2(rect.end.x - 20.0, y))
		_t(Vector2(cx, y + 40.0), line, fs, P.INK, 0)
		y += 56.0


## 分割线中间写个小标题（「共同回忆」那种写法）
func _divider(y: float, label: String) -> void:
	var paper_w := float(_layout.paper_w)
	var cx := paper_w * 0.5
	Kit.hair(self, Vector2(PAD, y), Vector2(paper_w - PAD, y))
	var lw := _sw(label, P.FS_CAPTION) + 28.0
	draw_rect(Rect2(cx - lw * 0.5, y - 17.0, lw, 34.0), P.PAPER_HI)
	_t(Vector2(cx, y + 8.0), label, P.FS_CAPTION, P.INK_MID, 0)


## 两条线：从同一个门口出发，一块儿做事的那几年挨着，各忙各的那几年分开；一个人走了，那条线就停在那儿
func _draw_lines() -> void:
	var ln := _dict(model.get("lines"))
	if ln.is_empty():
		return
	var paper_w := float(_layout.paper_w)
	var top := float(_layout.lines_top)
	_divider(top, "两个人，隔着多远")
	var ages: Array = ln.ages
	var withs: Array = ln.with
	var span := 10.0
	for r in ROLES:
		span = maxf(span, float(ln.end[r]))
	span = ceil(span / 10.0) * 10.0
	var x0 := PAD + _sw("同一年生", P.FS_CAPTION) + 30.0
	var x1 := paper_w - PAD - 90.0
	var cy := top + 112.0
	var near := 8.0   # 挨着的时候隔多远
	var far := 92.0   # 各忙各的时候隔多远
	var xa := func(age: float) -> float: return x0 + (x1 - x0) * clampf(age / span, 0.0, 1.0)
	var pts := closeness_by_age(ages, withs, int(span))
	# 岁数刻度：每十岁一个
	var a := 0.0
	while a <= span + 0.1:
		var tx: float = xa.call(a)
		draw_line(Vector2(tx, cy + far * 0.5 + 26.0), Vector2(tx, cy + far * 0.5 + 32.0), P.HAIR, 2.0)
		_t(Vector2(tx, cy + far * 0.5 + 58.0), "%d" % int(a), P.FS_CAPTION, P.INK_SOFT, 0)
		a += 10.0
	_t(Vector2(float(xa.call(span)) + 26.0, cy + far * 0.5 + 58.0), "岁", P.FS_CAPTION, P.INK_SOFT)
	# 最后一回一块儿做事：竖一道细线，标上那年几岁
	var last := int(ln.last)
	var stop := minf(float(ln.end.qing), float(ln.end.mei))
	var note := ""
	if last < 0:
		note = "没怎么一块儿做过事"
	elif float(last) >= stop - 6.0:
		note = "一块儿做事，一直做到 %d 岁" % last
	else:
		note = "最后一回一块儿做事：%d 岁" % last
	if last >= 0:
		var lx: float = xa.call(float(last))
		for k in range(0, int(far) + 20, 10):
			draw_line(Vector2(lx, cy - far * 0.5 - 10.0 + k), Vector2(lx, cy - far * 0.5 - 4.0 + k), P.INK_SOFT, 1.5)
		var nw := _sw(note, P.FS_CAPTION)
		var nx := clampf(lx - nw * 0.5, x0, x1 - nw)
		_t(Vector2(nx, top + 46.0), note, P.FS_CAPTION, P.INK_MID)
	else:
		_t(Vector2(x0, top + 46.0), note, P.FS_CAPTION, P.INK_MID)
	# 两条线：青在上、梅在下，按一块儿做事的多少往中间收；画到各自走的那年
	for idx in ROLES.size():
		var r: String = ROLES[idx]
		var side := -1.0 if idx == 0 else 1.0
		var col := P.role_color(r)
		var end_age := float(ln.end[r])
		var line := PackedVector2Array()
		var held := -1.0  # 先走的那位走了以后，剩下的这条线不再跟着「一块儿做事」晃，停在那年的远近上
		for i in pts.size():
			var pa: Vector2 = pts[i]
			if pa.x > end_age:
				break
			if pa.x > stop:
				if held < 0.0:
					held = pa.y if i == 0 else float((pts[i - 1] as Vector2).y)
				pa.y = held
			var gap := lerpf(far, near, pa.y)
			line.append(Vector2(xa.call(pa.x), cy + side * gap * 0.5))
		if line.size() < 2:
			continue
		var tail: Vector2 = line[line.size() - 1]
		var gap_end := absf(tail.y - cy) * 2.0
		if float(xa.call(end_age)) > tail.x + 1.0:
			line.append(Vector2(xa.call(end_age), cy + side * gap_end * 0.5))
			tail = line[line.size() - 1]
		var shadow := PackedVector2Array()
		for pt in line:
			shadow.append(pt + Vector2(2.0, 2.0))
		draw_polyline(shadow, Color(P.INK, 0.18), 6.0, true)
		draw_polyline(line, col, 6.0, true)
		# 线头：走了的是实心点和岁数，还在的是空心圈
		if bool(ln.gone[r]):
			draw_circle(tail, 8.0, P.INK, true, -1.0, true)
			draw_circle(tail, 5.0, col, true, -1.0, true)
		else:
			draw_circle(tail, 9.0, P.PAPER_HI, true, -1.0, true)
			draw_arc(tail, 8.0, 0, TAU, 20, col, 3.0, true)
		var who := str(model.people[r].name)
		# 名字写在线头外侧：青的往上、梅的往下，两条线挨着收尾也不叠在一起
		_t(tail + Vector2(14.0, -8.0 if idx == 0 else 26.0), who, P.FS_CAPTION, col)
	# 起点：同一个门口
	draw_circle(Vector2(x0, cy), 10.0, P.PAPER_HI, true, -1.0, true)
	draw_arc(Vector2(x0, cy), 10.0, 0, TAU, 24, P.INK, 2.5, true)
	_t(Vector2(x0 - 16.0, cy + 9.0), "同一年生", P.FS_CAPTION, P.INK_MID, 1)


## 结局图鉴：一格一个两个人的结局。见过的涂叠印色，这一回的是梅色带个圈，没见过的空格，藏着的只画四个角
func _draw_atlas() -> void:
	var atlas := _dict(model.get("atlas"))
	if atlas.is_empty() or int(_layout.atlas_rows) == 0:
		return
	var paper_w := float(_layout.paper_w)
	var cx := paper_w * 0.5
	var y := float(_layout.atlas_top) + 34.0
	_divider(y, "结局图鉴")
	y += 44.0
	var cells: Array = atlas.cells
	var per := int(_layout.atlas_per)
	for row in int(_layout.atlas_rows):
		var n := mini(per, cells.size() - row * per)
		var w := n * CELL + (n - 1) * CELL_GAP
		var x := cx - w * 0.5
		for i in n:
			var c: Dictionary = cells[row * per + i]
			var box := Rect2(x + i * (CELL + CELL_GAP), y, CELL, CELL)
			match str(c.state):
				"this":
					draw_rect(box.grow(7.0), P.PAPER_HI)
					draw_rect(Rect2(box.position + Vector2(2, 2), box.size), P.OVERLAP)
					draw_rect(box, P.MEI)
					draw_rect(box.grow(6.0), P.INK, false, 2.0)
				"seen":
					draw_rect(Rect2(box.position + Vector2(2, 2), box.size), Color(P.MEI, 0.5))
					draw_rect(box, P.OVERLAP)
				"hidden":
					for k in 4:
						var cn := box.position + Vector2(CELL if k % 2 == 1 else 0.0, CELL if k >= 2 else 0.0)
						var dx := -1.0 if k % 2 == 1 else 1.0
						var dy := -1.0 if k >= 2 else 1.0
						draw_line(cn, cn + Vector2(dx * 8.0, 0), P.INK_SOFT, 2.0)
						draw_line(cn, cn + Vector2(0, dy * 8.0), P.INK_SOFT, 2.0)
				_:
					draw_rect(box, P.INK_SOFT, false, 2.0)
		y += CELL + CELL_GAP
	y += 10.0
	var fresh: Array = atlas.fresh
	if not fresh.is_empty():
		var line := "头一回走到" + "".join(fresh.map(func(t): return "「%s」" % str(t)))
		_fit(Vector2(cx, y + _lh(P.FS_LABEL) * 0.78), line, P.FS_LABEL, P.OVERLAP, float(_layout.tw), 0)
		y += _lh(P.FS_LABEL) + 4.0
	_lines(_layout.atlas_lines, y, cx, P.FS_CAPTION, P.INK_MID, 0)


func _draw_foot() -> void:
	var paper_w := float(_layout.paper_w)
	var cx := paper_w * 0.5
	_draw_lines()
	_draw_atlas()
	# 共同回忆一串：记得清的实心叠印色，褪了色的空圈灰字；并了几回的后面跟个「×几」
	var rows: Array = _layout.beads
	if not rows.is_empty():
		var y := float(_layout.mem_top)
		Kit.hair(self, Vector2(PAD, y), Vector2(paper_w - PAD, y))
		var label := "共同回忆"
		var lw := _sw(label, P.FS_CAPTION) + 28.0
		draw_rect(Rect2(cx - lw * 0.5, y - 17.0, lw, 34.0), P.PAPER_HI)
		_t(Vector2(cx, y + 8.0), label, P.FS_CAPTION, P.INK_MID, 0)
		# 有褪了色的：分割线右头注一句空圈是什么
		var faded := false
		for row in rows:
			for m in row:
				if not m.get("more", false) and not bool(m.vivid):
					faded = true
		if faded:
			var legend := "褪了色的"
			var gw := _sw(legend, P.FS_CAPTION)
			var gx := paper_w - PAD - gw
			draw_rect(Rect2(gx - 40.0, y - 17.0, gw + 40.0, 34.0), P.PAPER_HI)
			draw_arc(Vector2(gx - 18.0, y), 7.0, 0, TAU, 20, P.INK_SOFT, 2.0, true)
			_t(Vector2(gx, y + 8.0), legend, P.FS_CAPTION, P.INK_SOFT)
		y += 44.0
		for row in rows:
			var widths: Array = []
			var total := 0.0
			for m in row:
				var w := _bead_w(m)
				widths.append(w)
				total += w
			total += BEAD_GAP * (row.size() - 1)
			var x := cx - total * 0.5
			for i in row.size():
				var m: Dictionary = row[i]
				var c := Vector2(x + 8.0, y + 25.0)
				var ink := P.INK_SOFT
				if m.get("more", false):
					pass
				elif bool(m.vivid):
					ink = P.OVERLAP
					draw_circle(c + Vector2(1.5, 1.5), 8.0, P.MEI, true, -1.0, true)
					draw_circle(c, 8.0, P.OVERLAP, true, -1.0, true)
				else:
					draw_arc(c, 7.0, 0, TAU, 20, P.INK_SOFT, 2.0, true)
				var tw := _t(Vector2(x + 26.0, y + 35.0), str(m.title), P.FS_LABEL, ink)
				if int(m.get("n", 1)) > 1:
					_t(Vector2(x + 26.0 + tw + 6.0, y + 35.0), "×%d" % int(m.n), P.FS_CAPTION, ink)
				x += float(widths[i]) + BEAD_GAP
			y += 50.0
	# 街坊替这一辈子说的那句，和跟着的几句数
	if not _layout.quote_lines.is_empty():
		_lines(_layout.quote_lines, float(_layout.quote_top) + 20.0, cx, P.FS_BODY, P.INK, 0)
	if not _layout.note_lines.is_empty():
		_lines(_layout.note_lines, float(_layout.note_top) + 10.0, cx, P.FS_CAPTION, P.INK_SOFT, 0)
	# 右下角：两个小圆和「同岁」，存成图拿出去也认得出是哪儿来的
	var right := paper_w - PAD
	var by := float(_layout.h) - 12.0 - 30.0
	var mw := _t(Vector2(right, by), "同岁", P.FS_CAPTION, P.INK_SOFT, 1)
	Kit.draw_pair(self, Vector2(right - mw - 24.0, by - 8.0), 9.0, 10.0)
	# 左下角：圆表怎么看（存成图给没玩过的人看也看得懂）
	for r in ROLES:
		if not _dict(model.people[r].stats).is_empty():
			_fit(Vector2(PAD, by), "圆表：实色是走的时候，浅色是最高的时候，短线是生下来的时候", P.FS_CAPTION, P.INK_MID, paper_w - PAD * 2.0 - mw - 80.0)
			break


# ----------------------------------------------------------------------
# 存图
# ----------------------------------------------------------------------

## 存图时一边最多这么多像素（和长卷一样：不少手机纹理上限 4096）
const MAX_TEXTURE := 4096
const SAVE_MARGIN := 40.0


## 把这张纸存成一张图：四周留一圈底纸，按 2 倍画（手机上看清楚），超过 MAX_TEXTURE 就按比例缩。要在场景树里调用
## 存下来的图多少像素：纸加一圈白边，按 zoom 倍放大，长边不过 MAX_TEXTURE（超高的纸整体缩）
static func save_size(full: Vector2, zoom := 2.0) -> Vector2i:
	var page := full + Vector2(SAVE_MARGIN, SAVE_MARGIN) * 2.0
	var k := minf(zoom, float(MAX_TEXTURE) / maxf(page.x, page.y))
	return Vector2i(maxi(1, int(floor(page.x * k))), maxi(1, int(floor(page.y * k))))


func save_png(path: String, zoom := 2.0) -> Error:
	var full := custom_minimum_size
	if full.x < 1.0 or full.y < 1.0 or not is_inside_tree():
		return ERR_UNCONFIGURED
	var margin := Vector2(SAVE_MARGIN, SAVE_MARGIN)
	var page := full + margin * 2.0
	var vp := SubViewport.new()
	vp.size = save_size(full, zoom)
	vp.size_2d_override = Vector2i(page)
	vp.size_2d_override_stretch = true
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var bg := ColorRect.new()
	bg.color = P.PAPER
	bg.size = page
	vp.add_child(bg)
	var copy: Control = load("res://scripts/ui/life_summary.gd").new()
	copy.model = model
	copy._w = _w
	copy._layout = _layout
	copy.custom_minimum_size = full
	copy.size = full
	copy.position = margin
	vp.add_child(copy)
	add_child(vp)
	# 等两帧让它画完。不等 RenderingServer.frame_post_draw：没有显卡的环境里那个信号不来，会一直等下去
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		vp.queue_free()
		return ERR_UNCONFIGURED
	var err := ERR_CANT_CREATE
	var tex := vp.get_texture()
	var img: Image = tex.get_image() if tex != null else null
	if img != null and not img.is_empty():
		err = img.save_png(path)
	vp.queue_free()
	return err
