extends SceneTree
## 四季换装（docs/CHARACTERS_HAIR_CLOTH.md 第 6 节）：每身季节衣服都读得进来、骨头认得上、动得起来；
## 没有那一身的照穿平常的；一个人只留身上这一身，走完四季显存不涨；舞台上跟着季节换，冬天进屋脱大衣。
const Figure := preload("res://scripts/world3d/figure3d.gd")
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const SEASONS := ["spring", "summer", "autumn", "winter"]
## 夏天短打、冬天厚衣服，这几身一定要有；别的岁数平常那身就合适
const MUST := ["mei_young_summer", "qing_young_summer", "mei_middle_summer", "qing_middle_summer", "mei_old_summer", "qing_old_summer",
	"mei_childhood_autumn", "qing_childhood_autumn", "mei_childhood_winter", "qing_childhood_winter", "mei_young_winter", "qing_young_winter", "mei_middle_winter", "qing_middle_winter",
	"folk_man_summer", "folk_worker_summer", "folk_grandpa_summer", "folk_aunt_summer", "folk_granny_summer", "folk_woman_winter", "folk_boy_winter", "folk_girl_winter",
	# 街坊的「现在」（town_now.gd）
	"folk_man_now", "folk_worker_now", "folk_uncle_now", "folk_grandpa_now", "folk_woman_now", "folk_aunt_now", "folk_granny_now", "folk_boy_now", "folk_girl_now",
	"folk_man_now_summer", "folk_worker_now_summer", "folk_uncle_now_summer", "folk_grandpa_now_summer", "folk_woman_now_summer", "folk_aunt_now_summer",
	"folk_man_now_winter", "folk_woman_now_winter", "folk_aunt_now_winter", "folk_grandpa_now_winter", "folk_boy_now_winter", "folk_girl_now_winter"]
var bad := 0


func _need(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		printerr("✗ ", what)


func _build(id: String, season: String) -> Node3D:
	var f: Node3D = Figure.new()
	root.add_child(f)
	var w := id.split("_")
	if w[0] == "folk":
		f.build("folk", "middle", {"model": id, "season": season})
	else:
		f.build(w[0], w[1], {"season": season})
	f.set_process(false)
	return f


func _mesh(f: Node3D, part: String) -> MeshInstance3D:
	for mi: MeshInstance3D in f.find_children(part, "MeshInstance3D", true, false):
		return mi
	return null


func _faces(f: Node3D, part: String) -> int:
	return (_mesh(f, part).mesh as ArrayMesh).surface_get_array_index_len(0) / 3


func _initialize() -> void:
	var tones: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Figure.HUMANS + "wear.json"))
	for one: String in MUST:
		_need(tones.has(one), "wear.json 里没有 %s 的颜色" % one)
	for one: String in tones:
		if one.count("_") < 2:
			continue
		var id := "_".join(one.split("_").slice(0, 2))
		var season := one.trim_prefix(id + "_")  # 也可能带着家境：rich、poor_winter
		_need(Figure.outfit(id, season) == one, "%s 的网格没进游戏" % one)
		var f := _build(id, season)
		_need(f.wearing == one, "%s 到了 %s 没换上，穿的是 %s" % [id, season, f.wearing])
		var sk: Skeleton3D = f.find_children("*", "Skeleton3D", true, false)[0]
		for part: String in ["cloth", "bare"]:
			var mi := _mesh(f, part)
			if mi == null:
				_need(part == "bare", "%s 没有衣服" % one)
				continue
			for i in mi.skin.get_bind_count():
				_need(sk.find_bone(mi.skin.get_bind_name(i)) >= 0, "%s 的 %s 认不到骨头 %s" % [one, part, mi.skin.get_bind_name(i)])
			_need(mi.material_override != null, "%s 的 %s 没有材质" % [one, part])
		var cloth := _mesh(f, "cloth")
		_need(cloth != null and cloth.mesh != _mesh(_build(id, ""), "cloth").mesh, "%s 和平常那身是同一块布" % one)
		_need((cloth.material_override as ShaderMaterial).get_shader_parameter("baked") != null, "%s 没有贴图" % one)
		_need(_mesh(f, "hair") != null and _mesh(f, "head") != null, "%s 换了衣服丢了头" % one)
		# 多盖住的皮真的去掉了：台上那份、近看那份都是（两份的三角号不一样，按点的位置认）
		if FileAccess.file_exists(Figure.HUMANS + one + "_hide.json"):
			var plain := _build(id, "")
			for near: bool in [false, true]:
				f.sharpen(near)
				plain.sharpen(near)
				_need(_faces(f, "skin") < _faces(plain, "skin"), "%s 盖住的皮没去掉（近看 %s）" % [one, near])
		if not id.begins_with("folk"):  # 街坊只有台上那份
			f.sharpen(true)
			_need(_faces(f, "cloth") > (4000 if one.ends_with("_swim") else 20000), "%s 近看不是细的那份" % one)      # 泳衣贴身、没有褶子和口袋，做出来一共就四千多面
			f.sharpen(false)
		_need(_faces(f, "cloth") < 20000, "%s 台上还穿着细的那份" % one)
		for loop: String in ["", "sit", "read"]:
			f.loop = loop
			for i in 12:
				f.animate(0.05)
	# 一个人只记着身上这一身
	for season: String in SEASONS:
		_build("mei_young", season)
	_need(Figure._outfits.keys().filter(func(k: String) -> bool: return k.ends_with("mei_young")).size() == 1, "四季的衣服一起留着，显存要翻倍")
	_need(Figure.outfit("mei_childhood", "spring") == Figure.outfit("mei_childhood", "autumn"), "春秋该是同一身")
	_need(Figure.outfit("mei_old", "autumn") == "mei_old", "没有那一身的，该穿平常的")
	# 手机上后台读：带着季节读，衣服一起备好，主线程上不用再读一遍
	Figure._models.clear()
	Figure._outfits.clear()
	while not Figure.warm("qing_young", "winter"):
		await process_frame
	var kept: String = Figure._outfits.keys()[0]
	_need(Figure._outfits.size() == 1 and Figure._outfits[kept].name == "qing_young_winter", "后台读好的该是冬天那身：%s" % str(Figure._outfits.keys()))
	_need(not Figure._models[kept].has("worn"), "衣服不该再挂在底模上多留一份")
	Figure.trim(0)
	_need(Figure._models.is_empty() and Figure._outfits.is_empty(), "放掉一个人，衣服也得跟着放")
	# 正在后台读着、排着队的，主线程这时候要用：不许互相等死，也不许读两遍
	for id: String in ["mei_young", "folk_man", "folk_aunt"]:
		Figure.warm(id, "winter")
	Figure._model("folk_aunt")
	Figure._model("mei_young")
	_need(Figure._line.size() == 1 and Figure._reading == "", "读好的还留在队里：%s" % str(Figure._line))
	Figure.warm("folk_man")
	Figure.settle()
	_need(Figure._models.size() == 3 and Figure._line.is_empty() and Figure._reading == "", "收尾没收干净")
	# 舞台：外头冬天穿大衣，进了楼脱掉
	var st := Stage3D.new()
	st.season = "winter"
	st.scene_id = "street"
	_need(st.clothes_season() == "winter", "冬天在街上该穿冬装")
	st.scene_id = "building"
	_need(st.clothes_season() == "autumn", "冬天进了屋该脱大衣")
	st.season = "summer"
	_need(st.clothes_season() == "summer", "夏天在屋里还穿夏装")
	# 街坊：一个模子的几个人颜色不一样，夏天的薄衣裳比平常的浅
	var tones_seen := {}
	for i in 12:
		var n := Node.new()
		var look: Dictionary = st._folk_look(n)
		tones_seen[look.pal.top] = true
		_need(look.season == "summer", "街坊没按季节穿")
		n.free()
	_need(tones_seen.size() > 3, "十二个街坊只有 %d 种衣服颜色" % tones_seen.size())
	for path: String in ["crowd", "crowd_summer", "crowd_winter"]:
		_need(ResourceLoader.exists("res://art3d/crowd/%s.png" % path), "远处的人缺一张：%s" % path)
	st.free()
	if bad == 0:
		print("✓ 四季换装：%d 身季节衣服都穿得上、动得起来，换季只留身上这一身" % tones.keys().filter(func(k: String) -> bool: return k.count("_") >= 2).size())
	quit(1 if bad else 0)
