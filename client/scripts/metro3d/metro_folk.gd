extends Node3D
## 站里、车里的几位：看安检屏的、客服中心的、等车的、坐着看书的、车上打盹的。都站着坐着不走动；
## 四处走的归走路那边管。人物和街上一样是省面数的那一份（town_folk.gd）。

const Folk := preload("res://scripts/town3d/town_folk.gd")
const Figure := preload("res://scripts/world3d/figure3d.gd")
const Hall := preload("res://scripts/metro3d/metro_hall.gd")
const NEAR := 14.0
const GONE := 30.0

## [谁, 上衣, 下衣, 脚下, 朝哪（朝北 0、朝东 90）, 做什么, 手边的家具]
const STATION := [
	["worker", "#3f5f78", "#33323c", [Hall.BAR + 4.85, Hall.HALL, -0.62 + 2.02 + 1.9 + 0.2], 0.0, "", {}],
	["woman", "#2f6f6a", "#33323c", [Hall.BAR - 0.9, Hall.HALL, -8.1], 90.0, "sit", {"seat": 0.46}],
	["man", "#5a6f8f", "#4a4440", [-8.3, 0.0, 3.15], 180.0, "gaze", {}],
	["girl", "#edbb67", "#6e91b8", [1.9, 0.0, 3.1], 200.0, "hop", {}],
	["aunt", "#b07c5c", "#3e3b48", [2.9, 0.0, 2.75], 215.0, "", {}],
	["grandpa", "#6f7f8c", "#4a4440", [-9.9, 0.0, -0.42], 0.0, "sit", {"seat": 0.41}],
	["woman", "#c9788a", "#4a4a5e", [-29.6, 0.0, 0.42], 180.0, "read", {"seat": 0.41}],
]
const TRAIN := [
	["man", "#7e8468", "#3a4a66", [-24.6, 0.0, 7.62], 0.0, "sit", {"seat": 0.38}],
	["granny", "#7c5a62", "#3a3a44", [-14.4, 0.0, 5.42], 180.0, "sit", {"seat": 0.38}],
	["woman", "#6a86b0", "#43403c", [-3.6, 0.0, 7.62], 0.0, "read", {"seat": 0.38}],
]

var people: Array = []
var _n := 0


## era 是 now 的时候换成现在的人（town_now.gd）
func settle(list: Array, season := "autumn", era := "old") -> void:
	for w: Array in list:
		var kind := str(w[0])
		var top := Color(str(w[1]))
		var stage: String = Folk.BODY[kind][0]
		var f := Figure.new()
		add_child(f)
		var nth := list.slice(0, people.size()).filter(func(q: Array) -> bool: return q[0] == kind).size()
		var turn: Dictionary = Folk.Now.turn(w, nth, season) if era == "now" else {}
		var pal := {"top": w[1], "trim": "#" + top.darkened(0.2).to_html(false), "bottom": w[2]}
		if turn.get("now", false):
			pal = Folk.Now.paint(turn.pal, season)
		f.build("folk", stage, {"model": turn.get("model", "folk_" + kind), "season": turn.get("season", season), "stage": stage, "girl": kind in ["woman", "aunt", "granny", "girl"], "old": stage == "old",
			"height": Folk.BODY[kind][1], "pal": pal, "stance": "", "thrift": true})
		f.set_process(false)
		f.scale = Vector3.ONE * 1.3
		f.position = Vector3(w[3][0], w[3][1], w[3][2])
		f.rotation.y = PI - deg_to_rad(float(w[4]))
		f.place = (w[6] as Dictionary).merged({"yaw": 0.0})
		f.loop = str(turn.get("loop", w[5]))
		f.loop_t = float(people.size()) * 0.73
		Folk.Outfit.dress(f, "" if turn.get("rider", false) else kind, nth + 1, season, turn.get("now", false))
		for m: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
			m.visibility_range_end = 14.0 if str(m.name) in ["lash", "brow", "iris", "white", "line"] else GONE
		people.append(f)
		for i in 30:
			f.animate(0.05)


## me、eye 都是世界坐标
func walk_to(delta: float, me: Vector3, eye := Vector3.INF) -> void:
	_n += 1
	for i in people.size():
		var f: Node3D = people[i]
		var at := f.global_position
		var d := at.distance_to(me)
		f.visible = d < GONE and (eye == Vector3.INF or Vector2(eye.x - at.x, eye.z - at.z).length() > 1.5)
		if f.visible and (_n + i) % (1 if d < NEAR else 3) == 0:
			var k := 1.0 if d < NEAR else 3.0
			f.animate(delta * k)
