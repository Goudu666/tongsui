extends SceneTree
## 标题页的活 3D（world3d/title3d.gd + roof3d.gd）：楼顶搭得起来、两个人坐在女儿墙上（胯落在墙头）、
## 镜头推拉一来一回都在墙这边朝河看；姿势演一会儿关节都是有限数。
## 手机扛不住就一直是静帧：自动模式量出来太卡 → gave_up、记下来，下次不开；选「实时 3D」照开；选 2D 不开；菜单里再选一次就重试。
## 标题页藏起来（进了街）就拆掉活的 3D，不在后台接着画；再露出来重新搭（单独藏、和 main 里「先逛逛」→「回标题」走一遍）。
## 标题页上从菜单改画面马上生效（2D 就化回静帧拆掉、实时 3D 就不再量）；先画出一帧再搭 3D；开场淡入走完才化开。

const Title3D := preload("res://scripts/world3d/title3d.gd")
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const TitleArt := preload("res://scripts/ui/title_art.gd")

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("✗ ", what)


func _count_title3d(n: Node) -> int:
	var c := 1 if n.get_script() == Title3D else 0
	for ch in n.get_children():
		c += _count_title3d(ch)
	return c


func _initialize() -> void:
	Stage3D.set_mode("on", false)
	var t3 := Title3D.new()
	root.add_child(t3)
	await process_frame  # _initialize 里加进去的节点下一帧才 _ready
	check(t3.set3d != null, "楼顶没搭起来")
	if t3.set3d == null or t3.cam == null:
		quit(1)
		return
	check(t3.figs.size() == 2, "楼顶上该有两个人，有 %d 个" % t3.figs.size())
	# 演一会儿：镜头推拉、风筝鸽群动、两个人晃腿说话
	for i in 40:
		t3._process(0.05)
		for f in t3.figs:
			f.animate(0.05)
	var ph: float = t3.set3d.PH if t3.set3d != null else 0.0
	for f in t3.figs:
		check(f.bag == null and f.find_children("bag", "", true, false).is_empty(), "%s 书包搁在墙根了，身上又背了一份" % f.role)
		var hips: Node3D = f.j.get("hips")
		check(hips != null, "%s 少了胯" % f.role)
		if hips != null:
			check(absf(hips.global_position.y - ph) < 0.15, "%s 没坐在墙头上：胯高 %.2f，墙头 %.2f" % [f.role, hips.global_position.y, ph])
		for jn in f.j:
			check((f.j[jn] as Node3D).rotation.is_finite(), "%s 关节 %s 角度不是数" % [f.role, jn])
	for u in [0.0, 0.5, 1.0]:
		t3._place_camera(u)
		check(t3.cam.global_position.z > 1.0, "镜头 %.1f 跑到墙那边去了" % u)
		check((-t3.cam.global_transform.basis.z).z < -0.5, "镜头 %.1f 没朝着河" % u)
	# 画面设置
	Stage3D.set_mode("off", false)
	check(not Title3D.live_ok(), "选了 2D，标题页不该开 3D")
	Stage3D.set_mode("auto", false)
	Title3D.forget_slow()
	check(Title3D.live_ok(), "自动模式默认开 3D")
	var gave := [false]
	t3.gave_up.connect(func(): gave[0] = true)
	t3._watching = true
	for i in 120:
		t3._watch(0.016)
	check(not gave[0] and Title3D.live_ok(), "60 帧不该退回静帧")
	t3._watching = true
	t3._watch_t = 0.0
	t3._watch_sum = 0.0
	t3._watch_n = 0
	for i in 120:
		t3._watch(0.08)
	check(gave[0] and not Title3D.live_ok(), "12 帧该退回静帧并记下来")
	Stage3D.set_mode("on", false)
	check(Title3D.live_ok(), "选了实时 3D，再卡也开")
	Stage3D.set_mode("auto", false)
	Title3D.forget_slow()
	check(Title3D.live_ok(), "菜单里再选一次自动该重试")
	t3.free()
	# 标题页藏起来（点「先逛逛」进了街，标题页只是 visible = false）：活的 3D 要拆掉，不能在后台接着画；再露出来重新搭
	Stage3D.set_mode("on", false)
	var holder := Control.new()
	root.add_child(holder)
	var art := TitleArt.new()
	holder.add_child(art)
	await process_frame
	check(art.live == null, "标题页该先画出一帧再搭 3D（点下去那一下别卡在旧页面上）")
	for i in 4:
		await process_frame
	check(art.live != null, "标题页该搭起活的 3D")
	holder.visible = false
	await process_frame
	check(art.live == null, "标题页藏起来以后活的 3D 该拆掉")
	holder.visible = true
	for i in 5:
		await process_frame
	check(art.live != null, "标题页再露出来该重新搭活的 3D")
	# 3D 要等开场的淡入走完才化开（不然没盖住的那几成会一下跳成 3D）
	check(art._live_a == 0.0 or art._t >= art.INTRO, "开场淡入还没走完，3D 就化开了")
	# 标题页上从菜单改画面（system_menu._set_video：先 set_mode，再 forget_slow）：
	# 改成 2D → 化回静帧、拆掉；改回自动 → 重新搭；选实时 3D → 不再量卡不卡
	Stage3D.set_mode("off", false)
	Title3D.forget_slow()
	for i in 40:
		art._process(0.05)
	await process_frame
	check(art.live == null, "标题页上改成 2D，活的 3D 该化回静帧、拆掉")
	Stage3D.set_mode("auto", false)
	Title3D.forget_slow()
	for i in 5:
		await process_frame
	check(art.live != null, "标题页上改回自动，该重新搭 3D")
	Stage3D.set_mode("on", false)
	Title3D.forget_slow()
	for i in 2:
		await process_frame
	check(art.live != null and not art.live._watching, "标题页上选了实时 3D，不该再量卡不卡（量完会记成太卡、退回静帧）")
	# 静帧的推拉不跳：一帧最多挪 K_EASE × 0.05
	var k0: float = art._k
	art._process(0.05)
	check(absf(art._k - k0) <= art.K_EASE * 0.05 + 0.0001, "静帧推拉一帧跳了 %.3f" % absf(art._k - k0))
	holder.queue_free()
	await process_frame
	# 整条路走一遍：main 的标题页 →「先逛逛河畔里」进街（标题页只是藏起来）：场景里不能还有活着的 Title3D；回标题再搭起来
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 3:
		await process_frame
	main._show_title()
	for i in 5:
		await process_frame
	check(_count_title3d(root) == 1, "main 的标题页该有一个活的 3D，有 %d 个" % _count_title3d(root))
	main._start_preview()
	for i in 4:
		await process_frame
	check(main.world != null, "先逛逛没进街")
	check(_count_title3d(root) == 0, "进了街，标题页的 3D 还活着：%d 个" % _count_title3d(root))
	main._show_title()
	for i in 5:
		await process_frame
	check(_count_title3d(root) == 1, "回标题该重新搭活的 3D，有 %d 个" % _count_title3d(root))
	main.queue_free()
	await process_frame
	Stage3D.set_mode("auto")
	if fails == 0:
		print("✓ unit_title3d：楼顶两个人坐在墙头、镜头推拉朝河、太卡退回静帧和画面设置、标题页藏起来就拆掉 3D、标题页上改画面马上生效、进街不留 3D")
	quit(1 if fails > 0 else 0)
