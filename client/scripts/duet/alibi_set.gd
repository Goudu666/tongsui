extends "res://scripts/duet/duo_set.gd"
## 「串供」背后的实景：两台机器上各看各的那间屋（alibi_room.gd 搭的）。三个机位：
##   huddle  门外头，两个人蹲在门缝边上（病房、门诊是坐在长椅上），头凑到一块儿对词儿
##   ask     屋里：我在左，问话的在右，桌子后头那扇压花玻璃窗里是 TA 的影子。TA 答完了，影子点一下头；咳嗽了，影子弯一下腰
##   match   两个人并排站着，等大人一句一句对。对上了，憋着不笑；没对上，互相瞪一眼

const Room := preload("res://scripts/duet/alibi_room.gd")
const FROST := preload("res://shaders/3d/frosted.gdshader")

## 坐得多高（人已经放大了 1.3 倍的世界里）
const SEAT := {"parlor": 0.62, "office": 0.66, "kitchen": 0.66, "ward": 0.66, "clinic": 0.66}
const ASKER := {"parlor": Vector3(1.02, 0.0, -0.30), "office": Vector3(1.02, 0.0, -0.78), "kitchen": Vector3(1.22, 0.0, -0.40), "ward": Vector3(1.02, 0.0, -0.40), "clinic": Vector3(1.02, 0.0, -0.78)}
const FACING := {"parlor": -0.62, "office": -0.42, "kitchen": -0.58, "ward": -0.50, "clinic": -0.42}
const STOOL := 0.52
const BENCH := 0.47
## 问话的人：身段、岁数、个头、衣服颜色
const FOLKS := {
	"granny": {"stage": "old", "height": 1.50, "girl": true, "old": true, "stance": "clasp", "pal": {"top": "#6F4F70", "bottom": "#34323C"}},
	"uncle": {"stage": "old", "height": 1.68, "girl": false, "old": true, "stance": "", "pal": {"top": "#6A7C92", "trim": "#3F4C5E", "bottom": "#3A4458"}},
	"aunt": {"stage": "middle", "height": 1.58, "girl": true, "old": false, "stance": "", "pal": {"top": "#9371A0", "trim": "#6B5078", "bottom": "#3E3B48"}},
	"woman": {"stage": "young", "height": 1.60, "girl": true, "old": false, "stance": "", "pal": {"top": "#E2C480", "inner": "#E2C480", "trim": "#A88C52", "bottom": "#4C4A74"}},
	"grandpa": {"stage": "old", "height": 1.60, "girl": false, "old": true, "stance": "", "pal": {"top": "#9DB9CC", "trim": "#7C9AB0", "bottom": "#7C9AB0"}},
}
const LAUGH := 2.4

var me := "qing"
var room := "parlor"
var stage := "childhood"
var where := "huddle"
var asked := false             ## 大人正在问（嘴在动）
var chose := false             ## 我答过了
var ta_done := false           ## TA 答过了
var glee := -1.0               ## 对上了多久（憋着笑）；< 0 没有
var clash := -1.0              ## 没对上多久（互相瞪）
var wet := {"qing": false, "mei": false}
var ear := ""                  ## 对词儿的时候谁把耳朵贴到门缝上了

var _cough := {"qing": 9.0, "mei": 9.0}
var _nod_t := 9.0
var _ask_t := 9.0
var _pane: ShaderMaterial
var _lamp: OmniLight3D
var _crack: OmniLight3D
var _cam := [Vector3.ZERO, Vector3.ZERO, 30.0]
var _want := [Vector3.ZERO, Vector3.ZERO, 30.0]
var _face: DirectionalLight3D


func _init(p_me := "qing", p_stage := "childhood", p_season := "", p_room := "parlor", p_asker := "granny") -> void:
	me = p_me
	stage = p_stage
	room = p_room if Room.ROOMS.has(p_room) else "parlor"
	var fk: Dictionary = FOLKS.get(p_asker, FOLKS.granny)
	var wear := "autumn"
	var pal: Dictionary = (fk.pal as Dictionary).duplicate()
	if room == "clinic":          # 大夫：白大褂
		wear = "winter"
		pal = {"top": "#F1F2EC", "trim": "#D9DEDB", "bottom": "#4A5A70", "inner": "#8CB4C0"}
	var lk := {"model": "folk_" + p_asker, "season": wear, "stage": fk.stage, "girl": fk.girl, "old": fk.old, "height": fk.height, "pal": pal, "stance": fk.stance}
	var indoor := p_season if p_season != "winter" or p_stage == "childhood" or p_stage == "teen" else "autumn"
	shot = {
		"set": "res://scripts/duet/alibi_room.gd", "sc": {"room": room}, "look": p_stage, "season": p_season if p_season != "" else "autumn", "minute": 620.0, "night": 0.0,
		"figs": [
			{"name": "qing", "role": "qing", "stage": p_stage, "season": indoor, "at": Vector3(Room.OUT - 0.5, 0, 0), "yaw": 0.0},
			{"name": "mei", "role": "mei", "stage": p_stage, "season": indoor, "at": Vector3(Room.OUT + 0.5, 0, 0), "yaw": 0.0, "phase": 1.3},
			{"name": "asker", "role": "folk", "stage": fk.stage, "look": lk, "at": ASKER[room], "yaw": FACING[room], "loop": "sit", "place": {"seat": SEAT[room]}},
		],
		"cam_from": [Vector3(0, 1.4, 5), Vector3(0, 1.2, 0)], "cam_to": [Vector3(0, 1.4, 5), Vector3(0, 1.2, 0)],
		"fov": 30.0, "sun": Vector3(-0.4, 0.5, 0.6), "key": Vector3(0.45, -0.55, -0.70), "lift": 0.10,
	}


func other() -> String:
	return "mei" if me == "qing" else "qing"


func seated() -> bool:
	return room in ["ward", "clinic"]


## 大了就不往地上蹲了：站着凑到一块儿
func upright() -> bool:
	return room == "kitchen"


func _build_set() -> void:
	super._build_set()
	var pr: Rect2 = Room.PANE
	var q := QuadMesh.new()
	q.size = pr.size
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = Vector3(pr.get_center().x, pr.get_center().y, Room.ZB - 0.06)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pane = ShaderMaterial.new()
	_pane.shader = FROST
	mi.material_override = _pane
	root3d.add_child(mi)
	_lamp = _omni(Color("#FFE8BE"), 5.0, 1.5, Vector3(0.7, 2.7, Room.ZB - 1.9))     # 隔壁屋的灯，在 TA 身后
	_crack = _omni(Color("#FFDFA0"), 2.6, 1.1, Vector3(Room.OUT + 0.62, 1.0, Room.HALL_Z + 0.35))
	for n: String in who:
		(who[n] as Person).pose_fn = _pose
	(who.asker as Person).feel = {"smile": 0.0, "brow_knit": 0.12}
	go(where, true)


func _omni(c: Color, r: float, e: float, at: Vector3) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = r
	l.omni_attenuation = 0.9
	l.light_energy = e
	l.position = at
	root3d.add_child(l)
	return l


## 屋里的灯：主光压到 0.3 上下，再高脸就曝白（和「后半夜」一个道理）
func _apply_light() -> void:
	super._apply_light()
	sun.light_energy *= 0.42
	env.ambient_light_color = env.ambient_light_color.lerp(Color("#CDBFB4"), 0.45) * 1.02
	rim.visible = false


## 一个人站着头顶在多高（世界里）
func tall(n: String) -> float:
	var f: Person = who[n]
	return f.height * f.scale.y


func head_at(n: String) -> Vector3:
	var f: Person = who[n]
	return (f.j.head as Node3D).global_position if f.j.has("head") else f.global_position + Vector3(0, tall(n) * 0.9, 0)


## 换一个地方：人挪过去，机位切过去
func go(p_where: String, cut := true) -> void:
	where = p_where
	set3d.seat.visible = where == "ask"
	var q: Person = who.qing
	var m: Person = who.mei
	glee = -1.0
	clash = -1.0
	for f: Person in [q, m]:
		f.loop = ""
		f.place = {}
		f.gaze = null
		f.head_to = Vector3.ZERO
		f.feel = {}
	var h := maxf(tall("qing"), tall("mei"))
	match where:
		"huddle":
			var gap := 0.40 if stage == "childhood" else 0.46
			if seated():
				gap = 0.42
				for f: Person in [q, m]:
					f.loop = "sit"
					f.place = {"seat": BENCH}
			for one: Array in [[q, -1.0], [m, 1.0]]:
				var f: Person = one[0]
				f.position = Vector3(Room.OUT + 0.02 + float(one[1]) * gap, 0.0, 0.0 if seated() else -0.28)
				f.aim = -float(one[1]) * (0.30 if seated() else 0.95)
			var y := h * (0.60 if seated() else (0.72 if upright() else 0.44))
			var far := (3.9 if seated() else (3.7 if upright() else 3.1)) + (h - 1.5) * 0.7
			_want = [Vector3(Room.OUT - 0.55, y + 0.34, far), Vector3(Room.OUT + 0.02, y - (0.24 if upright() else 0.10), -0.2), 31.0]
		"ask":
			var a: Person = who[me]
			var b: Person = who[other()]
			a.position = Vector3(-1.05, 0.0, -0.05)
			a.aim = 0.80
			if seated():
				a.loop = "sit"
				a.place = {"seat": STOOL}
				a.position.z = 0.10
			b.position = Vector3(0.05, maxf(0.0, 1.98 - tall(other())), Room.ZB - 0.62)   # 小孩个头够不着窗户：垫高了，脚反正看不见
			b.aim = 0.85
			var y := minf(h, 1.95) if not seated() else 1.62
			_want = [Vector3(-0.10, y * 0.90 + 0.10, 4.55), Vector3(0.06, y * 0.74 - 0.12, -0.5), 32.0]
		_:
			var k := 0.30 if stage == "childhood" else 0.36
			for one: Array in [[q, -1.0], [m, 1.0]]:
				var f: Person = one[0]
				f.position = Vector3(-1.05 + float(one[1]) * k, 0.0, -0.10)
				f.aim = 0.42 - float(one[1]) * 0.06
			var y := minf(h, 2.05)
			_want = [Vector3(-0.35, y * 0.88 + 0.10, 4.35), Vector3(0.02, y * 0.74 - 0.16, -0.5), 32.0]
	if cut:
		for f: Person in [q, m]:
			f.rotation.y = f.aim
		_cam = _want.duplicate()


func cough(r: String) -> void:
	_cough[r] = 0.0


func nod() -> void:
	_nod_t = 0.0


func ask() -> void:
	_ask_t = 0.0


func _process(delta: float) -> void:
	_nod_t += delta
	_ask_t += delta
	for r: String in _cough:
		_cough[r] = float(_cough[r]) + delta
	if glee >= 0.0:
		glee += delta
	if clash >= 0.0:
		clash += delta
	var o := other()
	var a: Person = who.asker
	# 大人：问的时候看着我，嘴动；我答完低头记；对口供的时候两边来回看
	var talk := asked and _ask_t < 1.9 or where == "match" and (glee >= 0.0 and glee < 1.6 or clash >= 0.0 and clash < 2.2)
	a.feel = {"smile": 0.35 if clash > 0.6 else 0.02, "brow_knit": 0.0 if clash > 0.6 else 0.16, "brow_up": 0.55 if clash >= 0.0 and clash < 0.8 else 0.0,
		"open": (0.10 + 0.32 * absf(sin(t * 8.3) * sin(t * 3.1))) if talk else 0.0}
	a.head_to = Vector3(0.05, -0.18 if where == "ask" else -0.10 - 0.16 * sin(t * 1.3), 0.0)
	if where == "ask" and chose:
		a.head_to = Vector3(0.34, 0.02, 0.0)
	for r: String in ["qing", "mei"]:
		var f: Person = who[r]
		var side := -1.0 if r == "qing" else 1.0
		var hot := float(_cough[r])
		if f.loop == "":         # 规规矩矩站着：不演待机的小动作（伸懒腰、踢石子、往地上一蹲）
			f._since = minf(f._since, 1.3)
		match where:
			"huddle":
				var turn := fmod(t * 0.23 + (0.5 if r == "mei" else 0.0), 1.0)
				var mine := ear == r
				f.head_to = Vector3(-0.16 if not seated() else -0.02, -side * (0.30 if turn < 0.7 else 0.05), -side * 0.06) if not mine else Vector3(0.05, side * 0.30, side * 0.16)
				f.feel = {"smile": 0.30 if turn < 0.5 else 0.12, "open": 0.22 * absf(sin(t * 7.0)) if turn < 0.45 else 0.0, "brow_up": 0.45 if turn < 0.45 else 0.15}
			"ask":
				if r == me:
					f.head_to = Vector3(0.02, 0.12, 0.0) if not chose else Vector3(0.04, 0.62, 0.05)   # 答完了，往窗户那边瞟
					f.gaze = Vector2(0.55, 0.0) if chose else null
					f.feel = {"smile": 0.05, "brow_up": 0.34 + 0.16 * sin(t * 0.9), "brow_knit": 0.10}
				else:
					var n := exp(-_nod_t * 3.0) * sin(minf(_nod_t * 9.0, PI * 2.0)) if _nod_t < 1.2 else 0.0
					f.head_to = Vector3(0.05 + 0.5 * absf(n), 0.10 if not ta_done else 0.35, 0.0)
			_:
				if glee >= 0.0:      # 憋着：腮帮子鼓一下，偷着看对方一眼
					var k := smoothstep(0.1, 0.5, glee)
					var peek := smoothstep(0.7, 1.1, glee) * (1.0 - smoothstep(2.4, 3.0, glee))
					f.feel = {"smile": 0.75 * k, "happy": 0.75 * peek, "brow_up": 0.4 * k}
					f.head_to = Vector3(0.12 * k, -side * 0.42 * peek, -side * 0.05 * peek)
				elif clash >= 0.0:   # 岔了：一齐扭头瞪对方，再一齐转回来看大人
					var k := smoothstep(0.05, 0.25, clash) * (1.0 - smoothstep(1.7, 2.2, clash))
					f.feel = {"wide": 0.8 * k, "brow_up": 0.8 * k, "open": 0.30 * k, "smile": -0.15 + 0.5 * smoothstep(1.9, 2.6, clash)}
					f.head_to = Vector3(0.0, -side * 0.85 * k, 0.0)
				else:
					f.feel = {"smile": 0.05, "brow_up": 0.25, "brow_knit": 0.08}
					f.head_to = Vector3(0.05, 0.0, 0.0)
		if hot < 0.42:           # 咳一声：身子一弯，眼睛一闭
			f.feel = {"blink": 0.8, "open": 0.55, "brow_knit": 0.4}
	_pane.set_shader_parameter("lit", lerpf(float(_pane.get_shader_parameter("lit")) if _pane.get_shader_parameter("lit") != null else 1.0, 0.55 if where == "match" else 1.0, 1.0 - exp(-4.0 * delta)))
	_lamp.visible = where != "huddle"
	_crack.visible = where == "huddle"
	for i in 3:
		_cam[i] = lerp(_cam[i], _want[i], 1.0 - exp(-5.0 * delta))
	super._process(delta)


func _pose(f: Person, p: Dictionary) -> void:
	var r := "qing" if f == who.qing else ("mei" if f == who.mei else "")
	if r == "":
		if where == "ask" and chose or where == "match" and glee < 0.0 and clash < 0.0:   # 低头记一笔
			f._add(p, "spine", Vector3(0.10, 0.0, 0.0))
		return
	var H: float = f.height
	var side := -1.0 if r == "qing" else 1.0
	if where == "huddle" and not seated():
		if not upright():
			f._crouch(p, 1.0)
		f._add(p, "spine", Vector3(0.16, 0.0, 0.0))
		# 靠近对方的那只手拢在嘴边说悄悄话，另一只搭在膝盖上
		var say := 0.5 + 0.5 * sin(t * 0.9 + (0.0 if r == "qing" else PI))
		var up := smoothstep(0.35, 0.75, say)
		var near := 1.0 if r == "mei" else -1.0      # 离镜头远的那只手：青朝右蹲，右手在外；梅朝左蹲，左手在外
		var mouth := f._on_head(Vector3(near * 0.72, -0.82, 0.88))
		var knee := f._on_chest(Vector3(near * 0.10 * H, -0.13 * H, 0.20 * H))
		f._hand(p, near, knee.lerp(mouth, up), Vector3(-near * 0.15, lerpf(-0.4, 1.0, up), lerpf(0.9, 0.35, up)), Vector3(-near * 0.9, lerpf(-0.8, 0.0, up), lerpf(0.0, -0.4, up)), Vector3(near * 1.0, -0.8, -0.1), "palm", "cup")
		if upright():
			return
		f._hand(p, -near, f._on_chest(Vector3(-near * 0.08 * H, -0.14 * H, 0.21 * H)), Vector3(near * 0.3, -0.35, 0.9), Vector3(0, -1, 0), Vector3(-near * 1.0, -0.6, -0.2), "palm", "drape")
	elif where == "huddle":      # 坐在长椅上，肩膀挨着肩膀
		f._add(p, "spine", Vector3(0.10, 0.0, side * 0.09))
	elif (where == "ask" and r == me and not seated() or where == "match") and stage != "old":
		# 站得规规矩矩：两手在身前攥着
		var c := f._on_chest(Vector3(0.0, -0.205 * H, 0.105 * H))
		for sg: float in [1.0, -1.0]:
			f._hand(p, sg, c + Vector3(sg * 0.016 * H, 0.008 * H * sg, 0.012 * H * (1.0 - sg)), Vector3(-sg * 0.75, -0.65, 0.15), Vector3(0.0, 0.1, -1.0), Vector3(sg * 1.0, 0.1, -0.5), "palm", "drape")
	if where == "match" and glee >= 0.0:      # 肩膀一抖一抖
		var k := smoothstep(0.4, 0.8, glee) * (1.0 - smoothstep(2.2, 2.8, glee))
		f._add(p, "spine", Vector3(0.05 * k + 0.018 * k * sin(t * 24.0), 0.0, 0.0))
	var hot := float(_cough[r])
	if hot < 0.6 and where != "huddle":
		var k := sin(clampf(hot / 0.42, 0.0, 1.0) * PI)
		f._add(p, "spine", Vector3(0.22, 0.0, 0.0) * k)
		f._add(p, "neck", Vector3(0.24, 0.0, 0.0) * k)
		# 拳头挡在嘴前头
		var sg := -1.0
		f._hand(p, sg, f._on_head(Vector3(-0.10, -0.62, 1.30)), Vector3(0.75, 0.55, 0.0), Vector3(0.2, -0.2, -1.0), Vector3(sg * 1.0, -0.9, 0.1), "palm", "fist", smoothstep(0.0, 0.10, hot) * (1.0 - smoothstep(0.40, 0.60, hot)))


func _place_camera(_u: float) -> void:
	var dt := get_process_delta_time()
	close_k = move_toward(close_k, 1.0 if close_on != null else 0.0, dt * (4.5 if close_on != null else 1.6))
	cam.fov = float(_cam[2])
	var from: Vector3 = _cam[0] + Vector3(sin(t * 0.21) * 0.05, sin(t * 0.33) * 0.02, 0.0)
	cam.look_at_from_position(from, _cam[1], Vector3.UP)
	if shake > 0.0:
		cam.rotate_object_local(Vector3.RIGHT, sin(t * 83.0) * 0.012 * shake)
		shake = maxf(0.0, shake - dt * 2.4)
