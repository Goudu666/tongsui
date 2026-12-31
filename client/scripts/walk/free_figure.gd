extends "res://scripts/world3d/figure3d.gd"
## 能朝任何方向走的小人。横版那套动作本来就是立体的，只是朝向按「左右」算、脸往镜头这边偏；
## 这里只盖掉三处：朝哪儿由 face 说了算；走着时脸看前头；牵手按两个人真正朝的方向落手。再添翻墙、钻洞、爬梯子的姿势。
## 节点自己不转（rotation 一直是 0），转的是里头的 root，对方在哪、手往哪伸那些算法才都对得上。

var face := 0.0                ## 朝哪（弧度，0 是 +Z）
var climb := {}                ## 正在翻：{kind, u 翻到几成, top 墙头在哪（世界）}
var side := 1.0                ## 牵着的时候 TA 在我哪一边：1 左手边，-1 右手边


func _target_pose() -> Dictionary:
	heading = face
	var p := super()
	if walking:
		_add(p, "neck", Vector3(0.0, (0.44 if _runs else 0.42) * _face_dir(), 0.0))   # 横版里走着要侧过脸给镜头看，这儿不用
	p.yaw = face
	if not climb.is_empty():
		_pose_climb(p)
	return p


## 原地转身留给横版：这儿站着时只有搭理人才转，跟着 face 慢慢过去就行
func _step_turn(_delta: float, _want: float, _gap: float) -> bool:
	return false


func ahead() -> Vector3:
	return Vector3(sin(face), 0.0, cos(face))


func _pose_hand(p: Dictionary, w: float) -> void:
	if hand != "":
		_hold_how = hand
	var his: Node3D = self if role == "qing" else partner
	var hers: Node3D = partner if role == "qing" else self
	var tall := minf(height, float(partner.height)) * scale.x
	var go: Vector3 = (his.ahead() + hers.ahead()).normalized()
	var beat := sin(float(his.phase) * TAU) if his.walking else 0.0
	var at := his.position + (hers.position - his.position) * 0.5
	var sg := side
	var grip := "hold"
	var fd := Vector3(sg * 0.12, -1.0, 0.10)
	if _hold_how == "arm":
		at += go * 0.10 * tall + Vector3.UP * (0.56 * tall)
		fd = Vector3(sg * 0.5, -0.4, 0.75)
	elif _hold_how == "pull":
		at += go * (0.02 + 0.04 * beat) * tall + Vector3.UP * (0.52 + 0.02 * absf(beat)) * tall
		fd = Vector3(sg * 0.65, -0.55, 0.10)
	else:
		at += go * (0.03 + 0.05 * beat) * tall + Vector3.UP * (0.500 + 0.010 * absf(beat)) * tall
	_hand(p, sg, _here(p, at - position) - Vector3(sg * 0.014 * height, 0.0, 0.0), fd, Vector3(sg, 0.0, 0.15), Vector3(sg * 0.6, 0.1, -1.0), "palm", grip, w)
	var turn := fmod(_t + (0.0 if role == "qing" else 2.7), 6.4)
	var see := smoothstep(0.0, 0.5, turn) * (1.0 - smoothstep(1.5, 2.1, turn)) * w
	_add(p, "neck", Vector3(0.0, sg * 0.30 * see, 0.0))
	_add(p, "head", Vector3(0.0, sg * 0.26 * see, 0.0))
	p.smile = maxf(float(p.get("smile", 0.0)), 0.35 * w + 0.35 * see)


## 两只手扒住 top 那条边，脚蹬着上；到头了收腿翻过去，落地蹲一下
func _pose_climb(p: Dictionary) -> void:
	_crisp = true
	var u := float(climb.u)
	var top: Vector3 = climb.top
	var kind := str(climb.kind)
	var on := 1.0 - smoothstep(0.62, 0.80, u)       # 手扒着的那一段
	var step := sin(u * TAU * (3.0 if kind in ["high", "ladder"] else 1.0))
	var tuck := sin(PI * clampf((u - 0.35) / 0.6, 0.0, 1.0))
	var land := smoothstep(0.80, 0.92, u) * (1.0 - smoothstep(0.94, 1.0, u))
	p.smile = 0.2
	if kind == "hole":
		var low := smoothstep(0.0, 0.22, u) * (1.0 - smoothstep(0.80, 1.0, u))
		_crouch(p, low)
		_add(p, "spine", Vector3(0.62 * low, 0, 0))
		_add(p, "chest", Vector3(0.42 * low, 0, 0))
		_add(p, "neck", Vector3(-0.45 * low, 0, 0))
		for sg: float in [1.0, -1.0]:
			var n := "l" if sg > 0.0 else "r"
			p["sh_" + n] = Vector3(-0.95 * low + 0.25 * step * sg, 0, sg * 0.12)
			p["el_" + n] = Vector3(-0.5, 0, 0)
		return
	for sg: float in [1.0, -1.0]:
		var n := "l" if sg > 0.0 else "r"
		var grab := top + Vector3(ahead().z, 0.0, -ahead().x) * sg * 0.17 * scale.x
		if kind == "ladder":
			grab.y = position.y + (1.02 + 0.16 * step * sg) * height * scale.x
		_hand(p, sg, _here(p, grab - position), Vector3(0, 0.9, 0.5), Vector3(0, -0.4, 1.0) if kind == "ladder" else Vector3(0, -1.0, 0.1), Vector3(sg, -0.6, -0.4), "palm", "hold" if kind == "ladder" else "drape", on)
		var lift := maxf(0.0, step * sg) if kind != "low" else 0.0
		p["th_" + n] = Vector3(-1.15 * lift - (1.45 if sg > 0.0 else 0.95) * tuck * (1.0 - 0.6 * lift) * float(kind == "low") - 1.0 * tuck * float(kind == "high") * smoothstep(0.6, 0.8, u), 0, sg * 0.10)
		p["kn_" + n] = Vector3(1.35 * lift + 1.5 * tuck * float(kind != "ladder") * smoothstep(0.4, 0.7, u), 0, 0)
	_add(p, "spine", Vector3(0.30 * tuck + 0.35 * land, 0, 0))
	_add(p, "chest", Vector3(0.12 * tuck, 0, 0))
	_add(p, "neck", Vector3(-0.25 * tuck - 0.2 * on, 0, 0))
