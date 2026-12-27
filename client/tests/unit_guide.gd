extends SceneTree
## 开局引导（ui/guide.gd）的单测：
##   - 路标找路：从街上去楼里先走「上楼」那个出口；人就在那张图上不指路；从楼里去河边先下楼
##   - 纸带上的每一句「下一件事」都找得回剧本里的那张图、那一段（章 + 那句话），而且那张图存在
##   - 从家里出发，主线写到的图都有路走过去（外地那几张图要等「坐车去外地」的出口，没路的只打印出来，不算失败）
##   - 岁数落在第几章；小纸条每条都有字、贴的位置认得
## 跑：godot --headless --path client -s res://tests/unit_guide.gd

const Guide := preload("res://scripts/ui/guide.gd")
const WorldView := preload("res://scripts/world/world_view.gd")
const ContentStore := preload("res://scripts/net/content_store.gd")

var _failed := 0


func _init() -> void:
	var c: Dictionary = ContentStore.load_bundled()
	_route(c)
	_story_targets(c)
	_chapters(c)
	_tips()
	_gate_note()
	_free(c)
	if _failed == 0:
		print("✓ 开局引导：路标找路 / 每句「下一件事」找得回图和那一段 / 岁数落在第几章 / 小纸条")
	quit(1 if _failed > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("✗ ", what)


func _exit(map: Dictionary, id: String) -> Dictionary:
	for ex in map.exits:
		if str(ex.id) == id:
			return ex
	return {}


func _route(c: Dictionary) -> void:
	var map: Dictionary = c.map
	var down := _exit(map, "building.hall_down")
	_check(not down.is_empty(), "楼里有下楼的出口")
	var street_pos := Vector2(float(down.arrive[0]) + 300.0, float(down.arrive[1]))
	var r := Guide.route(map, street_pos, "building")
	_check(not r.is_empty() and str(r.get("to", "")) == "building", "街上去楼里先走回楼里的出口：%s" % r.get("id", "（没找到）"))
	var home := Vector2(float(map.spawn.qing[0]), float(map.spawn.qing[1]))
	_check(Guide.route(map, home, "building").is_empty(), "人就在楼里：不指路")
	var to_river := Guide.route(map, home, "river")
	_check(str(to_river.get("id", "")) == "building.hall_down", "从家里去河边先下楼：%s" % to_river.get("id", "（没找到）"))
	# 走哪扇门看得见的岁数：别领着孩子去推还不让进的门（12-24，联机走一遍时撞上的）
	var bad := []
	for age: int in [5, 8, 14, 22]:
		var shut := {}
		for s in map.scenes:
			if WorldView.too_young(s, age):
				shut[str(s.id)] = true
		for sc in map.scenes.filter(func(x): return not shut.has(str(x.id))):
			for ex in map.exits.filter(func(x): return str(x.to) in ["street", "building", "river"]):
				var here := Vector2(float(ex.arrive[0]), float(ex.arrive[1]))
				var way := Guide.route(map, here, str(sc.id), shut)
				if way.is_empty() or str(way.to) == str(sc.id):
					continue
				if shut.has(str(way.to)) and not Guide._route(map, here, str(sc.id), {str(way.to): true}).is_empty():
					bad.append("%d 岁 %s→%s 走 %s" % [age, ex.to, sc.id, way.id])
	_check(bad.is_empty(), "路标领去推不让进的门：%s" % [bad.slice(0, 5)])
	var fork := Vector2(float(down.arrive[0]) + 1500.0, float(down.arrive[1]))
	for px in range(0, 6000, 200):
		fork.x = float(px)
		var w5 := Guide.route(map, fork, "river", {"park": true})
		_check(str(w5.get("to", "")) != "park", "五岁去海河边，在街上 %d 那儿不往公园领" % px)
	# 日程的箭头：那一点还在画面里不画；出了画面贴边，和别的圆撞了往下让
	var view := Rect2(0, 0, 1920, 1080)
	_check(Guide.duty_seat(view, Vector2(900, 500), [], Vector2.ZERO).is_empty(), "该走的出口在画面里：不贴箭头")
	var right := Guide.duty_seat(view, Vector2(2600, 500), [], Vector2.ZERO)
	_check(not right.is_empty() and not bool(right.left) and (right.at as Vector2) == Vector2(1810, 500), "出口在右边画面外：贴右边 %s" % right)
	var left := Guide.duty_seat(view, Vector2(-300, 100), [], Vector2(80, 0))
	_check(not left.is_empty() and bool(left.left) and (left.at as Vector2) == Vector2(190, 360), "出口在左边画面外：贴左边，让开刘海，不顶到 HUD 上 %s" % left)
	var busy := Guide.duty_seat(view, Vector2(2600, 500), [Vector2(1810, 500), Vector2(1850, 600)], Vector2.ZERO)
	_check((busy.at as Vector2) == Vector2(1810, 410), "那儿有主线的圆、下一格有对门的圆：往上让 %s" % busy)
	var down1 := Guide.duty_seat(view, Vector2(2600, 500), [Vector2(1810, 500)], Vector2.ZERO)
	_check((down1.at as Vector2) == Vector2(1810, 590), "那儿有主线的圆：往下让一格 %s" % down1)


func _story_targets(c: Dictionary) -> void:
	var map: Dictionary = c.map
	var scenes := {}
	for sc in map.scenes:
		scenes[str(sc.id)] = sc
	var home := Vector2(float(map.spawn.qing[0]), float(map.spawn.qing[1]))
	var unreachable := {}
	for e in c.story.events:
		_check(scenes.has(str(e.scene)), "%s 的图 %s 不存在" % [e.id, e.scene])
		_check(Guide.SLOT_IDS.has(str(e.slot)), "%s 的那一段 %s 认不得" % [e.id, e.slot])
		# 同一章同一句话的几个变体，必须是同一张图、同一段（路标按「章 + 那句话」找回去，找到的是第一个）
		for o in c.story.events:
			if int(o.chapter) == int(e.chapter) and str(o.next) == str(e.next):
				_check(str(o.scene) == str(e.scene) and str(o.slot) == str(e.slot), "第 %d 章「%s」：%s 和 %s 不在同一张图、同一段" % [e.chapter, e.next, e.id, o.id])
				break
		if str(e.scene) != "building" and Guide.route(map, home, str(e.scene)).is_empty():
			unreachable[str(e.scene)] = true
	if not unreachable.is_empty():
		print("  （从家里还走不到：%s）" % ", ".join(unreachable.keys()))
	for must in ["street", "river", "primary", "middle", "across", "park", "hospital"]:
		_check(not unreachable.has(must), "从家里得走得到 %s" % must)


func _chapters(c: Dictionary) -> void:
	var g := Guide.new()
	g.main = _FakeMain.new(c)
	_check(g.chapter_at(3) == 1 and g.chapter_at(5) == 1, "3~5 岁第一章")
	_check(g.chapter_at(6) == 2, "6 岁第二章")
	_check(g.chapter_at(12) == 3, "12 岁第三章")
	_check(g.chapter_at(70) == 7, "70 岁第七章")
	_check(g._dots(3) == "● ● ● ○ ○ ○ ○", "七个点走到第三章：%s" % g._dots(3))
	g.free()


func _tips() -> void:
	for id in Guide.TIPS:
		var t: Array = Guide.TIPS[id]
		_check(str(t[0]).length() >= 8 and str(t[0]).length() <= 70, "小纸条 %s 的字数（8~70）：%d" % [id, str(t[0]).length()])
		_check(["walk", "act", "story", "partner", "goal", "top", "hobby"].has(str(t[1])), "小纸条 %s 贴的位置认不得：%s" % [id, t[1]])


## 头一道关口那句话写在关口卡里（不再是浮在卡片上的纸条）：进了河畔里、头一世、没讲过才给；同一道关重画还给；第二道关不给
func _gate_note() -> void:
	_check(not Guide.TIPS.has("gate"), "头一道关口那句不再是小纸条（纸条会压住关口卡的页眉）")
	var whole: String = Guide.GATE_NOTE + "\n" + Guide.GATE_NOTE_BOTH
	_check(whole.length() >= 8 and whole.length() <= 48, "关口卡上那两句的字数（8~48）：%d" % whole.length())
	_check(Guide.GATE_NOTE.length() <= 24 and Guide.GATE_NOTE_BOTH.length() <= 24, "一句一行，每句不过 24 个字（两列的窄卡上不折行）")
	var g = Guide.new()
	_check(g.gate_note("m_kinder", true) == "", "没进过河畔里（单测里直接摆卡）：不讲")
	g._live = true
	g._done.erase("gate")
	_check(g.gate_note("m_kinder", true) == whole, "头一道关：讲")
	_check(g._done.has("gate"), "讲过记下")
	_check(g.gate_note("m_kinder", false) == Guide.GATE_NOTE, "同一道关的卡重画还给；只有自己过的不讲「和 TA」那半句")
	_check(g.gate_note("m_school", true) == "", "第二道关不讲")
	_check(g.gate_note("", true) == "", "没有事件号不讲")
	g.free()
	var old = Guide.new()
	old._live = true
	old._done.erase("gate")
	old._first_life = false
	_check(old.gate_note("m_kinder", true) == "", "第二世起不讲")
	old.free()


class _FakeMain extends RefCounted:
	var content: Dictionary

	func _init(c: Dictionary) -> void:
		content = c


## 九到十一岁「放了学」那张纸条：岁数段和快几成从规则表读（rules.yaml 的 growth.chosenWeight）
func _free(c: Dictionary) -> void:
	var bands: Array = c.rules.growth.get("chosenWeight", [])
	_check(not bands.is_empty(), "规则表里有 growth.chosenWeight")
	if bands.is_empty():
		return
	var b: Dictionary = bands[0]
	_check(not Guide.chosen_band(c, int(b.from)).is_empty() and not Guide.chosen_band(c, int(b.to)).is_empty(), "%d、%d 岁在那一段里" % [int(b.from), int(b.to)])
	_check(Guide.chosen_band(c, int(b.from) - 1).is_empty() and Guide.chosen_band(c, int(b.to) + 1).is_empty(), "前后一岁不在")
	var t := Guide.free_text(c)
	_check(t.begins_with("%d 到 %d 岁" % [int(b.from), int(b.to)]) and t.contains("快") and t.contains("上学那份照旧"), "纸条的字：" + t)
	_check(t.length() >= 8 and t.length() <= 70, "纸条的字数（8~70）：%d" % t.length())
	var fake := {"rules": {"growth": {"chosenWeight": [{"from": 9, "to": 11, "x": 2.0}]}}}
	_check(Guide.free_text(fake).contains("快一倍"), "乘 2 写快一倍：" + Guide.free_text(fake))
	fake.rules.growth.chosenWeight[0].x = 1.5
	_check(Guide.free_text(fake).contains("快五成"), "乘 1.5 写快五成：" + Guide.free_text(fake))
	_check(Guide.free_text({}) == str(Guide.TIPS["free"][0]), "没写规则用兜底那句")
	var two := {"rules": {"growth": {"chosenWeight": [{"from": 15, "to": 17, "x": 1.5}, {"from": 9, "to": 11, "x": 1.8}]}}}
	_check(Guide.free_text(two, 10).begins_with("9 到 11 岁") and Guide.free_text(two, 10).contains("快八成"), "两段时按岁数挑那一段：" + Guide.free_text(two, 10))
	var one := {"rules": {"growth": {"chosenWeight": [{"from": 9, "to": 11, "x": 1.0}]}}}
	_check(Guide.chosen_band(one, 10).is_empty(), "乘 1 等于没开，不贴纸条")
	print("  放了学那张纸条：", t)
