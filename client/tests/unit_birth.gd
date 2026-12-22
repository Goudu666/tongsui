extends SceneTree
## 投胎的头一屏「落在哪家」（ui/birth_page.gd）：godot --headless --path client -s res://tests/unit_birth.gd
## 查：棋子最后停的就是服务器给的那一等、一下只跳一级；点一下跳到停稳、再点一下才翻走；
## 怎么玩的卡盖着时不动；投胎页翻走了跟着撤；旧服务器不发 home 就没有这一屏。

const BirthPage := preload("res://scripts/ui/birth_page.gd")
const HomeStrip := preload("res://scripts/ui/home_strip.gd")

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _home(tier: int, place: String) -> Dictionary:
	return {"tier": tier, "rank": BirthPage.RANKS[tier], "name": "家", "place": place, "map": "yard", "line": "一句话。"}


func _tap(page: Control) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	page._gui_input(e)


func _initialize() -> void:
	for tier in 5:
		var w: Array = BirthPage.walk(tier)
		var steps := true
		for i in range(1, w.size()):
			steps = steps and absi(int(w[i]) - int(w[i - 1])) == 1 and int(w[i]) in range(5)
		check(w.size() == BirthPage.HOPS + 1 and w[-1] == tier and steps, "第 %d 等：一级一级跳，停在这一等（%s）" % [tier, w])
	var at: Array = BirthPage.beats()
	check(float(at[-1]) < 3.0 and float(at[-1]) - float(at[-2]) > float(at[1]) * 2.0, "越跳越慢，三秒以内停")
	check(BirthPage.gap_line(_home(0, "大杂院"), _home(4, "小洋楼")).begins_with("差了四等"), "隔着几等说得对")
	check(BirthPage.gap_line(_home(2, "老楼"), _home(2, "老楼")).contains("门对着门"), "住一栋楼的说门对门")
	check(HomeStrip.of({"qing": {}, "mei": {}}, {}, "qing", "mei").is_empty(), "旧服务器不发 home：没有这一屏")
	_page.call_deferred()


func _page() -> void:
	var rolls := {"qing": {"home": _home(0, "大杂院")}, "mei": {"home": _home(4, "小洋楼")}}
	var cues: Array = []
	var busy := [true]
	var gone := [false]
	var page := BirthPage.new()
	page.setup(HomeStrip.of(rolls, {"qing": "小满", "mei": "阿蘅"}, "qing", "mei"))
	page.hold = func() -> bool: return busy[0]
	page.gone = func() -> bool: return gone[0]
	page.sound = func(cue: String, _db: float, _pitch: float) -> void: cues.append(cue)
	root.add_child(page)
	page._process(0.1)
	check(page._t < 0.0, "上面还盖着卡：不动")
	busy[0] = false
	for i in 80:
		page._process(0.1)
	check(page.settled() and cues.count("stamp") == 2 and cues.count("bead") == 2 * (BirthPage.HOPS - 1), "两颗棋子都停稳，各盖一下章（%s）" % [cues])
	page._t = 0.5
	_tap(page)
	check(page.settled() and not page._going, "跳到一半点一下：直接停稳，不翻走")
	_tap(page)
	check(page._going, "停稳了再点：翻过去")
	page.queue_free()
	var left := BirthPage.new()
	left.setup(page.rows)
	left.gone = func() -> bool: return gone[0]
	root.add_child(left)
	gone[0] = true
	left._process(0.1)
	check(left.is_queued_for_deletion(), "投胎页翻走了跟着撤")
	await process_frame
	if fails == 0:
		print("✓ 落在哪家：停在服务器给的那一等，一级一级跳，点一下停稳再点翻走，被盖着时不动")
	quit(1 if fails > 0 else 0)
