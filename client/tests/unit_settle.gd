extends SceneTree
## 手停得稳不稳、站着是不是活的：换站法、换动作、动作没演完就迈步，手和头一格里都不许闪过去；中老年和街坊站着，几乎没动的时间不能太长。--say 把数打出来
##   godot --headless --path client -s res://tests/unit_settle.gd -- --say
const Figure := preload("res://scripts/world3d/figure3d.gd")
const DT := 1.0 / 60.0
const PARTS := ["head", "hand_l", "hand_r", "chest", "hips"]
## 伸完懒腰两条胳膊一松劲掉下来，是最快的一下，六七米；再快就是闪过去的
const HAND := 8.5
const HEAD := 4.5
var bad := 0
var say := false


func _need(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		printerr("✗ ", what)


func _figure(who: String) -> Node3D:
	var id := who.get_slice(":", 0)
	var stage := who.get_slice(":", 1)
	var f: Node3D = Figure.new()
	root.add_child(f)
	if id.begins_with("folk"):
		f.build("folk", stage, {"model": id, "stage": stage, "height": 1.6, "girl": id in ["folk_aunt", "folk_granny", "folk_woman", "folk_girl"], "old": stage == "old"})
	else:
		f.build(id, stage)
	f.set_process(false)
	f._seed = 1.0
	return f


func _initialize() -> void:
	await process_frame
	say = "--say" in OS.get_cmdline_user_args()
	Figure.humans = true
	seed(7)
	# 站一分钟：[谁, 几乎没动的时间最多占几成]
	for row: Array in [["mei:old", 0.60], ["qing:old", 0.60], ["mei:middle", 0.60], ["qing:middle", 0.62], ["mei:young", 0.55], ["folk_aunt:middle", 0.65], ["folk_granny:old", 0.60], ["folk_grandpa:old", 0.60], ["folk_uncle:old", 0.60]]:
		_stand(row[0], row[1])
	for who: String in ["qing:young", "mei:young", "mei:teen", "mei:old"]:
		_leave(who)
	for stage: String in ["childhood", "teen", "young", "middle", "old"]:
		_side_by_side(stage)
	print("✓ 停得稳、站得活" if bad == 0 else "✗ 停得稳、站得活：%d 处" % bad)
	quit(1 if bad else 0)


func _stand(who: String, most: float) -> void:
	var f := _figure(who)
	for i in 60:
		f.animate(DT)
	var was := {}
	var still := 0
	var top := {"hand": 0.0, "head": 0.0}
	var total := int(60.0 / DT)
	for i in total:
		f.animate(DT)
		var sum := 0.0
		for n: String in PARTS:
			var at: Vector3 = (f.j[n] as Node3D).global_position
			if was.has(n):
				var v := at.distance_to(was[n]) / DT
				sum += v / PARTS.size()
				var k := n.left(4)
				if top.has(k):
					top[k] = maxf(top[k], v)
			was[n] = at
		still += int(sum < 0.03)
	var part := float(still) / total
	if say:
		print("%-18s 几乎没动 %.0f%%  手最快 %.1f  头最快 %.1f 米每秒" % [who, part * 100.0, top.hand, top.head])
	_need(part < most, "%s 站一分钟，%.0f%% 的时间几乎没动" % [who, part * 100.0])
	_need(top.hand < HAND, "%s 站着，手一格闪过去，每秒 %.1f 米" % [who, top.hand])
	_need(top.head < HEAD, "%s 站着，头一格闪过去，每秒 %.1f 米" % [who, top.head])
	f.free()


## 两个人挨着站十分钟：一个换站法的时候让开另一个，不许站得像照镜子。先各站各的数一遍，好知道本来会撞多少
func _side_by_side(stage: String) -> void:
	var a := _figure("qing:" + stage)
	var b := _figure("mei:" + stage)
	var part := [0.0, 0.0]
	var kinds := {}
	for near in 2:
		if near:
			a.partner = b
			b.partner = a
			a.mate = b.position + Vector3.UP
			b.mate = a.position + Vector3.UP
		for f: Node3D in [a, b]:
			f.animate(DT)
			f._actor().deck.rows = []
			f._actor().deck.stand = ""
		var stands: RefCounted = a._actor().deck.stands
		for i in 3000:
			for f: Node3D in [a, b]:
				f._actor().deck.tick(i * 0.2)
			var mine: String = a._actor().deck.stand
			var theirs: String = b._actor().deck.stand
			part[near] += float(stands.alike(mine, theirs)) / 3000.0
			if near:
				kinds["小满 " + mine] = true
				kinds["阿蘅 " + theirs] = true
	if say:
		print("%-10s 并排站着像照镜子：各站各的 %.0f%%，互相让着 %.0f%%；换过 %d 种" % [stage, part[0] * 100.0, part[1] * 100.0, kinds.size()])
	_need(part[1] == 0.0, "%s 两个人并排，%.0f%% 的时间站得像照镜子" % [stage, part[1] * 100.0])
	_need(kinds.size() >= 5, "%s 两个人让来让去，只剩 %d 种站法" % [stage, kinds.size()])
	a.free()
	b.free()


## 走、停、招手、笑、没笑完就走、难过、没难过完又走
func _leave(who: String) -> void:
	var f := _figure(who)
	var goal := Vector3.ZERO
	f.follow(goal, DT, false, true)
	var was := {}
	var top := 0.0
	var where := ""
	for seg: Array in [["walk", 1.6], ["", 1.4], ["wave", 1.4], ["", 0.8], ["laugh", 1.8], ["walk", 1.4], ["", 1.2], ["sad", 1.6], ["walk", 1.2]]:
		for i in int(float(seg[1]) / DT):
			var walk: bool = seg[0] == "walk"
			if walk:
				goal.x += 1.3 * DT
			f.walking = walk
			f.position = f.follow(goal, DT, walk)
			var emote: String = "" if walk else seg[0]
			if f.emote != emote:
				f.emote_t = 0.0
			f.emote = emote
			f.animate(DT)
			for n: String in ["hand_l", "hand_r"]:
				var at: Vector3 = (f.j[n] as Node3D).global_position - f.position
				if was.has(n) and at.distance_to(was[n]) / DT > top:
					top = at.distance_to(was[n]) / DT
					where = "%s 第 %.2f 秒" % [seg[0], i * DT]
				was[n] = at
	if say:
		print("%-18s 一路做过来手最快 %.1f 米每秒（%s）" % [who, top, where])
	_need(top < 6.5, "%s 手甩得太急：每秒 %.1f 米（%s）" % [who, top, where])
	f.free()
