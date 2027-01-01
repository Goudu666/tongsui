extends Node
## 有名有姓的街坊按钟点站在街上（谁在哪样东西跟前由 server/src/town.ts 的 townFolk 说）。走近了他转过脸来，头上有名字。
## 身子是 friend3d.gd 那几位，挂进 walk.crowd.people，远近、影子、画几位都归那边管。

const Map := preload("res://scripts/walk/map.gd")
const Figure := preload("res://scripts/world3d/figure3d.gd")
const Friend := preload("res://scripts/world3d/friend3d.gd")
const NEAR := 32.0                 ## 多近才搭出来
const FAR := 55.0                  ## 多远就拆掉
const SCALE := 1.3
const TALL := {"childhood": 1.15, "young": 1.68, "middle": 1.64, "old": 1.58}

var walk: Node3D
var at := {}                       ## 谁 → 哪样东西
var work := {}
var people := {}                   ## 谁 → {fig, th, yaw}
var _def := {}
var _wait := 0.0


func setup(p_walk: Node3D) -> void:
	walk = p_walk


func names(content: Dictionary) -> void:
	var f: Variant = content.get("folk")
	for d: Dictionary in (f.get("folks", []) if f is Dictionary else []):
		_def[d.id] = d


func place(p_at: Dictionary, p_work: Dictionary) -> void:
	at = p_at
	work = p_work


func name_of(id: String) -> String:
	return str(_def.get(id, {}).get("name", ""))


## 都收走：换块之前要在老的那条街上收干净
func clear() -> void:
	for q: Dictionary in people.values():
		walk.crowd.people.erase(q.fig)
		q.fig.queue_free()
	people.clear()


## 有名有姓的来了，原先坐在那儿的那位（town_folk.gd 摆的）先让开，不叠在一处
func make_room() -> void:
	var mine := people.values().map(func(q: Dictionary) -> Node3D: return q.fig)
	for n: Node3D in walk.crowd.people:
		if n.visible and not n in mine and mine.any(func(f: Node3D) -> bool: return f.visible and f.position.distance_to(n.position) < 1.1):
			n.visible = false


func tick(delta: float) -> void:
	_wait -= delta
	var me: Vector3 = walk.me.position
	for id: String in people.keys():
		var q: Dictionary = people[id]
		var fig: Node3D = q.fig
		if str(at.get(id, "")) != str(q.th) or not walk.deeds.here(walk.deeds.by[q.th]) or fig.position.distance_to(me) > FAR:
			walk.crowd.people.erase(fig)
			fig.queue_free()
			people.erase(id)
			continue
		var to := me - fig.position
		var close := Vector2(to.x, to.z).length() < 3.0
		fig.rotation.y = lerp_angle(fig.rotation.y, atan2(to.x, to.z) if close else float(q.yaw), 1.0 - exp(-delta * 4.0))
	if _wait > 0.0:
		return
	_wait = 0.4                     # 一回只搭一位，免得卡一下
	for id: String in at:
		var t: Dictionary = walk.deeds.by.get(str(at[id]), {})
		if people.has(id) or t.is_empty() or not walk.deeds.here(t) or not _def.has(id) or Map.to3(Vector2(t.at[0], t.at[1]), float(t.h)).distance_to(me) > NEAR:
			continue
		_build(id, t)
		return


func _build(id: String, t: Dictionary) -> void:
	var life: Dictionary = walk.rules.life
	var age := int(life.get("age", 8))
	var who := Friend.who(id, age)
	if who == "":
		return
	var stage := who.get_slice("_", who.get_slice_count("_") - 1)
	var top := str(_def[id].get("top", "#7E8468"))
	var f := Figure.new()
	walk.crowd.add_child(f)
	f.build("folk", stage, {"model": who, "season": "summer", "stage": stage, "girl": str(_def[id].get("sex", "")) == "f", "old": stage == "old", "height": TALL[stage],
		"pal": {"top": top, "trim": "#" + Color(top).darkened(0.2).to_html(false), "bottom": "#4A4440"}, "stance": "", "thrift": true})
	f.set_process(false)
	f.scale = Vector3.ONE * SCALE
	var c := Vector2(t.at[0], t.at[1])
	var spot := _spot(c, float(t.h), hash(id))
	f.position = Map.to3(spot, float(t.h))
	var to := c - spot
	var yaw := atan2(to.x, -to.y)
	f.rotation.y = yaw
	var loop: String = str(walk.deeds.play(str(work.get(id, "")))[0]) if not str(work.get(id, "")) in ["gaze", "eat", "sit", "talk", "fix", "cook", "read", "carry", "wash", "exercise", "chess", "write"] else str(work[id])
	f.loop = loop if loop != "busy" else "gaze"
	for g: Node in f.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).layers |= walk.FIG_LAYER
		g.set_meta("lod", (g as GeometryInstance3D).lod_bias * float(walk.HEAVY.get(str(g.name), 1.0)) * 0.6)
	walk.crowd.people.append(f)
	if walk.air.figures is Array:
		walk.air.figures.append(f)
	people[id] = {"fig": f, "th": t.id, "yaw": yaw}


## 站在那样东西旁边，让开正对着它的那一面，也不挨着别的街坊
func _spot(c: Vector2, h: float, n: int) -> Vector2:
	if h > 1.0:
		return c + Vector2.from_angle(n % 7) * 1.3
	var best := c
	var bv := INF
	for r: float in [1.5, 2.0, 2.6]:
		for i in 10:
			var p := c + Vector2.from_angle(TAU * ((i + n % 10) % 10) / 10.0) * r
			var on: Vector2 = walk.city.near(p)
			var v := p.distance_to(on) * 3.0 + r + i * 0.02
			for o: Node3D in walk.crowd.people:
				if Map.flat(o.position).distance_to(on) < 1.0:
					v += 5.0
			if v < bv:
				bv = v
				best = on
	return best
