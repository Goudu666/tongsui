extends CanvasLayer
## 「拼一片天」（样机，docs/SIDE.md）的门：菜单里点开，把整屏的台子（side_sky.gd）摆出来，手指和网线都从这儿过。
## TA 不在、一个人过、服务器不认得的时候，摆的是一台机器上看两半的样子（side_pair.gd）。
##
## main.gd 和别处在这几处调进来：
##   system_menu.gd 菜单里那颗钮 → open；返回键 → dismiss
##   net.side_heard              → on_msg（对门的话、服务器的四句）
##   net.connection_changed      → on_line（断了就收）

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const SkyUI := preload("res://scripts/duet/side_sky.gd")
const Pair := preload("res://scripts/duet/side_pair.gd")

const LAYER := 7               ## 菜单（8）底下、别的都在它底下
const DEAF := 4.0              ## 点开以后这么久服务器一声不吭：它不认得这个，换成一台上看的
const SAVE := "user://side/table.cfg"

var m: Node                    ## main.gd
var stage: Control = null      ## SkyUI 或 Pair
var real := false              ## 连着 TA 的那种
var call_btn: Button           ## 「TA 在楼顶等你」
var haptics := true            ## 测试关掉
var _asked := -1.0
var _t := 0.0
var _napping := false


func _init(main: Node) -> void:
	m = main
	layer = LAYER


func _ready() -> void:
	call_btn = Kit.button(self, "", open)
	call_btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	call_btn.anchor_left = 0.5
	call_btn.anchor_right = 0.5
	call_btn.grow_horizontal = Control.GROW_DIRECTION_BOTH
	call_btn.offset_top = 150.0
	call_btn.visible = false


func is_open() -> bool:
	return stage != null and is_instance_valid(stage)


func _ta() -> String:
	return str(m.names.get("mei" if m.my_role == "qing" else "qing", "TA"))


## 这会儿能不能点开：在河畔里、眼前没有别的事
func can_open() -> bool:
	return m.world != null and not m.screen.visible and not m.modal.visible and not is_open()


func open() -> void:
	if not can_open():
		return
	call_btn.visible = false
	var online: bool = m.net != null and not m.solo_line and not m.offline_preview and not m.net.is_local() and m.net.connected and m._partner_online == true
	if online:
		_mount(SkyUI.new(m.my_role, m.names))
	else:
		_preview("")


func _mount(s: Control) -> void:
	_drop()
	stage = s
	real = s is SkyUI
	_asked = _t if real else -1.0
	if m.ui != null:
		s.theme = m.ui.theme
	if real:
		s.mm_known = Vector2(0.0, _tall())
		s.said.connect(func(body: Dictionary) -> void: m.net.side(body))
	s.cue.connect(_cue)
	s.buzz.connect(_buzz)
	s.covered.connect(_nap)
	s.left.connect(close)
	m.hush_toast()
	add_child(s)
	move_child(s, 0)


func _preview(why: String) -> void:
	var p := Pair.new(m.names)
	p.note = why if why != "" else "%s不在，先在一台上看看样子：按一下中间的缝，再从这块屏甩到那块屏" % _ta()
	_mount(p)


## 返回键：先收这个
func dismiss() -> bool:
	if not is_open():
		return false
	if real:
		m.net.side({"bye": 1})
	close()
	return true


func close() -> void:
	if is_open() and real:
		_keep_tall()
	_drop()
	_nap(false)


func _drop() -> void:
	if is_open():
		stage.set_process(false)      # 要到这一帧完才真没了：不停下，说完「走了」还会再对一回钟
		stage.queue_free()
	stage = null
	real = false
	_asked = -1.0


func on_msg(d: Dictionary) -> void:
	match str(d.get("srv", "")):
		"":
			if is_open() and real:
				_asked = -1.0
				stage.on_msg(d)
		"wait":
			_asked = -1.0
		"none":
			if real:
				_preview("")
		"busy":
			if real:
				close()
				m._toast("先把眼前这件事办完，再上楼顶")
		"call":
			if not is_open():
				call_btn.text = "%s在楼顶等你看天　上去" % _ta()
				call_btn.visible = true
				_cue("bead", -6.0, 1.0)
		"off":
			call_btn.visible = false


func on_line(online: bool) -> void:
	if not online:
		call_btn.visible = false
		if real:
			close()


func _process(delta: float) -> void:
	_t += delta
	if call_btn.visible and not can_open():
		call_btn.modulate.a = 0.0      # 眼前有卡：先让开，办完了还在
		call_btn.disabled = true
	elif call_btn.visible:
		call_btn.modulate.a = 1.0
		call_btn.disabled = false
	if not is_open():
		return
	if _asked >= 0.0 and _t - _asked > DEAF:
		_preview("服务器还不认得「拼一片天」，先在一台上看看样子")
		return
	# 来了事、回了大厅：让开
	if m.world == null or m.screen.visible or m.modal.visible:
		dismiss()


## 屏有多高（毫米）。上回对过线的就用上回对出来的；没有的话只信苹果报的：安卓上 Godot 给的是
## 「显示大小」那个设置的档位（densityDpi），人能随手改，和真的一毫米对不上
func _tall() -> float:
	var f := ConfigFile.new()
	if f.load(SAVE) == OK:
		var kept := float(f.get_value("screen", "tall", 0.0))
		if kept > 30.0 and kept < 260.0:
			return kept
	if OS.get_name() == "iOS":
		return DisplayServer.screen_get_size().y / float(DisplayServer.screen_get_dpi()) * 25.4
	return 0.0


func _keep_tall() -> void:
	if stage.phase != "sky" or stage.apart or stage.lining:
		return
	DirAccess.make_dir_recursive_absolute("user://side")
	var f := ConfigFile.new()
	f.set_value("screen", "tall", stage.table.mm().y)
	f.save(SAVE)


## 台子背后自己有实景：街上那份先停着，一台机器同一时间只画一份（同 duo_ui.gd）
func _nap(on: bool) -> void:
	var s3: Node = m.world.stage3d if m.world != null else null
	if on == _napping or s3 == null or on and not s3.active():
		return
	_napping = on
	var mode := SubViewport.UPDATE_DISABLED if on or not s3.active() else SubViewport.UPDATE_ALWAYS
	s3.vp.render_target_update_mode = mode
	s3.soft_vp.render_target_update_mode = mode
	s3.root3d.process_mode = Node.PROCESS_MODE_DISABLED if on or not s3.active() else Node.PROCESS_MODE_INHERIT


func _cue(cue_name: String, db: float, pitch: float) -> void:
	var audio: Node = m.get_node_or_null("Audio")
	if audio != null and audio.has_method("cue"):
		audio.cue(cue_name, db, pitch)


func _buzz(ms: int) -> void:
	if haptics and ms > 0 and DisplayServer.get_name() != "headless":
		Input.vibrate_handheld(ms)
