extends SceneTree
## 顶上那排小签怎么让（ui/tag_row.gd 的 fit）：只排一排，放不下先短主线、再从末尾起只留印，绝不另起一行
## 跑：godot --headless --path client -s res://tests/unit_tag_row.gd

const TagRow := preload("res://scripts/ui/tag_row.gd")

var _failed := 0


func _init() -> void:
	var loose := TagRow.fit(1000.0, 400.0, 250.0, [150.0, 150.0])
	_check(not loose.brief and loose.widths == [150.0, 150.0], "放得下就都写全 %s" % loose)
	var brief := TagRow.fit(600.0, 400.0, 250.0, [150.0, 150.0])
	_check(brief.brief and brief.widths == [150.0, 150.0], "差一点：只短主线 %s" % brief)
	var tail := TagRow.fit(500.0, 400.0, 250.0, [150.0, 150.0])
	_check(tail.brief and tail.widths == [150.0, TagRow.TINY], "再差一点：最后一张只留印 %s" % tail)
	var all := TagRow.fit(300.0, 400.0, 250.0, [150.0, 150.0])
	_check(all.widths == [TagRow.TINY, TagRow.TINY], "实在没地方：都只留印 %s" % all)
	_check(TagRow.fit(300.0, 0.0, 0.0, []).widths.is_empty(), "一张小签也没有时不出错")
	# 五张都摆着、最窄的屏：排得下一排
	var five := TagRow.fit(1016.0, 640.0, 460.0, [190.0, 170.0, 170.0, 200.0, 160.0])
	var sum := 460.0
	for w in five.widths:
		sum += float(w) + TagRow.GAP
	_check(sum - TagRow.GAP <= 1016.0, "三十六岁那几年五张小签要排得下一排，现在 %d" % int(sum))
	if _failed == 0:
		print("✓ unit_tag_row：小签只排一排")
	quit(1 if _failed > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("✗ ", what)
