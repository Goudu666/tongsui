extends "res://scripts/duet/duo_set.gd"
## 「传纸条」背后的教室：小学那张图的一楼教室（primary3d.gd），机位在自己的座位上。
## 讲台上是老师，前排是四个同学，左手边是对门；自己不在画面里，在桌子这头。

const X := 10.9                ## 黑板当中
const SEAT := 0.62
const FLOOR := 0.14            ## 教室地面（primary3d 的 Y0）

const KIDS := [[-1.75, "girl", "#C9A15A", 0.0], [-0.62, "boy", "#7F93A6", 1.3], [0.62, "girl", "#B7A3B0", 2.1], [1.75, "boy", "#C9A15A", 0.7]]

static func figures(p_mate: String, p_season: String) -> Array:
	var seat := {"seat": SEAT, "table": 1.0, "edge": 0.24}
	var out := [{"name": "teacher", "role": "folk", "stage": "young", "at": Vector3(X + 0.35, FLOOR + 0.18, -2.3), "yaw": PI, "loop": "chalk",
		"look": {"model": "folk_woman", "season": "", "stage": "young", "girl": true, "old": false, "height": 1.6, "stance": "arms", "pal": {"top": "#7E7390", "trim": "#5D556B", "bottom": "#4A4356", "inner": "#7E7390"}}}]
	for i in KIDS.size():
		var k: Array = KIDS[i]
		out.append({"name": "kid%d" % i, "role": "folk", "stage": "childhood", "at": Vector3(X + float(k[0]), FLOOR, -0.35), "yaw": PI, "loop": "write", "phase": float(k[3]), "place": seat,
			"look": {"model": "folk_" + str(k[1]), "season": "", "stage": "childhood", "girl": k[1] == "girl", "old": false, "height": 1.13, "pal": {"top": k[2], "bottom": "#4B5666"}}})
	out.append({"name": "mate", "role": p_mate, "stage": "childhood", "season": p_season, "at": Vector3(X - 1.3, FLOOR, 0.6), "yaw": 1.15, "loop": "write", "place": seat})
	return out


func _init(p_mate := "mei", p_season := "") -> void:
	shot = {
		"figs": figures(p_mate, p_season),
		"set": "res://scripts/world3d/primary3d.gd", "look": "childhood", "season": p_season if p_season != "" else "autumn", "minute": 600.0, "night": 0.0,
		"cam_from": [Vector3(X, 1.62, 2.75), Vector3(X, 0.82, -0.9)], "cam_to": [Vector3(X + 0.03, 1.63, 2.72), Vector3(X, 0.82, -0.9)],
		"fov": 44.0, "period": 20.0, "sun": Vector3(0.3, 0.2, -1.0), "key": Vector3(0.62, -0.5, -0.6), "lift": 0.2,
		"extra": _furniture,
	}


func _furniture(s: Node3D) -> void:
	# 前排的桌子
	for x in [X - 1.18, X + 1.18]:
		s._desk_pair(x, -0.75)
	# 自己这张
	s.bx("wood_light", X - 1.9, X + 1.9, 0.98, 1.03, 1.1, 2.6)


## 老师：0 抄题、1 粉笔停了（人还没转）、2 转过来看着底下
func look_up(v: int) -> void:
	var tc: Person = who.teacher
	tc.loop = "chalk" if v == 0 else ""
	tc.aim = PI if v < 2 else 0.0
	tc.head_to = Vector3(0.0, 0.55, 0.0) if v == 1 else (Vector3(0.12, 0.0, 0.0) if v == 2 else Vector3.ZERO)
	close_on = tc.position + Vector3(0.0, 1.5, 0.0) if v == 2 else null
	tc.feel = {"brow_knit": 1.0, "smile": 0.0, "open": 0.0} if v == 2 else {}


## 旁边那个人：work 低头画、peek 凑过来看、fake 装着写作业、glad 乐了、oops 坏了、hush 憋着
func mood(what: String) -> void:
	var f: Person = who.mate
	f.loop = "sit" if what in ["peek", "glad"] else "write"
	f.head_to = {"peek": Vector3(0.22, 0.12, 0.10), "glad": Vector3(-0.08, -0.25, 0.10), "oops": Vector3(-0.12, 0.25, 0.0)}.get(what, Vector3.ZERO)
	f.feel = {"work": {"smile": 0.5}, "peek": {"smile": 0.7, "brow_up": 0.5}, "fake": {"smile": 0.0, "brow_knit": 0.4},
		"glad": {"smile": 1.0, "happy": 1.0, "open": 0.45}, "oops": {"smile": 0.0, "brow_up": 1.0, "open": 0.5}, "hush": {"smile": 0.9, "happy": 0.7}}.get(what, {})
