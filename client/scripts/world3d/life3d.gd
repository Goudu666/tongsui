extends RefCounted
## 真人的底子：站着等人、坐着弹琴、手上有活的时候，身子自己的那点动静（胯挪一挪、胸口转一转、头歪一歪）。
## 从真人的动作捕捉里抽出来的（tools/art/life/，出处在那儿的 README），只存「离开平常那个姿势多少」，加在我们自己摆的姿势上头。
## 两段叠着放，快慢差一点、起头各是各的，几分钟里不会看出是一圈一圈的，两个人站一块儿也不会一起晃

const PATH := "res://art3d/humans/life.json"
const N := 11            ## 一格几个数，次序见 bake.py 的 PARTS
static var _takes := {}      ## 名字 → {n, rows}
static var _rate := 15.0
static var _tall := 1.7

## 站着没事：谁用哪两段
const STAND := {
	"qing_childhood": ["gangly", "wait"], "mei_childhood": ["gangly", "wait2"], "qing_teen": ["gangly", "wait2"], "mei_teen": ["wait2", "gangly"],
	"qing_young": ["wait2", "gangly"], "mei_young": ["wait2", "lady"], "qing_middle": ["wait2", "wait"], "mei_middle": ["lady", "wait2"],
	"qing_old": ["old", "wait2"], "mei_old": ["old", "lady"],
}
## 手上有活：[哪两段, 身子几成, 头几成]。头要看着手上的东西，比站着没事时少动
const WORK := {
	"keys": ["keys", "tell", 1.0, 0.55], "piano": ["keys", "tell", 1.0, 0.55], "strum": ["keys", "tell", 0.9, 0.5], "sing": ["tell", "keys", 0.9, 0.6], "lead": ["tell", "busy", 0.6, 0.4], "score": ["keys", "wait2", 0.70, 0.25], "huqin": ["keys", "old", 1.0, 0.45],
	"draw": ["busy", "keys", 0.80, 0.45], "brush": ["busy", "keys", 0.55, 0.40], "dribble": ["busy", "wait", 0.50, 0.30],
	"recite": ["wait2", "tell", 0.55, 0.40], "chalk": ["tell", "wait2", 0.45, 0.35], "tell": ["tell", "wait", 0.90, 0.55], "lab": ["busy", "keys", 0.45, 0.25], "pen": ["keys", "wait2", 0.65, 0.25], "mural": ["busy", "wait2", 0.45, 0.25],
	"wok": ["busy", "tell", 0.40, 0.25], "dough": ["busy", "wait2", 0.35, 0.20], "soup": ["wait2", "tell", 0.70, 0.45], "garden": ["wait2", "busy", 0.45, 0.30], "prune": ["wait2", "busy", 0.45, 0.25], "repot": ["busy", "wait2", 0.40, 0.25],
	"mason": ["busy", "wait2", 0.35, 0.20], "filing": ["busy", "wait", 0.30, 0.18], "till": ["busy", "wait2", 0.50, 0.30], "books": ["busy", "wait2", 0.50, 0.30], "ward": ["wait2", "tell", 0.70, 0.40],
	"ink": ["busy", "wait2", 0.30, 0.15], "water": ["busy", "wait2", 0.30, 0.20],
	"board": ["old", "wait2", 0.80, 0.40], "lens": ["wait2", "tell", 0.60, 0.40], "tray": ["busy", "wait2", 0.40, 0.25],
	"pore": ["wait2", "tell", 0.80, 0.30], "read": ["wait2", "tell", 0.45, 0.22], "write": ["keys", "wait2", 0.45, 0.20], "type": ["keys", "wait2", 0.45, 0.22], "chess": ["old", "wait2", 1.10, 0.45], "eat": ["tell", "keys", 0.50, 0.30],
	"talk": ["tell", "wait", 0.80, 0.55], "sit": ["wait2", "tell", 0.70, 0.55], "gaze": ["wait", "wait2", 0.80, 0.45], "cook": ["busy", "tell", 0.40, 0.25], "wash": ["busy", "tell", 0.35, 0.25],
}
const ANY := ["busy", "wait2", 0.35, 0.25]
## 自己管着整个身子的：跑、踢、蹦，不掺
const OWN := ["laps", "juggle", "rally", "birdie", "swim", "dance", "waltz", "sway", "pad", "show", "exercise", "kick", "hop", "wave", "pass"]

var _now := PackedFloat32Array()


static func ready() -> bool:
	if _takes.is_empty():
		var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_rate = float(all.rate)
		_tall = float(all.height)
		for name: String in all.takes:
			var one: Dictionary = all.takes[name]
			var raw := Marshalls.base64_to_raw(one.data)
			var rows := PackedFloat32Array()
			rows.resize(raw.size())
			for i in raw.size():
				rows[i] = raw.decode_s8(i) / 127.0 * float(one.top[i % N])
			_takes[name] = {"n": raw.size() / N, "rows": rows}
	return true


func _init() -> void:
	ready()
	_now.resize(N)


## 两段在第 t 秒叠出来的那一格
func at(a: String, b: String, t: float, seed_: float) -> PackedFloat32Array:
	_now.fill(0.0)
	_mix(_takes[a], t + seed_ * 53.0, 0.86)
	_mix(_takes[b], t * 0.87 + seed_ * 31.0 + 7.0, 0.51)
	return _now


func _mix(take: Dictionary, t: float, w: float) -> void:
	var n: int = take.n
	var rows: PackedFloat32Array = take.rows
	var q := fposmod(t * _rate, float(n))
	var i := int(q)
	var u := (q - i)
	var k := i * N
	var m := ((i + 1) % n) * N
	for c in N:
		_now[c] += lerpf(rows[k + c], rows[m + c], u) * w
