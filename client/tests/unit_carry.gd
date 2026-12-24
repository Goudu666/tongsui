extends SceneTree
## 随身的东西（carry3d.gd）和站着的活气：
##     godot --headless --path client -s res://tests/unit_carry.gd [-- --say]
const Figure := preload("res://scripts/world3d/figure3d.gd")
const Carry := preload("res://scripts/world3d/carry3d.gd")
const DT := 1.0 / 30.0
## 站着二十秒，身子慢到每秒 3 厘米以下的时间最多占几成
const STILL := {"qing_young": 0.60, "mei_young": 0.60, "mei_teen": 0.60, "qing_middle": 0.80, "mei_old": 0.85}

var bad := 0
var say := false


func _initialize() -> void:
	say = "--say" in OS.get_cmdline_user_args()
	await process_frame
	for who: String in Carry.OF:
		_check(who)
	for who: String in STILL:
		_alive(who)
	_need(_make("qing_young").bag == null, "青年小满不该有随身的东西")
	print("✓ 随身的东西" if bad == 0 else "✗ 随身的东西：%d 处不对" % bad)
	quit(1 if bad > 0 else 0)


func _need(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("✗ ", what)
	elif say:
		print("  ", what)


func _make(who: String) -> Node3D:
	var f: Node3D = Figure.new()
	root.add_child(f)
	f.build(who.get_slice("_", 0), who.get_slice("_", 1))
	f.set_process(false)
	return f


func _run(f: Node3D, secs: float) -> void:
	for i in int(secs / DT):
		f.animate(DT)


func _check(who: String) -> void:
	var f := _make(who)
	f._actor().deck.only("", 0.0)
	_run(f, 1.0)
	var bag: RefCounted = f.bag
	_need(bag != null and bag.node.visible, who + " 在外头站着：东西带着")
	if bag.kind == "pack":
		_need(bag._straps[0][1].visible and not bag._straps[0][0].visible, who + " 左手拽着带子：左边那根绷起来")
	else:
		var tall: float = bag.node.get_meta("tall")
		var side: float = signf(bag.node.position.x)
		_need(bag.node.position.y > tall + 0.05, who + " 拎着：离地 %.2f 米" % (bag.node.position.y - tall))
		f.dir = -f.dir
		_run(f, 1.5)
		_need(signf(bag.node.position.x) == -side, who + " 转过身：换到另一只手上")
		f.emote = "wave"
		_run(f, 0.8)
		_need(absf(bag.node.position.y - tall) < 0.01, who + " 招手：搁在地上")
		f.emote = ""
		_run(f, 1.2)
		_need(bag.node.position.y > tall + 0.05, who + " 招完手：又拎起来")
		f.walking = true
		f.speed = 1.3
		var low := 9.0
		for i in 45:
			f.phase += 1.3 * DT / f._stride_len()
			f.animate(DT)
			low = minf(low, bag.node.position.y - tall)
		_need(low > 0.02, who + " 走着：包底离地最少 %.2f 米" % low)
		f.walking = false
	f.air = {"inside": true}
	_run(f, 0.2)
	_need(not bag.node.visible, who + " 进了屋：放下了")
	f.air = {}
	f.loop = "read"
	_run(f, 0.2)
	_need(not bag.node.visible, who + " 手上有活：不带")
	f.free()


func _alive(who: String) -> void:
	var f := _make(who)
	f._seed = 1.0
	_run(f, 1.0)
	var last := {}
	var still := 0
	var n := 0
	for i in int(20.0 / DT):
		f.animate(DT)
		var v := 0.0
		for k: String in ["head", "hand_l", "hand_r", "chest", "hips"]:
			var at: Vector3 = (f.j[k] as Node3D).global_position
			v += at.distance_to(last.get(k, at)) / DT / 5.0
			last[k] = at
		still += int(v < 0.03)
		n += 1
	var part := float(still) / n
	_need(part <= float(STILL[who]), "%s 站着：几乎没动的时间占 %.0f%%（最多 %.0f%%）" % [who, part * 100.0, float(STILL[who]) * 100.0])
	f.free()
