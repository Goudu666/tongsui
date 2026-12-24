extends SceneTree
## 一世头一天牌子一样一样露（ui/unveil.gd）：见面前什么都不摆、认识了露几岁和 TA 的牌、定了心思全露；别的日子、旧服务器不收。

const Unveil := preload("res://scripts/ui/unveil.gd")
const Near := preload("res://scripts/ui/near.gd")

var _bad := 0


class FakeFocus:
	var waiting := false
	var shown := false
	func due() -> bool: return waiting
	func asked() -> bool: return shown


class FakeMain extends Node:
	var offline_preview := false
	var life := {"turn": 0}
	var last_world := {}
	var my_role := "qing"
	var focus := FakeFocus.new()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
	print(("✓ " if ok else "✗ ") + what)


func _initialize() -> void:
	var m := FakeMain.new()
	_check(Unveil.of(m) == Unveil.HIDE, "头一份 WORLD 还没到：先空着，别闪一下整屏的牌子")
	m.last_world = {"story": {"next": {"qing": "上午，早点铺门口", "mei": "上午，早点铺门口"}}}
	_check(Unveil.of(m) == Unveil.HIDE, "头一回见面还没演：什么都不摆")
	m.last_world = {"story": {"next": {"qing": null, "mei": null}}}
	m.focus.waiting = true
	_check(Unveil.of(m) == Unveil.MEET, "认识了、等着定心思：只有几岁和 TA 的牌")
	m.focus.shown = true
	_check(Unveil.of(m) == Unveil.ALL, "先不定，把卡合上了：全摆出来，自己过")
	m.focus.waiting = false
	m.focus.shown = false
	_check(Unveil.of(m) == Unveil.ALL, "定了心思，或者服务器没有心思这一说：全摆出来")
	m.last_world = {"story": {}}
	_check(Unveil.of(m) == Unveil.ALL, "没有主线的内容")
	m.life = {"turn": 5}
	m.last_world = {}
	_check(Unveil.of(m) == Unveil.ALL, "别的日子连回来：照旧")
	m.free()
	# 「认识了」那张卡配的是两家的相片，不是背书包的
	var content := {"birth": {"tiers": [{"home": "yard", "place": "大杂院"}, {"home": "villa", "place": "小洋楼"}]}}
	var card := Near.met_card(content, {"qing": "yard", "mei": "villa"}, {"qing": "小满", "mei": "阿蘅"})
	var shots: Array = card[0][2]
	_check(str(card[0][0]) == "@photos" and shots.map(func(p): return p.art) == ["home_yard", "home_villa"], "两张相片是两家的门")
	for p in shots:
		_check(ResourceLoader.exists("res://art/keyart/%s.jpg" % p.art), "有这张图 %s" % p.art)
	print("unit_unveil ", "全过" if _bad == 0 else "有 %d 处不对" % _bad)
	quit(1 if _bad > 0 else 0)
