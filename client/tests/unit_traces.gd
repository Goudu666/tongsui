extends SceneTree
## 地方记得他们（world3d/traces3d.gd）的单测：
##   - 长卷里来一条搭伴做的事，手上的账当场添一笔；同一年不重复；没有 act 的不算
##   - 身高随年纪长、不倒着长，十八岁以后不再画
##   - 四张图上摆得出来；账没变不重搭，账变了只留新的一份
## 跑：godot --headless --path client -s res://tests/unit_traces.gd

const Traces := preload("res://scripts/world3d/traces3d.gd")
const Set3D := preload("res://scripts/world3d/set3d.gd")

var _failed := 0


func _init() -> void:
	_book()
	_heights()
	_places()
	if _failed == 0:
		print("✓ 地方记得他们：搭伴做的事当场记上 / 身高一年年往上 / 四张图摆得出来、账没变不重搭")
	quit(1 if _failed > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("✗ ", what)


func _book() -> void:
	var life := {}
	_check(not Traces.note(life, [{"kind": "together", "age": 8}]), "没写哪件事的不算")
	_check(Traces.note(life, [{"act": "film", "age": 20.0}]), "头一回要记上")
	_check(not Traces.note(life, [{"act": "film", "age": 20}]), "同一年不重复")
	Traces.note(life, [{"act": "film", "age": 21}])
	_check(life.traces.film == [20, 21], "两年两笔：%s" % [life.traces.film])


func _heights() -> void:
	for r in ["qing", "mei"]:
		for a in range(1, 30):
			_check(Traces.height(r, a + 1) >= Traces.height(r, a), "%s %d 岁不能比前一年矮" % [r, a])
	_check(is_equal_approx(Traces.height("qing", 40), 1.75), "成年以后不长了")


func _places() -> void:
	var life := {"traces": {"play_alley": [6, 7, 30], "bus_round": [20, 21, 22, 23, 24, 25], "film": [19], "skate": [20], "window_shop": [21, 22]}, "persons": {"qing": {"flags": ["left_city"]}, "mei": {"flags": []}}}
	for id in ["street", "bus", "cinema", "across"]:
		var s: Node3D = Set3D.new()
		Traces.put(s, id, life, "winter")
		var first := s.get_node_or_null("traces")
		_check(first != null and first.get_child_count() > 0, "%s 上什么都没摆" % id)
		Traces.put(s, id, life, "winter")
		_check(s.get_node_or_null("traces") == first, "%s 账没变，不该重搭" % id)
		var more := life.duplicate(true)
		more.traces.film.append(33)
		Traces.put(s, id, more, "winter")
		var now := s.get_node_or_null("traces")
		_check(now != null and now != first, "%s 账变了要换新的" % id)
		_check(s.get_children().filter(func(c): return str(c.name).begins_with("traces")).size() == 1, "%s 只留一份" % id)
		s.free()
	var yard: Node3D = Set3D.new()
	Traces.put(yard, "yard", life, "winter")
	_check(yard.get_child_count() == 0, "没写的图不动")
	yard.free()
