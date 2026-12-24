extends SceneTree
## 弹窗卡片的宽（main.gd 的 modal_scroll，不需要服务器）：godot --headless --path client -s res://tests/unit_modal.gd
## 卡片的高跟着字走，字的行数跟着宽走。滚动条露不露要是改了宽，就会绕成一个圈：
## 多折一行、滚动条露出来、宽了一点、少折一行、滚动条收回去……版面翻个没完，闪退。所以宽窄不能跟滚动条有关。

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._open_modal()
	var row := Control.new()  # 顶上那排签比卡片原来的宽还宽：卡片由它撑着，滚动条占不占地方就看得出来
	row.custom_minimum_size = Vector2(main.MODAL_WIDTH + 80.0, 300.0)
	main.modal_body.add_child(row)
	await process_frame
	await process_frame
	var bar: VScrollBar = main.modal_scroll.get_v_scroll_bar()
	var free_w: float = main.modal_body.size.x
	var card_w: float = main.modal_card.size.x
	check(not bar.visible, "放得下的时候滚动条不露")
	row.custom_minimum_size.y = main.ui.size.y * 2.0
	await process_frame
	await process_frame
	check(bar.visible, "放不下的时候滚动条露出来")
	check(is_equal_approx(main.modal_body.size.x, free_w), "滚动条露出来，字能用的宽不变：%s 变成 %s" % [free_w, main.modal_body.size.x])
	check(is_equal_approx(main.modal_card.size.x, card_w), "滚动条露出来，卡片的宽不变：%s 变成 %s" % [card_w, main.modal_card.size.x])
	print("弹窗的宽：%s" % ("OK" if fails == 0 else "%d 处不对" % fails))
	quit(1 if fails > 0 else 0)
