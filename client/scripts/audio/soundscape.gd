extends Node
## 河畔里的环境音。读 res://audio/soundscape.json（声景表），按「人在哪儿、几点钟、哪个年代、什么季节」
## 决定每个声音响不响、多响。两类：
##   beds   铺底的循环：空气、河水、鏊子、蝉、话匣子……人往哪儿走，哪儿的声音就近
##   shots  隔一阵响一下的：车铃、鸽哨、锅铲、船笛、快板……
## 声景表里每个声音都有五个人生阶段的密度：童年的声音密，老年的声音稀。
## 天气（weather.gd 的 kind：rain / snow / catkin / leaf，屋里的图是 ""）：
##   "weather": [...]      只在这些天气响（雨声、雪天的风）
##   "not_weather": [...]  这些天气不响（下雨没有蝉、没有鸽哨）
##   "weather_gain": {天气: 倍数}  这个天气少一点（单发既更少也更轻）
##   表顶上的 "weather_db": {天气: dB}  这个天气整体多响（下雪 -3.5：世界静了），天气自己的声音不算在内
##   "sway": [秒, 最低]  一阵大一阵小（雨）：音量在「最低」和 1 之间慢慢起落，一个来回大约这么多秒
## 左右和远近：声音有自己的位置。写了 "from": [点位 id] 的就在那几个点位上（油锅在早点摊、风琴在转马那儿），
##   走开 "ref" 像素小一半；没写的单发在它那片地方里随便找个位置。有位置的声音走一条「道」（Lane）：
##   一条自己的总线，挂着声像和低通——偏左偏右，远了先闷后小，隔着墙再闷一层。
## 现场的音乐（"music": true）响着的时候，music_near 告诉导演让配乐退下去。
## 屋子（spaces）和脚底下（floors）也写在声景表里：space_at / floor_at。

const DIR := "res://audio/amb/"
const TABLE := "res://audio/soundscape.json"
const BUS := "Ambience"
const SILENT := -60.0
const ROOM := "Room"            ## 单发和有位置的声音先过这条总线：屋里的回声挂在这儿
const LANES := 8                ## 同时最多几个有位置的声音（前三条给循环，后五条给单发）
const BED_LANES := 3
const PAN_WIDTH := 950.0        ## 偏出这么多像素（半个屏幕）就到最边上
const PAN_MAX := 0.8            ## 不推到底：戴耳机时一只耳朵全空很难受
const FAR_LEN := 1150.0         ## 每远这么多像素，高频的截止点掉到 1/e
const WALL := 0.35              ## 隔着墙，截止点再乘这么多
const OWN_ZONE := {"qing": "own_left", "mei": "own_right"}     ## 谁的铺子在哪边（world3d/ownshop3d.gd 的 AT）
const STAGES := ["child", "teen", "young", "middle", "old"]

var table: Dictionary = {}
var active := false
var is_setup := false

var _zones: Array = []          ## [{id, rect}]
var _indoor: Array = []
var _reach := 420.0
var _beds: Array = []           ## [{cfg, player, db}]
var _shots: Array = []          ## [{cfg, wait, last}]
var _pool: Array[AudioStreamPlayer] = []
var _pool_i := 0
var _cache: Dictionary = {}
var _minute := -1.0
var _clock := 0.0
var _zw: Dictionary = {}        ## 按 reach 缓存的地点分量。挪动超过 STIR 才重算：每帧把所有地方过十几遍，曾占早市脚本的四分之一
var _zw_at := Vector2.INF       ## 上回算的时候人在哪儿
const STIR := 8.0               ## 像素，不到十厘米：音量差不出一个听得见的数，底下还有一层慢慢靠过去
var shops := {}                 ## 自己的店：哪一片地方 → 开的是哪种店（观察者照 WORLD.part_work 递来）。声景表里写 shop_<哪种店>
var _weather := ""
var _weather_db: Dictionary = {}
var _spots: Dictionary = {}     ## 点位 id -> 位置
var _space: Dictionary = {}     ## 地点 -> 哪种屋子（spaces 的键）
var _floor: Dictionary = {}     ## 地点 -> 脚底下是什么（floors 的键）
var _lanes: Array[Lane] = []
var _here := Vector2.ZERO       ## 听的人在哪儿
var muted: Array = []           ## 这会儿不响的现场音乐：放着地方的歌，由它顶掉（song_book.gd 的 instead_of）
var music_near := 0.0           ## 现场的音乐有多近（0~1）


## 一条道：一条总线，挂声像和低通。声音放着的时候人在走，左右和远近每帧跟着变
class Lane:
	var bus := ""
	var pan: AudioEffectPanner
	var cut: AudioEffectLowPassFilter
	var at := Vector2.ZERO
	var wall := false
	var player: AudioStreamPlayer = null

	func busy() -> bool:
		return player != null and player.playing

	func aim(from: Vector2) -> void:
		var dx := at.x - from.x
		pan.pan = clampf(dx / PAN_WIDTH, -1.0, 1.0) * PAN_MAX
		cut.cutoff_hz = clampf(18000.0 * exp(-absf(dx) / FAR_LEN) * (WALL if wall else 1.0), 700.0, 18000.0)


func setup(map: Dictionary) -> void:
	is_setup = true
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TABLE)) if FileAccess.file_exists(TABLE) else null
	table = parsed if parsed is Dictionary else {}
	_indoor = table.get("indoor", [])
	_reach = float(table.get("reach", 420.0))
	_weather_db = table.get("weather_db", {})
	_zones.clear()
	for z in map.get("zones", []):
		_zones.append({"id": str(z.id), "rect": Rect2(z.rect[0], z.rect[1], z.rect[2], z.rect[3])})
	_spots.clear()
	for s in map.get("spots", []):
		_spots[str(s.id)] = Vector2(s.at[0], s.at[1])
	_space.clear()
	for k in table.get("spaces", {}):
		for z in table.spaces[k].get("zones", []):
			_space[z] = k
	_floor.clear()
	for k in table.get("floors", {}):
		for z in table.floors[k]:
			_floor[z] = k
	_make_lanes()
	if _beds.is_empty():
		for cfg in table.get("beds", []):
			var p := AudioStreamPlayer.new()
			p.bus = BUS
			p.volume_db = SILENT
			add_child(p)
			_beds.append({"cfg": cfg, "player": p, "db": SILENT, "phase": randf() * TAU})
		for cfg in table.get("shots", []):
			var every: Array = cfg.get("every", [20, 40])
			_shots.append({"cfg": cfg, "wait": randf_range(0.3, 1.0) * float(every[1]), "last": -99.0})
		for i in LANES - BED_LANES:  # 每条单发的道配一个播放器
			var p := AudioStreamPlayer.new()
			p.bus = _lanes[BED_LANES + i].bus
			add_child(p)
			_pool.append(p)
			_lanes[BED_LANES + i].player = p


## 总线：Lane0…7 → Room（屋里的回声）→ Ambience。只建一次，导演重进了就接着用
func _make_lanes() -> void:
	if not _lanes.is_empty():
		return
	_bus(ROOM, BUS)
	for i in LANES:
		var l := Lane.new()
		l.bus = "Lane%d" % i
		var b := _bus(l.bus, ROOM)
		if AudioServer.get_bus_effect_count(b) == 0:
			var cut := AudioEffectLowPassFilter.new()
			cut.resonance = 0.4
			AudioServer.add_bus_effect(b, cut)
			AudioServer.add_bus_effect(b, AudioEffectPanner.new())
		l.cut = AudioServer.get_bus_effect(b, 0)
		l.pan = AudioServer.get_bus_effect(b, 1)
		_lanes.append(l)


static func _bus(bus_name: String, send: String) -> int:
	var i := AudioServer.get_bus_index(bus_name)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus_name)
		AudioServer.set_bus_send(i, send if AudioServer.get_bus_index(send) >= 0 else "Master")
	return i


func _load(file: String, loop := false) -> AudioStream:
	if _cache.has(file):
		return _cache[file]
	var path := DIR + file + ".ogg"
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	if s is AudioStreamOggVorbis:
		s.loop = loop
	_cache[file] = s
	return s


## 人在 pos 时，各个地点的分量：在里面是 1，出去之后按 reach 衰减
func zone_weights(pos: Vector2, reach: float) -> Dictionary:
	var w := {}
	var inside := 0.0
	for z in _zones:
		var r: Rect2 = z.rect
		var d := Vector2(maxf(maxf(r.position.x - pos.x, pos.x - r.end.x), 0.0), maxf(maxf(r.position.y - pos.y, pos.y - r.end.y), 0.0)).length()
		var v := clampf(1.0 - d / reach, 0.0, 1.0)
		w[z.id] = v * v
		if shops.has(z.id):
			w[shops[z.id]] = maxf(v * v, float(w.get(shops[z.id], 0.0)))
		if z.id in _indoor:
			inside = maxf(inside, clampf(1.0 - d / 90.0, 0.0, 1.0))
	w["in"] = inside
	w["out"] = 1.0 - inside
	w["far"] = 1.0 if zone_at(pos) in table.get("far", []) else 0.0   # 离城远：只有写了 wild 的声音还算 out
	return w


func zone_at(pos: Vector2) -> String:
	for z in _zones:
		if (z.rect as Rect2).has_point(pos):
			return z.id
	return ""


func is_indoor(pos: Vector2) -> bool:
	return zone_at(pos) in _indoor


## 这儿是哪种屋子：声景表 spaces 里的一项（size / damp / wet）；室外是空的
func space_at(pos: Vector2) -> Dictionary:
	var k: Variant = _space.get(zone_at(pos))
	return table.spaces[k] if k != null else {}


## 脚底下踩的是什么（floors 的键）。室外下雨踩水、下雪踩雪
func floor_at(pos: Vector2, weather := "") -> String:
	var z := zone_at(pos)
	if not z in _indoor:
		if weather == "snow":
			return "snow"
		if weather == "rain":
			return "wet"
	return str(_floor.get(z, "concrete" if z in _indoor else "asphalt"))


## 写了 from 的声音这会儿在哪个点位：同一张图上离得最近的那个。没有就是 INF
func _source(cfg: Dictionary, pos: Vector2) -> Vector2:
	var best := Vector2.INF
	for id in cfg.get("from", []):
		var at: Variant = _spots.get(id)
		if at != null and absf(at.y - pos.y) < 700.0 and (best == Vector2.INF or absf(at.x - pos.x) < absf(best.x - pos.x)):
			best = at
	return best


## 走远了小多少：ref 像素小一半，再远接着小
static func _falloff(cfg: Dictionary, d: float) -> float:
	return 1.0 / (1.0 + pow(d / float(cfg.get("ref", 600.0)), 1.5))


## 没写 from 的单发：在它最响的那片地方里随便找个位置，离人别太远
func _roam(cfg: Dictionary, pos: Vector2) -> Vector2:
	var zw: Dictionary = _zw.get(float(cfg.get("reach", _reach)), {})
	var best := 0.0
	var rect := Rect2(pos - Vector2(900.0, 0.0), Vector2(1800.0, 1.0))
	for z in _zones:
		var w := maxf(float(cfg.zones.get(z.id, 0.0)), float(cfg.zones.get(shops.get(z.id, ""), 0.0))) * float(zw.get(z.id, 0.0))
		if w > best:
			best = w
			rect = z.rect
	var lo := maxf(rect.position.x, pos.x - 1100.0)
	var hi := maxf(lo, minf(rect.end.x, pos.x + 1100.0))
	return Vector2(randf_range(lo, hi), pos.y)


## 人在屋里、声音在外头（或者隔壁屋）：隔着墙
func _walled(from: Vector2, at: Vector2) -> bool:
	var a := zone_at(from)
	var b := zone_at(Vector2(at.x, from.y))
	return a != b and (a in _indoor or b in _indoor)


static func _hours(cfg: Dictionary, minute: float) -> float:
	if not cfg.has("hours"):
		return 1.0
	var best := 0.0
	for win in cfg.hours:
		best = maxf(best, clampf(minf(minute - float(win[0]), float(win[1]) - minute) / 20.0 + 0.25, 0.0, 1.0))
	return best


## 天气对这个声音的倍数：0 是不响
func _weather_gain(cfg: Dictionary) -> float:
	if cfg.has("weather") and not _weather in cfg.weather:
		return 0.0
	if cfg.has("not_weather") and _weather in cfg.not_weather:
		return 0.0
	var g: Variant = cfg.get("weather_gain", {})
	return float(g.get(_weather, 1.0)) if g is Dictionary else 1.0


## 这个天气整体压多少 dB。天气自己的声音（写了 weather 的）不压
func _hush(cfg: Dictionary) -> float:
	return 0.0 if cfg.has("weather") else float(_weather_db.get(_weather, 0.0))


func _weight(cfg: Dictionary, pos: Vector2, minute: float, stage_i: int, season: String) -> float:
	if cfg.has("seasons") and not season in cfg.seasons:
		return 0.0
	var stages: Array = cfg.get("stages", [1, 1, 1, 1, 1])
	var f := float(stages[clampi(stage_i, 0, stages.size() - 1)]) * _hours(cfg, minute) * _weather_gain(cfg)
	if f <= 0.0:
		return 0.0
	var reach := float(cfg.get("reach", _reach))
	if not _zw.has(reach):
		_zw[reach] = zone_weights(pos, reach)
	var zw: Dictionary = _zw[reach]
	var best := 0.0
	for zid in cfg.get("zones", {}):
		if zid == "out" and float(zw.far) > 0.0 and not cfg.get("wild", false):
			continue
		best = maxf(best, float(cfg.zones[zid]) * float(zw.get(zid, 0.0)))
	return f * best


## 换了店、开张、关门。part 是 WORLD.part_work；两个人一起守一间的，在店主那边
func keep_shops(part: Dictionary) -> void:
	var now := {}
	for role: String in OWN_ZONE:
		var v: Variant = part.get(role)
		var s: Variant = (v as Dictionary).get("shop") if v is Dictionary else null
		if s is Dictionary and not bool((s as Dictionary).get("ta", false)) and str((s as Dictionary).get("k", "")) != "":
			now[OWN_ZONE[role]] = "shop_" + str((s as Dictionary).k)
	if now != shops:
		shops = now
		_zw_at = Vector2.INF


const EVERY := 0.06     ## 隔这么久才算一回（秒）：几十条声音各该多响，每帧重算听不出差别，手机上白白费电
var _owed := EVERY


## 每帧调用。pos：听的人在哪儿；minute：游戏时间；stage：人生阶段；season：spring/summer/autumn/winter；
## weather：rain / snow / catkin / leaf / ""（屋里的图没有天气）
func update(delta: float, pos: Vector2, minute: float, stage: String, season: String, school_day: bool, weather := "") -> void:
	_owed += delta
	if _owed < EVERY:
		return
	delta = _owed
	_owed = 0.0
	var stage_i := maxi(0, STAGES.find(stage))
	_weather = weather
	var prev := _minute
	_minute = minute
	_clock += delta
	if pos.distance_squared_to(_zw_at) > STIR * STIR:
		_zw.clear()
		_zw_at = pos
	_here = pos
	var near := 0.0
	for b in _beds:
		var w := _weight(b.cfg, pos, minute, stage_i, season) if active and not b.cfg.file in muted else 0.0
		var at := Vector2.INF
		if w > 0.0 and b.cfg.has("from"):
			at = _source(b.cfg, pos)
			if at != Vector2.INF:
				w *= _falloff(b.cfg, absf(at.x - pos.x))
		if b.cfg.get("music", false):
			near = maxf(near, w)
		if w > 0.0 and b.cfg.has("sway"):
			w *= _sway(b.cfg.sway, b.phase)
		var want := float(b.cfg.get("db", 0.0)) + _hush(b.cfg) + linear_to_db(w) if w > 0.003 else SILENT
		b.db = move_toward(b.db, want, 22.0 * delta)
		var p: AudioStreamPlayer = b.player
		if b.db <= SILENT + 0.5:
			if p.playing:
				p.stop()
			if b.has("lane"):
				b.lane.player = null
				b.erase("lane")
			continue
		if not p.playing:
			p.stream = _load(str(b.cfg.file), true)
			if p.stream == null:
				continue
			p.bus = BUS
			if at != Vector2.INF:
				for i in BED_LANES:
					if _lanes[i].player == null:
						_lanes[i].player = p
						b["lane"] = _lanes[i]
						p.bus = _lanes[i].bus
						break
			p.play(randf() * p.stream.get_length())
		p.volume_db = b.db
		if b.has("lane") and at != Vector2.INF:
			b.lane.at = at
			b.lane.wall = _walled(pos, at)
	music_near = clampf(near, 0.0, 1.0)
	for l in _lanes:
		if l.busy():
			l.aim(pos)
	if not active:
		return
	for s in _shots:
		var cfg: Dictionary = s.cfg
		if cfg.has("at"):
			if cfg.get("school_day", false) and not school_day:
				continue
			for at in cfg.at:
				if prev >= 0.0 and prev < float(at) and minute >= float(at) and _clock - s.last > 6.0:
					_fire(s, _weight(cfg, pos, float(at), stage_i, season))
			continue
		s.wait -= delta
		if s.wait > 0.0:
			continue
		var every: Array = cfg.get("every", [20, 40])
		s.wait = randf_range(float(every[0]), float(every[1]))
		var w := _weight(cfg, pos, minute, stage_i, season)
		if w > 0.02 and randf() < sqrt(w):
			_fire(s, w)


## 一阵大一阵小：两个不成整数比的慢正弦叠起来，听不出周期
func _sway(spec: Array, phase: float) -> float:
	var period := maxf(float(spec[0]), 1.0)
	var low := clampf(float(spec[1]) if spec.size() > 1 else 0.3, 0.0, 1.0)
	var u := 0.5 + 0.3 * sin(TAU * _clock / period + phase) + 0.2 * sin(TAU * _clock / (period * 0.37) + phase * 2.3)
	return lerpf(low, 1.0, clampf(u, 0.0, 1.0))


func _fire(s: Dictionary, w: float) -> void:
	if w <= 0.02:
		return
	var files: Array = s.cfg.files
	var n := randi() % files.size()
	if files.size() > 1 and n == int(s.get("file", -1)):
		n = (n + 1) % files.size()  # 同一条不连着放两回
	s["file"] = n
	var stream := _load(str(files[n]))
	if stream == null:
		return
	var at := _source(s.cfg, _here)
	if at != Vector2.INF:
		w *= _falloff(s.cfg, absf(at.x - _here.x))
		if w <= 0.02:
			return
	else:
		at = _roam(s.cfg, _here)
	var k := _pool_i
	for i in _pool.size():  # 找一个空闲的；都在响就顶掉最早的
		if not _pool[(_pool_i + i) % _pool.size()].playing:
			k = (_pool_i + i) % _pool.size()
			break
	_pool_i = (k + 1) % _pool.size()
	var p := _pool[k]
	var lane := _lanes[BED_LANES + k]
	lane.at = at
	lane.wall = _walled(_here, at)
	lane.aim(_here)
	p.stream = stream
	p.volume_db = float(s.cfg.get("db", -12.0)) + _hush(s.cfg) + linear_to_db(clampf(w, 0.05, 1.0))
	p.pitch_scale = randf_range(0.97, 1.03)
	p.play()
	s.last = _clock
