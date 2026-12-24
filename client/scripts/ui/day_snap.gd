extends Node
## 一天留一张相片：今天在一起、在做事的那一刻，照着游戏里的画面自己按一下快门，收工的卡（day_card.gd）上贴出来。
## 按快门不读回像素：一块小画布把 3D 那一帧裁一截、画一遍就停住，留下来的就是相片，手机上也不卡。
## 一天只读回一次，在收工的卡开着、人本来就停下来的时候：存进这一世的相册（day_album.gd），老了贴回长卷。
## 一天里按几回，留最要紧的那张：两个人一起碰上的事 > 和 TA 一起做的 > 自己在做的 > 站着的。
## 两个人一起碰上的事（结果卡上一左一右站着人）是合影：当时那地方虚在后头，前头是卡片边上那两个人，表情、姿势都是那一刻的。
## 平面画面（跑不动 3D 的）照的是那张平面的图：另开一块小画布看同一个世界，镜头对准人，不带名牌和界面。

const Overlay := preload("res://scripts/ui/overlay.gd")
const Soft := preload("res://shaders/photo_soft.gdshader")
const DayAlbum := preload("res://scripts/ui/day_album.gd")
const LifeTime := preload("res://scripts/ui/life_time.gd")

const SIZE := Vector2i(800, 450)
const SETTLE := 0.7       ## 动作摆开了再按
const IDLE := 3.5         ## 什么都没做，站了这么久也留一张
const TALLEST := 1.0
const PAIR := [0.6, 1.5]  ## 结果卡摆出来几秒按合影：先按一下怕卡关得快，做开了再按一下换掉
const PAIR_WORTH := 4
const SMALLEST := 0.36    ## 最多裁到画面的几成高：再小就糊了

var main                  ## main.gd
var score := 0            ## 今天这张有多要紧，0 是还没拍
var _vp: SubViewport
var _view: TextureRect
var _flat: SubViewport     ## 平面画面的那块画布，头一回用到才搭
var _on_flat := false      ## 今天这张是哪块画布上的
var _soft: ColorRect       ## 合影时盖在背景上，把街虚掉
var _two: Array[TextureRect] = []
var _pair_at := -1.0       ## 结果卡摆出来多久了，-1 是没有
var _key := ""
var _held := 0.0
var _shown := false       ## 正贴在收工的卡上：卡关了才许拍下一天的


func _init(p_main: Node) -> void:
	main = p_main


func _ready() -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_view = TextureRect.new()
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_SCALE
	_vp.add_child(_view)
	_soft = ColorRect.new()
	_soft.size = SIZE
	_soft.material = ShaderMaterial.new()
	_soft.material.shader = Soft
	_soft.visible = false
	_vp.add_child(_soft)
	for i in 2:
		var t := TextureRect.new()
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.visible = false
		_vp.add_child(t)
		_two.append(t)


## 收工的卡来要相片：没拍着就是 null。拿走以后，卡关上之前不再按快门（会把贴着的那张换掉）
func photo() -> Texture2D:
	if score <= 0:
		return null
	_shown = true
	return _paper().get_texture()


func _paper() -> SubViewport:
	return _flat if _on_flat else _vp


## 剪着过的那天（skim_ui.gd）不弹收工的卡：相片揭下来给它，照样存进相册，接着攒下一天的。没拍着就是 null
func lift(e: Dictionary) -> Texture2D:
	if score <= 0 or DisplayServer.get_name() == "headless":
		_next_day()
		return null
	var img := _paper().get_texture().get_image()
	var turn := int(e.get("turn", 0))
	DayAlbum.keep(main.life, img, main.guide.chapter_at(int(e.get("age", LifeTime.at(turn).age))), turn, score, str(e.get("label", "")))
	_next_day()
	return ImageTexture.create_from_image(img)


## 收工的卡上贴着的这张存进相册。e 是那天的日结条目，ch 是第几章
func keep(e: Dictionary, ch: int) -> void:
	if score <= 0 or DisplayServer.get_name() == "headless":
		return
	var worth := score
	await get_tree().create_timer(1.0).timeout  # 等卡站稳、相片显出来，再停那一下
	if _shown:
		DayAlbum.keep(main.life, _paper().get_texture().get_image(), ch, int(e.get("turn", 0)), worth, str(e.get("label", "")))


## 卡关了，从头攒下一天的
func _next_day() -> void:
	_shown = false
	score = 0
	_key = ""
	_pair_at = -1.0


func _process(delta: float) -> void:
	if _shown:
		if main.day_card == null:
			_next_day()
		return
	var w: Node = main.world
	if w == null or w.actors.is_empty():
		return
	if _pair_at >= 0.0:
		_wait_pair(delta)
	var me: Node2D = w.me()
	# 重场戏、取景框开着的时候世界那一层是藏起来的，平面画面照不着东西
	if me == null or not me.visible or me.asleep or not _solid() and w.modulate.a < 0.99:
		_key = ""
		return
	var doing := str(me.action_label)
	var key := "%s|%s|%s" % [str(w.scene.get("id", "")), doing, me.together]
	if key != _key or me.walking:
		_key = key
		_held = 0.0
		return
	var before := _held
	_held += delta
	var worth := 1 if doing == "" else (3 if me.together else 2)
	var when := IDLE if worth == 1 else SETTLE
	if before < when and _held >= when and (worth > score or worth == score and worth > 1):
		snap(worth)


## 两个人的结果卡摆出来了（event_cards.gd 的 open_pair）：等他们站开了照合影
func pair() -> void:
	if not _shown:
		_pair_at = 0.0


func _wait_pair(delta: float) -> void:
	var stood: Array = main.modal_who.pictures()
	var flat := not _solid()
	# 平面画面没有立像：两个人正好都在跟前才算合影
	if not main.modal.visible or flat and main.world.modulate.a < 0.99 or (_near_ta() == null if flat else stood.size() < 2):
		_pair_at = -1.0
		return
	var before := _pair_at
	_pair_at += delta
	for at: float in PAIR:
		if before < at and _pair_at >= at:
			snap(PAIR_WORTH)
			if not flat:
				_pose_pair(stood)
	if _pair_at > PAIR[-1]:
		_pair_at = -1.0


## 背景已经裁好了：虚掉，把两个人摆到前头，肩挨着肩
func _pose_pair(stood: Array) -> void:
	_soft.visible = true
	for i in 2:
		var t := _two[i]
		t.texture = stood[i]
		t.size = Vector2(SIZE.y * 0.86, SIZE.y * 1.0)
		t.position = Vector2(SIZE.x * [0.335, 0.665][i] - t.size.x / 2.0, 12.0)  # 头顶上留一条缝
		t.visible = true


## 按一下快门
func snap(worth: int) -> void:
	_soft.visible = false
	for t in _two:
		t.visible = false
	score = worth
	_on_flat = not _solid()
	if _on_flat:
		_snap_flat()
		return
	var stage: Node = main.world.stage3d
	var r := backdrop() if worth == PAIR_WORTH else frame()
	var full := Vector2(SIZE) / r.size
	_view.texture = stage.vp.get_texture()
	_view.material = stage.post
	_view.size = full
	_view.position = -r.position * full
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _solid() -> bool:
	var stage: Node = main.world.stage3d
	return stage != null and stage.active()


## TA 就在跟前（框得进一张相片）才返回
func _near_ta() -> Node2D:
	var me: Node2D = main.world.me()
	var ta: Node2D = main.world.actors.get("mei" if str(main.my_role) == "qing" else "qing")
	if me != null and ta != null and ta.visible and absf(ta.position.x - me.position.x) < 420.0 and absf(ta.position.y - me.position.y) < 40.0:
		return ta
	return null


func _snap_flat() -> void:
	if _flat == null:
		_flat = SubViewport.new()
		_flat.size = SIZE
		_flat.disable_3d = true
		_flat.canvas_cull_mask &= ~Overlay.LABEL_LAYER
		add_child(_flat)
	_flat.world_2d = main.world.get_viewport().world_2d
	var r := flat_frame()
	var k := SIZE.x / r.size.x
	_flat.canvas_transform = Transform2D(0.0, Vector2(k, k), 0.0, -r.position * k)
	_flat.render_target_update_mode = SubViewport.UPDATE_ONCE


## 平面画面的取景，图上的坐标：人占相片的六成高，两个人离得开就退远一点，不出图的边
func flat_frame() -> Rect2:
	var w: Node = main.world
	var me: Node2D = w.me()
	var box := Rect2(me.position - Vector2(me._height() * 0.25, me._height()), Vector2(me._height() * 0.5, me._height()))
	var ta := _near_ta()
	if ta != null:
		box = box.merge(Rect2(ta.position - Vector2(ta._height() * 0.25, ta._height()), Vector2(ta._height() * 0.5, ta._height())))
	var edge := Rect2(w.camera.limit_left, w.camera.limit_top, w.camera.limit_right - w.camera.limit_left, w.camera.limit_bottom - w.camera.limit_top)
	var aspect := float(SIZE.x) / SIZE.y
	var h := minf(maxf(box.size.y / 0.6, box.size.x * 1.25 / aspect), minf(edge.size.y, edge.size.x / aspect))
	var size := Vector2(h * aspect, h)
	var at := Vector2(box.get_center().x - size.x / 2.0, box.end.y + h * 0.12 - h)
	return Rect2(at.clamp(edge.position, edge.end - size), size)


## 合影背后那一块：还是这个地方，往旁边挪开，别把街上那两个小人也照进去
func backdrop() -> Rect2:
	var seen := Vector2(main.world.stage3d.vp.size)
	var box := _body(main.world.me(), seen)
	var ta := _near_ta()
	if ta != null:
		box = box.merge(_body(ta, seen))
	var h := 0.4
	var size := Vector2(h * (float(SIZE.x) / SIZE.y) * seen.y / seen.x, h)
	var left := box.position.x > 1.0 - box.end.x
	var at := Vector2(box.position.x - size.x - 0.06 if left else box.end.x + 0.06, box.end.y + h * 0.04 - h)
	return Rect2(at.clamp(Vector2.ZERO, Vector2.ONE - size), size)


## 取景：我在画里，TA 要是就在旁边也一块儿框进来；框多高看人多高。返回的是占画面的几成（0~1）
func frame() -> Rect2:
	var w: Node = main.world
	var stage: Node = w.stage3d
	var seen := Vector2(stage.vp.size)
	var me: Node2D = w.me()
	var box := _body(me, seen)
	var ta := _near_ta()
	if ta != null:
		box = box.merge(_body(ta, seen))
	var aspect := (float(SIZE.x) / SIZE.y) * seen.y / seen.x  # 都按「占画面几成」算，宽高比要换一道
	var h := clampf(maxf(box.size.y * 1.6, (box.size.x + 0.12) / aspect), SMALLEST, TALLEST)
	var size := Vector2(h * aspect, h)
	if size.x > 1.0:
		size /= size.x
	var mid := Vector2(box.get_center().x, box.end.y + h * 0.10 - h * 0.5)  # 脚底下留一成地
	return Rect2((mid - size / 2.0).clamp(Vector2.ZERO, Vector2.ONE - size), size)


## 一个人在画面上占哪一块（0~1）
func _body(a: Node2D, seen: Vector2) -> Rect2:
	var stage: Node = main.world.stage3d
	var foot: Vector2 = stage.cam.unproject_position(stage.to3d(a.position)) / seen
	var head: Vector2 = stage.cam.unproject_position(stage.to3d(a.position - Vector2(0, a._height()))) / seen
	var tall := maxf(foot.y - head.y, 0.05)
	return Rect2(foot.x - tall * 0.2, head.y, tall * 0.4, tall)
