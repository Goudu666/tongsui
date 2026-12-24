extends SceneTree
## 关键时刻的十五出（drama3d.gd）、按事情的好坏挑哪一出（tone.gd）、心情写在身上（motion3d.gd 的 _feeling）、收手和小步走。
##   godot --headless --path client -s res://tests/unit_acts.gd [-- --say]
const Figure := preload("res://scripts/world3d/figure3d.gd")
const Drama := preload("res://scripts/world3d/drama3d.gd")
const Actor := preload("res://scripts/world/actor.gd")
const Tone := preload("res://scripts/ui/tone.gd")
const STAGES := ["childhood", "teen", "young", "middle", "old"]
const DT := 1.0 / 60.0
var bad := 0
var say := false


func _need(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("✗ ", what)


func _initialize() -> void:
	await process_frame
	say = "--say" in OS.get_cmdline_user_args()
	Figure.humans = true
	_tones()
	for stage: String in STAGES:
		for role: String in ["qing", "mei"]:
			var f := Figure.new()
			root.add_child(f)
			f.build(role, stage)
			f.set_process(false)
			var who := "%s %s" % [stage, role]
			_shows(f, who)
			_hands(f, who)
			_mood(f, who)
			_stroll(f, who)
			_near_mesh(f, who)
			f.free()
	print("✓ 关键时刻和心情" if bad == 0 else "✗ 关键时刻和心情：%d 处" % bad)
	quit(1 if bad else 0)


func _tones() -> void:
	_need(Tone.gate(true, 20) == "win" and Tone.gate(true, 2) == "relief" and Tone.gate(false, -5) == "fail", "关口揭晓挑错了戏")
	_need(Drama.has(Tone.pair("res")) and Drama.has(Tone.pair("miss")), "默契结算挑的戏没有")
	for what: String in Actor.FEEL:
		_need(Drama.has(what) and Actor.EMOTE_CELL.has(what), "街上演不了「%s」" % what)
	var a := Actor.new()
	a.needs = {"mood": 58.0}
	var calm := a.heart()
	a.action_label = "忙着"      # 手上有事就不演，劲头照样留着
	a.feel("fail")
	_need(absf(calm) < 0.05 and a.heart() < -0.8, "落榜以后心情没掉下来")
	a.feel("win")
	_need(a.heart() > 0.8, "考上以后心情没起来")
	a.free()


func _still(f: Node3D, secs := 1.5) -> void:
	f.emote = ""
	f.walking = false
	for i in int(secs / DT):
		f.animate(DT)


func _hand(f: Node3D, n: String) -> Vector3:
	return f._rel(f.j[n]).origin


## 每一出从头演到尾：脚不进地，手不瞬移，脸和别的出不一样
func _shows(f: Node3D, who: String) -> void:
	var faces := {}
	for what: String in Drama.SHOW:
		_still(f, 0.6)
		f.emote = what
		f.emote_t = 0.0
		var low := INF
		var jump := 0.0
		var was := [_hand(f, "hand_l"), _hand(f, "hand_r")]
		for i in 170:                # 一秒三十格，演到五秒半多
			f.animate(1.0 / 30.0)
			for n: String in ["l", "r"]:
				low = minf(low, f._rel(f.j["an_" + n]).origin.y - float(f._spec.ankle))
			for k in 2:
				var at := _hand(f, ["hand_l", "hand_r"][k])
				jump = maxf(jump, at.distance_to(was[k]))
				was[k] = at
			if i == 165:
				faces[what] = f.muscles.out.duplicate()
		_need(low > -0.014, "%s %s：脚陷进地里 %.0f 毫米" % [who, what, -low * 1000.0])
		_need(jump < 0.30, "%s %s：手一帧跳了 %.0f 厘米" % [who, what, jump * 100.0])
		if say:
			print("%s %s 脚 %.0f 毫米，手最快一帧 %.1f 厘米" % [who, what, low * 1000.0, jump * 100.0])
	for q: Array in [["win", "fail"], ["warm", "miss"], ["glad", "worry"], ["relief", "bad"], ["yes", "grief"]]:
		var d := 0.0
		for k: String in faces[q[0]]:
			d += absf(float(faces[q[0]][k]) - float(faces[q[1]].get(k, 0.0)))
		_need(d > 1.2, "%s：「%s」和「%s」是同一张脸（差 %.2f）" % [who, q[0], q[1], d])


## 一出演完收回平常站姿，手一帧最多走十厘米
func _hands(f: Node3D, who: String) -> void:
	for what: String in ["wave", "joy", "laugh", "mad", "shy"]:
		_still(f)
		f.emote = what
		f.emote_t = 0.0
		for i in 108:
			f.animate(DT)
		f.emote = ""
		var was := [_hand(f, "hand_l"), _hand(f, "hand_r")]
		var jump := 0.0
		for i in 60:
			f.animate(DT)
			for k in 2:
				var at := _hand(f, ["hand_l", "hand_r"][k])
				jump = maxf(jump, at.distance_to(was[k]))
				was[k] = at
		if say:
			print("%s %s 收手最快一帧 %.1f 厘米" % [who, what, jump * 100.0])
		_need(jump < 0.10, "%s：%s 演完，手一帧跳了 %.0f 厘米" % [who, what, jump * 100.0])


## 难过的时候头比高兴时低，走路胳膊甩得小
func _mood(f: Node3D, who: String) -> void:
	var head := {}
	var arm := {}
	for m: float in [-1.0, 1.0]:
		f.mood = m
		f.felt = m
		f.emote = ""
		f._actor().deck.only("", f._since * f._actor().pace)        # 只站着，站相照这会儿的心情挑：发到「看蚂蚁」头本来就低
		_still(f, 1.6)
		head[m] = f._rel(f.j.head).basis.z.y      # 脸朝上朝下
		f.walking = true
		f.speed = 1.3
		var lo := INF
		var hi := -INF
		for i in 150:
			f.phase = fmod(f.phase + 1.3 * DT / f._stride_len(), 1.0)
			f.animate(DT)
			if i > 50:
				var z: float = _hand(f, "hand_l").z - f._rel(f.j.chest).origin.z
				lo = minf(lo, z)
				hi = maxf(hi, z)
		arm[m] = hi - lo
		f.walking = false
	f.mood = 0.0
	f.felt = 0.0
	f._actor().deck.rows = []
	if say:
		print("%s 头低 %.0f 度，甩手 %.0f / %.0f 毫米" % [who, rad_to_deg(head[1.0] - head[-1.0]), arm[-1.0] * 1000.0, arm[1.0] * 1000.0])
	_need(head[1.0] - head[-1.0] > 0.10, "%s：难过和高兴，头一样高" % who)
	_need(arm[-1.0] < arm[1.0] + 0.005, "%s：难过时胳膊甩得比高兴时还大" % who)


## 小步走（1.3 米每秒）：踩实的那只脚挪的速度，占人走的速度几成
func _stroll(f: Node3D, who: String) -> void:
	_still(f)
	var goal := Vector3.ZERO
	f.position = Vector3.ZERO
	f.dir = 1
	f.follow(goal, DT, false, true)
	var ft := {"ft_l": [], "ft_r": []}
	for i in 300:
		goal.x += 1.3 * DT
		f.position = f.follow(goal, DT, true)
		f.animate(DT)
		if i > 100:
			for k: String in ft:
				ft[k].append(f.j[k].global_position)
	var slip := 0.0
	var held := 0
	for k: String in ft:
		var lo := INF
		for v: Vector3 in ft[k]:
			lo = minf(lo, v.y)
		for i in range(1, ft[k].size()):
			if ft[k][i].y - lo < 0.022 and ft[k][i - 1].y - lo < 0.022:
				slip += absf(ft[k][i].x - ft[k][i - 1].x)
				held += 1
	var skid := slip / maxf(held * DT, 0.001) / 1.3
	if say:
		print("%s 小步走，脚滑 %.0f%%" % [who, skid * 100.0])
	_need(skid < 0.18, "%s：小步走脚在滑，%.0f%%" % [who, skid * 100.0])
	f.walking = false
	f.position = Vector3.ZERO


## 近看那套网格的每一级减面，三角都只连着挨着的点。编号写错过一回，两只手之间扯出一大片皮（import/pack_person.gd）
func _near_mesh(f: Node3D, who: String) -> void:
	f.sharpen(true)
	for key: String in ["head", "skin"]:
		if not f._worn.has(key):
			continue
		var mesh: Mesh = f._worn[key][0].mesh
		var v: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for lod: Dictionary in RenderingServer.mesh_get_surface(mesh.get_rid(), 0).get("lods", []):
			if float(lod.edge_length) > 0.02:
				continue        # 再粗的那几级本来就只剩个大概
			var idx: PackedByteArray = lod.index_data
			var wide := v.size() > 65535
			var n := idx.size() / (4 if wide else 2)
			var worst := 0.0
			for i in range(0, n - 2, 3):
				var a := v[idx.decode_u32(i * 4) if wide else idx.decode_u16(i * 2)]
				var b := v[idx.decode_u32(i * 4 + 4) if wide else idx.decode_u16(i * 2 + 2)]
				worst = maxf(worst, a.distance_to(b))
			_need(worst < 0.30, "%s：%s 减面以后有一条 %.0f 厘米长的边" % [who, key, worst * 100.0])
	f.sharpen(false)
