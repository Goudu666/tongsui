extends "res://scripts/audio/work_sound.gd"
## 街坊手上的活：修鞋的、搓衣服的、下棋的，手到了那一下才响，从他那儿来。
## 几秒一下、哪条录音，全用 work_sound.gd 的 _hands，这儿只换成「在哪个人那儿响」。

const SKIP := ["cook"]                ## 早点铺的锅另有 town.json 里的那几样
const HEAR := 16.0
const HOP := 0.64                     ## 跳房子几秒落一下、落在第几秒（motion3d.gd 的 _pose_hop）
const HOP_AT := 0.51

var out: Node                         ## town_sound.gd
var _who := Vector3.ZERO
var _last_t := {}


func watch_all(people: Array, ear: Vector3, gain: float) -> void:
	for f: Variant in people:
		if not is_instance_valid(f) or not (f as Node3D).is_inside_tree():
			continue
		var fig: Node3D = f
		var what := str(fig.get("loop"))
		if what == "" or what in SKIP or fig.global_position.distance_to(ear) > HEAR or gain < 0.05:
			continue
		var t := _clock(fig, what)
		var was := float(_last_t.get(fig.get_instance_id(), t))
		_last_t[fig.get_instance_id()] = t
		_who = fig.global_position + Vector3.UP * 0.8
		if what == "hop":
			if _at(t, was, HOP, HOP_AT):
				out.step(fig.global_position, false, true)
		else:
			_hands(what, true, 1.0, t, was, "")


func _hit(cue: String, _mine: bool, _g: float, db: float, pitch := 1.0) -> void:
	out.hit(cue, _who, db + 8.0, pitch)
