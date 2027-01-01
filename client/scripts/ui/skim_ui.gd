extends Control
## 剪接的日子（服务器 WORLD 的 skim，server/src/skim.ts；设计说明见 docs/FOCUS.md 第 7 节）。小时候没有要紧事的日子快快过去，画面上是三样：
##   换场：人不走给你看，两块色版一前一后扫过去，盖住的那一下换地方；
##   地点牌：扫过去以后左边落一行「上午　海河边」，像电影里换场写的字；
##   相片摞：一天过完不弹收工页，今天那张相片落在右边，写着哪天、长了什么，一张压一张。碰上要慢慢过的日子，这一摞收走。
## 铺在世界上头、HUD 底下（main.ui 里排在 hud 前面），不挡点击。focus_ui.gd 收到 WORLD 时叫一声。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const DayCard := preload("res://scripts/ui/day_card.gd")
const LetterCard := preload("res://scripts/ui/letter_card.gd")

const COVER := 0.2      ## 盖满要多久
const HOLD := 0.1       ## 盖着停多久：世界晚这么一截换过去（world_view 的 lag）
const LEAVE := 0.26     ## 扫走要多久
const FAR := 500.0      ## 一下子挪了这么远（像素）就是切过去的，不是走过去的
const PLACE_KEEP := 3.2 ## 地点牌留多久
const PILE := 4         ## 右边最多摞几张
const PILE_KEEP := 5.0  ## 不剪了以后这一摞再留多久
const CARD := Vector2(356, 268)
const TILTS := [-3.0, 2.2, -1.0, 3.4, -2.4, 1.2]

var m: Node
var on := false         ## 这会儿剪着过
var _day := -1          ## 剪着过的是哪一天
var _slot := -1
var _at := Vector2.INF
var _wipe := -1.0
var _place := ""
var _when := ""
var _place_t := 99.0
var _pile: Array = []   ## [{tex, label, gain, tilt, t}]，新的在后
var _landed := 0
var _rest := 0.0        ## 不剪了多久


func _init(main: Node) -> void:
	m = main
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func reset() -> void:
	on = false
	_day = -1
	_slot = -1
	_at = Vector2.INF
	_wipe = -1.0
	_place_t = 99.0
	_pile.clear()
	queue_redraw()


func on_world(data: Dictionary) -> void:
	on = bool(data.get("skim", false))
	var street: bool = m.world != null and m.world.free_walk      # 在城里走着玩：人不跟着日子换地方，不扫、不落地点牌，只摞相片
	if m.world != null:
		m.world.lag = COVER if on and not street else 0.0
	var me := _d(_d(data.get("actors")).get(str(m.my_role)))
	if me.is_empty():
		_at = Vector2.INF
		return
	var at := Vector2(float(me.get("x", 0)), float(me.get("y", 0)))
	var jumped := _at != Vector2.INF and _at.distance_to(at) > FAR
	_at = at
	if not on or m.world == null:
		_slot = -1
		return
	_day = int(m.life.get("turn", 0)) if m.life is Dictionary else -1
	if street:
		return
	if jumped and _wipe < 0.0 and not _hidden():
		_wipe = 0.0
	var slot := int(data.get("slot", 0))
	var place := str(m.world.scene_at(at.y).get("name", ""))
	if slot != _slot or place != _place:
		_slot = slot
		_place = place
		_when = DayCard.SLOT_NAMES[clampi(slot, 0, DayCard.SLOT_NAMES.size() - 1)]
		_place_t = -COVER if _wipe >= 0.0 else 0.0


## 一天过完了。剪着过的那天、又没有信要看：相片落到右边，不弹收工页，返回 true
func take_day(e: Dictionary) -> bool:
	if int(e.get("turn", -2)) != _day or not LetterCard.mine(e, str(m.my_role)).is_empty():
		return false
	var gains := _d(_d(e.get("gains")).get(str(m.my_role)))
	_pile.append({"tex": m.snaps.lift(e), "label": str(e.get("label", "")), "gain": best(gains), "tilt": TILTS[_landed % TILTS.size()], "t": 0.0})
	_landed += 1
	if _pile.size() > PILE:
		_pile.pop_front()
	if m.juice != null:
		m.juice.cue("pass", -10.0)
	return true


## 今天长得最多的那一样，写在相片底下
static func best(gains: Dictionary) -> String:
	var top := ""
	for k in ["body", "mind", "charm"]:
		if float(gains.get(k, 0.0)) > float(gains.get(top, 0.0)):
			top = k
	return DayCard.gains_text({top: gains[top]}) if top != "" else ""


static func _d(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


## 有卡、有整屏的东西盖着：不扫，免得从卡底下露出来
func _hidden() -> bool:
	return m.modal.visible or m.screen.visible or m.fx.is_busy()


func _process(delta: float) -> void:
	visible = m.hud.visible
	if _wipe >= 0.0:
		_wipe += delta
		if _wipe > COVER + HOLD + LEAVE:
			_wipe = -1.0
	_place_t += delta
	for p in _pile:
		p.t += delta
	_rest = 0.0 if on else _rest + delta
	if _rest > PILE_KEEP and not _pile.is_empty():
		_pile.clear()
	queue_redraw()


func _draw() -> void:
	_draw_pile()
	_draw_place()
	_draw_wipe()


## 相片摞：新落下的从右边滑进来，压在旧的上头；要收走的时候一起淡掉
func _draw_pile() -> void:
	var away := clampf(PILE_KEEP - _rest, 0.0, 0.5) / 0.5
	var corner := Vector2(size.x - Kit.safe_sides(self).y - Hud.SIDE - CARD.x / 2.0 - 14.0, size.y - 200.0 - CARD.y / 2.0)
	for i in _pile.size():
		var p: Dictionary = _pile[i]
		var k := 1.0 - pow(1.0 - clampf(float(p.t) / 0.42, 0.0, 1.0), 3.0)
		var under := _pile.size() - 1 - i
		var c := corner + Vector2(-9.0 * under, -13.0 * under) + Vector2(420.0 * (1.0 - k), 0)
		var base := Transform2D(deg_to_rad(float(p.tilt) + 7.0 * (1.0 - k)), c)
		draw_set_transform_matrix(base)
		var r := Rect2(-CARD / 2.0, CARD)
		var a := away * minf(k * 1.6, 1.0)
		draw_rect(Rect2(r.position + Vector2(5, 7), r.size), Color(P.INK, 0.24 * a))
		draw_rect(r, Color(P.PAPER_HI, a))
		draw_rect(r, Color(P.INK, 0.75 * a), false, 2.2)
		var pic := Rect2(r.position + Vector2(14, 14), Vector2(CARD.x - 28.0, (CARD.x - 28.0) * 9.0 / 16.0))
		if p.tex != null:
			draw_texture_rect(p.tex, pic, false, Color(1, 1, 1, a))
		else:
			draw_rect(pic, Color(P.role_color(str(m.my_role)), 0.22 * a))
		draw_rect(pic, Color(P.INK, 0.6 * a), false, 1.6)
		if under == 0:
			var foot := pic.end.y + 39.0
			var f := P.display()
			draw_string(f, Vector2(pic.position.x, foot), str(p.label), HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION, Color(P.INK, a))
			draw_string(f, Vector2(pic.position.x, foot), str(p.gain), HORIZONTAL_ALIGNMENT_RIGHT, pic.size.x, P.FS_CAPTION, Color(P.role_color(str(m.my_role)), a))
	draw_set_transform(Vector2.ZERO)


## 地点牌：字直接写在画面上，墨影垫着，天亮天黑都看得清
func _draw_place() -> void:
	if _place_t < 0.0 or _place_t > PLACE_KEEP or _place == "":
		return
	var a := minf(_place_t / 0.16, 1.0) * clampf((PLACE_KEEP - _place_t) / 0.5, 0.0, 1.0)
	var slide := 26.0 * pow(1.0 - clampf(_place_t / 0.3, 0.0, 1.0), 3.0)
	var x := Kit.safe_sides(self).x + Hud.SIDE + 6.0 - slide
	var y := 418.0
	var f := P.display()
	draw_rect(Rect2(x, y - 50.0, 9.0, 104.0), Color(P.role_color(str(m.my_role)), a))
	for line: Array in [[_when, y - 14.0, P.FS_H], [_place, y + 48.0, P.FS_TITLE]]:
		var at := Vector2(x + 28.0, line[1])
		draw_string_outline(f, at, line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, line[2], 14, Color(P.INK, a))
		draw_string(f, at, line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, line[2], Color(P.PAPER_HI, a))


## 换场：两块色版一前一后，斜着从左扫到右，中间是白纸
func _draw_wipe() -> void:
	if _wipe < 0.0:
		return
	var lean := size.y * 0.32
	var band := size.x * 0.07
	var span := size.x + lean + band * 2.0
	var come := ease(clampf(_wipe / COVER, 0.0, 1.0), 0.6)
	var go := ease(clampf((_wipe - COVER - HOLD) / LEAVE, 0.0, 1.0), 1.7)
	var head := -lean - band * 2.0 + (span + band) * come  # 前沿
	var tail := -lean - band * 2.0 + (span + band) * go    # 后沿
	if _wipe < COVER + HOLD:
		tail = -lean - band * 3.0
	_slant(tail, head + band, lean, P.role_color("mei"))
	_slant(tail + band, head + band * 2.0, lean, P.role_color("qing"))
	_slant(tail + band * 2.0, head, lean, P.PAPER)


func _slant(from: float, to: float, lean: float, c: Color) -> void:
	if to <= from:
		return
	draw_colored_polygon(PackedVector2Array([Vector2(from + lean, 0), Vector2(to + lean, 0), Vector2(to, size.y), Vector2(from, size.y)]), c)
