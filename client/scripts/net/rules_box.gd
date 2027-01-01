extends Node
## 安装包里自带的规则（docs/WALK.md「规则装在包里」）：和服务器同一份 JS，在这台手机上跑，不连网也能过一辈子。
## 跑在自己的一个线程里，画面不等它；每一帧推它一下（_process），游戏切到后台没有帧了，日子自然停着。
## 存档整份写在 SAVE，切后台、关游戏时马上写一回。
##
## 给 lifeline_client.gd 用的是 seat()：和网页里的 TongsuiLocal 一样的几样，只是问话（rpcCall、joinMatch）要 await。
## 同一个 Wi‑Fi 里的第二台手机也从 seat("那台的号") 进来（rules_lan.gd）。
## 编译规则机、打规则包：bash native/build.sh linux && node web/build.mjs --box。两样缺一样就当没有，照旧连服务器。

const SafeFile := preload("res://scripts/net/safe_file.gd")
const CODE := "res://data/rules.js.gz"
const SAVE := "user://rules_save.json"
const NODE := "RulesBox"
## 存档多久看一回（秒）。房间自己三十秒才存一回，这里只是把变过的写下去
const DISK_EVERY := 3.0

signal failed(why: String)

## 日子过几倍快：只给机器人走一辈子用（tests/two_lives.gd 的 --fast）
var fast := 1
var save_path := SAVE
var _thread: Thread
var _wake := Semaphore.new()
var _lock := Mutex.new()
var _jobs: Array = []     ## 排着队的：{fn, a, b, back}
var _done := {}           ## back → 回话
var _out := {}            ## 谁 → 攒着的信（一段段 JSON 数组）
var _back := 0
var _quit := false
var _bad := ""
var _ready_now := false


static func available() -> bool:
	return ClassDB.class_exists("TongsuiRules") and FileAccess.file_exists(CODE)


## 全游戏就一台，头一回用到才装
static func the() -> Node:
	var root := (Engine.get_main_loop() as SceneTree).root
	var n := root.get_node_or_null(NODE)
	if n == null:
		n = (load("res://scripts/net/rules_box.gd") as GDScript).new()
		n.name = NODE
		root.add_child(n)
	return n


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_thread = Thread.new()
	_thread.start(_run, Thread.PRIORITY_NORMAL)


func _process(_d: float) -> void:
	_wake.post()
	if _bad != "":
		push_error("规则机：" + _bad)
		failed.emit(_bad)
		_bad = ""


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST]:
		save_now()


func _exit_tree() -> void:
	_lock.lock()
	_quit = true
	_lock.unlock()
	_wake.post()
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()


## 马上存，存完才回来（切到后台以后系统随时会把游戏收走）
func save_now() -> void:
	if not _ready_now or _quit:
		return
	var b := _push("boxDisk", "1", "")
	var until := Time.get_ticks_msec() + 1500
	while Time.get_ticks_msec() < until:
		if _take(b) != null:
			return
		OS.delay_msec(2)


## 谁的座位。"" 是这台手机的主人
func seat(who := "") -> Seat:
	return Seat.new(self, who)


class Seat extends RefCounted:
	var box: Node
	var who := ""
	func _init(b: Node, w: String) -> void:
		box = b
		who = w
	func rpcCall(id: String, json: String) -> String:
		return await box.ask("rpc", [who, id, json])
	func joinMatch(match_id: String, meta: String) -> bool:
		return await box.ask("join", [who, match_id, meta]) == "1"
	func sendMsg(op: int, json: String) -> void:
		box.tell("send", [who, op, json])
	func leaveMatch() -> void:
		box.tell("leave", [who])
	func drain() -> String:
		return box.drain(who)


func tell(what: String, args: Array) -> void:
	_push("boxCall", what, JSON.stringify(args), false)


## 问一句，等它回。规则机还在装的时候也能问，装好了就回
func ask(what: String, args: Array) -> String:
	var b := _push("boxCall", what, JSON.stringify(args))
	_wake.post()
	while is_inside_tree():
		var r: Variant = _take(b)
		if r != null:
			return r
		await get_tree().process_frame
	return ""


func drain(who := "") -> String:
	_lock.lock()
	var got: Array = _out.get(who, [])
	_out.erase(who)
	_lock.unlock()
	if got.is_empty():
		return ""
	if got.size() == 1:
		return got[0]
	# 几段数组接成一段
	return "[" + ",".join(got.map(func(s: String): return s.substr(1, s.length() - 2))) + "]"


func _push(fn: String, a: String, b: String, want := true) -> int:
	_lock.lock()
	_back += 1
	var n := _back
	_jobs.append({"fn": fn, "a": a, "b": b, "back": n if want else 0})
	_lock.unlock()
	_wake.post()
	return n


func _take(b: int) -> Variant:
	_lock.lock()
	var r: Variant = _done.get(b)
	_done.erase(b)
	_lock.unlock()
	return r


# ---------------- 下面都在那个线程里 ----------------

func _run() -> void:
	var js: RefCounted = ClassDB.instantiate("TongsuiRules")
	var code := FileAccess.get_file_as_bytes(CODE).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8()
	var bad: String = js.boot(code)
	code = ""
	if bad == "":
		bad = js.invoke("boxStart", FileAccess.get_file_as_string(save_path) if FileAccess.file_exists(save_path) else "", "")
		bad = bad if bad.begins_with("!") else ""
	_said(bad)
	_ready_now = bad == ""
	var last := Time.get_ticks_msec()
	var disk := last
	while true:
		_wake.wait()
		_lock.lock()
		var quit := _quit
		var jobs := _jobs
		_jobs = []
		_lock.unlock()
		for j: Dictionary in jobs:
			var r: String = js.invoke(j.fn, j.a, j.b)
			if r.begins_with("!"):
				_said(r)
			elif j.fn == "boxDisk" and r.length() > 1:
				SafeFile.store(save_path, r.substr(1))
			if j.back > 0:
				_lock.lock()
				_done[j.back] = r.substr(1) if r.begins_with("=") else ""
				_lock.unlock()
		if quit:
			if _ready_now:
				_disk(js, "1")
			break
		var now := Time.get_ticks_msec()
		if not _ready_now or now - last < 20:
			continue
		_mail(js.invoke("boxStep", str((now - last) * fast), ""))
		last = now
		if now - disk > DISK_EVERY * 1000.0:
			disk = now
			_disk(js, "")
	js = null


func _mail(r: String) -> void:
	if r.length() < 2:
		return
	if r.begins_with("!"):
		_said(r)
		return
	var d: Variant = JSON.parse_string(r.substr(1))
	if not d is Dictionary:
		return
	_lock.lock()
	for who: String in d:
		if who != "!":
			if not _out.has(who):
				_out[who] = []
			_out[who].append(d[who])
	_lock.unlock()
	if d.has("!"):
		_said("!" + str(d["!"]))


func _disk(js: RefCounted, now: String) -> void:
	var r: String = js.invoke("boxDisk", now, "")
	if r.begins_with("!"):
		_said(r)
	elif r.length() > 1:
		SafeFile.store(save_path, r.substr(1))


func _said(bad: String) -> void:
	if bad != "":
		_bad = bad.trim_prefix("!")
