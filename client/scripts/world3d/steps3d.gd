extends RefCounted
## 真人跳的舞：扭扭舞、查尔斯顿、小鸡舞这几圈从动作捕捉里抽出来（tools/art/life/，出处在那儿的 README），按各人的身量重新摆到我们的骨架上。
## 存的都是比例：胯和脚按腿长算，手按臂长、从肩膀算起。高矮胖瘦、老的小的用同一份，脚都踩得着地，手都够得着原来的地方。

const PATH := "res://art3d/humans/steps.json"
const HAND := 12         ## 左边那一套从第几格起：手三、手指三、手心三、胳膊肘三、脚三、脚尖上下、脚尖左右，一共十七格；右边接着
const SIDE := 17
const HOP := 0.018       ## 蹦起来最多离地几分之几身高
const CHANGE := 0.45     ## 换一段的时候两段叠几秒
static var _takes := {}
static var _n := 0

## 几段舞原来各有各的快慢，踩不到一支曲子上：都拉到一拍 BEAT 秒，每一段从落拍的那一格起跳。
## 曲子（tools/audio/songs/waltz.py 的 jive）和 audio/leisure_sound.gd 照着这个数
const BEAT := 0.375
## 一圈几拍、头一拍落在第几格（量的是手脚停住的那一格）
const BEATS := {"twist": [5, 0.0], "charleston": [8, 1.2], "kick": [10, 6.2], "groove": [4, 9.1], "chicken": [8, 4.1]}
## 谁按什么次序跳：[哪一段, 连着跳几圈]
const SET := {
	"childhood": [["chicken", 2], ["twist", 4], ["kick", 3], ["groove", 3]],
	"teen": [["twist", 5], ["charleston", 3], ["groove", 4], ["chicken", 1], ["kick", 4]],
	"young": [["groove", 4], ["charleston", 4], ["twist", 5], ["kick", 4]],
}

var f: Node3D
var _row := PackedFloat32Array()


static func ready() -> void:
	if not _takes.is_empty():
		return
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	_n = (all.parts as Array).size()
	for name: String in all.takes:
		var one: Dictionary = all.takes[name]
		var raw := Marshalls.base64_to_raw(one.data)
		var rows := PackedFloat32Array()
		rows.resize(raw.size())
		for i in raw.size():
			rows[i] = raw.decode_s8(i) / 127.0 * float(one.top[i % _n])
		_takes[name] = {"n": raw.size() / _n, "rows": rows}


func _init(figure: Node3D) -> void:
	f = figure
	ready()
	_row.resize(_n)


## 一套跳到第 t 秒：哪一段、跳到哪儿；快换的时候和下一段叠着
func play(p: Dictionary, t: float, big := 1.0) -> void:
	var list: Array = SET.get(f.stage, SET.young)
	var whole := 0.0
	for one: Array in list:
		whole += _long(one)
	var u := fposmod(t, whole)
	var i := 0
	while u >= _long(list[i]) and i < list.size() - 1:
		u -= _long(list[i])
		i += 1
	var now: Array = list[i]
	var next: Array = list[(i + 1) % list.size()]
	var over := smoothstep(_long(now) - CHANGE, _long(now), u)
	_row.fill(0.0)
	_mix(now[0], u, 1.0 - over)
	if over > 0.0:
		_mix(next[0], u - _long(now), over)
	_put(p, big)


func _long(one: Array) -> float:
	return float(BEATS[one[0]][0]) * BEAT * float(one[1])


func _mix(name: String, t: float, w: float) -> void:
	var take: Dictionary = _takes[name]
	var n: int = take.n
	var rows: PackedFloat32Array = take.rows
	var beat: Array = BEATS[name]
	var q := fposmod(float(beat[1]) + t / (float(beat[0]) * BEAT) * n, float(n))
	var i := int(q)
	var u := q - i
	var k := i * _n
	var m := ((i + 1) % n) * _n
	for c in _n:
		_row[c] += lerpf(rows[k + c], rows[m + c], u) * w


func _v(at: int) -> Vector3:
	return Vector3(_row[at], _row[at + 1], _row[at + 2])


## 把这一格摆到身上：脚先定住，胯够不着脚就往下沉，手从肩膀算
func _put(p: Dictionary, big: float) -> void:
	var s: Dictionary = f._spec
	var leg: float = s.thigh + s.shin
	var arm: float = s.upper + s.fore
	var hips := _v(3)
	p.hips = hips
	p.x = _row[0] * leg
	p.z = _row[2] * leg
	var foot: Array[Vector3] = []
	for i in 2:
		var at := _v(HAND + SIDE * i + 12)
		foot.append(Vector3(at.x * leg, float(s.ankle) + maxf(at.y, 0.0) * leg * big, at.z * leg))
	# 两只脚里低的那只离地多高（脚跟、前脚掌取低的）：蹦也就蹦三厘米，标记点飘起来的那一截不算
	var air := INF
	for i in 2:
		air = minf(air, foot[i].y - float(s.ankle) - maxf(0.0, sin(_row[HAND + SIDE * i + 15])) * float(s.foot) * 0.52)
	var sink := maxf(air - HOP * float(f.height), 0.0) + minf(air, 0.0)
	for i in 2:
		foot[i].y -= sink
	var hb := Basis.from_euler(hips)
	var want: float = _row[1] * leg + float(s.ankle) - sink       # 两个髋关节当中该多高
	var top := INF
	for i in 2:
		var jt: Vector3 = hb * f._leg_at(1.0 - 2.0 * i) + Vector3(p.x, 0, p.z)
		var d := foot[i] - jt
		var most := leg * 0.996
		top = minf(top, sqrt(maxf(most * most - d.x * d.x - d.z * d.z, 0.004)) + foot[i].y - jt.y)
	var hang: float = (hb * f._leg_at(1.0) + hb * f._leg_at(-1.0)).y * 0.5
	p.y = minf(want - hang, top) - float(f._hip_y)
	var chest := _v(6)
	f._add(p, "spine", chest * 0.45)
	f._add(p, "chest", chest * 0.55)
	var head := _v(9)
	f._add(p, "neck", head * 0.45)
	f._add(p, "head", head * 0.55)
	var body: Transform3D = f._rel(f.j.get("chest", f.j.spine))
	for i in 2:
		var sg := 1.0 - 2.0 * i
		var n := "l" if i == 0 else "r"
		var o := HAND + SIDE * i
		var pitch := _row[o + 15]
		f._leg_ik(p, n, sg, foot[i], pitch, sg * _row[o + 16])
		p["ft_" + n] = Vector3(-clampf(pitch, 0.0, 0.7), 0, 0)
		var shoulder: Vector3 = f._rel(f.j["sh_" + n]).origin
		f._hand(p, sg, shoulder + body.basis * (_v(o) * arm), _v(o + 3), _v(o + 6), _v(o + 9) + Vector3(sg * 0.15, -0.1, 0), "wrist", "soft")
