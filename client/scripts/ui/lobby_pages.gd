extends RefCounted
## 进人生线之前的几页：联机（连服务器 → 大厅）、一个人过、配对码、换手机找回、服务器设置，和大厅里「接着过」的那张单子。
## 只管把页面摆出来、把按钮接到 net（net/lifeline_client.gd）上；连上以后发生什么（快照来了进哪一页）还在 main.gd。
## 部件用 main.gd 的 _label / _button / _columns……，所以拿着 main（m）。照 legacy_ui.gd 的老办法：LobbyPages.new(self)。
##
## main.gd 在这几处调进来：
##   标题页的两个按钮      → show_solo / show_online
##   leave_to_lobby        → show_solo / show_online
##   _make_net 接的信号    → on_lifelines / on_recovered / on_net_created
##   _on_net_opened        → on_net_created（没配上对的线，回到配对码那页）

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const NetClient := preload("res://scripts/net/lifeline_client.gd")
const RulesLan := preload("res://scripts/net/rules_lan.gd")
const ServerConfig := preload("res://scripts/net/config.gd")
const ServerSettings := preload("res://scripts/ui/server_settings.gd")
const DayAlbum := preload("res://scripts/ui/day_album.gd")

var m: Node  ## main.gd
var lobby_list: VBoxContainer  ## 大厅里「接着过」的人生线列表
var _lobby_solo := false       ## 这一页列的是一个人过的线（不是就列两个人的）
var _solo_role := "qing"       ## 一个人过那页挑的是谁：青（小满）还是梅（阿蘅）
var _solo_items: Array = []    ## 上一回列出来的「接着过」：换个人只是重摆这一页，不用再问一遍服务器
var _online_gen := 0            ## 第几回进联机页：慢网下来回点，旧的那回连上了就别再动页面


## 整页右边站着谁（page_back.gd）
const ME_ALONE := [{"role": "qing", "stage": "teen", "pose": "wave", "side": 1, "at": 0.79, "big": 1.1, "tag": "小满", "note": "男孩"}]
## 一个人过那页：挑了谁，右边站着的就是谁。word 是墨点里那个字，name 是没起名字时叫什么
const WHO := {
	"qing": {"word": "满", "name": "小满", "people": ME_ALONE},
	"mei": {"word": "蘅", "name": "阿蘅", "people": [{"role": "mei", "stage": "teen", "pose": "wave", "side": 1, "at": 0.79, "big": 1.1, "tag": "阿蘅", "note": "女孩"}]},
}
## 两个人过：一边一个，底下的名牌写明谁来当。own 是开的那一个怎么叫，come 是后来的那一个
static func us(own: String, come: String) -> Array:
	return [
		{"role": "qing", "stage": "teen", "pose": "read", "side": -1, "at": 0.68, "big": 0.87, "tag": "小满", "note": "男孩，谁%s谁当" % own},
		{"role": "mei", "stage": "teen", "pose": "wave", "side": 1, "at": 0.89, "big": 1.04, "tag": "阿蘅", "note": "女孩，谁%s谁当" % come}]



func _init(main: Node) -> void:
	m = main


func _solo_page() -> VBoxContainer:
	m._set_role(_solo_role)
	m.page_back.tone = P.role_color(_solo_role)
	return m.stage_page("solo", "一个人过", "scene", str(WHO[_solo_role].word), WHO[_solo_role].people)


func _online_page() -> VBoxContainer:
	m.page_back.tone = P.QING
	return m.stage_page("online", "联机", "scene", "", us("新开", "加入"))


func show_online() -> void:
	if m.in_city():
		show_together()
		return
	_online_gen += 1
	var gen := _online_gen
	_online_page()
	if not NetClient.addon_available():
		m._label(m.body, "没有找到 nakama-godot 插件（client/addons/com.heroiclabs.nakama）。\n确认 project.godot 里注册了 autoload「Nakama」，然后用 Godot 重新打开项目。", 36, P.MEI)
		_back(m.body, m._show_title)
		return
	if m.net != null and m.net.is_local():
		m._drop_net()
	m._make_net()
	m._status(m.body)
	var ok: bool = await m.net.connect_server()
	# 连的那几秒里人已经走了（返回键 → 菜单回标题），或者又点了一回「联机」（那一回自己接着连）：
	# 别再把人拽进大厅，也别往新的那页上再加一套按钮
	if gen != _online_gen or m._page_id != "online" or m.body == null:
		return
	if not ok:
		_server_row(m.body)
		m._primary(m.body, "重试", show_online)
		_back(m.body, m._show_title)
		return
	_show_lobby()


# ---------------- 两台手机挨着过（net/rules_lan.gd）：城开在一台手机里，另一台点一下就进来，不用服务器 ----------------

var _near: VBoxContainer        ## 附近的城摆在这儿
var _near_seen := {}            ## 城的号 → 摆着的那颗按钮
var _my_name := ""

func show_together() -> void:
	_online_gen += 1
	_lobby_solo = false
	_near_seen.clear()
	m._drop_net()
	m._make_net()
	var lan := RulesLan.the()
	lan.unhost()
	m.net.use_lan()
	await m.net.connect_server()
	var col: VBoxContainer = m.stage_page("online", "两个人过", "scene", "", us("开城", "进城"))
	m._label(col, "两台手机连同一个 Wi‑Fi，或者一个开热点、另一个连上。城开在一台手机里，另一台进来。", 34)
	_near = VBoxContainer.new()
	_near.add_theme_constant_override("separation", 18)
	col.add_child(_near)
	_list_slot(col)
	m.net.list_lifelines()
	var row := _row(col)
	var name_edit := _field(row, "你的名字", 12)
	name_edit.text = _my_name
	name_edit.text_changed.connect(func(t: String):
		_my_name = t.strip_edges()
		lan.my_name = _my_name)
	Kit.tint(m._primary(row, "我来开城，当小满", func():
		lan.my_name = _my_name if _my_name != "" else "小满"
		m.net.create_lifeline(lan.my_name)), P.QING)
	m._status(col)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 10)
	col.add_child(tools)
	_back(tools, func():
		RulesLan.the().unhost()
		m._show_title())
	_back(tools, _show_dial, "找不着 TA？填个数")
	if not lan.found.is_connected(_on_city):
		lan.found.connect(_on_city)
	lan.look()
	_near.tree_exiting.connect(lan.stop_look)


## 找着一座附近的城：在等人的、或者以前一起过过的，点一下就进
func _on_city(c: Dictionary) -> void:
	if _near == null or not is_instance_valid(_near) or not _near.is_inside_tree() or c.id == RulesLan.my_id().sha256_text().left(16):
		return
	var text := "进%s的城，当阿蘅" % (c.name if c.name != "" else " TA ") if c.code != "" else "%s在附近，接着过" % (c.name if c.name != "" else "TA ")
	var b: Button = _near_seen.get(c.id)
	if b != null and is_instance_valid(b):
		if b.text != text:
			b.text = text
		b.set_meta("city", c)
		return
	b = m._primary(_near, text, func(): enter_city(_near_seen[c.id].get_meta("city")))
	b.set_meta("city", c)
	Kit.tint(b, P.MEI)
	_near_seen[c.id] = b


func enter_city(c: Dictionary) -> void:
	if int(c.get("v", 0)) != NetClient.Op.VERSION and c.has("v"):
		m._set_status("两台手机上的版本不一样，都更新到最新的再来")
		return
	m._set_status("正在过去……")
	var gen := _online_gen
	var g: RefCounted = await RulesLan.the().knock(c.ip, c.get("id", ""))
	if gen != _online_gen or m._page_id not in ["online", "dial"]:
		return
	if g == null:
		m._set_status("没连上 TA 的手机。看看两台是不是在同一个 Wi‑Fi 里")
		return
	m._drop_net()
	m._make_net()
	m.net.use_lan(g)
	await m.net.connect_server()
	var code := str(c.get("code", ""))
	if code != "":
		m.net.join_lifeline(code, _my_name if _my_name != "" else "阿蘅")
		return
	# 以前一起过过：接着最近没过完的那条
	var r: Variant = JSON.parse_string(await g.rpcCall("lifeline_list", "{}"))
	var mine: Array = (r.get("lifelines", []) as Array).filter(func(it: Dictionary) -> bool: return bool(it.get("paired", false)) and not bool(it.get("solo", false))) if r is Dictionary else []
	mine = mine.filter(func(it: Dictionary) -> bool: return str(it.phase) != "ended") + mine.filter(func(it: Dictionary) -> bool: return str(it.phase) == "ended")
	if mine.is_empty():
		m._set_status("TA 还没开城。让 TA 点「我来开城」")
		return
	m.net.open_lifeline(str(mine[0].lifelineId))


## 有的路由器不让两台手机互相打招呼：那就填开城那台手机上写着的数
func _show_dial() -> void:
	var col: VBoxContainer = m.stage_page("dial", "找不着 TA", "plain", "", [], m.COLUMN_WIDTH)
	m._label(col, "TA 点了「我来开城」以后，TA 的屏上写着一个数，填在这儿。还是连不上，就一个开热点、另一个连上再试。", 34)
	var row := _row(col)
	var edit := _field(row, "TA 屏上的数", 15)
	var code := _field(row, "配对码", 6)
	m._primary(col, "过去", func():
		var ip := RulesLan.address_of(edit.text)
		if ip == "":
			m._set_status("这个数不对，再看一眼 TA 的屏")
			return
		enter_city({"ip": ip, "id": "", "code": code.text.strip_edges()}))
	m._status(col)
	_back(col, show_together)


func show_solo() -> void:
	var local := NetClient.local_available()
	if local:
		if m.net != null and not m.net.is_local():
			m._drop_net()
		m._make_net()
		m.net.use_local()
		await m.net.connect_server()
	else:
		_online_gen += 1
		var gen := _online_gen
		_solo_page()
		if not NetClient.addon_available():
			m._label(m.body, "没有找到 nakama-godot 插件（client/addons/com.heroiclabs.nakama）。", 36, P.MEI)
			_back(m.body, m._show_title)
			return
		if m.net != null and m.net.is_local():
			m._drop_net()
		m._make_net()
		m._status(m.body)
		var ok: bool = await m.net.connect_server()
		if gen != _online_gen or m._page_id != "solo" or m.body == null:
			return
		if not ok:
			_server_row(m.body)
			m._primary(m.body, "重试", show_solo)
			_back(m.body, m._show_title)
			return
	_lobby_solo = true
	_solo_items = []
	_fill_solo("", "")
	m.net.list_lifelines()


## 一个人过那一页。挑另一个人时整页按 TA 的颜色重摆，已经填的名字带过来
func _fill_solo(my_name: String, their_name: String) -> void:
	var local := NetClient.local_available()
	var me: Dictionary = WHO[_solo_role]
	var other: Dictionary = WHO["mei" if _solo_role == "qing" else "qing"]
	var col := _solo_page()
	m._label(col, "投到哪户人家看命。同一年生的另一个由电脑陪着，TA 有自己的日子，也会来约你。日子停着等你，不催。", 34)
	_list_slot(col)
	if not _solo_items.is_empty():
		on_lifelines(_solo_items)
	# 先挑当谁：两块并排，挑中的那块是 TA 自己的颜色
	var pick := _row(col)
	var edits: Array[LineEdit] = []  # 底下那两格，摆出来以后才填进来（闭包按值带走变量，直接写变量名拿到的是空的）
	for role in ["qing", "mei"]:
		var r: String = role
		var b: Button = m._button(pick, "当%s" % WHO[r].name, func():
			if r != _solo_role:
				_solo_role = r
				_fill_solo(edits[0].text, edits[1].text if edits.size() > 1 else ""))
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if r == _solo_role:
			Kit.make_primary(b)
			b.add_theme_font_size_override("font_size", P.FS_BODY + 2)
		Kit.tint(b, P.role_color(r))
	var name_edit := _field(col, "你的名字（空着就叫%s）" % me.name, 12)
	name_edit.text = my_name
	edits.append(name_edit)
	var partner_edit: LineEdit = null
	if not local:
		partner_edit = _field(col, "TA 叫什么（空着就叫%s）" % other.name, 12)
		partner_edit.text = their_name
		edits.append(partner_edit)
	Kit.tint(m._primary(col, "从三岁开始", func():
		var nm := name_edit.text.strip_edges()
		var pn := partner_edit.text.strip_edges() if partner_edit != null else ""
		m.net.create_lifeline(nm if nm != "" else str(me.name), true, pn, _solo_role)), P.role_color(_solo_role))
	m._status(col)
	m._label(col, ("不用联网，存档留在这台手机里。" if RulesLan.RulesBox.available() else "不用联网，存档留在这个浏览器里。") if local else "存档在服务器上。你不在的时候，日子停着等你。", 28, P.INK_SOFT)
	_back(col, m._show_title)


## 「接着过」那张单子占的地方：列出来之前是空的
func _list_slot(parent: Container) -> void:
	lobby_list = VBoxContainer.new()
	lobby_list.add_theme_constant_override("separation", 18)
	parent.add_child(lobby_list)


func _row(parent: Container) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 22)
	parent.add_child(r)
	return r


func _field(parent: Container, hint: String, most: int) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = hint
	e.max_length = most
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(e)
	return e


## 左下角的「返回」：靠左，不撑满一行
func _back(parent: Container, to: Callable, text := "返回") -> void:
	var b: Button = m._quiet(parent, text, to)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.autowrap_mode = TextServer.AUTOWRAP_OFF


func _show_lobby() -> void:
	# 连上了：上头「接着过」，下头「新开一条 / 加入 TA 的」
	var col := _online_page()
	var how: Label = m._label(col, "一个人开一条人生线，把配对码发给另一个人。", 34)
	_lobby_solo = false
	_list_slot(col)
	lobby_list.child_entered_tree.connect(func(_c: Node): how.visible = false, CONNECT_ONE_SHOT)  # 有接着过的：都会玩了，地方让给单子
	m.net.list_lifelines()
	# 一行一件事：左头填，右头按
	var fresh := _row(col)
	var name_edit := _field(fresh, "你的名字", 12)
	Kit.tint(m._primary(fresh, "新开一条，当小满", func(): m.net.create_lifeline(name_edit.text)), P.QING)
	var join := _row(col)
	var code_edit := _field(join, "TA 的 6 位配对码", 6)
	code_edit.text_changed.connect(func(_t: String): m._set_status(""))  # 「配对码是 6 位」别在改的时候还挂着
	Kit.tint(m._primary(join, "加入，当阿蘅", func(): m.net.join_lifeline(code_edit.text.strip_edges(), name_edit.text)), P.MEI)
	m._status(col)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 10)
	col.add_child(tools)
	_back(tools, m._show_title)
	_back(tools, show_recovery, "换手机找回")
	_back(tools, show_server_settings, "服务器设置")


func show_server_settings() -> void:
	m.stage_page("server", "", "plain", "", [], m.COLUMN_WIDTH)
	var panel := ServerSettings.new()
	panel.done.connect(func(changed: bool):
		if changed:
			m._drop_net()
		# 从哪页点进来的回哪页（一个人过那页连不上时也有这个按钮）
		if _lobby_solo:
			show_solo()
		else:
			show_online())
	var sheet := Kit.card(P.QING, 40.0)  # 一整张表都在纸上填
	m.body.add_child(sheet)
	sheet.add_child(panel)


## 服务器地址 + 设置入口（连不上时才显示：填错了地址从这儿看得出来）
func _server_row(parent: Container) -> void:
	m._label(parent, "服务器：%s" % ServerConfig.url(), 28, P.INK_SOFT)
	m._button(parent, "服务器设置", show_server_settings)


## 换手机找回：显示这台手机的找回码；或者输入旧手机的找回码
func show_recovery() -> void:
	var col: VBoxContainer = m.stage_page("recovery", "换手机找回", "plain", "", [], m.COLUMN_WIDTH)
	m._label(col, "把下面的找回码记下来。换手机、卸载重装之后，在新手机上输入它，就能回到你们的人生线。", 34)
	# 和配对码一样，印在一张票上
	var ticket := Kit.card(Kit.accent, 34.0)
	col.add_child(ticket)
	var code_label: Label = m._label(ticket, "生成中……", 84, P.INK, HORIZONTAL_ALIGNMENT_CENTER)
	var copy_slot := VBoxContainer.new()
	col.add_child(copy_slot)
	m._label(col, "我是从旧手机过来的", 44)
	var edit := _field(col, "输入旧手机上的 10 位找回码", 12)
	m._primary(col, "找回", func(): m.net.recover(edit.text))
	m._status(col)
	_back(col, show_online)
	var code: String = await m.net.recovery_code()
	if not is_instance_valid(code_label):
		return
	code_label.text = code if code != "" else "（生成失败）"
	if code != "":
		m._button(copy_slot, "复制找回码", func():
			DisplayServer.clipboard_set(code)
			m._set_status("已复制，存到备忘录里"))


func on_recovered(ok: bool, text: String) -> void:
	m._set_status(text)
	if ok:
		show_online()


func on_lifelines(items: Array) -> void:
	if lobby_list == null or not is_instance_valid(lobby_list):
		return
	m._clear(lobby_list)
	if _lobby_solo:
		_solo_items = items
	if items.is_empty():
		return
	# 一个人过那页只列一个人过的线，联机大厅只列两个人的（网页版全是电脑陪着的，都列）
	if not m.net.is_local() or RulesLan.RulesBox.available():
		items = items.filter(func(it): return bool(it.get("solo", false)) == _lobby_solo)
		if items.is_empty():
			return
	m._gap(lobby_list, 14)
	var head := _row(lobby_list)
	m._label(head, "接着过", 40, P.INK_SOFT)
	var last: String = m.net.last_lifeline()
	# 上次玩的放最上面
	items.sort_custom(func(a, b): return str(a.lifelineId) == last and str(b.lifelineId) != last)
	# 还没过完的排前头。只摆最近那一条，多出来的收在标题右头「还有几条」后面：不然底下「新开」「加入」全被顶到屏幕外
	items = items.filter(func(it): return str(it.phase) != "ended") + items.filter(func(it): return str(it.phase) == "ended")
	_line_card(lobby_list, items[0])
	var rest: Array = items.slice(1)
	if not rest.is_empty():
		var more := Button.new()
		more.text = "还有 %d 条" % rest.size()
		Kit.make_quiet(more)
		head.add_child(more)
		more.pressed.connect(func():
			more.queue_free()
			for it in rest:
				_line_card(lobby_list, it))


## 「接着过」里的一条
func _line_card(parent: Container, it: Dictionary) -> void:
	var role := str(it.role)
	var nm: Dictionary = it.names if it.names is Dictionary else {}
	var me := str(nm.get(role, P.ROLE_NAME.get(role, role)))
	var other_role := "mei" if role == "qing" else "qing"
	var text := ""
	if not bool(it.paired):
		text = "%s · 等 TA 输入配对码 %s" % [me, str(it.code)]
	else:
		var where := "投胎中"
		if str(it.phase) == "life":
			where = str(it.label)
		elif str(it.phase) == "ended":
			where = "一生已经过完"
		text = "%s & %s · %s%s" % [me, str(nm.get(other_role, "")), m.legacy.life_text(it), where]
	var id := str(it.lifelineId)
	# 色块用这条人生线里自己的颜色：一眼看出当时是青还是梅
	var b: Button = m._button(parent, text, func():
		if m.net.lan:
			RulesLan.the().my_name = me      # 附近那台的单子上写的是这个名字
		m.net.open_lifeline(id))
	Kit.tint(b, P.role_color(role))
	var pic := DayAlbum.latest(id, int(it.get("life", 1)))
	if pic != null:  # 这条线最近一天的相片，别在右头
		b.custom_minimum_size.y = 148.0
		b.text = text.replace("%s · " % nm.get(other_role, ""), "%s\n" % nm.get(other_role, ""))  # 名字一行，过到哪天一行
		for st in ["normal", "hover", "pressed", "hover_pressed"]:  # 名字长了折行，别钻到相片底下（tint 刚给它单独复制过）
			b.get_theme_stylebox(st).content_margin_right = _Clip.PIC.x + 70.0
		b.add_child(_Clip.new(pic))


func on_net_created(code: String, lifeline_id: String) -> void:
	# TA 还没来：青站着等，梅那半边空着，印一个「等」
	var col: VBoxContainer = m.stage_page("code", "等 TA 来", "scene", "等", [ME_ALONE[0].merged({"pose": "read", "side": -1, "at": 0.77, "big": 0.98, "note": "男孩，就是你"}, true)])
	if m.net.lan:
		_wait_here(col, code)
		return
	m._label(col, "把配对码发给 TA。TA 输入之后，这里会自己进屋。", 34)
	# 配对码印在一张票上，数字往大里写
	var ticket := Kit.card(P.QING, 30.0)
	col.add_child(ticket)
	# 三个一组（「YA7 PCD」）：一个字一个空格的写法在 1920 宽的屏上会把最后一个字挤到第二行
	var shown_code := (code.substr(0, 3) + " " + code.substr(3)) if code.length() == 6 else code
	var big: Label = m._label(ticket, shown_code, 170, P.INK, HORIZONTAL_ALIGNMENT_CENTER)
	big.add_theme_font_override("font", P.num())
	Kit.tint(m._primary(col, "复制配对码", func():
		DisplayServer.clipboard_set(code)
		m._set_status("已复制，去微信粘贴给 TA")), P.QING)
	m._button(col, "TA 已经输好了，进去", func(): m.net.open_lifeline(lifeline_id))
	m._status(col)
	_back(col, show_online, "先回大厅")


## 城开好了，等 TA 进来
func _wait_here(col: VBoxContainer, code: String) -> void:
	m._label(col, "城开好了。TA 在自己手机上点「两个人过」，会看见「进%s的城」，点一下就进来。" % RulesLan.the().my_name, 34)
	var mine := RulesLan.addresses()
	if mine.is_empty():
		m._label(col, "这台手机还没连 Wi‑Fi。连上 TA 在的那个，或者开个热点让 TA 连。", 34, P.MEI)
	else:
		var ticket := Kit.card(P.QING, 30.0)
		col.add_child(ticket)
		m._label(ticket, "TA 那边找不着，就填这两样", 28, P.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
		var big: Label = m._label(ticket, "%s　%s %s" % [mine[0].get_slice(".", 3), code.substr(0, 3), code.substr(3)], 120, P.INK, HORIZONTAL_ALIGNMENT_CENTER)
		big.add_theme_font_override("font", P.num())
	m._status(col)
	_back(col, show_together, "不等了")


## 「接着过」那一条右头别着的相片：歪一点，上沿压出纸边
class _Clip extends Control:
	const Paper := preload("res://scripts/ui/paper.gd")
	const PIC := Vector2(224, 126)
	var tex: Texture2D

	func _init(picture: Texture2D) -> void:
		tex = picture
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var at := Vector2(size.x - PIC.x / 2.0 - 44.0, size.y / 2.0 - 4.0)
		var pic := Rect2(-PIC / 2.0, PIC)
		draw_set_transform(at, deg_to_rad(2.4))
		Paper.sheet(get_canvas_item(), pic.grow(9.0), P.PAPER_HI, P.INK, Color(P.INK, 0.2), Vector2(4, 5), 2.4, 2.0)
		draw_texture_rect(tex, pic, false)
		draw_rect(pic, Color(P.INK, 0.8), false, 1.4)
		Paper.tape(self, Vector2(0, pic.position.y - 8.0), 76.0, Transform2D(deg_to_rad(2.4), at))
		draw_set_transform(Vector2.ZERO)
