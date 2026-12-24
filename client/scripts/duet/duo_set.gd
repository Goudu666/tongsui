extends "res://scripts/world3d/title3d.gd"
## 双人戏背后的实景：照标题页那一套（一张 3D 图、几个人、一个机位）搭，人的朝向、眼神由台子随时改。
## 台子盖住满屏的时候街上那份 3D 是停着的（duo_ui.gd 的 _nap），所以同一时间还是只画一份。
##   var set := DuoSet.new(); set.shot = {...}; add_child(set)
##   figs 里一个人：{role, stage, look（街坊的长相）, at, yaw, loop, place}，搭好以后是 set.who[名字]（name 不写就用 role）
## 设备太慢、画面设成平面的：ok() 是假，台子自己画平的。

const Critters := preload("res://scripts/world3d/critters3d.gd")

static var slow := false       ## 这一回开着游戏量出来太卡：往后几场都画平的

var who := {}                  ## 名字 -> Person
var shake := 0.0
var close_on: Variant = null   ## 镜头推向谁（世界里的一点），空着就回到原来的机位
var close_k := 0.0
var _close_at := Vector3.ZERO


static func ok() -> bool:
	return not slow and DisplayServer.get_name() != "headless" and Stage3D.want_3d()


## 用得着的人先在后台读着，读齐了才搭（读一个人要几十毫秒，别卡在开场上）
static func ready_figs(figs: Array) -> bool:
	var all := true
	for fd: Dictionary in figs:
		var lk: Dictionary = fd.get("look", {})
		all = Stage3D.Figure.warm(str(lk.get("model", "%s_%s" % [fd.role, fd.stage])), str(lk.get("season", fd.get("season", "")))) and all
	return all


func _build_set() -> void:
	var figs_todo: Array = shot.get("figs", [])
	shot = shot.duplicate()
	shot.figs = []
	super._build_set()
	for n in set3d.find_children("*", "", true, false):  # 镜头贴得近，飞虫、鸽子会糊在脸上
		if n is Critters:
			n.queue_free()
	if shot.has("extra"):  # 这一场自己带的东西（课桌、车筐）：往批次里加
		set3d._begin()
		(shot.extra as Callable).call(set3d)
		set3d._commit(set3d)
	for fd: Dictionary in figs_todo:
		var f := Person.new()
		root3d.add_child(f)
		f.scale = Vector3.ONE * float(fd.get("scale", Stage3D.FIG_SCALE))
		var lk: Dictionary = fd.get("look", {})
		if lk.is_empty():
			lk = {"season": str(fd.get("season", ""))}
		f.build(str(fd.role), str(fd.stage), lk)
		f.position = fd.at
		f.aim = float(fd.get("yaw", 0.0))
		f.rotation.y = f.aim
		f.place = fd.get("place", {})
		f.loop = str(fd.get("loop", ""))
		f.loop_t = float(fd.get("phase", 0.0))
		f.head_to = fd.get("head", Vector3.ZERO)
		figs.append(f)
		who[str(fd.get("name", fd.role))] = f


func _place_camera(u: float) -> void:
	super._place_camera(u)
	var dt := get_process_delta_time()
	close_k = move_toward(close_k, 1.0 if close_on != null else 0.0, dt * (4.5 if close_on != null else 1.6))
	if close_on is Vector3:
		_close_at = close_on
	if close_k > 0.0:
		var k := smoothstep(0.0, 1.0, close_k)
		cam.fov *= 1.0 - 0.3 * k
		cam.basis = cam.basis.slerp(Basis.looking_at(_close_at - cam.position), k * 0.6)
	if shake > 0.0:
		cam.rotate_object_local(Vector3.RIGHT, sin(t * 83.0) * 0.012 * shake)
		cam.rotate_object_local(Vector3.UP, cos(t * 71.0) * 0.012 * shake)
		shake = maxf(0.0, shake - dt * 2.4)


## 量慢不慢和标题页一个法子，记在自己这儿：标题页那张图轻重不一样，互相不算数
func _watch(delta: float) -> void:
	if not _watching:
		return
	_watch_t += delta
	if _watch_t < WATCH_SKIP:
		return
	_watch_sum += delta
	_watch_n += 1
	if _watch_t < WATCH_SKIP + WATCH_LEN:
		return
	_watching = false
	if _watch_sum / maxf(1.0, float(_watch_n)) * 1000.0 > SLOW_MS:
		slow = true
		gave_up.emit()


## 一个世界里的点在屏幕上哪儿（台子上的字、手印要贴着人画）
func on_screen(at: Vector3) -> Vector2:
	var p := cam.unproject_position(at)
	return p * size / Vector2(vp.size)


## 台子上的人：身子朝哪由台子说了算（街上的人是侧着站的，这儿不用），头再往 head_to 偏
class Person extends "res://scripts/world3d/figure3d.gd":
	var aim := 0.0                 ## 身子朝哪（弧度，0 = 对着镜头 +Z）
	var turn_speed := 7.0
	var head_to := Vector3.ZERO    ## 脖子：[低头, 往左, 歪]
	var feel := {}                 ## 脸上：smile / open / brow_up / brow_knit……盖在动作的上头
	var gaze: Variant = null       ## 眼睛往哪儿看（-1~1）
	var pose_fn: Callable          ## 整个身子由台子摆（骑车、坐后座）：func(人, 姿势字典)，在原来的姿势上改
	var hand_to: Variant = null    ## 一只手伸到世界里的哪一点；空着就照动作来
	var hand_side := 1.0           ## 哪只手：1 左 -1 右
	var hand_w := 0.0              ## 伸出去几成（0 照动作甩着，1 全照 hand_to）
	var hand_grip := "relax"
	var _head := Vector3.ZERO

	func _process(delta: float) -> void:
		rotation.y = lerp_angle(rotation.y, aim, 1.0 - exp(-turn_speed * delta))
		_head = _head.lerp(head_to, 1.0 - exp(-8.0 * delta))
		super._process(delta)

	func _target_pose() -> Dictionary:
		var p := super._target_pose()
		p.yaw = 0.0
		p.neck = (p.get("neck", Vector3.ZERO) as Vector3) + _head
		if pose_fn.is_valid():
			pose_fn.call(self, p)
		for k: String in feel:
			p[k] = feel[k]
		if gaze is Vector2:
			p.look = gaze
		if hand_to is Vector3 and hand_w > 0.01:
			var at: Vector3 = (j.root as Node3D).global_transform.affine_inverse() * (hand_to as Vector3)
			_hand(p, hand_side, at, Vector3(hand_side * 0.16, -1.0, 0.16), Vector3(-hand_side, 0.0, 0.2), Vector3(hand_side * 0.6, 0.1, -1.0), "palm", hand_grip, hand_w)
		return p
