extends SceneTree
## 第二套和第三套人物（docs/HUMANS.md、docs/CHARACTERS_ANIME.md）：默认就用，`-- --figures=old` 切回旧的；五个岁数都读得进来，头发、衣服、骨头都对得上，动一动不出错。
const Figure := preload("res://scripts/world3d/figure3d.gd")
var bad := 0


func _need(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		printerr("✗ ", what)


func _build(role: String, stage: String, more := {}) -> Node3D:
	var f: Node3D = Figure.new()
	root.add_child(f)
	f.build(role, stage, more)
	f.set_process(false)
	return f


func _parts(f: Node3D) -> Dictionary:
	var got := {}
	for mi: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
		got[str(mi.name)] = mi
	return got


## 头心比两肩连线靠前多少米
func _ahead(f: Node3D) -> float:
	var sh: Vector3 = (f._rel(f.j.sh_l).origin + f._rel(f.j.sh_r).origin) * 0.5
	return (f._rel(f.j.head) * Vector3(0, 0.05, 0)).z - sh.z


func _initialize() -> void:
	_need(Figure.humans, "游戏里默认用这套人物")
	Figure.humans = false
	_need(not _parts(_build("mei", "young")).has("cloth"), "切回去以后还该搭得出旧人物")
	Figure.humans = true
	for role: String in ["mei", "qing"]:
		for stage: String in ["childhood", "teen", "young", "middle", "old"]:
			var f := _build(role, stage)
			var parts := _parts(f)
			var anime := bool(Figure._model("%s_%s" % [role, stage]).meta.get("anime", false))
			_need(anime, "%s %s 该是日漫脸" % [role, stage])
			var own := ["iris", "white", "line", "lash", "brow"]
			for k: String in ["head", "mouth", "skin", "hair", "cloth"] + own:
				_need(parts.has(k), "%s %s 少了 %s" % [role, stage, k])
			var sk: Skeleton3D = f.find_children("*", "Skeleton3D", true, false)[0]
			for k: String in ["head", "skin", "cloth"]:
				var skin: Skin = parts[k].skin
				for i in skin.get_bind_count():
					_need(sk.find_bone(skin.get_bind_name(i)) >= 0, "%s 的 %s 认不到骨头 %s" % [role, k, skin.get_bind_name(i)])
			# 眼线、睫毛和脸各是一张网格：一起眨，一起笑，名字得对得上
			for k: String in ["head", "line", "lash", "white"]:
				_need(parts[k].find_blend_shape_by_name("eyeHappyLeft") >= 0, "%s %s 的 %s 不会笑眼" % [role, stage, k])
			for k: String in ["mouthGrin", "mouthHe", "browInnerUp"]:
				_need(not f.find_children("*", "MeshInstance3D", true, false).filter(func(mi: MeshInstance3D) -> bool: return mi.find_blend_shape_by_name(k) >= 0).is_empty(), "%s %s 没有 %s" % [role, stage, k])
			_need(parts.head.find_blend_shape_by_name("eyeBlinkLeft") >= 0, "%s %s 不会眨眼" % [role, stage])
			for i in 30:
				f.animate(0.05)
			_need(f.height > (1.0 if stage == "childhood" else 1.4), "%s %s 的身高不对" % [role, stage])
			# 站直了耳朵大致在肩的正上方（老人背弯，宽一点）；捧着书看上半天，身子不会越弯越低
			_need(_ahead(f) < (0.03 if stage != "old" else 0.09), "%s %s 站着时头往前探了 %.0f 毫米" % [role, stage, _ahead(f) * 1000.0])
			var tall: float = f._rel(f.j.head).origin.y
			f.loop = "read"
			for i in 240:
				f.animate(0.05)
			_need(f._rel(f.j.head).origin.y > tall * 0.93, "%s %s 看书看得腰都折了" % [role, stage])
	# 街坊九个人：零件齐，会眨眼，给一套衣服的颜色也接得住
	for kind: String in ["man", "worker", "uncle", "grandpa", "woman", "aunt", "granny", "boy", "girl"]:
		var f := _build("folk", "middle", {"model": "folk_" + kind, "pal": {"top": "#7C6A84", "trim": "#5A4C60", "bottom": "#3E3B48"}})
		var parts := _parts(f)
		for k: String in ["head", "iris", "line", "brow", "skin", "hair", "cloth"]:
			_need(parts.has(k), "街坊 %s 少了 %s" % [kind, k])
		_need(parts.has("head") and parts.head.find_blend_shape_by_name("eyeBlinkLeft") >= 0, "街坊 %s 不会眨眼" % kind)
		for i in 10:
			f.animate(0.05)
	if bad == 0:
		print("✓ 第三套人物：默认就用、切得回旧的；五个岁数和九个街坊的头发衣服骨头都对得上")
	quit(1 if bad else 0)
