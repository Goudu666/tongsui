extends Node
## 四面走的街上的声音：什么东西在哪儿响，离多远、在哪一边、隔没隔着墙，人走到哪儿脚底下是什么地。
## 表在 audio/town.json（地点、钟点、响度、每块地方放哪几首歌都写在那儿），这里只管照着放。
##
## 走路那边这么用（不引用别的目录，要知道的都由它递进来）：
##   var ears := TownSound.new(); add_child(ears); ears.setup(air.world, 总平面图)
##   ears.enter("hepan")                     进了哪一块；走到边界换场时再叫一回，第二个参数写怎么去的（"走"、"地铁"）
##   ears.tick(delta, {me, ta, cam, minute, weather, season, stage, role, held, people})      每帧
##   ears.step(脚落在哪, 跑没跑, 是不是小孩)      脚真落地的那一下
##   ears.inside = "metro_hall"              进了屋、进了站：不看平面图，回声、底子声、脚底下的地照 insides 那一行；出来写回 ""
##   ears.era = "now"                      这会儿是哪一套街景（总平面图「街景」的 id），在 enter 前头写；同一块换了年代，再 enter 一回就照新的摆
##   ears.nearing(离口子几米)                 可有可无：快走到边上了，鼓先收；写了 mouths 的自己会算
##
## 耳朵放在镜头和人当中、朝镜头的方向：声音在画面左边就从左边来，远近照人算。
## 声音的路上隔着房子闷一大截，隔着院墙闷一点；胡同窄，带一点短回声，楼顶上没有。

const Mix := preload("res://scripts/audio/mix_table.gd")
const TownMusic := preload("res://scripts/audio/town_music.gd")
const TownHands := preload("res://scripts/audio/town_hands.gd")
const TABLE := "res://audio/town.json"
const AMB := "res://audio/amb/"
const AUDIO := "res://audio/"           ## 表里名字带斜杠的（sfx/waltz_a）从这儿找
const SFX := "res://audio/sfx/"
const SETTINGS := "user://audio.cfg"
const AIR := "Town"                   ## 街上的声音走这条总线（带这会儿的回声），再进 Ambience
const FEET := "TownFeet"              ## 脚步、手上的活
const AIR_DB := 3.0                   ## 街上的东西整体垫高多少：录音棚里量的，走着的时候比歌低五六分贝
const BED_DB := 0.5
const VOICES := 12                    ## 单发最多几条一起响
const OPEN_HZ := 20500.0
const WALL := [-4.5, 2600.0]          ## 隔着院墙：轻几分贝、只剩多少赫兹以下
const HOUSE := [-9.0, 950.0]          ## 隔着房子
const FAR_OFF := [-3.0, 1900.0]       ## 隔壁街上传来的
const BEHIND := 2.0                   ## 在脑后的轻这么多
const TAKES := 5

var table := {}
var block := ""
var era := "old"                      ## 哪一套街景：old 九十年代、mil 千禧、now 现在。表里写了 era 的东西只在那几套里响
var music: TownMusic
var space := ""                       ## 人在哪种地方（表里 spaces 的名字）
var mouths: Array = []                ## 这一块通着的口子在哪（平面图上的 Vector2，走路那边换块时写）：离得近了鼓先收
var hushed := 1.0                     ## 街上的声音开几成（换场的时候收掉）
var inside := ""                      ## 不空就是在屋里、站里（表里 insides 的名字）：不看平面图，也不隔墙

var _world: Node3D
var _ear: AudioListener3D
var _hands: TownHands
var _houses: Array = []               ## [外框, 檐口高, 方框]
var _walls: Array = []                ## [一头, 另一头, 高]
var _near_houses: Array = []          ## 身边八十米以内的，隔没隔着墙只问这些
var _near_walls: Array = []
var _near_at := Vector2.INF
var _roads: Array = []                ## [一头, 另一头, 半宽, 名]
var _beds := {}                       ## 名字 → {p: 播放器, v: 现在开几成}
var _spots: Array = []                ## 这一块的东西，每样带着自己的播放器和钟
var _shots: Array[AudioStreamPlayer3D] = []
var _shot_i := 0
var _feet: Array[AudioStreamPlayer3D] = []
var _foot_i := 0
var _cache := {}
var _now := {}
var _room := {"room": 0.3, "damp": 0.7, "wet": 0.0, "late": 30.0}
var _turn := 0
var _laid := ""                       ## 眼下摆着的是哪一块、哪一套
var _fade := 1.0                      ## hushed 正往几成走
var _rate := 1.0


func _init() -> void:
	table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))


func setup(world: Node3D, plan := {}) -> void:
	_world = world
	_buses()
	_ear = AudioListener3D.new()
	world.add_child(_ear)
	_ear.make_current()
	music = TownMusic.new()
	add_child(music)
	_hands = TownHands.new()
	_hands.out = self
	add_child(_hands)
	for i in VOICES:
		_shots.append(_voice(AIR))
	for i in 6:
		_feet.append(_voice(FEET))
	_read(plan)


func _voice(bus: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = bus
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.attenuation_filter_db = -30.0
	p.attenuation_filter_cutoff_hz = OPEN_HZ
	p.max_db = 3.0
	_world.add_child(p)
	return p


func _buses() -> void:
	if AudioServer.get_bus_effect_count(0) == 0:      # 开炮那一声离得近，不挡一下会爆
		AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for n: String in ["Music", "Ambience", "Sfx"]:
		if AudioServer.get_bus_index(n) < 0:
			_bus(n, "Master")
			var cfg := ConfigFile.new()
			cfg.load(SETTINGS)
			var v := clampf(float(cfg.get_value("audio", n.to_lower(), 1.0)), 0.0, 1.0)
			AudioServer.set_bus_volume_db(AudioServer.get_bus_index(n), float(Mix.BUS_DB[n]) + linear_to_db(maxf(v, 0.0001)))
	for q: Array in [[AIR, "Ambience"], [FEET, "Sfx"]]:
		if AudioServer.get_bus_index(q[0]) < 0:
			_bus(q[0], q[1])
			var rv := AudioEffectReverb.new()
			rv.hipass = 0.15
			rv.wet = 0.0
			rv.dry = 1.0
			AudioServer.add_bus_effect(AudioServer.get_bus_index(q[0]), rv)


static func _bus(n: String, to: String) -> void:
	var i := AudioServer.bus_count
	AudioServer.add_bus(i)
	AudioServer.set_bus_name(i, n)
	AudioServer.set_bus_send(i, to)
	if n == AIR:
		AudioServer.set_bus_volume_db(i, AIR_DB)


func _read(plan: Dictionary) -> void:
	_houses.clear()
	_walls.clear()
	_roads.clear()
	var v := func(a: Array) -> Vector2: return Vector2(a[0], a[1])
	for q: Dictionary in plan.get("楼", []):
		var poly := PackedVector2Array()
		for a: Array in q["外框"]:
			poly.append(v.call(a))
		var box := Rect2(poly[0], Vector2.ZERO)
		for p in poly:
			box = box.expand(p)
		_houses.append([poly, float(q["檐口高"]), box.grow(0.1)])
	for q: Dictionary in plan.get("墙", []):
		var a: Vector2 = v.call(q["从"])
		var b: Vector2 = v.call(q["到"])
		_walls.append([a, b, float(q["高"]), Rect2(a, Vector2.ZERO).expand(b).grow(0.1)])
	var pts: Dictionary = plan.get("点", {})
	for q: Dictionary in plan.get("路", []):
		if pts.has(q["从"]) and pts.has(q["到"]):
			_roads.append([v.call(pts[q["从"]]), v.call(pts[q["到"]]), float(q["宽"]) * 0.5, str(q["名"])])


# ---------------------------------------------------------------- 一块一块 ----

## 进了哪一块。头一回直接响起来；从别处来的，先等那半秒黑过去
func enter(id: String, _how := "走") -> void:
	fade(1.0, 0.8)
	if _laid == id + era:
		return
	var first := block == ""
	block = id
	_laid = id + era
	_clear()
	var q: Dictionary = (table.blocks as Dictionary).get(id, {})
	for s: Dictionary in q.get("spots", []):
		if s.has("era") and not era in s.era:
			continue
		_spots.append({"s": s, "next": randf_range(0.3, float((s.get("every", [1, 4]) as Array)[1]) * 0.6), "loss": 0.0, "hz": OPEN_HZ, "v": 0.0, "p": null})
	hushed = 1.0 if first else 0.0
	var c: Dictionary = table.cross
	music.go(_laid, q.get("songs_" + era, q.get("songs", {})), 0.0 if first else float(c.wait), float(c.out), float(c.back))


## 街上的声音几秒之内开到几成（换场、进屋、上车）
func fade(to: float, seconds: float) -> void:
	_fade = to
	_rate = 1.0 / maxf(seconds, 0.05)


func nearing(metres: float) -> void:
	music.edge = 1.0 - clampf(metres / float(table.cross.warn), 0.0, 1.0)


func _clear() -> void:
	for q: Dictionary in _spots:
		if q.p != null:
			(q.p as Node).queue_free()
	_spots.clear()
	for p in _shots:
		p.stop()


# ---------------------------------------------------------------- 每帧 ----

func tick(delta: float, now: Dictionary) -> void:
	_now = now
	hushed = move_toward(hushed, _fade, delta * _rate)
	var me: Vector3 = now.me
	var cam: Node3D = now.cam
	_ear.global_transform = Transform3D(cam.global_transform.basis.orthonormalized(), cam.global_position.lerp(me + Vector3.UP * 1.9, 0.7))
	var here := Vector2(me.x, -me.z)
	space = where(here, me.y) if inside == "" else inside
	var sp: Dictionary = table.spaces[space] if inside == "" else table.insides[inside]
	if here.distance_to(_near_at) > 10.0:
		_gather(here)
	_step_echo(delta, sp.echo)
	_step_beds(delta, sp.beds)
	_step_spots(delta)
	_hands.watch_all(now.get("people", []), _ear.global_position, hushed)
	if not mouths.is_empty():
		var d := INF
		for p: Vector2 in mouths if inside == "" else []:
			d = minf(d, here.distance_to(p))
		nearing(d)
	var ta: Variant = now.get("ta")
	music.tick(delta, {"stage": now.get("stage", "childhood"), "role": now.get("role", "qing"), "minute": now.get("minute", 900.0), "mix": sp.mix, "cut": sp.get("cut", OPEN_HZ),
		"near": 1.0 - smoothstep(3.0, 14.0, me.distance_to(ta)) if ta is Vector3 else 0.0, "held": bool(now.get("held", false))})


## 人在哪种地方
func where(at: Vector2, high := 0.0) -> String:
	for k: String in table.spaces:
		var s: Dictionary = table.spaces[k]
		if s.has("over"):
			if high > float(s.over):
				return k
		elif not s.has("box") or _in(s.box, at):
			return k
	return "street"


static func _in(b: Array, at: Vector2) -> bool:
	return at.x >= float(b[0]) and at.x <= float(b[2]) and at.y >= float(b[1]) and at.y <= float(b[3])


## 这会儿响几成：钟点（头尾各半小时慢慢起落）、季节、天气
func share(s: Dictionary) -> float:
	var v := 1.0
	var w := str(_now.get("weather", ""))
	if s.has("only") and w != str(s.only):
		return 0.0
	if s.has("seasons") and not str(_now.get("season", "summer")) in s.seasons:
		return 0.0
	if w == "rain":
		v *= float(s.get("wet", 1.0))
	elif w == "snow":
		v *= float(s.get("snow", 1.0))
	if s.has("hours"):
		var m := fposmod(float(_now.get("minute", 900.0)), 1440.0)
		var in_it := 0.0
		for h: Array in s.hours:
			var a := 1.0 if float(h[0]) <= 0.0 else smoothstep(float(h[0]) - 15.0, float(h[0]) + 15.0, m)
			var b := 1.0 if float(h[1]) >= 1440.0 else 1.0 - smoothstep(float(h[1]) - 15.0, float(h[1]) + 15.0, m)
			in_it = maxf(in_it, a * b)
		v *= in_it
	return v


func _step_echo(delta: float, want: Dictionary) -> void:
	var k := 1.0 - exp(-delta * 4.0)
	for key: String in _room:
		_room[key] = lerpf(float(_room[key]), float(want[key]), k)
	for n: String in [AIR, FEET]:
		var b := AudioServer.get_bus_index(n)
		var on: bool = float(_room.wet) > 0.01
		if AudioServer.is_bus_effect_enabled(b, 0) != on:
			AudioServer.set_bus_effect_enabled(b, 0, on)
		if on:
			var rv: AudioEffectReverb = AudioServer.get_bus_effect(b, 0)
			rv.room_size = _room.room
			rv.damping = _room.damp
			rv.wet = _room.wet
			rv.predelay_msec = maxf(20.0, _room.late)


func _step_beds(delta: float, parts: Dictionary) -> void:
	var k := 1.0 - exp(-delta * 1.6)
	var more: Dictionary = table.eras.get(era, {}).get("beds", {})
	for n: String in table.beds:
		var s: Dictionary = table.beds[n]
		var want := share(s) * float(parts.get(n, 0.0)) * float(more.get(n, 1.0))
		var q: Dictionary = _beds.get(n, {})
		if q.is_empty():
			if want < 0.02 or not _ready_for(AMB + n):
				continue
			var p := AudioStreamPlayer.new()
			p.stream = _load(AMB + n, true)
			p.bus = "Ambience"
			p.volume_db = -60.0
			add_child(p)
			p.play(randf() * 10.0)
			q = {"p": p, "v": 0.0}
			_beds[n] = q
		q.v = lerpf(float(q.v), want, k)
		var p: AudioStreamPlayer = q.p
		if want < 0.02 and float(q.v) < 0.015:
			p.queue_free()
			_beds.erase(n)
			continue
		p.volume_db = float(s.db) + BED_DB + linear_to_db(maxf(float(q.v) * hushed, 0.0001))


# ---------------------------------------------------------------- 一样一样的东西 ----

func _step_spots(delta: float) -> void:
	_turn += 1
	var ear := _ear.global_position
	var tune := 0.0
	for i in _spots.size():
		var q: Dictionary = _spots[i]
		var s: Dictionary = q.s
		if s.has("around"):
			_step_around(q, s, ear, delta)
			continue
		var at := _spot_at(s, ear)
		var far: float = s.far
		var d := ear.distance_to(at)
		var v := share(s) if d < far else 0.0
		if d < far and (_turn + i) % 12 == 0:          # 隔没隔着墙不用每帧问
			var b := _between(ear, at)
			q["to"] = b
		var to: Array = q.get("to", [0.0, OPEN_HZ])
		if s.has("tune"):                              # 人家在唱、在弹：走近了，咱们的歌让开
			tune = maxf(tune, float(s.tune) * v * (1.0 - smoothstep(float(s.near) * 1.5, far * 0.55, d)) * db_to_linear(float(q.loss)))
		var k := 1.0 - exp(-delta * 5.0)
		q.loss = lerpf(float(q.loss), float(to[0]), k)
		q.hz = exp(lerpf(log(float(q.hz)), log(float(to[1])), k))
		if s.has("loop"):
			q.v = lerpf(float(q.v), v, 1.0 - exp(-delta * 2.5))
			if q.p == null:
				if v < 0.02 or not _ready_for(_path(s.loop)):
					continue
				q.p = _voice(AIR)
				(q.p as AudioStreamPlayer3D).stream = _load(_path(s.loop), true)
				(q.p as AudioStreamPlayer3D).unit_size = s.near
				(q.p as AudioStreamPlayer3D).max_distance = far
				(q.p as AudioStreamPlayer3D).position = at
				(q.p as AudioStreamPlayer3D).volume_db = -60.0
				(q.p as AudioStreamPlayer3D).play(randf() * 4.0)
			elif v < 0.02 and float(q.v) < 0.015:
				(q.p as Node).queue_free()
				q.p = null
				continue
			var p: AudioStreamPlayer3D = q.p
			p.position = at
			p.volume_db = float(s.db) + float(q.loss) - _back(at) + linear_to_db(maxf(float(q.v) * hushed, 0.0001))
			p.attenuation_filter_cutoff_hz = minf(float(q.hz), float(s.get("hz", OPEN_HZ)))
			continue
		if v < 0.02:
			continue
		q.next = float(q.next) - delta
		if float(q.next) <= 0.0:
			q.next = randf_range(s.every[0], s.every[1])
			if randf() < v:
				_shoot(_pick(q, s.shots), at, float(s.db) + float(q.loss) - _back(at), s.near, far, minf(float(q.hz), float(s.get("hz", OPEN_HZ))))
	music.yields = lerpf(music.yields, tune, 1.0 - exp(-delta * 1.5))


func _step_around(q: Dictionary, s: Dictionary, ear: Vector3, delta: float) -> void:
	q.next = float(q.next) - delta
	if float(q.next) > 0.0:
		return
	q.next = randf_range(s.every[0], s.every[1])
	if randf() >= share(s):
		return
	var a := randf() * TAU
	var r := randf_range(s.around[0], s.around[1])
	var high := float(s.get("high", 1.5))
	var up: bool = s.has("high")
	_shoot(_pick(q, s.shots), Vector3(ear.x + cos(a) * r, high, ear.z + sin(a) * r), float(s.db) + (0.0 if up else FAR_OFF[0]), s.near, s.far, 7000.0 if up else FAR_OFF[1])


func _spot_at(s: Dictionary, ear: Vector3) -> Vector3:
	if s.has("line"):
		var p := Geometry2D.get_closest_point_to_segment(Vector2(ear.x, -ear.z), Vector2(s.line[0][0], s.line[0][1]), Vector2(s.line[1][0], s.line[1][1]))
		return Vector3(p.x, float(s.line[2]), -p.y)
	return Vector3(s.at[0], s.at[2], -float(s.at[1]))


func _pick(q: Dictionary, files: Array) -> String:
	var k := randi() % files.size()
	if files[k] == q.get("last", "") and files.size() > 1:
		k = (k + 1) % files.size()
	q["last"] = files[k]
	return _path(files[k])


static func _path(n: String) -> String:
	return (AUDIO if "/" in n else AMB) + n


func _shoot(file: String, at: Vector3, db: float, near: float, far: float, hz: float, pitch := 1.0) -> void:
	if hushed < 0.05:
		return
	var p := _free(_shots)
	p.stream = _load(file)
	p.position = at
	p.unit_size = near
	p.max_distance = far
	p.volume_db = db + linear_to_db(hushed) + randf_range(-1.5, 1.0)
	p.attenuation_filter_cutoff_hz = hz
	p.pitch_scale = pitch * randf_range(0.97, 1.03)
	p.play()


func _free(pool: Array[AudioStreamPlayer3D]) -> AudioStreamPlayer3D:
	for p in pool:
		if not p.playing:
			return p
	_shot_i += 1
	return pool[_shot_i % pool.size()]


## 脑袋后头的东西轻一点、闷一点：两个喇叭分不出前后，只能这么告诉人
func _back(at: Vector3) -> float:
	var to := at - _ear.global_position
	return BEHIND * clampf(to.normalized().dot(_ear.global_transform.basis.z), 0.0, 1.0) if to.length() > 0.5 else 0.0


func _gather(here: Vector2) -> void:
	_near_at = here
	var r := Rect2(here, Vector2.ZERO).grow(80.0)
	_near_houses = _houses.filter(func(q: Array) -> bool: return r.intersects(q[2]))
	_near_walls = _walls.filter(func(q: Array) -> bool: return r.intersects(q[3]))


## 两点当中隔着什么：[轻几分贝, 只剩多少赫兹以下]。东西自己所在的、人所在的那栋不算
func _between(a3: Vector3, b3: Vector3) -> Array:
	var a := Vector2(a3.x, -a3.z)
	var b := Vector2(b3.x, -b3.z)
	var box := Rect2(a, Vector2.ZERO).expand(b)
	if inside != "":
		return [0.0, OPEN_HZ]
	for q: Array in _near_houses:
		if not box.intersects(q[2]) or Geometry2D.is_point_in_polygon(b, q[0]) or Geometry2D.is_point_in_polygon(a, q[0]):
			continue
		var poly: PackedVector2Array = q[0]
		for i in poly.size():
			if _cuts(a, b, a3.y, b3.y, poly[i], poly[(i + 1) % poly.size()], q[1]):
				return HOUSE
	for q: Array in _near_walls:
		if box.intersects(q[3]) and _cuts(a, b, a3.y, b3.y, q[0], q[1], q[2]):
			return WALL
	return [0.0, OPEN_HZ]


static func _cuts(a: Vector2, b: Vector2, ay: float, by: float, p: Vector2, q: Vector2, high: float) -> bool:
	var x: Variant = Geometry2D.segment_intersects_segment(a, b, p, q)
	return x != null and lerpf(ay, by, a.distance_to(x) / maxf(a.distance_to(b), 0.01)) < high


# ---------------------------------------------------------------- 脚步、手上的活 ----

## 脚底下是什么地：先看表里的框，再看是哪条路，下了道再看 floor_rest（公园的草地），都不是就是水泥
func floor_at(at: Vector3) -> String:
	if inside != "":
		return table.insides[inside].floor
	if at.y > 1.0:
		return "concrete"
	var p := Vector2(at.x, -at.z)
	for b: Array in table.floor_boxes:
		if _in(b, p):
			return b[4]
	var best := ""
	var near := 0.9
	for q: Array in _roads:
		var d := Geometry2D.get_closest_point_to_segment(p, q[0], q[1]).distance_to(p) - float(q[2])
		if d < near:
			near = d
			best = q[3]
			if d <= 0.0 and best == "铁桥":
				break
	if near < 0.9:
		return table.floors.get(best, table.floors[""])
	for b: Array in table.floor_rest:                 # 下了道：草地、沙坑边上
		if _in(b, p):
			return b[4]
	return "concrete"


func step(at: Vector3, run := false, kid := false, old := false) -> void:
	var w := str(_now.get("weather", ""))
	if inside != "":
		w = ""
	var on := "snow" if w == "snow" else floor_at(at)
	var db := -7.0 if run else -12.0
	_foot(on, at, db - (2.0 if old else 0.0), (1.12 if kid else 0.95 if old else 1.0) * randf_range(0.94, 1.07))
	if w == "rain":                                   # 雨天底下还是那种地，上头多一层水
		_foot("wet", at, db - 3.0, randf_range(0.94, 1.07))


func _foot(on: String, at: Vector3, db: float, pitch: float) -> void:
	var p := _free(_feet)
	p.stream = _load("%sstep_%s_%d" % [SFX, on, randi() % TAKES])
	p.position = at
	p.unit_size = 2.6
	p.max_distance = 18.0
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


## 手到了那一下（town_hands.gd）
func hit(cue: String, at: Vector3, db: float, pitch: float) -> void:
	var b := _between(_ear.global_position, at)
	_shoot(SFX + cue, at, db + float(b[0]), 2.6, 18.0, b[1], pitch)


## 在后台读，读好了才放：走着走着换一块，当场读会卡一下
func _ready_for(path: String) -> bool:
	if _cache.has(path):
		return true
	var f := path + ".ogg"
	match ResourceLoader.load_threaded_get_status(f):
		ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			return not ResourceLoader.exists(f) or ResourceLoader.load_threaded_request(f) != OK
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
	return true


func _load(path: String, loop := false) -> AudioStream:
	if _cache.has(path):
		return _cache[path]
	var s: AudioStream = null
	if ResourceLoader.exists(path + ".ogg"):
		s = ResourceLoader.load_threaded_get(path + ".ogg") if ResourceLoader.load_threaded_get_status(path + ".ogg") == ResourceLoader.THREAD_LOAD_LOADED else load(path + ".ogg")
	if s is AudioStreamOggVorbis:
		if loop and not (s as AudioStreamOggVorbis).loop:        # 同一条录音别处可能只放一遍，循环的用自己那份
			s = s.duplicate()
		(s as AudioStreamOggVorbis).loop = loop
	_cache[path] = s
	return s
