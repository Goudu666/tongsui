extends SceneTree
## 家里人（world/kin.gd）：爱人、孩子什么时候在家、站在哪、说哪一档的话；folks.gd 摆不摆得出来。
##   godot --headless --path client -s res://tests/unit_kin.gd

const Kin := preload("res://scripts/world/kin.gd")
const Folks := preload("res://scripts/world/folks.gd")

var failed := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		printerr("✗ ", what)


func _init() -> void:
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	var map: Dictionary = content.map
	var beds := {"qing": "nook_bed_qing", "mei": "nook_bed_mei"}
	var said: Dictionary = Kin.said()
	var ask := func(who: Dictionary, slot := "night", season := "autumn", old := false, b := beds, scene := "nook") -> Array:
		return Kin.rows(who, b, map, scene, slot, season, old)
	var warm := {"qing": {"mate": {"mood": "warm"}, "kid": {"name": "小宝", "age": 9}}}

	var at_home: Array = ask.call(warm)
	check(at_home.size() == 2, "晚上爱人和孩子都在家：%d" % at_home.size())
	check(ask.call(warm, "am").is_empty() and ask.call(warm, "pm").is_empty(), "白天上班上学，家里没人")
	check(ask.call(warm, "night", "autumn", false, beds, "street").is_empty(), "街上看不见")
	check(ask.call({"qing": {}, "mei": {}}).is_empty() and ask.call({"qing": {"mate": null, "kid": null}}).is_empty(), "没成家的屋里没别人")

	# 说什么：先看今天，再看日子，最后看时辰
	var say := func(mate: Dictionary, slot := "night", old := false) -> Array: return ask.call({"qing": {"mate": mate}}, slot, "autumn", old)[0].lines
	check(say.call({"mood": "warm"}) == said.mate.night and say.call({"mood": "warm"}, "morning") == said.mate.morning, "没什么事按时辰说")
	check(say.call({"mood": "warm", "day": "push"}) == said.mate.push and say.call({"mood": "warm", "day": "half"}) == said.mate.half, "加了班、请了假看得出来")
	check(say.call({"mood": "warm", "day": "push"}, "morning") == said.mate.morning, "还没去上班不说加班的事")
	check(say.call({"mood": "cold", "day": "push"}) == said.mate.cold, "冷下来以后加不加班都是那几句")
	check(say.call({"mood": "warm"}, "night", true) == said.mate.old, "老了说老了的话")
	# 是哪一位：认出来以后有名有姓，掺上自己的几句；冷下来了照旧是那几句
	var ji: Dictionary = ask.call({"qing": {"mate": {"mood": "warm", "who": "ji"}}})[0]
	check(ji.name == "小纪" and ji.lines == said.mate.night + said.mate.ji, "小纪有自己的话")
	check(ask.call({"qing": {"mate": {"mood": "warm", "who": "ji"}}}, "night", "autumn", true)[0].name == "老纪", "老了叫老纪")
	check(ask.call({"qing": {"mate": {"mood": "warm"}}})[0].name == "爱人", "还没认出来的照旧")
	check(say.call({"mood": "cold", "who": "ji"}) == said.mate.cold, "冷下来了，谁都是那几句")

	# 孩子：没满两岁不站着，一年年长高，十八岁搬走、冬天回来；两口子的孩子只有一个
	var kid := func(age: int, season := "autumn", shared := false) -> Array:
		var k := {"name": "小宝", "age": age, "shared": shared}
		return ask.call({"qing": {"kid": k}, "mei": {"kid": k} if shared else {}}, "night", season)
	check(kid.call(1).is_empty() and kid.call(2).size() == 1, "满两岁才站着")
	check(kid.call(20).is_empty() and kid.call(20, "winter").size() == 1, "长大搬走了，冬天回来")
	check(kid.call(20, "winter")[0].lines == said.kid.grown and kid.call(15)[0].lines == said.kid.teen, "多大说多大的话")
	var last := 0.0
	for age in range(2, 18):
		var h: float = kid.call(age)[0].height
		check(h > last, "%d 岁该比去年高：%.2f" % [age, h])
		last = h
	check(kid.call(8, "autumn", true).size() == 1 and kid.call(9, "autumn", true).size() == 1, "两口子的孩子只摆一个")
	check(kid.call(8, "autumn", true)[0].owner != kid.call(9, "autumn", true)[0].owner, "各住各家的，一年在这家一年在那家")

	# 每一处住得了人的地方都摆得下：站在图里，两两不叠
	for id in ["bed_qing", "bed_mei", "yard_bed_qing", "yard_bed_mei", "tongzi_bed_qing", "tongzi_bed_mei", "compound_bed_qing", "compound_bed_mei", "villa_bed_qing", "villa_bed_mei", "nook_bed_qing", "nook_bed_mei", "new_bed", "rent_bed"]:
		var sc := ""
		for sp in map.spots:
			if str(sp.id) == id:
				sc = str(sp.scene)
		var width := 0.0
		for s in map.scenes:
			if str(s.id) == sc:
				width = float(s.width)
		var both: Array = ask.call({"qing": warm.qing, "mei": warm.qing}, "night", "autumn", false, {"qing": id, "mei": id}, sc)
		check(both.size() == 4, "%s：两家四口都在，摆出来 %d 个" % [id, both.size()])
		for i in both.size():
			check(both[i].at.x > 40.0 and both[i].at.x < width - 40.0, "%s 站出图了：%.0f" % [id, both[i].at.x])
			for j in i:
				check(absf(both[i].at.x - both[j].at.x) >= Kin.GAP - 0.1, "%s 有两个人叠着" % id)

	# 摆到台上：换话不换人，长高了才重摆，出了门就没了
	var folks := Folks.new()
	root.add_child(folks)
	folks._index = JSON.parse_string(FileAccess.get_file_as_string(Folks.INDEX_PATH))
	for s in map.scenes:
		if str(s.id) == "nook":
			folks.show_scene(s, true)
	folks.set_kin(at_home)
	var mine := func() -> Array: return folks._people.filter(func(p): return not p.look.is_empty())
	check(mine.call().size() == 2, "台上两位家里人：%d" % mine.call().size())
	var before: Array = mine.call()
	folks.set_kin(ask.call({"qing": {"mate": {"mood": "warm", "day": "push"}, "kid": {"name": "小宝", "age": 9}}}))
	check(mine.call() == before and before.any(func(p): return p.lines.default == said.mate.push), "只换了话，人还是那两个")
	folks.set_kin(ask.call({"qing": {"mate": {"mood": "warm"}, "kid": {"name": "小宝", "age": 10}}}))
	check(mine.call().size() == 2 and mine.call() != before, "孩子长了一岁，重摆")
	folks.set_kin([])
	check(mine.call().is_empty(), "白天就都走了")
	folks.free()

	if failed == 0:
		print("✓ 家里人：早晚在家、白天不在 / 加班、半天假、冷了、老了各说各的 / 孩子一年年长高，长大搬走冬天回来 / 十四处住处都摆得下")
	quit(1 if failed else 0)
