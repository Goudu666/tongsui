extends SceneTree
## 3D 模式下 2D 的大贴图不进显存，2D 模式下按需读回并正常预读（不需要服务器）：godot --headless --path client -s res://tests/unit_flat_idle.gd
## 查：每张图都支持实时 3D；
##   3D 模式下（mode == "on"）：出生楼里/长大/下楼/站在 street.to_hospital 出口预读（只读 hospital3d.gd 脚本路径，零 2D 贴图）/进入 hospital 仍是 3D 零 2D 贴图；
##   2D 模式下（mode == "off"）：切换后 street 当场读回 2D 底图与夜灯；站在 street.to_hospital 出口驻留预读 hospital 的 2D 切片（及未缓存的精灵表）并在走开后释放；
##     进入 hospital 读回 2D 切片/演员/街坊；长大换 qing_young.png；切回 mode == "on" 释放所有 2D 贴图归零；
##   每张图的街坊图集行数（index.json 记的）和图集的高对得上。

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
	check(Stage3D.BUILDERS.size() >= 14 and Stage3D.supports("hospital"), "每张图（含医院）都已支持实时 3D")
	await process_frame  # _initialize 里树还没转起来：等一帧，加进去的节点才真的进树
	var w: Node = WorldView.new()
	root.add_child(w)
	w.setup(content, "qing", {"qing": "青", "mei": "梅"})
	w.set_minute(600.0)
	await process_frame
	# 1. 3D 模式：出生在楼里（3D），2D 的贴图一张都没读
	check(w.stage3d.active(), "出生的那张图是 3D 画的")
	var n := _held(w)
	check(_total(n) == 0, "3D 的图上还拿着 2D 的贴图 %s" % str(n))
	check(not w.art.has_art and not w.art.visible, "3D 的图上 2D 的底图歇着")
	# 2. 3D 模式：楼里长大不读精灵表
	w.set_stage("teen")
	check(_held(w).actor == 0, "3D 的图上长大了不该读精灵表")
	# 3. 3D 模式：下楼到街上（3D）还是不读
	_go(w, "street")
	await process_frame
	check(w.stage3d.active() and _total(_held(w)) == 0, "下楼到街上（3D）还是不读 2D 的贴图 %s" % str(_held(w)))
	# 挥着手又挥一遍：3D 的人也从头挥，不接着上一遍的尾巴
	var me: Node2D = w.actors.values()[0]
	var fig: Node3D = w.stage3d.figures[w.actors.keys()[0]]
	me.play_emote("wave")
	w.stage3d._sync_actors(0.0)
	fig.emote_t = 1.0
	w.stage3d._sync_actors(0.0)
	check(fig.emote_t == 1.0, "没有新的一出，不该从头来")
	me.play_emote("wave")
	w.stage3d._sync_actors(0.0)
	check(fig.emote_t == 0.0 and fig.emote == "wave", "同一个动作再来一遍，没从头演")
	check(not w.street._people.is_empty(), "街坊照旧在（身子由 3D 演，这里只是不读图集）")
	for f in w.street._people:
		check(f._sprite.vframes == (w.street._index.scenes.street as Array).size(), "街坊的图集行数照 index.json")
	# 3b. 3D 模式：站在 street.to_hospital 出口跟前驻留，只后台读 hospital3d.gd 脚本路径，零 2D 贴图
	var ex: Dictionary = {}
	for e in w.map.exits:
		if str(e.id) == "street.to_hospital":
			ex = e
	var at := Vector2(float(ex.at[0]), float(ex.at[1]))
	var hosp_path := str(Stage3D.BUILDERS["hospital"])
	check(Stage3D.supports("hospital") and not ResourceLoader.has_cached(hosp_path), "医院是 3D 的图，这会儿它的搭法脚本还没人读过")
	w._exiting = 0.0
	w._settle_warm()
	_stand(w, at)
	check(str(w.nearest_exit().get("id", "")) == "street.to_hospital", "站在去医院的出口跟前")
	w._warm_ahead(w.WARM_DWELL * 0.6)
	check(w._warm.is_empty(), "路过出口（没站够）不预读")
	w._warm_ahead(w.WARM_DWELL * 0.6)
	check(w._warm_exit == "street.to_hospital" and w._warm == [hosp_path], "3D 模式下站在医院出口跟前：后台只读 hospital3d.gd 脚本：%s" % str(w._warm))
	check(_total(_held(w)) == 0, "3D 模式下后台预读不加载 2D 贴图")
	var reading_3d: Array = w._warm.duplicate()
	w.begin_exit()
	check(w._warm == reading_3d, "已经替医院出口读着搭法脚本，按下去不重读")
	w._exiting = 0.0
	_stand(w, at + Vector2(-180.0, 0.0))  # 再往左就到单位大院的街口了
	w._warm_ahead(w.WARM_KEEP * 0.6)
	check(w._warm == reading_3d, "刚走开，先留着预读任务")
	w._warm_ahead(w.WARM_KEEP * 0.6)
	check(w._warm.is_empty() and w._warm_exit == "", "走开够久没按：预读任务放掉")
	# 3c. 3D 模式：再测一次早市搭法脚本缓存后不重复预读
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
	# 4. 3D 模式：进入医院仍是 3D、零 2D 贴图
	_go(w, "hospital")
	await process_frame
	n = _held(w)
	check(w.stage3d.active() and _total(n) == 0, "3D 模式下进医院仍是 3D、零 2D 贴图：%s" % str(n))
	check(w._warm.is_empty(), "换完图不留后台读取任务")
	# 回到街上（3D）
	_go(w, "street")
	await process_frame
	check(w.stage3d.active() and _total(_held(w)) == 0, "回到街上仍是 3D、零 2D 贴图")
	# 5. 2D 模式（mode == "off"）：切换后 street 立即读回 2D 底图与夜灯
	Stage3D.set_mode("off", false)
	w.reapply_3d()
	n = _held(w)
	check(not w.stage3d.active() and w.art.has_art and n.actor == 6 and n.slice > 0, "改成 2D，street 的贴图当场读回来：%s" % str(n))
	check(w._lit_id == "street" and w.light.visible, "改成 2D，夜版的灯图烘的是 street")
	for f in w.street._people:
		check(f._sprite.texture == w.street._tex and f._sprite.texture != null, "已经在场的街坊贴回图集")
	# 6. 2D 模式：站在 street.to_hospital 出口驻留预读 hospital 的 2D 切片（与未缓存贴图），走开够久后释放
	w._exiting = 0.0
	w._settle_warm()
	_stand(w, at)
	check(str(w.nearest_exit().get("id", "")) == "street.to_hospital", "2D 模式下站在去医院的出口跟前")
	w._warm_ahead(w.WARM_DWELL * 0.6)
	check(w._warm.is_empty(), "2D 模式下路过出口（没站够）不预读")
	w._warm_ahead(w.WARM_DWELL * 0.6)
	var hosp_slices: Array = SceneArt.slice_paths("hospital")
	var slices_warm := not hosp_slices.is_empty()
	for p in hosp_slices:
		slices_warm = slices_warm and (p in w._warm)
	check(w._warm_exit == "street.to_hospital" and slices_warm, "2D 模式下站在医院出口跟前，该在后台读医院的 2D 切片：%s" % str(w._warm))
	var reading_2d: Array = w._warm.duplicate()
	w.begin_exit()
	check(w._warm == reading_2d, "2D 模式下已经替医院出口读着，按下去不重读")
	w._exiting = 0.0
	w._warm_ahead(1.0)
	check(w._warm == reading_2d, "2D 模式下没走成、人还在出口跟前：读好的留着")
	_stand(w, at + Vector2(-180.0, 0.0))  # 再往左就到单位大院的街口了
	check(w.nearest_exit().is_empty(), "走开了")
	w._warm_ahead(w.WARM_KEEP * 0.6)
	check(w._warm == reading_2d, "2D 模式下刚走开，先留着（转个身又回来按）")
	w._warm_ahead(w.WARM_KEEP * 0.6)
	check(w._warm.is_empty() and w._warm_exit == "", "2D 模式下走开够久没按：读好的放掉")
	for p in hosp_slices:
		check(not ResourceLoader.has_cached(p), "放掉以后医院的底图不该还占着：%s" % p)
	# 路过就按（没站够）：按下去那一下才开始读
	_stand(w, at)
	w._warm_ahead(w.WARM_DWELL * 0.2)
	w.begin_exit()
	check(w._warm_exit == "street.to_hospital" and not w._warm.is_empty(), "2D 模式下路过就按：按下去才开始读")
	# 7. 2D 模式：进入医院，读回 2D 切片/演员/街坊，后台任务收干净
	_go(w, "hospital")
	await process_frame
	n = _held(w)
	check(not w.stage3d.active() and w.art.visible and w.art.has_art, "2D 模式下医院由 2D 画")
	check(n.actor == 6, "两个人各两张表、精灵上贴着一张：%s" % str(n))
	check(n.slice == hosp_slices.size() and n.slice > 0, "医院底图切片读回来了：%s" % str(n))
	check(n.folk >= 2 + w.street._people.size() and not w.street._people.is_empty(), "街坊和路人的图集读回来、贴在人身上：%s" % str(n))
	check(w._warm.is_empty(), "换完图不留后台读取任务")
	for a in w.actors.values():
		check(a._sprite.visible and a._sprite.texture == a._base_tex, "2D 的图上人是精灵画的")
	for f in w.street._people:
		check(f._sprite.vframes == w.street._tex.get_height() / int(float(w.street._index.cell[1]) * float(w.street._index.scale)), "index.json 记的行数和图集的高对得上")
	# 8. 2D 模式：长大换 qing_young.png
	w.set_stage("young")
	check(str(w.me()._base_tex.resource_path).ends_with("qing_young.png"), "2D 的图上长大了换 qing_young.png")
	# 9. 切回 3D 模式：释放所有 2D 贴图归零
	Stage3D.set_mode("on", false)
	w.reapply_3d()
	n = _held(w)
	check(w.stage3d.active() and _total(n) == 0, "切回实时 3D，所有 2D 贴图释放归零：%s" % str(n))
	# 10. 每张图：index.json 记的街坊人数 = 图集的行数（3D 的图上不读图集，行数靠它）
	var index: Dictionary = w.street._index
	for sid in index.get("scenes", {}):
		var tex: Texture2D = load("res://art/folks/%s.png" % sid)
		check(tex != null and tex.get_height() / int(float(index.cell[1]) * float(index.scale)) == (index.scenes[sid] as Array).size(), "街坊图集 %s.png 的行数和 index.json 对不上" % sid)
	# 11. 在出口直接退回标题，没有换图也没有走开，后台加载仍要成对收尾。
	var rental: Dictionary = w.scenes["rental"]
	w._warm_for({"id": "to_rental", "arrive": [100, rental.floors[-1]]})
	check(not w._warm.is_empty(), "退出前确实在预读租屋")
	root.remove_child(w)
	check(w._warm.is_empty() and w._warm_exit == "", "站在出口退回标题，后台读取任务也要放掉")
	w.free()
	await process_frame
	await process_frame
	Stage3D.set_mode("auto", false)
	if fails == 0:
		print("✓ unit_flat_idle：每张图 3D 零 2D 贴图与脚本预读、2D 切回重载/医院出口预读释放/长大换表、再回 3D 释放归零")
	quit(1 if fails > 0 else 0)
