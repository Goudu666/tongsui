extends Node
## 歇着：没人碰屏幕、自己也没走动的时候，手机一秒只画三十帧上下；手一碰、一迈步，当帧就回到快挡（stage3d.gd 的 breathe）。
## 一局里大半时间是在读牌子、看日子自己过，画六十帧只是白白发热。只管手机，电脑不锁帧。
## 算「手上有事」的：按着屏幕或刚松手、自己点着走、满屏的双人戏和取景、刚弹出或收起一张牌（那几下动画要顺）。

const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const HOLD := 1.4     ## 松了手再留多久（秒）：列表还在滑，镜头还在跟

var main: Node
var _left := HOLD
var _shown := 0       ## 这会儿开着哪几样，变了就是有东西弹出来、收起来


func _init(p_main: Node = null) -> void:
	main = p_main
	process_mode = Node.PROCESS_MODE_ALWAYS


## 手指点得很快时，两帧之间就按下又松开了，光每帧问一次会漏
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseButton or event is InputEventKey:
		_left = HOLD


func _process(delta: float) -> void:
	_left -= minf(delta, 0.1)
	var shown := _open_now()
	if shown != _shown or Input.is_anything_pressed() or _busy():
		_shown = shown
		_left = HOLD
	Stage3D.breathe(_left <= 0.0)


## 自己在走，或者开着要抢手快的那几场
func _busy() -> bool:
	if main == null or main.world == null:
		return false
	if main.duo.is_open() or main.tandem.is_open() or main.skies.is_open() or main.sysmenu.studio != null:
		return true
	var a: Node2D = main.world.me()
	return a != null and a.walking and not main.world.led and not main.focus.auto()


func _open_now() -> int:
	if main == null or main.modal == null:
		return 0
	return int(main.modal.visible) + int(main.screen.visible) * 2 + int(main.sysmenu.is_open()) * 4 + int(main.drama.on) * 8 + int(main.fx.is_busy()) * 16
