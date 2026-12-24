extends SceneTree
## 家境穿在身上（docs/CHARACTERS_HAIR_CLOTH.md 第 7 节）：什么时候穿富贵、清贫、平常那身；家境和季节拼在一起挑得到衣服，
## 没做那一季的退得回春秋那身；舞台上两个人各穿各家的，家境变了当场换。
const Figure := preload("res://scripts/world3d/figure3d.gd")
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const Means := preload("res://scripts/world3d/means3d.gd")
var bad := 0
var birth: Dictionary


func _need(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		printerr("✗ ", what)


func _is(flags: Array, money: float, age: int, want: String, what: String) -> void:
	var got := Means.of({"flags": flags}, money, age, birth)
	_need(got == want, "%s：该是「%s」，算出来「%s」" % [what, want, got])


func _initialize() -> void:
	birth = (JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json")) as Dictionary).birth
	# 小时候看投的胎
	_is(["tier4"], 0, 6, "rich", "头等人家的孩子")
	_is(["tier3"], 900, 6, "", "二等人家的孩子")
	_is(["tier2"], 0, 16, "", "三等人家的孩子")
	_is(["tier1"], 0, 16, "poor", "四等人家的孩子")
	_is(["tier0"], 900, 20, "poor", "末等人家，还没自己挣")
	_is(["tier4", "fam_fallen"], 0, 16, "", "头等人家家道中落")
	# 大了看自己
	_is(["tier4"], 260, 30, "rich", "富二代，家底还在")
	_is(["tier4"], 120, 30, "", "富二代败完了")
	_is(["tier4", "home_own"], 20, 30, "rich", "富二代，钱不多有房")
	_is(["tier0"], 80, 30, "poor", "末等出身，还没攒下")
	_is(["tier0", "home_own"], 20, 30, "", "末等出身，买上房了")
	_is(["tier1", "home_own"], 260, 40, "rich", "清贫出身，够着头等了")
	_is(["tier2"], 100, 30, "", "三等出身，手头紧也还是平常那身")
	_is([], 900, 30, "", "分家境以前的老存档")
	# 挑的、送的最大
	_is(["tier0", "wear_rich"], 0, 8, "rich", "TA 送的")
	_is(["tier4", "wear_plain"], 900, 30, "", "自己挑了平常那身")
	_need(Means.of({}, 0, 5, {}) == "" and Means.of({"flags": null}, 0, 5, {}) == "", "空的存档不许报错")

	# 挑衣服
	for id: String in ["mei_young", "qing_young", "mei_childhood", "qing_childhood", "mei_middle", "qing_middle"]:
		for m: String in ["rich", "poor"]:
			for s: String in ["spring", "autumn"]:
				_need(Figure.outfit(id, m + "_" + s) == "%s_%s" % [id, m], "%s %s %s 没挑到" % [id, m, s])
			for s: String in ["summer", "winter"]:
				_need(Figure.outfit(id, m + "_" + s) == "%s_%s_%s" % [id, m, s], "%s %s %s 没挑到" % [id, m, s])
	for id: String in ["mei_teen", "qing_teen"]:      # 少年只有春秋两季
		for m: String in ["rich", "poor"]:
			_need(Figure.outfit(id, m + "_autumn") == "%s_%s" % [id, m], "%s %s 没挑到" % [id, m])
	for id: String in ["mei_old", "qing_old"]:        # 老年絮棉花的那身冬天接着穿
		for m: String in ["rich", "poor"]:
			for s: String in ["spring", "autumn", "winter"]:
				_need(Figure.outfit(id, m + "_" + s) == "%s_%s" % [id, m], "%s %s %s 没挑到，挑成了 %s" % [id, m, s, Figure.outfit(id, m + "_" + s)])
			_need(Figure.outfit(id, m + "_summer") == "%s_%s_summer" % [id, m], "%s %s 夏天没挑到" % [id, m])

	# 舞台：各穿各的，家境变了当场换
	var st := Stage3D.new()
	st.season = "winter"
	st.scene_id = "street"
	st.set_means({"qing": "poor", "mei": "rich"})
	_need(st.clothes_season("qing") == "poor_winter" and st.clothes_season("mei") == "rich_winter" and st.clothes_season() == "winter", "两个人没各穿各家的")
	st.scene_id = "building"
	_need(st.clothes_season("mei") == "rich_autumn", "冬天进了屋，富贵那身也脱大衣")
	var f: Node3D = Figure.new()
	root.add_child(f)
	f.build("mei", "young", {"season": st.clothes_season("mei")})
	_need(f.wearing == "mei_young_rich", "屋里穿的是 %s" % f.wearing)
	st.figures["mei"] = f
	st.set_means({"qing": "poor", "mei": "rich"})
	_need(st.figures.has("mei"), "家境没变，不该重搭")
	st.set_means({"qing": "poor", "mei": ""})
	_need(not st.figures.has("mei"), "家境变了，身上还是原来那身")
	st.free()

	# main 怎么喂：WORLD 没来先照投的胎，一季里花钱不换，标记变了、换季了再算
	var main: Node = load("res://scripts/main.gd").new()
	main.content = {"birth": birth}
	main.life = {"turn": 120, "persons": {"qing": {"flags": ["tier4"]}, "mei": {"flags": ["tier0"]}}}
	_need(main._means() == {"qing": "rich", "mei": "poor"}, "WORLD 没来，该照投的胎穿：%s" % main._means())
	main.last_world = {"money": {"qing": 300.0, "mei": 250.0}}
	_need(main._means() == {"qing": "rich", "mei": ""}, "知道钱以后没重算：%s" % main._means())
	main.last_world = {"money": {"qing": 20.0, "mei": 20.0}}
	_need(main._means() == {"qing": "rich", "mei": ""}, "花着花着当街换衣服了：%s" % main._means())
	main.life.persons.mei.flags = ["tier0", "wear_rich"]
	_need(main._means() == {"qing": "", "mei": "rich"}, "收到衣服没换上：%s" % main._means())
	main.free()
	if bad == 0:
		print("✓ 家境穿在身上：该穿哪身算得对，挑得到，换得下来")
	quit(1 if bad else 0)
