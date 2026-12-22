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

const Near := preload("res://scripts/world/near.gd")
const P := preload("res://scripts/ui/palette.gd")
const Money := preload("res://scripts/ui/money.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const LifeTime := preload("res://scripts/ui/life_time.gd")
const Era := preload("res://scripts/ui/era.gd")
const PromiseCard := preload("res://scripts/ui/promise_card.gd")

const HEIGHT := 880.0
const LEFT := 420.0        ## 卷首（标题）占的宽度，第一站之前
const STEP := 340.0        ## 相邻两站之间的距离
const TAIL := 900.0        ## 卷尾（结局、题词）占的宽度
const TAIL_ART := 340.0    ## 卷尾右边再贴一张画（最后一章的河边）占的宽度
const MID := 440.0         ## 两条线中间那条看不见的轴
const SEP_START := 30.0    ## 还没过第一关：两扇对着的门
const SEP_SAME := 7.0      ## 同路：两条线挨着，中间叠印
const SEP_APART := 78.0    ## 各走各的
const LINE := 9.0
const STAGE_NAME := {"childhood": "童年", "teen": "少年", "young": "青年", "middle": "中年", "old": "老年"}
const ROLES := ["qing", "mei"]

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
var _trace := {}           ## 两条线和叠印的那几段，取好的点：{ qing, mei, overlap: [段] }。setup 之后头一回画的时候算


## 键在、值却是 null 的时候（半截的快照）当空的用
static func _list(v: Variant) -> Array:
	return v if v is Array else []


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


## 把 life 整理成长卷要画的东西（纯数据，单测用）。
## 返回 { last, close, stations, stitches, memories, deaths, pair, lives, counts, eras, homes, promises }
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
	var counts := {"days": 0, "together": 0, "same": 0, "apart": 0, "memories": _list(life.get("memories")).size()}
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
			"wish":
				# 了了一桩心愿（服务器 wish.ts）：和学到手一样本事一样，在纸的下沿掐一道
				var wi := _dict(e.get("wish"))
				if str(wi.get("role", "")) in ROLES and str(wi.get("id", "")) != "":
					homes.append({"turn": turn, "role": str(wi.role), "name": str(wi.get("title", ""))})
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
				lives[r] = {"title": str(it.title), "text": str(it.text).replace("{name}", nm)}
	var close := float(life.get("bond", {}).get("close", 0.0)) if life.get("bond") is Dictionary else 0.0
	return {"last": last, "close": close, "stations": stations, "stitches": stitches, "memories": memories, "deaths": deaths, "pair": pair, "lives": lives, "counts": counts, "eras": eras, "homes": homes, "promises": promises, "born": _born(life, content)}


## 两个人各生在几等人家（不住一处才写）：{ qing: {place, name}, mei: … }；真对门是 {}
static func _born(life: Dictionary, content: Dictionary) -> Dictionary:
	var abode: Variant = life.get("abode")
	if Near.next_door(abode):
		return {}
	var out := {}
	for r in ROLES:
		var t := Near.tier_of(content, Near.home_of(abode, r))
		out[r] = {"place": str(t.get("place", "")), "name": str(t.get("name", ""))}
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
	custom_minimum_size = Vector2(x + STEP + TAIL + (TAIL_ART if _art(7) != null else 0.0), HEIGHT)
	size = custom_minimum_size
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
	copy.custom_minimum_size = full
	copy.size = full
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
	_draw_stages(f)
	# 纸的上下两道边：墨线，下面错开一点的色线
	for y in [14.0, HEIGHT - 14.0]:
		draw_line(Vector2(0, y + 4), Vector2(w, y + 4), Color(P.MEI, 0.55), 3.0)
		draw_line(Vector2(0, y), Vector2(w, y), P.INK, 3.0)
	_draw_head(f)
	_draw_stitches()
	_draw_lines()
	_draw_memories(f)
	_draw_eras(f)
	_draw_homes()
	_draw_promises(f)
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


## 阶段的底：隔一段垫一层深一点的纸，角上写着这是哪一段（回放时笔尖走进这一段，名字才印出来）
func _draw_stages(f: Font) -> void:
	var start := 0
	for i in LifeTime.STAGES.size():
		var st: Dictionary = LifeTime.STAGES[i]
		var turns := int(round(float(st.years) * float(st.tpy)))
		var x0 := x_of(float(start))
		var x1 := x_of(float(start + turns)) if i < LifeTime.STAGES.size() - 1 else float(_anchors[-1].x)
		if start > int(model.last) + 1:
			break
		if i % 2 == 1:
			draw_rect(Rect2(x0, 18, x1 - x0, HEIGHT - 36), Color(P.PAPER_DARK, 0.75))
		var a := fade(since(x0), 0.5)
		if a > 0.0:
			draw_string(f, Vector2(x0 + 22, HEIGHT - 40), str(STAGE_NAME.get(str(st.stage), "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(P.INK_SOFT, 0.8 * a))
		start += turns


## 卷首：两个圆、两个人的名字、从哪开始
func _draw_head(f: Font) -> void:
	Kit.draw_pair(self, Vector2(150, 250), 62.0, 46.0, 1.0, 3.0)
	draw_string(f, Vector2(70, 420), "人生长卷", HORIZONTAL_ALIGNMENT_LEFT, -1, 60, P.INK)
	var x := 72.0
	x += _text(f, Vector2(x, 480), str(names.get("qing", "青")), 36, P.QING, -1)
	x += _text(f, Vector2(x + 14, 480), "和", 30, P.INK_SOFT, -1) + 28
	_text(f, Vector2(x, 480), str(names.get("mei", "梅")), 36, P.MEI, -1)
	var born: Dictionary = model.get("born", {})
	draw_string(f, Vector2(72, 530), "河畔里 · 住对门" if born.is_empty() else "同一座城，各生一处", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, P.INK_SOFT)
	# 卷首贴一张：三四岁，楼道里两扇对着的门（第一章的画裁一块）
	# 不住一处的没有那两扇门：两张小纸条，写着各生在什么人家
	var a := _art(1) if born.is_empty() else null
	if not born.is_empty():
		_draw_born(f, born)
	if a != null:
		var ts := Vector2(a.get_size())
		_inset(a, Rect2(ts.x * 0.5 - ts.x * 0.14, ts.y * 0.27, ts.x * 0.28, ts.x * 0.28 * 0.66), Rect2(72, 576, 300, 198))
	# 起点：三岁，两扇对着的门
	_text(f, Vector2(LEFT, 92), "3 岁", 44, P.INK)
	_text(f, Vector2(LEFT, 130), "搬进对门" if born.is_empty() else "头一回碰上", 26, P.INK_SOFT)


## 卷首的两张户口条：住处大字，家境小字，各压各的颜色，中间隔开一截
func _draw_born(f: Font, born: Dictionary) -> void:
	var y := 576.0
	for r in ["qing", "mei"]:
		var b: Dictionary = born[r]
		var box := Rect2(72 if r == "qing" else 118, y, 254, 88)
		draw_rect(Rect2(box.position + Vector2(8, 8), box.size), P.role_color(r))
		draw_rect(box, P.PAPER_HI)
		draw_rect(box, P.INK, false, 3.0)
		draw_string(f, box.position + Vector2(18, 42), str(b.place), HORIZONTAL_ALIGNMENT_LEFT, -1, 34, P.INK)
		draw_string(f, box.position + Vector2(18, 74), str(b.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, P.role_color(r))
		y += 110.0


func _draw_lines() -> void:
	var tr := _traced()
	var tip := maxf(pen, LEFT)
	# 梅色的版故意印歪一点点
	for r in ["mei", "qing"]:
		var pts := _cut(tr[r], _lane(r, tip))
		if pts.size() > 1:
			draw_polyline(pts, P.role_color(r), LINE, true)
	for seg in tr.overlap:
		var pts := _cut(seg, MID)
		if pts.size() > 1:
			draw_polyline(pts, P.OVERLAP, LINE - 1.0, true)
	for r in ROLES:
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
		draw_line(Vector2(x, a), Vector2(x, b), Color(P.INK, 0.32 * fade(age, 0.25)), 2.0, true)


## 共同回忆：线中间一个点，名字写在下面。回放时笔尖走到，点弹出来、荡开一圈，名字跟着印上
func _draw_memories(f: Font) -> void:
	var rows := [-1e9, -1e9, -1e9]
	for m in model.memories:
		var x := x_of(float(m.turn) + 0.5)
		var title := str(m.title)
		var tw := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		# 名字排在哪一行要照着整卷排（和笔尖走到哪儿无关），回放的时候才不会跳行
		var y := -1.0
		for row in rows.size():
			if x - tw * 0.5 > float(rows[row]) + 18.0:
				y = 706.0 + row * 40.0
				rows[row] = x + tw * 0.5
				break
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
	_text(f, Vector2(x, 92 - rise), "%d 岁" % int(st.age), 44, Color(P.INK, a))
	_text(f, Vector2(x, 130 - rise), str(st.title), 26, Color(P.INK_SOFT, a))
	draw_dashed_line(Vector2(x, 150), Vector2(x, lerpf(150.0, 660.0, fade(age, 0.45))), Color(P.INK, 0.22), 2.0, 8.0)
	var yq := _lane("qing", x)
	var ym := _lane("mei", x)
	var roads: Dictionary = st.roads
	var b := fade(age, 0.3, 0.12)  # 路名比圆晚一点
	if bool(st.same):
		# 同路：两个圆叠在一起（回放时是从挨着到叠上），路名只写一遍，下面是这一关留下的回忆
		_ripple(Vector2(x, MID), age, 20.0, 66.0, [P.QING, P.MEI])
		Kit.draw_pair(self, Vector2(x, MID), 20.0 * s, lerpf(34.0, 12.0, fade(age, 0.45)), 1.0, 2.0)
		_text(f, Vector2(x, MID - 96), str(roads.qing.text), 30, Color(P.OVERLAP, b))
		# 两个人的分数各占一行：并排写的话，带着成绩档或「影子替选的」时会压到隔壁那一站
		var sq := _score_text(roads.qing)
		var sm := _score_text(roads.mei)
		var row := MID - 138.0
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
		draw_circle(c, 17.0 * s, P.PAPER, true, -1.0, true)
		if bool(road.shadow):
			draw_arc(c, 13.0 * s, 0, TAU, 32, P.role_color(r), 4.0, true)
		else:
			draw_circle(c, 14.0 * s, P.role_color(r), true, -1.0, true)
		_text(f, Vector2(x, y - 34 if up else y + 52), str(road.text), 28, Color(P.role_color(r), b))
		var score := _score_text(road)
		if score != "":
			_fit(f, Vector2(x, y - 70 if up else y + 84), score, 22, Color(P.INK_SOFT, b), STEP - 36.0)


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
		draw_circle(c, 13.0 * s, P.PAPER, true, -1.0, true)
		draw_arc(c, 10.0 * s, 0, TAU, 32, P.role_color(r), 3.5, true)
		# 岁数写在圈的右边：上下是这一站的路名
		var nudge := (-10.0 if r == "qing" else 10.0) if tight else 0.0
		_text(f, Vector2(x + 20, c.y + 9 + nudge), "%d 岁" % int(model.deaths[r].age), 24, Color(P.role_color(r), fade(age, 0.4, 0.2)), -1)


## 卷尾：两个人的结局、各自的一生、题词。回放时一段一段印（tail_at）
func _draw_tail(f: Font) -> void:
	var x := float(_anchors[-1].x) + 110.0
	if not _seen(x, TAIL + TAIL_ART + 420.0):
		return
	var width := TAIL - 190.0
	var y := 150.0
	if not model.pair.is_empty():
		draw_string(f, Vector2(x - 14, y), "「%s」" % str(model.pair.title), HORIZONTAL_ALIGNMENT_LEFT, -1, 64, Color(P.OVERLAP, _tail_alpha("pair")))
		y += 52.0
		y = _para(f, Vector2(x, y), str(model.pair.text), width, 30, Color(P.INK, _tail_alpha("text"))) + 26.0
	for r in ROLES:
		if not model.lives.has(r):
			continue
		var life_end: Dictionary = model.lives[r]
		var a := _tail_alpha(r)
		draw_rect(Rect2(x, y - 2, 8, 44), Color(P.role_color(r), a))
		draw_string(f, Vector2(x + 24, y + 32), "%s ·「%s」" % [str(names.get(r, P.ROLE_NAME[r])), str(life_end.title)], HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(P.role_color(r), a))
		y = _para(f, Vector2(x + 24, y + 48), str(life_end.text), width - 24, 24, Color(P.INK_SOFT, a)) + 22.0
	var c: Dictionary = model.counts
	var ca := _tail_alpha("counts")
	var line := "一起过了 %d 个被记住的日子，搭伴 %d 回，同路 %d 关，各走各的 %d 关，留下 %d 段共同回忆。" % [int(c.days), int(c.together), int(c.same), int(c.apart), int(c.memories)]
	draw_line(Vector2(x, HEIGHT - 170), Vector2(x + width, HEIGHT - 170), Color(P.INK, 0.3 * ca), 2.0)
	_para(f, Vector2(x, HEIGHT - 150), line, width, 24, Color(P.INK_SOFT, ca))
	# 右上角的两个圆：最后有多亲近，就叠多少
	Kit.draw_pair(self, Vector2(x + width - 44, 100), 30.0, lerpf(56.0, 0.0, clampf(float(model.close) / 100.0, 0.0, 1.0)), _tail_alpha("pair"), 2.0)
	# 卷尾最右边一张竖的：老了，还在河边（第七章的画裁中间一竖条）
	var art := _art(7)
	if art != null:
		var aa := _tail_alpha("art")
		var ts := Vector2(art.get_size())
		var src_w := ts.y * 0.8
		var dst := Rect2(x + width + 70.0, 96.0, 250.0, 250.0 / 0.8)
		_inset(art, Rect2(ts.x * 0.5 - src_w * 0.5, 0, src_w, ts.y), dst, aa)
		_text(f, Vector2(dst.position.x, dst.end.y + 52.0), "河边", 28, Color(P.INK_SOFT, aa), -1)


## 第几章的画（res://art/keyart/ch{N}.jpg；没有就是 null，卷照常画）。
## 要攥在手里：_draw 里现 load 的贴图画完就被释放，排进画布的那一笔会变成一块白
static var _arts := {}


static func _art(ch: int) -> Texture2D:
	if not _arts.has(ch):
		var path := "res://art/keyart/ch%d.jpg" % ch
		_arts[ch] = load(path) if ResourceLoader.exists(path) else null
	return _arts[ch]


## 贴一张画：底下错开一块青、墨线框、四角裁切线（和界面的色块框一个路数）。alpha 是回放时印上去多少了
func _inset(tex: Texture2D, src: Rect2, dst: Rect2, alpha := 1.0) -> void:
	if alpha <= 0.0:
		return
	var ink := Color(P.INK, alpha)
	draw_rect(Rect2(dst.position + Vector2(8, 8), dst.size), Color(P.QING, alpha))
	draw_texture_rect_region(tex, dst, src, Color(1, 1, 1, alpha))
	draw_rect(dst, ink, false, 3.0)
	for corner in [dst.position, Vector2(dst.end.x, dst.position.y), Vector2(dst.position.x, dst.end.y), dst.end]:
		var sx := -1.0 if corner.x < dst.get_center().x else 1.0
		var sy := -1.0 if corner.y < dst.get_center().y else 1.0
		draw_line(corner + Vector2(sx * 8, 0), corner + Vector2(sx * 26, 0), ink, 1.6)
		draw_line(corner + Vector2(0, sy * 8), corner + Vector2(0, sy * 26), ink, 1.6)


## 画一段会折行的字，返回这段字的底边
func _para(f: Font, pos: Vector2, text: String, width: float, font_size: int, color: Color) -> float:
	var h := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size).y
	draw_multiline_string(f, pos + Vector2(0, f.get_ascent(font_size)), text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size, -1, color)
	return pos.y + h
