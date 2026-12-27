extends SceneTree
## 第二套和第三套人物（docs/HUMANS.md、docs/CHARACTERS_ANIME.md）：默认就用，`-- --figures=old` 切回旧的；五个岁数都读得进来，头发、衣服、骨头都对得上，动一动不出错。
const Figure := preload("res://scripts/world3d/figure3d.gd")
const Pack := preload("res://scripts/world3d/person_pack.gd")
var bad := 0


func _need(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		printerr("✗ ", what)


func _build(role: String, stage: String, more := {}) -> Node3D:
	var f: Node3D = Figure.new()
	root.add_child(f)
	f.build(role, stage, more)
	# 动作的起点平时按对象编号取：测试里多建一个对象就换一处，童年阿蘅 97 处里有 2 处正赶上小动作、头多探两毫米。钉住
	f._seed = 0.1 + float(role.length()) * 1.3 + float(stage.length()) * 0.7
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


## 眼睛透过刘海（shaders/3d/anime_over.gdshaderinc）：头发柔边那一遍记号，睁眼透、闭眼和笑眯了不透。
## 那一遍在所有实的东西画完以后，照着深度画，记上号的正好是「最前头是头发」的地方。实的料子一个都不许记（unit_shaders 看着）
func _through(f: Node3D, parts: Dictionary, who: String) -> void:
	var soft := (parts.hair.material_override as ShaderMaterial).next_pass as ShaderMaterial
	_need(soft != null and "stencil_mode write, compare_always, 7;" in soft.shader.code, who + " 的头发没记号")
	for k: String in ["white", "iris"]:
		var over := (parts[k].material_override as ShaderMaterial).next_pass as ShaderMaterial
		_need("compare_equal, 7;" in over.shader.code, "%s 的 %s 不照头发的号透" % [who, k])
		for c: Array in [[{}, 0.0, 0.0, 0.1], [{}, 1.0, 0.8, 1.0], [{"happy": 1.0, "smile": 1.0}, 0.0, 0.8, 1.0]]:
			f.muscles.step(5.0, c[0], Vector2.ZERO, c[1])
			var v := float(over.get_shader_parameter("shut"))
			_need(v >= c[2] and v <= c[3], "%s 的 %s，眼睛闭了 %.2f，该在 %.1f 到 %.1f" % [who, k, v, c[2], c[3]])
	f.muscles.step(5.0, {}, Vector2.ZERO, 0.0)


## 省面的那几级，没有哪一片一头在左手一头在右手
func _hands(id: String) -> void:
	var s: Node = (load("res://art3d/humans/%s.glb" % id) as PackedScene).instantiate()
	var pack: Dictionary = s.find_child("skin", true, false).get_meta(Pack.KEY)
	s.free()
	for which: String in ["near", "far"]:
		if not pack.has(which):
			continue
		var m := Pack.open(pack, which)
		var v: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var wide := 2 if v.size() <= 65536 else 4
		for l: Dictionary in RenderingServer.mesh_get_surface(m.get_rid(), 0).get("lods", []):
			var idx: PackedByteArray = l.index_data
			var torn := 0
			for t in range(0, idx.size() - wide * 3 + 1, wide * 3):
				var x := [0.0, 0.0, 0.0]
				for q in 3:
					x[q] = v[idx.decode_u16(t + q * 2) if wide == 2 else idx.decode_u32(t + q * 4)].x
				torn += int(x.max() - x.min() > 0.25)
			_need(torn == 0, "%s 的皮肤（%s）省到 %d 面时有 %d 片横跨两只手；模型是旧脚本导的就删掉 .godot/imported 重导" % [id, which, idx.size() / wide / 3, torn])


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
			_through(f, parts, "%s %s" % [role, stage])
			_hands("%s_%s" % [role, stage])
			for i in 30:
				f.animate(0.05)
			_need(f.height > (1.0 if stage == "childhood" else 1.4), "%s %s 的身高不对" % [role, stage])
			# 站直了耳朵大致在肩的正上方（老人背弯，宽一点；老年小满的身形就是驼的，再宽一点，见 acting3d.gd 的 FORM）；捧着书看上半天，身子不会越弯越低
			# 站着的人本来就前后晃（真人动作的底子），只看一眼会碰运气：换十二个起头，每回重新站一个，取平均
			var ahead := 0.0
			for q in 12:
				var g := _build(role, stage)
				g._seed = 0.05 + q * 0.52
				for i in 30:
					g.animate(0.05)
				ahead += _ahead(g) / 12.0
				g.free()
			_need(ahead < (0.03 if stage != "old" else (0.115 if role == "qing" else 0.09)), "%s %s 站着时头往前探了 %.0f 毫米" % [role, stage, ahead * 1000.0])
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
