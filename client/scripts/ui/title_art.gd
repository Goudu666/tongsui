extends Control
## 标题页的画面（横屏；按钮由 main.gd 摆在 buttons_rect() 里）：
##   底下是活的 3D（world3d/title3d.gd）：3 号楼楼顶，天快亮了（《同岁》第八小节太阳出来），两个刚上中学的孩子坐在女儿墙上说话，
##   背后是海河、铁桥、对岸一格格亮起来的窗；镜头慢慢推近、退回，风吹着晾的床单、落叶、鸽子。
##   一打开先铺静帧 res://art/keyart/title.jpg（同一个镜头拍下来的，tools/shots/keyart3d.gd），
##   3D 搭好、头几帧画出来以后静帧化开，画面就「活」了；手机扛不住（画面设成 2D、自动模式量出来太卡）就一直是静帧。
##   左边铺着一张撕下来的方格纸：上头两个圆里写着「同」「岁」，底下一条条大字（title_item.gd）；
##   太阳那边飘着光里的尘；右下角一块搪瓷门牌写着在哪儿。
## 没有静帧、也没有 3D 时退回纯纸色。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const PageBack := preload("res://scripts/ui/page_back.gd")
const Title3D := preload("res://scripts/world3d/title3d.gd")
const Stage3D := preload("res://scripts/world3d/stage3d.gd")

const ART := "res://art/keyart/title.jpg"
const LEFT := 96.0       ## 左栏离屏幕左边
const COL_W := 620.0     ## 左栏（标志、按钮）的宽
const LOGO_Y := 262.0
const LOGO_R := 142.0
const LOGO_TILT := -0.05
const DRIFT := 46.0      ## 一来一回推拉一次（秒）
const MOTES := 34
const LIVE_IN := 1.2     ## 静帧化成活的 3D 用多久（秒）
const LIVE_WAIT := 4     ## 3D 搭好以后先画几帧（头几帧编译 shader 会卡）再化开
const INTRO := 0.9       ## 打开时纸上的画淡进来用多久（秒）：3D 要等它淡完才化开，不然没盖住的那几成会一下跳成 3D
const K_EASE := 1.0      ## 静帧的推拉一秒最多挪多少（0..1）：在静帧和 3D 之间换手时慢慢挪过去，不跳

var _t := 0.0
var _inset := Vector2.ZERO
var _tex: Texture2D
var _motes: Array = []
var live: Control = null  ## 活的 3D（title3d.gd）；null = 只有静帧
var _next: Control = null  ## 等着人在后台读好的那一个（还没进树）
var _live_a := 0.0       ## 3D 盖住静帧几成（0 只有静帧 → 1 只有 3D）
var _live_frames := 0
var _live_gone := false  ## 眼下这份 3D 要退场（量出来太卡、菜单里改成 2D）：化回静帧再拆
var _want_live := false  ## 这一页该不该有活的 3D（打开时按设置定；菜单里改画面、量出来太卡时跟着变）
var _gen := -1           ## 看过的画面设置是第几版（Title3D.settings_gen）
var _shown := 0          ## 露出来以后过了几帧：等这一页先画出一帧再搭 3D
var _drift := 0.0        ## 只有静帧时才走的钟（静帧慢慢推拉用）；搭 3D 时归零（3D 的镜头也从起点走）
var _k := 0.0            ## 静帧眼下推到哪儿（0..1，art_rect 用）：朝目标慢慢挪


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inset = Kit.safe_sides(self)
	if ResourceLoader.exists(ART):
		_tex = load(ART)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in MOTES:
		_motes.append(Vector4(rng.randf(), rng.randf(), rng.randf_range(1.6, 4.2), rng.randf() * TAU))
	# 先把这一页画出一帧（点下去马上有反应），第二帧再搭 3D（主线程上搭一整片楼顶要几百毫秒），见 _process
	_gen = Title3D.settings_gen
	_want_live = Title3D.live_ok()


func _start_live() -> void:
	if not is_inside_tree() or not is_visible_in_tree() or live != null:
		return
	if _next == null:
		_next = Title3D.new()
	if not _next.warm():
		return
	_drift = 0.0
	live = _next
	_next = null
	live.show_behind_parent = true  # 画在这一层的 _draw（静帧、纸、标志、字）底下
	live.visible = false            # 头几帧（编译 shader）先藏在静帧后面画着，画顺了静帧再化开
	add_child(live)
	live.gave_up.connect(_on_live_gave_up)


func _exit_tree() -> void:
	if _next != null:
		_next.free()
		_next = null
	Stage3D.Figure.settle()


## 手机扛不住：3D 化回静帧、拆掉（Title3D 已经记下来了，这一页也不再搭）
func _on_live_gave_up() -> void:
	_live_gone = true
	_want_live = false


## 屏幕比 16:9 高（平板）时，整个版面往下挪，上下居中
func _drop() -> float:
	return maxf(0.0, (size.y - Kit.BASE.y) * 0.5)


func _left() -> float:
	return LEFT + _inset.x


## 按钮列放哪儿（main.gd 用）
func buttons_rect() -> Rect2:
	return Rect2(_left() - 10.0, 560.0 + _drop(), COL_W, 0.0)


## 静帧铺在哪儿：盖满屏幕、居中裁（和 3D 镜头一样按高度定取景：宽屏多看两边），只有静帧时慢慢推拉。
## 静帧化成 3D 时静帧停在 k = 0（就是 3D 镜头的起点，对得上）；3D 退回静帧时 3D 的镜头已经推进去一点（开头几秒约一成），
## 化开那一秒两层的取景差两三个点，化完静帧从 k = 0 接着推拉。在两头之间换手时 _k 慢慢挪过去（K_EASE），不跳
func art_rect() -> Rect2:
	if _tex == null:
		return Rect2(Vector2.ZERO, size)
	var ts := Vector2(_tex.get_size())
	var s := maxf(size.x / ts.x, size.y / ts.y) * lerpf(1.0, 1.045, _k)
	var sz := ts * s
	var x := (size.x - sz.x) * lerpf(0.5, 0.62, _k)
	var y := (size.y - sz.y) * 0.5
	return Rect2(Vector2(x, y), sz)


func _process(delta: float) -> void:
	# 一帧最多算 50 ms：搭 3D 那一下卡了几百毫秒，开场的淡入、标志对位别一下跳过去
	var dt := minf(delta, 0.05)
	_t += dt
	# 标题页被藏起来了（进了街、开了别的页）：活的 3D 别在后台接着画，拆掉；满屏的静帧也先放掉。再露出来时重新搭
	if not is_visible_in_tree():
		if live != null:
			live.queue_free()
			live = null
		_live_a = 0.0
		_live_frames = 0
		_live_gone = false
		_shown = 0
		_tex = null
		return
	if _tex == null and ResourceLoader.exists(ART):
		_tex = load(ART)
	_shown += 1
	# 菜单里改了画面（system_menu._set_video → Title3D.forget_slow 记一版）：照新设置来
	if Title3D.settings_gen != _gen:
		_gen = Title3D.settings_gen
		_want_live = Title3D.live_ok()
		if live != null:
			_live_gone = not _want_live            # 改成 2D：化回静帧、拆掉；改回 3D：不拆了
			if Stage3D.mode == "on":
				live._watching = false             # 选了「实时 3D」：不再量卡不卡
	# 搭 3D：这一页先画出一帧再搭（搭的那几百毫秒卡在已经换好的页上，不卡在点下去的那一页）
	if live == null and _want_live and _shown >= 2:
		_start_live()
	if live == null:
		_drift += dt
	if live != null:
		if _live_gone:
			_live_a = maxf(0.0, _live_a - dt / LIVE_IN)
			if _live_a <= 0.0:
				live.queue_free()
				live = null
				_live_gone = false
				_live_frames = 0
		else:
			_live_frames += 1
			# 画顺了、开场的淡入也走完了，才开始化开：静帧那时已经盖满，3D 从它底下透出来
			if _live_frames > LIVE_WAIT and _t >= INTRO:
				_live_a = minf(1.0, _live_a + dt / LIVE_IN)
		if live != null:
			live.visible = _live_a > 0.0
	_k = move_toward(_k, 0.0 if live != null else 0.5 - 0.5 * cos(_drift / DRIFT * TAU), dt * K_EASE)
	queue_redraw()


func _draw() -> void:
	var a := clampf(_t / INTRO, 0.0, 1.0)
	if _tex != null or live != null:
		var r := art_rect()
		# 静帧：3D 完全盖住以后就不画了（省一张满屏贴图）
		if _tex != null and _live_a < 1.0:
			draw_texture_rect(_tex, r, false, Color(1, 1, 1, a * (1.0 - _live_a)))
		_draw_motes(r, a)
		_draw_marks()
	_draw_panel()
	# 两个圆：开场时从两边滑进来叠上，之后轻轻呼吸
	var hit := clampf(_t / 0.5, 0.0, 1.0)
	var settle := 1.0 - pow(1.0 - hit, 3.0)
	var gap := lerpf(LOGO_R * 2.6, LOGO_R * 1.46, settle) + sin(_t * 0.9) * 3.0 * settle
	var c := Vector2(_left() + 44.0 + LOGO_R * 1.75, LOGO_Y + _drop())
	var half := Vector2(gap / 2.0, 0.0).rotated(LOGO_TILT)
	var ci := get_canvas_item()
	Kit.draw_pair(self, c, LOGO_R, gap, 1.0, 0.0, LOGO_TILT)
	# 墨线套得不准：老印刷那样，差几个点
	Paper.ring(ci, c - half + Vector2(-5, 4), LOGO_R, P.INK, 3.6, 2.0)
	Paper.ring(ci, c + half + Vector2(-5, 4), LOGO_R, P.INK, 3.6, 9.0)
	var f := P.serif()
	for i in 2:
		var ch := "同" if i == 0 else "岁"
		var fs := 178
		var w := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := c + (-half if i == 0 else half) * 1.08
		draw_string(f, at + Vector2(-w / 2.0, (f.get_ascent(fs) - f.get_descent(fs)) / 2.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, P.PAPER_HI)
	var k := clampf((_t - 0.45) / 0.2, 0.0, 1.0)
	if k > 0.0:
		draw_string(P.serif(), Vector2(_left() + 44.0, LOGO_Y + LOGO_R + 82.0 + _drop()), "同一年出生，同一座城，同一生。", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(P.INK, k))


## 左边那张撕下来的方格纸
func _draw_panel() -> void:
	var k := 1.0 - pow(1.0 - clampf(_t / 0.3, 0.0, 1.0), 3.0)
	var edge := (_left() + COL_W + 60.0) * k
	if edge > 20.0:
		PageBack.torn_sheet(self, edge)


## 光里的尘：太阳那边（画的右上）慢慢往上飘，一闪一闪
func _draw_motes(r: Rect2, a: float) -> void:
	for m in _motes:
		var u := fmod(m.x + _t * 0.006 * m.z, 1.0)
		var v := 1.0 - fmod(m.y + _t * 0.011 * m.z, 1.0)
		var p := r.position + r.size * Vector2(0.42 + u * 0.56, 0.08 + v * 0.62)
		p.x += sin(_t * 0.7 + m.w) * 10.0
		var tw := 0.5 + 0.5 * sin(_t * 1.3 + m.w * 3.0)
		draw_circle(p, m.z, Color(1.0, 0.93, 0.78, 0.5 * tw * a))


## 右下角：在哪儿。一块搪瓷门牌
func _draw_marks() -> void:
	var r := Rect2(size.x - 372.0 - _inset.y, size.y - 116.0, 316.0, 64.0)
	Kit.draw_plate(self, r, "天津 · 河畔里", 34)
