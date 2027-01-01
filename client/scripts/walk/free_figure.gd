extends "res://scripts/world3d/figure3d.gd"
## 能朝任何方向走的小人。横版那套动作本来就是立体的，只是朝向按「左右」算、脸往镜头这边偏；
## 这里只盖掉三处：朝哪儿由 face 说了算；走着时脸看前头；牵手按两个人真正朝的方向落手。再添翻墙、钻洞、爬梯子的姿势。
## 节点自己不转（rotation 一直是 0），转的是里头的 root，对方在哪、手往哪伸那些算法才都对得上。

var face := 0.0                ## 朝哪（弧度，0 是 +Z）
var climb := {}                ## 正在翻：{kind, u 翻到几成, top 墙头在哪（世界）}
var side := 1.0                ## 牵着的时候 TA 在我哪一边：1 左手边，-1 右手边
var eyes: RefCounted = null    ## 头往哪看（gaze3d.gd）：要他看哪一点就写 eyes.see，摇杆推向哪写 eyes.aim
var _lean := 0.0               ## 拐弯往里歪多少
var _brace := 0.0              ## 这一脚刹得多急
var _fast := 0.0               ## 刚才跑多快
var _askew := 0.0              ## 站着，身子和要朝的方向错开多久了
var _last := 0.0
const LEAN_MOST := 0.23
const NECK := 1.45
const Gaze := preload("res://scripts/world3d/gaze3d.gd")
var portrait := false          ## 正对着脸拍照、定妆：换上最细的那份网格。平时跟在身后走用不着，见 refine


func build(p_role: String, p_stage: String, p_look := {}) -> void:
	super(p_role, p_stage, p_look)
	roams = true
	eyes = Gaze.new(self)
	_lean = 0.0
	_brace = 0.0
	_fast = 0.0


func _target_pose() -> Dictionary:
	heading = face
	var p := super()
	p.yaw = face
	var dt := clampf(_t - _last, 0.0, 0.2)
	_last = _t
	if climb.is_empty():
		eyes.apply(p, _yaw, face, dt)
	else:
		_pose_climb(p)
	_bank(p, dt)
	return p


## 拐弯往里倒。真人九十度小跑过弯，身子最多歪十四度，走着只歪四度，比离心力要的少一半（CMU 16_41、16_17 量的）；
## 整个人绕脚底歪，头留着大半是正的
func _bank(p: Dictionary, dt: float) -> void:
	var v := maxf(speed, 0.0) * scale.x
	var to := clampf(atan(v * float(eyes.rate) / 9.8) * 0.5, -LEAN_MOST, LEAN_MOST) if walking and climb.is_empty() else 0.0
	_lean = lerpf(_lean, to * (0.35 if hand != "" else 1.0), 1.0 - exp(-dt * 9.0))
	_add(p, "neck", Vector3(0.0, 0.0, _lean * 0.35))
	_add(p, "head", Vector3(0.0, 0.0, _lean * 0.35))
	_fast = maxf(maxf(speed, 0.0) if walking else 0.0, _fast - dt * 4.0)


func _walk_with(_p: Dictionary) -> void:
	pass      # 看对方一眼归 gaze3d.gd 管，那边知道他离多远、在不在背后


## 急停。真人三米一秒刹住要一秒多，胯落下去百分之六，上身不往前栽；游戏里零点二秒就得停，剩下的那点劲用身子收：
## 前脚撑在前头，胯一沉，再一只脚一只脚收回来。走着停下的还是横版那一下（_momentum）
func _momentum(p: Dictionary) -> void:
	if walking:
		_brace = 0.0
		if push < -2.0 and hand == "":
			_dip(p, 0.045 * height * clampf(-push / 16.0, 0.0, 1.0))
		super(p)
		return
	if _settle <= 0.0 and loop == "" and emote == "" and climb.is_empty():
		_brace = smoothstep(1.3, 2.9, _fast)
	if _brace < 0.05 or _settle > 0.9 or loop != "" or emote != "" or duet != "" or asleep:
		super(p)
		return
	var t := _settle
	var front := -_lead
	var feet := [_ankle_of(p, 1.0), _ankle_of(p, -1.0)]
	for i in 2:
		var is_front := (1.0 - 2.0 * i) == front
		var go := smoothstep(0.42, 0.68, t) if is_front else smoothstep(0.20, 0.44, t)
		feet[i] += Vector3(0.0, sin(PI * go) * 0.035 * height, (0.15 if is_front else -0.12) * height * _brace * (1.0 - go))
	var low := _brace * smoothstep(-0.05, 0.12, t) * (1.0 - smoothstep(0.30, 0.85, t))
	p.y = float(p.get("y", 0.0)) - 0.050 * height * low
	p.z = float(p.get("z", 0.0)) + 0.015 * height * low
	if not p.has("tip"):
		p.tip = 0.0
	_keep_feet(p, feet, 0.0)
	_add(p, "spine", Vector3(0.11 * low, 0.0, 0.0))
	_add(p, "chest", Vector3(0.07 * low, 0.0, 0.0))
	_add(p, "neck", Vector3(-0.12 * low, 0.0, 0.0))
	for sg: float in [1.0, -1.0]:
		var n := "l" if sg > 0.0 else "r"
		if not p.has("w_" + n):
			_add(p, "sh_" + n, Vector3(0.22 * low * sg * front, 0.0, sg * 0.20 * low))
			_add(p, "el_" + n, Vector3(-0.35 * low, 0.0, 0.0))


## 站着转身：差得不多先不动，头和眼睛先看过去；差大了、或者偏着站了半秒，再倒脚转过去（头、胸、胯、脚的先后在 motion3d.gd 的 PIVOT）。
## 身子跟着 face 匀速转的话，两只脚就像踩在转盘上
func _step_turn(delta: float, want: float, gap: float) -> bool:
	if walking or hand != "" or loop != "" or not climb.is_empty() or _settle < 0.30:
		_askew = 0.0
		_pivot_t = -1.0
		return false
	if _pivot_t >= 0.0:      # 转到一半要去的方向又变了：接着转，落到新的那边
		_pivot_gap += clampf(angle_difference(_pivot_yaw + _pivot_gap, want), -7.0 * delta, 7.0 * delta)
	_askew = _askew + delta if absf(gap) > 0.10 else 0.0
	pivot_at = 0.10 if _askew > 0.5 else 0.6
	if super(delta, want, gap):
		_askew = 0.0
		return true
	return is_inside_tree() and emote == "" and duet == "" and delta < 0.12


## 后背的褶子照这一刻的拧劲和胳膊走（back_folds.gdshaderinc）；街坊不画，省着
func _pose_bones() -> void:
	_neck_stop()
	super()
	if role == "folk" or not _worn.has("cloth") or not is_inside_tree():
		return
	var mat: ShaderMaterial = (_worn.cloth[0] as MeshInstance3D).material_override
	var chest: Node3D = j.chest
	mat.set_shader_parameter("back_at", (chest.global_transform * Transform3D(Basis.from_scale(Vector3.ONE * height), Vector3.ZERO)).affine_inverse())
	var twist := ((j.spine as Node3D).rotation.y + chest.rotation.y) / 0.15
	mat.set_shader_parameter("back_pull", Vector4(clampf(twist, -1.0, 1.0), clampf(-(j.sh_l as Node3D).rotation.x / 0.45, 0.0, 1.0), clampf(-(j.sh_r as Node3D).rotation.x / 0.45, 0.0, 1.0), 0.55 if str(look.get("season", "")) == "winter" else 1.0))


## 脖子的头：看东西、起手转身、身子自己晃，几份拧到同一边会加过头。最后收一道，头比脚底下最多偏 NECK
func _neck_stop() -> void:
	var b: Basis = (j.root as Node3D).global_basis.inverse() * (j.head as Node3D).global_basis
	var yaw := atan2(b.z.x, b.z.z)
	if absf(yaw) > NECK and absf(b.z.y) < 0.8:
		(j.head as Node3D).rotate_y(signf(yaw) * NECK - yaw)


func _turn(delta: float, want: float) -> void:
	super(delta, want)
	(j.root as Node3D).rotation.z = -_lean


## 横版里头在屏幕上过 110 点就换最细的那份网格（衣服四倍的面，描边、影子各再画一遍，一个人多出十几万面）。
## 那是给拍照的。镜头跟在背后，走着走着就贴到两米以内，看的又是后背，换了看不出来，手机先烫了
func refine(px: float) -> void:
	if role == "folk":
		super(px)
	else:
		sharpen(portrait and bool(muscles.fine))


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
