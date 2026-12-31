extends RefCounted
## 两台手机连在一起：同一个 Wi-Fi（或者一个开热点另一个连上）里直接说话，不经过服务器。
## 找人：往自己所在网段的每一台问一声「在不在」，对方也开着就回话，不用填地址；找不着时能手填对方那串数。
## 说什么：一秒十五遍「我在哪、朝哪、在干什么」，丢了一两遍不要紧，下一遍里什么都有，所以不用重发。
## 两边共有的几样（谁领着、几岁、什么时辰）各带一个改过几回的数，谁的数大听谁的，不会一边一个样。
## 对方的位置晚一点点放（delay），在两遍当中匀着走；网越抖晚得越多。

const PORT := 47123
const RATE := 15.0
const MAGIC := 0x5457         ## "WT"
const VER := 1
const SIZE := 46
const LOST := 5.0             ## 多久没声就算断了（秒）

signal met(peer: Dictionary)
signal gone
signal clash                  ## 两个人选了同一个：小号让一让

var id := randi() | 1
var me := {}                  ## 我这会儿的样子，walk.gd 每帧写：{role, stage, pos, yaw, moving, call_n, climb_n, climb, fwd}
var shared := {"held": 0, "stage": 0, "light": 0}      ## held：0 没牵，1 青领着，2 梅领着
var stamps := {"held": 0, "stage": 0, "light": 0}
var peer := {}                ## 对方最近一遍
var on := false               ## 开没开始找
var linked := false
var rtt := -1.0               ## 来回多久（毫秒）
var lost_share := 0.0         ## 丢了几成
var port := PORT
## 弱网：只在试验时用。{lag 晚多少秒, jitter 抖多少秒, loss 丢几成}
var weather := {}

var _udp := PacketPeerUDP.new()
var _to := []                 ## [地址, 端口]
var _seq := 0
var _next := 0.0
var _scan := 0
var _hosts: PackedStringArray = []
var _heard := 0.0
var _got := []                ## 收到的位置：[对方的钟, pos, yaw, moving]
var _shift := INF             ## 对方的钟比我的快多少（取最早到的那几遍）
var _jit := 0.02
var _last_seq := -1
var _echo := [0, 0.0]
var _queue := []
var _now := 0.0


static func addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for a: String in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and int(a.get_slice(".", 1)) in range(16, 32)):
			out.append(a)
	return out


func open(p_port := PORT, to := []) -> bool:
	close()
	port = p_port
	if _udp.bind(port) != OK:
		return false
	on = true
	_to = to
	_hosts.clear()
	for a in addresses():
		var net := a.get_base_dir() if a.contains("/") else a.substr(0, a.rfind("."))
		for i in range(1, 255):
			var h := "%s.%d" % [net, i]
			if h != a:
				_hosts.append(h)
	return true


func close() -> void:
	_udp.close()
	on = false
	linked = false
	peer = {}
	_got.clear()
	_to = []
	_shift = INF
	_last_seq = -1


## 手填的：整串，或者只填最后一截
func aim(text: String) -> bool:
	text = text.strip_edges()
	if text.is_valid_int():
		var mine := addresses()
		if mine.is_empty():
			return false
		text = "%s.%s" % [mine[0].substr(0, mine[0].rfind(".")), text]
	if not text.is_valid_ip_address():
		return false
	_to = [text, PORT]
	return true


## 我这边改了一样共有的
func put(key: String, v: int) -> void:
	shared[key] = v
	stamps[key] = (int(stamps[key]) + 1) % 65536


func tick(delta: float) -> void:
	_now += delta
	if not on:
		return
	_flush()
	while _udp.get_available_packet_count() > 0:
		var pk := _udp.get_packet()
		_hear(pk, _udp.get_packet_ip(), _udp.get_packet_port())
	if linked and _now - _heard > LOST:
		linked = false
		_got.clear()
		_shift = INF
		_last_seq = -1
		gone.emit()
	_next -= delta
	if _next > 0.0:
		return
	_next = maxf(_next + 1.0 / RATE, 0.0)
	var pk := _pack()
	if not _to.is_empty():
		_send(pk, _to[0], _to[1])
	if not linked:       # 还没找着：一回问二十台，两秒不到问完一圈
		for i in mini(20, _hosts.size()):
			_send(pk, _hosts[_scan % _hosts.size()], PORT)
			_scan += 1


func _send(pk: PackedByteArray, host: String, p: int) -> void:
	if not weather.is_empty():
		if randf() < float(weather.get("loss", 0.0)):
			return
		_queue.append([_now + float(weather.get("lag", 0.0)) + randf() * float(weather.get("jitter", 0.0)), pk, host, p])
		return
	_udp.set_dest_address(host, p)
	_udp.put_packet(pk)


func _flush() -> void:
	for i in range(_queue.size() - 1, -1, -1):
		if float(_queue[i][0]) <= _now:
			_udp.set_dest_address(_queue[i][2], _queue[i][3])
			_udp.put_packet(_queue[i][1])
			_queue.remove_at(i)


func _pack() -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(SIZE)
	b.encode_u16(0, MAGIC)
	b.encode_u8(2, VER)
	b.encode_u32(3, id)
	b.encode_u16(7, _seq)
	_seq = (_seq + 1) % 65536
	b.encode_u32(9, int(_now * 1000.0))
	b.encode_u32(13, int(_echo[0]))
	b.encode_u16(17, clampi(int((_now - float(_echo[1])) * 1000.0), 0, 65535))
	b.encode_u8(19, (1 if me.get("role", "qing") == "mei" else 0) | (2 if me.get("moving", false) else 0) | (4 if me.get("fwd", true) else 0) | (8 if linked else 0))
	var pos: Vector3 = me.get("pos", Vector3.ZERO)
	b.encode_s16(20, clampi(roundi(pos.x * 100.0), -32000, 32000))
	b.encode_s16(22, clampi(roundi(pos.y * 100.0), -32000, 32000))
	b.encode_s16(24, clampi(roundi(pos.z * 100.0), -32000, 32000))
	b.encode_u8(26, posmod(roundi(float(me.get("yaw", 0.0)) / TAU * 256.0), 256))
	b.encode_u8(27, int(me.get("call_n", 0)) % 256)
	b.encode_u8(28, int(me.get("climb_n", 0)) % 256)
	b.encode_u8(29, int(me.get("climb", 0)))
	var k := 30
	for key: String in ["held", "stage", "light"]:
		b.encode_u8(k, int(shared[key]))
		b.encode_u16(k + 1, int(stamps[key]))
		k += 3
	return b


static func read(b: PackedByteArray) -> Dictionary:
	if b.size() != SIZE or b.decode_u16(0) != MAGIC or b.decode_u8(2) != VER:
		return {}
	var f := b.decode_u8(19)
	var out := {"id": b.decode_u32(3), "seq": b.decode_u16(7), "t": b.decode_u32(9) / 1000.0, "echo": b.decode_u32(13), "wait": b.decode_u16(17),
		"role": "mei" if f & 1 else "qing", "moving": bool(f & 2), "fwd": bool(f & 4), "heard": bool(f & 8),
		"pos": Vector3(b.decode_s16(20), b.decode_s16(22), b.decode_s16(24)) / 100.0, "yaw": b.decode_u8(26) / 256.0 * TAU,
		"call_n": b.decode_u8(27), "climb_n": b.decode_u8(28), "climb": b.decode_u8(29), "shared": {}, "stamps": {}}
	var k := 30
	for key: String in ["held", "stage", "light"]:
		out.shared[key] = b.decode_u8(k)
		out.stamps[key] = b.decode_u16(k + 1)
		k += 3
	return out


func _hear(b: PackedByteArray, ip: String, p: int) -> void:
	var q := read(b)
	if q.is_empty() or q.id == id:
		return
	if linked and q.id != peer.get("id", 0):
		return      # 已经有人了，别的不理
	_heard = _now
	_to = [ip, p]
	if _last_seq >= 0:
		var step := posmod(int(q.seq) - _last_seq, 65536)
		if step == 0 or step > 32768:
			return  # 迟到的旧话
		lost_share = lerpf(lost_share, 1.0 - 1.0 / step, 0.03 * step if step < 30 else 1.0)
	_last_seq = q.seq
	_echo = [int(q.t * 1000.0), _now]
	if int(q.echo) > 0:
		var r := _now * 1000.0 - float(q.echo) - float(q.wait)
		rtt = r if rtt < 0.0 else lerpf(rtt, r, 0.1)
	# 对方的钟：最早到的那遍路上最快，拿它当准；抖多少记下来，晚放多久跟着它走
	var off: float = q.t - _now
	if not is_finite(_shift) or off > _shift or absf(off - _shift) > 2.0:
		_shift = off
	else:
		_shift = lerpf(_shift, off, 0.004)
	_jit = lerpf(_jit, _shift - off, 0.5 if _shift - off > _jit else 0.01)
	_got.append([q.t, q.pos, q.yaw, q.moving])
	if _got.size() > 40:
		_got.pop_front()
	for key: String in shared:
		var ahead := posmod(int(q.stamps[key]) - int(stamps[key]), 65536)
		if ahead > 0 and ahead < 32768 or ahead == 0 and int(q.shared[key]) != int(shared[key]) and q.id > id:
			shared[key] = q.shared[key]
			stamps[key] = q.stamps[key]
	peer = q
	if q.role == me.get("role", "") and id < int(q.id):
		clash.emit()
	if not linked:
		linked = true
		met.emit(q)


## 晚放多久：两遍当中的空，加上网抖的那一点
func delay() -> float:
	return clampf(1.6 / RATE + _jit * 1.2, 0.10, 0.45)


## 对方这会儿该画在哪：{pos, yaw, moving}；还没有是空的
func where() -> Dictionary:
	if _got.is_empty():
		return {}
	var t := _now + _shift - delay()
	var n := _got.size()
	if t >= float(_got[n - 1][0]) or n == 1:
		var z: Array = _got[n - 1]
		if n > 1 and z[3]:
			var y: Array = _got[n - 2]
			var ahead := minf(t - float(z[0]), 0.25)
			var v: Vector3 = (z[1] - y[1]) / maxf(float(z[0]) - float(y[0]), 0.02)
			if v.length() < 8.0:
				return {"pos": z[1] + v * maxf(ahead, 0.0), "yaw": z[2], "moving": true}
		return {"pos": z[1], "yaw": z[2], "moving": z[3] and t - float(z[0]) < 0.3}
	for i in range(n - 1, 0, -1):
		if float(_got[i - 1][0]) <= t:
			var a: Array = _got[i - 1]
			var b: Array = _got[i]
			var u := (t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001)
			if (a[1] as Vector3).distance_to(b[1]) > 3.0:
				return {"pos": b[1], "yaw": b[2], "moving": false}
			return {"pos": (a[1] as Vector3).lerp(b[1], u), "yaw": lerp_angle(a[2], b[2], u), "moving": b[3]}
	return {"pos": _got[0][1], "yaw": _got[0][2], "moving": _got[0][3]}
