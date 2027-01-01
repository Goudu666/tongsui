extends Node
## 两台手机在同一个 Wi‑Fi 里（或者一个开热点、另一个连上）一起过：城开在其中一台的规则机里（rules_box.gd），不经过服务器。
##   开城的那台：host()。听着 PORT，来一个人就给 TA 一个座位（RulesBox.seat），存档留在这台。
##   另一台：look() 找附近的城，挑一座 knock() 得到 Guest；它和座位长得一样（rpcCall、joinMatch、sendMsg、leaveMatch、drain），
##   lifeline_client.gd 当成自己手边的规则用，断了照联机那一套退避重连。
## 找：往自己网段的每一台问一声（UDP），对方开着城就回一句自己是谁。说话走 TCP：一段 = 四个字节的长短 + JSON。
## 线上跑的只有这几样，别的一概不理：见 ALLOW 和 Guest 的几个函数。

const RulesBox := preload("res://scripts/net/rules_box.gd")
const Op := preload("res://scripts/net/protocol.gd")
const SafeFile := preload("res://scripts/net/safe_file.gd")
const PORT := 47124               ## 47123 是试走版两台手机直接说话用的（walk/link.gd）
const HAIL := "tongsui?"
const ANSWER := "tongsui!"
const ID_PATH := "user://lan_id"
const MOST := 2 * 1024 * 1024     ## 一段最长这么多字节，再长当坏的，挂断
const ALLOW := ["lifeline_join", "lifeline_open", "lifeline_list", "lifeline_past", "content_get", "server_info"]
const NODE := "RulesLan"

signal found(city: Dictionary)    ## 找着一座：{ip, name, id, code, v}。同一座换了样子会再来一回

var id := my_id()
var hosting := false
var my_name := ""
var waiting_code := ""            ## 开好了在等人的那条线的配对码：附近的人点一下就进来，不用抄
var port := PORT

var _tcp := TCPServer.new()
var _udp := PacketPeerUDP.new()
var _peers: Array[Wire] = []
var _seek := PacketPeerUDP.new()
var _seeking := false
var _ask: PackedStringArray = []
var _ask_at := 0


static func the() -> Node:
	var root := (Engine.get_main_loop() as SceneTree).root
	var n := root.get_node_or_null(NODE)
	if n == null:
		n = (load("res://scripts/net/rules_lan.gd") as GDScript).new()
		n.name = NODE
		root.add_child(n)
	return n


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## 这台手机的号：随便抽的一串，不带型号、名字。开城的那台靠它认出「还是 TA」
static func my_id() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--device="):
			return "lan-test-" + arg.trim_prefix("--device=").sha256_text().left(20)
	var saved := FileAccess.get_file_as_string(ID_PATH).strip_edges() if FileAccess.file_exists(ID_PATH) else ""
	if saved.length() >= 24:
		return saved
	var id := "lan-" + Crypto.new().generate_random_bytes(16).hex_encode()
	SafeFile.store(ID_PATH, id)
	return id


static func addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for a: String in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and int(a.get_slice(".", 1)) in range(16, 32)):
			out.append(a)
	return out


# ---------------- 开城的那台 ----------------

func host(p_name := "") -> bool:
	if p_name != "":
		my_name = p_name
	if hosting:
		return true
	if _tcp.listen(port) != OK:
		return false
	_udp.bind(port)           # 占不着就只能手填地址，不算开不了
	hosting = true
	return true


func unhost() -> void:
	hosting = false
	waiting_code = ""
	_tcp.stop()
	_udp.close()
	for w in _peers:
		_leave(w)
	_peers.clear()


func _leave(w: Wire) -> void:
	if w.who != "":
		RulesBox.the().seat(w.who).leaveMatch()
		w.who = ""
	w.close()


func _serve() -> void:
	while _udp.get_available_packet_count() > 0:
		var pk := _udp.get_packet()
		if pk.size() > 64 or pk.get_string_from_utf8() != HAIL:
			continue
		_udp.set_dest_address(_udp.get_packet_ip(), _udp.get_packet_port())
		_udp.put_packet((ANSWER + JSON.stringify({"name": my_name, "id": id.sha256_text().left(16), "code": waiting_code, "v": Op.VERSION})).to_utf8_buffer())
	while _tcp.is_connection_available():
		var c := _tcp.take_connection()
		if _peers.size() < 4:
			_peers.append(Wire.new(c))
	for i in range(_peers.size() - 1, -1, -1):
		var w := _peers[i]
		for d: Dictionary in w.read():
			_heard(w, d)
		if w.who != "":
			var mail: String = RulesBox.the().drain(w.who)
			if mail != "":
				w.say({"m": mail})
		if not w.alive():
			_leave(w)
			_peers.remove_at(i)


func _heard(w: Wire, d: Dictionary) -> void:
	if w.who == "":
		var hi := str(d.get("hi", ""))
		if hi.begins_with("lan-") and hi.length() in range(20, 65) and hi != id:
			# 同一台手机又连上来了：旧的那条没断干净，先放掉
			for other in _peers:
				if other != w and other.who == hi:
					_leave(other)
			w.who = hi
		return
	var a: Variant = d.get("a")
	if not a is Array:
		return
	var seat: RulesBox.Seat = RulesBox.the().seat(w.who)
	match [str(d.get("w", "")), a.size()]:
		["rpc", 2]:
			_answer(w, d, seat, "rpcCall" if str(a[0]) in ALLOW else "")
		["join", 2]:
			_answer(w, d, seat, "joinMatch")
		["send", 2]:
			seat.sendMsg(int(a[0]), str(a[1]))
		["leave", 0]:
			seat.leaveMatch()


func _answer(w: Wire, d: Dictionary, seat: RulesBox.Seat, what: String) -> void:
	var r: Variant = await seat.call(what, str(d.a[0]), str(d.a[1])) if what != "" else JSON.stringify({"__error": "这件事得在开城的那台手机上办"})
	if w.alive():
		w.say({"b": int(d.get("b", 0)), "r": r})


# ---------------- 找城的那台 ----------------

func look() -> void:
	_seek.close()
	_seek.bind(0)
	_seeking = true
	_ask = ["127.0.0.1"] if OS.has_feature("editor") or not OS.has_feature("mobile") else []
	_ask_at = 0
	for a in addresses():
		for i in range(1, 255):
			var h := "%s.%d" % [a.substr(0, a.rfind(".")), i]
			if h != a:
				_ask.append(h)


func stop_look() -> void:
	_seeking = false
	_seek.close()


func _process(_d: float) -> void:
	if hosting:
		_serve()
	if not _seeking:
		return
	while _seek.get_available_packet_count() > 0:
		var s := _seek.get_packet().get_string_from_utf8()
		var ip := _seek.get_packet_ip()
		if not s.begins_with(ANSWER):
			continue
		var d: Variant = JSON.parse_string(s.substr(ANSWER.length()))
		if d is Dictionary:
			found.emit({"ip": ip, "name": str(d.get("name", "")).left(12), "id": str(d.get("id", "")), "code": str(d.get("code", "")), "v": int(d.get("v", 0))})
	for i in mini(8, _ask.size()):     # 一秒问四百来台，一个网段半秒多问完一圈，再从头问
		_seek.set_dest_address(_ask[_ask_at % _ask.size()], port)
		_seek.put_packet(HAIL.to_utf8_buffer())
		_ask_at += 1


## 手填的：整串，或者只填最后那一截
static func address_of(text: String) -> String:
	text = text.strip_edges()
	if text.is_valid_int():
		var mine := addresses()
		return "" if mine.is_empty() else "%s.%s" % [mine[0].substr(0, mine[0].rfind(".")), text]
	return text if text.is_valid_ip_address() else ""


## 去敲那座城的门。返回座位；没开门是 null
func knock(ip: String, city_id := "") -> Guest:
	var g := Guest.new(self, ip, city_id)
	return g if await g.reopen() else null


class Wire extends RefCounted:
	var tcp: StreamPeerTCP
	var who := ""
	var _buf := PackedByteArray()
	var _out := PackedByteArray()

	func _init(c: StreamPeerTCP) -> void:
		tcp = c
		tcp.set_no_delay(true)

	func alive() -> bool:
		tcp.poll()
		return tcp.get_status() == StreamPeerTCP.STATUS_CONNECTED

	func close() -> void:
		tcp.disconnect_from_host()

	func say(d: Dictionary) -> void:
		var b := JSON.stringify(d).to_utf8_buffer()
		var head := PackedByteArray()
		head.resize(4)
		head.encode_u32(0, b.size())
		_out.append_array(head)
		_out.append_array(b)
		_push()

	func _push() -> void:
		if _out.is_empty():
			return
		var r := tcp.put_partial_data(_out)     # 写多少算多少：对面睡着了也不卡住这边的画面
		if r[0] == OK and int(r[1]) > 0:
			_out = _out.slice(int(r[1]))
		if _out.size() > MOST * 2:
			close()

	func read() -> Array:
		if not alive():
			return []
		_push()
		var n := tcp.get_available_bytes()
		if n > 0:
			var r := tcp.get_partial_data(n)
			if r[0] == OK:
				_buf.append_array(r[1])
		var out := []
		while _buf.size() >= 4:
			var size := _buf.decode_u32(0)
			if size > MOST:
				close()
				_buf.clear()
				break
			if _buf.size() < 4 + size:
				break
			var d: Variant = JSON.parse_string(_buf.slice(4, 4 + size).get_string_from_utf8())
			_buf = _buf.slice(4 + size)
			if d is Dictionary:
				out.append(d)
		return out


## 坐在别人城里的那一个。和 RulesBox.Seat 一样用
class Guest extends RefCounted:
	const WAIT := 8.0
	var lan: Node
	var ip := ""
	var city_id := ""
	var _w: Wire
	var _n := 0
	var _back := {}
	var _mail: PackedStringArray = []

	func _init(l: Node, p_ip: String, p_id: String) -> void:
		lan = l
		ip = p_ip
		city_id = p_id

	func alive() -> bool:
		return _w != null and _w.alive()

	func close() -> void:
		if _w != null:
			_w.close()
		_w = null

	## 连上（再连上）。那台换了地址，就照城的号重新找一圈
	func reopen() -> bool:
		if alive():
			return true
		if await _dial(ip):
			return true
		if city_id == "":
			return false
		var got := []
		var hear := func(c: Dictionary) -> void:
			if c.id == city_id:
				got.append(c.ip)
		lan.found.connect(hear)
		lan.look()
		await _until(func() -> bool: return not got.is_empty(), 3.0)
		lan.found.disconnect(hear)
		lan.stop_look()
		if got.is_empty() or not await _dial(got[0]):
			return false
		ip = got[0]
		return true

	func _dial(to: String) -> bool:
		close()
		var c := StreamPeerTCP.new()
		if c.connect_to_host(to, lan.port) != OK:
			return false
		await _until(func() -> bool:
			c.poll()
			return c.get_status() != StreamPeerTCP.STATUS_CONNECTING, 3.0)
		if c.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			c.disconnect_from_host()
			return false
		_w = Wire.new(c)
		_back.clear()
		_mail.clear()
		_w.say({"hi": lan.id})
		return true

	func _until(ok: Callable, most: float) -> void:
		var end := Time.get_ticks_msec() + int(most * 1000.0)
		while not ok.call() and Time.get_ticks_msec() < end:
			await lan.get_tree().process_frame

	func _pump() -> void:
		if _w == null:
			return
		for d: Dictionary in _w.read():
			if d.has("m"):
				_mail.append(str(d.m))
			elif d.has("b"):
				_back[int(d.b)] = d.get("r")

	func _call(what: String, a: Array) -> Variant:
		if not alive():
			return null
		_n += 1
		var n := _n
		_w.say({"b": n, "w": what, "a": a})
		await _until(func() -> bool:
			_pump()
			return _back.has(n) or not alive(), WAIT)
		var r: Variant = _back.get(n)
		_back.erase(n)
		return r

	func rpcCall(id: String, json: String) -> String:
		var r: Variant = await _call("rpc", [id, json])
		return r if r is String else JSON.stringify({"__error": "开城的那台手机没有回音，看看它是不是睡着了"})

	func joinMatch(match_id: String, meta: String) -> bool:
		return await _call("join", [match_id, meta]) == true

	func sendMsg(op: int, json: String) -> void:
		if alive():
			_w.say({"w": "send", "a": [op, json]})

	func leaveMatch() -> void:
		if alive():
			_w.say({"w": "leave", "a": []})

	func drain() -> String:
		_pump()
		if _mail.is_empty():
			return ""
		var parts: Array = Array(_mail).map(func(s: String): return s.substr(1, s.length() - 2))
		_mail.clear()
		return "[" + ",".join(parts) + "]"
