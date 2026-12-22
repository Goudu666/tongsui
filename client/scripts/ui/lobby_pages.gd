extends RefCounted
## 进人生线之前的几页：联机（连服务器 → 大厅）、一个人过、配对码、换手机找回、服务器设置，和大厅里「继续」的那张单子。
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
const ServerConfig := preload("res://scripts/net/config.gd")
const ServerSettings := preload("res://scripts/ui/server_settings.gd")

var m: Node  ## main.gd
var lobby_list: VBoxContainer  ## 大厅里「继续」的人生线列表
var _lobby_solo := false       ## 这一页列的是一个人过的线（不是就列两个人的）
var _online_gen := 0            ## 第几回进联机页：慢网下来回点，旧的那回连上了就别再动页面


func _init(main: Node) -> void:
	m = main


func show_online() -> void:
	_online_gen += 1
	var gen := _online_gen
	m._show_screen("online", true, m.COLUMN_WIDTH)
	m._label(m.body, "联机", 96)
	if not NetClient.addon_available():
		m._label(m.body, "没有找到 nakama-godot 插件（client/addons/com.heroiclabs.nakama）。\n确认 project.godot 里注册了 autoload「Nakama」，然后用 Godot 重新打开项目。", 36, P.MEI)
		m._quiet(m.body, "返回", m._show_title)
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
		m._quiet(m.body, "返回", m._show_title)
		return
	_show_lobby()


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
		m._show_screen("solo", true, m.COLUMN_WIDTH)
		m._label(m.body, "一个人过", 96)
		if not NetClient.addon_available():
			m._label(m.body, "没有找到 nakama-godot 插件（client/addons/com.heroiclabs.nakama）。", 36, P.MEI)
			m._quiet(m.body, "返回", m._show_title)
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
			m._quiet(m.body, "返回", m._show_title)
			return
	m._show_screen("solo")
	var cols: Array = m._columns(m.body, 1.0, 1.0)
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	m._label(left, "一个人过", 96)
	m._label(left, "你是青，投到哪户人家看命。同一年出生的那个人由电脑陪着：TA 有自己的日子，会来约你；你在做事，TA 多半过来一起。日子停着等你，不催。", 32, P.INK_SOFT)
	m._label(left, "不用联网，存档留在这个浏览器里。" if local else "存档在服务器上。你不在的时候，日子停着等你。", 28, P.INK_SOFT)
	_lobby_solo = true
	lobby_list = VBoxContainer.new()
	lobby_list.add_theme_constant_override("separation", 20)
	left.add_child(lobby_list)
	m.net.list_lifelines()
	m._quiet(left, "返回", m._show_title)
	m._gap(right, 24)
	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "你的名字（空着就叫小满）"
	name_edit.max_length = 12
	right.add_child(name_edit)
	var partner_edit: LineEdit = null
	if not local:
		partner_edit = LineEdit.new()
		partner_edit.placeholder_text = "TA 叫什么（空着就叫阿蘅）"
		partner_edit.max_length = 12
		right.add_child(partner_edit)
	Kit.tint(m._primary(right, "从三岁开始（我是青）", func():
		var nm := name_edit.text.strip_edges()
		var pn := partner_edit.text.strip_edges() if partner_edit != null else ""
		m.net.create_lifeline(nm if nm != "" else "小满", true, pn)), P.QING)
	m._status(right)


func _show_lobby() -> void:
	# 连上了：左边是「接着过」，右边是「新开一条 / 加入 TA 的」
	m._show_screen("online")
	var cols: Array = m._columns(m.body, 1.0, 1.0)
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	m._label(left, "联机", 96)
	m._label(left, "一个人开一条人生线，把配对码发给另一个人。", 32, P.INK_SOFT)
	_lobby_solo = false

	# 继续之前的人生线
	lobby_list = VBoxContainer.new()
	lobby_list.add_theme_constant_override("separation", 20)
	left.add_child(lobby_list)
	m.net.list_lifelines()
	Kit.rule(left, Color(P.INK, 0.25))
	m._label(left, "服务器：%s" % ServerConfig.url(), 28, P.INK_SOFT)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 26)
	left.add_child(tools)
	m._button(tools, "换手机找回", show_recovery)
	m._button(tools, "服务器设置", show_server_settings)
	m._quiet(left, "返回", m._show_title)

	m._gap(right, 24)
	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "你的名字（最多 12 个字）"
	name_edit.max_length = 12
	right.add_child(name_edit)
	Kit.tint(m._primary(right, "开一条新的人生线（我是青）", func(): m.net.create_lifeline(name_edit.text)), P.QING)
	m._gap(right, 10)
	Kit.rule(right, Color(P.INK, 0.25))
	var code_edit := LineEdit.new()
	code_edit.placeholder_text = "输入 TA 发给你的 6 位配对码"
	code_edit.max_length = 6
	right.add_child(code_edit)
	code_edit.text_changed.connect(func(_t: String): m._set_status(""))  # 「配对码是 6 位」别在改的时候还挂着
	Kit.tint(m._primary(right, "加入（我是梅）", func(): m.net.join_lifeline(code_edit.text.strip_edges(), name_edit.text)), P.MEI)
	m._status(right)


func show_server_settings() -> void:
	m._show_screen("server", true, m.COLUMN_WIDTH)
	var panel := ServerSettings.new()
	panel.done.connect(func(changed: bool):
		if changed:
			m._drop_net()
		# 从哪页点进来的回哪页（一个人过那页连不上时也有这个按钮）
		if _lobby_solo:
			show_solo()
		else:
			show_online())
	m.body.add_child(panel)


## 服务器地址 + 设置入口（大厅和连不上时都显示）
func _server_row(parent: Container) -> void:
	m._label(parent, "服务器：%s" % ServerConfig.url(), 28, P.INK_SOFT)
	m._button(parent, "服务器设置", show_server_settings)


## 换手机找回：显示这台手机的找回码；或者输入旧手机的找回码
func show_recovery() -> void:
	m._show_screen("recovery")
	var cols: Array = m._columns(m.body, 1.0, 1.0)
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	m._label(left, "换手机找回", 72)
	m._label(left, "把下面的找回码记下来。换手机、卸载重装之后，在新手机上输入它，就能回到你们的人生线。", 34, P.INK_SOFT)
	# 和配对码一样，印在一张票上
	var ticket := Kit.card(Kit.accent, 40.0)
	left.add_child(ticket)
	var code_label: Label = m._label(ticket, "生成中……", 84, P.INK, HORIZONTAL_ALIGNMENT_CENTER)
	var copy_slot := VBoxContainer.new()
	left.add_child(copy_slot)
	m._gap(right, 30)
	m._label(right, "我是从旧手机过来的", 44)
	var edit := LineEdit.new()
	edit.placeholder_text = "输入旧手机上的 10 位找回码"
	edit.max_length = 12
	right.add_child(edit)
	m._primary(right, "找回", func(): m.net.recover(edit.text))
	m._status(right)
	m._quiet(right, "返回", show_online)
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
	if items.is_empty():
		return
	# 一个人过那页只列一个人过的线，联机大厅只列两个人的（网页版全是电脑陪着的，都列）
	if not m.net.is_local():
		items = items.filter(func(it): return bool(it.get("solo", false)) == _lobby_solo)
		if items.is_empty():
			return
	m._label(lobby_list, "继续", 40, P.INK_SOFT)
	var last: String = m.net.last_lifeline()
	# 上次玩的放最上面
	items.sort_custom(func(a, b): return str(a.lifelineId) == last and str(b.lifelineId) != last)
	for it in items:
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
		Kit.tint(m._button(lobby_list, text, func(): m.net.open_lifeline(id)), P.role_color(role))


func on_net_created(code: String, lifeline_id: String) -> void:
	m._show_screen("code")
	var cols: Array = m._columns(m.body, 1.15, 1.0)
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	m._label(left, "把配对码发给 TA", 44, P.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	# 配对码印在一张票上
	var ticket := Kit.card(P.QING, 40.0)
	left.add_child(ticket)
	# 三个一组（「YA7 PCD」）：一个字一个空格的写法在 1920 宽的屏上会把最后一个字挤到第二行
	var shown_code := (code.substr(0, 3) + " " + code.substr(3)) if code.length() == 6 else code
	m._label(ticket, shown_code, 130, P.QING, HORIZONTAL_ALIGNMENT_CENTER)
	m._label(left, "TA 输入之后，这里会自己进屋", 34, P.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	m._primary(right, "复制配对码", func():
		DisplayServer.clipboard_set(code)
		m._set_status("已复制，去微信粘贴给 TA"))
	m._button(right, "TA 已经输好了，进去", func(): m.net.open_lifeline(lifeline_id))
	m._status(right)
	m._quiet(right, "先回大厅", show_online)
