extends Node
## 剧情镜头：要紧的时候把镜头从「平视、对着墙」切出去，拍两三个镜头，再还给玩家。
## 镜头怎么摆在 shots3d.gd 的镜头表里；这里管什么时候拍、拍哪几个、切在哪一拍上、两个人站哪儿、演什么。
##
## 三种用法：
##   note(什么事)   大事过后来几个镜头：拉上钩、想到一块儿、错过、考上了（PLANS）。照音乐的小节切
##   drama_*        重场戏（ui/drama_ui.gd）一句一句地演，一句一个镜头（cine_plan.gd 排的分镜）。玩家点一下走一句
##   arrive()       头一回到一个地方，先给一个大全景
##
## 规矩：
##   人一迈步、点一下地，镜头立刻还回去，不抢操作。
##   只有这台机器上的画面变，不走服务器、不进存档；两个人联机各看各的。
##   镜头永远在布景敞着的那一面（z > 0），不越轴：谁在左谁在右，切来切去不变。
##   一个镜头里只有一种慢慢的动（推、拉、绕），没有晃、没有甩；菜单里能整个关掉（on）。

const Shots := preload("res://scripts/world3d/shots3d.gd")
const Rig := preload("res://scripts/world3d/photo_rig3d.gd")
const Plan := preload("res://scripts/world3d/cine_plan.gd")
const CFG := "user://video.cfg"

## 一小节几秒：没有音乐的时候照这一章该有的速度走（study/mood-map.md）
const BAR := {"childhood": 2.07, "teen": 1.82, "young": 2.22, "middle": 2.86, "old": 3.64}
const BACK := 0.55               ## 还镜头用多久
const RIM := 0.42                ## 轮廓光最多多亮。平时那么亮是给小小的人勾边的；凑近了拍，黑头发会照成一头白发
const REST := 40.0               ## 两回之间至少隔多久（秒）。镜头多了就不值钱了；big 的不受这个管

## 大事过后拍什么：[镜头, 几小节, 对着谁（me / ta，两个人的不用写）, 临时改几个数]。hold 是两个人那一出演到第几秒停住，等镜头拍完再松手；soft 是界面留着、不加黑边，边看边能点；big 是一辈子没几回的，不管隔没隔够
const PLANS := {
	"pinky": {"big": true, "hold": 4.0, "cuts": [["low", 1.0], ["hands", 1.0], ["tight", 1.5]]},
	"warm": {"cuts": [["two", 1.0], ["close", 1.0, "ta"]]},
	"miss": {"cuts": [["close", 1.0, "me"], ["leave", 1.5]]},
	"win": {"big": true, "cuts": [["hero", 2.0, "me"]]},
	"relief": {"cuts": [["close", 1.5, "me"]]},
	"fail": {"big": true, "cuts": [["close", 1.0, "me"], ["alone", 1.5, "me"]]},
	"grief": {"big": true, "cuts": [["close", 1.0, "me"], ["empty", 1.5, "me"]]},
	"reunite": {"big": true, "cuts": [["over", 1.0, "ta"], ["over", 1.0, "me"], ["low", 1.5]]},
	"part": {"big": true, "cuts": [["two", 1.0], ["close", 1.0, "ta"], ["leave", 2.0]]},
	"talk": {"soft": true, "cuts": [["two", 2.0]]},
	"arrive": {"big": true, "cuts": [["wide", 1.5]]},
}

## 屋里的大全景：放低、正一点。站高了一拉开，看见的是剖开的屋顶和楼外头
const INSIDE := {"head": 58, "yaw": -12.0, "pitch": 0.5, "turn": 0.5, "put": [-0.14, -0.22]}

signal began(what: String)
signal ended(what: String)

static var on := true            ## 菜单里的开关
static var _read := false

var stage: CanvasLayer           ## stage3d.gd
var world: Node                  ## world_view.gd
var beat := Callable()           ## 现在放的歌：() -> {bar: 一小节几秒, left: 离下一小节头还有几秒}；没有就照 BAR
var name_now := ""               ## 正在拍哪一出；"" 没在拍
var hard := false                ## 这一出收掉界面、上下加黑边（重场戏自己有黑边，不算）
var shot := ""
var bars := 0.0                  ## 黑边合上几成（界面照它画）

var _cuts: Array = []
var _i := -1
var _t := 0.0                    ## 这个镜头切过来几秒了
var _left := 0.0                 ## 还有几秒换下一个；INF 等人叫
var _heads: Array = []           ## 切过来那一刻脑袋在哪、脸朝哪：镜头定在那儿，不跟着人点头
var _faces: Array = []
var _roles: Array = []
var _more := {}
var _ground := 0.0
var _now := {}                   ## 眼前这一份取景
var _back := -1.0                ## 正在还镜头：还到几成；-1 没在还
var _glass: Rig = null           ## 真景深（手机上不用）
var _since := 999.0
var _start := Vector2.ZERO
var _drama := false
var _play := {}                  ## 正演的这一出（cine_plan.gd）
var _part := ""
var _aside := ""         ## 念信的时候让出画面的那个人（"me" / "ta"）
var _moved := false              ## 换过景：演完要换回来
var _aired := false              ## 借过钟点
var _act := 0                    ## 派了几回戏：换一回神气加一，小人从头演
var home_at := Callable()        ## 自己家在哪张图、站第几米：() -> {scene, x}；ui/cine_ui.gd 给


func _init(p_stage: CanvasLayer) -> void:
	stage = p_stage
	name = "Director"
	process_priority = 90        # 在 stage3d（100）前头：它对镜头的时候这一帧的取景已经算好了


static func enabled() -> bool:
	if not _read:
		_read = true
		var cf := ConfigFile.new()
		if cf.load(CFG) == OK:
			on = bool(cf.get_value("video", "cine", true))
	return on


static func choose(v: bool) -> void:
	enabled()
	on = v
	var cf := ConfigFile.new()
	cf.load(CFG)
	cf.set_value("video", "cine", v)
	cf.save(CFG)


# ---------------------------------------------------------------- 叫得到的几样 ----

## 这会儿能不能拍：3D 开着、镜头没被别人（拍照）拿着、菜单里没关
func can() -> bool:
	return enabled() and world != null and stage.active() and (stage.lens == null or stage.lens == self) and stage.figures.has(world.my_role)


func rolling() -> bool:
	return name_now != ""


## 大事过后来几个镜头。拍了返回 true
func note(what: String) -> bool:
	if not PLANS.has(what) or not can() or rolling():
		return false
	var plan: Dictionary = PLANS[what]
	if not plan.get("big", false) and _since < REST:
		return false
	var me: Node2D = world.me()
	if me == null or me.walking or me.asleep:
		return false
	var cuts: Array = plan.cuts
	if not together():
		# TA 不在跟前：两个人的镜头拍不了，只拍自己
		cuts = cuts.filter(func(c: Array) -> bool: return c.size() > 2 and str(c[2]) == "me")
		if cuts.is_empty() and what == "arrive":
			cuts = plan.cuts
	if cuts.is_empty():
		return false
	_begin(what, not plan.get("soft", false))
	stage.duet_hold = float(plan.get("hold", INF))
	_cuts = cuts
	_next()
	return true


## 接过镜头、不自己往下换：重场戏（一句一个镜头，听 cut 的）和出图用
func hold(quiet := false) -> bool:
	if not can():
		return false
	if rolling():
		_end()
	_begin("hold" if quiet else "drama", false)
	_drama = true
	_left = INF
	return true


## 把镜头还回去。at_once 是当场（人动了、换图了），不然半秒多滑回去
func stop(at_once := false) -> void:
	if not rolling() or _back >= 0.0 and not at_once:
		return
	if at_once or _now.is_empty():
		_end()
	else:
		_back = 0.0
		_shut_glass()


## 两个人在一块儿：同一张图、同一层、隔不过四米半
func together() -> bool:
	var f := _pair()
	return f.size() == 2 and f[0].visible and f[1].visible and f[0].position.distance_to(f[1].position) < 4.5


# ---------------------------------------------------------------- 开拍、收工 ----

func _begin(what: String, bar: bool) -> void:
	name_now = what
	hard = bar
	_i = -1
	_back = -1.0
	_cuts = []
	_start = world.me().position
	stage.lens = self
	world.modulate.a = 0.0       # 2D 的名字、点位、气泡、雨丝是跟平时的镜头对齐的，镜头一换就错位
	if not stage.phone():
		_glass = Rig.new(stage)
		_glass.free = true
		stage.add_child(_glass)
	began.emit(what)


func _end() -> void:
	var was := name_now
	name_now = ""
	shot = ""
	hard = false
	_drama = false
	_back = -1.0
	_now = {}
	_since = 0.0
	_shut_glass()
	stage.duet_hold = INF
	if stage.lens == self:
		stage.lens = null
	_strike()
	if world != null:
		world.modulate.a = 1.0
	ended.emit(was)


func _shut_glass() -> void:
	if _glass != null and is_instance_valid(_glass):
		_glass.close()
	_glass = null


func _next() -> void:
	_i += 1
	if _i >= _cuts.size():
		stop()
		return
	var c: Array = _cuts[_i]
	cut(str(c[0]), str(c[2]) if c.size() > 2 else "", c[3] if c.size() > 3 else {})
	_left = _hold(float(c[1]))


## 这个镜头留几秒：照小节走，落在小节的头一拍上。头一刀跟着事情走，不等拍子，所以先补齐这一小节剩下的
func _hold(n: float) -> float:
	var b := _beat()
	return on_bar(n, float(b.bar), float(b.left)) if b.has("left") else n * float(b.bar)


## 离现在 n 小节左右的那个小节头，还有几秒。left 是离下一个小节头几秒
static func on_bar(n: float, bar: float, left: float) -> float:
	var got := left
	while got < (n - 0.5) * bar:
		got += bar
	return got


func _beat() -> Dictionary:
	var b: Variant = beat.call() if beat.is_valid() else null
	if b is Dictionary and float(b.get("bar", 0.0)) > 0.5:
		return b
	return {"bar": float(BAR.get(world.me().stage, 2.2))}


# ---------------------------------------------------------------- 重场戏 ----

## 开演一段：把两个人请到该站的地方，钟点拨到该有的时候。拍不了（3D 没开）返回 false，drama_ui 照旧用人像
func drama_open(id: String, part: String, both: bool) -> bool:
	if not can():
		return false
	if rolling():
		_end()
	_play = Plan.play_of(id)
	_part = part
	both = both or bool(_play.get("both", false))   # 只问我一个人，可是 TA 就站在跟前
	var place := _find_set(_play.get("set", {}))
	if place.is_empty() or both and not _play.get("alone", false) and str(place.scene) == str(world.scene.id) and not stage.figures.has("mei"):
		return false
	hold()
	_dress(place, both and not _play.get("alone", false))
	return true


## 换到第几句。返回这一句是不是切了镜头
func drama_line(i: int, n: int, line: Dictionary, who: String) -> bool:
	if not _drama:
		return false
	var got := Plan.pick(_play, _part, i, n, line, who)
	var feel: Dictionary = got[3]
	for k: String in _play.get("hide_ta", []):
		_gone("ta", not str(line.get("t", "")).contains(k) and (i == 0 or _is_gone("ta")))
	for k: String in _play.get("gone_ta", []):
		if str(line.get("t", "")).contains(k):
			_gone("ta", true)
	if not feel.is_empty():
		_feel(feel)
	# 手里干着活的（挖着坑）：说话的时候停一停，抬起脸来
	var chat := str(line.get("t", "")).begins_with("「")
	for r: String in stage.cast:
		stage.cast[r].chat = chat
	var kind := str(got[0])
	# 念信：纸摊在空着的那半边，另一个人先让出画面，念完再回来
	if kind == "" and _aside != "" and not line.has("v"):
		kind = "tight"
	var moved := kind != "" and _step_aside(("ta" if str(got[1]) == "me" else "me") if kind == "read" else "")
	if kind == "" or kind == shot and _order(str(got[1])) == _roles:
		return false
	# 人刚换了个神气，头还没转过去：照转过去以后的样子取景，别切过去又歪
	if not feel.is_empty() or chat or moved:
		_settle(0.5)
	cut(kind, str(got[1]), got[2])
	return true


## 演完了还要留一个镜头（车开了，人不动）：返回留几秒；0 就是没有
func drama_tail() -> float:
	var t: Array = _play.get("tail", []) if _drama and _part == "after" else []
	if t.is_empty():
		return 0.0
	if _step_aside(""):
		_settle(0.5)
	cut(str(t[0]), str(t[2]) if t.size() > 2 else "", t[3] if t.size() > 3 else {})
	return _hold(float(t[1]))


func drama_close() -> void:
	if _drama:
		_end()


# ---------------------------------------------------------------- 亲口告诉 TA（duet/tell_ui.gd）----

const WALK_IN := 3.3             ## 从几米外走过来：画面外头刚好
var _walker := ""
var _walk_to := 0.0
var _walk_mps := 0.0
var _walk_left := 0.0           ## 最多再走几秒：小人让东西绊住了，也别让人干等
var _slip: MeshInstance3D = null  ## 手里攥着的那张纸

## who 从画外走到跟前：镜头架在两个人站定的地方不动，等人走进来。alone 是打电话，只有我一个人。拍不了返回 false
func tell_open(who: String, alone: bool, mps: float) -> bool:
	if not drama_open("tell_far" if alone else "tell", "before", not alone):
		return false
	if alone:
		cut("plain", "me")
		return true
	cut("two")
	var r := _role(who)
	var p: Dictionary = stage.cast.get(r, {})
	if not p.is_empty():
		_walker = r
		_walk_to = p.at.x
		_walk_mps = mps
		_walk_left = WALK_IN / mps + 1.0
		p.walk = true
		p.at.x -= WALK_IN * float(p.dir)
		stage.figures[r].follow(p.at, 0.0, false, true)
	return true


func walking_in() -> bool:
	return _walker != ""


## 站定了：换神气、换镜头。kind 是 "" 就不切；duet 是两个人一块儿演的那一出（duo3d.gd），站到合适的远近
func tell_shot(kind: String, who: String, feel: Dictionary, more := {}, duet := "") -> void:
	if not _drama:
		return
	_arrive()
	_feel(feel)
	if duet != "" and stage.cast.size() == 2:
		var gap: float = stage.duet_gap(duet) * 0.5
		var mid: float = (stage.cast.qing.at.x + stage.cast.mei.at.x) * 0.5
		_feel({"me": "", "ta": ""})
		stage.cast.qing.at.x = mid - gap
		stage.cast.mei.at.x = mid + gap
		stage.ask_duet(duet)
		stage.duet_hold = 3.2             # 抱住了就不松手，等这一场收了
	_settle(0.4)
	if kind != "":
		cut(kind, who, more)


## 手里那张纸：谁拿着；"" 是收起来
func tell_slip(who: String, folded := false) -> void:
	if _slip != null and is_instance_valid(_slip):
		_slip.queue_free()
	_slip = null
	var f: Node3D = stage.figures.get(_role(who)) if who != "" else null
	if f == null or not f.j.has("hand_r"):
		return
	_slip = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.065, 0.075) if folded else Vector2(0.15, 0.20)
	_slip.mesh = q
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#f7f1e2")
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	_slip.material_override = mat
	(f.j.hand_r as Node3D).add_child(_slip)
	_slip.position = Vector3(0.0, -0.085 if folded else -0.11, 0.02)


func _arrive() -> void:
	if _walker == "":
		return
	var p: Dictionary = stage.cast.get(_walker, {})
	_walker = ""
	if not p.is_empty():
		p.erase("walk")
		p.at.x = _walk_to


func _walk_on(delta: float) -> void:
	var p: Dictionary = stage.cast.get(_walker, {})
	if p.is_empty():
		_walker = ""
		return
	p.at.x = move_toward(p.at.x, _walk_to, _walk_mps * delta)
	_walk_left -= delta
	if _walk_left <= 0.0 or absf(p.at.x - _walk_to) < 0.01 and absf(stage.figures[_walker].position.x - _walk_to) < 0.06:
		_arrive()


func _role(who: String) -> String:
	var me: String = world.my_role
	return {"me": me, "ta": "mei" if me == "qing" else "qing"}.get(who, who)


## 这一出在哪儿拍：{scene, x, y（离地多高的那层）}
func _find_set(want: Dictionary) -> Dictionary:
	var id := str(want.get("scene", ""))
	var here := str(world.scene.get("id", ""))
	var at := {"scene": here, "x": world.me().position.x / 100.0, "y": (float(world.scene.floors[-1]) - world.me().position.y) / 100.0}
	if id == Plan.HOME:
		var h: Dictionary = home_at.call() if home_at.is_valid() else {}
		if not h.is_empty():
			at = {"scene": str(h.scene), "x": float(h.x), "y": 0.0}
	elif id != "":
		at = {"scene": id, "x": float(want.get("x", 5.0)), "y": 0.0}
	elif together():
		at.x = (stage.figures.qing.position.x + stage.figures.mei.position.x) * 0.5
	if not world.scenes.has(at.scene) or not stage.supports(at.scene):
		return {}
	at.x = clampf(at.x, 1.3, float(world.scenes[at.scene].width) / 100.0 - 1.3)
	return at


## 换景、借钟点、请人站好
func _dress(place: Dictionary, both: bool) -> void:
	var want: Dictionary = _play.get("set", {})
	if str(place.scene) != stage.scene_id:
		_moved = true
		stage.lens = null
		stage.show_scene(world.scenes[place.scene])
		stage.lens = self
	if want.has("minute"):
		_aired = true
		stage.moment = want.get("light", {})
		var m := float(want.minute)
		var air := {"minute": m, "night": stage.night_at(m), "weather": "" if want.has("x") else stage.weather}
		if str(want.get("scene", "")) == Plan.HOME:   # 在家里：外头照样积着雪，可是别下到脸上来
			air.weather = ""
			air.today = stage.today
		stage.borrow_air(air)
	stage.hush = not _play.get("folks", false)
	var gap := float(want.get("gap", 0.95)) * (0.8 if world.me().stage == "childhood" else 1.0)
	var stand: Dictionary = _play.get("stand", {})
	var busy := "" if _play.get("up", false) and _part == "after" else str(want.get("loop", ""))
	var parts := {}
	for who: String in ["me", "ta"]:
		var r := _role(who)
		var left := r == "qing"
		var x := float(place.x) + ((-gap if left else gap) * 0.5 if both else 0.0)
		parts[r] = {"at": Vector3(x, float(place.y), 0.0 if who == "me" else -0.08), "dir": 1 if left else -1, "loop": busy,
			"emote": str(stand.get(who, "")), "calm": stand.get(who, "") == "", "n": _act, "gone": who == "ta" and not both}
	stage.cast = parts
	_aside = ""
	_settle(1.2)


func _feel(feel: Dictionary) -> void:
	_act += 1
	for who: String in feel:
		var p: Dictionary = stage.cast.get(_role(who), {})
		if not p.is_empty():
			p.emote = str(feel[who])
			p.n = _act
			p.calm = p.emote == ""


## 念信的时候谁先让出画面（"" 是都回来）。本来就不在跟前的不管。返回有没有人进出
func _step_aside(who: String) -> bool:
	if who == _aside or _aside == "" and _is_gone(who):
		return false
	if _aside != "":
		_gone(_aside, false)
	if who != "":
		_gone(who, true)
	_aside = who
	return true


func _gone(who: String, yes: bool) -> void:
	var p: Dictionary = stage.cast.get(_role(who), {})
	if not p.is_empty():
		p.gone = yes


func _is_gone(who: String) -> bool:
	return (stage.cast.get(_role(who), {}) as Dictionary).get("gone", false)


## 先把人摆好再切过去：不然头一眼看见的是人正从别处转过身来
func _settle(secs: float) -> void:
	for i in int(secs * 10.0):
		stage._sync_actors(0.1)
		for r: String in ["qing", "mei"]:
			if stage.figures.has(r) and stage.figures[r].visible:
				stage.figures[r].animate(0.1)


## 收景：人、钟点、图都还回去
func _strike() -> void:
	_walker = ""
	tell_slip("")
	if not _play.is_empty() or _moved or _aired:
		stage.cast = {}
		stage.hush = false
	if _aired:
		stage.moment = {}
		stage.borrow_air({})
	elif stage.set3d != null:
		stage._apply_time()          # 轮廓光还回去
	if _moved and world != null:
		stage.show_scene(world.scene)
	_moved = false
	_aired = false
	_play = {}


# ---------------------------------------------------------------- 切镜头 ----

## 硬切到这个镜头。who：me / ta / qing / mei；过肩、近景看的是 who，肩膀是另一个
func cut(kind: String, who := "", more := {}) -> void:
	shot = kind
	_t = 0.0
	_more = more
	if kind == "wide" and stage.scene_id in stage.SLANT_SETS:
		_more = INSIDE.merged(more, true)
	_roles = _order(who)
	_look()
	_solve()


func _order(who: String) -> Array:
	var me: String = world.my_role
	var ta := "mei" if me == "qing" else "qing"
	var first := {"me": me, "ta": ta, "": me}.get(who, who) as String
	var out := [first, ta if first == me else me]
	return out.filter(func(r: String) -> bool: return stage.figures.has(r) and stage.figures[r].visible)


func _pair() -> Array:
	var out: Array = []
	for r: String in ["qing", "mei"]:
		if stage.figures.has(r):
			out.append(stage.figures[r])
	return out


func _look() -> void:
	_heads.clear()
	_faces.clear()
	for r: String in _roles:
		var f: Node3D = stage.figures[r]
		_heads.append(head_of(f))
		_faces.append(rad_to_deg(wrapf(f._yaw + f.rotation.y, -PI, PI)))
	if _roles.is_empty():
		_heads = [stage.to3d(world.me().position) + Vector3.UP]
		_faces = [0.0]
	_ground = stage.figures[_roles[0]].position.y if not _roles.is_empty() else 0.0
	if shot in ["hands", "hold_it"] and not _more.has("at"):
		_more = _more.duplicate()
		_more.at = _hands()


## 脑袋正中在哪。骨头摆好以后直接问头骨；刚搭出来的照身高估
static func head_of(f: Node3D) -> Vector3:
	if f.j.has("head") and f.is_inside_tree():
		return (f.j.root as Node3D).global_transform * (f._on_head(Vector3.ZERO) as Vector3)
	return f.position + Vector3(0, f.height * f.scale.y * 0.90, 0)


## 两个人的手凑在哪儿：离得最近的那一对手的正中
func _hands() -> Vector3:
	var p := _pair()
	var best := INF
	var at: Vector3 = _heads[0] + Vector3(0, -0.55, 0.1)
	if shot == "hold_it" and not _roles.is_empty():
		var j: Dictionary = stage.figures[_roles[0]].j
		if j.has("hand_l") and j.has("hand_r"):
			return ((j.hand_l as Node3D).global_position + (j.hand_r as Node3D).global_position) * 0.5
	elif p.size() == 2:
		for a: String in ["hand_l", "hand_r"]:
			for b: String in ["hand_l", "hand_r"]:
				if p[0].j.has(a) and p[1].j.has(b):
					var u: Vector3 = (p[0].j[a] as Node3D).global_position
					var v: Vector3 = (p[1].j[b] as Node3D).global_position
					if u.distance_to(v) < best:
						best = u.distance_to(v)
						at = (u + v) * 0.5
	return at


func _solve() -> void:
	_now = Shots.frame(shot, _heads, _faces, _ground, _t, _more, stage.set3d.fences if "fences" in stage.set3d else [])


## 被看的那张脸在画面哪边（-1 左 1 右）；不在拍是 0
func face_x() -> float:
	return Shots.seen(_now, _heads[0]).x if not _now.is_empty() and not _heads.is_empty() else 0.0


## 这个人头顶在画面哪儿（0..1）
func on_screen(role: String) -> Vector2:
	if not stage.figures.has(role) or _now.is_empty():
		return Vector2(0.5, 0.3)
	var at := Shots.seen(_now, head_of(stage.figures[role]) + Vector3(0, 0.24, 0))
	return Vector2(clampf(at.x * 0.5 + 0.5, 0.08, 0.92), clampf(0.5 - at.y * 0.5, 0.16, 0.9))


# ---------------------------------------------------------------- 一帧 ----

func _process(delta: float) -> void:
	_since += delta
	bars = move_toward(bars, 1.0 if hard and rolling() and _back < 0.0 else 0.0, delta / 0.35)
	if not rolling():
		return
	if not can():
		_end()
		return
	if _back >= 0.0:
		_back += delta / BACK
		if _back >= 1.0:
			_end()
		return
	stage.rim.light_energy = minf(stage.rim.light_energy, RIM)
	_t += delta
	if _walker != "":
		_walk_on(delta)
	if not _drama:
		var me: Node2D = world.me()
		if me.walking or me.position.distance_to(_start) > 30.0:
			stop(true)
			return
		_left -= delta
		if _left <= 0.0:
			_next()
			if not rolling() or _back >= 0.0:
				return
	if shot in ["hands", "hold_it"]:
		# 手是动的：慢慢跟着
		_more.at = (_more.at as Vector3).lerp(_hands(), 1.0 - exp(-delta * 3.0))
	_solve()


## 点一下：还镜头。点在按钮上的到不了这儿
func _unhandled_input(event: InputEvent) -> void:
	if not rolling() or _drama:
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		stop()
		get_viewport().set_input_as_handled()


## stage3d 每帧叫一次
func aim(cam: Camera3D) -> void:
	if _now.is_empty():
		return
	var f := _now
	if _back >= 0.0:
		f = Shots.blend(_now, home(), smoothstep(0.0, 1.0, _back))
	if _glass != null and is_instance_valid(_glass):
		_glass.mark = f.mark
		_glass.yaw = f.yaw
		_glass.pitch = f.pitch
		_glass.dist = f.dist
		_glass.mm = f.mm
		_glass.roll = 0.0
		_glass.blur = f.blur
		_glass.focus = f.sharp
		_glass.aim(cam)
		return
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.fov = Rig.fov_of(f.mm)
	cam.near = 0.1
	cam.far = 260.0
	cam.frustum_offset = Vector2.ZERO
	cam.global_position = f.eye
	cam.global_basis = Basis(Vector3.UP, deg_to_rad(f.yaw)) * Basis(Vector3.RIGHT, -deg_to_rad(f.pitch))


## 平时那个镜头写成一份取景：还镜头的时候往它那儿滑。移轴的那一点俯角换成真的低头，差的那一丝换回去时看不出来
func home() -> Dictionary:
	var from: Dictionary = stage.usual_eye()
	var at: Vector3 = from.at
	var eye: Vector3 = from.eye
	var z := (eye - at).normalized()
	var dist := at.distance_to(eye)
	var high: float = world.get_viewport_rect().size.y / world.camera.zoom.y / 100.0
	return {"mark": at, "yaw": rad_to_deg(atan2(z.x, z.z)), "pitch": rad_to_deg(asin(z.y)), "dist": dist, "mm": Shots.SENSOR * dist / high, "eye": eye, "blur": 0.0, "sharp": dist}
