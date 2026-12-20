extends SceneTree
## 本地角色被服务器校正以后还走不走得到（不需要服务器）：godot --headless --path client -s res://tests/unit_reconcile.gd
## 手机卡一下，两次上报之间走得比服务器的限速远，服务器会把那一步截短，world_view 把差值一帧一帧补给 actor.nudge。
## 查：半路上被截，人还是走到点的那个地方；站住以后才被截回来，重新走过去；服务器一直不放行，不来回拉锯。
## 这条是 tools/net_e2e.sh 十回里红一回查出来的：原来终点跟着校正一起挪，人停在差十几个像素的地方。

const Actor := preload("res://scripts/world/actor.gd")

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _walker(from: Vector2, to: Vector2) -> Node2D:
	var a = Actor.new()
	a.is_local = true
	a.position = from
	a.walk_target = to
	return a


## 走到走不动为止
func _settle(a: Node2D) -> void:
	for i in 200:
		a.advance(0.05)


func _init() -> void:
	var target := Vector2(1500, 720)

	# 半路上被截短了一步：人往回挪，终点不挪
	var a := _walker(Vector2(180, 720), target)
	a.advance(1.0)
	check(is_equal_approx(a.position.x, 180.0 + Actor.WALK_SPEED), "先走一秒")
	a.nudge(Vector2(-16, 0))
	check(is_equal_approx(a.position.x, 180.0 + Actor.WALK_SPEED - 16.0), "校正挪的是人")
	_settle(a)
	check(a.position.is_equal_approx(target), "半路被截，还是走到点的那个地方（%s）" % a.position)
	a.free()

	# 已经站住了，最后一步才被截回来：重新走过去
	a = _walker(Vector2(1400, 720), target)
	_settle(a)
	check(a.position.is_equal_approx(target), "先走到")
	a.nudge(Vector2(-10, 0))
	a.nudge(Vector2(-6, 0))  # 校正是分几帧补的
	check(is_equal_approx(a.position.x, 1484.0), "被截回十六个像素")
	_settle(a)
	check(a.position.is_equal_approx(target), "站住以后被截回来，重新走到（%s）" % a.position)

	# 服务器一直不放行：重走 RESUME_MAX 回就停，不来回拉锯
	for i in Actor.RESUME_MAX - 1:
		a.nudge(Vector2(-16, 0))
		_settle(a)
		check(a.position.is_equal_approx(target), "第 %d 回还接着走" % (i + 2))
	a.nudge(Vector2(-16, 0))
	_settle(a)
	check(is_equal_approx(a.position.x, 1484.0), "回数用完了就停在服务器给的地方（%s）" % a.position)

	# 重新点一个地方，回数重新算
	a.walk_target = Vector2(1600, 720)
	_settle(a)
	a.nudge(Vector2(-16, 0))
	_settle(a)
	check(a.position.is_equal_approx(Vector2(1600, 720)), "新的一趟又能接着走")

	# 沿着拐了弯的路走（截图工具用的 set_path）：拐点跟着挪，终点不挪
	a.position = Vector2(0, 720)
	a.set_path(PackedVector2Array([Vector2(100, 720), Vector2(100, 260), Vector2(400, 260)]))
	a.nudge(Vector2(-20, 0))
	check(a._path[0].is_equal_approx(Vector2(80, 720)) and a._path[2].is_equal_approx(Vector2(400, 260)), "拐点跟着挪，终点不挪")
	_settle(a)
	check(a.position.is_equal_approx(Vector2(400, 260)), "拐着弯也走到终点")

	# 在忙的人不走（被服务器放在行动点上）
	a.walk_target = Vector2(900, 260)
	a.action_label = "写作业中"
	_settle(a)
	check(a.position.is_equal_approx(Vector2(400, 260)), "在忙的人不动")
	a.free()

	print("✓ 校正以后还走得到：半路被截 / 站住以后被截 / 不拉锯 / 拐弯的路" if fails == 0 else "✗ %d 项失败" % fails)
	quit(1 if fails > 0 else 0)
