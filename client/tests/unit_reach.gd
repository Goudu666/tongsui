extends "res://tests/unit_pursuit.gd"
## 换着起头演：站着干活的手够不够得着。平常每样只从一个起头演几秒，走到台子那头、绳子那头的时候差出一截也看不见
##   godot --headless --path client -s res://tests/unit_reach.gd -- --say
const WHO := [["qing", "childhood"], ["mei", "teen"], ["mei", "young"], ["qing", "middle"], ["mei", "old"]]
const ACTS := ["till", "books", "tray", "garden", "draw"]
const MOST := 0.080          ## 站定了手离该碰的地方最多差多少（米）
const LONG := 0.050          ## 一分钟里差这么多的


func _initialize() -> void:
	await process_frame
	say = "--say" in OS.get_cmdline_user_args()
	Figure.humans = true
	for who: Array in WHO:
		for what: String in ACTS:
			_sweep(who, what)
	if bad == 0:
		print("✓ unit_reach：%s，换着起头手都够得着" % "、".join(ACTS))
	quit(1 if bad else 0)


func _sweep(who: Array, what: String) -> void:
	var worst := 0.0
	var long := 0.0
	for k in 2:
		var f := _build(who[0], who[1], 1 if k == 0 else -1)
		f._seed = 0.05 + 0.69 * k
		f.skill = 0.2 if k == 0 else 0.7
		_start(f, what)
		for i in int(48.0 / DT):
			f.animate(DT)
			if i < 40:
				continue
			for n: String in ["l", "r"]:
				if float(f._pose.get("w_" + n, 0.0)) < 0.98 or f.speed_of("y") > 0.05 or f.speed_of("ik_at_" + n) > 0.05:
					continue
				var off: float = ((f._rel(f.j["hand_" + n]) as Transform3D) * (f._pose["ik_of_" + n] as Vector3)).distance_to(f._pose["ik_at_" + n])
				worst = maxf(worst, off)
				if off > LONG:
					long += DT
		f.free()
	if say:
		print("%s %s %s：最多差 %.0f 毫米，差五厘米以上的 %.1f 秒" % [who[0], who[1], what, worst * 1000.0, long])
	_need(worst < MOST, "%s %s %s：手离该碰的地方 %.0f 毫米" % [who[0], who[1], what, worst * 1000.0])
	_need(long < 6.0, "%s %s %s：手有 %.1f 秒差着五厘米以上" % [who[0], who[1], what, long])
