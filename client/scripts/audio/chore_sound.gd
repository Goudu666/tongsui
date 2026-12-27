extends RefCounted
## 过日子的活的声音（动作在 world3d/chores3d.gd）：切菜一刀一声，下锅刺啦，翻炒刮锅，颠勺，装盘；揉面、摔面、擀面、切面条；
## 汤咕嘟着，盖盖掀盖；浇水、松土、剪枝，换一盆挪两步。
## 演花样的时候手停着，菜不往下切、声也不响，所以照 chores3d.gd、study3d.gd 记的「真干了几秒」走。
## 几秒一轮、第几成干什么，和 chores3d.gd 是同一份数，那边改了这边要跟着改（unit_work_sound.gd 会拦）
const KINDS := ["wok", "dough", "soup", "garden", "prune", "repot"]
const FEAST := 47.0
const NOODLE := 46.0
const SIMMER := 38.0
const DAY := 50.0
const TEND := {"garden": [0.36, 0.26, 0.24, 0.14], "prune": [0.14, 0.10, 0.60, 0.16], "repot": [0.24, 0.60, 0.02, 0.14]}
const LAND := 0.42                      ## 迈出去多久落地

var work: Node                          ## work_sound.gd，出声走它的 _hit

var _mine := false
var _g := 1.0
var _skill := 0.0
var _w := 0.0                           ## 真干了几秒，这一帧和上一帧
var _w0 := 0.0
var _u := 0.0                           ## 花样演到第几秒，这一帧和上一帧
var _u0 := 0.0


func _init(owner: Node) -> void:
	work = owner


## 回来的是该铺着哪条循环
func play(r: String, what: String, mine: bool, g: float, fig: Object, t: float, skill: float, trick: String, st: Dictionary, pos: Vector2) -> String:
	var pursuit: Object = fig.call("_everyday").pursuit
	var clock: Object = pursuit.get("study" if TEND.has(what) else "chores")
	var done: Array = (clock.get("_done") as Dictionary).get(what, [t, t])
	_mine = mine
	_g = g
	_skill = skill
	_w = float(done[1])
	_w0 = float(st.get("w", _w))
	st.w = _w
	_u = work._since(fig, what, t)
	_u0 = float(st.get("u", _u)) if trick != "" and trick == str(st.get("trick", "")) else 0.0
	st.u = _u
	st.trick = trick
	var first := float(fig.get("dir")) > 0.0          # 两个人一块儿做，错开半轮
	match what:
		"wok":
			return _wok(first, t, trick, st)
		"dough":
			_dough(first, trick, st)
			return ""
		"soup":
			return _soup(first, trick)
	_tend(r, what, first, trick, pos)
	return ""


func _say(cue: String, db: float, pitch := 1.0) -> void:
	work._hit(cue, _mine, _g, db, pitch)


func _some(stem: String, takes: String, db: float, pitch := 1.0) -> void:
	_say(work._one(stem, takes), db, pitch)


## 每 long 秒一回，这一帧是不是刚走过第 at 秒（off：错开的那半轮）
func _past(long: float, at: float, off := 0.0) -> bool:
	return work._at(_w + off, _w0 + off, long, at)


func _trick_at(at: float) -> bool:
	return _u0 < at and _u >= at


## 剁到第几刀，和 chores3d.gd 的 _chops 是同一个数
static func cuts(w: float, hz: float) -> float:
	var one := roundf(2.6 * hz)
	var n := floorf(w / 3.4)
	return n * one + minf((w - n * 3.4) * hz, one)


func _chop(s: float, s0: float, hz: float) -> void:
	if s > s0 and s - s0 < 0.5 and floorf(cuts(s, hz)) > floorf(cuts(s0, hz)):
		_some("work_chop_", "abcd", -13.0, lerpf(0.94, 1.05, _skill))


func _wok(first: bool, t: float, trick: String, st: Dictionary) -> String:
	var T := FEAST * lerpf(1.18, 0.88, _skill)
	var off := 0.0 if first else T * 0.40
	var s := fmod(_w + off, T)
	var q := s / T
	if q < 0.325:
		_chop(s, s - (_w - _w0), lerpf(1.5, 3.6, _skill))
		if trick == "show" and _u > 0.6 and _u < 2.8 and work._at(_u, _u0, PI / 17.0, 0.0):        # 露一手：笃笃笃一溜儿
			_some("work_chop_", "abcd", -14.0, 1.06)
	if _past(T, T * 0.392, off):                      # 一案板菜下锅，刺啦
		_say("work_toss", -8.0, 0.92)
	var frying := q > 0.392 and q < 0.905
	var tasting := q > 0.665 and q < 0.765
	if frying and q > 0.44 and q < 0.83 and not tasting:
		var hop := fmod(s, 5.6)
		if trick == "" and (_past(5.6, 2.75, off) or _past(5.6, 3.75, off)):
			_say("work_toss", -15.0 + 3.0 * _skill)
		elif trick == "" and (hop < 2.3 or hop > 4.7):
			var stir := TAU / lerpf(4.0, 6.4, _skill)
			if work._at(t, float(st.get("t", t)), stir, 0.3) and randf() < 0.75:
				_some("work_scrape_", "abc", -19.0)
		if trick == "show" and (_trick_at(1.05) or _trick_at(2.2)):       # 大颠一把，稳稳接住
			_say("work_toss", -8.0 if _u < 2.0 else -11.0, 1.05 if _u < 2.0 else 0.92)
	if _past(T, T * 0.88, off) or _past(T, T * 0.915, off):               # 装盘：往下拨两下，锅搁回去
		_some("work_scrape_", "abc", -15.0)
	if _past(T, T * 0.958, off):
		_say("work_plate", -13.0)
	return "work_sizzle" if frying else ""


func _dough(first: bool, trick: String, st: Dictionary) -> void:
	var T := NOODLE * lerpf(1.15, 0.90, _skill)
	var off := 0.0 if first else T * 0.45
	var s := fmod(_w + off, T)
	var s0 := s - (_w - _w0)
	var q := s / T
	if q < 0.41:
		var one := lerpf(1.9, 1.35, _skill)
		if _past(one, 0.16 * one, off):
			_some("work_knead_", "ab", -13.0)
		if trick == "slap" and (_trick_at(1.32) or _trick_at(2.62)):      # 抡起来往案上一摔
			_say("work_slap", -6.0)
	elif q > 0.43 and q < 0.75:
		var beat := lerpf(0.65, 1.0, _skill)
		if s0 > 0.0 and s > s0 and floorf(s * beat * 2.0 + 0.5) > floorf(s0 * beat * 2.0 + 0.5):       # 推到头、带回来，各响一下
			_say("work_pin_a" if int(floorf(s * beat * 2.0 + 0.5)) % 2 == 0 else "work_pin_b", -17.0)
	elif q > 0.79 and q < 0.965:
		_chop(s - 0.79 * T, maxf(s0 - 0.79 * T, 0.0), lerpf(1.6, 3.2, _skill))
	st.q = q


func _soup(first: bool, trick: String) -> String:
	var off := 0.0 if first else SIMMER * 0.5
	var q := fmod(_w + off, SIMMER) / SIMMER
	if _past(SIMMER, SIMMER * 0.562, off):            # 盖上
		_say("work_lid", -13.0)
	elif _past(SIMMER, SIMMER * 0.868, off):          # 掀开，搁边上
		_say("work_lid", -18.0, 1.12)
	elif trick == "sniff" and q > 0.565 and q < 0.865 and _trick_at(3.0):
		_say("work_lid", -17.0, 1.05)
	var stirring := trick == "" and (q < 0.30 or q > 0.48 and q < 0.52)
	if stirring and _past(TAU / lerpf(1.8, 2.6, _skill) * 2.0, 0.5, off) and randf() < 0.8:                # 勺子碰着锅边
		_some("work_ladle_", "ab", -20.0)
	return "work_bubble"


func _tend(r: String, what: String, first: bool, trick: String, pos: Vector2) -> void:
	var T := DAY * lerpf(1.1, 0.92, _skill)
	var off := 0.0 if first else T * 0.5
	var s := fmod(_w + off, T)
	var share: Array = TEND[what]
	var from := 0.0
	for m in 3:
		var long := float(share[m]) * T
		if long < 2.0:
			from += long
			continue
		var each := long / 3.0
		for k in 3:
			if k > 0:
				for foot: float in [0.0, 0.36]:       # 挪到下一盆，两步
					if _past(T, from + each * k - 0.75 + foot + LAND, off):
						work.audio.footfall(r, pos, _mine, _g * 0.6, false, true)
			if m == 0 and trick == "":                # 壶嘴沉下去才出水，一盆浇一两回
				for n in int((each - 1.2) / 2.0):
					if _past(T, from + each * k + 0.7 + 2.0 * n, off):
						_some("work_pour_", "ab", -16.0)
		var v := s - from
		var pf := fmod(v, each)
		if v > 0.0 and v < long and trick == "" and pf > 0.5 and pf < each - 0.7:
			var hz := lerpf(1.0, 1.5, _skill)
			if m == 1 and _past(1.0 / hz, 0.30 / hz, off - floorf((_w + off) / T) * T):                  # 铲子扎进去
				_some("work_soil_", "abc", -15.0)
			elif m == 2:
				var one := each / maxf(1.0, roundf(each / 2.4))
				if work._at(v, v - (_w - _w0), one, 0.50 * one):
					_some("work_snip_", "ab", -13.0)
		from += long
	for foot: float in [0.10, 0.46]:                  # 退半步端详
		if _past(T, from + foot + LAND, off):
			work.audio.footfall(r, pos, _mine, _g * 0.6, false, true)
