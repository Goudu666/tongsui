extends SceneTree
## 街上走路的路人（walk/folk.gd）：迎面走过去，他提前让半步、走着就错过去，不从人身上穿、不来回换边；近前抬头看你一眼、点个头。
##   godot --headless --path client -s res://tests/unit_passerby.gd      （-- --say 每一场都打出数，--seed= 换着扫）
const Map := preload("res://scripts/walk/map.gd")
const DT := 1.0 / 30.0
const ROADS := [["早点铺", "三号楼门口"], ["胡同口", "胡同东口"]]      ## 宽街、窄胡同
## [名字, 我偏路中线多少, TA 在我右手边多远（0 是不在）, 我走多快]
const CASES := [["正对着", 0.0, 0.0, 2.3], ["偏左一点", -0.35, 0.0, 2.3], ["偏右一点", 0.35, 0.0, 2.3], ["跑着来", 0.1, 0.0, 4.8], ["牵着手", -0.4, 0.8, 2.3], ["牵着手，他正对着 TA", -0.8, 0.8, 2.3], ["我站着不动", 0.0, 0.0, 0.0]]
var w: Node3D
var bad := 0
var seed_ := 1


func _no(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("✗ ", what)


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed_ = int(a.trim_prefix("--seed="))
	w = load("res://scenes/walk.tscn").instantiate()
	w.quiet = true
	root.add_child(w)
	while not w.on:
		await process_frame
	w.set_process(false)
	w.folk.count(0)
	w.folk.count(2)
	var q: Array = w.folk._all[1]
	w.folk._all = [q]
	for f: Node3D in [q[0].fig, w.me.fig, w.ta.fig]:
		f.set_process(false)
	for r: Array in ROADS:
		for c: Array in CASES:
			await _meet(q, c, r)
	print("✓ 路人：迎面走来提前让开、走着错过去，看一眼、点个头（%d 场）" % (CASES.size() * ROADS.size()) if bad == 0 else "✗ %d 处不对" % bad)
	quit(1 if bad else 0)


func _meet(q: Array, c: Array, r: Array) -> void:
	var f: CharacterBody3D = q[0]
	var a: Vector2 = w.city.near(Map.P[r[0]])
	var b: Vector2 = w.city.near(Map.P[r[1]])
	var way := (b - a).normalized()
	var right := Vector2(-way.y, way.x)          # 我从 b 往 a 走，这是我的右手边
	f.jump(Map.to3(a))
	f.fig.eyes.see = Vector3.INF
	f.fig._meet = f.fig.Aware.new(f.fig)
	f.fig._meet._rng.seed = seed_        # 起头钉住，不然看不看那一眼碰运气
	q[1].set_off(f.position, b)
	q[4] = 0.0
	q[5] = 0
	w.folk._was = [Vector3.INF, Vector3.INF]
	var v := float(c[3])
	var span := minf(a.distance_to(b), 13.0)
	var at := a + way * (span if v > 0.0 else 6.0) + right * float(c[1])
	var least := 99.0
	var halt := 0.0
	var longest := 0.0
	var flips := 0
	var side := 0
	var saw := 0
	var turned := 0.0
	var wide := 0.0
	for i in 400:
		at -= way * v * DT
		var pair: Array = [Map.to3(at), Map.to3(at + right * float(c[2])) if float(c[2]) > 0.0 else Map.to3(at) + Vector3(0, 0, 60)]
		for k in 2:
			var who: CharacterBody3D = [w.me, w.ta][k]
			who.put(pair[k], atan2(-way.x, way.y), v > 0.0, DT)
			who.fig.global_position = pair[k]
		w.folk.tick(pair[0], pair[1], DT)
		f.fig.animate(DT)
		await process_frame
		var here := Map.flat(f.position)
		var near := minf(f.position.distance_to(pair[0]), f.position.distance_to(pair[1]))
		if near < least:
			least = near
		halt = halt + DT if f.pace < 0.2 else 0.0
		longest = maxf(longest, halt)
		wide = maxf(wide, absf((here - a).dot(right)))
		if int(q[5]) != 0 and int(q[5]) != side:
			flips += 1 if side != 0 else 0
			side = int(q[5])
		if f.fig.eyes.see.is_finite() and near < 7.5:
			saw += 1
			turned = maxf(turned, absf(f.fig.eyes._at.x))
		if (here - at).dot(way) > 2.5 or not q[1].busy():
			break
	var what := "%s，%s" % [r[0], c[0]]
	var past := (Map.flat(f.position) - at).dot(way) > 1.0
	if "--say" in OS.get_cmdline_user_args():
		print("  %s：最近隔 %.2f 米，停了 %.1f 秒，偏出去 %.2f 米，换边 %d 回，看了 %.1f 秒，头转 %.2f" % [what, least, longest, wide, flips, saw * DT, turned])
	_no(past, "%s：没错过去" % what)
	_no(least > 0.85, "%s：擦得太近，%.2f 米" % [what, least])
	_no(longest < 0.6, "%s：停了 %.1f 秒" % [what, longest])
	_no(flips == 0, "%s：左右换了 %d 回" % [what, flips])
	_no(saw * DT > (0.5 if v < 3.0 else 0.2),      # 跑着来的，三米里头只有不到半秒
		 "%s：没抬头看" % what)
