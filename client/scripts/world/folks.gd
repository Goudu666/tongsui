extends Node2D
## 横版的街坊和路人：只是画面，不进结算。
##   街坊：client/data/folks.json（content/maps/<图>.yaml 的 npcs，npm run content 生成）说谁在哪张图、哪个年纪在、几段在、搭什么腔；
##        长相和营生动作是 client/art/folks/<图>.png（tools/art/folks.py）：一人一行，列 0~3 干活、4~7 歇着。
##        干一阵、歇一阵，干活时头顶偶尔冒个气泡；你走近了转过脸来搭一句（一个人二十多秒最多说一回）。
##   路人：client/art/folks/walkers.png，一种一行 8 帧走路。白天隔几秒从图的一头走到另一头，夜里稀稀拉拉；
##        分前后两道：后道的小一点、浅一点，从人身后过；前道的从人跟前过。屋里（楼里、出租屋）没有路人。
## world_view 把它挂在 street 上（set_stage / set_minute / set_night / set_busy），换图时调 show_scene。

const P := preload("res://scripts/ui/palette.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Bubble := preload("res://scripts/ui/bubble.gd")
const Overlay := preload("res://scripts/ui/overlay.gd")
const FOLKS_PATH := "res://data/folks.json"
const INDEX_PATH := "res://art/folks/index.json"
const KIN_PATH := "res://art/folks/kin.png"
const WALK_PATH := "res://art/folks/walkers.png"
## 一天五段的起点（同 world_view.SLOTS）
const SLOT_STARTS := [390, 480, 720, 930, 1110, 1320]
const SLOT_IDS := ["morning", "am", "pm", "evening", "night"]
## 没有路人穿过去的图：楼里、屋里，还有几家人的院子（路人会从人家床边走过去）
const INDOOR := ["ownshop", "building", "rental", "yard", "villa", "tongzi", "compound", "library", "store", "lane", "hotel", "bus", "arcade", "nook"]
const TALK_DIST := 190.0
const TALK_COOLDOWN := 24.0
const SAY_NEAR := 620.0   ## say_near：这么近的街坊才看得见你背上有什么
## 给主角让地方：主角停下来（做事，或者站住看看）、和街坊叠在一块时才让；走过去不让（以前一走近就滑开 95，像被挤走）
const GIVE_NEAR := 124.0  ## 叠得多近才算挡着（3D 的人比 2D 大三成，92 的时候肩膀还蹭着）
const GIVE_WAIT := 0.5    ## 停下来多久之后才挪（刚到跟前不动）
const GIVE_ROOM := 150.0  ## 挪到离主角这么远：两个人的轮廓分得开，截图里不会头后面长出个人
const GIVE_MAX := 230.0   ## 最多挪这么远：摊主还在自己摊子跟前
const GIVE_SPEED := 70.0  ## 慢慢踱过去（像迈了一步），不是滑
const BACK_WAIT := 1.2    ## 人走了等一下再踱回原处

var world: Node = null        ## world_view（拿主角的位置）
var stage := "childhood"
var standing := ""  ## 我是富贵人家的（rich）、穷人家的（poor）还是都不是：街坊搭的话不一样（ui/lift_ui.gd 照服务器说的填）
var together := false          ## 两个人正牵着走（duet/walk_ui.gd）
var duo_lines: Dictionary = {} ## 阶段 → 冲着两个人说的话（content/duet.yaml 的 walk.folks）
var duo_n := randi() % 7       ## 轮着来，不挨着重样
var minute := 480.0
var night := 0.0
var scene: Dictionary = {}
var _folks: Dictionary = {}   ## 图 id → [街坊]
var _index: Dictionary = {}
var _walk_tex: Texture2D     ## 路人的图集（3D 的图上是 null：不读）
var _tex: Texture2D          ## 眼前这张图的街坊图集（同上）
var _has_walk := false       ## 路人的图集有没有（有才放路人）
var _sheet := ""             ## 眼前这张图的街坊图集在哪（"" = 这张图没画街坊）
var _people: Array = []       ## 眼前这张图上的街坊（Folk）
var _walkers: Array = []      ## 正在走的路人（Walker）
var _spawn_wait := 1.5
var _slot := -1
var kin: Array = []            ## 家里人（kin.gd 的 rows）：爱人、孩子，照街坊的样子摆
var known: Array = []          ## 这几位有名有姓地活着呢（街坊朋友，ui/folk_book.gd）：画里替他们站着的那位收起来
var talk_until := 0.0  ## 同一时间只让一位街坊开口（几个人挨着站时纸条不叠在一块）
## 这张图是实时 3D：街坊、路人照旧在这儿干活、搭腔、让路，身子由 world3d/stage3d.gd 换成 3D 小人演，这里只留说的话和气泡。
## 两张图集（一张图的街坊 + 路人，带 mipmap 共 28 MB 显存）这时候不读；回到 2D 再读、贴回各人身上。
## 换图时跟着 show_scene 一起给，中途改用 set_body_3d
var body_3d := false


func _ready() -> void:
	y_sort_enabled = true
	_folks = _load_json(FOLKS_PATH)
	_index = _load_json(INDEX_PATH)
	_has_walk = ResourceLoader.exists(WALK_PATH)  # 图集等 show_scene 知道这张图谁来画了再读（出生在 3D 的图上就不读）


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


func set_stage(s: String) -> void:
	if s != stage:
		stage = s
		_rebuild()


func set_minute(m: float) -> void:
	minute = m
	var sl := _slot_of(m)
	if sl != _slot:
		_slot = sl
		_rebuild()


func set_night(n: float) -> void:
	night = n


func set_busy(_busy: Array) -> void:
	pass


func show_scene(sc: Dictionary, p_body_3d := false) -> void:
	body_3d = p_body_3d
	scene = sc
	var path := "res://art/folks/%s.png" % str(sc.get("id", ""))
	_sheet = path if ResourceLoader.exists(path) else ""
	_sync_sheets()
	for w in _walkers:
		w.queue_free()
	_walkers.clear()
	_spawn_wait = randf_range(0.5, 2.5)
	_rebuild()


## 眼前这张图改由 3D 小人演（放掉图集）/ 改回 2D 精灵（读回来）
func set_body_3d(v: bool) -> void:
	if v == body_3d:
		return
	body_3d = v
	_sync_sheets()


## 这个年代、这会儿那张图上站着谁（还没走过去，先打听一下）
func who_at(scene_id: String) -> Array:
	return _folks.get(scene_id, []).filter(func(n: Dictionary) -> bool:
		var eras: Array = n.get("eras", [])
		var slots: Array = n.get("slots", [])
		return (eras.is_empty() or stage in eras) and (slots.is_empty() or SLOT_IDS[clampi(_slot, 0, 4)] in slots))


## 一张图上要用的图集在哪：这张图的街坊、路人（没画的不算）
func sheet_paths(scene_id: String) -> Array:
	var out: Array = []
	for p in ["res://art/folks/%s.png" % scene_id, WALK_PATH]:
		if ResourceLoader.exists(p):
			out.append(p)
	return out


## 图集跟上画法：2D 画身子就读进来、贴到已经在场的人身上；3D 演身子就全放掉
func _sync_sheets() -> void:
	_tex = load(_sheet) if _sheet != "" and not body_3d else null
	_walk_tex = load(WALK_PATH) if _has_walk and not body_3d else null
	for f in _people:
		f._sprite.texture = _tex if f.look.is_empty() else (null if body_3d else load(KIN_PATH))
	for w in _walkers:
		w._sprite.texture = _walk_tex


## 眼前这张图的街坊图集有几行（一人一行）：index.json 记着这张图画了谁，不用把图读进来量
func _sheet_rows() -> int:
	var names: Variant = _index.get("scenes", {}).get(str(scene.get("id", "")))
	if names is Array and not (names as Array).is_empty():
		return (names as Array).size()
	var tex: Texture2D = _tex if _tex != null else (load(_sheet) as Texture2D)
	return tex.get_height() / int(float(_index.cell[1]) * float(_index.scale)) if tex != null else 1


func _slot_of(m: float) -> int:
	for i in range(SLOT_IDS.size() - 1, -1, -1):
		if m >= float(SLOT_STARTS[i]):
			return i
	return 0


## 按图、年纪、时段把街坊摆出来（已经在的不动，保住他们手上干到哪儿了）
func _rebuild() -> void:
	if scene.is_empty():
		return
	var sid := str(scene.get("id", ""))
	var want: Dictionary = {}
	for n in _folks.get(sid, []):
		var eras: Array = n.get("eras", [])
		var slots: Array = n.get("slots", [])
		if not eras.is_empty() and not stage in eras:
			continue
		if not slots.is_empty() and not SLOT_IDS[clampi(_slot, 0, 4)] in slots:
			continue
		if not _index.get("folks", {}).has(str(n.id)) or str(n.id) in known:
			continue
		want[str(n.id)] = n
	for f in _people.duplicate():
		if f.look.is_empty() and (not want.has(f.id) or f.scene_id != sid) or not f.look.is_empty() and not kin.any(func(k): return _kin_key(k) == f.id):
			_people.erase(f)
			f.queue_free()
	for k in kin:
		if not _index.get("folks", {}).has(str(k.id)):
			continue
		# 换了一家的、长高了的重摆；只是换了句话说的，人不动
		for f in _people.duplicate():
			if f.id != _kin_key(k):
				continue
			if f.look != _kin_look(k) or f.scene_id != sid:
				_people.erase(f)
				f.queue_free()
			else:
				f.lines = {"default": k.lines}
	var have := {}
	for f in _people:
		have[f.id] = true
	for k in kin:
		if not have.has(_kin_key(k)) and _index.get("folks", {}).has(str(k.id)):
			_add_kin(k, sid)
	var floors: Array = scene.get("floors", [0])
	for id in want:
		if have.has(id) or _sheet == "":
			continue
		var n: Dictionary = want[id]
		var info: Dictionary = _index.folks[id]
		var f := Folk.new()
		f.id = id
		f.scene_id = sid
		f.display_name = str(n.get("name", ""))
		f.lines = n.get("lines", {})
		f.bubbles = info.get("bubbles", ["dots"])
		f.host = self
		var fl := clampi(int(n.get("floor", floors.size() - 1)), 0, floors.size() - 1)
		f.position = Vector2(float(n.at), float(floors[fl]) - 1.0)
		add_child(f)
		f.setup(_tex, int(info.row), _sheet_rows(), float(_index.scale), Vector2(_index.foot[0], _index.foot[1]))
		_people.append(f)


## 眼前这张图上该有哪几位家里人（world_view 每次收到 WORLD、换图时给）
func set_kin(rows: Array, names: Array = []) -> void:
	if str(rows) == str(kin) and names == known:
		return
	kin = rows
	known = names
	_rebuild()


func _kin_key(k: Dictionary) -> String:
	return "%s@%s" % [k.id, k.owner]


func _kin_look(k: Dictionary) -> Dictionary:
	return {"kind": k.kind, "height": k.height, "work": k.work, "at": k.at, "top": k.get("top", ""), "face": k.get("face", "")}


func _add_kin(k: Dictionary, sid: String) -> void:
	var info: Dictionary = _index.folks[str(k.id)]
	var f := Folk.new()
	f.id = _kin_key(k)
	f.scene_id = sid
	f.display_name = str(k.name)
	f.lines = {"default": k.lines}
	f.look = _kin_look(k)
	f.host = self
	f.position = (k.at as Vector2) - Vector2(0, 1)
	add_child(f)
	f.setup(null if body_3d else load(KIN_PATH), int(info.row), (_index.scenes.kin as Array).size(), float(_index.scale), Vector2(_index.foot[0], _index.foot[1]))
	_people.append(f)


func _process(delta: float) -> void:
	if scene.is_empty() or not _has_walk:
		return
	var sid := str(scene.get("id", ""))
	if sid in INDOOR:
		return
	_spawn_wait -= delta
	var max_n := 1 if night > 0.6 else 3
	if _spawn_wait <= 0.0:
		_spawn_wait = randf_range(9.0, 16.0) if night > 0.6 else randf_range(3.5, 8.0)
		if _walkers.size() < max_n:
			_spawn_walker()
	for w in _walkers.duplicate():
		if w.position.x < -120.0 or w.position.x > float(scene.get("width", 4000)) + 120.0:
			_walkers.erase(w)
			w.queue_free()


func _spawn_walker() -> void:
	var names: Array = _index.get("walkers", [])
	if names.is_empty():
		return
	var row := randi() % names.size()
	# 小孩、学生只在白天；拄拐的老人走得慢
	var floors: Array = scene.get("floors", [0])
	var w := Walker.new()
	var back := randf() < 0.6
	var left := randf() < 0.5
	w.speed = (48.0 if str(names[row]) == "cane_old" else randf_range(70.0, 95.0)) * (1.0 if left else -1.0)
	w.stride = 74.0 if str(names[row]) == "kid" else (80.0 if str(names[row]) == "cane_old" else 108.0)
	w.position = Vector2(-80.0 if left else float(scene.get("width", 4000)) + 80.0, float(floors[-1]) + (-6.0 if back else 3.0))
	add_child(w)
	w.setup(_walk_tex, row, names.size(), float(_index.scale), Vector2(_index.foot[0], _index.foot[1]))
	if back:
		w.scale = Vector2.ONE * 0.9
		w.modulate = Color(1.0, 1.0, 1.0, 0.82)
	_walkers.append(w)


## 正说着的那句话占着哪一块（世界坐标）；没人开口是空的。出口的牌子看这个让一让
func said_rect() -> Rect2:
	for p in _people:
		if is_instance_valid(p) and p.visible and p._say != "":
			var r: Rect2 = p.say_rect()
			return Rect2(p.position + r.position, r.size)
	return Rect2()


## 挨着 at 的那位街坊开口说这一句（背后贴条，duet/back_ui.gd）；跟前没有人是 false
func say_near(at: Vector2, line: String) -> bool:
	var best: Folk = null
	for p in _people:
		if is_instance_valid(p) and p.visible and absf(p.position.y - at.y) < 60.0 and absf(p.position.x - at.x) < SAY_NEAR and _in_view(p) and (best == null or absf(p.position.x - at.x) < absf(best.position.x - at.x)):
			best = p
	if best == null:
		return false
	best.say(line, at.x)
	return true


## 站在画面里头（两边各让出一成二）：镜头推近以后，挨得近的人也可能在画面外，说了没人看见
func _in_view(p: Node2D) -> bool:
	var x := p.get_global_transform_with_canvas().origin.x / maxf(1.0, get_viewport_rect().size.x)
	return x > 0.12 and x < 0.88


## 主角（本地玩家）在哪：街坊搭腔看这个
func me_pos() -> Variant:
	if world == null or world.me() == null:
		return null
	return world.me().position


## ------------------------------------------------------------------
## 一位街坊：干一阵、歇一阵；你走近了转过来搭一句
## ------------------------------------------------------------------
class Folk extends Node2D:
	const HUD_LEFT := 402.0   ## 屏幕左上角年纪那张卡到这儿（ui/hud.gd）
	const HUD_RIGHT := 492.0  ## 右上角 TA 那张卡占这么宽
	var id := ""
	var scene_id := ""
	var display_name := ""
	var lines: Dictionary = {}
	var bubbles: Array = []
	var look: Dictionary = {}  ## 家里人才有：身段、多高、手上做什么（kin.gd）；街坊是空的
	var host: Node = null
	var _sprite: Sprite2D
	var _over: Node2D
	var _lift := 0.0  ## 旁边的主角头顶正写着"在做什么"：搭的话往上让一行
	var seated := false  ## 3D 里坐着（stage3d 说的）：头矮一截，气泡跟着落下来，不压在身后的店招上
	var _sink := 0.0
	var _row := 0
	var _working := true
	var _left := 0.0
	var _t := 0.0
	var _phase := 0.0
	var _bub := ""
	var _bub_t := 0.0
	var _bub_wait := 0.0
	var _say := ""
	var _say_t := 0.0
	var _cool := 0.0
	var _flip := false
	var _give_side := 0.0  ## 往哪边让（-1 左 / 1 右 / 0 没让）：定下来就不变，不会人一过中线就从这边滑到那边
	var _give_to := 0.0    ## 挪到哪儿（离自己的位置多远，带方向）
	var _settle := 0.0     ## 主角在跟前停了多久
	var _away := 99.0      ## 主角走开多久了
	var _step := 0.0

	func setup(tex: Texture2D, row: int, rows: int, art_scale: float, foot: Vector2) -> void:
		_row = row
		_sprite = Sprite2D.new()
		_sprite.texture = tex
		_sprite.centered = false
		_sprite.hframes = 8
		_sprite.vframes = maxi(rows, 1)
		_sprite.scale = Vector2.ONE / art_scale
		_sprite.offset = -foot * art_scale
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(_sprite)
		_over = Overlay.new(_draw_over)
		add_child(_over)
		# 每人起步的节拍错开，不会一条街齐刷刷一起动
		_phase = randf() * 4.0
		_left = randf_range(2.0, 7.0)
		_flip = randf() < 0.35
		_bub_wait = randf_range(2.0, 6.0)

	func say(line: String, toward: float) -> void:
		_say = line
		_say_t = 0.0
		_cool = TALK_COOLDOWN
		host.talk_until = Time.get_ticks_msec() / 1000.0 + 3.8
		_flip = toward < position.x
		_bub = ""


	func _process(delta: float) -> void:
		_t += delta
		_left -= delta
		_cool -= delta
		if _left <= 0.0:
			_working = not _working
			_left = randf_range(5.0, 9.0) if _working else randf_range(2.0, 4.0)
		# 你走近了：转过脸来，说一句
		var me: Variant = host.me_pos() if host != null else null
		var now := Time.get_ticks_msec() / 1000.0
		if me != null and not host.world.hush and _cool <= 0.0 and now > float(host.talk_until) and absf((me as Vector2).y - position.y) < 60.0 and absf((me as Vector2).x - position.x) < TALK_DIST:
			var said := _pick_line()
			if said != "":
				say(said, (me as Vector2).x)
		if _say != "":
			_say_t += delta
			if _say_t > 3.6:
				_say = ""
		# 干活时偶尔冒个泡
		_bub_t += delta
		_bub_wait -= delta
		if _working and _say == "" and _bub_wait <= 0.0 and not bubbles.is_empty():
			_bub = str(bubbles[randi() % bubbles.size()])
			_bub_t = 0.0
			_bub_wait = randf_range(5.0, 9.0)
		# 主角在跟前停下来做事（同一个点位，比如在小卖部柜台帮忙）：街坊等一会儿，再往旁边挪一步，别叠成一团。
		# 只是走过：谁也不让，前后错身过去（y_sort）。往哪边让定下来就不变，人走了等一下再踱回原处。
		var occupied := false
		var occ_x := 0.0
		var lift := 0.0
		if host != null and host.world != null:
			for a in host.world.actors.values():
				if not a.visible or absf(a.position.y - position.y) >= 60.0:
					continue
				if not a.walking and absf(a.position.x - position.x) < GIVE_NEAR:
					if not occupied or absf(a.position.x - position.x) < absf(occ_x - position.x):
						occ_x = a.position.x
					occupied = true
				if absf(a.position.x - position.x) < 320.0:
					# 搭话的尖儿离地 186。3D 小人的脸高一截，头顶还有招呼气泡。
					var head: float = a._height() * (a.BODY_3D_K if host.body_3d else 1.0)
					var room := 32.0 if host.body_3d else 16.0
					if not a._bubbles.is_empty():
						room += 72.0
					elif str(a.action_label) != "" or a.asleep:
						room += 50.0
					lift = maxf(lift, minf(144.0, head + room - 186.0))
		_lift = maxf(lift, lerpf(_lift, lift, minf(1.0, delta * 6.0)))
		_sink = move_toward(_sink, 58.0 if seated and lift <= 0.0 else 0.0, delta * 400.0)
		_settle = _settle + delta if occupied else 0.0
		_away = 0.0 if occupied else _away + delta
		var fresh := _t < 0.6 and _give_side == 0.0   # 一进这张图人就站在跟前：一开始就让好了的，不当着面挪
		if occupied and (_settle > GIVE_WAIT or fresh) and _give_side == 0.0:
			# 人在我左边（或正当中）就往右让，反之往左
			_give_side = 1.0 if occ_x <= position.x else -1.0
			if _room(-_give_side) + 20.0 < _room(_give_side):  # 那边还站着另一位：往近的、空的那头让
				_give_side = -_give_side
			_give_to = _give_side * _room(_give_side)
		var target := _give_to if (occupied or _away < BACK_WAIT) else 0.0
		if fresh and _give_side != 0.0:
			_sprite.position.x = _give_to
		var before := _sprite.position.x
		_sprite.position.x = move_toward(before, target, GIVE_SPEED * delta)
		var moving := absf(_sprite.position.x - before) > 0.01
		if moving:
			# 挪步：小步颠两下，脸朝着走的方向
			_step += delta
			_sprite.position.y = -absf(sin(_step * TAU * 1.6)) * 3.0
			_flip = _sprite.position.x < before
		else:
			_step = 0.0
			_sprite.position.y = 0.0
			if _give_side != 0.0 and is_zero_approx(_sprite.position.x):
				_give_side = 0.0
			elif occupied and _give_side != 0.0:
				_flip = occ_x < position.x + _sprite.position.x  # 让到了：回过脸看着你干
		var fps := 4.0 if _working else 2.0
		var k := int(_t * fps + _phase) % 4
		_sprite.frame = _row * 8 + (k if _working else 4 + k)
		_sprite.flip_h = _flip
		queue_redraw()
		_over.queue_redraw()

	## 往这一边要挪多远，才离两位主角都够开
	func _room(side: float) -> float:
		var need := 0.0
		for i in 2:   # 躲开一位又撞上另一位：再走一段
			for a in host.world.actors.values():
				if a.visible and not a.walking and absf(a.position.y - position.y) < 60.0 and absf(a.position.x - position.x - side * need) < GIVE_ROOM:
					need = maxf(need, (a.position.x - position.x) * side + GIVE_ROOM)
		return minf(need, GIVE_MAX)

	func _pick_line() -> String:
		var host_stage: String = host.stage if host != null else "childhood"
		# 两个人牵着打跟前过：多半是冲着你们俩说的
		if host != null and host.together and randf() < 0.75:
			var both: Array = host.duo_lines.get(host_stage, [])
			if not both.is_empty():
				host.duo_n += 1
				return str(both[host.duo_n % both.size()])
		var pool: Variant = lines.get(host_stage, lines.get("default", []))
		# 看人下菜碟：富贵人家的、穷人家的，两回里有一回说专给他们的那句（maps/*.yaml 的 lines.rich / poor）
		var own: Variant = lines.get(host.standing, []) if host != null and host.standing != "" else []
		if own is Array and not (own as Array).is_empty() and randf() < 0.5:
			pool = own
		if not pool is Array or (pool as Array).is_empty():
			return ""
		return str(pool[randi() % pool.size()])

	func _draw() -> void:
		_sprite.visible = host == null or not host.body_3d
		if not _sprite.visible:
			return
		draw_set_transform(Vector2(3 + _sprite.position.x, 2), 0.0, Vector2(1.0, 0.34))
		draw_circle(Vector2.ZERO, 28.0, Color(P.INK, 0.13))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	## 搭的话和气泡：画在 overlay.gd 那层（z 71），不被夜色和光与空气压灰
	func _draw_over(cv: CanvasItem) -> void:
		var night: float = host.night if host != null else 0.0
		if _say != "":
			cv.draw_set_transform(Vector2(_sprite.position.x * 1.6, 0.0))
			_draw_say(cv)
			cv.draw_set_transform(Vector2.ZERO)
		elif _bub != "" and _bub_t < 1.8:
			Bubble.draw(cv, _bub, Vector2(_sprite.position.x + (-30.0 if _flip else 30.0), -196.0 + _sink), 17.0, P.INK_SOFT, _bub_t, 1.8, 1.0 if _flip else -1.0)

	## 那条纸片连上头的名字，占多大一块（脚底是原点）
	func say_rect() -> Rect2:
		var w := P.font().get_string_size(_say, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		return Rect2(_sprite.position.x * 1.6 + _say_dx(w) - w / 2.0 - 26.0, -266.0 - _lift + _sink, w + 52.0, 70.0)

	## 纸条往里让多少：顶上两头是 HUD 的卡（左边年纪那张、右边 TA 那张），站在它们底下的人说话，字会被盖掉半句。
	## 让到尖角还在纸条上为止
	func _say_dx(w: float) -> float:
		var xf := get_global_transform_with_canvas()
		var k := maxf(xf.get_scale().x, 0.01)
		var x := xf.origin.x + _sprite.position.x * 1.6 * k
		var half := (w / 2.0 + 26.0) * k
		var lo := HUD_LEFT + half
		var hi := get_viewport_rect().size.x - HUD_RIGHT - half
		if lo > hi:
			return 0.0
		var most := maxf(0.0, w / 2.0 - 12.0)
		return clampf((clampf(x, lo, hi) - x) / k, -most, most)

	## 搭的那句话：一条纸片，上头一行小字写是谁
	func _draw_say(cv: CanvasItem) -> void:
		var f := P.font()
		var a := clampf(_say_t / 0.12, 0.0, 1.0) * clampf((3.6 - _say_t) / 0.2, 0.0, 1.0)
		if a <= 0.0:
			return
		var ci := cv.get_canvas_item()
		var w := f.get_string_size(_say, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var dx := _say_dx(w)
		var r := Rect2(dx - w / 2.0 - 18.0, -244.0 - _lift + _sink, w + 36.0, 44.0)
		r = Rect2(r.get_center() - r.size * a / 2.0, r.size * a)  # 弹出来、收回去，不淡
		Paper.fill(ci, PackedVector2Array([Vector2(-13, r.end.y - 2), Vector2(13, r.end.y - 2), Vector2(5, r.end.y + 20)]), P.INK)
		Paper.sheet(ci, r, P.PAPER_HI, P.INK, Color(0, 0, 0, 0), Vector2.ZERO, 3.0)
		Paper.fill(ci, PackedVector2Array([Vector2(-7, r.end.y - 1), Vector2(8, r.end.y - 1), Vector2(4, r.end.y + 11)]), P.PAPER_HI)
		if a < 0.95:
			return
		cv.draw_string(f, Vector2(dx - w / 2.0, r.get_center().y + 8.0), _say, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, P.INK)
		# 谁说的：左上角一小条墨
		var df := P.display()
		var nw := df.get_string_size(display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		Paper.slab(ci, Rect2(r.position + Vector2(-8, -20), Vector2(nw + 22, 26)), P.INK_MID)
		cv.draw_string(df, r.position + Vector2(3, 0), display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, P.PAPER_HI)


## ------------------------------------------------------------------
## 一个路人：从图的一头走到另一头，按走过的距离翻帧
## ------------------------------------------------------------------
class Walker extends Node2D:
	var speed := 80.0
	var stride := 108.0
	var _sprite: Sprite2D
	var _row := 0
	var _phase := 0.0
	var _pause := 0.0
	var _next_pause := 0.0

	func setup(tex: Texture2D, row: int, rows: int, art_scale: float, foot: Vector2) -> void:
		_row = row
		_sprite = Sprite2D.new()
		_sprite.texture = tex
		_sprite.centered = false
		_sprite.hframes = 8
		_sprite.vframes = maxi(rows, 1)
		_sprite.scale = Vector2.ONE / art_scale
		_sprite.offset = -foot * art_scale
		_sprite.flip_h = speed < 0.0
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(_sprite)
		_next_pause = randf_range(8.0, 20.0)

	func _process(delta: float) -> void:
		# 偶尔站住歇一下脚（看看橱窗、回个头）
		_next_pause -= delta
		if _next_pause <= 0.0:
			_next_pause = randf_range(10.0, 24.0)
			_pause = randf_range(0.8, 2.0)
		if _pause > 0.0:
			_pause -= delta
			_sprite.frame = _row * 8 + 2
			return
		position.x += speed * delta
		_phase += absf(speed) * delta / stride * 8.0
		_sprite.frame = _row * 8 + int(_phase) % 8
		queue_redraw()

	func _draw() -> void:
		var hidden: bool = get_parent() != null and bool(get_parent().get("body_3d"))
		_sprite.visible = not hidden
		if hidden:
			return
		draw_set_transform(Vector2(3, 2), 0.0, Vector2(1.0, 0.34))
		draw_circle(Vector2.ZERO, 24.0, Color(P.INK, 0.11))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
