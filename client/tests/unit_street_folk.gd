extends SceneTree
## 街坊（town_folk.gd）：各忙各的时候，头、手、脚一帧一帧接得上，不抽、不滑；有人走过来抬头看一眼、点个头；挡了道让一步，让完了回来。
##   godot --headless --path client -s res://tests/unit_street_folk.gd -- --say [--who=7,12]
const Folk := preload("res://scripts/town3d/town_folk.gd")
const Free := preload("res://scripts/walk/free_figure.gd")
const DT := 1.0 / 30.0
const JUMP := {"head": 2.2, "hand": 4.5, "foot": 3.0}      ## 一帧之内快慢变了多少（米每秒，世界里的）算抽了一下
const PLAY := ["hop"]

var bad := 0
var say := false


func _initialize() -> void:
	await process_frame
	say = "--say" in OS.get_cmdline_user_args()
	var only: Array = []
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--who="):
			only = Array(s.get_slice("=", 1).split(",")).map(func(q: String) -> int: return int(q))
	var crowd := Folk.new()
	root.add_child(crowd)
	crowd.settle("summer")
	_pin(crowd)
	for i in crowd.people.size():
		if only.is_empty() or i in only:
			_smooth(crowd.people[i], "%d %s %s" % [i, Folk.WHO[i][0], crowd.people[i].loop])
	_wares(crowd)
	for i in [4, 8, 18]:
		_meet(crowd.people[i], "%d %s" % [i, Folk.WHO[i][0]])
	_yield(crowd.people[22], "22 man")
	crowd.free()
	var seen := {}      # 同一个模子做同一样事的，一座城只演一位，省得超时；--all 一位不落
	for area: String in Folk.BY_AREA.keys() + Folk.MORE.keys():      # 别的块里的街坊：只看自己忙自己的
		if area == "hepan":
			continue
		var there := Folk.new()
		root.add_child(there)
		there.settle("summer", area)
		_pin(there)
		for i in there.people.size():
			var w: Array = Folk.who(area)[i]
			var same := [w[0], w[5], (w[6] as Dictionary).has("seat")]
			if seen.has(same) and not "--all" in OS.get_cmdline_user_args():
				continue
			seen[same] = true
			if only.is_empty() or i in only:
				_smooth(there.people[i], "%s %d %s %s" % [area, i, Folk.who(area)[i][0], there.people[i].loop])
		there.free()
	seen = {}
	for area: String in Folk.BY_AREA.keys() + Folk.MORE.keys():      # 换成「现在」：名单、站的地方都不变，手里忙新的也得接得上
		_now(area, only, seen)
	for season: String in ["spring", "autumn", "winter"]:      # 换季：戴的、搭的跟着换，照样动得起来
		var other := Folk.new()
		root.add_child(other)
		other.settle(season)
		_pin(other)
		var hats := 0
		for f: Node3D in other.people:
			_tick(f)
			hats += f.find_children("kit_*", "", true, false).size()
		if say:
			print("%s：零碎 %d 件" % [season, hats])
		_need(hats >= 6 and (season != "winter" or other.find_children("kit_straw", "", true, false).is_empty()), "%s：街坊身上的零碎不对（%d 件）" % [season, hats])
		other.free()
	if bad == 0:
		print("✓ unit_street_folk：街坊手脚接得上，来人抬头看，挡道让路")
	quit(1 if bad else 0)


const MODERN := ["scroll", "ring", "selfie", "film", "haul", "rider"]


func _now(area: String, only: Array, seen: Dictionary) -> void:
	var was := Folk.new()
	var crowd := Folk.new()
	for c: Node3D in [was, crowd]:
		root.add_child(c)
	was.settle("summer", area)
	crowd.settle("summer", area, "now")
	_pin(crowd)
	_need(crowd.people.size() == was.people.size(), "%s：换成现在，人数变了" % area)
	var busy := {}
	var dressed := 0
	for i in crowd.people.size():
		var f: Node3D = crowd.people[i]
		_need(f.position.is_equal_approx(was.people[i].position) and is_equal_approx(f.rotation.y, was.people[i].rotation.y), "%s %d：换成现在，站的地方变了" % [area, i])
		_need(f.find_children("kit_straw", "", true, false).is_empty() and (Folk.who(area)[i][0] == "worker" or f.find_children("kit_towel", "", true, false).is_empty()), "%s %d：现在还戴着草帽、搭着毛巾" % [area, i])
		dressed += int(str(f.look.season).begins_with("now"))
		if f.loop in MODERN:
			busy[f.loop] = true
			var same := [f.look.model, f.loop, Folk.who(area)[i][6].has("seat")]
			if seen.has(same) and not "--all" in OS.get_cmdline_user_args():
				continue
			seen[same] = true
			if only.is_empty() or i in only:
				_smooth(f, "现在 %s %d %s %s" % [area, i, Folk.who(area)[i][0], f.loop])
	if area == "hepan":      # 这两样名单里还没轮到：送餐的找门牌，坐着打电话
		for q: Array in [[4, "rider"], [2, "ring"]]:
			crowd.people[q[0]].loop = q[1]
			_smooth(crowd.people[q[0]], "现在 %s" % q[1])
	if say:
		print("现在的%s：%d 位里 %d 位换了衣服，手里 %s" % [area, crowd.people.size(), dressed, busy.keys()])
	_need(dressed * 3 >= crowd.people.size() * 2 and busy.size() >= 2, "%s：换成现在看不出来（%d 位换了衣服，%s）" % [area, dressed, busy.keys()])
	was.free()
	crowd.free()


## 起头钉住，不然取自实例号，多读一个文件就换一个，时红时绿。换别的起头扫：--seed=0.3
func _pin(crowd: Node3D) -> void:
	var from := 0.84
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--seed="):
			from = float(s.get_slice("=", 1))
	for i in crowd.people.size():
		crowd.people[i]._seed = from + 0.61 * i


func _need(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		printerr("✗ ", what)


func _at(f: Node3D, n: String) -> Vector3:
	return f.global_transform * Transform3D(Basis(Vector3.UP, float(f._yaw)), Vector3.ZERO) * (f._rel(f.j[n]) as Transform3D).origin


func _tick(f: Node3D) -> void:
	f.animate(DT)


func _smooth(f: Node3D, who: String) -> void:
	for i in 60:
		_tick(f)
	var was := {}
	var v := {}
	var worst := {"head": 0.0, "hand": 0.0, "foot": 0.0}
	var when := {}
	var slid := 0.0
	var reach := 0.0
	var low: float = f._spec.ankle * f.scale.x      # 脚底踩平了，脚踝这么高
	for i in int(40.0 / DT):
		_tick(f)
		for n: String in ["head", "hand_l", "hand_r", "an_l", "an_r"]:
			var at := _at(f, n)
			if was.has(n):
				var now: Vector3 = (at - (was[n] as Vector3)) / DT
				if v.has(n):
					var kind := "foot" if n.begins_with("an") else n.get_slice("_", 0)
					var d := now.distance_to(v[n])
					if d > float(worst[kind]):
						worst[kind] = d
						when[kind] = "%s %.1f" % [n, f.loop_t]
					if kind == "foot" and at.y < low + 0.008 and not f.loop in PLAY:
						var q := Vector2(now.x, now.z).length() if absf(now.y) < 0.02 else 0.0
						if q > slid:
							slid = q
							when["slid"] = "%s %.1f 高 %.3f" % [n, f.loop_t, at.y - low]
				v[n] = now
			was[n] = at
		for n: String in ["l", "r"]:
			if float(f._pose.get("w_" + n, 0.0)) > 0.98 and f.speed_of("ik_at_" + n) < 0.05:
				reach = maxf(reach, ((f._rel(f.j["hand_" + n]) as Transform3D) * (f._pose["ik_of_" + n] as Vector3)).distance_to(f._pose["ik_at_" + n]))
	if say:
		print("%-22s 头 %.1f 手 %.1f 脚 %.1f 滑 %.2f 手差 %.0f 毫米  %s" % [who, worst.head, worst.hand, worst.foot, slid, reach * 1000.0, when])
	if f.loop in PLAY:
		return
	for k: String in JUMP:
		_need(float(worst[k]) < float(JUMP[k]), "%s：%s 抽了一下，一帧变了 %.1f 米每秒（%s）" % [who, k, worst[k], when.get(k, "")])
	_need(slid < 0.25, "%s：脚在地上滑，每秒 %.2f 米" % [who, slid])
	_need(reach < 0.09, "%s：手离该碰的地方 %.0f 毫米" % [who, reach * 1000.0])


## 壶嘴对着碗、剪子挨着头、手在搓板上
func _wares(crowd: Node3D) -> void:
	for f: Node3D in crowd.people:
		if f.loop == "pour":
			var far := 0.0
			var n := 0
			for i in int(17.0 / DT):
				_tick(f)
				if f._pose.get("pen_at", Vector3.ZERO) == Vector3.ZERO or not (f.props.tea as Node3D).visible:
					continue
				n += 1
				var tip: Vector3 = (f._fig_xf(f.props.kettle) as Transform3D) * (Vector3(0.120, -0.033, 0.0) * float(f.height))
				var best := INF
				for m: Vector3 in f.place.mark:
					var c: Vector3 = m / f.scale.x
					best = minf(best, Vector2(tip.x - c.x, tip.z - c.z).length())
				far = maxf(far, best)
			if say:
				print("倒茶：壶嘴离碗心最远 %.0f 毫米，倒了 %.1f 秒" % [far * 1000.0, n * DT])
			_need(far < 0.045 and n * DT > 4.0, "倒茶：壶嘴离碗心 %.0f 毫米，倒了 %.1f 秒" % [far * 1000.0, n * DT])


func _star(at: Vector3) -> Node3D:
	var s := Free.new()
	root.add_child(s)
	s.build("mei", "young", {})
	s.set_process(false)
	s.scale = Vector3.ONE * 1.3
	s.position = at
	return s


func _side(f: Node3D, to: Vector3) -> float:
	var head: Basis = f.global_basis.orthonormalized() * Basis(Vector3.UP, float(f._yaw)) * (f._rel(f.j.head) as Transform3D).basis.orthonormalized()
	var d := to - f.global_position
	return absf(angle_difference(atan2(head.z.x, head.z.z), atan2(d.x, d.z)))


## 从旁边走过来，一米六跟前站住：头转过去了，笑了；走远了不看了
func _meet(f: Node3D, who: String) -> void:
	var fore := Vector3(sin(f.rotation.y), 0.0, cos(f.rotation.y))
	var left := Vector3(fore.z, 0.0, -fore.x)
	var s := _star(f.position + fore * 1.6 + left * 9.0)
	var best := 9.0
	var held := 0.0
	var greet := 0.0
	for i in int(16.0 / DT):
		s.position = f.position + fore * 1.6 + left * maxf(1.2, 9.0 - i * DT * 1.5)
		_tick(f)
		var off := _side(f, s.position)
		best = minf(best, off)
		held += DT if off < 0.45 else 0.0
		greet = maxf(greet, f.aware.greet)
	if say:
		print("%s 来人：头最近差 %.0f 度，看了 %.1f 秒" % [who, rad_to_deg(best), held])
	_need(best < 0.35 and held > 0.8 and greet > 0.9, "%s：有人走到跟前没抬头看（差 %.0f 度，%.1f 秒）" % [who, rad_to_deg(best), held])
	_need(held < 13.0, "%s：盯着人一直看" % who)
	s.free()


## 直冲着走过来：让开够宽，脚不滑，人走了回到原处
func _yield(f: Node3D, who: String) -> void:
	var home := f.position
	var low := minf(_at(f, "an_l").y, _at(f, "an_r").y)
	var fore := Vector3(sin(f.rotation.y), 0.0, cos(f.rotation.y))
	for from: float in [6.0, -6.0]:
		var s := _star(home + fore * from)
		var near := 9.0
		var slid := 0.0
		var was := {}
		for i in int(16.0 / DT):
			s.position = home + fore * (from - signf(from) * i * DT * 1.6) + Vector3(fore.z, 0.0, -fore.x) * 0.15
			_tick(f)
			near = minf(near, Vector2(s.position.x - f.position.x, s.position.z - f.position.z).length())
			for n: String in ["an_l", "an_r"]:
				var at := _at(f, n)
				if was.has(n) and at.y < low + 0.008:
					slid = maxf(slid, Vector2(at.x - was[n].x, at.z - was[n].z).length() / DT)
				was[n] = at
		if say:
			print("%s 让路（从%s）：最近 %.2f 米，踩住的脚滑 %.2f 米每秒，离原处 %.3f" % [who, "前" if from > 0.0 else "后", near, slid, f.position.distance_to(home)])
		_need(near > 0.80, "%s：挡着道不让，擦身只隔 %.2f 米" % [who, near])
		_need(slid < 0.30, "%s：让路的时候脚在地上滑，每秒 %.2f 米" % [who, slid])
		_need(f.position.distance_to(home) < 0.02, "%s：让完路没回原处" % who)
		s.free()
