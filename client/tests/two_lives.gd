extends Node
## 两个人联机过一辈子：真界面（main.tscn）、真 Nakama，两个进程各坐一边，从大厅开线一直过到结局。
## 只按屏幕上按得到的按钮、只往走得到的地方走，和人一样；同时把看到的、等的都记下来（--trace 一行一条 JSON），
## 两边的记录由 tools/two_lives_check.mjs 对：是不是同一件事、谁干等了多久、有没有卡死。
## 一般用 tools/two_lives.sh 一起启动。
##   --bot=qing|mei  --codefile=/tmp/code  --trace=/tmp/x.ndjson
##   --until=<第几天>     过到这一天就停（不写就到结局）
##   --think=<秒>         每张卡看多久再按（默认 0.4；写 6 差不多是真人）
##   --seed=<数>          选什么、往哪儿走
##   --again              走完以后两个人都点「再来一世」，重新投胎再停
##   --faults=drop@5,sleep:20@9,lobby:15@14,idle:40@18   第几天出什么岔子（写 @gone 是两个人里走了一个以后）：
##       @agree、@half、@fist、@tell、@alibi、@nick、@page、@back：头一回碰上这一样、正做着的时候出（商量着来、一人半句、猜拳、亲口说、串供、起外号、正写纸条、TA 背着我贴的纸）。
##       一回只出一样，下回再碰上出下一样；--pile 是全堆在头一回上
##       drop 硬断 socket；sleep 切后台几秒；lobby 回大厅待几秒再进来；idle 人放下手机（连着线，什么也不按）；quit 直接退出（退出码 7）
##   --pair                     停着的时候隔一阵翻开「和 TA」那一页点一样：合做、打赌、搭把手、偷偷做（docs/PAIR.md）
##   --hobby=<第几天>:<过几天>[:<爱好>[:<做法>]]   到那天就停下来做爱好（docs/PURSUITS.md），岁数停着过这么多天再接着往前；不写爱好就随便挑一样，不写做法就挑摆在最后的那种
##                              几回用加号连着写：--hobby=3:2:guitar+20:2:cook+40:3
##                              爱好写 job 就是干自己那一行，每过十二天重挑一回够得着的里头最难的：--hobby=57:120:job
##   --pages              停着的日子里隔一会儿翻开爱好那页里随便一个签（工作、街坊、盼头……），随手点一样
##   --join               TA 叫我一起、叫我过去听，都答应（不写就随手点）
##   --nest[=house,wall]  停着的日子里隔一会儿翻开「家」：点一样，再点底下那几个按键里的一个（攒、买、送、添、卖、搬家）；写了就只翻那几格
##   --folk[=tian,ding]   停着的日子里隔一会儿翻开「街坊」：点开一位，再点「常走动」、去串个门、全翻开里的一个（docs/FOLK.md）；写了就只点那几位
##   --city               走着玩的城（main.gd 的 in_city）；--stroll 真用脚走，不写就切过去；--fast=<几> 规则在本机跑的时候日子过几倍快
##   --resume             接着上回那条线（同一个 --device 再开一回：隔天再上）
##   --solo=qing|mei      一个人过（电脑陪着），一个进程就行；--name=<名字> 给自己起名
##   --stage3d            无头也把 3D 舞台搭起来：剧情镜头照切，查得出镜头和别的东西抢屏幕
##   --shots=<目录>       关键的几屏存图（要真渲染器）
##   --film=<秒>          不管在干什么，每隔这么多秒也存一张：镜头、双人戏、换季都在卡片以外，光存卡片看不见

const PairBits := preload("res://scripts/pursuit/pair_bits.gd")
const Main := preload("res://scenes/main.tscn")
const Guide := preload("res://scripts/ui/guide.gd")
const Probe := preload("res://tests/clash_probe.gd")
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const Bits := preload("res://scripts/pursuit/free_bits.gd")
const Box := preload("res://scripts/net/rules_box.gd")
const LOOK := 0.1
const STUCK := 150.0  ## 两边都不动这么久（现实里的秒）就算卡死

var _mind := -1        ## 哪一天点过「定个心思」了
var bot := "qing"
var solo := ""
var codefile := ""
var until := 9999
var think := 0.4
var m: Node
var rng := RandomNumberGenerator.new()
var trace: FileAccess
var faults: Array = []
var shots := ""
var film := 0.0
var _film_at := 0.0
var t0 := 0

var _tick := 0.0
var _hooked: Node = null
var _card_sig := ""
var _tell_tag := ""
var _card_at := 0.0
var _turn := -1
var _plan := {}        ## 这一段打算做什么 { slot, turn, kind, until }
var _pressed := {}     ## 菜单页上按过的，别连着按
var _state := ""
var _state_at := 0.0
var _spent := {}       ## 各种状态一共多少秒
var _moved_at := 0.0
var _progress := ""
const GONE := 100000  ## 岔子写 @gone：两个人里走了一个以后才出
var _busy_fault := false
var _resumed := false
var _still := false
var _done := false
var _knock_at := 0.0
var _keep_at := 0.0
var _duo_at := 0.0
var _tap_at := 0.0
var _taps := 0
var _shot_n := 0
var _again := false
var _voted := false
var _prank_at := 0.0
var _prank_on := false
var _prank_tips := 0
var _prank_key := ""
var _sealed_step := ""
var _sealed_shot := ""
var _sealed_at := 0.0
var _lobby_at := -99.0
var _talk_at := 0.0
var _talk_key := ""
var _alibi_key := ""
var life := {}          ## 画存哪儿要问是第几辈子（paint_art.gd）
var _pair := {}        ## --pair：看到第几条了、上回翻那一页是什么时候、翻到第几个签
const HomePage := preload("res://scripts/pursuit/parts/home.gd")
const FolkPage := preload("res://scripts/pursuit/parts/folk.gd")
var _hobby := {}       ## 停下来做爱好：{ turn 哪天起, days 过几天, id 哪样, at 上回按的时候, done }
var _stops: Array = [] ## --hobby 后头还没轮到的那几回
var _hit_on := ""      ## 这一回已经出过岔子了：等它过去，下回碰上再出下一样


var given := {}        ## 安卓上没有命令行：谁拿这个机器人用，就把上头那些写在这儿（roam_tour.gd）


func _arg(key: String, fallback := "") -> String:
	if given.has(key):
		return str(given[key])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.trim_prefix("--%s=" % key)
	return fallback


func _has(key: String) -> bool:
	return given.has(key) or OS.get_cmdline_user_args().has("--" + key)


func _now() -> float:
	return (Time.get_ticks_msec() - t0) / 1000.0


func _say(kind: String, d := {}) -> void:
	d["t"] = snappedf(_now(), 0.01)
	d["k"] = kind
	d["turn"] = _turn
	if trace != null:
		trace.store_line(JSON.stringify(d))
		trace.flush()


func _log(s: String) -> void:
	print("[%s %6.1fs 第%d天] %s" % [bot, _now(), _turn, s])


func _ready() -> void:
	t0 = Time.get_ticks_msec()
	solo = _arg("solo")
	bot = solo if solo != "" else _arg("bot", "qing")
	if _has("stage3d"):
		Stage3D.set_mode("on", false)
	codefile = _arg("codefile", "/tmp/tongsui-two-code")
	until = int(_arg("until", "9999"))
	think = float(_arg("think", "0.4"))
	shots = _arg("shots")
	film = float(_arg("film", "0"))
	_again = _has("again")
	rng.seed = int(_arg("seed", "1")) * 2 + (0 if bot == "qing" else 1)
	_stops = Array(_arg("hobby").split("+", false))
	_next_stop()
	if _arg("trace") != "":
		trace = FileAccess.open(_arg("trace"), FileAccess.READ_WRITE if _has("resume") and FileAccess.file_exists(_arg("trace")) else FileAccess.WRITE)
		trace.seek_end()
	for f in _arg("faults").split(",", false):
		var at := f.split("@")
		var what := at[0].split(":")
		faults.append({"kind": what[0], "secs": float(what[1]) if what.size() > 1 else 0.0, "turn": GONE if at[1] == "gone" else int(at[1]), "on": "" if at[1] == "gone" or at[1].is_valid_int() else at[1]})
	m = Main.instantiate()
	add_child(m)
	add_child(Probe.new(m, func(k: String, d: Dictionary):
		_say(k, d)
		if k == "clash":
			_shot("clash")))
	_say("start", {"resume": _has("resume")})


func _finish(ok: bool, why: String) -> void:
	if _done:
		return
	_done = true
	_enter_state("done")
	_say("end", {"ok": ok, "why": why, "spent": _spent})
	_log(("PASS " if ok else "FAIL ") + why)
	if not ok:
		_shot("fail")
	await get_tree().create_timer(3.0).timeout  # 别让自己下线影响 TA 收尾
	m.net.go_offline()
	get_tree().quit(0 if ok else 1)


# ---------------------------------------------------------------- 记下来 ----

func _hook() -> void:
	if m.net == null or m.net == _hooked:
		return
	_hooked = m.net
	m.net.snapshot.connect(_on_snapshot)
	m.net.world_state.connect(_on_world)
	m.net.log_entries.connect(_on_log)
	m.net.tell_changed.connect(_on_tell)
	m.net.event_started.connect(func(d: Dictionary): _say("event", {"id": str(d.event.eventId), "roles": d.event.roles, "ek": str(d.event.kind)}))
	m.net.failed.connect(func(t: String): _say("failed", {"text": t}))
	m.net.connection_changed.connect(func(on: bool): _say("conn", {"on": on}))
	m.net.sealed_state.connect(_on_sealed)
	m.net.presence.connect(func(d: Dictionary): _say("presence", {"online": d.online}))


func _md5(v: Variant) -> String:
	return JSON.stringify(v, "", true).md5_text().left(12)


func _on_snapshot(d: Dictionary) -> void:
	var life: Dictionary = d.life
	var turn := int(life.get("turn", 0))
	if turn != _turn:
		_turn = turn
		_log("%s · %s" % [str(life.phase), _when()])
	var row := {"phase": str(life.phase), "life": int(life.get("life", 1)), "tick": int(d.get("tick", 0)), "total": int(life.get("logTotal", 0)),
		"bond": life.get("bond"), "memories": _md5(life.get("memories")), "abode": life.get("abode"), "you": str(d.you)}
	if life.get("persons") is Dictionary:
		row["persons"] = {}
		for r in ["qing", "mei"]:
			var p: Dictionary = life.persons[r]
			row.persons[r] = {"alive": p.get("alive"), "hash": _md5(p), "money": p.get("money"), "stats": p.get("stats"), "age": p.get("diedAtAge")}
	if str(life.phase) == "ended":
		row["ending"] = _md5(life.get("ending"))
		row["log"] = _md5((life.log as Array).map(func(e): return _bare(e)))
	_say("snap", row)


func _when() -> String:
	return str(preload("res://scripts/ui/life_time.gd").at(maxi(_turn, 0)).label)


func _on_world(d: Dictionary) -> void:
	var row := {"tick": int(d.get("tick", 0)), "h": _md5(d)}
	if row.tick % 10 == 0:
		row["m"] = d.get("minute")
		row["s"] = d.get("slot")
	_say("w", row)


## 一条长卷里两边该一样的那些（字会按各自住哪儿换说法，不比）
func _bare(e: Dictionary) -> Dictionary:
	var out := {}
	for key in ["kind", "turn", "age", "events", "choices", "resonance", "shadow", "gone", "waited", "results"]:
		if e.has(key):
			out[key] = e[key]
	if e.get("tandem") is Dictionary:
		out["tandem"] = e.tandem.get("out")
	if e.get("sealed") is Dictionary:
		out["sealed"] = e.sealed
	for key in ["talk", "told", "back", "nick", "nicks"]:
		if e.has(key):
			out[key] = e[key]
	if e.get("duo") is Dictionary:
		out["duo"] = [e.duo.get("scene"), e.duo.get("out"), e.duo.get("keep")]
	for key in ["wish", "promise", "habit", "skill", "home"]:
		if e.get(key) is Dictionary:
			out[key] = str(e[key].get("id", e[key].get("name", ""))) + str(e[key].get("role", ""))
	return out


func _on_log(d: Dictionary) -> void:
	for e in d.entries:
		if e.get("hush") == true:
			_check_hush(e)  # 压着的那一条两边本来就不一样，等都说完了再对
			continue
		_say("log", {"e": _bare(e), "text": str(e.get("text", ""))})


## 还没说出口的，对门的分和路一个字都不许有
func _check_hush(e: Dictionary) -> void:
	for k: String in ["results", "choices"]:
		if (e.get(k, {}) as Dictionary).get(m._other()) != null:
			_say("leak", {"text": "还没说就看见了 TA 的 %s：%s" % [k, str(e.get("events"))]})


func _on_tell(d: Dictionary) -> void:
	if d.get("done") is Dictionary:
		_on_log({"entries": [d.done]})


func _enter_state(s: String) -> void:
	if s == _state:
		return
	var dt := _now() - _state_at
	if _state != "":
		_spent[_state] = snappedf(float(_spent.get(_state, 0.0)) + dt, 0.01)
		if dt > 3.0 and _state.begins_with("wait"):
			_say("waited", {"what": _state, "secs": snappedf(dt, 0.1)})
		elif dt > 40.0 and not _state in ["free", "playing", "after"] and not _state.begins_with("fault"):
			_say("slow", {"what": _state, "secs": snappedf(dt, 0.1)})
	_state = s
	_state_at = _now()
	if Box.available():      # 规则在本机跑的：没东西要看、要动手的时候日子走快点（--fast=6）
		Box.the().fast = int(_arg("fast", "1")) if s in ["free", "playing", "wait_slot", "wait_theirs", "hobby"] else 1


## 我这会儿在干什么：动得了 / 在等 TA / 日子在过
func _where_am_i(btns: Array) -> String:
	if m.net == null or not m.net.is_online() or m.net.match_id == "":
		return "offline"
	if m.screen.visible:
		return "wait_page_" + str(m._page_id) if btns.is_empty() else "page"
	if m.world == null:
		return "none"
	if m.sealed.mode != "":
		return "sealed"
	if m.fx.is_busy():
		return "card"
	if m.tells.on:
		return "tell_" + str(m.tells.step)
	if m.after.on:
		return "after"
	if m.hobby.on():
		return "hobby"
	if m.knocks.busy():
		return "knock"
	if m.keeps.busy():
		return "keep"
	if m.backs.busy():
		return "prank"
	if m.modal.visible:
		if m.tandem.is_open():
			return "tandem"
		if m.duo.is_open():
			return "duo" if m.duo.stage.both_ready() else "wait_duo"
		if m.talk.is_open():
			return _talk_state()
		if btns.is_empty():
			return "wait_choice" if m.modal.has_meta("waiting_event") else "wait_modal"
		return "modal"
	var ev: Variant = m.last_world.get("event")
	if ev is Dictionary and not ev.roles.has(m.my_role):
		return "wait_theirs"
	match m.dock.slot_state():
		"playing":
			return "playing"
		"decided", "full", "busy":
			return "wait_slot"
	return "free"


## 商量着来：我指了、TA 还没指，就是在等 TA
func _talk_state() -> String:
	var st: Dictionary = m.talk.state
	if m.talk._built == "fist":
		var f: Variant = st.get("fist")
		return "wait_fist" if f is Dictionary and str(f.get("phase")) == "hold" and f.get("mine") != null and f.get("held") != true else "talk_fist"
	if m.talk._built == "half":
		return "wait_half" if st.get("pick") != null and str(st.pick) != "" else "talk_half"
	var pt: Dictionary = st.get("point", {}) if st.get("point") is Dictionary else {}
	return "wait_agree" if pt.get(m.my_role) != null and pt.get(m._other()) == null else "talk_agree"


## 眼前正玩着哪一样
func _with() -> String:
	if m.talk.is_open():
		return str(m.talk._built)
	if m.tells.on:
		return "tell"
	if m.duo.is_open():
		return "alibi" if m.duo.event_id.begins_with("u_alibi") and m.duo.stage.both_ready() else "duo"
	if m.backs.page != null:
		return "page"
	if m.modal.visible and m.modal_body.get_node_or_null("Nicks") != null:
		return "nick"
	if m.backs.view.get("on", null) != null:
		return "back"
	return ""


# ---------------------------------------------------------------- 手 ----

func _buttons(root: Node) -> Array:
	var out: Array = []
	for b in root.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and not b.is_queued_for_deletion():
			out.append(b)
	return out


func _face(b: BaseButton) -> String:
	var s: String = b.text if b is Button else b.accessibility_name
	if s == "":
		for l in b.find_children("*", "Label", true, false):
			s += l.text + " "
	if s == "" and b.has_meta("title"):
		s = str(b.get_meta("title"))
	return s.strip_edges().replace("\n", " / ")


func _press(b: BaseButton, why := "") -> void:
	# 掉在屏幕外头的按钮人按不着：先看它的正中在不在屏里
	var c := b.get_global_rect().get_center()
	var view := Rect2(Vector2.ZERO, m.ui.size)
	var off := not view.has_point(c)
	if off and c.x > 0.0 and c.x < view.size.x:
		var up: Node = b.get_parent()
		while up != null and not (up is ScrollContainer and up.is_visible_in_tree()):
			up = up.get_parent()
		off = up == null  # 滚动页上往下翻就到（结局页的「再来一世」）
	_say("press", {"text": _face(b), "off": off, "why": why, "page": m._page_id})
	if off:
		_log("按钮在屏幕外头：%s %s" % [_face(b), c])
	b.pressed.emit()


func _shot(tag: String) -> void:
	if shots == "" or DisplayServer.get_name() == "headless":
		return
	_shot_n += 1
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s_%03d_%s.jpg" % [shots, bot, _shot_n, tag], 0.85)


func _modal_text() -> String:
	var out: Array = []
	for n in m.modal_card.find_children("*", "", true, false):
		if n is Label and n.is_visible_in_tree() and n.text != "":
			out.append(n.text)
		elif n is Button and n.is_visible_in_tree():
			out.append("[%s]%s" % [_face(n), "(灰)" if n.disabled else ""])
	return " | ".join(out)


## 城里的人没了位置（算出来不是数）：站上去就再也回不来，画面上人就没了。当场停下，写明在哪、两个人正在做什么
func _lost() -> bool:
	var city: Node3D = m.world.get("city") if m.world != null else null
	if city == null:
		return false
	for who: String in ["me", "ta"]:
		var b: Node3D = city.get(who)
		if b == null or b.position.is_finite() and (b.fig == null or b.fig.position.is_finite()):
			continue
		_finish(false, "人没了位置：%s，在 %s，%s" % [who, load("res://scripts/walk/map.gd").area, JSON.stringify(m.last_world.get("actors")).left(600)])
		return true
	return false


func _process(delta: float) -> void:
	if _done:
		return
	_hook()
	if _lost():
		return
	if film > 0.0 and _now() - _film_at > film:
		_film_at = _now()
		_shot("film_" + _state)
	if m.tandem.is_open() and not _busy_fault:
		_do_tandem()
	if m.knocks.busy() and not _busy_fault:
		_do_knock()
	if m.keeps.page != null and not _busy_fault:
		_do_keep()
	if m.sealed.mode != "" and not _busy_fault:
		_do_sealed()
	if not _busy_fault:
		_do_prank()
	if m.duo.is_open() and not _busy_fault:
		_do_duo()
	if m.talk.is_open() and not _busy_fault:
		_do_talk()
	_tick += delta
	if _tick < LOOK:
		return
	_tick = 0.0
	_faults()
	var btns: Array = []
	if m.screen.visible:
		btns = _buttons(m.screen)
	elif m.modal.visible:
		btns = _buttons(m.modal_card)
	if not _busy_fault:
		_enter_state(_where_am_i(btns.filter(func(b): return m._page_id != "roll" or _face(b).contains("出生")) if m.screen.visible else btns))
	var now := "%s|%s|%s|%s|%s|%s" % [_turn, m._page_id, _state, m.last_world.get("slot"), m.last_world.get("playing"), _card_sig + str(m.drama._i if m.drama.on else -1) + m.tells.step]
	if m.after.on or m.hobby.on():
		now += "|%d" % int(m.last_world.get("minute", 0))  # 看着 TA 过：钟在走就不算卡
	if m.waits.still() != _still:
		_still = not _still
		_say("still", {"on": _still})
		_log("日子停着，等 TA 回来" if _still else "日子又走了")
		_shot("still")
	if now != _progress or _still or _busy_fault:
		_progress = now
		_moved_at = _now()
	elif _now() - _moved_at > STUCK:
		_say("stuck", {"state": _state, "text": _modal_text() if m.modal.visible else "", "world": JSON.stringify(m.last_world.get("event")), "ready": m.last_world.get("ready")})
		_finish(false, "卡死：%s 停了 %d 秒 %s" % [_state, int(STUCK), _modal_text() if m.modal.visible else ""])
		return
	if _busy_fault or m.sealed.mode != "":
		return
	if m.fx.is_busy():
		if m.fx.has_method("dismiss"):
			m.fx.dismiss()
		return
	if m.drama.on:  # 重场戏：一句一句点过去
		m.drama.tap()
		return
	if m.tells.on:
		_do_tell()
		return
	if m.keeps.busy():
		return
	if m.screen.visible:
		_do_page(btns)
	elif _do_hobby():
		return
	elif m.modal.visible:
		_do_card(btns)
	elif m.world != null and not m.after.on:
		if _turn >= until:
			_finish(true, "过到第 %d 天" % _turn)
			return
		if m.world.free_walk and m.focus.due() and m.focus.tag.is_visible_in_tree() and _mind != _turn:      # 城里不自己递卡：点顶上亮着的「定个心思」，一天点一回
			_mind = _turn
			m.focus.tag.pressed.emit()
			return
		if not m.focus.auto():  # 照着心思过的时候人不用动
			_do_world()


## --hobby 写了好几回的：换到下一回
func _next_stop() -> void:
	if _stops.is_empty():
		return
	var hb := (str(_stops.pop_front()) + ":::").split(":")
	_hobby = {"turn": int(hb[0]), "days": maxi(1, int(hb[1])), "id": hb[2], "way": hb[3], "at": 0.0, "done": false, "seen": ""}
	if hb[2] == "job":  # 到那天有了工作才认得出是哪一行；还没到的时候坐下来了，随便挑
		_hobby.id = ""
		_hobby["job"] = 12


## --pages：隔十来秒翻开一个签，点一样看得见的，再合上。返回 true 是这一下归它
func _do_pages(h: Control) -> bool:
	if not _has("pages") or not h.on():
		return false
	var open: bool = m.modal.visible and m.modal_body.has_node(h.BOX) and int(_hobby.get("leaf", 0)) > 0
	if _now() - float(_hobby.get("turned", 0.0)) < (1.0 + think if open else 15.0):
		return open
	if not open and (m.modal.visible or h.ask_box.visible or h._me().is_empty()):
		return false
	_hobby["turned"] = _now()
	if not open:
		_hobby["leaf"] = 4
		h.open(["work", "aims", "pair", "home", ""][rng.randi_range(0, 4)])
		if h._page == "" and rng.randf() < 0.6:
			h._line = "folk"
			h._fill()
		return true
	_hobby.leaf = int(_hobby.leaf) - 1
	var keys: Array = m.modal_body.find_children("*", "BaseButton", true, false).filter(func(b): return b.is_visible_in_tree() and not b.disabled and not b.is_queued_for_deletion())
	if int(_hobby.leaf) <= 0 or keys.is_empty():
		_hobby["leaf"] = 0
		m._close_modal()
		return true
	var key: BaseButton = keys[rng.randi_range(0, keys.size() - 1)]
	_say("leaf", {"page": h._page, "line": h._line, "key": str(key.get("title")) if key.get("title") != null else (_face(key) if key is Button else key.accessibility_name)})
	key.pressed.emit()
	return true


## 停下来做爱好：点开、挑一张票，往后就看着；卡住了挑个办法，天数够了接着往前过。返回 true 是这会儿归它管
## 「家」那一页（pursuit/parts/home.gd）：隔十来秒翻开点一样；翻开着的时候先办它。返回这会儿是不是在忙这个
func _do_nest(h: Control) -> bool:
	var shops: Array = Array(_arg("nest").split(",", false)) if _arg("nest") != "" else HomePage.SHOPS.map(func(x: Array) -> String: return x[0])
	if not (_has("nest") or _arg("nest") != "") or not h.on():
		return false
	var open: bool = m.modal.visible and h._page == "home"
	if _now() - float(_hobby.get("nest", 0.0)) < 1.0 + think:
		return open
	if not open and (m.modal.visible or _now() - float(_hobby.get("nest", 0.0)) < 12.0):
		return false
	_hobby["nest"] = _now()
	var part: RefCounted = h.part("home")
	if part == null or part.tab().is_empty():
		_say("nest", {"none": m.last_world.keys()})
		return false
	if not open:
		h.open()
		h._page = "home"
		part._shop = str(shops[rng.randi_range(0, shops.size() - 1)])
		part._hers = rng.randf() < 0.3 and part._shop != "house"
		part._pick = ""
		h.refill()
		return true
	var all: Array = m.modal_body.find_children("*", "BaseButton", true, false).filter(func(b: Node) -> bool: return not b.is_queued_for_deletion())
	var acts: Array = all.filter(func(b: Node) -> bool: return b is HomePage._Act)
	var things: Array = all.filter(func(b: Node) -> bool: return b is HomePage._Thing or b is HomePage._Frame)
	if not acts.is_empty():
		var a: BaseButton = acts[rng.randi_range(0, acts.size() - 1)]
		_say("nest", {"act": a.title, "thing": part._pick, "money": part._money(), "page": part._shop, "hers": part._hers})
		a.pressed.emit()
		_shot("nest")
	elif not things.is_empty() and rng.randf() < 0.8:
		things[rng.randi_range(0, things.size() - 1)].pressed.emit()
	else:
		m._close_modal()
	return true


## 「街坊」那一页（pursuit/parts/folk.gd）：隔十来秒翻开，点一位，再点那一位身上的一样
func _do_folk(h: Control) -> bool:
	if not (_has("folk") or _arg("folk") != "") or not h.on():
		return false
	var open: bool = m.modal.visible and h._page == "" and h._line == "folk" and m.modal_body.has_node(h.BOX)
	if _now() - float(_hobby.get("folk", 0.0)) < 1.0 + think:
		return open
	if not open and (m.modal.visible or _now() - float(_hobby.get("folk", 0.0)) < 12.0):
		return false
	_hobby["folk"] = _now()
	var part: RefCounted = h.part("folk")
	if part == null or part._met().is_empty():
		_say("folk", {"none": m.last_world.keys()})
		return false
	var ids: Array = Array(_arg("folk").split(",", false)) if _arg("folk") != "" else part._met().map(func(d: Dictionary) -> String: return str(d.id))
	if not open:
		h.open()
		h._page = ""
		h._pick = "visit"
		h._line = "folk"
		part._go(str(ids[rng.randi_range(0, ids.size() - 1)]))
		_shot("folk")
		return true
	var acts: Array = m.modal_body.find_children("*", "BaseButton", true, false).filter(func(b: Node) -> bool: return not b.is_queued_for_deletion() and not b.disabled and (b is FolkPage.Bits.Key or b is FolkPage.Bits.WayTicket))
	if acts.is_empty() or rng.randf() < 0.3:
		m._close_modal()
		return true
	var a: BaseButton = acts[rng.randi_range(0, acts.size() - 1)]
	_say("folk", {"who": part._pick, "act": "way" if a is FolkPage.Bits.WayTicket else "keep", "tie": part._tie(part._pick)})
	a.pressed.emit()
	_shot("folk")
	return true


func _do_hobby() -> bool:
	var h: Control = m.hobby
	if int(_hobby.get("job", 0)) > 0 and str(_hobby.id) == "" and _turn >= int(_hobby.turn) and h.part("work").mine().has("id"):
		_hobby.id = str(h.part("work").mine().id)
	if _do_nest(h) or _do_folk(h) or _do_pages(h):
		return true
	if bool(_hobby.get("done", false)) and not h.on() and not _stops.is_empty():
		_next_stop()
	var page: bool = m.modal.visible and m.modal_body.has_node(h.BOX)
	if h.on() and not page:
		_hobby_log(h)
	if h.on() and not m.modal.visible and h.ask_box.visible and h.ask_box.modulate.a > 0.5 and _now() - float(_hobby.get("ask", 0.0)) > 3.0:
		_hobby["ask"] = _now()
		var keys := _buttons(h.ask_box)
		if not keys.is_empty():
			var heed: Array = keys.filter(func(b): return b.text.begins_with("听") and b.text.ends_with("的"))  # 「听 TA 的」：--pair 回回都点，看对门接不接得到
			if OS.get_cmdline_user_args().has("--pair") and not heed.is_empty():
				_later_shot("heed")
				keys = heed
			_press(keys[0] if OS.get_cmdline_user_args().has("--join") else keys[rng.randi_range(0, keys.size() - 1)], "hobby")
		return true
	if h.on() and OS.get_cmdline_user_args().has("--pair") and _do_pair(h):
		return true
	if not _hobby.has("turn"):
		return h.on() and not m.modal.visible
	if page:
		h._page = ""
		if _now() - float(_hobby.at) < 1.0 + think:
			return true
		_hobby.at = _now()
		if h._page == "aims":  # 盼头那一页：这辈子那一格换一样，换上了就关
			var aims: RefCounted = h.part("aims")
			var could: Array = h.T.list(aims.pool.get("life"))
			var want := str(_hobby.get("aim", ""))
			if want != "" and str(h.T.list(aims.mine().get("life"))[0]) == want:
				_log("盼头换上了：%s" % str(aims.mine().life[1]))
				m._close_modal()
			elif want == "" and not could.is_empty():
				_hobby["aim"] = str(could[-1][0])
				for t in m.modal_body.find_children("*", "BaseButton", true, false):
					if t.get("row") is Array and t.row[0] == could[-1][0]:
						t.pressed.emit()
			return true
		if h._line == "" or str(_hobby.id) != "" and h._pick != str(_hobby.id):  # 头一页点一下就开始；这儿要挑做法，翻进去
			if str(_hobby.id) != "":
				h._pick = str(_hobby.id)
			h._line = str(h.T.hobby(m.content, h._pick).get("line", ""))
			h._fill()
			return true
		var tickets: Array = m.modal_body.find_children("*", "BaseButton", true, false).filter(func(b): return b is Bits.WayTicket and not b.disabled)
		if tickets.is_empty():
			m._close_modal()
			_hobby.done = true
		else:
			var t: BaseButton = tickets[-1]  # 够得着的里头最难的那种
			for b in tickets:
				if b.title == ("轮着来" if str(_hobby.way) == h.T.MIX else str(h.T.way(h.T.hobby(m.content, h._pick), str(_hobby.way)).get("name", "-"))):
					t = b
			_say("hobby", {"pick": h._pick, "way": t.title})
			_log("停下来：%s，%s" % [h._pick, t.title])
			t.pressed.emit()
		return true
	if m.modal.visible:
		return false
	if h.on():
		if h.part("aims").board.visible and not _hobby.has("aim") and int(h._me().get("k", 0)) >= 2:
			_hobby["aim"] = ""
			_hobby.at = _now()
			h.part("aims").board.pressed.emit()
			return true
		if int(h.state.day) > int(_hobby.days) and _now() - float(_hobby.at) > 5.0:
			_hobby.at = _now()
			_hobby.done = true
			_log("接着往前过，停了 %d 天" % int(h.state.day))
			h.go_key.pressed.emit()
		elif int(_hobby.get("job", 0)) > 0 and int(h.state.day) >= int(_hobby.job) and not h._me().is_empty():  # 升了级，换难一点的活
			_hobby.at = _now()
			_hobby.job = int(_hobby.job) + 12
			h._send({"stop": true})
		elif str(_hobby.id) != "" and not bool(_hobby.get("swap", false)) and not h._me().is_empty() and str(h._me().get("id", "")) != str(_hobby.id):  # 接着的是上回那样：换成要看的
			_hobby.at = _now()
			_hobby["swap"] = true
			h._send({"stop": true})
		elif h._me().is_empty() and _now() - float(_hobby.at) > 4.0:  # 叫停了、搁下了：再挑一样
			_hobby.at = _now()
			h.open()
		return true
	if bool(_hobby.done) or _turn < int(_hobby.turn) or not h.entry.visible:
		return false
	if _now() - float(_hobby.at) > 4.0:
		_hobby.at = _now()
		_hobby["tries"] = int(_hobby.get("tries", 0)) + 1
		if int(_hobby.tries) > 6:  # 点名要的那样这个岁数做不了：这一回算了
			_hobby.done = true
			return false
		h.entry.pressed.emit()
	return true


## --pair：停着的时候隔一阵翻开「和 TA」那一页，挑一个签、点一样（docs/PAIR.md）。返回 true 是这一下归它
func _do_pair(h: Control) -> bool:
	var q: RefCounted = h.part("pair")
	for one in h.T.list(q.now.get("news")):
		if int(one.n) > int(_pair.get("seen", 0)):
			_pair["seen"] = int(one.n)
			_say("pair", {"k": one.k, "text": one.t, "to": one.get("to", "")})
			_log("[%s] %s" % [one.k, one.t])
			if str(one.k) in ["joint", "named", "win", "owe", "serve", "left", "want", "give"]:
				_later_shot("pair_" + str(one.k))
	if m.modal.visible and h._page == "pair" and m.modal_body.has_node(h.BOX):
		if _now() - float(_pair.at) > 2.0 + think:
			_pair.at = _now()
			var can: Array = m.modal_body.find_children("*", "BaseButton", true, false).filter(func(b): return b is PairBits.Card or (b is Button and not b.text in ["先搁下这件", "不做这样了", "接着手上的", "✓ 挨着做", "各做各的"] and not b.text.contains("翻") and not b.text.begins_with("做成的"))).filter(func(b): return str(_hobby.get("id", "")) == "" or not str(b.get("title")).begins_with("去添"))  # 点了名要看哪样，就别换走
			_shot("page_" + str(q._tab))
			if can.is_empty():
				m._close_modal()
			else:
				var b: BaseButton = can[rng.randi_range(0, can.size() - 1)]
				_log("和 TA：点了「%s」" % (b.title if b is PairBits.Card else b.text))
				b.pressed.emit()
		return true
	if m.modal.visible or h._me().is_empty() or h.ask_box.visible or _now() - float(_pair.get("at", 0.0)) < 14.0:
		return false
	_pair["at"] = _now()
	_pair["tab"] = int(_pair.get("tab", rng.randi_range(0, 3))) + 1
	q._tab = ["joint", "bet", "serve", "gift"][int(_pair.tab) % 4]
	h.open("pair")
	return true


## 等它落稳了再拍
func _later_shot(tag: String) -> void:
	await get_tree().create_timer(1.4).timeout
	_shot(tag)


## 每过一轮记一笔：几级、条到哪了、能力值
func _hobby_log(h: Control) -> void:
	var me: Dictionary = h._me()
	var sig := "%s|%s" % [me.get("id", ""), me.get("k", 0)]
	if me.is_empty() or sig == str(_hobby.get("seen", "")):
		return
	_hobby["seen"] = sig
	var last: Variant = me.get("last")
	_say("aims", {"mine": h.part("aims").mine(), "board": h.part("aims").board.rows.map(func(r): return "%s %s" % [r[1], r[3]])})
	_say("round", {"day": h.state.day, "min": h.state.min, "id": me.id, "way": me.way, "k": me.k, "row": h.T.row(h.mine, str(me.id)), "last": last, "stats": m.last_world.get("fine"), "wall": me.get("wall")})
	if last is Dictionary and (last.get("lv") != null or last.get("made") is Dictionary):
		_shot("hobby")


## 亲口告诉 TA：TA 走过来了就挑一样接，别的一句一句点过去
func _do_tell() -> void:
	var t: Control = m.tells
	var tag := "%s_%s" % [t.view.get("id", ""), t.step]
	if tag != _tell_tag:
		_tell_tag = tag
		_say("tell", {"id": str(t.view.get("id", "")), "step": t.step, "line": t._said, "told": (t.view.get("told", {}) as Dictionary).keys()})
		_shot("tell_" + tag)
	var can := _buttons(t._row)
	if t.step == "come":
		if not can.is_empty():
			_press(can[rng.randi() % can.size()], "tell")
		return
	t.tap()


func _do_page(btns: Array) -> void:
	var page := str(m._page_id)
	if page != str(_pressed.get("page", "")):
		_pressed = {"page": page, "at": _now()}
		_say("page", {"page": page})
		_shot("page_" + page)
		return
	if _now() - float(_pressed.at) < maxf(think, 0.5):
		return
	if page == "roll" and is_instance_valid(m.roll.birth) and not m.roll.birth.is_queued_for_deletion():
		var tap := InputEventMouseButton.new()  # 投胎的头一屏盖在外头，按住推门，推开了点一下过去
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.pressed = true
		m.roll.birth._gui_input(tap)
		if m.roll.birth.phase != "push":  # 推着门就按住不放，看着、摆着的时候一下一下点
			tap.pressed = false
			m.roll.birth._gui_input(tap)
		return
	match page:
		"title":
			_once("online", m.lobby.show_solo if solo != "" else m.lobby.show_online)
		"solo":
			if m.lobby._solo_role != solo:
				for b in btns:
					if _face(b) == ("当阿蘅" if solo == "mei" else "当小满"):
						_once("who", func(): _press(b))
				return
			if (_has("resume") or _turn >= 0) and m.net != null and m.net.last_lifeline() != "":
				for b in btns:
					if m.lobby.lobby_list != null and m.lobby.lobby_list.is_ancestor_of(b):  # 上回那条排在头一个
						_once("open", func(): _press(b, "接着过"))
						return
				return
			for b in btns:
				if _face(b) == "从三岁开始":
					_once("new", func():
						if _arg("name") != "":
							for e in m.screen.find_children("*", "LineEdit", true, false):
								if str(e.placeholder_text).begins_with("你的名字"):
									e.text = _arg("name")
						_press(b))
		"online":
			var last: String = m.net.last_lifeline() if m.net != null else ""
			if (_has("resume") or _pressed.has("back") or _turn >= 0) and last != "":
				for b in btns:
					if _face(b).contains("&") and (_face(b).contains("·") or _face(b).contains("岁")) and _now() > _lobby_at:
						_once("open", func(): _press(b, "接着过"))
						return
				return
			if _has("city") and bot == "mei":   # 两台手机连着过：附近的城自己冒出来，点一下
				for b in btns:
					if _face(b).contains("的城") or _face(b).contains("接着过") and _pressed.has("back"):
						_once("join", func(): _press(b))
			elif _has("city"):
				for b in btns:
					if _face(b).begins_with("我来开城"):
						_once("new", func(): _press(b))
			elif bot == "qing":
				for b in btns:
					if _face(b).begins_with("新开一条"):
						_once("new", func():
							m.net.created.connect(_on_code, CONNECT_ONE_SHOT)
							_press(b))
			elif FileAccess.file_exists(codefile):
				var code := FileAccess.get_file_as_string(codefile).strip_edges()
				for b in btns:
					if _face(b).begins_with("加入") and code.length() == 6:
						_once("join", func():
							DirAccess.remove_absolute(codefile)
							for e in m.screen.find_children("*", "LineEdit", true, false):
								if str(e.placeholder_text).contains("配对码"):
									e.text = code
								elif _arg("name") != "" and str(e.placeholder_text).begins_with("你的名字"):
									e.text = _arg("name")
							_press(b))
		"roll":
			for b in btns:
				if _face(b).contains("出生"):
					_once("born%d" % int(m.life.get("life", 1)), func(): _press(b))
			if _again and _voted and int(m.life.get("life", 1)) > 1:
				_finish(true, "又投了一回胎：第 %d 世" % int(m.life.life))
		"scroll":
			if is_instance_valid(m.scroll_replay) and not m.scroll_replay.is_queued_for_deletion():
				_once("skip", func(): m.scroll_replay.queue_free())
				m.scroll_replay = null
				return
			for b in btns:
				if _face(b) == "往下看":
					_once("down", func(): _press(b))
		"keeps":
			if m.keeps.wall != null and is_instance_valid(m.keeps.wall) and m.keeps.wall.done():
				_shot("keeps_all")
				for b in btns:
					if _face(b) == "往下看":
						_once("keeps", func(): _press(b))
		"ending":
			if not _again:
				_finish(true, "走到结局，%s" % str(m.life.get("ending", {}).get("title", "")) if m.life.get("ending") is Dictionary else "走到结局")
				return
			for b in btns:
				if _face(b) == "再来一世":
					_once("again", func():
						_voted = true
						_press(b))


func _on_code(code: String, _id: String) -> void:
	var f := FileAccess.open(codefile, FileAccess.WRITE)
	f.store_string(code)
	f.close()
	_log("开线，配对码 " + code)


func _once(key: String, f: Callable) -> void:
	if _pressed.has(key) and _now() - float(_pressed[key]) < 12.0:
		return
	_pressed[key] = _now()
	f.call()


func _do_card(btns: Array) -> void:
	if m.tandem.is_open() or m.duo.is_open() or m.talk.is_open():
		return
	var text := _modal_text()
	if text != _card_sig:
		_card_sig = text
		_card_at = _now()
		_say("card", {"text": text})
		_shot("card")
		return
	if btns.is_empty() or _now() - _card_at < think * rng.randf_range(0.6, 1.4):
		return
	_card_sig = ""
	# 票和纸条是自己画的（BaseButton），上头那张单子里没有：说说 TA 每回都说；心思带着 --auto 才定，不带就一直自己走
	var drawn: Node = m.modal_body.get_node_or_null("Words")
	if drawn == null and _has("auto"):
		drawn = m.modal_body.get_node_or_null(m.focus.BOX)
	var slips: Array = drawn.find_children("*", "BaseButton", true, false).filter(func(n): return not n is Button) if drawn != null else []
	if not slips.is_empty():
		var one: BaseButton = slips[rng.randi_range(0, slips.size() - 1)]
		_say("press", {"text": one.accessibility_name, "off": false, "why": "", "page": m._page_id})
		one.pressed.emit()
		return
	# 起外号：先挑一个现成的，再按「就叫这个」
	var nicks: Node = m.modal_body.get_node_or_null("Nicks")
	if nicks != null:
		var picked := str(m.modal_body.get_node("NickEdit").text) != ""
		_press(btns.filter(func(x: Button) -> bool: return x.text == "就叫这个")[0] if picked else nicks.get_child(rng.randi_range(0, nicks.get_child_count() - 1)), "nick")
		return
	var b: Button = btns[rng.randi_range(0, btns.size() - 1)]
	_press(b)


## 封着的纸：只记到哪一步。还没拆的那张要是带了字，就是漏了
func _on_sealed(d: Dictionary) -> void:
	for c in d.list:
		if str(c.st) != "read" and c.has("text"):
			_say("leak", {"text": "封着的字漏出来了：%s" % str(c)})
	_say("sealed", {"list": d.list, "pen": d.pen})


## 写一行（自己编一句，看得出是谁哪天写的），封上；老了拆开，抹掉墨，看完收好
func _do_sealed() -> void:
	var ui: Node = m.sealed
	var key := "%s_%s" % [ui.mode, ui.kind]
	if _sealed_step != key:
		_sealed_step = key
		_sealed_at = _now()
		_shot("sealed_" + key)
		return
	if ui._moving or _now() - _sealed_at < maxf(think, 0.5):
		return
	match str(ui.mode):
		"write":
			if not ui._sent:
				ui._edit.text = "%s第%d天写的" % [bot, _turn]
				ui._on_typed(ui._edit.text)
				_press(ui._go)
		"sealed":
			_press(ui._go)
		"read":
			if not ui._touched:
				ui._unfold()
			elif ui._opened and ui._go != null:
				if _now() - _sealed_at > think + 12.0 and _sealed_shot != key:
					_sealed_shot = key
					_shot("sealed_both_" + ui.kind)
				if _now() - _sealed_at > think + 14.0:
					_press(ui._go)
			elif ui.kind == "note":
				var at: Vector2 = ui._mine.position + Vector2(60.0 + fmod(_now() * 900.0, 900.0), 276.0)
				ui._rub(at, at + Vector2(40, 0))


func _do_tandem() -> void:
	var st = m.tandem.stage
	if st == null or st.result != "":
		return
	# 跟着房间的钟数：两个进程各数各的，都点在同一个 0.8 秒的格子上
	var beat: float = floorf(m.net.clock.server_now() / 0.8)
	if beat == _tap_at:
		return
	_tap_at = beat
	if st.phase == "grip":
		if st.my_end() < 0:
			m.tandem._on_grip(0 if bot == "qing" else 1)
	else:
		m.tandem._on_tap()


## 定暗号：青先敲，梅照着敲回去；定下来就收。产房、最后一个傍晚关了灯：轮到自己就敲三下
func _do_knock() -> void:
	if m.knocks.stage == null:
		if (m.knocks.ward == null or m.knocks.ward.step == "answer") and _now() - _knock_at > 0.3:
			_knock_at = _now()
			m.knocks.press()
		return
	var step := str(m.knocks.stage.step)
	if step == "code":
		_once("knock_done", m.knocks._leave_stage)
	# 机器太慢，三下拉得太长，服务器没认：过一会儿再敲，跟真人一样
	elif (step == "open" and bot == "qing") or (step == "learn" and m.knocks._queue.is_empty()) or (step == "mine" and _now() - _knock_at > 25.0) or not m.knocks._mine.is_empty():
		if _now() - _knock_at > (0.28 if m.knocks._mine.size() == 1 else 0.6):
			_knock_at = _now()
			m.knocks._strike()


## 使坏：TA 身边露出那一角纸，三回里点一回，拿一张现成的贴上；街坊说了怪话，摸一把后背
func _do_prank() -> void:
	var ui: Node = m.backs
	if ui.page != null:
		if _prank_at == 0.0:
			_prank_at = _now()
			ui.page._take(ui.page.draws[rng.randi_range(0, ui.page.draws.size() - 1)])
			_shot("prank_draw")
		elif _now() - _prank_at > think + 0.4:
			_prank_at = 0.0
			_press(ui.page._go, "prank")
		return
	var on: bool = not ui._on().is_empty()
	if on != _prank_on:
		_prank_on = on
		_say("prank", {"on": on})
		if on:
			_shot("prank_on")
	if ui._tips != _prank_tips:
		_prank_tips = ui._tips
		if m.world != null and ui._clear():
			ui.feel()
	var key := "%s|%s" % [_turn, m.last_world.get("slot")]
	if ui.tab.visible and _prank_key != key:
		_prank_key = key
		if rng.randf() < 0.34 or not ui.draft.is_empty():
			_press(ui.tab, "prank")


## 一章过完，各留一天：看一会儿，随手挑一张；知道是不是同一天了就收
func _do_keep() -> void:
	var p = m.keeps.page
	if p.picked == null:
		if _keep_at == 0.0:
			_keep_at = _now()
			_shot("keep_%d" % p.ch)
		elif _now() - _keep_at > think + 1.6:
			_keep_at = 0.0
			p._choose(p.prints[rng.randi_range(0, p.prints.size() - 1)])
			p._keep()
			_keep_at = _now()
	elif p.said() and (p.same != null or _now() - _keep_at > 20.0):  # TA 半天没留（退出去了、先忙别的去了）：不等了，人也是点一下就走
		_keep_at = 0.0
		_say("keep", {"ch": p.ch, "same": p.same})
		p._done()


## 双人戏：点掉开场那张纸，轮到画就画两笔，轮到猜就挨个猜（真的走台子上的手指头）
func _do_duo() -> void:
	var st = m.duo.stage
	if _now() - _duo_at < maxf(0.6, think * 0.5):
		return
	_duo_at = _now()
	if not st.opened:
		st.skip_intro()
		return
	if not st.both_ready() or st.ending != "":
		return
	if m.duo.event_id == "u_hands":
		_do_hands(st)
		return
	if st.has_method("_buttons"):
		_do_bike(st)
		return
	if m.duo.event_id == "u_torch":
		_do_torch(st)
		return
	if m.duo.event_id.begins_with("u_alibi"):
		_do_alibi(st)
		return
	if m.duo.event_id.begins_with("u_ward"):
		_do_ward(st)
		return
	if m.duo.event_id == "u_rain":
		_do_rain(st)
		return
	if m.duo.event_id.begins_with("s7_park"):
		_do_stairs(st)
		return
	var at := Vector2.INF
	if st.phase == "pick" and st._mine():
		at = st._pick_rect(rng.randi_range(0, 2)).get_center()
	elif st.phase == "draw" and not st._mine():
		for i in st.tiles.size():
			if not st.wrong.has(i) and at == Vector2.INF:
				at = st._tile_rect(i).get_center()
	elif st.phase == "draw" and st._phase_t > 14.0:
		at = st._tell_rect().get_center()  # 乱画的没人猜得出，凑过去说
	elif st.phase == "draw" and st.look == 0 and st._phase_t < 8.0:
		var r: Rect2 = st._page()
		at = r.position + r.size * Vector2(rng.randf_range(0.2, 0.8), rng.randf_range(0.2, 0.8))
	if at == Vector2.INF:
		return
	st._press(at)
	st._drag(at + Vector2(40, 30))
	st._release(at + Vector2(40, 30))


## 「头一回牵手」：黑的地方往前伸，亮了收，牵上以后按着，过了楼门口再松
func _do_hands(st) -> void:
	var mid: Vector2 = st.size / 2.0
	if st.phase == "hold":
		if st.door and st._down:
			st._down = false
			st._release(mid)
		elif not st.door and not st.down[st.my_role]:
			st._down = true
			st._press(mid)
	elif st.lit:
		if st._down:
			st._down = false
			st._release(mid)
	elif not st._grip:
		st._down = true
		st._press(mid)
		st._drag(mid + Vector2(st.FULL, 0))


## 「骑车过桥」：蹬车的左右换着踩（一回踩三脚），后座上的往回正；下坡喊一嗓子
func _do_bike(st) -> void:
	if st.phase == "up" and st._mine():
		for i in 3:
			st._do("foot0" if st.foot == 1 else "foot1")
		st._held = ""
	elif st.phase != "swap" and not st._mine():
		st._mine_lean = clampf(-st.tilt * 2.0, -1.0, 1.0)
	elif st.phase == "down" and not st.yell[st.my_role]:
		st._do("yell")
		st._held = ""


## 「认座位」：打手电的照两张念了，再往没照过的地方慢慢扫；找座位的听够两个号，自己把蛇形的号算出来，点那张桌子
func _do_torch(st) -> void:
	if st._busy():
		return
	if st._mine():
		var i: int = rng.randi_range(0, 11)
		var at: Vector2 = st.desk_at(i)
		st._press(at)
		st._release(at)
		return
	if st.to >= 0 or st.said_nos.size() < 2:
		return
	var one: int = st.said_nos[0]
	var want := int(st.card) - int(st.nos[one]) + _torch_order(one)
	for i in 12:
		if _torch_order(i) == want:
			st._press(st.desk_at(i))


## 「串供」：蹲着咳一声、点「走吧」；分开问的时候挑一张，有时候先咳两声；对口供翻自己那张
func _do_alibi(st) -> void:
	var key := "%s%d" % [st.phase, st.n]
	if key != _alibi_key:
		_alibi_key = key
		_say("alibi", {"event": m.duo.event_id, "phase": st.phase, "n": st.n})
		_shot("alibi_" + key)
		return
	if st.can_cough() and rng.randf() < 0.25:
		st._press(st._cough_rect().get_center())
	elif st.phase == "huddle" and not st.went[st.my_role]:
		st._press(st._go_rect().get_center())
	elif st.phase == "ask" and st.mine < 0:
		st._press(st._slip_rect(rng.randi_range(0, 2)).get_center())
	elif st.phase == "match" and not st._turned(st.my_role):
		st._press(st.size / 2.0)


## 商量着来、一人半句、猜拳：指一项；说不拢就听 TA 的、猜拳或者改主意；猜拳出手，偶尔慢半拍，看见 TA 慢了喊一声
func _do_talk() -> void:
	var ui: RefCounted = m.talk
	var st: Dictionary = ui.state
	var f: Dictionary = st.fist if st.get("fist") is Dictionary else {}
	var key := "%s|%s|%s|%s|%s" % [ui.event_id, ui._built, st.get("point"), f.get("phase"), f.get("round")]
	if key != _talk_key:
		_talk_key = key
		_talk_at = _now() + (0.4 if str(f.get("phase", "")) in ["sly", "show"] else maxf(think, 0.4) * rng.randf_range(0.7, 1.6))
		_say("talk", {"id": ui.event_id, "kind": ui._built, "point": st.get("point"), "phase": f.get("phase"), "round": f.get("round"), "late": f.get("late")})
		_shot("talk_" + str(ui._built))
		return
	if _now() < _talk_at:
		return
	_talk_at = _now() + maxf(1.0, think)
	var can := _buttons(m.modal_body)
	if can.is_empty():
		return
	if ui._built == "fist":
		var hands := can.filter(func(b): return b.has_meta("hand"))
		if hands.is_empty():
			if rng.randf() < 0.3:
				_press(can[0], "cry")
		elif str(f.get("phase", "hold")) == "sly" or f.get("mine") == null or str(f.mine) == "":
			var sly := can.filter(func(b): return b.name == "Sly")
			if not sly.is_empty() and not ui._sly and rng.randf() < 0.3:
				_press(sly[0], "sly")
			_press(hands[rng.randi() % hands.size()], "fist")
		return
	var opts := can.filter(func(b): return b.has_meta("oid"))
	var rest := can.filter(func(b): return not b.has_meta("oid"))
	if ui._built == "half":
		if (st.get("pick") == null or str(st.pick) == "") and not opts.is_empty():
			_press(opts[rng.randi() % opts.size()], "half")
		return
	var pt: Dictionary = st.point if st.get("point") is Dictionary else {}
	if not rest.is_empty() and rng.randf() < 0.7:
		_press(rest[rng.randi() % rest.size()], "agree")
	elif not opts.is_empty() and (pt.get(m.my_role) == null or pt.get(m._other()) != null):
		_press(opts[rng.randi() % opts.size()], "agree")


## 「后半夜」：按着守着，TA 困了递水、睡着了盖上；睡过去了缓一会儿再按醒
func _do_ward(st) -> void:
	if st.phase != "night" or st.asleep[st.my_role] and st._t - float(st._sleep_t[st.my_role]) < 6.0:
		return
	var mid: Vector2 = st.size / 2.0
	if not st._on:
		st._down = true
		st._press(mid)
	elif st._can_give() and (st.asleep[st.other()] or st.tired[st.other()] > 0.6):
		st._drag(st._from + Vector2(st._toward() * (st.SWIPE + 20.0), 0))


## 「下楼」：按着不松，往下划一级一级走；到了缓台坐一会儿，膝盖缓过来再起身。灯灭了，靠着的拍一下手；扶着的等 TA 跟上了再下
func _do_stairs(st) -> void:
	if st.phase != "down":
		return
	if st.light <= 0.0 and not st.mine():
		st._release(st.size / 2.0)
		st._press(st.size / 2.0)
		st._release(st.size / 2.0)
		return
	if not st.on[st.my_role]:
		st._press(st.size / 2.0)
		return
	if st.mine() and int(st.n[st.my_role]) > int(st.n[st.other()]):
		return
	if not st._armed:
		st._drag(st._from - Vector2(0, st.SWIPE * 0.4))
	st._drag(st._from + Vector2(0, (st.SWIPE + 20.0) * (-1.0 if st._can_rest() else 1.0)))


## 「共一把伞」：举伞的往对方那边偏，来车了挡一下；看路的躲水坑
func _do_rain(st) -> void:
	if st.phase != "walk":
		return
	var i: int = st._next()
	var near: bool = i >= 0 and float(st.way[i].x) / 100.0 - st.pos < 2.0
	if st._mine():
		var to: float = -0.8 if near and st.way[i].get("car") == true else st._side(st.other()) * 0.6
		var at := Vector2(st._pair_x() + to * st.size.x * 0.22, st.size.y * 0.6)
		st._press(at)
		st._release(at)
	elif near and st._in_way(st.way[i]):
		var dry := [0, 1, 2].filter(func(l: int) -> bool: return not (st.way[i].at as Array).any(func(x: Variant) -> bool: return int(x) == l))
		var at: Vector2 = st._btn("left" if int(dry[0]) > st.lane else "right").get_center()
		st._press(at)
		st._release(at)


func _torch_order(i: int) -> int:
	var row := i / 4
	return (i % 4) * 3 + (2 - row if i % 4 % 2 == 0 else row)


## 走到河畔里的一段：去碰今天的事、去上学上班、就近做点什么、就这么过
func _do_world() -> void:
	_card_sig = ""
	if m.last_world.is_empty() or m.dock.slot_state() != "open":
		return
	var slot := int(m.last_world.get("slot", 0))
	if int(_plan.get("slot", -1)) != slot or int(_plan.get("turn", -1)) != _turn:
		var roll := rng.randf()
		_plan = {"slot": slot, "turn": _turn, "until": _now() + 14.0 + think, "from": _now(), "kind": "pass" if roll < 0.35 else ("near" if roll < 0.6 else "fate"), "spot": ""}
		if not m.world.my_duty().is_empty() and rng.randf() < 0.75:
			_plan.kind = "duty"
		return
	if _now() - float(_plan.from) < think:
		return
	if _now() > float(_plan.until):
		_plan.kind = "pass"
	if m.world.free_walk and str(_plan.kind) != "pass":
		_do_city()
		return
	var me = m.world.me()
	if me == null or not me.visible:
		return
	match str(_plan.kind):
		"pass":
			var key: BaseButton = m.hobby.go_key if m.world.free_walk else m.slot_btn  # 城里只有左下角那一颗
			if key.visible and not key.disabled:
				_press(key)
				_plan.until = _now() + 5.0
				_plan.from = _now() + 1.0
		"near":
			if str(_plan.spot) == "":
				var here := str(m.world.scene.get("id", ""))
				var near: Array = m.content.map.spots.filter(func(s): return str(s.get("scene", "")) == here and absf(float(s.at[1]) - me.position.y) < 2.0 and not m.world.action_of(s).is_empty() and not bool(m.world.action_of(s).get("sleep", false)))
				if near.is_empty():
					_plan.kind = "pass"
					return
				var s: Dictionary = near[rng.randi_range(0, near.size() - 1)]
				_plan.spot = str(s.id)
				_plan["x"] = float(s.at[0])
				m.world.walk_to_x(_plan.x)
			elif absf(me.position.x - float(_plan.x)) < 40.0:
				_do_here()
		"duty":
			if m.world.my_duty().is_empty():
				_plan.kind = "pass"
				return
			var mark: Dictionary = m.world.aim_mark()
			if mark.is_empty():
				_plan.kind = "pass"
			elif absf(me.position.x - float(mark.x)) < 40.0:
				if str(m.action_btn.get_meta("mode", "")) == "exit" or not m.world.aim_route().is_empty():
					_use_exit()
				else:
					_do_here()
			else:
				m.world.walk_to_aim()
		"fate":
			# 主线的路标、门牌底下那句「今天哪儿有事」
			if m.guide._route_exit.is_empty():
				if m.guide._target.is_empty() or str(m.guide._target.get("scene", "")) != str(m.world.scene.get("id", "")):
					_plan.kind = "near"
				elif int(m.guide._target.get("slot", -1)) != slot:
					_plan.kind = "near"
				return  # 到了：站着等 TA
			var x := float(m.guide._route_exit.at[0])
			if absf(me.position.x - x) < 40.0:
				_use_exit()
			else:
				m.world.walk_to_x(x)


## 走着玩的城：挑一处走过去，做那儿能做的。--stroll 是真用脚走，平常切过去省时间
func _do_city() -> void:
	var w = m.world
	if not _plan.has("to"):
		var aim: Dictionary = w.aim()
		if str(_plan.kind) == "duty" and not aim.is_empty():
			_plan["to"] = w.spot_at(aim.spot)
		else:
			var spots: Array = (m.content.map.spots as Array).filter(func(s: Dictionary) -> bool: return w._zone_at.has(str(s.zone)) and not w.action_of(s).is_empty())
			if spots.is_empty():
				_plan.kind = "pass"
				return
			_plan["to"] = w.spot_at(spots[rng.randi() % spots.size()])
		if _has("stroll"):
			_plan.until = _now() + 120.0
			w.city.walk_to(_plan.to)
		else:
			w.city.cut(_plan.to, true)
		_say("city", {"kind": _plan.kind, "to": [_plan.to.x, _plan.to.y]})
		return
	if w.city.walking_to(_plan.to):
		return
	_do_here()


func _use_exit() -> void:
	if m.action_btn.visible and not m.action_btn.disabled and str(m.action_btn.get_meta("mode", "")) == "exit" and _now() - float(_plan.get("exit_at", -9.0)) > 1.5:
		_plan["exit_at"] = _now()
		_press(m.action_btn, "exit")
	elif str(m.action_btn.get_meta("mode", "")) != "exit" and _now() - float(_plan.from) > 9.0:
		_plan.kind = "pass"


func _do_here() -> void:
	if _now() - float(_plan.get("act_at", -9.0)) < 1.0:
		return
	_plan["act_at"] = _now()
	if m.fill_btn.visible and not m.fill_btn.disabled and rng.randf() < 0.7:
		_press(m.fill_btn, "fill")
	elif m.action_btn.visible and not m.action_btn.disabled:
		_press(m.action_btn, "act")
		_plan["n"] = int(_plan.get("n", 0)) + 1
		if int(_plan.n) > 2:
			_plan.kind = "pass"
	else:
		_plan.kind = "pass"


# ---------------------------------------------------------------- 出岔子 ----

func _someone_gone() -> bool:
	var ps: Variant = m.life.get("persons")
	return ps is Dictionary and (ps.qing.get("alive") == false or ps.mei.get("alive") == false)


func _faults() -> void:
	if _busy_fault or faults.is_empty() or m.world == null:
		return
	if _has("resume") and not _resumed:
		_resumed = true  # 接着上回：上回那个进程里出过的岔子不再出一遍
		faults = faults.filter(func(x): return str(x.on) != "" or int(x.turn) > _turn and not (int(x.turn) == GONE and _someone_gone()))
		return
	var hit := -1
	var doing := _with()
	if doing != _hit_on and (doing != "" or _state in ["free", "playing", "wait_slot"]):
		_hit_on = ""
	for i in faults.size():
		if str(faults[i].on) != "" and str(faults[i].on) == doing and _hit_on == "":
			hit = i
			break
	if hit >= 0:
		faults.push_front(faults.pop_at(hit))
		_hit_on = "" if _has("pile") else doing
	elif str(faults[0].on) != "":
		var plain := faults.filter(func(x): return str(x.on) == "")
		if plain.is_empty():
			return
		faults.erase(plain[0])
		faults.push_front(plain[0])
	if hit >= 0:
		pass
	elif int(faults[0].turn) == GONE:
		if not _someone_gone():
			return
	elif _turn < int(faults[0].turn):
		return
	var f: Dictionary = faults.pop_front()
	_busy_fault = true
	_say("fault", f.merged({"doing": doing}))
	_log("出岔子：%s %s %s" % [f.kind, f.secs, doing])
	_enter_state("fault_" + str(f.kind))
	match str(f.kind):
		"drop":
			if m.net.socket != null:  # 正在重连的时候手里没有连接
				m.net.socket.close()
			await get_tree().create_timer(0.2).timeout
		"sleep":
			# 切后台：引擎停转，socket 没人收，回来以后系统发 RESUMED
			var nk := get_tree().root.get_node("Nakama")
			m.net.notification(NOTIFICATION_APPLICATION_PAUSED)
			m.process_mode = Node.PROCESS_MODE_DISABLED
			nk.process_mode = Node.PROCESS_MODE_DISABLED
			await get_tree().create_timer(f.secs).timeout
			m.process_mode = Node.PROCESS_MODE_INHERIT
			nk.process_mode = Node.PROCESS_MODE_INHERIT
			m.net.notification(NOTIFICATION_APPLICATION_RESUMED)
		"lobby":
			_lobby_at = _now() + float(f.secs)
			_pressed = {"page": "", "at": _now()}
			m.leave_to_lobby()
		"idle":
			await get_tree().create_timer(f.secs).timeout
		"quit":
			_say("quit")
			get_tree().quit(7)
			return
	_say("fault_over", {"kind": f.kind})
	_busy_fault = false
