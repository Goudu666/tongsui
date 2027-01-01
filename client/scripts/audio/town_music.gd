extends Node
## 四面走的时候放的歌。一块地方一份歌单（audio/town.json 的 blocks），人在这一块里走，歌不断，只是声部多几样少几样：
##   街上全套；进了院子、胡同鼓轻下去；上了楼顶没有鼓；走到边上鼓先收，过了口子下一块的歌才起。
##   两个人走到一起，TA 那件乐器跟着近；牵着手，和声才进来。
## 一首歌全套放一遍，撤了鼓再放一遍，歇一阵，换下一首。刚走出去又走回来，原来那首接着放。
## 每首都在 D 上，前一首的尾音和后一首的头碰着也不打架。

const SongBook := preload("res://scripts/ui/song_book.gd")
const BUS := "TownMusic"
const DIR := "res://audio/songs/"
const OFF_DB := -60.0
const FULL_DB := -2.0                 ## 街上的声音是主角，歌比横版的时候退一点
const YIELD := 26.0                   ## 让到底的时候轻多少分贝
const REST := Vector2(16.0, 30.0)
const DARK := 1100.0                  ## 过了这个钟点算入夜，和 music_player.gd 一样
const DAWN := 330.0
const FADE_IN := 1.2

var edge := 0.0                       ## 离口子多近（0 还早，1 到了）：鼓先收
var still := 0.0                      ## 有人说话、看着别的：压几成
var yields := 0.0                     ## 跟前有人在唱戏、弹琴：歌让出来几成
var id := ""                          ## 正放着哪首
var half := ""                        ## 放到哪一遍：全套 full、撤了鼓 soft、歇着 rest

var _block := ""
var _lists := {}
var _wait := 0.0
var _gap := 0.8
var _t := 0.0
var _song := {}
var _names: Array = []
var _cur := {}
var _p: AudioStreamPlayer
var _sync: AudioStreamSynchronized
var _v := 0.0                         ## 这首开到几成
var _out := 0.0                       ## 正在收：几秒收完；0 没在收
var _n := 0                           ## 这一块第几首
var _kept := {}                       ## 哪一块 → 走的时候放到哪儿 {id, t, half, at}
var _clock := 0.0
var _back := 45.0
var _lpf: AudioEffectLowPassFilter
var _hz := 20500.0
var _next := {}
var _asked := ""                      ## 后台已经去读的那首


func _ready() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		var i := AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_send(i, "Music")
		AudioServer.add_bus_effect(i, AudioEffectLowPassFilter.new())
	_lpf = AudioServer.get_bus_effect(AudioServer.get_bus_index(BUS), 0)
	_p = AudioStreamPlayer.new()
	_p.bus = BUS
	add_child(_p)


## 换一块。wait 几秒以后新的才起，out 几秒收掉旧的，back 几秒以内回来算「接着放」
func go(block: String, lists: Dictionary, wait: float, out: float, back: float) -> void:
	_back = back
	if id != "" and _block != "":
		_kept[_block] = {"id": id, "t": _t, "half": half, "at": _clock}
	_block = block
	_lists = lists
	_n = 0
	edge = 0.0
	_wait = wait
	_gap = 0.0
	_out = out
	_next = {}
	var k: Dictionary = _kept.get(block, {})
	if not k.is_empty() and _clock - float(k.at) < back and str(k.id) != "":
		_next = k
	if id == "":
		_out = 0.0


func tick(delta: float, now: Dictionary) -> void:
	_clock += delta
	if id == "" or _out > 0.0 or _t > float(_song.seconds) - 8.0:      # 下一首先在后台读着
		_fetch(str(_next.id) if not _next.is_empty() else pick(str(now.get("stage", "childhood")), _n, dark(float(now.get("minute", 900.0)))))
	if _out > 0.0:
		_v = move_toward(_v, 0.0, delta / _out)
		if _v <= 0.0:
			_stop()
	elif id != "":
		_v = move_toward(_v, 1.0, delta / FADE_IN)
		_t += delta
		if _t >= float(_song.seconds):
			_t -= float(_song.seconds)
			if half == "full" and _has_drums():
				half = "soft"
			else:
				_stop()
				_gap = randf_range(REST.x, REST.y)
	if id == "" and _block != "":
		half = "rest"
		_wait -= delta
		_gap -= delta
		if _wait <= 0.0 and _gap <= 0.0:
			if not _next.is_empty():
				_start(str(_next.id), float(_next.t), str(_next.half))
				_next = {}
			else:
				_start(pick(str(now.get("stage", "childhood")), _n, dark(float(now.get("minute", 900.0)))))
				_n += 1
	if id != "":
		_push(delta, now)


static func dark(minute: float) -> bool:
	return minute >= DARK or minute < DAWN


## 这一块第 n 首放哪首：歌单里的 age 换成跟着岁数走的那几首。包里没有的跳过去
func pick(stage: String, n: int, night: bool) -> String:
	var age: String = {"childhood": "child"}.get(stage, stage)
	var all: Array = []
	for s: String in _lists.get("night" if night else "day", []):
		if s == "age":
			var k := 0
			while true:
				var q: Array = SongBook.turn(age, k, night)
				if int(q[1]) > 0:
					break
				all.append(q[0])
				k += 1
		else:
			all.append(s)
	all = all.filter(func(s: String) -> bool: return there(s))
	return "" if all.is_empty() else str(all[n % all.size()])


static func there(s: String) -> bool:
	return not SongBook.song(s).is_empty() and ResourceLoader.exists("%s%s_base.ogg" % [DIR, s])


func _fetch(s: String) -> void:
	if s == _asked or s == "":
		return
	_asked = s
	for n: String in SongBook.song(s).get("stems", []):
		var f := "%s%s_%s.ogg" % [DIR, s, n]
		if ResourceLoader.exists(f) and not ResourceLoader.has_cached(f):
			ResourceLoader.load_threaded_request(f)


func _has_drums() -> bool:
	return "drums" in _names


func _start(s: String, from := 0.0, part := "full") -> void:
	if s == "":
		_gap = 20.0
		return
	_asked = ""
	id = s
	half = part if part != "rest" else "full"
	_song = SongBook.song(s)
	_names = (_song.get("stems", []) as Array).filter(func(n: String) -> bool: return ResourceLoader.exists("%s%s_%s.ogg" % [DIR, s, n]))
	_sync = AudioStreamSynchronized.new()
	_sync.stream_count = _names.size()
	_cur = {}
	for i in _names.size():
		var f := "%s%s_%s.ogg" % [DIR, s, _names[i]]
		var o: AudioStream = ResourceLoader.load_threaded_get(f) if ResourceLoader.load_threaded_get_status(f) == ResourceLoader.THREAD_LOAD_LOADED else load(f)
		if o is AudioStreamOggVorbis:
			(o as AudioStreamOggVorbis).loop = true
		_sync.set_sync_stream(i, o)
		_sync.set_sync_stream_volume(i, OFF_DB)
	_p.stream = _sync
	_p.volume_db = OFF_DB
	_t = from
	_v = 0.0
	_p.play(from)


func _stop() -> void:
	_p.stop()
	_p.stream = null
	_sync = null
	id = ""
	_out = 0.0


## 各声部这会儿多响
func levels(now: Dictionary) -> Dictionary:
	var mix: Dictionary = now.get("mix", {})
	var near := float(now.get("near", 0.0))
	var held := bool(now.get("held", false))
	var mine := str(now.get("role", "qing"))
	var night := dark(float(now.get("minute", 900.0))) and "night" in _names
	var out := {}
	for n: String in _names:
		var db := float(mix.get(n, 0.0))
		match n:
			"drums":
				if half == "soft" or night:
					db = OFF_DB
				else:
					db += lerpf(0.0, -18.0, smoothstep(0.1, 1.0, edge))
			"night":
				db = (0.0 if night else OFF_DB)
			"he":
				db += 0.0 if held else lerpf(-26.0, -7.0, near)
			"qing", "mei":
				if n != mine:
					db += lerpf(-12.0, 0.0, near)
		out[n] = maxf(db, OFF_DB)
	return out


func _push(delta: float, now: Dictionary) -> void:
	var want := levels(now)
	for i in _names.size():
		var n: String = _names[i]
		var c := float(_cur.get(n, want[n]))
		c = move_toward(c, float(want[n]), delta * (40.0 if absf(c - float(want[n])) > 30.0 else 12.0))
		_cur[n] = c
		_sync.set_sync_stream_volume(i, c)
	_p.volume_db = FULL_DB + linear_to_db(maxf(_v, 0.0001)) - 9.0 * still - YIELD * yields
	var to := minf(float(now.get("cut", 20500.0)), lerpf(20500.0, 3200.0, smoothstep(0.3, 1.0, edge) * 0.8))
	_hz = exp(lerpf(log(_hz), log(to), 1.0 - exp(-delta * 2.5)))
	_lpf.cutoff_hz = _hz
