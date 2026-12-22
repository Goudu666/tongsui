extends Control
## 人像切入：事情来了、关口揭晓的时候，那个人的半身像从屏幕边甩进来，站在弹窗旁边。
## 像是 world3d/portrait_stage.gd 现画的（和街上同一个模型、同一身衣服、同一个年纪），一个角色只搭一回，藏起来就停。
## 画面设成平面、或者这台机器扛不住 3D 的，就没有人像（ok() 是假），弹窗照旧居中。

const Portrait := preload("res://scripts/world3d/portrait_stage.gd")
const Title3D := preload("res://scripts/world3d/title3d.gd")

const IN := 0.2
const BOX := Vector2(760, 940)

var _stages: Dictionary = {}  ## role -> Portrait
var _tween: Tween


static func ok() -> bool:
	return Title3D.live_ok()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## people：[{ role, stage, pose, side }]，side -1 站左边、1 站右边
func play(people: Array, again := true) -> void:
	for r in _stages:
		(_stages[r] as Control).visible = false
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if people.is_empty() or not is_inside_tree():
		return
	_tween = create_tween().set_parallel(true)
	for who in people:
		var role := str(who.role)
		if not _stages.has(role):
			var made := Portrait.new()
			add_child(made)
			_stages[role] = made
		var st: Control = _stages[role]
		var side := float(who.get("side", -1))
		st.size = BOX
		st.visible = true
		st.show_model(role, str(who.get("stage", "childhood")), str(who.get("pose", "idle")), true)
		var turn := deg_to_rad(26.0) * -side
		st.rotate_by(turn - st._angle)
		var out := 150.0 if people.size() > 1 else 60.0  # 两个人的时候各往外站一点，脸别让卡片挡住
		var home := Vector2(-out if side < 0.0 else size.x - BOX.x + out, size.y - BOX.y + 10.0)
		if not again:
			st.position = home
			continue
		st.position = home + Vector2(side * 520.0, 60.0)
		_tween.tween_property(st, "position", home, IN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.05)


func clear() -> void:
	play([])
