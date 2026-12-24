extends Control
## 剧情镜头在界面这一头：上下两条黑边、把数字和按钮收走，再就是记着「刚过了一件什么事」，等卡片都关了、屏幕上清净了，叫 director3d.gd 来几个镜头。
## 重场戏（drama_ui.gd）从 open / line / tail / shut 走；镜头怎么摆、怎么切都在 world3d/ 那边（docs/CINEMA.md）。

const P := preload("res://scripts/ui/palette.gd")
const Director := preload("res://scripts/world3d/director3d.gd")

const BAR := 0.092         ## 黑边占画面高几成
const WAIT := 0.35         ## 卡片关了以后等一下再切：让人先看见自己回到街上了
const KEEP := 6.0          ## 欠着的镜头最多等这么久，过了就算了（别的卡一张接一张，那件事早过去了）
const TALK := 0.8          ## TA 开口多久以后切到双人镜头

## 结果卡上的神气（portrait_stage 的那几出）→ 拍哪一套
const MOOD := {"win": "win", "relief": "relief", "fail": "fail", "warm": "warm", "miss": "miss", "grief": "grief"}

var m: Node
var cine: Director
var _owe := ""
var _left := 0.0
var _shown := false        ## 上一帧还有镜头可拍
var _clear := 0.0          ## 屏幕上清净了多久
var _scene := ""
var _been := {}            ## 这一世去过的地方（只记在这台机器这一趟里）
var _said := ""


func _init(main: Node) -> void:
	m = main
	name = "CineUi"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 街一搭好就接上
func attach(world: Node) -> void:
	cine = null
	_owe = ""
	_been.clear()
	_scene = str(world.scene.get("id", ""))
	_been[_scene] = true       # 出生的地方不算「头一回到」
	if world.stage3d == null:
		return
	cine = Director.new(world.stage3d)
	cine.world = world
	cine.home_at = _home
	cine.beat = func() -> Dictionary:
		var a: Node = m.get_node_or_null("Audio")
		return a.music.clock() if a != null and a.get("music") != null else {}
	world.add_child(cine)
	cine.began.connect(func(_what: String) -> void: _hush(true))
	cine.ended.connect(func(_what: String) -> void: _hush(false))


func rolling() -> bool:
	return cine != null and is_instance_valid(cine) and cine.rolling()


## 界面上的按钮该让开：正拍着，而且不是边走边看的那种
func hiding() -> bool:
	return rolling() and cine.hard


## 欠一套镜头：等卡片都关了再拍。大事不让小事顶掉
func owe(what: String) -> void:
	if cine == null or not Director.PLANS.has(what):
		return
	if _owe != "" and _left > 0.0 and Director.PLANS[_owe].get("big", false) and not Director.PLANS[what].get("big", false):
		return
	_owe = what
	_left = KEEP


## 一条结果来了：和好、吵翻是一辈子没几回的，比「想到一块儿」「没对上」重
func on_entry(e: Dictionary) -> void:
	var flags: Array = []
	var ids: Variant = e.get("events")
	if not ids is Dictionary:
		return
	var ev: Dictionary = m.events_by_id.get(str(ids.get(m.my_role)), {})
	var end: Variant = ev.get("resonance" if e.get("resonance") == true else "dissonance")
	var picks: Variant = e.get("choices")
	# 有一个人选了就算数的那样（content/events/rift.yaml 的 anyone）
	if e.get("resonance") == false and ev.get("anyone") is Dictionary and picks is Dictionary:
		for o: String in ev.anyone:
			if picks.values().has(o):
				end = ev.anyone[o]
				break
	if end is Dictionary and e.get("kind") == "mirror":
		flags.append_array(end.get("flags", []))
	if picks is Dictionary:
		for o: Dictionary in ev.get("options", []):
			if o.id == picks.get(m.my_role):
				flags.append_array(o.get("flags", []))
	if "p_reunited" in flags:
		owe("reunite")
	elif "p_estranged" in flags:
		owe("part")


## 结果卡合上了，卡上那个人的神气带回街上（main.gd 的 _bring_home）
func on_mood(what: String) -> void:
	if MOOD.has(what):
		owe(MOOD[what])


# ---------------------------------------------------------------- 重场戏 ----

func open(id: String, part: String, both: bool) -> bool:
	return cine != null and cine.drama_open(id, part, both)


## who 是角色名；"" 是两个人都不是
func line(i: int, n: int, l: Dictionary, who: String) -> void:
	if rolling():
		cine.drama_line(i, n, l, {"": "", m.my_role: "me"}.get(who, "ta"))


## 亲口告诉 TA（duet/tell_ui.gd）：who 走到跟前。拍不了返回 false，那边用人像
func tell_open(who: String, alone: bool, mps: float) -> bool:
	return cine != null and is_instance_valid(cine) and cine.tell_open(who, alone, mps)


## 台上正演着（重场戏、亲口告诉 TA）：黑边和界面归它们自己收放
func _staged() -> bool:
	return m.drama.on or m.tells.on


func tail() -> float:
	return cine.drama_tail() if rolling() else 0.0


func shut() -> void:
	if cine != null and is_instance_valid(cine):
		cine.drama_close()


## 信纸摆哪边：让开镜头里那张脸。-1 左，1 右
func free_side() -> int:
	return -1 if rolling() and cine.face_x() > 0.0 else 1


# ---------------------------------------------------------------- 一帧 ----

func _process(delta: float) -> void:
	if cine == null or not is_instance_valid(cine) or m.world == null:
		_let_go()
		return
	_shown = true
	_left -= delta
	var id := str(m.world.scene.get("id", ""))
	if id != _scene:
		_scene = id
		if not _been.has(id):
			_been[id] = true
			owe("arrive")
	var busy: bool = m.modal.visible or m.aside.showing() or m.knocks.busy() or m.keeps.busy() or m.backs.busy() or m.duo.is_open() or m.sealed.mode != "" or m.screen.visible or m.fx.is_busy() or m.sysmenu.is_open() or m.after.on or not m.hud.visible or m.world.playing
	_clear = 0.0 if busy else _clear + delta
	if busy and rolling() and not _staged():
		cine.stop(true)            # 有卡要弹：镜头当场让开
	if _owe != "" and _left <= 0.0:
		_owe = ""
	if not rolling() and _clear > WAIT:
		if _owe != "" and cine.note(_owe):
			_owe = ""
		else:
			_talk()
	if not rolling() and not _staged() and m.hud.modulate.a < 1.0:
		m.hud.modulate.a = 1.0 - clampf(cine.bars, 0.0, 1.0)
	queue_redraw()


## 拍到一半一辈子走完了、回标题了，街也撤了：末一帧画的黑边得擦掉，牌子得还回来。
## 原来停在那儿不重画，黑边就一直压在长卷和翻相片那几页上，把标题和「往下看」切掉半截
func _let_go() -> void:
	if not _shown:
		return
	_shown = false
	cine = null
	m.hud.modulate.a = 1.0
	m.juice.visible = true
	m.sysmenu.visible = true
	queue_redraw()


## 两个人挨着站着，TA 说了句话：切到双人镜头。隔一阵才来一回
func _talk() -> void:
	var said := str((m.hud.speech as Dictionary).get("text", ""))
	if said == _said:
		return
	if said != "" and _clear > TALK and cine.together():
		cine.note("talk")
	_said = said


## 头顶在屏幕上哪儿：镜头换了，纸条、气泡还得指着人
func over_head(role: String) -> Vector2:
	return cine.on_screen(role) * size if rolling() else Vector2.INF


func _hush(quiet: bool) -> void:
	if _staged():
		return                     # 重场戏自己收、自己放（drama_ui._hush）
	var hide := quiet and cine.hard
	m.hud.modulate.a = 0.0 if hide else 1.0 - clampf(cine.bars, 0.0, 1.0)  # 黑边还没退完就先别全亮，不然顶上那排牌子被切掉半截（_process 接着往回放）
	m.juice.visible = not hide
	m.sysmenu.visible = not hide


## 自己家在哪张图、站第几米：这会儿就在家里的，照现在站的地方
func _home() -> Dictionary:
	var map: Dictionary = m.content.map
	var here := str(m.world.scene.get("id", ""))
	var at: Vector2 = m.world.me().position
	var abode: Variant = m.life.get("abode")
	var own := str(abode.get(m.my_role, "building")) if abode is Dictionary else "building"
	var best := {}
	for z: Dictionary in map.zones:
		var mine: bool = str(z.get("owner", "")) == m.my_role
		var roomy: bool = str(z.id) in ["flat", "rent_room", "nook_left", "nook_right"]
		var span: Array = z.span
		if str(z.scene) == here and (mine or roomy) and at.x >= float(span[0]) and at.x <= float(span[1]):
			# 别太靠边：全景一拉开，就看见屋子的剖面和楼外头了
			var room := minf(460.0, (float(span[1]) - float(span[0])) * 0.5)
			return {"scene": here, "x": clampf(at.x, float(span[0]) + room, float(span[1]) - room) / 100.0}
		if mine and str(z.scene) == own:
			best = {"scene": own, "x": (float(span[0]) + float(span[1])) / 200.0}
	return best


func _draw() -> void:
	if cine == null or not is_instance_valid(cine) or cine.bars <= 0.0 or _staged():
		return
	var k := 1.0 - pow(1.0 - cine.bars, 3.0)
	var h := size.y * BAR * k
	draw_rect(Rect2(0, 0, size.x, h), P.INK)
	draw_rect(Rect2(0, size.y - h, size.x, h), P.INK)
