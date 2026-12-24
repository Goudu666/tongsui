extends Control
## 「留一天」在手上的那一半（docs/KEEP.md）：什么时候把相片摆出来、挑了哪天发给服务器、TA 后来留的那天是不是同一天、走到最后那一墙。
## 规则在服务端（server/src/keep.ts、room_keep.ts）。
##
## main.gd 在这几处调进来：_on_snapshot → on_life；net.keep_changed → on_keep；_close_modal → take_turn（收工的卡合上，这时候问）；
## _leave_world → reset；busy() 时人不走动、别的卡压着。结局那一墙由 ui/ending_pages.gd 摆。

const P := preload("res://scripts/ui/palette.gd")
const Page := preload("res://scripts/duet/keep_page.gd")
const DayAlbum := preload("res://scripts/ui/day_album.gd")

const NUM := ["", "一", "二", "三", "四", "五", "六", "七"]

var m: Node
var page: Page = null
var list: Array = []          ## 服务器给我看的那一份：[{ ch, days, mine, ta, same, theirs }]
var wall: Control = null      ## 走到最后那一墙（keep_wall.gd），摆着的时候 TA 补了哪天接着翻
var _asked := {}              ## 这一趟问过、先没留的那几章
var _want := false            ## 收工的卡合上了，等过场让开就摆
var _then := Callable()


func _init(main: Node) -> void:
	m = main
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func reset() -> void:
	list = []
	_asked = {}
	_want = false
	_then = Callable()
	if page != null:
		page.queue_free()
		page = null


func busy() -> bool:
	return page != null or _want


static func _list(v: Variant) -> Array:
	return v if v is Array else []


## 快照：连上来、每过一天都有一份
func on_life(life: Dictionary) -> void:
	_take(_list(life.get("keep")), false)


func on_keep(data: Dictionary) -> void:
	_take(_list(data.get("list")), true)
	if m.life is Dictionary:
		m.life["keep"] = list


func _take(next: Array, live: bool) -> void:
	var before := {}
	for k: Dictionary in list:
		before[int(k.ch)] = k
	list = next
	# 摆出来的那几天，相册里的相片一张都别丢：走到最后要翻开对着看
	DayAlbum.held = {}
	for k: Dictionary in list:
		for d: Dictionary in _list(k.get("days")):
			DayAlbum.held[int(d.turn)] = int(d.turn) == (int(k.mine) if k.get("mine") != null else -1)
	if wall != null and is_instance_valid(wall) and page == null:
		wall.show_list(list)
	if not live:
		return
	for k: Dictionary in list:
		var old: Dictionary = before.get(int(k.ch), {})
		if page != null and page.ch == int(k.ch):
			page.tell(bool(k.get("ta", false)), k.get("same"))
		elif k.get("same") != null and not old.is_empty() and old.get("same") == null and k.get("mine") == old.get("mine") and m.world != null:
			m._toast(late_line(k))


## 我早就留了，TA 这才留：一句话告诉我
func late_line(k: Dictionary) -> String:
	var name := str(m.names.get(m._other(), "TA"))
	if not bool(k.same):
		return "第%s章，%s也留好了。不是同一天。" % [NUM[int(k.ch)], name]
	return "第%s章，%s留的和你是同一天：《%s》" % [NUM[int(k.ch)], name, str(day_of(k, int(k.mine)).get("title", ""))]


static func day_of(k: Dictionary, turn: int) -> Dictionary:
	for d: Dictionary in _list(k.get("days")):
		if int(d.turn) == turn:
			return d
	return {}


## 还没留、这一趟也没问过的头一章；没有是空的
func owed() -> Dictionary:
	for k: Dictionary in list:
		if k.get("mine") == null and not _asked.has(int(k.ch)):
			return k
	return {}


## 收工的卡合上了：有一章要收尾，就先摆相片，压着的事等看完再说。then 是看完接着办的
func take_turn(then: Callable) -> bool:
	if busy():
		_then = then
		return true
	if owed().is_empty() or m.world == null or m.after.on:
		return false
	_want = true
	_then = then
	return true


func _process(_delta: float) -> void:
	if _want and page == null and not m.fx.is_busy() and not m.screen.visible and m.sealed.mode == "":
		_want = false
		open(owed())
	elif _want and m.screen.visible:
		_want = false


## 摆出来。相片从这台设备的相册里找，没有的垫那一章的画
func open(k: Dictionary) -> void:
	if k.is_empty() or page != null:
		_finish()
		return
	_asked[int(k.ch)] = true
	var days := _list(k.get("days"))
	page = Page.new(str(m.my_role), str(m.names.get(m._other(), "TA")), int(k.ch), chapter_head(int(k.ch)), days, photos(days), chapter_art(int(k.ch)))
	page.ta = bool(k.get("ta", false))
	page.kept.connect(func(turn: int) -> void: m.net.keep_day(int(k.ch), turn))
	page.cue.connect(func(cue_name: String, db: float) -> void: m.juice.cue(cue_name, db))
	page.closed.connect(_close)
	add_child(page)


func photos(days: Array) -> Array:
	var got := {}
	for p: Dictionary in DayAlbum.list(m.life):
		got[int(p.get("turn", -1))] = p
	return days.map(func(d: Dictionary) -> Variant: return DayAlbum.texture(m.life, got[int(d.turn)]) if got.has(int(d.turn)) else null)


func chapter_head(ch: int) -> String:
	var list_: Array = m.guide.chapters()
	return "第%s章 · %s，过完了" % [NUM[ch], str(list_[ch - 1].get("title", ""))] if ch <= list_.size() else ""


static func chapter_art(ch: int) -> Texture2D:
	var path := "res://art/keyart/ch%d.jpg" % ch
	return load(path) if ResourceLoader.exists(path) else null


## 走到最后：最后这一章还没留，先补上，再翻
func on_wall(p_wall: Control) -> void:
	wall = p_wall
	_asked = {}
	if not list.is_empty() and list[-1].get("mine") == null:
		ask(int(list[-1].ch))
	else:
		wall.show_list(list)


func ask(ch: int) -> void:
	for k: Dictionary in list:
		if int(k.ch) == ch and k.get("mine") == null:
			open(k)
			if page != null:
				page.end = true


func _close(_skipped: bool) -> void:
	page.queue_free()
	page = null
	if wall != null and is_instance_valid(wall):
		wall.show_list(list)
		_finish()
		return
	if owed().is_empty():
		_finish()
	else:
		_want = true  # 上一回没留的也还欠着：接着问


func _finish() -> void:
	var then := _then
	_then = Callable()
	if then.is_valid():
		then.call()
