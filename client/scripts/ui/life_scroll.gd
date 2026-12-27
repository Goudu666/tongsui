extends Control
## 人生长卷：一张横着展开的纸，两条线从三岁画到最后。
##
## 它只画一件事：两个人各有各的关口，哪几关走到了一起，哪几关分开了。
##   - 关口是站。两个人走了同一条路，两个圆叠在一起，两条线并成一条叠印的深色；各走各的，两条线分开走到下一站。
##   - 线之间的细针脚是搭伴的日子：离得再远，那天也是缝在一起的。
##   - 线中间的小点是共同回忆，名字写在下面；褪了色的只剩一个空圈。
##   - 一个人先走了，线停在那一年；剩下的那条线回到纸的正中间，一个人走完。
##   - 纸的上沿一排小字是年代大事（log kind "era"）：「年代 · 标题」，那一年在纸边上掐一道。
##   - 拉过的钩（log kind "promise"）：从拉钩那天到兑上那天，一根细线横在两条线上头，线尾盖一枚两色叠印的「钩」；
##     没兑上的，线尾是一个灰的虚线空框，旁边一句话。
## 数据全部来自结局时服务器给的 life（log / memories / persons / ending）和内容表，不另存东西。
## 横屏优先：高度固定 HEIGHT，宽度按站数算（约五千像素），外面套一层横向滚动（见 view()）。
## 回放（ui/life_replay.gd）用的也是这张纸：它只管告诉纸「笔尖走到哪儿了」（pen / now / clock），
## 纸自己决定哪些东西已经印上去、刚印上去的那一下怎么弹。平时 pen 是负数，整张都印好了，和回放无关。

const KnockMark := preload("res://scripts/duet/knock_mark.gd")
const NatureUi := preload("res://scripts/duet/nature_ui.gd")
const Near := preload("res://scripts/ui/near.gd")
const P := preload("res://scripts/ui/palette.gd")
const Money := preload("res://scripts/ui/money.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const SealedPaper := preload("res://scripts/ui/sealed_paper.gd")
const PageBack := preload("res://scripts/ui/page_back.gd")
const LifeTime := preload("res://scripts/ui/life_time.gd")
const Era := preload("res://scripts/ui/era.gd")
const DayAlbum := preload("res://scripts/ui/day_album.gd")
const SnapAlbum := preload("res://scripts/ui/snap_album.gd")
const InkLine := preload("res://scripts/ui/ink_line.gd")
const PromiseCard := preload("res://scripts/ui/promise_card.gd")

const HEIGHT := 880.0
const LEFT := 420.0        ## 卷首（标题）占的宽度，第一站之前
const STEP := 340.0        ## 相邻两站之间的距离
const TAIL := 900.0        ## 卷尾（结局、题词）占的宽度
const TAIL_SLIP := 640.0   ## 再往右：小时候封着、老了才拆的那几行字，一栏两张（docs/SEALED.md）
const TAIL_ART := 340.0    ## 卷尾右边再贴一张画（最后一章的河边）占的宽度
const MID := 440.0         ## 两条线中间那条看不见的轴
const SEP_START := 30.0    ## 还没过第一关：两扇对着的门
const SEP_SAME := 7.0      ## 同路：两条线挨着，中间叠印
const SEP_APART := 78.0    ## 各走各的
const LINE := 9.0
const STAGE_NAME := {"childhood": "童年", "teen": "少年", "young": "青年", "middle": "中年", "old": "老年"}
const ROLES := ["qing", "mei"]
const STAGE_FS := 46
const PIC := Vector2(236, 196)  ## 相片连白边的大小
const PIC_Y := 640.0

var model: Dictionary = {}
var names: Dictionary = {}
var _anchors: Array = []   ## [{ turn, x }]，turn 递增：卷首、每一站、卷尾

# ---- 回放时由 life_replay.gd 写的几样（平时不用管）----
const SAMPLE := 6.0        ## 线每隔这么多像素取一个点
var pen := -1.0            ## 笔尖走到的 x；负数 = 不在回放，整张都印好了
var now := 0.0             ## 回放的钟（秒）
var pulse := 0.0           ## 笔尖外面那一圈跟着拍子亮多少（0~1）
var clock := Callable()    ## x → 笔尖第几秒走到这儿（回放的时间表）
var tail_at := {}          ## 卷尾那几段各是第几秒印的：pair / text / qing / mei / counts / art
var window := Vector2(-INF, INF)  ## 屏幕上露着的那一段（x 的范围）：外面的不画，省得每帧画一整卷
var _hit := {}             ## x → 第几秒（clock 的结果攥着，别每帧都去查）
var _memo: Array = []      ## 共同回忆的名字各排在哪儿：[{ x, w, y }]，y 负数 = 排不下，只留个点
var _pics: Array = []      ## 贴在纸下半截空处的相片：[{ ch, title, r, tex 这一世自己留下的那张（没有就贴这一章的画） }]
var _trace := {}           ## 两条线和叠印的那几段，取好的点：{ qing, mei, overlap: [段] }。setup 之后头一回画的时候算


## 键在、值却是 null 的时候（半截的快照）当空的用
static func _list(v: Variant) -> Array:
	return v if v is Array else []


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


## 把 life 整理成长卷要画的东西（纯数据，单测用）。
## 返回 { last, close, stations, stitches, memories, deaths, pair, lives, counts, eras, homes, promises, knocks }
static func build(life: Dictionary, content: Dictionary) -> Dictionary:
	var events := {}
	for ev in _list(content.get("events")):
		events[str(ev.id)] = ev
	var gate_memory := {}  # 关口 id → 这一关留下的回忆
	var memories: Array = []
	for m in _list(life.get("memories")):
		var is_gate := str(m.get("eventId", "")).begins_with("m_") and events.has(str(m.eventId)) and str(events[str(m.eventId)].get("kind", "")) == "milestone"
		if is_gate:
			gate_memory[str(m.eventId)] = m
		else:
			memories.append({"turn": int(m.get("turn", 0)), "age": int(m.get("age", 0)), "title": str(m.get("title", "")), "vivid": int(m.get("vivid", 1)) > 0})
	var stations: Array = []
	var stitches: Array = []
	var deaths := {}
	var eras: Array = []
	var homes: Array = []  # 家里添了样东西（kind "home"，content/home.yaml）：纸的下沿掐一道小记号
	var promises: Array = []  # 拉过的钩（kind "promise"，服务器 promise.ts）：{ id, made 拉钩那天, turn 了结那天（还开着是 -1）, state, title, note }
	var knocks: Array = []  # 三下暗号（kind "knock"，服务器 knock.ts）：定下来那天一处，走了的人敲最后一回那天一处
	var counts := {"days": 0, "together": 0, "same": 0, "apart": 0, "memories": _list(life.get("memories")).size()}
	var slips: Array = []  # 拆开过的那几行字（kind "sealed"，服务器 sealed.ts）
	var backs: Array = []  # 贴在对方身上的那几张纸（kind "back"，服务器 back.ts）：揭下来那天，一小张粘在 TA 的线上
	var nicks := {}  # 外号（kind "nick"，服务器 nick.ts）：最后叫定的那个
	var last := 0
	for e in _list(life.get("log")):
		var turn := int(e.get("turn", 0))
		match str(e.get("kind", "")):
			"era":
				eras.append({"turn": turn, "line": Era.log_line(e)})
			"home":
				var h := _dict(e.get("home"))
				if str(h.get("role", "")) in ROLES:
					homes.append({"turn": turn, "role": str(h.role), "name": str(h.get("name", ""))})
			"skill":
				# 学到手一样本事（content/skills.yaml）：和家里添东西一样，在纸的下沿掐一道
				var sk := _dict(e.get("skill"))
				if str(sk.get("role", "")) in ROLES:
					homes.append({"turn": turn, "role": str(sk.role), "name": str(sk.get("name", ""))})
			"habit":
				# 养成了一个习惯（content/habits.yaml）：也掐一道。养满十年、三十年的不掐
				var hb := _dict(e.get("habit"))
				if str(hb.get("role", "")) in ROLES and int(hb.get("lv", 0)) == 0:
					homes.append({"turn": turn, "role": str(hb.role), "name": str(hb.get("name", ""))})
			"wish":
				# 了了一桩心愿（服务器 wish.ts）：和学到手一样本事一样，在纸的下沿掐一道
				var wi := _dict(e.get("wish"))
				if str(wi.get("role", "")) in ROLES and str(wi.get("id", "")) != "":
					homes.append({"turn": turn, "role": str(wi.role), "name": str(wi.get("title", ""))})
			"pursuit":
				# 爱好（服务器 pursuit.ts）：头一回做成的要紧东西、练到顶那天掐一道，中间那几级不掐
				var pu := _dict(e.get("pursuit"))
				if str(pu.get("role", "")) in ROLES and (str(pu.get("work", "")) != "" or str(pu.get("aim", "")) != "" or int(pu.get("lv", 0)) >= 10):
					homes.append({"turn": turn, "role": str(pu.role), "name": str(pu.aim) if str(pu.get("aim", "")) != "" else str(pu.work) if str(pu.get("work", "")) != "" else str(pu.get("name", "")) + "到顶"})
			"promise":
				var pi := _dict(e.get("promise"))
				var pid := str(pi.get("id", ""))
				if str(pi.get("state", "")) == "made":
					promises.append({"id": pid, "made": turn, "turn": -1, "state": "open", "title": str(pi.get("title", "")), "note": ""})
				else:
					# 兑上了 / 没兑上：接在同一个钩拉上的那一条后面（找不到拉钩那条的半截日志就不画）
					for k in range(promises.size() - 1, -1, -1):
						if str(promises[k].id) == pid and str(promises[k].state) == "open":
							promises[k].turn = turn
							promises[k].state = "kept" if str(pi.get("state", "")) == "kept" else "missed"
							promises[k].note = str(e.get("text", ""))
							break
			"nature":
				# 互相说过对方是个什么样的人（服务器 nature.ts）：各掐一道，写 TA 说我的那个词
				var na := _dict(e.get("nature"))
				for r in ROLES:
					var said := NatureUi.word(content, str(na.get("mei" if r == "qing" else "qing", "")))
					if not said.is_empty():
						homes.append({"turn": turn, "role": r, "name": str(said.name)})
			"back":
				var bk := _dict(e.get("back"))
				if str(bk.get("who", "")) in ROLES:
					backs.append({"turn": turn, "who": str(bk.who), "ink": InkLine.lines(_list(bk.get("ink")))})
			"nick":
				var nk := _dict(e.get("nick"))
				if str(nk.get("who", "")) in ROLES:
					nicks[str(nk.who)] = str(nk.get("n", ""))
			"knock":
				var kn := _dict(e.get("knock"))
				if KnockMark.gaps_of(kn).size() == 2:
					knocks.append({"turn": turn, "by": str(kn.get("by", "qing")), "gaps": KnockMark.gaps_of(kn), "last": str(kn.get("what", "")) == "last"})
			"sealed":
				var sl := _dict(e.get("sealed"))
				if str(sl.get("from", "")) in ROLES and str(sl.get("text", "")) != "":
					slips.append({"k": str(sl.get("k", "box")), "from": str(sl.from), "text": str(sl.text), "wrote": int(sl.get("wrote", 8)), "opened": int(e.get("age", 0)), "past": sl.get("past") == true})
			"day":
				counts.days += 1
				last = maxi(last, turn)
			"together":
				counts.together += 1
				# 一天里的先后：早上六点半到晚上十点，摊在这个日子的宽度里
				stitches.append(turn + clampf((float(e.get("minute", 390)) - 390.0) / 930.0, 0.0, 0.95))
			"death":
				for r in ROLES:
					var p: Dictionary = _dict(_dict(life.get("persons")).get(r))
					if not deaths.has(r) and not bool(p.get("alive", true)) and str(e.get("text", "")).find("%d 岁" % int(p.get("diedAtAge", -1))) >= 0 and str(e.get("text", "")).begins_with(str(p.get("name", "？？"))):
						deaths[r] = {"turn": turn, "age": int(p.diedAtAge)}
				last = maxi(last, turn)
			"milestone":
				var id := ""
				for r in ROLES:
					if e.get("events", {}).get(r) != null:
						id = str(e.events[r])
				var ev: Dictionary = events.get(id, {})
				var results: Dictionary = e.get("results", {}) if e.get("results") is Dictionary else {}
				var roads := {}
				for r in ROLES:
					if not results.has(r):
						continue
					var res: Dictionary = results[r]
					roads[r] = {
						"option": str(res.get("option", "")),
						"text": _short(_option_text(ev, str(res.get("option", "")))),
						"score": res.get("score") if bool(res.get("scored", true)) else null,
						"unit": str(res.get("unit", "分")),
						"grade": res.get("grade"),
						"shadow": _list(e.get("shadow")).has(r),
					}
				var both := roads.size() == 2
				# joins：花钱进的重点和考进去的是同一所学校，算同路（服务器 lifeRoad 同一个规矩）
				var same: bool = both and _road(ev, str(roads.qing.option)) == _road(ev, str(roads.mei.option))
				if both:
					counts["same" if same else "apart"] += 1
				var mem: Dictionary = gate_memory.get(id, {})
				stations.append({
					"turn": turn, "age": int(e.get("age", ev.get("age", 0))), "title": str(ev.get("title", "")),
					"both": both, "same": same, "roads": roads,
					"memory": str(mem.get("title", "")) if same else "", "vivid": int(mem.get("vivid", 1)) > 0,
				})
	# 服务器的 death 记录不带是谁：对不上文字的，按 persons 里的岁数补
	for r in ROLES:
		var p: Dictionary = _dict(_dict(life.get("persons")).get(r))
		if not deaths.has(r) and not bool(p.get("alive", true)) and p.get("diedAtAge") != null:
			deaths[r] = {"turn": _turn_of_age(int(p.diedAtAge), last), "age": int(p.diedAtAge)}
	var pair := {}
	var lives := {}
	var ending: Dictionary = life.get("ending", {}) if life.get("ending") is Dictionary else {}
	var table: Dictionary = content.get("endings", {}) if content.get("endings") is Dictionary else {}
	for it in table.get("pair", []):
		if str(it.id) == str(ending.get("pair", "")):
			pair = {"title": str(it.title), "text": str(it.text)}
	for r in ROLES:
		for it in table.get("lives", []):
			if ending.get("lives") is Dictionary and str(it.id) == str(ending.lives.get(r, "")):
				var nm := str(_dict(_dict(life.get("persons")).get(r)).get("name", P.ROLE_NAME[r]))
				lives[r] = {"title": str(it.title), "text": name_in(str(it.text), nm)}
	var close := float(life.get("bond", {}).get("close", 0.0)) if life.get("bond") is Dictionary else 0.0
	return {"last": last, "close": close, "stations": stations, "stitches": stitches, "memories": memories, "deaths": deaths, "pair": pair, "lives": lives, "counts": counts, "eras": eras, "homes": homes, "promises": promises, "knocks": knocks, "backs": backs, "nicks": nicks, "slips": slips, "born": _born(life, content), "life": {"life": int(life.get("life", 1))}}


## 内容里的 {name}（后头习惯空一格）换成名字：名字末尾是字母数字才留那一格（server/src/sim.ts 的 nameIn）
static func name_in(text: String, nm: String) -> String:
	var tail := nm.right(1)
	var gap := " " if tail != "" and tail.unicode_at(0) < 128 else ""
	return text.replace("{name} ", nm + gap).replace("{name}", nm)


## 两个人各生在几等人家（不住一处才写）：{ qing: {place, name}, mei: … }；真对门是 {}
static func _born(life: Dictionary, content: Dictionary) -> Dictionary:
	var abode := Near.born_in(life)
	if Near.next_door(abode):
		return {}
	var out := {}
	for r in ROLES:
		var id := Near.home_of(abode, r)
		var t: Dictionary = _dict(_dict(_dict(life.get("rolls")).get(r)).get("home"))  # 快照里写着的那份最准；老存档按住处那张图查
		if t.is_empty():
			t = Near.tier_of(content, id)
		out[r] = {"place": str(t.get("place", "")), "name": str(t.get("name", "")), "map": id}
	return out


static func _road(ev: Dictionary, option: String) -> String:
	for o in ev.get("options", []):
		if str(o.id) == option and str(o.get("joins", "")) != "":
			return str(o.joins)
	return option


static func _option_text(ev: Dictionary, option: String) -> String:
	for o in ev.get("options", []):
		if str(o.id) == option:
			return str(o.text)
	return ""


## 路的名字只留头一句（「当学习委员，收作业本」→「当学习委员」），站和站之间放得下
static func _short(text: String) -> String:
	for cut in ["，", "。", "："]:
		var i := text.find(cut)
		if i > 0:
			text = text.substr(0, i)
	return text if text.length() <= 10 else text.substr(0, 9) + "…"


## 这个岁数落在第几个日子（走的那一年多半在两个日子中间，取最后一个不超过它的）
static func _turn_of_age(age: int, last: int) -> int:
	var t := 0
	for i in last + 2:
		if int(LifeTime.at(i).age) <= age:
			t = i
	return t


func setup(life: Dictionary, content: Dictionary, p_names: Dictionary) -> void:
	model = build(life, content)
	names = p_names
	_trace = {}
	_hit = {}
	_anchors = [{"turn": 0.0, "x": LEFT}]
	var x := LEFT
	for st in model.stations:
		x += STEP
		_anchors.append({"turn": float(st.turn), "x": x})
	# 卷尾：最后一个人走的那一年，或者最后一个日子
	var end_turn := float(model.last) + 1.0
	_anchors.append({"turn": maxf(end_turn, float(_anchors[-1].turn) + 1.0), "x": x + STEP})
	custom_minimum_size = Vector2(x + STEP + TAIL + _art_width() + ceilf(model.slips.size() / 2.0) * TAIL_SLIP, HEIGHT)
	size = custom_minimum_size
	_lay_slips(true)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # 相片缩得小，不带 mipmap 就全是麻点
	_arrange(content)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


## 套一层横向滚动：手指拖着看；刚打开时自己慢慢展开一段，碰一下就停。
## unroll = false：不自己展开（上面正盖着回放，放完由回放说停在哪儿）
static func view(life: Dictionary, content: Dictionary, p_names: Dictionary, height := HEIGHT, unroll := true) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.custom_minimum_size = Vector2(0, height)
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll: Control = load("res://scripts/ui/life_scroll.gd").new()
	scroll.setup(life, content, p_names)
	sc.add_child(scroll)
	sc.set_meta("scroll", scroll)
	if not unroll:
		return sc
	sc.ready.connect(func():
		var far := maxf(0.0, scroll.custom_minimum_size.x - sc.size.x)
		var tw := sc.create_tween()
		tw.tween_interval(0.8)
		tw.tween_property(sc, "scroll_horizontal", int(far), maxf(6.0, far / 260.0)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		sc.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventScreenTouch or ev is InputEventMouseButton or ev is InputEventScreenDrag:
				tw.kill()))
	return sc


## 存图时一边最多这么多像素：手机上用兼容渲染器，不少机型的纹理上限就是 4096，超了拿不回图
const MAX_TEXTURE := 4096


## 把整张长卷存成一张图（不只是屏幕上露出来的那一段）。要在场景树里调用。
## 卷比 MAX_TEXTURE 宽就按比例缩着画；拿不回图、写不进去都老实返回错误
## with_words：封着的那几行字印不印上去。不印就画成折着的
func save_png(path: String) -> Error:
	var full := custom_minimum_size
	if full.x < 1.0 or full.y < 1.0 or not is_inside_tree():
		return ERR_UNCONFIGURED
	var k := minf(1.0, float(MAX_TEXTURE) / maxf(full.x, full.y))
	var vp := SubViewport.new()
	vp.size = Vector2i(maxi(1, int(floor(full.x * k))), maxi(1, int(floor(full.y * k))))
	vp.size_2d_override = Vector2i(full)
	vp.size_2d_override_stretch = true
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var copy: Control = load("res://scripts/ui/life_scroll.gd").new()
	copy.model = model
	copy.names = names
	copy._anchors = _anchors
	copy._memo = _memo
	copy._pics = _pics
	copy.custom_minimum_size = full
	copy.size = full
	copy._lay_slips(with_words)
	copy.nick_shown = with_words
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


# ----------------------------------------------------------------------
# 坐标
# ----------------------------------------------------------------------

func x_of(turn: float) -> float:
	if _anchors.is_empty():
		return LEFT
	for i in range(1, _anchors.size()):
		var a: Dictionary = _anchors[i - 1]
		var b: Dictionary = _anchors[i]
		if turn <= float(b.turn) or i == _anchors.size() - 1:
			return lerpf(float(a.x), float(b.x), clampf((turn - float(a.turn)) / maxf(0.001, float(b.turn) - float(a.turn)), 0.0, 1.0))
	return float(_anchors[-1].x)


## x_of 反过来：纸上 x 这个位置是第几个日子（带小数）
func turn_of(x: float) -> float:
	if _anchors.is_empty():
		return 0.0
	for i in range(1, _anchors.size()):
		var a: Dictionary = _anchors[i - 1]
		var b: Dictionary = _anchors[i]
		if x <= float(b.x) or i == _anchors.size() - 1:
			return lerpf(float(a.turn), float(b.turn), clampf((x - float(a.x)) / maxf(0.001, float(b.x) - float(a.x)), 0.0, 1.0))
	return float(_anchors[-1].turn)


## 卷首、每一站、线的尽头：[{ turn, x }]（回放的时间表照着它排）
func anchors() -> Array:
	return _anchors


## 这一站以后两条线隔多远
func _sep_after(i: int) -> float:
	if i < 0:
		return SEP_START
	var st: Dictionary = model.stations[i]
	if not bool(st.both):
		return maxf(_sep_after(i - 1), SEP_APART * 0.7)
	return SEP_SAME if bool(st.same) else SEP_APART


## 在 x 这个位置两条线隔多远：进站前的半段路上慢慢靠拢或分开，到站时已经是这一站的结果
func sep_at(x: float) -> float:
	var n: int = model.stations.size()
	for i in n:
		var sx: float = float(_anchors[i + 1].x)
		if x <= sx:
			var from := _sep_after(i - 1)
			var t := smoothstep(sx - STEP * 0.5, sx, x)
			return lerpf(from, _sep_after(i), t)
	return _sep_after(n - 1)


func _lane(role: String, x: float) -> float:
	var d := sep_at(x)
	# 对门走了以后，剩下的人慢慢回到纸的正中间
	var other := "mei" if role == "qing" else "qing"
	if model.deaths.has(other):
		var gone := x_of(float(model.deaths[other].turn) + 0.5)
		d *= 1.0 - smoothstep(gone, gone + STEP * 0.6, x)
	return MID + (-d if role == "qing" else d)


func _end_x(role: String) -> float:
	if model.deaths.has(role):
		return x_of(float(model.deaths[role].turn) + 0.5)
	return float(_anchors[-1].x)


# ----------------------------------------------------------------------
# 回放：笔尖走到哪儿，哪儿才印出来（时间表在 ui/life_replay_timeline.gd，放映在 ui/life_replay.gd）
# ----------------------------------------------------------------------

## x 这儿的东西印上去多久了（秒）。还没轮到是负数；不在回放是个很大的数（早就印好了）
func since(x: float) -> float:
	if pen < 0.0:
		return 1e6
	if x > pen:
		return -1.0
	if not _hit.has(x):
		_hit[x] = float(clock.call(x)) if clock.is_valid() else 0.0
	return maxf(0.0, now - float(_hit[x]))


## 卷尾的某一段（tail_at 的键）印上去多少了：0 还没印，1 印实了
func _tail_alpha(key: String) -> float:
	if pen < 0.0:
		return 1.0
	return fade(now - float(tail_at.get(key, 0.0)), 0.7)


## 回放时只画屏幕上露着的那一段；平时（window 没设）都画
func _seen(x: float, margin := 420.0) -> bool:
	return x >= window.x - margin and x <= window.y + margin


## 印上去的那一下：从无到有，冲过头一点再回到原大（0 → 1.1 → 1）
static func pop(age: float, dur := 0.34) -> float:
	var u := clampf(age / dur, 0.0, 1.0) - 1.0
	var k := 2.6
	return 1.0 + (k + 1.0) * u * u * u + k * u * u


## 字慢慢印实：age 过了 delay 以后 dur 秒里从 0 到 1
static func fade(age: float, dur := 0.3, delay := 0.0) -> float:
	return clampf((age - delay) / maxf(0.001, dur), 0.0, 1.0)


## 印上去时荡开的一圈。两个颜色就是青梅两个版各一圈，故意错开一点（套印没对齐的那种）
func _ripple(c: Vector2, age: float, r0: float, r1: float, colors: Array, dur := 0.9) -> void:
	if age < 0.0 or age >= dur:
		return
	var u := age / dur
	var r := lerpf(r0, r1, 1.0 - pow(1.0 - u, 3.0))
	for i in colors.size():
		var slip := Vector2((float(i) - (colors.size() - 1) * 0.5) * 5.0, 0.0)
		draw_arc(c + slip, r, 0, TAU, 40, Color(colors[i], (1.0 - u) * 0.7), 3.0, true)


## 两条线和中间叠印的那几段，取好的点（每 SAMPLE 像素一个）。回放时每帧只切一段出来画，不重算
func _traced() -> Dictionary:
	if not _trace.is_empty():
		return _trace
	var pts := {"qing": PackedVector2Array(), "mei": PackedVector2Array()}
	var overlap: Array = [PackedVector2Array()]
	var far := float(_anchors[-1].x)
	var x := LEFT
	while x <= far + 0.5:
		var both := true
		for r in ROLES:
			if x <= _end_x(r) + 0.5:
				pts[r].append(Vector2(x, _lane(r, x)))
			else:
				both = false
		# 两条线挨到一起的那几段，中间叠印一道深色
		if both and sep_at(x) <= SEP_SAME + 2.0:
			overlap[-1].append(Vector2(x, MID))
		elif overlap[-1].size() > 0:
			overlap.append(PackedVector2Array())
		x += SAMPLE
	_trace = {"qing": pts.qing, "mei": pts.mei, "overlap": overlap}
	return _trace


## 一串按 x 排好、间隔 SAMPLE 的点里，切出「露着的、笔尖已经走过的」那一段。
## 笔尖正走在这一串中间，就在末尾补上笔尖那个点（tip_y 是它的高度），线头才不会六个像素一跳
func _cut(pts: PackedVector2Array, tip_y: float) -> PackedVector2Array:
	if pts.is_empty():
		return pts
	var x0 := pts[0].x
	var to := pts.size()
	var tip := false
	if pen >= 0.0:
		var n := int(floor((pen - x0) / SAMPLE)) + 1
		if n < to:
			to = maxi(n, 0)
			tip = pen >= x0
	var from := 0
	var upto := to
	if window.x > -INF:
		from = clampi(int(floor((window.x - 200.0 - x0) / SAMPLE)), 0, to)
	if window.y < INF:
		upto = clampi(int(ceil((window.y + 200.0 - x0) / SAMPLE)) + 1, from, to)
	var out := pts.slice(from, upto)
	if tip and upto == to:
		out.append(Vector2(pen, tip_y))
	return out


## 笔尖：每条还在走的线头上一个点，外面一圈跟着拍子亮（pulse 由回放写）
func _draw_pen() -> void:
	if pen < 0.0 or pen > float(_anchors[-1].x) + 0.5:
		return
	var x := maxf(pen, LEFT)
	var alive := 0
	for r in ROLES:
		if x > _end_x(r) + 0.5:
			continue
		alive += 1
		var c := Vector2(x, _lane(r, x))
		draw_circle(c, 15.0 + 9.0 * pulse, Color(P.role_color(r), 0.16 + 0.12 * pulse), true, -1.0, true)
		draw_circle(c, 8.0, P.role_color(r), true, -1.0, true)
	if alive == 2 and sep_at(x) <= SEP_SAME + 2.0:
		draw_circle(Vector2(x, MID), 7.0, P.OVERLAP, true, -1.0, true)


# ----------------------------------------------------------------------
# 画
# ----------------------------------------------------------------------

func _draw() -> void:
	if model.is_empty():
		return
	var f := P.font()
	var w := size.x
	draw_rect(Rect2(0, 0, w, HEIGHT), P.PAPER)
	_draw_stages()
	# 纸的上下两道边：手画的墨线
	var from := clampf(window.x - 100.0, 0.0, w)
	var to := clampf(window.y + 100.0, 0.0, w)
	PageBack.grid(self, Rect2(floorf(from / PageBack.GRID) * PageBack.GRID, 14.0, to - from, HEIGHT - 28.0))
	for y in [14.0, HEIGHT - 14.0]:
		Paper.stroke(get_canvas_item(), PackedVector2Array([Vector2(0, y), Vector2(w, y)]), P.INK, 4.0, false, y)
	_draw_head(f)
	_draw_photos()
	_draw_stitches()
	_draw_lines()
	_draw_memories(f)
	_draw_eras(f)
	_draw_homes()
	_draw_promises(f)
	_draw_knocks(f)
	_draw_backs()
	for i in model.stations.size():
		_draw_station(f, i)
	_draw_ends(f)
	_draw_pen()
	_draw_tail(f)


func _text(f: Font, pos: Vector2, text: String, font_size: int, color: Color, align := 0) -> float:
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var x := pos.x - (tw * 0.5 if align == 0 else (tw if align > 0 else 0.0))
	draw_string(f, Vector2(x, pos.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
	return tw


## 居中写一行，宽过 max_w 就把字缩小（最小 16），不让它压到隔壁那一站
func _fit(f: Font, pos: Vector2, text: String, font_size: int, color: Color, max_w: float) -> void:
	var fs := font_size
	while fs > 16 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > max_w:
		fs -= 1
	_text(f, pos, text, fs, color)


## 色条里一行白字（同路是叠印色，各走各的是各人的颜色）：路名都这么写，隔着一站也认得出是谁的
func _chip(mid: Vector2, text: String, fs: int, color: Color, max_w := STEP - 20.0) -> void:
	if color.a <= 0.0:
		return
	var f := P.display()
	while fs > 18 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 24.0 > max_w:
		fs -= 1
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	Paper.slab(get_canvas_item(), Rect2(mid.x - tw * 0.5 - 12.0, mid.y - fs * 0.72, tw + 24.0, fs * 1.44), color)
	draw_string(f, Vector2(mid.x - tw * 0.5, mid.y + (f.get_ascent(fs) - f.get_descent(fs)) * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(P.PAPER_HI, color.a))


## 岁数：一张小纸签，数字粗、「岁」小
func _age_tag(x: float, age: int, alpha := 1.0) -> void:
	if alpha <= 0.0:
		return
	var n := P.num()
	var s := P.serif()
	var nw := n.get_string_size(str(age), HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	var w := nw + 62.0
	Paper.sheet(get_canvas_item(), Rect2(x - w * 0.5, 56, w, 52), Color(P.PAPER_HI, alpha), Color(P.INK, alpha), Color(P.INK, 0.16 * alpha), Vector2(4, 5), 2.6, 4.0)
	draw_string(n, Vector2(x - w * 0.5 + 15.0, 97), str(age), HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(P.INK, alpha))
	draw_string(s, Vector2(x - w * 0.5 + 21.0 + nw, 96), "岁", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(P.INK, alpha))


## 从第 turn 个日子起的那一段，纸接在哪儿：前一站和这一站的正中间
func _seam(turn: int) -> float:
	var x := x_of(float(turn))
	return x if turn == 0 else x - STEP * 0.5


## 每一段是另接上去的一张纸：接口是撕出来的毛边，隔一张深一点，左下角写着这是哪一段
func _draw_stages() -> void:
	var ci := get_canvas_item()
	var start := 0
	for i in LifeTime.STAGES.size():
		var st: Dictionary = LifeTime.STAGES[i]
		var turns := int(round(float(st.years) * float(st.tpy)))
		# 接口落在两站正中间，不从站名和路名上撕过去
		var x0 := _seam(start)
		var x1 := _seam(start + turns) if i < LifeTime.STAGES.size() - 1 else size.x
		if start > int(model.last) + 1:
			break
		start += turns
		if i > 0 and x1 > window.x - 60.0 and x0 < window.y + 60.0:
			var edge := PackedVector2Array()
			var y := 14.0
			var k := 0
			while y < HEIGHT - 14.0:
				edge.append(Vector2(x0 + Paper._rnd(i * 3.1, k) * 4.0, y))
				y += 15.0 + absf(Paper._rnd(i * 7.7, k)) * 16.0
				k += 1
			edge.append(Vector2(x0, HEIGHT - 14.0))
			var face := edge.duplicate()
			var under := PackedVector2Array()
			for pt in edge:
				under.append(pt - Vector2(9, 0))
			for poly in [under, face]:
				poly.append(Vector2(x1, HEIGHT - 14.0))
				poly.append(Vector2(x1, 14.0))
			Paper.fill(ci, under, Color(P.INK, 0.16))
			Paper.fill(ci, face, P.PAPER.lerp(P.PAPER_DARK, 0.45) if i % 2 == 1 else P.PAPER)
			draw_polyline(edge, Color(P.INK, 0.75), 2.0, true)
		var a := fade(since(x0), 0.5)
		if a > 0.0 and _seen(x0):
			draw_string(P.serif(), Vector2(x0 + 24, HEIGHT - 40), str(STAGE_NAME.get(str(st.stage), "")), HORIZONTAL_ALIGNMENT_LEFT, -1, STAGE_FS, Color(P.INK, 0.9 * a))


## 相片：这一世收工时留下的（day_album.gd），一章几张；一张也没留下的那一章贴它的画。挑下半截没写字的地方贴，挤不下就不贴。回放时笔尖走到那儿才贴上去
func _draw_photos() -> void:
	for it in _pics:
		var r: Rect2 = it.r
		var age := since(r.position.x + r.size.x * 0.5)
		if age < 0.0 or not _seen(r.get_center().x):
			continue
		_photo(it.get("tex", _art(int(it.ch))), r, str(it.title), fade(age, 0.3), (-0.022 if int(r.position.x) % 2 == 0 else 0.018), lerpf(1.12, 1.0, pop(age)))


## 一张相片：白边、墨线、底下错开一点影子、上沿一截胶带，白边上写一句。r 是连白边的大小
func _photo(tex: Texture2D, r: Rect2, caption: String, alpha := 1.0, tilt := 0.0, k := 1.0) -> void:
	if tex == null or alpha <= 0.0:
		return
	var m := r.get_center()
	draw_set_transform(m, tilt, Vector2(k, k))
	var o := Rect2(-r.size * 0.5, r.size)
	var foot := 44.0 if caption != "" else 10.0
	Paper.sheet(get_canvas_item(), o, Color(P.PAPER_HI, alpha), Color(P.INK, alpha), Color(P.INK, 0.2 * alpha), Vector2(6, 7), 2.6, 3.0)
	var pic := Rect2(o.position + Vector2(10, 10), o.size - Vector2(20, 10 + foot))
	var ts := Vector2(tex.get_size())
	var sw := minf(ts.x, ts.y * pic.size.x / pic.size.y)
	var sh := sw * pic.size.y / pic.size.x
	draw_texture_rect_region(tex, pic, Rect2((ts.x - sw) * 0.5, (ts.y - sh) * 0.5, sw, sh), Color(1, 1, 1, alpha))
	draw_rect(pic, Color(P.INK, 0.8 * alpha), false, 1.6)
	if caption != "":
		_text(P.serif(), Vector2(0, o.end.y - 14.0), caption, 24, Color(P.INK, alpha))
	draw_set_transform(Vector2.ZERO)
	if alpha > 0.6:
		Paper.tape(self, Vector2(m.x, r.position.y + 2.0), 84.0)


## 共同回忆的名字排在哪一行、相片贴在哪儿：照整卷排一遍，和笔尖走到哪儿无关
func _arrange(content: Dictionary) -> void:
	_memo = []
	_pics = []
	var f := P.font()
	var rows := [-1e9, -1e9, -1e9]
	var taken: Array = []  # 下半截横向占掉的段
	for m in model.memories:
		var x := x_of(float(m.turn) + 0.5)
		var tw := f.get_string_size(str(m.title), HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var y := -1.0
		for row in rows.size():
			if x - tw * 0.5 > float(rows[row]) + 18.0:
				y = 706.0 + row * 40.0
				rows[row] = x + tw * 0.5
				taken.append(Vector2(x - tw * 0.5 - 14.0, x + tw * 0.5 + 14.0))
				break
		_memo.append({"x": x, "w": tw, "y": y})
	var start := 0
	for st in LifeTime.STAGES:
		var x0 := _seam(start)
		taken.append(Vector2(x0 - 16.0, x0 + 40.0 + STAGE_FS * 2.0))
		start += int(round(float(st.years) * float(st.tpy)))
		if start > int(model.last):
			break
	var story := _dict(content.get("story"))
	var chapters := _list(story.get("chapters"))
	var shots := DayAlbum.list(model.life)
	# 自己按快门拍的先贴，一章最多两张（近的那两张），剩下的地方才轮到收工那几张
	var left := {}
	var own := SnapAlbum.of_life(DayAlbum.line, int(model.life.get("life", 1)))
	for i in range(own.size() - 1, -1, -1):
		var ch := int(own[i].get("ch", 0))
		if int(left.get(ch, 2)) > 0:
			left[ch] = int(left.get(ch, 2)) - 1
			shots.append({"ch": ch, "turn": int(own[i].get("turn", 0)), "worth": 100, "label": own[i].get("label", ""), "snap": own[i]})
	# 自己留下的那天（duet/keep_ui.gd）最先贴
	var worth := func(p: Dictionary) -> int: return int(p.worth) + (1000 if not p.has("snap") and DayAlbum.held.get(int(p.turn), false) else 0)
	shots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return worth.call(a) > worth.call(b))
	for i in chapters.size():
		var from := x_of(float(_turn_of_age(int(_list(chapters[i].get("ages"))[0]), int(model.last))))
		var to := x_of(float(_turn_of_age(int(_list(chapters[i + 1].get("ages"))[0]), int(model.last)))) if i < chapters.size() - 1 else x_of(float(model.last) + 1.0)
		# 这一章自己留下的相片：贴在那一天底下，挤着了就往两边让，让不开就不贴
		var stuck := 0
		for p in shots.filter(func(q: Dictionary) -> bool: return int(q.ch) == i + 1):
			var x := _slot(taken, x_of(float(p.turn) + 0.5) - PIC.x * 0.5, from + 20.0, to)
			if x < 0.0:
				continue
			_pics.append({"ch": i + 1, "title": str(p.get("label", "")), "r": Rect2(Vector2(x, PIC_Y), PIC), "tex": SnapAlbum.texture(p.snap) if p.has("snap") else DayAlbum.texture(model.life, p)})
			taken.append(Vector2(x - 14.0, x + PIC.x + 14.0))
			stuck += 1
		# 一张也没有：贴这一章的画。第一章的贴在卷首，最后一章的贴在卷尾
		if stuck == 0 and i > 0 and i < chapters.size() - 1:
			var x := _slot(taken, from + 20.0, from + 20.0, to)
			if x >= 0.0:
				_pics.append({"ch": i + 1, "title": str(chapters[i].get("title", "")), "r": Rect2(Vector2(x, PIC_Y), PIC)})
				taken.append(Vector2(x - 14.0, x + PIC.x + 14.0))


## 下半截哪儿还贴得下一张相片：离 want 最近的空当（from 到 to 之间），没有就是 -1
static func _slot(taken: Array, want: float, from: float, to: float) -> float:
	var best := -1.0
	var tries: Array = [clampf(want, from, maxf(from, to - PIC.x))]
	for t in taken:
		tries.append_array([t.y, t.x - PIC.x])
	for x: float in tries:
		if x < from or x + PIC.x > to or best >= 0.0 and absf(x - want) >= absf(best - want):
			continue
		if not taken.any(func(t: Vector2) -> bool: return x < t.y and x + PIC.x > t.x):
			best = x
	return best


## 卷首：两个圆、两个人的名字、从哪开始
func _draw_head(f: Font) -> void:
	Kit.draw_pair(self, Vector2(150, 250), 62.0, 46.0, 1.0, 3.0)
	var serif := P.serif()
	var tw := serif.get_string_size("人生长卷", HORIZONTAL_ALIGNMENT_LEFT, -1, 66).x
	Paper.marker(get_canvas_item(), Rect2(70, 406, tw * 0.5, 15), P.QING, 1.0)
	Paper.marker(get_canvas_item(), Rect2(70 + tw * 0.5, 406, tw * 0.5, 15), P.MEI, 4.0)
	draw_string(serif, Vector2(70, 416), "人生长卷", HORIZONTAL_ALIGNMENT_LEFT, -1, 66, P.INK)
	var x := 72.0
	var d := P.display()
	x += _text(d, Vector2(x, 480), str(names.get("qing", "青")), 36, P.QING, -1)
	x += _text(f, Vector2(x + 14, 480), "和", 28, P.INK_SOFT, -1) + 28
	_text(d, Vector2(x, 480), str(names.get("mei", "梅")), 36, P.MEI, -1)
	var born: Dictionary = model.get("born", {})
	draw_string(f, Vector2(72, 528), "河畔里 · 住对门" if born.is_empty() else "同一座城，各生一处", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, P.INK_MID)
	# 卷首贴一张：三四岁，楼道里两扇对着的门。不住一处的没有那两扇门：两张纸条，写着各生在什么人家
	if born.is_empty():
		_photo(_art(1), Rect2(70, 584, 300, 232), "三岁那年", 1.0, -0.02)
	else:
		_draw_born(born)
	# 起点：三岁
	_age_tag(LEFT, 3)
	_text(d, Vector2(LEFT, 138), "搬进对门" if born.is_empty() else "头一回碰上", 26, P.INK)


## 卷首的两张相片：各自生在的那间屋（投胎那屏上停下来的那张）。没拍过相片的写一张户口条：住处大字，家境小字
static var _rooms: Dictionary = {}  # 画完之前相片得有人拿着，不然画出来是空的


func _draw_born(born: Dictionary) -> void:
	var y := 550.0
	for r in ROLES:
		var b: Dictionary = born[r]
		var box := Rect2(52 if r == "qing" else 150, y, 226, 138)
		var pic := "res://art/keyart/home_%s.jpg" % str(b.get("map", ""))
		if ResourceLoader.exists(pic):
			if not _rooms.has(pic):
				_rooms[pic] = load(pic)
			_photo(_rooms[pic], box, "%s · %s" % [b.place, b.name], 1.0, -0.02 if r == "qing" else 0.02)
			Paper.slab(get_canvas_item(), Rect2(box.position + Vector2(-6, -8), Vector2(26, 26)), P.role_color(r))
			y += 153.0
			continue
		box.size.y = 98.0
		box.size.x = 262.0
		Paper.sheet(get_canvas_item(), box, P.PAPER_HI, P.INK, Color(P.INK, 0.2), Vector2(5, 6), 3.0, 4.0)
		Paper.slab(get_canvas_item(), Rect2(box.position + Vector2(8, 8), Vector2(12, 82)), P.role_color(r))
		draw_string(P.serif(), box.position + Vector2(36, 50), str(b.place), HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 46.0, 36, P.INK)
		draw_string(P.font(), box.position + Vector2(36, 82), str(b.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, P.INK_MID)
		y += 118.0


func _draw_lines() -> void:
	var tr := _traced()
	var tip := maxf(pen, LEFT)
	# 底下先走一道墨，上面才是各人的颜色：线就有了墨边
	for r in ["mei", "qing"]:
		var pts := _cut(tr[r], _lane(r, tip))
		if pts.size() > 1:
			draw_polyline(pts, P.INK, LINE + 5.0, true)
	for r in ["mei", "qing"]:
		var pts := _cut(tr[r], _lane(r, tip))
		if pts.size() > 1:
			draw_polyline(pts, P.role_color(r), LINE, true)
	for seg in tr.overlap:
		var pts := _cut(seg, MID)
		if pts.size() > 1:
			draw_polyline(pts, P.OVERLAP, LINE - 1.0, true)
	for r in ROLES:
		draw_circle(Vector2(LEFT, _lane(r, LEFT)), 15.0, P.INK, true, -1.0, true)
		draw_circle(Vector2(LEFT, _lane(r, LEFT)), 12.0, P.role_color(r), true, -1.0, true)


## 搭伴的日子：把两条线缝在一起的针脚
func _draw_stitches() -> void:
	var stop := minf(_end_x("qing"), _end_x("mei"))
	for t in model.stitches:
		var x := x_of(float(t))
		if x > stop or not _seen(x, 40.0):
			continue
		var age := since(x)
		if age < 0.0:
			continue
		var a := _lane("qing", x) + LINE * 0.5
		var b := _lane("mei", x) - LINE * 0.5
		if b - a < 4.0:
			continue
		draw_line(Vector2(x, a), Vector2(x, b), Color(P.INK, 0.5 * fade(age, 0.25)), 2.4, true)


## 共同回忆：线中间一个点，名字写在下面。回放时笔尖走到，点弹出来、荡开一圈，名字跟着印上
func _draw_memories(f: Font) -> void:
	for i in model.memories.size():
		var m: Dictionary = model.memories[i]
		var x := float(_memo[i].x)
		var title := str(m.title)
		var y := float(_memo[i].y)
		var age := since(x)
		if age < 0.0 or not _seen(x):
			continue
		var c := Vector2(x, MID)
		var vivid := bool(m.vivid)
		var s := pop(age)
		_ripple(c, age, 9.0, 46.0 if vivid else 26.0, [P.QING, P.MEI] if vivid else [P.INK_SOFT])
		draw_circle(c, 9.0 * s, P.PAPER, true, -1.0, true)
		if vivid:
			draw_circle(c, 7.0 * s, P.OVERLAP, true, -1.0, true)
		else:
			draw_arc(c, 6.0 * s, 0, TAU, 20, P.INK_SOFT, 2.0, true)
		if y < 0.0:
			continue
		var top := MID + SEP_APART + 96.0
		draw_line(Vector2(x, top), Vector2(x, lerpf(top, y - 26.0, fade(age, 0.3, 0.1))), Color(P.INK_SOFT, 0.45), 1.5, true)
		var a := fade(age, 0.35, 0.3)
		_text(f, Vector2(x, y + (1.0 - a) * 8.0), title, 24, Color(P.OVERLAP if vivid else P.INK_SOFT, a))


## 年代大事：纸的上沿掐一道，旁边一行小字。挤到前一条上的就往后让，让不开（同一天连着几件）就并成一行
func _draw_eras(f: Font) -> void:
	var right := -1e9
	var y := 46.0
	var merged: Array = []
	for it in model.get("eras", []):
		var x := x_of(float(it.turn) + 0.5)
		if not merged.is_empty() and absf(x - float(merged[-1].x)) < 1.0:
			merged[-1].line = str(merged[-1].line) + "、" + str(it.line).trim_prefix("年代 · ")
		else:
			merged.append({"x": x, "line": str(it.line)})
	for it in merged:
		var x := float(it.x)
		var tw := f.get_string_size(str(it.line), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var at := maxf(x + 6.0, right + 16.0)
		right = at + tw
		var a := fade(since(x), 0.4)
		if a <= 0.0 or not _seen(x, 700.0):
			continue
		draw_line(Vector2(x, 14.0), Vector2(x, 28.0), Color(P.INK, 0.55 * a), 2.0, true)
		draw_string(f, Vector2(at, y), str(it.line), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(P.INK_MID, a))


## 家里添的东西：纸的下沿各家颜色掐一道短线（青在左半格、梅在右半格），不写字，看得出哪家早、哪家晚
func _draw_homes() -> void:
	for it in model.get("homes", []):
		var x := x_of(float(it.turn) + 0.5) + (-4.0 if str(it.role) == "qing" else 4.0)
		var a := fade(since(x), 0.3)
		if a <= 0.0 or not _seen(x, 40.0):
			continue
		draw_line(Vector2(x, HEIGHT - 30.0), Vector2(x, HEIGHT - 16.0), Color(P.role_color(str(it.role)), 0.8 * a), 3.0, true)


## 拉过的钩排在哪几行（照整卷排，和笔尖走到哪儿无关）：[{ x0, x1, y, title_w }]，和 model.promises 一一对上。
## 站名（130）和路名上头的分数（250 起）之间那一条空着，够摆三行
const PROMISE_TOP := 164.0
const PROMISE_ROW := 30.0
const PROMISE_SEAL := 28.0
const PROMISE_FS := 20


func promise_rows(f: Font) -> Array:
	var ends := [-1e9, -1e9, -1e9]
	var out: Array = []
	for it in model.get("promises", []):
		var x0 := x_of(float(it.made) + 0.5)
		var title_w := f.get_string_size(str(it.title), HORIZONTAL_ALIGNMENT_LEFT, -1, PROMISE_FS).x
		# 线再短也得放得下钩的名字和一小截线
		var x1 := maxf(x_of(float(it.turn) + 0.5) if int(it.turn) >= 0 else float(_anchors[-1].x), x0 + title_w + 70.0)
		var note_w := f.get_string_size(str(it.note), HORIZONTAL_ALIGNMENT_LEFT, -1, PROMISE_FS).x if str(it.note) != "" else 0.0
		var row := ends.size() - 1
		for r in ends.size():
			if x0 > float(ends[r]) + 30.0:
				row = r
				break
		ends[row] = x1 + PROMISE_SEAL + note_w + 12.0
		out.append({"x0": x0, "x1": x1, "y": PROMISE_TOP + row * PROMISE_ROW, "title_w": title_w})
	return out


## 拉过的钩：从拉钩那天到了结那天，一根细线横在两条线上头。线头一个结、写着钩的名字；
## 线尾兑上了盖一枚两色叠印的「钩」，没兑上是一个灰的虚线空框，后面跟着那天长卷上的那一句。都写在同一行上，行和行不打架
func _draw_promises(f: Font) -> void:
	var list: Array = model.get("promises", [])
	if list.is_empty():
		return
	var rows := promise_rows(f)
	for i in list.size():
		var it: Dictionary = list[i]
		var x0 := float(rows[i].x0)
		var x1 := float(rows[i].x1)
		var y := float(rows[i].y)
		var age0 := since(x0)
		if age0 < 0.0 or x1 + 700.0 < window.x or x0 - 40.0 > window.y:
			continue
		var tip := x1 if pen < 0.0 else minf(x1, pen)
		var st := str(it.state)
		var from := x0 + 14.0 + float(rows[i].title_w) + 10.0
		var to := tip - PROMISE_SEAL * 0.5 - 6.0
		if to > from:
			draw_dashed_line(Vector2(from, y), Vector2(to, y), Color(P.OVERLAP if st != "missed" else P.INK_SOFT, 0.6), 2.0, 7.0)
		draw_circle(Vector2(x0, y), 5.0 * pop(age0), P.OVERLAP, true, -1.0, true)
		draw_string(f, Vector2(x0 + 14.0, y + 7.0), str(it.title), HORIZONTAL_ALIGNMENT_LEFT, -1, PROMISE_FS, Color(P.OVERLAP, fade(age0, 0.35, 0.1)))
		var age1 := since(x1)
		if age1 < 0.0 or st == "open":
			continue
		var c := Vector2(x1, y)
		if st == "kept":
			_ripple(c, age1, 12.0, 44.0, [P.QING, P.MEI])
		PromiseCard.draw_seal(self, c, PROMISE_SEAL * pop(age1), st)
		if str(it.note) != "":
			var a := fade(age1, 0.4, 0.25)
			draw_string(f, Vector2(x1 + PROMISE_SEAL * 0.5 + 10.0, y + 7.0), str(it.note), HORIZONTAL_ALIGNMENT_LEFT, -1, PROMISE_FS, Color(P.OVERLAP if st == "kept" else P.INK_SOFT, a * (0.85 if st == "kept" else 1.0)))


## 贴过的纸：一小张，斜着粘在背着它的那个人的线上。挨着站的往旁边让一让
const SCRAP := Vector2(60, 38)


func _draw_backs() -> void:
	var right := {"qing": -1e9, "mei": -1e9}
	for it in model.get("backs", []):
		var x := maxf(x_of(float(it.turn) + 0.5), float(right[it.who]) + SCRAP.x * 0.62)
		for st in model.stations:
			var sx := x_of(float(st.turn))
			if absf(x - sx) < 52.0:
				x = sx + 52.0
		right[it.who] = x
		var age := since(x)
		if age < 0.0 or not _seen(x, 60.0):
			continue
		var s := pop(age)
		var up := -1.0 if str(it.who) == "qing" else 1.0
		draw_set_transform(Vector2(x, _lane(str(it.who), x) + up * 26.0), 0.12 * (1.0 if int(it.turn) % 2 == 0 else -1.0), Vector2(s, s))
		var r := Rect2(-SCRAP / 2.0, SCRAP)
		draw_rect(r.grow(2.0), P.INK)
		draw_rect(r, P.PAPER_HI)
		InkLine.draw_ink(self, it.ink, r, 30.0)
	draw_set_transform(Vector2.ZERO)


## 两个人的三下暗号：定下来那天印在两条线上头；走了的人敲最后一回的那天，同样三个点再印一次，外头荡着一圈
func _draw_knocks(f: Font) -> void:
	for it in model.get("knocks", []):
		var x := x_of(float(it.turn) + 0.5)
		var age := since(x)
		if age < 0.0 or not _seen(x, 90.0):
			continue
		var a := fade(age, 0.3)
		var at := Vector2(x, minf(_lane("qing", x), _lane("mei", x)) - 38.0)
		if it.last:
			draw_arc(at, 40.0, 0, TAU, 48, Color(P.OVERLAP, 0.35 * a), 2.0, true)
		KnockMark.draw(self, at, 46.0 * pop(age), 6.5, it.gaps, KnockMark.colors(str(it.by)), a)
		_text(f, at + Vector2(0, -18), "响了三下" if it.last else "三下暗号", 20, Color(P.OVERLAP, a))


func _score_text(road: Dictionary) -> String:
	var parts: Array = []
	if road.get("score") != null:
		parts.append(Money.amount(int(road.score), str(road.unit), true))  # 论钱的关口都在成年以后：按年写
	if road.get("grade") != null:
		parts.append(str(road.grade))
	if bool(road.get("shadow", false)):
		parts.append("影子替选的")
	return " · ".join(parts)


## 一站。回放时笔尖到站：岁数落下来，圆盖上去、荡开一圈，路名和这一关留下的回忆跟着印上
func _draw_station(f: Font, i: int) -> void:
	var st: Dictionary = model.stations[i]
	var x := float(_anchors[i + 1].x)
	var age := since(x)
	if age < 0.0 or not _seen(x):
		return
	var a := fade(age, 0.3)
	var s := pop(age)
	var rise := (1.0 - a) * 12.0
	var stem := MID - 172.0 if bool(st.same) else MID - SEP_APART - 112.0
	draw_dashed_line(Vector2(x, 152), Vector2(x, lerpf(152.0, stem, fade(age, 0.45))), Color(P.INK, 0.3), 2.0, 8.0)
	_age_tag(x, int(st.age), a)
	_text(P.display(), Vector2(x, 138 - rise), str(st.title), 26, Color(P.INK, a))
	var yq := _lane("qing", x)
	var ym := _lane("mei", x)
	var roads: Dictionary = st.roads
	var b := fade(age, 0.3, 0.12)  # 路名比圆晚一点
	if bool(st.same):
		# 同路：两个圆叠在一起（回放时是从挨着到叠上），路名只写一遍，下面是这一关留下的回忆
		_ripple(Vector2(x, MID), age, 20.0, 66.0, [P.QING, P.MEI])
		Kit.draw_pair(self, Vector2(x, MID), 20.0 * s, lerpf(34.0, 12.0, fade(age, 0.45)), 1.0, 2.0)
		_chip(Vector2(x, MID - 72), str(roads.qing.text), 28, Color(P.OVERLAP, b))
		# 两个人的分数各占一行：并排写的话，带着成绩档或「影子替选的」时会压到隔壁那一站
		var sq := _score_text(roads.qing)
		var sm := _score_text(roads.mei)
		var row := MID - 108.0
		if sm != "":
			_fit(f, Vector2(x, row), sm, 22, Color(P.MEI, b), STEP - 36.0)
			row -= 30.0
		if sq != "":
			_fit(f, Vector2(x, row), sq, 22, Color(P.QING, b), STEP - 36.0)
		if str(st.memory) != "":
			var m := fade(age, 0.4, 0.45)
			_text(f, Vector2(x, MID + 114 + (1.0 - m) * 8.0), "「%s」" % str(st.memory), 26, Color(P.OVERLAP if bool(st.vivid) else P.INK_SOFT, m))
		return
	for r in ROLES:
		if not roads.has(r):
			continue
		var road: Dictionary = roads[r]
		var y := yq if r == "qing" else ym
		var up: bool = r == "qing"
		var c := Vector2(x, y)
		_ripple(c, age, 14.0, 44.0, [P.role_color(r)])
		draw_circle(c, 19.0 * s, P.INK, true, -1.0, true)
		draw_circle(c, 16.0 * s, P.PAPER_HI, true, -1.0, true)
		if bool(road.shadow):
			draw_arc(c, 13.0 * s, 0, TAU, 32, P.role_color(r), 4.0, true)
		else:
			draw_circle(c, 14.0 * s, P.role_color(r), true, -1.0, true)
		_chip(Vector2(x, y - 50 if up else y + 50), str(road.text), 26, Color(P.role_color(r), b))
		var score := _score_text(road)
		if score != "":
			_fit(f, Vector2(x, y - 82 if up else y + 98), score, 22, Color(P.INK_MID, b), STEP - 36.0)


## 线的尽头：一个空圈，写着走的那一年
func _draw_ends(f: Font) -> void:
	# 两个人前后脚走的、线又并着：两个岁数会叠在一起，一个往上一个往下让开
	var tight: bool = model.deaths.size() == 2 and absf(_end_x("qing") - _end_x("mei")) < 90.0 \
		and absf(_lane("qing", _end_x("qing")) - _lane("mei", _end_x("mei"))) < 28.0
	for r in ROLES:
		if not model.deaths.has(r):
			continue
		var x := _end_x(r)
		var age := since(x)
		if age < 0.0 or not _seen(x):
			continue
		var s := pop(age)
		var c := Vector2(x, _lane(r, x))
		_ripple(c, age, 10.0, 40.0, [P.role_color(r)], 1.4)
		draw_circle(c, 16.0 * s, P.INK, true, -1.0, true)
		draw_circle(c, 13.0 * s, P.PAPER_HI, true, -1.0, true)
		draw_arc(c, 10.0 * s, 0, TAU, 32, P.role_color(r), 3.5, true)
		# 岁数写在圈的右边：上下是这一站的路名
		var nudge := (-10.0 if r == "qing" else 10.0) if tight else 0.0
		_text(P.display(), Vector2(x + 24, c.y + 9 + nudge), "%d 岁" % int(model.deaths[r].age), 24, Color(P.role_color(r), fade(age, 0.4, 0.2)), -1)


## 卷尾：两个人的结局、各自的一生、题词。回放时一段一段印（tail_at）
func _draw_tail(f: Font) -> void:
	var x := float(_anchors[-1].x) + 110.0
	if not _seen(x, TAIL + TAIL_ART + ceilf(model.slips.size() / 2.0) * TAIL_SLIP + 420.0):
		return
	var width := TAIL - 190.0
	var y := 150.0
	if not model.pair.is_empty():
		var pa := _tail_alpha("pair")
		var tw := P.serif().get_string_size(str(model.pair.title), HORIZONTAL_ALIGNMENT_LEFT, -1, 84).x
		if pa > 0.0:
			Paper.marker(get_canvas_item(), Rect2(x, y - 10, tw * 0.5 * pa, 18), Color(P.QING, pa), 1.0)
			Paper.marker(get_canvas_item(), Rect2(x + tw * 0.5, y - 10, tw * 0.5 * pa, 18), Color(P.MEI, pa), 4.0)
		draw_string(P.serif(), Vector2(x, y), str(model.pair.title), HORIZONTAL_ALIGNMENT_LEFT, -1, 84, Color(P.INK, pa))
		y += 58.0
		y = _para(f, Vector2(x, y), str(model.pair.text), width, 30, Color(P.INK, _tail_alpha("text"))) + 26.0
	for r in ROLES:
		if not model.lives.has(r):
			continue
		var life_end: Dictionary = model.lives[r]
		var a := _tail_alpha(r)
		var who := str(names.get(r, P.ROLE_NAME[r]))
		var ww := P.display().get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 24.0
		_chip(Vector2(x + ww * 0.5, y + 20), who, 28, Color(P.role_color(r), a))
		draw_string(P.serif(), Vector2(x + ww + 16, y + 32), str(life_end.title), HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(P.INK, a))
		var nick := str(_dict(model.get("nicks")).get(r, ""))
		if nick != "" and nick_shown:
			var by := "mei" if r == "qing" else "qing"
			_text(P.hand(), Vector2(x + width - 8.0, y + 30), "%s叫了一辈子「%s」" % [str(names.get(by, "")), nick], 26, Color(P.role_color(by), a), 1)
		y = _para(f, Vector2(x, y + 50), str(life_end.text), width, 24, Color(P.INK_MID, a)) + 24.0
	var c: Dictionary = model.counts
	var ca := _tail_alpha("counts")
	var line := "一起过了 %d 个被记住的日子，搭伴 %d 回，同路 %d 关，各走各的 %d 关，留下 %d 段共同回忆。" % [int(c.days), int(c.together), int(c.same), int(c.apart), int(c.memories)]
	draw_line(Vector2(x, HEIGHT - 170), Vector2(x + width, HEIGHT - 170), Color(P.INK, 0.3 * ca), 2.0)
	_para(f, Vector2(x, HEIGHT - 150), line, width, 24, Color(P.INK_MID, ca))
	# 右上角的两个圆：最后有多亲近，就叠多少
	Kit.draw_pair(self, Vector2(x + width - 44, 100), 30.0, lerpf(56.0, 0.0, clampf(float(model.close) / 100.0, 0.0, 1.0)), _tail_alpha("pair"), 2.0)
	# 卷尾最右边一张竖的：老了，还在河边（第七章的画裁中间一竖条）
	var art := _art(7)
	if art != null:
		var aa := _tail_alpha("art")
		_photo(art, Rect2(x + width + 60.0, 110.0, 290.0, 400.0), "河边", aa, 0.02, lerpf(1.1, 1.0, aa))
	for i in _slips.size():
		var sa := _tail_alpha("art")
		var it: Dictionary = model.slips[i]
		_slips[i].modulate.a = sa
		var mid := _slips[i].position + _slips[i].size / 2.0
		var said := "%s%s，%s岁写，%s岁拆" % ["上一世的" if bool(it.past) else "", str(names.get(str(it.from), "")), SealedPaper.years(int(it.wrote)), SealedPaper.years(int(it.opened))]
		_text(f, mid + Vector2(0, SealedPaper.H * SLIP_K / 2.0 + 32.0), said, 24, Color(P.INK_MID, sa))


const SLIP_K := 0.55
var nick_shown := true     ## 外号写不写在卷尾：屏上写，存成图跟着 with_words 走
var with_words := false    ## 存图的时候把那几行字也印上（ending_pages.gd 那颗钮说了算）
var _slips: Array[Control] = []


func _art_width() -> float:
	return TAIL_ART if _art(7) != null else 0.0


## 卷尾最右边：两个人小时候写的那几行，一栏两张
func _lay_slips(words: bool) -> void:
	for c in _slips:
		c.queue_free()
	_slips.clear()
	var left := float(_anchors[-1].x) + 110.0 + TAIL - 190.0 + _art_width() + 40.0
	for i in model.slips.size():
		var it: Dictionary = model.slips[i]
		var s := SealedPaper.new(str(it.k), str(it.from), str(names.get("mei" if str(it.from) == "qing" else "qing", "")))
		s.old = 1.0
		s.text = str(it.text)
		s.fold = 0.0 if words else 1.0
		s.scale = Vector2(SLIP_K, SLIP_K)
		s.rotation = -0.012 if i % 2 == 0 else 0.014
		var mid := Vector2(left + (floorf(i / 2.0) + 0.5) * TAIL_SLIP - 20.0, 210.0 + (i % 2) * 300.0)
		s.position = mid - s.size / 2.0
		add_child(s)
		_slips.append(s)


## 第几章的画（res://art/keyart/ch{N}.jpg；没有就是 null，卷照常画）。
## 要攥在手里：_draw 里现 load 的贴图画完就被释放，排进画布的那一笔会变成一块白
static var _arts := {}


static func _art(ch: int) -> Texture2D:
	if not _arts.has(ch):
		var path := "res://art/keyart/ch%d.jpg" % ch
		_arts[ch] = load(path) if ResourceLoader.exists(path) else null
	return _arts[ch]


## 画一段会折行的字，返回这段字的底边
func _para(f: Font, pos: Vector2, text: String, width: float, font_size: int, color: Color) -> float:
	var h := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size).y
	draw_multiline_string(f, pos + Vector2(0, f.get_ascent(font_size)), text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size, -1, color)
	return pos.y + h
