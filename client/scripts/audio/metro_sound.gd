extends Node
## 地铁的声音，也是地铁的钟：一趟车从隧道里先听见，到停稳、开门、关门、开走，每一步几秒写在 town.json 的 metro 里。
## 画面不用自己掐表：听 step 信号摆门，每帧问 along() 摆车，声音和画面就对得上。
##
## 怎么用（坐标都是场景里的）：
##   var metro := MetroSound.new(); add_child(metro)
##   metro.setup(ears, {"track": [车从哪头来, 往哪头去], "horns": [喇叭…], "gates": [闸机…]})    进站厅；ears 是 town_sound.gd
##   metro.come("gongyuan")          来一趟开往公园的（终点站的块名，见 say.json 的 lines）；自己一趟接一趟就 metro.auto = ["gongyuan", "laochang"]
##   metro.beep(闸机在哪)             刷卡过闸
##   metro.ride("zhongxin", 24)      上了车，开往哪一站、坐几秒；到了发 step("arrived")
##   metro.halt("gongyuan")          听见 step("arrived") 就叫它：车停在新站台上，往下照站台的钟开门、关门、开走；在这以前把 stop 改成这一站
##   metro.leave()                   出站回街上：接着叫 ears.enter(那一块, "地铁")
##
## step 依次是：train（听见了）seen（车头露出来）stop open shut go gone；车厢里是 off（开动）next（报下一站）arrived（停稳）open。

signal step(what: String)

const DIR := "res://audio/metro/"
const AMB := "res://audio/amb/"
const SAY := DIR + "say.json"
const PA_DB := -8.0
const TRAIN_DB := -1.0
const RIDE_DB := -4.0

var words := {}                       ## say.json：站名、两条线各有哪几站
var auto: Array = []                  ## 不空就自己一趟接一趟地来，轮着开往这几头
var stop := ""                        ## 这一站是哪一块的（换乘站多报一句）
var to := ""                          ## 眼前这趟开往哪儿
var t := -1.0                         ## 这一趟（或者这一程）走到第几秒；-1 没车。外头可以写：有人站在车门当中，画面那边就把它按住
var riding := 0.0                     ## 大于 0 是在车厢里：这一程一共几秒

var _ears: Node
var _at := {}
var _c := {}
var _horns: Array[AudioStreamPlayer3D] = []
var _near: AudioStreamPlayer          ## 车厢里的喇叭：就在头顶，没有左右
var _train: AudioStreamPlayer3D
var _ride: AudioStreamPlayer
var _door: AudioStreamPlayer3D
var _gate: AudioStreamPlayer3D
var _done := {}
var _idle := 12.0
var _gap := 4.0
var _n := 0


func _init() -> void:
	words = JSON.parse_string(FileAccess.get_file_as_string(SAY))


func setup(ears: Node, where: Dictionary, here := "") -> void:
	_ears = ears
	_at = where
	_c = ears.table.metro
	stop = here
	for p: Vector3 in where.get("horns", []):
		var h: AudioStreamPlayer3D = ears._voice(ears.AIR)
		h.position = p
		h.unit_size = 5.0
		h.max_distance = 60.0
		h.volume_db = PA_DB
		_horns.append(h)
	_train = ears._voice(ears.AIR)
	_train.unit_size = 7.0
	_train.max_distance = 160.0
	_door = ears._voice(ears.AIR)
	_door.volume_db = -5.0
	_door.unit_size = 3.5
	_door.max_distance = 50.0
	_gate = ears._voice(ears.AIR)
	_gate.volume_db = -5.0
	_gate.unit_size = 2.0
	_gate.max_distance = 20.0
	_near = AudioStreamPlayer.new()
	_near.bus = ears.AIR
	_near.volume_db = -12.0
	add_child(_near)
	_ride = AudioStreamPlayer.new()
	_ride.bus = ears.AIR
	_ride.volume_db = -60.0
	add_child(_ride)
	ears.enter("metro", "地铁")
	ears.inside = "metro_hall"


## 来一趟开往 end 的车
func come(end: String) -> void:
	to = end
	riding = 0.0
	t = 0.0
	_done = {}


## 上车往 next 那一站去
func ride(next: String, seconds := 0.0) -> void:
	to = next
	riding = maxf(seconds, float(_c.ride.least))
	t = 0.0
	_done = {}
	_ears.inside = "metro_car"
	for p in _horns + [_train, _door]:
		p.stop()
	_ride.stream = load(AMB + "metro_ride.ogg")
	(_ride.stream as AudioStreamOggVorbis).loop = true
	_ride.play()


## 坐到站了：车停在新站台上，接着按站台那张钟开门、嘀嘀嘀、关门、开走。end 是这趟车的终点
func halt(end: String) -> void:
	to = end
	riding = 0.0
	t = float(_c.stop)
	_done = {}
	for k: String in ["chime", "say", "train", "seen", "stop"]:
		_done[k] = true
	_ride.stop()
	_train.stop()
	_ears.inside = "metro_hall"


func beep(at: Vector3) -> void:
	_gate.position = at
	_play(_gate, AMB + "metro_gate.ogg")


func leave() -> void:
	t = -1.0
	riding = 0.0
	auto = []
	_ears.inside = ""
	for p: Node in _horns + [_train, _door, _gate, _ride, _near]:
		p.queue_free()
	_horns.clear()
	queue_free()


## 车在轨道上走到哪儿了：-1 还在来的那头隧道里，0 停在站台，1 走没了。画面的车照它摆
func along() -> float:
	if riding > 0.0 or t < 0.0:
		return 0.0 if riding > 0.0 else -1.0
	if t < float(_c.stop):
		return -pow(1.0 - clampf((t - float(_c.seen)) / (float(_c.stop) - float(_c.seen)), 0.0, 1.0), 2.0)
	return pow(clampf((t - float(_c.go)) / (float(_c.gone) - float(_c.go)), 0.0, 1.0), 2.0)


## 车厢里跑得多快：0 停着，1 最快。晃、窗外的灯照它走
func speed() -> float:
	if riding <= 0.0:
		return 0.0
	return smoothstep(0.0, float(_c.ride.up), t) * (1.0 - smoothstep(riding - float(_c.ride.down), riding, t))


func _process(delta: float) -> void:
	if _ears == null:
		return
	if t < 0.0:
		_wait(delta)
		return
	t += delta
	if riding > 0.0:
		_riding()
	else:
		_coming()


func _wait(delta: float) -> void:
	_idle -= delta
	if _idle <= 0.0:
		_idle = randf_range(_c.idle[0], _c.idle[1])
		_say(["mind", "in"][randi() % 2])
	if not auto.is_empty():
		_gap -= delta
		if _gap <= 0.0 and not _talking():
			come(auto[_n % auto.size()])
			_n += 1


func _coming() -> void:
	if _on("chime"):
		_say("chime")
	if _on("say"):
		_say("to_" + to)
	if _on("train"):
		_play(_train, AMB + "metro_in.ogg", TRAIN_DB)
		step.emit("train")
	if _on("seen"):
		step.emit("seen")
	if _on("stop"):
		step.emit("stop")
	if _on("open"):
		_doors("metro_door_open")
		step.emit("open")
	if _swaps(stop) and _on("swap"):
		_say("swap")
	if _on("warn"):
		_say("shut")
	if _on("beep"):
		_play(_door, DIR + "beeps.ogg")
	if _on("shut"):
		_doors("metro_door_shut")
		step.emit("shut")
	if _on("go"):
		_play(_train, AMB + "metro_out.ogg", TRAIN_DB)
		step.emit("go")
	var road: Array = _at.get("track", [Vector3(-40, 0, 0), Vector3(40, 0, 0)])
	var s := along()
	var mid: Vector3 = (road[0] + road[1]) * 0.5
	_train.position = mid.lerp(road[0], -s) if s < 0.0 else mid.lerp(road[1], s)
	_door.position = mid
	if _on("gone"):
		t = -1.0
		_gap = randf_range(_c.gap[0], _c.gap[1])
		_idle = maxf(_idle, 6.0)
		step.emit("gone")


func _riding() -> void:
	var v := speed()
	_ride.pitch_scale = lerpf(0.72, 1.06, v)
	_ride.volume_db = RIDE_DB + lerpf(-22.0, 0.0, pow(v, 0.5))
	if _past("off", 0.05):
		step.emit("off")
	if _past("ding", float(_c.ride.next) - 1.7):
		_play(_near, DIR + "ding.ogg")
	if _past("next", float(_c.ride.next)):
		_play(_near, DIR + "say_next_%s.ogg" % to)
		step.emit("next")
	if _past("at", riding - float(_c.ride.at)):
		_play(_near, DIR + "say_at_%s.ogg" % to)
	if _past("arrived", riding):
		_ride.stop()
		step.emit("arrived")
	if _past("open", riding + 0.9):
		_play(_near, AMB + "metro_door_open.ogg")
		step.emit("open")


func _swaps(at: String) -> bool:
	var open: Array = _ears.table.eras.get(_ears.era, {}).get("lines", [])          # 二号线 2010 年以后才通，没通的时候不报换乘
	return open.filter(func(n: String) -> bool: return at in words.lines[n]).size() > 1


func _on(k: String) -> bool:
	return _past(k, float(_c[k]))


func _past(k: String, when: float) -> bool:
	if t < when or _done.has(k):
		return false
	_done[k] = true
	return true


func _talking() -> bool:
	return not _horns.is_empty() and _horns[0].playing


func _say(what: String) -> void:
	for h in _horns:
		_play(h, DIR + ("chime" if what == "chime" else "say_" + what) + ".ogg")


func _doors(what: String) -> void:
	_play(_door, AMB + what + ".ogg")


func _play(p: Node, file: String, db := INF) -> void:
	if not ResourceLoader.exists(file):
		return
	p.set("stream", load(file))
	if db != INF:
		p.set("volume_db", db)
	p.call("play")
