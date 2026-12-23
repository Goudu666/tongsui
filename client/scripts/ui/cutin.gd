extends Control
## 人像切入：事情来了、关口揭晓的时候，那个人的半身像从屏幕边甩进来，站在弹窗旁边。
## 像是 world3d/portrait_stage.gd 现画的（和街上同一个模型、同一身衣服、同一个年纪），一个角色只搭一回，藏起来就停。
## 画面设成平面、或者这台机器扛不住 3D 的，就没有人像（ok() 是假），弹窗照旧居中。

const Portrait := preload("res://scripts/world3d/portrait_stage.gd")
const Title3D := preload("res://scripts/world3d/title3d.gd")

const Drama := preload("res://scripts/world3d/drama3d.gd")

const IN := 0.2
const BOX := Vector2(760, 940)

var _stages: Dictionary = {}  ## role -> Portrait
var _tween: Tween
var _people: Array = []
var shown: Dictionary = {}    ## role -> 这张卡上最后演的是哪一出；关了卡，街上那个人接着这股劲
var _was: Dictionary = {}     ## 刚收走的人：role -> side
var _was_frame := -1          ## 哪一帧收走的。紧跟着又请回来的（选完一件事，结果卡接着弹）站着不动，不重新走进来


static func ok() -> bool:
	return Title3D.live_ok()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## people：[{ role, stage, pose, side }]，side -1 站左边、1 站右边。season 是身上穿哪个季节的（不给就穿平常那身）。
## 整页版面（page_back.gd）上还可以给 at（立像中线在屏宽的几分之几）和 big（放大几倍），不给就贴边站
func play(people: Array, again := true) -> void:
	for r in _stages:
		(_stages[r] as Control).visible = false
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if people.is_empty() and not _people.is_empty():
		_was = {}
		for who in _people:
			_was[str(who.role)] = float(who.get("side", -1))
		_was_frame = Engine.get_process_frames()
	_people = []
	if people.is_empty() or not is_inside_tree():
		return
	_people = people
	shown = {}
	_tween = null
	var just := Engine.get_process_frames() - _was_frame <= 2
	for who in people:
		var role := str(who.role)
		if not _stages.has(role):
			var made := Portrait.new()
			add_child(made)
			_stages[role] = made
		var st: Control = _stages[role]
		shown[role] = str(who.get("pose", "idle"))
		var side := float(who.get("side", -1))
		st.size = BOX * float(who.get("big", 1.0))
		st.visible = true
		st.cue(int(signf(side)))
		st.show_model(role, str(who.get("stage", "childhood")), str(who.get("pose", "idle")), true, str(who.get("season", "")))
		# 演戏的时候身子别侧太过：脸往镜头这边让一点（cheat out），表情才看得见
		var turn := deg_to_rad(13.0 if Drama.has(str(who.get("pose", ""))) else 26.0) * -side
		st.rotate_by(turn - st._angle)
		var home := _home(who)
		if not again or just and float(_was.get(role, 0.0)) == side:
			st.position = home
			continue
		if _tween == null:
			_tween = create_tween().set_parallel(true)
		st.position = home + Vector2(side * 520.0, 60.0)
		_tween.tween_property(st, "position", home, IN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.05)


## 站着的那个人换个样子（考过了蹦一下、没成挠挠头），人不挪地方
func react(role: String, pose: String) -> void:
	if not visible or not ok():
		return
	for who in _people:
		if str(who.role) == role and _stages.has(role):
			shown[role] = pose
			var st: Control = _stages[role]
			var turn: float = st._angle
			st.show_model(role, str(who.get("stage", "childhood")), pose, true, str(who.get("season", "")))
			st.rotate_by(turn - st._angle)


func _home(who: Dictionary) -> Vector2:
	var box := BOX * float(who.get("big", 1.0))
	var y := size.y - box.y + 10.0
	if who.has("at"):
		return Vector2(size.x * float(who.at) - box.x / 2.0, y)
	var out := 150.0 if _people.size() > 1 else 60.0  # 两个人的时候各往外站一点，脸别让卡片挡住
	return Vector2(-out if float(who.get("side", -1)) < 0.0 else size.x - box.x + out, y)


## 屏幕大小变了：站回各自该站的地方
func place() -> void:
	if _tween != null and _tween.is_valid():
		return
	for who in _people:
		if _stages.has(str(who.role)):
			(_stages[str(who.role)] as Control).position = _home(who)


func clear() -> void:
	play([])
