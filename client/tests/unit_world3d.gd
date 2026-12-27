extends SceneTree
## 实时 3D（world3d/）：小人五个岁数、两个人都搭得起来，二十一套动作和情绪都演得动；
## 楼下这条街搭得起来、年代季节换得动；3D 相机和 2D 镜头在人走的那条线上对得上。

const Figure := preload("res://scripts/world3d/figure3d.gd")
const Street3D := preload("res://scripts/world3d/street3d.gd")
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const Actor := preload("res://scripts/world/actor.gd")

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("✗ ", what)


## 看得见的网格（父节点一路都没藏）
func _shown_meshes(n: Node3D) -> Array:
	var res: Array = []
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var on := true
		var cur: Node = mi
		while cur != null and cur != n.get_parent():
			if cur is Node3D and not (cur as Node3D).visible:
				on = false
			cur = cur.get_parent()
		if on:
			res.append(mi)
	return res


## 模型带进来的尺寸、五官、颜色格都对得上：眉眼鼻唇按次序往下排，辫子和发卡这些硬块挂在头上，手指会攥会张。
func _check_model(f: Figure) -> void:
	var label := f.role + " " + f.stage
	var mat := f.face_mat
	var eye: float = mat.get_shader_parameter("eye_h")
	var gap: float = mat.get_shader_parameter("eye_gap")
	var half: float = mat.get_shader_parameter("eye_w")
	check(gap > half and eye < 0.0 and eye > -0.3, label + " 两只眼睛分在鼻梁两边、在脸中线下一点")
	var fringe: Texture2D = mat.get_shader_parameter("fringe")
	check(fringe != null and fringe.get_width() >= 256 and fringe.get_height() == fringe.get_width(), label + " 刘海有投影图")
	var body: MeshInstance3D = f._skel.get_node("body")
	var arr := body.mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var slots := {}
	for q in uv:
		slots[int(floor(q.x * 16.0))] = true
	check(slots.has(0) and slots.size() >= 4 and slots.keys().max() < 16, "%s 身上的颜色格不对：%s" % [label, slots.keys()])
	check(arr[Mesh.ARRAY_BONES] != null and (arr[Mesh.ARRAY_BONES] as PackedInt32Array).size() == uv.size() * 4, label + " 身子没蒙皮")
	var box := body.mesh.get_aabb()
	check(box.position.y > -0.02 and box.end.y < f.height + 0.05 and box.size.x < f.height, "%s 身子有飞出去的顶点：%s" % [label, box])
	check(f._skel.get_bone_count() == f._bones.size() and f._bones.size() >= 19, label + " 骨头和关节对不上")
	check(f._tails.size() == {"mei childhood": 2, "mei teen": 1}.get(label, 0), label + " 辫子数目")
	if label == "mei young":
		var twin := Figure.new()
		root.add_child(twin)
		twin.build(f.role, f.stage)
		check((twin._skel.get_node("body") as MeshInstance3D).mesh == body.mesh and twin.face_mat != mat, "同一套模型网格共用、表情材质各自独立")
		twin.face_mat.set_shader_parameter("blink", 1.0)
		check(mat.get_shader_parameter("blink") != 1.0, "眨眼不串到另一个人脸上")
		twin.free()
	f.emote = "wave"
	f.umbrella_side = -1
	f.animate(0.7)
	check(absf(f.j.fk_l.rotation.z) < 0.6 and absf(f.j.fk_r.rotation.z) > 0.9, "%s 右手握伞时攥着、左手展开：左 %.2f 右 %.2f" % [label, f.j.fk_l.rotation.z, f.j.fk_r.rotation.z])
	f.emote = ""
	f.umbrella_side = 0


## 现在用的这套人物：零件齐、都绑着骨架、没有飞出去的顶点；同一套模型网格共用，表情各是各的；手指会攥会张
func _check_human(f: Figure) -> void:
	var label := f.role + " " + f.stage
	for part: String in ["head", "cloth", "skin", "iris"]:
		var mi: MeshInstance3D = f._skel.get_node_or_null(part)
		check(mi != null and mi.skin != null, "%s 的 %s 不在、或者没绑骨架" % [label, part])
		if mi == null:
			continue
		var box := mi.mesh.get_aabb()
		check(box.position.y > -0.03 and box.end.y < f.height - float(f._spec.get("grown", 0.0)) + 0.12 and box.size.x < f.height, "%s 的 %s 有飞出去的顶点：%s" % [label, part, box])
	check(f._skel.get_bone_count() == f._bones.size() and f._bones.size() >= 19, label + " 骨头和关节对不上")
	check(f.muscles != null, label + " 脸上没有肌肉，做不了表情")
	if label == "mei young":
		var twin := Figure.new()
		root.add_child(twin)
		twin.build(f.role, f.stage)
		var a: MeshInstance3D = f._skel.get_node("head")
		var b: MeshInstance3D = twin._skel.get_node("head")
		check(a.mesh == b.mesh, "同一套模型网格共用")
		b.set_blend_shape_value(b.find_blend_shape_by_name("eyeBlinkLeft"), 1.0)
		check(a.get_blend_shape_value(a.find_blend_shape_by_name("eyeBlinkLeft")) < 0.9, "眨眼不串到另一个人脸上")
		twin.free()
	f.emote = "wave"
	f.umbrella_side = -1
	f.animate(0.7)
	var bent := func(n: String) -> float: return (f.j[n] as Node3D).quaternion.get_angle()
	check(bent.call("middle1_l") < 0.6 and bent.call("middle1_r") > 0.9, "%s 右手握伞时攥着、左手展开：左 %.2f 右 %.2f" % [label, bent.call("middle1_l"), bent.call("middle1_r")])
	f.emote = ""
	f.umbrella_side = 0


## 骨头跟着关节走：骨架里这几根骨头的位置和关节节点的位置是同一处
func _check_follow(f: Figure, what: String) -> void:
	for jn: String in ["hand_l", "an_r", "head"]:
		var jt: Node3D = f.j[jn]
		var want := f._fig_xf(jt).origin
		var got: Vector3 = f._skel.get_bone_global_pose(f._bones.find(jt)).origin * f._skel.scale.x
		check(got.distance_to(want) < 0.001, "%s：骨头 %s 没跟上关节：%s ≠ %s" % [what, jn, got, want])


## 小人：每个人每个岁数都有完整的关节；身高照 actor.gd 的 HEIGHT（梅矮 6 厘米），新人物是按各自的比例捏的，差不过六厘米
func _check_people(old_set: bool) -> void:
	Figure.humans = not old_set
	for r in ["qing", "mei"]:
		for st in Actor.STAGES:
			var f := Figure.new()
			root.add_child(f)
			f.build(r, st)
			if old_set:
				_check_model(f)
			else:
				_check_human(f)
			for jn in ["root", "hips", "spine", "neck", "head", "sh_l", "el_l", "hand_r", "th_l", "kn_r", "an_l"]:
				check(f.j.has(jn), "%s %s 少了关节 %s" % [r, st, jn])
			var want: float = Actor.HEIGHT[st] / 100.0 - (0.06 if r == "mei" else 0.0)
			var grown := float(f._spec.get("grown", 0.0))      # 体型（build3d.gd）把腿拉长、收短的那一截
			check(absf(f.height - grown - want) < (0.001 if old_set else 0.061), "%s %s 身高 %.2f ≠ %.2f" % [r, st, f.height - grown, want])
			check(absf(grown) < 0.10, "%s %s 的腿改得太多：%.2f 米" % [r, st, grown])
			# 每套动作演一会儿：关节角度都是有限数，不会转飞
			var loops: Array = Actor.ACT_LOOP.duplicate()
			loops.append_array(["sit", "wave", "busy"])
			for lp in loops:
				f.loop = lp
				for i in 12:
					f.animate(0.05)
				for jn in f.j:
					var rot: Vector3 = (f.j[jn] as Node3D).rotation
					check(rot.is_finite(), "%s %s %s 关节 %s 角度不是数" % [r, st, lp, jn])
			f.loop = ""
			for e in Actor.EMOTE_CELL:
				f.emote = e
				f.animate(0.1)
			f.emote = ""
			f.walking = true
			for i in 20:
				f.phase = fmod(f.phase + 0.05, 1.0)
				f.animate(0.033)
			check(absf(f._yaw) > deg_to_rad(40.0), "%s %s 走路时没侧过身" % [r, st])
			# 长大一岁是在原地重搭的：重搭完骨头还得认得关节
			f.build(r, st)
			f.animate(0.1)
			_check_follow(f, "%s %s 重搭以后" % [r, st])
			f.queue_free()


func _initialize() -> void:
	_check_people(true)
	_check_people(false)
	# 街：搭得起来，有灯、有树，年代换得动（便利店的店招在中年以后）
	var s := Street3D.new()
	root.add_child(s)
	s.build({"id": "street", "width": 4000, "floors": [760]}, "childhood", "summer")
	check(s.get_child_count() > 20, "街上的东西太少：%d" % s.get_child_count())
	check(s.lamps.size() >= 6, "路灯、店里的灯太少：%d" % s.lamps.size())
	check(not s._foliage.is_empty(), "街上没有树")
	s.set_look("middle")
	check((s._labels.shop as Label3D).text == "便利店", "中年以后小卖部该是便利店")
	s.set_look("childhood")
	check((s._labels.shop as Label3D).text == "小卖部", "小时候是小卖部")
	s.set_season("winter")
	var bare := true
	for f in s._foliage:
		if f[2] != "hedge" and (f[0] as Node3D).visible:
			bare = false
	check(bare, "冬天树冠该藏起来只剩枝子")
	s.queue_free()
	# 别的几张图：搭得起来、有灯，五个年代、四季都换得动；没有 stage（不在游戏里）tick 也不出错
	var maps := _maps()
	for id in maps:
		if id == "street":
			continue
		var b: Node3D = Stage3D.builder(id).new()
		root.add_child(b)
		b.build({"id": id, "width": maps[id].width, "floors": maps[id].floors}, "childhood", "spring")
		check(b.get_child_count() > 10, "%s 东西太少：%d" % [id, b.get_child_count()])
		check(not b.lamps.is_empty(), "%s 没有灯" % id)
		for lk in Actor.STAGES:
			b.set_look(lk)
		for se in ["summer", "autumn", "winter", "spring"]:
			b.set_season(se)
		for i in 3:
			b.tick(0.4, 10.0)
		if id in ["river", "park", "seaside", "village", "newhome"]:
			# 接上游戏里的天空材质，水面倒影应随昼夜变化。
			var scene_stage := Stage3D.new()
			b.stage = scene_stage
			for day in [true, false]:
				scene_stage.set_time(720.0 if day else 1290.0, 0.0 if day else 1.0)
				b.tick(0.1, 10.0)
				check(b._water_mat.get_shader_parameter("sky_hor") == scene_stage.sky.get_shader_parameter("horizon"), "%s 水面天边色没跟随舞台" % id)
				check(b._water_mat.get_shader_parameter("sky_top") == scene_stage.sky.get_shader_parameter("zenith"), "%s 水面天顶色没跟随舞台" % id)
				check(b._water_mat.get_shader_parameter("sun_dir") == scene_stage.sky.get_shader_parameter("sun_dir"), "%s 波光方向没跟随日月" % id)
			b.stage = null
			scene_stage.free()
		# 屋里不下雪、不淋雨：楼里、两所学校、新家、医院、外地、出租屋等登记了屋里的盒子，所有砖石料都带上（后建的料也有）
		if id != "river":
			var dry_ok: bool = not b._dry_lo.is_empty()
			for m in b._mats.values():
				if m is ShaderMaterial and (m as ShaderMaterial).shader == b.SURF:
					dry_ok = dry_ok and int((m as ShaderMaterial).get_shader_parameter("dry_n")) == b._dry_lo.size()
			check(dry_ok, "%s 屋里的盒子没写到每种料上（冬天屋里会积雪）" % id)
		# 敞着前脸的屋里（学校教室剖面、车棚、早市批发棚子、公园亭子、海边招待所/摊棚、乡下农舍/鸡舍、新家屋子/电梯间、医院大厅/走廊/病房、外地车站/夜市/写字楼雨棚、出租屋/走廊）：2D 的雪片不往里落，登记的得是真有的盒子
		var od_ok: bool = (not b.open_dry.is_empty()) == (id in ["aquarium", "primary", "middle", "market", "park", "seaside", "village", "newhome", "hospital", "away", "rental", "yard", "villa", "tongzi", "compound", "fair", "cinema", "funfair", "library", "station", "zoo", "store", "lane", "hotel", "bus", "arcade", "nook", "greatwall", "campus", "ownshop"])
		for i in b.open_dry:
			od_ok = od_ok and int(i) < b._dry_lo.size()
		check(od_ok, "%s 敞着前脸的屋里登记得不对：%s" % [id, b.open_dry])
		b.queue_free()
	# 搭法脚本用到再读：每张图的路径都在、读出来就是那份脚本、读过的记着；stage3d.gd 自己不再 preload 它们（开场少解析两百多毫秒）
	var stage_src := FileAccess.get_file_as_string("res://scripts/world3d/stage3d.gd")
	for id in Stage3D.BUILDERS:
		var path := str(Stage3D.BUILDERS[id])
		check(ResourceLoader.exists(path), "%s 的搭法脚本不在：%s" % [id, path])
		var got: GDScript = Stage3D.builder(id)
		check(got != null and got.resource_path == path and got == Stage3D.builder(id), "%s 的搭法脚本没读对" % id)
		check(not stage_src.contains("preload(\"%s\")" % path), "stage3d.gd 又在开场 preload %s 了" % path)
	# 屋里的盒子：楼里三楼的地砖在盒子里，楼顶板顶面在外头（楼顶照旧积雪）
	var bd: Node3D = Stage3D.builder("building").new()
	var inside := func(p: Vector3) -> bool:
		for i in bd._dry_lo.size():
			var lo: Vector3 = bd._dry_lo[i]
			var hi: Vector3 = bd._dry_hi[i]
			if p.x >= lo.x and p.y >= lo.y and p.z >= lo.z and p.x <= hi.x and p.y <= hi.y and p.z <= hi.z:
				return true
		return false
	root.add_child(bd)
	bd.build({"id": "building", "width": 3200, "floors": [260, 720]}, "childhood", "winter")
	check(inside.call(Vector3(3.0, 0.0, -1.0)) and inside.call(Vector3(16.0, -1.5, -1.5)), "楼里的地、楼梯该不积雪")
	check(not inside.call(Vector3(3.0, bd.ROOF, -1.0)) and not inside.call(Vector3(3.0, bd.DOWN, 2.0)), "楼顶、楼下街面该照旧积雪")
	bd.queue_free()
	# 街上的铺面里头（_room）自己登记
	var sd := Street3D.new()
	root.add_child(sd)
	sd.build({"id": "street", "width": 4000, "floors": [760]}, "childhood", "winter")
	check(not sd._dry_lo.is_empty(), "街上铺面里头该登记成不积雪")
	sd.queue_free()
	_home_grow()
	# 每张图都走 3D，未知图走 2D（不看这台机器上存的画面设置）
	Stage3D.set_mode("auto", false)
	check(Stage3D.supports("street"), "楼下这条街该有 3D")
	for id in maps:
		check(Stage3D.supports(id), "%s 该有 3D" % id)
	check(Stage3D.BUILDERS.size() == maps.size(), "每张图都有一份 3D 搭法：图 %d 张，搭法 %d 份" % [maps.size(), Stage3D.BUILDERS.size()])
	check(not Stage3D.supports("__nonexistent"), "未知图不走 3D")
	# 楼里那张图（屋里，天不阴）：外头今天下雪，楼顶、楼下照样积满；不下的冬天只一层薄雪
	var sn := Stage3D.new()
	sn.set_season("winter", "", "snow")
	check(is_equal_approx(sn.snow_cover(), 1.0), "屋里的图，外头下雪天楼顶该积满雪")
	sn.set_season("winter", "", "")
	check(sn.snow_cover() < 0.5 and sn.snow_cover() > 0.0, "不下雪的冬天只一层薄雪")
	sn.free()
	Stage3D.enabled = false
	check(not Stage3D.supports("street"), "关掉 3D 后都走 2D")
	Stage3D.enabled = true
	# 人偶放大多少，头顶的字就跟着抬多少：两边的倍数得是同一个
	check(is_equal_approx(Stage3D.FIG_SCALE, Actor.BODY_3D_K), "stage3d.FIG_SCALE %.2f ≠ actor.BODY_3D_K %.2f，头顶的字会压在脸上" % [Stage3D.FIG_SCALE, Actor.BODY_3D_K])
	# 相机：Z = 0 面上的点投到屏幕上，和 2D 镜头算的一样（取景框 1920×1080、地面 760、镜头中心 (1500, 600)、竖着看 900 像素）
	var st3 := Stage3D.new()
	st3.ground_y = 760.0
	var center := Vector2(1500, 600)
	var view := Vector2(1600, 900)
	var cam := st3.cam
	var h := view.y / 100.0
	cam.position = Vector3(center.x / 100.0, (760.0 - center.y) / 100.0 + Stage3D.LIFT, Stage3D.DIST)
	cam.size = h * Stage3D.NEAR / Stage3D.DIST
	cam.frustum_offset = Vector2(0.0, -Stage3D.LIFT * Stage3D.NEAR / Stage3D.DIST)
	for p: Vector2 in [Vector2(1500, 760), Vector2(1100, 400), Vector2(2200, 1000)]:
		var w3: Vector3 = st3.to3d(p)
		# 手算投影：平移镜头的透视，Z = 0 面上像素 = (世界 − 中心) × 屏高 / 看到的高
		var rel := w3 - cam.position
		var k: float = Stage3D.DIST / -rel.z
		var sy := (rel.y * k + Stage3D.LIFT) / h
		var sx := rel.x * k / h
		var want := (p - center) / view.y
		check(absf(sx - want.x) < 0.001 and absf(-sy - want.y) < 0.001, "3D 相机和 2D 镜头没对上：%s" % p)
	st3.free()
	# 街坊：九种身段都搭得起来，一个人没几张网格；同一位街坊每回都是同一身；骨头跟着关节走
	var stl := Stage3D.new()
	var folk := Figure.new()
	root.add_child(folk)
	for kind in Stage3D.FOLK_LOOK:
		var row: Array = Stage3D.FOLK_LOOK[kind]
		folk.free()
		folk = Figure.new()
		root.add_child(folk)
		folk.build("folk", row[0], {"model": "folk_" + kind, "height": row[1]})
		check(folk.j.has("middle1_r") and absf(folk.height - float(row[1])) < 0.001, "街坊 %s 没搭起来" % kind)
		check(_shown_meshes(folk).size() <= 12, "街坊 %s 网格太多：%d" % [kind, _shown_meshes(folk).size()])
	for id in Stage3D.FOLK_KIND:
		check(Stage3D.FOLK_LOOK.has(Stage3D.FOLK_KIND[id]), "街坊 %s 的身段没写" % id)
	var who := Node2D.new()
	check(stl._folk_look(who) == stl._folk_look(who), "同一位街坊每回来该是同一身")
	check(str(stl._folk_look(who, "kid").stage) == "childhood" and bool(stl._folk_look(who, "cane_old").old), "路过的小孩、老人认得出来")
	folk.build("folk", str(stl._folk_look(who).stage), stl._folk_look(who))
	folk.walking = true
	for i in 8:
		folk.phase = fmod(folk.phase + 0.07, 1.0)
		folk._process(0.033)
	_check_follow(folk, "街坊")
	# 出了镜头、影子也落不进来的藏起来、不摆姿势
	stl.vp.size = Vector2i(1920, 1080)
	stl.cam.position = Vector3(10.0, 1.0 + Stage3D.LIFT, Stage3D.DIST)
	stl.cam.size = 6.8 * Stage3D.NEAR / Stage3D.DIST
	stl.minute = 720.0
	stl._apply_time()
	var sh := stl._shadow_dir()
	folk.position = Vector3(12.0, 0, 0.6)
	stl._folk_cull(folk, true, sh)
	check(folk.visible and folk.is_processing(), "镜头里的街坊照常")
	folk.position.x = 40.0
	stl._folk_cull(folk, true, sh)
	check(not folk.visible and not folk.is_processing(), "出了镜头、影子也落不进来的该藏起来、不摆姿势")
	var fr := stl._frame_x(0.6)
	var away := fr.y + Stage3D.CULL_PAD + 0.3
	folk.position.x = away
	stl._folk_cull(folk, true, Vector2.ZERO)
	check(not folk.visible, "没有影子的时候，框外就藏")
	stl._folk_cull(folk, true, Vector2(-1.5, -0.3))
	check(folk.visible, "框外的人影子落进镜头：留着")
	stl.folk_lod = false
	folk.position.x = 40.0
	stl._folk_cull(folk, true, sh)
	check(folk.visible and folk.is_processing(), "关掉以后谁都不藏")
	folk.queue_free()
	who.free()
	stl.free()
	# 移轴：对准人身上，不是对准墙头（地面在屏幕下半截，焦线在地面往上一点）
	# 视线余量：往哪边走哪边多留；对门在跟前取当中；越离越远时从当中滑回来，不跳
	var View := load("res://scripts/world/world_view.gd")
	check(View.ahead_of(0.0, INF, 960.0, 970.0) == 0.0, "没走过还没有方向，人该在正中")
	check(View.ahead_of(1.0, INF, 960.0, 970.0) > 60.0 and View.ahead_of(-1.0, INF, 960.0, 970.0) < -60.0, "往哪边走，镜头该往哪边让")
	check(View.ahead_of(1.0, INF, 960.0, 970.0) < 960.0 / 6.0, "让过了三分线")
	check(is_equal_approx(View.ahead_of(0.0, 120.0, 960.0, 970.0), 60.0), "两个人在一起，镜头该对着当中")
	var last: float = View.ahead_of(-1.0, 200.0, 960.0, 970.0)
	for g in range(200, 1000, 4):
		var now: float = View.ahead_of(-1.0, float(g), 960.0, 970.0)
		check(absf(now - last) < 20.0, "对门走远时镜头跳了：隔 %d 像素" % g)
		last = now
	# 墙缝不摆在画面当中：往人站的那间屋里挪，人还在画面里；离得远的、没有墙缝的不挪
	for side: float in [1.0, -1.0]:
		var stood: float = 1000.0 + side * View.SEAM
		var go: float = View.seam_shift(stood, stood, [1000.0], 960.0)
		check(signf(go) == side and absf(stood + go - 1000.0) > 960.0 * 0.27, "站在墙缝旁边，镜头没往屋里挪：%.0f" % go)
		check(absf(go) < 960.0 * 0.3, "为了让墙缝，把人挤到画面边上了：%.0f" % go)
	check(View.seam_shift(1600.0, 1600.0, [1000.0], 960.0) == 0.0 and View.seam_shift(500.0, 500.0, [], 960.0) == 0.0, "离墙缝老远也挪")
	# 天边没有楼的那几张，名字得是真有的图
	for id: String in Stage3D.WILD:
		check(Stage3D.BUILDERS.has(id), "WILD 里写了一张没有的图：%s" % id)
	# 远近：走着就看得清脸，跑起来退一点，挨着站定再近一点，歇久了退开看风景
	const W := 970.0
	check(View.push_for(INF, W, false, 0.0, 0.0, 165.0) == View.PUSH_WALK and View.push_for(100.0, W, false, 9.0, 0.0) == View.PUSH_WALK, "平常不是平常那么近")
	check(View.push_for(INF, W, false, 0.0, 0.0, 330.0) == View.PUSH_RUN, "跑起来镜头没退")
	check(View.push_for(100.0, W, false, 9.0, 9.0) == View.PUSH_PAIR, "挨着站定了没推近")
	check(View.push_for(60.0, W, true, 0.0, 0.0) == View.PUSH_HAND, "牵着走不是双人景")
	check(View.push_for(INF, W, false, 20.0, 0.0) == View.PUSH_REST and View.push_for(100.0, W, false, 20.0, 3.0) != View.PUSH_REST, "歇久了没退开，或者对门还动着就退开了")
	check(View.still_for(5.0, 0.2, 0.02) == 5.0 and View.still_for(5.0, 0.5, 0.02) == 0.0 and View.still_for(1.0, 0.0, 0.5) == 1.5, "挪一小步镜头就退，或者走远了还不退")
	# 人身后虚一层：平常走路虚；看风景的图、走到取景点跟前、站着看什么的时候背景要清楚
	var park := {"id": "park", "floors": [760]}
	check(Stage3D.back_soft(park, Vector2(1700, 760), ""), "平常走在公园里，身后没虚")
	check(not Stage3D.back_soft(park, Vector2(1490, 760), ""), "站在取景点「湖边的栏杆」跟前，背景还虚着")
	check(Stage3D.back_open(View.PUSH_REST) == 0.0 and Stage3D.back_open(1.0) == 0.0 and Stage3D.back_open(View.PUSH_WALK) == 1.0, "歇着看风景、刚到一个地方那一眼，背景还虚着")
	check(not Stage3D.back_soft(park, Vector2(1700, 760), "gaze"), "人站着看风景，背景还虚着")
	for id: String in Stage3D.SCENIC:
		check(Stage3D.BUILDERS.has(id), "SCENIC 里写了一张没有的图：%s" % id)
		check(not Stage3D.back_soft({"id": id, "floors": [760]}, Vector2(-9999, 760), ""), "看风景的图，背景虚着：%s" % id)
	# 两个人都框住：隔开几步，两边的人外头还留着空；再远慢慢松开，中间不许跳
	var was: float = View.push_for(0.0, W, false, 0.0, 0.0)
	for g in range(5, 1200, 5):
		var p: float = View.push_for(g, W, false, 0.0, 0.0)
		check(absf(p - was) < 0.03, "对门走远时镜头一下退（进）太多：隔 %d 像素 %.2f → %.2f" % [g, was, p])
		was = p
		if g <= 500:
			for dir: float in [-1.0, 0.0, 1.0]:
				var mid: float = View.ahead_of(dir, g, W / p, W)
				check(absf(0.0 - mid) < W / p * 0.5 - 70.0 and absf(g - mid) < W / p * 0.5 - 70.0, "隔 %d 像素，有一个人贴着画面边了" % g)
	check(View.push_for(1100.0, W, false, 0.0, 0.0) == View.PUSH_WALK, "对门走远了，镜头还没还给我")
	check(is_equal_approx(Stage3D.WHOLE_MID, (View.VIEW_3D * 0.5 - View.FOOT_ROOM_3D) / 100.0), "WHOLE_MID 和 world_view 的取景对不上")
	var fl := Stage3D.focus_line(760.0, 610.0, 680.0)
	var ground_on_screen := (760.0 - 610.0) / 680.0 + 0.5
	check(fl > 0.5 and fl < ground_on_screen and ground_on_screen - fl < 0.2, "移轴焦线 %.2f 没落在人身上（地面 %.2f）" % [fl, ground_on_screen])
	# 搭好的图留着：楼下 → 楼里 → 楼下不重搭；走到没 3D 的图只藏不拆；最多留三张；换 2D 全拆
	Stage3D.set_mode("on", false)
	var stc := Stage3D.new()
	root.add_child(stc)
	stc.show_scene({"id": "street", "width": 4000, "floors": [760]})
	var street_set: Node3D = stc.set3d
	stc.show_scene({"id": "building", "width": 3200, "floors": [260, 720]})
	check(stc.set3d != street_set and not street_set.visible, "进楼里该换一张、街藏起来")
	stc.show_scene({"id": "__nonexistent", "width": 2800, "floors": [760]})
	check(stc.set3d == null and not stc.visible and is_instance_valid(street_set), "没 3D 的图：只藏不拆")
	stc.show_scene({"id": "street", "width": 4000, "floors": [760]})
	check(stc.set3d == street_set and street_set.visible, "回到楼下该用原来那张，不重搭")
	stc.show_scene({"id": "river", "width": 3600, "floors": [760]})
	stc.show_scene({"id": "primary", "width": 2800, "floors": [760]})
	check(stc._sets.size() == Stage3D.KEEP_SETS and not stc._sets.has("building"), "最多留三张，最久没去的先拆：%s" % [stc._sets.keys()])
	Stage3D.set_mode("off", false)
	stc.show_scene({"id": "street", "width": 4000, "floors": [760]})
	check(stc._sets.is_empty() and stc.set3d == null, "换成 2D 该全拆")
	stc.queue_free()
	# 画面设置：自动模式一直量着，吃力先降画质，降到底还是太卡才退回 2D、记下来；菜单里再选一次就重试；选 2D 就不开。怎么判见 unit_pace
	Stage3D.set_mode("auto", false)
	check(Stage3D.supports("street"), "自动模式默认开 3D")
	var st4 := Stage3D.new()
	var fell := [false]
	st4.fell_back.connect(func(): fell[0] = true)
	var fine: Array = [st4._render_scale, st4.vp.mesh_lod_threshold]
	for i in 600:
		st4._watch(0.016)
	check(not fell[0] and Stage3D.rung == 0, "60 帧不该动画质")
	for i in 100:
		st4._watch(0.08)
	check(not fell[0] and Stage3D.rung > 0 and st4._render_scale < fine[0], "12 帧该先降画质，不急着退回 2D")
	for i in 600:
		st4._watch(0.08)
	check(fell[0] and Stage3D.auto_off and not Stage3D.supports("street"), "画质降到底还是 12 帧，该退回 2D")
	check(st4.vp.mesh_lod_threshold > fine[1], "降到底该连减面阈值一起放宽")
	Stage3D.set_mode("auto", false)
	check(Stage3D.supports("street") and not Stage3D.auto_off and Stage3D.rung == 0, "再选一次自动该重试 3D，画质也回到头一级")
	st4._watch(0.016)
	check(st4._render_scale == fine[0] and st4.pace.rung == 0, "台上的画质也该跟着回去")
	# 25 帧的手机：降了画质留在 3D，不退回 2D
	fell[0] = false
	for i in 2000:
		st4._watch(0.04)
	check(not fell[0] and Stage3D.rung > 0 and Stage3D.supports("street"), "25 帧的手机该留在 3D")
	Stage3D.set_mode("off", false)
	check(not Stage3D.supports("street"), "选了 2D 就不开 3D")
	Stage3D.set_mode("auto", false)
	# 搭了一张新图：跳过头一秒半再量，不把搭图那几帧算进去
	var stw := Stage3D.new()
	root.add_child(stw)
	stw._watch(0.016)
	stw.pace._skip = 0.0
	stw.pace._t = 2.0
	stw.show_scene({"id": "street", "width": 4000, "floors": [760]})
	check(stw.pace._t == 0.0 and stw.pace._skip > 1.0, "搭了新图该从头量")
	stw.pace._t = 2.0
	stw.show_scene({"id": "__nonexistent", "width": 2800, "floors": [760]})
	stw.show_scene({"id": "street", "width": 4000, "floors": [760]})
	check(stw.pace._t == 2.0, "回到留着的图不重搭，也不用重量")
	stw.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(stw.pace._t == 0.0 and stw._last_us == 0, "切回前台该从头量")
	stw.free()
	Stage3D.set_mode("on", false)
	var st6 := Stage3D.new()
	for i in 800:
		st6._watch(0.2)
	check(Stage3D.supports("street") and Stage3D.rung == 0, "电脑上选了实时 3D 再卡也不动")
	Stage3D.set_mode("auto")  # 退回 2D 时写进了设置，这里写回默认
	st4.free()
	st6.free()
	if fails == 0:
		print("✓ unit_world3d：两个人五个岁数、二十四套动作、全部 14 张图（街道/楼里/海河边/小学/中学/河对岸/早市/公园/海边/乡下/新家/医院/外地/出租屋）3D、年代季节、相机对齐、远处街坊换低模、画面设置和太卡退回 2D")
	quit(1 if fails > 0 else 0)


## 游戏里的地图（content.json）：id → 多宽、几层。新图写进 content/maps 就自动过一遍上面的检查
func _maps() -> Dictionary:
	var out := {}
	for sc in JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json")).map.scenes:
		out[str(sc.id)] = sc
	return out


## 楼里家里的东西：头一回拿到服务器的单子、换家境、换年代都直接摆着，只有真新进门的从 0.85 倍长出来（和 2D 的 HomeLife 一个规矩）
func _home_grow() -> void:
	var holder := GDScript.new()
	holder.source_code = "extends Node\nvar world: Node\nvar home: Node\nvar night := 0.0\nvar weather := \"\"\n"
	holder.reload()
	var fst: Node = holder.new()
	var fw: Node = holder.new()
	var hm: Node2D = preload("res://scripts/world/home_life.gd").new()
	fst.world = fw
	fw.home = hm
	hm.set_look({"qing": 1, "mei": 1}, "八十年代", "childhood")
	var hb: Node3D = Stage3D.builder("building").new()
	hb.stage = fst
	root.add_child(hb)
	hb.build({"id": "building", "width": 3200, "floors": [260, 720]}, "childhood", "spring")
	var halos: Array = hb.get_children().filter(func(n: Node) -> bool: return n.has_meta("gain"))
	hb.dim_bulbs(0.0)
	check(halos.size() >= 2 and halos.all(func(n: MeshInstance3D) -> bool: return n.material_override.get_shader_parameter("gain") == 0.0), "停电了，灯边上的晕也得灭")
	hb.dim_bulbs(1.0)
	check(halos.all(func(n: MeshInstance3D) -> bool: return n.material_override.get_shader_parameter("gain") == n.get_meta("gain")), "来电了，晕照旧亮回来")
	var grew := func() -> Array:
		hb.tick(0.31, 6.0)
		var names: Array = []
		for g in hb._grow:
			names.append(str((g[0] as Node).name))
		for i in 3:
			hb.tick(0.5, 6.0)
		return names
	hm.set_items({"qing": ["tv", "radio", "books"], "mei": ["tv"]})
	check(grew.call().is_empty(), "头一回拿到单子（本来就有的）不该长出来")
	hm.set_look({"qing": 2, "mei": 1}, "九十年代", "teen")
	check(grew.call().is_empty(), "换家境、换年代（黑白换彩电）不该长出来")
	hm.set_items({"qing": ["tv", "radio", "books", "fridge"], "mei": ["tv"]})
	var g2: Array = grew.call()
	check(g2 == ["qing_fridge"], "新买的冰箱该长出来，别的不长：%s" % [g2])
	hb.queue_free()
	hm.free()
	fw.free()
	fst.free()
