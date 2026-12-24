extends RefCounted
## 「去哪儿」那张卡（ui/lift_ui.gd 开）：一张张地方的相片，点哪张去哪张。不带状态的函数，单测照着量。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const COLS := 5
const SHOT := Vector2(268, 151)
const FOLD := 14.0
const PHOTO := "res://art/places/%s.jpg"
const SAY := {
	"car": ["去哪儿", "司机把车门拉开了。说个地方，这辆车也能接上%s。"],
	"lane": ["抄近路", "翻过这堵墙就是。%s想跟着，喊一声就行。"],
}


## 这会儿列得出来的地方：[{id, name, tag}]。没到岁数的、别人家的、脚底下这张、身上没有那个由头的不列；
## 今天就该去那儿的（duty_scene）一定列上，排头一个
static func places(content: Dictionary, by: String, here: String, age: int, homes: Array, flags: Array, duty_scene := "", ta_scene := "", ta := "TA") -> Array:
	var rule: Dictionary = content.get("birth", {}).get("lift", {}).get(by, {})
	var scenes := {}
	for sc in content.map.scenes:
		scenes[str(sc.id)] = sc
	var out: Array = []
	for id in rule.get("to", []):
		var sc: Dictionary = scenes.get(str(id), {})
		if sc.is_empty() or str(id) == here:
			continue
		var due := str(id) == duty_scene
		if sc.get("home", false) and not homes.has(str(id)):
			continue
		if not due and not _open(sc, age, flags):
			continue
		var tag := ""
		if due:
			tag = "今天该去"
		elif str(id) == ta_scene:
			tag = "%s在这儿" % ta
		elif sc.get("home", false):
			tag = "回家" if str(id) == str(homes[0]) else "%s家" % ta
		out.append({"id": str(id), "name": str(sc.get("name", id)), "tag": tag})
	out.sort_custom(func(a, b): return int(a.tag != "") > int(b.tag != "") if (a.tag != "") != (b.tag != "") else false)
	return out


static func _open(sc: Dictionary, age: int, flags: Array) -> bool:
	var u: Variant = sc.get("unlock")
	if not u is Dictionary:
		return true
	if age < int(u.get("minAge", 0)):
		return false
	var ways: Array = u.get("any", [])
	return ways.is_empty() or ways.any(func(w: Dictionary) -> bool: return age >= int(w.get("minAge", 0)) and age <= int(w.get("maxAge", 999)) and (w.get("flags", []) as Array).all(func(f): return flags.has(f)))


static func build(body: Container, by: String, list: Array, ta: String, go: Callable) -> GridContainer:
	Kit.title(body, SAY[by][0])
	Kit.label(body, str(SAY[by][1]) % ta, P.FS_BODY, P.INK_MID)
	var grid := GridContainer.new()
	grid.name = "Places"
	grid.columns = COLS
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 18)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(grid)
	for it in list:
		var b := Shot.new()
		b.setup(it)
		b.pressed.connect(go.bind(str(it.id)))
		grid.add_child(b)
	return grid


## 一张小相片，白边底下写着地名
class Shot extends BaseButton:
	var it: Dictionary = {}
	var _tex: Texture2D = null

	func setup(p: Dictionary) -> void:
		it = p
		custom_minimum_size = Vector2(SHOT.x + FOLD * 2.0, SHOT.y + FOLD + 58.0)
		accessibility_name = str(it.name)
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var path := PHOTO % str(it.id)
		if ResourceLoader.exists(path):
			_tex = load(path)
		Kit.lively(self, 1.03, 5.0)

	func _draw() -> void:
		var tag := str(it.get("tag", ""))
		Kit.draw_sheet(self, Rect2(Vector2.ZERO, size), P.OVERLAP if tag != "" else Color(0, 0, 0, 0), 5.0)
		var r := Rect2(Vector2(FOLD, FOLD), SHOT)
		if _tex != null:
			draw_texture_rect(_tex, r, false)
		else:
			draw_rect(r, P.INK_MID)
		var f := P.font()
		draw_string(f, Vector2(FOLD, r.end.y + 40.0), str(it.name), HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, P.INK)
		if tag != "":
			var w := f.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x
			draw_string(f, Vector2(r.end.x - w, r.end.y + 38.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION, P.OVERLAP)
