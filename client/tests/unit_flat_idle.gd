extends SceneTree
## 3D 的图上 2D 的大贴图不进显存（不需要服务器）：godot --headless --path client -s res://tests/unit_flat_idle.gd
## 查：在 3D 画的图上，主角的精灵表、底图切片、远景、街坊和路人的图集、家里陈设的图集一张都没读；
##   走到 2D 画的图上全读回来（和以前一样画）；再回 3D 的图又放掉；
##   3D 的图上长大换外观不读表；菜单里把画面改成 2D，眼前这张图当场读回来；
##   按了出口、人还没到的那一小会儿，那边（2D 的图）的大贴图已经在后台读了，换完图不留读取任务；
##   街坊图集的行数（index.json 记的）和图集的高对得上。

const WorldView := preload("res://scripts/world/world_view.gd")
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const ContentStore := preload("res://scripts/net/content_store.gd")
const SceneArt := preload("res://scripts/world/scene_art.gd")

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _initialize() -> void:
	_run()


## 把自己挪到一张图上（离线逛逛那样），等一帧让 world_view 换图
func _stand(w: Node, at: Vector2) -> void:
	w.me().position = at
	w.me().walk_target = at


func _go(w: Node, id: String) -> void:
	var sc: Dictionary = w.scenes[id]
	var to := Vector2(float(sc.width) * 0.45, float(sc.floors[-1]))
	w.me().position = to
	w.me().walk_target = to
	w._enter_scene(sc)


## 2D 那一套现在手里拿着几张大贴图
func _held(w: Node) -> Dictionary:
	var n := {"actor": 0, "slice": 0, "layer": 0, "folk": 0, "home": 0}
	for a in w.actors.values():
		for t in [a._base_tex, a._act_tex, a._sprite.texture]:
			if t != null:
				n.actor += 1
	for s in w.art._slices:
		if is_instance_valid(s) and not s.is_queued_for_deletion() and s.texture != null:
			n.slice += 1
	for s in [w.art._far, w.art._mid, w.art._fore]:
		if s.texture != null:
			n.layer += 1
	for t in [w.street._tex, w.street._walk_tex]:
		if t != null:
			n.folk += 1
	for f in w.street._people + w.street._walkers:
		if is_instance_valid(f) and not f.is_queued_for_deletion() and f._sprite.texture != null:
			n.folk += 1
	if w.home._atlas != null:
		n.home += 1
	return n


func _total(n: Dictionary) -> int:
	var t := 0
	for k in n:
		t += int(n[k])
	return t


func _run() -> void:
	Stage3D.set_mode("on", false)
	var content := ContentStore.load_bundled()
	check(not content.is_empty(), "安装包里带着内容")
	await process_frame  # _initialize 里树还没转起来：等一帧，加进去的节点才真的进树
	var w: Node = WorldView.new()
	root.add_child(w)
	w.setup(content, "qing", {"qing": "青", "mei": "梅"})
	w.set_minute(600.0)
	await process_frame
	# 1. 出生在楼里（3D）：2D 的贴图一张都没读
	check(w.stage3d.active(), "出生的那张图是 3D 画的")
	var n := _held(w)
	check(_total(n) == 0, "3D 的图上还拿着 2D 的贴图 %s" % str(n))
	check(not w.art.has_art and not w.art.visible, "3D 的图上 2D 的底图歇着")
	# 2. 3D 的图上长大：不读表
	w.set_stage("teen")
	check(_held(w).actor == 0, "3D 的图上长大了不该读精灵表")
	# 3. 3D → 3D（下楼）：还是不读
	_go(w, "street")
	await process_frame
	check(w.stage3d.active() and _total(_held(w)) == 0, "下楼到街上（3D）还是不读 2D 的贴图 %s" % str(_held(w)))
	check(not w.street._people.is_empty(), "街坊照旧在（身子由 3D 演，这里只是不读图集）")
	for f in w.street._people:
		check(f._sprite.vframes == (w.street._index.scenes.street as Array).size(), "街坊的图集行数照 index.json")
	# 3b. 走到去医院的出口跟前（那边是 2D 的图）：站够 WARM_DWELL 就在后台读起来，路过不算；走开 WARM_KEEP 秒没按就放掉
	check(not Stage3D.supports("hospital"), "医院这张图是 2D 画的（它要是有了 3D，这里换一个通到 2D 图的出口来测）")
	var ex: Dictionary = {}
	for e in w.map.exits:
		if str(e.id) == "street.to_hospital":
			ex = e
	var at := Vector2(float(ex.at[0]), float(ex.at[1]))
	w._exiting = 0.0
	w._settle_warm()
	_stand(w, at)
	check(str(w.nearest_exit().get("id", "")) == "street.to_hospital", "站在去医院的出口跟前")
	w._warm_ahead(w.WARM_DWELL * 0.6)
	check(w._warm.is_empty(), "路过出口（没站够）不预读")
	w._warm_ahead(w.WARM_DWELL * 0.6)
	check(w._warm_exit == "street.to_hospital" and w._warm.size() >= SceneArt.slice_paths("hospital").size() + 4, "在出口跟前站住了，该在后台读医院的底图和两个人的精灵表：%s" % str(w._warm))
	check(_total(_held(w)) == 0, "只是后台读着，眼前这张 3D 的图没拿着 2D 的贴图")
	var reading: Array = w._warm.duplicate()
	w.begin_exit()
	check(w._warm == reading, "已经替这个出口读着，按下去不重读")
	w._exiting = 0.0  # 服务器没放行，冷却过了：人还在出口跟前，读好的留着
	w._warm_ahead(1.0)
	check(w._warm == reading, "没走成、人还在出口跟前：读好的留着")
	_stand(w, at + Vector2(-300.0, 0.0))
	check(w.nearest_exit().is_empty(), "走开了")
	w._warm_ahead(w.WARM_KEEP * 0.6)
	check(w._warm == reading, "刚走开，先留着（转个身又回来按）")
	w._warm_ahead(w.WARM_KEEP * 0.6)
	check(w._warm.is_empty() and w._warm_exit == "", "走开够久没按：读好的放掉")
	for p in SceneArt.slice_paths("hospital"):
		check(not ResourceLoader.has_cached(p), "放掉以后医院的底图不该还占着：%s" % p)
	# 路过就按（没站够）：按下去那一下才开始读
	_stand(w, at)
	w._warm_ahead(w.WARM_DWELL * 0.2)
	w.begin_exit()
	check(w._warm_exit == "street.to_hospital" and not w._warm.is_empty(), "路过就按：按下去才开始读")
	w._exiting = 0.0
	_stand(w, at + Vector2(-300.0, 0.0))
	w._warm_ahead(w.WARM_KEEP + 0.1)
	check(w._warm.is_empty(), "又走开了，放掉")
	# 3c. 那边是 3D 的图、这一局还没去过：贴图一张不读，只把它的搭法脚本放到后台去解析（这些脚本是用到再读的）；读过了就什么都不用读
	var mk: Dictionary = w.scenes["market"]
	var mk_path := str(Stage3D.BUILDERS["market"])
	check(Stage3D.supports("market") and not ResourceLoader.has_cached(mk_path), "早市是 3D 的图，这会儿它的搭法脚本还没人读过")
	w._prewarm({"arrive": [float(mk.width) * 0.45, float(mk.floors[-1])]})
	check(w._warm == [mk_path], "去 3D 的图：后台只读它的搭法脚本：%s" % str(w._warm))
	var mk_script: GDScript = Stage3D.builder("market")
	w._settle_warm()
	check(mk_script != null and mk_script.resource_path == mk_path, "后台读好的就是 builder() 拿到的那一份")
	w._prewarm({"arrive": [float(mk.width) * 0.45, float(mk.floors[-1])]})
	check(w._warm.is_empty(), "搭法脚本读过了，再去不用预读")
	# 4. 按了出口：那边是 2D 的图，大贴图先在后台读起来
	w.set_stage("young")  # 外地的同事和邮局柜员从青年起出现在街上
	var away: Dictionary = w.scenes["away"]
	check(not Stage3D.supports("away"), "外地这张图是 2D 画的（它要是有了 3D，这里换一张 2D 的图来测）")
	w._prewarm({"arrive": [float(away.width) * 0.45, float(away.floors[-1])]})
	check(w._warm.size() >= 4 + SceneArt.slice_paths("away").size(), "按了去外地的出口，该在后台读那边的底图和两个人的精灵表：%s" % str(w._warm))
	check(w._warm.has("res://art/actors/qing_young_act.png"), "后台读的是现在这个年纪的表")
	check(_total(_held(w)) == 0, "人还没到，眼前这张 3D 的图不该拿着 2D 的贴图")
	# 5. 到了 2D 的图：全读回来，后台读取任务收干净
	_go(w, "away")
	await process_frame
	n = _held(w)
	check(not w.stage3d.active() and w.art.visible and w.art.has_art, "外地由 2D 画")
	check(n.actor == 6, "两个人各两张表、精灵上贴着一张：%s" % str(n))
	check(n.slice == SceneArt.slice_paths("away").size() and n.slice > 0, "底图切片读回来了：%s" % str(n))
	check(n.folk >= 2 + w.street._people.size() and not w.street._people.is_empty(), "街坊和路人的图集读回来、贴在人身上：%s" % str(n))
	check(w._warm.is_empty(), "换完图不留后台读取任务")
	for a in w.actors.values():
		check(a._sprite.visible and a._sprite.texture == a._base_tex, "2D 的图上人是精灵画的")
	for f in w.street._people:
		check(f._sprite.vframes == w.street._tex.get_height() / int(float(w.street._index.cell[1]) * float(w.street._index.scale)), "index.json 记的行数和图集的高对得上")
	# 6. 2D 的图上长大：换成新年纪的表
	w.set_stage("middle")
	check(str(w.me()._base_tex.resource_path).ends_with("qing_middle.png"), "2D 的图上长大了换表")
	# 7. 回到 3D 的图：又放掉
	_go(w, "street")
	await process_frame
	n = _held(w)
	check(w.stage3d.active() and n.actor == 0 and n.slice == 0 and n.layer == 0 and n.folk == 0, "回到 3D 的图，2D 的贴图放掉：%s" % str(n))
	# 8. 菜单里改成 2D：眼前这张图当场读回来，夜版的灯也烘上
	Stage3D.set_mode("off", false)
	w.reapply_3d()
	n = _held(w)
	check(not w.stage3d.active() and w.art.has_art and n.actor == 6 and n.slice > 0, "改成 2D，眼前这张图的贴图当场读回来：%s" % str(n))
	check(w._lit_id == "street" and w.light.visible, "改成 2D，夜版的灯图烘的是眼前这张图")
	for f in w.street._people:
		check(f._sprite.texture == w.street._tex and f._sprite.texture != null, "已经在场的街坊贴回图集")
	# 9. 再改回 3D：放掉
	Stage3D.set_mode("on", false)
	w.reapply_3d()
	n = _held(w)
	check(w.stage3d.active() and n.actor == 0 and n.slice == 0 and n.folk == 0, "改回实时 3D，2D 的贴图放掉：%s" % str(n))
	# 10. 每张图：index.json 记的街坊人数 = 图集的行数（3D 的图上不读图集，行数靠它）
	var index: Dictionary = w.street._index
	for sid in index.get("scenes", {}):
		var tex: Texture2D = load("res://art/folks/%s.png" % sid)
		check(tex != null and tex.get_height() / int(float(index.cell[1]) * float(index.scale)) == (index.scenes[sid] as Array).size(), "街坊图集 %s.png 的行数和 index.json 对不上" % sid)
	w.queue_free()
	await process_frame
	await process_frame
	Stage3D.set_mode("auto", false)
	if fails == 0:
		print("✓ unit_flat_idle：3D 的图上不读 2D 的大贴图、到 2D 的图读回来、长大换外观、出口预读、画面设置来回切")
	quit(1 if fails > 0 else 0)
