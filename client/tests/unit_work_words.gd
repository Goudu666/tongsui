extends SceneTree
## 事情里的 {work} 换成作品名字（ui/work_words.gd）：godot --headless --path client -s res://tests/unit_work_words.gd

const WorkWords := preload("res://scripts/ui/work_words.gd")

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _initialize() -> void:
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	var events := {}
	for e in content.events:
		events[e.id] = e
	var rope: Dictionary = events["mu_y_rope"]
	check(WorkWords.HOLE in str(rope.text), "内容里留着 {work}")
	WorkWords.fill(events, "mu_y_rope", "站台")
	check("《站台》" in str(events["mu_y_rope"].text) and not WorkWords.HOLE in str(events["mu_y_rope"].text), "卡上写着那首歌的名字")
	check(WorkWords.HOLE in str(rope.text), "内容原件没动")
	WorkWords.fill(events, "mu_y_rope", "老样子")
	check("《老样子》" in str(events["mu_y_rope"].text), "再来一世，换成这一世的那首")
	WorkWords.fill(events, "mu_y_rope", null)
	check("《老样子》" in str(events["mu_y_rope"].text), "没带名字的不动")
	var plain: Dictionary = events["mu_t_lunchbox"]
	WorkWords.fill(events, "mu_t_lunchbox", "站台")
	check(is_same(events["mu_t_lunchbox"], plain), "不认作品的事不动")
	WorkWords.fill(events, "没有这件", "站台")
	# 两个人都碰上过同一件，照我那首说
	WorkWords.from_log(events, [
		{"events": {"qing": "mu_y_rope", "mei": null}, "work": {"qing": "我的"}},
		{"events": {"qing": null, "mei": "mu_y_rope"}, "work": {"mei": "TA 的"}},
		{"events": {"qing": "mu_m_stall", "mei": null}, "work": {"qing": "站台"}},
		{"kind": "day"},
	], "qing")
	check("《我的》" in str(events["mu_y_rope"].text), "长卷里照自己那首说")
	check("《站台》" in str(events["mu_m_stall"].text), "长卷里的都换上")
	if fails == 0:
		print("✓ 事情叫得出作品的名字：卡、长卷、再来一世")
	quit(1 if fails > 0 else 0)
