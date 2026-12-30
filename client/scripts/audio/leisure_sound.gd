extends RefCounted
## 消遣的声音：下棋、照相、暗房（world3d/leisure3d.gd），写毛笔字、蘸水写地上（ink3d.gd），两个人搂着跳（ballroom3d.gd）。
##   下棋   子落在盘上啪的一声，老手落得脆；吃下来的搁到边上，轻一声；将死了归子，哗啦哗啦
##   照相   屏住气按快门，放下来过一格；擦镜头先哈一口气
##   暗房   端着盘子一晃一晃，药水跟着荡；纸拎起来滴几滴；夹到绳上，夹子一声
##   毛笔字   一笔下去，笔毛蹭着纸响一下；蘸墨舔笔；写完抽纸
##   地书   杆笔拖过石板，桶里蘸水，写完一个退两步
##   慢三步、慢晃   放那支三拍子的曲子（tools/audio/songs/waltz.py），曲子踩着他们的步子：起步那一拍从头放，跳得慢就放得慢
##   跟着收音机扭   快四，一步一拍；十几二十岁的跳扭扭舞、查尔斯顿（steps3d.gd），放一支老摇滚
##   上台跳   老摇滚的上台版，五十六拍收住；底下鼓掌、笑、叫好，照谢幕走到第几秒（curtain3d.gd）
##   踩跳舞毯   电子舞曲，一拍踩一下；快中慢三版，手生的放慢的
## 照「真干了几秒」走，和 trade_sound.gd 一样；笔落没落、子捏没捏直接看那边的 last。几秒一轮、第几成干什么和那三个文件是同一份数（unit_work_sound.gd 会拦）；
## 写哪几个字、一笔几秒从小人手上那支笔（pursuit.ink）读，这边不引用 world3d
const KINDS := ["board", "lens", "tray", "ink", "water"]
const DUO := ["waltz", "sway"]
const SHOT := 10.5                      ## 照一张几秒
const WASH := 44.0                      ## 洗一张几秒
const TRAYS := [[0.045, 0.430], [0.500, 0.590], [0.660, 0.760]]    ## 纸什么时候泡在哪只盘子里（第几成）
const PEG := 0.955
const PUTS_DOWN := 0.95                 ## 落子以后多久，吃下来的那颗搁到边上
const LEAD_IN := 0.8                    ## 起步之前先搭手，几秒
const BEATS := 32.0                     ## 一轮三十二拍
const TEMPO := {"waltz": 0.74, "waltz_slow": 0.90, "sway": 1.0}    ## 录音里一拍几秒
const SLOWER := 0.82                    ## 一拍比这长，换慢的那一版
const TUNE_DB := -5.0
const FOX := "radio_fox"
const FOX_LONG := 64.0 / 1.55           ## 十六小节，一拍一步（daily3d.gd 的 _dance，一秒 1.55 步）
const JIVE := "radio_jive"
const JIVE_LONG := 64.0 * 0.375         ## 十六小节，一拍几秒是 steps3d.gd 的 BEAT
const SHOW := "stage_show"
const SHOW_LONG := 56.0 * 0.375         ## 台上跳几秒，跳完最后一下亮相
## 谢幕：[走到第几秒, 掌声多响]。一躬一层，冲后排挥手的时候最响，走回去就停
const CLAPS := [[0.3, -5.0], [2.6, -8.0], [3.7, -4.0], [5.6, -6.0], [8.5, -2.0], [11.0, 0.0], [13.0, -4.0]]
const FOX_WAYS := ["dn_radio", "dn_teach", "dn_count"]    ## 广场上、舞厅里有喇叭放着别的，不算
const PAD := {"pad_fast": 0.50, "pad_mid": 0.58, "pad_slow": 0.70}    ## 录音里一拍几秒，六十四拍一圈
const PAD_BEATS := 64.0
const CLOCK := 0.42                     ## 快棋：落了子，过多久拍钟

var work: Node                          ## work_sound.gd，出声走它的 _hit


func _init(owner: Node) -> void:
	work = owner


## 回来的是该铺着哪条循环
func play(r: String, what: String, mine: bool, g: float, fig: Object, t: float, skill: float, trick: String, st: Dictionary, pos: Vector2, way := "") -> void:
	var pursuit: Object = fig.call("_everyday").pursuit
	var done: Array = (pursuit.chores.get("_done") as Dictionary).get(what, [t, t])
	var w := float(done[1])
	var dw := w - float(st.get("w", w))
	st.w = w
	if dw < 0.0 or dw > 0.5:                          # 切走又回来，中间的不补
		dw = 0.0
	var u: float = work._since(fig, what, t)
	var u0 := float(st.get("u", u)) if trick != "" and trick == str(st.get("trick", "")) else 0.0
	st.u = u
	st.trick = trick
	var first := float(fig.get("dir")) > 0.0
	var say := func(cue: String, takes: String, db: float, pitch := 1.0) -> void:
		work._hit(work._one(cue, takes) if takes != "" else cue, mine, g, db, pitch)
	var now := func(at: float) -> bool: return u0 < at and u >= at
	match what:
		"board":
			_board(pursuit.leisure.last, first or not paired(fig, what), skill, t - float(st.get("t", t)), st, say, way == "ch_fast")
			if trick == "sip" and now.call(3.9):
				say.call("work_stone_", "abc", -20.0, 0.75)
			elif trick == "drum" and work._at(u, u0, TAU / 11.0, 0.1):
				say.call("work_stone_", "abc", -27.0, 1.5)
		"lens":
			var long := SHOT * lerpf(1.15, 0.85, skill)
			var q := fmod(w, long) / long
			if _past(q, dw / long, 0.606):
				say.call("work_shutter_", "ab", -10.0)
			elif _past(q, dw / long, 0.865):
				say.call("work_wind", "", -17.0)
			if trick == "clean":
				if now.call(0.65):
					say.call("work_blow", "", -20.0, 0.9)
				elif u > 1.9 and u < 3.8 and work._at(u, u0, TAU / 9.0, 0.2):
					say.call("work_rub_", "abc", -29.0, 1.35)
		"tray":
			_tray(w + (0.0 if first else WASH * lerpf(1.10, 0.92, skill) * 0.45), dw, skill, say)
		"ink":
			_ink(w + (0.0 if first else 17.0), dw, pursuit.ink, lerpf(1.35, 0.95, skill), st, say)
			if trick == "blot" and now.call(0.15):
				say.call("work_drip_", "abc", -20.0, 1.2)
		"water":
			_water(r, w + (0.0 if first else 21.0), dw, pursuit.ink, lerpf(1.45, 1.05, skill), st, say, mine, g, pos)


## 两个人对着做同一件事
static func paired(fig: Object, what: String) -> bool:
	var mate: Variant = (fig.get("place") as Dictionary).get("mate")
	return mate is Object and is_instance_valid(mate) and str(mate.get("live")) == what


## 这一帧是不是刚走过 at（v 是走到哪，dv 是这一帧走了多少）
static func _past(v: float, dv: float, at: float) -> bool:
	return dv > 0.0 and v - dv < at and v >= at


func _board(last: Dictionary, tidies: bool, skill: float, dt: float, st: Dictionary, say: Callable, fast: bool) -> void:
	var grip: bool = last.get("grip", false)
	if bool(st.get("grip", false)) and not grip and last.has("touch"):
		say.call("work_stone_", "abc", lerpf(-15.0, -9.0, skill), lerpf(0.94, 1.05, skill))
		st.fell = 0.0
		st.on = last.touch
	st.grip = grip
	if st.has("fell"):
		var ago := float(st.fell)
		st.fell = ago + dt
		if fast and ago < CLOCK and st.fell >= CLOCK:
			say.call("work_clock", "", -14.0)
		if st.fell >= PUTS_DOWN:
			if last.has("touch") and (last.touch as Vector3).distance_to(st.on) > 0.03:      # 手没直接回来，带着吃下来的那颗到边上去了
				say.call("work_stone_", "abc", -20.0, 0.9)
			st.erase("fell")
	# 归子：手不走子，盘上的子一颗一颗自己在动
	var put: Array = last.get("put", [])
	var was: Array = st.get("put", [])
	var moved := 0
	if tidies and not last.has("touch") and put.size() == was.size():
		for i in put.size():
			moved += int((put[i] as Vector3).distance_squared_to(was[i]) > 1e-8)
	st.put = put.duplicate()
	st.gap = float(st.get("gap", 0.0)) - dt
	if moved > 1 and st.gap <= 0.0:
		say.call("work_stone_", "abc", randf_range(-21.0, -15.0), randf_range(0.95, 1.2))
		st.gap = randf_range(0.10, 0.32)


func _tray(w: float, dw: float, skill: float, say: Callable) -> void:
	var long := WASH * lerpf(1.10, 0.92, skill)
	var q := fmod(w, long) / long
	var dq := dw / long
	var hz := lerpf(0.55, 0.42, skill)
	for i in TRAYS.size():
		var from: float = TRAYS[i][0]
		var till: float = TRAYS[i][1]
		if _past(q, dq, from + 0.004):                 # 纸滑进药水里
			say.call("work_slosh_", "ab", -20.0, 1.25)
		elif q > from + 0.02 and q < till - 0.015 and _past(fmod(w * hz, 1.0), dw * hz, 0.12):      # 盘子一抬一放，药水从这头荡到那头
			say.call("work_slosh_", "ab", -14.0 if i < 2 else -19.0, 0.95)
		for k in 4:                                    # 拎起来沥一沥
			if _past(q, dq, till + (0.30 + 0.24 * k * (1.0 + 0.3 * k)) / long):
				say.call("work_drip_", "abc", -19.0 - 2.5 * k)
	if _past(q, dq, PEG):
		say.call("work_peg", "", -15.0)


## 蘸墨、写、抽纸都排在一张纸的钟上；笔一笔一笔落下去看 last.on
func _ink(w: float, dw: float, ink: Object, slow: float, st: Dictionary, say: Callable) -> void:
	var a := 0.0
	var b := 0.0
	var n := 0
	while n < 4000:
		var word: Array = ink.WORDS[n % ink.WORDS.size()]
		a = float(ink.Brushes.glyph(word[0]).T) * slow
		b = float(ink.Brushes.glyph(word[1]).T) * slow
		var long: float = ink.DIP * 2.0 + ink.PULL + a + b + ink.ADMIRE
		if w < long:
			break
		w -= long
		n += 1
	var again: float = ink.DIP + a + ink.PULL
	for from: float in [0.0, again]:
		if _past(w, dw, from + 0.85):                  # 笔头按进墨里，在砚台边上舔两下
			say.call("work_ink_", "ab", -13.0, 0.85)
		elif _past(w, dw, from + 1.5) or _past(w, dw, from + 2.05):
			say.call("work_rub_", "abc", -30.0, 0.8)
	if _past(w, dw, ink.DIP + a + 0.45):               # 纸往上推一格
		say.call("work_wrap_", "ab", -24.0, 1.2)
	elif _past(w, dw, again + ink.DIP + b + 4.35):     # 写完的抽走
		say.call("work_page_", "ab", -15.0, 0.9)
	elif _past(w, dw, 0.12):                           # 新的铺上
		say.call("work_page_", "ab", -18.0, 1.05)
	_stroke(ink.last, st, func() -> void: say.call("work_ink_", "ab", -10.0, randf_range(0.92, 1.12)))


## 笔尖落下去的那一下
static func _stroke(last: Dictionary, st: Dictionary, down: Callable) -> void:
	var on: bool = last.get("on", false) and not last.get("free", false)
	if on and not st.get("on", true):
		down.call()
	st.on = on


func _water(r: String, w: float, dw: float, ink: Object, slow: float, st: Dictionary, say: Callable, mine: bool, g: float, pos: Vector2) -> void:
	var start := []
	var long := 0.0
	var n := 0
	while n < 4000:
		start = []
		long = ink.SOAK
		for ch: String in ink.LINES[n % ink.LINES.size()]:
			start.append(long)
			long += float(ink.Brushes.glyph(ch).T) * slow + ink.STEP
		start.append(long)
		long += ink.GAZE + ink.RETURN
		if w < long:
			break
		w -= long
		n += 1
	if _past(w, dw, 1.05):                             # 杆笔蘸进桶里，提出来沥一沥
		say.call("work_dunk", "", -21.0, 1.15)
	for k in 3:
		if _past(w, dw, 2.35 + 0.22 * k):
			say.call("work_drip_", "abc", -20.0 - 2.0 * k, 0.9)
	var steps := []
	for k in 3:
		steps.append_array([float(start[k + 1]) - ink.STEP + 0.15, float(start[k + 1]) - ink.STEP + 0.75])
	for k in 4:
		steps.append(long - ink.RETURN + 0.3 + k * 0.72)
	for at: float in steps:
		if _past(w, dw, at + work.LAND * 0.56 / 0.5):
			work.audio.footfall(r, pos, mine, g * 0.6, false, true)
	_stroke(ink.last, st, func() -> void: say.call("work_mop_", "ab", -17.0, randf_range(0.92, 1.1)))


# ---------------------------------------------------------------- 搂着跳 ----

## 是不是真搂上了：TA 不在跟前的时候自己跳自己的，那时候归行动音
static func embraced(fig: Object) -> bool:
	return float(fig.call("_everyday").pursuit.ballroom.get("since")) >= 0.0


## 一个人跟着收音机扭，放得出曲子的那几种
static func trots(fig: Object, way: String) -> bool:
	return way in FOX_WAYS


## 脚步擦着地；回来的是曲子该放哪条、放到第几秒、放多快：[哪条, 第几秒, 几倍]，还没起步是 []
func dance(r: String, what: String, mine: bool, g: float, fig: Object, st: Dictionary, pos: Vector2) -> Array:
	if what == "pad":
		var one: float = fig.call("_everyday").pursuit.pad.tempo()
		var beat := float(fig.get("loop_t")) / one
		if floorf(beat) > float(st.get("beat", beat)):
			work.audio.footfall(r, pos, mine, g * 0.5, true)
		st.beat = floorf(beat)
		return pad(beat, one)
	if what == "show":
		var u: float = fig.call("_everyday").pursuit.curtain.last.u
		var now: Object = fig.call("_everyday").pursuit.curtain
		if u >= 0.0 and not now.last.has("long"):      # 又从头跳起来了，它还从谢幕那头接着数
			u -= (now.DUO if paired(fig, what) else now.SOLO) + SHOW_LONG
		return [SHOW, SHOW_LONG + u, 1.0] if u < 2.0 else []
	if what == "dance":
		var clock := float(fig.get("duo_t"))
		return radio(clock if clock >= 0.0 else float(fig.get("loop_t")), str(fig.get("stage")) in ["middle", "old"])
	var last: Dictionary = fig.call("_everyday").pursuit.ballroom.last
	if last.is_empty():
		return []
	var u: float = last.u
	var long: float = last.T
	var was := float(st.get("round", u))
	st.round = u
	if u >= was:
		for f: Array in last.falls:
			if _past(u, u - was, float(f[0]) + float(last.step) * 0.8):
				work.audio.footfall(r, pos, mine, g * 0.45, false, true)
	else:
		st.side = "b" if st.get("side", "a") == "a" else "a"
	return tune(what, u, long, str(st.get("side", "a")))


## 台下：回来的是掌声该多响（分贝），没在鼓掌是 -60
func crowd(fig: Object, mine: bool, g: float, skill: float, st: Dictionary) -> float:
	var last: Dictionary = fig.call("_everyday").pursuit.curtain.last
	var u: float = last.u
	var was := float(st.get("house", u))
	st.house = u
	if u < 0.0 or not last.has("long"):
		return -60.0
	var two := paired(fig, "show")
	for row: Array in [[0.45, "work_stage_cheer", -11.0 if skill > 0.6 else -17.0], [2.7 if skill < 0.35 else -1.0, "work_stage_laugh", -13.0], [8.7, "work_stage_cheer", -9.0], [12.6 if two else 10.9, "work_stage_shout", -10.0]]:
		if u > was and u - was < 0.5 and was < float(row[0]) and u >= float(row[0]):
			work._hit(row[1], mine, g, row[2])
	var out := -60.0
	if u < float(last.long) - 1.4:
		for row: Array in CLAPS:
			if u >= float(row[0]):
				out = row[1]
	return out


## 跳到第几拍、一拍几秒 → 放快慢最近的那一版
static func pad(beat: float, one: float) -> Array:
	var best := ""
	for id: String in PAD:
		if best == "" or absf(log(float(PAD[id]) / one)) < absf(log(float(PAD[best]) / one)):
			best = id
	return [best, fposmod(beat, PAD_BEATS) * float(PAD[best]), float(PAD[best]) / one]


static func radio(clock: float, slow: bool) -> Array:
	return [FOX, fposmod(clock, FOX_LONG), 1.0] if slow else [JIVE, fposmod(clock, JIVE_LONG), 1.0]


## 一轮 long 秒里走到第 u 秒，曲子该在哪
static func tune(what: String, u: float, long: float, side: String) -> Array:
	var beat := (long - LEAD_IN) / BEATS
	var kind := "sway" if what == "sway" else "waltz_slow" if beat > SLOWER else "waltz"
	var fast := float(TEMPO[kind]) / beat
	return [] if u < LEAD_IN else ["%s_%s" % [kind, side], (u - LEAD_IN) * fast, fast]
