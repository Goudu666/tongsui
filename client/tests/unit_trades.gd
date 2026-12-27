extends "res://tests/unit_pursuit.gd"
## 干活（trades3d.gd）：砌墙、锉活、站柜台、算账、查房，每样的每出小动作都演一遍；
## 手里的东西真碰着活儿：砖搁下去和墙上那块对得上，左手没离开砖；锉刀贴着活儿走；锤子落在样冲帽上；指头点着算盘珠；笔尖挨着纸
##   godot --headless --path client -s res://tests/unit_trades.gd -- --say
const Works := preload("res://scripts/world3d/works3d.gd")


func _which() -> Array:
	return Pursuit.Trades.ALL


func _rest() -> void:
	_touch()
	_grow()


## 量法：干活的时候每一帧记手里那件东西离它该碰着的地方多远（毫米），看九成五的帧在多少以内
func _touch() -> void:
	var sign_ := ""
	for who: Array in [["qing", "young", 0.9], ["mei", "middle", 0.2], ["qing", "old", 0.6]]:
		var f := _build(who[0], who[1])
		f.skill = who[2]
		var H: float = f.height
		for what: String in ["mason", "filing", "till", "ward"]:
			_start(f, what)
			var off := {}
			for i in int(46.0 / DT):
				f.animate(DT)
				if i < 40 or f._everyday().pursuit._now(what, f.loop_t).name != "":
					continue
				match what:
					"mason":
						var brick: Node3D = f.props.get("brick")
						if brick != null and brick.visible:
							var at := brick.position
							var hand: Vector3 = f._rel(f.j.hand_l) * (f._pose.ik_of_l as Vector3)
							_note(off, "左手离砖面", absf((brick.transform.affine_inverse() * hand).y - Works.BRICK.y * 0.5 * H))
							var job: Dictionary = f._everyday().pursuit.trades.last.job
							var spot := Vector3(0, 0, job.at) + Works.brick_at(job.n) * H
							if at.distance_to(spot) < 0.006 * H:
								_note(off, "砖和墙对缝", at.distance_to(spot))
					"filing":
						var file: Node3D = f.props.get("file")
						var jaw := Vector3(0, Works.BENCH.y + Works.JAW.y + Works.WORK, Pursuit.Trades.BENCH + Works.JAW.z) * H
						if file != null and file.visible and f._everyday().pursuit.trades.last.job.dust > 0.05 and f._everyday().pursuit.trades.last.job.dust < 0.95:
							var on := file.transform.affine_inverse() * jaw
							if on.y < -Works.FILE[0] * H and on.y > -Works.FILE[1] * H and float(f._everyday().pursuit.trades.last.get("file", 1.0)) < 0.05:
								_note(off, "锉刀离活儿", maxf(0.0, absf(on.z) - 0.0028 * H))
						var ham: Node3D = f.props.get("hammer")
						if ham != null and ham.visible:
							var head := ham.transform * (Vector3(0.0, -0.128, 0.0) * H)
							off["锤子最低"] = minf(off.get("锤子最低", 9.0), absf(head.y - jaw.y - 0.045 * H) if head.distance_to(jaw) < 0.09 * H else 9.0)
					"till":
						var tip: Vector3 = f._rel(f.j.hand_r) * (f._pose.ik_of_r as Vector3)
						var pen: Node3D = f.props.get("biro")
						if pen != null and pen.visible:
							var nib := pen.transform * (Vector3(0, -0.020, 0) * H)
							off["笔尖最近"] = minf(off.get("笔尖最近", 9.0), absf(nib.y - (Works.TILL.y + 0.0085) * H))
						elif tip.y < (Works.TILL.y + 0.018) * H:
							off["指头碰珠子"] = minf(off.get("指头碰珠子", 9.0), absf(tip.y - (Works.TILL.y + 0.0150) * H))
					"ward":
						var pen: Node3D = f.props.get("biro")
						var clip: Node3D = f.props.get("clipboard")
						if pen != null and pen.visible and clip.visible:
							var nib := clip.transform.affine_inverse() * (pen.transform * (Vector3(0, -0.020, 0) * H))
							if absf(nib.x) < 0.05 * H and nib.y > -0.03 * H and nib.y < 0.11 * H and absf(nib.z) < 0.03 * H:
								sign_ = "%.4f" % (nib.z / H)
								_note(off, "笔尖离纸", maxf(0.0, absf(nib.z - 0.006 * H)))
			for k: String in off:
				var v: float = (off[k] as Array)[(off[k] as Array).size() * 9 / 10] if off[k] is Array and _sorted(off[k]) else off[k]
				var most: float = {"左手离砖面": 14.0, "砖和墙对缝": 12.0, "锉刀离活儿": 10.0, "锤子最低": 12.0, "笔尖最近": 8.0, "指头碰珠子": 6.0, "笔尖离纸": 18.0}[k]
				if k == "笔尖离纸" and say:
					print("   ", sign_)
				_need(v * 1000.0 < most, "%s %s %s：%s 差 %.0f 毫米" % [who[0], who[1], what, k, v * 1000.0])
				if say:
					print("%s %s %s：%s %.1f 毫米%s" % [who[0], who[1], what, k, v * 1000.0, "（%d 帧）" % (off[k] as Array).size() if off[k] is Array else ""])
			_need(not off.is_empty(), "%s %s %s：一帧都没量着" % [who[0], who[1], what])
		f.free()


func _note(off: Dictionary, k: String, v: float) -> void:
	if not off.has(k):
		off[k] = []
	(off[k] as Array).append(v)


func _sorted(list: Array) -> bool:
	list.sort()
	return true


## 墙一块一块长起来，砌满了沉下去接着来；算盘上的数只多不少
func _grow() -> void:
	var f := _build("qing", "middle")
	f.skill = 0.7
	_start(f, "mason")
	var most := 0
	var was := 0
	var back := 0
	for i in int(170.0 / 0.05):
		f.animate(0.05)
		var n: int = f._everyday().pursuit.trades.last.job.n
		if n < was:
			back += 1
			_need(was == Works.ROWS * Works.ACROSS, "墙砌到第 %d 块就没了" % was)
		was = n
		most = maxi(most, n)
	_need(most == Works.ROWS * Works.ACROSS and back <= 2, "墙最多砌到 %d 块，重来 %d 回" % [most, back])
	_start(f, "books")
	var sum := 0
	for i in int(9.0 / 0.05):
		f.animate(0.05)
		var now := int(f._everyday().pursuit.trades.last.job.digits)
		_need(now >= sum, "算盘上的数往回跳：%d → %d" % [sum, now])
		sum = maxi(sum, now)
	_need(sum > 0, "算盘上一直是零")
	f.free()
