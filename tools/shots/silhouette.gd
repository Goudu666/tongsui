extends SceneTree
## 涂黑了还认不认得出是谁：每个人平常怎么站就怎么拍，涂黑，缩到一样高、头对齐，两两算重合（重叠的面积除以合起来的面积，1 是一样）。
## 站姿、发型、随身的东西改完都用它量一遍，最像的一对要压到 0.65 以下。
##   xvfb-run -a godot --path client --rendering-driver opengl3 -s res://../tools/shots/silhouette.gd -- --out=/tmp/sil \
##     [--who=qing:teen,qing:young] [--season=rich] [--stands]（每种站法都拍，不光是平常那一种） [--inside]（在屋里，不带随身的东西）
##     [--head=0]（只看头：连头发带脖子，照头半径缩到一样大、头心对齐，孩子头大、大人头小都不算数。数字是转过去几度：正面 0，三分侧 35，侧面 90。
##                 几个头得靠发型分开，最像的一对要压到 0.75 以下。要和 --inside 一起用，不然背着的琴盒也算进头里）
## 人站着也在喘气、晃，差一口气重合就差两三个点。所以每人按固定的 --samples=8 个时刻各拍一张，报平均和最像的那一下；只拍一张的数不能拿来比前后
const Figure := preload("res://scripts/world3d/figure3d.gd")
const W := 520
const H := 600
const HEAD := [2.2, 2.4, 1.2]      # 只看头的时候框多大（头半径）：头心往两边、往上、往下
var opt := {"out": "/tmp/sil", "who": "", "season": "", "samples": "8"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1] if kv.size() > 1 else true
	DirAccess.make_dir_recursive_absolute(opt.out)
	_run()


func _run() -> void:
	await process_frame
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 1, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.4, 0.4, 0.4)
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var cam := Camera3D.new()
	cam.fov = 14.0
	vp.add_child(cam)
	cam.make_current()
	var who: Array = []
	if opt.who == "":
		for st: String in ["childhood", "teen", "young", "middle", "old"]:
			for r: String in ["qing", "mei"]:
				who.append([r, st])
	else:
		for w: String in str(opt.who).split(","):
			who.append(Array(w.split(":")))
	var names: Array = []
	var masks: Array = []
	for w: Array in who:
		var stands: Array = [""]
		if opt.has("stands"):
			stands.append_array(preload("res://scripts/world3d/stands3d.gd").OF.get("%s_%s" % w, []))
		for s: String in stands:
			var shots: Array = []
			for n in int(opt.samples):
				var f := Figure.new()
				vp.add_child(f)
				f.build(w[0], w[1], {"season": str(opt.season)})
				f._seed = 0.1 + 0.785 * n + 1.3 * names.size()      # 不照实例编号给，每回跑都一样
				f.set_process(false)
				f.dir = 1 if w[0] == "qing" else -1
				f._blink_t = 99.0
				f.air = {"inside": opt.has("inside")}
				f.animate(0.01)
				f._actor().deck.stand = s
				f._actor().deck.only("")
				for i in 45 + 9 * n:
					f.animate(1.0 / 30.0)
				var span: float = f.height * 1.25
				cam.look_at_from_position(Vector3(0, f.height * 0.62, span * 0.5 / tan(deg_to_rad(7.0))), Vector3(0, f.height * 0.52, 0))
				var o := Vector3.ZERO
				if opt.has("head"):
					f.rotation_degrees.y = float(str(opt.head))
					o = (f.j.root as Node3D).global_transform * (f._on_head(Vector3.ZERO) as Vector3)
					cam.look_at_from_position(o + Vector3(0, 0, 2.6 * float(f._spec.hr) / tan(deg_to_rad(7.0))), o)
				for i in 2:
					await process_frame
				await RenderingServer.frame_post_draw
				var im := vp.get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				if opt.has("head"):
					shots.append(_head(im))
				else:
					shots.append(_mask(im, cam.unproject_position((f.j.head as Node3D).global_position + Vector3(0, 0.08, 0)).x))
				f.free()
			names.append(("%s_%s %s" % [w[0], w[1], s]).strip_edges())
			masks.append(shots)
	_sheet(masks.map(func(m: Array) -> PackedByteArray: return m[0]))
	var worst: Array = []
	for i in masks.size():
		for k in range(i + 1, masks.size()):
			if names[i].get_slice(" ", 0) != names[k].get_slice(" ", 0):
				var sum := 0.0
				var top := 0.0
				for n in masks[i].size():
					var v := _iou(masks[i][n], masks[k][n])
					sum += v
					top = maxf(top, v)
				worst.append([sum / masks[i].size(), top, names[i], names[k]])
	var line := 0.75 if opt.has("head") else 0.65
	worst.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for p: Array in worst.slice(0, 16):
		print("%.3f（最像的一下 %.2f）  %s ~ %s" % p)
	print("最像的一对平均 %.3f，过 %.2f 的有 %d 对，一共 %d 对" % [worst[0][0], line, worst.filter(func(p: Array) -> bool: return p[0] > line).size(), worst.size()])
	quit()


## 抠出人来，缩到 300 高，头这根骨头对齐（按轮廓对的话，背后探出来的琴头会把头挤偏，显得比真的不像）。返回 260×300 的 0 / 1
func _mask(im: Image, cx: float) -> PackedByteArray:
	var d := im.get_data()
	var x0 := W
	var x1 := 0
	var y0 := H
	var y1 := 0
	var on := PackedByteArray()
	on.resize(W * H)
	for y in H:
		for x in W:
			var o := (y * W + x) * 3
			if d[o + 1] > 200 and d[o] < 60 and d[o + 2] < 60:
				continue
			on[y * W + x] = 1
			x0 = mini(x0, x)
			x1 = maxi(x1, x)
			y0 = mini(y0, y)
			y1 = maxi(y1, y)
	var k := float(y1 - y0 + 1) / 300.0
	var out := PackedByteArray()
	out.resize(260 * 300)
	for y in 300:
		for x in 260:
			var sx := int(cx + (x - 130) * k)
			var sy := y0 + int(y * k)
			if sx >= 0 and sx < W and sy < H:
				out[y * 260 + x] = on[sy * W + sx]
	return out


## 只看头：镜头已经对着头心、照头半径定了远近（600 高是 5.2 个头半径），框出来缩到 260 宽就行
func _head(im: Image) -> PackedByteArray:
	var d := im.get_data()
	var one := H / 5.2
	var k: float = 2.0 * HEAD[0] * one / 260.0
	var out := PackedByteArray()
	out.resize(260 * 300)
	for y in mini(300, int((HEAD[1] + HEAD[2]) * one / k)):
		for x in 260:
			var o := (int(H / 2.0 - HEAD[1] * one + y * k) * W + int(W / 2.0 + (x - 130) * k)) * 3
			out[y * 260 + x] = 0 if d[o + 1] > 200 and d[o] < 60 and d[o + 2] < 60 else 1
	return out


func _iou(a: PackedByteArray, b: PackedByteArray) -> float:
	var both := 0
	var any := 0
	for i in a.size():
		both += a[i] & b[i]
		any += a[i] | b[i]
	return float(both) / any


func _sheet(masks: Array) -> void:
	var cols := 10
	var rows := ceili(masks.size() / float(cols))
	var im := Image.create(260 * cols, 310 * rows, false, Image.FORMAT_L8)
	im.fill(Color.WHITE)
	for i in masks.size():
		var m: PackedByteArray = masks[i].duplicate()
		for k in m.size():
			m[k] = 20 if m[k] else 255
		im.blit_rect(Image.create_from_data(260, 300, false, Image.FORMAT_L8, m), Rect2i(0, 0, 260, 300), Vector2i(i % cols * 260, i / cols * 310))
	im.save_png(str(opt.out).path_join("sil.png"))
