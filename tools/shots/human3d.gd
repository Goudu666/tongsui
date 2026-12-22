extends SceneTree
## 半写实人物的近景（还没进 figure3d 以前看材质用）。
##   xvfb-run -a godot --path client --rendering-driver opengl3 -s res://../tools/shots/human3d.gd -- --dir=/tmp/hum --who=mei_young --out=/tmp/hum/a.png [--yaw=0,35,80] [--key=mouthSmileLeft:0.6,...] [--span=0.34]
const D := "res://shaders/3d/"
var opt := {"dir": "/tmp/hum", "who": "mei_young", "out": "/tmp/hum/a.png", "yaw": "0,35", "key": "", "span": "0.36", "size": "900x1100", "drop": "0.0", "light": "day", "wear": "/tmp/h", "aim": "", "x": "0.0"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_run()


func _tex(p: String) -> Texture2D:
	var im := Image.load_from_file(p)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


func _v(s: String) -> Vector3:
	var c := Color(s)
	return Vector3(c.r, c.g, c.b)


func _run() -> void:
	var whos: PackedStringArray = str(opt.who).split(",")
	var yaws: PackedStringArray = str(opt.yaw).split(",")
	var sz := str(opt.size).split("x")
	var W := int(sz[0])
	var H := int(sz[1])
	var sheet := Image.create(W * yaws.size(), H * whos.size(), false, Image.FORMAT_RGB8)
	for r in whos.size():
		var who := whos[r]
		var vp := SubViewport.new()
		vp.size = Vector2i(W, H)
		vp.msaa_3d = Viewport.MSAA_8X
		vp.own_world_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var evening: bool = opt.light == "evening"
		var shade := Color(0.40, 0.32, 0.46) if evening else Color(0.50, 0.48, 0.58)
		var lit := Color(1.0, 0.80, 0.58) if evening else Color(1.0, 0.97, 0.92)
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("#a8705c") if evening else Color("#b9b6ae")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = shade
		var we := WorldEnvironment.new()
		we.environment = env
		vp.add_child(we)
		var sun := DirectionalLight3D.new()
		sun.shadow_enabled = not opt.has("noshadow")
		sun.rotation_degrees = Vector3(-36, -40, 0)
		sun.light_color = Color(lit.r - shade.r, lit.g - shade.g, lit.b - shade.b)
		sun.directional_shadow_max_distance = 6.0
		sun.shadow_blur = 2.0
		vp.add_child(sun)
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		doc.append_from_file(str(opt.dir).path_join(who + ".glb"), st)
		var man: Node3D = doc.generate_scene(st)
		vp.add_child(man)
		var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(str(opt.dir).path_join(who + ".json")))
		var skin := ShaderMaterial.new()
		skin.shader = load(D + "human_skin.gdshader")
		for k in ["skin", "normal", "mask"]:
			skin.set_shader_parameter(k + "_tex", _tex(str(opt.dir).path_join("%s_%s.png" % [who, k])))
		skin.set_shader_parameter("lut", ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path("res://art3d/figures/skin_lut.png"))))
		var flat: ShaderMaterial = skin.duplicate()
		flat.set_shader_parameter("plain", true)
		flat.set_shader_parameter("tone", Vector3(0.52, 0.52, 0.53))  # 没穿衣服的身子当灰人台
		var eye := ShaderMaterial.new()
		eye.shader = load(D + "human_eye.gdshader")
		eye.set_shader_parameter("iris_a", _v(meta.iris[0]))
		eye.set_shader_parameter("iris_b", _v(meta.iris[1]))
		eye.set_shader_parameter("iris_r", meta.iris_r)
		var lash := ShaderMaterial.new()
		lash.shader = load(D + "human_lash.gdshader")
		var mouth := ShaderMaterial.new()
		mouth.shader = load(D + "human_mouth.gdshader")
		var teeth: ShaderMaterial = mouth.duplicate()
		mouth.set_shader_parameter("tone", Vector3(0.34, 0.12, 0.13))
		mouth.set_shader_parameter("push", 0.010)
		mouth.set_shader_parameter("deep", 0.75)
		teeth.set_shader_parameter("tone", Vector3(0.88, 0.83, 0.78))
		teeth.set_shader_parameter("tooth", true)
		for mi: MeshInstance3D in man.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = {"head": skin, "skin": flat, "eyes": eye, "lash": lash, "mouth": mouth, "teeth": teeth}.get(str(mi.name))
			if str(mi.name) not in ["head", "skin"]:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for part in str(opt.key).split(",", false):
				var kv := part.split(":")
				var i := mi.find_blend_shape_by_name(kv[0])
				if i >= 0:
					mi.set_blend_shape_value(i, float(kv[1]))
		_wear(man, who)
		var cam := Camera3D.new()
		vp.add_child(cam)
		cam.fov = 14.0
		var span := float(opt.span)
		var y: float = (float(meta.spec.height) - 0.135 - float(opt.drop)) if opt.aim == "" else float(opt.aim)
		cam.look_at_from_position(Vector3(float(opt.x), y, span * 0.5 / tan(deg_to_rad(7.0))), Vector3(float(opt.x), y, 0.0))
		for i in yaws.size():
			man.rotation.y = deg_to_rad(float(yaws[i]))
			for n in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var im := vp.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(W * i, H * r))
		vp.queue_free()
	sheet.save_png(opt.out)
	quit()


const HAIR := {
	"qing_young": {"base": "#262329", "root": "#131118", "tip": "#37333A", "glow": "#4A4450", "shine": "#8C919E"},
	"mei_young": {"base": "#3A2220", "root": "#1C1013", "tip": "#5C3429", "glow": "#80452F", "shine": "#A09590"},
}
const PAL := {
	"qing_young": {"top":"#2B3047","trim":"#333955","accent":"#6F8A7C","inner":"#EDE6D8","bottom":"#5E7391"},
	"mei_young": {"top":"#A8324A","trim":"#96283F","inner":"#EFE8DA","accent":"#A8324A","bottom":"#37343F"},
}
const SL := ["skin","top","inner","bottom","shoes","sole","accent","ink","paper","metal","trim","leather","stripe","socks","extra","extra2"]


func _wear(man: Node3D, who: String) -> void:
	var p := str(opt.wear).path_join(who + "_wear.glb")
	if not FileAccess.file_exists(p):
		return
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(p, st)
	var sc: Node3D = doc.generate_scene(st)
	man.add_child(sc)
	for mi: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false):
		if str(mi.name) == "hair":
			if opt.has("nohair"):
				mi.visible = false
			var a := ShaderMaterial.new()
			a.shader = load(D + "hair_card.gdshader")
			var b := ShaderMaterial.new()
			b.shader = load(D + "hair_card_soft.gdshader")
			a.next_pass = b
			var t := _tex(str(opt.wear).path_join("hair_cards.png"))
			for m: ShaderMaterial in [a, b]:
				m.set_shader_parameter("cards", t)
				for k in HAIR[who]:
					m.set_shader_parameter(k, _v(HAIR[who][k]))
			mi.material_override = a
			var at := Node3D.new()
			var sk: Skeleton3D = man.find_children("*", "Skeleton3D", true, false)[0]
			sk.add_child(at)
			for i in sk.get_bone_count():
				if sk.get_bone_name(i).begins_with("head"):
					at.transform = sk.get_bone_global_pose(i)
			mi.reparent(at, false)
			mi.transform = Transform3D.IDENTITY
		else:
			if opt.has("nocloth"):
				mi.visible = false
			var c := ShaderMaterial.new()
			c.shader = load(D + "cloth.gdshader")
			c.set_shader_parameter("baked", _tex(str(opt.wear).path_join(who + "_cloth.png")))
			var arr := PackedVector3Array()
			var wv := PackedInt32Array()
			for s in SL:
				arr.append(_v(PAL[who].get(s, "#888888")))
				wv.append({"top": 1, "trim": 1, "accent": 7, "inner": 7, "bottom": 2 if who == "qing_young" else 0}.get(s, 0))
			c.set_shader_parameter("pal", arr)
			c.set_shader_parameter("weave", wv)
			mi.material_override = c
