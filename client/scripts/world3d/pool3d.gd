extends RefCounted
## 下水、游泳、上岸：人在哪、穿哪身、镜头抬多高（stage3d.gd 每帧叫 tick）。姿势在 swim3d.gd，水面在 wake3d.gd。
## 2D 那边人一直站在岸上的点位，只挪 3D 小人，联机、存档不受影响。
##   run 跑到水边 → leap 蹦进去 → （水花盖着，换成泳衣）→ in 冒头、踩水、来回游；不游了从水边走回来，衣服也换回来。
## 冬天结了冰、下着雨、天上打着伞、没有水的图：不下水，swim3d.gd 在岸上练划水。

const Swim := preload("res://scripts/world3d/swim3d.gd")
const Wake := preload("res://scripts/world3d/wake3d.gd")
const RUN := 3.1              ## 往水边跑多快（米每秒）
const LEAP := 0.95            ## 蹦进去用几秒
const LANE := 2.3            ## 两个人并排，两条道隔多远
const CHAT := 0.62            ## 歇着的时候两个人各往当中凑，离正当中多远

var stage: Node
var _who := {}                ## role -> {st, t, z, wake, x}
var _crane := 0.0             ## 镜头推过去几成
var _pan := 0.0               ## 镜头跟着游的人横着挪多少（米）


func _init(p_stage: Node) -> void:
	stage = p_stage


## 换图、换岁数：水里的人都不算数了
func clear() -> void:
	for r: String in _who:
		_drop_wake(r)
	_who.clear()
	_crane = 0.0
	_pan = 0.0


## 身上这会儿该是泳衣
func suited(r: String) -> bool:
	return _who.has(r) and _who[r].st == "in"


func swimming(r: String) -> bool:
	return _who.has(r) and _who[r].st != "run"


## 镜头这会儿往前推多少、多抬几米、多退几米：[取景的那一面挪多远, 抬, 退]。人游在离岸好几米的地方，河面还在栏杆外头两米多底下，
## 不跟过去只看得见两个小脑袋。平时取景对的是走路那条线（Z = 0），下了水就对着他游的那条道，水里的人和站在街上一样大。
## 只在自己下水的时候跟；点位的牌子还在岸上，这会儿不画（world_view.gd）
func reach() -> Array:
	var site: Dictionary = Swim.SITES.get(stage.scene_id, {})
	if site.is_empty() or _crane <= 0.0:
		return [Vector3.ZERO, 0.0, 0.0]
	var k := smoothstep(0.0, 1.0, _crane)
	return [Vector3(_pan, float(site.y) - float(site.low), float(site.lane) - 0.5) * k, float(site.lift) * k, float(site.dist) * k]


func away() -> bool:
	return _crane > 0.0


func watch(delta: float, mine: String) -> void:
	_crane = move_toward(_crane, 1.0 if _who.has(mine) else 0.0, delta / 1.5)
	var want := 0.0
	if swimming(mine) and stage.world.actors.has(mine) and _who[mine].has("at"):
		want = 0.75 * (float((_who[mine].at as Vector3).x) - stage.world.actors[mine].position.x / 100.0)
	_pan = lerpf(_pan, want, 1.0 - exp(-delta * 1.3))


func tick(r: String, a: Node2D, f: Node3D, delta: float, free: bool) -> void:
	var site: Dictionary = Swim.SITES.get(stage.scene_id, {})
	var on: bool = free and not site.is_empty() and f.live == "swim" and a.visible and not a.walking and not a.asleep and stage.snow_cover() < 0.3 and stage.weather != "rain" \
		and not f.umbrella and f.umbrella_side == 0 and absf(f.position.y) < 0.2
	if not on:
		if _who.has(r):
			_leave(r, f, site)
		elif f.live == "swim":
			f._everyday().pool().spot = {}
		return
	if not _who.has(r):
		# 一进来他就已经在水里了（刚到这张图、刚连上）：不用再跑一遍
		_who[r] = {"st": "run", "t": 0.0, "z": f.position.z, "x": f.position.x, "wake": null}
		if delta <= 0.0 or stage.fresh() :
			_dive(r, f, site)
			return
		ResourceLoader.load_threaded_request("res://art3d/humans/%s_%s_swim_wear.glb" % [r, f.stage])
	var me: Dictionary = _who[r]
	me.t += delta
	match str(me.st):
		"run":
			me.z = move_toward(float(me.z), float(site.edge), delta * RUN * clampf(float(me.t) * 2.5, 0.2, 1.0))
			f.position.z = me.z
			f.walking = true
			f.heading = PI
			f.speed = RUN / float(f.scale.x)
			f.phase = fmod(f.phase + RUN * delta / f.scale.x / f._stride_len(), 1.0)
			if absf(float(me.z) - float(site.edge)) < 0.01:
				if stage.scene_id == "river" and f.stage in ["childhood", "old"]:
					_dive(r, f, site)        # 翻栏杆不是老人孩子干的事：到了栏杆跟前就接着水里的
				else:
					me.st = "leap"
					me.t = 0.0
		"leap":
			var u := clampf(float(me.t) / LEAP, 0.0, 1.0)
			f.position.z = lerpf(site.edge, site.land, u)
			var top := maxf(float(site.hop), 0.0)
			# 起跳高 top 米，落到水面底下一点：抛物线两头钉死
			var end: float = float(site.y) - 0.5 * f.height
			var rise := 2.0 * (top + sqrt(top * (top - end)))
			f.position.y = rise * u + (end - rise) * u * u
			f._everyday().pool().spot = {"st": "leap", "u": u}
			if u >= 1.0:
				_dive(r, f, site)
		"in":
			_swim(r, a, f, delta, site)


## 落水：换成泳衣（这一身下一帧搭好），溅起来
func _dive(r: String, f: Node3D, site: Dictionary) -> void:
	var me: Dictionary = _who[r]
	me.st = "in"
	me.t = 0.0
	me.wake = Wake.new()
	stage.root3d.add_child(me.wake)
	me.at = Vector3(f.position.x, site.y, site.land)
	me.wake.position = me.at
	me.wake.splash(me.at, 1.5)
	me.wake.tick(0.0, me.at, 0.0, f.height * f.scale.x, 0.0, 0.0, stage.night)
	stage.redress(r)


func _swim(r: String, a: Node2D, f: Node3D, delta: float, site: Dictionary) -> void:
	var me: Dictionary = _who[r]
	var pool: Swim = f._everyday().pool()
	var other := "mei" if r == "qing" else "qing"
	var two: bool = _who.has(other) and _who[other].st == "in" and stage.figures.has(other)
	var lead: bool = not two or r == "qing"
	var near: bool = not two or r == stage.world.my_role
	var wide := float(stage.world.scene.get("width", 0.0)) / 100.0
	var mid := a.position.x / 100.0
	if two:
		mid = (mid + stage.world.actors[other].position.x / 100.0) * 0.5
	var half: float = site.half
	mid = clampf(mid, half + 0.8, maxf(wide - half - 0.8, half + 0.8))
	var o: Node3D = stage.figures.get(other)
	pool.spot = {"st": "in", "pal": null if lead or o == null else o._everyday().pool(), "two": two}
	var side := 1.0
	if two:
		side = signf(a.position.x - stage.world.actors[other].position.x)
		if side == 0.0:
			side = -1.0 if r == "qing" else 1.0
		pool.spot.face = -side * 1.05
	var off := pool.step(delta, half)
	var want := Vector3(mid, site.y, float(site.lane) - (0.0 if near else LANE)) + off
	if two:                  # 一里一外错开一点，靠里那个不叫挨着镜头的整个挡住
		want.x += side * (0.62 if pool.stroke() == "wade" else 0.52)
	if pool.rest > 0.0 or pool.stroke() in Swim.STILL:
		want = Vector3(mid + (side * CHAT if two else 0.0), site.y, float(site.lane) - (0.0 if near else 0.30))
	# 蹦进去先在水底下潜一段，冒头的时候已经在自己那条道边上了
	if pool.wet < 0.5:
		f.walking = false
		f.position = me.at
		me.wake.tick(delta, me.at, 0.0, f.height * f.scale.x, 0.0, 0.0, stage.night)
		return
	if not me.has("up"):
		me.up = true
		me.at = Vector3(want.x, site.y, want.z + 0.6)
	# 人往该在的地方去，一秒最多这么多：换着游、另一个人刚下水的时候不闪过去
	me.at = (me.at as Vector3).move_toward(want, delta * maxf(1.4, pool.speed * 1.5 + 0.5)) if delta > 0.0 else want
	f.walking = false
	f.position = me.at
	var travel := pool.yaw - (PI if pool.stroke() == "back" and pool.go > 0.5 else 0.0)
	var k: float = f.scale.x
	me.wake.tick(delta, me.at, travel, f.height * k * 0.95, pool.go if pool.stroke() != "wade" else 0.0, pool.speed * pool.go, stage.night)
	var turn := Basis(Vector3.UP, pool.yaw)
	for one: Array in pool.splashes:
		var at: Vector3 = (one[0] as Vector3) * f.height * k
		me.wake.splash((me.at as Vector3) + turn * at, one[1], turn * Vector3(0, 0, 1) if one.size() > 2 else Vector3.ZERO)
	pool.splashes.clear()


## 上岸：从水边走回来
func _leave(r: String, f: Node3D, site: Dictionary) -> void:
	var me: Dictionary = _who[r]
	var was: String = me.st
	_drop_wake(r)
	_who.erase(r)
	if site.is_empty():
		if was == "in":
			stage.redress(r)
		return
	stage.come_back(r, Vector3(0.0, 0.0, (float(me.z) if was == "run" else float(site.edge)) - f.position.z))
	if was == "in":
		stage.redress(r)
	elif was == "leap":
		f._everyday().pool().spot = {}


func _drop_wake(r: String) -> void:
	var w: Variant = _who[r].wake
	if w != null and is_instance_valid(w):
		(w as Node).queue_free()
	_who[r].wake = null


## 名字牌、「游泳中」跟着水里的脑袋走：人不在走路那条线上了，先看他在屏幕上哪儿，再折回 2D。回 [横着挪, 竖着挪, 人矮了多少]（世界像素）
func tag(r: String, a: Node2D, f: Node3D, tall: float) -> Array:
	if not swimming(r) and not away():
		a.ashore = false
		return [f.position.x * 100.0 - a.position.x, 0.0, 0.0]
	a.ashore = false
	var cam: Camera3D = stage.cam
	var c2: Camera2D = stage.world.camera
	var view: Vector2 = stage.world.get_viewport_rect().size / c2.zoom
	var from: Vector2 = c2.get_screen_center_position()
	var size := Vector2(stage.vp.size)
	var flat := func(at: Vector3) -> Vector2: return from + (cam.unproject_position(at) / size - Vector2(0.5, 0.5)) * view
	if cam.position.z - f.position.z < 0.6:      # 镜头越过他跟到水里去了，画面里没有这个人
		a.ashore = true
		return [0.0, 0.0, 0.0]
	var spot: Vector3 = f.position
	if suited(r):      # 趴着的时候脑袋在胯前头一大截，牌子跟着脑袋；两个人一前一后，靠里那个的再抬高一点，不叠着
		var pool: Swim = f._everyday().pool()
		spot += Basis(Vector3.UP, pool.yaw) * Vector3(0, 0, 0.30 * f.height * f.scale.x * pool.go * (-1.0 if pool.stroke() == "back" else 1.0))
	var foot: Vector2 = flat.call(spot)
	var head: float = foot.y - (flat.call(spot + Vector3(0.0, (0.40 if swimming(r) else 1.0) * f.height * f.scale.x, 0.0)) as Vector2).y
	var far: bool = r != stage.world.my_role and _who.size() > 1 and suited(r)
	var go: float = f._everyday().pool().go if far else 0.0
	var hi := lerpf(40.0, 96.0, go) if far else 0.0
	# 靠里那个游起来，脚下的名字牌正好落在靠外那个的脸上：挪到自己头顶上去
	var up := go * (head + 30.0)
	return [foot.x - a.position.x, foot.y - head - hi - (a.position.y - tall), tall - head - hi + up]
