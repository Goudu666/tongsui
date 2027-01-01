extends Control
## 爱好（docs/PURSUITS.md）：点一样，角色就一直做下去，熟练度、等级、能力值跟着涨，岁数停在这儿，直到喊停。
## 没有要动手的小游戏：这里只有「挑哪样」「停」「换」「接着往前过」，别的都是看着它涨。
##
## 数据全在 WORLD：free（停着没有、第几天、几点、谁在做什么、刚过的那一轮长了什么）和 pursuit（各样几级、离下一级几成）。
## 服务器在 server/src/free.ts、room_free.ts。没有 free 这一栏的服务器不认消息 51，入口就不摆。
##
## main.gd 在这几处叫它：
##   _on_world_state    → bend（把街上的钟换成停下来这边的钟）、on_world
##   _process           → on() 的时候底下那排按钮让给这里
##   _shown_minute 等   → on()
##   _on_log_entries    → on_entry（kind "pursuit"）
##   net.pursuit_heard  → on_msg（TA 叫我一起）
## 别处：focus_ui.gd 的 led、tag_row.gd（小签收起来）、juice.gd 的 _target("pursuit")

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Speech := preload("res://scripts/ui/speech.gd")
const Director := preload("res://scripts/world3d/director3d.gd")
const Unveil := preload("res://scripts/ui/unveil.gd")
const RoamPhoto := preload("res://scripts/pursuit/roam_photo.gd")
const T := preload("res://scripts/pursuit/free_text.gd")
const Bits := preload("res://scripts/pursuit/free_bits.gd")
const Money := preload("res://scripts/ui/money.gd")
const Ink := preload("res://scripts/pursuit/free_ink.gd")
const Shelf := preload("res://scripts/pursuit/free_shelf.gd")
const First := preload("res://scripts/pursuit/free_first.gd")
const Keepsake := preload("res://scripts/pursuit/keepsake.gd")
const PAINT_ART := "res://scripts/pursuit/paint_art.gd"  ## 画出来的那张长什么样（读书画画那条线的），没有就只写字
const BOX := "FreePick"
const PARTS := ["aims", "pair", "work", "home", "folk", "master"]  ## 几个口子，各在 parts/<名>.gd（part.gd）
const NOTES := 3           ## 顶上那条底下最多再摆几张小签
const TELL_GAP := 18.0     ## 两张小纸条至少隔几秒
const TELL_OLD := 50.0
const KEY := Vector2(250, 104)
const ENTRY := Vector2(236, 104)
const BOTTOM := 36.0
const GAP := 18.0
const SIDE := 32.0
const ART_H := 340.0
const PAIR_W := 760.0        ## 从前和如今两张照片并排的那张卡多宽
const LEVEL_SECS := 6.5
const MADE_SECS := 6.0
const STEP_SECS := 9.0
const FEW := 8             ## 挑的那页先摆几种做法：两排，底下的按钮不用翻
const STUCK_SECS := 40.0
const HEAD_R := 0.20       ## 脑袋连头发多大（米，照 stage3d.FIG_SCALE 放大过的）
const SAY_AFTER := 1.7    ## 飘的数字先走，话后冒，别叠在一处

var m: Node                        ## main.gd
var state: Dictionary = {}          ## WORLD 的 free。{} 是没停下来
var mine: Dictionary = {}          ## 我的爱好 id -> [几级, 几成, 压着没有]
var theirs: Dictionary = {}
var known := false                 ## 服务器认得 51

var entry: Bits.Key
var strip: Bits.Strip
var making: Bits.Making
var later: Bits.Making             ## 等着日子的那样：「明年：头一朵茉莉」
var stop_key: Bits.Key
var swap_key: Bits.Key
var go_key: Bits.Key
var speeds: Bits.Speeds
var ask_box: HBoxContainer

var parts: Array = []              ## 口子，照 PARTS 的先后
var notes: Array = []              ## 它们的小签（Bits.Making）
var _sum: Dictionary = {}          ## 往前过那一下服务器给的：停了几天、各样练到哪儿
var _byed := false
var _page := ""                    ## 挑的那页停在哪个口子的签上，"" 是挑爱好
var _line := ""                    ## 翻到了哪条线、哪一样的做法；"" 是头一页，全摆着
var _pick := ""
var _last: Array = []              ## 上回做的 [爱好, 做法]：停下来以后「接着弹」
var _with := false                 ## 叫上 TA
var _k := {}                       ## role -> 看到第几轮了
var _min := 0.0                    ## 这一轮过了几分钟（自己接着往下数）
var _bar := 0.0
var _bar_of := ""
var _hot := 0.0
var _say := {}                     ## role -> { text, until }
var _step := ""
var _step_until := 0.0
var _visit := -1
var _lv_was := {}
var _why := ""
var _ask_sig := ""
var _ask_fresh := 0                ## 刚摆上底边那一格，还差几帧才排好
var _answered := ""  # 刚答过的那一件，等服务器撤掉
var _all := false                  ## 挑的那页：全摆出来了
var first := First.new()           ## 头一回玩：什么时候露什么
var _stuck := ""                   ## 正卡在哪样、几级跟前，还没挑怎么过
var _stuck_until := 0.0
var _call: Dictionary = {}         ## TA 叫我一起：{ id, way, until }
var _queue: Array = []             ## 等着落下来的横幅、小卡
var _shown: Control = null
var _low_at := INF                 ## 贴着底边升上来的那张（升级、停了几天）从什么时候起跟着底下走：来了问话、按钮回来了就往上让
var _t := 0.0
var _was_on := false
var camera: Control
var _tells: Array = []              ## 等着落下来的小纸条 [写什么, 响哪一声, 什么时候来的]
var _tell_at := 0.0
var _sent := -10.0                  ## 上回点了什么：点出来的回话不排队
var _told := false                 ## 头一回停下来说一声岁数不走
var _going := -1                   ## 在城里按了「接着过」，还差把这一段也定下来：按的时候是第几天，-1 是没有
var _gone := false                 ## 岁数已经接着走了


func _init(main: Node) -> void:
	m = main
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	strip = Bits.Strip.new()
	add_child(strip)
	making = Bits.Making.new()
	add_child(making)
	later = Bits.Making.new()
	add_child(later)
	entry = Bits.Key.new("paper", open)
	add_child(entry)
	stop_key = Bits.Key.new("paper", _on_stop)
	add_child(stop_key)
	swap_key = Bits.Key.new("paper", open)
	add_child(swap_key)
	go_key = Bits.Key.new("paper", _on_go)
	add_child(go_key)
	speeds = Bits.Speeds.new()
	speeds.picked.connect(func(v: int): _send({"spd": v}))
	add_child(speeds)
	ask_box = HBoxContainer.new()
	ask_box.add_theme_constant_override("separation", 16)
	add_child(ask_box)
	for i in NOTES:
		notes.append(Bits.Making.new())
		add_child(notes[i])
	for c in [strip, making, later, entry, stop_key, swap_key, go_key, speeds, ask_box] + notes:
		c.visible = false
	camera = RoamPhoto.new(m)
	add_child(camera)
	for k in PARTS:
		var p: RefCounted = load("res://scripts/pursuit/parts/%s.gd" % k).new()
		p.ui = self
		p.key = k
		parts.append(p)
		p.setup()


func part(k: String) -> RefCounted:
	return parts[PARTS.find(k)] if k in PARTS else null


func reset() -> void:
	for p in parts:
		p.now = {}
	_page = ""
	state = {}
	mine = {}
	theirs = {}
	known = false
	_k = {}
	_say = {}
	_lv_was = {}
	_last = []
	_call = {}
	_queue = []
	_tells = []
	_ask_sig = ""
	_was_on = false
	_going = -1
	_visit = -1
	if is_instance_valid(_shown):
		_shown.queue_free()
	_shown = null
	for c in [strip, making, later, entry, stop_key, swap_key, go_key, speeds, ask_box] + notes:
		c.visible = false


# ---------- 问它的 ----------

## 岁数停着没有
func on() -> bool:
	return state.has("day")


## 我手上正做着（或者睡了）：人由服务器领着，我不报位置
func leads() -> bool:
	return on() and (not _me().is_empty() or bool(state.get("night", false)))


func minute() -> float:
	return float(state.get("min", 720))


## 头顶上那行字写做法的名字，别写借来的那件动作的（WORLD 的 act 是 way.like）
func labels() -> Dictionary:
	var out := {}
	for r in T.dict(state.get("who")):
		if str(state.who[r].get("st", "")) in ["do", "hear", "err"]:
			out[r] = T.doing(m.content, state.who[r])
	return out


func bar_at() -> Vector2:
	return strip.position + strip.bar_rect().position + Vector2(strip.bar_rect().size.x * _bar, 10.0)


func _me() -> Dictionary:
	return T.dict(T.dict(state.get("who")).get(str(m.my_role)))


func _ta() -> Dictionary:
	return T.dict(T.dict(state.get("who")).get(_other()))


func _other() -> String:
	return "mei" if str(m.my_role) == "qing" else "qing"


func _name() -> String:
	return str(m.names.get(_other(), "TA"))


func _color() -> Color:
	return P.role_color(str(m.my_role))


func _age() -> int:
	return int(m.world.age) if m.world != null else 0


func _flags() -> Array:
	return T.list(T.dict(T.dict(m.life.get("persons")).get(str(m.my_role))).get("flags")) if m.life is Dictionary else []


func _ta_here() -> bool:
	return T.dict(m.last_world.get("actors")).get(_other()) != null and not m.partner_gone(T.dict(m.last_world.get("actors")), m.my_role, _other())


## 第几级怎么叫。工作挑过路的，八级往上各叫各的（parts/work.gd）
func _rank(h: Dictionary, lv: int) -> String:
	var w := part("work")
	return w.rank(str(h.get("id", "")), lv, w.mine()) if str(h.get("line", "")) == "work" and lv > 0 else T.rank(h, lv)


func _hobbies() -> Array:
	return T.hobbies(m.content).filter(func(h): return T.shown(h, _age(), _flags()))


## 快照里只给我看的那几份
func on_life(life: Dictionary) -> void:
	for p in parts:
		var mine := T.dict(life.get("part_" + p.key))
		if not mine.is_empty():
			p.on_sight(mine)


## 口子发东西走这儿
func send(body: Dictionary) -> void:
	_send(body)


func _send(body: Dictionary) -> void:
	if not body.has("here"):
		_sent = _t
	if m.net != null:
		m.net.pursuit(body)


## 底下那张小纸条，几个口子都从这儿说：停下来的日子里一张一张来，隔 TELL_GAP 秒；等过了 TELL_OLD 秒的不说了。
## 自己刚点出来的回话马上说
func tell(text: String, cue := "") -> void:
	if not on() or _t - _sent < 3.0:
		_tell_now(text, cue)
	else:
		_tells.append([text, cue, _t])


func _tell_now(text: String, cue: String) -> void:
	_tell_at = _t + TELL_GAP
	m._toast(text)
	if cue != "":
		m.juice.cue(cue, -8.0)


func _tell_next() -> void:
	_tells = _tells.filter(func(x: Array) -> bool: return _t - float(x[2]) < TELL_OLD)
	if _tells.is_empty() or _t < _tell_at or m.modal.visible or m.screen.visible or m.fx.is_busy():
		return
	var one: Array = _tells.pop_front()
	_tell_now(str(one[0]), str(one[1]))


# ---------- 服务器来的 ----------

## 停着的时候，街上的钟、灯、人都照这边的钟走。改的是拷贝，WORLD 本来写的是冻着的那一天
func bend(data: Dictionary) -> Dictionary:
	var f := T.dict(data.get("free"))
	if not f.has("day"):
		return data
	var out := data.duplicate()
	out["minute"] = float(f.get("min", 720))
	if m.world != null:
		out["slot"] = m.world.slot_at(float(out.minute))
	out["playing"] = false
	return out


func on_world(data: Dictionary) -> void:
	known = data.has("free")
	var was_day := int(state.get("day", 0))
	state = T.dict(data.get("free"))
	var p := T.dict(data.get("pursuit"))
	mine = T.dict(p.get(str(m.my_role)))
	first.meet(mine, int(m.life.get("life", 1)) if m.life is Dictionary else 1)
	theirs = T.dict(p.get(_other()))
	if on() and not _was_on:
		_enter()
	elif not on() and _was_on:
		_leave()
	elif on() and int(state.day) > was_day and was_day > 0:
		m.juice.cue("page", -8.0)
	_was_on = on()
	if m.world != null:
		m.world.doing_names = labels()
		m.world.free_now = state
		m.world.pursuit = p
		m.world.bar_says = str(m.my_role) if on() else ""
	var me := _me()
	if not me.is_empty():
		if str(me.st) != "hear":
			_last = [str(me.id), T.MIX if bool(me.get("mix", false)) else str(me.way)]
		if str(me.st) == "do":
			_min = maxf(_min, float(me.get("m", 0))) if int(me.get("k", 0)) == int(_k.get(m.my_role, -1)) else float(me.get("m", 0))
	for r in T.dict(state.get("who")):
		_hear_round(str(r), state.who[r], T.dict(T.dict(data.get("fine")).get(r)))
	_hear_visit()
	_hear_why()
	_hear_levels()
	_asks()
	for q in parts:
		var got := T.dict(data.get("part_" + q.key))
		if got != q.now:
			var was: Dictionary = q.now
			q.now = got
			q.on_state(was)


func _enter() -> void:
	_k = {}
	_visit = int(T.dict(state.get("visit")).get("n", 0))
	for r in T.dict(state.get("who")):
		_k[r] = int(state.who[r].get("k", 0))  # 刚进来：以前那几轮别再飘一遍
	if not _told:
		_told = true
		m._toast("做多久都行，岁数停在这儿等你。想往下过，按左下角" if m.world != null and m.world.free_walk else "岁数停在这儿了。做多久都行，想接着往前过，按左下角")


func _leave() -> void:
	_say = {}
	_step = ""
	_call = {}
	_queue = []
	_tells = []
	if is_instance_valid(_shown):
		_shown.queue_free()
	_shown = null
	_bye()


## 接着往前过：停了几天、练到哪儿了、还惦记着什么，摆几秒自己收
func _bye() -> void:
	if _sum.is_empty() or on():
		return
	var rows: Array = []
	for r in T.list(_sum.get("rows")):
		var up := "%d 级" % int(r[4]) if int(r[4]) <= int(r[3]) else ("从头练到 %d 级" % int(r[4]) if int(r[3]) == 0 else "%d 级到 %d 级" % [int(r[3]), int(r[4])])
		rows.append([str(T.hobby(m.content, str(r[0])).get("name", "")), up + ("，做成 %d 样" % int(r[2]) if int(r[2]) > 0 else "")])
	var near: Variant = part("aims").mine().get("years")
	var life: Variant = part("aims").mine().get("life")
	var aim := "%s，%d%%" % [str(near[1]), int(near[2])] if near is Array else ""
	if life is Array and int(life[3]) < 0 and str(life[4]) != "":  # 按岁数算的：往前过才有下一格，正是这会儿该提的
		aim = "%s，数到 %s 了" % [str(life[1]), str(life[4])]
	drop(Bits.Bye.new(_color(), int(_sum.get("days", 1)), rows, aim), 8.0)
	_sum = {}


## 关了游戏又回来：手上那样自己练到哪儿了
func _away(d: Dictionary) -> void:
	var a := int(d.get("lv0", 0))
	var b := int(d.get("lv", 0))
	var row := [str(T.hobby(m.content, str(d.get("id", ""))).get("name", "")), "%d 级到 %d 级" % [a, b] if b > a and a > 0 else ("从头练到 %d 级" % b if b > a else "%d 级，又练了 %d 轮" % [b, int(d.get("n", 0))])]
	drop(Bits.Away.new(_color(), int(d.get("hours", 0)), row, T.list(d.get("made")), int(d.get("more", 0))), 12.0)


## 头一回带着手上的活去一个地方：坐稳了自动留一张
func _snap_here(delta: float) -> void:
	var got: Dictionary = await camera.watch(delta, state, T.roam_name(m.content, str(state.get("roam", ""))))
	if not got.is_empty():
		drop(Bits.Print.new(_color(), got.img, str(got.name)), 7.0)


## 过了一轮：飘字、头上冒一句、升级、做成了东西
func _hear_round(role: String, d: Dictionary, fine: Dictionary) -> void:
	var k := int(d.get("k", 0))
	var seen := int(_k.get(role, 0))
	_k[role] = k
	if k == seen or not d.get("last") is Dictionary:
		return
	var last: Dictionary = d.last
	if str(last.get("say", "")) != "":
		var from := _t + SAY_AFTER
		_say[role] = {"text": str(last.say), "from": from, "until": from + Speech.seconds(str(last.say))}
	if role != str(m.my_role):
		return
	_min = float(d.get("m", 0))
	for what in first.count():
		_unveil(what)
	if not m.modal.visible:
		_hot = 1.0
		m.juice._pop_items(role, T.floats(last, fine), 0.0, true)
	if str(last.get("step", "")) != "":
		_step = str(last.step)
		_step_until = _t + STEP_SECS
	if last.get("lv") != null:
		_queue.append(["lv", {"id": str(d.id), "lv": int(last.lv), "rank": str(last.get("rank", "")), "over": str(T.dict(last.get("over")).get("text", "")), "open": T.list(last.get("open"))}])
	if last.get("ring") != null:
		_queue.append(["lv", {"id": str(d.id), "lv": T.TOP, "ring": int(last.ring), "rank": "", "over": "", "open": []}])
	if last.get("made") is Dictionary:
		_keep(last.made.get("work"))
		_queue.append(["made", {"id": str(d.id), "made": last.made}])
	if bool(last.get("full", false)) and not bool(_lv_was.get("full", false)):
		_lv_was["full"] = true
		tell("%d 岁能长的都长够了。再练是练手艺，明年又能长" % _age())
	elif not bool(last.get("full", false)):
		_lv_was["full"] = false


## 头一回露面的：跳出来一下。签在挑的那页上，下回打开就看见了
func _unveil(what: String) -> void:
	var c: Control = {"swap": swap_key, "speed": speeds, "aims": part("aims").board}.get(what)
	if c == null:
		return
	c.offset_transform_enabled = true
	c.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	c.offset_transform_scale = Vector2(0.6, 0.6)
	c.create_tween().tween_property(c, "offset_transform_scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	m.juice.cue("settle", -10.0)


## 刚做成的那件先记进手上这份人生：快照要等进出河畔里才来，票上数「做成几样」等不了
func _keep(w: Variant) -> void:
	if not w is Dictionary or not m.life is Dictionary:
		return
	var all: Array = T.list(m.life.get("works")).duplicate()
	if all.any(func(x): return x is Dictionary and int(x.get("id", -1)) == int(w.id)):
		return
	all.append(w)
	m.life["works"] = all


func _hear_visit() -> void:
	var v := T.dict(state.get("visit"))
	if v.is_empty() or int(v.n) == _visit:
		return
	_visit = int(v.n)
	if str(v.get("role", m.my_role)) == str(m.my_role):  # 有人来问、答完的那一句，只给答的人看
		tell(str(v.text))


func _hear_why() -> void:
	var w := str(T.dict(state.get("why")).get(str(m.my_role), ""))
	if w != "" and w != _why:
		m._toast(w)
	_why = w


## 平常日子里做着做着也升级（counts）：一行字带过
func _hear_levels() -> void:
	for id in mine:
		var lv := T.level(mine, id)
		var was: Variant = _lv_was.get(id)
		_lv_was[id] = lv
		if was == null or lv <= int(was) or on():
			continue
		m._toast("%s %d 级了，%s" % [str(T.hobby(m.content, id).get("name", "")), lv, _rank(T.hobby(m.content, id), lv)])


## 长卷来了一条：TA 练到了几级、做成了什么；收场那一句两个人都看
func on_entry(e: Dictionary) -> void:
	var p := T.dict(e.get("pursuit"))
	if bool(e.get("quiet", false)):
		return  # 屏幕上已经另外演过了（两个人起的名字、拆开的那样），长卷里留着就行
	if p.is_empty() and e.has("free") and _byed:
		_byed = false  # 那张单子上都写着了
	elif p.is_empty():
		m._toast(str(e.get("text", "")))
	elif str(p.get("role", "")) != str(m.my_role):
		tell("%s：%s" % [_name(), str(e.get("text", ""))])


func on_msg(data: Dictionary) -> void:
	if data.has("part"):
		if part(str(data.part)) != null:
			part(str(data.part)).on_reply(T.dict(data.get("reply")))
		return
	if data.has("away"):
		_away(T.dict(data.away))
		return
	if data.has("done"):
		_sum = T.dict(data.done)
		_byed = true
		_bye()
		return
	if str(data.get("ask", "")) in ["duo", "near"] and str(data.get("by", "")) != str(m.my_role):
		_call = {"near": str(data.ask) == "near", "id": str(data.get("id", "")), "way": str(data.get("way", "")), "until": _t + 25.0}
		m.juice.cue("bell_duet", -4.0)
		_ask_sig = ""
		_asks()


# ---------- 两个人商量 ----------

func _asks() -> void:
	var a := T.dict(state.get("ask"))
	if not _call.is_empty() and (_t > float(_call.until) or _called_off()):
		_call = {}
	# 坎（wall.ts）：不点也会过去，问一阵子就收，别一直占着底边
	var wall := T.dict(_me().get("wall")) if on() else {}
	var stuck := "" if wall.is_empty() or wall.has("how") else "%s%d" % [_me().id, int(wall.lv)]
	if stuck != _stuck:
		_stuck = stuck
		_stuck_until = _t + STUCK_SECS
		if stuck != "":
			m.juice.cue("page", -8.0)
	var asking := stuck != "" and _t < _stuck_until
	# 有人来问一句（free_ask.ts）：服务器自己数着，过了时候就撤。坎还问着就先让坎
	var knock := T.dict(state.get("knock")) if on() and not asking else {}
	var asked := knock.has("from") and str(knock.from) == str(m.my_role)  # 我点了「听 TA 的」：等着，看 TA 怎么说
	if not asked and (str(knock.get("role", "")) != str(m.my_role) or str(knock.get("id", "")) == _answered):
		knock = {}
	if T.dict(state.get("knock")).is_empty():
		_answered = ""
	var sig := "%s|%s|%s|%s|%s" % [a, _call.get("id", ""), on(), asking, "%s%s" % [knock.get("id", ""), asked]]
	if sig == _ask_sig:
		return
	_ask_sig = sig
	for c in ask_box.get_children():
		ask_box.remove_child(c)
		c.queue_free()
	var line := ""
	var keys: Array = []
	if not _call.is_empty():
		var h := T.hobby(m.content, str(_call.id))
		line = "%s在%s，叫你一起" % [_name(), str(h.get("name", ""))]
		if bool(_call.near):
			line = T.calling(_name(), T.way(h, str(_call.way)))
		keys = [["过去", func(): _go_near()], ["这会儿不了", func(): _call = {}; _asks()]] if bool(_call.near) else [["坐下一起", func(): _join()], ["这会儿不了", func(): _call = {}; _asks()]]
	elif not a.is_empty():
		var left := int(a.get("left", 0))
		var when := "再过 %d 天就走" % left if left > 0 else "今晚就走"
		if str(a.get("by", "")) == str(m.my_role):
			line = "跟%s说了，%s" % [_name(), when]
			keys = [["不急着走", func(): _send({"go": false})]]
		else:
			line = "%s想接着往前过，%s" % [_name(), when]
			keys = [["现在就走", func(): _send({"go": true})]]
			if int(a.get("more", 0)) > 0:
				keys.push_front(["再待三天", func(): _send({"stay": true})])
	elif asking:
		line = str(wall.get("text", ""))
		var fee := int(wall.get("fee", 0))
		var who := "问问%s" % _name() if bool(wall.get("ta", false)) else ("找人教 · 花 " + Money.text(fee) if fee > 0 else "找大人问")
		keys = [["再磨磨", func(): _pass_wall("grind")], [who, func(): _pass_wall("ask")], ["搁两天", func(): _pass_wall("leave")]]
	elif asked:
		line = "问了%s，看 TA 怎么说" % _name()
	elif not knock.is_empty():
		m.juice.cue("page", -8.0)
		line = str(knock.get("text", ""))
		var opts := T.list(knock.get("options"))
		if opts.size() > 2:
			line = _halve(line)
		for i in opts.size():
			keys.append([str(opts[i]), _answer.bind(str(knock.id), i)])
	ask_box.visible = line != ""
	if line == "":
		return
	ask_box.modulate.a = 0.0  # 头一帧字还没排版，量出来是一竖条的高：排好了再露出来
	_ask_fresh = 2
	var card := Kit.card(_color() if (asking or not knock.is_empty()) and _call.is_empty() and a.is_empty() else P.role_color(_other()), 22.0, false, 5.0)
	ask_box.add_child(card)
	var l := Kit.label(card, line, P.FS_LABEL, P.INK)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	for k in keys:
		var b := Kit.button(ask_box, str(k[0]), k[1])
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


## 三个按钮的一排，话长了就在离正中最近的标点后头折一折，不然压到刘海上
static func _halve(t: String) -> String:
	if t.length() <= 20 or t.contains("\n"):
		return t
	var at := -1
	for i in range(5, t.length() - 5):
		if t[i] in "，。？！：；" and (at < 0 or absi(i * 2 - t.length()) < absi(at * 2 - t.length())):
			at = i
	return t if at < 0 else t.substr(0, at + 1) + "\n" + t.substr(at + 1)


## 叫我的那件事过去了：我已经坐下了，或者 TA 换了一样
func _called_off() -> bool:
	if bool(_call.near):
		return str(_me().get("st", "")) == "hear" or (not _ta().is_empty() and str(_ta().get("way", "")) != str(_call.way))
	return str(_me().get("id", "")) == str(_call.id)


func _go_near() -> void:
	_call = {}
	_send({"near": true})
	_asks()


func _answer(id: String, i: int) -> void:
	_answered = id
	_send({"pick": i})
	_asks()


func _pass_wall(how: String) -> void:
	_send({"wall": how})
	_stuck_until = 0.0
	_asks()
	if how == "leave":
		m._toast("搁两天再来，先做点别的")
		open()


## TA 叫我：我会的那种做法里最高的一种坐下；TA 那种我做得了就一样
func _join() -> void:
	var h := T.hobby(m.content, str(_call.get("id", "")))
	var lv := T.level(mine, str(h.get("id", "")))
	var pick := ""
	for row in T.ways(h, lv, _age(), _flags()):
		if row[1] == "" and (pick == "" or str(row[0].id) == str(_call.way)):
			pick = str(row[0].id)
	_call = {}
	if pick == "":
		m._toast("这样我还做不来")
	else:
		_send({"do": str(h.id), "way": pick, "duo": true})
	_asks()


# ---------- 按钮 ----------

func _on_stop() -> void:
	if not _me().is_empty():
		_send({"stop": true})
	elif not _last.is_empty():
		_send({"do": _last[0], "way": _last[1]})
	else:
		open()


func _on_go() -> void:
	m.juice.cue("page", -6.0)
	if not on():  # 在城里只有这一颗：岁数走着的时候，它就是「这一段就这么过」
		m.dock.on_slot_pressed()
		return
	if m.world != null and m.world.free_walk:
		_going = int(m.life.get("turn", 0))
		_gone = false
	_send({"go": true})


## 在城里按一下「接着过」，日子就真往下走：岁数接上以后，这一段也替人定了。这一段该上学上班、还赶得上的不替，留给人自己去
func _carry() -> void:
	if _going < 0:
		return
	if on():
		if _gone or not T.dict(state.get("ask")).is_empty() and str(state.ask.get("by", "")) != str(m.my_role):
			_going = -1
		return
	_gone = true
	if _going != int(m.life.get("turn", 0)) or m.focus.auto() or _duty(int(m.last_world.get("slot", 0))) != "":
		_going = -1
	elif can_pass() and float(m.last_world.get("minute", 0)) < float(m.world.SLOTS[int(m.last_world.get("slot", 0))][1]):  # 钟已经过了的那几段服务器自己翻过去
		_going = -1
		m.dock.on_slot_pressed()


## 在城里、这一段等着我拿主意
func can_pass() -> bool:
	return m.world.free_walk and not on() and not m.offline_preview and Unveil.of(m) == Unveil.ALL and not m.after.on \
		and not m.cinema.hiding() and not m.aside.showing() and not m.modal.visible and not m.screen.visible and not m.focus.auto() \
		and m.world.me() != null and m.world.me().visible and m.dock.slot_state() == "open"


## 第 i 段该去上的学、上的班，没有、或者这一段还不用去是空的
func _duty(i: int) -> String:
	var d: Dictionary = m.world.my_duty()
	return str(d.get("label", "")).get_slice("，", 0) if T.list(d.get("slots")).any(func(k: Variant) -> bool: return int(k) == i) else ""


## 城里那颗「接着过」底下那行：按下去到什么时候
func _next() -> String:
	var at := minute() if on() else float(m.last_world.get("minute", 390))
	if on() and int(state.day) > 1:
		return "%d 岁的日子还在等你" % _age()
	var i: int = m.world.slot_at(at)
	var to := "到明天" if i >= m.world.SLOTS.size() - 1 else "到" + str(m.world.SLOTS[i + 1][2])
	var duty := _duty(i)
	if on():
		return duty + "还赶得上" if duty != "" else to
	if m.focus.lent():
		return "交给它去过"
	var due: String = m.dock.pass_note()
	return due if due != "" else ("不%s，%s" % [duty, to] if duty != "" else to)


## 入口摆不摆：在河畔里、认得 51、这个岁数有得挑、眼前没有别的事
func _entry_ok() -> bool:
	var list := _hobbies()
	return known and not on() and not m.offline_preview and Unveil.of(m) == Unveil.ALL and not m.after.on \
		and not m.cinema.hiding() and not m.aside.showing() and not m.banner.visible and (list.size() > 1 or list.any(func(h): return mine.has(str(h.id))))


func _process(delta: float) -> void:
	_t += delta
	if m.world == null or not m.hud.visible:
		return
	for q in parts:
		q.tick(delta)
	var clear: bool = not m.modal.visible and not m.screen.visible
	entry.visible = clear and _entry_ok()
	var live := on() and clear
	if live and state.has("roam"):
		_snap_here(delta)
	var town: bool = m.world.free_walk      # 能走的城里，做什么、停不停都在东西跟前点（walk/deeds/），这边只留「接着往前过」
	_carry()
	go_key.visible = live or can_pass()
	for c in [strip, stop_key, swap_key, speeds]:
		c.visible = live and not town
	swap_key.visible = swap_key.visible and first.open("swap")
	speeds.visible = speeds.visible and first.open("speed")
	ask_box.visible = clear and ask_box.get_child_count() > 0
	if entry.visible:
		_lay_entry()
	if ask_box.visible:
		_ask_fresh = maxi(0, _ask_fresh - 1)
		ask_box.modulate.a = 1.0 if _ask_fresh == 0 else 0.0
		ask_box.reset_size()  # 刚加进去那一下字还没排版，量出来是一竖条的高
		ask_box.position = Vector2((size.x - ask_box.size.x) / 2.0, size.y - BOTTOM - KEY.y - ask_box.size.y - 34.0)
		if speeds.visible and ask_box.position.x + ask_box.size.x > speeds.position.x - 16.0:
			ask_box.position.y = speeds.position.y - ask_box.size.y - 16.0  # 话长的压到快慢那一排了，往上让
		if (not _call.is_empty() and _t > float(_call.until)) or (_stuck != "" and _stuck_until > 0.0 and _t > _stuck_until):
			_stuck_until = 0.0
			_asks()
	if is_instance_valid(_shown) and _t > _low_at:
		_shown.position = _shown.position.lerp(_low_mid(_shown.size), minf(1.0, delta * 14.0))
	if live:
		_lay(delta)
	if go_key.visible and town:
		_lay_go()
	if not live or town:
		for c in [making, later] + notes:
			c.visible = false
	_tell_next()
	_drop_next()
	queue_redraw()


func _lay_entry() -> void:
	var inset := Kit.safe_sides(self)
	entry.size = ENTRY
	entry.position = Vector2(SIDE + inset.x + (KEY.x + 40.0 + GAP if m.world.free_walk else 0.0), size.y - BOTTOM - ENTRY.y)  # 城里左下角是「接着过」，它让到旁边
	var want := str(state.get("want", ""))
	if want == str(m.my_role):
		entry.put("想做点什么", "手上这件完了就去", _color(), "paper")
	else:
		entry.put("想做点什么", _tempt(), _color(), "paper")


## 哪样都还没练到一级。上班那行自己会攒一点，不算碰过
func green() -> bool:
	return not _hobbies().any(func(h): return T.level(mine, str(h.id)) > 0)


## 入口底下那行：练过的写自己最拿手的那样；没碰过的写两三样这个岁数做得了的，别写空话
func _tempt() -> String:
	var list := _hobbies()
	if not green():
		var top := T.hobby(m.content, _best(list))
		return "%s %d 级" % [str(top.name), T.level(mine, str(top.id))]
	var names: Array = Shelf.cards(self).slice(0, 3).map(func(c): return str(c[0].name))
	return "、".join(PackedStringArray(names))


## 「接着往前过」底下那行：本事今年长满了，说一声往前走又有得长
func _ahead() -> String:
	return "本事长满了，往前又能长" if bool(T.dict(_me().get("last")).get("full", false)) else "%d 岁的日子还在等你" % _age()


func _lay(delta: float) -> void:
	var inset := Kit.safe_sides(self)
	var r: Rect2 = m.hud.strip_rect()
	strip.position = r.position
	strip.size = r.size
	var me := _me()
	var id := str(me.get("id", _last[0] if not _last.is_empty() else ""))
	var h := T.hobby(m.content, id)
	var w := T.way(h, str(me.get("way", "")))
	var row := T.row(mine, id)
	if str(me.get("st", "")) == "do" and not bool(state.get("night", false)):
		_min = minf(60.0, _min + delta * float(state.get("spd", 3)))
	var target := T.bar(m.content, row, _min if not me.is_empty() else 0.0, T.gain_of(m.content, w, T.dict(me.get("last"))))
	var of := "%s%d.%d" % [id, int(row[0]), int(row[3]) if row.size() > 3 else 0]
	if of != _bar_of:
		_bar_of = of
		_bar = target if not me.is_empty() else float(row[1]) / 100.0
	_bar = maxf(_bar, target) if not me.is_empty() else maxf(_bar, 0.0)  # 只往前爬：服务器的几成是往下取整的
	_hot = maxf(0.0, _hot - delta * 0.9)
	strip.color = _color()
	strip.head = str(h.get("name", "挑一样"))
	strip.doing = T.doing(m.content, me) if not me.is_empty() else ("停着手" if id != "" else "")
	strip.lv = int(row[0])
	strip.rank = _rank(h, int(row[0])) if not h.is_empty() else ""
	if row.size() > 3 and int(row[3]) > 0:
		var called: String = part("master").style()
		strip.rank = "功夫第 %d 层" % int(row[3]) if called == "" else "%s，%d 层功夫" % [called, int(row[3])]
	strip.sub = "右下角挑" if h.is_empty() else (T.grown(m.content, _age()) if int(row[2]) == 1 else T.pct_text(row))
	if str(me.get("st", "")) == "do":  # 正做着：离下一级还要几分钟；叫法和「下一级会什么」轮着写
		var left := T.eta(m.content, row, _min, T.gain_of(m.content, w, T.dict(me.get("last"))), int(state.get("spd", 3)))
		if left != "":
			strip.sub = "%s，%s" % [T.next_name(row), left]
		var next := T.next_open(h, int(row[0]), _age(), _flags())
		if not next.is_empty() and fmod(_t, 14.0) > 7.0:
			strip.rank = "%d 级会：%s" % [int(next[0]), str(next[1][0])]
	var wall := T.dict(me.get("wall"))
	if not wall.is_empty():
		strip.sub = "卡住了，再有 %d 轮" % int(wall.get("left", 1))
	strip.k = _bar
	strip.hot = _hot
	var hurt := T.list(me.get("hurt"))
	strip.tag = "%s伤着，再养 %d 轮" % hurt if hurt.size() == 2 else ("灵感来了" if int(me.get("spark", 0)) > 0 else "")
	strip.tag_bad = hurt.size() == 2
	var vs := T.list(me.get("vs"))
	strip.tail = "和%s %d 比 %d" % [_name(), int(vs[0]), int(vs[1])] if vs.size() == 2 else "第 %d 天" % int(state.get("day", 1)) + ("，" + T.roam_name(m.content, str(state.roam)) if state.has("roam") else "")
	strip.idle = me.is_empty()
	strip.t = _t
	strip.queue_redraw()
	# 手上那样东西
	var mk: Variant = me.get("make")
	making.visible = mk is Array and mk.size() >= 2
	if making.visible:
		making.color = _color()
		making.title = "手上 · " + str(mk[0])
		making.pct = int(mk[1])
		making.step = _step if _t < _step_until else ""
	# 一排小签：手上那样在前，口子的跟在后头，摆不下的不摆
	var at: Vector2 = m.hud.tags_at() + Vector2(m.hud.lead_w(true), 0)
	if making.visible:
		making.position = at
		making.size = Vector2(making.want_w(r.end.x - at.x), Bits.Making.H)
		making.queue_redraw()
		at.x = making.position.x + making.size.x + 12.0
	# 种下去、泡上、封着的那样：往前过几年才等得到
	var due := T.waiting(T.list(me.get("wait")))
	later.visible = false
	if due != "":
		later.color = _color()
		later.title = due
		later.pct = -1
		var wide := later.want_w(INF)
		if wide <= r.end.x - at.x:
			later.visible = true
			later.position = at
			later.size = Vector2(wide, Bits.Making.H)
			later.queue_redraw()
			at.x += wide + 12.0
	var i := 0
	for n in notes:
		n.visible = false
	for q in parts:
		var say: Dictionary = q.note() if first.open("slips") else {}
		if say.is_empty() or i >= notes.size():
			continue
		var n: Bits.Making = notes[i]
		n.color = _color()
		n.title = str(say.get("title", ""))
		n.pct = int(say.get("pct", -1))
		n.step = str(say.get("step", ""))
		if n.want_w(INF) > r.end.x - at.x:  # 摆不下：先去掉后头那句，再换短的叫法
			n.step = ""
		if n.want_w(INF) > r.end.x - at.x:
			n.title = str(say.get("short", n.title))
		if n.want_w(INF) > r.end.x - at.x:
			continue
		n.visible = true
		n.position = at
		n.size = Vector2(n.want_w(INF), Bits.Making.H)
		n.queue_redraw()
		at.x += n.size.x + 12.0
		i += 1
	# 右下角三颗、上头快慢
	var right := size.x - SIDE - inset.y
	var y := size.y - BOTTOM - KEY.y
	var idle := me.is_empty()
	stop_key.size = Vector2(KEY.x + 40.0, KEY.y)
	stop_key.position = Vector2(right - stop_key.size.x, y)
	if not idle:
		stop_key.put("停下", "手上这样先放一放", _color(), "paper")
	elif not _last.is_empty():
		stop_key.put("接着做", strip.head, _color(), "primary")
	else:
		stop_key.put("挑一样", "", _color(), "primary")
	swap_key.size = KEY
	swap_key.position = Vector2(stop_key.position.x - GAP - KEY.x, y)
	swap_key.put("换一样", "手上的会留着", _color(), "paper")
	if not m.world.free_walk:
		_lay_go()
	speeds.position = Vector2(right - speeds.size.x, y - GAP - speeds.size.y)
	if speeds.now != int(state.get("spd", 3)) or speeds.color != _color():
		speeds.now = int(state.get("spd", 3))
		speeds.color = _color()
		speeds.queue_redraw()


## 左下角那颗。在城里从头到尾只有它管日子往不往下走，停着、走着都在这一处、叫这一个名
func _lay_go() -> void:
	var inset := Kit.safe_sides(self)
	go_key.size = Vector2(KEY.x + 40.0, KEY.y)
	go_key.position = Vector2(SIDE + inset.x, size.y - BOTTOM - KEY.y)
	var waiting := str(T.dict(state.get("ask")).get("by", "")) == str(m.my_role)
	var town: bool = m.world.free_walk
	go_key.put("接着过" if town else "接着往前过", "在等%s" % _name() if waiting else (_next() if town else _ahead()), _color(), "paper")
	go_key.disabled = waiting


## 头上冒的那句。隔着图的不画
func _draw() -> void:
	if not on() or m.world == null or m.modal.visible or m.screen.visible or bool(state.get("night", false)):
		return
	var view := Rect2(Vector2(0, m.hud.strip_rect().end.y + 60.0), size - Vector2(0, m.hud.strip_rect().end.y + 60.0 + KEY.y + BOTTOM))
	for r in _say:
		if _t < float(_say[r].from) or _t > float(_say[r].until):
			continue
		var at: Variant = m.juice._head(r)
		if not at is Vector2 or at.x < 0.0 or at.x > size.x:
			continue
		var mate: Variant = m.juice._head(_other() if r == str(m.my_role) else str(m.my_role))
		var dx := 0.0
		if mate is Vector2 and absf(mate.x - at.x) < 460.0:
			dx = -120.0 if at.x <= mate.x else 120.0
		var text := str(_say[r].text)
		var need := Speech.size_of(P.font(), text)
		var face := _face(r)
		if face.size.x > 0.0 and face.position.y - 10.0 - Speech.TAIL - need.y >= view.position.y + Speech.MARGIN:
			at = Vector2(face.get_center().x, face.position.y - 10.0)  # 坐着的：头上有地方，就挨着头顶
		elif face.size.x > 0.0:
			# 站着的大人头顶挨着顶上那几条，照旧摆就盖住脸：挪到脸旁边，背着 TA 的那一侧
			var left: bool = mate is Vector2 and at.x <= mate.x
			var side := beside(face, need, view, left, m.hud.strip_rect(), left_low(), m.hud.right_slot_top() + 80.0)
			Speech.draw(self, P.font(), text, side[0], side[1], P.role_color(r), Vector2.LEFT if left else Vector2.RIGHT)
			continue
		else:
			at += Vector2(dx, -34.0)
		Speech.draw(self, P.font(), text, at.round(), view, P.role_color(r))


## 脸在屏幕哪儿（问 3D 里那个人的头骨，坐着站着都准）；没有 3D 的机器上是空的
func _face(role: String) -> Rect2:
	var st: Variant = m.world.stage3d
	if st == null or not st.active() or not st.figures.has(role) or not st.figures[role].visible:
		return Rect2()
	var mid: Vector3 = Director.head_of(st.figures[role])
	var k := size / Vector2(st.vp.size)
	var c: Vector2 = st.cam.unproject_position(mid) * k
	var up: Vector2 = st.cam.unproject_position(mid + Vector3.UP * HEAD_R) * k
	var half := c.distance_to(up)
	return Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0)


## 话摆在脸旁边：[尖儿指哪一点, 能摆的地方]。要是会压着角上的牌子（left_card、right_card 是它们的下沿），就降到牌子底下去
static func beside(face: Rect2, need: Vector2, view: Rect2, left: bool, strip: Rect2, left_card: float, right_card: float) -> Array:
	var at := Vector2(face.position.x - 6.0 if left else face.end.x + 6.0, face.get_center().y).round()
	var over := at.x - Speech.TAIL - need.x < strip.position.x if left else at.x + Speech.TAIL + need.x > strip.end.x
	var room := view
	if over:
		room.position.y = maxf(view.position.y, (left_card if left else right_card) - Speech.MARGIN + 8.0)
		room.size.y = view.end.y - room.position.y
	return [at, room]


# ---------- 升级、做成了 ----------

func _drop_next() -> void:
	if is_instance_valid(_shown) or _queue.is_empty() or m.modal.visible or m.screen.visible or m.fx.is_busy():
		return
	var it: Array = _queue.pop_front()
	if it[0] == "lv":
		_show_level(it[1])
	elif it[0] == "card":
		_rise(it[1], float(it[2]))
	else:
		_show_made(it[1])


## 口子要摆一张大点的卡（盼头成了、升职了、合做的成了）：排队，轮到了从底边升上来，secs 秒自己收。
## card 可以是现成的一张，也可以是造它的函数（轮到了才造）
func drop(card: Variant, secs := 5.0) -> void:
	_queue.append(["card", card, secs])


func _rise(it: Variant, secs: float) -> void:
	var card: Control = it.call() if it is Callable else it
	_shown = card
	_low_at = _t + 0.32
	add_child(card)
	var at := _low_mid(card.size)
	card.position = at + Vector2(0, 60)
	card.modulate.a = 0.0
	var tw := card.create_tween()
	tw.tween_property(card, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(card, "position", at, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	m.juice.cue("settle", -6.0)
	_go_away(card, secs)


## 贴着底边、左右两边按钮的正当中。底下摆着问话、或者已经接着往前过（「就这么过」那一排按钮回来了）：站到它们上头，别把按钮盖住
func _low_mid(s: Vector2) -> Vector2:
	var low := size.y - BOTTOM
	if ask_box.visible:
		low = ask_box.position.y - 12.0
	elif not on():
		low = minf(low, m.slot_btn.position.y - 16.0)
	var x: float = (go_key.position.x + go_key.size.x + swap_key.position.x - s.x) / 2.0
	var tip: Rect2 = m.toast.get_rect()  # 左下角那张小纸条正说着话：也站到它上头
	if m.toast.modulate.a > 0.0 and tip.intersects(Rect2(x, low - s.y, s.x, s.y)):
		low = tip.position.y - 12.0
	return Vector2(x, low - s.y)


## 左上角的牌子和它底下挂着的盼头，一共占到哪儿
func left_low() -> float:
	var b: Control = parts[0].board
	return maxf(m.hud.left_end(), b.position.y + b.size.y) if b != null and b.visible else m.hud.left_end()


func _show_level(d: Dictionary) -> void:
	var h := T.hobby(m.content, str(d.id))
	var b := Bits.LevelUp.new(_color(), str(h.get("name", "")), int(d.lv), str(d.rank), d.open, str(d.get("over", "")), int(d.get("ring", 0)))
	var trying := str(T.way(h, str(_me().get("way", ""))).get("name", "")) if bool(_me().get("mix", false)) else ""
	if d.open.has(trying):  # 轮着来的，这会儿已经往那儿去了
		b.trying = trying
	_shown = b
	_low_at = _t + 0.32
	add_child(b)
	# 贴着底边、左右两边按钮的正当中升上来，谁也不压：摆上头正好盖住两张脸
	var at := _low_mid(b.size)
	b.position = at + Vector2(0, 60)
	b.modulate.a = 0.0
	b.pressed.connect(func():
		var to := ""
		for w in T.list(h.get("ways")):
			if not d.open.is_empty() and str(w.name) == str(d.open[0]):
				to = str(w.id)
		if to != "" and on() and b.trying == "":
			_send({"do": str(d.id), "way": to})
		_go_away(b, 0.0))
	var tw := b.create_tween()
	tw.tween_property(b, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(b, "position", at, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float): b.stamp = v; b.queue_redraw(), 0.0, 1.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): m.juice.cue("stamp", -6.0))
	if m.tandem != null:
		m.tandem.buzz(30)
	m.juice.cue("settle", -6.0)
	_go_away(b, LEVEL_SECS)


func _show_made(d: Dictionary) -> void:
	var h := T.hobby(m.content, str(d.id))
	var pic: Control = null
	var wide := Bits.Made.W
	if (str(h.get("line", "")) == "paint" or str(d.id) in ["photo", "ink"]) and d.made.get("work") is Dictionary and ResourceLoader.exists(PAINT_ART):
		var art: GDScript = load(PAINT_ART)
		var works: Variant = m.life.get("works")
		var old: Dictionary = art.before(works if works is Array else [], d.made.work)
		if old.is_empty():
			pic = _print(art, d.made.work, Vector2(Bits.Made.W - 28.0, ART_H))  # 横的顶满宽，竖的（画像）顶满高
			pic.position = Vector2((Bits.Made.W - pic.size.x) / 2.0, 16.0)
		else:
			wide = PAIR_W
			pic = _then_and_now(art, old, d.made.work)
	elif str(h.get("line", "")) == "read" and d.made.get("work") is Dictionary and str(d.made.work.get("tag", "")) in Keepsake.BOOKS + ["poem"]:
		pic = Keepsake.cover(d.made.work, _age())   # 看完的、写成的书露出书皮，诗是一页稿纸
		pic.size = pic.custom_minimum_size
		pic.position = Vector2((Bits.Made.W - pic.size.x) / 2.0, 14.0)
	var b := Bits.Made.new(_color(), d.made, _name(), pic.size.y if pic != null else 0.0, wide)
	_shown = b
	_low_at = INF
	add_child(b)
	if pic != null:
		b.add_child(pic)
	var at := Vector2(SIDE + Kit.safe_sides(self).x, clampf(left_low() + 26.0, 0.0, size.y - BOTTOM - KEY.y - b.size.y - 24.0))
	var from := -wide - 60.0
	if m.world.on_screen(m.world.me()).x < at.x + b.size.x + 60.0:  # 人正站在左边（一张图的头上）：卡贴到右边去，别把他盖住
		at = Vector2(size.x - Kit.safe_sides(self).y - SIDE - b.size.x, minf(m.hud.them_rect().end.y + 96.0, speeds.position.y - b.size.y - 24.0))
		from = wide + 60.0
	b.position = at + Vector2(from, 0)
	b.rotation = -0.02 if from < 0.0 else 0.02
	var tw := b.create_tween()
	tw.tween_property(b, "position", at, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	m.juice.cue("coin" if d.made.get("won") == true else "made_song" if str(h.get("line", "")) == "music" else "seal", -6.0)      # 写成一首歌，收尾那几个音响一下
	_go_away(b, MADE_SECS + (5.0 if pic != null else 0.0))  # 画要现画，露出来还得一会儿


## 一张画或者照片，缩到放得进 room
func _print(art: GDScript, work: Dictionary, room: Vector2) -> Control:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hung: Control = art.show_on(box, work, false)
	var full := hung.get_combined_minimum_size()
	var k := minf(room.x / full.x, room.y / full.y)
	hung.size = full
	hung.scale = Vector2(k, k)
	box.size = full * k
	return box


## 回同一个地方照的：头一张和今天这张并排，底下各写几岁
func _then_and_now(art: GDScript, old: Dictionary, now: Dictionary) -> Control:
	var both := Control.new()
	both.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var each := (PAIR_W - 28.0 - 12.0) / 2.0
	var x := 14.0
	for w: Dictionary in [old, now]:
		var one := _print(art, w, Vector2(each, ART_H))
		one.position = Vector2(x + (each - one.size.x) / 2.0, 16.0)
		both.add_child(one)
		var age := Kit.label(both, "%d 岁" % int(w.get("age", 0)), P.FS_CAPTION, P.INK if w == now else P.INK_MID)
		age.position = Vector2(x, 18.0 + one.size.y)
		age.size = Vector2(each, 34.0)
		age.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		both.size = Vector2(PAIR_W, one.size.y + 44.0)
		x += each + 12.0
	return both


func _go_away(c: Control, after: float) -> void:
	var tw := c.create_tween()
	tw.tween_interval(after)
	tw.tween_property(c, "modulate:a", 0.0, 0.3)
	tw.tween_callback(c.queue_free)


# ---------- 挑哪一样 ----------

func open(page := "") -> void:
	if m.modal.visible or m.world == null or m.offline_preview:
		return
	var list := _hobbies()
	if list.is_empty():
		return
	var me := _me()
	if not me.is_empty():
		_pick = str(me.id)
	elif not _last.is_empty():
		_pick = str(_last[0])
	if not list.any(func(h): return str(h.id) == _pick):
		_pick = _best(list)
	_line = ""
	_all = false
	_page = page
	m._open_modal(m.MODAL_WIDE, true)
	_fill()
	m.juice.cue("page", -8.0)


## 头一回打开停在哪：练得最久的那样；都没碰过就头一样
func _best(list: Array) -> String:
	var out := str(list[0].id)
	var top := -1.0
	for h in list:
		var r := T.row(mine, str(h.id))
		var v := float(r[0]) + float(r[1]) / 100.0
		if v > top + 0.0001 and v > 0.0:
			top = v
			out = str(h.id)
	return out


func _fill() -> void:
	m._clear(m.modal_body)
	var box := VBoxContainer.new()
	box.name = BOX
	box.add_theme_constant_override("separation", 8)
	m.modal_body.add_child(box)
	var c := _color()
	var pages := parts.map(func(q): return [q.key, q.tab()]).filter(func(x): return not x[1].is_empty())
	var inside: bool = _page != "" and pages.any(func(x): return x[0] == _page)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 22)
	box.add_child(head)
	if not inside and _line != "":  # 翻到了一样的做法：上头只留一颗回去的
		var back := Bits.Pick.new("回去挑", 0, c, false)
		back.pressed.connect(look.bind("", ""))
		head.add_child(back)
		_fill_line(box)
		return
	Kit.title(head, "想做点什么", 54, c)
	pages = pages.filter(func(x): return x[0] == _page or first.open("aims" if x[0] == "aims" else "pages"))
	if pages.is_empty():
		_why_line(head)
	else:
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(gap)
		for x in [["", {"name": "挑一样"}]] + pages:
			var b := Bits.Pick.new(str(x[1].name), 0, c, _page == x[0])
			b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, 112.0)  # 一个字的签也按得准
			b.pressed.connect(func():
				_page = str(x[0])
				refill())
			head.add_child(b)
	if inside:
		part(_page).fill(box)
	else:
		Shelf.fill(self, box)


## 翻到哪一样的做法；都空着就是回头一页
func look(line: String, id: String) -> void:
	_line = line
	if id != "":
		_pick = id
	_all = false
	m.modal_scroll.scroll_vertical = 0
	m.juice.cue("page", -10.0)
	refill()


func refill() -> void:
	_fill_late.call_deferred()


func _fill_late() -> void:
	if m.world != null and m.modal.visible and m.modal_body.has_node(BOX):  # 等这一下的工夫页已经收了，就不摆了
		_fill()


func _why_line(head: Control) -> void:
	var why := Kit.label(head, "点一样，人就一直做下去。岁数停着，做多久都行", P.FS_LABEL, P.INK_MID, HORIZONTAL_ALIGNMENT_RIGHT)
	why.size_flags_vertical = Control.SIZE_SHRINK_END
	why.size_flags_stretch_ratio = 2.2


## 翻进去的那一页：工作、街坊归口子自己画，别的是这一样的几种做法
func _fill_line(box: VBoxContainer) -> void:
	var page := str(T.line(m.content, _line).get("page", ""))
	if page != "" and part(page).has_method("fill_line"):
		part(page).fill_line(box)
	else:
		fill_hobbies(box)


## 手上挑着的这一样：几级、几种做法。page 写了归口子画的那条线，也能叫它来摆这一段
func fill_hobbies(box: VBoxContainer) -> void:
	var c := _color()
	var hob := T.hobby(m.content, _pick)
	var row := T.row(mine, _pick)
	var lv := int(row[0])
	var prog := _Progress.new(c, row, str(hob.get("name", "")), T.rank(hob, lv), T.next_open(hob, lv, _age(), _flags()), T.row(theirs, _pick) if _ta_here() else [], _name(), T.grown(m.content, _age()) if int(row[2]) == 1 else T.pct_text(row))
	box.add_child(prog)
	fill_ways(box)


## 手上挑着的这一样有哪几种做法，连底下那排小按钮
func fill_ways(box: VBoxContainer) -> void:
	var c := _color()
	var hob := T.hobby(m.content, _pick)
	var lv := T.level(mine, _pick)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 2)
	box.add_child(grid)
	var me := _me()
	var works: Array = T.list(m.life.get("works")) if m.life is Dictionary else []
	var i := 0
	var rows := T.order(T.ways(hob, lv, _age(), _flags()), str(me.get("way", "")))
	if rows.any(func(x): return x[1] == ""):  # 头一张：不挑哪一种，会的几种自己换
		var mixing := bool(me.get("mix", false)) and str(me.get("id", "")) == _pick
		var mix := Bits.WayTicket.new({"id": T.MIX, "name": "轮着来"}, "", "会的几种，自己换", "开了新的，自己就去试", c, mixing)
		mix.lead = true
		mix.gain = "点一下，一直练下去"
		mix.pressed.connect(_choose.bind(_pick, T.MIX))
		grid.add_child(mix)
		i += 1
	for it in rows.slice(0, rows.size() if _all else FEW - i):
		var w: Dictionary = it[0]
		var doing := str(me.get("way", "")) == str(w.id) and str(me.get("st", "")) != "hear"
		var mk: Variant = me.get("make")
		var no := str(it[1])
		var where := ""
		for q in parts:
			where = where if where != "" else str(q.place(hob, w))
			no = no if no != "" else str(q.lock(hob, w))
		var t := Bits.WayTicket.new(w, no, where if where != "" else _place(w), "手上 · %s %d%%" % [str(mk[0]), int(mk[1])] if doing and mk is Array else T.makes_text(T.makes(w, works, str(m.my_role), _pick)), c, doing)
		t.pressed.connect(_choose.bind(_pick, str(w.id)))
		grid.add_child(t)
		t.modulate.a = 0.0
		t.create_tween().tween_property(t, "modulate:a", 1.0, 0.12).set_delay(0.03 + i * 0.03)
		i += 1
	while i < 4:  # 不到一排的也按四格宽摆，别一张票撑满整行
		var pad := Control.new()
		pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(pad)
		i += 1
	foot(box, "全部 %d 种" % rows.size() if rows.size() >= FEW and not _all else "")


## 挑的那页底下一排：叫上 TA、摆全（more 写什么，"" 是都摆着了）、攒下的、先不了
func foot(box: VBoxContainer, more: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	box.add_child(row)
	if _ta_here():
		m._button(row, ("✓ " if _with else "") + "叫上%s一起" % _name(), func():
			_with = not _with
			_fill.call_deferred())
	if more != "":
		m._quiet(row, more, func():
			_all = true
			_fill.call_deferred())
	var kept := _kept()
	if not kept.is_empty():
		m._quiet(row, "攒下的 %d 样" % kept.size(), _shelf)
	m._quiet(row, "先不了" if not on() else "接着手上的", m._close_modal)
	for b in row.get_children():  # 名字长的别折成两行，把底下那排撑高
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER


func _kept() -> Array:
	if not m.life is Dictionary:
		return []
	return T.shelf(T.list(m.life.get("works")), T.list(T.dict(m.life.get("legacy")).get("works")))


## 攒下的：这辈子、上几辈子做成的东西，两个人的都在
func _shelf() -> void:
	m._clear(m.modal_body)
	m.modal_scroll.scroll_vertical = 0
	var box := VBoxContainer.new()
	box.name = BOX
	box.add_theme_constant_override("separation", 12)
	m.modal_body.add_child(box)
	Kit.title(box, "攒下的", 54, _color())
	var kept := _kept()
	var top := 0
	for it in kept:
		if int(it.work.get("life", 0)) == 0:
			top = maxi(top, int(it.work.get("q", 0)))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 2)
	box.add_child(grid)
	var marked := false
	for it in kept:
		var w: Dictionary = it.work
		var by := str(w.get("by", m.my_role))
		var line := "%s · %d 岁" % [str(T.hobby(m.content, str(w.p)).get("name", "")), int(w.get("age", 0))]
		if int(w.get("life", 0)) > 0:
			line = "第 %d 世 · %d 岁" % [int(w.life), int(w.get("age", 0))]
		elif bool(w.get("with", false)):
			line += " · 一起做的"
		elif int(it.n) > 1:
			line += " · %d 回" % int(it.n)
		var best: bool = not marked and int(w.get("life", 0)) == 0 and int(w.get("q", 0)) == top
		marked = marked or best
		grid.add_child(Bits.Kept.new(P.role_color(by), str(w.title), line, T.stars(int(w.get("q", 60))), best))
	for i in posmod(-kept.size(), 4):
		var pad := Control.new()
		pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(pad)
	m._quiet(box, "回去挑", _fill)


func _choose(id: String, way: String) -> void:
	_last = [id, way]
	var body := {"do": id, "way": way}
	if _with:
		body["duo"] = true
	_with = false
	_send(body)
	m._close_modal()
	m.juice.cue("seal", -4.0)


## 去哪儿做，和服务器 free.ts 的 freePlace 一个挑法：今天出了门、这一种带得走，就在那儿；这张图上有就在这儿，没有就回今晚睡的那处家，再没有才去外头
func _place(w: Dictionary) -> String:
	var out_at := str(state.get("roam", ""))
	if T.roams(m.content, _pick, w, out_at):
		return "就在" + T.roam_name(m.content, out_at)
	var spots := T.list(w.get("spots"))
	if spots.is_empty():
		return "在哪儿都行"
	var here := str(m.world.scene.get("id", ""))
	var bed: Dictionary = m.world._spot(str(m.world.beds.get(str(m.my_role), "")))
	var mine_at := str(bed.get("scene", ""))
	var home := ""
	var out := ""
	for id in spots:
		var sp: Dictionary = m.world._spot(str(id))
		if sp.is_empty():
			continue
		var where: String = m.world.place_name(Vector2(float(sp.at[0]), float(sp.at[1])), str(m.my_role))
		var inside := T.home_spot(str(id), str(T.line(m.content, _line).get("corner", "")))
		if inside != "" and where != "家里":
			continue  # 对门家的，或者谁也不住的那处
		var at := str(sp.get("scene", ""))
		if at == here:
			return inside if inside != "" and (at == mine_at or mine_at == "") else "就在" + where
		if at == mine_at or (mine_at == "" and inside != ""):
			home = inside if inside != "" else "家里"
		elif inside == "" and out == "":
			out = where
	return home if home != "" else ("去" + out if out != "" else "哪儿近去哪儿")


## 挑好哪一样以后那一行：几级、怎么叫、条、再往上开什么、TA 几级
class _Progress extends Control:
	const Paper := preload("res://scripts/ui/paper.gd")
	var color := P.QING
	var row: Array = []
	var head := ""
	var rank := ""
	var next: Array = []
	var ta: Array = []
	var ta_name := ""
	var left := ""   ## 离下一级还差多少，或者几岁才上得去

	func _init(c: Color, r: Array, name: String, called: String, up: Array, partner: Array, who: String, gap: String) -> void:
		color = c
		row = r
		head = name
		rank = called
		next = up
		ta = partner
		ta_name = who
		left = gap
		custom_minimum_size = Vector2(0, 96)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		Ink.draw_level(self, Vector2(42.0, 46.0), 34.0, int(row[0]), color)
		var x := 92.0
		x += Kit.text(self, Vector2(x, 38.0), head, P.FS_H, P.INK, false, -1.0, P.serif()) + 14.0
		Kit.text(self, Vector2(x, 36.0), rank, P.FS_LABEL, P.INK_MID)
		var right := size.x - 8.0
		if not ta.is_empty() and int(ta[0]) > 0:
			Kit.text(self, Vector2(right, 36.0), "%s %d 级" % [ta_name, int(ta[0])], P.FS_CAPTION, P.INK_MID, true, -1.0, P.display())
		var bar := Rect2(92.0, 58.0, size.x * 0.42, 20.0)
		Ink.draw_bar(self, bar, 1.0 if int(row[2]) == 1 or int(row[0]) >= T.TOP and row.size() < 4 else float(row[1]) / 100.0, color)
		Kit.text(self, Vector2(bar.end.x + 18.0, 77.0), left, P.FS_CAPTION, P.INK, false, -1.0, P.display())
		if not next.is_empty():
			var say := "%d 级会：%s" % [int(next[0]), "、".join(PackedStringArray(next[1]))]
			Kit.text(self, Vector2(right, 77.0), say, P.FS_CAPTION, P.INK_MID, true, -1.0)
