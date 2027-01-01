extends SceneTree
## 街坊从四面看（docs/MOTION.md「街坊」）：town_folk.gd 名单里的每一位，在他自己的地方，绕着拍；或者一位演几秒，拍成一条。
##   xvfb-run godot --path client --rendering-driver opengl3 --fixed-fps 30 -s ../tools/shots/street_folk.gd -- --out=/tmp/folk
##     --who=0,3,7   第几位，默认都拍          --yaw=180,35   从他的哪边看（0 正脸，180 背后）
##     --n=8 --gap=0.5  一位拍几张、隔几秒      --come=1       主角从他正前头走过来，到跟前停一停再走
##     --far=2.1     镜头离多远                --area=yangfang  哪一块，默认河畔里
##     --big=2       一格放大几倍            --era=now      换成现在的人          --season=winter
const Air := preload("res://scripts/town3d/town_air3d.gd")
const Town := preload("res://scripts/town3d/town3d.gd")
const Folk := preload("res://scripts/town3d/town_folk.gd")
const Free := preload("res://scripts/walk/free_figure.gd")
var CELL := Vector2i(300, 400)


func _initialize() -> void:
	_run()


func _arg(k: String, d: String) -> String:
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--%s=" % k):
			return s.get_slice("=", 1)
	return d


func _run() -> void:
	await process_frame
	CELL *= int(_arg("big", "1"))
	RenderingServer.render_loop_enabled = false      # 等的时候不画，配 --fixed-fps
	root.size = CELL
	var air := Air.new()
	root.add_child(air)
	air.size_to(CELL)
	var town := Town.new()
	town.area = _arg("area", "hepan")
	air.world.add_child(town)
	town.build_town("summer")
	air.town = town
	var crowd := Folk.new()
	air.world.add_child(crowd)
	crowd.settle(_arg("season", "summer"), town.area, _arg("era", "old"))
	air.figures = crowd.people
	air.clock(float(_arg("at", "600")))
	var who: Array = range(crowd.people.size()) if _arg("who", "") == "" else Array(_arg("who", "").split(",")).map(func(s: String) -> int: return int(s))
	var yaws := Array(_arg("yaw", "180,40").split(",")).map(func(s: String) -> float: return deg_to_rad(float(s)))
	var n := int(_arg("n", "1"))
	var gap := float(_arg("gap", "0.5"))
	var far := float(_arg("far", "2.1"))
	var come := _arg("come", "") != ""
	var me: Node3D = null
	if come:
		me = Free.new()
		air.world.add_child(me)
		me.build("mei", "young", {})
		me.set_process(false)
		me.scale = Vector3.ONE * 1.3
		air.figures.append(me)
		me.sunlit(air.skin)
	DirAccess.make_dir_recursive_absolute(_arg("out", "/tmp/folk"))
	for i: int in who:
		var f: Node3D = crowd.people[i]
		var tall := float(f.height) * f.scale.x
		var head := f.position + Vector3.UP * tall * (0.56 if f.place.has("seat") else 0.62)
		var t := 0.0
		for q in int(3.0 * 30.0):
			_step(crowd, f, me, -1.0)
		var sheet := Image.create(CELL.x * n, CELL.y * yaws.size(), false, Image.FORMAT_RGB8)
		for k in n:
			for y in yaws.size():
				var base: float = f.rotation.y + float(f._yaw)
				var dir := Vector3(sin(base + yaws[y]), 0.0, cos(base + yaws[y]))
				air.cam.fov = 46.0
				air.cam.look_at_from_position(head + dir * far * tall / 1.9 + Vector3.UP * 0.25, head, Vector3.UP)
				air.look(f.position, -dir)
				RenderingServer.render_loop_enabled = true
				for w in 3:
					await process_frame
				await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(im, Rect2i(Vector2i.ZERO, CELL), Vector2i(k * CELL.x, y * CELL.y))
				RenderingServer.render_loop_enabled = false
			for q in int(gap * 30.0):
				_step(crowd, f, me, t)
				t += 1.0 / 30.0
		sheet.save_png("%s/%02d_%s.png" % [_arg("out", "/tmp/folk"), i, Folk.who(town.area)[i][0]])
		print("FOLK ", i, " ", Folk.who(town.area)[i][0], " ", f.loop)
	quit()


## 主角从他左前方六米走过来，一米三跟前站两秒，再从右边走开
func _step(crowd: Node3D, f: Node3D, me: Node3D, t: float) -> void:
	var dt := 1.0 / 30.0
	var at := f.position + Vector3(0, 0, 12.0)
	if me != null:
		var face := f.rotation.y
		var fore := Vector3(sin(face), 0.0, cos(face))
		var left := Vector3(fore.z, 0.0, -fore.x)
		var go := clampf(t, 0.0, 3.4) * 1.4
		at = f.position + fore * 1.25 + left * (4.8 - go)
		if t > 5.4:
			at -= left * (t - 5.4) * 1.4
		var moving := t > 0.0 and t < 3.4 or t > 5.4
		me.visible = t >= 0.0
		me.walking = moving
		me.face = atan2(-left.x, -left.z) if moving else face + PI
		me.speed = 1.4 / 1.3 if moving else 0.0
		me.position = at
		me.animate(dt)
	crowd.walk_to(dt, at)
	f.visible = true
