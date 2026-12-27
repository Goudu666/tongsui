extends RefCounted
## 干活的声音（动作在 world3d/trades3d.gd）：砌墙——铲灰、铺灰、划沟、抹砖头、搁砖、敲三下、刮缝；锉活——推一下响一下，吹铁屑，三锤一停；
## 站柜台、管账——哗一声清盘，算盘珠一位一响，记一笔，包东西、捆绳、摞上；大夫查房——写病历，抽片子，甩体温计。
## 演花样的时候手停着，声也停，所以和 chore_sound.gd 一样照「真干了几秒」走（trades3d.gd 记在 chores3d.gd 的 _done 里）。
## 几秒一轮、第几成干什么，和 trades3d.gd 是同一份数，那边改了这边要跟着改（unit_work_sound.gd 会拦）
const KINDS := ["mason", "filing", "till", "books", "ward"]
const FITTER := 40.0
const SELL := 48.0
const ROUNDS := 42.0
const BRICKS := 15                      ## 一面墙几块砖（works3d.gd 的 ROWS × ACROSS）
const STAND_BACK := 5.0                 ## 砌满了退开看几秒
## 一块砖里头，第几成的时候响什么：[第几成, 哪一样, 几条里挑, 多响, 多高]
const COURSE := [
	[0.050, "work_mortar_", "ab", -17.0, 1.0],          # 灰板上一铲
	[0.180, "work_mortar_", "ab", -16.0, 0.92],         # 铺开
	[0.420, "work_mortar_", "ab", -19.0, 1.12],         # 砖头上抹两下
	[0.470, "work_mortar_", "ab", -20.0, 1.20],
	[0.595, "work_lay", "", -10.0, 1.0],                # 搁上去，挤一挤
	[0.830, "work_mortar_c", "", -18.0, 1.10],          # 刮掉挤出来的灰
]
const TAPS_FROM := 0.690
const TAPS_TO := 0.790
const TAPS_HZ := 3.0
## 包一份东西（占后一半里的第几成）：搁货、左一折、右一折、绕两道绳、一勒、摞到边上
const PARCEL := [
	[0.120, "work_box_b", "", -24.0, 1.35],
	[0.215, "work_wrap_", "ab", -15.0, 1.0],
	[0.285, "work_wrap_", "ab", -19.0, 1.12],
	[0.345, "work_wrap_", "ab", -15.0, 0.95],
	[0.415, "work_wrap_", "ab", -19.0, 1.08],
	[0.490, "work_twine", "", -19.0, 1.0],
	[0.535, "work_twine", "", -20.0, 1.08],
	[0.580, "work_twine", "", -19.0, 0.95],
	[0.625, "work_twine", "", -20.0, 1.04],
	[0.725, "work_twine", "", -14.0, 1.25],
	[0.940, "work_box_b", "", -19.0, 1.2],
]

var work: Node                          ## work_sound.gd，出声走它的 _hit

var _mine := false
var _g := 1.0
var _skill := 0.0
var _u := 0.0                           ## 花样演到第几秒，这一帧和上一帧
var _u0 := 0.0


func _init(owner: Node) -> void:
	work = owner


## 回来的是该铺着哪条循环
func play(what: String, mine: bool, g: float, fig: Object, t: float, skill: float, trick: String, st: Dictionary) -> String:
	var done: Array = (fig.call("_everyday").pursuit.chores.get("_done") as Dictionary).get(what, [t, t])
	var w := float(done[1])
	var dw := w - float(st.get("w", w))
	st.w = w
	if dw < 0.0 or dw > 0.5:                          # 切走又回来，中间的不补
		dw = 0.0
	_mine = mine
	_g = g
	_skill = skill
	_u = work._since(fig, what, t)
	_u0 = float(st.get("u", _u)) if trick != "" and trick == str(st.get("trick", "")) else 0.0
	st.u = _u
	st.trick = trick
	var first := float(fig.get("dir")) > 0.0          # 两个人一块儿干，错开半轮
	match what:
		"mason":
			_mason(w, dw, first, trick)
		"filing":
			_filing(w, dw, first, trick)
		"till", "books":
			return _counter(what, str(fig.get("role")), w, dw, first, trick)
		"ward":
			return _ward(w, dw, first, trick)
	return ""


func _say(cue: String, takes: String, db: float, pitch := 1.0) -> void:
	work._hit(work._one(cue, takes) if takes != "" else cue, _mine, _g, db, pitch)


## 这一帧是不是刚走过 at（v 是走到哪，dv 是这一帧走了多少）
static func _past(v: float, dv: float, at: float) -> bool:
	return v - dv < at and v >= at


func _trick_at(at: float) -> bool:
	return _u0 < at and _u >= at


## 照单子响：一行到点响一下
func _list(rows: Array, v: float, dv: float) -> void:
	for row: Array in rows:
		if _past(v, dv, float(row[0])):
			_say(row[1], row[2], row[3], row[4])


func _mason(w: float, dw: float, first: bool, trick: String) -> void:
	var one := lerpf(10.6, 7.0, _skill)
	var T := one * BRICKS + STAND_BACK
	var s := fmod(w + (0.0 if first else T * 0.43), T)
	if s < one * BRICKS:
		var v := fmod(s, one) / one
		_list(COURSE, v, dw / one)
		var tap := (v - TAPS_FROM) * one * TAPS_HZ        # 把儿落到砖上：半圈下来一回
		if v < TAPS_TO + 0.01 and tap > 0.0 and floorf(tap + 0.5) > floorf(maxf(tap - dw * TAPS_HZ, 0.0) + 0.5):
			_say("work_brick_", "abc", -9.0, lerpf(0.94, 1.04, _skill))
	match trick:
		"flip":                                           # 往上一抛，单手接住
			if _trick_at(1.92):
				_say("work_brick_", "abc", -14.0, 0.85)
		"plop":                                           # 灰掉脚面上了，跺两脚
			if _trick_at(0.22):
				_say("work_dunk", "", -17.0, 1.25)
			for at: float in [1.71, 2.0, 2.28, 2.57]:
				if _trick_at(at):
					_say("work_soil_", "abc", -19.0, 0.85)


func _filing(w: float, dw: float, first: bool, trick: String) -> void:
	var T := FITTER * lerpf(1.18, 0.92, _skill)
	var s := fmod(w + (0.0 if first else T * 0.46), T)
	var q := s / T
	var hz := lerpf(24.0, 40.0, _skill) / 60.0
	if q < 0.50 and _past(fmod(s * hz, 1.0), dw * hz, 0.05):               # 推出去才吃劲，拉回来是虚的
		_say("work_file_", "abc" if _skill < 0.5 else "ab", -13.0, lerpf(0.92, 1.12, _skill))
	if _past(q, dw / T, 0.548):                       # 一口气吹掉铁屑
		_say("work_blow", "", -14.0)
	if _past(q, dw / T, 0.645):                       # 角尺往活儿上一靠
		_say("work_clink", "", -23.0, 1.1)
	var rate := lerpf(1.4, 2.1, _skill)
	if q > 0.79 and q < 0.95:
		var m := s * rate
		if floorf(m) > floorf(m - dw * rate) and int(floorf(m)) % 4 < 3:   # 三下一停
			_say("work_punch_", "abc", -15.0, lerpf(1.06, 0.98, _skill))
	if trick == "show" and _trick_at(1.8):            # 做好的齿轮，吹一口
		_say("work_blow", "", -17.0, 1.1)


func _counter(kind: String, role: String, w: float, dw: float, first: bool, trick: String) -> String:
	var pack := kind == "till"
	var T := SELL * (1.0 if pack else 0.62) * lerpf(1.18, 0.90, _skill)
	w += 0.0 if first else T * 0.47
	var s := fmod(w, T)
	var half := 1.0 if pack else 0.50
	var q := s / T * half                             # 算账、记账占前一半，包东西占后一半
	var dq := dw / T * half
	if _past(q, dq, 0.020):                           # 哗一声，清盘
		_say("work_beads", "", -11.0)
	if q > 0.060 and q < 0.355:
		var line := lerpf(3.3, 1.9, _skill)
		var at := (q - 0.060) * T / half / line
		var digits := places(role, int(floorf(w / T)), int(at))
		var v := (at - floorf(at) - 0.30) / 0.62 * digits + 0.5            # 每一位拨到底的那一下
		if v > 1.0 and v < digits + 1.0 and floorf(v) > floorf(v - dw / line / 0.62 * digits):
			_say("work_bead_", "abc", -12.0, lerpf(0.94, 1.06, fmod(v * 0.37, 1.0)))
	if pack:
		_list(PARCEL, (q - 0.50) / 0.47, dq / 0.47)
	match trick:
		"fast":                                           # 不看盘，手指头自己跑
			if _u > 0.5 and _u < 3.5 and work._at(_u, _u0, PI / 21.0, 0.0):
				_say("work_bead_", "abc", -14.0, randf_range(0.95, 1.12))
		"count":                                          # 数钱，一张一张捻
			if _u > 0.75 and _u < 4.3 and work._at(_u, _u0, 1.0 / lerpf(2.2, 4.6, _skill), 0.1):
				_say("work_bill_", "ab", -16.0)
		"dust":                                           # 抹抹台面，拍拍手
			if _trick_at(0.75) or _trick_at(1.45):
				_say("work_rub_", "abc", -22.0, 1.15)
			elif _u > 2.45 and _u < 3.25 and work._at(_u, _u0, PI / 10.0, 0.0):
				_say("work_clap", "", -21.0, 1.25)
	return "work_pencil" if trick == "" and q > 0.390 and q < 0.465 and fmod(s * 0.62, 1.0) < 0.85 else ""


## 这一笔是几位数，和 trades3d.gd 的 _sums 是同一个数
static func places(role: String, n: int, line: int) -> int:
	return str(100 + (hash("%s%d,%d" % [role, n, line]) & 0x7fffffff) % 89900).length()


func _ward(w: float, dw: float, first: bool, trick: String) -> String:
	var T := ROUNDS * lerpf(1.12, 0.94, _skill)
	var s := fmod(w + (0.0 if first else T * 0.5), T)
	var q := s / T
	var dq := dw / T
	if _past(q, dq, 0.425) or _past(q, dq, 0.660):    # 片子抽出来，插回去
		_say("work_film", "", -15.0 if q < 0.5 else -18.0, 1.0 if q < 0.5 else 0.92)
	var v := (q - 0.72) / 0.24
	if v > 0.17 and v < 0.47 and work._at((v - 0.17) * T * 0.24, (v - 0.17) * T * 0.24 - dw, 1.0 / 2.1, 0.12):     # 手腕一甩一甩
		_say("work_fling_", "ab", -25.0, 1.5)
	var think := q > 0.150 and q < 0.235 or q > 0.330 and q < 0.400
	return "work_pencil" if trick == "" and q < 0.410 and not think and fmod(s * 0.52, 1.0) < 0.86 else ""
