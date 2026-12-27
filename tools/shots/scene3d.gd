extends SceneTree
## 任意一张有实时 3D 的图的巡拍 / 性能探针（street3d.gd 那套的通用版）。
##   xvfb-run -a godot --path client --rendering-driver opengl3 --resolution 1920x1080 -s ../tools/shots/scene3d.gd -- \
##     --scene=building --out=/tmp/b3d [--shots=shots.json] [--only=a,b] [--hud] [--perf] [--2d]
## shots.json：[{"name":"b01", "x":520, "floor":1, "minute":480, "stage":"childhood", "season":"spring", "turn":0,
##               "gap":120, "other_floor":1, "me":"study", "other":"", "wealth":[1,2], "items":["tv","books"], "decade":"八十年代"}]
##   "clean": true 只要屋子：没有人、没有字和点位（投胎页「落在哪家」那五张相片 client/art/keyart/home_*.jpg 就是这么拍的，名单在 tools/shots/homes.json）。
##   "nobody": true 主角不在（街坊和路人还在）：投胎「推门」进去看见的那几张（client/art/keyart/birth_*.jpg，名单在 tools/shots/births.json）。
##   没给 --shots 就按这张图的宽度从左到右均匀拍五张（白天、傍晚、夜里轮着）。
##   "means": {"qing":"rich", "mei":"poor"} 两个人身上穿哪家的衣服（world3d/means3d.gd），不写就是平常那身。
##   wealth / items / decade 只在楼里有用：两家的家境、两家各有什么（同一份给两家）、年代名。
## --film=15：不拍单张，每张录 secs 秒（默认 6），看人怎么走过去、坐下、动手。
##   录像可以排戏："cues": [{"t":0.5, "who":"mei", "walk":150, "secs":1.4}, {"t":2, "who":"qing", "emote":"wave", "secs":1.4}, {"t":4, "who":"mei", "face":-1}, {"t":5, "who":"qing", "loop":"talk"}, {"t":6, "who":"qing", "do":"huqin"}, {"t":7, "who":"mei", "duet":"clap"}, {"t":8, "who":"mei", "fid":"stretch"}, {"t":9, "who":"mei", "arc":"caught"}]
##   walk 走多少像素（负的往左），emote 演哪一出，face 朝哪边（1 右 -1 左，0 不管），loop 做着什么（"" 停下）。
##   "bare": true 只要 3D 那层（名字牌、点位牌、气泡都盖掉），人还在。
##   "zoom": 1.8 镜头推近几倍，"aim": [x, 离地几米] 对准哪，写成 [[秒, 几倍, x, 离地几米], …] 的 "dolly" 就是推拉。
## --dir=：人物模型从这个目录读（刚捏好、还没进仓库的）。
## 镜头有多近：不写是走着的时候那样；--as-played 是站定了一会儿那样（站位落在墙缝上的停到旁边）；--whole 是整幅（刚到一个地方那一眼，12-24 以前走着也这么远）。
##   一张自己写 "push": 1.5 就定在那么近。
## --lod=：减面阈值（像素），和游戏里的比着看。--tex：列出舞台上的贴图各占多少显存。
## --perf：每张多量 60 帧，3D 和 2D 各一遍，打 PERF 行（llvmpipe 只看相对值、draw call）。--2d：拍 2D 版对照。
var out := "/tmp/s3d"
var scene_id := "street"
var shots_path := ""
var only: Array = []
var hud := false
var lod := 0.0  ## 减面阈值，0 是照游戏的
var perf := false
var film := 0   ## 大于 0：每张录成一段连续帧，一秒这么多格
var flat := false
var masks := false  ## 录片子时头一格多存一张 mask.png：两个人原样，其余全是品红，拿来量轮廓分不分得开（tools/shots/edges.py）
var played := false ## 照玩的时候的样子拍：点到墙缝上的停在旁边，镜头像站定了一会儿那样推近、让开墙缝
var whole := false  ## 整幅
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const Figure := preload("res://scripts/world3d/figure3d.gd")
var main: Node


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		elif a.begins_with("--scene="): scene_id = a.trim_prefix("--scene=")
		elif a.begins_with("--shots="): shots_path = a.trim_prefix("--shots=")
		elif a.begins_with("--only="): only = a.trim_prefix("--only=").split(",")
		elif a == "--hud": hud = true
		elif a == "--as-played": played = true
		elif a == "--whole": whole = true
		elif a.begins_with("--lod="): lod = float(a.trim_prefix("--lod="))
		elif a == "--perf": perf = true
		elif a.begins_with("--film="): film = int(a.trim_prefix("--film="))
		elif a == "--2d": flat = true
		elif a == "--masks": masks = true
		elif a.begins_with("--dir="): Figure.dir_path = a.trim_prefix("--dir=").path_join("")
	DirAccess.make_dir_recursive_absolute(out)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _default_shots(sc: Dictionary) -> Array:
	var w := float(sc.width)
	var floors: Array = sc.floors
	var res: Array = []
	var mins := [480, 1080, 1290, 720, 430]
	var stages := ["childhood", "teen", "young", "middle", "old"]
	for i in 5:
		res.append({"name": "%s_%d" % [scene_id, i + 1], "x": w * (0.1 + 0.2 * i), "floor": floors.size() - 1,
			"minute": mins[i], "stage": stages[i], "season": ["spring", "summer", "autumn", "winter", "spring"][i], "gap": 130})
	return res


## 录一段：从人刚站到点位上开始，一格一格走（软件渲染不赶时间），存成 名字/0000.jpg…，再用 ffmpeg 拼
func _film(st: Node, s: Dictionary) -> void:
	var dir := "%s/%s" % [out, s.name]
	DirAccess.make_dir_recursive_absolute(dir)
	st._off.clear()   # 从走路那条线上起步，看得见人走过去
	st._retone(true)  # 这首歌的颜色当场到位：不然上一张的色还没褪完就拍了，同一张图跟着前一张变
	st._apply_time()
	_settle(st, float(s.get("lead", 0.05)))
	st.set_process(false)
	for n: Node in [st.world] + st.figures.values() + st.folk_figs.values():
		n.set_process(false)
	var staged: bool = s.has("cues")
	for a: Node in st.world.actors.values() if staged else []:
		a.set_process(false)   # 位置和动作都听戏的，别让它自己再走一遍钟
	for i in int(float(s.get("secs", 6.0)) * film):
		_cue(st, s.get("cues", []), float(i) / film)
		main._preview_minute = float(s.get("minute", 600))   # 拍一条片子天光别跟着跑
		st._sync_actors(1.0 / film)
		_dolly(st, s, float(i) / film)
		for f: Node3D in st.figures.values() + st.folk_figs.values():
			f.animate(1.0 / film)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [dir, i], 0.92)
		if masks and i == 0:
			await _mask(st, dir + "/mask.png")
	for n: Node in [st, st.world] + st.figures.values() + st.folk_figs.values():
		n.set_process(true)
	for a: Node in st.world.actors.values() if staged else []:
		a.set_process(true)


## 同一个姿势，只留两个人，后头全是品红
func _mask(st: Node, path: String) -> void:
	var hid: Array = []
	for n in st.root3d.get_children():
		if n is Node3D and not n is Light3D and not n is Camera3D and n.visible and not st.figures.values().has(n):
			n.visible = false
			hid.append(n)
	var bg: int = st.env.background_mode
	st.env.background_mode = Environment.BG_COLOR
	st.env.background_color = Color(1.0, 0.0, 1.0)
	var post: Material = st.out.material
	st.out.material = null
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	st.out.material = post
	st.env.background_mode = bg
	for n: Node3D in hid:
		n.visible = true


## 排好的戏走到第 t 秒：谁在走、谁在演哪一出
func _cue(st: Node, cues: Array, t: float) -> void:
	var w: Node = st.world
	for c: Dictionary in cues:
		var a: Node2D = w.actors[c.who]
		var at := float(c.t)
		var secs := float(c.get("secs", 1.4))
		var on := t >= at and t < at + secs
		var just := t >= at and t - 1.0 / film < at
		if c.has("walk"):
			if on:
				var v := float(c.walk) / secs
				a.walking = true
				a._dir = 3 if v < 0.0 else 2
				a.position.x += v / film
				a._phase += absf(v) / film / float(a.STRIDE.get(a.stage, 110.0)) * 8.0
			elif t >= at + secs and t - 1.0 / film < at + secs:
				a.walking = false
				a._phase = 0.0
		if c.has("emote"):
			if on:
				a._emote = str(c.emote)
				a.emote_n += int(just)
			elif t >= at + secs and t - 1.0 / film < at + secs:
				a._emote = ""
		if c.has("face") and just:
			a.face_to = 0 if int(c.face) == 0 else (2 if int(c.face) > 0 else 3)
			if int(c.face) != 0:
				a._dir = 2 if int(c.face) > 0 else 3
		if c.has("loop") and just:
			a._loop = str(c.loop)
		if c.has("do") and just:             # 行动 id：照游戏里的来，"laps"、"huqin"…；"" 就是收工
			a.doing = str(c.do)
			a._loop = str(a.ACTION_LOOP.get(a.doing, "busy")) if a.doing != "" else ""
		if c.has("duet") and just:           # 两个人凑一块儿演一出（duo3d.gd）
			st.ask_duet(str(c.duet))
			st._duet_wait = 0.0
			st._duet_n = int(c.get("turn", st._duet_n))
		if c.has("arc") and just:            # 两个人互相变脸，who 起头（regard3d.gd）；"quiet" 就是谁也别演
			if c.arc == "quiet":
				st._faces._wait = 1e6
				st._duet_wait = 1e6
				for o: Node2D in w.actors.values():
					o._emote = ""                # 一进图会互相招手，收了
			else:
				st._faces.ask(str(c.arc), str(c.who))
		if c.has("mood") and just:           # 这会儿心情（0 到 100），身子和脸都照它
			a.needs["mood"] = float(c.mood)
		if c.has("fid") and just:            # 站着的小动作（fidgets3d.gd）
			var f: Node3D = st.figures[c.who]
			f._actor().deck.only(str(c.fid), f._since * f._actor().pace)


func _dolly(st: Node, s: Dictionary, t: float) -> void:
	var keys: Array = s.get("dolly", [])
	if keys.is_empty() and s.has("zoom"):
		var aim: Array = s.get("aim", [s.x, 0.95])
		keys = [[0.0, s.zoom, aim[0], aim[1]]]
	if keys.is_empty():
		return
	var k: Array = keys[0]
	for i in range(1, keys.size()):
		var gap := float(keys[i][0]) - float(keys[i - 1][0])
		var u := smoothstep(float(keys[i - 1][0]), float(keys[i][0]), t) if gap > 0.05 else 1.0   # 两个秒数紧挨着就是切镜头，中间不许有半推半就的一格
		if t >= float(keys[i - 1][0]):
			k = [t, lerpf(keys[i - 1][1], keys[i][1], u), lerpf(keys[i - 1][2], keys[i][2], u), lerpf(keys[i - 1][3], keys[i][3], u)]
	st._sync_camera()
	var cam: Camera3D = st.cam
	if s.get("follow", false):           # 跟拍：dolly 里的 x 当成「比两个人中间偏多少」
		k = k.duplicate()
		k[2] = float(k[2]) + (st.figures.qing.position.x + st.figures.mei.position.x) * 50.0
	# 移轴镜头：相机偏在取景框外头多少，每张图不一样，从 frustum_offset 倒着算
	var off: Vector2 = cam.frustum_offset * cam.position.z / st.NEAR
	cam.position = Vector3(float(k[2]) / 100.0 - off.x, float(k[3]) - off.y, cam.position.z)
	cam.size /= float(k[1])


## 走去座位、坐下、手搭上桌面要一两秒，软件渲染等不起：人先空跑这么久再拍
func _settle(st: Node, secs: float) -> void:
	if not st.active():
		return
	for i in int(secs * 20.0):
		st._sync_actors(0.05)
		for f: Node3D in st.figures.values():
			f.animate(0.05)


func _run() -> void:
	preload("res://scripts/world3d/director3d.gd").on = false   # 「头一回到」的大全景别盖过来
	preload("res://scripts/world3d/director3d.gd")._read = true
	Stage3D.Cine.steady = film == 0   # 录片子的时候才让镜头自己动
	Stage3D.set_mode("off" if flat else "on", false)  # 出图：软件渲染很慢，别让自动模式退回 2D
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(3)
	main = current_scene
	main._start_preview()
	main.names = {"qing": "小满", "mei": "阿蘅"}
	var w: Node = main.world
	for r in ["qing", "mei"]:
		w.actors[r].display_name = main.names[r]
	await _frames(2)
	# --scene=*：一趟拍好几张图，每张在 shots 里写明 scene（引擎和人物只读一遍，快得多）
	var sc: Dictionary = w.scenes.get(scene_id if scene_id != "*" else "street", {})
	if sc.is_empty():
		push_error("没有这张图：" + scene_id)
		quit(1)
		return
	var shots: Array = _default_shots(sc)
	if shots_path != "":
		shots = JSON.parse_string(FileAccess.get_file_as_string(shots_path))
	for s in shots:
		if (not only.is_empty() and not str(s.name) in only) or (scene_id != "*" and str(s.get("scene", scene_id)) != scene_id):
			continue
		if scene_id == "*":
			sc = w.scenes[str(s.scene)]
		var floors: Array = sc.floors
		var y := float(floors[int(s.get("floor", floors.size() - 1))])
		var oy := float(floors[int(s.get("other_floor", s.get("floor", floors.size() - 1)))])
		var me: Node2D = w.me()
		var other: Node2D = w.actors.mei
		me.position = Vector2(float(s.x), y)
		me.walk_target = me.position
		# gap: null = 这张不拍另一个人（挪到图外头、藏起来）
		var gap: Variant = s.get("gap", 130)
		other.visible = gap != null
		other.position = Vector2(float(s.x) + (float(gap) if gap != null else 4000.0), oy)
		other.net_target = other.position
		other.walk_target = other.position
		w._enter_scene(sc)
		if played:   # 随手抽的站位：点到墙缝上的，游戏里会停在旁边（world_view.off_seam），照着停
			for a: Node2D in [me, other]:
				a.position.x = w.off_seam(a.position.x)
				a.walk_target = a.position
			other.net_target = other.position
		w.set_stage(str(s.get("stage", "childhood")))
		w.stage3d.set_means(s.get("means", {}))
		w.set_season(str(s.get("season", "spring")), int(s.get("turn", 0)))
		if s.has("wealth") or s.has("items") or s.has("decade"):
			var wl: Array = s.get("wealth", [1, 1])
			var items: Array = s.get("items", [])
			w.home.set_look({"qing": int(wl[0]), "mei": int(wl[1])}, str(s.get("decade", "")), w.scene_look())
			w.home.set_items({"qing": items, "mei": items})
		if s.has("family"):  # 家里人：{"qing": {"mate": {"mood": "warm"}, "kid": {"name": "小宝", "age": 9}}}，beds 说各人回哪张床
			w.family = s.family
			w.beds = s.get("beds", {})
			w.set_minute(float(s.get("minute", 600)))
			w._sync_kin()
		main._preview_minute = float(s.get("minute", 600))
		var a_me := str(s.get("me", ""))
		var a_ot := str(s.get("other", ""))
		for pair in [[me, a_me], [other, a_ot]]:
			var a: Node2D = pair[0]
			var act: String = pair[1]
			a.doing = act
			a.action_label = "" if act == "" else str(w.actions.get(act, {}).get("label", act))
			a.together = act != "" and a_me == a_ot
		w._pair_faces(a_me != "" and a_me == a_ot)
		# 每张都按这张的设：上一张睡着了，这张不该还睡着
		if s.has("strung"):  # 两个人合着做成的，夹在屋里绳子上的那几样（pair3d.gd）：合做的 id，最多十样；bond 是搭伙几级
			w.stage3d.strung({"ids": s.strung, "lv": int(s.get("bond", 1)), "at": {"qing": [str(s.get("scene", scene_id)), 1], "mei": [str(s.get("scene", scene_id)), float(sc.width) / 100.0 - 1.0]}})
		if s.has("life"):  # 这份人生里记着什么（{"traces": {"film": [19, 20]}}）：看地方留的痕迹（traces3d.gd）
			main.life.merge(s.life, true)
			w.stage3d.recall()
		if s.has("nest"):  # 自己攒回来的东西（nest3d.gd）：{"qing": ["guitargood", "cat"], "mei": […]}，"all" 是样样都有
			_nest(w, str(s.get("scene", scene_id)), s.nest)
		if s.get("grid", false):  # 尺子：后墙上一米一格，地上两道，摆东西的时候看坐标
			_grid(w.stage3d.set3d)
		var asleep := bool(s.get("asleep", false))
		me.asleep = asleep
		other.asleep = asleep
		if not hud:
			main.hud.visible = false
			for n in ["toast", "action_btn", "slot_btn", "goal_panel", "fill_btn", "menu_box"]:
				var c = main.get(n)
				if c is CanvasItem:
					c.visible = false
		var clean := bool(s.get("clean", false))
		me.visible = not clean and not bool(s.get("nobody", false))
		if w.stage3d != null and lod > 0.0:
			w.stage3d.vp.mesh_lod_threshold = lod
		if w.stage3d != null:
			w.stage3d.layer = 100 if clean or bool(s.get("bare", false)) else -1  # 3D 那层提到最上面，盖住 2D 的字
		w._frame_camera(sc)  # 楼里换了层，镜头当场就位
		w.settle_camera(played)
		if whole or s.has("push") or bool(s.get("clean", false)) or bool(s.get("nobody", false)):   # 只要屋子的那些相片，照旧拍整幅
			w.push_lock = float(s.get("push", 1.0))
			w._frame_camera(sc)
			w._push = w.push_lock
			w._show_push()
		w.camera.reset_smoothing()
		# 环境光是定死的影色，不用等天空的辐照度更新；头一张多等几帧，着色器现编
		await _frames(10 if s == shots[0] else 5)
		main._preview_minute = float(s.get("minute", 600))
		if w.street != null:   # 街坊在游戏里早就给站定的人让开了：拍之前让他们走完那几步
			for i in 45:
				for f in w.street.get_children():
					if f.has_method("say_rect"):
						f._process(0.1)
		if film > 0:
			await _film(w.stage3d, s)
			continue
		_settle(w.stage3d, float(s.get("wait", 2.6)))
		if (s.has("zoom") or s.has("dolly")) and w.stage3d.active():  # 推近了拍：舞台自己每帧要把镜头摆回去，先停下
			w.stage3d.set_process(false)
			_dolly(w.stage3d, s, 0.0)
		await _frames(2)
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_png("%s/%s.png" % [out, s.name])
		var info := RenderingServer.get_rendering_info
		print("%s：%d 面，%d 次绘制，贴图 %d MB" % [s.name, info.call(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), info.call(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), info.call(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576])
		if "--tex" in OS.get_cmdline_user_args():  # 贴图账：谁最占显存
			_ledger(w.stage3d)
		w.stage3d.set_process(true)
		print("shot ", s.name, " 3d=", w.stage3d.active(), " 近 %.2f 倍" % w.closeness())
		if perf:
			for on in [true, false]:
				Stage3D.set_mode("on" if on else "off", false)
				w.reapply_3d()
				await _frames(8)
				var dc_sum := 0.0
				var n := 0
				var t0 := Time.get_ticks_usec()
				for i in 40:
					main._preview_minute = float(s.get("minute", 600))
					await process_frame
					dc_sum += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
					n += 1
				var dt := (Time.get_ticks_usec() - t0) / 1000.0 / n
				print("PERF %s %s frame_ms=%.1f draw_calls=%.0f prims=%.0f vram_MB=%.1f" % ["3D" if on else "2D", s.name, dt, dc_sum / n,
					Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
			Stage3D.set_mode("off" if flat else "on", false)
			w.reapply_3d()
	quit()


func _nest(w: Node, scene: String, want: Dictionary) -> void:
	var part := {"shared": false}
	for r: String in ["qing", "mei"]:
		var ids: Array = []
		if str(want.get(r, "")) == "all":
			for d: Dictionary in main.content.nest.items:
				ids.append(d.id)
		elif want.get(r) is Array:
			ids = want[r]
		part[r] = {"at": scene if want.has(r) else "", "side": r, "put": ids, "hang": want.get(r + "_hang", [])}
	w.stage3d.nest(part)


func _grid(set3d: Node3D) -> void:
	var zb: float = set3d.get("ZB") if set3d.get("ZB") != null else -2.6
	set3d._begin()
	for i in 34:
		for row: Array in [[zb + 0.35, 3.0, Color.RED], [0.7, 0.02, Color.YELLOW], [-1.0, 0.02, Color.CYAN]]:
			set3d.bx("goods", i - 0.01, i + 0.01, 0.0, row[1], row[0], row[0] + 0.02, row[2])
			set3d.bx("goods", i - 0.06, i + 0.06, 0.0, 0.03, row[0], row[0] + 0.02, row[2])
			var l: Label3D = set3d._label(str(i), Vector3(i, float(row[1]) + 0.1, float(row[0]) + 0.03), 0.004, row[2])
			l.no_depth_test = true
	for y in [0.5, 1.0, 1.5, 2.0, 2.5, 3.0]:
		set3d.bx("goods", 0.0, 34.0, y - 0.006, y + 0.006, zb + 0.35, zb + 0.36, Color.RED)
	set3d._commit(set3d, false)


## 舞台上的材质用到的贴图，按显存从大到小
func _ledger(stage: Node) -> void:
	var bytes := {}
	var mats: Array = []
	for n: Node in stage.find_children("*", "", true, false):
		if n is MeshInstance3D and n.mesh != null:
			for i: int in n.mesh.get_surface_count():
				mats.append(n.get_active_material(i))
		elif n is MultiMeshInstance3D:
			mats.append(n.material_override)
	var seen := {}
	while not mats.is_empty():
		var m: Material = mats.pop_back()
		if m == null or seen.has(m):
			continue
		seen[m] = true
		mats.append(m.next_pass)
		if m is ShaderMaterial:
			for u: Dictionary in m.shader.get_shader_uniform_list():
				var t: Variant = m.get_shader_parameter(u.name)
				if t is Texture2D and t.get_image() != null:
					bytes[t.resource_path] = t.get_image().get_data_size()
	var names := bytes.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return bytes[a] > bytes[b])
	var sum := 0
	for k: String in names:
		sum += bytes[k]
		print("tex %.1f MB %s" % [bytes[k] / 1048576.0, k])
	print("tex 合计 %.0f MB，%d 张" % [sum / 1048576.0, names.size()])
