extends SceneTree
## 全屏卡揭开以后不许再挡手：godot --headless --path client -s res://tests/unit_fx_input.gd
## 年代卡、章首卡、长大的墨卡（带成绩单）揭开以后，卡上的字和画只是变透明、还挂在最上面那层（fx，50 层）。
## 里头要是有一个默认吃点击的节点（空白的 Control、竖线 ColorRect），就会隐身盖在屏幕上，吞掉底下弹窗选项的点击
## （11-28 真机试玩：一件默契事件三分钟点不动）。无头模式下点击送不进界面，这里查的是「实际生效的鼠标过滤」：
## 卡揭开以后，fx 这一层底下除了那张墨（它藏起来了）没有一个节点还接点击。

const Fx := preload("res://scripts/ui/fx.gd")
const P := preload("res://scripts/ui/palette.gd")

var fails := 0
var fx: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _initialize() -> void:
	_run()


func _secs(s: float) -> void:
	await create_timer(s).timeout


## fx 底下还会接点击的节点（看的是算上祖先 mouse_behavior_recursive 以后实际生效的那个）
func _catchers() -> Array:
	var out: Array = []
	var stack: Array = fx.get_children()
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is Control and n.is_visible_in_tree() and n.get_mouse_filter_with_override() != Control.MOUSE_FILTER_IGNORE:
			out.append("%s(%s)" % [n.name, n.get_class()])
	return out


func _run() -> void:
	fx = Fx.new()
	root.add_child(fx)
	await _secs(0.1)
	check(_catchers().is_empty(), "什么卡都没有：不挡手 %s" % str(_catchers()))

	# 年代卡：盖着的时候那张墨接点击（点一下揭开），揭开以后谁都不接
	fx.era_cards([[["九十年代", 30, P.PAPER], ["下海", 80, P.PAPER], ["一段话。", 30, P.PAPER]]])
	await _secs(1.0)
	check(fx.era_up(), "年代卡盖着")
	check(not _catchers().is_empty(), "年代卡盖着的时候挡手（点一下是翻过去）")
	fx.dismiss()
	await _secs(1.4)
	check(not fx.era_up() and not fx.is_busy(), "年代卡揭开了")
	check(_catchers().is_empty(), "年代卡揭开以后不挡手：%s" % str(_catchers()))

	# 章首卡（画、两个圆）
	fx.chapter_card("第二章", "一个班", "从楼门口到校门口，一走六年。", "● ● ○ ○ ○ ○ ○", "6 岁", 1.0, "新去处 小学", 2)
	await _secs(6.0)
	check(not fx.is_busy(), "章首卡自己揭开了")
	check(_catchers().is_empty(), "章首卡揭开以后不挡手：%s" % str(_catchers()))

	# 长大的墨卡带成绩单（中间一道竖线；成绩单放一块默认吃点击的 Control，放在卡上也不该挡手）
	fx.report_hook = func() -> Control:
		var c := Control.new()
		c.custom_minimum_size = Vector2(600, 400)
		return c
	fx.stage_card("7 岁", "长大了", P.INK)
	await _secs(1.5)
	fx.dismiss()  # 成绩单那张：点一下快放
	await _secs(3.0)
	check(not fx.is_busy(), "长大的卡揭开了")
	check(_catchers().is_empty(), "带成绩单的长大卡揭开以后不挡手：%s" % str(_catchers()))

	if fails == 0:
		print("✓ 全屏卡：盖着时挡手，年代卡、章首卡、带成绩单的长大卡揭开以后一个节点都不接点击")
	quit(1 if fails > 0 else 0)
