extends Control
## 带着手上的活头一回去一个好看的地方（server/src/free_roam.ts），坐稳了自动留一张，收进相册（ui/snap_album.gd）。
## 不弹页、不用点：屏幕白一下，像有人替你按了快门；洗出来的那张在底边摆几秒。
## 白的那一下正好盖住洗相片那几帧（world3d/photo_lab.gd 洗的时候画面会变形）。

const Lab := preload("res://scripts/world3d/photo_lab.gd")
const Rig := preload("res://scripts/world3d/photo_rig3d.gd")
const SnapAlbum := preload("res://scripts/ui/snap_album.gd")
const PhotoStory := preload("res://scripts/ui/photo_story.gd")
const PhotoCall := preload("res://scripts/ui/photo_call.gd")

const SETTLE := 3.5   ## 坐下以后等几秒再按：手上的动作起来了

var main: Node
var _day := ""        ## 这一天拍过了没有
var _still := 0.0


func _init(m: Node) -> void:
	main = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	modulate.a = 0.0


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)


## 每一帧问一回：该拍了就拍。还回洗好的那张 { img, name }，没到时候是空的
func watch(delta: float, free: Dictionary, place: String) -> Dictionary:
	var key := "%s/%s" % [free.get("day", 0), free.get("roam", "")]
	var who: Dictionary = free.get("who", {})
	var mine: Dictionary = who.get(str(main.my_role), {})
	if not bool(free.get("first", false)) or place == "" or key == _day or bool(free.get("night", false)) or str(mine.get("st", "")) != "do":
		_still = 0.0
		return {}
	_still += delta
	if _still < SETTLE:
		return {}
	_day = key
	return await _take(place)


func _take(place: String) -> Dictionary:
	var world: Node = main.world
	var stage: CanvasLayer = world.stage3d
	if DisplayServer.get_name() == "headless" or stage == null or not stage.active() or stage.lens != null:
		return {}
	main.juice.cue("act_photo", -6.0)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.07)
	await tw.finished
	if not is_instance_valid(stage) or stage.lens != null:
		modulate.a = 0.0
		return {}
	var rig := Rig.new(stage)
	stage.add_child(rig)
	rig.greet(Lab.who(world))
	stage.lens = rig
	var img: Image = await Lab.expose(stage, rig, SnapAlbum.SIZE)
	var film := {"v": 1, "map": str(world.scene.id), "y": world.me().position.y, "m": roundf(main.hobby.minute()), "w": world.weather.kind if world.weather != null else "", "se": stage.season, "st": str(world.me().stage), "who": [], "t": 0.0, "turn": [0, 0], "fr": rig.frame() if is_instance_valid(rig) else {}}
	if is_instance_valid(rig):
		rig.close()
	if not is_inside_tree():
		return {}
	create_tween().tween_property(self, "modulate:a", 0.0, 0.35)
	if img == null or img.is_empty():
		return {}
	var names: Array = Lab.who(world).map(func(f: Node3D) -> String: return str(main.real_names.get(f.role, "")))
	var note := PhotoCall.note(main, film, PhotoStory.describe(world.scene, main.life, main.content, names, main.offline_preview, world.me().position))
	note.cap = "头一回来" + place
	if not main.offline_preview:
		SnapAlbum.keep(img, note)
	return {"img": img, "name": place}
