extends Node
## 谁和谁抢屏幕：隔一会儿看一眼，把同时占着整屏的两样东西、互相压住的按钮和牌子、换了哪首歌记下来。
## 各条线都只单独验过自己那一样，叠在一起的样子只有走一辈子才碰得到。two_lives.gd 挂着它走，结果进 --trace。

const EVERY := 0.2
const SHOW := 0.25       ## 淡得只剩这么点的不算
const HOLD := 0.6        ## 连着叠了这么久才算（换来换去那一下交叉淡入不算）
const COVER := 0.3       ## 小的那块让人盖住这么多才算

var m: Node
var say: Callable
var _t := 0.0
var _since := {}
var _told := {}
var _song := ""


func _init(main: Node, tell: Callable) -> void:
	m = main
	say = tell
	name = "ClashProbe"
	process_mode = Node.PROCESS_MODE_ALWAYS


## 这会儿占着整屏、要人看或者要人动手的有哪些
func big() -> Array:
	var out: Array = []
	if m.screen.visible:
		out.append("page:" + str(m._page_id))
	if m.fx.is_busy():
		out.append("card")
	if m.modal.visible:
		out.append("drama" if m.drama.on else ("duo" if m.duo.is_open() else ("tandem" if m.tandem.is_open() else "modal")))
	elif m.drama.on:
		out.append("drama")
	elif m.duo.is_open():
		out.append("duo")
	if m.knocks.busy():
		out.append("knock")
	if m.keeps.page != null:
		out.append("keep")
	if m.sealed.mode != "":
		out.append("sealed")
	if m.aside.showing():
		out.append("aside")
	if m.sysmenu.is_open():
		out.append("menu")
	if m.cinema.hiding() and not m.drama.on:
		out.append("cine")
	return out


static func alpha(c: CanvasItem) -> float:
	var a := c.self_modulate.a
	var n: Node = c
	while n is CanvasItem:
		a *= n.modulate.a
		n = n.get_parent()
	return a


static func face(c: Control) -> String:
	if c is Button and c.text != "" or c is Label:
		return str(c.text).left(24).replace("\n", "/")
	for l in c.find_children("*", "Label", true, false):
		if l.text != "" and l.is_visible_in_tree():
			return str(l.text).left(24).replace("\n", "/")
	# 没有字的：说清是谁家的，光一个 @BaseButton@2321 找不着人
	var at: Node = c
	while at != null and at.get_script() == null:
		at = at.get_parent()
	return "%s（%s，%s）" % [c.name, at.get_script().resource_path.get_file() if at != null else "?", c.get_global_rect()]


## 街上那一层：按钮和字两两看有没有压住。自己人（一个套着另一个）不算
func small() -> Array:
	if not m.hud.visible or m.world == null:
		return []
	if m.modal.visible or m.screen.visible or m.knocks.busy() or m.keeps.busy() or m.sealed.mode != "" or m.fx.is_busy():
		return []  # 整屏的盖在上头，底下那层本来就看不见
	var items: Array = []
	var roots: Array = [m.hud, m.toast, m.knocks, m.guide]
	for root: Node in roots:
		for c in ([root] if root is Control else []) + root.find_children("*", "Control", true, false):
			if not (c is BaseButton or c is Label and c.text != "") or not c.is_visible_in_tree() or alpha(c) < SHOW:
				continue
			var up: Node = c.get_parent()
			while up != null and not up is BaseButton and up != root:
				up = up.get_parent()
			if up is BaseButton:
				continue  # 按钮上的字归按钮
			var r: Rect2 = c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
			if c is Label:  # 字只占它自己那几个字的地方
				var w: float = minf(c.get_minimum_size().x if c.autowrap_mode == TextServer.AUTOWRAP_OFF else r.size.x, r.size.x)
				if c.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
					r.position.x += (r.size.x - w) / 2.0
				elif c.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
					r.position.x += r.size.x - w
				r.size.x = w
			if r.get_area() > 60.0:
				items.append([c, r])
	var out: Array = []
	for i in items.size():
		for j in range(i + 1, items.size()):
			var a: Rect2 = items[i][1]
			var b: Rect2 = items[j][1]
			if not (items[i][0] is BaseButton or items[j][0] is BaseButton) and items[i][0].get_parent() == items[j][0].get_parent():
				continue
			var hit := a.intersection(b)
			if hit.get_area() > COVER * minf(a.get_area(), b.get_area()):
				out.append("%s <> %s" % [face(items[i][0]), face(items[j][0])])
	return out


func _song_now() -> String:
	var a: Node = m.get_node_or_null("Audio")
	if a == null or a.get("music") == null:
		return ""
	var mu: Node = a.music
	return "%s/%s/%s/%s" % [mu.mode, mu.stage, str(mu._song.get("id", "")), mu._place_now]


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = EVERY
	var song := _song_now()
	if song != _song:
		_song = song
		say.call("song", {"song": song, "scene": str(m.world.scene.get("id", "")) if m.world != null else ""})
	var now := Time.get_ticks_msec() / 1000.0
	var on := {}
	var b := big()
	if b == ["page:roll", "knock"]:
		b = []  # 产房本来就开在投胎页前头
	if b == ["page:keeps", "keep"]:
		b = []  # 最后一章的相片就是在相片墙前头挑的
	if b == ["card", "drama"]:
		b = []  # 墨卡盖着的时候戏停在头一句等着（ui/drama_ui.gd）
	for i in b.size():
		for j in range(i + 1, b.size()):
			on["%s+%s" % [b[i], b[j]]] = "big"
	for s: String in small():
		on[s] = "small"
	for k in _since.keys():
		if not on.has(k):
			_since.erase(k)
			_told.erase(k)
	for k: String in on:
		if not _since.has(k):
			_since[k] = now
		elif not _told.has(k) and now - float(_since[k]) > HOLD:
			_told[k] = true
			say.call("clash", {"size": on[k], "what": k})
